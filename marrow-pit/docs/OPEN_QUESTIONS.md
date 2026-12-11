# Marrow Pit: Open Questions

Decisions needed from the owner. Each entry: question, why it matters, options, recommendation, and the milestone it blocks. Milestone numbers (M1..M11) follow `docs/ROADMAP.md`, and each "blocks" names the milestone that first needs the answer; "blocks" means the milestone cannot be finished (or starts at risk) without the answer. Answer by editing the "DECISION" line and log the outcome in `docs/DECISIONS.md`.

Legend: Rec = recommendation.

---

## 1. Monetization model
- **Question:** Premium one-time purchase, free-to-play, or premium plus optional cosmetic DLC?
- **Why:** The brief says "premium". F2P (energy timers, gacha) conflicts with a permadeath, debt-clock design and would reshape the economy and store review.
- **Options:** (a) Paid up front, no IAP. (b) Paid up front plus cosmetic/expansion DLC later. (c) Free with a one-time "full game" unlock.
- **Rec:** (a) for 1.0, architected so (b) is possible (content packs are data). No ads, no timers, no randomized paid rewards.
- **Blocks:** M11 (monetization implementation, store setup; no code impact before).
- **DECISION:** _pending_

## 2. Target devices and minimum OS versions
- **Question:** Minimum iOS and Android versions, and the lowest device we must hit 60 fps on.
- **Why:** Sets texture formats, renderer features, APK/IPA size, and the perf-test hardware.
- **Options:** (a) iOS 15+/Android 8 (API 26)+. (b) iOS 16+/Android 10 (API 29)+. (c) Newest two OS generations only.
- **Rec:** (b), with the CLAUDE.md perf target (Snapdragon 6-series / A12-class) as the floor. Verify against what Godot 4.7 export templates actually require.
- **Blocks:** M10 (Android export pipeline, perf and device matrix).
- **DECISION:** _pending_

## 3. Portrait-only vs landscape
- **Question:** Lock to portrait, lock to landscape, or support both?
- **Why:** CLAUDE.md assumes one-handed portrait reachability. Arena staging, UI layouts, and art framing differ greatly per orientation; supporting both roughly doubles UI work and QA.
- **Options:** (a) Portrait only. (b) Landscape only (arena reads better). (c) Both.
- **Rec:** (a) portrait only for 1.0; design the arena as a tall pit seen from above/side. Tablets get letterboxed portrait with a scaled UI.
- **Blocks:** M1 (project display settings), M2 (layouts).
- **DECISION:** _pending_

## 4. 2D vs 2.5D/3D creatures (and the "Blender" remark)
- **Question:** How are creatures rendered?
- **Why:** Biggest art-cost and performance driver. Scar/mutation overlays must be layered, and 60 fps on mid-range phones with < 150 draw calls is required.
- **Options:** (a) 2D skeletal/cutout (Godot `Skeleton2D`/`Polygon2D` or sprite rigs) with ink/paper shaders. (b) Pre-baked sprite sheets rendered from 3D models in Blender. (c) Real-time 3D models in Godot.
- **Rec:** (a) as the runtime approach. Cutout parts allow layered scars, mutations, and species variants cheaply and fit the ink-and-ash direction. Blender remains useful offline: author references, render turnarounds, or bake 3D to 2D sheets/normal maps for hero pieces (option b as a per-asset tool, not a pipeline requirement). Godot is the engine; Blender never ships in the game. Real-time 3D (c) is rejected for budget, memory, and battery reasons.
- **Blocks:** M2 (first creature rig and placeholders), M7 (final species art).
- **DECISION:** _pending_

## 5. Test framework dependency
- **Question:** In-house test runner, GUT, or gdUnit4?
- **Why:** CLAUDE.md requires headless tests for `core/` and forbids new addons without approval. Godot 4.7 compatibility of third-party addons must be verified.
- **Options:** (a) In-house minimal runner (`tools/run_tests.gd`, `test_*.gd` convention). (b) GUT. (c) gdUnit4 (richer, CI reporting, heavier).
- **Rec:** (a) for M1 (zero dependency, matches the planned command). Revisit if we need mocking, parameterized tests, or JUnit XML output; adopt only with your approval.
- **Blocks:** M1.
- **DECISION:** _pending_

## 6. Languages at launch
- **Question:** Which languages ship in 1.0?
- **Why:** Drives font coverage (CJK, Cyrillic), UI text-expansion testing, and translation budget. Text goes through `tr()` from day one regardless.
- **Options:** (a) English only. (b) EN + FIGS + PT-BR + RU. (c) (b) plus ZH-Hans, JA, KO.
- **Rec:** (a) at launch with the pipeline proven by a pseudo-locale and one real second language late (e.g. ES or DE); full set as post-launch updates. Choose fonts now with CJK/Cyrillic fallback in mind (see ASSETS.md).
- **Blocks:** M7 (font choice, localization pass), M11 (store listing).
- **DECISION:** _pending_

