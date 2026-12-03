class_name EraFlavor
extends RefCounted
## One sentence per kind for three milestone ages: 1 Settled, 3 Industrial, 5 Orbital. Added to the chronicle line when a people enters that age.
const AGES := [1, 3, 5]
const LINES := {
	"ant": ["The first mounds hold more mouths than any forager could count.", "Foundries glow under the mounds, fed by tireless columns.", "A column of workers marches up the launch tower, one body of a million."],
	"weaver": ["Webs now hold whole households, each thread a message.", "Silk looms click all night and the web carries news faster than flight.", "Spinners hang a first thread from the ground to the sky."],
	"glowworm": ["Lures glitter on the cave roof where the people first settle.", "Furnace light joins the lanterns and the caverns never go dark.", "A thread of light climbs out of the cave mouth and does not stop."],
	"rook": ["Nests give way to rookeries, and the flock learns to teach.", "Smoke over the roost: the flock has learned wire, metal and the clock.", "The rooks watch their own rocket rise and argue about who saw it first."],
	"kestrel": ["Cliff eyries become permanent holdings with hunting ranges that are law.", "Strike wings and rail lines mark every range; no hunter is alone.", "The long gaze of the kestrels finally has somewhere higher to look."],
	"reedgnaw": ["The first lodge stands in its own pond and the pair becomes a village.", "Canals and sluices run machines, and the dams are now factories.", "From a pond city the first capsule rises on a column of steam."],
	"mole": ["Tunnels meet and the first gallery town opens under the roots.", "Bore works hum beneath the soil; the surface barely notices.", "The moles send a first hesitant light up from their deepest shaft."],
	"vole": ["Runways thicken into streets and every burrow has a neighbour.", "Packed warren cities send their steam up through a thousand grass chimneys.", "From a warren of millions, a very small rocket goes up."],
	"squirrel": ["A canopy of dreys links the trees; no store is forgotten.", "Cache ledgers become account books and the canopy a market.", "A squirrel remembers where the sky ends, and goes to bury a seed there."],
	"stoat": ["Dens are seized and held; the first hunting grounds are registered.", "War bands ride the new roads and the tribute never stops.", "Having taken every ground, the stoats turn to the one that is out of reach."],
	"hare": ["The warren grows into a drove with a watch at every ridge.", "Signal relays outrun any fox; the herd moves as one machine.", "The first hare to leave the ground never comes back down at all."],
	"frog": ["The chorus becomes a law, and the marsh a settlement.", "The wetlands are engineered and the evening chorus is amplified across the whole fen.", "The chorus is carried to orbit; the sky now answers."],
	"toad": ["Natal ponds are marked and kept; each is a home for generations.", "Pond works and poison stores keep a cautious people hard to hurt.", "Slowly, carefully, the toads put a capsule in the air."],
	"skink": ["Basking stones are shared and the nest is guarded by many.", "Kilns and sun-engines glow where the rocks once held the heat.", "The skinks bask in the light of a rocket they built to see it from above."],
	"minnow": ["The school turns as a city for the first time, thousands in one decision.", "Weirs and machines churn the shallows; the shoal has learned engines.", "The shoal rises out of the water, glittering, in a sealed bubble."],
	"pike": ["The reed beds are staked out, each lair a claim.", "Ambush becomes economy: water works strike as one.", "Having mastered every depth, the pike look up through the surface for the first time."],
	"moonjelly": ["The first bloom stays put and becomes a drifting city.", "Tides run engines; the swarm has learned light.", "Pale lanterns drift upward on a column of cold fire."],
	"mossnail": ["Shell upon shell: the first slow citadel is raised.", "Slow works at last: stone and mucus become industry.", "The shell-city's tower begins to turn into a launch pad."],
	"abysscrab": ["Vents are claimed and the first forge glows in the trench.", "Vent forges roar and the abyssal floor is laced with metal roads.", "From the deepest dark, a first crabbed rocket climbs toward a light none has seen."],
	"nightbat": ["Roosts are mapped and the first chorus of cave-cities begins.", "Echo atlases become machines that listen for the whole sky.", "Bats rise on engines they hear before they see."],
	"seahorse": ["Reed meadows are tended and every pair holds a plot.", "Kelp gardens and tidal engines turn the patient into the prosperous.", "The seahorses anchor a capsule to the sky and wait."],
	"oarfish": ["The long drifters gather for the first time at the same current.", "Ribbon cities stretch across the midwater, engine-lit.", "The oarfish unfurl a silver banner against the stars."],
	"snapper": ["Slow lures and long memories found the first permanent pool.", "Mud and brass: the old ambushers have learned machines.", "Patience pays: the snappers launch, and wait for the world to come to them."],
	"porcupine": ["The dens bristle: a wall of quills now surrounds a village.", "Barricades become works, and the whole hill is a fortress of industry.", "From behind the last wall, a rocket, quills outward."],
	"coconutcrab": ["Borrowed shells become homes handed down through generations.", "Palm groves hum with shore works; the strongest claws are guilds.", "The crabs climb their last palm and keep climbing."],
	"cockroach": ["Every crack in the wall becomes a hall and the crowd makes law.", "Sealed larders and tolerant industry run on everything the world throws away.", "From the cracks of a cast-off world, a surviving crowd goes up."],
}
static func line(society: String, era: int) -> String:
	var k: int = AGES.find(era)
	if k < 0: return ""
	var t: Array = LINES.get(society, [])
	return str(t[k]) if k < t.size() else ""
