# Marrow Pit: Game Design Document

Version 0.1 (Phase 0 draft). Platform: iOS and Android, portrait. Engine: Godot 4.7, typed GDScript, Mobile renderer. Model: premium paid, single player, offline.

Conventions used in this document:

- Every number is a **starting value** and is labelled **TUNABLE** unless marked **FIXED**. TUNABLE values live in `data/` (never in code) and are expected to move during playtests. FIXED values are design rules that other systems depend on.
- IDs are `snake_case` and namespaced (`creature.ash_hound`, `mutation.bone_spurs`). Player-facing text uses `tr()` keys.
- "Marks" are coin. "Bones" are crafting material. "Favor" is the crowd's regard for the player. "Marrow" is a property of an enclosure, not a currency. See the glossary.
- All simulation is deterministic given a seed (named RNG streams: expedition, combat, mutation, crowd).

---

## 1. Pillars and tone

### 1.1 Pillars

1. **Everything costs something.** Mercy costs Favor. Glory costs scars. Marrow costs lifespan. Debt costs creatures. There is no free option, and the player is always told the price before paying it.
2. **Attachment is the engine of the game.** The player cares about individual beasts because those beasts remember, scar, bond, and grudge. Every system exists to make a creature a specific someone, not a unit.
3. **Death is permanent and never a lie.** A creature dies only from a decision the player made, from age the player was warned about, or from a creditor's claim the player was warned about. Never from a hidden roll. (Full guarantees in section 11.)
4. **Systems you can read.** Every modifier is inspectable. The game shows honest odds. Surprise comes from the world and from choices, not from concealed arithmetic.
5. **Short sessions, long consequences.** Every phase fits in 5 to 15 minutes on a phone. A choice made on Monday can kill a beast on Saturday.

### 1.2 Tone

Grim, oppressive, tactile. The city wants the player to fail and is arranged so that they probably will, a little, every week. Cruelty is shown with restraint: implication, silhouette, aftermath, never gore for its own sake. Tenderness is rare and therefore load-bearing: a keeper's hand on a flank at night, a hound that will only eat from one person. Writing is terse, specific, and physical. Nobody explains the world; the player reads it off ledgers, epitaphs, and scars.

Tone guardrails:

- The player is complicit, not a hero. The game never congratulates mercy as clearly "right" or slaughter as clearly "wrong". Both are priced.
- Violence is against beasts, not people. Human characters appear as ledgers, voices, silhouettes, and gloved hands.
- No humor that undercuts the mood. Dry bitterness is permitted.
- No cruelty without agency: if the player is forced to watch something awful, they were first given a way to avoid it.

---

## 2. Fantasy and setting

### 2.1 The player's fantasy

You are a debtor with a whip, a ledger, and a pen full of things that should not be alive. You are not building an empire. You are trying to outrun a number. Over twelve weeks you turn feral monstrosities into a stable of champions, learn which ones you can afford to love, and decide in the final week what you are willing to feed to the city to buy your name back.

### 2.2 Vael and the dead god

**Vael** is a city built on the corpse of **Uthren, the Unburied**, a god whose body fell across a river valley and never rotted. The districts are named for the corpse:

- **The Ribs**: the arena district. Amphitheaters are built in the hollows between enormous ribs.
- **The Tally-Quarter**: the creditors' counting-houses, built from fused vertebrae.
- **The Gutters**: undercity channels where the god's fluids still seep. Cheapest hunting, poorest crowds.
- **The Seeping Deep**: wells where the marrow pools. Highest mutation, highest sickness.
- **The Throat**: the god's windpipe, a huge sunken cavity at the city's edge. Nothing returns from its lowest reaches except what lives there.
- **The Heart-Sand**: the final tournament ground, the dry chamber where the chest cavity opened.

**Marrow-light** is the pale tallow-gold glow that seeps from Uthren's bones. It is warm, faintly sweet-smelling, and it rewrites flesh. Animals that live near it mutate: spurs, plating, second joints, bioluminescent bone. It also shortens lives. Vael's economy is the harvesting of this effect: mutated beasts are the only spectacle the dying city can still afford.

### 2.3 Factions

**The Creditors: the Counting-House of Ossel.** Run by the **Factor Quill**, a figure never seen without a ledger and never named in the first person. The player owes the House a **Season Debt** for the cost of their freedom, kennel, and first beasts. The House is patient, procedural, and absolutely reliable. Its agents, the **Tallymen**, appear only on Tally day. They never threaten; they read figures aloud. The House wants to be paid, and failing that, to own the player's best creature. Mechanically they are the clock (section 9.1).

**The Patrons.** Wealthy sponsors who fund the player in exchange for commissions. Each has a taste that shapes play:

- **Widow Ghesk**: collects scarred winners. Pays for victories by heavily marked beasts. Her commissions reward showing wounds.
- **The Pale Magistrate**: wants order and the appearance of civility. Pays for spared opponents and clean verdicts. Hates breaches.
- **Brother Anvel of the Marrow Choir**: a heretic cleric who believes mutation is the god's voice. Pays for mutated specimens and Marrow-aligned victories. Wants the player to sing the god awake.
- **Captain Dross of the Wall Guard**: practical, brutal. Pays for kills of marked "raider" beasts and for animals that can clear the Gutters. Hates the Magistrate.

Patrons have **Regard** (0 to 10, section 9.7). They compete; helping one can cost Regard with another.

**Rival lanistae.** Five named rivals run persistent stables. Their beasts remember the player's beasts, and their personalities drive matchups and verdicts.

| Rival | Style | Verdict disposition |
|---|---|---|
| **Ilsa Varn**, the Butcher's Hand | Fields heavy hitters, always bids for kills | Merciless |
| **Old Kettle** | Patient, poisoners, bribes marshals | Pragmatic |
| **The Hask Twins** | Fight in pairs, never separate their animals | Showmen |
| **Master Voll** of the Gilded Pit | Fields rare mutants, sells to patrons | Pragmatic |
| **Sister Neth** | A penitent lanista who spares everything and fields frail, bonded beasts | Merciful |

A sixth figure, the **Reigning Champion** (an unnamed hooded keeper of a Grave Wyrm), appears only in the final tournament.

### 2.4 Lore hooks

Recurring mysteries seeded through item text, epitaphs, expedition events, and ending variants. None is fully explained.

1. **The god's last word.** Heard as a note in the Choir's bone-song. Brother Anvel believes completing the word wakes Uthren.
2. **The Tide.** Marrow-light pulses every few weeks. The pulse is a heartbeat. Is it slowing or quickening?
3. **Why the Creditors never mutate.** Tallymen never visit marrow-rich places. What do they know?
4. **The first lanista.** Hall of Bones inscriptions cite a founder who "paid in full". Nobody has seen the receipt.
5. **Sloths do not die the way others do.** Bile Sloth remains give the strangest bone yields.
6. **The Throat's pen.** A chamber of old pens deep in the Throat holds cages built for something bigger than a Wyrm.
7. **Sister Neth's beasts never mutate.** She has found a way to suppress marrow-light, and will not say how.
8. **Hands who return changed.** Expedition crews that go deep come back quieter. Some return glowing at the eye.

---

## 3. Core loop and weekly calendar

### 3.1 The loop

Each **Week** is one pass through five beats: Expedition, Enclosure care, Bout day, Verdict, Upkeep. A **Campaign** is 12 weeks ending in the Final Tournament (section 10.3). The player may close the app at any day boundary and resume with the exact state; mid-phase autosave covers app pause (per technical standards).

### 3.2 Day-by-day

| Day | Name | Beat | What happens |
|---|---|---|---|
| 1 | **Hunt Day** | Expedition | Choose a zone, supplies, Hands. Run the expedition (Track, Approach, Capture). Skippable: if skipped, Day 1 becomes an extra care day. |
| 2 | **Triage Day** | Care (intake) | Intake of captures: wounds, first Discipline tame, assign pens. Market, Marrow-Still (serums), patron audience, breeding decisions. |
| 3 | **Tend I** | Care | Keeper Actions (section 5.7): feed, train, handle, treat, clean, move. Marrow Stirrings (mutation reveals from the last week turn) appear on dawn. |
| 4 | **Tend II** | Care | More Keeper Actions. Pen upgrades. Breach warnings from the last 24 hours are resolved at dawn. |
| 5 | **Card Day** | Bout prep | Matchup selection, scouting, orders setup, serums chosen to carry. |
| 6 | **Bout Day** | Bout and Verdict | Up to 3 bouts (by Favor tier). Each ends in a Verdict and, if death, a Bone Ceremony. |
| 7 | **Tally Day** | Upkeep | Weekly accounting: feed and rent, interest and installment, notices and claims, patron stipends. Then the **Week Turn** (aging, marrow drift, mutation rolls, breach rolls, wound healing). |

**Week 12** replaces Days 5 to 7 with the three Tournament rounds (section 10.3). The Tally for Week 12 is the Season Reckoning.

### 3.3 Session length targets (TUNABLE)

Each "phase" below is a natural stopping point and a complete play session in itself.

| Phase | Days | Target length | Notes |
|---|---|---|---|
| Expedition | 1 | 8 to 12 min | Capture minigame is 60 to 90 s. Planning is 2 to 3 min. |
| Intake and Market | 2 | 5 to 8 min | Mostly menus; designed to be done on a commute. |
| Enclosure care | 3 to 4 | 6 to 10 min per day | 5 Keeper Actions per care day keeps it short. |
| Cards and Orders | 5 | 5 to 8 min | Scouting and orders for 1 to 3 bouts. |
| Bout Day | 6 | 10 to 15 min | Each bout 60 to 120 s at 1x; ceremonies 30 to 60 s; skippable after first viewing. |
| Tally | 7 | 3 to 6 min | Short; the weight is emotional, not procedural. |

A full week is about 40 to 60 minutes. A full 12-week campaign is about 8 to 11 hours. No phase requires more than 15 consecutive minutes. Combat is the only real-time-playback piece, and it is a watched simulation with optional intervention, not a thumb test. There are no real-time timers, energy meters, or push-to-return mechanics.

### 3.4 Mobile-friendly rules

- Any phase can be left between taps; state is saved at each action boundary.
- No timer pressure outside optional minigame windows, which have assist modes.
- Calendar always shows "next day" as a single bottom-thumb button. Nothing important happens off-screen.

---

## 4. Creature model

