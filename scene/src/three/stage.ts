import * as THREE from 'three';
import { Geo, geo, ownMat, disposeTree, sprite, WMat } from './geo';
import { Item, anim, ease, Lamp } from './core';
import { shade } from './textures';
import { Person } from './person';
import type { Look } from '../data/countries';

const PI = Math.PI;
export type Opening = { u: number; y?: number; w: number; h: number; arch?: boolean; it?: Item; niche?: boolean };

function wallGeo(g: Geo, len: number, h: number, t: number, ops: Opening[], c: string, top: string, tx: string | undefined, uv: number) {
  const s = new THREE.Shape();
  s.moveTo(0, 0);
  s.lineTo(len, 0);
  s.lineTo(len, h);
  s.lineTo(0, h);
  s.closePath();
  for (const o of ops) {
    const y = Math.max(o.y ?? 0, 0.006), a = o.u - o.w / 2, b = o.u + o.w / 2, top2 = (o.y ?? 0) + o.h;
    const p = new THREE.Path();
    p.moveTo(a, y);
    if (o.arch) {
      p.lineTo(a, top2 - o.w / 2);
      p.absarc(o.u, top2 - o.w / 2, o.w / 2, PI, 0, true);
    } else {
      p.lineTo(a, top2);
      p.lineTo(b, top2);
    }
    p.lineTo(b, y);
    p.closePath();
    s.holes.push(p);
    if (o.niche) g.box(shade(c, -0.16), o.w + 0.06, o.h + 0.04, 0.05, o.u, (o.y ?? 0) - 0.02, 0.025);
  }
  g.ext(tx ? '#fff' : c, s, t, 0, 0, 0, { tex: tx, uv: tx ? uv : undefined, top: tx ? undefined : top });
}

/** a place: a set of items on a base */
export class Stage {
  root = new THREE.Group();
  items: Item[] = [];
  people: Person[] = [];
  target = new THREE.Vector3(0, 1.1, 0);
  dist = 18;
  walk = { x0: -0.4, x1: 2.6, z0: -0.4, z1: 2.6 };
  put<T extends Item>(it: T, x: number, y: number, z: number, ry = 0, parent: THREE.Object3D = this.root): T {
    it.root.position.set(x, y, z);
    it.root.rotation.y = ry;
    parent.add(it.root);
    this.items.push(it);
    return it;
  }
  person(name: string, look: Look, x: number, z: number, opt: { seat?: number; eyes?: boolean; y?: number; ry?: number; greet?: () => string | void } = {}) {
    const p = new Person(name, look, opt);
    p.home = opt.ry ?? PI / 4;
    if (opt.greet) p.greet = opt.greet;
    this.put(p, x, opt.y ?? 0, z, p.home);
    this.people.push(p);
    return p;
  }
  lamps(): Lamp[] {
    return this.items.filter((i) => i.lamp).map((i) => i.lamp!);
  }
  tick(t: number, dt: number, _cam?: THREE.Vector3) {
    for (const i of this.items) for (const f of i.ticks) f(t, dt);
  }
  dispose() {
    disposeTree(this.root);
    this.root.removeFromParent();
  }
}

export type RoomOpt = {
  wall: string; tex?: string; uv?: number; floor: string; fuv?: number; cap?: string; base?: string;
  dado?: { tex: string; h?: number; uv?: number }; skirt?: string;
  n?: Opening[]; w?: Opening[]; paints?: string[]; size?: number; h?: number; lip?: string | null; wWall?: string;
};

export class Room extends Stage {
  S: number;
  H: number;
  T = 0.3;
  north = new THREE.Group();
  west = new THREE.Group();
  ceil = new THREE.Group();
  floor: Item;
  private vis = [1, 1, 1];

