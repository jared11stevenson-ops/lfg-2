class_name SpeciesTips
extends RefCounted
## Three lines per kind: how it plays, what threatens it, and how its people rise. Shown as hints early in a run and on the new-world screen.
const TIPS := {
	"vole": ["Small and everywhere: eat, breed and stay near cover; your young are many but each is fragile.", "Hawks, stoats and cats take the unwary in open grass: run from the sky before it is overhead.", "Your people spreads by runways and numbers; its early wealth is food and burrows, its ceiling is crowding."],
	"hare": ["Fast and watchful: outrun trouble and graze at dawn and dusk.", "Open ground is your home and your danger; a stoat or fox outlasts a tired hare.", "Hares rise by alarm networks and herd movement; they avoid wars and win by never being surprised."],
	"reedgnaw": ["Strong and aquatic: gnaw reeds, dam shallow water and carry materials.", "Ponds shrink in drought and wolves wait at the shore; keep your dams in repair.", "Your people grows by water works: ponds, canals and lodges turn a pair into a nation."],
	"mole": ["Blind and tunnelling: your hands and nose are your eyes, and the dark is safe.", "Floods and hard ground stop you; the surface is a lethal place by daylight.", "Moles rise by galleries and larders under the ground, hard to attack and slow to expand."],
	"squirrel": ["Climb and cache: hold seeds in trees and bury what you cannot eat.", "Ground predators and hungry winters; a forgotten cache is a lost life.", "Your people prospers by caches and canopy roads, and remembers where every store lies."],
	"stoat": ["A hunter: pounce, chase and strike; your bite is quick and your body is small.", "You are fragile and need steady prey; a bad season is a starving one.", "Stoats rise by hunting packs, tribute and war bands: conquest pays, and so does the grudge it earns."],
	"frog": ["Leap, swim and lash your tongue: wet places feed you, and your voice carries.", "Drying ponds and herons; the chorus is both a gift and a beacon.", "Frog peoples organise by the chorus: call codes, shared pools and wet roads, never open war."],
	"toad": ["Armoured by poison and patience: burrow by day, hunt in the damp dark.", "Cold snaps and drought; few friends and fewer allies.", "Toads rise by pond rites, burrow refuges and toxin stores: a people that is hard to hurt and slow to grow."],
	"weaver": ["Spin silk to trap, bind and climb: your web is a second body.", "Wind, rain and birds tear webs; a bare patch is a hungry one.", "Weaver peoples rise by silk and vibration: webs that carry goods, thought and warning, never one crowd."],
	"ant": ["Many bodies, one mind: pheromone trails, digging and carrying are your tools.", "Floods and fire kill a colony; lone ants die at once.", "Ants rise by queen-led colonies: logistics, gardens and supercolonies that grow faster than any kin."],
	"rook": ["Clever and social: fly, pry, carry and learn from others of your flock.", "Hawks and lean winters; the flock is safest in the open air together.", "Rooks rise by gossip, tools and schools: research runs fastest here, and wonder-making follows."],
	"kestrel": ["A sharp-eyed diver: hover, stoop and strike from above.", "You need open prey and wide skies; cold wet seasons are lean.", "Kestrels rise by territory and range: cliff eyries, strike wings and a long view, though never a crowd."],
	"skink": ["Quick, warm-loving and tail-dropping: bask, dart and burrow.", "Cold nights slow you; birds and snakes are all around.", "Skinks rise by sun stones and burrow galleries: steady, defensive, patient."],
	"porcupine": ["Slow and spined: a wall of quills makes a bad meal; chew bark and climb.", "Fishers and starvation; your slowness cannot flee.", "Porcupines rise behind quill barricades and salt-lick routes: nobody attacks twice."],
	"minnow": ["Dart in a school: speed, numbers and glassy bodies keep you alive.", "Pike, herons and falling water; a lone minnow is a meal.", "Minnows are alive but cannot awaken on their own; your line may evolve shoal brains and fin-grip, given generations (P panel)."],
	"pike": ["An ambusher of the reeds: wait, strike, and eat what you catch.", "Drained shallows and anglers' hooks; hunger when prey thins.", "Pike are alive but cannot awaken on their own; mouth tool-use is the road (P panel), and it is long."],
	"moonjelly": ["Drift and sting: no brain to speak of, just the tide and a net of nerves.", "Warm shallows and turtles; you are mostly water.", "Jellyfish have no road to a people: a nerve net cannot reach it. You are a spectacle, and a rule of the sea."],
	"mossnail": ["Slow and armoured: graze, secrete mucus and withdraw into your shell.", "Birds, crabs and drying ground; speed is not your answer.", "Snails have one long road: lose the shell, hunt, and grow arms, the way octopus ancestors did (P panel, 700 ticks of the right life)."],
	"abysscrab": ["A deep-floor armoured forager: strong claws and a cold, dark home.", "You live only on the deep floor; warm water and shallow mouths are fatal.", "Abyss crabs rise by vent forges and tunnels; ganglion fusion can raise their minds past the gate."],
	"nightbat": ["Hang by day, hunt by night: echolocation is your world.", "Cave collapses, owls and bright places; roosts are life.", "Bats rise by echo atlases and roost networks: a people that maps the dark and trades in sound."],
	"seahorse": ["Cling by your tail and wait: camouflage and slow patience are your tools.", "Storms, currents and anything quicker than you.", "Seahorses are alive but cannot awaken on their own; the prehensile tail and pair-bond memory are the road (P panel)."],
	"oarfish": ["A long, silvery drifter of the open water: slow, huge and rare.", "Shallows are a trap; deep water is your only safety.", "Oarfish are alive but cannot awaken on their own; their size is the only asset they carry."],
	"snapper": ["An ambusher with a worm-like lure: lie still in the mud and snap.", "Droughts and drained rivers; your long life is a slow clock.", "Snappers rise slowly and live very long: beak and forelimb dexterity is their evolutionary road (P panel)."],
	"coconutcrab": ["A heavy land crab: climb palms, crack nuts and take whatever is on the shore.", "Open sea and birds when you are young; your shell is thick but you live slowly.", "Coconut crabs rise by borrowed-shell homes and palm caches: a solitary, strong, defensive people."],
	"cockroach": ["A tireless scavenger: run, squeeze, eat almost anything and breed fast.", "Cold and bright light; you are hunted by nearly everything.", "Cockroaches rise by crowds, quorum councils and sealed larders: a hardy people that avoids war."],
	"glowworm": ["A tiny luminous lurer: glow to bring prey close, then eat.", "Drying caves and anything that finds your light first.", "Glowworms rise slowly by light and thread: a quiet people of constellations and snares."],
}
const KEYS := ["play", "peril", "path"]

static func line(arch: String, which: int) -> String:
	var t: Array = TIPS.get(arch, [])
	return str(t[which]) if which < t.size() else ""
