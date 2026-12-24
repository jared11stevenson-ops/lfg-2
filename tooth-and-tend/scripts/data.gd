class_name Data
# Species, coats, arenas, moves (frame data at 60 Hz) and the circuit. Tune the game here.

const SPECIES := {
	"wolf": {"name": "Timber wolf", "kind": 0, "scale": 1.12, "half": 1.1, "diet": "meat", "likes": ["meat", "fish"], "price": 90, "blurb": "Quick, relentless, happiest in the middle of a long combo.", "stats": {"hp": 1.06, "atk": 1.06, "spd": 1.16}, "special": "Bloodhowl rush", "ult": "Pack of one", "voice": 1.25, "pal": {"A": "#7d8288", "B": "#a08c74", "C": "#ddd6c6", "D": "#24282e", "iris": "#f0b52e"}, "rib": 0.19, "furry": true},
	"tiger": {"name": "Bengal tiger", "kind": 1, "scale": 1.14, "half": 1.14, "diet": "meat", "likes": ["meat", "fish"], "price": 140, "blurb": "Glass cannon. Appears behind you, then in front of you, then the bell rings.", "stats": {"hp": 1.0, "atk": 1.16, "spd": 1.1}, "special": "Shadow leap", "ult": "Thousand stripes", "voice": 0.85, "pal": {"A": "#e07a18", "B": "#c25a10", "C": "#f6ead6", "D": "#120c08", "iris": "#c2d24c"}, "rib": 0.235, "furry": true},
	"bear": {"name": "Grizzly bear", "kind": 2, "scale": 1.12, "half": 1.16, "diet": "fish", "likes": ["fish", "fruit", "meat"], "price": 130, "blurb": "Slow to start, very hard to stop. Heavy blows shrug off light hits.", "stats": {"hp": 1.08, "atk": 1.0, "spd": 0.86}, "special": "Quake slam", "ult": "Avalanche", "voice": 0.6, "armor": 1, "pal": {"A": "#6b4325", "B": "#8a5c33", "C": "#b98a58", "D": "#2b190e", "iris": "#6b3b16"}, "rib": 0.33, "furry": true},
	"lion": {"name": "Barbary lion", "kind": 3, "scale": 1.16, "half": 1.16, "diet": "meat", "likes": ["meat"], "price": 200, "blurb": "Rules the middle distance. That roar is not for show.", "stats": {"hp": 1.1, "atk": 1.08, "spd": 1.0}, "special": "Royal roar", "ult": "King’s verdict", "voice": 0.7, "pal": {"A": "#cf9550", "B": "#8a4c1c", "C": "#efd9ae", "D": "#3a1c0d", "iris": "#e6a42a"}, "rib": 0.235, "furry": true},
	"rhino": {"name": "Black rhino", "kind": 4, "scale": 1.06, "half": 1.42, "diet": "greens", "likes": ["greens", "fruit"], "price": 180, "blurb": "A landslide with opinions. Charges straight through other people’s plans.", "stats": {"hp": 1.08, "atk": 0.92, "spd": 0.82}, "special": "Juggernaut", "ult": "Continental drift", "voice": 0.5, "armor": 1, "pal": {"A": "#6b655d", "B": "#7d7369", "C": "#8f8577", "D": "#34302c", "iris": "#4a2b16"}, "rib": 0.36, "furry": false},
	"gorilla": {"name": "Silverback", "kind": 5, "scale": 1.1, "half": 0.86, "diet": "fruit", "likes": ["fruit", "greens"], "price": 190, "blurb": "Longest arms in the ring, and brings his own rocks.", "stats": {"hp": 1.12, "atk": 1.12, "spd": 0.95}, "special": "Boulder hurl", "ult": "Ground and pound", "voice": 0.75, "pal": {"A": "#26272d", "B": "#a7a9b0", "C": "#4a4242", "D": "#0e0e11", "iris": "#8a4a1c"}, "rib": 0.36, "furry": true}
}

