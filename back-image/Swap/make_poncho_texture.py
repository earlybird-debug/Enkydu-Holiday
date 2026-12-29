"""Build the plain white poncho atlas with the replaceable back image.

Usage: py -3 make_poncho_texture.py <back-image> <out-dir>
Optional env: PONCHO_ATLAS (original poncho.png path), FRAME_W, FRAME_Y0, FRAME_H, ART_STRENGTH.
Writes <out-dir>/poncho.png (2048x2048 RGB) plus a small qa preview if QA_DIR is set.
The old cream rune pattern is removed everywhere; only the back image is printed.
White paper margins are trimmed, and the image prints in its own colors with white and
transparent areas merging into the cloth.
"""
import os, sys
import numpy as np
from PIL import Image, ImageOps

# Frame in bind-pose world space on the back panel (from UV fit).
# x is measured from the character's center; +x is character/viewer left from behind.
DEFAULT_ATLAS = os.environ.get(
    'PONCHO_ATLAS',
    os.path.join(os.path.dirname(os.path.abspath(__file__)), 'poncho_base.png'))

# World (x, y) -> UV affine fit of the clean central back panel.
U_COEF = (0.65837649, -0.02625949, 0.54433500)
V_COEF = (0.01139778, 0.30018238, -0.08618971)


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def world_to_uv(x, y):
    u = U_COEF[0] * x + U_COEF[1] * y + U_COEF[2]
    v = V_COEF[0] * x + V_COEF[1] * y + V_COEF[2]
    return u, v


def large_components(mask, min_area):
    """Return the pixels of a binary mask that belong to connected regions >= min_area."""
    parent = []
    runs = []

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i

    prev = []
    for y in range(mask.shape[0]):
        row = mask[y]
        if not row.any():
            prev = []
            continue
        d = np.diff(np.concatenate(([0], row.astype(np.int8), [0])))
        cur = []
        for x0, x1 in zip(np.where(d == 1)[0], np.where(d == -1)[0]):
            rid = len(parent); parent.append(rid)
            for p0, p1, pid in prev:
                if p0 < x1 and p1 > x0:
                    ra, rb = find(rid), find(pid)
                    if ra != rb:
                        parent[rb] = ra
            cur.append((int(x0), int(x1), rid))
            runs.append((y, int(x0), int(x1), rid))
        prev = cur
    sizes = {}
    for _, x0, x1, rid in runs:
        root = find(rid)
        sizes[root] = sizes.get(root, 0) + x1 - x0
    keep = np.zeros(mask.shape, dtype=bool)
    for y, x0, x1, rid in runs:
        if sizes[find(rid)] >= min_area:
            keep[y, x0:x1] = True
    return keep


def sample_bilinear(img, x, y):
    """Sample HxW(xC) float image at float pixel coords; clamp."""
    h, w = img.shape[:2]
    x = np.clip(x, 0, w - 1); y = np.clip(y, 0, h - 1)
    x0 = np.floor(x).astype(int); y0 = np.floor(y).astype(int)
    x1 = np.minimum(x0 + 1, w - 1); y1 = np.minimum(y0 + 1, h - 1)
    fx = (x - x0); fy = (y - y0)
    if img.ndim == 3:
        fx = fx[..., None]; fy = fy[..., None]
    a = img[y0, x0] * (1 - fx) + img[y0, x1] * fx
    b = img[y1, x0] * (1 - fx) + img[y1, x1] * fx
    return a * (1 - fy) + b * fy


