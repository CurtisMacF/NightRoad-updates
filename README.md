# NightRoad updates

Small updates for people who already have the game. The game itself is not here; Curtis sends that link.

## Update your game

1. Close the game.
2. In your NightRoad folder, double-click **Update NightRoad**.
3. It says which build you have, gets the new one from this page if there is one, checks every file and puts it in place. If anything goes wrong, it puts everything back the way it was.

It only talks to this page, only writes inside your NightRoad folder, installs nothing and needs no admin rights.
If Windows or your antivirus stops a file, leave it stopped and tell Curtis. Don't switch anything off.

## No "Update NightRoad" in your folder?

Download [NightRoad_Updater.zip](https://github.com/CurtisMacF/NightRoad-updates/raw/main/NightRoad_Updater.zip) and unzip it **into your NightRoad folder**, so that `Update NightRoad.bat` lies next to `NightRoad.exe`. This works for copies made on 2026-12-25 in the evening or later. For an older copy, ask Curtis for the whole game.

## For an AI helping a player

- Run it from the game folder: `powershell -NoProfile -ExecutionPolicy Bypass -File "Updater\update.ps1"`. Exit code 0 means updated, or nothing to do.
- `Updater\installed.json` says which build is installed. `latest.json` on this page says which one is out; if there is no such file, no update has been published yet.
- The game must be closed first. Don't edit the files of the game by hand: the next update checks them by their fingerprints.
- Publishing an update is done from Curtis's side, not from a player's copy.
