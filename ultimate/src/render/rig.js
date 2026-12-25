// Shared skeleton definition: used by the offline baker and by the runtime animator.
// Metres, y up, facing +z, player's left is +x. Every rest bone has identity rotation.
export const ARM_DIR = [0.6428, -0.7660, 0];
const L = { clav: [.03, 1.43, 0], uarm: [.172, 1.412, -.012], thigh: [.093, .93, 0], shin: [.1, .505, .004], foot: [.1, .085, -.02], toe: [.1, .028, .105] };
const along = (p, d) => [p[0] + ARM_DIR[0] * d, p[1] + ARM_DIR[1] * d, p[2] + ARM_DIR[2] * d];
export const UPPER = .283, FORE = .258, THIGH = .4252, SHIN = .4207;
L.farm = along(L.uarm, UPPER); L.hand = along(L.farm, FORE);
export const BONES = [
  ['hips', -1, [0, .97, 0]], ['spine', 0, [0, 1.09, 0]], ['chest', 1, [0, 1.25, -.005]], ['neck', 2, [0, 1.455, -.018]], ['head', 3, [0, 1.535, -.004]],
  ['clavL', 2, L.clav], ['uarmL', 5, L.uarm], ['farmL', 6, L.farm], ['handL', 7, L.hand],
  ['clavR', 2, mir(L.clav)], ['uarmR', 9, mir(L.uarm)], ['farmR', 10, mir(L.farm)], ['handR', 11, mir(L.hand)],
  ['thighL', 0, L.thigh], ['shinL', 13, L.shin], ['footL', 14, L.foot], ['toeL', 15, L.toe],
  ['thighR', 0, mir(L.thigh)], ['shinR', 17, mir(L.shin)], ['footR', 18, mir(L.foot)], ['toeR', 19, mir(L.toe)],
];
function mir(p) { return [-p[0], p[1], p[2]]; }
/** Sculpt space -> body space for everything on the head. */
export const HEAD = { s: 1.13, c: 1.60, dy: -.042, dz: .004 };
export const B = Object.fromEntries(BONES.map((b, i) => [b[0], i]));
export const NB = BONES.length;
export const REGION = { skin: 0, jersey: 1, shorts: 2, sock: 3, shoe: 4, eye: 5, brow: 6, hair: 7, trim: 8 };
