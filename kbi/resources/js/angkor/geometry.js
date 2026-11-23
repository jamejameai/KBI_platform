/*
 * Geometry for the 3D Angkor Wat: a small kit of parts (boxes, gables, Khmer redented tiers) that are
 * merged into a few hundred meshes. Units are metres; +X is east, +Z is south; the temple faces west.
 * Ported unchanged from the approved preview (docs/superpowers/specs/2026-11-22-hero-angkor-3d-preview.html).
 */
import * as THREE from 'three';
import { mergeGeometries } from 'three/addons/utils/BufferGeometryUtils.js';

export const C = {
  stone: '#d4c5ac', light: '#e0d3bd', roof: '#a8957a', pillar: '#c9b89e', shade: '#6b6052',
  trunk: '#857a69', leaf: '#7f9470', leafDark: '#62775a',
};

export function prep(g, hex) {
  if (g.index) g = g.toNonIndexed();
  for (const k of Object.keys(g.attributes)) if (!['position', 'normal', 'uv'].includes(k)) g.deleteAttribute(k);
  if (!g.attributes.uv) g.setAttribute('uv', new THREE.Float32BufferAttribute(new Float32Array(g.attributes.position.count * 2), 2));
  if (!g.attributes.normal) g.computeVertexNormals();
  g.clearGroups();
  const c = new THREE.Color(hex), n = g.attributes.position.count, a = new Float32Array(n * 3);
  for (let i = 0; i < n; i++) { a[i * 3] = c.r; a[i * 3 + 1] = c.g; a[i * 3 + 2] = c.b; }
  g.setAttribute('color', new THREE.BufferAttribute(a, 3));
  return g;
}
// every helper takes the BASE (bottom) y
export function box(w, h, d, x, y, z, hex) { const g = new THREE.BoxGeometry(w, h, d); g.translate(x, y + h / 2, z); return prep(g, hex); }
export function cone(r, h, x, y, z, hex, seg = 6) { const g = new THREE.ConeGeometry(r, h, seg); g.translate(x, y + h / 2, z); return prep(g, hex); }
export function cyl(r, h, x, y, z, hex) { const g = new THREE.CylinderGeometry(r * 0.8, r, h, 6); g.translate(x, y + h / 2, z); return prep(g, hex); }
export function pyramid(side, h, x, y, z, hex) { const g = new THREE.ConeGeometry(side / Math.SQRT2, h, 4); g.rotateY(Math.PI / 4); g.translate(x, y + h / 2, z); return prep(g, hex); }
export function ico(r, x, y, z, hex, sy = 0.85) { const g = new THREE.IcosahedronGeometry(r, 1); g.scale(1, sy, 1); g.translate(x, y, z); return prep(g, hex); }
// gable roof: ridge along Z, or along X when alongX
export function gable(len, w, h, x, y, z, alongX, hex) {
  const s = new THREE.Shape([new THREE.Vector2(-w / 2, 0), new THREE.Vector2(w / 2, 0), new THREE.Vector2(0, h)]);
  const g = new THREE.ExtrudeGeometry(s, { depth: len, bevelEnabled: false });
  g.translate(0, 0, -len / 2);
  if (alongX) g.rotateY(Math.PI / 2);
  g.translate(x, y, z);
  return prep(g, hex);
}
// Khmer "redented" square: a square with two steps cut into each corner
export function redentShape(s, d) {
  const q = [[s, s - 2 * d], [s - d, s - 2 * d], [s - d, s - d], [s - 2 * d, s - d], [s - 2 * d, s]];
  const pts = [];
  for (let r = 0; r < 4; r++) for (const [x, y] of q) {
    let px = x, py = y;
    for (let k = 0; k < r; k++) { const t = px; px = -py; py = t; }
    pts.push(new THREE.Vector2(px, py));
  }
  return new THREE.Shape(pts);
}
export function redent(s, h, x, y, z, hex, dr = 0.13) {
  const g = new THREE.ExtrudeGeometry(redentShape(s, s * dr), { depth: h, bevelEnabled: false });
  g.rotateX(-Math.PI / 2);
  g.translate(x, y, z);
  return prep(g, hex);
}

/** Merge parts into one mesh whose pivot is the centre of its base. */
export function makePiece(scene, geoms, { mat, depthMat = null, shadow = true }) {
  const g = mergeGeometries(geoms, false);
  g.computeBoundingBox();
  const bb = g.boundingBox, cx = (bb.min.x + bb.max.x) / 2, cz = (bb.min.z + bb.max.z) / 2, by = bb.min.y;
  g.translate(-cx, -by, -cz);
  const m = new THREE.Mesh(g, mat);
  if (depthMat) m.customDepthMaterial = depthMat;
  m.position.set(cx, by, cz);
  m.castShadow = shadow; m.receiveShadow = true;
  scene.add(m);
  return m;
}
