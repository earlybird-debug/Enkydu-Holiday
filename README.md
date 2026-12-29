# Enkydu Holliday

Plain white **Holliday** with the **Poncho Holliday** model, a colored print on the back, working cloth physics and a sharp back image, for **Deadlock**.

[![Install Enkydu Holliday](https://img.shields.io/badge/Install-Enkydu%20Holliday-2ea043?style=for-the-badge&logo=windows&logoColor=white)](https://github.com/earlybird-debug/Enkydu-Holiday/releases/latest/download/Install.cmd)

**One click install:** close Deadlock, run the downloaded `Install.cmd`, then start the game.

## Preview

<table>
<tr>
<td><img src="previews/full-front.jpg" alt="Full front"></td>
<td><img src="previews/full-back.jpg" alt="Full back"></td>
</tr>
<tr>
<td><img src="previews/full-side.jpg" alt="Full side"></td>
<td><img src="previews/full-back-three-quarter.jpg" alt="Full back three-quarter"></td>
</tr>
</table>

<img src="previews/back-zoom.jpg" alt="Back print zoom" width="420"> <img src="previews/back-preview.jpg" alt="Poncho back with print" width="420">

<img src="previews/front-preview.jpg" alt="Poncho front" width="420"> <img src="previews/source-image.jpg" alt="Source back image" width="420">

The preview images are flat software renders of the game textures (no game lighting). In game the cloth moves and the print follows the cloth.

## What this mod is

- **White Holliday theme** (Holliday White Recolor by zesi, [GameBanana mod 702617](https://gamebanana.com/mods/702617)): white body, hair, head, gun, cards, UI, lasso, smoke and particles stay white.
- **Poncho Holliday model** ([GameBanana mod 740229](https://gamebanana.com/mods/740229) by VicooDi, based on the Holliday Remodel by Kirill Senzu) merged into the White Holliday pak: poncho model, rig, clips, attachment model and hero UI graph.
- **Plain white cloth:** the poncho is plain white/silver cloth with its darkened trim. The old rune pattern is gone.
- **Back print:** a color image printed on the back of the poncho (about 0.68 x 0.63 m), painted into the cloth texture so it moves with the cloth.
- **Cloth physics:** the poncho flows when you move, and your arm and body no longer pass through it.

## Install

1. **Close Deadlock.**
2. Click the **Install** button at the top. Your browser downloads `Install.cmd` from the latest release.
3. Run `Install.cmd`.

> **Windows SmartScreen:** the file came from the internet, so Windows may show *"Windows protected your PC"*. Click **More info**, then **Run anyway**. The installer is a plain PowerShell script; you can read every line in [`install/install.ps1`](install/install.ps1).

The installer downloads about **435 MB**, checks the file sizes and SHA-256 hashes, finds Deadlock through Steam, installs the files, and saves your original files so you can uninstall.

If the **Install** button download does not work, download `Install.cmd` from the [latest release](https://github.com/earlybird-debug/Enkydu-Holiday/releases/latest) page instead.

## What the installer does

It installs these files into `...\Steam\steamapps\common\Deadlock\game\citadel\addons\`:

| File | What it is |
| --- | --- |
| `pak14_dir.vpk` | White Holliday merged with Poncho Holliday and the back print |
| `pak08_dir.vpk` | One-file pak with the same Poncho model (a lower pak with the old model would hide the poncho in matches) |

It keeps your other addon files untouched and changes only these settings:

| File | Setting | Value |
| --- | --- | --- |
| `game\citadel\gameinfo.gi` | `cloth_update` | `true` |
| `game\citadel\gameinfo.gi` | `r_texturefilteringquality` | `4` (8x anisotropic) |
| `game\citadel\gameinfo.gi` | `r_texture_budget_threshold` | `0.9` |
| `game\citadel\gameinfo.gi` | `r_texture_stream_mip_bias` (added if missing) | `0` |
| `game\citadel\gameinfo.gi` | `Game citadel/addons` in `SearchPaths` | added if missing |
| `Steam\userdata\<account>\1422450\local\cfg\video.txt` | `setting.r_texture_stream_mip_bias` | `0` (Texture quality: High) |

The rest of `gameinfo.gi` (including a CompLock config) is kept.

The tools and backups go to `Documents\Deadlock Mods\Enkydu Holliday\`:

- `Repair After Update.cmd` and `repair-enkydu-holiday.ps1`: repair tool (see below).
- `Uninstall Enkydu Holliday.cmd` and `uninstall.ps1`: uninstall tool.
- `Backups\install-originals\`: copies of the files that were in your game before the install.
- `Repair Backups\<date-time>\`: old files that a repair run replaced.

## CompLock and the cloth bug

**If you use CompLock (deadlockconfig.com), this mod works with it.** The repair tool handles the conflicts this mod had with CompLock:

- **Stiff poncho, arm and body clipping through the cloth.** CompLock's `gameinfo.gi` sets `"cloth_update" "false"`. That freezes the poncho's cloth bones: the poncho stays stiff, your arm goes through it, and when you crouch your body passes through it. `cloth_update` is a developer-only setting that only works from `gameinfo.gi`. This mod sets it to `true`.
  `cloth_update` is global, not per skin. CompLock's No Cloth pak still removes coats, capes and skirts from the 17 stock heroes. The poncho (in `pak14`) simulates. Other custom cloth skins can also simulate while cloth is on. The game cannot enable cloth for one skin only.
- **Blurry back image.** Three low-quality texture settings crushed the print: `video.txt` used mip bias `4` (the game's *Low* setting is 2), CompLock used bilinear filtering (`0`) and a `0.7` texture memory budget. The mod sets Texture quality High, 8x anisotropic filtering and a `0.9` texture budget.

The texture settings can cost a little FPS and VRAM. If you need more speed, lower **Texture quality** in the game's video menu; if the image gets blurry again, raise it. The other CompLock settings are not changed.

## After a game update or CompLock reinstall

A Deadlock update, Steam "Verify integrity of game files", or a CompLock install/update can reset `gameinfo.gi`, `video.txt` or the addon files.

1. Close Deadlock.
2. Open `Documents\Deadlock Mods\Enkydu Holliday\` and double-click **`Repair After Update.cmd`**.

The repair tool checks each item and changes only what differs:

- Puts `pak14_dir.vpk` and `pak08_dir.vpk` back if they are missing or changed.
- Sets the `gameinfo.gi` values again, on a CompLock `gameinfo.gi` or on a stock one, and keeps the rest of the file.
- Sets `video.txt` back to Texture quality High.
- Saves every file it replaces in `Repair Backups\<date-time>\`.

You can also click the **Install** button again; it does the same repair.

## Uninstall

Close Deadlock, open `Documents\Deadlock Mods\Enkydu Holliday\`, and double-click **`Uninstall Enkydu Holliday.cmd`**.

- It removes `pak14_dir.vpk` and `pak08_dir.vpk` from the addons folder, or puts your earlier files back if you had files with those names.
- It puts your original `gameinfo.gi` and `video.txt` back if they did not change since the install.
- If a game update or CompLock changed `gameinfo.gi` after the install, it leaves the file alone and prints the lines to remove by hand.

You can then delete the `Enkydu Holliday` folder.

## Change the back print later

The print is one texture inside `pak14_dir.vpk`, so you can change the picture without redoing the merge: `pak08_dir.vpk`, the model, `gameinfo.gi` and `video.txt` stay as they are.

The back-image kit is in this repo in [`back-image/`](back-image/): 5 small Python scripts plus the plain white cloth atlas, the poncho material files and the preview model (about 12 MB). It needs Python 3 with Pillow and numpy, and two free tools you download once: Source 2 Viewer CLI (https://s2v.app/) and Reduced CSDK 13 (https://deadlockmodding.pages.dev/modding-tools/csdk-13).

Then put a picture in `Back Image\`, run `Change Back Image.cmd`, and wait about 35 seconds. See **[CHANGE_BACK_IMAGE.md](CHANGE_BACK_IMAGE.md)** for the setup steps, the by-hand route and notes.

## Manual install (no script)

Download the portable archive [Enkydu-Holliday-v1.0.0.zip](https://github.com/earlybird-debug/Enkydu-Holiday/releases/latest/download/Enkydu-Holliday-v1.0.0.zip) from the latest release and unzip it to `Documents\Deadlock Mods\Enkydu Holliday\`. Then double-click `Repair After Update.cmd` inside that folder. It copies the paks into the game and sets the `gameinfo.gi` and `video.txt` values.

A manual install does not save your original files, so the uninstall tool can only remove the mod paks in that case.

## Files in this repo

| Path | What it is |
| --- | --- |
| `install/Install.cmd` | The one-click launcher (same file as the release asset) |
| `install/install.ps1` | The installer (downloads the paks, backs up originals, runs the repair tool) |
| `install/repair-enkydu-holiday.ps1` | Repair tool: restores the paks and sets the `gameinfo.gi` / `video.txt` values |
| `install/Repair After Update.cmd` | Launcher for the repair tool |
| `install/uninstall.ps1` | Uninstall tool |
| `install/Uninstall Enkydu Holliday.cmd` | Launcher for the uninstall tool |
| `install/README-local.txt` | Short readme copied into your `Enkydu Holliday` folder |
| `CHANGE_BACK_IMAGE.md` | How to change the back print picture later (helper script or by hand) |
| `back-image/` | Back-image kit: scripts, plain white cloth atlas, poncho material files, preview model, launcher |
| `previews/` | Preview images |
| `docs/` | Source of the install page: https://earlybird-debug.github.io/Enkydu-Holiday/ |

The two pak files are in the [releases](https://github.com/earlybird-debug/Enkydu-Holiday/releases/latest) (GitHub does not allow files over 100 MB in the repo itself).

## Troubleshooting

- **The download is blocked or does not start.** Download `Install.cmd` from the [latest release](https://github.com/earlybird-debug/Enkydu-Holiday/releases/latest) page, or use the portable zip.
- **"Cannot write to ..."** Close Deadlock completely. If it still fails, right-click `Install.cmd` and click **Run as administrator**.
- **Deadlock was not found.** If Deadlock is in a custom Steam library, open a Command Prompt in the folder with `Install.cmd` and run:
  `Install.cmd -GameDir "D:\SteamLibrary\steamapps\common\Deadlock\game"`
- **"Deadlock is running"** Close the game completely (check Task Manager) and run the tool again.
- **Another mod uses `pak14` or `pak08`.** This mod needs both addon slots. Remove the other mod that uses them, or the mod whose number is lower will win in matches.
- **The game broke after a game update.** Run `Repair After Update.cmd`. If it still fails, in Steam right-click Deadlock, open **Properties > Installed Files > Verify integrity of game files**, start Deadlock once, close it, and run `Repair After Update.cmd` again.
- **I do not have CompLock.** The mod works without it. The repair tool adds the missing values to your stock `gameinfo.gi`.

## Credits

- **Poncho Holliday** model (poncho model, rig, clips, attachment model, hero UI graph): [GameBanana mod 740229](https://gamebanana.com/mods/740229) by **VicooDi**, based on the **Holliday Remodel** by **Kirill Senzu** ([GameBanana mod 656006](https://gamebanana.com/mods/656006)).
- **Holliday White Recolor** (white body, hair, head, gun, cards, UI, lasso, smoke, particles): [GameBanana mod 702617](https://gamebanana.com/mods/702617) by **zesi**, based on the Holliday Remodel by Kirill Senzu; camera fix by **trapplus**.
- **Enkydu Holliday** (this merge): plain white cloth with the rune pattern removed, the back print and the pak merge, by earlybird-debug.
- **Tools:** Source 2 Viewer / ValveResourceFormat (MIT, https://s2v.app) and the Deadlock community SDK (Reduced CSDK 13).
- Deadlock is a Valve game. This is a fan-made mod, not affiliated with Valve or the authors above.

**Credits and permission:** both GameBanana mods above are published under CC BY-NC-ND 4.0, and both pages mark reuse in another mod as "ask first". If you are one of the authors and want this release changed or removed, open an issue on this repository.

**Do not reupload the pak files as your own.** If you repost this mod, link to this repository and keep the credits.

## License

This repository's scripts and text are free to use and share with this repository. No new license is granted for the pak contents (`pak14_dir.vpk`, `pak08_dir.vpk`) or the kit art files (`back-image/Swap/poncho_base.png`, `back-image/Swap/material/`, `back-image/Swap/astro.glb`): they come from the two GameBanana mods above and stay under their authors' licenses (CC BY-NC-ND 4.0, no commercial use, ask the authors before reusing).
