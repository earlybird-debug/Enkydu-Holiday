# Enkydu Holliday v1.0.0

Plain white Holliday with the Poncho Holliday model, a colored back print, working cloth physics and a sharp back image, for **Deadlock**.

## Install (one click)

1. Close Deadlock.
2. Download **`Install.cmd`** from the assets below and run it. If Windows shows "Windows protected your PC", click **More info**, then **Run anyway**.
3. Start Deadlock from Steam.

The installer downloads about 435 MB, checks the SHA-256 hashes, finds Deadlock through Steam, copies the addon paks, sets the `gameinfo.gi` and `video.txt` values, and saves your original files so you can uninstall.

Manual install: download `Enkydu-Holliday-v1.0.0.zip`, unzip it to `Documents\Deadlock Mods\Enkydu Holliday\`, then double-click `Repair After Update.cmd` in that folder.

## What it installs

- `addons\pak14_dir.vpk`: White Holliday merged with Poncho Holliday and the back print.
- `addons\pak08_dir.vpk`: one-file pak with the same Poncho model (so no lower pak hides it in matches).
- `game\citadel\gameinfo.gi`: `cloth_update` -> `true`, `r_texturefilteringquality` -> `4`, `r_texture_budget_threshold` -> `0.9`, `r_texture_stream_mip_bias` -> `0`, and `Game citadel/addons` in `SearchPaths`. The rest of the file, including a CompLock config, is kept.
- `Steam\userdata\<account>\1422450\local\cfg\video.txt`: `setting.r_texture_stream_mip_bias` -> `0` (Texture quality: High).
- Tools and backups in `Documents\Deadlock Mods\Enkydu Holliday\`: `Repair After Update.cmd`, `repair-enkydu-holiday.ps1`, `Uninstall Enkydu Holliday.cmd`, `uninstall.ps1`, `Backups\install-originals\`, `Repair Backups\`.

## CompLock and repair

- **Cloth conflict:** CompLock sets `cloth_update false`, which freezes the poncho (stiff cloth, arm and body clipping through it). This mod sets it to `true`. The setting is global; CompLock's No Cloth pak still removes coats and capes from stock heroes.
- **Blurry image:** CompLock/low video settings used mip bias 4, bilinear filtering and a 0.7 texture budget. The mod sets Texture quality High, 8x anisotropic filtering and a 0.9 budget. This can cost a little FPS and VRAM.
- **After a Deadlock update, Steam file verify or CompLock reinstall:** close Deadlock and run `Repair After Update.cmd` in `Documents\Deadlock Mods\Enkydu Holliday\` (or click Install again). It restores missing/changed paks, sets the values again on a CompLock or stock `gameinfo.gi`, and backs up replaced files.
- **Uninstall:** run `Uninstall Enkydu Holliday.cmd` in the same folder with Deadlock closed. It removes the mod paks and puts back the `gameinfo.gi` and `video.txt` files saved at install (every Steam account). If the files changed since install, or you installed from the zip by hand, it leaves the settings and prints what to change by hand.

## Assets

| Asset | Size (bytes) | SHA-256 |
| --- | ---: | --- |
| `pak14_dir.vpk` | 453,524,267 | `f7871098f0faa884ff3b4d0c10a84f058002888d98d8ac156f8534f5e5c11341` |
| `pak08_dir.vpk` | 2,126,080 | `d1663988c11c6aaddfe9c8c31eb138e22cd688742a94a68164dece11a3ed77dd` |
| `Install.cmd` | 1,075 | `f55ffdd4dcde74a0d4c1aa79f0c4b3b629821fefe58a59de8d08aef7c1b8e5bc` |
| `Enkydu-Holliday-v1.0.0.zip` | 106,941,868 | `2b437cca9868584f617e1f52d555a4ab069c6cd1f5b5eb4aa140f12ca7327689` |

The repo itself holds the scripts, docs and preview images: https://github.com/earlybird-debug/Enkydu-Holiday

## Credits

- **Poncho Holliday** model: [GameBanana mod 740229](https://gamebanana.com/mods/740229) by VicooDi, based on the Holliday Remodel by Kirill Senzu ([GameBanana mod 656006](https://gamebanana.com/mods/656006)).
- **Holliday White Recolor**: [GameBanana mod 702617](https://gamebanana.com/mods/702617) by zesi, based on the Holliday Remodel by Kirill Senzu; camera fix by trapplus.
- Plain white cloth, back print and merge: earlybird-debug.
- Built with the Deadlock community SDK (Reduced CSDK 13) and Source 2 Viewer / ValveResourceFormat (MIT, https://s2v.app). Deadlock is a Valve game; this is a fan mod, not affiliated with Valve. Do not reupload the pak files as your own.
