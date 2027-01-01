import * as THREE from 'three';
import { Geo, geo, ownMat, sprite, viewMat } from './geo';
import { Item, anim, ease, env, calm, wait } from './core';
import { shade, tex } from './textures';
import { play } from './sound';

const PI = Math.PI;
const lerp = THREE.MathUtils.lerp;
type V3 = [number, number, number];
const pick = <T,>(a: T[], i: number) => a[((i % a.length) + a.length) % a.length];
const grp = (...o: THREE.Object3D[]) => {
  const g = new THREE.Group();
  g.add(...o);
  return g;
};

/* ------------------------------------------------ light sources */
export type Lit = Item & { toggle: (to?: boolean) => void; dim: (v: number) => void };
export function lit(it: Item, glass: Geo, at: V3, halo = 1.5, power = 9, color = '#ffc57a', parent: THREE.Object3D = it.g): Lit {
  const m = ownMat('');
  const mesh = glass.build(m);
  const h = sprite('glow', halo, true);
  h.position.set(...at);
  parent.add(mesh, h);
  const lamp = (it.lamp = { at: h, power, on: 1, color });
  const seed = Math.random() * 9;
  it.tick((t) => {
    const f = lamp.on * (0.95 + 0.05 * Math.sin(t * 6 + seed) * (calm ? 0 : 1));
    m.userData.u.uGlow.value = f * 1.5;
    (h.material as THREE.SpriteMaterial).opacity = f * lerp(0.45, 0.95, env.night);
  });
  const o = it as Lit;
  o.dim = (v) => {
    const a = lamp.on;
    anim(0.5, (k) => (lamp.on = lerp(a, v, k)), ease.out, undefined, lamp);
  };
  o.toggle = (to) => o.dim((to ?? lamp.on < 0.5) ? 1 : 0);
  return o;
}

export function lantern(kind: 'fanous' | 'brass' | 'paper' | 'copper' | 'kerosene' = 'fanous', drop = 0.8, c = '#b98236') {
  const names = { fanous: 'الفانوس', brass: 'النجفة النحاس', paper: 'لمبة الورق', copper: 'لمبة النحاس', kerosene: 'لمبة الجاز' };
  const it = new Item(names[kind], 'chime');
  const h = new THREE.Group();
  it.g.add(h);
  const g = geo();
  g.cyl('#5c4029', 0.008, 0.008, drop, 0, -drop, 0, { seg: 5 });
  const y = -drop;
  let glass = geo();
  if (kind === 'fanous' || kind === 'kerosene') {
    g.tor(c, 0.04, 0.01, 0, y + 0.0, 0).cyl(c, 0.03, 0.13, 0.11, 0, y - 0.13, 0, { seg: 8 }).cyl(shade(c, -0.15), 0.145, 0.145, 0.025, 0, y - 0.15, 0, { seg: 8 });
    for (let i = 0; i < 8; i++) {
      const a = (i / 8) * PI * 2;
      g.tube(c, [[Math.sin(a) * 0.13, y - 0.14, Math.cos(a) * 0.13], [Math.sin(a) * 0.1, y - 0.4, Math.cos(a) * 0.1]], 0.009, { seg: 4 });
    }
    g.cyl(c, 0.115, 0.08, 0.05, 0, y - 0.44, 0, { seg: 8 }).sph(c, 0.025, 0, y - 0.45, 0, { seg: 6 });
    glass = geo().cyl('#ffdf9a', 0.12, 0.092, 0.25, 0, y - 0.4, 0, { seg: 8, glow: 1 });
  } else if (kind === 'brass') {
    g.sph(c, 0.07, 0, y - 0.02, 0).lathe(c, [[0.04, 0], [0.16, 0.05], [0.3, 0.18], [0.31, 0.2], [0.28, 0.2]], 0, y - 0.3, 0, { seg: 20 });
    for (let i = 0; i < 3; i++) {
      const a = (i / 3) * PI * 2;
      g.tube(c, [[0, y, 0], [Math.sin(a) * 0.29, y - 0.11, Math.cos(a) * 0.29]], 0.007, { seg: 4 });
    }
    g.sph(c, 0.035, 0, y - 0.32, 0);
    glass = geo().sph('#ffe3a4', 0.13, 0, y - 0.1, 0, { s: [1, 0.9, 1], glow: 1 });
  } else if (kind === 'paper') {
    g.cyl('#6b4a34', 0.05, 0.05, 0.02, 0, y, 0);
    glass = geo().sph('#ffedc0', 0.2, 0, y - 0.19, 0, { s: [1, 0.95, 1], glow: 0.9, seg: 16 });
    for (let i = -2; i <= 2; i++) g.tor('#c9a877', Math.sqrt(1 - (i * 0.33) ** 2) * 0.203, 0.004, 0, y - 0.19 + i * 0.064, 0, { r: [PI / 2, 0, 0] });
    g.cyl('#6b4a34', 0.05, 0.05, 0.02, 0, y - 0.4, 0);
  } else {
    g.lathe('#c4703a', [[0.2, 0], [0.19, 0.03], [0.1, 0.12], [0.03, 0.16]], 0, y - 0.16, 0);
    glass = geo().sph('#ffe3a4', 0.07, 0, y - 0.16, 0, { glow: 1 });
  }
  h.add(g.build());
  const l = lit(it, glass, [0, y - 0.26, 0], 1.7, 10, '#ffc57a', h);
  it.tick((t) => {
    if (!h.userData.busy) h.rotation.x = Math.sin(t * 0.9 + drop * 9) * 0.025 * (calm ? 0 : 1);
  });
  return it.on(() => {
    l.toggle();
    it.swing(h, 'z', 0.35, 2.2);
    return l.lamp!.on < 0.5 ? 'نوّر المكان' : 'انطفى';
  });
}

/* ------------------------------------------------ seats */
/** long bench with mattress and back cushions */
export function diwan(w: number, o: { h?: number; base?: string; baseTex?: string; seat: string; cush: string[]; n?: number; d?: number; name?: string; note?: string; arms?: string } ) {
  const { h = 0.24, base = '#9a6b42', d = 0.82, n = Math.max(2, Math.round(w / 0.62)) } = o;
  const it = new Item(o.name ?? 'الكنبة', 'cloth', o.note);
  const g = geo();
  if (h > 0.03) g.rbox(o.baseTex ? '#fff' : base, w, h, d, 0, 0, 0, { tex: o.baseTex, uv: 0.5, round: 0.03 });
  if (o.arms) for (const s of [-1, 1]) {
    g.rbox(o.arms, 0.08, 0.56, d * 0.98, s * (w / 2 - 0.02), h * 0.5, 0, { round: 0.03 }).sph(o.arms, 0.06, s * (w / 2 - 0.02), h * 0.5 + 0.58, d * 0.44);
    g.rbox(o.arms, w, 0.5, 0.07, 0, h, -d / 2 + 0.02, { round: 0.03 });
  }
  g.rbox('#fff', w - (o.arms ? 0.14 : 0), 0.15, d * 0.97, 0, h, 0.01, { tex: o.seat, uv: 1.4, round: 0.06, seg: 3 });
  it.add(g);
  const cs: THREE.Object3D[] = [];
  const cw = (w - (o.arms ? 0.2 : 0.06)) / n;
  for (let i = 0; i < n; i++) {
    const c = geo().rbox('#fff', cw * 0.94, 0.38, 0.17, 0, 0, 0, { tex: pick(o.cush, i), uv: 1.9, round: 0.075, seg: 3, r: [-0.16, 0, ((i * 37) % 5) * 0.012 - 0.024] }).build();
    cs.push(it.add(c, -w / 2 + (o.arms ? 0.1 : 0.03) + cw * (i + 0.5), h + 0.13, -d / 2 + 0.16));
  }
  return it.on(() => cs.forEach((c, i) => wait(i * 0.07, () => it.hop(0.24, c))));
}

export function pouf(t: string, r = 0.27, h = 0.28, name = 'البوف') {
  const it = new Item(name, 'cloth');
  it.add(geo().lathe('#fff', [[r * 0.6, 0], [r * 0.96, h * 0.16], [r, h * 0.5], [r * 0.94, h * 0.84], [r * 0.5, h], [0, h * 1.02]], 0, 0, 0, { tex: t, seg: 20 }).sph('#8a5a3a', 0.025, 0, h, 0));
  return it.on(() => it.hop(0.3));
}

export function zabuton(t: string, w = 0.58) {
  const it = new Item('شلتة أرضي', 'cloth');
  it.add(geo().rbox('#fff', w, 0.085, w, 0, 0, 0, { tex: t, uv: 1.6, round: 0.04, seg: 3 }));
  return it;
}

export function chair(c = '#8d5c37', t = 'fab:cross:#a8485a:#d98f95') {
  const it = new Item('الكرسي', 'wood');
  const g = geo();
  for (const x of [-0.2, 0.2]) {
    g.box(c, 0.05, 0.42, 0.05, x, 0, 0.19).rbox(c, 0.05, 0.98, 0.05, x, 0, -0.2, { r: [-0.07, 0, 0], round: 0.015 });
  }
  g.rbox(c, 0.47, 0.06, 0.47, 0, 0.4, 0).rbox('#fff', 0.41, 0.06, 0.4, 0, 0.45, 0.01, { tex: t, uv: 2, round: 0.025 });
  g.rbox(c, 0.45, 0.07, 0.045, 0, 0.9, -0.265).rbox('#fff', 0.35, 0.28, 0.04, 0, 0.59, -0.245, { tex: t, uv: 2, r: [-0.07, 0, 0], round: 0.015 });
  it.add(g);
  return it.on(() => {
    it.spin(it.g, 'y', 1, 1.1);
    it.hop(0.14);
  });
}

