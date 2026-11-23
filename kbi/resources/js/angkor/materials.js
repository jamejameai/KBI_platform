/*
 * Materials for the 3D Angkor Wat. The stone shader lays the temple course by course: a rising build front
 * (uFront, metres) decides which 2.2 × 1.1 m blocks exist; shadows use a matching depth material.
 * Ported unchanged from the approved preview.
 */
import * as THREE from 'three';

export function createMaterials() {
  // Build-up, the way stone is really laid: a rising "build front" (uFront, metres) decides which blocks exist.
  // The walls are treated as courses of 2.2 × 1.1 m sandstone blocks in running bond; each block is set at a
  // slightly different moment, newly set stone is briefly lighter, and faint joints show the courses.
  const buildU = { uFront: { value: 1000 } };
  const BLOCK_GLSL = `
    const float CH = 1.1; const float CL = 2.2;
    float hash13(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
    float blockLaid(vec3 wp) {                       // metres the front has risen since this block was set
      float row = floor(wp.y / CH), off = mod(row, 2.0) * 0.5;
      vec3 cell = vec3(floor(wp.x / CL + off), row, floor(wp.z / CL + off));
      return (uFront - row * CH) - hash13(cell + 7.0) * 2.6;
    }`;
  const stoneMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.88, metalness: 0, flatShading: true, side: THREE.DoubleSide });
  const natureMat = new THREE.MeshStandardMaterial({ vertexColors: true, roughness: 0.95, metalness: 0, flatShading: true });
  stoneMat.onBeforeCompile = (sh) => {
    sh.uniforms.uFront = buildU.uFront;
    sh.uniforms.uCap = { value: new THREE.Vector3(0.95, 0.88, 0.74) };   // inside of unfinished courses (display space)
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vWP;')
      .replace('#include <project_vertex>', '#include <project_vertex>\nvWP = (modelMatrix * vec4(transformed, 1.0)).xyz;');
    sh.fragmentShader = sh.fragmentShader
      .replace('#include <common>', '#include <common>\nvarying vec3 vWP;\nuniform float uFront;\nuniform vec3 uCap;\n' + BLOCK_GLSL)
      .replace('#include <clipping_planes_fragment>', `#include <clipping_planes_fragment>
        float laid = blockLaid(vWP);
        if (laid < 0.0) discard;
        float fresh = 1.0 - clamp(laid / 1.8, 0.0, 1.0);`)
      .replace('#include <color_fragment>', `#include <color_fragment>
        vec3 nW = normalize(cross(dFdx(vWP), dFdy(vWP)));
        float wall = smoothstep(0.8, 0.97, 1.0 - abs(nW.y));
        float rowJ = floor(vWP.y / CH), cy = vWP.y / CH;
        float cu = (abs(nW.x) > abs(nW.z) ? vWP.z : vWP.x) / CL + mod(rowJ, 2.0) * 0.5;
        float gy = abs(fract(cy - 0.5) - 0.5) / max(fwidth(cy), 1e-4);
        float gu = abs(fract(cu - 0.5) - 0.5) / max(fwidth(cu), 1e-4);
        float joint = (1.0 - min(min(gy, gu), 1.0)) * wall * (1.0 - smoothstep(0.2, 0.5, max(fwidth(cy), fwidth(cu))));
        diffuseColor.rgb *= 1.0 - 0.17 * joint;
        diffuseColor.rgb = mix(diffuseColor.rgb, vec3(0.93, 0.83, 0.62), fresh * 0.55);`)
      .replace('#include <colorspace_fragment>', '#include <colorspace_fragment>\n  if (!gl_FrontFacing) gl_FragColor.rgb = uCap;')
      .replace('#include <aomap_fragment>', `#include <aomap_fragment>
        float gAO = smoothstep(0.0, 8.0, vWP.y);
        reflectedLight.indirectDiffuse *= mix(0.62, 1.0, gAO);
        reflectedLight.directDiffuse *= mix(0.86, 1.0, gAO);`);
  };
  // shadows follow the same blocks, so nothing unbuilt casts a shadow
  const stoneDepthMat = new THREE.MeshDepthMaterial({ depthPacking: THREE.RGBADepthPacking, side: THREE.DoubleSide });
  stoneDepthMat.onBeforeCompile = (sh) => {
    sh.uniforms.uFront = buildU.uFront;
    sh.vertexShader = sh.vertexShader.replace('#include <common>', '#include <common>\nvarying vec3 vWP;')
      .replace('#include <project_vertex>', '#include <project_vertex>\nvWP = (modelMatrix * vec4(transformed, 1.0)).xyz;');
    sh.fragmentShader = sh.fragmentShader.replace('#include <common>', '#include <common>\nvarying vec3 vWP;\nuniform float uFront;\n' + BLOCK_GLSL)
      .replace('#include <clipping_planes_fragment>', '#include <clipping_planes_fragment>\n  if (blockLaid(vWP) < 0.0) discard;');
  };

  return { stone: stoneMat, stoneDepth: stoneDepthMat, nature: natureMat, uFront: buildU.uFront };
}
