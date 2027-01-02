import * as THREE from 'three';
import { Geo, geo, disposeTree, newPart } from './geo';
import { Item, anim, calm, ease } from './core';
import { dressKey, shade } from './textures';
import type { Look } from '../data/countries';
import { play } from './sound';

type V3 = [number, number, number];
type Prof = [number, number][];
const HEAD = { y: 0.25, z: 0, a: [0.195, 0.232, 0.2] as V3 };
/** smoothstep that also works with reversed edges */
const ss = (x: number, a: number, b: number) => {
  const t = Math.min(1, Math.max(0, (x - a) / (b - a)));
  return t * t * (3 - 2 * t);
};
const lerp = THREE.MathUtils.lerp;
const clamp = THREE.MathUtils.clamp;
const ZS = 0.76;
const NECK = 1.16;
const L1 = 0.25, L2 = 0.24;
const DOWN = new THREE.Vector3(0, -1, 0);

const MAN: Prof = [[0.27, 0.07], [0.285, 0.1], [0.262, 0.35], [0.24, 0.6], [0.234, 0.8], [0.24, 0.95], [0.224, 1.06], [0.165, 1.135], [0.07, 1.18]];
const WOMAN: Prof = [[0.33, 0.045], [0.338, 0.08], [0.288, 0.35], [0.228, 0.65], [0.194, 0.82], [0.206, 0.95], [0.2, 1.05], [0.15, 1.125], [0.07, 1.17]];
const grow = (p: Prof, d: number, lo = -1, hi = 9): Prof => p.filter((q) => q[1] >= lo && q[1] <= hi).map((q) => [q[0] + d, q[1]]);

type Arm = { u: THREE.Group; f: THREE.Group; side: number; cur: THREE.Vector3; goal: THREE.Vector3 };
type PoseName = 'clasp' | 'heart' | 'wave' | 'namaste' | 'open' | 'down' | 'lap' | 'bow';

export class Person extends Item {
  body = new THREE.Group();
  head = new THREE.Group();
  feet = [new THREE.Group(), new THREE.Group()];
  arms: Arm[];
  seat = 0;
  eyes = false;
  idle: PoseName = 'clasp';
  hold = 0;
  waving = false;
  walk: { x: number; z: number } | null = null;
  home = 0;
  seed = Math.random() * 9;
  greet: () => string | void = () => {};
  look!: Look;

  constructor(name: string, look: Look, opt: { seat?: number; eyes?: boolean } = {}) {
    super(name, 'pluck');
    this.seat = opt.seat ?? 0;
    this.eyes = !!opt.eyes;
    if (this.seat) this.idle = 'lap';
    this.arms = [1, -1].map((side) => ({ u: new THREE.Group(), f: new THREE.Group(), side, cur: new THREE.Vector3(), goal: new THREE.Vector3() }));
    this.g.add(this.body, ...this.feet);
    this.body.add(this.head, ...this.arms.flatMap((a) => [a.u, a.f]));
    this.head.position.y = NECK;
    if (this.seat) this.body.position.y = this.seat - 0.5;
    this.setLook(look);
    this.pose(this.idle, 0);
    this.arms.forEach((a) => a.cur.copy(a.goal));
    this.solve();
    this.tick((t, dt) => this.update(t, dt));
    this.on(() => {
      if (!this.walk) this.hop(0.07);
      return this.greet();
    });
  }

  setLook(l: Look) {
    this.look = l;
    for (const g of [this.head, ...this.feet, ...this.arms.flatMap((a) => [a.u, a.f])]) {
      disposeTree(g);
      g.clear();
    }
    for (const c of [...this.body.children]) if (c.userData.torso) {
      disposeTree(c);
      this.body.remove(c);
    }
    const torso = this.buildTorso(l);
    torso.userData.torso = true;
    this.body.add(torso);
    this.head.add(buildHead(l, this.eyes));
    this.buildArms(l);
    this.buildFeet(l);
  }

