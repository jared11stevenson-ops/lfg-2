// Creature definitions: joints, clay volumes and materials for gorillas, people and leopards.
import * as THREE from 'three';
import { V, G, patch } from './core.js';
import { sculpt, toGeometry } from './sculpt.js';
import { Rig } from './rig.js';

const FUR = [.034, .031, .032], FACE = [.052, .045, .046], SKIN = [.06, .052, .054], BROWN = [.06, .042, .032];
export const GORILLA = {
  jawRest: -.2,
  joints: {
    pelvis: [null, 0, .72, -.42], spine: ['pelvis', 0, .86, -.15], chest: ['spine', 0, 1.02, .14], neck: ['chest', 0, 1.22, .36], head: ['neck', 0, 1.34, .5], jaw: ['head', 0, 1.3, .6],
    armL: ['chest', .33, 1.06, .27], elbL: ['armL', .43, .63, .22], handL: ['elbL', .39, .17, .34], armR: ['chest', -.33, 1.06, .27], elbR: ['armR', -.43, .63, .22], handR: ['elbR', -.39, .17, .34],
    legL: ['pelvis', .17, .66, -.42], kneL: ['legL', .28, .42, -.19], footL: ['kneL', .24, .1, -.42], legR: ['pelvis', -.17, .66, -.42], kneR: ['legR', -.28, .42, -.19], footR: ['kneR', -.24, .1, -.42],
  },
  body: () => {
    const p = [
      { bone: 'spine', a: [0, .8, -.14], R: [.29, .27, .36], fur: .8, c: FUR, k: .1 },
      { bone: 'pelvis', a: [0, .7, -.42], R: [.24, .22, .23], fur: .9, c: FUR, k: .14 },
      { bone: 'chest', a: [0, .98, .13], R: [.33, .3, .33], e: [.25, 0, 0], fur: .85, c: FUR, k: .14 },
      { bone: 'spine', a: [0, .93, -.3], b: [0, 1.08, .0], r: .19, r2: .23, fur: .9, c: FUR, k: .12 },
      { bone: 'chest', a: [0, 1.13, .12], b: [0, 1.24, .32], r: .23, r2: .19, fur: 1, c: FUR, k: .12 },
      { bone: 'neck', a: [0, 1.2, .32], b: [0, 1.36, .48], r: .19, r2: .15, fur: 1, c: FUR, k: .1 },
      { bone: 'chest', a: [.145, .9, .35], R: [.17, .15, .12], e: [.35, .3, 0], fur: .22, c: SKIN, k: .06, m: 1 },
      { bone: 'armL', a: [.35, 1.06, .26], R: [.155, .175, .165], fur: 1, c: FUR, k: .1, m: 1 },
      { bone: 'armL', a: [.36, 1.02, .26], b: [.43, .65, .22], r: .125, r2: .095, fur: 1.05, c: FUR, k: .07, m: 1 },
      { bone: 'armL', a: [.42, .87, .17], R: [.085, .16, .09], fur: 1, c: FUR, k: .06, m: 1 },
      { bone: 'elbL', a: [.435, .62, .23], b: [.392, .2, .335], r: .108, r2: .062, fur: 1.3, c: FUR, k: .05, m: 1 },
      { bone: 'elbL', a: [.45, .5, .26], R: [.09, .15, .1], fur: 1.35, c: FUR, k: .06, m: 1 },
      { bone: 'handL', a: [.39, .115, .355], R: [.066, .075, .058], fur: .25, c: SKIN, k: .05, m: 1 },
      { bone: 'handL', a: [.335, .1, .36], b: [.31, .045, .39], r: .021, r2: .017, c: SKIN, k: .02, m: 1 },
      { bone: 'legL', a: [.15, .67, -.41], b: [.275, .43, -.21], r: .165, r2: .115, fur: 1, c: FUR, k: .1, m: 1 },
      { bone: 'kneL', a: [.28, .41, -.2], b: [.245, .13, -.41], r: .1, r2: .06, fur: 1.05, c: FUR, k: .06, m: 1 },
      { bone: 'footL', a: [.24, .055, -.46], b: [.275, .045, -.27], r: .052, r2: .044, fur: .08, c: SKIN, k: .05, m: 1 },
      { bone: 'footL', a: [.23, .035, -.33], b: [.19, .025, -.24], r: .025, r2: .022, c: SKIN, k: .03, m: 1 },
      { bone: 'pelvis', op: 'paint', a: [0, .98, -.34], R: [.36, .3, .32], k: .22, sil: 1 },
    ];
    for (let i = 0; i < 4; i++) {
      const x = .35 + i * .029;
      p.push({ bone: 'handL', a: [x, .085, .395], b: [x, .028, .4], r: .021, r2: .019, c: SKIN, k: .012, m: 1 }, { bone: 'handL', a: [x, .026, .395], b: [x, .04, .335], r: .018, r2: .014, c: SKIN, k: .01, m: 1 });
      p.push({ bone: 'footL', a: [.245 + i * .024, .035, -.26], b: [.25 + i * .026, .022, -.2 - i * .012], r: .018, r2: .014, c: SKIN, k: .014, m: 1 });
    }
    return p;
  },
  head: [
    { bone: 'neck', a: [0, 1.28, .4], b: [0, 1.37, .5], r: .14, r2: .135, fur: 1, c: FUR, k: .05 },
    { bone: 'head', a: [0, 1.405, .555], R: [.124, .13, .15], fur: .55, c: FUR, k: .08 },
    { bone: 'head', a: [0, 1.5, .5], R: [.06, .085, .13], e: [-.35, 0, 0], fur: .8, c: BROWN, k: .08 },
    { bone: 'head', a: [.075, 1.36, .62], R: [.06, .08, .07], fur: .2, c: FACE, k: .05, m: 1 },
    { bone: 'head', a: [-.078, 1.437, .672], b: [.078, 1.437, .672], r: .034, fur: .06, c: FACE, k: .035 },
    { bone: 'head', a: [.05, 1.443, .688], R: [.045, .022, .03], c: FACE, k: .03, m: 1 },
    { bone: 'head', a: [0, 1.4, .69], b: [0, 1.36, .735], r: .024, r2: .036, c: FACE, k: .035 },
    { bone: 'head', a: [0, 1.325, .7], R: [.092, .062, .085], c: FACE, k: .04 },
    { bone: 'head', a: [.033, 1.355, .765], R: [.033, .029, .028], c: FACE, k: .022, m: 1 },
    { bone: 'head', a: [0, 1.302, .762], R: [.07, .024, .032], c: [.075, .06, .06], k: .025 },
    { bone: 'jaw', a: [0, 1.232, .7], R: [.078, .044, .088], c: FACE, fur: .02, k: .02 },
    { bone: 'jaw', a: [0, 1.225, .62], R: [.1, .07, .1], c: FUR, fur: .5, k: .05 },
    { bone: 'jaw', a: [0, 1.247, .762], R: [.06, .02, .03], c: [.08, .062, .062], k: .02 },
    { bone: 'head', a: [.137, 1.41, .545], R: [.02, .037, .028], c: FACE, k: .018, m: 1 },
    { bone: 'head', op: 'sub', a: [.142, 1.41, .558], R: [.012, .02, .013], c: [.02, .015, .015], k: .012, m: 1 },
    { bone: 'head', op: 'sub', a: [0, 1.274, .775], R: [.088, .011, .1], c: [.1, .018, .016], k: .008 },
    { bone: 'head', op: 'sub', a: [.03, 1.35, .797], R: [.013, .011, .02], c: [.012, .01, .01], k: .01, m: 1 },
    { bone: 'head', op: 'sub', a: [.05, 1.398, .72], R: [.028, .021, .03], c: [.03, .024, .024], k: .02, m: 1 },
    { bone: 'head', a: [.049, 1.411, .7], R: [.026, .011, .022], c: FACE, k: .012, m: 1 },
    { bone: 'head', a: [.049, 1.378, .7], R: [.025, .009, .02], c: FACE, k: .012, m: 1 },
  ],
  eyes: { x: .049, y: 1.395, z: .694, r: .0175 }, furLen: .058, cells: [.026, .0115],
  teeth: [['head', .032, 1.283, .765, .0075, -.03], ['jaw', .026, 1.262, .765, .007, .026]],
};

