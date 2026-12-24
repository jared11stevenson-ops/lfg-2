// ---------- Poses ----------
const PF = ['pz', 'py', 'pitch', 'roll', 'yaw', 'sp', 'sy', 'np', 'ny', 'hp', 'hy', 'hr', 'jaw', 'tp', 'ty', 'fa', 'ba', 'flx', 'fly', 'flz', 'frx', 'fry', 'frz', 'blx', 'bly', 'blz', 'brx', 'bry', 'brz', 'pw', 'lie'];
const PI_ = {}; PF.forEach((n, i) => PI_[n] = i); const PN = PF.length;
const pose = (o = {}) => { const p = new Float32Array(PN); for (const k in o) p[PI_[k]] = o[k]; return p; };
const mirror = p => { const q = Float32Array.from(p), sw = (a, b) => { const t = q[PI_[a]]; q[PI_[a]] = q[PI_[b]]; q[PI_[b]] = t; };
  for (const k of ['roll', 'yaw', 'sy', 'ny', 'hy', 'hr', 'ty']) q[PI_[k]] *= -1; for (const c of ['x', 'y', 'z']) { sw('fl' + c, 'fr' + c); sw('bl' + c, 'br' + c); } for (const k of ['flx', 'frx', 'blx', 'brx']) q[PI_[k]] *= -1; return q; };
