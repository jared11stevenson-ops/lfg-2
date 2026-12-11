# Marrow Pit: Asset Inventory (1.0)

Everything needed to ship 1.0. All assets are referenced by manifest ID (see "Asset manifest") so a real asset drops in with no code change (CLAUDE.md rule 7). Milestone priorities (P0 needed for M-x) are reconciled with `docs/ROADMAP.md` (milestone that first needs the item; final art lands in M7, all audio in M8). Counts are targets, not final.

Conventions used below:
- **Placeholder (PH):** what we use now. Procedural means generated in code/shader or by a tool script into `assets/placeholder/`; CC0 means a public-domain-dedicated pack, tracked in the licensing table.
- **Rendering baseline:** 2D skeletal/cutout (see OPEN_QUESTIONS Q4), portrait orientation (Q3). Reference canvas 1080x1920, scaled by the Godot stretch settings.
- Texture compression: ASTC (iOS and modern Android) with ETC2 fallback; keep source PNG/PSD/Krita files outside the shipped `assets/` import path (`art_src/`, not committed if large).

---

## 1. Art

### 1.1 Creature sprite sets (8 species)
- **Purpose:** Playable/fightable creatures across enclosure, expedition, arena, verdict.
- **Spec:** Cutout parts per species (body, head, 2 to 4 limb pairs, tail/extras), 2048 px max atlas per species at 1x, rig as `Skeleton2D` or sprite hierarchy. Pivot at feet. Animations: idle, walk, attack x2, hurt, die, victory, fed/sleep (about 8 clips, 12 to 24 fps authoring, interpolated). PNG source, imported with ASTC. One atlas per species plus one shared overlay atlas.
- **Overlay layers (data-driven):** scars (per body region, 3 severities x ~6 regions), mutation overlays (about 5 to 8 per species, shared where possible), bone/armor trophies, eye glow masks, a dried-blood mask. Overlays are separate textured polygons registered to the rig, never baked into the base.
- **Quantity:** 8 species, about 150 to 220 distinct parts total including overlays.
- **Priority:** P0 for M2 (3 species; M1 seed has 1), P1 for M3 (5 species) and M4 (all 8), final for M7.
- **Placeholder plan:** Procedural silhouettes drawn with `Polygon2D` shapes, ink-style shader (threshold + paper noise), distinct silhouette and hue per species; scars as procedural stroke decals. IDs: `art.creature.<species>.base`, `art.creature.<species>.overlay.scar_<region>_<n>`, `art.creature.<species>.overlay.mut_<id>`.
- **Sourcing:** Commissioned illustrator + rigger (preferred); Blender offline for turnarounds or 3D-to-2D baked reference sheets; CC0 creature packs for tests only (style mismatch likely). AI concepts internal only (OPEN_QUESTIONS Q11).

### 1.2 Enclosure backgrounds (x5)
- **Purpose:** Living habitat scenes the player tends; neighbors and marrow level alter dressing.
- **Spec:** 1080x1920 base, 3 parallax-free layers (back, mid, fore) plus a dressing sheet (food bowls, bones, marrow veins, damage states). Reduce-motion safe (no mandatory parallax). Atlas per habitat, 2048 px.
- **Quantity:** 5 habitats x (3 layers + about 12 dressing pieces).
- **Priority:** P0 for M2 (2 habitats), P1 for M3 (zones) and M6 (full 5), final for M7.
- **Placeholder plan:** Procedural gradient + noise silhouettes in a shader, tinted per habitat. IDs: `art.habitat.<habitat>.layer_back|mid|fore`, `art.habitat.<habitat>.dressing`.
- **Sourcing:** Commissioned; CC0 texture sets as base for ash/stone materials.

### 1.3 Arena
- **Purpose:** The pit, sand/bone floor, walls, gate, lighting states, blood decal layers.
- **Spec:** 1080x1920 tall pit view, floor tile atlas, wall, gate and gate-open states, 4 lighting palettes (day, dusk, marrow-surge, final), decal atlas (blood, scorch, claw marks) with pooled decals.
- **Quantity:** about 25 pieces.
- **Priority:** P0 for M4, final for M7.
- **Placeholder plan:** Procedural dark ellipse floor, flat polygon walls, decal quads. IDs: `art.arena.floor`, `art.arena.wall`, `art.arena.gate_closed|open`, `art.arena.decals`.
- **Sourcing:** Commissioned; Blender-rendered base geometry baked to 2D is a viable option.

