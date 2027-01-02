import * as THREE from 'three';
import { Geo, geo } from './geo';
import { Item, anim, ease, env, calm, wait } from './core';
import { shade } from './textures';
import { play } from './sound';
import { lit, pick, lantern } from './props';
export { chair } from './props';

const PI = Math.PI;
const lerp = THREE.MathUtils.lerp;
type V3 = [number, number, number];

/* ================================================= bedroom and study */
export function bed(w = 1.5, l = 2.1, o: { wood?: string; quilt?: string; throwT?: string; pillow?: string } = {}) {
  const { wood = '#a8703f', quilt = 'fab:diamond:#f5e6c9:#e8b58c:#f0cfa2', throwT = 'fab:sadu:#d98a66:#f6e6c8:#a8b6b8', pillow = 'fab:diamond:#f8eed8:#e9b690:#f2d6ae' } = o;
  const it = new Item('السرير', 'cloth');
  const g = geo();
  g.rbox(wood, w, 0.2, l, 0, 0.2, 0, { round: 0.03 });
  for (const x of [-1, 1]) for (const z of [-1, 1]) {
    const h = z < 0 ? 0.98 : 0.6;
    g.rbox(shade(wood, -0.08), 0.1, h, 0.1, x * (w / 2), 0, z * (l / 2), { round: 0.02 }).sph(wood, 0.065, x * (w / 2), h + 0.05, z * (l / 2), { seg: 10 });
  }
  const arch = (h0: number, h1: number) => {
    const s = new THREE.Shape();
    s.moveTo(-w / 2, 0.15);
    s.lineTo(w / 2, 0.15);
    s.lineTo(w / 2, h0);
    s.quadraticCurveTo(w * 0.3, h0 + 0.03, 0, h1);
    s.quadraticCurveTo(-w * 0.3, h0 + 0.03, -w / 2, h0);
    return s;
  };
  g.ext(wood, arch(0.78, 1.08), 0.05, 0, 0, -l / 2 - 0.025).ext(wood, arch(0.44, 0.58), 0.05, 0, 0, l / 2 - 0.025);
  g.rbox('#fbf5e6', w - 0.08, 0.2, l - 0.1, 0, 0.38, 0, { round: 0.07, seg: 3 });
  it.add(g);
  const q = it.add(geo().rbox('#fff', w + 0.04, 0.16, l * 0.64, 0, 0, 0, { tex: quilt, uv: 1.2, round: 0.07, seg: 3 }).rbox('#fff', w + 0.07, 0.17, l * 0.2, 0, 0.01, l * 0.17, { tex: throwT, uv: 1.3, round: 0.07, seg: 3 }), 0, 0.45, l * 0.14);
  const ps = [-1, 1].map((s) => it.add(geo().rbox('#fff', w * 0.43, 0.36, 0.16, 0, 0, 0, { tex: pillow, uv: 1.6, round: 0.075, seg: 3, r: [-0.5, s * 0.1, 0] }), s * w * 0.23, 0.55, -l / 2 + 0.3));
  return it.on(() => {
    it.hop(0.14, q);
    ps.forEach((p, i) => wait(0.1 + i * 0.1, () => it.hop(0.3, p)));
  });
}

export function nightstand(c = '#a8703f') {
  const it = new Item('الكومودينو', 'wood');
  it.add(geo().rbox(c, 0.56, 0.58, 0.46, 0, 0.04, 0, { round: 0.015 }).rbox(shade(c, 0.1), 0.64, 0.05, 0.52, 0, 0.6, 0, { round: 0.015 }));
  const d = [0.1, 0.34].map((y) => it.add(geo().rbox(shade(c, 0.12), 0.46, 0.2, 0.3, 0, 0, 0, { round: 0.012 }).sph('#8a5a36', 0.024, 0, 0.1, 0.165), 0, y, 0.085));
  return it.on(() => drawers(d, 0.24));
}
function drawers(d: THREE.Object3D[], out: number) {
  d.forEach((o, i) => {
    const z0 = (o.userData.z0 ??= o.position.z);
    const op = (o.userData.op = !o.userData.op);
    wait(i * 0.12, () => {
      const a = o.position.z;
      anim(0.5, (k) => (o.position.z = lerp(a, op ? z0 + out * (1 - i * 0.3) : z0, k)), ease.io, undefined, o);
    });
  });
}

export function tableLamp(c = '#c98a48') {
  const it = new Item('الأباجورة', 'click');
  it.add(geo().lathe(c, [[0.07, 0], [0.075, 0.02], [0.03, 0.05], [0.1, 0.14], [0.09, 0.22], [0.025, 0.29], [0.02, 0.36]], 0, 0, 0));
  const sh = geo().lathe('#ffedc2', [[0.2, 0], [0.13, 0.25]], 0, 0.32, 0, { glow: 0.9, seg: 20 });
  for (const [r, y] of [[0.2, 0.32], [0.13, 0.57]]) sh.raw(new THREE.TorusGeometry(r, 0.008, 5, 22), '#c98a48', 0, y, 0, { r: [PI / 2, 0, 0] });
  const l = lit(it, sh, [0, 0.45, 0], 2, 11);
  return Object.assign(it.on(() => {
    l.toggle();
  }), { dim: l.dim });
}

export function deskLamp(c = '#cf5a3c') {
  const it = new Item('لمبة المكتب', 'click');
  const H = new THREE.Group();
  it.add(geo().cyl(c, 0.1, 0.11, 0.03, 0, 0, 0, { seg: 18 }));
  H.add(geo().tube(c, [[0, 0.03, 0], [-0.08, 0.2, 0], [-0.13, 0.36, 0]], 0.012, { seg: 5 }).sph(c, 0.024, -0.13, 0.37, 0, { seg: 8 }).tube(c, [[-0.13, 0.37, 0], [0, 0.48, 0], [0.1, 0.54, 0]], 0.012, { seg: 5 }).lathe(c, [[0.12, 0], [0.1, 0.06], [0.05, 0.12], [0.03, 0.16], [0, 0.17]], 0.14, 0.44, 0, { r: [0, 0, 0.45] }).build());
  it.g.add(H);
  const l = lit(it, geo().sph('#ffe6a8', 0.05, 0.13, 0.46, 0, { glow: 1, seg: 8 }), [0.16, 0.42, 0], 1.3, 7, '#ffc57a', H);
  return it.on(() => {
    l.toggle();
    it.swing(H, 'y', 0.5, 1.4, 1.5);
  });
}

export function desk(c = '#a8703f', w = 1.5) {
  const it = new Item('المكتب', 'wood');
  const g = geo().rbox(c, w, 0.06, 0.72, 0, 0.72, 0, { round: 0.015 }).rbox(shade(c, -0.05), 0.42, 0.7, 0.64, w / 2 - 0.26, 0.02, 0, { round: 0.012 });
  for (const z of [-0.29, 0.29]) g.box(shade(c, -0.05), 0.08, 0.72, 0.08, -w / 2 + 0.08, 0, z);
  it.add(g);
  const d = [0.06, 0.29, 0.51].map((y) => it.add(geo().rbox(shade(c, 0.1), 0.35, 0.18, 0.3, 0, 0, 0, { round: 0.01 }).sph('#7d5232', 0.02, 0, 0.09, 0.16, { seg: 8 }), w / 2 - 0.26, y, 0.19));
  return it.on(() => drawers(d, 0.22));
}

