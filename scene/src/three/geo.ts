import * as THREE from 'three';
import { mergeGeometries } from 'three/examples/jsm/utils/BufferGeometryUtils.js';
import { RoundedBoxGeometry } from 'three/examples/jsm/geometries/RoundedBoxGeometry.js';
import { tex } from './textures';

/* ------------------------------------------------------------------ */
/* Materials: one soft-toon watercolour material per texture           */
/* ------------------------------------------------------------------ */

export const shared = {
  uNight: { value: 0 },
  uTime: { value: 0 },
};

const ramp = (() => {
  const n = 64;
  const d = new Uint8Array(n * 4);
  for (let i = 0; i < n; i++) {
    const x = i / (n - 1);
    const a = THREE.MathUtils.smoothstep(x, 0.46, 0.64) * 0.74;
    const b = THREE.MathUtils.smoothstep(x, 0.66, 0.97) * 0.26;
    d.fill(Math.round((a + b) * 255), i * 4, i * 4 + 4);
  }
  const t = new THREE.DataTexture(d, n, 1);
  t.minFilter = t.magFilter = THREE.LinearFilter;
  t.needsUpdate = true;
  return t;
})();

const NOISE = /* glsl */ `
float h31(vec3 p){ p=fract(p*.1031); p+=dot(p,p.zyx+31.32); return fract((p.x+p.y)*p.z); }
float vn(vec3 p){ vec3 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);
 return mix(mix(mix(h31(i),h31(i+vec3(1,0,0)),f.x),mix(h31(i+vec3(0,1,0)),h31(i+vec3(1,1,0)),f.x),f.y),
 mix(mix(h31(i+vec3(0,0,1)),h31(i+vec3(1,0,1)),f.x),mix(h31(i+vec3(0,1,1)),h31(i+vec3(1,1,1)),f.x),f.y),f.z); }
`;

type Local = { uGlow: { value: number }; uHi: { value: number } };
export type WMat = THREE.MeshToonMaterial & { userData: { key: string; u: Local; own?: boolean } };

function makeMat(key: string, glow = 1): WMat {
  const m = new THREE.MeshToonMaterial({
    vertexColors: true,
    gradientMap: ramp,
    side: THREE.DoubleSide,
    map: key ? tex(key) : null,
  }) as unknown as WMat;
  const u: Local = { uGlow: { value: glow }, uHi: { value: 0 } };
  m.userData = { key, u };
  m.onBeforeCompile = (s) => {
    Object.assign(s.uniforms, u, shared);
    s.vertexShader = s.vertexShader
      .replace('#include <common>', '#include <common>\nattribute vec2 aInfo; flat varying vec2 vInfo; varying vec4 vO;')
      .replace('#include <project_vertex>', '#include <project_vertex>\nvInfo=aInfo; vO=vec4(position,-mvPosition.z);');
    s.fragmentShader = s.fragmentShader
      .replace(
        '#include <common>',
        `#include <common>
layout(location = 1) out highp vec4 gInfo;
uniform float uGlow,uHi,uNight,uTime; flat varying vec2 vInfo; varying vec4 vO;
${NOISE}`,
      )
      .replace(
        '#include <color_fragment>',
        `#include <color_fragment>
{ float n=vn(vO.xyz*1.15+vInfo.x*9.)*.62+vn(vO.xyz*4.3)*.38;
  diffuseColor.rgb*=mix(.86,1.1,n);
  float hc=(vO.x*.9+vO.y+vO.z*.7)*34.+n*3.; float fw=fwidth(hc);
  diffuseColor.rgb*=1.-.05*smoothstep(.35,1.,sin(hc))*(1.-smoothstep(.5,1.6,fw)); }`,
      )
      .replace(
        '#include <emissivemap_fragment>',
        `totalEmissiveRadiance+=diffuseColor.rgb*vInfo.y*uGlow*mix(.42,1.25,uNight);
totalEmissiveRadiance+=uHi*(diffuseColor.rgb*.3+vec3(.10,.07,.02));`,
      )
      .replace('#include <dithering_fragment>', 'gInfo=vec4(normal.xy,vInfo.x,vO.w);');
  };
  m.customProgramCacheKey = () => 'wc';
  return m;
}