export function rocker(c = '#8d5c37') {
  const it = new Item('كرسي هزّاز', 'wood');
  const g = geo();
  for (const x of [-0.24, 0.24]) {
    g.tube(c, [[x, 0.09, -0.48], [x, 0.015, -0.15], [x, 0.015, 0.15], [x, 0.1, 0.45]], 0.025, { seg: 6 });
    g.box(c, 0.045, 0.56, 0.045, x, 0.02, 0.2).box(c, 0.045, 1.05, 0.045, x, 0.02, -0.18, { r: [-0.2, 0, 0] }).rbox(c, 0.07, 0.035, 0.48, x, 0.58, 0.0);
  }
  g.rbox('#d9b577', 0.48, 0.05, 0.44, 0, 0.36, 0, {});
  for (let i = 0; i < 4; i++) g.rbox(c, 0.06, 0.62, 0.025, -0.165 + i * 0.11, 0.42, -0.25, { r: [-0.2, 0, 0] });
  it.add(g);
  it.g.rotation.x = 0;
  it.tick((t) => {
    if (!it.g.userData.go && !calm) it.g.rotation.x = Math.sin(t * 1.1) * 0.02;
  });
  return it.on(() => {
    it.g.userData.go = 1;
    anim(4, (k) => (it.g.rotation.x = Math.sin(k * 34) * 0.24 * (1 - k)), ease.lin, () => (it.g.userData.go = 0), it.g);
    return 'هزّة هزّتين…';
  });
}

export function jhoola(t: string) {
  const it = new Item('المرجيحة', 'metal', 'اسمها جهولا، وبتبقى جوّه البيت نفسه');
  const h = new THREE.Group();
  h.position.y = 2.5;
  const g = geo();
  for (const x of [-0.62, 0.62]) for (const z of [-0.24, 0.24]) g.tube('#c29543', [[x * 0.9, 0, 0], [x, -2.05, z]], 0.013, { seg: 5 });
  g.rbox('#8d5c37', 1.4, 0.08, 0.6, 0, -2.13, 0).rbox('#fff', 1.3, 0.09, 0.54, 0, -2.05, 0, { tex: t, uv: 1.5, round: 0.04 });
  g.rbox('#fff', 0.42, 0.34, 0.15, -0.38, -1.96, -0.16, { tex: 'fab:diamond:#3f6f95:#e9c27a:#f6ecd4', uv: 2, round: 0.07, seg: 3, r: [-0.2, 0, 0] });
  h.add(g.build());
  it.g.add(h);
  it.tick((t2) => {
    if (!h.userData.go) h.rotation.x = Math.sin(t2 * 1.2) * 0.03 * (calm ? 0 : 1);
  });
  return it.on(() => {
    h.userData.go = 1;
    anim(5, (k) => (h.rotation.x = Math.sin(k * 22) * 0.34 * (1 - k)), ease.lin, () => (h.userData.go = 0), h);
  });
}

/* ------------------------------------------------ tables and what is on them */
export function table(o: { r?: number; h?: number; c?: string; kind?: 'round' | 'oct' | 'rect' | 'low'; w?: number; d?: number; cloth?: string; top?: string } = {}) {
  const { r = 0.48, h = 0.34, c = '#8d5c37', kind = 'round', w = 1, d = 0.62 } = o;
  const it = new Item('الطربيزة', 'wood');
  const g = geo();
  if (kind === 'round') {
    g.cyl(c, r, r * 0.97, 0.05, 0, h - 0.05, 0, { seg: 26 }).tor(shade(c, -0.15), r, 0.018, 0, h - 0.005, 0, { r: [PI / 2, 0, 0], seg: 30 });
    for (let i = 0; i < 4; i++) {
      const a = (i / 4) * PI * 2 + 0.78;
      g.tube(shade(c, -0.1), [[Math.cos(a) * r * 0.55, h - 0.05, Math.sin(a) * r * 0.55], [Math.cos(a) * r * 0.75, h * 0.5, Math.sin(a) * r * 0.75], [Math.cos(a) * r * 0.7, 0, Math.sin(a) * r * 0.7]], 0.026, { seg: 6 });
    }
  } else if (kind === 'oct') {
    g.cyl(c, r, r, 0.055, 0, h - 0.055, 0, { seg: 8 }).cyl('#fff', r * 0.84, r * 0.84, h - 0.06, 0, 0, 0, { seg: 8, tex: `fab:diamond:${c}:#ecd5a2:#4d2f1d`, uv: 2.6 }).cyl('#ecd5a2', r * 0.62, r * 0.62, 0.006, 0, h, 0, { seg: 8 }).cyl(shade(c, -0.1), r * 0.5, r * 0.5, 0.01, 0, h, 0, { seg: 8 });
  } else {
    g.rbox(c, w, 0.06, d, 0, h - 0.06, 0, { round: 0.02 });
    for (const x of [-1, 1]) for (const z of [-1, 1]) g.box(shade(c, -0.1), 0.06, h - 0.05, 0.06, x * (w / 2 - 0.07), 0, z * (d / 2 - 0.07));
    if (kind === 'rect') g.box(shade(c, -0.05), w - 0.14, 0.08, d - 0.14, 0, h - 0.14, 0);
    if (o.cloth) g.box('#fff', w * 0.42, 0.012, d + 0.03, 0, h, 0, { tex: o.cloth, uv: 1.6 }).box('#fff', w * 0.42, 0.2, 0.012, 0, h - 0.19, d / 2 + 0.01, { tex: o.cloth, uv: 1.6 });
    if (o.top) g.rbox('#fff', w + 0.34, 0.07, d + 0.34, 0, h - 0.13, 0, { tex: o.top, uv: 1.3, round: 0.03 }).rbox('#fff', w + 0.36, h - 0.13, d + 0.36, 0, 0, 0, { tex: o.top, uv: 1.3, round: 0.05 });
  }
  it.add(g);
  return it.on(() => {
    it.swing(it.g, 'z', 0.05, 0.9, 4);
  });
}

const cup = (g: Geo, c: string, x: number, z: number, y = 0.03, s = 1) => g.lathe(c, [[0.022 * s, 0], [0.038 * s, 0.03 * s], [0.042 * s, 0.065 * s], [0.036 * s, 0.065 * s], [0.03 * s, 0.05 * s], [0, 0.05 * s]], x, y, z, { seg: 12 });

export function pourSet(kind: 'tea' | 'dallah' | 'jabana' | 'mint' | 'matcha' | 'turk') {
  const info = {
    tea: ['صينية الشاي', 'شاي بالنعناع، مظبوط'],
    dallah: ['الدلّة', 'قهوة عربية بالهيل'],
    jabana: ['الجَبَنة', 'قهوة بالزنجبيل على الطريقة السودانية'],
    mint: ['برّاد الأتاي', 'الأتاي بيتصب من فوق عشان الرغوة'],
    matcha: ['إبريق الشاي', 'شاي أخضر هادي'],
    turk: ['الشاي التركي', 'كوباية رفيعة على شكل وردة توليب'],
  }[kind];
  const it = new Item(info[0], 'clay', info[1]);
  const pc = { tea: '#4f7fa0', dallah: '#d0a040', jabana: '#9c4f30', mint: '#cfc9bd', matcha: '#5d6a58', turk: '#c9803a' }[kind];
  const tray = kind === 'matcha' ? '#7a5132' : '#cfa45a';
  const g = geo().cyl(tray, 0.29, 0.27, 0.02, 0, 0, 0, { seg: 24 }).tor(shade(tray, -0.2), 0.29, 0.012, 0, 0.02, 0, { r: [PI / 2, 0, 0], seg: 26 });
  const cc = kind === 'mint' || kind === 'turk' ? '#c76a3a' : kind === 'tea' ? '#b5562f' : '#f7efdc';
  [[0.15, 0.08], [0.06, 0.18], [-0.1, 0.15]].forEach(([x, z]) => cup(g, cc, x, z, 0.022));
  if (kind === 'dallah' || kind === 'tea') g.sph('#6a3d24', 0.022, 0.19, 0.035, -0.06, { seg: 6 }).sph('#7d4a2c', 0.022, 0.16, 0.035, -0.1, { seg: 6 }).sph('#6a3d24', 0.022, 0.21, 0.035, -0.11, { seg: 6 });
  it.add(g);
  const p = geo();
  if (kind === 'dallah') {
    p.lathe(pc, [[0.07, 0], [0.085, 0.03], [0.045, 0.13], [0.055, 0.19], [0.06, 0.22], [0.02, 0.3], [0, 0.34]], 0, 0, 0);
    p.tube(pc, [[0.045, 0.2, 0], [0.11, 0.2, 0], [0.16, 0.235, 0]], [0.026, 0.02, 0.006], { seg: 7 }).tube('#5c3a22', [[-0.05, 0.2, 0], [-0.14, 0.21, 0], [-0.13, 0.1, 0], [-0.065, 0.06, 0]], 0.011, { seg: 6 });
  } else if (kind === 'jabana') {
    p.sph(pc, 0.085, 0, 0.085, 0, { s: [1, 0.95, 1] }).cyl(pc, 0.022, 0.03, 0.14, 0, 0.15, 0).tor('#e0b25a', 0.032, 0.014, 0, 0.17, 0, { r: [PI / 2, 0, 0] }).tube(pc, [[0.06, 0.1, 0], [0.13, 0.16, 0]], [0.022, 0.012], { seg: 6 }).tor('#c9a45a', 0.09, 0.03, 0, 0.02, 0, { r: [PI / 2, 0, 0] });
  } else {
    p.lathe(pc, [[0.05, 0], [0.095, 0.03], [0.105, 0.09], [0.06, 0.15], [0.045, 0.16], [0, 0.18]], 0, 0, 0).sph(shade(pc, -0.2), 0.018, 0, 0.19, 0, { seg: 8 });
    p.tube(pc, [[0.08, 0.06, 0], [0.14, 0.09, 0], [0.17, 0.15, 0]], [0.024, 0.016, 0.01], { seg: 7 }).tube(shade(pc, -0.2), [[-0.08, 0.13, 0], [-0.16, 0.13, 0], [-0.15, 0.05, 0], [-0.095, 0.04, 0]], 0.011, { seg: 6 });
  }
  const pot = it.add(p, -0.08, 0.022, -0.06);
  const st = new THREE.Object3D();
  st.position.set(0.05, 0.16, 0.05);
  it.g.add(st);
  return it.on(() => {
    anim(1.9, (k) => {
      const q = Math.sin(Math.min(1, k * 1.15) * PI);
      pot.position.y = 0.022 + q * (kind === 'mint' ? 0.4 : 0.22);
      pot.position.x = -0.08 + q * 0.02;
      pot.rotation.z = -q * 0.75;
    }, ease.lin, () => {
      pot.position.set(-0.08, 0.022, -0.06);
      pot.rotation.z = 0;
    }, pot);
    wait(0.6, () => {
      play('water');
      it.fxAt('puff', st, { n: 7, up: 0.45, out: 0.06, g: 0.1, size: 0.17, d: 1.9, op: 0.8, grow: 0.9, spread: 0.12 });
    });
  });
}

