# Change the back print picture later

You do not need to redo the merge to change the picture on the back. The print is painted into one texture (the poncho cloth picture) that is stored inside `pak14_dir.vpk`. Change that one texture and pack `pak14_dir.vpk` again. Nothing else changes:

- `pak08_dir.vpk` holds only the model (`astro.vmdl_c`). Leave it as it is.
- The model, rig, body materials, `gameinfo.gi` and `video.txt` stay as they are.
- The print is part of the cloth texture, so it moves with the cloth.

There are two ways:

| Way | Time | Needs |
| --- | --- | --- |
| 1. Helper script (`Change Back Image.cmd`) with the `back-image\` kit | about 35 s | kit from this repo, Python 3 with Pillow and numpy, two free tools |
| 2. By hand (image editor + 4 commands) | about 5 min | the kit files, the two free tools, a Command Prompt |

## What is in pak14

Inside `pak14_dir.vpk`, under `models/heroes_staging/astro/materials/`:

| File | What it is |
| --- | --- |
| `poncho_png_d653eae9.vtex_c` | The compiled cloth picture (an atlas, 2048 x 2048). The back print is part of it. |
| `holliday_poncho.vmat_c` | The compiled material. It points at the cloth picture and its helper textures. |
| `holliday_poncho_vmat_g_t*.vtex_c`, `poncho_alt_png_*.vtex_c` | Small helper textures. They do not change when only the picture changes. |

The cloth picture is built from a plain white base atlas (`poncho_base.png`, 2048 x 2048) with your picture placed in the back area. On the atlas:

- The print area is a slightly skewed quad with corners about (1473, 981), (556, 965), (594, 522) and (1511, 538) in pixels.
- A safe rectangle inside it: x 595 to 1473, y 545 to 960. Keep everything outside the print area plain cloth.
- The atlas has more pixels across than up and down: 0.68 m across the back is about 917 px, but 0.72 m high is only about 443 px. So a picture looks stretched about 2.2 times wider in the atlas than on the back.
- The print is centered at atlas pixel (1034, 752) and fits a 0.68 x 0.72 m frame on the back. The picture keeps its shape.

The picture is multiplied onto the cloth: white parts of the picture show the white cloth, dark and coloured parts print. Plain white paper margins are cut off first, and transparent areas count as white. A picture with real colour or dark lines shows best; a plain white picture shows nothing.

## Way 1: helper script with the kit (fast)

The kit is in this repo in the folder [`back-image/`](back-image/). Download it: on GitHub click the green **Code** button, then **Download ZIP**, and unzip it (or clone the repo). The folder `back-image\` holds:

| Path | What it is |
| --- | --- |
| `Change Back Image.cmd` | Launcher: runs `py -3 "Swap\swap_image.py"` |
| `Swap\swap_image.py` | Main script: make the atlas, compile, repack, copy, make previews |
| `Swap\make_poncho_texture.py` | Paints the picture into the plain white base atlas |
| `Swap\poncho_base.png` | Plain white cloth atlas (2048 x 2048, no print, no runes) |
| `Swap\material\` | `holliday_poncho.vmat` and 5 helper pictures, used by the compiler |
| `Swap\astro.glb`, `Swap\render_glb.py`, `Swap\preview_poncho.py` | Make the preview images |
| `Back Image\` | Put your picture here |
| `Tools\` | Put the two free tools here (setup below) |

Setup (once):

1. **Install Enkydu Holliday first** (the Install button in the README). The script changes the installed `addons\pak14_dir.vpk` and needs the merged pak.
2. **Python 3** with Pillow and numpy: https://www.python.org/downloads/ then run:

   ```
   py -3 -m pip install pillow numpy
   ```

3. **Source 2 Viewer CLI** (MIT): go to https://s2v.app/ and use the **Command line** link for **Windows x64** (zip). Put `Source2Viewer-CLI.exe` in `back-image\Tools\`.
4. **Reduced CSDK 13** (Deadlock community SDK; unofficial, Windows only, no license; download it only from its community page): https://deadlockmodding.pages.dev/modding-tools/csdk-13. Unzip it. Copy the `game` and `content` folders from `Reduced_CSDK_13` into `back-image\Tools\csdk\`. Check that this file exists: `back-image\Tools\csdk\game\bin\win64\resourcecompiler.exe`.

On the author's PC the kit files are already in `Documents\Deadlock Mods\Enkydu Holliday\` (`Swap`, `Tools`, `Back Image`, `Change Back Image.cmd`), so nothing needs to be downloaded there.

Then, each time you change the picture:

1. Close Deadlock.
2. Put the new picture in `Back Image\`: `back-image.png`, `back-image.jpg`, `back-image.jpeg` or `back-image.webp` (the PNG is used first if two exist). Any size or shape works.
3. Double-click `Change Back Image.cmd`. Wait about 35 seconds. The script says if Deadlock is still open.
4. Start Deadlock.

You can also pass any picture by path:

```
py -3 Swap\swap_image.py "D:\pics\new.png"
```

What the script does:

1. Paints the picture into the plain white atlas (trims white margins, keeps the shape, fades the edge, prints in colour).
2. Compiles `holliday_poncho.vmat` and the new texture with the CSDK `resourcecompiler.exe` (about 7 seconds).
3. Extracts the installed `pak14_dir.vpk`, swaps the compiled poncho files, packs it again and runs VPK verification.
4. Copies the new pak to the game `addons\` folder, and to `Install\pak14_dir.vpk` when that copy exists: in the kit folder, and in `Documents\Deadlock Mods\Enkydu Holliday\`. So `Repair After Update.cmd` keeps the new picture.
5. Makes new preview images in `Previews\`: `Back Preview.jpg`, `Front Preview.jpg`, `Back Zoom.jpg`, `Source Image.jpg`.

`pak08_dir.vpk`, `gameinfo.gi` and `video.txt` are not touched.

Needs: Python 3 with Pillow and numpy, and the two tools in `Tools\` (see setup). If Deadlock is in another Steam library and is not found, set `PONCHO_ADDONS_DIR` to that `addons` folder before you run the script. Other settings: `PONCHO_TOOLS_DIR`, `PONCHO_S2V`, `PONCHO_CSDK`, `PONCHO_MODS_DIR` (see `back-image\README.md`).

Notes:

- The `Full *.jpg` preview images are not rebuilt.
- Do not click the **Install** button again after a custom picture. It downloads the release pak with the default picture and replaces yours. To repair, run `Repair After Update.cmd`; it copies `Install\pak14_dir.vpk`, and the script keeps that file in step with your picture.
- If you run the installer again later, run `Change Back Image.cmd` again after it.

## Way 2: by hand (no script)

You need the kit files and the two tools (same as Way 1, setup steps 3 and 4):

- `back-image\Swap\poncho_base.png` (the plain base atlas, 2048 x 2048) and `back-image\Swap\material\` (`holliday_poncho.vmat` and 5 helper pictures).
- `Source2Viewer-CLI.exe` (https://s2v.app/).
- Reduced CSDK 13 (https://deadlockmodding.pages.dev/modding-tools/csdk-13), unpacked to a short path with no spaces, for example `C:\Reduced_CSDK_13`.
- Close Deadlock.

Use paths without spaces for the SDK, the kit and the work folder.

Step 1: make the new atlas.

1. Open `poncho_base.png` in an image editor.
2. Stretch your picture about 2.2 times wider (the atlas has about 2.2 times more pixels across than up and down), scale it to fit within about 870 x 415 px, and center it at pixel (1034, 752).
3. Keep the atlas at 2048 x 2048, leave everything outside the print area plain cloth, and save it as `poncho.png`.

Step 2: put the kit and tools in one place. In this example, `C:\Tools\back-image-kit` holds `material\` (copied from `back-image\Swap\material\`) and your new `poncho.png`.

Step 3: open Command Prompt and run these commands. Set the paths at the top to your own folders.

```
set "CSDK=C:\Reduced_CSDK_13"
set "S2V=C:\Tools\Source2Viewer-CLI.exe"
set "KIT=C:\Tools\back-image-kit"
set "ADDONS=C:\Program Files (x86)\Steam\steamapps\common\Deadlock\game\citadel\addons"
set "INSTALL=C:\Tools\back-image-kit"
set "PAK14=%ADDONS%\pak14_dir.vpk"
set "WORK=%TEMP%\poncho_build"
set "ADDON=poncho_swap"

