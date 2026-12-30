# Ashwick: Roads That Return. The Game Bible

Everything about the game in one place. **Spoilers from the first page.** The tables are filled in from the game's own data by `tools/make_bible.py`, so run that after changing content. Edit the words in `tools/bible.md`, never in this file.

Where to look for more: `LORE_BIBLE.md` (the full truth, and rules for writers), `DECISIONS.md` (every number and why), `CONTENT_GUIDE.md` (how to add things), `README.md` (how to build).

**In the game now:** {{counts}}

---

# 1. What this game is

**In one line.** You are the one everybody leans on, in a town no road will let you leave.

**The pitch.** By day you walk into forests full of the dead and cut through hundreds of them. By evening you come home to people who wave at you. You keep them fed, watered and sane. Some of them will die, and you will have to say something at the grave. All the while, underneath, there is a question the whole game is built on: every road out of Ashwick comes back to Ashwick. Somebody got out, once. How?

**The four promises.** If a new idea breaks one of these, it doesn't go in.
1. **One hero against hundreds.** Every hit lands: a pause, a shake, a spark, a sound.
2. **The town is people, not meters.** You should know their names. It should hurt.
3. **It is stressful, scary and heartbreaking, and there is hope in it.** A wedding. A song. A day when nobody died.
4. **Escape is the point, and there is no escape yet.** The player is always trying to get out. The game never says that they can't, and never says how. Few ever will.

**How it should feel to be the player.** Like the sheriff of a town that should not exist. Everyone thinks you know what you're doing. Your hands have started to shake, and you keep them in your pockets.

**It never ends.** It is a live game with regular updates. No credits, no final boss, no last page.

**Tone.** Quiet dread, dry humor, tenderness. The horror is hospitality: the town did this to itself out of love. Never gore for its own sake, never a jump scare that means nothing, never a villain who explains.

**Platform.** Android phones, landscape, touch. The target is a Galaxy S25: 60 frames a second, never under 30 with 200 enemies on screen.

---

# 2. The loop

**Town, forest, horde, loot, lord, home, night, morning.**

1. **Town.** Three hours a day to spend: work, promises, or sitting with somebody. There is always one more thing than you have hours for.
2. **Choose a road.** Pick a forest, and perhaps someone to take with you.
3. **Horde.** Fill the clear meter: 300 kills, or 200 and three elites.
4. **Loot.** Three minutes of quiet. Take what the town needs, or go into a hollow tree for a mini boss and better gear. You can't do both properly. That is the choice.
5. **The lord.** Comes when the timer ends, or when you ring the bell.
6. **Home.** They wave, if they are still alive. The day's news. Whatever is waiting for you.
7. **Night.** Usually nothing. Sometimes a siege. Sometimes the lamps go out, and you take one and go and look for people.

**Run shapes.** An ordinary run, a lord who comes early, a silent forest that wakes when you take too much, and an ambush in the middle of looting. No repeats until all four have been seen.

**Other ways out:** sieges on the wall, raids on rival towns, and the **long road**, a wagon through forest after forest where the pay rises and stopping is up to you.

**What dying costs.** In a run: half of what you gathered and anyone you found. On the wall: a last stand in the square. If the square is lost, **everything is gone but the Codex**. Nothing else in the game does that.

---

# 3. Heroes

Ten, from scripture and its edges. A hero is defined by a power nobody else has. Building freedom changes *how* you play a hero, never *what* the hero is.

{{classes}}

**How a hero is built.** Six skills, carry three. Two Ultimates, carry one. Three fighting styles. That makes 120 setups each. On top of that every skill has two forms, one or the other, and each form deepens later. Then keystones, a Path at level 12, and the shared mastery tree. Level cap 30.

**Teachers, not menus.** The three people who have been in town longest teach you: arms, body and calling. They show a step or two at a time, never the whole tree.

## Fighting styles
{{styles}}

## Skills
{{skills}}

---

# 4. Combat

- **Controls.** Stick on the left. Attack (tap for combos, hold for a heavy), Dodge, three skills and the Ultimate on the right. It aims for you. Lock on for lords.
- **Perfect dodge.** Dodge within 0.3 seconds of a big hit and the world slows, you hit harder and the dodge comes back.
- **Red ground.** Every attack that can really hurt you is drawn on the ground first. Always fair, always readable.
- **Omens.** Powers offered during a run, gone when it ends. A pair can fuse. Some are wagers.
- **Healing is scarce** on purpose. Winning a horde gives a little. So does a level.

**Omens in the game:** {{omens}}