export function fruit() {
  const it = new Item('طبق الفاكهة', 'clay');
  const g = geo().lathe('#3f7a8c', [[0.08, 0], [0.17, 0.05], [0.18, 0.07], [0.15, 0.06], [0, 0.04]], 0, 0, 0);
  it.add(g);
  const f = [['#e08a3a', -0.06, 0.02], ['#d9a53c', 0.06, 0.04], ['#b8413a', 0, -0.06], ['#8aa04a', 0.02, 0.07]].map(([c, x, z]) => it.add(geo().sph(c as string, 0.052, 0, 0, 0, { seg: 10 }).cyl('#5c4029', 0.005, 0.005, 0.025, 0, 0.045, 0, { seg: 4 }), x as number, 0.09, z as number));
  return it.on(() => f.forEach((o, i) => wait(i * 0.08, () => it.hop(0.3, o))));
}

export function vase(c = '#3f7f95', fl = ['#e28a8f', '#f2c868', '#f5efe0']) {
  const it = new Item('فازة الورد', 'clay');
  const g = geo().lathe(c, [[0.04, 0], [0.075, 0.05], [0.07, 0.11], [0.035, 0.16], [0.045, 0.19]], 0, 0, 0);
  const s = geo();
  for (let i = 0; i < 6; i++) {
    const a = i * 1.05, r = 0.05 + (i % 3) * 0.022, y = 0.32 + (i % 2) * 0.07;
    s.tube('#5f8a4f', [[0, 0.14, 0], [Math.cos(a) * r, y, Math.sin(a) * r]], 0.007, { seg: 4 }).sph(pick(fl, i), 0.04, Math.cos(a) * r, y, Math.sin(a) * r, { s: [1, 0.8, 1], seg: 8 }).sph('#e0a040', 0.016, Math.cos(a) * r * 1.2, y + 0.022, Math.sin(a) * r * 1.2, { seg: 6 });
  }
  it.add(g);
  const st = it.add(s);
  return it.on(() => {
    it.swing(st, 'z', 0.25, 1.4);
    it.fx('leaf:' + fl[0], 0.35, { n: 6, g: -0.6, up: 0.6, size: 0.1 });
  });
}

/* ------------------------------------------------ rugs (ripple like cloth) */
export function rug(key: string, w = 2, d = 1.4, name = 'السجادة', note = '') {
  const it = new Item(name, 'cloth', note);
  const g0 = new THREE.PlaneGeometry(d, w, 14, 20);
  g0.rotateX(-PI / 2);
  g0.rotateY(PI / 2);
  const gg = geo().raw(g0, '#fff', 0, 0, 0, { tex: key });
  const m = gg.build() as THREE.Mesh;
  m.castShadow = false;
  it.add(m, 0, 0.016, 0);
  const fr = geo();
  const n = Math.round(d / 0.07);
  for (const s of [-1, 1]) for (let i = 0; i < n; i++) fr.box('#f3e6c8', 0.07, 0.006, 0.016, s * (w / 2 + 0.03), 0.01, -d / 2 + ((i + 0.5) * d) / n);
  const fm = it.add(fr) as THREE.Mesh;
  fm.castShadow = false;
  const pos = g0.attributes.position, base = pos.array.slice() as Float32Array;
  return it.on(() => {
    anim(1.5, (k) => {
      for (let i = 0; i < pos.count; i++) {
        const x = base[i * 3], e = (x / w + 0.5 - k * 1.7 + 0.35) * 4.2;
        pos.setY(i, base[i * 3 + 1] + Math.exp(-e * e) * 0.17 * (1 - k * 0.6) * (1 + Math.cos(base[i * 3 + 2] * 2) * 0.3));
      }
      pos.needsUpdate = true;
      g0.computeVertexNormals();
    }, ease.lin, () => {
      (pos.array as Float32Array).set(base);
      pos.needsUpdate = true;
    }, it);
    it.fx('puff', 0.1, { n: 5, size: 0.3, up: 0.3, out: 0.7, op: 0.5 });
  });
}

export function roundRug(key: string, r = 0.9) {
  const it = new Item('سجادة مدوّرة', 'cloth');
  const m = geo().disc('#fff', r, 0, 0.02, 0, { tex: key, seg: 40 }).cyl('#8a3f26', r, r, 0.016, 0, 0, 0, { seg: 40 }).build();
  it.add(m);
  return it.on(() => {
    it.spin(it.g, 'y', 1, 1.6);
  });
}

/* ------------------------------------------------ openings */
export type WinKind = 'shutter' | 'arch' | 'lattice' | 'shoji' | 'qamariya' | 'plain';
/** sits inside a wall opening; origin = bottom centre of the opening on the inner wall face */
export function win(w: number, h: number, kind: WinKind, c = '#8a5a36', o: { arch?: boolean; thick?: number; leaf?: string; name?: string; note?: string } = {}) {
  const names: Record<WinKind, string> = { shutter: 'الشباك', arch: 'شباك بقوس', lattice: 'الشناشيل', shoji: 'باب الشوجي', qamariya: 'شباك القمرية', plain: 'الشباك' };
  const it = new Item(o.name ?? names[kind], kind === 'shoji' ? 'paper' : 'door', o.note ?? { lattice: 'خشب مخروط بيكسر الشمس', shoji: 'ورق أرز على إطار خشب', qamariya: 'جبس وزجاج ملوّن فوق الشباك', shutter: '', arch: '', plain: '' }[kind]);
  const t = o.thick ?? 0.3;
  const hh = kind === 'qamariya' ? h * 0.68 : o.arch ? h - w * 0.5 : h;
  const v = new THREE.Mesh(new THREE.PlaneGeometry(w, h), viewMat());
  v.position.set(0, h / 2, -t + 0.02);
  it.g.add(v);
  const g = geo();
  g.box(c, w + 0.16, 0.07, 0.16, 0, -0.07, 0.03);
  for (const s of [-1, 1]) g.box(c, 0.06, hh, 0.1, s * (w / 2 - 0.03), 0, -0.04);
  if (o.arch || kind === 'qamariya') {
    if (kind === 'qamariya') g.box(c, w, 0.06, 0.12, 0, hh, -0.04);
    else g.raw(new THREE.TorusGeometry(w / 2 - 0.03, 0.04, 6, 18, PI), c, 0, hh, -0.04);
  } else g.box(c, w + 0.1, 0.07, 0.13, 0, hh - 0.02, 0);
  it.add(g);
  if (kind === 'qamariya') {
    const sh = new THREE.CircleGeometry(w / 2, 20, 0, PI);
    const q = geo().raw(sh, '#fff', 0, hh + 0.05, -0.06, { tex: 'stained', glow: 0.75 });
    const uv = sh.attributes.uv;
    for (let i = 0; i < uv.count; i++) uv.setY(i, (uv.getY(i) - 0.5) * 2);
    it.add(q);
  }
  const L = new THREE.Group(), R = new THREE.Group();
  const zz = kind === 'shoji' ? -0.05 : 0.02;
  L.position.set(-w / 2 + 0.02, 0, zz);
  R.position.set(w / 2 - 0.02, 0, zz);
  const leaf = (s: number) => {
    const q = geo();
    const lw = w / 2 - 0.03;
    const lc = o.leaf ?? c;
    if (kind === 'lattice') q.box('#fff', lw, hh - 0.04, 0.035, (s * lw) / 2, 0.02, 0, { tex: 'lattice:' + c, uv: 1.9, glow: 0.14 }).box(c, lw, 0.05, 0.05, (s * lw) / 2, 0.02, 0).box(c, lw, 0.05, 0.05, (s * lw) / 2, hh * 0.5, 0).box(c, lw, 0.05, 0.05, (s * lw) / 2, hh - 0.08, 0);
    else if (kind === 'shoji') q.box('#fff', lw, hh - 0.04, 0.03, (s * lw) / 2, 0.02, 0, { tex: 'shoji', glow: 0.3 });
    else if (kind === 'shutter') {
      q.rbox(lc, lw, hh - 0.05, 0.035, (s * lw) / 2, 0.02, 0, { round: 0.01 });
      for (let i = 0; i < 7; i++) q.box(shade(lc, 0.16), lw - 0.09, 0.035, 0.02, (s * lw) / 2, 0.1 + (i * (hh - 0.2)) / 7, 0.018, { r: [0.5, 0, 0] });
    } else {
      // glazed leaf
      for (const x of [0.025, lw - 0.025]) q.box(c, 0.045, hh - 0.04, 0.04, s * x, 0.02, 0);
      for (const y of [0.02, (hh - 0.04) * 0.34, (hh - 0.04) * 0.67, hh - 0.07]) q.box(c, lw, 0.035, 0.035, (s * lw) / 2, y, 0);
    }
    return q.build();
  };
  L.add(leaf(1));
  R.add(leaf(-1));
  it.g.add(L, R);
  let open = kind === 'shutter';
  const set = (k: number) => {
    if (kind === 'shoji') {
      L.position.x = -w / 2 + 0.02 - k * w * 0.36;
      R.position.x = w / 2 - 0.02 + k * w * 0.36;
      L.position.z = R.position.z = zz + k * 0.1;
    } else {
      const a = kind === 'shutter' ? 2.55 : 1.35;
      L.rotation.y = -k * a;
      R.rotation.y = k * a;
    }
  };
  set(open ? 1 : 0);
  const ctl = it as Item & { setOpen: (o: boolean) => void };
  ctl.setOpen = (to) => {
    if (to === open) return;
    open = to;
    anim(0.9, (k) => set(to ? k : 1 - k), ease.io, undefined, L);
  };
  return Object.assign(ctl.on(() => {
    ctl.setOpen(!open);
    return open ? (env.isNight() ? 'هوا الليل لطيف' : 'نور الشمس داخل') : undefined;
  }), { setOpen: ctl.setOpen });
}

