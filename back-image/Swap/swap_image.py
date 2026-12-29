"""Rebuild the Poncho Holliday back image in the installed pak14 and refresh previews.

Part of the Enkydu Holliday back-image kit.

Run from "Change Back Image.cmd", or:  py -3 Swap/swap_image.py [image-path]

Default image: Back Image/back-image.png if present, else back-image.jpg/.jpeg/.webp.
Env overrides (optional):
  PONCHO_ADDONS_DIR  Deadlock addons folder (default: found through Steam)
  PONCHO_TOOLS_DIR   folder with Source2Viewer-CLI.exe and csdk (default: Tools next to Swap)
  PONCHO_S2V         full path to Source2Viewer-CLI.exe
  PONCHO_CSDK        folder with game\\bin\\win64\\resourcecompiler.exe
  PONCHO_MODS_DIR    your "Enkydu Holliday" mod folder (default: Documents\\Deadlock Mods\\Enkydu Holliday)
Requires: Python 3 with Pillow and numpy (py -3 -m pip install pillow numpy).
"""
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SWAP = Path(__file__).resolve().parent
sys.path.insert(0, str(SWAP))

from poncho_common import addons_dir, mod_install_paks, replace_copy, require_writable

CSDK_URL = "https://deadlockmodding.pages.dev/modding-tools/csdk-13"
S2V_URL = "https://s2v.app/"


def find_image():
    if len(sys.argv) > 1:
        p = Path(sys.argv[1])
        if not p.is_file():
            raise SystemExit(f"Image not found: {p}")
        return p
    for name in ("back-image.png", "back-image.jpg", "back-image.jpeg", "back-image.webp"):
        p = ROOT / "Back Image" / name
        if p.is_file():
            return p
    raise SystemExit("No image found. Put back-image.png or back-image.jpg in the 'Back Image' folder, or pass an image path.")


def find_csdk(tools):
    cands = []
    if os.environ.get("PONCHO_CSDK"):
        cands.append(Path(os.environ["PONCHO_CSDK"]))
    cands += [tools / "csdk", tools / "Reduced_CSDK_13", tools / "csdk" / "Reduced_CSDK_13"]
    for c in cands:
        if (c / "game" / "bin" / "win64" / "resourcecompiler.exe").is_file():
            return c
    raise SystemExit(
        "Reduced CSDK 13 was not found.\n"
        f"Download it from {CSDK_URL} and unzip it. Put the 'game' and 'content' folders in\n"
        f"  {tools / 'csdk'}\n"
        f"so that {tools / 'csdk' / 'game' / 'bin' / 'win64' / 'resourcecompiler.exe'} exists.\n"
        "Or set PONCHO_CSDK to the folder that has game and content."
    )