**Special pieces** (gear that changes the rules): {{boons}}

**Weapons and armor.** Three weapon types per hero. Seven armor slots. Six rarities, Common to Relic. Sets give bonuses at two and four pieces.
- Sets: {{sets}}
- Traits: {{traits}}

---

# 5. The forests

{{biomes}}

**The hill.** Hollow Pines has a rock massif 60 m across with the roads cut through it as gorges, a natural bridge over one of them, and Sayle's Cut in the middle. It is kitbashed from six stones (two layered faces, a slab, a block, a worn boulder, a spill of rubble), about 850 pieces, but shaped in the order land is: beds laid down on one slant, rain cutting gullies through them, springs and pools where the water comes out, rubble under the cliffs it fell from, moss and ferns where it is wet (`world/massif.gd`). Low ridges of the same rock come up through the rest of the Pines on the same line. The hero is held by the walls. The horde climbs over them. It is a trial: if it plays well, the marsh and the ash get their own.

**Named places.** Twenty of them. Five of a forest's own places turn up on each walk, in a different spot every time, so no walk shows them all. The name comes up as you arrive. Put your hand on the one thing that asks for it and something happens, once: the sheep all turn round, the choir's lamps go out one at a time, the mill wheel starts turning the wrong way. You come away with supplies, and the first time with a page for the Codex.

{{places}}

**Wild things.** Crows go up when you get close. Hares run. After a fight, a street lamp stands a long way off between the trees, and goes out if you walk up to it. Nobody explains the lamp.

**Hollow trees.** The optional dungeons. Usually a lair: two rooms, a mini boss, very good loot, and the timer does not stop. Sometimes a quiet place that should not be there. Sometimes a door to a different forest.

**Everything that walks out of the trees**

{{elites}}

**Lords.** Three phases, a trick for whoever is paying attention, and four things to say: when they arrive, twice as they weaken, and at the end. They talk about what they want, never about how terrible they are. If a fight drags past 70 seconds, the lord tires.

**Beasts.** Tame them in their dens, walk with them, ride the big ones: {{beasts}}

---

# 6. The town

**The player leads. Other people run things.** You appoint somebody, and they do it their own way. That is the best rule in the town and new features should lean on it.

- **Seats:** {{seats}} Whoever holds one runs it by their flaw, so there are 35 ways a job can go. You can praise, warn or dismiss.
- **Arguments in the square.** Two leaders, one line each, back one. No meetings. Ever. The current ones: {{council}}
- **Needs.** Food, water, sanity, shelter, health, safety.
- **When it goes bad.** Under 50 sanity they argue. Under 30 they fight and steal. Under 15 they kill, or leave and found a town that hates you.
- **Cults** begin with one whisperer. Exile, convert or execute. All of them cost.
- **Rival towns** are led by people you knew, and they remember how you treated them.

{{buildings}}

**Trades.** {{survivor_skills}}

**Flaws.** {{flaws}}

**Jobs.** {{jobs}}

**Duties.** {{duties}}

**Defenses on the wall.** {{defenses}}

**Promises** (somebody asks you for something hard, and it is not on a list): {{quests}}

**The house.** Yours to rebuild. A bed, a hearth, trophies, a kennel, and somebody to come home to if it goes that way.

---

# 7. The people who matter

Nine people with a face, a history and something to lose. They come one at a time. They have their own things to say, their own trouble, and their own way of dying.

{{souls}}

**The rules for them**
- **They can die, and they stay dead.** The story does not stop. It goes on without them, and you feel the gap: a lantern on an empty seat, somebody still laying a plate, a line nobody answers any more.
- **They die because of something you did or didn't do.** You were away, you chose the other end of town, you never sat with them. Only once or twice in a whole town should it be nobody's fault.
- **You bury them and you choose what is said.** The town remembers which.
- **Osie never dies.** She stops speaking. That is worse.
- **Time is the only thing that helps.** An hour sitting with somebody costs an hour you needed for food. It always will.

**What it does to you.** Losses add up in the hero. You see the names of your dead over faces in the crowd. Later your hands shake and you hit a little less hard. Sitting with people brings you back. So does a wedding. The game never shows this as a number.

**The wedding.** Bess and Dov, if neither is lost and you gave them a push. It exists so that there is something to lose.

---

# 8. The three things

They can't be fought. They work on people's minds, they end in disaster, and each of them knows something true about the way out.

| It | Comes for | How it goes if you do nothing |
|---|---|---|
| **The Caller** | The grieving, in the voice of whoever they lost | One night they open the door |
| **The Gray Lady** | The tired ones who look after everybody | One morning they don't get up |
| **The Thin Man** | The guilty, who are already counting | They settle the account |