export type Laptop = Item & { shut: (b: boolean) => void };
export function laptop(): Laptop {
  const it = new Item('اللابتوب', 'click') as Laptop;
  it.add(geo().rbox('#a8aeb2', 0.46, 0.022, 0.32, 0, 0, 0, { round: 0.008 }).box('#5d666e', 0.4, 0.004, 0.17, 0, 0.022, -0.04).box('#8a9298', 0.13, 0.004, 0.075, 0, 0.022, 0.1));
  const H = new THREE.Group();
  H.position.set(0, 0.022, -0.155);
  H.add(geo().rbox('#4a5259', 0.46, 0.31, 0.018, 0, 0, 0, { round: 0.008 }).build());
  const on = geo().pl('#fff', 0.42, 0.27, 0, 0.155, 0.0115, { tex: 'laptop:1', glow: 0.75 }).build();
  const off = geo().pl('#fff', 0.42, 0.27, 0, 0.155, 0.0115, { tex: 'laptop:0' }).build();
  off.visible = false;
  H.add(on, off);
  H.rotation.x = -0.28;
  it.g.add(H);
  let shut = false;
  it.shut = (b) => {
    if (b === shut) return;
    shut = b;
    anim(0.7, (k) => (H.rotation.x = lerp(-0.28, 1.53, b ? k : 1 - k)), ease.io, undefined, H);
    wait(b ? 0.5 : 0.3, () => {
      on.visible = !b;
      off.visible = b;
    });
  };
  it.on(() => {
    it.shut(!shut);
    return shut ? 'كفاية شاشة النهارده' : 'صباح الشغل';
  });
  return it;
}

export type Clock = Item & { ring: () => void };
export function clock(c = '#9a5f38', r = 0.3): Clock {
  const it = new Item('ساعة الحيطة', 'click', 'دوس عليها تقلب الليل نهار') as Clock;
  const f = new THREE.CircleGeometry(r * 0.9, 30);
  it.add(geo().raw(new THREE.CylinderGeometry(r, r, 0.07, 28), c, 0, 0, 0.035, { r: [PI / 2, 0, 0] }).raw(new THREE.TorusGeometry(r * 0.96, 0.03, 7, 30), shade(c, -0.1), 0, 0, 0.07).raw(f, '#fff', 0, 0, 0.073, { tex: 'clock' }));
  const hh = it.add(geo().box('#4a2e1c', 0.024, r * 0.48, 0.012, 0, -0.02, 0), 0, 0, 0.082);
  const mh = it.add(geo().box('#4a2e1c', 0.016, r * 0.72, 0.012, 0, -0.02, 0).sph('#4a2e1c', 0.02, 0, 0, 0.005), 0, 0, 0.095);
  let base = -PI / 3;
  let mb = -1.05;
  it.tick((_t, dt) => {
    mb -= dt * 0.05;
    base -= dt * 0.0042;
    hh.rotation.z = base;
    mh.rotation.z = mb;
  });
  it.ring = () => it.swing(it.g, 'z', 0.18, 2.4, 14);
  it.on(() => {
    const a = base, b = mb;
    anim(1.8, (k) => {
      base = a - k * PI * 2;
      mb = b - k * PI * 8;
    }, ease.io, undefined, it);
    env.setNight(!env.isNight());
    return env.isNight() ? 'الليل نزل' : 'صباح الخير';
  });
  return it;
}

export type Curtain = Item & { draw: (closed: boolean) => void };
export function curtains(w = 1.5, h = 1.6, t = '#f3e0b6', rod = '#8a5a36'): Curtain {
  const it = new Item('الستارة', 'cloth') as Curtain;
  const g = geo().cyl(rod, 0.025, 0.025, w + 0.5, w / 2 + 0.25, 0, 0.12, { r: [0, 0, PI / 2], seg: 8 }).sph(rod, 0.05, w / 2 + 0.28, 0, 0.12, { seg: 9 }).sph(rod, 0.05, -w / 2 - 0.28, 0, 0.12, { seg: 9 });
  it.add(g);
  const mk = (s: number) => {
    const sh = new THREE.Shape();
    const n = 7, cw = 0.42;
    const N = 42;
    const at = (i: number) => [(i / N) * cw, Math.sin((i / N) * n * PI) * 0.04] as const;
    for (let i = 0; i <= N; i++) {
      const [x, y] = at(i);
      i ? sh.lineTo(x, y) : sh.moveTo(x, y);
    }
    for (let i = N; i >= 0; i--) {
      const [x, y] = at(i);
      sh.lineTo(x, y - 0.018);
    }
    const e = new THREE.ExtrudeGeometry(sh, { depth: h, bevelEnabled: false, steps: 14 });
    e.rotateX(PI / 2);
    const p = e.attributes.position;
    for (let i = 0; i < p.count; i++) {
      const y = -p.getY(i) / h;
      const k = 1 - 0.42 * Math.exp(-(((y - 0.6) / 0.17) ** 2));
      p.setX(i, p.getX(i) * k);
    }
    e.computeVertexNormals();
    const q = geo().raw(e, t, 0, 0, 0).tor(shade(t, -0.25), 0.13, 0.022, 0.125, -h * 0.6, 0, { r: [PI / 2, 0, 0], s: [1, 0.5, 1] });
    for (let i = 0; i < 4; i++) q.tor(shade(rod, -0.1), 0.036, 0.008, 0.04 + i * 0.11, 0.0, 0, { r: [0, PI / 2, 0] });
    const G = new THREE.Group();
    G.add(q.build());
    G.position.set(s * (w / 2 + 0.2), 0, 0.12);
    G.scale.x = -s;
    it.g.add(G);
    return G;
  };
  const a = mk(-1), b = mk(1);
  let closed = false;
  const k0 = (w / 2 + 0.2) / 0.42;
  it.draw = (c) => {
    if (c === closed) return;
    closed = c;
    anim(1.2, (k) => {
      const q = lerp(1, k0, c ? k : 1 - k);
      a.scale.x = q;
      b.scale.x = -q;
    }, ease.io, undefined, a);
  };
  it.tick((t2) => {
    if (!calm) a.rotation.x = b.rotation.x = Math.sin(t2 * 0.9) * 0.014;
  });
  it.on(() => it.draw(!closed));
  return it;
}

export function bookshelf(c = '#a06a3e', w = 1.15, h = 2, rows = 4, doors = true) {
  const it = new Item('المكتبة', 'wood');
  const d = 0.4;
  const g = geo().box(c, w, h, 0.03, 0, 0, -d / 2).box(c, 0.05, h, d, -w / 2, 0, 0).box(c, 0.05, h, d, w / 2, 0, 0).rbox(shade(c, 0.08), w + 0.1, 0.06, d + 0.06, 0, h, 0, { round: 0.015 });
  const base = doors ? h * 0.27 : 0.04;
  const step = (h - base) / (rows - (doors ? 1 : 0));
  const books: THREE.Object3D[] = [];
  const cs = ['#4f7f70', '#b0583f', '#3f5f8c', '#8a4a5f', '#d9a53c', '#6f5a8a', '#a8433a', '#5d8a8c'];
  for (let r = 0; r < rows - (doors ? 1 : 0); r++) {
    const y = base + r * step;
    g.box(c, w, 0.04, d, 0, y - 0.02, 0);
    let x = -w / 2 + 0.07, i = r * 3;
    while (x < w / 2 - 0.16) {
      if ((i + r) % 9 === 7) {
        books.push(it.add(geo().rbox('#dcb377', 0.24, 0.2, 0.26, 0, 0, 0, { round: 0.015 }).rbox('#c99a5c', 0.26, 0.05, 0.28, 0, 0.17, 0, { round: 0.01 }), x + 0.12, y + 0.02, 0));
        x += 0.29;
      } else if ((i + r) % 9 === 4) {
        books.push(it.add(geo().cyl('#8a8fb0', 0.055, 0.04, 0.08, 0, 0, 0, { seg: 10 }).sph('#7f9f5a', 0.07, 0, 0.14, 0, { seg: 8 }), x + 0.07, y + 0.02, 0.02));
        x += 0.16;
      } else {
        const bw = 0.05 + ((i * 7) % 4) * 0.011, bh = step * (0.56 + ((i * 5) % 4) * 0.07);
        const q = geo().rbox(pick(cs, i * 3 + r), bw, bh, 0.25, 0, 0, 0, { round: 0.008 }).box('#f3e2b4', bw + 0.002, 0.02, 0.252, 0, bh * 0.75, 0);
        books.push(it.add(q, x + bw / 2, y + 0.02, 0));
        x += bw + 0.008;
      }
      i++;
    }
  }
  const ds: THREE.Object3D[] = [];
  if (doors) for (const s of [-1, 1]) {
    const D = it.add(geo().rbox(shade(c, 0.08), w / 2 - 0.05, base - 0.08, 0.035, (-s * (w / 2 - 0.05)) / 2, 0, 0, { round: 0.01 }).rbox('#6b4428', 0.02, 0.1, 0.025, -s * (w / 2 - 0.12), base * 0.38, 0.025, {}), s * (w / 2 - 0.03), 0.04, d / 2);
    D.userData.s = s;
    ds.push(D);
  }
  it.add(g);
  let op = false;
  return it.on(() => {
    books.forEach((b, i) => wait(i * 0.035, () => {
      const z0 = (b.userData.z0 ??= b.position.z);
      anim(0.7, (k) => (b.position.z = z0 + Math.sin(k * PI) * 0.17), ease.io, undefined, b);
    }));
    op = !op;
    ds.forEach((o) => {
      const a = o.rotation.y;
      anim(0.8, (k) => (o.rotation.y = lerp(a, op ? o.userData.s * 1.7 : 0, k)), ease.io, undefined, o);
    });
  });
}