const mats = new Map<string, WMat>();
const his = new Map<string, WMat>();
export function getMat(key = ''): WMat {
  let m = mats.get(key);
  if (!m) mats.set(key, (m = makeMat(key)));
  return m;
}
export function hiMat(m: WMat): WMat {
  const key = m.userData.key;
  let h = his.get(key);
  if (!h) {
    h = makeMat(key);
    h.userData.u.uHi.value = 1;
    his.set(key, h);
  }
  return h;
}
/** private material, for meshes that get recoloured / switched on and off */
export function ownMat(key = '', glow = 1): WMat {
  const m = makeMat(key, glow);
  m.userData.own = true;
  return m;
}

/** patch any transparent built-in material so that it leaves the ink buffer alone */
export function patchClear<T extends THREE.Material>(m: T): T {
  m.onBeforeCompile = (s) => {
    s.fragmentShader = s.fragmentShader
      .replace('#include <common>', '#include <common>\nlayout(location = 1) out highp vec4 gInfo;')
      .replace(/}\s*$/, 'gInfo=vec4(0.);\n}');
  };
  m.customProgramCacheKey = () => 'clear';
  return m;
}

export function sprite(key: string, size: number, additive = false, opacity = 1) {
  const m = patchClear(
    new THREE.SpriteMaterial({
      map: tex(key),
      transparent: true,
      depthWrite: false,
      opacity,
      blending: additive ? THREE.AdditiveBlending : THREE.NormalBlending,
    }),
  );
  const s = new THREE.Sprite(m);
  s.scale.setScalar(size);
  s.userData.fx = true;
  s.raycast = () => {};
  return s;
}

/** window view that cross-fades between day and night */
let vm: THREE.ShaderMaterial | null = null;
export function viewMat() {
  if (!vm)
    vm = new THREE.ShaderMaterial({
      glslVersion: THREE.GLSL3,
      side: THREE.FrontSide,
      uniforms: { a: { value: tex('viewday') }, b: { value: tex('viewnight') }, uNight: shared.uNight },
      vertexShader: `out vec2 v; out float d; void main(){ v=uv; vec4 p=modelViewMatrix*vec4(position,1.); d=-p.z; gl_Position=projectionMatrix*p; }`,
      fragmentShader: `layout(location=0) out highp vec4 o; layout(location=1) out highp vec4 i; in vec2 v; in float d; uniform sampler2D a,b; uniform float uNight;
void main(){ o=vec4(mix(texture(a,v).rgb*.95,texture(b,v).rgb*.8,uNight),1.); i=vec4(0.,0.,.123,d); }`,
    });
  vm.userData.key = '@view';
  return vm;
}

/* ------------------------------------------------------------------ */
/* Geo: collects primitives and merges them, one mesh per texture       */
/* ------------------------------------------------------------------ */
export type O = {
  r?: [number, number, number];
  s?: number | [number, number, number];
  tex?: string;
  uv?: number;
  part?: number;
  glow?: number;
  top?: string;
  seg?: number;
  round?: number;
  rep?: [number, number];
};
type V3 = [number, number, number];

let pid = 1;
export const newPart = () => ((pid++ * 0.61803398875) % 1) * 0.9 + 0.05;

const M = new THREE.Matrix4();
const E = new THREE.Euler();
const Q = new THREE.Quaternion();
const V = new THREE.Vector3();
const S = new THREE.Vector3();
const C = new THREE.Color();
const C2 = new THREE.Color();

/** lower while building the overview copies, which are only seen from far away */
export const detail = { k: 1 };
const sg = (n: number, lo = 6) => Math.max(Math.min(lo, n), Math.round(n * detail.k));

export class Geo {
  parts = new Map<string, THREE.BufferGeometry[]>();

