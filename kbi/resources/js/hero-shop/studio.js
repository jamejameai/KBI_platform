/*
 * Studio renderer: hundreds of soft lights are added up, which gives real soft shadows and clean edges.
 * Every layer is lit and shadowed by the whole house but shows only its own parts, so the stacked
 * layers look exactly like one full render.
 */
import * as THREE from 'three';
import { buildModel, at } from './model.js';

/** The picture, in scene units: the house plus room for its shadow. Camera: from the street corner, 30° round. */
export const FRAME = { w: 200, h: 168 };
const CAM = { cx: 94.6, tip: 11, ref: 126, dist: 800, height: 250, round: 30 };
/** The same numbers for the page, which places the labels itself while the shop turns (resources/js/hero/turn.js). */
export const LENS = { cx: CAM.cx, horizon: CAM.tip + CAM.ref - CAM.height, dist: CAM.dist, height: CAM.height, round: CAM.round };

const SUN = new THREE.Vector3(-0.62, 0.72, 0.62).normalize();
const SUN_COLOR = new THREE.Color('#fff0dc'), SKY_COLOR = new THREE.Color('#e9eef4');
const halton = (i, b) => { let f = 1, x = 0; while (i) { f /= b; x += f * (i % b); i = Math.floor(i / b); } return x; };