### 4.1 Core stats

Stats are integers. "Raw range" is the span a living creature can occupy across all species, ages, and mutations. Species baselines (4.8) sit in the lower-middle; mutation, training, and diet push up.

| Stat | Code | Raw range | Role |
|---|---|---|---|
| Vigor | VIG | 4 to 30 | Health: `HP = 60 + 10 x VIG` |
| Might | MIG | 3 to 30 | Damage: raw damage scales `+1.5 x MIG` |
| Speed | SPD | 3 to 30 | Action meter gain (initiative tempo) |
| Reflex | REF | 3 to 30 | Hit chance, evasion, crit |
| Hide | HIDE | 0 to 15 | Damage reduction: `100 / (100 + 5 x HIDE)` |
| Nerve | NERVE | 3 to 30 | Resists fear, flinch, and Stress; morale floor |
| Discipline | DIS | 0 to 100 | Obedience: order slots and obey chance |

**Condition meters** (0 to 100, change over time):

| Meter | Rises from | Effects (TUNABLE thresholds) |
|---|---|---|
| Hunger | Under-feeding, fasting | Above 60: Temper rises; above 85: VIG effectively -20% |
| Temper | Fasting, goading, rival neighbors, victories | 70+ "Wroth": +10% damage, DIS -20; 90+ "Berserk": ignores orders |
| Stress | Overcrowding, hostile neighbors, noise, loss of bonded beasts | 60+ "Frayed": NERVE -3, breach risk up; 85+ "Breaking": refuses some orders, may lash at keeper |
| Fatigue | Each bout (+35), drills (+10) | Gain per tick x `(1 - Fatigue/200)`; REF and SPD reduced by `Fatigue/10`; recovers 15 per day |
| Health | Wounds | Deep wounds block bouts; see 7.9 |

**Hidden-in-plain-sight values:** each creature has a **Potential** (cap per stat = species cap x quality 0.8 to 1.2, rolled at capture or birth) and a **Growth Curve** (how quickly drills raise stats). Both are shown on the creature sheet as pips and a label ("Late bloomer"). There are no truly hidden values that change outcomes (pillar 4).

### 4.2 Size, diet, space

| Size | Space Units (SU) | Feed per week (Standard ration) |
|---|---|---|
| Small | 1 | 10 marks |
| Medium | 2 | 20 marks |
| Large | 4 | 35 marks |
| Huge | 8 | 60 marks |

Size also modifies hit chance: `+4% per size step` when the defender is larger than the attacker, `-4% per step` when smaller (7.3).

Diet categories: **Carnivore, Scavenger, Herbivore, Omnivore, Rot-eater, Marrow-eater**. A creature fed the wrong category pays 1.4x feed cost and takes +8 Stress per week.

### 4.3 Lifespan and aging

Each creature has a **Lifespan** in weeks, rolled at birth/capture from `species_base x (0.85 to 1.15)`. The exact value is not shown; an **age band** is.

| Stage | Share of lifespan | Stat modifier | Notes |
|---|---|---|---|
| Whelp | 0 to 12% | stats at 60%, rising linearly to 100% | Mutation roll chance doubled. Cannot fight. |
| Prime | 12 to 60% | 100% | Can fight and breed. |
| Waning | 60 to 85% | SPD and REF -1 per 3 weeks; VIG and MIG unchanged | Retirement offered. Appraisal x0.7. |
| Failing | 85 to 100% | all stats -25% | "Final Weeks" banner; death at lifespan. |

**Warning guarantee (FIXED):** from 4 weeks before death, the creature sheet and hub display "Final Weeks" with a countdown that is at most 1 week off. Death by age never occurs without that banner (section 11).

**Marrow drain (TUNABLE):** a creature in a pen at Marrow above 60 loses extra lifespan equal to `(Marrow - 60) / 40` weeks each week (Marrow 80: 0.5 extra weeks per week; Marrow 100: 1 extra week). Each mutation held reduces lifespan by 2%. This is the central trade: marrow makes monsters and shortens them.

### 4.4 Mutations

Mutations are permanent traits gained from marrow exposure, diet, habitat, breeding, or serums. A creature holds up to **4** (a rare fifth slot exists for "Legendary" ones). Each has a category, a rarity, a benefit, and usually a drawback. Rarities: **Common, Uncommon, Rare, Abhorrent** (Abhorrent mutations shock the crowd: +Heat on reveal, +15 to kill pressure, see 8.1).

**Gain rules (TUNABLE):** each Week Turn, each creature rolls `p = clamp(0.02 + 0.0015 x max(0, Marrow - 20) + diet bonus + habitat bonus, 0, 0.30)`, doubled as a Whelp. On success, a mutation is drawn weighted by species affinity, habitat tags, and marrow tier. The result is not instant: a **Stirring** appears the week before (visible bulging, glow, or twitch) and the player may suppress it with a **Quench** serum (12 bones) or let it complete. Players are never mutated without a one-week warning.

Categories: **Carapace** (armor), **Weapon** (offense), **Sinew** (mobility), **Marrow** (light-aligned, crowd-facing), **Mind** (temperament, senses), **Hunger** (metabolism).

| ID | Name | Cat | Rarity | Benefit | Drawback |
|---|---|---|---|---|---|
| `mutation.bone_spurs` | Bone Spurs | Carapace | Common | +2 HIDE; melee attackers take 2 damage per hit | SPD -1 |
| `mutation.slate_plating` | Slate Plating | Carapace | Uncommon | +4 HIDE | SPD -3 |
| `mutation.lacquered_hide` | Lacquered Hide | Carapace | Common | Bleed duration -50% | REF -1 |
| `mutation.scab_mat` | Scab-Mat | Carapace | Uncommon | Wounds heal 1 day faster | HIDE -1 |
| `mutation.ribcage_gate` | Ribcage Gate | Carapace | Rare | First hit each bout is blocked | VIG -3 |
| `mutation.hooked_maw` | Hooked Maw | Weapon | Common | Strikes apply Bleed | MIG -1 |
| `mutation.splitjaw` | Splitjaw | Weapon | Uncommon | +3 MIG | REF -2 |
| `mutation.antler_crown` | Antler Crown | Weapon | Uncommon | Opening strike +25% damage | Cannot Circle |
| `mutation.venom_gland` | Venom Gland | Weapon | Rare | Poison DoT stacks to 3 | Feed cost +25% |
| `mutation.rend_talons` | Rend Talons | Weapon | Uncommon | Ignore 2 HIDE | Hunger rises 20% faster |
| `mutation.long_tendons` | Long Tendons | Sinew | Common | +3 SPD | VIG -2 |
| `mutation.spring_hocks` | Spring Hocks | Sinew | Uncommon | Dodge the first attack each bout | NERVE -1 |
| `mutation.ropy_sinew` | Ropy Sinew | Sinew | Uncommon | +2 MIG, +2 VIG | Feed cost +50% |
| `mutation.vestigial_arm` | Vestigial Arm | Sinew | Rare | Pin order costs no tempo | Abhorrent on reveal |
| `mutation.webbed_digits` | Webbed Digits | Sinew | Common | +2 REF in wet arenas | -1 SPD on dry floor |
| `mutation.marrow_vein` | Marrow Vein | Marrow | Uncommon | Heal 2% HP every 10 ticks while Heat >= 50 | Lifespan -4% |
| `mutation.lantern_eye` | Lantern Eye | Marrow | Rare | Crits generate +50% Heat | -2 REF vs. Hide of Ash arenas |
| `mutation.hollow_song` | Hollow Song | Marrow | Rare | Enemy NERVE -2 while this creature is above 50% HP | Own Stress +10 per week |
| `mutation.marrow_echo` | Marrow Echo | Marrow | Abhorrent | On death, bone yield x1.5 and seeds a habitat mutation | Lifespan -10% |
| `mutation.mantle_of_ash` | Mantle of Ash | Marrow | Uncommon | First 3 attacks against it have -15% hit | Smoke blinds own Strike on a miss |
| `mutation.pack_born` | Pack-Born | Mind | Common | +10% damage when paired with a Packmate | -2 NERVE when alone |
| `mutation.grudgebearer` | Grudgebearer | Mind | Uncommon | Grudge effects doubled | Fear effects also doubled |
| `mutation.craven` | Craven | Mind | Common | +3 REF while below 40% HP | -4 NERVE |
| `mutation.rage_kin` | Rage-Kin | Mind | Uncommon | Temper rises 2x | DIS -10 |
| `mutation.placid` | Placid | Mind | Common | DIS +15; Temper rises slowly | -1 MIG |
| `mutation.carrion_tongue` | Carrion-Tongue | Hunger | Common | Can eat any diet at standard price | -1 HIDE |
| `mutation.marrow_drinker` | Marrow-Drinker | Hunger | Rare | Feed cost halved; eats pen Marrow | Restless below Marrow 30 (Stress +10 per week) |
| `mutation.ravenous` | Ravenous | Hunger | Uncommon | +2 MIG | Feed cost x2 |
| `mutation.winter_sleeper` | Winter-Sleeper | Hunger | Common | Feed cost -40% | -2 SPD |
| `mutation.glass_bones` | Glass Bones | Carapace | Uncommon | +3 MIG, crits +10% | Maim chance x2 |
| `mutation.second_heart` | Second Heart | Sinew | Rare | Once per bout, refuse a killing blow (stay at 1 HP) | Lifespan -8% |
| `mutation.blind_hollow` | Blind Hollow | Mind | Uncommon | Immune to flashes and smoke | -3 hit vs. targets that Circle |
| `mutation.gilded_hide` | Gilded Hide | Marrow | Rare | Appraisal +60%; Patrons pay more | Draws +10 kill pressure (the crowd covets it) |
| `mutation.tallow_blood` | Tallow Blood | Hunger | Uncommon | Bleed on this creature does 50% damage | Fatigue gain +25% |
| `mutation.keeper_marked` | Keeper-Marked | Mind | Rare | Bond tier effects at +1 tier | Grief on Kin death doubled |

(This table is 35 entries; the 36th slot is reserved for a Wyrm-only mutation. See section 14.)

### 4.5 Scars

A **scar** records a significant hit. Scars are visible and mechanical.

