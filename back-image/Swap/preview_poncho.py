"""Render the poncho (primitive 5 of astro.glb) with an atlas texture, front and back."""
import os
import sys
import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
try:
    from render_glb import GLB, render_scene, load_tex
except Exception as exc:  # pragma: no cover
    GLB = None
    _import_error = exc


def render(atlas_path, glb_path, back_jpg, front_jpg):
    if GLB is None:
        raise RuntimeError(f"Could not import render_glb: {_import_error}")
    g = GLB(glb_path)
    pos, uv, nor, idx = g.prim(5)
    tex = load_tex(atlas_path, 2048)
    prim = {"pos": pos, "uv": uv, "nor": nor, "idx": idx, "tex": tex}
    # Fit the poncho bounds, with a little margin.
    xs = pos[:, 0]; ys = pos[:, 1]
    cx = 0.045; cy = 1.48; ex = 0.92; ey = 0.55
    back, _ = render_scene([prim], view="back", size=800, center=(cx, cy), extent=(ex, ey), bg=0.06)
    front, _ = render_scene([prim], view="front", size=800, center=(cx, cy), extent=(ex, ey), bg=0.06)
    Image.fromarray((np.clip(back, 0, 1) * 255).astype(np.uint8)).save(back_jpg, quality=92)
    Image.fromarray((np.clip(front, 0, 1) * 255).astype(np.uint8)).save(front_jpg, quality=92)


if __name__ == "__main__":
    if len(sys.argv) != 5:
        print("usage: preview_poncho.py <atlas.png> <astro.glb> <back.jpg> <front.jpg>", file=sys.stderr)
        sys.exit(2)
    render(*sys.argv[1:5])
    print("wrote", sys.argv[3], "and", sys.argv[4])