const CLOTH = [.075, .095, .07], LEATH = [.11, .06, .032], DARK = [.035, .033, .032], WRAP = [.26, .2, .13], WOOD = [.3, .17, .075], BONE = [.62, .54, .4];
const humanJoints = {
  pelvis: [null, 0, .97, 0], spine: ['pelvis', 0, 1.12, 0], chest: ['spine', 0, 1.3, -.01], neck: ['chest', 0, 1.5, -.02], head: ['neck', 0, 1.6, 0],
  armL: ['chest', .195, 1.43, -.01], elbL: ['armL', .28, 1.17, -.05], handL: ['elbL', .33, .93, .02], armR: ['chest', -.195, 1.43, -.01], elbR: ['armR', -.28, 1.17, -.05], handR: ['elbR', -.33, .93, .02],
  legL: ['pelvis', .1, .93, 0], kneL: ['legL', .125, .51, .035], footL: ['kneL', .125, .09, -.03], legR: ['pelvis', -.1, .93, 0], kneR: ['legR', -.125, .51, .035], footR: ['kneR', -.125, .09, -.03],
};
const humanBody = (c) => [
  { bone: 'pelvis', a: [0, .97, 0], R: [.16, .12, .12], c: c.pants, k: .06 },
  { bone: 'spine', a: [0, 1.12, 0], R: [.145, .14, .105], c: c.shirt, k: .08 },
  { bone: 'chest', a: [0, 1.32, -.005], R: [.19, .17, .125], c: c.shirt, k: .08 },
  { bone: 'chest', a: [-.13, 1.44, -.01], b: [.13, 1.44, -.01], r: .07, c: c.shirt, k: .07 },
  { bone: 'neck', a: [0, 1.45, -.01], b: [0, 1.58, 0], r: .062, c: c.neck, k: .04 },
  { bone: 'armL', a: [.2, 1.425, -.01], R: [.075, .08, .078], c: c.pad, k: .035, m: 1 },
  { bone: 'armL', a: [.2, 1.42, -.01], b: [.28, 1.17, -.05], r: .062, r2: .048, c: c.shirt, k: .03, m: 1 },
  { bone: 'elbL', a: [.28, 1.17, -.05], b: [.325, .96, .01], r: .047, r2: .036, c: c.sleeve, k: .02, m: 1 },
  { bone: 'elbL', a: [.295, 1.11, -.033], b: [.32, .985, .003], r: .052, r2: .045, c: c.brace, k: .008, m: 1 },
  { bone: 'handL', a: [.333, .91, .025], R: [.026, .05, .038], c: c.hand, k: .015, m: 1 },
  { bone: 'handL', a: [.325, .875, .045], b: [.3, .88, .06], r: .019, r2: .017, c: c.hand, k: .015, m: 1 },
  { bone: 'handL', a: [.325, .92, .055], b: [.3, .9, .072], r: .015, r2: .013, c: c.hand, k: .012, m: 1 },
  { bone: 'legL', a: [.095, .92, 0], b: [.125, .52, .03], r: .096, r2: .062, c: c.pants, k: .04, m: 1 },
  { bone: 'kneL', a: [.125, .51, .032], b: [.125, .14, -.025], r: .062, r2: .046, c: c.pants, k: .03, m: 1 },
  { bone: 'kneL', a: [.125, .53, .07], R: [.05, .065, .03], c: c.pad, k: .01, m: 1 },
  { bone: 'kneL', a: [.125, .37, .012], b: [.125, .1, -.03], r: .066, r2: .054, c: c.boot, k: .008, m: 1 },
  { bone: 'footL', a: [.125, .05, -.035], b: [.13, .038, .13], r: .05, r2: .042, c: c.boot, k: .03, m: 1 },
  { bone: 'pelvis', a: [0, 1.03, 0], R: [.172, .03, .134], c: c.belt, k: .008 },
];
export const RANGER = {
  joints: humanJoints, furLen: 0, cells: [.017, .0095],
  body: () => [...humanBody({ pants: [.07, .06, .048], shirt: CLOTH, neck: WRAP, pad: LEATH, sleeve: WRAP, brace: LEATH, hand: [.09, .055, .035], boot: [.075, .045, .028], belt: LEATH }),
  { bone: 'pelvis', a: [.17, .93, .02], R: [.045, .07, .06], c: LEATH, k: .01 }, { bone: 'pelvis', a: [-.16, .94, -.06], R: [.04, .06, .05], c: WRAP, k: .01 },
  { bone: 'chest', a: [.15, 1.45, .06], b: [-.13, 1.06, .1], r: .022, c: LEATH, k: .006 }, { bone: 'chest', a: [0, 1.475, .0], R: [.13, .055, .115], c: WRAP, k: .02 }],
  head: [
    { bone: 'head', a: [0, 1.655, .01], R: [.085, .11, .1], c: DARK, k: .03 },
    { bone: 'head', a: [0, 1.68, -.02], R: [.125, .142, .135], c: CLOTH, k: .03 }, { bone: 'head', a: [0, 1.8, -.07], R: [.05, .05, .08], c: CLOTH, k: .08 }, { bone: 'neck', a: [0, 1.53, -.03], R: [.125, .07, .115], c: CLOTH, k: .06 },
    { bone: 'head', op: 'sub', a: [0, 1.655, .135], R: [.092, .118, .1], c: DARK, k: .02 },
    // carved gorilla mask
    { bone: 'head', a: [0, 1.655, .085], R: [.074, .105, .045], c: WOOD, k: .008 }, { bone: 'head', a: [-.055, 1.705, .118], b: [.055, 1.705, .118], r: .02, c: WOOD, k: .012 },
    { bone: 'head', a: [0, 1.595, .115], R: [.05, .035, .036], c: BONE, k: .014 }, { bone: 'head', a: [0, 1.7, .12], b: [0, 1.625, .147], r: .011, r2: .017, c: WOOD, k: .012 },
    { bone: 'head', op: 'sub', a: [.031, 1.677, .137], R: [.018, .011, .022], c: [.006, .006, .006], k: .006, m: 1 }, { bone: 'head', op: 'sub', a: [0, 1.587, .152], R: [.032, .005, .014], c: [.02, .01, .01], k: .005 },
    { bone: 'head', op: 'paint', a: [0, 1.745, .125], R: [.012, .05, .05], c: [.65, .12, .05], k: .01 }, { bone: 'head', op: 'paint', a: [.05, 1.63, .11], R: [.008, .03, .05], e: [0, 0, .5], c: [.7, .66, .55], k: .01, m: 1 },
  ],
};
export const POACHER = {
  joints: humanJoints, furLen: 0, cells: [.019, .011],
  body: () => [...humanBody({ pants: [.12, .105, .07], shirt: [.17, .14, .09], neck: [.3, .05, .035], pad: [.05, .05, .045], sleeve: [.17, .14, .09], brace: [.17, .14, .09], hand: [.05, .045, .04], boot: DARK, belt: DARK }),
  { bone: 'chest', a: [0, 1.3, .0], R: [.196, .15, .142], c: [.055, .06, .045], k: .01 }, { bone: 'chest', a: [.08, 1.25, .13], R: [.045, .055, .03], c: [.08, .08, .055], k: .008, m: 1 }, { bone: 'pelvis', a: [-.18, .93, 0], R: [.035, .08, .06], c: DARK, k: .01 }],
  head: [
    { bone: 'head', a: [0, 1.66, .01], R: [.08, .11, .098], c: [.24, .13, .085], k: .03 }, { bone: 'neck', a: [0, 1.56, .02], R: [.085, .06, .09], c: [.3, .05, .035], k: .03 }, { bone: 'head', a: [0, 1.615, .05], R: [.075, .055, .07], c: [.3, .05, .035], k: .015 },
    { bone: 'head', a: [0, 1.755, 0], R: [.1, .06, .115], c: [.1, .1, .07], k: .01 }, { bone: 'head', a: [0, 1.735, .02], R: [.15, .012, .17], c: [.1, .1, .07], k: .02 },
    { bone: 'head', a: [-.045, 1.69, .085], b: [.045, 1.69, .085], r: .028, c: [.03, .03, .035], k: .008 }, { bone: 'head', a: [.036, 1.69, .105], R: [.024, .02, .012], c: [.5, .16, .02], k: .004, m: 1 },
  ],
};

