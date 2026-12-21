# Cricket Boss 2027 on Steam

The Windows build is made by `.github/workflows/windows.yml` (run it by hand). It runs the desktop fit test
(`dev/layout_check.sh pc_*`) first and publishes `CricketBoss-Windows.zip` to the `pc-latest` release.

## What is already in the game
- `scripts/pc.gd` (autoload `PC`): full screen / window (F11, Alt+Enter), minimum 1024x576, PC screen size
  100/90/80 %, keyboard (Esc back, Space/Enter NEXT, arrows/Tab highlight, Page Up/Down), controller (D-pad/stick,
  A, B, Start, LB/RB, right stick scroll), mouse wheel on lists, pointer hover.
- Achievements: `PC.ACH` holds the API names. They are earned and stored locally (settings `ach`) and sent to Steam
  as soon as Steam is running, so nothing is lost before the Steam page exists.
- Saves live in `%APPDATA%\CricketBoss` (project setting `custom_user_dir_name`).

## Steps still to do
1. Steamworks account + Steam Direct fee (US$100 per game) -> an App ID.
2. Put the App ID in `PC.STEAM_APP_ID`.
3. Add the GodotSteam GDExtension for Godot 4.7 into `addons/godotsteam/` (from the GodotSteam releases on GitHub),
   with `steam_api64.dll` next to the exe. `pc.gd` only talks to Steam when `Engine.has_singleton("Steam")`.
4. Steamworks > Stats & Achievements: create the eight achievements with the same API names as `PC.ACH`.
5. Steamworks > Steam Cloud > Auto-Cloud: root `WinAppDataRoaming`, subdirectory `CricketBoss`, pattern `*`
   (saves, backups and settings sync with no code).
6. Store page: capsule art, screenshots from the PC build, trailer (the trailer kit is in `dev/trailer.gd`).
   No real player, team or league names anywhere on the page.
7. Upload with SteamPipe (steamcmd) from the zip contents.