- **Location:** Eye, Jaw, Foreleg, Hindleg, Flank, Spine (six zones).
- **Severity:** Mark (cosmetic, +Renown), Wound (small stat penalty tied to the location), Maim (large penalty, permanent).
- **Location to stat:** Eye -> REF, Jaw -> MIG, Foreleg -> MIG or SPD (by species), Hindleg -> SPD, Flank -> VIG, Spine -> HIDE (or NERVE for non-armored).
- **Penalties (TUNABLE):** Wound -1, Maim -3.
- **Hardening:** every 2 scars gives +1 NERVE (max +3). Scars harden.
- **Stacking:** a repeat scar on the same location upgrades the severity of the old one (Mark to Wound to Maim); it does not create a new entry. At Maim, a further hit to that location adds a Renown boost rather than a penalty. Cap: 12 scars per creature.
- **Marked status:** 5+ scars gives "Marked": Renown gain +10%, and Widow Ghesk takes interest.

How scars are generated is in 7.9. How they look is in 13.4.

### 4.6 Kills, titles, renown

- **Kills** and **wins** are tallied per creature and shown as notches on the sheet and in the arena banner.
- **Renown** is a creature's own fame, 0 to 100. It raises purses for its bouts (+0.3% per point) and lowers kill pressure on it (7.8, 8.1).
- **Titles** are earned, shown on the banner, and have small effects. Examples (24 at launch):

| Title | Condition | Effect |
|---|---|---|
| Gutter-Born | First win | +1 Renown |
| Ash-Bitten | 3 wins | +2% Heat gain |
| Gorer | 5 kills | Kill pressure +5 on opponents' verdicts (crowd expects blood) |
| The Merciful | 5 spares | Spare votes +5 when this creature wins |
| Unbroken | Win while below 10% HP | +1 NERVE |
| Marrow-Touched | 3 mutations | Patrons: Brother Anvel Regard +1 per week |
| Pit Veteran | 10 wins | +1 order slot |
| Reaver of the Weirs | Win 3 bouts at Gutter tier without a scar | -10% Fatigue |
| Giant-Killer | Beat a creature two size classes larger | +3% hit vs. larger |
| Kin of the Keeper | Reach Bond 80 | +1 Resolve at start of bout |

### 4.7 Bonds, grudges, memory

**Keeper bond (0 to 100)** tiers: Wary (0 to 19), Known (20 to 49), Trusted (50 to 79), Kin (80 to 100). Gained by Handling, feeding well, winning together, and sparing. Lost by Goading, forced fights while Fatigued, and neglect. Effects: DIS rises with tier; at Kin the Whistle intervention costs 0 Resolve (7.7). At Trusted and above, rare **Keeper's Night** vignettes occur (see 12.5). When a Kin creature dies, the keeper enters **Grief**: -1 Resolve for the next 2 bouts and -5 Bond with all other creatures. Grief cannot be avoided but is capped and always short.

**Creature-to-creature bonds:** Packmate (pairs fight +10% as a pair), Kin (parent/offspring), Rival (mutual grudge). A Packmate's death applies a Trauma memory (below).

**Memory** is a creature's list of up to **8 entries**. Each has a **subject** (a specific creature id, a species, or a lanista), a **type**, and an **intensity** 0 to 100. Intensity decays by 3 per week (Grudges 1 per week) so memories fade but do not vanish quickly.

| Memory type | Formed when | Combat effect (scaled by intensity i, 0 to 100) |
|---|---|---|
| **Fear** | Scarred or Downed by subject | -`i/20` NERVE vs. subject (max -5); flinch (lose 1 tick of gauge) on a hit to the scarred location |
| **Grudge** | Sees a Packmate or Kin killed by subject, or is spared by a Merciless owner | +`i/10`% damage vs. subject (max +10%); obey chance -`i/5` against subject (it wants blood) |
| **Mastery** | Wins 2 or more times vs. subject | +`i/20`% hit vs. subject (max +5%); crit +2% |
| **Trauma** | Packmate or Kin dies | -`i/10` NERVE for the rest of the campaign unless cleared; Stress +10 on the same day |
| **Pride** | Wins as the underdog | +`i/25` NERVE (max +4) when odds are against it |
| **Trust** | Kept by a Kin-tier bond | +1 obey chance per 10 intensity when the keeper uses Whistle |
| **Hunger-memory** | Starved 3+ days | Temper rises 25% faster |
| **Habitat-memory** | Born or long-raised in a pen with a habitat mutation | +3 on the habitat's stat in that arena type |

The combat simulation reads memories as additional modifiers (7.3 to 7.5). Memories are visible on the creature sheet and as pre-bout warnings on the matchup card ("Remembers: Hask Hound (Fear 60)"). A **Lethe Draught** serum (12 bones) clears one memory.

### 4.8 Eight launch species

All values are adult-prime baselines (TUNABLE). Individuals roll +/-3 on each stat at capture and are bounded by Potential.

| Species | ID | Size | Diet | Lifespan (weeks) | VIG | MIG | SPD | REF | HIDE | NERVE | Base DIS | Base attack | Bone value |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| Ash Hound | `creature.ash_hound` | Medium | Carnivore | 36 | 9 | 9 | 14 | 12 | 1 | 10 | 45 | 6 | 8 |
| Gutter Boar | `creature.gutter_boar` | Medium | Omnivore | 44 | 13 | 12 | 8 | 7 | 3 | 14 | 35 | 7 | 9 |
| Carrion Strix | `creature.carrion_strix` | Small | Scavenger | 28 | 5 | 6 | 16 | 15 | 0 | 7 | 30 | 5 | 4 |
| Marrow Crawler | `creature.marrow_crawler` | Large | Marrow-eater | 70 | 16 | 11 | 4 | 5 | 9 | 18 | 40 | 8 | 14 |
| Pale Stag | `creature.pale_stag` | Large | Herbivore | 52 | 14 | 14 | 11 | 8 | 2 | 9 | 25 | 8 | 12 |
| Gloam Lurker | `creature.gloam_lurker` | Medium | Carnivore (aquatic) | 32 | 8 | 8 | 9 | 11 | 2 | 12 | 35 | 6 | 8 |
| Bile Sloth | `creature.bile_sloth` | Large | Rot-eater | 60 | 17 | 8 | 3 | 4 | 5 | 16 | 50 | 5 | 14 |
| Grave Wyrm | `creature.grave_wyrm` | Huge | Carnivore | 80 | 22 | 20 | 8 | 8 | 7 | 20 | 20 | 12 | 40 |

**Niches and signature behaviors:**

1. **Ash Hound.** The fast pack skirmisher. Tempo and flanking. *Pack Cry:* in a Pair or Melee, Hounds give a Packmate +5% damage after a hit. Wants to be next to its own. Fragile. The tutorial creature.
2. **Gutter Boar.** The cheap, reliable bruiser. Charges, survives, forgives a bad matchup. *Gore Charge:* first strike each bout +20% damage. Poor evasion, very stable; the best first purchase and the best creature to learn orders on.
3. **Carrion Strix.** The flying dodger. Glass cannon. *Dive:* opening strike +40% damage; ignores the "ground" component of ground-only arena hazards. Short-lived, but 10 marks of upkeep and a quick turnover. Cheap capture, rewarding for spectacle.
4. **Marrow Crawler.** The living wall. Slow, armored, hard to dislodge. *Shell Set:* each action spent on Hold stacks +1 HIDE up to +4. Eats pen Marrow (no feed cost at Marrow 50+). Mutates fastest, lives longest, loved by Brother Anvel. Poor against ranged poison and Circle strategies.
5. **Pale Stag.** The charger with a temper. *Rut:* Temper rises 50% faster; at Wroth gains +15% damage and a free Gore. Needs space and quiet neighbors; Stress management is the entire game with a Stag. Prone to breach.
6. **Gloam Lurker.** The grappler. Needs a flooded pen. *Drag Under:* Pin order succeeds +20% and applies Bleed while pinned. Strongest in wet arenas; weakest on dry floor (-2 SPD).
7. **Bile Sloth.** The attrition tank. Slow, durable, poisonous. *Bile Wash:* its strikes apply 1 stack of Poison. Bile stacks over a long fight. Hard to Maim. Weak to being kited and to anything that ends the bout quickly.
8. **Grave Wyrm.** The apex. Only found in the Throat. Huge, obligate carnivore, high upkeep (60 per week), low base DIS. *Coil:* when Pin succeeds, target loses 3 action gain. A single Wyrm can carry a campaign, or consume it, and is the key to the secret ending.

Matchup triangle (soft): speed beats armor (Hound over Crawler by attrition), armor beats burst (Crawler over Strix), grapple beats speed (Lurker over Hound), poison beats armor (Sloth over Crawler), burst beats grapple (Stag over Lurker). The Wyrm and the Boar sit outside the triangle as generalists.

---

## 5. Enclosure sim

### 5.1 Layout

The kennel is a grid of **pens**. The player starts with 3 pens: **Pen A** (4 SU, dry), **Pen B** (4 SU, dry), **Pen C** (2 SU, wet; drainage fitted). Additional pens cost 250 marks and +20 marks rent per week (TUNABLE) and are placed adjacent to existing pens in a 2-by-4 grid maximum (8 pens at 1.0). Pen sizes upgrade to 8 SU and 16 SU.

### 5.2 Marrow

Each pen has a **Marrow Level** 0 to 100. It is the essential dial.