export function door(w: number, h: number, c: string, o: { arch?: boolean; thick?: number; studs?: boolean; frame?: string; open?: number; name?: string; note?: string } = {}) {
  const it = new Item(o.name ?? 'الباب', 'door', o.note);
  const t = o.thick ?? 0.3;
  const v = new THREE.Mesh(new THREE.PlaneGeometry(w * 1.25, h * 1.02), viewMat());
  v.position.set(0, h * 0.51, -t - 0.25);
  if (t > 0.15) it.g.add(v);
  const fr = o.frame ?? shade(c, -0.25);
  const hh = o.arch ? h - w / 2 : h;
  const g = geo();
  for (const s of [-1, 1]) g.box(fr, 0.07, hh, 0.14, s * (w / 2 + 0.01), 0, -0.05);
  if (o.arch) g.raw(new THREE.TorusGeometry(w / 2 + 0.01, 0.045, 6, 18, PI), fr, 0, hh, -0.03);
  else g.box(fr, w + 0.2, 0.1, 0.18, 0, h, -0.03);
  g.box('#cdb083', w + 0.1, 0.04, t, 0, -0.005, -t / 2);
  it.add(g);
  const H = new THREE.Group();
  H.position.set(-w / 2 + 0.03, 0, -0.03);
  const sh = new THREE.Shape();
  const lw = w - 0.07;
  sh.moveTo(0, 0.02);
  sh.lineTo(lw, 0.02);
  sh.lineTo(lw, hh - 0.01);
  if (o.arch) sh.absarc(lw / 2, hh - 0.01, lw / 2, 0, PI, false);
  else sh.lineTo(0, hh - 0.01);
  const q = geo().ext(c, sh, 0.05, 0, 0, -0.025);
  for (const [y, k] of [[0.12, 0.36], [0.54, 0.34]]) for (const x of [0.09, 0.53]) q.rbox(shade(c, 0.12), lw * 0.38, hh * k, 0.015, lw * (x + 0.19), hh * y, 0.03, { round: 0.006 }).rbox(shade(c, 0.12), lw * 0.38, hh * k, 0.015, lw * (x + 0.19), hh * y, -0.03, { round: 0.006 });
  if (o.studs) for (let i = 0; i < 7; i++) for (const x of [0.08, 0.5, 0.92]) q.sph('#2f2a2a', 0.016, lw * x, 0.14 + i * hh * 0.13, 0.034, { seg: 6 });
  q.tor('#c29543', 0.045, 0.012, lw - 0.1, hh * 0.5, 0.045).tor('#c29543', 0.045, 0.012, lw - 0.1, hh * 0.5, -0.045);
  H.add(q.build());
  it.g.add(H);
  let open = o.open ?? 0;
  H.rotation.y = -open * 1.75;
  return it.on(() => {
    const a = open, b = open > 0.5 ? 0 : 1;
    open = b;
    anim(1, (k) => (H.rotation.y = -lerp(a, b, k) * 1.75), ease.io, undefined, H);
    return b ? 'اتفضّل' : undefined;
  });
}

/* ------------------------------------------------ on the walls */
export function plates(n = 3, keys = ['plate:#2f6a9c', 'plate:#3f7f78', 'plate:#b5562f'], r = 0.15, vertical = false) {
  const it = new Item(keys[0].startsWith('basket') ? 'أطباق خوص' : 'الأطباق المرسومة', 'clay', keys[0].startsWith('basket') ? 'جدل سعف وقش بالإيد' : '');
  const a: THREE.Object3D[] = [];
  for (let i = 0; i < n; i++) {
    const g = new THREE.CylinderGeometry(r, r * 0.8, 0.025, 20);
    g.rotateX(PI / 2);
    const p = geo().raw(g, '#e9dcc0', 0, 0, 0);
    p.raw(new THREE.CircleGeometry(r * 0.98, 24), '#fff', 0, 0, 0.0135, { tex: pick(keys, i) });
    const x = vertical ? 0 : (i - (n - 1) / 2) * r * 2.35;
    a.push(it.add(p, x, vertical ? -(i - (n - 1) / 2) * r * 2.35 : ((i % 2) * 2 - 1) * r * 0.3, 0.03));
  }
  return it.on(() => a.forEach((p, i) => wait(i * 0.1, () => it.spin(p, 'z', 1, 1))));
}

/** shelf with small things on it; also used inside wall niches */
export function shelf(w: number, c = '#8a5a36', seed = 0, rows = 1, plank = true, gap = 0.42) {
  const it = new Item(rows > 1 ? 'الرفوف' : 'الرف', 'clay');
  const g = geo();
  const th: THREE.Object3D[] = [];
  const cols = ['#4f8c9c', '#c9703f', '#e3b352', '#7f9a62', '#a8433a', '#efe2c4', '#5d6f9a'];
  for (let r = 0; r < rows; r++) {
    const y = r * gap;
    if (plank) g.rbox(c, w, 0.045, 0.24, 0, y - 0.045, 0.12, { round: 0.01 });
    const n = Math.max(2, Math.floor(w / 0.21));
    for (let i = 0; i < n; i++) {
      const k = (i * 5 + r * 3 + seed * 7) % 6, col = pick(cols, i * 2 + r + seed);
      const x = -w / 2 + ((i + 0.5) * w) / n;
      const q = geo();
      if (k === 0) q.lathe(col, [[0.035, 0], [0.062, 0.05], [0.05, 0.11], [0.025, 0.15], [0.034, 0.17]], 0, 0, 0, { seg: 12 });
      else if (k === 1) {
        const pg = new THREE.CylinderGeometry(0.085, 0.07, 0.018, 18);
        pg.rotateX(PI / 2 - 0.16);
        q.raw(pg, '#f0e5ca', 0, 0.088, -0.03).raw(new THREE.CircleGeometry(0.08, 18), '#fff', 0, 0.09, -0.018, { tex: 'plate:' + col, r: [-0.16, 0, 0] });
      } else if (k === 2) cup(q, col, 0, 0, 0, 1.5);
      else if (k === 3) q.sph(col, 0.055, 0, 0.05, 0, { s: [1, 0.9, 1], seg: 10 }).cyl(col, 0.02, 0.025, 0.06, 0, 0.09, 0, { seg: 8 });
      else if (k === 4) for (let b = 0; b < 3; b++) q.box(pick(cols, b + i), 0.03, 0.14 + b * 0.012, 0.1, -0.035 + b * 0.034, 0, 0);
      else q.cyl('#b5623c', 0.045, 0.034, 0.07, 0, 0, 0, { seg: 10 }).sph('#7f9f5a', 0.055, 0, 0.11, 0, { seg: 8 }).sph('#8fb068', 0.035, 0.03, 0.15, 0, { seg: 7 });
      th.push(it.add(q, x, y, plank ? 0.12 : -0.14));
    }
  }
  it.add(g);
  return it.on(() => th.forEach((o, i) => wait(i * 0.045, () => it.hop(0.1, o))));
}