  private buildTorso(l: Look) {
    const g = geo();
    const P = l.g === 'm' ? MAN : WOMAN;
    const s: V3 = [1, 1, ZS];
    const e = l.emb ?? {};
    const sit = this.seat > 0;
    const full = l.robe === 'thobe' || l.robe === 'dress';
    const cut = sit ? 0.45 : l.robe === 'skirt' ? 0.78 : l.robe === 'izar' ? 0.66 : 0.6;
    const key = (o: Parameters<typeof dressKey>[0]) => dressKey(o);
    if (full && !sit) g.lathe('#fff', P, 0, 0, 0, { s, tex: key({ c: l.c, c2: l.c2, ...e }), seg: 24 });
    else {
      const { hem: _h, hem2: _h2, sides: _s, ...top } = e;
      void _h, _h2, _s;
      const prof: Prof = [[(P === MAN ? 0.246 : 0.235), cut], ...P.filter((p) => p[1] > cut + 0.02)];
      g.lathe('#fff', prof, 0, 0, 0, { s, tex: key({ c: l.c, ...top }), seg: 24 });
    }
    if (sit) {
      const r = P === MAN ? 0.158 : 0.17;
      const y = 0.5;
      const fl = -(this.seat - 0.5) + 0.1;
      g.tube(l.c, [[0, y + 0.06, -0.08], [0, y + 0.08, 0.14], [0, y + 0.03, 0.34], [0, y - 0.14, 0.42], [0, fl + 0.02, 0.43]], [r, r, r * 0.95, r * 0.95, r * 1.15], { seg: 14 }, 1.42, 18);
      if (e.hem) g.tube(e.hem, [[0, fl + 0.1, 0.43], [0, fl + 0.03, 0.43], [0, fl, 0.43]], r * 1.17, { seg: 14 }, 1.42, 4);
    }
    if (l.robe === 'skirt') g.lathe('#fff', [[0.365, 0.07], [0.372, 0.1], [0.34, 0.35], [0.27, 0.62], [0.215, 0.8], [0.2, 0.84]], 0, 0, 0, { s: [1, 1, 0.82], tex: key({ c: l.c2!, hem: e.hem, hem2: e.hem2 }), seg: 26 });
    if (l.robe === 'izar') g.lathe('#fff', [[0.255, 0.16], [0.262, 0.2], [0.258, 0.5], [0.25, 0.72]], 0, 0, 0, { s: [1, 1, ZS + 0.02], tex: key({ c: l.c2!, hem: e.hem, hem2: e.hem2 }), seg: 24 });
    if (l.robe === 'sirwal') {
      const p = newPart();
      for (const x of [-0.105, 0.105]) g.lathe(l.c2!, [[0.065, 0.15], [0.12, 0.2], [0.165, 0.34], [0.158, 0.52], [0.13, 0.68]], x, 0, 0, { s: [1, 1, 0.95], part: p, top: shade(l.c2!, 0.08) });
    }
    if (l.robe === 'trousers') {
      for (const x of [-0.1, 0.1]) g.cyl(l.c2!, 0.118, 0.088, 0.6, x, 0.07, 0, {});
      g.cyl(shade(l.c2!, -0.15), 0.094, 0.094, 0.05, -0.1, 0.06, 0).cyl(shade(l.c2!, -0.15), 0.094, 0.094, 0.05, 0.1, 0.06, 0);
    }
    // layers worn on top
    const o = l.over;
    if (o) {
      const long = o.k === 'coat';
      const gap = o.k === 'cape' ? 0.42 : o.k === 'jacket' ? 0.24 : 0.36;
      let prof: Prof;
      if (o.k === 'cape') prof = [[0.35, 0.36], [0.335, 0.55], [0.3, 0.8], [0.285, 0.98], [0.245, 1.09], [0.13, 1.19]];
      else prof = grow(P, 0.018, long ? (l.g === 'f' ? 0 : 0.3) : o.k === 'vest' ? 0.63 : 0.5);
      if (o.k !== 'cape' && !long) prof.unshift([0.262, o.k === 'vest' ? 0.64 : 0.5]);
      if (sit) prof = prof.filter((q) => q[1] > 0.5);
      g.lathe(o.c, prof, 0, 0, 0, { s: [1, 1, ZS + 0.04], seg: 24 }, gap);
      if (o.trim) for (const k of [-1, 1]) {
        const line = prof.map(([r, y]) => [k * (r + 0.004) * Math.sin(gap), y, (r + 0.004) * Math.cos(gap) * (ZS + 0.04)] as V3);
        g.tube(o.trim, line, 0.0125, { seg: 5 });
      }
      if (o.trim && o.k !== 'cape') {
        const [r, y] = prof[0];
        g.raw(new THREE.TorusGeometry(r + 0.003, 0.0115, 5, 26, Math.PI * 2 - gap * 2), o.trim, 0, y, 0, { r: [Math.PI / 2, 0, 0], s: [1, ZS + 0.04, 1] });
      }
    }
    if (l.hood) g.tor(l.c, 0.15, 0.05, 0, 1.12, -0.06, { r: [1.15, 0, 0], s: [1, 1, 1] });
    if (l.sash) {
      const y = l.g === 'f' ? 0.8 : 0.7, r = (l.g === 'f' ? 0.204 : 0.25) + (l.over?.k === 'coat' ? 0.016 : 0);
      g.cyl(l.sash, r, r + 0.004, l.robe === 'trousers' ? 0.05 : 0.085, 0, l.robe === 'trousers' ? 0.64 : y, 0, { s: [1, 1, ZS + 0.04], seg: 22 });
      if (l.g === 'm' && l.robe !== 'trousers') g.ribbon(l.sash, [[0.13, y + 0.03, 0.2], [0.15, y - 0.1, 0.225], [0.155, y - 0.26, 0.215]], [0.06, 0.09]);
      if (l.robe === 'skirt' && l.extra === 'bow') g.ribbon(l.sash, [[0.05, 1.0, 0.165], [0.08, 0.8, 0.21], [0.07, 0.5, 0.29]], [0.05, 0.07]).ribbon(l.sash, [[0.02, 1.0, 0.168], [-0.02, 0.84, 0.205], [-0.01, 0.66, 0.245]], [0.04, 0.06]);
    }
    if (l.obi) g.cyl('#fff', 0.212, 0.212, 0.17, 0, 0.75, 0, { s: [1, 1, ZS + 0.05], tex: `fab:floral:${l.obi}:#d98f86:#fff3e2`, seg: 22 }).cyl('#d98f6a', 0.217, 0.217, 0.03, 0, 0.82, 0, { s: [1, 1, ZS + 0.05], seg: 22 }).rbox(l.obi, 0.2, 0.17, 0.07, 0, 0.75, -0.2);
    if (l.shawl) g.ribbon('#fff', [[0.16, 0.72, -0.21], [0.17, 1.0, -0.19], [0.165, 1.135, -0.02], [0.17, 1.03, 0.185], [0.185, 0.8, 0.225], [0.19, 0.5, 0.235]], 0.13, [1, 0.15, 0], { tex: `fab:stripe:${l.shawl}:${shade(l.shawl, 0.45)}:${shade(l.shawl, -0.25)}` });
    if (l.drape) g.ribbon(l.drape, [[0.16, 1.1, -0.14], [0.15, 1.14, 0.03], [0.05, 1.0, 0.195], [-0.1, 0.84, 0.205], [-0.235, 0.68, 0.06], [-0.27, 0.5, -0.05], [-0.28, 0.24, -0.02]], [0.18, 0.24], [0.55, 0.8, 0.1]).tube('#c9862a', [[0.07, 1.06, 0.18], [-0.08, 0.9, 0.215], [-0.215, 0.74, 0.1]], 0.008, { seg: 5 });
    if (l.head === 'hijab') {
      const tx = this.scarfTex(l);
      const c = tx ? '#fff' : l.headC;
      const pt = newPart();
      g.lathe(c, [[0.235, 0.96], [0.25, 1.01], [0.232, 1.09], [0.18, 1.155], [0.14, 1.2], [0.15, 1.26]], 0, 0, 0, { s: [1, 1, 0.86], tex: tx, part: pt, seg: 22, rep: [6, 1.2] });
      g.tor(c, 0.15, 0.042, 0, 1.19, 0.012, { r: [Math.PI / 2 + 0.16, 0.1, 0], s: [1, 0.95, 1], tex: tx, seg: 22, rep: [5, 1] });
      g.tor(shade(l.headC, tx ? 0 : -0.06), 0.168, 0.036, 0, 1.14, 0.012, { r: [Math.PI / 2 + 0.1, -0.12, 0], s: [1, 0.95, 1], seg: 22 });
      if (l.over?.k !== 'cape' && !l.drape) g.ribbon(c, [[0.06, 1.14, 0.18], [0.085, 1.02, 0.222], [0.095, 0.9, 0.215]], [0.1, 0.14], [1, 0.1, 0], { tex: tx });
    } else {
      // collar
      g.tor(shade(l.c, -0.12), 0.082, 0.014, 0, 1.165, 0.005, { r: [Math.PI / 2 + 0.12, 0, 0] });
      g.cyl(l.skin, 0.062, 0.07, 0.12, 0, 1.14, 0);
    }
    return g.build();
  }