- The kennel sits on a **Vein Pressure** (base 30 in the starting district, shifting with global events like the Marrow Tide on Week 8).
- Each Week Turn, a pen's Marrow drifts 20% of the way toward its **Target**: `Target = Vein Pressure + valve setting + upgrade modifiers + residents' output`. Crawlers and Marrow-Drinkers consume Marrow; Marrow Vein mutants and Marrow Echo corpses add it.
- **Neighbor leakage:** pens exchange 10% of their Marrow difference with each adjacent pen per week.
- **Effects (TUNABLE):** Marrow below 20 = no mutations; 20 to 60 = mutation chance rises (4.4); 60+ = lifespan drain (4.3); 80+ = breach risk +3%; 100 = a Marrow Surge event.

### 5.3 Size and overcrowding

Occupancy = sum of residents' SU / pen SU. At occupancy > 1.0, residents gain Stress `+10 x (occupancy - 1) x 10` per week (capped at +20). Occupancy below 0.5 gives no benefit; creatures simply cost more rent per SU.

### 5.4 Diet and ration

Rations per creature, set once and persisted:

| Ration | Cost | Effect |
|---|---|---|
| Fasting | 0 | Hunger +25 per day; Temper up; +1 MIG for a bout if fast lasts 2 to 3 days; Fatigue regen halved |
| Lean | 60% | Hunger +8 per week; no growth drills |
| Standard | 100% | Neutral |
| Rich | 160% | Heal +1 Health tier per week; drill growth +25%; Hunger down |
| Marrow-Broth | 180% | Mutation chance +0.05 per week; Temper +10 |
| Bone-Meal (carnivores) | 130% | HIDE +1 over 3 weeks (cap +2) |

### 5.5 Neighbors

Adjacent pens create **pressure** (-10 to +10 Stress per week) from three effects:

- **Predator next to prey:** +6 Stress for the prey. (A Hound next to a Strix is a bad idea.)
- **Same-species Packmates adjacent:** -4 Stress (companionship).
- **Loud neighbors** (Wroth Stags, Frayed beasts): +3 Stress.
- **Warding Bells upgrade** halves all neighbor pressure.

The enclosure screen shows neighbor pressure as arrows between pens with labels (no color-only cues).

### 5.6 Breach events

Each Week Turn, each pen rolls a breach: `p = 0.02 + 0.01 x max(0, Stress_avg - 40)/10 + 0.03 if Marrow > 80 - wall integrity bonus`. A breach is never a surprise (**warning guarantee, FIXED**): the preceding dawn shows **Signs** (cracks, scratching, gnawed bars). The player gets one free **Reinforce** action (a Keeper Action) to cut risk by 70%.

Breach event types (12 at launch): Tunnel-Out, Wall Crack, Marrow Surge, Pack Rising, Feeding Frenzy, Gate Failure, Flood, Rot Spread, Keeper Bitten, Stampede, Neighbor Duel, Chain Reaction.

When a breach fires, a short **Breach Response** (30 to 60 s) appears:

1. Choose **Seal** (hold a gesture to close the gap: timing window), **Drive** (move the escapee into a vacant pen), or **Let Them Fight** (opt-in).
2. **Seal** and **Drive** cost Fatigue and Stress but never cost a life.
3. **Let Them Fight** resolves a hidden skirmish in which creatures may die. It is always labelled "may kill" and never auto-selected.

### 5.7 Keeper Actions

On each care day (3 and 4), the player has **5 Keeper Actions** (TUNABLE); Day 1 gives 5 more if no expedition is run. Actions: **Feed** (change ration), **Train** (a drill raising a stat with probability from Growth Curve; costs Fatigue 10), **Handle** (bond +3 to +6; Stress -10), **Treat** (apply salve or poultice), **Clean** (reduces Rot and breach risk), **Move** (reassign pens), **Reinforce**, **Inspect** (reveal Stirrings, details). Drills raise a stat by 1 with chance `35% x growth factor`, capped at Potential.

### 5.8 Inherited habitat mutations

Pens, like creatures, mutate. A pen can hold up to **3 Habitat Mutations**. Gained in two ways:

1. **Imprint:** each week a resident with mutation X is in a pen, the pen gains 10 Imprint toward a habitat tied to X's category. At 100, the pen gains the habitat mutation (random from that category's pool).
2. **Sowing:** burying a dead creature's remains (Ceremony option, 8.4) gives a pen 60 Imprint for that creature's strongest mutation category and, if the creature had `mutation.marrow_echo`, a full habitat mutation.

Creatures raised from Whelp (or born) in a pen inherit **Habitat-memory** (4.7) and a mutation roll bonus `+0.03` per matching habitat tag. Offspring born in the pen inherit one habitat tag as an innate trait.

Examples (12 at launch): **Fang-Stained Floor** (+1 MIG drills), **Ash-Choked Air** (+1 HIDE cap, Stress +3), **Wet Dark** (aquatic bonus, Rot risk), **Echoing Hollow** (Mind mutations more likely), **Glass Soil** (Carapace more likely, wounds heal slower), **Bone Garden** (diet bonus for Marrow-eaters), **Hush** (Stress -4), **Rutted Ground** (Stag charge bonus), **Gilt Walls** (Appraisal +10%), **Tallow Drip** (Marrow +5), **Salt Crust** (Rot cleaned), **Cold Spot** (Winter-Sleeper effects).

Habitat mutations can be carried between campaigns once via the Legacy **Heirloom Pen** (10.5).

### 5.9 Upgrades

| Upgrade | Cost (marks / bones) | Effect |
|---|---|---|
| Reinforced Walls | 120 / 4 | Breach chance -2% |
| Marrow Valve | 200 / 10 | Set pen Marrow target +/-20 |
| Marrow Conduit | 300 / 15 | Pull Marrow from a neighbor |
| Drainage and Flooding | 180 / 6 | Pen can be flooded (aquatic) |
| Feeding Chute | 140 / 0 | Pen feed costs -10% |
| Infirmary Cot | 160 / 5 | Wounds heal 1 day faster |
| Warding Bells | 100 / 3 | Neighbor pressure x0.5 |
| Watch-Slit | 90 / 2 | Handle bond gains +50% |
| Training Ring | 220 / 8 | Drills give +10% growth; Fatigue cost -3 |
| Pen Expansion (4 to 8 SU) | 400 / 12 | Capacity doubled |
| Trophy Rack | 150 / 0 | Display up to 6 trophies |
| Scrying Pool | 250 / 10 | Scouting free for 1 reveal per week |

---

## 6. Expedition and capture

### 6.1 Zones

| Zone | Danger | Cost (marks) | Habitat of | Unlock |
|---|---|---|---|---|
| **Gutter Weirs** | 1 | 40 | Boar, Strix, Lurker | Week 1 |
| **Ashfall Barrens** | 2 | 60 | Hound, Strix | Week 1 |
| **Ribcage Wood** | 3 | 90 | Stag, mutated Hound | Favor >= 20, Week 3 |
| **Seeping Deep** | 4 | 130 | Crawler, Sloth; high mutation | Favor >= 45, Week 5 |
| **The Throat** | 5 | 220 | Wyrm; Abhorrent mutants | Favor >= 70, Week 8 |

### 6.2 Structure

An expedition is three stages with a rising **Dread** meter (0 to 100).

1. **Track** (about 60 s): the player drags a finger along fading tracks on a hand-inked map. Staying on the trail builds **Lead Quality** (0 to 3 stars). Losing the trail adds Dread.
2. **Approach** (about 60 to 90 s): two to three event cards from the zone's event table (40 at launch). Each card offers 2 or 3 choices (Quiet / Bold / Bait / Withdraw) with visible tags, e.g. "+Lead, +10 Dread". Start Dread = `Danger x 10`.
3. **Capture** (about 60 to 90 s): the capture minigame (6.3).

**Withdraw** is always available before Capture. It returns the Hands unhurt and refunds half the supplies. There is no penalty beyond the lost week (FIXED).

### 6.3 Capture minigame: Tether

Designed for one-thumb touch and no precision beyond a coarse window.

- The creature is a pulsing shape in the center. A **tension ring** surrounds it with a **safe arc** and two **danger arcs**.
- **Hold** the screen to tighten the tether; **release** to give slack. The creature **thrashes** in a pattern that rotates the safe arc.
- Keep the needle in the safe arc to fill a **Calm** bar to 100%. Leaving the arc too long breaks the tether (a failed attempt).
- A second input, **Soothe**: tap in rhythm with a heartbeat pulse shown as a ring (3 beats) to pause the thrash for 2 seconds. Limited by supplies.
- Result: **Score** 0 to 100.
  - 70+ = **Clean capture** (creature arrives at Health 100 and Temper 30).
  - 40 to 69 = **Rough capture** (creature arrives with 1 Wound and Temper 60).
  - Below 40 = **Escape**; Hands take injuries (6.5).
- **Assist mode:** the safe arc is 50% wider, thrash is 30% slower, and a one-tap "skip with reduced yield" option yields a Rough capture automatically. Haptics sync to heartbeat. No sound is required: the heartbeat ring is visual.

### 6.4 Loot

Each expedition also yields **Loot** depending on zone, Lead Quality, and Dread: **Bone Scraps** (1 to 6 bones), **Marrow Vials** (used for Splice serums), **Bait Parts**, **Relics** (trophy blanks), and **Scrap Marks** (5 to 40). Loot appears as a ledger entry at Triage.

### 6.5 Injuries

The player owns **Hands**: 3 hired crew with Nerve and a name. On Escape, or on a pushed Ambush (Dread >= 80, which gives a clear on-screen warning and a Withdraw option), a Hand may be **Hurt** (skip next expedition) or **Lost** (replacement costs 40 marks). A Hand is never Lost without the player having chosen to push on after an Ambush warning (FIXED). Captured creatures may arrive with Wounds from rough capture (6.3). Deep zones inflict **Marrow-sickness** on Hands (Stress, then Hurt), not on creatures.

### 6.6 Specimen quality

At capture, a creature rolls: stats +/-3 around the species baseline (Lead Quality +1 per star), Potential (0.8 to 1.2), Lifespan (0.85 to 1.15), age (Whelp 10%, Prime 70%, Waning 20% for wild captures), and 0 to 2 mutations (zone-dependent). A capture's stat block, age band, and known mutations are shown on the Intake screen before the player assigns a pen.

---

## 7. Arena combat

### 7.1 Overview

Combat is an **autobattler**: the player sets **orders** before the bout and may use a small number of **interventions** during it. The simulation is a pure, deterministic function `(creatures, orders, seed) -> event log`; the arena scene only plays the log back (architecture rule 5). All formulas below are TUNABLE starting values.

**Bout formats:** Duel (1v1), Pair (2v2), Melee (3v3, Grand tier only). Wild bouts (Patron commissions) may be 1 vs. wave.

**Time:** the sim runs in **ticks** of 0.5 sim-seconds. A typical Duel is 90 to 180 ticks (about 45 to 90 s at 1x). Playback offers 1x, 2x, 4x, and Skip.

### 7.2 Initiative

Each creature has an **Action Meter**. Per tick:

```
gain = (5 + 0.5 x SPD) x (1 + order_bonus) x (1 - Fatigue / 200)
```

At the start, `meter = rand(0..30) + REF / 2` (+30 for an ambush). When `meter >= 100`, the creature acts and `meter -= 100`. Ties break by higher REF, then higher Temper, then a seeded coin.

### 7.3 Hit chance

```
hit% = clamp( 70 + 3 x (REF_attacker - REF_defender) + size_mod + memory_mod + order_mod, 10, 95 )
```

- `size_mod = +4 x (steps larger the defender is)` or `-4 x (steps smaller)`.
- `memory_mod` includes Mastery (+up to 5) and Fear flinch effects.

**Crit:** `crit% = 5 + max(0, REF_a - REF_d) + mods`, capped at 40. Crits deal x1.5 and generate Heat.

### 7.4 Damage

```
raw = (Base_attack + 1.5 x MIG) x order_mult x rand(0.85, 1.15) x crit_mult x temper_mult
damage = max(1, round( raw x 100 / (100 + 5 x max(0, HIDE_def - penetration)) ))
```

**Status effects:** Bleed (1% max HP per tick for 6 ticks, stacks to 3). Poison (as Bleed but 1.5% and ignores Lacquered Hide). Cripple (3 stacks from Maim order: -3 SPD for the bout).

**Worked sample (Hound vs. Boar):** Hound HP = 60 + 90 = 150; Boar HP = 60 + 130 = 190. Hound raw damage = (6 + 13.5) = 19.5; vs. HIDE 3 -> x0.87 = about 17. Boar raw = (7 + 18) = 25; vs. HIDE 1 -> x0.95 = about 23.8. Hound hits 85% (70 + 3 x 5); Boar hits 55%. Hound needs about 12 hits = about 14 swings at gain 12 (8.3 ticks/swing) = about 117 ticks. Boar needs about 7 hits = about 13 swings at gain 9 (11.1 ticks/swing) = about 141 ticks. The Hound wins the median bout (about 65% by simulation). This is the "honest odds" mechanism in 7.6.

### 7.5 Orders

Each creature takes an **Opening Order** plus **Trigger Orders**: `if (condition) then (order)`. Trigger slots = `1 + floor(DIS / 35)` (1 to 3). Conditions: "my HP < 60%", "my HP < 30%", "enemy HP < 30%", "I took a crit", "Packmate downed", "Heat >= 70".

Each time an order is issued, it executes with **obey chance**:

```
obey% = clamp( 30 + 0.6 x DIS + 0.1 x Bond - 0.25 x Stress - 0.2 x max(0, Temper - 50), 15, 98 )
```

A failed obey is shown as the creature "balking" (the animation reads clearly) and falls back to its default AI (Press if healthy, Hold if wounded).

**Orders (11):**

| # | Order | Type | Effect |
|---|---|---|---|
| 1 | **Press** | Stance | +20% damage dealt, +15% damage taken, +10% action gain |
| 2 | **Hold** | Stance | -20% damage taken, -15% damage dealt, Stress -5 on activation; Crawler stacks Shell Set |
| 3 | **Circle** | Stance | Enemy hit% -8; damage -10%; +10% action gain; half effect for SPD < 6 |
| 4 | **Bait** | Stance | After an enemy miss, next strike auto-hits for +25% damage |
| 5 | **Hunt the Weak** | Target | Focus lowest-HP% enemy (Pair, Melee) |
| 6 | **Break the Biggest** | Target | Focus highest-MIG enemy |
| 7 | **Maim** | Target | -10% damage; hits build Cripple on a chosen limb; 3 stacks = Cripple |
| 8 | **Pin** | Control | Hit chance -10%; on hit, target loses 2 action gain and cannot Circle until pin breaks (MIG contest) |
| 9 | **Spare** | Finisher | When enemy < 25% HP: damage x0.5, no crits, enemy Yields at 10% HP; Pity +; kill pressure -10 |
| 10 | **Cull** | Finisher | When enemy < 25% HP: +25% damage, crit +10%; kill pressure +8 |
| 11 | **Fury Release** | Special | Once per bout, needs Temper >= 60: spend Temper for +30% damage for 5 actions, ignore orders for 2 |

### 7.6 Honest odds

Before committing to a card (7.8), the game shows a win band computed from `N = 200` seeded simulations using only information the player has (hidden mutations widen the band). The band is one of **Grim (below 25%), Hard (25 to 45), Even (45 to 55), Favorable (55 to 75), Safe (75+)** with the percentage range displayed. The displayed band must contain the true win rate (FIXED, tested).

### 7.7 Interventions

The player has **3 Resolve** per bout (TUNABLE; difficulty modifies). Each intervention opens a "slow time" overlay (25% speed) so the choice is deliberate, not twitch. Max 3 interventions per bout, each with a 3-tick cooldown.

| Intervention | Cost | Effect |
|---|---|---|
| **Whistle** | 1 Resolve (0 at Kin bond) | Next order check auto-succeeds; clears Fear flinch for 3 actions |
| **Goad** | 1 Resolve, Bond -2 | Temper +25; +15% damage for 4 actions |
| **Steady** | 1 Resolve | Temper -25, Stress -10, NERVE +3 for 6 actions (anti-berserk) |
| **Dose** | 2 Resolve + 1 serum | Apply a carried serum now (1 serum per creature per bout) |
| **Haul Back** | 1 Resolve | Pair/Melee: pull a creature out for 3 ticks (untargetable) |
| **Bribe the Marshal** | 2 Resolve + 150 marks | Enemy meter -40; 25% chance of being caught: -8 Favor and purse forfeited. Chance shown. |
| **Throw the Cloth** | 0 Resolve | Concede; no Verdict; Favor -6; purse = 50% of loss purse. Not available in Sealed bouts. |

### 7.8 Matchup selection

On Card Day, the Marshal posts **Cards** for each bout slot: **3 cards per slot**.

- Slot count by **Favor tier** (evaluated at the start of the week): Tolerated 0 to 19 = 1 slot, Known 20 to 44 = 2, Beloved 45 to 69 = 2, Fete 70+ = 3. Max one bout per creature per day by default.
- Every slot's three cards include: a **Safe** card (est. win 65 to 85%, purse x0.7), a **Fair** card (45 to 65%, purse x1.0), and a **Brutal** card (25 to 45%, purse x1.6). **Fairness guarantee (FIXED):** at least one card in each slot is Fair or Safe for some creature the player owns at full health.
- Cards show: opponent (lanista or wild), species, size, visible mutations (hidden ones listed as "Unrevealed" with a scouting option: 25 marks per reveal), **Terms** (Open, First Blood, or Sealed), arena, **Crowd Appetite** tag (Blood, Spectacle, Pity), purse, memory warnings.
- **Terms:** **Open** is standard. **First Blood** ends the bout at the first scar; no Verdict. **Sealed** is fight-to-death, no mercy possible, purse x2, never offered unless the player toggles "Show Sealed cards" (FIXED: opt-in only).

**Tiers and purses (TUNABLE):**

| Tier | Unlock | Win | Loss | Arena |
|---|---|---|---|---|
| Gutter Pit | Week 1 | 160 | 55 | The Gutter Pit |
| The Pit | Favor >= 20, Week 3 | 340 | 110 | The Ribs Pit |
| The Sand | Favor >= 45, Week 6 | 700 | 220 | Bone Gallery |
| Grand Amphitheater | Favor >= 70, Week 9 | 1,400 | 450 | The Amphitheater |
| Tournament | Week 12 | 600 / 1,200 / 3,000 | n/a | The Heart-Sand |

### 7.9 Injuries after a bout

While fighting, each hit that deals >= 20% of the target's max HP, or any crit, is recorded as a **Significant Hit** with a location. At bout end, each recorded hit (max 3) rolls a scar:

- Base: **Mark 60% / Wound 30% / Maim 10%**.
- If the creature went Down (HP 0): shift one severity tier up.
- If the creature was Fatigued above 60: Maim chance +5%.

The **Health** meter also drops by damage taken. **Wounds** (not scars) have their own severity: Light (heals 1 week), Deep (2 weeks, no bouts), Grievous (3 weeks, -2 to all stats until healed). **Salve** (20 marks) cuts Light by 1 day; **Poultice** (30 marks) cuts Deep by 1 week and may convert one Wound scar into a Mark. Healing is shown as a countdown.

**Down state:** HP 0 means the creature is **Down**, not dead. It cannot die in combat. Death requires a Verdict (section 8) or Sealed terms.

### 7.10 Crowd mood: Heat

**Heat** (0 to 100) is the crowd's engagement. Starts at the tier's base (Gutter 15, Pit 25, Sand 35, Grand 40, Tournament 50).

| Event | Heat |
|---|---|
| Hit >= 15% of target max HP | +4 |
| Crit | +6 |
| Lead change | +8 |
| First blood | +5 |
| Knockdown | +10 |
| First reveal of an Abhorrent mutation | +8 |
| Fear flinch or a "balk" | +2 |
| Stall (20 ticks without damage) | -1 per tick |
| Natural decay | -0.2 per tick |

At Heat >= 60 the crowd **Roars**: the lower-HP creature gets +5% hit. At Heat >= 80 **Frenzy**: both sides deal +10% damage. Heat does not change purses. It feeds **Favor** (8.3) and patron commissions. Arenas have **temperaments**: Gutter Pit (Bloodthirsty: kill pressure +8), Bone Gallery (Connoisseurs: +Heat from variety, kill pressure -5 for creatures with Renown 50+), Grand (Fickle: vote noise x1.5).

---

## 8. Verdict

### 8.1 Crowd vote model

When a creature is **Down** and the bout is Open, the crowd votes. The vote is a number `K` (kill pressure, 0 to 100) with seeded noise.

```
K = 40
  + 0.30 x Heat
  + 10  if the winning blow was a crit
  + 15  if the loser carries an Abhorrent mutation
  + arena temperament
  + 10  if loser used Circle for most of the bout (judged cowardly)
  + 5   if winner has Gorer; - 5 if winner has The Merciful
  - 0.25 x loser Renown
  - 10  if the loser dealt >= 40% of the winner's max HP ("valiant")
  - 10  if the winner used Spare
  + 8   if the winner used Cull
  + patron pressure (see 9.7), +/- 10