export function books(name = 'الكتب', seed = 0, n = 3, flat = false) {
  const it = new Item(name, 'paper');
  const cs = ['#4f7f70', '#c05a4a', '#3f5f8c', '#7d5fa0', '#d9a53c'];
  const a: THREE.Object3D[] = [];
  for (let i = 0; i < n; i++) {
    const c = pick(cs, i + seed);
    const q = flat ? geo().rbox(c, 0.3, 0.05, 0.22, 0, 0, 0, { round: 0.01 }).box('#fbf3df', 0.285, 0.034, 0.2, 0.01, 0.008, 0.012) : geo().rbox(c, 0.055, 0.27 + (i % 2) * 0.03, 0.2, 0, 0, 0, { round: 0.01 }).box('#f3e2b4', 0.058, 0.02, 0.202, 0, 0.2, 0);
    const o = it.add(q, flat ? 0 : i * 0.066, flat ? i * 0.052 : 0, 0);
    if (flat) o.rotation.y = i * 0.25;
    a.push(o);
  }
  return it.on(() => a.forEach((o, i) => wait(i * 0.08, () => it.hop(0.2, o))));
}

export function openBook(name = 'كتاب مفتوح', stand = false, cover = '#2f6f62') {
  const it = new Item(name, 'paper');
  const y = stand ? 0.2 : 0.02;
  const g = geo();
  if (stand) for (const s of [-1, 1]) g.rbox('#8a5a36', 0.36, 0.022, 0.24, s * 0.08, 0.1, 0, { r: [0, 0, s * 0.62], round: 0.008 }).rbox('#8a5a36', 0.3, 0.022, 0.24, -s * 0.07, 0.04, 0, { r: [0, 0, s * 0.62], round: 0.008 });
  for (const s of [-1, 1]) {
    const r = stand ? 0.45 : 0.06;
    g.rbox(cover, 0.27, 0.014, 0.35, s * 0.13, y + (stand ? 0.055 : 0), 0, { r: [0, 0, s * r], round: 0.005 });
    g.rbox('#fff', 0.25, 0.022, 0.32, s * 0.125, y + (stand ? 0.07 : 0.012), 0, { r: [0, 0, s * r], tex: 'page', uv: 3, round: 0.008 });
  }
  it.add(g);
  const P = new THREE.Group();
  P.position.set(0, y + (stand ? 0.03 : 0.04), 0);
  P.add(geo().box('#fffaf0', 0.24, 0.004, 0.31, 0.12, 0, 0).build());
  const r0 = stand ? 0.5 : 0.1;
  P.rotation.z = r0;
  it.g.add(P);
  return it.on(() => {
    anim(1, (k) => (P.rotation.z = lerp(r0, PI - r0, k)), ease.io, () => (P.rotation.z = r0), P);
    if (stand) it.fx('star', 0.4, { n: 4, up: 0.5, g: 0, size: 0.09, out: 0.2 });
  });
}

export function pens(c = '#4f9080') {
  const it = new Item('الأقلام', 'pop');
  it.add(geo().box(c, 0.11, 0.13, 0.11, 0, 0, 0));
  const a = ['#e0783a', '#d9a53c', '#4f8a6a', '#c0463a'].map((k, i) => it.add(geo().cyl(k, 0.01, 0.01, 0.2, 0, 0, 0, { seg: 6, r: [0.15 * (i % 2 ? 1 : -1), 0, 0.14 * (i < 2 ? 1 : -1)] }), (i < 2 ? -1 : 1) * 0.025, 0.08, (i % 2 ? 1 : -1) * 0.022));
  return it.on(() => a.forEach((o, i) => wait(i * 0.06, () => it.hop(0.24, o))));
}

export type Notes = Item & { flutter: () => void };
export function notes(): Notes {
  const it = new Item('ورق الملاحظات', 'paper') as Notes;
  const a = [['#f3cf63', 0, 0], ['#fbf4e2', 0.3, 0.1], ['#b9dcc6', 0.08, -0.26], ['#f2c0c0', 0.36, -0.2]].map(([c, x, y], i) => {
    const o = it.add(geo().pl('#fff', i === 1 ? 0.24 : 0.18, i === 1 ? 0.3 : 0.18, 0, -0.09, 0.012, { tex: 'note:' + c }).sph('#c0463a', 0.014, 0, -0.01, 0.02, { seg: 6 }), x as number, y as number, 0.01);
    o.rotation.z = (i % 2 ? 1 : -1) * 0.06;
    return o;
  });
  it.flutter = () => a.forEach((o, i) => {
    it.swing(o, 'x', -0.9, 1.4, 2.5);
    wait(i * 0.08, () => it.swing(o, 'z', 0.3, 1.2));
  });
  it.on(() => it.flutter());
  return it;
}

export type Alarm = Item & { ring: () => void };
export function alarm(c = '#d9704f'): Alarm {
  const it = new Item('المنبّه', 'bell', 'من غير غفوة') as Alarm;
  it.add(geo().raw(new THREE.CylinderGeometry(0.1, 0.1, 0.075, 20), c, 0, 0.13, 0, { r: [PI / 2, 0, 0] }).raw(new THREE.CircleGeometry(0.085, 20), '#fff', 0, 0.13, 0.039, { tex: 'clock' }).box('#4a2e1c', 0.01, 0.055, 0.006, 0, 0.13, 0.043).box('#4a2e1c', 0.04, 0.01, 0.006, 0.018, 0.125, 0.043).sph('#e0b04a', 0.045, -0.06, 0.23, 0, { s: [1, 0.7, 1], seg: 10, r: [0, 0, 0.5] }).sph('#e0b04a', 0.045, 0.06, 0.23, 0, { s: [1, 0.7, 1], seg: 10, r: [0, 0, -0.5] }).cyl('#8a4a34', 0.012, 0.014, 0.05, -0.05, 0, 0, { r: [0, 0, -0.3], seg: 6 }).cyl('#8a4a34', 0.012, 0.014, 0.05, 0.05, 0, 0, { r: [0, 0, 0.3], seg: 6 }));
  it.ring = () => {
    it.swing(it.g, 'z', 0.25, 2, 18);
    it.fx('tone', 0.35, { n: 5, up: 0.7, g: 0, size: 0.13, out: 0.3, d: 1.8 });
  };
  it.on(() => it.ring());
  return it;
}