  private scarfTex(l: Look) {
    if (!l.headPat || l.headPat === 'plain' || l.headPat === 'lace' || l.headPat === 'check') return undefined;
    return `scarf:${l.headPat}:${l.headC}`;
  }

  private buildArms(l: Look) {
    const o = l.over;
    const slv = o && (o.k === 'jacket' || o.k === 'coat') ? o.c : l.c;
    const trim = o?.trim && o.k !== 'vest' && o.k !== 'cape' ? o.trim : l.emb?.chest ?? l.emb?.hem ?? l.emb?.band ?? shade(slv, -0.16);
    const wide = l.g === 'f' || ['coat', 'jacket'].includes(o?.k ?? '') || l.robe === 'thobe' ? 0.088 : 0.07;
    const roll = l.robe === 'trousers';
    for (const a of this.arms) {
      const p = newPart();
      const u = geo().tube(slv, [[0, 0.02, 0], [0, -0.12, 0], [0, -L1, 0]], [0.088, 0.085, 0.076], { part: p, seg: 10 }, 1, 4).sph(slv, 0.089, 0, 0.01, 0, { part: p, seg: 12 }).sph(slv, 0.076, 0, -L1, 0, { part: p, seg: 10 });
      const f = geo().tube(roll ? l.skin : slv, [[0, 0, 0], [0, -L2 * 0.5, 0], [0, -L2 * 0.86, 0]], roll ? [0.05, 0.045, 0.04] : [0.076, 0.078, wide], { part: roll ? undefined : p, seg: 10 }, 1, 4);
      if (!roll) f.cyl(trim, wide + 0.004, wide + 0.006, 0.026, 0, -L2 * 0.88, 0, { seg: 12 });
      else f.cyl(shade(slv, -0.08), 0.066, 0.066, 0.05, 0, -0.05, 0, { seg: 12 });
      f.sph(l.skin, 0.05, 0, -L2 - 0.015, 0, { s: [0.95, 1.15, 0.72], seg: 10 });
      f.tube(l.skin, [[-0.02 * a.side, -L2 + 0.01, 0.03], [-0.045 * a.side, -L2 - 0.02, 0.04]], [0.018, 0.014], { seg: 6 });
      a.u.add(u.build());
      a.f.add(f.build());
    }
  }

