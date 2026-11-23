/*
 * Sky, light and ground for the 3D Angkor Wat: dawn turning to a golden sunrise behind the temple.
 * Ported unchanged from the approved preview.
 */
import * as THREE from 'three';
import { sunrise } from './motion.js';

export function createEnvironment(scene, { shadow }) {
  // ---------- sky (gradient + sun disc) ----------
  const skyU = {
    top: { value: new THREE.Color() }, horizon: { value: new THREE.Color() },
    sunColor: { value: new THREE.Color('#ffcf94') }, sunDir: { value: new THREE.Vector3(1, 0, 0) }, glow: { value: 0 },
  };
  const sky = new THREE.Mesh(new THREE.SphereGeometry(6000, 32, 16), new THREE.ShaderMaterial({
    side: THREE.BackSide, depthWrite: false, toneMapped: false, uniforms: skyU,
    vertexShader: `varying vec3 vDir; void main(){ vDir = normalize(position); gl_Position = projectionMatrix * modelViewMatrix * vec4(position, 1.0); }`,
    fragmentShader: `
      uniform vec3 top; uniform vec3 horizon; uniform vec3 sunColor; uniform vec3 sunDir; uniform float glow; varying vec3 vDir;
      void main(){
        vec3 d = normalize(vDir);
        float h = clamp(d.y, 0.0, 1.0);
        vec3 col = mix(horizon, top, pow(h, 0.55));
        float sd = max(dot(d, normalize(sunDir)), 0.0);
        float side = max(dot(normalize(d.xz + 1e-5), normalize(sunDir.xz + 1e-5)), 0.0);
        col = mix(col, sunColor, glow * 0.42 * pow(side, 2.5) * pow(1.0 - h, 5.0));
        col += sunColor * glow * (0.3 * pow(sd, 10.0) + 0.55 * pow(sd, 160.0));
        float disc = smoothstep(0.99965, 0.99980, sd);
        col = mix(col, vec3(1.0, 0.93, 0.78), disc * clamp(glow * 1.6, 0.0, 1.0));
        col = mix(horizon, col, smoothstep(-0.015, 0.004, d.y));
        gl_FragColor = vec4(col, 1.0);
        #include <colorspace_fragment>
      }`,
  }));
  sky.renderOrder = -1;
  scene.add(sky);
  scene.fog = new THREE.Fog(0xe5ddd2, 420, 2400);

  // ---------- lights ----------
  const hemi = new THREE.HemisphereLight('#dfe6ee', '#c9bfae', 1.4);
  scene.add(hemi);

  const keyDir = new THREE.Vector3(Math.cos(0.42) * Math.cos(0.61), Math.sin(0.42), -Math.cos(0.42) * Math.sin(0.61)).normalize(); // NE, 24° up
  const key = new THREE.DirectionalLight('#ffdcae', 2.4);
  key.position.copy(keyDir).multiplyScalar(700);
  key.castShadow = true;
  key.shadow.mapSize.set(shadow, shadow);
  Object.assign(key.shadow.camera, { left: -300, right: 300, top: 300, bottom: -300, near: 50, far: 1500 });
  key.shadow.bias = -0.0004;
  key.shadow.normalBias = 0.4;
  scene.add(key, key.target);

  const fill = new THREE.DirectionalLight('#f1e6d8', 0.55);
  fill.position.set(-520, 120, -170);   // soft light from behind the viewer, so the west face reads
  scene.add(fill);

  // ---------- ground ----------
  const ground = new THREE.Mesh(new THREE.PlaneGeometry(12000, 12000), new THREE.MeshStandardMaterial({ color: '#cdc6a9', roughness: 1 }));
  ground.rotation.x = -Math.PI / 2;
  ground.receiveShadow = true;
  scene.add(ground);

  // ---------- sunrise ----------
  const dawn = { top: new THREE.Color('#a3b4c7'), hor: new THREE.Color('#e2d8cc'), key: new THREE.Color('#c4cfe0'), hemiSky: new THREE.Color('#cdd8e6'), hemiGround: new THREE.Color('#c2b39c') };
  const rise = { top: new THREE.Color('#a9c2d8'), hor: new THREE.Color('#f5dfbd'), key: new THREE.Color('#ffcf8f'), hemiSky: new THREE.Color('#d3e0ee'), hemiGround: new THREE.Color('#dcc29a') };
  function applyEnv(t) {
    const s = sunrise(t);
    skyU.top.value.copy(dawn.top).lerp(rise.top, s);
    skyU.horizon.value.copy(dawn.hor).lerp(rise.hor, s);
    scene.fog.color.copy(skyU.horizon.value);
    skyU.glow.value = 0.08 + 0.92 * s;
    const el = THREE.MathUtils.degToRad(-3 + 12 * s), az = THREE.MathUtils.degToRad(-2); // just south of due east
    skyU.sunDir.value.set(Math.cos(el) * Math.cos(az), Math.sin(el), -Math.cos(el) * Math.sin(az));
    key.color.copy(dawn.key).lerp(rise.key, s);
    key.intensity = 1.0 + 2.1 * s;
    hemi.color.copy(dawn.hemiSky).lerp(rise.hemiSky, s);
    hemi.groundColor.copy(dawn.hemiGround).lerp(rise.hemiGround, s);
    hemi.intensity = 1.5 - 0.15 * s;
    fill.intensity = 0.45 + 0.2 * s;
  }

  return { sky, key, applyEnv };
}