vote = clamp( K + N(0, 6), 0, 100 )   // seeded, crowd stream
verdict_lean = SLAY if vote > 50 else SPARE
```

The vote is displayed over 5 seconds as a rising and falling hand-gesture field of silhouettes (thumbs/fists) and a bar with icons (not color only).

### 8.2 Who decides

- **Player's creature won:** the player makes the final call, the **Thumb**. The crowd's lean is shown first.
- **Player's creature lost:** the opposing lanista decides according to disposition (Merciless slays at vote >= 40, Pragmatic at > 50, Showmen follow the crowd, Merciful always spares). The player may **Plead** (8.3).

### 8.3 Favor effects (mercy costs favor)

| Action | Favor change |
|---|---|
| Follow the crowd (slay on Slay vote, spare on Spare vote) | +1 |
| Spare against a Slay vote | `-(2 + floor(0.5 x (K - 50)))` (K 64 costs -9) |
| Slay against a Spare vote | `-(4 + floor(0.5 x (50 - K)))` ("Butcher's stain") |
| Win a bout | +2 and `+floor(Heat/25)` |
| Lose a bout | -1 |
| **Plead** (your creature lost; rival would slay) | `-(4 + floor(0.6 x (K - 50)))` (K 67 costs -14) |
| Throw the Cloth | -6 |

**Plead always succeeds if the cost can be paid (FIXED).** If Favor would drop below zero, the shortfall is paid at **20 marks per missing point**; if marks are short, the remainder is added to the Season Debt at **100 per missing point**. A death in the Verdict is never an uncontrollable outcome of the player's own creature (except in Sealed terms, which are opt-in).

Favor is clamped to 0 to 100 and drives slot count, tier access, and patron attention.

### 8.4 Death yields bones; the Ceremony

When a creature dies (slain, or by age), it yields **bones**:

```
bone_yield = round( species_bone_value x (1 + 0.25 x mutation_count + 0.05 x wins) )   // Marrow Echo x1.5
```

A slain **opposing** creature's bones go to the winner's lanista. Your own creature's bones always come back to you, even when the Verdict was carried out by a rival.

**Bone Ceremony** (30 to 60 s, skippable after the first viewing, with a short version always available). The screen darkens. The keeper kneels. The player:

1. Holds a gesture for 2 seconds ("closing the eyes").
2. Chooses an **Epitaph**: a one-line inscription from a generated set that reflects the creature's record, or custom text (24 chars). Stored in the Hall of Bones.
3. Chooses the bones' fate:
   - **Grind**: bones go to the bone store (usable for serums, breeding, upgrades; or sold at 5 marks each at the Bone-Broker).
   - **Keep**: one **Trophy** (skull, horn, or hide) is mounted on the Rack (5.9): a passive bonus (+1% Heat gain, +2 Resolve at Kin, or a patron-pleasing effect).
   - **Sow**: bury the remains in a pen (5.8); gives Imprint and keeps the creature's strongest mutation category alive.

Death by age uses the same Ceremony with a softer variation (the keeper stays longer). No Ceremony choice is mandatory or penalizing; choosing differently is always a priced trade.

---

## 9. Economy

All values TUNABLE. Currencies: **Marks** (coin), **Bones** (material), **Favor** (standing), **Regard** (per-patron), plus items.

### 9.1 The debt clock

- **Season Debt:** 4,500 marks at the start of a Campaign (Marrow difficulty).
- **Interest:** 3% of the outstanding balance each Tally, rounded down, **before** the installment.
- **Installment schedule (minimum due each Tally):** Weeks 1 to 4: 200. Weeks 5 to 8: 300. Weeks 9 to 12: 400. Paying more is always allowed and reduces the balance.
- **Season Reckoning** (Week 12 Tally): the full remaining balance is called. Paying it wholly yields the debt-free endings; failing to pay it converts the remainder to **Indenture** (10.4).
- **Treadmill by design:** at the minimum payment the balance barely falls (see 9.9 worked example: a 273-mark reduction in four weeks, because interest is about 130 per week). The player must earn beyond minimums.

### 9.2 Marks: income and costs

**Income:** bout purses (7.8), patron stipends (9.7), commissions, selling trophies (60 to 400), selling bones (5 per bone), sale of captured creatures to patrons or rivals (appraisal x0.5), tournament purses.

**Fixed weekly costs:**

- Lodging: 30. Pen rent: 15 per starting pen (3 pens = 45, so fixed = **75**). Additional pens +20.
- Feed: Small 10, Medium 20, Large 35, Huge 60 at Standard ration (5.4 for other rations).

**Occasional costs:** expedition supplies (6.1), salves (20) and poultices (30), scouting (25), serums (bones, below), upgrades (5.9), breeding (9.5).

### 9.3 Bones

Sources: slain beasts (8.4), loot (6.4), scraps from Ceremony Grind, the first Bone-Meal each week from the pens' dust (2 bones at no cost). Uses: serums, breeding (10 per attempt), pen upgrades, Splice and Quench (12 to 40), bone sale (5 marks).

**Bone values** (4.8): Strix 4, Hound 8, Lurker 8, Boar 9, Stag 12, Crawler 14, Sloth 14, Wyrm 40.

### 9.4 Serums and items

Crafted at the **Marrow-Still** (unlocked by default; upgraded for speed). Serums use bones plus, for rare ones, Marrow Vials.

| Serum | Cost | Effect |
|---|---|---|
| Ironmarrow (combat) | 6 bones | +3 HIDE for 1 bout |
| Quickening (combat) | 6 bones | +25% action gain for 1 bout |
| Calm (combat) | 6 bones | Temper -30, NERVE +2 for 1 bout |
| Fury (combat) | 8 bones | Temper +30, +15% damage for 1 bout |
| Mending (care) | 8 bones | Light wound heals instantly; Deep heals 1 week faster |
| Growth: Might / Vigor / Speed / Reflex (permanent) | 16 bones each | +1 stat (max once per stat per creature every 4 weeks, capped by Potential) |
| Quench | 12 bones | Suppress one Stirring |
| Splice | 30 bones + 1 Marrow Vial | Re-roll a Stirring or add a mutation of a chosen category; 20% chance of an Abhorrent result |
| Lethe Draught | 12 bones | Clear one memory |
| Antidote | 6 bones | Cure Poison/Rot |
| Gilding | 14 bones | +25% Heat gain for 1 bout (crowd-pleaser) |
| Stillness | 8 bones | Stress -30 immediately |
| Whelp-Milk | 10 bones | +25% drill growth for 2 weeks (Whelps only) |
| Marrow-Broth (feed) | 7 bones per week | See 5.4 |

### 9.5 Trophies and breeding

**Trophies**: from kills (8.4) and from titled creatures. Trophy Rack holds 6 (upgrade to 10). 24 at launch. Each gives one passive effect. They may be sold to patrons.

**Breeding** (Prime creatures, same species, in the same pen, both Bond >= 20): cost **10 bones + 60 marks**. **Gestation:** Hound 3, Boar 4, Strix 2, Lurker 3, Stag 5, Crawler 6, Sloth 6, Wyrm 10 weeks. **Litter size:** 1 to 3 (Strix 3, Wyrm 1). **Inheritance:** stats = average of parents +/-2 (clamped by new Potential); each parent's *Heritable* mutation (Common and Uncommon only) passes at 35%; Abhorrent does not pass; habitat tag (5.8). Whelp stage is 12% of lifespan, so a Hound born in Week 4 is a fighting Prime in Week 8. One litter per pair per 6 weeks. Breeding raises the pair's Stress by 15.

### 9.6 Upkeep summary

Weekly: fixed 75 + feed + serums in use. Biggest drains: Large beasts, Marrow-Broth, pen upgrades. An empty pen still charges rent. Retired creatures eat at half cost.

### 9.7 Patrons

Each patron has **Regard** 0 to 10.

- **Stipend** = `80 + 40 x Regard` marks per Tally (Regard 1 = 120; Regard 10 = 480).
- **Commission**: an optional goal for a bout (e.g., "win with 3+ scars", "spare your opponent", "field a Marrow-Echo creature"). Payoff 150 to 600 marks and +1 Regard. Failure: -1 Regard.
- **Patron pressure** on the Verdict vote: a patron attending the bout moves K by up to +/-10 according to taste.
- **Conflict:** Widow Ghesk vs. the Pale Magistrate; Captain Dross vs. the Magistrate; Brother Anvel opposes none but is distrusted by the House.

A new patron appears when Favor first reaches 10 (first patron), 25, 50, 75. At most 3 patrons may be active at once.

### 9.8 Creditor claims

At each Tally, if the full minimum cannot be paid, a **Notice** is issued. Rules (all FIXED):

1. Partial payment is accepted. The shortfall carries.
2. Late Fee: 10% of the carried shortfall is added each Tally.
3. **Notice 1** (first missed Tally): visible warning with exact numbers, no loss.
4. **Notice 2** (second consecutive miss, or carried shortfall above 600): the **Claim** triggers on the **next Tally only**.
5. A Claim seizes the creature with the **highest Appraisal**, unless the player names a substitute with Appraisal >= 80% of it, or posts a **Bone Bond** (bones equal to 50% of the Appraisal).
6. The Claim preview is shown from the moment Notice 2 is issued: the creature at risk, its Appraisal, and each option to avoid it.
7. A Claim never takes the player's only creature; instead the House issues a **Writ of Service** (a Debtor's Bout against a Brutal card).

`Appraisal = (species_bone_value x 15 + 25 x titles + 40 x rare_mutations + 5 x wins) x age_factor` (Whelp 0.6, Prime 1.0, Waning 0.7, Failing 0.3). Example: an unmutated Ash Hound = 120.

### 9.9 Worked example: four weeks

Starting conditions (Marrow difficulty): Marks 500, Bones 20, Debt 4,500, Favor 10. Roster: Ash Hound (feed 20), Gutter Boar (feed 20). Fixed costs 75. Installment 200. Interest 3%.

| Item | Week 1 | Week 2 | Week 3 | Week 4 |
|---|---|---|---|---|
| Opening marks | 500 | 275 | 190 | 170 |
| Expedition | -60 (Ashfall; caught a Strix) | 0 | 0 | -40 (Gutter Weirs; caught a Lurker) |
| Bout slots | 1 (Tolerated) | 1 (Tolerated, Favor 15) | 2 (Known, Favor 21) | 1 (Tolerated, Favor 11) |
| Bout results | Hound wins: +160 | Boar wins: +160 | Hound wins: +160; Strix loses: +55 | Boar wins: +160 |
| Patron stipend | 0 | +120 (Widow Ghesk, Regard 1) | +120 | +120 |
| Medicine | 0 | -40 (2 salves) | -30 (poultice for the Strix) | -20 (1 salve) |
| Feed and fixed | -125 (75 + 20 + 20 + 10) | -125 | -125 | -145 (adds Lurker feed 20) |
| Installment | -200 | -200 | -200 | -200 |
| Closing marks | 275 | 190 | 170 | 45 |
| Interest (3%, rounded down) | 135 | 133 | 131 | 128 |
| Debt after installment | 4,435 | 4,368 | 4,299 | 4,227 |
| Bones | 28 (+8 from the slain beast) | 28 (spared) | 36 (+8) | 36 (spared) |
| Favor | 15 | 21 | 11 | 5 |

Notes on the worked example:

- **Week 1:** Hound wins, crowd votes Slay, player slays. Favor: +2 (win) +2 (Heat 55) +1 (follow the crowd) = +5, so 10 -> 15. Bones +8 (Hound-value opponent with no mutations).
- **Week 2:** Boar wins with Heat 90; the crowd votes Spare and the player spares. +2 +3 +1 = +6, so 15 -> 21 (Known, 2 slots next week).
- **Week 3:** Bout A: Hound wins, slays on a Slay vote: +2 +2 +1 = +5 (26). Bout B: the Strix loses; Varn would slay. `K = 40 + 0.30 x 60 (Heat) + 10 (crit finish) - 1 (Strix Renown 4) = 67`. The player Pleads: cost `4 + floor(0.6 x 17) = 14`. Favor: 26 -1 (loss) -14 = **11**, dropping back to Tolerated. The Strix survives with a Deep wound (out 2 weeks, so it cannot fight in Week 4).
- **Week 4:** Boar wins against a mutated opponent (Abhorrent). `K = 40 + 12 (Heat 40) + 15 (Abhorrent) - 3 (opponent Renown 12) = 64`. The player spares against the Slay vote: cost `-(2 + floor(0.5 x 14)) = -9`. Favor: 11 +2 +1 -9 = **5**.
- **After four weeks:** debt fell from 4,500 to 4,227 (273 net, even though 800 was paid in installments, because interest took 527). Marks 45, bones 36, three creatures plus one Lurker, Favor 5. The player is alive, barely, and Favor is precarious: the treadmill is working as designed.

---

## 10. Progression

### 10.1 Career arcs (per creature)

A creature's career is tracked by **Renown** (0 to 100) and titled stages:

1. **Gutter-Born** (Renown 0 to 14): a wild thing in a pit.
2. **Contender** (15 to 34): known to the Marshal.
3. **Pit Veteran** (35 to 59): fought and scarred, a draw.
4. **Champion** (60 to 84): headlines; attracts patrons' commissions.
5. **Legend** (85+): immortalized in the Hall of Bones, even after death.

Each stage unlocks a **Career Perk** (one chosen from three; TUNABLE). Example for Hound: Contender: Pack Cry range doubled. Veteran: +1 order slot. Champion: Patron-pleasing banner (+10% commission pay).

### 10.2 Retirement

Offered at the Waning stage, after a Maim, or at Renown 60+. A retired creature can no longer fight but cannot die in the arena.

- **Kennel of Honor:** retire in place at half feed; provides a **Veteran's Aura** (+1 NERVE to pen neighbors).
- **Stud:** breeding at 50% cost; offspring inherit +1 Potential (once).
- **Keeper's Companion:** one per kennel; grants a global small bonus, appears in the Keeper's Night vignettes, and cannot be claimed by Creditors (FIXED).
- **Hall of Bones:** on death by age, the Hall records the epitaph and awards Legacy (10.5).

### 10.3 The twelve-week campaign

| Weeks | Phase | Beats |
|---|---|---|
| 1 to 2 | **Prologue** | Tutorial through play: first Hunt, first bout, first Tally. Gutter Pit only. |
| 3 | First Audit | Pit tier opens. A Tallyman visits in person. Widow Ghesk offers her first commission. |
| 4 | Varn's Challenge | Ilsa Varn issues a Brutal card with a named duel. |
| 5 to 6 | Rising | Ribcage Wood and Seeping Deep open. Sand tier at Week 6. |
| 6 | **Feast of Ash** | A festival bout (Spectacle commission from all patrons). |
| 8 | **The Marrow Tide** | Global event: all pens' Vein Pressure +20 for 2 weeks; mutation surge. The Throat opens. |
| 9 | Grand tier | The Grand Amphitheater opens. Patron conflicts intensify. |
| 10 to 11 | Qualifiers | Win 3 Pit-or-higher bouts to qualify; invitations issued Week 11. |
| 12 | **Final Tournament** | Days 1 to 4 normal care; Day 5: Quarter-final; Day 6: Semi-final; Day 7: Final; then Reckoning. |

**Tournament:** 8 lanistae (the player, the five rivals, two unaligned entrants). Each round is a 1v1 Duel; the same creature may fight two rounds with Fatigue penalties. Purses: Quarter 600, Semi 1,200, Final 3,000. Heat starts at 50. All Verdicts are Open. The Champion appears in the Final, not before.

### 10.4 Endings

Seven endings. Determined by the debt status at Reckoning, tournament result, mercy ratio (spares / verdicts), and flags.

| Ending | Condition |
|---|---|
| **Ledger Closed** | Debt paid in full; did not win the tournament. A quiet exit. |
| **The Ash Crown** | Debt paid and tournament won. The player buys a seat in Vael's bone-court. |
| **Chattel** | Tournament won, debt unpaid: the House takes the purse; Indenture for another season. |
| **Mercy Road** | Spare ratio >= 70% and Bond Kin with a Companion; the player leaves; marrow-light fades near them. |
| **The Butcher's Seat** | Slay ratio >= 60% and 15+ kills: the player becomes the Marshal's hand. |
| **Claimed** | The House has claimed 3+ creatures or the roster is empty at Reckoning. |
| **Marrow Ascendant** (secret) | A Grave Wyrm with Marrow Echo and Bond Kin, an Anvel Regard of 8+, and the player chooses to enter the Wyrm in the Final, then give it to the Heart-Sand rather than to the verdict. Uthren stirs. |

Endings are earned by play; none requires a specific grind. Ending screens show a ledger of the campaign.

### 10.5 Legacy

After a Campaign, the player earns **Ash** (Legacy currency): `10 + 3 per week of debt cleared/100 + 5 per Legend + 8 if endings secret`. Ash is spent in the **Hall of Bones** on sidegrade unlocks: alternate starting kits, **Heirloom Pen** (carry one habitat mutation), codex entries, new Epitaph phrases, and cosmetic kennel items. Rule: Legacy never adds more than +5% total power (TUNABLE) so a fresh player and a veteran are comparable.

---

## 11. Meta: difficulty and fairness

### 11.1 Difficulty

Three modes, choosable at campaign start and changeable only before Week 3:

| Setting | Tallow (Penitent) | Marrow (Standard) | Ossuary (Hard) |
|---|---|---|---|
| Interest | 2% | 3% | 4% |
| Installment scale | x0.8 | x1.0 | x1.2 |
| Purse scale | x1.15 | x1.0 | x0.9 |
| Resolve per bout | 4 | 3 | 3 |
| Opponent rating cap | x0.95 | x1.0 | x1.1 |
| Notice grace | 2 missed tallies | 1 | 0 |

Permadeath is on in all modes. Difficulty changes economy and opponent strength, not the fairness guarantees below.

### 11.2 Permadeath fairness: guaranteed never unfair (FIXED)

1. **No dice-roll deaths.** A creature dies only from (a) a Verdict decision, (b) age, (c) a Creditor Claim (a loss, not a death), or (d) a Sealed bout or a Let Them Fight breach the player opted into.
2. **Combat cannot kill.** HP 0 is Down; death requires a Verdict or Sealed terms.
3. **Plead always works** if the cost can be paid, and the cost can always be paid (marks, then debt).
4. **Age warning:** 4 weeks, clear banner, no exceptions.
5. **Mutation warning:** one-week Stirring and a suppression option.
6. **Breach warning:** Signs the day before, a free Reinforce, and no lethal outcome without opt-in.
7. **Sealed is opt-in:** never offered unless toggled on.
8. **Honest odds:** displayed bands contain the true win rate; verified by CI test with 200 sims.
9. **Matchmaking fairness:** every slot includes a Fair or Safe card; opponent rating never exceeds 120% of the best available creature at that tier (rating cap in 11.1 applies).
10. **No hidden stats that change outcomes.** Every modifier is inspectable. Hidden mutations on opponents widen odds bands rather than silently changing them.
11. **Deterministic seeds:** the combat seed is committed when the card is picked. Reloading cannot reroll a bout. Saves are autosaved at boundaries to prevent scumming.
12. **Claims are previewed.** The House never takes a creature without two Tallies' notice and a stated way out.
13. **Expedition Hands are never Lost** without an explicit, warned choice to push on.

---

## 12. UI/UX

### 12.1 Principles

- **Portrait only, one hand.** Primary actions live in the bottom 40% of the screen (thumb zone). Info lives at the top. Nothing important is only in the corners.
- **Touch targets** >= 48 dp. No hover-only information; long-press is always paired with an explicit "Info" button.
- **The ledger as UI:** screens are pages in a creditor's ledger and a keeper's field book. Typography is serif with ink-stamp headers.
- **Always show the price** before a confirm. Every irreversible action shows a "cost" line: marks, Favor, bones, bond.
- **Safe areas** respected via `DisplayServer.get_display_safe_area()`.
- **Fast forward** and **Skip** everywhere animation is non-interactive.
- **Numbers are shown with labels** (icons plus text), never color alone.

### 12.2 Screen list

1. Boot and Title
2. Campaign Select / New Campaign (difficulty, seed)
3. **Hub / Calendar** (the week strip and "next day" button)
4. **Tally** (ledger: income, costs, debt clock, notices, claim preview)
5. Roster (cards in a vertical list)
6. **Creature Sheet** (stats, condition, mutations, scars, memories, bonds, titles, age band)
7. **Enclosure Overview** (pens grid, neighbor arrows, Marrow readouts)
8. **Pen Detail** (residents, rations, upgrades, habitat mutations)
9. Breach Response
10. Expedition Planner (zone, Hands, supplies)
11. Expedition Run (Track, Approach cards, Tether capture)
12. Intake and Triage
13. Market and Marrow-Still (serums, items, scouting)
14. Breeding Pit
15. Patrons and Rivals (Codex)
16. **Card Selection** (3 cards per slot)
17. **Orders Setup**
18. **Arena** (battle playback, order bar, Resolve ring)
19. **Verdict** (crowd gesture field, Thumb)
20. Bone Ceremony
21. Hall of Bones (Legacy, Epitaphs)
22. Campaign Map (12-week track)
23. Tournament Bracket
24. Ending and Ledger
25. Settings and Accessibility
26. Save slots and Backups

### 12.3 Arena UI

Top: two banners (name, title, HP bar with numeric value, status icons). Center: the pit. Bottom: **order tray** (current order icons, trigger slots) and a **Resolve ring** (3 pips) with intervention buttons that bloom on tap. Heat shown as a vertical crowd gauge on the right edge with icon markers at 60 and 80. Speed controls (1x/2x/4x/Skip) are bottom-left. Opening a menu slows time to 25%.

### 12.4 Accessibility

- Text scaling 80 to 200%; layouts reflow, no truncation of critical text.
- **Colorblind-safe palettes** (protanopia, deuteranopia, tritanopia modes); every status uses a shape/icon and label.
- **High-contrast mode** raises line weight and removes wash textures.
- **Reduce motion:** no screen shake, flashes, or parallax; crowd animation reduced to static poses with changes shown by posture.
- **Haptics toggle** with intensity.
- **Captions** for audio cues (e.g., "Crowd roars", "Bone-bell tolls").
- **Timing-free alternative** for Tether (assist mode, skip).
- **Screen reader labels** for core screens via the platform accessibility APIs. Verify support in Godot 4.7 (`# VERIFY-4.7`).
- Dyslexia-friendly font option.
- Left-handed layout mirror option.

