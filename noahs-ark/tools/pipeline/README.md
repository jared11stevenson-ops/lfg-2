# Character pipeline

Sculpt, correct, texture, rig, then a pass/fail gate in Godot. A model that fails any rule is not used.

**Noah is the approved standard for every human in the game.** The other people use the same base, cloth simulation, skin, hair-card and eye
methods, the same limits (32,000 triangles, 12 MB, 2048 px) and are compared side by side with `models/noah.glb` before they are accepted.

| Stage | Lion | Noah |
|---|---|---|
| 1-2 Fuse parts into one sculpt | `lion_build.py` (lioness sculpt reshaped into a heavy male body), `lion_canon.py` and `lion_head.py` (statue's head squared up, given real eyes and fused on) | `noah_build.py` (aged anatomical base; tunic and mantle draped by cloth simulation) |
| Check against references | `look3.py`, `gameview.mjs` | `look2.py`, `gameview.mjs` |
| 3a Retopology, UVs, bakes | `lion_bake.py` | `noah_bake.py` |
| 3b Colour, roughness, relief | `lion_paint.py` | `noah_paint.py` |
| 3c-4 Hair, skeleton, clips, GLB | `lion_rig.py` (also parts the lips and adds mouth, teeth, tongue) | `noah_rig.py` |
| Gate | `validate.gd` | `validate.gd` |

Hair must be drawn without flipping its shading on back faces (see `gameview.html`), or locks seen from behind turn dark.

Needs Node, Blender 5 as a Python module (`bpy`, plus numpy, scipy and pillow) and Godot 4.4.

Judge colour in `gameview.mjs`, which copies the game's sun, sky light and tone curve. Godot's test scene shows hair darker, and Blender ignores
back-face culling, which is how inside-out eyes once went unnoticed.

`lion_shape.py` holds what the lion scripts share: head position, eyelids, lip line, hairline, hair direction and mane colours. Change looks there.

    python lion_canon.py statue.glb work && python lion_build.py lioness.glb work && python lion_head.py work/canon.npz work && python lion_bake.py work && python lion_paint.py work && python lion_rig.py work lion.glb

    godot --headless --path <any project> --script validate.gd -- model.glb 32000 walk,idle

The gate checks triangle, surface, bone, texture and file-size limits, broken normals, missing skin weights, and then plays every clip:
the skeleton must really move, feet may not sink or float, triangles may not tear, and the loop must close. Eyes must face outward.

## The other animals and people

The 29 other animals share one data-driven build. `beasts.py` holds one entry per kind: joint marks, gait class, colour work and any added horns, manes or wings.

    python beast_prep.py ...              # source sculpt -> workdir/<id>.blend, upright, facing forward, to scale
    python beast.py sheep workdir outdir  # fuse, bake, paint, rig, animate -> <id>.glb and pack/<id>.bin   (add `fresh` to bake again)
    python feet.py pack/*.bin             # how far every foot is from the ground, clip by clip

People come from `folk.py`: one entry each for skin, hair, beard, robe and mantle. They run through Noah's own scripts with `PERSON` set to the entry, then `glb2pack.py`.

The game streams `models/pack/*.bin`: three levels of detail, one texture set and the clips, 0.4 to 1.2 MB a kind. `js/world/creatures.js` reads them.
`models/pack/faces.webp` holds the menu portraits; make it again with `node tools/faces.mjs` after changing a model.

## Credits

Source sculpts. Every one was checked by eye to be the animal it stands for. All were changed: reshaped, retopologised, repainted, rigged and animated.
**The CC BY names must stay visible in the game** (Scripture page, from `js/sim/credits.js`).

| Used for | Work | Author | Licence |
|---|---|---|---|
| Ape | [Chimpanzee (male)](https://sketchfab.com/models/62d7f89a88184d7499ec8ee07339d151) | Dr. Keith Chan | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Bear | [Bear](https://sketchfab.com/models/ce0d5eb86cf5459bb6bd20244cb44b27) | Nyilonelycompany | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Boar | [Boar](https://sketchfab.com/models/fdd9a3b960994ee3938f3ae45c2bcb37) | Polynudj | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Camel | [Camel 1](https://sketchfab.com/models/306bbbfa962a4a7ab22b701f6458f96c) | MOHMAX1 | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Crane | [Green Heron](https://sketchfab.com/models/b9619b2832414d54ad59786f008a41ea) | Little Ground-jay | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Crocodile | [American Alligator - Blender File](https://sketchfab.com/models/9da4203cf820465eb9499df27b84c027) | Jeremy E. Grayson | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Dove | [Dove Roman white](https://sketchfab.com/models/cc36e7c5445a4270b301f7ef938e671a) | darwinmuseum.ru | CC0 |
| Eagle | [Golden eagle](https://sketchfab.com/models/dd0552b1f93b441cbdd626a5b2abebbf) | Virtual Museums of Małopolska | CC0 |
| Elephant | [Elephant Animation Idle](https://sketchfab.com/models/a8e7e10f005f4baab0a2f5079d759fcd) | GremorySaiyan | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Fox | [funny fox](https://sketchfab.com/models/4cea3a36c24c44dd8843160f1a797255) | Paleo Modelist | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Giraffe | [girafe](https://sketchfab.com/models/bcdf8a1419e74e6093df6ce21387cf74) | Erina eka syaharani | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Goat and wild goat | [Goat](https://sketchfab.com/models/2624ac2ce2364930ba2d5f70eb7aa1ea) | hendrikReyneke | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Hare | [Rabbit](https://sketchfab.com/models/073eef14ae3c4d06808498c3ba895e67) | Dakota.Hinkle | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Hart | [deer_full body](https://sketchfab.com/models/2205809f7e61444db62640b2d02c89f3) | zcxsad1 | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Hippo | [Hippos](https://sketchfab.com/models/c0e0422d554a437083a306654977d1a6) | thunders14 | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Horse | [HORSE [DRAFT HORSE]](https://sketchfab.com/models/725065392aad4b04b7a172f8cd965497) | BlueMesh | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Leopard | [jaguar](https://sketchfab.com/models/91c61c329d2a4668816f81f08dfcd492) | Ear.Rodriguez | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Lion body and lioness | [Free strong lioness - 4k](https://sketchfab.com/models/84d56e6cfcf247cb8fe468312f371677) | Pebegou (Pedro B. Goulart) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Lion, head | [Löwe](https://sketchfab.com/models/4522a4cdc1c14190bf1a8811fa27da32) | noe-3d.at | CC0 |
| Ostrich | [Ostrich Less LP](https://sketchfab.com/models/c4c36da309374d88afe4a751b78d02f7) | juansalasheredia | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Ox | [Cow frame test](https://sketchfab.com/models/c5782e43dcf442718a25b49bed00f582) | Nyilonelycompany | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Peacock | [Green peafowl female](https://sketchfab.com/models/96132a1208674c6998791cf102abda4d) | darwinmuseum.ru | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Raven | [Crow](https://sketchfab.com/models/45a169ef98804f06a9b7a4af1a04d6f9) | zixisun02 | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Rhino | [Animated Rhinoceros Walking Animal Loop](https://sketchfab.com/models/32abc12d4fe44bd0b116b294194d9615) | LasquetiSpice | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Serpent | [Snake 3d](https://sketchfab.com/models/3c3b3835a48b4ba5a0d455e26184e7ca) | Talha Riaz | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Sheep | [Sheep](https://sketchfab.com/models/67abff7459f34afca11e3effab62c761) | hendrikReyneke | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Tiger | [Tiger](https://sketchfab.com/models/10cf99350bfe4435a75868381a61abad) | daniel.jibi | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Tortoise | [Giant Tortoise, Beauval Zoo, Fr. (Smoothie 3D)](https://sketchfab.com/models/282c8c0383ba4f8d8dc07d38e2b1b766) | Thomas Flynn | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Wolf | [Grey Wolf (Rigged and Animated)](https://sketchfab.com/models/56de4df672654ed599777d2980bf0f53) | rhcreations | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| Zebra | [Zebra](https://sketchfab.com/models/60c2a1b0a3004c979fdb1ed1152ac018) | hendrikReyneke | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| People | Human Base Meshes v1.4.1 | Blender Studio | CC0 |

Skin and clothing are generated by code. No photograph of a real person was used.