  raw(g: THREE.BufferGeometry, c: string, x = 0, y = 0, z = 0, o: O = {}) {
    const n = g.attributes.position.count;
    if (!g.index) {
      const idx = new Uint32Array(n);
      for (let i = 0; i < n; i++) idx[i] = i;
      g.setIndex(new THREE.BufferAttribute(idx, 1));
    } else if (!(g.index.array instanceof Uint32Array)) g.setIndex(new THREE.BufferAttribute(new Uint32Array(g.index.array), 1));
    if (!g.attributes.normal) g.computeVertexNormals();
    const pos = g.attributes.position;
    const sc = o.s ?? 1;
    typeof sc === 'number' ? S.setScalar(sc) : S.set(...sc);
    if (o.uv) {
      const uv = new Float32Array(n * 2);
      const nor = g.attributes.normal;
      for (let i = 0; i < n; i++) {
        const ax = Math.abs(nor.getX(i)), ay = Math.abs(nor.getY(i)), az = Math.abs(nor.getZ(i));
        const px = pos.getX(i) * S.x, py = pos.getY(i) * S.y, pz = pos.getZ(i) * S.z;
        const a = ax > ay && ax > az ? pz : px;
        const b = ay >= ax && ay >= az ? pz : py;
        uv[i * 2] = a * o.uv;
        uv[i * 2 + 1] = b * o.uv;
      }
      g.setAttribute('uv', new THREE.BufferAttribute(uv, 2));
    }
    if (!g.attributes.uv) g.setAttribute('uv', new THREE.BufferAttribute(new Float32Array(n * 2), 2));
    if (!g.attributes.color) {
      const col = new Float32Array(n * 3);
      C.set(c);
      if (o.top) {
        C2.set(o.top);
        g.computeBoundingBox();
        const { min, max } = g.boundingBox!;
        const c0 = C.clone();
        for (let i = 0; i < n; i++) C.copy(c0).lerp(C2, (pos.getY(i) - min.y) / (max.y - min.y || 1)).toArray(col, i * 3);
      } else for (let i = 0; i < n; i++) C.toArray(col, i * 3);
      g.setAttribute('color', new THREE.BufferAttribute(col, 3));
    }
    const info = new Float32Array(n * 2);
    const part = o.part ?? newPart();
    for (let i = 0; i < n; i++) {
      info[i * 2] = part;
      info[i * 2 + 1] = o.glow ?? 0;
    }
    g.setAttribute('aInfo', new THREE.BufferAttribute(info, 2));
    for (const k of Object.keys(g.attributes)) if (!['position', 'normal', 'uv', 'color', 'aInfo'].includes(k)) g.deleteAttribute(k);
    g.morphAttributes = {};
    const r = o.r ?? [0, 0, 0];
    M.compose(V.set(x, y, z), Q.setFromEuler(E.set(r[0], r[1], r[2])), S);
    g.applyMatrix4(M);
    const key = o.tex ?? '';
    if (!this.parts.has(key)) this.parts.set(key, []);
    this.parts.get(key)!.push(g);
    return this;
  }