export type Misbaha = Item & { count: () => void };
export function misbaha(c = '#b5783f'): Misbaha {
  const it = new Item('السبحة', 'click', '') as Misbaha;
  const R = new THREE.Group();
  const bs: THREE.Object3D[] = [];
  for (let i = 0; i < 22; i++) {
    const a = (i / 22) * PI * 2;
    const b = geo().sph(c, 0.019, 0, 0, 0, { seg: 8 }).build();
    b.position.set(Math.cos(a) * 0.12, 0.02, Math.sin(a) * 0.1);
    R.add(b);
    bs.push(b);
  }
  R.add(geo().cyl(shade(c, -0.2), 0.012, 0.014, 0.05, 0.12, 0.02, 0, { r: [0, 0, -PI / 2], seg: 6 }).cyl('#3f7f70', 0.006, 0.026, 0.1, 0.17, 0.02, 0, { r: [0, 0, PI / 2 + PI], seg: 7 }).build());
  it.g.add(R);
  it.count = () => bs.forEach((b, i) => wait(i * 0.13, () => {
    play('click');
    it.hop(0.06, b);
  }));
  it.on(() => {
    it.count();
    it.fx('star', 0.2, { n: 5, up: 0.5, g: 0, size: 0.1, out: 0.25, d: 2 });
  });
  return it;
}

export function kettle(c = '#b23f38') {
  const it = new Item('الغلّاية', 'water');
  const m = it.add(geo().lathe(c, [[0.1, 0], [0.17, 0.05], [0.165, 0.14], [0.08, 0.22], [0, 0.24]], 0, 0, 0).sph('#5c3026', 0.024, 0, 0.25, 0).tube(c, [[0.13, 0.08, 0], [0.22, 0.14, 0], [0.26, 0.22, 0]], [0.035, 0.022, 0.016], { seg: 7 }).tube('#8a5a36', [[-0.12, 0.18, 0], [-0.1, 0.34, 0], [0.1, 0.34, 0], [0.12, 0.18, 0]], 0.014, { seg: 6 }));
  const sp = new THREE.Object3D();
  sp.position.set(0.27, 0.25, 0);
  it.g.add(sp);
  it.tick((_t, dt) => {
    if (!calm && Math.random() < dt * 1.2) it.fxAt('puff', sp, { n: 1, up: 0.5, g: 0.05, out: 0.06, size: 0.14, grow: 1.4, d: 1.8, op: 0.65, spread: 0.03 });
  });
  return it.on(() => {
    it.swing(m, 'z', 0.12, 1.2, 8);
    it.fxAt('puff', sp, { n: 10, up: 0.9, out: 0.15, g: 0.05, size: 0.2, grow: 1.5, d: 1.9, op: 0.8 });
    return 'المية غليت';
  });
}

export function mug(c = '#8fb6dd', s = 1, name = 'المج') {
  const it = new Item(name, 'clay');
  it.add(geo().lathe(c, [[0.075, 0], [0.085, 0.01], [0.09, 0.17], [0.08, 0.17], [0.075, 0.13], [0, 0.13]], 0, 0, 0, { s }).cyl('#8a4a2c', 0.075 * s, 0.075 * s, 0.005, 0, 0.14 * s, 0).tor(c, 0.05 * s, 0.014 * s, 0.1 * s, 0.085 * s, 0));
  return it.on(() => {
    it.hop(0.15);
    it.fx('puff', 0.2 * s, { n: 3, up: 0.4, g: 0, out: 0.05, size: 0.14, grow: 1, op: 0.7 });
  });
}

export function cabinet(c = '#7fab9c', w = 1.25, top = '#f3ead6') {
  const it = new Item('الدولاب', 'wood');
  it.add(geo().rbox(c, w, 0.78, 0.62, 0, 0.03, 0, { round: 0.015 }).rbox(top, w + 0.08, 0.06, 0.7, 0, 0.81, 0, { round: 0.018 }).box(shade(c, -0.4), w - 0.1, 0.64, 0.02, 0, 0.1, 0.305));
  const ds = [-1, 1].map((s) => {
    const o = it.add(geo().rbox(shade(c, 0.1), w / 2 - 0.07, 0.62, 0.03, (-s * (w / 2 - 0.07)) / 2, 0, 0, { round: 0.01 }).rbox(c, w / 2 - 0.2, 0.46, 0.012, (-s * (w / 2 - 0.07)) / 2, 0.08, 0.016, { round: 0.005 }).sph('#c9973c', 0.024, -s * (w / 2 - 0.13), 0.33, 0.03, { s: [0.7, 1.5, 0.7], seg: 8 }), s * (w / 2 - 0.06), 0.11, 0.33);
    o.userData.s = s;
    return o;
  });
  let op = false;
  return it.on(() => {
    op = !op;
    ds.forEach((o) => {
      const a = o.rotation.y;
      anim(0.8, (k) => (o.rotation.y = lerp(a, op ? o.userData.s * 1.9 : 0, k)), ease.io, undefined, o);
    });
  });
}

export function rope(pts: V3[]) {
  const it = new Item('حبل الزينة', 'pop');
  it.add(geo().tube('#6a4a34', pts, 0.01, { seg: 5 }, 1, 20));
  return it.on(() => it.swing(it.g, 'z', 0.02, 1.2, 5));
}

export function rose() {
  const it = new Item('الوردة', 'chime', 'هدية صغيرة ليكي');
  const H = new THREE.Group();
  const g = geo().tube('#5f9a58', [[0, -0.2, 0], [0.015, -0.05, 0], [0, 0.06, 0]], 0.012, { seg: 6 });
  for (const s of [-1, 1]) g.sph('#6fae66', 0.06, s * 0.055, -0.09 + s * 0.02, 0, { s: [1, 0.35, 0.55], r: [0, 0, s * 0.6], seg: 9 });
  for (let i = 0; i < 9; i++) {
    const a = i * 2.4, r = 0.012 + i * 0.0068;
    g.sph(pick(['#f0879f', '#ee9db0', '#f4b3c2'], i), 0.045 + i * 0.002, Math.cos(a) * r, 0.11 - i * 0.004, Math.sin(a) * r, { s: [0.9, 1.05, 0.5], r: [0, -a + PI / 2, 0], seg: 9, glow: 0.35 });
  }
  H.add(g.build());
  it.g.add(H);
  const l = lit(it, geo().sph('#f6b6c4', 0.02, 0, 0.12, 0, { glow: 1, seg: 6 }), [0, 0.08, 0], 1, 2.5, '#ffb7c0', H);
  it.tick((t) => {
    H.position.y = Math.sin(t * 1.3) * 0.05 * (calm ? 0 : 1);
    H.rotation.y = t * 0.5;
  });
  return it.on(() => {
    l.dim(1);
    it.fxAt('heart', H, { n: 7, up: 0.8, size: 0.13, g: -0.1, out: 0.4 });
    it.fxAt('leaf:#f0879f', H, { n: 8, up: 0.5, g: -0.6, size: 0.09, out: 0.5 });
  });
}

