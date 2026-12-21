# Requests from the tech helper (v1.0.2: phone, editor, size)

Everything below is outside the files tech owns. Ordered by player impact.

1. **Bake shaders into the APK (ship script).** `export_presets.cfg` now has `shader_baker/enabled=true`
   (Godot's export-time shader baker). It only bakes when the export runs with a Vulkan rendering device, so it
   is skipped, silently, by the headless export in `/home/user/scripts/ship.sh` (APK 69.1 MB, no bake). To bake,
   export under xvfb instead of `--headless` (same env vars, same command otherwise):
   `xvfb-run -a -s "-screen 0 1280x720x24" godot --path . --export-release Android /tmp/apk/from.apk`
   This was tested and works: "Baking shaders (242 steps)" in about 2 minutes, and the APK holds
   `.godot/shader_cache/*.vulkan.cache`. It adds 1.5 MB (70.6 MB). On the phone the material shaders then don't
   have to compile on the first run at all. This is the biggest single fix for the first-fight hitch, ahead of
   the road-load warm-up. If 70.6 MB is too close to the 70 MB line, `tools/audio/common.py` MUSIC_Q 1.5 -> 1.25
   and ambience q2 -> q1 give back about 0.6 MB at a small quality cost.

2. **README.md** (lead): "made in Godot 4.8" / "Open this folder in Godot 4.8" / "`godot` = Godot 4.8". The
   project now declares 4.7 (`config/features`) and opens in 4.7+. Suggest: "made in Godot 4.7+ (built and
   tested with 4.8)". Link `docs/OPEN_ON_PHONE.md` under "Open this folder".

3. **Town has no Ashen grade** (world/town.gd, townart/lead): `Town.build` calls `atmos.build(...)` but never
   `Models.ashen_grade(env, self)`, unlike Refuge, Dungeon, Dawn Road, the title camp and now the class-select
   backdrop. Townsfolk skin and the square read warmer than everywhere else. One line after line 52:
   `Models.ashen_grade(env, self)   # v0.95 Ashen colour grade`.

4. **Optional: dither small props that block the hero** (shaders/world_prop.gdshader + world/props.gd,
   unowned). Small props never pull the camera in now, so a crate between the camera and the hero can cover
   them for a moment. That is rare, because the camera sits 1.6 m up and looks down, so small props stay
   below the line of sight. If playtest shows it, add a global uniform `cam_clear` (vec4: hero position, radius),
   set it every frame from Player._update_camera, and in world_prop's fragment
   `if (dist_to_segment(world_pos, CAMERA_POSITION_WORLD, cam_clear.xyz) < cam_clear.w && dither(FRAGCOORD) < 0.6) discard;`.

5. **New models keep their LODs** (feel): `art/models/*.glb.import` now have `meshes/generate_lods=false`,
   because every character rig is merged at runtime and Models regenerates LODs for the merged mesh
   (`Models.merge_lods`), so the imported per-part LODs were never drawn (-3 MB). New `art/models` files get the
   project default (LODs on, harmless, just bigger). Copy the setting if you add many. Shadow meshes and tangents
   are off project-wide (`[importer_defaults]` in project.godot). Nothing uses normal maps or the shadow meshes.