### 12.5 Keeper's Night

A recurring vignette: a still image of the kennel at night, one line of text, one optional tap (Hand on flank, Keep watch). Triggered at bond thresholds and after a death. 16 at launch. Never gives a mechanical punishment; it is the game's tenderness.

---

## 13. Art and audio direction

### 13.1 Style

**Ink-and-ash illustration.** Heavy black linework, ash-grey washes, paper grain, deep shadow. Light is scarce, warm, and sourced: marrow-light, torches, lamp-oil. Silhouettes first. Creatures are drawn with thick, confident, slightly wobbly ink strokes and rendered as layered 2D rigs (`Skeleton2D`) with a limited animation set.

### 13.2 Palette (hex values; TUNABLE)

| Role | Name | Hex |
|---|---|---|
| Deepest background | Ash Black | `#0D0B0A` |
| Panel dark | Soot | `#1A1614` |
| Ink line | Charcoal Ink | `#2B2522` |
| Mid wash | Ash Grey | `#8C857A` |
| Highlight text | Bone White | `#E8DFCB` |
| Dried blood (primary accent) | Dried Blood | `#6B1F1A` |
| Fresh blood (alerts) | Old Blood | `#8E2A22` |
| Marrow-light | Corpse Gold | `#C9A24B` |
| Sand | Arena Sand | `#B59E78` |
| Sickness / mutation | Verdigris | `#4F6B5E` |

