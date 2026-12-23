<img src="logo/icon.png" width="160" alt="Bunty the bear">

# Bouncy Bunty REBOUND 3D

The 3D version of Bouncy Bunty REBOUND: a bouncy platformer with claws, made in **Godot 4.7**,
for 1 to 3 players. It plays exactly like the 2D game (same levels, jumps, bosses and saves
format), but everything you see is real 3D: furry bears, grass that bends when you walk through
it, water, lava, weather, and a camera that moves with the action.

King Bear is back. He has smashed the Rebound Crystal, the thing that keeps the world
bouncy, and handed a shard to each of his four generals. Run, jump, dash, wall-kick and claw
through 50 levels across five worlds, beat five bosses and put the crystal back together.

![Bunty in the green hills, in front of a windmill](logo/screenshot_1_hills.png)

| | |
| --- | --- |
| ![Snowy forest with grumpy ice blocks overhead](logo/screenshot_2_snow.png) | ![Clouds and lightning coils in the storm](logo/screenshot_3_storm.png) |
| ![Fire vents and lava in King Bear's castle](logo/screenshot_4_castle.jpg) | ![Boss fight against Blockhead the Cold](logo/screenshot_5_boss.png) |

**Highlights**

- 50 hand-built levels in 5 themed worlds, each with its own song and a boss at the end
- 4 story difficulties, from relaxed **Easy** to one-life-per-story **Hardcore**
- Couch co-op for up to 3 bears (two on one keyboard, one on a controller)
- Rush Mode (endless time trial) and Bootcamp (tutorial)
- A Bear Shop full of fur colours and hats, topped by the **DOOMSDAY** skin
- Three camera views and four graphics levels, changeable while you play
- Runs on Windows, on Android phones (touch controls) and in the browser

## Game modes

| Mode | What it is |
| --- | --- |
| **Story** | 50 levels in 5 worlds, each ending in a boss fight, with story scenes between worlds. Every level hides 3 gems and gives you a rank (S, A, B, C). Progress, best times, gems and ranks are saved. Play alone or in co-op with 2 or 3 players. |
| **Rush Mode** | The time trial, renewed. An endless run that gets harder every 170 m as it moves through all five worlds. You start with 60 seconds; green orbs give +3, each new zone gives +12. Bronze at 150 m, silver at 350 m, gold at 600 m. |
| **Bootcamp** | The tutorial, renewed. Miss Bear coaches you through every move, one short room at a time, and finishes with a practice fight. |

## Difficulty

Pick a difficulty on the **Story** screen (the **MODE** button). There are no checkpoints:
what a death costs depends on the difficulty.

| Difficulty | When you die |
| --- | --- |
| **Easy** | You come back at the start of the level you are on. Die as often as you like. |
| **Medium** | You go back 5 levels, but never past the first level of the world you are in. Dying on 2-4 sends you to 2-1, not to world 1. Dying on 2-8 sends you to 2-3. |
| **Hard** | You start the whole world again from its first level. |
| **Hardcore** | You start the story again from 1-1. |

- **Coins are never lost** on any difficulty. Whenever a level ends early (a death on Medium,
  Hard or Hardcore, Restart, or Exit) the coins you picked up go straight into the bank, so
  you can keep grinding for the Bear Shop.
- Medium, Hard and Hardcore each keep their **own run**. **CONTINUE** and the world map only
  go as far as that run has reached, so a death really does send you back. Easy can play
  any level you have ever unlocked.
- Gems, best times and ranks are shared by all difficulties.

## Controls

Up to three people can play at once: two on one keyboard and one on a controller.
In single player, all three control schemes move the same bear.

| Action | Player 1 (keyboard) | Player 2 (keyboard) | Player 3 (controller) |
| --- | --- | --- | --- |
| Move | A / D | ← / → | Left stick or d-pad |
| Jump (hold for higher) | W or Space | ↑ | A / Cross |
| Claw (tap 3 times for a combo) | F or J | Enter or / | X / Square |
| Dash | Q or K | Ctrl | B / Circle or RB |
| Crouch, and ground pound in the air | S | ↓ | Stick down, d-pad down or LB |
| Interact (levers) | E | Right Shift | Y / Triangle |
| Pause | Esc or P | | Start |
| Change the camera view | C | C | Press the right stick |
| Look around | Hold a mouse button and drag | same | Right stick |

In menus: arrows or stick to move, Enter / Space / (A) to choose, Esc / (B) to go back.

### Camera and graphics

Both are in **Options** and in the pause menu, and both are remembered.

| Camera | What it does |
| --- | --- |
| **SIDE VIEW** | The classic view, from the side. Best for tricky jumps. |
| **3D ANGLE** | Looks down the path at an angle. |
| **CLOSE UP** | Nearer to the bear. |

| Graphics | What it does |
| --- | --- |
| **LOW** | For weak computers: fewer plants, smaller picture that is scaled up. |
| **MEDIUM** | Soft shading in corners, most plants. |
| **HIGH** | Everything: reflections, light shafts, blurred background. The default. |
| **ULTRA** | HIGH plus light that bounces off things and sharper shadows. |

### Touch controls

On a phone or tablet the game shows on-screen buttons: arrows and a down button on the left,
JUMP, CLAW, DASH and USE on the right, pause in the top corner. **Options → Touch controls**
switches between **AUTO** (on when the device has a touchscreen), **ON** and **OFF**. The
same toggle is in the pause menu. Swipe anywhere else to look around; let go and the camera swings back.

## Things to know

- **Claws:** three quick swings make a combo; the third hits twice as hard. Claws also break
  crates and swat projectiles out of the air.
- **Ground pound:** press down in the air. It hits hardest, breaks crates under you and
  bounces extra high off mushrooms.
- **Wall kick:** jump at a wall, then press jump again to kick off it. Two walls close
  together can be climbed.
- **Dash** works once in the air and hurts baddies you dash through.
- **Hearts:** you have 3. Lose them all and you die (see **Difficulty** for what happens next).
- **Baddies:** bots and bats can be stomped. Drills have a spike on top, so claw or dash
  them. Ghosts only fear claws. Thwomps, saws, sparks, fire jets and electric arcs can't be
  hurt at all.
- **Power Star:** 10 seconds of being invincible, extra bouncy and extra strong.
- **Power-up bubbles:** you lose them when you fall.

  | Bubble | What it does |
  | --- | --- |
  | Speed Boost (red shoe) | 12 seconds of running 45% faster |
  | Extra Jump (wing) | one more jump in the air. Grab a second one for a triple jump |
  | Super Bounce (spring) | 12 seconds of much higher jumps, mushrooms and springs |
  | Coin Magnet | 15 seconds of coins flying to you |
  | Bubble Shield | blocks the next hit |
- **Platforms:** moving platforms ride side to side or up and down. Blue fading platforms
  blink before they vanish, and the next one along is always out of step. Orange falling
  platforms shake when you land on them, then drop away and come back later.
- **Bear Shop:** coins you pick up go into the bank when a level ends (Rush Mode too), and
  also when you die, restart or exit, so they are never lost. Bootcamp only has coins until
  you finish it once, so it can't be farmed. Spend them in **Bear Shop** on the title screen
  on new fur colours and hats. Point at anything to try it on. The priciest item is the
  **DOOMSDAY** costume (2000 coins): a hooded green cloak, iron mask and armour, gold
  clasps and a belt, drawn at twice the detail of the other bears, with a pulsing green
  aura and a shine that sweeps across him. Its sprites come from `tools/make_doomsday.py`,
  which also writes a preview, `art/doomsday.svg`.
- **Bosses** telegraph every attack. Most can be made dizzy (Captain Clank by dodging his
  charge so he hits the wall); a dizzy boss takes extra damage.
- **Co-op:** if one bear falls, the whole team falls with it, and the difficulty decides
  where you all go.

## Running the game

There are three ways to play. The first two need nothing but the game itself.

### 1. Download it (best graphics)

Get the game from the [**latest release**](https://github.com/Twisty30/bouncy-bunty-rebound-3d/releases/latest):

- **Windows:** download `BouncyBuntyREBOUND3D.exe` and run it. There is nothing to install. It needs
  a graphics card with Vulkan or Direct3D 12. If Windows shows a blue warning, click **More info**,
  then **Run anyway** (the game isn't signed).
- **Android 7 or newer:** download `BouncyBuntyREBOUND3D.apk`, open it on your phone and allow
  installing from this source. Touch controls turn on by themselves.

### 2. Play in the browser (lite version)

Play it at [**twisty30.itch.io/bouncybunty3d**](https://twisty30.itch.io/bouncybunty3d), no download
needed. It is the same game with lighter graphics, so it can run on more computers. The first
visit takes a little longer to load.

### 3. Run it from the source code

1. Install [Godot 4.7](https://godotengine.org/download) (the standard version, not .NET).
2. Open Godot, click **Import**, and pick this folder's `project.godot`.
3. The first time, Godot imports the models and textures. That takes under a minute on a fast computer.
4. Press **F5** to play.

On desktop the game uses Godot's **Forward+** renderer. Phones and browsers use the
**Compatibility** renderer with lighter graphics.

### Window and camera

**Window:** pick **WINDOWED** (the default), **BORDERLESS** or **FULLSCREEN** in Options or the
pause menu. **F11** or **Alt+Enter** switches quickly. The picture fits any window size.

**Looking around:** hold a mouse button and drag, push the right stick, or swipe with a finger
anywhere that is not a touch button. Let go and the camera swings back.

## Exporting

There are three ready-made presets in **Project > Export** (install the export templates first
with **Editor > Manage Export Templates**).

| Preset | Result | Good to know |
| --- | --- | --- |
| **Windows** | `build/windows/BouncyBuntyREBOUND3D.exe` | One file, nothing else needed |
| **Android** | `build/android/BouncyBuntyREBOUND3D.apk` | Needs the Android SDK and a JDK set in the editor settings, and your own keystore for a store release |
| **Web** | `build/web3d/` | Zip the files with `index.html` at the top. It needs a web server: double-clicking `index.html` shows a black screen |

### itch.io settings (web)
- **Kind of project:** HTML. Upload the zip and tick **This file will be played in the browser**.
- **Viewport:** 1152 x 648 (the game stretches to fill any size), and tick **Fullscreen button**.
- **Mobile friendly:** on, landscape. Touch controls turn on by themselves.
- **Cover image:** `logo/itch_cover.png`.

Thread support is turned off in the preset, so it runs on itch.io and GitHub Pages without any
special server settings. The 2D game has its own page: https://twisty30.itch.io/bouncybunty

### How the browser and phone version stays quick
Browsers build every shader the moment it is first needed, and Godot's own lit shaders take
seconds each. So on Compatibility:

- Materials light themselves (`shaders3d/lite.gdshaderinc`, with the light handed over by
  `world3d/lite.gd`). Only the ground uses Godot's sun, for its shadows.
- Each level shows its materials once behind the transition (`Lite.warm`), so nothing stutters later.
- Values that belong to one object go through `Lite.give()`, not `set_instance_shader_parameter()`:
  Compatibility only has room for 16 objects there.
- HUD icons are pictures. Run `tools/bake_icons.tscn` after changing one of those models.
- On a slow device the graphics turn themselves down, until you pick a level in Options.

## Project layout

The game still runs on the 2D rules underneath. `level.gd`, `player.gd`, `enemy.gd` and
`boss.gd` move invisible 2D bodies (36 pixels = 1 metre in 3D), and `world3d/view.gd` watches
them and draws the 3D world. That is why everything feels the same as before.

**The 3D side**

| Folder or file | What it does |
| --- | --- |
| `world3d/view.gd` | Shows a level in 3D: follows every bear, baddie, platform and pickup |
| `world3d/scene3d.gd` | What the level, the menus and the story scenes share: ground, plants, torches, effects |
| `world3d/look.gd` | The mood of each world: sun, sky, fog, ground, colours. **Start here to change how a world looks** |
| `world3d/landscape.gd` | The scenery behind the path: hills, trees, landmarks, the castle hall |
| `world3d/terrain.gd`, `water.gd`, `weather.gd`, `env.gd`, `post.gd` | Ground blocks, water and lava, rain and snow, light, screen effects |
| `world3d/camera.gd` | The three camera views, shaking, zooming, peeking |
| `world3d/lite.gd` | Light, per-object values and warm-up for browsers and phones |
| `world3d/stage.gd` | The film set for story scenes |
| `world3d/diorama.gd`, `logo3d.gd`, `portrait.gd`, `icons.gd` | Menu background, 3D logo, character windows, HUD icons |
| `actors3d/` | Bears (`bear3d.gd`) and baddies and bosses (`foe3d.gd`), and how they move |
| `props3d/` | Coins, crates, platforms, portals (`props.gd`), and trees, flowers, castle pieces (`nature.gd`) |
| `fx3d/` | Every effect in 3D: claws, booms, lightning, confetti |
| `models/`, `textures3d/`, `shaders3d/` | The models, textures and shaders they use |
| `logo/` | App icon, Android icon layers, title, itch.io cover and screenshots |
| `blender/` | The Blender and Python scripts that made all models and textures. Run one again to change a model |

**The game itself**

| File | What it does |
| --- | --- |
| `game.gd` | Autoload `Game`: controls, game modes, difficulty and runs, saving, sound, hit-stop, and scene changes with pixel transitions |
| `fx.gd`, `fx_sprite.gd`, `fx_data.gd`, `fx/` | Autoload `Fx`: plays the pixel art effects. `fx/` holds the sprite sheets, `fx_data.gd` their frame data |
| `boot.gd` | Loading bar and the logo animation |
| `menu.gd` | Title screen, story menu (difficulty and players), world map, options, Bear Shop |
| `skins.gd`, `skin.gdshader`, `costume.gdshader` | Bear Shop goods: fur colours (a recolour shader), costumes (2x-detail art like `doomsday-walk.png`, drawn over the bear's frames by the costume shader, plus the green glow) and hats |
| `powers.gd` | The power-up bubbles: what each one is called, lasts and looks like |
| `pixel_art.gd` | Tiny pixel art drawn from text (hats and power-up icons) |
| `cutscene.gd` | Story scenes, written as lists of steps (see the top of the file) |
| `level.gd` | Builds and runs a level: tiles, pickups, hazards, combat, boss cinematics, Rush Mode, Bootcamp |
| `levels.gd` | All level data: worlds, themes, chunks, the 50 levels, Bootcamp and Rush Mode pools |
| `player.gd` | Bunty: movement, wall kicks, dashing, claws, ground pound, hearts |
| `enemy.gd` | Every baddie and moving hazard |
| `boss.gd` | The five bosses |
| `hud.gd` | Hearts, gems, boss bar, VS splash, results screen, pause menu |
| `dialog.gd`, `cast.gd` | The dialogue box, and who the characters are |
| `backdrop.gd` | The 2D sky and hills. Not used by the 3D version |
| `touch.gd` | On-screen touch controls |
| `ui.gd` | Shared menu buttons, panels and labels |
| `tools/` | Scripts that made the effect sheets, extra sounds and new music |

### Making levels

Levels are built from text chunks. Open `levels.gd`: the legend at the top lists every
character (`#` ground, `o` coin, `a` bot, `M` mushroom...). Draw a chunk in `CHUNKS`, then
add its name to a level's `chunks` list in `LEVELS`.

### Testing switches

Run Godot with extra arguments after `--` to jump straight to something:

```
godot --path . -- --scene=story:12      (level 13; also trial, tutorial, cutscene:intro, map)
godot --path . -- --scene=story:9 --col=20   (start at tile column 20)
godot --headless --path . -- --testall   (build all 50 levels, both modes and every scene)
godot --path . -- --scene=shop --coins=500 --wear=golden,crown   (try the shop; saves nothing unless you buy)
godot --path . -- --scene=story:13 --difficulty=1 --die=2   (die on 2-4 on Medium after 2 seconds)
godot --path . -- --scene=storypage   (open the story menu)
godot --path . -- --scene=trial --players=3   (co-op with 3 bears)
godot --path . -- --tour=story:0@3,story:20#60/1@2,shop@2 --shot=pic   (visit places, save pic0.png, pic1.png...
                                         and print the speed. #60 = column, /1 = camera view, @3 = seconds)
godot --path . --disable-vsync -- --tour=story:0@4 --gfx=3   (measure the speed on ULTRA)
```

`--difficulty` is 0 Easy, 1 Medium, 2 Hard, 3 Hardcore. A death on a harder difficulty
moves that difficulty's run in your real save, so back up `rebound.cfg` first if you care.

### Effects, sounds and music

The effects are sprite sheets rendered from the [pixelfx](https://github.com/patch-gg/pixelfx)
library. To change the set, copy `tools/build_fx.mjs` into a pixelfx checkout, edit its list
and run `node build_fx.mjs <this folder>`. `tools/make_sfx.py` and `tools/make_music.py`
regenerate the extra sound effects and the newer music loops: the title, the final round, and a
song for each world (Dune Desert, Frost Peaks, Thunder Heights and King's Castle; Bouncy Hills
keeps the original level song). `python tools/make_music.py desert frost` remakes just those two.

### Models and textures

All 3D art was made for this game by the scripts in `blender/`. To rebuild a model, run its
script with Blender 5.2, for example:

```
blender --background --factory-startup --python blender/make_bear.py
```

The `make_*_textures.py` scripts are plain Python and need `numpy`, `scipy` and `Pillow`.

## Credits

- **2D art (transitions and touch buttons, and the look the 3D models are based on):** [Pixel Platformer](https://kenney.nl/assets/pixel-platformer) by Kenney (CC0)
- **Effects:** [pixelfx](https://github.com/patch-gg/pixelfx) (MIT)
- **Font:** [Typeface Mario World Pixel](https://www.fontspace.com/typeface-mario-world-pixel-font-f564478) by ripoof (CC BY-NC-ND, non-commercial use only)
- **Engine:** [Godot Engine](https://godotengine.org)
- **Team:** Mahmoud Sami Atta (Mxord9000), Mohamed Amr (Twisty30), and Mujitaba (h6wl)

Because the font's license is non-commercial, the game can't be sold while it uses this font.
