// Field dimensions follow the WFDF rule book: 100 m x 37 m with 18 m end zones.
export const FIELD = { halfW: 18.5, halfL: 50, goal: 32, brick: 18 };
export const DT = 1 / 60;
export const CATCH_H = 1.25;
export const inBounds = (x, z, m = 0) => Math.abs(x) <= FIELD.halfW + m && Math.abs(z) <= FIELD.halfL + m;
/** Is (x,z) inside the end zone a team attacking in `dir` scores in? */
export const inEndzone = (x, z, dir) => Math.abs(x) <= FIELD.halfW && z * dir > FIELD.goal && z * dir <= FIELD.halfL;

/** How the ground treats runners. */
export const SURFACE = { turf: { top: 1, push: 1, grip: 1, tire: 1 }, sand: { top: .945, push: .88, grip: .92, tire: 1.25 } };
export const OFFENCE = { auto: { name: 'House style', note: 'Whatever your club likes' }, vert: { name: 'Vertical', note: 'Stack up the middle, cut to the sides' }, ho: { name: 'Horizontal', note: 'Spread wide, attack the gaps' }, deep: { name: 'Deep shot', note: 'Clear out and send it long' }, weave: { name: 'Small ball', note: 'Handlers keep it moving' } };
export const DEFENCE = { man: { name: 'Person', note: 'Everyone takes someone' }, zone: { name: 'Zone', note: 'Three-player cup, wall behind' }, help: { name: 'Deep help', note: 'Give the short pass, stop the long one' } };

export const DIFFICULTY = {
  rookie: { name: 'Rookie', react: .36, cover: .82, noise: 1.9, block: .55, speed: .94, bid: .35, decide: 1.8, risk: .5 },
  club:   { name: 'Club',   react: .20, cover: .93, noise: 1.0, block: .75, speed: .985, bid: .65, decide: 1.0, risk: .32 },
  elite:  { name: 'Elite',  react: .10, cover: 1.0, noise: .7, block: .92, speed: 1.02, bid: .9, decide: .8, risk: .22 },
};
/** The player's own AI teammates are the same solid club side at every difficulty. */
export const TEAMMATE = { name: 'Teammate', react: .15, cover: .97, noise: .9, block: .8, speed: 1, bid: .65, decide: 1, risk: .32 };