/* ================================================= regional pieces */
export function angareb(w = 1.9, t = 'fab:stripe:#c8613f:#f2d9a4:#3f6f73') {
  const it = new Item('العنقريب', 'wood', 'سرير حبال بيبرّد في الحر');
  const g = geo();
  const c = '#8a5a36';
  for (const x of [-1, 1]) for (const z of [-1, 1]) g.lathe(c, [[0.05, 0], [0.035, 0.08], [0.055, 0.2], [0.04, 0.3], [0.055, 0.44]], x * (w / 2 - 0.06), 0, z * 0.36, { seg: 10 });
  for (const z of [-0.36, 0.36]) g.cyl(c, 0.035, 0.035, w, w / 2, 0.36, z, { r: [0, 0, PI / 2], seg: 8 });
  for (let i = 0; i < 12; i++) g.cyl('#d9bd84', 0.012, 0.012, 0.72, -w / 2 + 0.14 + (i * (w - 0.28)) / 11, 0.37, -0.36, { r: [PI / 2, 0, 0], seg: 4 });
  g.rbox('#fff', w * 0.94, 0.09, 0.7, 0, 0.385, 0, { tex: t, uv: 1.2, round: 0.04, seg: 3 });
  it.add(g);
  const cs = [-0.6, 0.05, 0.6].map((x, i) => it.add(geo().rbox('#fff', 0.44, 0.34, 0.16, 0, 0, 0, { tex: pick(['fab:diamond:#3f6f73:#f0d59c:#c8613f', 'fab:sadu:#b5502f:#f2dcae:#5a2f24'], i), uv: 2, round: 0.07, seg: 3, r: [-0.2, 0, 0] }), x * (w / 1.9), 0.47, -0.22));
  return it.on(() => cs.forEach((c2, i) => wait(i * 0.08, () => it.hop(0.25, c2))));
}

export function kotatsu() {
  const it = new Item('الكوتاتسو', 'cloth', 'طربيزة بلحاف ودفاية تحتها');
  const q = it.add(geo().rbox('#fff', 1.34, 0.27, 1.34, 0, 0, 0, { tex: 'fab:floral:#8d3f3a:#f0cfa0:#d98a5a', uv: 1.3, round: 0.1, seg: 3 }));
  const tp = it.add(geo().rbox('#8a5a36', 0.94, 0.06, 0.94, 0, 0, 0, { round: 0.02 }).rbox('#a06f45', 0.8, 0.01, 0.8, 0, 0.056, 0, { round: 0.004 }), 0, 0.29, 0);
  return it.on(() => {
    it.hop(0.1, tp);
    it.hop(0.05, q);
    it.fx('puff', 0.2, { n: 6, up: 0.3, out: 0.9, size: 0.3, op: 0.5 });
    return 'دفا تحت اللحاف';
  });
}

export function toro(s = 1) {
  const it = new Item('فانوس حجر', 'chime', 'تورو، بينوّر الجنينة بالليل');
  const c = '#a8a595';
  it.add(geo().cyl(c, 0.16, 0.2, 0.08, 0, 0, 0, { seg: 6 }).cyl(c, 0.07, 0.085, 0.36, 0, 0.08, 0, { seg: 8 }).cyl(c, 0.18, 0.1, 0.08, 0, 0.44, 0, { seg: 6 }).cyl(shade(c, -0.1), 0.05, 0.27, 0.14, 0, 0.72, 0, { seg: 6 }).sph(c, 0.05, 0, 0.89, 0, { seg: 8 }));
  const f = geo().cyl('#ffdf9a', 0.1, 0.1, 0.2, 0, 0.52, 0, { seg: 6, glow: 1 });
  it.add(geo().cyl(c, 0.025, 0.025, 0.2, 0.11, 0.52, 0, { seg: 5 }).cyl(c, 0.025, 0.025, 0.2, -0.11, 0.52, 0, { seg: 5 }).cyl(c, 0.025, 0.025, 0.2, 0, 0.52, 0.11, { seg: 5 }).cyl(c, 0.025, 0.025, 0.2, 0, 0.52, -0.11, { seg: 5 }));
  const l = lit(it, f, [0, 0.62, 0], 1.1, 5);
  it.root.scale.setScalar(s);
  return it.on(() => l.toggle());
}

export function onggi(n = 4, s = 1) {
  const it = new Item('جرار الأونغي', 'clay', 'هنا بيتخمّر الكيمتشي وصلصة الصويا');
  const ls: THREE.Object3D[] = [];
  for (let i = 0; i < n; i++) {
    const k = [1, 0.8, 0.66, 0.9, 0.72][i % 5], x = (i % 3) * 0.44 - 0.4, z = Math.floor(i / 3) * 0.42 + (i % 2) * 0.08;
    it.add(geo().lathe('#6e412b', [[0.12, 0], [0.21, 0.16], [0.22, 0.28], [0.15, 0.46], [0.16, 0.5]], x, 0, z, { s: k, top: '#8d5a3c', seg: 16 }));
    ls.push(it.add(geo().lathe('#5a3423', [[0.18, 0], [0.175, 0.03], [0.05, 0.08], [0, 0.1]], 0, 0, 0, { s: k }), x, 0.5 * k, z));
  }
  it.root.scale.setScalar(s);
  return it.on(() => ls.forEach((l, i) => wait(i * 0.1, () => {
    it.hop(0.2, l);
    it.fxAt('puff', l, { n: 2, up: 0.5, size: 0.17, op: 0.6 });
  })));
}

export function foldingScreen() {
  const it = new Item('البارافان المرسوم', 'paper', 'بيونغبونغ، بيحجز الهوا ويزيّن الأوضة');
  const a: THREE.Group[] = [];
  let px: THREE.Object3D = it.g;
  for (let i = 0; i < 4; i++) {
    const P = new THREE.Group();
    P.position.x = i ? 0.46 : -0.85;
    const g = geo().box('#6a4430', 0.46, 1.3, 0.03, 0.23, 0, 0);
    const pl = new THREE.PlaneGeometry(0.4, 1.2);
    const uv = pl.attributes.uv;
    for (let k = 0; k < uv.count; k++) uv.setX(k, (uv.getX(k) + i) / 4);
    g.raw(pl, '#fff', 0.23, 0.65, 0.018, { tex: 'screen' });
    P.add(g.build());
    P.rotation.y = i === 0 ? 0.3 : i % 2 ? -0.6 : 0.6;
    px.add(P);
    px = P;
    a.push(P);
  }
  return it.on(() => a.forEach((p, i) => i && it.swing(p, 'y', i % 2 ? -0.5 : 0.5, 1.5, 1.5)));
}

export function chest(c = '#7d4a2e', w = 0.9) {
  const it = new Item('الصندوق', 'wood');
  const L = new THREE.Group();
  const g = geo().rbox(c, w, 0.36, 0.42, 0, 0.05, 0, { round: 0.015 });
  for (const x of [-0.38, 0.38]) g.box('#c9973c', 0.05, 0.3, 0.012, x * w, 0.08, 0.212).box(shade(c, -0.2), 0.08, 0.06, 0.4, x * w, 0, 0);
  for (let i = -1; i <= 1; i++) g.sph('#c9973c', 0.022, i * 0.2 * w, 0.2, 0.215, { seg: 7 });
  it.add(g);
  L.position.set(0, 0.41, -0.21);
  L.add(geo().rbox(shade(c, 0.08), w + 0.03, 0.08, 0.45, 0, 0, 0.215, { round: 0.02 }).rbox('#c9973c', 0.1, 0.1, 0.02, 0, -0.05, 0.445, { round: 0.006 }).build());
  it.g.add(L);
  let op = false;
  return it.on(() => {
    op = !op;
    const a = L.rotation.x;
    anim(0.9, (k) => (L.rotation.x = lerp(a, op ? -1.2 : 0, k)), ease.back, undefined, L);
    if (op) it.fx('star', 0.5, { n: 8, up: 1, size: 0.12, g: -0.4 });
  });
}