  constructor(o: RoomOpt) {
    super();
    const S = (this.S = o.size ?? 7), H = (this.H = o.h ?? 3.5), T = this.T;
    this.root.add(this.north, this.west, this.ceil);
    this.north.position.z = -S / 2;
    this.west.position.x = -S / 2;
    this.ceil.position.y = H;
    const cap = o.cap ?? shade(o.wall, -0.2), base = o.base ?? shade(o.wall, -0.3);
    // floor: click to walk
    const f = (this.floor = new Item('الأرض', 'step'));
    f.add(geo().box('#fff', S, 0.1, S, 0, -0.1, 0, { tex: o.floor, uv: o.fuv ?? 0.5 }).box(base, S + T * 2 - 0.02, 0.24, S + T * 2 - 0.02, 0, -0.34, 0));
    this.put(f, 0, 0, 0);
    if (o.lip !== null) {
      const l = new Item('العتبة', 'wood');
      const c = o.lip ?? cap;
      l.add(geo().rbox(c, S * 0.5, 0.2, T * 0.85, -S * 0.25 - T / 2, -0.1, S / 2 + T / 2, { round: 0.04 }).rbox(c, S * 0.25, 0.2, T * 0.85, S * 0.365, -0.1, S / 2 + T / 2, { round: 0.04 }).rbox(c, T * 0.85, 0.2, S + T * 2, S / 2 + T / 2, -0.1, 0, { round: 0.04 }));
      l.add(geo().rbox(shade(c, 0.15), S * 0.22, 0.12, 0.36, S * 0.12, -0.3, S / 2 + 0.34, { round: 0.03 }));
      this.put(l, 0, 0, 0);
    }
    const mk = (side: 'n' | 'w', ops: Opening[]) => {
      const it = new Item('الحيطة', 'cloth');
      const wc = side === 'w' && o.wWall ? o.wWall : o.wall;
      const g = geo();
      wallGeo(g, S + (side === 'n' ? T : 0), H, T, ops.map((q) => (side === 'n' ? { ...q, u: q.u + T } : q)), shade(wc, -0.1), shade(wc, 0.1), o.tex, o.uv ?? 0.5);
      const m = ownMat(o.tex ?? '');
      const body = (g.parts.size > 1
        ? (() => {
            const main = new Geo(), rest = new Geo();
            for (const [k, v] of g.parts) (k === (o.tex ?? '') ? main : rest).parts.set(k, v);
            const G = new THREE.Group();
            G.add(main.build(m), rest.build());
            return G;
          })()
        : g.build(m));
      it.add(body, side === 'n' ? -T : 0, 0, -T);
      const tr = geo();
      const L = S + T;
      tr.rbox(cap, L + 0.06, 0.1, T + 0.1, L / 2 - T - 0.0, H - 0.02, -T / 2, { round: 0.025 });
      // tiled dado and skirting, skipping the doors
      const dh = o.dado?.h ?? 0;
      const cuts = ops.filter((q) => (q.y ?? 0) < Math.max(dh, 0.2)).map((q) => [q.u - q.w / 2 - 0.07, q.u + q.w / 2 + 0.07]).sort((a, b) => a[0] - b[0]);
      let x = 0;
      for (const [a, b] of [...cuts, [S, S]]) {
        const w = a - x;
        if (w > 0.05) {
          if (o.dado) tr.box('#fff', w, dh, 0.025, x + w / 2, 0, 0.012, { tex: o.dado.tex, uv: o.dado.uv ?? 1 }).box(cap, w, 0.05, 0.05, x + w / 2, dh, 0.02);
          tr.box(o.skirt ?? cap, w, 0.1, 0.045, x + w / 2, 0, 0.022);
        }
        x = b;
      }
      it.add(tr);
      const pts = o.paints ?? ['#ffffff', '#ffe3c4', '#d9ecdf', '#f6d3cb', '#dcdff0'];
      let i = 0;
      it.on(() => {
        i = (i + 1) % pts.length;
        const a = m.color.clone(), b = new THREE.Color(pts[i]);
        anim(0.8, (k) => m.color.copy(a).lerp(b, k), ease.io, undefined, m);
        return 'لون جديد للحيطة';
      });
      const G = side === 'n' ? this.north : this.west;
      if (side === 'n') this.put(it, -S / 2, 0, 0, 0, G);
      else {
        // mirror-free: flip so that u grows away from the corner
        const F = new THREE.Group();
        F.scale.x = -1;
        F.rotation.y = PI / 2;
        F.position.z = -S / 2;
        G.add(F);
        this.put(it, 0, 0, 0, 0, F);
      }
      for (const q of ops) if (q.it) this.hang(side, q.it, q.u, q.y ?? 0);
    };
    mk('n', o.n ?? []);
    mk('w', o.w ?? []);
  }