const COATS := {
	"wolf": [{}, {"A": "#d9d6cf", "B": "#cfc6b6", "C": "#ffffff", "D": "#8f959b", "iris": "#7fc4e8"}, {"A": "#2b2a2d", "B": "#3a3230", "C": "#575055", "D": "#0b0b0d", "iris": "#e8562a"}, {"A": "#a8623a", "B": "#b57a4c", "C": "#ecd8bd", "D": "#4a2414", "iris": "#e8c02a"}],
	"tiger": [{}, {"A": "#e9e2d6", "B": "#d8cfc0", "C": "#ffffff", "D": "#2c2826", "iris": "#7fb9e8"}, {"A": "#2a2422", "B": "#1c1816", "C": "#4a403a", "D": "#050505", "iris": "#f0a020"}],
	"bear": [{}, {"A": "#f0e8d8", "B": "#ffffff", "C": "#e2d6c0", "D": "#bfb29c", "iris": "#2a1a10"}, {"A": "#211c1b", "B": "#2c2422", "C": "#a07a50", "D": "#0c0a0a", "iris": "#6b3b16"}],
	"lion": [{}, {"A": "#e8dcc4", "B": "#d8c094", "C": "#fff6e2", "D": "#a8895a", "iris": "#6fb4d8"}, {"A": "#8a5a34", "B": "#2a1610", "C": "#c79a68", "D": "#0d0706", "iris": "#f0c040"}],
	"rhino": [{}, {"A": "#5a5450", "B": "#6b5f58", "C": "#7c7068", "D": "#28231f", "iris": "#c0381a"}, {"A": "#a08070", "B": "#b8927c", "C": "#c8a890", "D": "#5a3c30", "iris": "#4a2b16"}],
	"gorilla": [{}, {"A": "#5a3018", "B": "#c07838", "C": "#54403a", "D": "#2a140a", "iris": "#c07020"}, {"A": "#d8d4cc", "B": "#ffffff", "C": "#b08a80", "D": "#9a948a", "iris": "#5a90b0"}]
}

const PLACES := {
	"meadow": {"name": "The Sanctuary", "top": "#3f86a8", "mid": "#a9cfc4", "hor": "#f7dfae", "sun": "#ffe2b4", "sunI": 3.3, "sunDir": [-0.55, 0.42, -0.62], "hemi": ["#c8e4ec", "#7d7a48", 1.5], "fog": "#d8dcb8", "fogD": 0.012, "ground": ["#5f7a2c", "#7d8f3c", "#8a6a3e"], "ridge": ["#5f8a66", "#8fb29a", "#bfd3b4"], "grass": ["#4d6e20", "#a3b84c"], "weather": "pollen", "sat": 1.08, "rim": "#ffd9a0"},
	"redrock": {"name": "Redrock Gorge", "top": "#1f6684", "mid": "#86bdb8", "hor": "#ffd6a0", "sun": "#ffcf9c", "sunI": 3.1, "sunDir": [-0.7, 0.26, -0.6], "hemi": ["#bcdce0", "#9a5a3a", 1.2], "fog": "#e6b48a", "fogD": 0.011, "ground": ["#b5552e", "#cc7440", "#8a3a20"], "ridge": ["#a84a2a", "#cc7848", "#e8a874"], "grass": ["#9a7a34", "#d8b45c"], "weather": "dust", "sat": 1, "rim": "#ffd8a8"},
	"frost": {"name": "Frostfang Pass", "top": "#1f4f6e", "mid": "#8fc3cc", "hor": "#f6e6da", "sun": "#ffe6cc", "sunI": 2.7, "sunDir": [0.6, 0.34, -0.6], "hemi": ["#bfe0ee", "#7f98a8", 1.05], "fog": "#cfe0e2", "fogD": 0.017, "ground": ["#c6d8de", "#a9c3cd", "#86a3b0"], "ridge": ["#7f9fae", "#a9c3cc", "#d3e0e0"], "grass": null, "weather": "snow", "sat": 1, "rim": "#dff4ff"},
	"jungle": {"name": "Temple of Roots", "top": "#1f5a4c", "mid": "#7fb08a", "hor": "#eef0b8", "sun": "#fff3b8", "sunI": 3.4, "sunDir": [0.35, 0.6, -0.7], "hemi": ["#c8ecc0", "#3a4a22", 1.05], "fog": "#a9c998", "fogD": 0.026, "ground": ["#4a5a28", "#64733a", "#4a3a24"], "ridge": ["#3a6a4c", "#6a9a72", "#9fc49a"], "grass": ["#2f5a1c", "#8ab040"], "weather": "leaves", "sat": 1.1, "rim": "#f4ffc0"},
	"caldera": {"name": "The Caldera", "top": "#2a1a24", "mid": "#8a3426", "hor": "#ff9a4a", "sun": "#ffd0a8", "sunI": 3.4, "sunDir": [-0.3, 0.22, -0.8], "hemi": ["#f0b8a0", "#6a3424", 1.7], "fog": "#7a3626", "fogD": 0.015, "ground": ["#4a3f3c", "#5c4d47", "#332a29"], "ridge": ["#2c1412", "#4c1c14", "#7a2c1a"], "grass": null, "weather": "embers", "sat": 1.12, "rim": "#ff7a3a", "lava": 1}
}