export function pool(w = 1.4, d = 0.9) {
  const it = new Item('بركة الجنينة', 'water');
  const g = geo().cyl('#8fc2bd', 0.5, 0.5, 0.02, 0, 0, 0, { s: [w, 1, d], glow: 0.15, seg: 20 });
  for (let i = 0; i < 12; i++) {
    const a = (i / 12) * PI * 2;
    g.sph(pick(['#a8a595', '#8f8d80', '#bdb9a5'], i), 0.1 + (i % 3) * 0.02, Math.cos(a) * 0.52 * w, 0.02, Math.sin(a) * 0.52 * d, { s: [1.2, 0.6, 1], seg: 7 });
  }
  it.add(g);
  const f = [0, 1].map((i) => it.add(geo().sph(i ? '#f2efe4' : '#e0703a', 0.05, 0, 0, 0, { s: [1.9, 0.6, 0.8], seg: 9 }).sph('#e0703a', 0.03, -0.11, 0, 0, { s: [1.3, 0.3, 1.1], seg: 6 }), 0, 0.03, 0));
  it.tick((t) => f.forEach((o, i) => {
    const a = t * 0.5 + i * PI;
    o.position.x = Math.cos(a) * 0.28 * w;
    o.position.z = Math.sin(a) * 0.28 * d;
    o.rotation.y = -a - PI / 2;
  }));
  return it.on(() => {
    f.forEach((o) => it.hop(0.4, o));
    it.fx('drop', 0.1, { n: 9, up: 1.3, g: -3.5, size: 0.08, d: 0.8 });
  });
}

/* ================================================= house parts */
export function palm(h = 2.6, name = 'النخلة', s = 1) {
  const it = new Item(name, 'leaf');
  const g = geo();
  const B: V3 = [0.16, h, 0.05];
  g.tube('#9a7048', [[0, 0, 0], [0.03, h * 0.35, 0], [0.1, h * 0.7, 0.02], B], [0.15, 0.11, 0.095, 0.1], { seg: 9 }, 1, 12);
  for (let i = 1; i < 9; i++) g.tor('#7f5a38', 0.115 - i * 0.002, 0.014, 0.16 * (i / 9) ** 1.6, (i / 9) * h, 0, { r: [PI / 2, 0, 0], seg: 10 });
  it.add(g);
  const T = new THREE.Group();
  T.position.set(...B);
  const f = geo();
  for (let i = 0; i < 13; i++) {
    const a = i * 2.4, up = 0.35 - (i % 3) * 0.2, l = 0.95 + (i % 4) * 0.09;
    const dx = Math.cos(a), dz = Math.sin(a);
    f.tube(pick(['#5f8f4f', '#78a35a', '#4f7f48', '#8aae62'], i), [[0, 0, 0], [dx * l * 0.4, up * 0.9 + 0.1, dz * l * 0.4], [dx * l * 0.8, up * 0.5 - 0.12, dz * l * 0.8], [dx * l, up * 0.1 - 0.5, dz * l]], [0.02, 0.15, 0.12, 0.01], { seg: 6 }, 0.2, 9);
  }
  for (let i = 0; i < 9; i++) f.sph('#b5652f', 0.045, Math.cos(i * 2.4) * 0.14, -0.14 - (i % 3) * 0.05, Math.sin(i * 2.4) * 0.14, { seg: 6 });
  T.add(f.build());
  it.g.add(T);
  const sd = Math.random() * 9;
  it.tick((t) => {
    if (!calm && !T.userData.b) T.rotation.z = Math.sin(t * 0.8 + sd) * 0.04;
  });
  it.root.scale.setScalar(s);
  return it.on(() => {
    it.swing(T, 'x', 0.22, 1.8, 3);
    it.fxAt('leaf:#b5652f', T, { n: 5, up: 0, g: -2.2, size: 0.1, d: 1.3 });
    return 'بلح!';
  });
}

export function tree(c = ['#6f9a50', '#86ad5f', '#5a8545'], h = 1.3, name = 'الشجرة', fruitC = '') {
  const it = new Item(name, 'leaf');
  it.add(geo().tube('#8a6442', [[0, 0, 0], [0.05, h * 0.4, 0], [0, h * 0.75, 0.04]], [0.1, 0.07, 0.05], { seg: 8 }).tube('#8a6442', [[0.04, h * 0.45, 0], [0.22, h * 0.8, 0.05]], [0.05, 0.025], { seg: 6 }));
  const f = geo();
  for (let i = 0; i < 15; i++) {
    const a = i * 2.4, r = Math.sqrt((i + 0.4) / 15) * 0.52;
    f.sph(pick(c, i), 0.24 - (i % 3) * 0.03, Math.cos(a) * r, Math.cos(i * 1.9) * 0.2 + 0.1 - r * 0.2, Math.sin(a) * r, { s: [1, 0.8, 1], seg: 9 });
    if (fruitC && i % 2) f.sph(fruitC, 0.05, Math.cos(a) * (r + 0.16), Math.cos(i * 1.9) * 0.2 + 0.05, Math.sin(a) * (r + 0.16), { seg: 7 });
  }
  const m = it.add(f, 0.02, h, 0.02);
  const sd = Math.random() * 9;
  it.tick((t) => {
    if (!calm) m.rotation.x = Math.sin(t * 0.9 + sd) * 0.03;
  });
  return it.on(() => {
    it.swing(m, 'z', 0.15, 1.4, 4);
    it.fx('leaf:' + c[0], h, { n: 10, spread: 1, up: 0, g: -0.6, size: 0.13, sway: 0.7, d: 2.2 });
  });
}

export function vines(w = 2, d = 1.8, h = 1.9, post = '#8a5a36', cover: 'palm' | 'vine' | 'bare' | 'pink' = 'bare') {
  const names = { palm: ['الراكوبة', 'سقف سعف للضل'], vine: ['تكعيبة العنب', ''], bare: ['البرجولا', ''], pink: ['تكعيبة الجهنمية', ''] }[cover];
  const it = new Item(names[0], 'leaf', names[1]);
  const g = geo();
  for (const x of [-1, 1]) for (const z of [-1, 1]) g.cyl(post, 0.045, 0.05, h, x * (w / 2 - 0.08), 0, z * (d / 2 - 0.08), { seg: 7 });
  for (const z of [-1, 1]) g.cyl(post, 0.045, 0.045, w + 0.2, w / 2 + 0.1, h, z * (d / 2 - 0.08), { r: [0, 0, PI / 2], seg: 7 });
  const n = Math.round(w / 0.3);
  for (let i = 0; i <= n; i++) g.cyl(shade(post, 0.1), 0.028, 0.028, d + 0.2, -w / 2 + (i * w) / n, h + 0.06, -d / 2 - 0.1, { r: [PI / 2, 0, 0], seg: 5 });
  it.add(g);
  const f = geo();
  if (cover === 'palm') for (let i = 0; i < 9; i++) f.rbox(pick(['#c9a860', '#b8934c', '#d8bb78'], i), w / 9 + 0.06, 0.035, d + 0.1, -w / 2 + ((i + 0.5) * w) / 9, h + 0.09 + (i % 2) * 0.015, 0, { r: [0, 0, ((i % 3) - 1) * 0.05], round: 0.01 });
  else if (cover !== 'bare') for (let i = 0; i < Math.round(w * d * 13); i++) {
    const x = (((i * 37) % 100) / 100 - 0.5) * (w + 0.2), z = (((i * 61) % 100) / 100 - 0.5) * (d + 0.2);
    f.sph(pick(cover === 'pink' ? ['#c93f85', '#dd5f9c', '#7f9f5a', '#c94f90'] : ['#6f9a50', '#86ad5f', '#5a8545'], i), 0.1 + (i % 4) * 0.02, x, h + 0.13 - (i % 5 === 0 ? 0.14 : 0), z, { s: [1, 0.6, 1], seg: 7 });
    if (cover === 'vine' && i % 5 === 0) for (let k = 0; k < 5; k++) f.sph('#6d4a84', 0.032, x + (k % 2) * 0.04, h - 0.1 - k * 0.035, z, { seg: 6 });
  }
  const m = it.add(f);
  return it.on(() => {
    it.swing(m, 'z', 0.03, 1.2, 5);
    it.fx('leaf:' + (cover === 'pink' ? '#dd5f9c' : cover === 'palm' ? '#c9a860' : '#86ad5f'), h, { n: 10, spread: w, up: 0, g: -0.6, size: 0.12, sway: 0.6, d: 2.2 });
  });
}

