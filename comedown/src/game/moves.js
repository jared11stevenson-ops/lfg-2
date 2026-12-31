// Every blow in the game. Times are clip seconds: t = [first active, last active].
// reach: gap he wants at contact. hit: how the body takes it. pz: posture damage multiplier. brk: opens a guard. heavy: cannot be guarded.
// L / H: what light and heavy lead to. w: weight, 0 light to 3 finishing; drives freeze, shake and sound.
export const MOVES = {
  // Saint Nobody, bare hands
  jab: { clip: 'jab', t: [.13, .2], dmg: 7, range: 1.75, reach: 1.02, hit: 'hitF', L: 'cross', H: 'upper', w: 0, at: 'head' },
  cross: { clip: 'cross', t: [.15, .24], dmg: 9, range: 1.85, reach: 1.05, hit: 'hitR', L: 'hook', H: 'slam', w: 1, at: 'head' },
  hook: { clip: 'hook', t: [.2, .3], dmg: 13, range: 1.85, reach: .98, hit: 'hitL', push: 3, L: 'butt', H: 'hay', w: 1, at: 'head' },
  butt: { clip: 'butt', t: [.18, .28], dmg: 18, range: 1.7, reach: .82, hit: 'gut', push: 9, pz: 1.5, L: 'jab', H: 'body', w: 2, at: 'head', big: 1 },
  body: { clip: 'body', t: [.23, .34], dmg: 17, range: 1.8, reach: .95, hit: 'gut', push: 2.5, pz: 1.8, brk: 1, L: 'cross', H: 'slam', w: 2, at: 'gut', big: 1, charge: .16 },
  upper: { clip: 'upper', t: [.28, .4], dmg: 24, range: 1.9, reach: .9, hit: 'fall', push: 5, brk: 1, L: 'jab', H: 'body', w: 2, at: 'head', big: 1 },
  slam: { clip: 'slam', t: [.42, .54], dmg: 29, range: 2.1, reach: 1.05, hit: 'crumple', brk: 1, pz: 1.6, push: 3, aoe: 1.5, L: 'jab', H: 'body', w: 2, at: 'head', big: 1 },
  hay: { clip: 'hay', t: [.42, .56], dmg: 38, range: 2.05, reach: 1.02, hit: 'spin', brk: 1, pz: 2, push: 13, L: 'jab', H: 'body', w: 3, at: 'head', big: 1 },
  kick: { clip: 'kick', t: [.22, .33], dmg: 15, range: 2.2, reach: 1.25, hit: 'gut', push: 9, pz: 1.2, brk: .5, L: 'cross', H: 'body', w: 2, at: 'gut', big: 1 },
  tackle: { clip: 'tackle', t: [.14, .46], dmg: 16, range: 1.35, lunge: 7.6, hit: 'fall', push: 9, brk: 1, pz: 1.4, L: 'stomp', H: 'body', w: 2, at: 'gut', big: 1 },
  stomp: { clip: 'stomp', t: [.26, .36], dmg: 13, range: 1.7, reach: .7, hit: 'hitF', low: 1, L: 'stomp', H: 'stomp', w: 1, at: 'gut' },
  shove: { clip: 'shove', t: [.12, .24], dmg: 2, range: 1.8, reach: 1, hit: 'gut', push: 9, pz: 6, brk: 1, L: 'jab', H: 'body', w: 1, at: 'gut' },
  clear: { clip: 'clear', t: [.2, .58], dmg: 13, range: 2.5, hit: 'fall', push: 12, brk: 1, aoe: 4, pz: 1.5, L: 'jab', H: 'body', w: 2, at: 'head', big: 1 },
  riposte: { clip: 'upper', t: [.28, .4], dmg: 44, range: 2.2, reach: .9, hit: 'fall', push: 8, brk: 1, pz: 2.4, L: 'jab', H: 'body', w: 3, at: 'head', big: 1, rate: 1.25 },
  // Something heavy he picked up
  wSwing: { clip: 'swing', t: [.31, .43], dmg: 21, range: 2.35, reach: 1.45, hit: 'hitL', push: 4, pz: 1.3, L: 'wBack', H: 'wOver', w: 2, at: 'head', big: 1, rate: 1.35, arm: 1 },
  wBack: { clip: 'back', t: [.24, .36], dmg: 23, range: 2.35, reach: 1.45, hit: 'hitR', push: 5, pz: 1.3, L: 'wSwing', H: 'wOver', w: 2, at: 'head', big: 1, rate: 1.15, arm: 1 },
  wOver: { clip: 'over', t: [.55, .66], dmg: 40, range: 2.5, reach: 1.35, hit: 'crumple', push: 3, pz: 2, brk: 1, aoe: 1.4, L: 'wSwing', H: 'wSwing', w: 3, at: 'head', big: 1, rate: 1.45, arm: 1 },
  // Everybody else
  ePunch: { clip: 'cross', t: [.15, .24], dmg: 9, range: 1.75, reach: 1.05, lunge: 4, hit: 'hitR', rate: .42, name: 'cross', next: 'eHook2', w: 1, at: 'head' },
  eHook: { clip: 'hook', t: [.2, .3], dmg: 12, range: 1.8, reach: 1, lunge: 4, hit: 'hitL', rate: .5, name: 'hook', w: 1, at: 'head' },
  eHook2: { clip: 'hook', t: [.2, .3], dmg: 11, range: 1.8, reach: 1, lunge: 4, hit: 'hitL', rate: .62, name: 'hook', w: 1, at: 'head' },
  eQuick: { clip: 'jab', t: [.13, .2], dmg: 8, range: 1.7, reach: 1, lunge: 3, hit: 'hitF', rate: .5, name: 'jab', w: 0, at: 'head' },
  ePipe: { clip: 'swing', t: [.31, .43], dmg: 15, range: 2.3, reach: 1.45, lunge: 4.5, hit: 'hitL', rate: .6, name: 'swing', next: 'eBack', w: 2, at: 'head', arm: 1 },
  eBack: { clip: 'back', t: [.24, .36], dmg: 14, range: 2.3, reach: 1.45, lunge: 4, hit: 'hitR', rate: .52, name: 'backswing', w: 2, at: 'head', arm: 1 },
  eOver: { clip: 'over', t: [.55, .66], dmg: 26, range: 2.7, reach: 1.5, lunge: 3, hit: 'fall', rate: .72, push: 5, name: 'overhead', aoe: 1.5, heavy: 1, w: 3, at: 'head', big: 1 },
  eSwat: { clip: 'swing', t: [.31, .43], dmg: 18, range: 2.7, reach: 1.5, lunge: 3, hit: 'hitL', rate: .46, push: 7, name: 'swat', aoe: 2, w: 2, at: 'head', next: 'eOver', big: 1 },
  eBash: { clip: 'bash', t: [.4, .52], dmg: 13, range: 2.1, reach: 1.1, lunge: 6, hit: 'gut', rate: .72, push: 6, name: 'shield', heavy: 1, w: 2, at: 'gut' },
  eCharge: { clip: 'charge', dmg: 22, range: 1.7, hit: 'fall', push: 9, name: 'charge', heavy: 1, w: 3, at: 'gut' },
  eYank: { clip: 'swing', t: [.31, .43], dmg: 6, range: 4.4, reach: 3.4, lunge: 1, hit: 'gut', rate: .55, push: -8, name: 'hook line', w: 1, at: 'gut', arm: 1 },
};
for (const k in MOVES) MOVES[k].id = k;
// Posture each body can take before it is open. Regained when left alone.
export const POSTURE = { breaker: 58, hook: 48, gunner: 32, brute: 120, shield: 78, nobody: 64, mara: 60 };
// How often each kind gets its guard up when he starts something.
export const GUARDS = { breaker: .3, hook: .2, gunner: 0, brute: 0, shield: .9 };
// Seconds the attacker and the body are held at contact.
export const FREEZE = [.045, .065, .1, .15];
