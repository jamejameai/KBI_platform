/* The home hero's Cambodian shophouse (ផ្ទះល្វែង), cut open like an architect's model. Built in metres, scaled x10. Street on the left (-x), open side to the viewer (+z). */
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';
import { RoundedBoxGeometry } from 'three/addons/geometries/RoundedBoxGeometry.js';
export const S = 10, OFFSET = [-35, 0, -22];
/** Model metres -> scene units. */
export const at = ([x, y, z]) => [x * S + OFFSET[0], y * S + OFFSET[1], z * S + OFFSET[2]];
/** Drawing order, back to front: each floor sits over the one below. */
export const LAYERS = ['base', 'ground', 'street', 'first', 'second', 'roof', 'ai', 'line'];
const C = { plaster: '#efebe3', wall: '#e9e4da', slab: '#f3f0ea', pave: '#e6e2d9', wood: '#cfb08a', oak: '#dcc4a2', ink: '#2a2e2b', steel: '#c9cdca', white: '#f8f7f3', box: '#d9bd95', box2: '#e6d3b3', sack: '#eee6d6', green: '#2f8a55', leaf: '#8fb79b', plant: '#6f9a78', pot: '#d8cfc0', clay: '#c98f6d' };
export function buildModel() {
  const parts = {}; let G; const part = (n) => { G = parts[n] ??= []; };
  const put = (g, hex) => { if (g.index) g = g.toNonIndexed(); for (const k of Object.keys(g.attributes)) if (!['position', 'normal'].includes(k)) g.deleteAttribute(k); g.clearGroups(); const c = new THREE.Color(hex), n = g.attributes.position.count, a = new Float32Array(n * 3); for (let i = 0; i < n; i++) a.set([c.r, c.g, c.b], i * 3); g.setAttribute('color', new THREE.BufferAttribute(a, 3)); G.push(g); return g; };
  // box by its low corner; r = rounded edge
  const b = (x, y, z, w, h, d, hex = C.plaster, r = .02) => { r = Math.min(r, w / 2.2, h / 2.2, d / 2.2); const g = r > .004 ? new RoundedBoxGeometry(w, h, d, 2, r) : new THREE.BoxGeometry(w, h, d); g.translate(x + w / 2, y + h / 2, z + d / 2); return put(g, hex); };
  const cyl = (x, y, z, r0, r1, h, hex, n = 28) => { const g = new THREE.CylinderGeometry(r1, r0, h, n); g.translate(x, y + h / 2, z); return put(g, hex); };
  const ball = (x, y, z, r, hex, sy = 1) => { const g = new THREE.SphereGeometry(r, 28, 18); g.scale(1, sy, 1); g.translate(x, y, z); return put(g, hex); };
  let seed = 7; const R = () => { seed = (seed * 16807) % 2147483647; return seed / 2147483647; };
  const plant = (x, y, z, s = 1) => { cyl(x, y, z, .15 * s, .2 * s, .34 * s, C.pot); for (let i = 0; i < 13; i++) { const g = new THREE.SphereGeometry(.5, 10, 8); g.scale(.07 * s, .62 * s, .2 * s); g.translate(0, .30 * s, 0); g.rotateZ(.25 + (i % 3) * .28); g.rotateY(i * 2.4); g.translate(x, y + .32 * s, z); put(g, i % 2 ? C.plant : C.leaf); } };
  const D = 4.4, LEN = 11, F = [.2, 3.55, 6.85, 10.15];       // depth, length, floor levels
  // ---------- ground and structure ----------
  part('base');
  b(-4.6, -.12, -.5, 16.4, .2, 5.5, C.pave, .05); b(-.1, .02, -.1, LEN + .2, .18, D + .1, C.slab, .02);
  for (let i = 0; i < 5; i++) b(-4.5 + i * .88, .075, -.4, .84, .02, 5.3, C.white, 0);
  for (const y of F.slice(1, 3)) { part(y === F[1] ? 'first' : 'second'); b(0, y - .24, 1.25, LEN, .24, D - 1.25, C.slab); b(0, y - .24, 0, 7.1, .24, 1.3, C.slab); b(10.5, y - .24, 0, .5, .24, 1.3, C.slab); }
  part('roof'); b(-.15, F[3] - .26, -.1, LEN + .3, .26, D + .15, C.slab);
  part('roof'); b(0, F[3], -.1, LEN, .75, .12, C.plaster); b(LEN - .1, F[3], -.1, .12, .75, D + .1, C.plaster); b(-.1, F[3], -.1, .12, .75, D + .1, C.plaster);
  for (const y of [0, 1, 2]) { part(['ground', 'first', 'second'][y]); const h = F[y + 1] - F[y] - .24, y0 = F[y] - (y ? .24 : 0), hh = F[y + 1] - .24 - y0; b(0, y0, -.12, LEN, hh, .14, C.plaster, 0); b(LEN - .14, y0, 0, .14, hh, D, C.wall, 0); b(0, F[y], 0, .22, h, .24, C.plaster); b(0, F[y], D - .24, .22, h, .24, C.plaster); }
  // ---------- front: shutter box, awning, balconies with breeze-block screens (New Khmer style) ----------
  part('ground'); b(-.16, 2.88, 0, .34, .42, D, C.white, .05); for (let i = 0; i < 5; i++) b(-.19, 2.93 + i * .075, .1, .03, .05, D - .2, C.steel, 0);
  for (let i = 0; i < 11; i++) { const w = D / 11, g = new THREE.BoxGeometry(1.95, .05, w); g.rotateZ(.30); g.translate(-1.06, 2.62, w * (i + .5)); put(g, i % 2 ? C.white : C.leaf); const v = new THREE.BoxGeometry(.04, .22, w * .98); v.translate(-1.98, 2.24, w * (i + .5)); put(v, i % 2 ? C.white : C.leaf); }
  for (const z of [.06, D - .06]) { const g = new THREE.CylinderGeometry(.022, .022, 1.9, 8); g.rotateZ(Math.PI / 2 + .02); g.translate(-.98, 2.3, z); put(g, C.ink); }
  for (const y of F.slice(1, 3)) { part(y === F[1] ? 'first' : 'second');
    b(-1.15, y - .2, -.05, 1.2, .2, D + .1, C.slab); b(-1.15, y + .92, 0, .07, .06, D, C.ink, .02); b(-1.13, y + .08, 0, .03, .03, D, C.ink, 0); for (let i = 0; i <= 30; i++) b(-1.125, y, .02 + i * (D - .06) / 30, .02, .94, .02, C.ink, 0);
    for (const z of [.0, D - .04]) { b(-1.13, y + .92, z, 1.1, .06, .05, C.ink, .01); for (let i = 0; i < 8; i++) b(-1.05 + i * .13, y, z + .01, .02, .94, .02, C.ink, 0); }
    const top = y + 2.95, n = 6, m = 9, z0 = .24, zw = 2.05, cw = zw / n, ch = (top - y) / m;       // claustra
    for (let i = 0; i <= n; i++) b(.02, y, z0 + i * cw - .025, .17, top - y, .05, C.white, 0); for (let j = 0; j <= m; j++) b(.02, y + j * ch - .025, z0, .17, .05, zw, C.white, 0);
    for (let i = 0; i < n; i++) for (let j = 0; j < m; j++) { const g = new THREE.BoxGeometry(.12, Math.hypot(cw, ch) * .92, .045); g.rotateX(((i + j) % 2 ? 1 : -1) * Math.atan2(cw, ch)); g.translate(.105, y + (j + .5) * ch, z0 + (i + .5) * cw); put(g, C.white); }
    b(.03, y + 2.4, 2.32, .14, .58, D - 2.5, C.plaster, 0); for (const z of [2.36, 3.28]) { b(.06, y, z, .08, 2.38, .06, C.wood, 0); b(.06, y, z + .8, .08, 2.38, .06, C.wood, 0); for (let i = 0; i < 18; i++) { const g = new THREE.BoxGeometry(.09, .02, .74); g.rotateZ(.5); g.translate(.1, y + .12 + i * .128, z + .43); put(g, C.oak); } }
    plant(-.75, y, .5, .8);
  }
  // ---------- stairs along the back wall ----------
  for (const k of [0, 1]) { part(k ? 'first' : 'ground'); const N = 17, h = (F[k + 1] - F[k]) / N; for (let i = 0; i < N; i++) { b(7.25 + i * .19, F[k] + i * h + h * .55, .12, .22, h * .45, 1.0, C.oak, .008); } const L = Math.hypot(3.2, F[1] - F[0]), g = new THREE.BoxGeometry(L, .16, .05); g.rotateZ(Math.atan2(F[1] - F[0], 3.23)); g.translate(8.87, (F[k] + F[k + 1]) / 2 - .02, 1.14); put(g, C.white); const r = new THREE.CylinderGeometry(.022, .022, L * .62, 8); r.translate(0, -L * .19, 0); r.rotateZ(Math.atan2(F[1] - F[0], 3.23) - Math.PI / 2); r.translate(8.87, (F[k] + F[k + 1]) / 2 + .95, 1.14); put(r, C.ink); for (let i = 0; i < 4; i++) b(7.5 + i * .55, F[k] + (i * .55 + .25) * 1.037, 1.13, .02, .98, .02, C.ink, 0); }
  // ---------- street: tables with QR stands, plastic-style stools, plants ----------
  part('street');
  const stool = (x, z, c = C.white) => { cyl(x, .5, z, .17, .155, .05, c); for (let i = 0; i < 4; i++) { const a = i * 1.571 + .78, g = new THREE.CylinderGeometry(.022, .028, .43, 8); g.translate(x + Math.cos(a) * .135, .30, z + Math.sin(a) * .135); put(g, c); } };
  for (const [x, z] of [[-2.75, 3.1], [-3.2, 1.05]]) { cyl(x, .09, z, .26, .24, .04, C.ink); cyl(x, .1, z, .032, .032, .72, C.ink, 14); cyl(x, .82, z, .46, .46, .045, C.oak, 48); for (const a of [.5, 2.5, 4.4]) stool(x + Math.cos(a) * .74, z + Math.sin(a) * .74, a > 4 ? C.leaf : C.white);
    b(x - .13, .865, z - .03, .26, .03, .1, C.wood, .008); b(x - .12, .88, z + .005, .24, .31, .025, C.white, .01); const N = 11, q = .0172; for (let i = 0; i < N; i++) for (let j = 0; j < N; j++) { const a = Math.min(i, N - 1 - i), c = Math.min(j, N - 1 - j), corner = a < 4 && c < 4 && !(i > 6 && j > 6); if (corner ? a < 3 && c < 3 : R() > .52) b(x - N * q / 2 + i * q, .945 + (N - 1 - j) * q, z + .028, q, q, .005, C.ink, 0); }
    cyl(x + .25, .865, z + .12, .045, .058, .13, C.white); cyl(x - .24, .865, z - .16, .045, .058, .13, C.clay); }
  plant(-4.1, .1, 4.3, 1.25); part('ground'); plant(-.5, .1, .28, 1.5);
  // ---------- ground floor: the counter ----------
  b(3.1, .2, 2.65, 2.7, .98, .68, C.oak, .03); b(3.0, 1.18, 2.58, 2.9, .06, .82, C.white, .02); for (let i = 0; i < 22; i++) b(3.17 + i * .118, .3, 3.325, .06, .82, .025, C.wood, .008);
  { const g = new RoundedBoxGeometry(.5, .36, .03, 2, .014); g.rotateX(-.32); g.translate(4.35, 1.5, 3.0); put(g, C.ink); const s = new THREE.BoxGeometry(.45, .31, .006); s.rotateX(-.32); s.translate(4.35, 1.505, 3.018); put(s, C.white); for (let i = 0; i < 4; i++) { const t = new THREE.BoxGeometry(.08, .045 + i * .035, .004); t.translate(-.15 + i * .1, -.11 + (.045 + i * .035) / 2, 0); t.rotateX(-.32); t.translate(4.35, 1.505, 3.024); put(t, C.green); } } b(4.2, 1.24, 2.86, .3, .05, .22, C.steel, .015); cyl(4.35, 1.26, 2.92, .03, .03, .16, C.steel);
  for (const x of [3.35, 3.58]) cyl(x, 1.24, 2.95, .075, .095, .2, C.white); b(5.1, 1.24, 2.75, .5, .34, .42, C.white, .03); for (let i = 0; i < 3; i++) ball(5.22 + i * .13, 1.63, 2.95, .07, C.box, .7);
  b(2.2, .2, .04, 4, .9, .6, C.oak, .02); b(2.15, 1.1, .03, 4.1, .05, .66, C.white, .015); b(2.5, 1.15, .12, .95, .52, .46, C.steel, .05); b(2.6, 1.28, .57, .75, .2, .04, C.ink, .015); for (let i = 0; i < 4; i++) cyl(2.62 + i * .22, 1.67, .35, .04, .05, .09, C.white); b(3.7, 1.15, .18, .24, .4, .3, C.ink, .03); cyl(3.82, 1.55, .33, .07, .12, .2, C.steel);
  for (const y of [1.95, 2.45]) { b(2.3, y, .03, 3.6, .05, .32, C.wood, .01); for (let i = 0; i < 17; i++) { const h = .16 + R() * .16; cyl(2.45 + i * .205, y + .05, .18, .05, .05, h, [C.white, C.box2, C.leaf, C.clay, C.steel][Math.floor(R() * 5)], 16); } }
  b(6.45, .2, .06, .02, .02, .02, C.white, 0); b(.5, .2, .06, .95, 2.05, .7, C.white, .05); b(.6, .42, .75, .75, 1.65, .03, C.ink, .02); for (let j = 0; j < 4; j++) for (let i = 0; i < 6; i++) cyl(.69 + i * .115, .5 + j * .4, .80, .036, .036, .24, [C.leaf, C.white, C.clay, C.box2][(i + j) % 4], 12);
  for (const x of [2.6, 4.4, 6.2]) { cyl(x, 2.75, 2.9, .008, .008, .56, C.ink, 6); cyl(x, 2.55, 2.9, .2, .05, .2, C.ink); }
  // ---------- first floor: stock ----------
  part('first'); const y1 = F[1]; const rack = (x, z, w, d = .62) => { for (const a of [0, w - .05]) for (const c of [0, d - .05]) b(x + a, y1, z + c, .05, 2.45, .05, C.ink, 0); for (let k = 0; k < 4; k++) { const yy = y1 + .18 + k * .64; b(x, yy, z, w, .04, d, C.steel, 0); let p = x + .07; while (p < x + w - .32) { const bw = Math.min(.26 + R() * .28, x + w - .07 - p), bh = .22 + R() * .28, bd = d * .82; if (R() > .1) { b(p, yy + .04, z + .05, bw - .03, bh, bd, R() > .5 ? C.box : C.box2, .012); b(p + bw / 2 - .05, yy + .041, z + .05 - .003, .06, bh + .002, bd + .006, C.white, 0); } p += bw; } } };
  rack(1.1, .12, 2.3); rack(3.6, .12, 2.6); rack(4.4, 1.9, 2.0);
  b(1.2, y1, 2.35, 1.5, .12, 1.2, C.wood, .01); for (let k = 0; k < 4; k++) for (let i = 0; i < 2; i++) b(1.24 + i * .72 + (k % 2) * .03, y1 + .12 + k * .21, 2.4, .69, .22, 1.08, C.sack, .1);
  for (const [x, z, h] of [[8.0, 2.6, .5], [8.0, 2.6, 1.0], [8.75, 2.5, .5], [9.6, 3.1, .55]]) b(x, y1 + h - .5, z, .68, .49, .62, h > .9 ? C.box2 : C.box, .015);
  // ---------- second floor: finance ----------
  part('second'); const y2 = F[2]; b(2.4, y2, 1.4, 3.9, .02, 2.5, '#dfe6df', .01); b(3.2, y2 + .74, 2.1, 2.1, .05, .95, C.oak, .015); for (const x of [3.28, 5.16]) for (const z of [2.18, 2.94]) b(x, y2, z, .05, .75, .05, C.ink, 0); b(4.62, y2 + .22, 2.2, .52, .52, .75, C.white, .02);
  b(3.72, y2 + .98, 2.36, .98, .6, .04, C.ink, .015); b(3.75, y2 + 1.01, 2.4, .92, .54, .008, C.white, 0); [.12, .2, .16, .28, .24, .36, .42].forEach((h, i) => b(3.83 + i * .115, y2 + 1.06, 2.408, .07, h, .006, i === 6 ? C.green : C.leaf, 0)); cyl(4.2, y2 + .79, 2.38, .12, .12, .02, C.ink); b(4.18, y2 + .8, 2.35, .04, .2, .03, C.ink, 0); b(3.95, y2 + .79, 2.68, .5, .02, .17, C.white, .008); b(4.7, y2 + .79, 2.6, .28, .04, .36, C.leaf, .01);
  cyl(4.2, y2 + .42, 3.55, .24, .25, .07, C.ink); cyl(4.2, y2 + .05, 3.55, .03, .03, .38, C.steel, 12); for (let i = 0; i < 5; i++) { const g = new RoundedBoxGeometry(.28, .035, .045, 1, .01); g.translate(.14, 0, 0); g.rotateY(i * 1.257); g.translate(4.2, y2 + .05, 3.55); put(g, C.steel); }
  b(.9, y2, .1, 1.1, 1.2, .5, C.white, .02); for (let i = 0; i < 3; i++) { b(.93, y2 + .05 + i * .385, .6, 1.04, .36, .02, C.slab, .01); b(1.36, y2 + .25 + i * .385, .62, .2, .025, .03, C.ink, 0); } plant(1.2, y2 + 1.2, .35, .7); for (let i = 0; i < 6; i++) b(1.5 + i * .07, y2 + 1.2, .2, .055, .3, .24, i % 3 ? C.white : C.leaf, .006);
  b(2.9, y2 + 1.35, .03, 1.7, 1.0, .04, C.wood, .01); b(2.95, y2 + 1.4, .065, 1.6, .9, .01, C.white, 0); for (let i = 0; i < 9; i++) b(3.05 + i * .16, y2 + 1.48, .075, .09, .14 + i * .055 + (i % 2) * .07, .008, i > 6 ? C.green : C.leaf, 0);
  b(5.15, y2, .1, .85, .9, .6, C.ink, .04); cyl(5.57, y2 + .45, .72, .13, .13, .02, C.steel); plant(6.35, y2, .5, 1.5); b(8.2, y2, 2.6, 1.9, .4, .85, C.leaf, .1); b(8.2, y2 + .3, 2.5, 1.9, .5, .25, C.leaf, .1); for (const x of [8.1, 9.95]) b(x, y2 + .1, 2.6, .25, .52, .85, C.leaf, .09);
  // ---------- roof: water tank, plants, and the assistant ----------
  part('roof'); const y3 = F[3]; { const g = new THREE.CylinderGeometry(.56, .56, 1.7, 40); g.rotateZ(Math.PI / 2); g.translate(4.4, y3 + 1.15, 1.2); put(g, C.steel); for (const x of [3.6, 4.1, 4.7, 5.2]) { const t = new THREE.TorusGeometry(.565, .016, 8, 40); t.rotateY(Math.PI / 2); t.translate(x, y3 + 1.15, 1.2); put(t, C.white); } for (const x of [3.8, 5]) for (const z of [.8, 1.6]) b(x - .03, y3, z - .03, .06, .75, .06, C.ink, 0); for (const z of [.77, 1.57]) b(3.6, y3 + .68, z, 1.6, .06, .06, C.ink, 0); }
  plant(.6, y3, .6, 1.5); plant(1.5, y3, .5, 1.15); plant(2.2, y3, .65, 1.35); b(6.3, y3, .25, 1.5, .4, .6, C.wood, .02); for (let i = 0; i < 4; i++) plant(6.5 + i * .36, y3 + .1, .55, .85);
  part('ai'); cyl(8.9, y3, 2.2, .40, .38, .09, C.oak, 48); cyl(8.9, y3 + .08, 2.2, .04, .04, 1.1, C.white, 20);
  { const f = (g) => { g.rotateY(-.42); g.translate(8.9, y3 + 1.78, 2.2); return g; };      // speech bubble, turned to face the visitor
    put(f(new RoundedBoxGeometry(1.75, 1.08, .42, 6, .2)), C.green); const t = new THREE.ConeGeometry(.2, .42, 4); t.rotateX(Math.PI); t.translate(-.42, -.64, 0); put(f(t), C.green);
    for (const x of [-.42, 0, .42]) { const d = new THREE.SphereGeometry(.115, 24, 16); d.scale(1, 1, .5); d.translate(x, .02, .215); put(f(d), C.white); } }
  // ---------- one thread joins everything ----------
  const thread = (pts) => { for (let i = 0; i < pts.length - 1; i++) { const a = new THREE.Vector3(...pts[i]), c = new THREE.Vector3(...pts[i + 1]), d = c.clone().sub(a), g = new THREE.CylinderGeometry(.034, .034, d.length(), 12); g.applyQuaternion(new THREE.Quaternion().setFromUnitVectors(new THREE.Vector3(0, 1, 0), d.normalize())); g.translate(...a.add(c).multiplyScalar(.5).toArray()); put(g, C.green); ball(...pts[i], .034, C.green); } ball(...pts.at(-1), .085, C.green); };
  part('line');
  // main run: street table -> shop -> up through every floor -> assistant (exported so the page can draw it in)
  const run = [[-2.75, .13, 3.42], [-2.75, .13, 3.95], [-.3, .13, 3.95], [-.3, .25, 3.95], [6.6, .25, 3.95], [6.6, .25, 2.2], [6.6, y3 + .035, 2.2], [8.9, y3 + .035, 2.2], [8.9, y3 + .1, 2.2]];
  const twigs = [[[6.6, .25, 2.95], [5.95, .25, 2.95], [5.95, 1.3, 2.95]], [[6.6, y1 + 1.47, 2.2], [6.43, y1 + 1.47, 2.2]], [[6.6, y2 + .04, 2.2], [5.22, y2 + .04, 2.2], [5.22, y2 + .84, 2.2]]];
  [run, ...twigs].forEach(thread); ball(...run[0], .085, C.green);
  // ---------- rear rooms ----------
  for (const y of [y1, y2]) { part(y === y1 ? 'first' : 'second'); b(7.1, y + .92, 1.2, 3.4, .05, .05, C.ink, .01); for (let i = 0; i <= 17; i++) b(7.1 + i * .197, y, 1.215, .02, .94, .02, C.ink, 0); }
  part('ground'); b(8.5, .92, 2.35, 1.7, .05, .85, C.oak, .015); for (const x of [8.56, 10.08]) for (const z of [2.42, 3.08]) b(x, .2, z, .05, .73, .05, C.ink, 0); for (const [x, z] of [[8.85, 3.5], [9.75, 3.5]]) { cyl(x, .62, z, .17, .155, .05, C.white); for (let i = 0; i < 4; i++) { const a = i * 1.571 + .78; cyl(x + Math.cos(a) * .13, .2, z + Math.sin(a) * .13, .022, .026, .43, C.white, 8); } }
  cyl(9.05, .97, 2.75, .15, .1, .1, C.white); for (let i = 0; i < 3; i++) ball(9.0 + i * .06, 1.08, 2.72 + (i % 2) * .07, .055, C.clay); cyl(9.7, .97, 2.65, .07, .06, .2, C.leaf); b(10.25, .2, 1.35, .6, 1.75, .75, C.white, .05); b(10.235, 1.25, 1.42, .02, .4, .03, C.ink, 0); plant(10.5, .2, 3.95, 1.05);
  const out = {}; for (const [n, list] of Object.entries(parts)) { const g = mergeGeometries(list, false); g.scale(S, S, S); g.translate(...OFFSET); out[n] = g; }
  return { parts: out, run, twigs };
}