/** steps rising along +x from x=0 */
export function stairs(n: number, rise: number, w = 0.9, c = '#d9b077', rail = '', run = 0.3) {
  const it = new Item('السلّم', 'step');
  const a: THREE.Object3D[] = [];
  for (let i = 0; i < n; i++) a.push(it.add(geo().box(shade(c, (i % 2) * 0.07), run + 0.01, (i + 1) * (rise / n), w, 0, 0, 0), (i + 0.5) * run, 0, 0));
  if (rail) {
    const g = geo();
    for (let i = 0; i < n; i += 1) g.cyl(rail, 0.014, 0.014, 0.5, (i + 0.5) * run, ((i + 1) * rise) / n, w / 2 - 0.05, { seg: 5 });
    g.tube(rail, [[0.1, rise / n + 0.5, w / 2 - 0.05], [(n - 0.5) * run, rise + 0.5, w / 2 - 0.05]], 0.026, { seg: 6 });
    it.add(g);
  }
  return it.on(() => a.forEach((s, i) => wait(i * 0.07, () => {
    play('step');
    it.hop(0.1, s);
  })));
}

export function rail(len: number, c = '#8a5a36', h = 0.5, kind: 'bar' | 'wall' | 'lattice' = 'bar') {
  const it = new Item('الدرابزين', 'wood');
  const g = geo();
  if (kind === 'wall') g.rbox(c, len, h, 0.13, 0, 0, 0, { round: 0.03 });
  else if (kind === 'lattice') g.box('#fff', len, h, 0.05, 0, 0, 0, { tex: 'lattice:' + c, uv: 1.6 }).rbox(c, len, 0.06, 0.09, 0, h, 0, {});
  else {
    g.rbox(c, len, 0.05, 0.08, 0, h, 0, { round: 0.015 }).box(c, len, 0.04, 0.06, 0, 0.03, 0);
    const n = Math.max(3, Math.round(len / 0.2));
    for (let i = 0; i <= n; i++) g.cyl(c, 0.018, 0.018, h, -len / 2 + (i * len) / n, 0, 0, { seg: 5 });
  }
  it.add(g);
  return it;
}

/** pitched tile roof, ridge along x. one slope or two; curl lifts the eaves (hanok) */
export function roof(w: number, d: number, h: number, c: string, o: { curl?: number; one?: boolean; name?: string; hip?: number } = {}) {
  const it = new Item(o.name ?? 'السقف القرميد', 'clay');
  const g = geo();
  const curl = o.curl ?? 0;
  const side = (s: number) => {
    const N = 10, Mx = 12;
    const p: number[] = [], uv: number[] = [], ix: number[] = [];
    const sl = Math.hypot(d / 2, h);
    for (let j = 0; j <= N; j++) for (let i = 0; i <= Mx; i++) {
      const u = i / Mx, v = j / N;
      const hx = (w / 2) * (1 - (o.hip ?? 0) * (1 - v));
      const x = (u - 0.5) * 2 * hx;
      const edge = Math.pow(Math.abs(u - 0.5) * 2, 3);
      const y = h * (1 - v) * (1 - curl * v * 1.1) + curl * edge * (0.2 + v * 0.34) * 0.7;
      p.push(x, y, s * (v * d) / 2 * (1 + curl * edge * 0.07));
      uv.push(x * 0.5, (1 - v) * sl * 0.5);
    }
    for (let j = 0; j < N; j++) for (let i = 0; i < Mx; i++) {
      const a = j * (Mx + 1) + i, b = a + Mx + 1;
      s > 0 ? ix.push(a, b, a + 1, a + 1, b, b + 1) : ix.push(a, a + 1, b, a + 1, b + 1, b);
    }
    const q = new THREE.BufferGeometry();
    q.setAttribute('position', new THREE.Float32BufferAttribute(p, 3));
    q.setAttribute('uv', new THREE.Float32BufferAttribute(uv, 2));
    q.setIndex(ix);
    g.raw(q, '#fff', 0, 0, 0, { tex: 'roof:' + c });
    const under = q.clone();
    for (const k of ['color', 'aInfo']) under.deleteAttribute(k);
    g.raw(under, shade(c, -0.45), 0, -0.07, 0);
    // eave
    const e: V3[] = [];
    for (let i = 0; i <= Mx; i += 2) {
      const k = (N * (Mx + 1) + i) * 3;
      e.push([p[k], p[k + 1] - 0.03, p[k + 2]]);
    }
    g.tube(shade(c, -0.2), e, 0.055, { seg: 6 });
  };
  side(1);
  if (!o.one) side(-1);
  const rw = w * (1 - (o.hip ?? 0));
  const R: V3[] = [-1, -0.5, 0, 0.5, 1].map((k) => [k * rw * 0.5, h + 0.03 + curl * Math.abs(k) ** 3 * 0.14, 0]);
  g.tube(shade(c, -0.25), R, 0.08, { seg: 8 });
  if (!o.hip) for (const s of [-1, 1]) {
    const t = new THREE.Shape();
    t.moveTo(-d * 0.4, 0);
    t.lineTo(o.one ? 0 : d * 0.4, 0);
    t.lineTo(0, h * 0.84);
    void s;
  }
  it.add(g);
  return it.on(() => {
    it.hop(0.25);
    it.fx('puff', h, { n: 6, size: 0.4, spread: w * 0.6, up: 0.5, op: 0.6 });
  });
}

export function dome(r = 1, c = '#ead9b4', k = 0.75, tip = '') {
  const it = new Item('القبة', 'clay');
  const g = geo().lathe(c, [[r, 0], [r * 0.97, r * k * 0.35], [r * 0.8, r * k * 0.7], [r * 0.45, r * k * 0.94], [0, r * k]], 0, 0, 0, { seg: 24 });
  if (tip) g.cyl(tip, 0.012, 0.03, 0.24, 0, r * k - 0.02, 0, { seg: 6 }).sph(tip, 0.05, 0, r * k + 0.1, 0, { seg: 8 });
  it.add(g);
  return it.on(() => it.hop(0.2));
}

export function chhatri(c = '#e0b878') {
  const it = new Item('التشاتري', 'chime', 'قبة على أربع عواميد فوق السطح');
  const g = geo().box(c, 1.3, 0.12, 1.3, 0, 0, 0);
  for (const x of [-0.5, 0.5]) for (const z of [-0.5, 0.5]) g.cyl(c, 0.055, 0.075, 0.9, x, 0.12, z, { seg: 8 });
  for (const [x, z, r] of [[0, 0.5, 0], [0, -0.5, 0], [0.5, 0, PI / 2], [-0.5, 0, PI / 2]]) g.raw(new THREE.TorusGeometry(0.42, 0.05, 5, 12, PI), c, x, 0.78, z, { r: [0, r, 0], s: [1, 0.6, 1] });
  g.rbox(shade(c, -0.08), 1.5, 0.1, 1.5, 0, 1.02, 0, {}).lathe(shade(c, 0.12), [[0.55, 0], [0.62, 0.16], [0.5, 0.42], [0.2, 0.62], [0.05, 0.7], [0, 0.72]], 0, 1.1, 0, { seg: 20 }).cyl('#c9973c', 0.01, 0.03, 0.3, 0, 1.8, 0, { seg: 6 }).sph('#c9973c', 0.05, 0, 1.94, 0, { seg: 8 });
  it.add(g);
  return it.on(() => it.hop(0.25));
}

