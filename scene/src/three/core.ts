import * as THREE from 'three';
import { Geo, WMat, sprite } from './geo';
import { play, Snd } from './sound';

/* ---------------- animation ---------------- */
export const ease = {
  io: (k: number) => (k < 0.5 ? 4 * k * k * k : 1 - Math.pow(-2 * k + 2, 3) / 2),
  out: (k: number) => 1 - Math.pow(1 - k, 3),
  back: (k: number) => 1 + 2.2 * Math.pow(k - 1, 3) + 1.2 * Math.pow(k - 1, 2),
  lin: (k: number) => k,
};
type A = { t: number; d: number; f: (k: number) => void; e: (k: number) => number; done?: () => void; key?: unknown };
const anims: A[] = [];
/** run f(0..1) for d seconds; a key replaces the running animation with the same key */
export function anim(d: number, f: (k: number) => void, e = ease.io, done?: () => void, key?: unknown, delay = 0) {
  if (key !== undefined) {
    const i = anims.findIndex((a) => a.key === key);
    if (i >= 0) anims.splice(i, 1);
  }
  anims.push({ t: -delay, d, f, e, done, key });
}
export function stepAnims(dt: number) {
  for (const a of [...anims]) {
    a.t += dt;
    if (a.t < 0) continue;
    const k = Math.min(a.t / a.d, 1);
    a.f(a.e(k));
    if (k >= 1) {
      const i = anims.indexOf(a);
      if (i >= 0) anims.splice(i, 1);
      a.done?.();
    }
  }
}
export const busyAnims = () => anims.length > 0;
export const wait = (s: number, f: () => void) => anim(s, () => {}, ease.lin, f);
export const calm = typeof matchMedia !== 'undefined' && matchMedia('(prefers-reduced-motion: reduce)').matches;

/* ---------------- particles ---------------- */
type P = { s: THREE.Sprite; v: THREE.Vector3; t: number; d: number; g: number; spin: number; size: number; sway: number; o: number; grow: number };
export const fxRoot = new THREE.Group();
const live: P[] = [];
const pools = new Map<string, THREE.Sprite[]>();
export type FxOpt = { n?: number; spread?: number; up?: number; g?: number; d?: number; size?: number; out?: number; sway?: number; op?: number; grow?: number };
export function spawn(kind: string, at: THREE.Vector3, o: FxOpt = {}) {
  const n = calm ? Math.min(2, o.n ?? 6) : o.n ?? 6;
  for (let i = 0; i < n; i++) {
    if (live.length > 130) return;
    const pool = pools.get(kind) ?? [];
    pools.set(kind, pool);
    const s = pool.pop() ?? sprite(kind, 1);
    s.userData.kind = kind;
    const sp = o.spread ?? 0.25;
    s.position.set(at.x + (Math.random() - 0.5) * sp, at.y + (Math.random() - 0.5) * sp * 0.5, at.z + (Math.random() - 0.5) * sp);
    const a = Math.random() * 6.28, q = (o.out ?? 0.5) * (0.4 + Math.random() * 0.8);
    fxRoot.add(s);
    live.push({
      s,
      v: new THREE.Vector3(Math.cos(a) * q, (o.up ?? 1) * (0.7 + Math.random() * 0.6), Math.sin(a) * q),
      t: -Math.random() * 0.18,
      d: (o.d ?? 1.5) * (0.8 + Math.random() * 0.4),
      g: o.g ?? -0.3,
      spin: (Math.random() - 0.5) * 2,
      size: (o.size ?? 0.2) * (0.75 + Math.random() * 0.5),
      sway: o.sway ?? 0.2,
      o: o.op ?? 1,
      grow: o.grow ?? 0,
    });
    s.visible = false;
  }
}
export function stepFx(dt: number) {
  for (let i = live.length - 1; i >= 0; i--) {
    const p = live[i];
    p.t += dt;
    if (p.t < 0) continue;
    const k = p.t / p.d;
    if (k >= 1) {
      fxRoot.remove(p.s);
      pools.get(p.s.userData.kind)!.push(p.s);
      live.splice(i, 1);
      continue;
    }
    p.s.visible = true;
    p.v.y += p.g * dt;
    p.v.multiplyScalar(1 - dt * 0.9);
    p.s.position.addScaledVector(p.v, dt);
    p.s.position.x += Math.sin(p.t * 4 + p.spin * 9) * p.sway * dt;
    (p.s.material as THREE.SpriteMaterial).rotation = Math.sin(p.t * 3 + p.spin * 5) * 0.35;
    (p.s.material as THREE.SpriteMaterial).opacity = p.o * Math.min(1, (1 - k) * 2.2);
    p.s.scale.setScalar(p.size * (Math.min(1, k * 7) + p.grow * k));
  }
}
export function clearFx() {
  for (const p of live) {
    fxRoot.remove(p.s);
    pools.get(p.s.userData.kind)!.push(p.s);
  }
  live.length = 0;
}