def build(back_image_path, out_dir, atlas_path=DEFAULT_ATLAS):
    os.makedirs(out_dir, exist_ok=True)
    # --- source atlas ---
    src = np.asarray(Image.open(atlas_path).convert('RGB')).astype(np.float32) / 255.0
    H, W, _ = src.shape
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)

    # --- poster frame in texture space ---
    frame_w = float(os.environ.get('FRAME_W', 0.68))
    frame_y0 = float(os.environ.get('FRAME_Y0', 1.15))
    frame_h = float(os.environ.get('FRAME_H', 0.72))
    # contain-fit any replacement image (portrait/landscape/square) in the frame
    raw_art = ImageOps.exif_transpose(Image.open(back_image_path))
    if raw_art.mode in ('RGBA', 'LA') or (raw_art.mode == 'P' and 'transparency' in raw_art.info):
        # Transparent image areas are paper: composite onto white so they vanish into the cloth.
        rgba = raw_art.convert('RGBA')
        white = Image.new('RGBA', rgba.size, (255, 255, 255, 255))
        art = Image.alpha_composite(white, rgba).convert('RGB')
    else:
        art = raw_art.convert('RGB')
    # Trim plain white paper margins so the visible art fills the frame.
    AW, AH = art.size
    content = np.asarray(art).min(axis=2) < 230
    cols = np.where(content.sum(axis=0) >= 2)[0]
    rows = np.where(content.sum(axis=1) >= 2)[0]
    if len(cols) and len(rows):
        pad = int(round(0.02 * max(cols[-1] - cols[0] + 1, rows[-1] - rows[0] + 1)))
        cl = max(0, int(cols[0]) - pad); cr = min(AW, int(cols[-1]) + 1 + pad)
        ct0 = max(0, int(rows[0]) - pad); cb = min(AH, int(rows[-1]) + 1 + pad)
        if (cr - cl) * (cb - ct0) >= 0.2 * AW * AH:
            art = art.crop((cl, ct0, cr, cb))
            AW, AH = art.size
    aspect = AW / AH
    frame_aspect = frame_w / frame_h
    if aspect >= frame_aspect:
        disp_w = frame_w; disp_h = frame_w / aspect
    else:
        disp_h = frame_h; disp_w = frame_h * aspect
    cx = 0.0; cy = frame_y0 + frame_h / 2.0
    x0, x1 = cx - disp_w / 2.0, cx + disp_w / 2.0
    y0, y1 = cy - disp_h / 2.0, cy + disp_h / 2.0

    # Image corners in UV. Image left = +X (viewer-left from behind); top = +Y.
    uv_tl = world_to_uv(x1, y1); uv_tr = world_to_uv(x0, y1)
    uv_bl = world_to_uv(x1, y0); uv_br = world_to_uv(x0, y0)
    # affine from image normalized (s, t), s right, t down -> UV
    A = np.array([[uv_tr[0] - uv_tl[0], uv_bl[0] - uv_tl[0]],
                  [uv_tr[1] - uv_tl[1], uv_bl[1] - uv_tl[1]]], dtype=np.float64)
    Ainv = np.linalg.inv(A)
    TL = np.array(uv_tl, dtype=np.float64)

    # pixel center -> UV -> normalized local s,t
    u = (xx + 0.5) / W
    v = (yy + 0.5) / H
    du = u - TL[0]; dv = v - TL[1]
    s = Ainv[0, 0] * du + Ainv[0, 1] * dv
    t = Ainv[1, 0] * du + Ainv[1, 1] * dv
    inside = (s >= 0) & (s <= 1) & (t >= 0) & (t <= 1)

    # --- 1. Remove the old cream rune pattern everywhere ---
    # The flat brown cloth is saturated and mid-dark. Use its median colour for all cloth
    # pixels so no rune outline, halo or old emblem can remain. Keep only the original dark
    # saturated pixels for the frayed trim detail.
    mxs = src.max(axis=2)
    sats = (mxs - src.min(axis=2)) / np.maximum(mxs, 1e-4)
    pure_cloth = (sats > 0.68) & (mxs > 0.40) & (mxs < 0.46)
    L_cloth = float(np.median(src[pure_cloth].max(axis=1)))
    # Keep dark detail only in the large trim regions, not small dark marks from the old
    # emblem that sit inside the cloth.
    trim_keep = large_components((mxs < 0.30) & (sats > 0.45), 1000)
    trim_w = (1.0 - smoothstep(0.14, 0.28, mxs)) * smoothstep(0.40, 0.58, sats) * trim_keep
    Lc = L_cloth * (1 - trim_w) + mxs * trim_w

    # --- 2. Plain white/silver cloth with charcoal frayed trim, no rune pattern ---
    # tonal ramp: dark frayed border -> charcoal; cloth -> cool white
    dark = smoothstep(0.16, 0.30, Lc)                       # 0 = deep trim, 1 = cloth range
    midv = 26.0 + 55.0 * np.clip((Lc - 0.12) / 0.20, 0, 1)  # 26..81 charcoal trim details
    clothv = 150.0 + 84.0 * np.clip((Lc - 0.34) / 0.24, 0, 1)  # 150..234 white cloth shading
    v = midv * (1 - dark) + clothv * dark
    # subtle cool silver tint, slightly stronger in shadows
    cool = 1.0 - dark
    rgb = np.stack([v - 2.5 - 2.0 * cool, v + 0.5 - 0.5 * cool, v + 5.0 + 2.0 * cool], axis=2) / 255.0

    # --- 3. Back image: colour print on the cloth (white paper disappears) ---
    art_strength = float(os.environ.get('ART_STRENGTH', 1.0))
    art_np = np.asarray(art).astype(np.float32) / 255.0
    # Put near-white paper at 1.0 so it does not leave a grey rectangle on the cloth.
    art_np = np.clip(art_np / 0.93, 0.0, 1.0)
    # Resample the art once to the poster's real texture footprint (Lanczos) so fine
    # brushwork does not alias, then supersample it per atlas pixel.
    quad_u = max(abs(uv_tr[0] - uv_tl[0]), abs(uv_br[0] - uv_bl[0])) * W
    quad_v = max(abs(uv_bl[1] - uv_tl[1]), abs(uv_br[1] - uv_tr[1])) * H
    tgt_w = max(64, int(round(quad_u * 1.5)))
    tgt_h = max(64, int(round(quad_v * 1.5)))
    art_map = np.asarray(
        Image.fromarray((art_np * 255.0 + 0.5).astype(np.uint8), 'RGB')
        .resize((tgt_w, tgt_h), Image.LANCZOS)).astype(np.float32) / 255.0
    ds_pix = 1.0 / max(1.0, W * abs(uv_tr[0] - uv_tl[0]))
    dt_pix = 1.0 / max(1.0, H * abs(uv_bl[1] - uv_tl[1]))
    art_s = np.zeros((H, W, 3), dtype=np.float32)
    for oy in (-0.25, 0.25):
        for ox in (-0.25, 0.25):
            art_s += sample_bilinear(art_map, np.clip(s + ox * ds_pix, 0, 1) * (tgt_w - 1),
                                     np.clip(t + oy * dt_pix, 0, 1) * (tgt_h - 1))
    art_s = np.clip(art_s * 0.25, 0.0, 1.0)
    # Soft border fade, then multiply onto the cloth: white paper leaves the cloth
    # unchanged, dark and coloured paint stays, and cloth folds show through the art.
    edge = np.minimum(np.minimum(s, 1 - s), np.minimum(t, 1 - t))
    fade = smoothstep(0.0, 0.012, edge) * inside.astype(np.float32) * art_strength
    fade = fade[..., None]
    rgb = rgb * (1.0 - fade + fade * art_s)

    out = np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8)
    out_path = os.path.join(out_dir, 'poncho.png')
    Image.fromarray(out, 'RGB').save(out_path)
    # QA previews
    qa = os.environ.get('QA_DIR')
    if qa:
        os.makedirs(qa, exist_ok=True)
        Image.fromarray(out, 'RGB').resize((1024, 1024), Image.LANCZOS).save(os.path.join(qa, 'poncho_atlas_preview.jpg'), quality=92)
        # quad outline preview
        prev = Image.fromarray(out, 'RGB').copy()
        from PIL import ImageDraw
        d = ImageDraw.Draw(prev)
        pts = [(uv_tl[0] * W, uv_tl[1] * H), (uv_tr[0] * W, uv_tr[1] * H),
               (uv_br[0] * W, uv_br[1] * H), (uv_bl[0] * W, uv_bl[1] * H), (uv_tl[0] * W, uv_tl[1] * H)]
        d.line(pts, fill=(255, 0, 160), width=5)
        prev.resize((1024, 1024), Image.LANCZOS).save(os.path.join(qa, 'poncho_quad_preview.jpg'), quality=90)
    info = {
        'art_size': [AW, AH], 'frame': [x0, y0, x1, y1], 'uv_tl': uv_tl, 'uv_tr': uv_tr,
        'uv_bl': uv_bl, 'uv_br': uv_br, 'atlas': [W, H]
    }
    print('wrote', out_path, info)
    return info


if __name__ == '__main__':
    if len(sys.argv) < 3:
        print('usage: make_poncho_texture.py <back-image> <out-dir>', file=sys.stderr)
        sys.exit(2)
    build(sys.argv[1], sys.argv[2])