### 1.4 Crowd silhouettes
- **Purpose:** Faceless crowd reacting to bouts and verdicts.
- **Spec:** About 12 pose silhouettes (cheer, jeer, thumbs/hands for verdict, still), 3 body variants, single-channel mask tinted by palette; GPU-instanced or `MultiMesh`, pooled. Silhouette-only keeps draw calls low.
- **Quantity:** 36 shapes in one 1024 atlas.
- **Priority:** P0 for M4 (40 silhouettes in arena perf check), verdict poses M5, final for M7.
- **Placeholder plan:** Procedural capsule-and-circle silhouettes. IDs: `art.crowd.silhouettes`.
- **Sourcing:** Commissioned or self-made vector shapes (low cost).

### 1.5 UI kit
- **Purpose:** Panels, buttons, tabs, meters, tooltips, dialogs, toggles, sliders, tap-feedback, 9-slice frames, verdict UI.
- **Spec:** Godot `Theme` resource; 9-slice textures; tap target >= 48 dp; light and high-contrast variants; every state has non-color cues (icon/pattern). Single UI atlas at 2048 px.
- **Quantity:** about 60 elements x 2 themes (standard, high contrast).
- **Priority:** P0 for M2, final for M7.
- **Placeholder plan:** `StyleBoxFlat` generated theme from data. IDs: `art.ui.theme.default`, `art.ui.theme.high_contrast`, `art.ui.panel.<name>`.
- **Sourcing:** In-house design in Godot plus a commissioned frame/ornament set. CC0 UI packs as scaffolding.

### 1.6 Icons
- **Purpose:** Stats, mutations (about 40), items (serums, trophies, bones, food), statuses, currencies, orders, navigation, settings, accessibility symbols.
- **Spec:** 128x128 source (displayed 48 to 96 dp), single-color silhouette plus accent; SVG source, rasterized PNG atlas (1024 px). Distinguishable by shape alone.
- **Quantity:** about 200.
- **Priority:** P0 for M2 (core set), complete by M7.
- **Placeholder plan:** Procedural glyphs (letter or simple shape in a circle) auto-generated from the ID. IDs: `art.icon.<domain>.<name>`.
- **Sourcing:** Commissioned; game-icons.net (CC BY 3.0, attribution required) as a stopgap; verify each icon's license and record it.

### 1.7 Portraits (patrons, creditor, NPCs)
- **Purpose:** Dialogue and event presentation.
- **Spec:** 768x1024, bust, ink style, 3 expressions each (neutral, pleased, hostile), PNG, one atlas per 4 characters.
- **Quantity:** Creditor (4 states) + 6 patrons x 3 + about 6 NPCs x 2 = about 34.
- **Priority:** P1 for M5 (creditor) and M6 (3 patrons), final for M7.
- **Placeholder plan:** Generated silhouette bust with a symbol per character. IDs: `art.portrait.<char>.<expression>`.
- **Sourcing:** Commissioned illustrator.

### 1.8 App icon, splash, store art
- **Purpose:** Store presence.
- **Spec:** iOS 1024x1024 (no alpha), Android adaptive icon (foreground/background 432x432 safe zone 66%) plus monochrome layer, splash 1080x1920, Play feature graphic 1024x500, screenshots: iPhone 6.7" and 6.5" (1290x2796/1284x2778), iPad if supported, Android phone portrait 1080x1920, minimum 4 to 8 per store.
- **Quantity:** icon set + 1 splash + 1 feature graphic + about 6 screenshots per size class.
- **Priority:** P2 for M11.
- **Placeholder plan:** Generated bone-white mark on ash-black. IDs: `art.brand.icon`, `art.brand.splash`.
- **Sourcing:** Commissioned key art; screenshots captured from the game.