## 7. Online features, cloud save, leaderboards
- **Question:** Any network functionality in 1.0?
- **Why:** Servers, accounts, anti-cheat, and privacy law multiply scope. Permadeath makes save integrity a core promise.
- **Options:** (a) Fully offline. (b) Offline plus platform cloud save (iCloud / Google Play Games Saved Games). (c) Leaderboards and online features.
- **Rec:** (b) is a stretch goal; ship (a) first. Platform cloud save needs a conflict policy and is also a save-scum vector (see Q18). No custom backend.
- **Blocks:** M1 (SaveService design; cloud save is post-1.0 per roadmap cut list), M11.
- **DECISION:** _pending_

## 8. Analytics, crash reporting, privacy
- **Question:** Do we collect any telemetry or crash data?
- **Why:** Triggers store privacy declarations (Apple privacy labels, Google Data Safety), consent flows, and possibly third-party SDKs (a dependency needing approval).
- **Options:** (a) None; rely on store-provided crash reports (Xcode Organizer, Play Console vitals). (b) Opt-in, anonymous, first-party events only. (c) Third-party SDK.
- **Rec:** (a) for 1.0, plus a local-only on-device debug log the player can share voluntarily. Publish a short privacy policy stating no data collected.
- **Blocks:** M10 (crash reporting policy), M11 (privacy declarations); affects M1 only if we pick (c).
- **DECISION:** _pending_

## 9. Age rating, content, and store policy
- **Question:** What content intensity do we target (gore, slavery, animal death), and which rating?
- **Why:** Rating questionnaires (IARC, Apple) and store policies affect visibility and review risk. The debt-slavery theme and creature killing are central. Depicting slavery as a setting is generally allowed but must not be glorified; gore intensity and any real-world-group references need care.
- **Options:** (a) Stylized, implied violence (silhouettes, ink splatter), aim ~12+/Teen. (b) Explicit gore, 17+/Mature. (c) Toggle for gore detail.
- **Rec:** (a) with (c) as a settings toggle ("graphic detail: implied/full") defaulting to implied. Fictional world, no real-world ethnic or religious references, the slavery theme treated critically. Run the rating questionnaires early, not at submission.
- **Blocks:** M5 (verdict presentation and tone playtest), M11 (rating questionnaires).
- **DECISION:** _pending_

## 10. iOS build pipeline
- **Question:** Who builds and signs iOS, and on what machine?
- **Why:** iOS export needs macOS, Xcode, and an Apple Developer Program account (USD 99/yr); it cannot be produced in this container. Google Play needs a developer account (one-time fee) and a signing keystore/Play App Signing.
- **Options:** (a) Owner's Mac builds locally. (b) Hosted macOS CI runner. (c) Android first, iOS after M10.
- **Rec:** (a) for early on-device checks plus a documented export script; (b) only if needed later. Create both store accounts now; verification can take days. Never commit keystores or certificates.
- **Blocks:** M10 (Android export spike, iOS steps), M11 (iOS builds, TestFlight, Play internal track).
- **DECISION:** _pending_

## 11. Art and audio sourcing
- **Question:** Who makes the final art and audio: you, commissioned artists, asset packs, or AI-generated?
- **Why:** Dominates budget and schedule. Licensing and store disclosure rules for AI content are evolving (e.g. Steam-style disclosures, and some storefronts and artist communities are hostile). Asset provenance must be trackable (see licensing tracker in ASSETS.md).
- **Options:** (a) Commissioned illustrator and composer. (b) Licensed packs plus custom overlay work. (c) AI-assisted concepts with human final art. (d) Procedural/CC0 placeholders only until funded.
- **Rec:** (d) now; target (a) for creatures, key art, and music, and (b) for SFX. Use AI only for internal concept exploration, not shipped assets, unless you decide otherwise and accept the disclosure and legal risk.
- **Blocks:** M7 (final art), M8 (audio); placeholder plan covers M1-M6; M11 (placeholder audit).
- **DECISION:** _pending_

## 12. Font choices
- **Question:** Approve the font direction (open-license display + body).
- **Why:** Fonts are hard to swap late (metrics, localization coverage, licensing). Needs Latin, Cyrillic, and a CJK fallback if Q6 expands.
- **Options:** (a) OFL display + OFL body (see ASSETS.md candidates). (b) Purchased commercial fonts. (c) Custom lettering for logo only plus OFL for everything else.
- **Rec:** (c): OFL fonts for UI, a custom or heavily modified logo. Final font license must be verified against the upstream source before adoption.
- **Blocks:** M7 (theme and typography; M2 uses placeholder fonts).
- **DECISION:** _pending_

## 13. Name and trademark check for "Marrow Pit"
- **Question:** Is "Marrow Pit" clear to use as the title, app ID, and store listing name?
- **Why:** Changing the name late means new bundle IDs, icons, store pages. Store names must be unique per store.
- **Options:** (a) Proceed after a trademark and store search. (b) Choose a fallback subtitle ("Marrow Pit: Lanista of Vael"). (c) Rename now.
- **Rec:** (a) now (USPTO/EUIPO/WIPO databases, App Store and Play search, domain and social handles); use (b) as a differentiator regardless. I cannot give legal advice; consult a professional if the search is not clean.
- **Blocks:** M10 (bundle ID in export presets), M11 (store listing).
- **DECISION:** _pending_

