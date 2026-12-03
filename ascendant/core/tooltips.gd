class_name Tooltips
extends RefCounted
## Hover help for the HUD: what each number means and what to do about it. `at()` is pure so it can be tested without a screen.
const TEXT := {
	"name": "Your generation in the bloodline, your life stage (juvenile, adult, elder) and how many animals you have killed.",
	"hp": "Hit points. At zero this animal dies and an heir takes up the line. Rest, food and time restore them.",
	"fed": "Food reserve. Graze (E) or eat a carcass to refill it. Hungry animals weaken; well-fed ones can mate.",
	"stamina": "Spent by running, dodging and special moves. It refills when you slow down; at zero you cannot dodge.",
	"age": "Life so far. Old animals slow down and die. Mate before then to pass your traits on.",
	"ab_strike": "Strike with your body's weapon: teeth, claws, beak or sting. The dark fill shows the cooldown.",
	"ab_dodge": "A quick sideways dash that costs stamina. Use it to escape a bite.",
	"ab_ability": "Your body's special move. It differs by kind (a lash, a burst of quills, flight, a snap) and has a long cooldown.",
	"ab_mate": "Pair with a nearby mate (Z cycles through candidates). Your young inherit a blend of your two bodies.",
	"ab_graze": "Hold to eat plants where you stand, or to eat a carcass you stand beside.",
	"clock": "World time. Seasons turn, and civilisations take years to rise: press ] to speed time up (up to 64x) and [ to slow it.",
	"species": "Species alive in this world now, and species that have gone extinct since it began.",
	"dawns": "How many times a species has awakened into a people: when minds, tools and numbers come together.",
	"people_age": "The age your people has reached: Primitive, Settled, Engineered, Industrial, Electric, Orbital, Ascendant.",
	"people_seeks": "The kind of dominion your people seeks (trade, conquest or research) and the road its inventors follow. Press P for the full page.",
	"people_orbit": "What stands between your people and orbit. Fix the first thing named: rank among the powers, order at home, or an empty treasury. Press O for odds.",
	"people_doctrine_wait": "A new age has begun and a doctrine choice is waiting. Press 1, 2 or 3 within the time shown.",
	"people_doctrines": "Doctrines your people has adopted: each shifts what it is good at.",
	"ruler": "The people that holds hegemony: it rules a large share of the world, and every other people grows warier of it.",
	"first_orbit": "The first people to reach orbit. A rival's launch does not end your game: you can still settle the sky and transcend.",
	"first_transcend": "The first people to pass beyond the world's story. No people has gone further.",
	"steps": "The first steps of the game, in order. Each ticks off when you do it; then the objective tracker takes this place.",
	"objectives": "Goals this run: ages climbed, wonders raised, orbit, transcendence and more. They feed your legacy score at the end.",
	"chronicle": "The latest events in the world and in your own story. The Journal (J) keeps the whole history.",
	"mate_box": "A potential mate and how its traits compare with yours. Z picks the next, R pairs.",
	"awaken_gate": "One of the four things a kind needs before it can awaken into a people: a mind, hands, numbers and accumulated culture. All four must hold at once.",
	"p_age": "Progress to the next age. Ages unlock new crafts, wonders and doctrines; each needs enough knowledge, not only time.",
	"p_orbit": "The first thing blocking orbit, in order: rank among the powers, order at home, a funded programme. Fix it and the next shows.",
	"p_doctrine_offer": "A doctrine on offer for this age. Press its number to adopt it; if you wait too long, your elders choose.",
	"p_doctrine_held": "A doctrine your people holds. A star marks the signature doctrine of your kind of animal.",
	"p_norm": "A cultural norm your people holds: its effect on the people, where it came from, and the traits it slowly breeds in the animals.",
	"v_relation": "How this people feels about yours, from hostile (left) to friendly (right). Trade, gifts and shared enemies raise it; raids and embargoes lower it.",
	"v_tags": "Grasp is how much you understand their speech; then friendly or hostile, and any pact, alliance or embargo between you.",
	"v_tongue": "The channel each of you speaks through, how much they share, and the most you could ever understand them. Study their speech (6) raises it.",
	"v_pidgin": "Words the two peoples have built between them. Each concept becomes known as understanding grows.",
	"v_personality": "What this rival seeks, how often it has changed course, and the last lesson it drew. Rivals learn from what works.",
	"o_odds": "The odds that this people reaches orbit first, and about how many ticks it still needs at its present pace.",
	"o_lever": "A reason your people is held back, in words, with what moves it. Pull the first lever first.",
	"o_biosphere": "Planetary health from 0 to 100%. Below about 80% food and growth dip for every people; below 65% they are failing.",
	"o_emitters": "Who adds most to the greenhouse stock, as a share of all emissions. An accord halves a people's share for 300 ticks.",
	"o_accord": "A clean-works accord halves your emissions for 300 ticks and makes accord-holding neighbours think better of you. Sign one in the diplomacy panel (7).",
}

## the text of the first registered region that contains p ("" if none); tips = [[Rect2, id], ...] with later entries on top
static func at(tips: Array, p: Vector2) -> String:
	for k in range(tips.size() - 1, -1, -1):
		if (tips[k][0] as Rect2).has_point(p): return str(TEXT.get(tips[k][1], ""))
	return ""