### 1.9 Shaders and VFX
- **Purpose:** Ink/paper look, vignette, hit flashes, marrow-light glow, blood.
- **Spec:** Canvas-item shaders compatible with the Mobile renderer; flashes and shakes gated by reduce-motion; particles pooled.
- **Quantity:** about 10 shaders, about 15 VFX.
- **Priority:** P0 for M2 (ink shader), hit/blood VFX P1 for M4, rest by M7.
- **Placeholder plan:** In-house shaders (these are code assets, not placeholders). IDs: `fx.<name>`.
- **Sourcing:** In-house.

---

## 2. Audio

**Global specs:** Source WAV 48 kHz 24-bit; ship OGG Vorbis (quality about 5) for music/ambience, and OGG or WAV (16-bit) for short SFX. Loudness targets: music -18 LUFS integrated (range -20 to -16), ambience -24 LUFS, SFX peaks around -3 dBTP with short-term loudness consistent per category, UI sounds -22 LUFS, stingers -16 LUFS; master true peak <= -1 dBTP. Loops must be sample-accurate with loop points set in import (loop start/end in samples, noted in the manifest). Audio buses: Master, Music, Ambience, SFX, UI, Crowd, Voice (reserved).

### 2.1 Music
| ID | Purpose | Length | Priority |
|---|---|---|---|
| `mus.title` | Title/menu | 90 s loop | P1 (M8) |
| `mus.hub` | City/hub | 2 min loop | P1 (M8) |
| `mus.enclosure` | Enclosure care (calm, uneasy) | 2 min loop | P1 (M8) |
| `mus.expedition` | Expedition | 2 min loop | P1 (M8) |
| `mus.arena_low` / `mus.arena_high` | Bout, two intensity layers (stems) | 90 s loop each | P0 (M8) |
| `mus.verdict` | Verdict tension | 60 s loop | P1 (M8) |
| `mus.death` / `mus.mercy` | Stingers | 10 to 15 s | P1 (M8) |
| `mus.final_tournament` | Season finale | 3 min | P2 (M8) |
| `mus.credits` | Credits | 2 min | P3 (M11) |
- **Quantity:** about 12 pieces (about 25 to 30 minutes).
- **Placeholder plan:** Procedural drone/pad generator (`AudioStreamGenerator` or short CC0 loops), same IDs, same bus. Looping handled by the manifest `loop` fields.
- **Sourcing:** Commissioned composer (preferred); licensed library music; Kevin MacLeod / CC0 packs for scaffolding only after license check.

### 2.2 Ambience
- **Purpose:** Per habitat (5), arena crowd bed, city, expedition biomes (about 3), menu.
- **Spec:** 60 to 120 s seamless stereo loops, -24 LUFS.
- **Quantity:** about 12. `amb.habitat.<habitat>`, `amb.arena.crowd_bed`, `amb.city`, `amb.expedition.<biome>`.
- **Priority:** P1 for M8.
- **Placeholder plan:** Filtered procedural noise per ID.
- **Sourcing:** CC0 field recordings plus custom layering; commissioned.

### 2.3 Sound effects
| Category | Examples | Count |
|---|---|---|
| UI | tap, confirm, back, error, toggle, tab, purchase, page | 20 |
| Combat impacts | hit light/heavy x materials, block, crit, miss | 40 |
| Creature actions | footstep sets, lunge, bite, claw, tail, roar-attack | 40 |
| Death/injury | scar, bone crack, collapse, bleed | 15 |
| Enclosure | feed, water, latch, breach alarm, marrow pulse, door | 25 |
| Expedition | trap, net, tracking, capture, escape | 20 |
| Economy | coin, bones, serum, craft, claim by creditor | 15 |
| Arena ambience events | gate, bell, sand, torch | 10 |
| Notifications and stingers | week start, debt due, level up | 10 |
- **Quantity:** about 195, with 2 to 4 variations for repeating sounds (included in counts above).
- **Priority:** P0 UI/combat for M8; rest P1 for M8.
- **Placeholder plan:** Procedural synthesized blips/noise bursts (`sfx_gen` tool) or CC0 packs; IDs `sfx.<category>.<name>`; manifest supports a variant list so adding variations is data-only.
- **Sourcing:** Licensed SFX libraries; CC0 (Kenney, freesound CC0-filtered); custom foley for signature sounds.