export function picture(k = 0, w = 0.44, h = 0.56, c = '#8a5a36') {
  const it = new Item('اللوحة', 'paper');
  const H = new THREE.Group();
  H.position.y = h * 0.72;
  const g = geo().rbox(c, w + 0.08, h + 0.08, 0.04, 0, -h * 0.72 - h / 2 - 0.04, 0.02, { round: 0.012 }).tube('#6a4a34', [[-w * 0.3, -h * 0.68, 0.03], [0, -h * 0.5, 0.02], [w * 0.3, -h * 0.68, 0.03]], 0.005, { seg: 4 });
  H.add(g.build());
  const ps = [0, 1, 2, 3, 4, 5].map((i) => {
    const m = geo().pl('#fff', w, h, 0, -h * 0.72, 0.046, { tex: 'pic:' + i }).build();
    m.visible = i === k;
    H.add(m);
    return m;
  });
  it.g.add(H);
  let i = k;
  return it.on(() => {
    it.swing(H, 'z', 0.22, 1.5);
    wait(0.18, () => {
      ps[i].visible = false;
      i = (i + 1) % 6;
      ps[i].visible = true;
    });
  });
}

export function scroll() {
  const it = new Item('الكاكيمونو', 'paper', 'لوحة معلّقة في ركن التوكونوما');
  const H = new THREE.Group();
  H.position.y = 1.3;
  H.add(geo().pl('#fff', 0.5, 1.1, 0, -0.6, 0.03, { tex: 'scroll' }).build());
  const rod = geo().cyl('#5c3a22', 0.022, 0.022, 0.62, 0.31, -1.15, 0.035, { r: [0, 0, PI / 2] }).build();
  const rod2 = geo().cyl('#5c3a22', 0.02, 0.02, 0.6, 0.3, -0.04, 0.035, { r: [0, 0, PI / 2] }).build();
  H.add(rod, rod2);
  it.g.add(H);
  return it.on(() => it.swing(H, 'x', 0.1, 1.6));
}

export function ristra() {
  const it = new Item('حزمة الشطة', 'leaf', 'ريسترا، بتتعلّق تنشف في الشمس');
  const g = geo();
  g.cyl('#8a6a42', 0.008, 0.008, 0.12, 0, -0.1, 0.06, { seg: 4 });
  for (let i = 0; i < 22; i++) {
    const a = i * 2.4, y = -0.12 - i * 0.032, r = 0.055 + Math.sin((i / 22) * PI) * 0.03;
    g.tube(pick(['#b8302a', '#cf4630', '#98261f'], i), [[Math.cos(a) * r * 0.3, y, 0.07 + Math.sin(a) * r * 0.3], [Math.cos(a) * r, y - 0.05, 0.07 + Math.sin(a) * r], [Math.cos(a) * r * 1.1, y - 0.11, 0.07 + Math.sin(a) * r]], [0.018, 0.02, 0.004], { seg: 5 });
  }
  it.add(g);
  return it.on(() => it.swing(it.g, 'z', 0.3, 1.6));
}

export function potRack(w = 1.3, c = '#c4703a') {
  const it = new Item('الحلل المتعلّقة', 'metal');
  it.add(geo().cyl('#4a3a30', 0.014, 0.014, w, w / 2, 0, 0.09, { r: [0, 0, PI / 2], seg: 6 }));
  const n = Math.round(w / 0.24), a: THREE.Object3D[] = [];
  for (let i = 0; i < n; i++) {
    const q = geo();
    const r = 0.06 + ((i * 3) % 4) * 0.014;
    if (i % 3 === 2) q.cyl('#8a5a36', 0.01, 0.012, 0.3, 0, -0.32, 0, { seg: 5 }).sph('#d9b577', 0.035, 0, -0.34, 0, { s: [1, 1.3, 0.4], seg: 8 });
    else q.box('#4a3a30', 0.02, 0.16, 0.01, 0, -0.16, 0).cyl(i % 2 ? c : '#5d5651', r, r * 0.85, 0.06, 0, -0.16 - r, -0.03, { r: [PI / 2, 0, 0], seg: 16 });
    a.push(it.add(q, -w / 2 + ((i + 0.5) * w) / n, -0.01, 0.09));
  }
  return it.on(() => a.forEach((o, i) => wait(i * 0.06, () => it.swing(o, 'z', 0.5, 1.5))));
}

export function bougain(w = 1.3, h = 1, c = ['#c93f85', '#dd5f9c', '#b0306f'], name = 'الجهنمية', note = '') {
  const it = new Item(name, 'leaf', note);
  const g = geo();
  let s = Math.round(w * 41 + h * 17);
  const r = () => ((s = (s * 16807) % 2147483647) / 2147483647);
  for (let i = 0; i < 4; i++) g.tube('#7a5a3a', [[-w / 2 + r() * 0.2, -h * 0.9 * r(), 0.03], [-w * 0.1, -h * 0.2 * r(), 0.08], [w * 0.4 * r() + 0.1, -0.05 * r(), 0.07]], 0.014, { seg: 4 });
  const n = Math.round(w * h * 46) + 16;
  for (let i = 0; i < n; i++) {
    const t = r(), x = (t - 0.5) * w, y = -Math.pow(r(), 1.5) * h * (0.35 + Math.abs(t - 0.35));
    const q = r();
    g.sph(q < 0.3 ? pick(['#6f8f4c', '#86a55c'], i) : pick(c, i), 0.045 + r() * 0.045, x, y, 0.04 + r() * 0.15, { s: [1, 0.75, 0.8], seg: 7 });
  }
  const m = it.add(g);
  return it.on(() => {
    it.swing(m, 'z', 0.06, 1.3, 4);
    it.fx('leaf:' + c[0], -0.2, { n: 12, spread: w * 0.8, up: 0.1, g: -0.5, size: 0.11, d: 2.4, sway: 0.7 });
  });
}

/* ------------------------------------------------ plants */
type PK = 'palm' | 'bush' | 'leafy' | 'orange' | 'olive' | 'cactus' | 'agave' | 'plum' | 'maple' | 'jasmine';
export function plant(k: PK, pot = '#b9633c', s = 1) {
  const names: Record<PK, [string, string]> = {
    palm: ['نخلة زينة', ''], bush: ['شجيرة', ''], leafy: ['زرعة ورق عريض', ''], orange: ['شجرة نارنج', 'ريحتها بتملا البيت'], olive: ['شجرة زيتون', ''], cactus: ['صبّار', 'خلي بالك من الشوك'], agave: ['أغاف', ''], plum: ['فرع برقوق مزهّر', 'أول ورد يطلع بعد البرد'], maple: ['قيقب ياباني', ''], jasmine: ['ياسمين', 'بيفتّح بالليل'],
  };
  const it = new Item(names[k][0], 'leaf', names[k][1]);
  it.g.scale.setScalar(1);
  const g = geo();
  g.lathe(pot, [[0.11, 0], [0.165, 0.2], [0.185, 0.215], [0.185, 0.255], [0.155, 0.255], [0.15, 0.22], [0, 0.22]], 0, 0, 0, { seg: 16 });
  it.add(g);
  const f = geo();
  const lf = (c: string, a: number, l: number, up: number, w = 0.05) => {
    const dx = Math.cos(a), dz = Math.sin(a);
    f.tube(c, [[dx * 0.02, 0.2, dz * 0.02], [dx * l * 0.45, 0.2 + up, dz * l * 0.45], [dx * l, 0.2 + up * 0.75, dz * l]], [0.01, w, 0.004], { seg: 6 }, 0.28, 8);
  };
  if (k === 'palm') for (let i = 0; i < 11; i++) lf(pick(['#5f8f4f', '#78a35a', '#4f7f48'], i), i * 2.4, 0.3 + (i % 3) * 0.08, 0.35 + ((i * 7) % 5) * 0.1, 0.042);
  else if (k === 'leafy') for (let i = 0; i < 8; i++) {
    const a = i * 2.4, r = 0.1 + (i % 3) * 0.06, y = 0.42 + i * 0.065;
    f.tube('#6f8f4c', [[0, 0.2, 0], [Math.cos(a) * r, y, Math.sin(a) * r]], 0.009, { seg: 4 });
    f.sph(pick(['#5f9350', '#7bab62', '#4d8048'], i), 0.1, Math.cos(a) * (r + 0.05), y + 0.05, Math.sin(a) * (r + 0.05), { s: [0.95, 1.35, 0.22], r: [0.5, -a + PI / 2, 0], seg: 10 });
  }
  else if (k === 'agave') for (let i = 0; i < 14; i++) lf(pick(['#6f9a7a', '#88ad84', '#5d8a6c'], i), i * 2.4, 0.16 + (i % 4) * 0.05, 0.2 + ((i * 5) % 6) * 0.05, 0.04);
  else if (k === 'cactus') {
    f.cyl('#5f8f58', 0.07, 0.085, 0.5, 0, 0.2, 0, { seg: 9 }).sph('#5f8f58', 0.07, 0, 0.7, 0, { seg: 9 });
    f.tube('#6d9c62', [[0.06, 0.4, 0], [0.18, 0.42, 0], [0.19, 0.6, 0]], [0.04, 0.045, 0.04], { seg: 8 }).tube('#6d9c62', [[-0.06, 0.5, 0], [-0.16, 0.52, 0], [-0.17, 0.66, 0]], [0.036, 0.04, 0.034], { seg: 8 });
    f.sph('#e0608c', 0.03, 0, 0.785, 0, { seg: 7 }).sph('#e0608c', 0.022, 0.19, 0.64, 0, { seg: 7 });
  } else {
    const tr = { orange: '#7d5a3a', olive: '#8a7355', bush: '#7d5a3a', plum: '#5a3f33', maple: '#6a4a38', jasmine: '#7a6a45' }[k as 'orange'];
    const top = k === 'plum' ? 0.85 : 0.62;
    f.tube(tr, [[0, 0.2, 0], [k === 'plum' ? 0.09 : 0.02, 0.42, 0], [k === 'plum' ? -0.05 : 0, top, 0.02]], [0.028, 0.022, 0.012], { seg: 6 });
    const cs = { orange: ['#5f8a45', '#6f9a50', '#86a95c'], olive: ['#7f9468', '#94a67c', '#6f8459'], bush: ['#5f8f50', '#79a55e', '#4f8048'], plum: ['#eeaab2', '#f6ccd0', '#e68f9c'], maple: ['#c9583a', '#dd7a45', '#b8452f'], jasmine: ['#6a9455', '#7ba663', '#5a8048'] }[k as 'orange'];
    const n = k === 'plum' ? 20 : 11;
    for (let i = 0; i < n; i++) {
      const a = i * 2.4, r = Math.sqrt((i + 0.5) / n) * (k === 'plum' ? 0.33 : 0.2), y = top + 0.06 + Math.cos(i * 1.7) * 0.13;
      if (k === 'plum' && i % 4 === 0) f.tube(tr, [[0.03, 0.5, 0], [Math.cos(a) * r, y, Math.sin(a) * r]], [0.013, 0.005], { seg: 4 });
      f.sph(pick(cs, i), k === 'plum' ? 0.038 : 0.115, Math.cos(a) * r, y, Math.sin(a) * r, { s: [1, 0.82, 1], seg: 8 });
    }
    if (k === 'orange') for (let i = 0; i < 7; i++) f.sph('#e8923a', 0.042, Math.cos(i * 2.1) * 0.26, top + 0.02 + Math.sin(i * 1.9) * 0.15, Math.sin(i * 2.1) * 0.26, { seg: 8 });
    if (k === 'jasmine') for (let i = 0; i < 14; i++) f.sph('#fdf8ea', 0.022, Math.cos(i * 2.4) * 0.27, top + 0.08 + Math.sin(i * 1.9) * 0.16, Math.sin(i * 2.4) * 0.27, { seg: 6 });
  }
  const m = it.add(f);
  it.root.scale.setScalar(s);
  const sd = Math.random() * 9;
  it.tick((t) => {
    if (!calm) m.rotation.x = Math.sin(t * 1.1 + sd) * 0.022;
  });
  const fc = { plum: '#f0b3bb', maple: '#d2653f', orange: '#86a95c', jasmine: '#fdf8ea' }[k as string] ?? '#86a95c';
  return it.on(() => {
    it.swing(m, 'z', 0.2, 1.5, 4);
    it.fx('leaf:' + fc, 0.7, { n: 8, up: 0.3, g: -0.7, size: 0.12, sway: 0.5, d: 1.9 });
  });
}

