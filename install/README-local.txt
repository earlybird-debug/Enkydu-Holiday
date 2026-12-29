ENKYDU HOLLIDAY - White Holliday + Poncho Holliday + back print
================================================================

RESTART DEADLOCK TO SEE THE MOD
-------------------------------
Deadlock reads gameinfo.gi and the addon paks when it starts. Close the game
completely, then start it from Steam.

WHAT IS INSTALLED
-----------------
Deadlock addons folder:
  pak14_dir.vpk  White Holliday merged with Poncho Holliday, with the back print.
                 The poncho is plain white cloth with your back image printed on
                 it. White body, hair, head, gun, cards, UI, lasso, smoke and
                 particles stay white.
  pak08_dir.vpk  One-file pak that holds the same Poncho model. Lower pak numbers
                 win, so a different model in pak08 would hide the poncho.

Game settings (game\citadel\gameinfo.gi):
  "cloth_update"                  "true"  (lets the poncho cloth move)
  "r_texturefilteringquality"     "4"     (8x anisotropic)
  "r_texture_budget_threshold"    "0.9"
  "r_texture_stream_mip_bias"     "0"
  "Game citadel/addons" is in SearchPaths.
  The rest of gameinfo.gi is kept, including a CompLock config if you have one.

Video setting (Steam\userdata\<account>\1422450\local\cfg\video.txt):
  "setting.r_texture_stream_mip_bias"  "0"  (Texture quality: High)

WHY THE PONCHO WAS STIFF OR THE IMAGE WAS BLURRY (CompLock)
------------------------------------------------------------
CompLock sets "cloth_update" "false". That freezes the poncho cloth: it stays
stiff, the arm goes through it, and the body passes through it when crouching.
This mod sets it to "true". The setting is global: CompLock's No Cloth pak still
removes coats and capes from the stock heroes.
The blurry image came from Texture quality Low (mip bias 4), bilinear filtering
and a 0.7 texture budget. The new values fix that. They can cost a little FPS
and VRAM. If you need more speed, lower "Texture quality" in the game video
menu; if the image gets blurry again, raise it.

AFTER A GAME UPDATE OR COMPLOCK REINSTALL
-----------------------------------------
A Deadlock update, Steam "Verify integrity of game files", or a CompLock
install can reset gameinfo.gi, video.txt or the addon paks.

1. Close Deadlock.
2. Double-click "Repair After Update.cmd" in this folder.

It checks each item and changes only what differs: puts pak14 and pak08 back if
they are missing or changed, sets the gameinfo.gi and video.txt values again,
and saves old files in "Repair Backups\<date-time>\".

BACKUPS AND UNINSTALL
---------------------
Backups\install-originals\  copies of the files that were in your game before
                            the install.
Uninstall Enkydu Holliday.cmd  removes the mod paks and puts your original
                            gameinfo.gi and video.txt back if they did not
                            change since the install. Run it with Deadlock
                            closed.

REINSTALL
---------
https://github.com/earlybird-debug/Enkydu-Holiday

Other notes:
- This mod uses addon slots pak14 and pak08. Do not use another mod that needs
  those same slots.
- Do not reupload the pak files as your own.

CREDITS
-------
Poncho Holliday model: GameBanana mod 740229 by VicooDi, based on the Holliday
Remodel by Kirill Senzu (GameBanana mod 656006).
Holliday White Recolor: GameBanana mod 702617 by zesi; camera fix by trapplus.
Plain white cloth, back print and merge: earlybird-debug.