  /** box with its base at y */
  box(c: string, w: number, h: number, d: number, x = 0, y = 0, z = 0, o: O = {}) {
    const g = new THREE.BoxGeometry(w, h, d);
    g.translate(0, h / 2, 0);
    return this.raw(g, c, x, y, z, o);
  }
  /** soft-edged box with its base at y */
  rbox(c: string, w: number, h: number, d: number, x = 0, y = 0, z = 0, o: O = {}) {
    const g = new RoundedBoxGeometry(w, h, d, detail.k < 1 ? 1 : (o.seg ?? 2), Math.min(o.round ?? 0.04, Math.min(w, h, d) * 0.48));
    g.translate(0, h / 2, 0);
    return this.raw(g, c, x, y, z, o);
  }
  cyl(c: string, rt: number, rb: number, h: number, x = 0, y = 0, z = 0, o: O = {}) {
    const g = new THREE.CylinderGeometry(rt, rb, h, sg(o.seg ?? 14), 1);
    g.translate(0, h / 2, 0);
    return this.raw(g, c, x, y, z, o);
  }
  sph(c: string, r: number, x = 0, y = 0, z = 0, o: O = {}) {
    return this.raw(new THREE.SphereGeometry(r, sg(o.seg ?? 14), sg(Math.round((o.seg ?? 14) * 0.7), 5)), c, x, y, z, o);
  }
  tor(c: string, r: number, t: number, x = 0, y = 0, z = 0, o: O = {}, arc = Math.PI * 2) {
    const g = new THREE.TorusGeometry(r, t, detail.k < 1 ? 4 : 8, sg(o.seg ?? 20), arc);
    const uv = g.attributes.uv;
    if (o.rep) for (let i = 0; i < uv.count; i++) uv.setXY(i, uv.getX(i) * o.rep[0], uv.getY(i) * o.rep[1]);
    return this.raw(g, c, x, y, z, o);
  }
  /** profile [r,y] from bottom to top; texture u=.5 is the front (+z) */
  lathe(c: string, pts: [number, number][], x = 0, y = 0, z = 0, o: O = {}, gap = 0) {
    const g = new THREE.LatheGeometry(pts.map((p) => new THREE.Vector2(Math.max(p[0], 0.0001), p[1])), sg(o.seg ?? 18), gap ? gap : Math.PI, gap ? Math.PI * 2 - gap * 2 : Math.PI * 2);
    const uv = g.attributes.uv, pos = g.attributes.position;
    const lo = Math.min(...pts.map((p) => p[1])), hi = Math.max(...pts.map((p) => p[1]));
    for (let i = 0; i < uv.count; i++) uv.setY(i, (pos.getY(i) - lo) / (hi - lo || 1));
    if (o.rep) for (let i = 0; i < uv.count; i++) uv.setXY(i, uv.getX(i) * o.rep[0], uv.getY(i) * o.rep[1]);
    return this.raw(g, c, x, y, z, o);
  }
  /** flat disc facing up */
  disc(c: string, r: number, x = 0, y = 0, z = 0, o: O = {}) {
    const g = new THREE.CircleGeometry(r, o.seg ?? 24);
    g.rotateX(-Math.PI / 2);
    return this.raw(g, c, x, y, z, o);
  }
  /** plane facing +z, centred */
  pl(c: string, w: number, h: number, x = 0, y = 0, z = 0, o: O = {}) {
    return this.raw(new THREE.PlaneGeometry(w, h), c, x, y, z, o);
  }
  ext(c: string, shape: THREE.Shape, depth: number, x = 0, y = 0, z = 0, o: O = {}) {
    const g = new THREE.ExtrudeGeometry(shape, { depth, bevelEnabled: false, curveSegments: 10 });
    return this.raw(g, c, x, y, z, o);
  }
  /** tapered tube through points; flat<1 squashes it into a ribbon */
  tube(c: string, pts: V3[], r: number | number[], o: O = {}, flat = 1, n = 0) {
    const curve = new THREE.CatmullRomCurve3(pts.map((p) => new THREE.Vector3(...p)));
    const N = n || Math.max(4, pts.length * 4);
    const R = sg(o.seg ?? 8, 4);
    const fr = curve.computeFrenetFrames(N, false);
    const P: number[] = [], NN: number[] = [], U: number[] = [], I: number[] = [];
    for (let i = 0; i <= N; i++) {
      const t = i / N;
      const p = curve.getPoint(t);
      const rad = typeof r === 'number' ? r : (() => {
        const k = t * (r.length - 1), a = Math.min(Math.floor(k), r.length - 2);
        return THREE.MathUtils.lerp(r[a], r[a + 1], k - a);
      })();
      for (let j = 0; j <= R; j++) {
        const a = (j / R) * Math.PI * 2;
        const nx = Math.cos(a), ny = Math.sin(a);
        V.copy(fr.normals[i]).multiplyScalar(nx * rad * flat).addScaledVector(fr.binormals[i], ny * rad);
        P.push(p.x + V.x, p.y + V.y, p.z + V.z);
        V.copy(fr.normals[i]).multiplyScalar(nx).addScaledVector(fr.binormals[i], ny * flat).normalize();
        NN.push(V.x, V.y, V.z);
        U.push(j / R, t);
      }
    }
    for (let i = 0; i < N; i++) for (let j = 0; j < R; j++) {
      const a = i * (R + 1) + j, b = a + R + 1;
      I.push(a, a + 1, b, b, a + 1, b + 1);
    }
    for (const e of [0, N]) {
      const base = e * (R + 1), ci = P.length / 3, p = curve.getPoint(e / N), t = fr.tangents[e];
      P.push(p.x, p.y, p.z);
      const d = e ? 1 : -1;
      NN.push(t.x * d, t.y * d, t.z * d);
      U.push(0.5, e / N);
      for (let j = 0; j < R; j++) e ? I.push(ci, base + j, base + j + 1) : I.push(ci, base + j + 1, base + j);
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3));
    g.setAttribute('normal', new THREE.Float32BufferAttribute(NN, 3));
    g.setAttribute('uv', new THREE.Float32BufferAttribute(U, 2));
    g.setIndex(I);
    return this.raw(g, c, 0, 0, 0, o);
  }
  /** flat strip of cloth along points; dir is the width direction */
  ribbon(c: string, pts: V3[], w: number | [number, number], dir: V3 = [1, 0, 0], o: O = {}) {
    const curve = new THREE.CatmullRomCurve3(pts.map((p) => new THREE.Vector3(...p)));
    const N = pts.length * 4, P: number[] = [], U: number[] = [], I: number[] = [];
    const d = new THREE.Vector3(...dir).normalize();
    for (let i = 0; i <= N; i++) {
      const p = curve.getPoint(i / N), q = (typeof w === 'number' ? w : THREE.MathUtils.lerp(w[0], w[1], i / N)) / 2;
      P.push(p.x - d.x * q, p.y - d.y * q, p.z - d.z * q, p.x + d.x * q, p.y + d.y * q, p.z + d.z * q);
      U.push(0, i / N, 1, i / N);
      if (i < N) I.push(i * 2, i * 2 + 2, i * 2 + 1, i * 2 + 1, i * 2 + 2, i * 2 + 3);
    }
    const g = new THREE.BufferGeometry();
    g.setAttribute('position', new THREE.Float32BufferAttribute(P, 3));
    g.setAttribute('uv', new THREE.Float32BufferAttribute(U, 2));
    g.setIndex(I);
    return this.raw(g, c, 0, 0, 0, o);
  }
  /** ellipsoid whose radius is modulated by f(angle from the front, height -1..1): hair, beards, scarves */
  shell(c: string, e: { y: number; z: number; a: V3 }, f: (a: number, y: number) => number, o: O & { rep?: [number, number] } = {}) {
    const g = new THREE.SphereGeometry(1, sg(54), sg(38));
    g.rotateY(-Math.PI / 2);
    const p = g.attributes.position, uv = g.attributes.uv;
    for (let i = 0; i < p.count; i++) {
      V.fromBufferAttribute(p, i);
      const k = f(Math.abs(Math.atan2(V.x, V.z)), V.y);
      p.setXYZ(i, V.x * k * e.a[0], e.y + V.y * k * e.a[1], e.z + V.z * k * e.a[2]);
      if (o.rep) uv.setXY(i, uv.getX(i) * o.rep[0], uv.getY(i) * o.rep[1]);
    }
    g.computeVertexNormals();
    return this.raw(g, c, 0, 0, 0, o);
  }
  /** soft-edged spot painted on an ellipsoid facing +z (cheeks) */
  blush(c: string, skin: string, rx: number, ry: number, at: [number, number], e: { y: number; z: number; a: V3 }, part: number) {
    const g = new THREE.RingGeometry(0.001, 1, 16, 4);
    const pos = g.attributes.position, nor = g.attributes.normal;
    const col = new Float32Array(pos.count * 3);
    for (let i = 0; i < pos.count; i++) {
      const ux = pos.getX(i), uy = pos.getY(i), d = Math.hypot(ux, uy);
      const x = at[0] + ux * rx, y = at[1] + uy * ry;
      const q = Math.max(0, 1 - (x / e.a[0]) ** 2 - (y / e.a[1]) ** 2);
      const z = e.a[2] * Math.sqrt(q) + 0.0035;
      pos.setXYZ(i, x, e.y + y, e.z + z);
      V.set(x / e.a[0] ** 2, y / e.a[1] ** 2, z / e.a[2] ** 2).normalize();
      nor.setXYZ(i, V.x, V.y, V.z);
      C.set(c).lerp(C2.set(skin), THREE.MathUtils.smoothstep(d, 0.1, 1)).toArray(col, i * 3);
    }
    g.setAttribute('color', new THREE.BufferAttribute(col, 3));
    return this.raw(g, c, 0, 0, 0, { part });
  }

  build(own?: WMat): THREE.Object3D {
    const out: THREE.Mesh[] = [];
    for (const [key, list] of this.parts) {
      const g = list.length > 1 ? mergeGeometries(list, false)! : list[0];
      const m = new THREE.Mesh(g, (own ?? getMat(key)) as THREE.Material);
      m.castShadow = m.receiveShadow = true;
      out.push(m);
    }
    if (out.length === 1) return out[0];
    const gr = new THREE.Group();
    if (out.length) gr.add(...out);
    return gr;
  }
}