/* ------------------------------------------------ animals */
export function cat(bed = true, c = '#e39a4c') {
  const it = new Item('القطة', 'cat');
  const st = `fab:tabby:${c}:${shade(c, -0.3)}`;
  if (bed) it.add(geo().cyl('#c9ab58', 0.36, 0.34, 0.07, 0, 0, 0, { seg: 22 }).tor('#a5813c', 0.35, 0.035, 0, 0.07, 0, { r: [PI / 2, 0, 0], seg: 24 }));
  const y = bed ? 0.07 : 0;
  const body = it.add(geo().sph('#fff', 0.2, 0, 0.12, 0, { s: [1.25, 0.72, 0.9], tex: st, seg: 16 }).sph(shade(c, 0.5), 0.05, 0.16, 0.03, 0.13, { s: [1.5, 0.7, 0.9], seg: 8 }).sph(shade(c, 0.5), 0.045, 0.22, 0.03, 0.06, { s: [1.4, 0.7, 0.9], seg: 8 }), 0, y, 0);
  const H = new THREE.Group();
  H.position.set(0.2, y + 0.13, 0.09);
  const h = geo();
  h.sph(c, 0.115, 0, 0, 0, { s: [1, 0.88, 0.92], seg: 14 }).sph(shade(c, 0.6), 0.05, 0, -0.03, 0.08, { s: [1.1, 0.7, 0.7], seg: 9 }).sph('#d97a72', 0.014, 0, -0.005, 0.116, { seg: 6 });
  for (const s of [-1, 1]) {
    h.cyl(c, 0.002, 0.045, 0.085, s * 0.065, 0.065, 0, { seg: 5, r: [0, 0, -s * 0.25] });
    for (const k of [0, 1]) h.tube('#8a5f3a', [[s * 0.05, -0.02 - k * 0.02, 0.1], [s * 0.15, -0.01 - k * 0.035, 0.09]], 0.003, { seg: 4 });
  }
  H.add(h.build());
  const shut = geo(), openE = geo();
  for (const s of [-1, 1]) {
    shut.tube('#4a2e1c', [[s * 0.025, 0.018, 0.101], [s * 0.045, 0.008, 0.1], [s * 0.068, 0.018, 0.088]], 0.005, { seg: 4 });
    openE.sph('#3c4a2c', 0.016, s * 0.045, 0.014, 0.096, { s: [1, 1.2, 0.5], seg: 8 });
  }
  const e1 = shut.build(), e2 = openE.build();
  e2.visible = false;
  H.add(e1, e2);
  H.rotation.set(0.1, 0.5, 0.12);
  it.g.add(H);
  const T = new THREE.Group();
  T.position.set(-0.2, y + 0.08, 0.05);
  T.add(geo().tube(c, [[0, 0, 0], [-0.07, -0.03, 0.09], [0, -0.035, 0.18], [0.12, -0.035, 0.2]], [0.034, 0.036, 0.034, 0.022], { seg: 7 }).build());
  it.g.add(T);
  let awake = 0;
  it.tick((t, dt) => {
    const b = calm ? 0 : Math.sin(t * 1.5) * 0.02;
    body.scale.set(1, 1 + b, 1 + b * 0.5);
    T.rotation.y = Math.sin(t * (awake > 0 ? 5 : 0.7)) * (awake > 0 ? 0.3 : 0.06);
    if (awake > 0) {
      awake -= dt;
      if (awake <= 0) {
        e1.visible = true;
        e2.visible = false;
        anim(0.8, (k) => {
          H.position.y = y + 0.13 + 0.12 * (1 - k);
          H.rotation.z = 0.12 * k;
        }, ease.io, undefined, H);
      }
    } else if (!calm && Math.random() < dt * 0.25) it.fxAt('zz', H, { n: 1, up: 0.35, g: 0, out: 0.05, size: 0.12, d: 2.4 });
  });
  return it.on(() => {
    const was = awake > 0;
    awake = 4;
    e1.visible = false;
    e2.visible = true;
    if (!was) anim(0.5, (k) => {
      H.position.y = y + 0.13 + 0.12 * k;
      H.rotation.z = 0.12 * (1 - k);
    }, ease.back, undefined, H);
    it.fxAt('heart', H, { n: 4, up: 0.8, size: 0.14, g: -0.1, out: 0.2 });
    return pick(['مياو!', 'كمان شوية نوم…', 'حكّ هنا لو سمحت'], Math.floor(Math.random() * 3));
  });
}

/* ------------------------------------------------ appliances, water, fire */
export function tv(c = '#8f3b34', stand = '#8a5a36', doily = true) {
  const it = new Item('التلفزيون', 'tv');
  const g = geo().rbox(stand, 0.86, 0.5, 0.46, 0, 0.06, 0, { round: 0.02 }).box(shade(stand, -0.2), 0.36, 0.36, 0.02, -0.2, 0.12, 0.23).box(shade(stand, -0.2), 0.36, 0.36, 0.02, 0.2, 0.12, 0.23).sph('#d0a040', 0.018, -0.06, 0.3, 0.25).sph('#d0a040', 0.018, 0.06, 0.3, 0.25);
  for (const x of [-0.36, 0.36]) for (const z of [-0.17, 0.17]) g.box(stand, 0.05, 0.08, 0.05, x, 0, z);
  if (doily) g.cyl('#fbf4e2', 0.26, 0.26, 0.01, 0, 0.56, 0.02, { s: [1.35, 1, 0.88] });
  it.add(g);
  const B = new THREE.Group();
  B.position.set(0, 0.57, 0);
  B.add(geo().rbox(c, 0.6, 0.43, 0.36, 0, 0.03, -0.02, { round: 0.05, seg: 3 }).rbox('#2e2a28', 0.41, 0.33, 0.03, -0.06, 0.08, 0.155, { round: 0.014 }).sph('#e9d9b0', 0.026, 0.225, 0.34, 0.165, { seg: 8 }).sph('#e9d9b0', 0.026, 0.225, 0.26, 0.165, { seg: 8 }).tube('#6a625a', [[0, 0.45, -0.04], [-0.16, 0.74, -0.06]], 0.006, { seg: 4 }).tube('#6a625a', [[0, 0.45, -0.04], [0.15, 0.72, -0.06]], 0.006, { seg: 4 }).build());
  const sc = [0, 1, 2, 3].map((i) => {
    const m = geo().pl('#fff', 0.36, 0.28, -0.06, 0.245, 0.174, { tex: 'tv:' + i, glow: i ? 0.9 : 0.05 }).build();
    m.visible = i === 1;
    B.add(m);
    return m;
  });
  it.g.add(B);
  let i = 1;
  return it.on(() => {
    sc[i].visible = false;
    i = (i + 1) % 4;
    sc[i].visible = true;
    it.hop(0.05, B);
    return ['اتطفى', 'فيلم أبيض وألوان', 'ماتش!', 'الإريال محتاج ظبطة'][i];
  });
}