### 2.4 Crowd: roar / jeer / silence
- **Purpose:** The verdict's emotional core.
- **Spec:** Layered stems per reaction (roar, jeer, gasp, chant, hush) at 3 intensities, each 4 to 8 s, plus a seamless crowd-silence "room tone" (0 to -inf fades handled by the audio system). Stereo wide. Crowd bus has its own volume and a reduce-intensity accessibility option.
- **Quantity:** about 20 clips. `sfx.crowd.<reaction>.<intensity>`, `sfx.crowd.silence`.
- **Priority:** P0 for M8.
- **Placeholder plan:** Filtered-noise swells shaped by envelope.
- **Sourcing:** Custom recording or licensed crowd libraries; layering by sound designer.

### 2.5 Creature vocalizations
- **Purpose:** Species identity: idle, alert, attack, hurt, death, content, distress.
- **Spec:** Mono 48 kHz, 7 sounds x 2 variations per species, normalized per species group.
- **Quantity:** 8 species x about 14 = about 112.
- **Priority:** P1 for M8.
- **Placeholder plan:** Pitched synthesized grunts per species (procedural generator parameterized by species id). IDs: `sfx.creature.<species>.<event>`.
- **Sourcing:** Custom sound design (layered animal recordings, heavily processed); sound libraries.

---

## 3. Fonts

- **Needs:** One display face (titles, creature names, verdict banners), one highly legible body face (UI, long text), both with Latin + Latin Extended, Cyrillic if Q6 includes RU, and a CJK fallback if Q6 includes ZH/JA/KO. Text scaling 80 to 200% and high-contrast must stay legible.
- **Recommendations (verify license and glyph coverage against the upstream source before adopting; I could not verify availability from this environment):**
  - **Display candidate: Cinzel** (SIL OFL). Roman-capitals inscriptional feel; Latin only (limited Cyrillic via Cinzel variants); alternative **IM Fell** family (OFL, period printing texture, Latin only) for a grimier look.
  - **Body candidate: Noto Serif or Noto Sans** (SIL OFL) for guaranteed Latin + Cyrillic + Greek coverage, plus the matching **Noto Sans/Serif CJK** (SC/JP/KR; OFL, large files, tens of MB) as a fallback subset. Alternative: **Source Sans 3** (OFL, Latin/Cyrillic/Greek).
- **CJK/Cyrillic notes:** Display faces rarely cover Cyrillic or CJK, so configure a fallback chain (`FontVariation` + fallback list in the Theme) and test mixed-script strings. CJK fonts are large; subset to used glyphs for shipped builds or ship per-language downloads to protect the size budget. Check that UI line heights survive fallback fonts' taller metrics.
- **Quantity:** 2 families (about 4 to 6 weights/styles), +1 CJK fallback family if applicable.
- **Priority:** P0 for M2 (placeholder), final for M7.
- **Placeholder plan:** Godot's built-in default font behind `font.display` and `font.body` IDs; swapped via the manifest.
- **Sourcing:** Google Fonts / upstream OFL repos; keep the OFL license text and attribution in credits.

---

## 4. Localization

- **Purpose:** All player-facing text via `tr()` keys (`DOMAIN_SUBJECT_FIELD`).
- **Spec:** Source CSV or PO in `data/localization/`, one file per language; plural/gender forms where needed; placeholders like `{name}` named, not positional; a pseudo-locale (accented, +40% length) for layout tests; RTL not in scope for 1.0 (confirm). Text budget: about 6,000 to 10,000 words EN excluding event vignettes if Q18 = text-only.
- **Quantity:** EN source + the language set chosen in Q6.
- **Priority:** P0 for M1 (pipeline and key convention), content grows each milestone, translation P2 (pseudo-locale and one test language in M7; further languages are on the cut list).
- **Placeholder plan:** English strings with pseudo-locale generated by a tool; missing-key detection in CI. IDs are the keys themselves.
- **Sourcing:** In-house EN; professional translators for launch languages (not machine translation alone) with a glossary (creature, mutation, "marrow-light", "lanista").

