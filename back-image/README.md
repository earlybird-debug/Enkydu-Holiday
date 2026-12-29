# Enkydu Holliday - back-image kit

This folder changes the picture on the back of the Poncho Holliday without redoing the merge. The full guide is in [`../CHANGE_BACK_IMAGE.md`](../CHANGE_BACK_IMAGE.md).

The print is one cloth texture inside `pak14_dir.vpk`. The kit paints your picture into the plain white cloth atlas, compiles the poncho material, puts it into `pak14_dir.vpk`, checks the pak, and refreshes the preview images. `pak08_dir.vpk`, the model, `gameinfo.gi` and `video.txt` are not touched.

## What you need

1. **Enkydu Holliday installed** (the installer or the portable zip). The script changes the installed `...\Deadlock\game\citadel\addons\pak14_dir.vpk`.
2. **Python 3** with Pillow and numpy:

   ```
   py -3 -m pip install pillow numpy
   ```

3. **Source 2 Viewer CLI** (MIT): https://s2v.app/ -> Command line -> Windows x64 zip. Put `Source2Viewer-CLI.exe` in `Tools\` in this folder.
4. **Reduced CSDK 13** (Deadlock community SDK; unofficial, Windows only, no license; download it only from its community page): https://deadlockmodding.pages.dev/modding-tools/csdk-13. Unzip it, and put the `game` and `content` folders in `Tools\csdk\` in this folder, so this file exists: `Tools\csdk\game\bin\win64\resourcecompiler.exe`.

The kit folder then looks like this:

```
back-image\
  CHANGE_BACK_IMAGE.md        (or read it in the repo)
  README.md                   (this file)
  Change Back Image.cmd
  Back Image\back-image.png   (your picture)
  Swap\                       (scripts, base atlas, material, astro.glb)
  Tools\Source2Viewer-CLI.exe (you add this)
  Tools\csdk\game, Tools\csdk\content (you add these)
```

## Use

1. Close Deadlock.
2. Put your picture in `Back Image\` as `back-image.png` or `back-image.jpg` (`.jpeg` and `.webp` also work; PNG is used first).
3. Double-click `Change Back Image.cmd`. Wait about 35 seconds.
4. Start Deadlock.

Or pass a picture by path: `py -3 Swap\swap_image.py "D:\pics\new.png"`

It updates:

- `...\Deadlock\game\citadel\addons\pak14_dir.vpk` (the installed mod)
- `Documents\Deadlock Mods\Enkydu Holliday\Install\pak14_dir.vpk` if that folder exists, so `Repair After Update.cmd` keeps your picture
- `Previews\Back Preview.jpg`, `Front Preview.jpg`, `Back Zoom.jpg`, `Source Image.jpg`

## Options (environment variables)

| Variable | Use |
| --- | --- |
| `PONCHO_ADDONS_DIR` | Deadlock `addons` folder, if the script does not find it through Steam |
| `PONCHO_TOOLS_DIR` | folder that holds `Source2Viewer-CLI.exe` and `csdk` (default: `Tools` in this folder) |
| `PONCHO_S2V` | full path to `Source2Viewer-CLI.exe` |
| `PONCHO_CSDK` | CSDK folder that has `game` and `content` |
| `PONCHO_MODS_DIR` | your `Enkydu Holliday` mod folder (default: `Documents\Deadlock Mods\Enkydu Holliday`) |

## Notes

- Do not click the **Install** button again after a custom picture: it downloads the release pak with the default picture. Use `Repair After Update.cmd` to repair; the kit keeps `Install\pak14_dir.vpk` in step.
- If you run the installer again, run `Change Back Image.cmd` again after it.
- White and transparent parts of the picture show the cloth; colours and dark lines print. Plain white shows nothing.
- Plain white paper margins are cut off before the picture is placed.
- The `Full *.jpg` preview images are not rebuilt.
- Compile log: `Swap\logs\compile_material.log`.

## Credits and license

- `Swap\poncho_base.png`, `Swap\material\` and `Swap\astro.glb` come from the mods that Enkydu Holliday is built from: Poncho Holliday by VicooDi (GameBanana 740229), based on the Holliday Remodel by Kirill Senzu (GameBanana 656006), and Holliday White Recolor by zesi (GameBanana 702617). They stay under the authors' licenses (CC BY-NC-ND 4.0; ask the authors before reusing). See the main README for the full credits.
- Source 2 Viewer / ValveResourceFormat: MIT, https://s2v.app/
- Reduced CSDK 13: unofficial Deadlock community tool, no license.
- The kit scripts are free to use and share with this repository.