  private buildFeet(l: Look) {
    this.feet.forEach((g, i) => {
      const x = i ? -0.1 : 0.1;
      const q = geo();
      const c = l.shoeC;
      if (l.shoe === 'sandal') {
        q.rbox(c, 0.115, 0.03, 0.25, 0, 0, 0.05, { round: 0.014 }).sph(l.skin, 0.05, 0, 0.052, 0.07, { s: [0.95, 0.6, 1.9] });
        q.tube(c, [[-0.055, 0.03, 0.08], [0, 0.092, 0.08], [0.055, 0.03, 0.08]], 0.014, { seg: 6 }).tube(c, [[-0.05, 0.03, 0.02], [0, 0.1, 0.01], [0.05, 0.03, 0.02]], 0.012, { seg: 6 });
      } else if (l.shoe === 'geta') {
        q.rbox(c, 0.115, 0.022, 0.25, 0, 0.045, 0.05, { round: 0.01 }).box(shade(c, -0.15), 0.1, 0.045, 0.025, 0, 0, 0).box(shade(c, -0.15), 0.1, 0.045, 0.025, 0, 0, 0.11);
        q.sph('#fbf6ec', 0.05, 0, 0.09, 0.06, { s: [0.95, 0.62, 1.8] }).tube('#b23a35', [[-0.045, 0.075, 0.05], [0, 0.125, 0.1], [0.045, 0.075, 0.05]], 0.009, { seg: 5 });
      } else if (l.shoe === 'babouche') {
        q.sph(c, 0.058, 0, 0.04, 0.05, { s: [0.95, 0.68, 2] }).cyl(c, 0.004, 0.034, 0.09, 0, 0.045, 0.145, { r: [0.95, 0, 0], seg: 8 });
      } else q.sph(c, 0.06, 0, 0.042, 0.05, { s: [0.98, 0.72, 1.95] }).box(shade(c, -0.3), 0.1, 0.012, 0.2, 0, 0, 0.05);
      if (l.robe !== 'trousers') q.cyl(l.shoe === 'sandal' ? l.skin : '#f6eeda', 0.042, 0.04, 0.14, 0, 0.05, 0.005, { seg: 8 });
      const m = q.build();
      g.add(m);
      g.position.set(x, 0, this.seat ? 0.5 : 0.02);
    });
  }