export function fan(drop = 0.5) {
  const it = new Item('مروحة السقف', 'click');
  it.add(geo().cyl('#8a7a66', 0.014, 0.014, drop, 0, -drop, 0, { seg: 6 }).cyl('#cbbd9f', 0.09, 0.07, 0.11, 0, -drop - 0.1, 0));
  const R = new THREE.Group();
  R.position.y = -drop - 0.06;
  const g = geo();
  for (let i = 0; i < 4; i++) g.rbox('#d9cdb0', 0.56, 0.014, 0.13, Math.cos((i * PI) / 2) * 0.38, 0, -Math.sin((i * PI) / 2) * 0.38, { r: [0.14, (i * PI) / 2, 0], round: 0.006 });
  R.add(g.build());
  it.g.add(R);
  let goal = 1, v = 1;
  it.tick((_t, dt) => {
    v += (goal - v) * dt * 1.2;
    R.rotation.y += dt * v * 2.2;
  });
  return it.on(() => {
    goal = goal === 1 ? 5 : goal === 5 ? 0 : 1;
    return ['وقفت', 'على الهادي', '', '', '', 'على الآخر'][goal];
  });
}

export function fountain(r = 0.7, tile = 'zellige', stone = '#e9dcc0', name = 'النافورة') {
  const it = new Item(name, 'water');
  const g = geo();
  g.cyl('#fff', r, r * 1.02, 0.28, 0, 0, 0, { seg: 8, tex: tile, uv: 1.4 }).raw(new THREE.TorusGeometry(r * 0.97, 0.06, 5, 8), stone, 0, 0.29, 0, { r: [PI / 2, 0, PI / 8] });
  g.cyl(stone, 0.05, 0.1, 0.42, 0, 0.2, 0).lathe(stone, [[0.05, 0], [0.2, 0.07], [0.23, 0.11], [0.19, 0.1], [0, 0.07]], 0, 0.6, 0);
  it.add(g);
  const wm = ownMat('');
  const w = geo().cyl('#8fd0d8', r * 0.9, r * 0.9, 0.01, 0, 0.26, 0, { seg: 8, glow: 0.35 }).cyl('#a9dde2', 0.19, 0.19, 0.01, 0, 0.695, 0, { glow: 0.35 }).build(wm);
  it.g.add(w);
  const jets: THREE.Object3D[] = [];
  for (let i = 0; i < 6; i++) {
    const a = (i / 6) * PI * 2;
    const j = geo().tube('#dff4f5', [[0, 0, 0], [0.09, 0.17, 0], [0.2, 0.1, 0], [0.28, -0.36, 0]], [0.011, 0.014, 0.014, 0.016], { seg: 5, glow: 0.4 }, 1, 12).build();
    j.position.set(0, 0.7, 0);
    j.rotation.y = a;
    it.g.add(j);
    jets.push(j);
  }
  let p = 0;
  it.tick((t, dt) => {
    p = Math.max(0, p - dt * 0.5);
    jets.forEach((j, i) => j.scale.set(1 + p * 0.5, 1 + Math.sin(t * 5 + i) * 0.05 + p * 0.8, 1));
    w.position.y = Math.sin(t * 2) * 0.006;
    if (!calm && Math.random() < dt * 2) it.fx('drop', 0.35, { n: 1, spread: r, up: 0.4, g: -1.4, size: 0.07, d: 0.6 });
  });
  return it.on(() => {
    p = 1;
    it.fx('drop', 0.8, { n: 16, up: 2, g: -4, out: 0.9, size: 0.1, d: 1 });
  });
}

export function fireplace(w = 1.35, h = 1.5, c = '#cbb48a') {
  const it = new Item('المدفأة', 'fire') as Item;
  const g = geo();
  const s = new THREE.Shape();
  s.moveTo(-w / 2, 0);
  s.lineTo(w / 2, 0);
  s.lineTo(w / 2, h * 0.72);
  s.lineTo(w * 0.34, h);
  s.lineTo(-w * 0.34, h);
  s.lineTo(-w / 2, h * 0.72);
  const k = new THREE.Path();
  k.moveTo(-w * 0.3, 0.12);
  k.lineTo(-w * 0.3, h * 0.4);
  k.absarc(0, h * 0.4, w * 0.3, PI, 0, true);
  k.lineTo(w * 0.3, 0.12);
  s.holes.push(k);
  g.ext('#fff', s, 0.4, 0, 0, 0, { tex: 'stone:' + c, uv: 0.9 }).box('#4a3a32', w * 0.66, h * 0.72, 0.02, 0, 0.1, 0.02).box('#fff', w * 0.66, 0.1, 0.55, 0, 0, 0.27, { tex: 'stone:' + c, uv: 0.9 }).rbox('#7d5232', w * 1.06, 0.08, 0.5, 0, h * 0.74, 0.25);
  for (let i = 0; i < 3; i++) g.cyl('#6b4428', 0.045, 0.05, 0.5, -0.25 + 0.02 * i, 0.15 + i * 0.05, 0.16 + i * 0.07, { r: [0, 0.3 - i * 0.3, -PI / 2], seg: 8 });
  g.sph('#3a3431', 0.14, 0, 0.5, 0.2, { s: [1, 0.8, 1] }).tube('#3a3431', [[-0.13, 0.52, 0.2], [0, 0.72, 0.2], [0.13, 0.52, 0.2]], 0.008, { seg: 4 });
  it.add(g);
  const fl: THREE.Object3D[] = [];
  const F = new THREE.Group();
  F.position.set(0, 0.2, 0.22);
  for (let i = 0; i < 5; i++) {
    const m = geo().lathe(pick(['#f08a34', '#f6b53e', '#fbd86a'], i), [[0.01, 0], [0.065, 0.05], [0.05, 0.13], [0, 0.26]], 0, 0, 0, { glow: 1, seg: 8 }).build();
    m.position.set((i - 2) * 0.075, 0, (i % 2) * 0.04);
    m.castShadow = false;
    F.add(m);
    fl.push(m);
  }
  it.g.add(F);
  const l = lit(it, geo().box('#f08a34', 0.3, 0.02, 0.1, 0, 0.17, 0.22, { glow: 1 }), [0, 0.45, 0.5], 1.9, 10, '#ff9d4f');
  it.tick((t) => {
    fl.forEach((m, i) => m.scale.set(1, (0.75 + Math.sin(t * 9 + i * 2) * 0.22 + Math.sin(t * 14 + i) * 0.1) * l.lamp!.on + 0.001, 1));
    F.visible = l.lamp!.on > 0.02;
  });
  return it.on(() => {
    l.toggle();
    it.fx('star:#f9b548', 0.5, { n: 7, up: 1.2, size: 0.08, d: 1.1, out: 0.3 });
  });
}

export function counter(w: number, tile: string, top = '#e9d9b4', c = '#c9744a', stove = true) {
  const it = new Item('المطبخ', 'metal');
  const g = geo().box(c, w, 0.72, 0.6, 0, 0, 0).box('#fff', w, 0.34, 0.02, 0, 0.3, 0.3, { tex: tile, uv: 1.5 }).rbox(top, w + 0.05, 0.07, 0.66, 0, 0.72, 0.01, { round: 0.02 }).box('#fff', w, 0.55, 0.03, 0, 0.79, -0.29, { tex: tile, uv: 1.5 });
  const n = Math.max(2, Math.round(w / 0.6));
  for (let i = 0; i < n; i++) g.raw(new THREE.CircleGeometry(0.17, 14, 0, PI), '#4a332a', -w / 2 + ((i + 0.5) * w) / n, 0.06, 0.304);
  it.add(g);
  const pots: THREE.Object3D[] = [];
  const pc = ['#b5532f', '#3f6f9c', '#c98a3c', '#7d8a5a'];
  for (let i = 0; i < n; i++) {
    const q = geo();
    if (i % 2 === 0 || stove === false) q.lathe(pick(pc, i), [[0.08, 0], [0.13, 0.05], [0.13, 0.13], [0.1, 0.15]], 0, 0, 0).cyl(shade(pick(pc, i), 0.15), 0.1, 0.11, 0.02, 0, 0.145, 0).sph('#5c3a22', 0.018, 0, 0.18, 0);
    else q.lathe('#e9d9b4', [[0.05, 0], [0.14, 0.07], [0.15, 0.08], [0, 0.03]], 0, 0, 0).sph('#d95f3a', 0.04, -0.03, 0.08, 0).sph('#8aa04a', 0.038, 0.04, 0.08, 0.02).sph('#e3b040', 0.036, 0, 0.09, -0.04);
    pots.push(it.add(q, -w / 2 + ((i + 0.5) * w) / n, 0.79, 0.02));
  }
  return it.on(() => pots.forEach((p, i) => {
    wait(i * 0.09, () => it.hop(0.12, p));
    if (i % 2 === 0) it.fxAt('puff', p, { n: 5, up: 0.7, out: 0.1, g: 0.1, size: 0.24, d: 1.8, grow: 1, op: 0.7 });
  }));
}