const K = (f, o, e) => ({ f, p: o === null ? null : o instanceof Float32Array ? o : pose(o), e });
const mirrorClip = c => c.map(k => ({ ...k, p: k.p && mirror(k.p) }));
const BASE = {
  stand: pose(), fight: pose({ py: -.06, np: -.18, hp: .06, sp: -.04, flz: .07, frz: -.05, blz: -.07, brz: .05, jaw: .08, tp: .15 }),
  guard: pose({ py: -.17, pz: -.12, np: -.42, hp: -.30, pitch: .10, flz: .10, frz: .06, flx: -.03, frx: .03, sp: .1 }),
  sit: pose({ pitch: .62, py: -.40, pz: -.02, blz: .24, brz: .24, blx: .05, brx: -.05, np: .05 }),
  sleep: pose({ py: -.50, flz: .24, frz: .20, blz: .26, brz: .26, blx: .07, brx: -.07, np: -.75, hp: -.05, ny: .5, sy: .2, tp: -.3, ty: .7 }),
  rest: pose({ py: -.48, flz: .24, frz: .22, blz: .26, brz: .24, blx: .07, brx: -.07, np: .1, tp: -.3, ty: .4 }),
  eat: pose({ pitch: -.16, py: -.10, np: -1.05, hp: -.35, flz: .14, frz: .02, flx: .05, frx: -.05 }),
  down: pose({ lie: 1, roll: 1.42, fa: 1, ba: 1, np: -.1, hp: -.05, flz: .18, frz: .05, fly: .05, blz: .1, brz: -.05, tp: -.1 }),
  air: pose({ pitch: .18, flz: .16, frz: .10, fly: .22, fry: .18, bly: .16, bry: .12, blz: .05, np: -.1, tp: .4 }),
  float: pose({ pitch: .75, roll: .35, fa: 1, ba: 1, np: .3, hp: .4, jaw: .6, flz: .15, frz: -.05, fly: .1, blz: .15, brz: -.1, tp: .4 }),
  hurt: pose({ pz: -.16, pitch: .10, np: .15, hp: .35, hy: .45, hr: .25, jaw: .5, py: -.05 }), hurtHi: pose({ pz: -.28, pitch: .38, np: .35, hp: .45, hy: -.4, jaw: .8, fa: .5, fly: .1, py: -.06 }),
  stun: pose({ py: -.14, np: -.35, hp: -.1, hr: .3, jaw: .3, flx: .06, frx: -.06 }), roar: pose({ pitch: .10, py: -.04, np: .22, hp: .22, jaw: 1, flz: .1, frz: .04, tp: .5 }),
  rear: pose({ pitch: 1.0, pz: -.05, py: .02, fa: 1, fly: .12, fry: .2, flz: .18, frz: .12, blz: .12, brz: -.04, np: .05, jaw: 1, hp: .1 }), howl: pose({ pitch: .60, py: -.38, blz: .24, brz: .24, np: .55, hp: .75, jaw: .55 })
};
const CLIP = {
  l1: [K(0, null), K(4, { pz: -.05, yaw: -.18, roll: -.08, fly: .42, flz: -.02, np: -.1, jaw: .2 }), K(7, { pz: .26, yaw: .26, roll: .14, pitch: .14, flx: -.2, fly: .62, flz: .78, np: .05, jaw: .5, blz: -.1, pw: .5 }, 1), K(11, { pz: .22, yaw: .3, flx: -.34, fly: .2, flz: .5, np: 0, jaw: .3 }), K(22, null)],
  l3: [K(0, null), K(6, { pz: -.2, py: -.14, np: -.35, hp: .3, jaw: .9, flz: .1, frz: .1 }), K(10, { pz: .52, py: -.04, np: .12, hp: .05, jaw: 1, flz: .3, frz: .2, blz: -.18, brz: -.12 }, 1), K(13, { pz: .5, np: .08, hp: -.15, hr: .45, jaw: .05, flz: .3, frz: .2 }), K(19, { pz: .3, np: -.1, hp: -.2, hr: -.5, jaw: .05, flz: .2 }), K(34, null)],
  heavy: [K(0, null), K(12, { pitch: 1.0, pz: -.08, fa: 1, fly: .42, fry: .46, flz: .1, frz: .06, jaw: .9, np: .1, hp: .1, blz: .1 }), K(16, { pitch: 1.05, pz: -.04, fa: 1, fly: .5, fry: .52, flz: .1, frz: .1, jaw: 1, np: .15, blz: .1 }), K(20, { pitch: -.10, py: -.14, pz: .34, flz: .56, frz: .50, np: -.25, jaw: .8, sp: -.1, blz: -.1 }, 1), K(28, { pitch: -.08, py: -.12, pz: .30, flz: .52, frz: .46, np: -.2, jaw: .3 }), K(44, null)],
  launch: [K(0, null), K(8, { py: -.24, pz: -.12, np: -.75, hp: -.3, pitch: -.08, flz: .1 }), K(12, { pitch: .62, pz: .34, py: .03, np: .55, hp: .6, jaw: .6, fa: .8, fly: .1, flz: .25, fry: .1, blz: -.12 }, 1), K(20, { pitch: .5, pz: .25, np: .4, hp: .4, fa: .8, fly: .1, flz: .15 }), K(38, null)],
  sweep: [K(0, null), K(6, { py: -.26, yaw: -.35, fly: .08, flx: .2, flz: .1, np: -.2 }), K(10, { py: -.28, yaw: .45, pz: .16, fly: .05, flx: -.45, flz: .8, np: -.1, hy: -.3, jaw: .5, pw: .3 }, 1), K(15, { py: -.24, yaw: .35, flx: -.5, fly: .03, flz: .5 }), K(28, null)],
  pounce: [K(0, null), K(9, { py: -.28, pz: -.18, np: -.2, jaw: .3, flz: .1, frz: .1 }), K(14, { pitch: .30, pz: .2, fa: 1, fly: .30, fry: .34, flz: .55, frz: .50, ba: 1, blz: -.42, brz: -.36, bly: .12, bry: .16, jaw: 1, np: .05, tp: .5, pw: .5 }, 1), K(26, { pitch: -.10, fa: .6, fly: .05, flz: .5, frz: .45, ba: .8, blz: -.2, brz: -.15, bly: .15, jaw: .7 }), K(34, { py: -.18, flz: .2, frz: .15, np: -.2 }), K(46, null)],
  air: [K(0, null), K(5, { pitch: .35, fa: 1, fly: .4, fry: .42, flz: .2, frz: .2, bly: .2, bry: .16, jaw: .7 }), K(9, { pitch: -.35, fa: 1, fly: -.02, fry: 0, flz: .55, frz: .5, ba: 1, blz: -.25, brz: -.2, jaw: 1, pw: .5 }, 1), K(24, { pitch: -.3, fa: 1, flz: .5, frz: .45, ba: 1, blz: -.25 })],
  grab: [K(0, null), K(6, { pz: .1, pitch: .5, fa: 1, fly: .2, fry: .2, flx: .1, frx: -.1, flz: .3, frz: .3, jaw: .8 }), K(9, { pz: .4, pitch: .45, fa: 1, fly: .15, fry: .15, flx: -.12, frx: .12, flz: .55, frz: .55, jaw: .9 }, 1), K(30, null)],
  toss: [K(0, { pz: .4, pitch: .45, fa: 1, fly: .15, fry: .15, flz: .5, frz: .5, jaw: .9 }), K(12, { pz: .1, pitch: .8, yaw: -.6, sy: -.3, fa: 1, fly: .4, fry: .4, flz: .3, frz: .3, np: .4, jaw: .4 }), K(18, { pz: .35, pitch: .1, yaw: .7, sy: .4, np: -.3, flz: .4, frz: .3, jaw: .6 }, 1), K(40, null)],
  roar: [K(0, null), K(10, { py: -.1, pz: -.12, np: -.3, hp: -.2, jaw: .2 }), K(16, BASE.roar, 1), K(38, BASE.roar), K(52, null)],
  charge: [K(0, null), K(12, { py: -.08, np: -.55, hp: -.35, pz: -.12, fly: .2 }), K(18, { py: -.04, np: -.5, hp: -.1, pz: .12, jaw: .2 }, 1), K(60, { py: -.04, np: -.5, hp: -.1, pz: .1 }), K(66, { np: .5, hp: .5, pitch: .3, pz: .3, fa: .5, fly: .1 }, 1), K(88, null)],
  hurl: [K(0, null), K(14, { pitch: .4, pz: -.1, fa: 1, fly: -.35, fry: -.35, flz: .1, frz: .1, np: -.3 }), K(24, { pitch: 1.05, pz: -.1, fa: 1, fly: .85, fry: .85, flx: -.12, frx: .12, flz: -.05, frz: -.05, np: .2, jaw: .8 }), K(30, { pitch: .25, pz: .25, fa: 1, fly: .1, fry: .1, flz: .55, frz: .55, np: -.1, jaw: 1 }, 1), K(52, null)],
  shake: [K(0, null), ...Array.from({ length: 9 }, (_, i) => K(8 + i * 5, { roll: (i % 2 ? .24 : -.24), hr: (i % 2 ? -.5 : .5), py: -.05, ty: i % 2 ? .6 : -.6 })), K(62, null)],
  hop: [K(0, null), K(6, { py: -.18, jaw: .3 }), K(14, { py: .30, pitch: .15, fly: .45, fry: .4, bly: .32, bry: .32, jaw: .5, tp: .6 }), K(24, { py: -.12, flz: .1, jaw: .4 }), K(34, null)],
  nuzzle: [K(0, null), K(14, { np: .15, hp: .25, hr: .4, ny: .2, tp: .5, ty: .5 }), K(30, { np: .1, hp: .2, hr: -.35, ny: -.15, tp: .5, ty: -.5 }), K(46, { np: .15, hp: .25, hr: .3, tp: .5, ty: .5 }), K(66, null)]
};
const REAR = { pitch: .95, pz: -.05, fa: 1, np: .1, hp: .1, jaw: 1, fly: .2, fry: .2, flz: .2, frz: .2, blz: .1 };
CLIP.l2 = mirrorClip(CLIP.l1);
CLIP.drum = [K(0, { ...REAR, flx: -.30, fly: .28, flz: .02 }), K(5, { ...REAR, frx: .30, fry: .28, frz: .02, flz: .25 }), K(10, { ...REAR, flx: -.30, fly: .28, flz: .02 })];