rmdir /s /q "%WORK%" 2>nul
mkdir "%WORK%" 2>nul
echo [1/4] compile material and texture
if exist "%CSDK%\content\citadel_addons\%ADDON%" rmdir /s /q "%CSDK%\content\citadel_addons\%ADDON%"
if exist "%CSDK%\game\citadel_addons\%ADDON%" rmdir /s /q "%CSDK%\game\citadel_addons\%ADDON%"
mkdir "%CSDK%\content\citadel_addons\%ADDON%\models\heroes_staging\astro\materials"
mkdir "%CSDK%\content\citadel_addons\%ADDON%\materials\default"
xcopy /y /q "%KIT%\material\*" "%CSDK%\content\citadel_addons\%ADDON%\models\heroes_staging\astro\materials\"
copy /y "%KIT%\poncho.png" "%CSDK%\content\citadel_addons\%ADDON%\models\heroes_staging\astro\materials\poncho.png" >nul
for %%f in (default_ao default_mask default_color default_normal default_black_mask) do copy /y "%CSDK%\content\core\materials\default\%%f.tga" "%CSDK%\content\citadel_addons\%ADDON%\materials\default\" >nul
echo %CSDK%\content\citadel_addons\%ADDON%\models\heroes_staging\astro\materials\holliday_poncho.vmat>"%WORK%\matlist.txt"
"%CSDK%\game\bin\win64\resourcecompiler.exe" -filelist "%WORK%\matlist.txt" -game "%CSDK%\game\citadel" -f > "%WORK%\compile.log" 2>&1
findstr /c:"OK:" "%WORK%\compile.log" || (echo COMPILE FAILED - see %WORK%\compile.log & exit /b 1)