export function oven(c = '#c99a62') {
  const it = new Item('الفرن البلدي', 'fire', 'عيش سخن طالع دلوقتي');
  const g = geo().lathe(c, [[0.5, 0], [0.5, 0.42], [0.42, 0.72], [0.22, 0.95], [0, 1]], 0, 0, 0, { s: [1, 1, 0.9], top: shade(c, 0.15), seg: 20 }).cyl('#3a2a22', 0.2, 0.2, 0.05, 0, 0.5, 0.41, { r: [PI / 2 - 0.1, 0, 0] }).tor(shade(c, -0.15), 0.21, 0.035, 0, 0.5, 0.43, { r: [-0.1, 0, 0] });
  it.add(g);
  const l = lit(it, geo().cyl('#f59a3c', 0.13, 0.13, 0.02, 0, 0.47, 0.45, { r: [PI / 2 - 0.1, 0, 0], glow: 1 }), [0, 0.5, 0.55], 1, 4, '#ff9d4f');
  const br = it.add(geo().sph('#e0ae62', 0.11, 0, 0, 0, { s: [1, 0.35, 1], seg: 12 }), 0, 0.5, 0.35);
  br.visible = false;
  return it.on(() => {
    l.dim(1);
    br.visible = true;
    anim(2, (k) => {
      br.position.z = 0.35 + Math.min(1, k * 2.2) * 0.45;
      br.position.y = 0.5 + Math.sin(k * PI) * 0.35;
      br.rotation.y = k * 5;
      br.scale.setScalar(k > 0.85 ? (1 - k) / 0.15 + 0.001 : 1);
    }, ease.lin, () => (br.visible = false), br);
    it.fx('puff', 1, { n: 6, up: 0.8, size: 0.3, op: 0.7, grow: 1 });
  });
}

export function jar(c = '#b5744a', s = 1, name = 'الزير', note = 'مية باردة من غير كهربا') {
  const it = new Item(name, 'clay', note);
  it.add(geo().lathe(c, [[0.06, 0], [0.16, 0.12], [0.2, 0.26], [0.15, 0.42], [0.09, 0.48], [0.11, 0.52]], 0, 0, 0, { top: shade(c, 0.12), seg: 18 }));
  const lid = it.add(geo().cyl(shade(c, -0.2), 0.02, 0.115, 0.035, 0, 0, 0).sph(shade(c, -0.25), 0.024, 0, 0.045, 0), 0, 0.52, 0);
  it.root.scale.setScalar(s);
  return it.on(() => {
    it.hop(0.3, lid);
    it.fx('drop', 0.55 * s, { n: 7, up: 1.2, g: -3, size: 0.08, d: 0.8, out: 0.4 });
  });
}

export function beams(n: number, len: number, span: number, c = '#8a5a36', slats = false) {
  const it = new Item('عروق السقف', 'wood');
  const g = geo();
  for (let i = 0; i < n; i++) {
    const z = ((i + 0.5) * span) / n;
    g.cyl(shade(c, ((i * 7) % 5) * 0.03 - 0.06), 0.085, 0.09, len, 0, 0, z, { r: [0, 0, -PI / 2], seg: 9 });
  }
  if (slats) for (let i = 0; i < Math.round(len / 0.55); i++) g.cyl(shade(c, 0.12), 0.035, 0.035, span, 0.3 + i * 0.55, 0.115, 0, { r: [PI / 2, 0, 0], seg: 6 });
  it.add(g);
  return it.on(() => {
    it.hop(0.06);
    it.root.updateWorldMatrix(true, false);
    it.fxAt('puff', it.g, { n: 6, up: -0.2, g: -0.5, size: 0.25, op: 0.6, spread: 2 });
  });
}

/** ring of cut stones set into a wall: origin = floor level under the crown */
export function arch(r = 2.1, spring = 1, c = '#e9d8ae') {
  const it = new Item('العقد الحجر', 'clay', 'بيشيل السقف من غير خشب');
  const a: THREE.Object3D[] = [];
  const n = Math.round((PI * r) / 0.3) | 1;
  for (let i = 0; i < n; i++) {
    const t = ((i + 0.5) / n) * PI;
    const key = i === (n - 1) / 2;
    const o = it.add(geo().rbox(shade(c, key ? -0.22 : (i % 2) * 0.1 - 0.05), ((PI * r) / n) * 0.97, key ? 0.34 : 0.26, 0.13, 0, -0.13, 0, { round: 0.02 }), Math.cos(t) * r, spring + Math.sin(t) * r, 0.05);
    o.rotation.z = t - PI / 2;
    a.push(o);
  }
  for (const s of [-1, 1]) for (let y = 0; y < Math.floor(spring / 0.32); y++) a.push(it.add(geo().rbox(shade(c, (y % 2) * 0.1 - 0.05), 0.26, 0.31, 0.13, 0, 0, 0, { round: 0.02 }), s * r, spring - 0.32 * (y + 1), 0.05));
  return it.on(() => a.forEach((o, i) => wait(i * 0.025, () => it.hop(0.06, o))));
}

/** timber frame laid over a wall: posts at u, rails at y */
export function posts(len: number, h: number, us: number[], c = '#6b4530', ys: number[] = [2.45, 3.2]) {
  const it = new Item('الهيكل الخشب', 'wood', 'تعشيق من غير مسامير');
  const k = new Geo();
  for (const u of us) k.box(c, 0.1, h, 0.09, u, 0, 0.03);
  for (const y of ys) k.box(c, len, 0.1, 0.1, len / 2, y, 0.035);
  const m = k.build();
  it.g.add(m);
  it.tick(() => {
    // on the west wall local +x points to the corner, so mirror once placed
    if (!it.g.userData.f) {
      it.g.userData.f = 1;
      if (Math.abs(it.root.rotation.y) > 0.1) m.scale.x = -1;
    }
  });
  return it;
}

export function bench(w = 1.3, c = '#7d5236') {
  const it = new Item('الرف الواطي', 'wood');
  it.add(geo().rbox(c, w, 0.06, 0.42, 0, 0.36, 0, { round: 0.015 }).box(c, 0.06, 0.36, 0.38, -w / 2 + 0.06, 0, 0).box(c, 0.06, 0.36, 0.38, w / 2 - 0.06, 0, 0).rbox(shade(c, 0.14), w - 0.16, 0.2, 0.3, 0, 0.08, 0, { round: 0.015 }));
  return it;
}

/** standing paper lamp */
export function andon(c = '#6b4530') {
  const it = new Item('الأندون', 'chime', 'لمبة ورق بتقف على الأرض');
  const g = geo();
  for (const x of [-0.15, 0.15]) for (const z of [-0.15, 0.15]) g.box(c, 0.025, 0.72, 0.025, x, 0, z);
  for (const y of [0.1, 0.4, 0.7]) g.box(c, 0.32, 0.022, 0.025, 0, y, 0.15).box(c, 0.32, 0.022, 0.025, 0, y, -0.15).box(c, 0.025, 0.022, 0.32, 0.15, y, 0).box(c, 0.025, 0.022, 0.32, -0.15, y, 0);
  it.add(g);
  const l = lit(it, geo().box('#ffedc4', 0.28, 0.58, 0.28, 0, 0.12, 0, { glow: 0.9 }), [0, 0.42, 0], 1.5, 8);
  return it.on(() => l.toggle());
}

export function hanging() {
  const it = new Item('زرعة متعلّقة', 'leaf');
  const g = geo().tube('#c9b58a', [[0, 0, 0], [0.08, -0.5, 0.05], [0.1, -0.85, 0]], 0.008, { seg: 4 }).tube('#c9b58a', [[0, 0, 0], [-0.08, -0.5, 0.05], [-0.1, -0.85, 0]], 0.008, { seg: 4 }).lathe('#c9724a', [[0.06, 0], [0.12, 0.08], [0.13, 0.16], [0.11, 0.16]], 0, -1, 0);
  for (let i = 0; i < 16; i++) {
    const a = i * 2.4, l = 0.15 + (i % 4) * 0.07;
    g.tube(pick(['#6f9a50', '#86ad5f', '#5a8545'], i), [[Math.cos(a) * 0.05, -0.84, Math.sin(a) * 0.05], [Math.cos(a) * 0.16, -0.82, Math.sin(a) * 0.16], [Math.cos(a) * 0.2, -0.9 - l, Math.sin(a) * 0.2]], [0.012, 0.035, 0.006], { seg: 5 });
  }
  const m = it.add(g);
  return it.on(() => it.swing(m, 'z', 0.25, 2));
}

/** carved wooden ceiling panel */
export function coffer(w = 3.8) {
  const it = new Item('السقف المنقوش', 'wood', 'نجوم خشب متعشّقة');
  it.add(geo().box('#fff', w, 0.06, w, 0, 0, 0, { tex: 'coffer', uv: 0.42 }).rbox('#7d4e2d', w + 0.1, 0.14, 0.12, 0, -0.05, w / 2, {}).rbox('#7d4e2d', 0.12, 0.14, w + 0.1, w / 2, -0.05, 0, {}));
  return it.on(() => it.hop(0.1));
}

export function slippers(c = '#7d4f34') {
  const it = new Item('الشبشب', 'step');
  const a = [-0.09, 0.09].map((x) => it.add(geo().rbox(c, 0.12, 0.03, 0.27, 0, 0, 0, { round: 0.014 }).tube(shade(c, -0.25), [[-0.055, 0.03, 0.05], [0, 0.08, 0.06], [0.055, 0.03, 0.05]], 0.016, { seg: 6 }), x, 0, 0));
  return it.on(() => a.forEach((o, i) => setTimeout(() => it.hop(0.16, o), i * 160)));
}

export { grp, pick, tex };
