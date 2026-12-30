# Godot digging game

Dig up the yard, sell what you find at the workbench, and buy better gear.

- **Set up (once):** Godot itself isn't in the repository. Download `Godot_v4.8-stable_win64.exe.zip` from the
  [Godot 4.8 release](https://github.com/godotengine/godot/releases/tag/4.8-stable) and unzip it into a folder
  named `Godot` next to `Play.bat`.
- **Play:** double-click `Play.bat`. The first start takes longer while Godot imports the files.
- **Edit:** open Godot, choose Import, and pick `project.godot` in this folder.
- **Your save:** `save/digging.save`. The game saves when you sell, buy, open the menu or close the
  window, and every 15 seconds while you dig. "Start over" keeps the last yard as `digging.save.previous`.
- **Your settings:** `save/settings.cfg`. Delete it to go back to the defaults.
- **Test:** `.\Godot\Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tests/play_test.gd`
  (add `-- --part=shop` to run one part). Tests use their own temporary save.

Easy things to change: every price, tool, backpack, hoist, suit and mineral value is in `scripts/gear.gd`.
Every option on the settings screen is listed in `scripts/game_settings.gd`. What each layer is made of, how much ore it has and how hot it gets are in `scripts/geology.gd`.
Hard rock and the unbreakable sheets are in `scripts/obstacles.gd`.
Icons are drawn by `tools/make_icons.mjs` (run it with Node after adding an item). Sound volumes are in `scripts/audio.gd`.

The yard, tools, textures and sounds come from Digging Through Earth. See
`assets/ORIGINAL-THIRD-PARTY.txt` for its credits.
