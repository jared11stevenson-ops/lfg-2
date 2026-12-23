# APPROVAL RATING

A third-person stealth-action game in Godot 4.7. Original world, characters, art, music and story, in the genre of dark satires about corporate-owned superheroes.

You are **Ines Calloway**, a claims adjuster who signed the form calling 112 deaths on Larkin Street "an act of God". Halcyon Group owns the heroes, the news and the insurance. Its heroes are only as strong as their approval rating, so bring the rating down.

## Run it
Open this folder in **Godot 4.7+** and press F5 (first import takes a moment). Needs a Vulkan / D3D12 / Metal GPU. If it runs slowly: Settings > Graphics.
It is a self-contained project; the game in the repository root is separate and untouched.

## Controls
| | Keyboard / mouse | Gamepad |
|---|---|---|
| Move / sprint | WASD / Shift | Left stick / L3 |
| Aim / fire / reload | RMB / LMB / R | LT / RT / X |
| Dodge / crouch | Space / C | B / R3 |
| Take down / interact | F / E (hold) | Y / A |
| Feedback charge / Focus | Q / V | LB / RB |
| Weapons | 1-3, wheel | D-pad |

## Loop
Sneak or fight to a terminal, hijack the broadcast, watch Halcyon's approval fall. A boss's shield *is* public approval: hijack a relay to collapse it, hurt them while exposed, three times over. Hidden evidence (4 per mission) buys upgrades and decides the ending.

## How it is made
No third-party art or audio. `tools/gen_chars.py` sculpts and skins every character as a signed distance field; `tools/bake.gd` turns them into meshes with LODs; `tools/gen_audio.py` synthesizes all sound and music; `tools/portraits.gd` + `gen_posters.py` make the billboards. Animation is procedural (IK gait, weapon handling, Verlet ragdolls). Fonts: Anton and Barlow Condensed (SIL OFL, licences in `assets/fonts`).

## Tests
```
godot --headless --fixed-fps 60 -- --flow      # menus, input, cutscenes, death, bosses, endings
godot --headless --fixed-fps 60 -- --bot=0     # a bot plays mission 0, 1 or 2 start to finish
```