**The trade.** At four in the morning you can sit up with the person, which costs an hour and helps. Or you can let the thing talk, **which gives you a clue and costs them**. The player should hate how good a deal that is.

## The night walk
Some nights the lamps go out, one at a time, furthest from you first. Three to six people are outside. Something is walking, slowly, and walls don't stop it. You can't kill it. Turn your lamp on it and it stands still, for as long as the oil lasts. Reach people and lead them to any door that still has a light in it. One of the voices calling belongs to somebody you buried. **You will usually not get to everyone.** You can also bar the door and stay in bed. You will always have done that.

---

# 9. The way out

**The heart of the game's mystery, and hidden on purpose.** Nothing marks it. There is no quest log. It should take a community to solve, the way the great zombie secrets did. The numbers and the tune are different in every town, so an answer can't simply be copied; the *method* can.

**What it means** (the full version is in `LORE_BIBLE.md`): one person ever got out. Tam Pell's mother mourned him, truly, while he was still alive, and the count wrote him off. So to leave, somebody who loves you has to bury you and mean it, and can never know.

**The steps. Every one is solvable from something in the game.**

| | Step | What to do | Where the clue is |
|---|---|---|---|
| 1 | The notebook | Earn Thorne's trust, or find it after he dies, or in a hollow place later on | Thorne, or his things |
| 2 | Three stakes | Find one in each forest after it is cleared. They are not on the map. Count the notches | Notebook, page one |
| 3 | The well | Knock the three numbers on the lid, in order: pines, marsh, ashen | Osie's drawing: a tree, a wave, a flame |
| 4 | The bells | It knocks back five notes. Play them on the hand bells at the music stage | Osie's page: "a noise for if you had bells" |
| 5 | The last leaf | The register opens at a line written in marks. Each of the three things teaches some of the letters, if you let it talk. It reads: HE WAS WRITTEN OUT WHILE HE STILL WALKED | The things themselves |
| 6 | The empty grave | Dig up the right stone, Tam Pell. Every wrong one has somebody in it | The line, and Maud |
| 7 | The ferryman | Beat him after the grave. He tells you who paid to go the other way | The scrap of paper in the box |
| 8 | The gate | In a siege, stand at the gate, still, without attacking, for four seconds. They stop | Page l29: they are pushing it shut |
| 9 | The milestone | On the long road, third forest or later, look at the back of the stone | The notebook's margins |
| 10 | Be mourned | Dig a grave with your own name on it. Choose who finds you. They have to love you | Everything so far |
| 11 | The straight road | Take any forest road. When it is quiet, one of them is straight | You will know it |

**And then it isn't.** You get nearly a mile. You can see washing on a line. The Thin Man falls in beside you: you are in his book seven times, and one left over. You come home. Whoever buried you can't look at you.

**The question it leaves:** seven what? That is the next year of the story.

**Tell Maud, or don't.** Once you have dug up the empty box, you can tell her that her son is alive. If you do, she stops mourning, the road takes hold of him again, and he walks in at the gate hating you. If you don't, you let an old woman grieve at an empty grave. There is no right answer. Never write one.

**Rules for adding to the chain**
- Never add a marker, a counter or a hint button.
- Every step needs at least two clues in two different places.
- Every step should cost something, or scare the player, or both.
- Getting further must never make the player feel safe.
- The real escape stays shut until an update is built around it. If somebody does get out one day, somebody has to pay for it.

---

# 10. The truth (for makers only)

1. The town was dying of people leaving. It voted, by raised hands, that nobody should ever have to.
2. Seven people carried that vote down the well, to something that counts. What it has counted cannot be lost. It always comes back.
3. So nobody can leave, not even the dead. They are what the forest is full of.
4. The road is a slow spiral, not a circle.
5. **The horde is not attacking.** It is trying to hold the gate shut from outside, because the thing is inside.
6. The seven who carried the vote are the seven first heroes. The player did this. The player does not know.
7. Rival towns are other counts of the same town.
8. There is no last page.

**Never say in the game yet:** the word *Tally*, what is under the well, that the seven are the heroes, that rival towns are other counts, or what "seven" means.

**The Codex as it stands**

{{lore}}

**How it is told.** In found pages, in what people let slip, in four lines from each lord, and in painted scenes. Never by a narrator who explains. See *Rules for writers* in `LORE_BIBLE.md`.

---

# 11. Scenes