  pose(n: PoseName, hold = 2) {
    const [L, R] = this.arms;
    const b = 0;
    const set = (l: V3, r: V3) => {
      L.goal.set(...l);
      R.goal.set(...r);
    };
    this.waving = n === 'wave';
    if (n === 'clasp') set([0.055, 0.8, 0.25], [-0.055, 0.785, 0.262]);
    else if (n === 'heart') set([0.055, 0.76, 0.25], [0.03, 1.0, 0.235]);
    else if (n === 'wave') set([0.24, 0.66, 0.1], [-0.4, 1.36, 0.14]);
    else if (n === 'namaste') set([0.045, 1.0, 0.25], [-0.045, 1.0, 0.25]);
    else if (n === 'open') set([0.4, 0.98, 0.24], [-0.4, 0.98, 0.24]);
    else if (n === 'down') set([0.27, 0.64, 0.06], [-0.27, 0.64, 0.06]);
    else if (n === 'lap') set([0.1, 0.72 + b, 0.3], [-0.1, 0.72 + b, 0.3]);
    else if (n === 'bow') {
      set([0.06, 0.74, 0.25], [-0.06, 0.73, 0.26]);
      anim(1.7, (k) => {
        const q = Math.sin(Math.min(1, k * 1.2) * Math.PI);
        this.head.rotation.x = q * 0.45;
        this.body.rotation.x = q * 0.24;
      }, ease.lin, () => (this.head.rotation.x = this.body.rotation.x = 0), this.body);
    }
    this.hold = hold;
  }

  walkTo(x: number, z: number) {
    if (this.seat) return;
    this.walk = { x, z };
    this.pose('down', 99);
  }

  private solve() {
    for (const a of this.arms) {
      const S = A.set(a.side * 0.198, 1.05, 0);
      const d = B.copy(a.cur).sub(S);
      const len = clamp(d.length(), 0.06, L1 + L2 - 0.004);
      d.normalize();
      const q = (L1 * L1 - L2 * L2 + len * len) / (2 * len);
      const h = Math.sqrt(Math.max(0, L1 * L1 - q * q));
      const pole = D.set(a.side, -0.75, -0.45);
      pole.addScaledVector(d, -pole.dot(d)).normalize();
      const el = F.copy(S).addScaledVector(d, q).addScaledVector(pole, h);
      a.u.position.copy(S);
      a.u.quaternion.setFromUnitVectors(DOWN, H.copy(el).sub(S).normalize());
      a.f.position.copy(el);
      a.f.quaternion.setFromUnitVectors(DOWN, H.copy(S).addScaledVector(d, len).sub(el).normalize());
    }
  }

  private update(t: number, dt: number) {
    const k = 1 - Math.exp(-dt * 8);
    const s = this.seed;
    const amp = calm ? 0 : 1;
    if (this.hold > 0) {
      this.hold -= dt;
      if (this.hold <= 0) this.pose(this.idle, 0);
    }
    for (const a of this.arms) {
      H.copy(a.goal);
      if (this.waving && a.side < 0) H.x += Math.sin(t * 9) * 0.09;
      if (this.walk) H.z += Math.sin(t * 8 + (a.side > 0 ? 0 : Math.PI)) * 0.14;
      a.cur.lerp(H, k);
    }
    this.solve();
    const br = Math.sin(t * 1.7 + s) * amp;
    this.body.scale.set(1 + br * 0.006, 1 + br * 0.006, 1 + br * 0.012);
    this.head.rotation.z = Math.sin(t * 0.8 + s) * 0.045 * amp;
    this.head.rotation.y = Math.sin(t * 0.47 + s * 2) * 0.13 * amp;
    if (this.seat) return;
    const [l, r] = this.feet;
    if (this.walk) {
      const p = this.root.position, dx = this.walk.x - p.x, dz = this.walk.z - p.z;
      const dist = Math.hypot(dx, dz), st = Math.min(dist, dt * 1.25);
      const ph = t * 8;
      if (Math.sin(ph) * Math.sin(ph - dt * 8) < 0) play('step');
      l.position.z = 0.02 + Math.sin(ph) * 0.13;
      r.position.z = 0.02 - Math.sin(ph) * 0.13;
      l.position.y = Math.max(0, Math.cos(ph)) * 0.05;
      r.position.y = Math.max(0, -Math.cos(ph)) * 0.05;
      this.body.position.y = Math.abs(Math.sin(ph)) * 0.025;
      this.body.rotation.z = Math.sin(ph) * 0.03;
      if (dist < 0.03) {
        this.walk = null;
        this.pose(this.idle, 0);
        l.position.set(0.1, 0, 0.02);
        r.position.set(-0.1, 0, 0.02);
        this.body.position.y = this.body.rotation.z = 0;
      } else {
        p.x += (dx / dist) * st;
        p.z += (dz / dist) * st;
        this.turn(Math.atan2(dx, dz), dt * 9);
      }
    } else this.turn(this.home, dt * 4);
  }

  private turn(to: number, k: number) {
    let d = (to - this.root.rotation.y) % (Math.PI * 2);
    if (d > Math.PI) d -= Math.PI * 2;
    if (d < -Math.PI) d += Math.PI * 2;
    this.root.rotation.y += d * Math.min(1, k);
  }
}

