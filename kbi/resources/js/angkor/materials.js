/*
 * Materials for the 3D Angkor Wat: sandstone blocks with faint running-bond course joints
 * and soft ground ambient occlusion. No build-front discard shader, keeping early-Z culling
 * intact and shadow maps static for fast, lag-free initial render.
 */
import * as THREE from 'three';

export function createMaterials() {
  const stoneMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.88, metalness: 0, flatShading: true });
  const natureMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.95, metalness: 0, flatShading: true });

  stoneMat.onBeforeCompile = (sh) => {
    sh.vertexShader = sh.vertexShader
      .replace('#include <common>', '#include <common>\nvarying vec3 vWP;')
      .replace('#include <project_vertex>', '#include <project_vertex>\nvWP = (modelMatrix * vec4(transformed, 1.0)).xyz;');
    sh.fragmentShader = sh.fragmentShader
      .replace('#include <common>', '#include <common>\nvarying vec3 vWP;\nconst float CH = 1.1; const float CL = 2.2;')
      .replace('#include <color_fragment>', `#include <color_fragment>
        vec3 nW = normalize(cross(dFdx(vWP), dFdy(vWP)));
        float wall = smoothstep(0.8, 0.97, 1.0 - abs(nW.y));
        float rowJ = floor(vWP.y / CH), cy = vWP.y / CH;
        float cu = (abs(nW.x) > abs(nW.z) ? vWP.z : vWP.x) / CL + mod(rowJ, 2.0) * 0.5;
        float gy = abs(fract(cy - 0.5) - 0.5) / max(fwidth(cy), 1e-4);
        float gu = abs(fract(cu - 0.5) - 0.5) / max(fwidth(cu), 1e-4);
        float joint = (1.0 - min(min(gy, gu), 1.0)) * wall * (1.0 - smoothstep(0.2, 0.5, max(fwidth(cy), fwidth(cu))));
        diffuseColor.rgb *= 1.0 - 0.17 * joint;`)
      .replace('#include <aomap_fragment>', `#include <aomap_fragment>
        float gAO = smoothstep(0.0, 8.0, vWP.y);
        reflectedLight.indirectDiffuse *= mix(0.62, 1.0, gAO);
        reflectedLight.directDiffuse *= mix(0.86, 1.0, gAO);`);
  };

  return { stone: stoneMat, stoneDepth: null, nature: natureMat, uFront: { value: 1000 } };
}