echo [2/4] extract pak14 and swap in the new poncho files
"%S2V%" -i "%PAK14%" -o "%WORK%\stage" -q > "%WORK%\extract.log" 2>&1 || (type "%WORK%\extract.log" & exit /b 1)
del /q "%WORK%\stage\models\heroes_staging\astro\materials\holliday_poncho*" 2>nul
del /q "%WORK%\stage\models\heroes_staging\astro\materials\poncho_png_*.vtex_c" 2>nul
del /q "%WORK%\stage\models\heroes_staging\astro\materials\poncho_jpg_*.vtex_c" 2>nul
xcopy /y /s /q /e "%CSDK%\game\citadel_addons\%ADDON%\*" "%WORK%\stage\"

echo [3/4] pack and verify
mkdir "%WORK%\out" 2>nul
"%S2V%" -i "%WORK%\stage" --vpk_create "%WORK%\out\pak14_dir.vpk" -q > "%WORK%\pack.log" 2>&1 || (type "%WORK%\pack.log" & exit /b 1)
"%S2V%" -i "%WORK%\out\pak14_dir.vpk" --vpk_verify > "%WORK%\verify.log" 2>&1
findstr /c:"Verified the package" "%WORK%\verify.log" || (type "%WORK%\verify.log" & exit /b 1)

echo [4/4] copy to the game and the mod folder
copy /y "%WORK%\out\pak14_dir.vpk" "%ADDONS%\pak14_dir.vpk" >nul || exit /b 1
copy /y "%WORK%\out\pak14_dir.vpk" "%INSTALL%\pak14_dir.vpk" >nul || exit /b 1
rmdir /s /q "%CSDK%\content\citadel_addons\%ADDON%" 2>nul
rmdir /s /q "%CSDK%\game\citadel_addons\%ADDON%" 2>nul
echo Done. Start Deadlock.
```

Notes on the commands:

- `%PAK14%` is the current merged pak. Use the installed one in `addons\`, or a copy of `pak14_dir.vpk` from the release.
- `%INSTALL%` is the folder with the `pak14_dir.vpk` that `Repair After Update.cmd` copies from: `Documents\Deadlock Mods\Enkydu Holliday\Install`. Set `INSTALL` to that folder, or skip the last `copy` line if you do not use the repair tool.
- The compile log must contain `OK:` (for example `OK: 11 compiled, 0 failed, 0 skipped`).
- The verify step must print `Verified the package.`
- These commands were tested on 2026-12-29: the whole block takes about 13 seconds, and the new pak has the same 337 files as the old one.

## Common problems

- **Deadlock is running / file is locked:** close Deadlock completely (and any mod manager), then run again.
- **"Reduced CSDK 13 was not found":** put the `game` and `content` folders in `back-image\Tools\csdk\` so `Tools\csdk\game\bin\win64\resourcecompiler.exe` exists.
- **"Missing tool: ...Source2Viewer-CLI.exe":** put `Source2Viewer-CLI.exe` in `back-image\Tools\`.
- **"Installed pak14 is not the merged Poncho Holliday build":** the `pak14_dir.vpk` in `addons\` is not this mod's pak. Run the installer again, then run the script.
- **Compile failed (by hand):** open `%WORK%\compile.log` and look for `ERROR`. Check that all 6 files are in `material\` and that `poncho.png` is in the kit folder.
- **The print looks weak or missing:** white and transparent parts of the picture show the cloth. Use a picture with colour or dark lines, or check that the whole picture is inside the print area.
- **I want the release picture back:** run `Install.cmd` again (it downloads the release `pak14_dir.vpk`), or copy `pak14_dir.vpk` from the release page into `addons\` and `Install\`.

## The kit: size and limits

- **In this repo:** 5 Python files (about 30 KB) and the support files (about 12 MB: `poncho_base.png` 1.5 MB, `material\` 7.4 MB, `astro.glb` 3.0 MB). This fits in git.
- **Not in this repo:** the two tools. Source 2 Viewer CLI is MIT (145 MB unpacked, https://s2v.app/). Reduced CSDK 13 is an unofficial community tool with no license, Windows only (284 MB unpacked, https://deadlockmodding.pages.dev/modding-tools/csdk-13). You download them once.
- **Licenses:** Source 2 Viewer is MIT. The CSDK is an unofficial community tool with no license. The base atlas, material files and `astro.glb` come from the two credited GameBanana mods, so the same credits and permission note as the pak apply.
- **Limits:** Windows only (the CSDK compiler). It changes only `pak14_dir.vpk`; `pak08_dir.vpk` and the settings stay as they are.
