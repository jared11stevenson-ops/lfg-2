# Ashwick: Roads That Return

A dark 3D horde action RPG for Android. Godot 4.5.1, GDScript, Mobile renderer, arm64, landscape.

## Install
Copy `ashwick.apk` to the phone, open it, and allow installs from that source. No internet needed. The only permission is vibration, which you can turn off in Settings.

## Play
Prepare in town, take the gate, choose a forest. Clear the horde, loot for up to 3 minutes (or ring the shrine bell early), beat the lord of the forest, go home. Each run is one day in town.

- **Left thumb:** move. **Right thumb:** Attack (tap to combo, hold for heavy), Dodge, three skills, Ultimate, lock-on.
- Hold **interact** for 2 seconds to free a survivor.
- In town, walk to a building and tap it, or use the menu bar.
- Settings: graphics, automatic frame rate, frame rate counter, vibration, sound, button size, left-handed mode.
- Desktop testing keys: WASD, J attack, K dodge, 1 to 3 skills, U ultimate, L lock-on, Esc pause.

If you die you lose half of that run's resources and any survivors you found. Gear and XP stay.

## Build
Needs Godot 4.5.1 with its export templates, an Android SDK (build-tools 35) and Java 17 or newer, set in Editor Settings > Export > Android.
```
godot --headless --import
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/path/ashwick-release.keystore
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=ashwick
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=...
godot --headless --export-release Android build/ashwick.apk
```
Updates must be signed with the **same keystore**, or phones will refuse to install over the old version. It is deliberately not in this repository.

## Layout
| Folder | Holds |
|---|---|
| `core/` | Screens, save, data loading, models, sound |
| `combat/` | Hero, skills, crowd, elites and bosses, effects |
| `world/` | Forest generator and the run |
| `town/` | Town simulation and the walkable hub |
| `ui/`, `shaders/`, `assets/` | Look and sound |
| `data/`, `content_updates/` | All content, as JSON |
| `tests/`, `tools/` | Checks and asset generators (not in the APK) |

See also `DECISIONS.md`, `CONTENT_GUIDE.md` and `LORE_BIBLE.md` (spoilers).