# s: startup, a: active, r: total frames; reach: gap covered beyond both bodies; hs/bs: hit and block stun; kb: knockback.
const MOVES := {
	"l1": {"clip": "l1", "s": 6, "a": 4, "r": 22, "dmg": 5, "reach": 0.72, "hs": 17, "bs": 11, "kb": 1.6, "lunge": [3, 8, 3], "limb": "fl", "chain": ["l2", "l3", "heavy", "launch", "sweep", "pounce", "special", "ult", "grab"]},
	"l2": {"clip": "l2", "s": 6, "a": 4, "r": 22, "dmg": 5, "reach": 0.76, "hs": 18, "bs": 11, "kb": 1.6, "lunge": [2, 8, 3.6], "limb": "fr", "chain": ["l3", "heavy", "launch", "sweep", "pounce", "special", "ult", "grab"]},
	"l3": {"clip": "l3", "s": 9, "a": 4, "r": 33, "dmg": 9, "reach": 0.82, "hs": 26, "bs": 14, "kb": 6, "lunge": [6, 11, 5], "limb": "mouth", "snap": 1, "chain": ["special", "ult"]},
	"heavy": {"clip": "heavy", "s": 18, "a": 5, "r": 43, "dmg": 16, "reach": 0.85, "hs": 34, "bs": 18, "kb": 7, "guard": 34, "kd": 1, "lunge": [14, 20, 4.5], "limb": "fl", "big": 1, "cost": 12, "chain": ["special", "ult"]},
	"launch": {"clip": "launch", "s": 10, "a": 4, "r": 37, "dmg": 9, "reach": 0.7, "hs": 40, "bs": 14, "kb": 1.4, "up": 8.4, "guard": 16, "lunge": [7, 12, 3.6], "limb": "mouth", "big": 0.7, "cost": 10, "chain": ["jump", "special", "ult"]},
	"sweep": {"clip": "sweep", "s": 9, "a": 4, "r": 28, "dmg": 6, "reach": 0.85, "hs": 30, "bs": 12, "kb": 2, "trip": 1, "guard": 14, "lunge": [5, 10, 3], "limb": "fl", "chain": ["special", "ult"]},
	"pounce": {"clip": "pounce", "s": 14, "a": 12, "r": 45, "dmg": 12, "reach": 0.45, "hs": 30, "bs": 17, "kb": 7, "kd": 1, "guard": 18, "lunge": [13, 27, 9], "hop": 3.4, "limb": "fl", "big": 0.8, "cost": 14, "chain": ["special", "ult"]},
	"air": {"clip": "air", "s": 6, "a": 20, "r": 60, "dmg": 9, "reach": 0.5, "hs": 24, "bs": 14, "kb": 4, "limb": "fl", "airborne": 1, "chain": []},
	"grab": {"clip": "grab", "s": 8, "a": 3, "r": 30, "dmg": 15, "reach": 0.5, "throw": 1, "lunge": [4, 9, 4], "limb": "fl", "chain": []},
	"rush": {"clip": "l3", "s": 7, "a": 40, "r": 62, "dmg": 7, "reach": 0.6, "hs": 22, "bs": 9, "kb": 3, "lunge": [5, 36, 9.5], "multi": 9, "hits": 4, "last": {"kd": 1, "kb": 8, "dmg": 11}, "limb": "mouth", "chain": ["ult"], "loopClip": 26},
	"shadow": {"clip": "launch", "s": 24, "a": 6, "r": 52, "dmg": 17, "reach": 0.95, "hs": 40, "bs": 16, "kb": 2, "up": 8.8, "blink": 14, "limb": "mouth", "big": 1, "chain": ["ult", "jump"]},
	"quake": {"clip": "heavy", "s": 18, "a": 5, "r": 48, "dmg": 12, "reach": 0.8, "hs": 34, "bs": 18, "kb": 6, "kd": 1, "shot": "quake", "limb": "fl", "big": 1.2, "armor": 1, "chain": ["ult"]},
	"roar": {"clip": "roar", "s": 15, "a": 2, "r": 50, "dmg": 0, "reach": 0, "shot": "roar", "shots": [15, 21, 27], "limb": "mouth", "chain": ["ult"]},
	"jugger": {"clip": "charge", "s": 16, "a": 46, "r": 88, "dmg": 20, "reach": 0.35, "hs": 40, "bs": 24, "kb": 12, "kd": 1, "guard": 45, "lunge": [15, 60, 10], "armor": 1, "limb": "mouth", "big": 1.3, "chain": ["ult"], "stopOnHit": 1},
	"boulder": {"clip": "hurl", "s": 28, "a": 1, "r": 52, "dmg": 0, "reach": 0, "shot": "boulder", "limb": "fl", "chain": ["ult"]}
}