  /** hang an item on a wall: u = distance from the corner, y = height */
  hang<T extends Item>(side: 'n' | 'w', it: T, u: number, y: number, off = 0): T {
    return side === 'n' ? this.put(it, -this.S / 2 + u, y, off, 0, this.north) : this.put(it, off, y, -this.S / 2 + u, PI / 2, this.west);
  }
  /** stand an item against a wall */
  by<T extends Item>(side: 'n' | 'w', it: T, u: number, depth: number): T {
    const e = -this.S / 2 + depth / 2 + 0.03;
    return side === 'n' ? this.put(it, -this.S / 2 + u, 0, e, 0) : this.put(it, e, 0, -this.S / 2 + u, PI / 2);
  }
  /** from the ceiling */
  drop<T extends Item>(it: T, x: number, z: number, y = -0.02): T {
    return this.put(it, x, y, z, 0, this.ceil);
  }
  override tick(t: number, dt: number, cam?: THREE.Vector3) {
    super.tick(t, dt);
    if (!cam) return;
    const c = this.root.worldToLocal(cam.clone());
    const a = [c.z > -this.S / 2 - 0.6 ? 1 : 0, c.x > -this.S / 2 - 0.6 ? 1 : 0];
    const goal = [a[0], a[1], a[0] * a[1]];
    const k = 1 - Math.exp(-dt * 7);
    this.vis = this.vis.map((v, i) => v + (goal[i] - v) * k);
    this.north.scale.y = 0.035 + this.vis[0] * 0.965;
    this.west.scale.y = 0.035 + this.vis[1] * 0.965;
    this.ceil.visible = this.vis[2] > 0.5;
    this.ceil.scale.setScalar(Math.min(1, Math.max(0.001, this.vis[2] * 2 - 1)));
  }
}

/** one shared glow for every lit window of the houses at night */
let warm: THREE.SpriteMaterial | null = null;
export const warmth = () => (warm ??= sprite('glow', 1, true).material as THREE.SpriteMaterial);

export type CellOpt = { wall?: string; tex?: string; floor: string; n?: Opening[] | null; w?: Opening[] | null; h?: number; lip?: string; lipH?: number; name?: string; cap?: string; base?: string };