---

## Asset manifest

Single registry file `data/assets/asset_manifest.json` (validated against `data/schemas/asset_manifest.schema.json`, loaded by `ContentDB`/an asset resolver). Code and data refer to `art_id` / `sfx_id` only. A real asset replaces a placeholder by editing `path`/`source`/`status` here.

```json
{
  "schema_version": 1,
  "assets": [
    {
      "id": "art.creature.ash_hound.base",
      "type": "texture_atlas",
      "status": "placeholder",
      "path": "res://assets/placeholder/creatures/ash_hound_base.tres",
      "fallback": "art.generic.missing",
      "tags": ["creature", "ash_hound"],
      "license_id": "LIC-0001"
    },
    {
      "id": "mus.arena_low",
      "type": "audio_stream",
      "status": "final",
      "path": "res://assets/audio/music/arena_low.ogg",
      "bus": "Music",
      "loop": { "start_sample": 0, "end_sample": 4320000 },
      "lufs_target": -18,
      "license_id": "LIC-0042"
    },
    {
      "id": "sfx.combat.hit_heavy",
      "type": "audio_variants",
      "status": "placeholder",
      "variants": [
        "res://assets/placeholder/sfx/hit_heavy_1.ogg",
        "res://assets/placeholder/sfx/hit_heavy_2.ogg"
      ],
      "bus": "SFX",
      "license_id": "LIC-0003"
    },
    {
      "id": "font.display",
      "type": "font",
      "status": "placeholder",
      "path": "res://assets/placeholder/fonts/default.tres",
      "fallbacks": ["font.body"],
      "license_id": "LIC-0004"
    }
  ]
}
```

Rules: `status` is `placeholder` or `final`; CI fails on a `final` asset without a `license_id` or a missing file; release builds warn on any `placeholder` (fail on a release candidate). Missing IDs resolve to `art.generic.missing` and log, never crash.

### Naming convention
- **IDs:** `snake_case`, dot-namespaced `<kind>.<domain>.<subject>[.<variant>]` where kind is `art`, `mus`, `amb`, `sfx`, `font`, `fx`. Example: `art.icon.mutation.bone_spurs`.
- **Files:** `snake_case`, mirror the ID, under `assets/<kind>/<domain>/` (real) or `assets/placeholder/<kind>/...` (stand-ins). Example: `assets/art/icons/mutation_bone_spurs.png`.
- **Variants:** suffix `_1`, `_2`; sizes `@2x` only if not handled by import.
- **Source files** (PSD, KRA, BLEND, DAW sessions) stay outside the shipped import path and are logged in the tracker.

---

## Licensing tracker (template)

Maintain as `docs/LICENSES.md` or `data/assets/licenses.csv`; every shipped asset points to one row via `license_id`.

| license_id | Asset IDs / files | Creator / source | Source URL | License (SPDX) | Attribution required? | Attribution text | Commercial use OK? | Modifications allowed? | Date acquired | Proof (receipt, contract, link) | AI-generated? (tool, date) | Verified by | Status |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| LIC-0001 | `art.creature.ash_hound.*` | In-house procedural | n/a | Project-owned | No | n/a | Yes | Yes | YYYY-MM-DD | n/a | No | | placeholder |
| LIC-0002 | _example_ icon pack | Name | URL | CC-BY-3.0 | Yes | "Icons by X, CC BY 3.0" | Yes | Yes | YYYY-MM-DD | link | No | | review |
| LIC-0003 | _example_ SFX | Name | URL | CC0-1.0 | No | n/a | Yes | Yes | YYYY-MM-DD | link | No | | ok |
| LIC-0004 | `font.*` | Name | URL | OFL-1.1 | Per license (keep license text) | Credits entry | Yes | Yes, rename if modified | YYYY-MM-DD | link | No | | review |

Status values: `placeholder`, `review`, `ok`, `rejected`. Release gate: every row used in a shipped build is `ok`, and attribution text is surfaced in the in-game credits screen.