export function bulbs(pts: V3[]) {
  const it = new Item('حبل اللمبات', 'chime');
  it.add(geo().tube('#5c4029', pts, 0.01, { seg: 4 }, 1, 20));
  const c = new THREE.CatmullRomCurve3(pts.map((p) => new THREE.Vector3(...p)));
  const g = geo();
  for (let i = 1; i < 12; i++) {
    const p = c.getPoint(i / 12);
    g.sph('#ffdf9a', 0.05, p.x, p.y - 0.06, p.z, { glow: 1, seg: 7 });
  }
  const m = c.getPoint(0.5);
  const l = lit(it, g, [m.x, m.y, m.z], 1.4, 5);
  return it.on(() => l.toggle());
}

/** triangular najdi crenels, or stepped ones, along x */
export function crenels(len: number, c: string, kind: 'tri' | 'step' | 'yemen' = 'tri', size = 0.36) {
  const it = new Item(kind === 'yemen' ? 'تاج البيت' : 'الشُرفات', 'clay');
  const n = Math.max(2, Math.round(len / size));
  const a: THREE.Object3D[] = [];
  for (let i = 0; i < n; i++) {
    const q = geo();
    if (kind === 'tri') {
      const s = new THREE.Shape();
      const w = len / n / 2;
      s.moveTo(-w, 0);
      s.lineTo(w, 0);
      s.lineTo(w * 0.72, size * 0.34);
      s.lineTo(w * 0.42, size * 0.38);
      s.lineTo(0, size * 0.98);
      s.lineTo(-w * 0.42, size * 0.38);
      s.lineTo(-w * 0.72, size * 0.34);
      q.ext(c, s, 0.18, 0, 0, -0.09);
    } else if (kind === 'yemen') q.rbox(c, len / n - 0.05, size * 0.5, 0.16, 0, 0, 0).cyl(c, 0.02, 0.12, size * 0.7, 0, size * 0.42, 0, { seg: 4 });
    else q.rbox(c, (len / n) * 0.6, size * 0.6, 0.18, 0, 0, 0);
    a.push(it.add(q, -len / 2 + ((i + 0.5) * len) / n, 0, 0));
  }
  return it.on(() => a.forEach((o, i) => wait(i * 0.05, () => it.hop(0.16, o))));
}

/** row of arches along x, resting on columns */
export function arcade(len: number, n: number, h: number, c = '#efe3c8', col = '#d9c29a', o: { thick?: number; tex?: string; pointed?: boolean } = {}) {
  const it = new Item('البواكي', 'clay');
  const t = o.thick ?? 0.22;
  const w = len / n, r = w / 2 - 0.1, sp = h - r - 0.22;
  const s = new THREE.Shape();
  s.moveTo(-len / 2, sp);
  for (let i = 0; i < n; i++) {
    const cx = -len / 2 + (i + 0.5) * w;
    s.lineTo(cx - r, sp);
    if (o.pointed) {
      s.quadraticCurveTo(cx - r, sp + r * 0.75, cx, sp + r * 1.12);
      s.quadraticCurveTo(cx + r, sp + r * 0.75, cx + r, sp);
    } else s.absarc(cx, sp, r, PI, 0, true);
  }
  s.lineTo(len / 2, sp);
  s.lineTo(len / 2, h);
  s.lineTo(-len / 2, h);
  const g = geo().ext(o.tex ? '#fff' : c, s, t, 0, 0, -t / 2, { tex: o.tex, uv: o.tex ? 0.7 : undefined });
  for (let i = 0; i <= n; i++) {
    const x = Math.max(-len / 2 + 0.09, Math.min(len / 2 - 0.09, -len / 2 + i * w));
    g.cyl(col, 0.065, 0.075, sp - 0.08, x, 0, 0, { seg: 10 }).rbox(shade(col, 0.15), 0.2, 0.09, 0.2, x, sp - 0.09, 0).rbox(shade(col, -0.1), 0.19, 0.07, 0.19, x, 0, 0);
  }
  it.add(g);
  return it.on(() => it.hop(0.1));
}

export function chimney(c = '#c9a77a', cap = '#b5552f') {
  const it = new Item('المدخنة', 'clay');
  it.add(geo().box('#fff', 0.36, 0.8, 0.36, 0, 0, 0, { tex: 'stone:' + c, uv: 1 }).rbox(cap, 0.46, 0.08, 0.46, 0, 0.8, 0));
  it.tick((_t, dt) => {
    if (!calm && Math.random() < dt * 1.1) it.fx('puff', 1, { n: 1, up: 0.6, g: 0.02, out: 0.1, size: 0.28, grow: 1.8, d: 2.8, op: 0.55 });
  });
  return it.on(() => it.fx('puff', 1, { n: 10, up: 1, g: 0, size: 0.4, grow: 1.5, d: 2.4, op: 0.7 }));
}

export function steppers(n = 5, c = '#bdb4a0') {
  const it = new Item('حجارة الممشى', 'step');
  const a: THREE.Object3D[] = [];
  for (let i = 0; i < n; i++) a.push(it.add(geo().cyl(shade(c, (i % 3) * 0.06), 0.17, 0.19, 0.05, 0, 0, 0, { s: [1.2, 1, 0.9], seg: 9 }), i * 0.42, 0, Math.sin(i * 1.5) * 0.14));
  return it.on(() => a.forEach((o, i) => wait(i * 0.12, () => {
    play('step');
    it.hop(0.12, o);
  })));
}

export function laundry(len = 2) {
  const it = new Item('الغسيل', 'cloth');
  it.add(geo().tube('#6a4a34', [[-len / 2, 0, 0], [0, -0.09, 0], [len / 2, 0, 0]], 0.008, { seg: 4 }));
  const a = ['#e8b9a0', '#8fb0c4', '#f5ecd6', '#d9a860', '#a8c09a'].map((c, i) => it.add(geo().box(c, 0.28, 0.34 + (i % 2) * 0.12, 0.012, 0, -0.36 - (i % 2) * 0.12, 0), -len / 2 + ((i + 0.5) * len) / 5, -0.05, 0));
  it.tick((t) => a.forEach((o, i) => {
    if (!o.userData.b && !calm) o.rotation.x = Math.sin(t * 1.4 + i) * 0.13;
  }));
  return it.on(() => a.forEach((o, i) => it.swing(o, 'z', 0.35, 1.4 + i * 0.1)));
}

export const stringLantern = (drop = 0.25) => lantern('fanous', drop, '#d09a3c');
export type { Geo };

export function futon() {
  const it = new Item('الفوتون', 'cloth', 'بيتفرش بالليل ويتطوى الصبح');
  const m = it.add(geo().rbox('#f6efdc', 1.1, 0.12, 1.9, 0, 0, 0, { round: 0.055, seg: 3 }).rbox('#fff', 1.16, 0.12, 1.3, 0, 0.08, 0.28, { tex: 'fab:floral:#7f93b8:#eef0f0:#f0b3bb', uv: 1.2, round: 0.055, seg: 3 }).rbox('#fbf6ea', 0.6, 0.11, 0.3, 0, 0.12, -0.72, { round: 0.05, seg: 3 }));
  return it.on(() => it.hop(0.14, m));
}

export function stoneWall(len: number, c = '#c9bd9c') {
  const it = new Item('السور', 'clay');
  it.add(geo().box('#fff', len, 0.62, 0.2, 0, 0, 0, { tex: 'stone:' + c, uv: 0.9 }).rbox('#585f63', len + 0.06, 0.1, 0.34, 0, 0.62, 0, { round: 0.03 }).cyl('#4a5054', 0.06, 0.06, len, len / 2, 0.74, 0, { r: [0, 0, PI / 2], seg: 7 }));
  return it;
}