## 14. Crowd verdict mechanic specifics
- **Question:** Is the crowd's vote pure simulation, or can the player influence it (showmanship, patron pressure, bribes, timed flourishes)?
- **Why:** Defines the central moral beat, the favor economy, and how deterministic and testable the verdict is.
- **Options:** (a) Fully simulated from favor, bout quality, and creature history; the player only chooses to follow or defy it. (b) Simulated plus bounded player influence (spend favor or marrow-light to sway). (c) Player-timed flourish minigame.
- **Rec:** (b) with a visible, deterministic formula (seeded `crowd` RNG stream) so outcomes are explainable; no real-time minigame.
- **Blocks:** M5 (verdict system).
- **DECISION:** _pending_

## 15. Difficulty and permadeath options
- **Question:** Offer difficulty modes, e.g. an optional "Mercy Mode"?
- **Why:** Permadeath is core, but a harsh game risks reviews and accessibility. Mode choice also affects achievements and balance testing.
- **Options:** (a) One mode only. (b) Standard (permadeath) plus Mercy Mode (e.g. a creature at 0 HP is "maimed" with a permanent scar instead of dying, once per creature, or a longer debt clock). (c) Granular sliders.
- **Rec:** (b), chosen at new game, changeable only toward harder, flagged in the save. Keep Standard as the default and the intended experience.
- **Blocks:** M5 (permadeath handling), M6 (difficulty presets).
- **DECISION:** _pending_

## 16. Save-scum policy
- **Question:** How do we treat players reloading to undo deaths?
- **Why:** The brief mandates autosave on state boundaries and backups, which inherently limits scumming but backups/cloud restore can reopen it. Needs a stance for design and trust.
- **Options:** (a) Single autosave, overwritten at boundaries; backup only for corruption recovery. (b) Allow one manual "rewind to start of week" per season (a one-time save-scum) as a Mercy Mode feature. (c) Unrestricted manual saves.
- **Rec:** (a) for Standard, (b) for Mercy Mode. Backup slot is crash recovery only, not exposed as a rewind. Align cloud-save conflict handling (Q7).
- **Blocks:** M1 (SaveService behavior), M6 (any rewind feature).
- **DECISION:** _pending_

## 17. Target session length
- **Question:** How long should one play session and one in-game week take?
- **Why:** Affects pacing of the weekly loop, number of interactions per phase, autosave cadence, and mobile battery/interruption design.
- **Options:** (a) 5 to 10 minutes per week-loop (commute-friendly). (b) 15 to 25 minutes. (c) 30+ minutes.
- **Rec:** (a)/(b): a full week in 10 to 15 minutes, with every phase resumable mid-way. About 25 to 35 hours for a campaign season is plausible; confirm against the GDD.
- **Blocks:** M3 (expedition pacing), M6 (campaign pacing and balance).
- **DECISION:** _pending_

## 18. Narrative amount
- **Question:** How much story, and is any of it voiced?
- **Why:** Voice acting is expensive and locks localization; text volume drives translation cost and UI.
- **Options:** (a) Text only, short beats (creditor and patron barks, event vignettes, a few hundred to ~2,000 lines). (b) Text plus a few voiced key moments. (c) Fully voiced.
- **Rec:** (a): text-only with strong sound design and portrait art. Optional narrator stingers can be reconsidered post-launch.
- **Blocks:** M6 (events/narrative content).
- **DECISION:** _pending_

## 19. Additional items I recommend you decide
- **Accessibility scope:** CLAUDE.md lists the features; confirm screen-reader (TalkBack/VoiceOver) support is out of scope for 1.0 or required. Rec: out of scope for 1.0 if Godot 4.7 support is limited; verify. **Blocks:** M7.
- **Gamepad/keyboard support:** Rec: not in 1.0 (phone-only). **Blocks:** none.
- **Tablets and foldables:** Rec: supported via scaled portrait layout, no bespoke tablet UI. **Blocks:** M7 (aspect-ratio and safe-area support).
- **Game title in different locales and store listing text:** Rec: decide with Q6. **Blocks:** M11.

## 20. Godot version pin (4.7.x vs 4.8)
- **Question:** Pin the project to Godot 4.7.x, or move to 4.8?
- **Why:** `docs/GODOT_47_NOTES.md` reports 4.7 stable (4.7.2-stable, 18 Aug 2026) and a 4.8-stable listing dated 10 Dec 2026 on the archive page, preceded by 4.8-rc3. The 4.8 listing was not cross-checked on a second source. CLAUDE.md and the roadmap assume 4.7. Test addons, export templates, and API facts are tied to the version.
- **Options:** (a) Pin 4.7.x (latest 4.7 patch) in `tools/GODOT_VERSION`. (b) Adopt 4.8 after verifying release and migration notes. (c) Pin 4.7.x now, reassess 4.8 after 1.0 or at a milestone boundary.
- **Rec:** (a)/(c): pin 4.7.x unless you want 4.8; verify 4.8 independently before any switch.
- **Blocks:** M1 (first task is obtaining the binary and recording the version).
- **DECISION:** _pending_
