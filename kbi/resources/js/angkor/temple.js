/*
 * Angkor Wat, from real proportions: outer gallery 187 × 215 m with colonnade and corner pavilions,
 * second gallery 100 × 115 m, stepped upper level with steep stairs, five towers in a quincunx
 * (central tower 65 m), the western causeway, Terrace of Honour, libraries and reflecting pools.
 * Ported unchanged from the approved preview; only the old per-piece timing arguments were dropped.
 */
import * as THREE from 'three';
import { Reflector } from 'three/addons/objects/Reflector.js';
import { C, box, cone, gable, pyramid, redent, makePiece } from './geometry.js';

/** Adds the temple to the scene; returns the reflecting pools (their textures follow the screen size). */
export function buildTemple(scene, mats, { reflect, width, height, dpr }) {
  const addPiece = (geoms, shadow = true, mat = mats.stone) =>
    makePiece(scene, geoms, { mat, depthMat: mat === mats.stone ? mats.stoneDepth : null, shadow });

  function tower(x, y, z, W, H, tiers) {
    const s = W / 2, plinthH = H * 0.05, bodyH = H * 0.27, corniceH = H * 0.018;
    const g0 = [redent(s * 1.18, plinthH, x, y, z, C.light), redent(s, bodyH, x, y + plinthH, z, C.stone)];
    for (const [dx, dz] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) { // porches on four sides
      const pw = W * 0.42, pd = W * 0.16, ph = bodyH * 0.78;
      const bx = x + dx * (s + pd / 2 - 0.2), bz = z + dz * (s + pd / 2 - 0.2);
      g0.push(box(dx ? pd : pw, ph, dx ? pw : pd, bx, y + plinthH, bz, C.stone));
      g0.push(gable(pd + 0.6, pw + 0.4, ph * 0.38, bx, y + plinthH + ph, bz, !!dx, C.roof));
    }
    g0.push(redent(s * 1.08, corniceH, x, y + plinthH + bodyH, z, C.roof));
    addPiece(g0);

    const superStart = y + plinthH + bodyH + corniceH, top = y + H * 0.9, superH = top - superStart;
    const weights = Array.from({ length: tiers }, (_, i) => 1 - i * 0.06), wsum = weights.reduce((a, b) => a + b, 0);
    let yy = superStart, si = s;
    for (let i = 0; i < tiers; i++) {
      const t0 = (yy - superStart) / superH, h = superH * weights[i] / wsum;
      si = s * 0.95 * Math.pow(1 - Math.pow(t0, 2.2), 0.55);
      const g = [redent(si, h * 0.74, x, yy, z, C.stone), redent(si * 1.04, h * 0.1, x, yy + h * 0.74, z, C.roof), redent(si * 0.9, h * 0.14, x, yy + h * 0.86, z, C.stone)];
      const ah = h * 0.62, ar = Math.max(0.22, si * 0.12);
      for (const [ax, az] of [[1, 1], [1, -1], [-1, 1], [-1, -1]]) g.push(cone(ar, ah, x + ax * si * 0.82, yy + h * 0.86, z + az * si * 0.82, C.stone));
      for (const [ax, az] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) g.push(cone(ar * 1.15, ah * 1.15, x + ax * si, yy + h * 0.86, z + az * si, C.stone));
      addPiece(g);
      yy += h;
    }
    const fin = [cone(si * 0.62, H * 0.07, x, yy, z, C.stone, 8), cone(si * 0.22, H * 0.06, x, yy + H * 0.055, z, C.stone, 8)];
    addPiece(fin);
  }

  function gopura(x, z, y, wallAlongX, len, depth, bodyH, roofH, tiers) {
    const [Lx, Lz] = wallAlongX ? [len, depth] : [depth, len];
    const [Cx, Cz] = wallAlongX ? [len * 0.38, depth * 1.7] : [depth * 1.7, len * 0.38];
    const g = [
      box(Lx + 1.4, 0.8, Lz + 1.4, x, y, z, C.light),
      box(Lx, bodyH, Lz, x, y + 0.8, z, C.stone),
      box(Cx, bodyH * 1.1, Cz, x, y + 0.8, z, C.stone),
      gable(len, depth + 1.2, roofH, x, y + 0.8 + bodyH, z, wallAlongX, C.roof),
      gable(depth * 1.7, len * 0.38 + 1.2, roofH * 1.2, x, y + 0.8 + bodyH * 1.1, z, !wallAlongX, C.roof),
    ];
    addPiece(g);
    let yy = y + 0.8 + bodyH * 1.1 + roofH * 0.75, s = len * 0.15;
    const g2 = [];
    for (let i = 0; i < tiers; i++) {
      const h = roofH * 0.55;
      g2.push(redent(s, h * 0.8, x, yy, z, C.stone), redent(s * 1.08, h * 0.2, x, yy + h * 0.8, z, C.roof));
      yy += h; s *= 0.76;
    }
    g2.push(cone(s * 1.0, roofH * 1.0, x, yy, z, C.stone, 8));
    addPiece(g2);
  }

  function pavilion(x, z, y, size, bodyH, roofH) {
    addPiece([
      box(size + 1.6, 0.8, size + 1.6, x, y, z, C.light),
      box(size, bodyH, size * 0.55, x, y + 0.8, z, C.stone),
      box(size * 0.55, bodyH, size, x, y + 0.8, z, C.stone),
      gable(size + 1, size * 0.55 + 1.2, roofH, x, y + 0.8 + bodyH, z, true, C.roof),
      gable(size + 1, size * 0.55 + 1.2, roofH, x, y + 0.8 + bodyH, z, false, C.roof),
      pyramid(size * 0.42, roofH * 1.7, x, y + 0.8 + bodyH + roofH * 0.45, z, C.roof),
    ]);
  }

  // a rectangular gallery, built in segments that sweep from the west entrance round to the east
  function ring({ hx, hz, y, depth, wallH, roofH, colonnade = false, windows = false, segLen = 24 }) {
    const sides = [
      { alongX: true, f: -hz, out: -1, L: 2 * hx }, { alongX: true, f: hz, out: 1, L: 2 * hx },
      { alongX: false, f: -hx, out: -1, L: 2 * hz }, { alongX: false, f: hx, out: 1, L: 2 * hz },
    ];
    for (const sd of sides) {
      const n = Math.max(1, Math.round(sd.L / segLen)), l = sd.L / n;
      const P = (a, b) => (sd.alongX ? [a, b] : [b, a]);      // (along, fixed) -> [x, z]
      const D = (a, b) => (sd.alongX ? [a, b] : [b, a]);      // (along size, across size) -> [dx, dz]
      for (let i = 0; i < n; i++) {
        const c = -sd.L / 2 + l * (i + 0.5), g = [];
        const pw = colonnade ? depth + 7.6 : depth + 1.6, pOff = colonnade ? sd.out * 3.0 : 0;
        { const [px, pz] = P(c, sd.f + pOff), [dx, dz] = D(l + 0.04, pw); g.push(box(dx, 0.7, dz, px, y, pz, C.light)); }
        { const [px, pz] = P(c, sd.f), [dx, dz] = D(l + 0.04, depth); g.push(box(dx, wallH, dz, px, y + 0.7, pz, C.stone)); }
        { const [px, pz] = P(c, sd.f); g.push(gable(l + 0.04, depth + 1.4, roofH, px, y + 0.7 + wallH, pz, sd.alongX, C.roof)); }
        if (colonnade) {
          const off = sd.f + sd.out * (depth / 2 + 3.1), np = Math.max(1, Math.round(l / 3.2));
          for (let k = 0; k < np; k++) { const a = c - l / 2 + (k + 0.5) * l / np, [px, pz] = P(a, off); g.push(box(0.75, wallH - 0.9, 0.75, px, y + 0.7, pz, C.pillar)); }
          const [ex, ez] = P(c, sd.f + sd.out * (depth / 2 + 1.9)), [dx, dz] = D(l + 0.04, 4.4);
          g.push(box(dx, 0.55, dz, ex, y + 0.7 + wallH - 0.9, ez, C.roof));
        }
        if (windows) {
          const off = sd.f + sd.out * (depth / 2 + 0.06), nw = Math.max(1, Math.round(l / 2.8));
          for (let k = 0; k < nw; k++) { const a = c - l / 2 + (k + 0.5) * l / nw, [px, pz] = P(a, off), [dx, dz] = D(1.3, 0.16); g.push(box(dx, wallH * 0.42, dz, px, y + 0.7 + wallH * 0.3, pz, C.shade)); }
        }
        addPiece(g);
      }
    }
  }

  function stairs(dx, dz) { // steep stair on the upper level, outward direction (dx, dz)
    const N = 22, rise = 24 - 10.5, run = 9, width = 7.5, g = [];
    for (let i = 0; i < N; i++) {
      const h = rise * (i + 1) / N, out = 32 + run * (N - i - 0.5) / N, dpt = run / N + 0.02;
      g.push(box(dx ? dpt : width, h, dx ? width : dpt, dx * out, 10.5, dz * out, C.light));
    }
    g.push(box(dx ? run : 0.9, rise + 0.6, dx ? 0.9 : run, dx * (32 + run / 2) + (dx ? 0 : -width / 2 - 0.45), 10.5, dz * (32 + run / 2) + (dz ? 0 : -width / 2 - 0.45), C.stone));
    g.push(box(dx ? run : 0.9, rise + 0.6, dx ? 0.9 : run, dx * (32 + run / 2) + (dx ? 0 : width / 2 + 0.45), 10.5, dz * (32 + run / 2) + (dz ? 0 : width / 2 + 0.45), C.stone));
    addPiece(g);
  }

  function library(x, z) {
    addPiece([
      box(34, 1.6, 18, x, 0, z, C.light), box(24, 5, 9, x, 1.6, z, C.stone), box(9, 5.4, 16, x, 1.6, z, C.stone),
      gable(24, 10.4, 3, x, 6.6, z, true, C.roof), gable(16, 10.4, 3.2, x, 7.0, z, false, C.roof),
    ]);
  }

  // ---------- build Angkor Wat ----------
  // western approach: causeway (laid from the far end towards the temple) and the Terrace of Honour
  {
    const x0 = -122, x1 = -380, segs = 10;
    for (let i = 0; i < segs; i++) {
      const a = x0 + (x1 - x0) * i / segs, b = x0 + (x1 - x0) * (i + 1) / segs, len = Math.abs(b - a), mid = (a + b) / 2;
      const g = [box(len + 0.05, 1.6, 9.6, mid, 0, 0, C.light)];
      for (const sz of [-4.5, 4.5]) {
        g.push(box(len + 0.05, 0.42, 0.42, mid, 2.2, sz, C.stone));
        const np = Math.round(len / 4);
        for (let k = 0; k < np; k++) g.push(box(0.4, 0.6, 0.4, Math.min(a, b) + (k + 0.5) * len / np, 1.6, sz, C.stone));
      }
      addPiece(g);
    }
    addPiece([box(28, 2.2, 12, -108, 0, 0, C.light), box(12, 2.2, 30, -108, 0, 0, C.light)]);
  }
  library(-305, -44);
  library(-305, 44);

  // reflecting pools
  const waters = [];
  function pool(cx, cz, w, d) {
    const t = 1.6, h = 0.9;
    addPiece([
      box(w + 2 * t, h, t, cx, 0, cz - d / 2 - t / 2, C.light), box(w + 2 * t, h, t, cx, 0, cz + d / 2 + t / 2, C.light),
      box(t, h, d, cx - w / 2 - t / 2, 0, cz, C.light), box(t, h, d, cx + w / 2 + t / 2, 0, cz, C.light),
    ], false);
    const water = new Reflector(new THREE.PlaneGeometry(w, d), {
      color: 0x93a5a9, textureWidth: Math.round(width * dpr * reflect), textureHeight: Math.round(height * dpr * reflect), clipBias: 0.003,
    });
    water.rotation.x = -Math.PI / 2;
    water.position.set(cx, 0.25, cz);
    scene.add(water);
    waters.push(water);
  }
  pool(-218, -48, 63, 48);
  pool(-218, 48, 63, 48);

  // level 1: platform + outer (third) gallery with colonnade, corner pavilions and entrance gopuras
  addPiece([box(196, 2, 224, 0, 0, 0, C.light)]);
  ring({ hx: 90, hz: 104, y: 2, depth: 4.6, wallH: 4.6, roofH: 2.6, colonnade: true });
  for (const [px, pz] of [[-90, -104], [-90, 104], [90, -104], [90, 104]]) pavilion(px, pz, 2, 13, 5.6, 3);
  gopura(-90, 0, 2, false, 34, 16, 6.2, 3.2, 3);
  gopura(-90, -40, 2, false, 16, 11, 5.4, 2.8, 2);
  gopura(-90, 40, 2, false, 16, 11, 5.4, 2.8, 2);
  gopura(0, -104, 2, true, 24, 13, 5.8, 3, 2);
  gopura(0, 104, 2, true, 24, 13, 5.8, 3, 2);
  gopura(90, 0, 2, false, 24, 13, 5.8, 3, 2);

  // cruciform cloister between the outer and second galleries (west side)
  addPiece([box(36, 4.4, 4.4, -70, 2.7, 0, C.stone), gable(36, 5.8, 2.4, -70, 7.1, 0, true, C.roof), box(38, 0.7, 6, -70, 2, 0, C.light)]);
  addPiece([box(4.4, 4.4, 52, -70, 2.7, 0, C.stone), gable(52, 5.8, 2.4, -70, 7.1, 0, false, C.roof), box(6, 0.7, 54, -70, 2, 0, C.light)]);

  // level 2: raised base + second gallery, axial gopuras, low corner towers
  addPiece([box(106, 8.5, 121, 0, 2, 0, C.light)]);
  ring({ hx: 47.5, hz: 55, y: 10.5, depth: 4.4, wallH: 4.0, roofH: 2.3, windows: true, segLen: 22 });
  gopura(-47.5, 0, 10.5, false, 14, 9, 4.6, 2.5, 2);
  gopura(47.5, 0, 10.5, false, 14, 9, 4.6, 2.5, 2);
  gopura(0, -55, 10.5, true, 14, 9, 4.6, 2.5, 2);
  gopura(0, 55, 10.5, true, 14, 9, 4.6, 2.5, 2);
  [[-47.5, -55], [-47.5, 55], [47.5, -55], [47.5, 55]].forEach(([px, pz]) => tower(px, 10.5, pz, 7.5, 15, 4));

  // level 3 (Bakan): stepped base, steep stairs, gallery with windows, inner cross galleries
  addPiece([box(74, 5, 74, 0, 10.5, 0, C.light)]);
  addPiece([box(69, 4.5, 69, 0, 15.5, 0, C.light)]);
  addPiece([box(64, 4, 64, 0, 20, 0, C.light)]);
  [[-1, 0], [1, 0], [0, -1], [0, 1]].forEach(([dx, dz]) => stairs(dx, dz));
  ring({ hx: 28, hz: 28, y: 24, depth: 4.6, wallH: 4.2, roofH: 2.4, windows: true, segLen: 20 });
  gopura(-28, 0, 24, false, 12, 9, 4.8, 2.6, 2);
  gopura(28, 0, 24, false, 12, 9, 4.8, 2.6, 2);
  gopura(0, -28, 24, true, 12, 9, 4.8, 2.6, 2);
  gopura(0, 28, 24, true, 12, 9, 4.8, 2.6, 2);
  for (const [ax, az] of [[-1, 0], [1, 0], [0, -1], [0, 1]]) {
    const mid = 17.5, len = 17, x = ax * mid, z = az * mid, alongX = !!ax;
    addPiece([
      box(alongX ? len : 4.4, 0.7, alongX ? 4.4 : len, x, 24, z, C.light),
      box(alongX ? len : 4.4, 4.6, alongX ? 4.4 : len, x, 24.7, z, C.stone),
      gable(len, 5.8, 2.6, x, 29.3, z, alongX, C.roof),
    ]);
  }

  // the five towers: four corner towers, then the central sanctuary (65 m)
  [[-28, -28], [-28, 28], [28, -28], [28, 28]].forEach(([px, pz]) => tower(px, 24, pz, 10.5, 24.5, 6));
  addPiece([redent(10.5, 3, 0, 24, 0, C.light)]);
  tower(0, 27, 0, 15.5, 38, 7);

  return { waters };
}