const CAT = [.42, .23, .085], CREAM = [.58, .5, .38];
export const LEOPARD = {
  jawRest: -.12,
  joints: {
    pelvis: [null, 0, .66, -.42], spine: ['pelvis', 0, .69, -.12], chest: ['spine', 0, .67, .2], neck: ['chest', 0, .76, .42], head: ['neck', 0, .84, .58], jaw: ['head', 0, .815, .62],
    armL: ['chest', .1, .64, .3], elbL: ['armL', .125, .38, .2], handL: ['elbL', .115, .07, .29], armR: ['chest', -.1, .64, .3], elbR: ['armR', -.125, .38, .2], handR: ['elbR', -.115, .07, .29],
    legL: ['pelvis', .1, .62, -.42], kneL: ['legL', .125, .4, -.27], footL: ['kneL', .115, .21, -.53], legR: ['pelvis', -.1, .62, -.42], kneR: ['legR', -.125, .4, -.27], footR: ['kneR', -.115, .21, -.53],
    tail1: ['pelvis', 0, .7, -.6], tail2: ['tail1', 0, .6, -.82], tail3: ['tail2', 0, .5, -1.04], tail4: ['tail3', 0, .47, -1.26],
  },
  body: () => [
    { bone: 'spine', a: [0, .64, -.12], R: [.125, .135, .3], c: CAT, fur: .5, k: .06 }, { bone: 'chest', a: [0, .62, .2], R: [.135, .175, .23], c: CAT, fur: .5, k: .08 }, { bone: 'pelvis', a: [0, .64, -.42], R: [.12, .14, .19], c: CAT, fur: .5, k: .08 },
    { bone: 'neck', a: [0, .7, .32], b: [0, .82, .54], r: .115, r2: .085, c: CAT, fur: .6, k: .08 },
    { bone: 'armL', a: [.095, .63, .28], b: [.125, .39, .2], r: .085, r2: .058, c: CAT, fur: .5, k: .05, m: 1 }, { bone: 'elbL', a: [.125, .39, .2], b: [.115, .1, .28], r: .055, r2: .036, c: CAT, fur: .4, k: .03, m: 1 }, { bone: 'handL', a: [.115, .04, .32], R: [.046, .04, .068], c: CAT, fur: .3, k: .03, m: 1 },
    { bone: 'legL', a: [.09, .62, -.42], b: [.125, .41, -.28], r: .115, r2: .065, c: CAT, fur: .5, k: .06, m: 1 }, { bone: 'kneL', a: [.125, .4, -.28], b: [.115, .22, -.52], r: .056, r2: .036, c: CAT, fur: .4, k: .04, m: 1 }, { bone: 'footL', a: [.115, .21, -.53], b: [.115, .06, -.46], r: .036, r2: .032, c: CAT, fur: .3, k: .03, m: 1 }, { bone: 'footL', a: [.115, .035, -.42], R: [.044, .036, .066], c: CAT, fur: .3, k: .03, m: 1 },
    { bone: 'tail1', a: [0, .7, -.58], b: [0, .6, -.82], r: .038, r2: .03, c: CAT, fur: .6, k: .05 }, { bone: 'tail2', a: [0, .6, -.82], b: [0, .5, -1.04], r: .03, c: CAT, fur: .6, k: .03 }, { bone: 'tail3', a: [0, .5, -1.04], b: [0, .47, -1.26], r: .03, c: CAT, fur: .6, k: .03 }, { bone: 'tail4', a: [0, .47, -1.26], b: [0, .52, -1.46], r: .03, r2: .026, c: [.03, .025, .02], fur: .6, k: .03 },
    { bone: 'spine', op: 'paint', a: [0, .44, .0], R: [.12, .1, .55], c: CREAM, k: .12, sil: 0, fur: .5 },
  ],
  head: [
    { bone: 'head', a: [0, .86, .6], R: [.088, .085, .1], c: CAT, fur: .25, k: .04 }, { bone: 'head', a: [0, .835, .69], R: [.052, .042, .065], c: CREAM, fur: .08, k: .04 }, { bone: 'head', a: [0, .88, .67], b: [0, .855, .742], r: .026, r2: .021, c: CAT, k: .03 }, { bone: 'head', a: [0, .85, .754], R: [.018, .012, .012], c: [.12, .04, .04], k: .008 },
    { bone: 'jaw', a: [0, .795, .675], R: [.042, .025, .065], c: CREAM, k: .015 }, { bone: 'head', a: [.06, .94, .56], R: [.028, .036, .016], e: [-.2, .2, -.3], c: CAT, fur: .2, k: .015, m: 1 }, { bone: 'neck', a: [0, .8, .5], b: [0, .83, .56], r: .09, r2: .085, c: CAT, fur: .5, k: .03 },
    { bone: 'head', op: 'sub', a: [0, .815, .73], R: [.05, .007, .07], c: [.14, .02, .02], k: .006 }, { bone: 'head', op: 'sub', a: [.04, .882, .686], R: [.018, .013, .018], c: [.02, .015, .01], k: .01, m: 1 },
  ],
  eyes: { x: .038, y: .88, z: .669, r: .0145 }, furLen: .022, cells: [.02, .0095], teeth: [['head', .022, .815, .735, .006, -.028], ['jaw', .018, .803, .725, .005, .022]],
};

