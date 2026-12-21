# Open ASHWICK in the Godot editor on your phone

The source zip (`ashwick-vX.Y.Z-source.zip`) is the whole Godot project. It opens in the **Godot 4.7 (or newer)
editor for Android** and runs on the phone with the Mobile renderer. You don't need a PC. To just play, install
the APK instead. The editor is for looking around, changing things and running the game from the editor.

## What you need
- An Android phone with Vulkan (a Galaxy S25 is fine) and about **300 MB free** (zip ~55 MB, unpacked project
  ~70 MB, the editor's import cache ~60 MB after the first open).
- **Godot Engine 4.7 or newer for Android** (the editor app, "Godot Engine 4" on Google Play, or the Android editor
  APK from godotengine.org). Older 4.x editors will not open it.

## First open (once)
1. Download the source zip to the phone (it lands in **Download**). Don't unzip it, because Godot does that.
2. Open the Godot editor app. If it asks for **access to all files**, allow it. It needs that to read Download
   and to keep projects in your storage.
3. In the Project Manager tap **Import**, then the folder icon, and pick the zip in **Download**.
4. Godot offers an install folder, e.g. `Documents/Godot/ashwick`. Keep it or pick another empty folder, then tap
   **Import** (or **Import & Edit**).
5. The editor opens and **imports every asset** (about 350 models, 280 sounds, a few textures). Leave the screen
   on. This takes a few minutes on the first open only. The bar at the bottom shows progress. Warnings about
   "unused" or "shadowed" variables in the Output panel are normal. Red parse errors are not (see below).

## Run the game
- Tap **Run Project** (the ▶ play button, top right). The game starts in its own window, landscape, with
  the touch controls switched on by themselves.
- To get back to the editor, use the phone's back gesture or the app switcher. Stop the game with the ■
  button in the editor.
- The first fights of the first run are a little slower while shaders compile. The game warms most of them
  up behind the black fade when a road loads, and the phone keeps them cached after that.
- Running from the editor is slower than the installed APK, because the editor is still open and debugging.
  Judge frame rate on the APK.

## Saves
The editor's runs and the installed APK keep **separate saves**: the APK is `com.ashwick.roads`; editor runs
save under the editor's own app data ("ASHWICK- Roads That Return"). Both use `user://ashwick_save.json`.

## Where things are
- `main.tscn` / `main.gd`: the game's entry (title, refuge, roads, UI flow).
- `data/*.json`: content (callings, skills, creatures, bosses, items, survivors, quests). Change numbers here.
- `core/`, `actors/`, `world/`, `ui/`: the game code. `shaders/`: the look.
- `art/models`, `art/props`: 3D models (made by the Blender scripts in `tools/blender`, which need a PC).
- `art/audio`: music and sound (made by `tools/audio/gen_audio.py`, which needs a PC).
- `tools/`: tests and screenshot tools. They run from a PC with `-- --tool=res://tools/<name>.gd`.

## If something goes wrong
- **"This project was made with a newer version"** or it won't open: update the Godot editor app to 4.7 or newer.
- **Red errors / missing resources after the first import**: close the editor, delete the hidden `.godot` folder
  inside the project folder with a file manager, and open the project again (it re-imports everything).
- **Import seems stuck**: big models take a while; give it a few minutes with the screen on. If it really
  stops, reopen the project. Import continues where it left off.
- **Exporting an APK from the phone** isn't needed (and needs export templates and a signing key). Use the APK
  that comes with each version.