/* ---------------- interactive item ---------------- */
export type Lamp = { at: THREE.Object3D; power: number; on: number; color: string };
const tmp = new THREE.Vector3();

export class Item {
  root = new THREE.Group();
  g = new THREE.Group();
  lamp?: Lamp;
  seen = false;
  ticks: ((t: number, dt: number) => void)[] = [];
  /** returns an optional line to show in the bubble */
  act: () => string | void = () => this.hop();
  constructor(public name: string, public snd: Snd = 'pop', public note = '') {
    this.root.add(this.g);
    this.root.userData.item = this;
  }
  add(o: Geo | THREE.Object3D, x = 0, y = 0, z = 0, own?: WMat) {
    const m = o instanceof Geo ? o.build(own) : o;
    m.position.set(x, y, z);
    this.g.add(m);
    return m;
  }
  at(x: number, y: number, z: number, ry = 0, s = 1) {
    this.root.position.set(x, y, z);
    this.root.rotation.y = ry;
    this.root.scale.setScalar(s);
    return this;
  }
  on(f: () => string | void) {
    this.act = f;
    return this;
  }
  tick(f: (t: number, dt: number) => void) {
    this.ticks.push(f);
    return this;
  }
  /** squash, jump, settle */
  hop(a = 0.16, o: THREE.Object3D = this.g) {
    const y0 = o.userData.y0 ?? (o.userData.y0 = o.position.y);
    anim(0.62, (k) => {
      const j = Math.sin(Math.min(k / 0.7, 1) * Math.PI);
      const sq = k < 0.12 ? -k * 1.2 : Math.sin((k - 0.12) * 11) * 0.09 * (1 - k);
      o.position.y = y0 + j * a;
      o.scale.set(1 - sq * 0.6, 1 + sq, 1 - sq * 0.6);
    }, ease.lin, () => {
      o.scale.set(1, 1, 1);
      o.position.y = y0;
    }, o);
  }
  /** decaying swing around an axis */
  swing(o: THREE.Object3D, axis: 'x' | 'y' | 'z', amp = 0.3, d = 1.6, f = 3) {
    const r0 = o.userData['r' + axis] ?? (o.userData['r' + axis] = o.rotation[axis]);
    anim(d, (k) => (o.rotation[axis] = r0 + Math.sin(k * Math.PI * 2 * f) * amp * (1 - k) * (1 - k)), ease.lin, () => (o.rotation[axis] = r0), o.uuid + axis);
  }
  spin(o: THREE.Object3D, axis: 'x' | 'y' | 'z', turns = 1, d = 1) {
    const r0 = o.userData['r' + axis] ?? (o.userData['r' + axis] = o.rotation[axis]);
    anim(d, (k) => (o.rotation[axis] = r0 + k * Math.PI * 2 * turns), ease.io, () => (o.rotation[axis] = r0), o.uuid + axis);
  }
  fx(kind: string, y = 0.5, o?: FxOpt) {
    this.root.updateWorldMatrix(true, false);
    spawn(kind, this.g.localToWorld(tmp.set(0, y, 0)), o);
  }
  fxAt(kind: string, ob: THREE.Object3D, o?: FxOpt) {
    spawn(kind, ob.getWorldPosition(tmp), o);
  }
  fire() {
    play(this.snd);
    this.seen = true;
    return this.act() || undefined;
  }
}

/* ---------------- shared world state ---------------- */
type Env = {
  night: number;
  setNight: (n: boolean) => void;
  isNight: () => boolean;
};
export const env: Env = { night: 0, setNight: () => {}, isNight: () => false };