Colorblind modes remap Dried Blood / Old Blood / Verdigris to a luminance-separated set plus patterned fills. Rule: no two states are distinguished by color alone.

### 13.3 The faceless crowd

The crowd is a mass of **faceless silhouettes** in tiers (4 sets of body shapes, no facial features), instanced and shader-animated (GPU instancing, one draw call). Heat drives posture: slumped, leaning, raised fists, thumbs. At the Verdict, the field resolves into a visible gesture. Individuals are never singled out; the faceless crowd is the city.

### 13.4 Scar rendering

Scars accumulate visibly on creatures:

- Each creature has a **scar mask** per body zone. Scar stamps (hand-inked, 18 variants per zone) are composited into a per-creature **baked texture** whenever the scar list changes (not per frame).
- Severity maps to stamp size and darkness: Mark = a thin line; Wound = a ridge with stitched marks; Maim = missing material with a stump or a flattened feature (a notched ear, a clouded eye).
- The creature sheet shows a **scar map** with a legend. The arena banner shows scar count.
- Stack upgrades redraw the same zone so a heavily scarred creature reads as a battered silhouette.

### 13.5 Music

Low drone and bowed strings, bone percussion, a detuned music-box phrase that appears only at tender moments. Adaptive layers: base drone (always), rhythm layer (bout), choir layer (Heat >= 60), silence at Verdict, a single bone-bell. The Throat uses a sub-bass breath loop. 12 tracks at launch.

