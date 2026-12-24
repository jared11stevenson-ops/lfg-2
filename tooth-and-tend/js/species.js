// The six fighting species: skeleton landmarks [height, forward], flesh radii, coat, diet and fighting style.
const SPECIES = {
  wolf: {
    name: 'Timber wolf', kind: 0, scale: 1.12, half: 1.1, diet: 'meat', likes: ['meat', 'fish'], price: 90,
    blurb: 'Quick, relentless, happiest in the middle of a long combo.', stats: { hp: .95, atk: .95, spd: 1.14 },
    special: 'Bloodhowl rush', ult: 'Pack of one', voice: 1.25,
    J: { hips: [.80, -.46], chest: [.80, .26], neck: [.92, .48], head: [1.12, .68], shX: .13, hpX: .12, sh: [.70, .34], el: [.45, .25], wr: [.13, .34], pz: .40, hp: [.74, -.46], kn: [.50, -.32], hk: [.24, -.62], fz: -.52, tail: [[.86, -.62], [.74, -.84], [.56, -1.0], [.42, -1.12]] },
    R: { rib: [.19, .25, .32], waist: [.18, .15], pel: [.16, .18, .2], neck: [.17, .12], arm: [.10, .065, .045], leg: [.13, .085, .045, .042], paw: [.062, .05, .095], tail: [.05, .08, .065, .02] },
    fur: [.075, .11, .022, .016, .10], pal: { A: '#7d8288', B: '#a08c74', C: '#ddd6c6', D: '#24282e', iris: '#f0b52e' }
  },
  tiger: {
    name: 'Bengal tiger', kind: 1, scale: 1.14, half: 1.14, diet: 'meat', likes: ['meat', 'fish'], price: 140,
    blurb: 'Glass cannon. Appears behind you, then in front of you, then the bell rings.', stats: { hp: .92, atk: 1.12, spd: 1.08 },
    special: 'Shadow leap', ult: 'Thousand stripes', voice: .85,
    J: { hips: [.80, -.56], chest: [.79, .30], neck: [.88, .55], head: [1.02, .78], shX: .16, hpX: .15, sh: [.70, .40], el: [.44, .30], wr: [.14, .40], pz: .47, hp: [.74, -.56], kn: [.50, -.38], hk: [.22, -.72], fz: -.60, tail: [[.84, -.76], [.62, -1.04], [.42, -1.30], [.50, -1.56]] },
    R: { rib: [.235, .275, .38], waist: [.225, .20], pel: [.20, .21, .25], neck: [.21, .165], arm: [.135, .10, .075], leg: [.165, .115, .06, .06], paw: [.092, .06, .12], tail: [.055, .048, .045, .04] },
    fur: [.038, .05, .02, .014, .03], pal: { A: '#e07a18', B: '#c25a10', C: '#f6ead6', D: '#120c08', iris: '#c2d24c' }
  },
  bear: {
    name: 'Grizzly bear', kind: 2, scale: 1.12, half: 1.16, diet: 'fish', likes: ['fish', 'fruit', 'meat'], price: 130,
    blurb: 'Slow to start, very hard to stop. Heavy blows shrug off light hits.', stats: { hp: 1.18, atk: 1.12, spd: .86 },
    special: 'Quake slam', ult: 'Avalanche', voice: .6, armor: 1,
    J: { hips: [.84, -.50], chest: [.88, .26], neck: [.96, .52], head: [1.06, .78], shX: .21, hpX: .20, sh: [.76, .36], el: [.46, .26], wr: [.14, .36], pz: .44, hp: [.76, -.50], kn: [.46, -.34], hk: [.15, -.60], fz: -.46, tail: [[.92, -.72], [.90, -.80], [.88, -.86], [.86, -.92]] },
    R: { rib: [.33, .37, .44], waist: [.34, .31], pel: [.31, .33, .32], neck: [.27, .20], arm: [.19, .15, .115], leg: [.23, .17, .11, .10], paw: [.12, .075, .15], tail: [.06, .06, .05, .04] },
    fur: [.085, .10, .03, .025, .05], pal: { A: '#6b4325', B: '#8a5c33', C: '#b98a58', D: '#2b190e', iris: '#6b3b16' }
  },
  lion: {
    name: 'Barbary lion', kind: 3, scale: 1.16, half: 1.16, diet: 'meat', likes: ['meat'], price: 200,
    blurb: 'Rules the middle distance. That roar is not for show.', stats: { hp: 1.04, atk: 1.06, spd: 1 },
    special: 'Royal roar', ult: 'King’s verdict', voice: .7,
    J: { hips: [.80, -.56], chest: [.81, .28], neck: [.94, .50], head: [1.12, .74], shX: .16, hpX: .15, sh: [.72, .38], el: [.45, .28], wr: [.14, .38], pz: .45, hp: [.74, -.56], kn: [.50, -.38], hk: [.22, -.72], fz: -.60, tail: [[.84, -.76], [.62, -1.0], [.42, -1.22], [.46, -1.46]] },
    R: { rib: [.235, .285, .37], waist: [.22, .19], pel: [.19, .20, .24], neck: [.21, .17], arm: [.13, .095, .072], leg: [.16, .11, .058, .058], paw: [.09, .06, .12], tail: [.045, .035, .03, .03] },
    fur: [.03, .12, .02, .014, .03], pal: { A: '#cf9550', B: '#8a4c1c', C: '#efd9ae', D: '#3a1c0d', iris: '#e6a42a' }
  },
  rhino: {
    name: 'Black rhino', kind: 4, scale: 1.06, half: 1.42, diet: 'greens', likes: ['greens', 'fruit'], price: 180,
    blurb: 'A landslide with opinions. Charges straight through other people’s plans.', stats: { hp: 1.24, atk: 1.08, spd: .82 },
    special: 'Juggernaut', ult: 'Continental drift', voice: .5, armor: 1,
    J: { hips: [.84, -.66], chest: [.84, .30], neck: [.90, .64], head: [.90, .90], shX: .22, hpX: .21, sh: [.72, .44], el: [.46, .36], wr: [.15, .44], pz: .48, hp: [.74, -.64], kn: [.46, -.50], hk: [.17, -.74], fz: -.68, tail: [[.94, -1.0], [.76, -1.07], [.62, -1.09], [.50, -1.09]] },
    R: { rib: [.36, .39, .50], waist: [.38, .36], pel: [.34, .36, .36], neck: [.29, .23], arm: [.20, .15, .12], leg: [.24, .17, .12, .12], paw: [.125, .08, .13], tail: [.04, .03, .025, .03] },
    fur: [0, 0, 0, 0, 0], pal: { A: '#6b655d', B: '#7d7369', C: '#8f8577', D: '#34302c', iris: '#4a2b16' }
  },
  gorilla: {
    name: 'Silverback', kind: 5, scale: 1.10, half: .86, diet: 'fruit', likes: ['fruit', 'greens'], price: 190,
    blurb: 'Longest arms in the ring, and brings his own rocks.', stats: { hp: 1.1, atk: 1.1, spd: .94 },
    special: 'Boulder hurl', ult: 'Ground and pound', voice: .75,
    J: { hips: [.62, -.44], chest: [.98, .02], neck: [1.24, .20], head: [1.38, .33], shX: .33, elX: .42, wrX: .37, hpX: .17, knX: .27, sh: [1.08, .12], el: [.64, .04], wr: [.20, .28], pz: .32, hp: [.56, -.42], kn: [.36, -.12], hk: [.13, -.40], fz: -.26, tail: [[.6, -.5], [.6, -.52], [.6, -.54], [.6, -.56]] },
    R: { rib: [.36, .38, .32], waist: [.31, .27], pel: [.27, .25, .25], neck: [.25, .17], arm: [.20, .155, .115], leg: [.19, .14, .10, .09], paw: [.105, .085, .11], tail: [.05, .05, .05, .05] },
    fur: [.07, .06, .03, .012, .02], pal: { A: '#26272d', B: '#a7a9b0', C: '#4a4242', D: '#0e0e11', iris: '#8a4a1c' }
  }
};
// Alternate coats, used by rivals and by adopted animals.
const COATS = {
  wolf: [{}, { A: '#d9d6cf', B: '#cfc6b6', C: '#ffffff', D: '#8f959b', iris: '#7fc4e8' }, { A: '#2b2a2d', B: '#3a3230', C: '#575055', D: '#0b0b0d', iris: '#e8562a' }, { A: '#a8623a', B: '#b57a4c', C: '#ecd8bd', D: '#4a2414', iris: '#e8c02a' }],
  tiger: [{}, { A: '#e9e2d6', B: '#d8cfc0', C: '#ffffff', D: '#2c2826', iris: '#7fb9e8' }, { A: '#2a2422', B: '#1c1816', C: '#4a403a', D: '#050505', iris: '#f0a020' }],
  bear: [{}, { A: '#f0e8d8', B: '#ffffff', C: '#e2d6c0', D: '#bfb29c', iris: '#2a1a10' }, { A: '#211c1b', B: '#2c2422', C: '#a07a50', D: '#0c0a0a', iris: '#6b3b16' }],
  lion: [{}, { A: '#e8dcc4', B: '#d8c094', C: '#fff6e2', D: '#a8895a', iris: '#6fb4d8' }, { A: '#8a5a34', B: '#2a1610', C: '#c79a68', D: '#0d0706', iris: '#f0c040' }],
  rhino: [{}, { A: '#5a5450', B: '#6b5f58', C: '#7c7068', D: '#28231f', iris: '#c0381a' }, { A: '#a08070', B: '#b8927c', C: '#c8a890', D: '#5a3c30', iris: '#4a2b16' }],
  gorilla: [{}, { A: '#5a3018', B: '#c07838', C: '#54403a', D: '#2a140a', iris: '#c07020' }, { A: '#d8d4cc', B: '#ffffff', C: '#b08a80', D: '#9a948a', iris: '#5a90b0' }]
};
