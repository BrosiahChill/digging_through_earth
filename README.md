# Project Strata · Crust Expedition

A side-view pixel-art digging game built in Godot. Leave an alpine trading post with a field pick, follow veins of ore into caves, and dig through **35,000 meters** of continental crust.

![Strata gameplay](preview.png)

## Play on Windows

[Download Strata for Windows x64](https://github.com/BrosiahChill/digging_through_earth/raw/refs/heads/main/Strata-Windows.zip). Extract the ZIP and launch **Strata.exe**. Keep Strata.pck beside the executable. The game runs offline.

## Controls

| Input | Action |
| --- | --- |
| Left click | Strike the targeted block once. Hold to keep mining. |
| Right click | Use one block of ordinary spoil to build a step or bridge. |
| A / D or arrow keys | Move left or right. |
| Space | Jump. |
| G / V | Toggle the target highlight and hit count / the full block grid. |
| B | Inspect your backpack. |
| R | Recall to camp. Use again at the trading post to return to your dig. |
| E | Sell the pack at the post and browse gear. |
| 1 / 2 | Buy the next pick / backpack at the post. |
| F / Q | Toggle your headlamp / set or remove a lantern underground. |
| Esc or H | Pause, change settings, start over or save and quit. |
| F11 | Toggle fullscreen. |

Try the copper just to the right of your boots. The starting pick takes two hits for soil and three for copper. A steel pick takes one and two respectively. Cracks persist between visits. Upgrades require coins and, for later tiers, a minimum depth. A full pack stops mining until you sell or use some spoil.

## Settings

Choose **Settings** on the title screen or press **Esc** while playing and select **Settings**. Use the mouse, or switch tabs with **Tab** and use the arrows and **Enter** to adjust options. **Reset this tab** restores only the current page.

| Tab | Options |
| --- | --- |
| Audio | Master, outdoor ambience, mining and building, footsteps, trading and menu volume. Click a channel name to preview it. Mute all sound or automatically mute in the background. |
| Display | Windowed or fullscreen, eight render resolutions up to **3840 × 2160 (4K)**, **75% to 125% UI scale**, VSync, frame limit and FPS counter. |
| Graphics | Low, Medium and High presets, cave brightness, particles, parallax, light bloom and ore glints. |
| Gameplay | Target highlight, grid, hints, repeated strikes, automatic steps and camera smoothing. |
| Controls | Rebind movement, jump, backpack, trade, recall, lantern and headlamp. Assigning an occupied key swaps the two controls. |

UI scale changes the menus and HUD while keeping the same view of the mine. Larger resolutions scale down to fit smaller screens. VSync can limit the frame rate even with the frame limit set to Unlimited. Preferences save in `settings.cfg` separately from your expedition.

## Scale and scope

Each block represents one meter in both axes. The miner stands 1.72 m tall in the collision model. The bottom row begins 35,000 m below camp. Hills and depressions affect the local vertical distance. This is one fictional continental cross-section. Earth’s actual crust varies in thickness. Rock sequences, ore frequency and caves are designed for play. Reaching the crust–mantle boundary completes this chapter. You can keep exploring the crust afterward.

The engine generates geology from coordinates. Only your edits, damage, lights and progression are saved. Progress autosaves locally in Godot’s user data directory as crust1.save, separate from the earlier prototypes.

## Develop

Open [crust/project.godot](crust/project.godot) in Godot 4.8 and press F5. The pixel art is already generated. Optional scripts to redraw the original art live in crust/tools and require Python, Pillow and NumPy.

Run these checks from the repository root with the Godot executable on your path.

```sh
godot --headless --path crust --import
godot --headless --path crust --script res://tests/run.gd -- --test
godot --headless --path crust --script res://tests/settings_test.gd -- --test
```

The tests use temporary saves. They check strikes, deposits, capacity, trading, upgrades, returning to depth, saving, the full column down to the mantle, and the settings menu. Run the settings test without `--headless` to check block selection at every render resolution. To export locally, use the Windows preset with the standard 4.8 Windows release export template. Set the custom release template path to your copy or clear it to use the editor-installed template.

[Art, audio and engine credits](crust/CREDITS.txt) · [License notices](crust/licenses)