Paintings, a slow camera and a voice. They play once, can be skipped, and always show their words. The first time only, so that they never become a chore.

{{scenes}}

**The voice.** English, male, low and unhurried, tired and kind. He sounds like somebody who was there and has told nobody. He never performs, never growls, never sounds like a trailer. Pauses do the work. Thorne, Maud, Tam and the three things have voices of their own.

**The pictures.** Dark oil painting, visible strokes, nearly all shadow, one warm light. People are small, and seen from behind or far away. Never show a thing's face.

---

# 12. Look and sound

- **Style.** Dark storybook painting. Strong shapes, painted light. Color is kept for four things: blood red, candle gold, moon blue, and the green of something wrong.
- **Light means people.** Anywhere warm is somewhere that somebody is. That is why the lamps going out is frightening.
- **Forests.** Hollow Pines is cold blue mist. Weeping Marsh is green-black water. Ashen Grove is gray and ember.
- **The horde** must have faces.
- **Readable first.** If an effect hides red ground, the effect is wrong.
- **Music.** A theme for every forest, one for the horde, one for each lord, a quieter one for the town and one for its nights.
- **Screens.** As little as possible. Every screen lives behind a door in the town, and there is no menu bar. Two choices at a time. Big buttons. If it can be a person you walk up to, it should be.

---

# 13. How it is made

- **Engine.** Godot 4.5, GDScript, Mobile renderer. Android arm64.
- **Everything is data.** `tools/gen_data.py` writes `data/*.json`. Content packs in `content_updates/` are laid over the top.
- **Words** live in `tools/`: `lore_text.py` and `way_text.py` (Codex), `souls_text.py` (the nine people and the three things), `scene_text.py` (scenes), `place_text.py` (the named places), `town_text.py`, `tree_text.py`, `skill_text.py`, `style_text.py`.
- **Code by place.** `core/` (saves, menus), `combat/`, `world/` (forests, sieges, events), `town/` (the simulation, leaders, people, night, the way out), `ui/`.
- **The new parts.** `town/souls.gd`, `town/night.gd`, `town/way.gd`, `world/signs.gd`, `ui/tale.gd`, `ui/story.gd`.
- **Crowd.** One draw call per kind of creature, moved on the graphics chip. Cap 300.
- **Voices.** `tools/voice.py`, with Kokoro (Apache 2.0). **Paintings:** DreamShaper XL (OpenRAIL++), prompts in `scene_text.py`. **Surfaces:** Poly Haven (CC0). **Icons:** Game-icons.net (CC BY 3.0, credited in Settings).
- **Saves** are versioned. An update must never break one.
- **Before anything ships:** logic, tale, arena and day tests, a look at every screen, and an install over the old version.

---

# 14. What has been decided against

These came up, and the answer was no. Don't bring them back without a new reason.

- **In the town:** council meetings, work minigames, town layouts, whodunits, seasons as a system, petitioners, automatic morning reports, night markets, town riots as an event, evolving buildings, a clue wall.
- **In combat:** commanding the horde, kill-streak modes, grabbing and throwing, trained squads, siege giants, finishers as a system, two weapons at once, transformations.
- **In the world:** forest outposts, an underground forest, legendary hunts, storming rival towns as a mode.
- **Comfort features turned down:** automatic jobs, goal tracking, outfits, movable buttons, backup files.

**The pattern.** No meetings. No chores. No systems for their own sake. Anything that puts the player on their feet, among people, with something to lose, has been welcome.

---

# 15. What might come next

**Offered, and still open** (nobody has said yes to these): two heroes in one run; the lions' den; the stranger at the river; carrying something holy home; the walls that fall on the seventh lap; the tower with no top; being swallowed; three hundred against a camp; the flood; the wager; Thorne as a hero you can play.

**What would lift the quality most** (written down in 2.6): real numbers from the phone; music played on instruments, not made by a program; heroes who move in more than one way when they stand still; a first ten minutes that teaches by doing; more places in each forest; and one long playtest by somebody who has never seen the game.

**Held back in the story, in order:** the street under the tavern; the salt road; the forty-one children; the other wall; the sixth nail; what rings below; the hunt day; the second vote; the one who was never counted. The way out touches the sixth nail and the uncounted. Each is described in `LORE_BIBLE.md`.

**Known weak spots**
- Late fights are closer since 2.6, but still uneven: the same hero can win easily in one forest and barely in another.
- The Exorcist in the Ashen Grove at level 6 is winnable now, not safe.
- Speed on a real phone has not been measured since 1.9.

---

# 16. Every version so far

{{versions}}