const A = new THREE.Vector3(), B = new THREE.Vector3(), D = new THREE.Vector3(), F = new THREE.Vector3(), H = new THREE.Vector3();

/* ------------------------------------------------------------------ */
function surf(x: number, y: number, lift = 0.004) {
  const { a } = HEAD;
  return a[2] * Math.sqrt(Math.max(0, 1 - (x / a[0]) ** 2 - (y / a[1]) ** 2)) + lift;
}

function buildHead(l: Look, eyes: boolean) {
  const g = new Geo();
  const sk = newPart();
  const f = l.g === 'f';
  g.sph(l.skin, 1, 0, HEAD.y, 0, { s: HEAD.a, part: sk, seg: 26 });
  const cheek = l.skin < '#a' ? '#a8503c' : '#ec9a86';
  for (const x of [-0.098, 0.098]) g.blush(cheek, l.skin, 0.062, 0.042, [x, -0.04], HEAD, sk);
  const hair = l.hair ?? '#33261f';
  if (!f) {
    for (const x of [-1, 1]) g.sph(l.skin, 0.042, x * 0.197, HEAD.y - 0.015, 0.0, { s: [0.55, 1.1, 0.9], seg: 10 }).sph(shade(l.skin, -0.18), 0.022, x * 0.213, HEAD.y - 0.015, 0.012, { s: [0.5, 1.1, 0.8], seg: 8 });
    const curly = l.head === 'none' && hair === '#744b2c';
    if (l.head !== 'shemagh')
      g.shell(hair, HEAD, (a, y) => {
        const y0 = a < 0.85 ? 0.5 + Math.sin(a * 5) * 0.03 : a < 1.25 ? lerp(0.5, 0, (a - 0.85) / 0.4) : a < 1.75 ? -0.02 : lerp(0, -0.5, clamp((a - 1.75) / 0.3, 0, 1));
        const k = ss(y, y0 - 0.04, y0 + 0.06);
        const bump = curly ? Math.sin(a * 13) * Math.sin(y * 15) * 0.05 + 0.05 : l.head === 'none' ? 0.03 + Math.max(0, y) * 0.05 : 0;
        return lerp(0.92, 1.05 + bump, k);
      });
    const bc = l.beardC ?? hair;
    const b = l.beard ?? 'none';
    if (b === 'full' || b === 'stubble')
      g.shell(b === 'stubble' ? '#' + new THREE.Color(bc).lerp(new THREE.Color(l.skin), 0.78).getHexString() : bc, HEAD, (a, y) => {
        const top = a < 0.4 ? -0.36 : -0.36 + (a - 0.4) * 0.5;
        const k = ss(y, top + 0.05, top - 0.05) * ss(a, 1.66, 1.52);
        return lerp(0.92, b === 'full' ? 1.085 : 1.008, k);
      }, b === 'stubble' ? { part: sk } : {});
    if (b === 'goatee') g.shell(bc, HEAD, (a, y) => lerp(0.92, 1.09, ss(a, 0.46, 0.34) * ss(y, -0.46, -0.56)));
    if (l.stache) {
      const big = l.beard === 'none' ? 1.15 : 1;
      for (const s of [-1, 1]) g.tube(bc, [[0, -0.073, surf(0, -0.073, 0.002)], [s * 0.032 * big, -0.07, surf(0.032, -0.07, 0.004)], [s * 0.064 * big, -0.084, surf(0.064, -0.084, 0.002)], [s * 0.088 * big, -0.07, surf(0.088, -0.07, 0.001)]].map(([x, y, z]) => [x, y + HEAD.y, z] as V3), [0.014, 0.019, 0.014, 0.004], { seg: 7, part: sk + 0.02 }, 1, 10);
    } else if (!eyes) g.tube(shade(l.skin, -0.3), [[-0.02, HEAD.y - 0.085, surf(0.02, -0.085)], [0, HEAD.y - 0.089, surf(0, -0.089)], [0.02, HEAD.y - 0.085, surf(0.02, -0.085)]], 0.004, { seg: 5 });
  }
  if (eyes) {
    const ink = '#3c261b';
    for (const s of [-1, 1]) {
      g.tube(ink, [[s * 0.045, 0.012, 0], [s * 0.068, 0.002, 0], [s * 0.094, 0.012, 0]].map(([x, y]) => [x, HEAD.y + y, surf(x, y)] as V3), 0.0052, { seg: 5 });
      if (!f) g.tube(ink, [[s * 0.04, 0.055, 0], [s * 0.07, 0.064, 0], [s * 0.1, 0.054, 0]].map(([x, y]) => [x, HEAD.y + y, surf(x, y)] as V3), [0.007, 0.009, 0.004], { seg: 5 });
    }
    g.tube(shade(l.skin, -0.2), [[0, HEAD.y, surf(0, 0, 0.002)], [0.004, HEAD.y - 0.03, surf(0, -0.03, 0.02)], [-0.004, HEAD.y - 0.044, surf(0, -0.044, 0.006)]], [0.006, 0.013, 0.007], { seg: 6 });
    g.tube(f ? '#a8493f' : '#c98a78', [[-0.032, -0.092, 0], [0, -0.104, 0], [0.032, -0.092, 0]].map(([x, y]) => [x, HEAD.y + y, surf(x, y, f ? 0.003 : 0.018)] as V3), 0.0055, { seg: 5 });
  }
  hat(g, l, sk);
  return g.build();
}