/** cut-away house made of cells on a 2x2 grid, several storeys high */
export class House extends Stage {
  C = 4;
  LH = 2.7;
  lv: THREE.Group[] = [];
  top = 0;
  open = false;
  warm: Lamp[] = [];
  constructor(public def: { wall: string; tex?: string; cap?: string; base?: string }) {
    super();
    this.dist = 30;
    this.walk = { x0: 0.5, x1: 3.3, z0: 0.6, z1: 3.3 };
  }
  level(n: number) {
    while (this.lv.length <= n) {
      const g = new THREE.Group();
      g.position.y = this.lv.length * this.LH;
      this.root.add(g);
      this.lv.push(g);
    }
    return this.lv[n];
  }
  /** lift the storeys apart to see inside */
  explode(to = !this.open) {
    this.open = to;
    this.lv.forEach((g, i) => {
      const a = g.position.y, b = i * this.LH + (to ? i * 1.7 : 0);
      anim(1.1, (k) => (g.position.y = a + (b - a) * k), ease.io, undefined, g);
    });
  }
  cell(i: number, k: number, l: number, o: CellOpt) {
    const C = this.C, x = (i - 0.5) * C, z = (k - 0.5) * C, T = 0.2, h = o.h ?? this.LH;
    const wall = o.wall ?? this.def.wall, tx = 'tex' in o ? o.tex : this.def.tex;
    const cap = o.cap ?? this.def.cap ?? shade(wall, -0.18), base = o.base ?? this.def.base ?? shade(wall, -0.28);
    const it = new Item(o.name ?? (l ? 'الدور اللي فوق' : 'الدور الأرضي'), 'wood');
    const g = geo();
    g.box('#fff', C, 0.08, C, 0, -0.08, 0, { tex: o.floor, uv: 0.5 }).box(base, C + 0.06, l ? 0.14 : 0.3, C + 0.06, 0, l ? -0.22 : -0.38, 0);
    if (o.lip) {
      const H = o.lipH ?? 0.22;
      g.rbox(o.lip, C, H, 0.14, 0, 0, C / 2 - 0.05, { round: 0.03 }).rbox(o.lip, 0.14, H, C, C / 2 - 0.05, 0, 0, { round: 0.03 });
    }
    it.add(g);
    const P = this.level(l);
    if (o.n !== null) {
      const q = new Geo();
      wallGeo(q, C + T, h, T, (o.n ?? []).map((v) => ({ ...v, u: v.u + T })), shade(wall, -0.1), shade(wall, 0.1), tx, 0.6);
      it.add(q, -C / 2 - T, 0, -C / 2 - T);
      it.add(geo().rbox(cap, C + T + 0.05, 0.09, T + 0.07, 0, h - 0.03, 0, { round: 0.02 }), -T / 2, 0, -C / 2 - T / 2);
    }
    if (o.w !== null) {
      const q = new Geo();
      wallGeo(q, C, h, T, o.w ?? [], shade(wall, -0.1), shade(wall, 0.1), tx, 0.6);
      const F = new THREE.Group();
      F.scale.x = -1;
      F.rotation.y = PI / 2;
      F.position.set(-C / 2 - T, 0, -C / 2);
      const b = q.build();
      b.position.set(0, 0, 0);
      F.add(b);
      it.g.add(F);
      it.add(geo().rbox(cap, T + 0.07, 0.09, C + 0.05, 0, h - 0.03, 0, { round: 0.02 }), -C / 2 - T / 2, 0, 0);
    }
    it.on(() => {
      if (this.lv.length > 1) {
        this.explode();
        return this.open ? 'الأدوار اتفتحت' : 'رجعت مكانها';
      }
      it.hop(0.08);
    });
    if (o.n || o.w) {
      // every room keeps a small light on at night
      const s = new THREE.Sprite(warmth());
      s.raycast = () => {};
      s.scale.setScalar(C * 1.05);
      s.position.set(x - 0.3, h * 0.55, z - 0.3);
      P.add(s);
      this.warm.unshift({ at: s, power: 7, on: 1, color: '#ffbf73' });
    }
    this.put(it, x, 0, z, 0, P);
    for (const q of o.n ?? []) if (q.it) this.put(q.it, x - C / 2 + q.u, q.y ?? 0, z - C / 2, 0, P);
    for (const q of o.w ?? []) if (q.it) this.put(q.it, x - C / 2, q.y ?? 0, z - C / 2 + q.u, PI / 2, P);
    this.top = Math.max(this.top, l * this.LH + h);
    return it;
  }
  /** copies of the night glows for the merged overview model */
  embers() {
    this.root.updateMatrixWorld(true);
    return this.warm.map((l) => {
      const s = (l.at as THREE.Sprite).clone();
      l.at.getWorldPosition(s.position);
      return s;
    });
  }
  /** place an item inside a cell; dx,dz from the centre of the cell */
  in<T extends Item>(i: number, k: number, l: number, it: T, dx: number, dz: number, ry = 0, y = 0, s = 1): T {
    this.put(it, (i - 0.5) * this.C + dx, y, (k - 0.5) * this.C + dz, ry, this.level(l));
    if (s !== 1) it.root.scale.multiplyScalar(s);
    return it;
  }
}

export type { WMat };