export const geo = () => new Geo();

/** merge a whole object tree into one mesh per material: used for the overview */
export function bake(root: THREE.Object3D): THREE.Group {
  root.updateMatrixWorld(true);
  const inv = new THREE.Matrix4().copy(root.matrixWorld).invert();
  const by = new Map<string, { m: THREE.Material; l: THREE.BufferGeometry[] }>();
  root.traverse((o) => {
    const me = o as THREE.Mesh;
    if (!me.isMesh || me.userData.fx || !me.visible) return;
    let p: THREE.Object3D | null = me;
    while (p && p !== root) {
      if (!p.visible) return;
      p = p.parent;
    }
    const mat = me.material as WMat;
    const key = mat.userData.key ?? 'x';
    const g = me.geometry.clone();
    for (const k of Object.keys(g.attributes)) if (key === '@view' && !['position', 'normal', 'uv'].includes(k)) g.deleteAttribute(k);
    if (mat.userData.own && key !== '@view') {
      const col = g.attributes.color, k = mat.color;
      for (let i = 0; i < col.count; i++) col.setXYZ(i, col.getX(i) * k.r, col.getY(i) * k.g, col.getZ(i) * k.b);
    }
    M.multiplyMatrices(inv, me.matrixWorld);
    if (M.determinant() < 0 && g.index) {
      const ix = g.index.array as Uint32Array;
      for (let i = 0; i < ix.length; i += 3) {
        const t = ix[i];
        ix[i] = ix[i + 1];
        ix[i + 1] = t;
      }
    }
    g.applyMatrix4(M);
    if (!by.has(key)) by.set(key, { m: key === '@view' ? mat : getMat(key), l: [] });
    by.get(key)!.l.push(g);
  });
  const out = new THREE.Group();
  for (const { m, l } of by.values()) {
    const g = mergeGeometries(l, false);
    l.forEach((x) => x.dispose());
    if (!g) continue;
    const me = new THREE.Mesh(g, m);
    me.castShadow = me.receiveShadow = true;
    out.add(me);
  }
  return out;
}

export function disposeTree(root: THREE.Object3D) {
  root.traverse((o) => {
    const m = o as THREE.Mesh;
    if (m.isMesh) {
      m.geometry.dispose();
      const mt = m.material as WMat;
      if (mt.userData?.own) mt.dispose();
    }
  });
}
