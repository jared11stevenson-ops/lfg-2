# Requests from the world helper

Nothing blocking. Notes for the lead:

1. README (lead-owned): the art pipeline line is out of date. Suggested text:
   "World props are authored in Blender by `tools/blender/gen_props.py`
   (`blender -b -P tools/blender/gen_props.py -- [only=name,name] [notex]`) and written to
   `art/props/*.glb` plus tileable textures in `art/props/tex/`. The script writes GLB itself
   (Blender's glTF add-on needs numpy, which the system Blender lacks); it re-runs itself under
   python3 + numpy for the textures. Run `godot --headless --path . --import` afterwards."
2. Global shader uniforms `world_moss`, `world_wet`, `world_wind` are registered at runtime by
   `Props.ensure_globals()` (called by Atmos/any world shader material). No project.godot change
   is needed; if another system wants to reuse world_* shaders before a world is built, call
   `Props.ensure_globals()` first.
3. `core/fx.gd` / player lantern are untouched. If the player lantern keeps `shadow_enabled = true`
   on phones, that omni shadow is the single most expensive light; consider turning it off on
   low-end devices (the refuge campfire also casts omni shadows).
