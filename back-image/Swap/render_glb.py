import json, struct, os, sys, math
import numpy as np
from PIL import Image

CT = {5120: np.int8, 5121: np.uint8, 5122: np.int16, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NC = {'SCALAR': 1, 'VEC2': 2, 'VEC3': 3, 'VEC4': 4, 'MAT4': 16}


class GLB:
    def __init__(self, path):
        b = open(path, 'rb').read()
        off = 12; self.bin = b''
        while off < len(b):
            clen, ctype = struct.unpack_from('<II', b, off); off += 8
            data = b[off:off + clen]; off += clen
            if ctype == 0x4E4F534A: self.j = json.loads(data.decode('utf-8'))
            elif ctype == 0x004E4942: self.bin = data

    def acc(self, idx):
        a = self.j['accessors'][idx]
        bv = self.j['bufferViews'][a['bufferView']]
        dt = np.dtype(CT[a['componentType']]); n = NC[a['type']]
        start = bv.get('byteOffset', 0) + a.get('byteOffset', 0)
        stride = bv.get('byteStride', dt.itemsize * n); count = a['count']
        if stride == dt.itemsize * n:
            arr = np.frombuffer(self.bin, dtype=dt, count=count * n, offset=start).reshape(count, n)
        else:
            arr = np.empty((count, n), dtype=dt)
            for i in range(count):
                arr[i] = np.frombuffer(self.bin, dtype=dt, count=n, offset=start + i * stride)
        return arr.astype(np.float32) if a['componentType'] == 5126 else arr

    def prim(self, pi):
        pr = self.j['meshes'][0]['primitives'][pi]
        pos = self.acc(pr['attributes']['POSITION'])
        uv = self.acc(pr['attributes']['TEXCOORD_0'])
        nor = self.acc(pr['attributes']['NORMAL'])
        idx = self.acc(pr['indices']).reshape(-1, 3).astype(np.int32)
        return pos, uv, nor, idx


def load_tex(path, size=None, mode='RGB'):
    im = Image.open(path).convert(mode)
    if size: im = im.resize((size, int(size * im.height / im.width)), Image.LANCZOS)
    return np.asarray(im).astype(np.float32) / 255.0


def _bilinear(tex, u, v, wrap=True):
    h, w, _ = tex.shape
    if wrap:
        u = u % 1.0; v = v % 1.0
    else:
        u = np.clip(u, 0, 1); v = np.clip(v, 0, 1)
    fx = u * (w - 1); fy = v * (h - 1)
    x0 = np.floor(fx).astype(np.int32); y0 = np.floor(fy).astype(np.int32)
    x1 = np.minimum(x0 + 1, w - 1); y1 = np.minimum(y0 + 1, h - 1)
    ax = (fx - x0).astype(np.float32); ay = (fy - y0).astype(np.float32)
    c00 = tex[y0, x0]; c10 = tex[y0, x1]; c01 = tex[y1, x0]; c11 = tex[y1, x1]
    return (c00 * (1 - ax)[:, None] + c10 * ax[:, None]) * (1 - ay)[:, None] + \
           (c01 * (1 - ax)[:, None] + c11 * ax[:, None]) * ay[:, None]


def _view_axes(pos, view, spin_deg=0.0):
    p = pos
    if spin_deg:
        a = math.radians(spin_deg); ca, sa = math.cos(a), math.sin(a)
        p = pos.copy()
        p[:, 0] = pos[:, 0] * ca - pos[:, 2] * sa
        p[:, 2] = pos[:, 0] * sa + pos[:, 2] * ca
    if view == 'front':
        return p[:, 0], p[:, 1], p[:, 2]
    if view == 'back':
        return -p[:, 0], p[:, 1], -p[:, 2]
    if view == 'left':
        return -p[:, 2], p[:, 1], -p[:, 0]
    if view == 'right':
        return p[:, 2], p[:, 1], p[:, 0]
    if view == 'top':
        return p[:, 0], p[:, 2], p[:, 1]
    if view == 'bottom':
        return p[:, 0], -p[:, 2], -p[:, 1]
    raise ValueError(view)


def render_scene(prims, view='front', size=700, center=None, extent=None, spin_deg=0.0, mode='tex', bg=0.08):
    """Rasterize a list of primitives with correct per-pixel UV texture sampling.

    Each prim dict: pos, uv, nor, idx, tex (HxWx3 float, optional), color (3, optional solid),
    mode override optional ('uv','normal','tex','solid').
    """
    axes = [_view_axes(pr['pos'], view, spin_deg) for pr in prims]
    if center is None:
        allsx = np.concatenate([a[0] for a in axes]); allsy = np.concatenate([a[1] for a in axes])
        cx = (allsx.min() + allsx.max()) / 2.0; cy = (allsy.min() + allsy.max()) / 2.0
    else:
        cx, cy = center
    if extent is None:
        allsx = np.concatenate([a[0] for a in axes]); allsy = np.concatenate([a[1] for a in axes])
        ex = max(allsx.max() - allsx.min(), allsy.max() - allsy.min()) / 2.0 * 1.06
        ey = ex
    else:
        ex, ey = extent
    scale = size / (2.0 * ex)
    img = np.full((size, size, 3), bg, dtype=np.float32)
    zbuf = np.full((size, size), -1e9, dtype=np.float32)
    for pr, (sx, sy, depth) in zip(prims, axes):
        pos, uv, nor, idx = pr['pos'], pr['uv'], pr['nor'], pr['idx']
        X = (sx - cx) * scale + size / 2.0; Y = size / 2.0 - (sy - cy) * scale
        pmode = pr.get('mode', mode)
        tex = pr.get('tex')
        # per-vertex fallback colors
        if pmode == 'normal':
            vcol = nor * 0.5 + 0.5
            if spin_deg:
                # rotate normals is not critical for diagnostic previews
                vcol = np.clip(vcol, 0, 1)
        elif pmode == 'uv':
            vcol = np.stack([uv[:, 0], uv[:, 1], np.zeros(len(uv), np.float32)], axis=1)
        elif pmode == 'solid' or tex is None:
            vcol = np.tile(np.asarray(pr.get('color', (0.7, 0.7, 0.7)), dtype=np.float32), (len(pos), 1))
        else:
            vcol = None
        for tri in idx:
            x0, x1, x2 = X[tri]; y0, y1, y2 = Y[tri]
            minx = max(int(math.floor(min(x0, x1, x2))), 0); maxx = min(int(math.ceil(max(x0, x1, x2))), size - 1)
            miny = max(int(math.floor(min(y0, y1, y2))), 0); maxy = min(int(math.ceil(max(y0, y1, y2))), size - 1)
            if minx > maxx or miny > maxy: continue
            d = (y1 - y2) * (x0 - x2) + (x2 - x1) * (y0 - y2)
            if abs(d) < 1e-9: continue
            xs = np.arange(minx, maxx + 1, dtype=np.float32) + 0.5
            ys = np.arange(miny, maxy + 1, dtype=np.float32) + 0.5
            gx, gy = np.meshgrid(xs, ys)
            w0 = ((y1 - y2) * (gx - x2) + (x2 - x1) * (gy - y2)) / d
            w1 = ((y2 - y0) * (gx - x2) + (x0 - x2) * (gy - y2)) / d
            w2 = 1.0 - w0 - w1
            mask = (w0 >= -1e-6) & (w1 >= -1e-6) & (w2 >= -1e-6)
            if not mask.any(): continue
            z = w0 * depth[tri[0]] + w1 * depth[tri[1]] + w2 * depth[tri[2]]
            subz = zbuf[miny:maxy + 1, minx:maxx + 1]
            m2 = mask & (z > subz)
            if not m2.any(): continue
            subimg = img[miny:maxy + 1, minx:maxx + 1]
            if vcol is not None:
                c = (w0[..., None] * vcol[tri[0]] + w1[..., None] * vcol[tri[1]] + w2[..., None] * vcol[tri[2]])
                subimg[m2] = c[m2]
            else:
                bw0 = w0[m2]; bw1 = w1[m2]; bw2 = w2[m2]
                uu = bw0 * uv[tri[0], 0] + bw1 * uv[tri[1], 0] + bw2 * uv[tri[2], 0]
                vv = bw0 * uv[tri[0], 1] + bw1 * uv[tri[1], 1] + bw2 * uv[tri[2], 1]
                subimg[m2] = _bilinear(tex, uu.astype(np.float32), vv.astype(np.float32), wrap=True)
            subz[m2] = z[m2]
    return np.clip(img, 0, 1), dict(scale=scale, cx=cx, cy=cy, ex=ex, ey=ey)


def render(pos, uv, nor, idx, tex, view='back', size=700, center=None, extent=None, mode='tex', uv_override=None, vcol_override=None):
    pr = {'pos': pos, 'uv': uv, 'nor': nor, 'idx': idx, 'tex': tex}
    if vcol_override is not None:
        pr['tex'] = None; pr['color'] = None
        # per-vertex colors are not handled in render_scene; fall back to solid for compatibility
        pr['mode'] = 'solid'
    if uv_override is not None:
        pr['uv'] = uv_override
    return render_scene([pr], view=view, size=size, center=center, extent=extent, mode=mode)


if __name__ == '__main__':
    base = '.work/poncho'
    g = GLB(base + '/gltf/models/heroes_staging/astro/astro.glb')
    matdir = base + '/dec/poncho_mat/models/heroes_staging/astro/materials/'
    mats = ['holiday_new_lowerbody_bc_png_a131cb83_png_1c396420.png', 'astro_gun_base_color_png_1b7a853a_png_623e8015.png',
            'holiday_hair_bc_png_b50cbbe0_png_6f7df3d9.png', 'holiday_new_upperbody_bc_png_817e198f_png_8e475faa.png',
            'holiday_new_head_bc_png_fa360723_png_a0d476a1.png', 'poncho.png']
    os.makedirs(base + '/preview', exist_ok=True)
    # poncho only
    pos, uv, nor, idx = g.prim(5)
    tex = load_tex(matdir + mats[5], 2048)
    for view in ['front', 'back', 'left', 'right', 'top']:
        im, _ = render_scene([{'pos': pos, 'uv': uv, 'nor': nor, 'idx': idx, 'tex': tex}], view=view, size=700)
        Image.fromarray((im * 255).astype(np.uint8)).save(f'{base}/preview/poncho_{view}.jpg', quality=90)
    im, _ = render_scene([{'pos': pos, 'uv': uv, 'nor': nor, 'idx': idx}], view='back', size=700, mode='uv')
    Image.fromarray((im * 255).astype(np.uint8)).save(f'{base}/preview/poncho_uv.jpg', quality=90)