function hat(g: Geo, l: Look, sk: number) {
  const c = l.headC;
  const H0 = HEAD.y + 0.1;
  const k = l.head;
  if (k === 'taqiya') g.lathe('#fff', [[0.192, 0], [0.197, 0.02], [0.188, 0.115], [0.15, 0.146], [0, 0.155]], 0, H0 + 0.005, -0.004, { tex: `lace:${c}:${shade(c, -0.3)}`, seg: 26 });
  else if (k === 'sidara') g.lathe('#fff', [[0.185, 0], [0.19, 0.02], [0.172, 0.11], [0.07, 0.19], [0, 0.2]], 0, H0, -0.004, { tex: `lace:${c}:${shade(c, -0.4)}`, s: [0.97, 1, 1.07], seg: 26 }).tube(shade(c, -0.3), [[0, H0 + 0.1, 0.19], [0, H0 + 0.2, 0.03], [0, H0 + 0.12, -0.18]], 0.008, { seg: 5 });
  else if (k === 'fez') {
    g.lathe(c, [[0.187, 0], [0.191, 0.015], [0.152, 0.2], [0.14, 0.212], [0, 0.214]], 0, H0 + 0.01, -0.004, { top: shade(c, 0.1), seg: 26 });
    g.tube('#2c2422', [[0, H0 + 0.23, 0], [-0.1, H0 + 0.23, 0.06], [-0.172, H0 + 0.17, 0.07], [-0.185, H0 + 0.08, 0.07]], 0.008, { seg: 5 }).cyl('#2c2422', 0.012, 0.024, 0.08, -0.186, H0 - 0.005, 0.07, { seg: 7 });
  } else if (k === 'turban') {
    const tx = l.headPat === 'gold' ? `scarf:gold:${c}:${shade(c, 0.5)}:${shade(c, -0.3)}` : undefined;
    const q = tx ? '#fff' : c;
    const big = tx ? 1 : 1.12;
    g.sph(q, 0.178, 0, H0 + 0.07, -0.01, { s: [1, 0.78, 1], tex: tx, seg: 16 });
    const d = tx ? '#fff' : shade(c, -0.05);
    g.tor(q, 0.16, 0.062 * big, 0, H0 + 0.035, -0.005, { r: [Math.PI / 2, 0.14, 0], tex: tx, seg: 30 });
    g.tor(d, 0.155, 0.058 * big, 0, H0 + 0.09, -0.005, { r: [Math.PI / 2, -0.24, 0], tex: tx, seg: 22 });
    g.tor(q, 0.12, 0.055 * big, 0.01, H0 + 0.15, -0.005, { r: [Math.PI / 2, 0.22, 0], tex: tx, seg: 20 });
  } else if (k === 'shemagh') {
    const tx = l.headPat === 'check' ? `check:${c}` : undefined;
    const q = tx ? '#fff' : c;
    const p = newPart();
    g.shell(q, { y: HEAD.y + 0.01, z: -0.01, a: [0.2, 0.238, 0.21] }, (a, y) => {
      const open = ss(a, 1.12, 0.98) * ss(y, 0.5, 0.42);
      return lerp(1.1, 0.86, open) + Math.sin(a * 9) * 0.008;
    }, { tex: tx, rep: [9, 6], part: p });
    const gl = new THREE.LatheGeometry([[0.315, -0.2], [0.305, -0.1], [0.262, 0.03], [0.232, 0.15], [0.222, 0.28]].map((v) => new THREE.Vector2(v[0], v[1])), 26, 0.98, Math.PI * 2 - 1.96);
    const pos = gl.attributes.position, uv = gl.attributes.uv;
    for (let i = 0; i < pos.count; i++) {
      const a = Math.atan2(pos.getX(i), pos.getZ(i));
      const w = 1 + Math.sin(a * 11) * 0.025;
      pos.setX(i, pos.getX(i) * w);
      pos.setZ(i, pos.getZ(i) * w * 0.9);
      uv.setXY(i, uv.getX(i) * 9, uv.getY(i) * 4);
    }
    gl.computeVertexNormals();
    g.raw(gl, q, 0, 0, 0, { tex: tx, part: p });
    g.ribbon(q, [[0.17, 0.14, 0.13], [0.2, -0.02, 0.19], [0.17, -0.18, 0.25], [0.15, -0.34, 0.265]], [0.12, 0.17], [0.9, 0, -0.35], { tex: tx });
    for (const y of [0.11, 0.142]) g.tor('#2f2a28', 0.203, 0.0165, 0, HEAD.y + y, -0.008, { r: [Math.PI / 2 - 0.07, 0, 0], s: [1, 1.04, 1], seg: 24 });
  } else if (k === 'gat') {
    g.lathe(c, [[0.15, 0], [0.37, -0.02], [0.372, -0.012], [0.16, 0.012]], 0, H0 + 0.06, 0, { seg: 28 });
    g.lathe(c, [[0.158, 0], [0.128, 0.22], [0, 0.225]], 0, H0 + 0.06, 0, { top: '#5a524e', seg: 22 });
    g.cyl('#4a4340', 0.19, 0.192, 0.07, 0, H0, 0, { seg: 22 });
    for (const s of [-1, 1]) g.tube('#3c3431', [[s * 0.19, H0 + 0.04, 0.02], [s * 0.185, 0.14, 0.06], [s * 0.08, 0.0, 0.13], [0, -0.04, 0.16]], 0.007, { seg: 5 });
    g.cyl('#3c3431', 0.008, 0.016, 0.16, 0.01, -0.2, 0.19, { seg: 6 });
  } else if (k === 'hijab') {
    const tx = l.headPat === 'floral' || l.headPat === 'gold' || l.headPat === 'big' ? `scarf:${l.headPat}:${c}` : undefined;
    const q = tx ? '#fff' : c;
    if (l.under) g.shell(l.under, { y: HEAD.y + 0.005, z: 0, a: [0.195, 0.235, 0.2] }, (a, y) => lerp(0.9, 1.06, ss((a / 0.9) ** 2 + ((y - 0.02) / 0.66) ** 2, 0.72, 1.3)));
    g.shell(q, { y: HEAD.y + 0.004, z: -0.012, a: [0.2, 0.24, 0.214] }, (a, y) => {
      const e = ss((a / 1.02) ** 2 + ((y + 0.01) / 0.8) ** 2, 0.72, 1.3);
      return lerp(0.86, 1.14 + Math.sin(a * 6 + y * 3) * 0.012, e);
    }, { tex: tx, rep: [4, 3] });
    if (l.extra === 'coins') for (let i = -4; i <= 4; i++) {
      const a = i * 0.16, y = 0.152 - Math.abs(i) * 0.008;
      g.sph('#f0c95c', 0.0135, Math.sin(a) * 0.17, HEAD.y + y, Math.cos(a) * 0.168 + 0.006, { s: [1, 1.2, 0.5], seg: 8, glow: 0.12 });
    }
    if (l.extra === 'pin') g.cyl('#c9853f', 0.008, 0.008, 0.2, 0.16, HEAD.y + 0.12, 0.08, { r: [0, 0, -0.9], seg: 6 }).sph('#e88f9a', 0.026, 0.235, HEAD.y + 0.17, 0.08, { seg: 8 });
    if (l.extra === 'flowers') for (let i = -3; i <= 3; i++) {
      const a = i * 0.3, y = 0.17 - Math.abs(i) * 0.02;
      g.sph(i % 2 ? '#f6e3c0' : '#eaa39a', 0.02, Math.sin(a) * 0.2, HEAD.y + y, Math.cos(a) * 0.185, { seg: 8 });
    }
    if (l.extra === 'olive') for (let i = 0; i < 5; i++) g.sph(i % 2 ? '#6f8a4a' : '#87a05a', 0.034, 0.17 + i * 0.014, HEAD.y + 0.03 + i * 0.032, 0.11 - i * 0.012, { s: [0.35, 1, 0.5], r: [0, 0, i % 2 ? 0.9 : -0.6], seg: 8 });
    if (l.extra === 'bow') {
      for (const s of [-1, 1]) g.sph(shade(c, -0.1), 0.055, 0.13 + s * 0.04, -0.01 + s * 0.02, 0.17, { s: [0.9, 0.62, 0.5], r: [0, 0, s * 0.6], seg: 10 });
      g.sph(shade(c, -0.2), 0.022, 0.13, -0.01, 0.19, { seg: 8 });
    }
  }
  void sk;
}