def run(cmd, log_path=None):
    print(">", " ".join(str(c) for c in cmd))
    res = subprocess.run([str(c) for c in cmd], text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if log_path:
        Path(log_path).write_text(res.stdout, encoding="utf-8", errors="replace")
    if res.returncode != 0:
        lines = [ln for ln in res.stdout.splitlines() if ("ERROR" in ln or "FATAL" in ln or "OK:" in ln or "Unable" in ln)]
        tail = "\n".join(lines[-12:] or res.stdout.splitlines()[-25:])
        raise SystemExit(f"Command failed (exit {res.returncode}):\n{tail}")
    return res.stdout


def main():
    image = find_image()
    addons = addons_dir()
    installed_pak = addons / "pak14_dir.vpk"
    if not installed_pak.is_file():
        raise SystemExit(f"Installed pak14 not found: {installed_pak}\nInstall Enkydu Holliday first, or set PONCHO_ADDONS_DIR to your Deadlock addons folder.")
    tools = Path(os.environ.get("PONCHO_TOOLS_DIR", ROOT / "Tools"))
    s2v = Path(os.environ.get("PONCHO_S2V", tools / "Source2Viewer-CLI.exe"))
    if not s2v.is_file():
        raise SystemExit(f"Missing tool: {s2v}\nDownload Source 2 Viewer CLI from {S2V_URL} and put Source2Viewer-CLI.exe in {tools} (or set PONCHO_S2V).")
    csdk = find_csdk(tools)
    rcomp = csdk / "game" / "bin" / "win64" / "resourcecompiler.exe"
    if not rcomp.is_file():
        raise SystemExit(f"Missing tool: {rcomp}")
    # Fail early if Deadlock or a mod manager holds the pak open.
    require_writable(installed_pak, "Close Deadlock (and any mod manager) and try again.")
    try:
        import numpy as np
        from PIL import Image  # noqa: F401
    except Exception as exc:
        raise SystemExit("Python needs Pillow and numpy. Run: py -3 -m pip install pillow numpy\n" + str(exc))

    import make_poncho_texture
    import preview_poncho
    from render_glb import GLB, render_scene, load_tex

    log_dir = SWAP / "logs"
    log_dir.mkdir(parents=True, exist_ok=True)
    tmp = Path(tempfile.mkdtemp(prefix="poncho_swap_"))
    addon_name = "poncho_swap"
    c_content = csdk / "content" / "citadel_addons" / addon_name
    c_game = csdk / "game" / "citadel_addons" / addon_name
    try:
        # 1. Compose the new white poncho atlas from the original base atlas + new image.
        print(f"[1/5] Compose poncho atlas from {image.name} ({image})")
        tex_dir = tmp / "tex"
        info = make_poncho_texture.build(str(image), str(tex_dir), str(SWAP / "poncho_base.png"))

        # 2. Compile holliday_poncho.vmat + its textures with the bundled compiler kit.
        print("[2/5] Compile poncho material and texture")
        for d in (c_content, c_game):
            if d.exists():
                shutil.rmtree(d)
        mstage = c_content / "models" / "heroes_staging" / "astro" / "materials"
        mstage.mkdir(parents=True)
        mat_src = SWAP / "material"
        for f in mat_src.iterdir():
            if f.is_file():
                shutil.copy2(f, mstage / f.name)
        shutil.copy2(tex_dir / "poncho.png", mstage / "poncho.png")
        dstage = c_content / "materials" / "default"
        dstage.mkdir(parents=True)
        for n in ("default_ao.tga", "default_mask.tga", "default_color.tga", "default_normal.tga", "default_black_mask.tga"):
            src = csdk / "content" / "core" / "materials" / "default" / n
            if src.is_file():
                shutil.copy2(src, dstage / n)
        mat = mstage / "holliday_poncho.vmat"
        filelist = tmp / "matlist.txt"
        filelist.write_bytes((str(mat.resolve()) + "\r\n").encode("utf-8"))
        out = run([rcomp, "-filelist", filelist, "-game", csdk / "game" / "citadel", "-f"],
                  log_path=log_dir / "compile_material.log")
        if "OK:" not in out:
            raise SystemExit("Material compiler did not report OK. See Swap/logs/compile_material.log")
        compiled = tmp / "compiled"
        compiled_marker = c_game / "models" / "heroes_staging" / "astro" / "materials" / "holliday_poncho.vmat_c"
        if not compiled_marker.is_file():
            raise SystemExit("Compiled holliday_poncho.vmat_c was not produced.")
        for f in c_game.rglob("*_c"):
            if f.is_file():
                dest = compiled / f.relative_to(c_game)
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(f, dest)
        for d in (c_content, c_game):
            shutil.rmtree(d, ignore_errors=True)

        # 3. Extract current merged pak14, swap poncho outputs, repack.
        print("[3/5] Update pak14_dir.vpk")
        stage = tmp / "stage14"
        run([s2v, "-i", installed_pak, "-o", stage, "-q"])
        astro = stage / "models" / "heroes_staging" / "astro"
        mats = astro / "materials"
        needed = [astro / "astro.vmdl_c", mats / "holiday_new_upperbody.vmat_c",
                  mats / "holiday_new_lowerbody.vmat_c", mats / "holiday_hair.vmat_c",
                  mats / "new_head.vmat_c", mats / "holliday_poncho.vmat_c"]
        missing = [p for p in needed if not p.is_file()]
        if missing:
            raise SystemExit("Installed pak14 is not the merged Poncho Holliday build. Missing: "
                             + ", ".join(str(p.relative_to(stage)) for p in missing)
                             + "\nRun the Enkydu Holliday installer again, then run this script.")
        for pat in ("holliday_poncho*", "poncho_png_*.vtex_c", "poncho_jpg_*.vtex_c"):
            for old in mats.glob(pat):
                if old.is_file():
                    old.unlink()
        shutil.copytree(compiled, stage, dirs_exist_ok=True)
        new_pak = tmp / "pak14_dir.vpk"
        run([s2v, "-i", stage, "--vpk_create", new_pak, "-q"])
        verify = run([s2v, "-i", new_pak, "--vpk_verify"])
        if "Verified the package" not in verify:
            raise SystemExit("New pak14 failed VPK verification. Installed pak was not changed.")
        listing = run([s2v, "-i", new_pak, "--vpk_list"])
        if "holliday_poncho.vmat_c" not in listing or "astro_nnew.vmdl_c" not in listing:
            raise SystemExit("New pak14 is missing expected Poncho files. Installed pak was not changed.")

        # 4. Install atomically (temp name in addons folder is not a valid pak name).
        print("[4/5] Install new pak14 and update the Install copies")
        replace_copy(new_pak, installed_pak, ".swap_tmp")
        print("  updated", installed_pak)
        synced = 0
        for copy_path in mod_install_paks():
            if copy_path.resolve() == installed_pak.resolve():
                continue
            replace_copy(new_pak, copy_path, ".swap_tmp")
            print("  updated", copy_path)
            synced += 1
        if synced == 0:
            print("  no Install\\pak14_dir.vpk copy found (not needed if you only use the installed pak)")

        # 5. Refresh poncho previews.
        print("[5/5] Render previews")
        prev_dir = ROOT / "Previews"
        prev_dir.mkdir(exist_ok=True)
        preview_poncho.render(str(tex_dir / "poncho.png"), str(SWAP / "astro.glb"),
                              str(prev_dir / "Back Preview.jpg"), str(prev_dir / "Front Preview.jpg"))
        g = GLB(str(SWAP / "astro.glb"))
        pos, uv, nor, idx = g.prim(5)
        tex = load_tex(str(tex_dir / "poncho.png"), 2048)
        zoom, _ = render_scene([{"pos": pos, "uv": uv, "nor": nor, "idx": idx, "tex": tex}],
                               view="back", size=900, center=(0.0, 1.50), extent=(0.47, 0.47), bg=0.06)
        Image.fromarray((np.clip(zoom, 0, 1) * 255).astype(np.uint8)).save(
            prev_dir / "Back Zoom.jpg", quality=92)
        try:
            src_prev = Image.open(image)
            if src_prev.mode in ("RGBA", "LA") or (src_prev.mode == "P" and "transparency" in src_prev.info):
                rgba = src_prev.convert("RGBA")
                src_prev = Image.alpha_composite(Image.new("RGBA", rgba.size, (255, 255, 255, 255)), rgba)
            src_prev.convert("RGB").save(prev_dir / "Source Image.jpg", quality=92)
        except Exception:
            pass
        print("Done. New image is active in Deadlock.")
        print("Previews are in:", prev_dir)
        print("Frame used:", info["frame"], "atlas:", info["atlas"])
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
        shutil.rmtree(c_content, ignore_errors=True)
        shutil.rmtree(c_game, ignore_errors=True)


if __name__ == "__main__":
    main()
