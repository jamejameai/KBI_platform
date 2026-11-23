/*
 * Jungle and sugar palms around Angkor Wat (seeded, so every visit looks the same).
 * Ported unchanged from the approved preview; `trees` sets how many tree positions are tried.
 */
import * as THREE from 'three';
import { C, cyl, ico, prep, makePiece } from './geometry.js';

export function buildLandscape(scene, mats, { trees }) {
  const addPiece = (geoms, shadow = true, mat = mats.stone) =>
    makePiece(scene, geoms, { mat, depthMat: mat === mats.stone ? mats.stoneDepth : null, shadow });

  function rng(seed) { return () => { seed |= 0; seed = (seed + 0x6d2b79f5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
  {
    const R = rng(11), cells = new Map();
    for (let i = 0; i < trees; i++) {
      const x = -650 + R() * 1400, z = -800 + R() * 1600;
      if (Math.abs(x) < 128 && Math.abs(z) < 142) continue;            // temple
      if (x < -100 && x > -460 && Math.abs(z) < 132) continue;          // open western approach, pools, libraries
      const key = Math.floor(x / 150) + ',' + Math.floor(z / 150);
      if (!cells.has(key)) cells.set(key, { g: [], x: 0, z: 0, n: 0 });
      const cell = cells.get(key), h = 9 + R() * 12, r = 5 + R() * 5, col = R() < 0.5 ? C.leaf : C.leafDark;
      cell.g.push(cyl(0.7, h * 0.7, x, 0, z, C.trunk), ico(r, x, h, z, col), ico(r * 0.72, x + (R() - 0.5) * r, h + r * 0.5, z + (R() - 0.5) * r, col));
      cell.x += x; cell.z += z; cell.n++;
    }
    for (const cell of cells.values()) {
      const d = Math.hypot(cell.x / cell.n, cell.z / cell.n);
      addPiece(cell.g, d < 420, mats.nature);
    }
    const palms = [[-150, -80], [-138, -84], [-127, -78], [-160, 17], [-147, 20]];
    palms.forEach(([x, z], k) => {
      const h = 13 + (k % 3) * 1.6, g = [cyl(0.36, h, x, 0, z, C.trunk)];
      const fronds = 16;
      for (let f = 0; f < fronds; f++) {            // fan-palm crown: fronds radiating from the top of the trunk
        const yaw = (f / fronds) * Math.PI * 2 + k, pitch = (f % 2 ? 0.25 : -0.35) + (f % 3) * 0.12;
        const leaf = new THREE.ConeGeometry(0.9, 3.6, 4);
        leaf.translate(0, 1.8, 0); leaf.scale(1, 1, 0.25);
        leaf.rotateZ(-Math.PI / 2 + pitch); leaf.rotateY(yaw); leaf.translate(x, h, z);
        g.push(prep(leaf, f % 2 ? C.leaf : C.leafDark));
      }
      addPiece(g, true, mats.nature);
    });
  }
}