const SPOTS = `
float rosette(vec3 p){ vec3 q=p*vec3(11.,11.,9.); vec3 i=floor(q); float m=9.,id=0.; for(int a=-1;a<2;a++)for(int b=-1;b<2;b++)for(int c=-1;c<2;c++){ vec3 g=i+vec3(a,b,c); vec3 r=fract(sin(vec3(dot(g,vec3(127.1,311.7,74.7)),dot(g,vec3(269.5,183.3,246.1)),dot(g,vec3(113.5,271.9,124.6))))*43758.5453); float d=length(g+.2+.6*r-q); if(d<m){m=d;id=r.x;} }
 float ring=smoothstep(.2,.27,m)*(1.-smoothstep(.36,.46,m)); return max(ring*step(.3,id+.2),(1.-smoothstep(.12,.22,m))*step(id,.35)); }`;

export class Species {
  constructor(def, name) { this.def = def; this.name = name; }
  /** Generator so the loader can keep the page responsive. */
  * build(q = 1) {
    const idx = {}; Object.keys(this.def.joints).forEach((n, i) => idx[n] = i);
    const body = sculpt(this.def.body(), idx, this.def.cells[0] * q); yield;
    const head = sculpt(this.def.head, idx, this.def.cells[1] * q); yield;
    this.geo = toGeometry([body, head]);
    const F = this.geo.attributes.aFur, I = this.geo.index.array, fi = []; for (let i = 0; i < I.length; i += 3) if (F.getX(I[i]) > .06 || F.getX(I[i + 1]) > .06 || F.getX(I[i + 2]) > .06) fi.push(I[i], I[i + 1], I[i + 2]);
    this.furIndex = new THREE.BufferAttribute(new Uint32Array(fi), 1);
  }
  /** opts: {silver, tint, shells, scales, furMul, skinTint} */
  make(opts = {}) {
    const def = this.def, rig = new Rig(def, opts.scales), g = new THREE.Group(), leo = this.name === 'leopard', cloth = !def.furLen;
    const u = { uSil: { value: opts.silver || 0 }, uTint: { value: new THREE.Color(...(opts.tint || [1, 1, 1])) }, uFL: { value: def.furLen * (opts.furMul ?? 1) }, uShells: { value: opts.shells || 0 }, uHit: { value: 0 }, uRage: { value: 0 } };
    const VP = `attribute vec2 aFur; varying vec2 vFur; varying vec3 vRest; varying float vH; uniform float uFL,uShells,uSil;`;
    const FP = `varying vec2 vFur; varying vec3 vRest; varying float vH; uniform float uSil,uHit,uRage,uShells; uniform vec3 uTint; ${leo ? SPOTS : ''}
      float h31(vec3 p){p=fract(p*.1031);p+=dot(p,p.yzx+33.33);return fract((p.x+p.y)*p.z);}`;
    const colr = `
      vec3 rc=diffuseColor.rgb; float fz=smoothstep(.05,.3,vFur.x);
      ${leo ? `rc=mix(rc,vec3(.022,.016,.012),rosette(vRest)*.93);` : cloth ? `vec3 tr=texture2D(uNoise,vRest.xy*2.3).rgb; float wv=.5+.5*sin(vRest.x*900.)*sin(vRest.y*900.); rc*=.72+.45*tr.r+.12*wv; rc=mix(rc,vec3(.09,.06,.035),smoothstep(.5,.0,vRest.y)*.55*tr.g);` :
        `float sl=vFur.y*uSil; vec3 nt=texture2D(uNoise,vRest.zy*1.6).rgb; rc=mix(rc,vec3(.25,.255,.27)*(.75+.4*nt.r),clamp(sl*1.1-.05,0.,1.)*fz); rc=mix(rc,rc*vec3(1.35,1.05,.88),fz*(1.-sl)*smoothstep(.5,.8,nt.r)*.6); rc*=mix(.8+.4*nt.g,1.,fz);`}
      rc*=uTint;`;
    const base = patch(new THREE.MeshStandardMaterial({ vertexColors: true, roughness: cloth ? .85 : .62 }), {
      uniforms: u, vp: VP, fp: FP, vb: `vFur=aFur; vRest=position; vH=0.;`,
      col: colr + (cloth ? '' : `rc*=mix(1.,.5,fz*step(.5,uShells));`) + ` diffuseColor.rgb=rc;`,
      rough: cloth ? '' : `roughnessFactor=mix(.46+.3*texture2D(uNoise,vRest.xy*5.).g,.85,fz);`,
      nor: `float bh=${cloth ? 'texture2D(uNoise,vRest.xy*vec2(5.,2.)).r*.7+texture2D(uNoise,vRest.zy*11.).g*.4' : 'texture2D(uNoise,vRest.xy*vec2(4.,9.)).a*.8+texture2D(uNoise,vRest.zy*13.).b*.6'}; normal=bumpN(normal,-vViewPosition,bh,${cloth ? '.004' : '.003'});`,
      emi: `float rm=pow(1.-saturate(dot(normal,normalize(vViewPosition))),3.); totalEmissiveRadiance+=uRage*rm*vec3(1.1,.09,.03)+rm*uSunCol*.05+diffuseColor.rgb*(uSunCol+.12)*.3+uHit*(rm*vec3(1.6,.8,.35)+diffuseColor.rgb*2.);`,
    });
    const mesh = new THREE.SkinnedMesh(this.geo, base); mesh.castShadow = true; mesh.receiveShadow = true; mesh.boundingSphere = new THREE.Sphere(V(0, .8, 0), 2.4);
    g.add(rig.root); g.add(mesh); g.updateMatrixWorld(true); const sk = new THREE.Skeleton(rig.bones); mesh.bind(sk);
    let fur = null;
    if (def.furLen && opts.shells) {
      const fg = new THREE.InstancedBufferGeometry(); for (const k in this.geo.attributes) fg.setAttribute(k, this.geo.attributes[k]); fg.setIndex(this.furIndex); fg.instanceCount = opts.shells;
      const fm = patch(new THREE.MeshStandardMaterial({ vertexColors: true, roughness: .72 }), {
        uniforms: u, vp: VP,
        vb: `vFur=aFur; vRest=position; vH=(float(gl_InstanceID)+1.)/uShells; vec3 cd=vec3(0.,-1.,-.55); cd-=objectNormal*dot(cd,objectNormal); transformed+=(objectNormal*(vH*.85)+cd*vH*vH*.75+vec3(sin(uTime*1.7+position.y*9.),0.,cos(uTime*1.3+position.x*7.))*vH*vH*.05)*uFL*aFur.x;`,
        fp: FP,
        col: `if(vFur.x<.07) discard; float vd=length(vViewPosition); vec3 fq=vRest*${leo ? '210.' : '118.'}; vec3 fc=floor(fq); float rh=h31(fc); float cl=texture2D(uNoise,vRest.xy*3.1+vRest.zy*2.3).r; float ht=(.45+.55*rh)*(.62+.6*cl); vec3 ff=fract(fq)-.5-.35*(vec3(h31(fc+7.),h31(fc+13.),h31(fc+29.))-.5); if(vH>ht||length(ff)>mix(.62,.2,vH/ht)+vd*.012) discard;
          ${colr} diffuseColor.rgb=rc*(.42+1.25*vH*(.6+.7*rh));`,
        nor: `normal=normalize(normal+.38*(vec3(h31(fc+3.),h31(fc+5.),h31(fc+11.))-.5));`,
        emi: `float rm=pow(1.-saturate(dot(normal,normalize(vViewPosition))),2.5); vec3 sv=normalize((viewMatrix*vec4(uSunDir,0.)).xyz); float bk=pow(saturate(dot(-normalize(vViewPosition),-sv)*-.5+.5),3.); totalEmissiveRadiance+=rm*vH*(uSunCol*(.05+.22*bk)*(.5+diffuseColor.rgb*3.)+uRage*vec3(1.2,.12,.03)+uHit*vec3(1.5,.75,.3))+diffuseColor.rgb*((uSunCol+.12)*.42+uHit*2.5);`,
      });
      fur = new THREE.SkinnedMesh(fg, fm); fur.receiveShadow = true; fur.boundingSphere = mesh.boundingSphere; g.add(fur); fur.updateMatrixWorld(true); fur.bind(sk);
    }
    if (def.eyes) {
      const e = def.eyes, em = patch(new THREE.MeshStandardMaterial({ color: 0xffffff, roughness: .08, emissive: 0x000000 }), {
        uniforms: u, vp: 'varying vec3 vE;', vb: 'vE=normalize(position);', fp: `varying vec3 vE; uniform float uRage;`,
        col: `float ez=vE.z; vec3 ir=${leo ? 'vec3(.55,.6,.12)' : 'vec3(.12,.045,.014)'}; float ra=length(vE.xy); diffuseColor.rgb=mix(vec3(.13,.085,.06),ir*(.6+.8*smoothstep(.2,.6,ra)),smoothstep(.72,.66,ra)*step(0.,ez)); diffuseColor.rgb*=smoothstep(.2,.29,ra)*.98+.02;`,
        emi: `totalEmissiveRadiance+=(smoothstep(.7,.5,ra)*step(0.,ez)*smoothstep(.2,.3,ra))*(uRage*vec3(3.,.35,.05)+${leo ? 'uNight*vec3(.9,1.,.25)' : 'vec3(.004,.002,.0)'});`,
      });
      const eg = new THREE.SphereGeometry(e.r, 16, 12); for (const s of [1, -1]) { const m = new THREE.Mesh(eg, em); m.position.set(e.x * s, e.y, e.z).sub(rig.J.head); rig.B.head.add(m); }
      const tm = patch(new THREE.MeshStandardMaterial({ color: 0xcdbb94, roughness: .35 }));
      for (const [b, x, y, z, r, l] of def.teeth) for (const s of [1, -1]) { const c = new THREE.Mesh(new THREE.ConeGeometry(r, Math.abs(l), 7), tm); c.position.set(x * s, y + l / 2, z).sub(rig.J[b]); if (l < 0) c.rotation.x = Math.PI; rig.B[b].add(c); }
    }
    return { group: g, rig, mesh, fur, u, setShells: n => { if (fur) { fur.visible = n > 0; fur.geometry.instanceCount = n; u.uShells.value = n; } } };
  }
}
export function makeStaff() {
  const g = new THREE.Group(), pts = [], r = [];
  for (let i = 0; i <= 14; i++) { const t = i / 14; pts.push(V(Math.sin(t * 7) * .008, -.85 + t * 1.8, Math.cos(t * 5) * .008)); r.push(.017 + .004 * Math.sin(t * 23) + (t > .86 ? .012 : 0)); }
  return { g, pts, r };
}