const CIRCUIT := [
	{"place": "redrock", "key": "wolf", "coat": 3, "name": "Dustjaw", "lv": 1, "skill": 0.05},
	{"place": "redrock", "key": "gorilla", "coat": 1, "name": "Old Clay", "lv": 2, "skill": 0.15},
	{"place": "redrock", "key": "lion", "coat": 2, "name": "Sultan Ember", "lv": 3, "skill": 0.3, "boss": "Keeper of the gorge", "unlock": "lion"},
	{"place": "frost", "key": "wolf", "coat": 1, "name": "Hoarfrost", "lv": 4, "skill": 0.35},
	{"place": "frost", "key": "tiger", "coat": 1, "name": "Snowblind", "lv": 5, "skill": 0.45},
	{"place": "frost", "key": "bear", "coat": 1, "name": "Mother Glacier", "lv": 6, "skill": 0.52, "boss": "She has never been moved", "unlock": "rhino"},
	{"place": "jungle", "key": "tiger", "coat": 0, "name": "Whisper", "lv": 7, "skill": 0.58},
	{"place": "jungle", "key": "rhino", "coat": 2, "name": "Mudcrown", "lv": 8, "skill": 0.64},
	{"place": "jungle", "key": "gorilla", "coat": 2, "name": "The Pale Idol", "lv": 9, "skill": 0.72, "boss": "The temple’s last guest", "unlock": "gorilla"},
	{"place": "caldera", "key": "bear", "coat": 2, "name": "Cinderback", "lv": 10, "skill": 0.78},
	{"place": "caldera", "key": "tiger", "coat": 2, "name": "Eclipse", "lv": 11, "skill": 0.85},
	{"place": "caldera", "key": "rhino", "coat": 1, "name": "Magmaheart", "lv": 13, "skill": 0.95, "boss": "The mountain, on legs", "unlock": null}
]