### 13.6 SFX and voice

Wet, close, physical impacts; dry, close breath. A continuous crowd murmur bed with chants shaped by Heat. No spoken dialogue by humans except the Tallymen's flat monotone figures-reading (optional, text-only fallback). The creature voices are the game's actors: each species has a distinct vocabulary (Hound snuffs, Strix clicks, Wyrm sub-bass). Roughly 220 SFX at launch.

---

## 14. Content scope for 1.0

| Content | Count |
|---|---|
| Species | 8 |
| Mutations | 36 (35 listed in 4.4, plus 1 reserved Wyrm mutation) |
| Habitat mutations | 12 |
| Pen upgrades | 12 |
| Zones | 5 |
| Expedition event cards | 40 |
| Breach events | 12 |
| Orders | 11 |
| Interventions | 7 |
| Serums and consumables | 14 |
| Trophies | 24 |
| Titles | 24 |
| Scar stamps | 18 per zone x 6 zones (108) |
| Memory types | 8 |
| Named rival lanistae | 5 (plus 1 Champion) |
| Patrons | 4 |
| Arenas | 4 (Gutter Pit, Ribs Pit, Bone Gallery, Amphitheater; plus the Heart-Sand) |
| Opponent templates | 60 |
| Campaign scripted beats | 12 weekly beats |
| Keeper's Night vignettes | 16 |
| Endings | 7 |
| Music tracks | 12 |
| SFX | about 220 |
| Localized strings | about 2,500 lines at launch (English first; keys localization-ready) |

---

## 15. Monetization stance

**Recommendation: premium paid, one-time purchase.** No ads, no consumables, no energy or timers, no pay-to-win, no loot boxes. Marrow Pit is a game about what things cost; an IAP shop contradicts its pillar.

- Price point: about a mid-tier premium mobile price (starting figure USD 9.99, TUNABLE).
- Optional later: paid expansion content (new zones, species) and cosmetic kennel packs. These must never gate the 12-week campaign or any ending.
- A free demo (the first two weeks) is a candidate.

**Open question (flagged for the owner):** premium versus free-to-start with a single "full game" unlock; price; whether cosmetics are acceptable; whether cloud save (platform-provided) is included at launch. Logged in `docs/OPEN_QUESTIONS.md`.

---

## 16. Out of scope for 1.0

- Multiplayer, PvP, asynchronous rivalry, and live-service features.
- Real-time or action-skill combat; direct control of creatures.
- Gacha, randomized paid rewards, ads, and any energy or timer mechanic.
- Landscape or tablet-specific layouts (tablets use scaled portrait).
- Console or desktop ports.
- Cross-species hybrids and a bestiary editor.
- Voiced human dialogue; full localization beyond English (keys are ready; translations are post-1.0).
- User-generated content and mod support.
- Online leaderboards and achievements beyond platform-standard ones (post-1.0).
- Procedural 3D creatures or 3D arenas.
- Human-versus-human combat or any depiction of human gore.

---

## Glossary

- **Abhorrent:** the top mutation rarity; shocks the crowd; raises kill pressure.
- **Action Meter:** per-creature gauge that fills by SPD; a creature acts at 100.
- **Appraisal:** the House's marks-value of a creature, used for Claims.
- **Ash:** Legacy currency, spent in the Hall of Bones.
- **Bone Bond:** bones posted to avoid a Claim.
- **Bones:** crafting material; sold at 5 marks each.
- **Bone Ceremony:** the rite after a death (Grind, Keep, Sow).
- **Bout Day:** Day 6; up to 3 bouts.
- **Breach:** an enclosure failure; always preceded by Signs.
- **Campaign:** 12 weeks ending in the Final Tournament.
- **Card:** a posted matchup offer.
- **Claim:** the House's seizure of a creature after Notice 2.
- **Cloth (Throw the Cloth):** concede a bout, skipping the Verdict.
- **Counting-House of Ossel:** the creditor institution; Factor Quill is its voice.
- **Dread:** the expedition risk meter.
- **Down:** HP 0; cannot die in combat.
- **Favor:** the crowd's regard for the player, 0 to 100.
- **Hands:** hired expedition crew (three).
- **Heat:** the in-bout crowd engagement meter, 0 to 100.
- **Imprint:** progress by which a pen acquires a habitat mutation.
- **Indenture:** unpaid Season Debt converted to servitude at Reckoning.
- **K (kill pressure):** the base of the crowd's vote.
- **Keeper Action:** one unit of care labor (5 per care day).
- **Lanista:** a gladiator-stable owner; the player is one.
- **Legacy:** meta-progression between campaigns.
- **Marks:** coin.
- **Marrow:** a pen property (0 to 100) driving mutation and lifespan drain.
- **Marrow-light:** the glow from Uthren's bones that mutates flesh.
- **Memory:** a creature's record of subjects and grudges that modifies combat.
- **Notice:** a formal warning for a missed installment.
- **Order:** a pre-set combat instruction; may be conditional (a Trigger Order).
- **Plead:** pay Favor to save your fallen creature from a rival's slay.
- **Potential:** the per-stat cap of an individual creature.
- **Regard:** a patron's standing with the player, 0 to 10.
- **Renown:** a creature's own fame, 0 to 100.
- **Resolve:** the per-bout currency for interventions.
- **Sealed:** fight-to-death terms; opt-in only.
- **Season Debt:** the debt owed at campaign start.
- **Sow:** bury remains in a pen to seed a habitat mutation.
- **Stirring:** the one-week warning that a mutation is coming.
- **Tally Day:** Day 7; weekly accounting and the Week Turn.
- **Tallymen:** agents of the Counting-House.
- **Tether:** the touch capture minigame.
- **Thumb:** the final Verdict decision by the winner's lanista.
- **Uthren, the Unburied:** the dead god on whose body Vael is built.
- **Vael:** the city.
- **Week Turn:** the end-of-week simulation step.
- **Writ of Service:** a forced bout when the House cannot Claim a lone creature.