export function createStudio() {
    const canvas = document.createElement('canvas');
    const r = new THREE.WebGLRenderer({ canvas, alpha: true, antialias: false, preserveDrawingBuffer: true });
    r.setPixelRatio(1); r.setClearColor(0, 0); r.shadowMap.enabled = true; r.shadowMap.type = THREE.PCFShadowMap;
    const scene = new THREE.Scene(), cam = new THREE.PerspectiveCamera(20, 1, 10, 4000), model = buildModel();

    const solid = new THREE.MeshLambertMaterial({ vertexColors: true, side: THREE.DoubleSide });
    const ghost = new THREE.MeshBasicMaterial({ colorWrite: false, depthWrite: false });   // casts shadows, shows nothing
    const blocker = new THREE.MeshBasicMaterial({ colorWrite: false, side: THREE.DoubleSide });   // hides what is behind it
    const meshes = Object.fromEntries(Object.entries(model.parts).map(([n, g]) => {
        const m = new THREE.Mesh(g, solid); m.castShadow = n !== 'line'; m.receiveShadow = true; scene.add(m); return [n, m];
    }));
    meshes.line.renderOrder = 1;   // after the blockers, so walls and furniture hide it
    const floor = new THREE.Mesh(new THREE.PlaneGeometry(3000, 3000), new THREE.ShadowMaterial({ color: '#000000', opacity: 0.42 }));
    floor.rotation.x = -Math.PI / 2; floor.receiveShadow = true; scene.add(floor);
    const light = new THREE.DirectionalLight('#fff', 3); light.castShadow = true; light.shadow.mapSize.set(4096, 4096);
    Object.assign(light.shadow.camera, { left: -125, right: 125, top: 125, bottom: -125, near: 100, far: 1100 });
    light.shadow.bias = -0.0006; light.shadow.normalBias = 0.08; scene.add(light, light.target, new THREE.HemisphereLight('#ffffff', '#f6f3ec', 0.95));

    const target = () => new THREE.WebGLRenderTarget(4, 4, { type: THREE.FloatType, minFilter: THREE.NearestFilter, magFilter: THREE.NearestFilter });
    const one = target(), sum = target(), flat = new THREE.OrthographicCamera(-1, 1, 1, -1, 0, 1), quad = new THREE.Mesh(new THREE.PlaneGeometry(2, 2)), quads = new THREE.Scene(); quads.add(quad);
    const vertexShader = 'varying vec2 u;void main(){u=uv;gl_Position=vec4(position.xy,0.,1.);}', F1 = THREE.OneFactor;
    const add = new THREE.ShaderMaterial({ vertexShader, fragmentShader: 'uniform sampler2D t;varying vec2 u;void main(){gl_FragColor=texture2D(t,u);}', uniforms: { t: { value: one.texture } }, blending: THREE.CustomBlending, blendSrc: F1, blendDst: F1, blendSrcAlpha: F1, blendDstAlpha: F1, depthTest: false, depthWrite: false });
    const show = new THREE.ShaderMaterial({ vertexShader, uniforms: { t: { value: sum.texture }, n: { value: 1 }, floorOn: { value: 0 } }, depthTest: false, depthWrite: false, blending: THREE.NoBlending, toneMapped: false, fragmentShader: `
        uniform sampler2D t;uniform float n,floorOn;varying vec2 u;
        void main(){vec4 c=texture2D(t,u)/n;float a=clamp(c.a,0.,1.);vec3 k=a>.001?c.rgb/a:vec3(0.);
        if(floorOn>.5&&a<.5)a=max(0.,a-.03)*1.05;   // the faintest shadow fades to nothing
        k*=1.56;k=k*(1.+k*.10)/(1.+k*.28);k=mix(12.92*k,1.055*pow(max(k,vec3(1e-5)),vec3(1./2.4))-.055,step(.0031308,k));gl_FragColor=vec4(clamp(k,0.,1.)*a,a);}` });

    /** turn: degrees to walk round the shop from the resting view.
     *  layer: a name from LAYERS, 'full', or 'house' (everything but the ground shadow). win: {x,y,w,h} in frame units. Returns a canvas `width` px wide. */
    async function render(layer, win, width, samples = 320, turn = 0) {
        const k = width / win.w, W = width, H = Math.round(win.h * k);
        for (const [n, m] of Object.entries(meshes)) m.material = layer === 'full' || layer === 'house' || n === layer ? solid : layer === 'line' ? blocker : ghost;
        floor.visible = layer === 'full' || layer === 'base'; show.uniforms.floorOn.value = floor.visible ? 1 : 0;
        r.setSize(W, H, false); one.setSize(W, H); sum.setSize(W, H);
        for (let i = 1; i <= samples; i++) {
            const a = halton(i, 2), b = halton(i, 3), d = new THREE.Vector3();
            if (i % 5 < 2) { d.copy(SUN).add(new THREE.Vector3((a - 0.5) * 0.13, (b - 0.5) * 0.13, (halton(i, 5) - 0.5) * 0.13)).normalize(); light.color.copy(SUN_COLOR); light.intensity = 4.6; }
            else { const y = 0.26 + 0.74 * a, s = Math.sqrt(1 - y * y), p = b * Math.PI * 2; d.set(Math.cos(p) * s, y, Math.sin(p) * s); light.color.copy(SKY_COLOR); light.intensity = 3.1; }
            light.position.copy(d).multiplyScalar(600);
            aim(k, win, W, H, turn, halton(i, 2) - 0.5, halton(i, 3) - 0.5);
            r.setRenderTarget(one); r.autoClear = true; r.render(scene, cam);
            r.autoClear = false; quad.material = add; r.setRenderTarget(sum); if (i === 1) r.clear(); r.render(quads, flat);
            if (i % 16 === 0) await new Promise((ok) => setTimeout(ok));
        }
        show.uniforms.n.value = samples; quad.material = show; r.setRenderTarget(null); r.clear(); r.render(quads, flat);
        const out = document.createElement('canvas'); out.width = W; out.height = H; const c = out.getContext('2d'); c.drawImage(canvas, 0, 0);
        return out;
    }
    function aim(k, win, W, H, turn, jx = 0, jy = 0) {
        const fw = 2 * CAM.cx * k, fh = 2 * LENS.horizon * k, round = THREE.MathUtils.degToRad(CAM.round + turn);   // may be negative: the lens is shifted up
        // Build the off-axis frustum directly: principal point at (cx, horizon), focal length k * dist.
        const f = k * CAM.dist, near = cam.near, px = fw / 2 - win.x * k + jx, py = fh / 2 - win.y * k + jy;
        cam.position.set(-CAM.dist * Math.sin(round), CAM.height, CAM.dist * Math.cos(round)); cam.lookAt(0, CAM.height, 0); cam.updateMatrixWorld();
        cam.projectionMatrix.makePerspective((-px / f) * near, ((W - px) / f) * near, (py / f) * near, (-(H - py) / f) * near, near, cam.far, cam.coordinateSystem);
        cam.projectionMatrixInverse.copy(cam.projectionMatrix).invert();
    }
    /** Model metres -> percent of the frame. */
    function project(p, turn = 0) {
        aim(10, { x: 0, y: 0 }, FRAME.w * 10, FRAME.h * 10, turn);
        const v = new THREE.Vector3(...at(p)).project(cam);
        return [(v.x + 1) * 50, (1 - v.y) * 50].map((n) => Math.round(n * 1000) / 1000);
    }
    return { render, project, model };
}
