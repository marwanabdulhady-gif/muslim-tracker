import * as THREE from 'three';
import { OrbitControls } from 'three/examples/jsm/controls/OrbitControls.js';
import { Pipeline } from './pipeline';
import { bake, detail, geo, hiMat, ownMat, shared, WMat } from './geo';
import { anim, busyAnims, calm, clearFx, ease, env, fxRoot, Item, Lamp, spawn, stepAnims, stepFx, wait } from './core';
import { cardTexture } from './textures';
import { buildHouse } from './houses';
import { buildRoom, GuideRoom, herRoom, hisRoom } from './rooms';
import { House, Room, Stage, warmth } from './stage';
import { Person } from './person';
import { ar, byId, countries, guideF, guideM } from '../data/countries';
import type { Look } from '../data/countries';
import { get, set, Who } from '../store';
import { play, setMuted } from './sound';

const V = new THREE.Vector3();
const FOV = 26;
const TAN = Math.tan(THREE.MathUtils.degToRad(FOV / 2));
const lerp = THREE.MathUtils.lerp;
type View = { at: THREE.Vector3; dist: number; az: number; el: number };
type Plot = { id: string; group: THREE.Group; baked?: THREE.Object3D; proxy: THREE.Mesh; top: number; pos: THREE.Vector3 };

const KEY = 'murshid-looks';
const loadLooks = (): Record<string, Look> => {
  try {
    return JSON.parse(localStorage.getItem(KEY) ?? '{}');
  } catch {
    return {};
  }
};

export class Engine {
  canvas = document.createElement('canvas');
  bubbleEl: HTMLElement | null = null;
  tagEl: HTMLElement | null = null;
  private r: THREE.WebGLRenderer;
  private pipe: Pipeline;
  private scene = new THREE.Scene();
  private cam = new THREE.PerspectiveCamera(FOV, 1, 0.5, 600);
  private ctl: OrbitControls;
  private hemi = new THREE.HemisphereLight('#fff', '#c9a27a', 1.5);
  private sun = new THREE.DirectionalLight('#fff', 2);
  private bulbs = [0, 1, 2, 3].map(() => new THREE.PointLight('#ffc57a', 0, 12, 1.25));
  private world = new THREE.Group();
  private plots: Plot[] = [];
  stage: Stage | null = null;
  private lamps: Lamp[] = [];
  private nightGoal = 0;
  private w = 1;
  private h = 1;
  private dpr = 1;
  private inset = { right: 0, bottom: 0, top: 72 };
  private offs = { x: 0, y: 0 };
  private flying = false;
  private busy = false;
  private ray = new THREE.Raycaster();
  private ptr = new THREE.Vector2(9, 9);
  private ptrPx = { x: 0, y: 0 };
  private moved = false;
  private hot: Item | null = null;
  private hotPlot: Plot | null = null;
  private down = { x: 0, y: 0, t: 0 };
  private anchor: THREE.Object3D | null = null;
  private anchorY = 1;
  private bub = 0;
  private looks = loadLooks();
  private clock = new THREE.Timer();
  private t = 0;
  private slow = 0;
  private cols = 5;
  private warmup = 0;
  private queue: (() => void)[] = [];
  private fogK = { a: 900, b: 999 };

  constructor() {
    this.canvas.setAttribute('aria-label', 'مشهد ثلاثي الأبعاد تفاعلي');
    this.canvas.tabIndex = -1;
    this.canvas.style.cssText = 'position:absolute;inset:0;width:100%;height:100%;display:block;touch-action:none;outline:none';
    this.r = new THREE.WebGLRenderer({ canvas: this.canvas, antialias: false, powerPreference: 'high-performance', stencil: false });
    this.r.autoClear = true;
    this.r.shadowMap.enabled = true;
    this.r.shadowMap.type = THREE.PCFShadowMap;
    this.pipe = new Pipeline(this.r, 4);
    this.dpr = Math.min(devicePixelRatio || 1, 2);
    this.ctl = new OrbitControls(this.cam, this.canvas);
    Object.assign(this.ctl, { enableDamping: true, dampingFactor: 0.07, rotateSpeed: 0.65, zoomSpeed: 0.8, minPolarAngle: 0.25, maxPolarAngle: 1.47, zoomToCursor: false });
    this.ctl.addEventListener('start', () => (this.flying = false));

    const s = this.sun;
    s.castShadow = true;
    s.shadow.mapSize.set(innerWidth < 768 ? 1536 : 2560, innerWidth < 768 ? 1536 : 2560);
    s.shadow.radius = 3.2;
    s.shadow.normalBias = 0.03;
    s.shadow.bias = -0.0004;
    this.scene.add(this.hemi, s, s.target, ...this.bulbs, this.world, fxRoot);
    const ground = geo().raw(new THREE.PlaneGeometry(700, 700).rotateX(-Math.PI / 2), '#fff', 0, -0.42, 0, { tex: 'paper', uv: 0.125, part: 0.02 }).build() as THREE.Mesh;
    ground.castShadow = false;
    ground.name = 'ground';
    this.scene.add(ground);
    env.setNight = (n) => this.setNight(n);
    env.isNight = () => this.nightGoal > 0.5;
    this.light(0);
    this.bind();
    new ResizeObserver(() => this.resize()).observe(this.canvas);
    this.clock.connect(document);
    requestAnimationFrame(this.loop);
  }

  /* ------------------------------------------------ start: build the overview one house per frame */
  async start() {
    try {
      await Promise.race([
        Promise.all([document.fonts.load('700 74px "Aref Ruqaa"', 'مصر'), document.fonts.load('500 38px "Playpen Sans Arabic"', 'البيت')]),
        new Promise((f) => setTimeout(f, 2500)),
      ]);
    } catch {
      /* the cards fall back to a system font */
    }
    this.resize();
    for (let i = 0; i < countries.length; i++) {
      this.plot(i);
      set({ progress: (i + 1) / countries.length });
      await new Promise((f) => setTimeout(f, 0));
    }
    this.layout();
    this.place(this.viewWorld(), true);
    const v = this.viewWorld();
    this.warmup = 0;
    set({ ready: true });
    this.place({ ...v, dist: v.dist * 1.35, el: v.el + 0.3 }, true);
    this.fly(v, calm ? 0.01 : 2.2);
    this.plots.forEach((p, i) => {
      const o = p.group;
      if (calm) return;
      o.scale.set(1, 0.001, 1);
      anim(0.9, (k) => o.scale.set(1, Math.max(0.001, k), 1), ease.back, undefined, o, 0.35 + i * 0.055);
    });
    this.idleThumbs();
  }

  private plot(i: number) {
    const c = countries[i];
    detail.k = 0.44;
    const H = buildHouse(c.id);
    for (const it of H.items) for (const f of it.ticks) f(0, 0.016);
    const b = bake(H.root);
    b.add(...H.embers());
    const top = H.top;
    H.dispose();
    detail.k = 1;
    const group = new THREE.Group();
    const spin = new THREE.Group();
    spin.rotation.y = -Math.PI / 4;
    spin.name = 'spin';
    spin.add(b);
    group.add(spin);
    const card = geo().raw(new THREE.PlaneGeometry(13.8, 14.95).rotateX(-Math.PI / 2), '#fff', 0, -0.4, 1.5, { part: 0.02 }).build() as THREE.Mesh;
    const m = ownMat('');
    m.map = cardTexture(ar(i + 1), c.name, c.house, c.arab);
    m.alphaTest = 0.5;
    card.material = m;
    card.castShadow = false;
    const holder = new THREE.Group();
    holder.add(group, card);
    const proxy = new THREE.Mesh(new THREE.BoxGeometry(8.4, top + 1, 8.4).translate(0, top / 2, 0), new THREE.MeshBasicMaterial());
    proxy.rotation.y = -Math.PI / 4;
    proxy.visible = false;
    const pc = new THREE.Mesh(new THREE.BoxGeometry(13.8, 0.1, 14.95).translate(0, -0.4, 1.5), new THREE.MeshBasicMaterial());
    pc.visible = false;
    proxy.userData.extra = pc;
    holder.add(proxy, pc);
    this.world.add(holder);
    this.plots.push({ id: c.id, group: holder, baked: spin, proxy, top, pos: holder.position });
  }

  private layout() {
    const availW = this.w - this.inset.right, availH = this.h - Math.min(this.inset.bottom, 62) - this.inset.top;
    const a = availW / availH;
    const cols = (this.cols = a > 1.05 ? 5 : a > 0.62 ? 4 : 3);
    const rows = Math.ceil(15 / cols);
    this.plots.forEach((p, i) => {
      const c = i % cols, r = Math.floor(i / cols);
      const inRow = r === rows - 1 ? 15 - (rows - 1) * cols : cols;
      p.group.position.set(((cols - 1) / 2 - c - (cols - inRow) / 2) * 15.3, 0, (r - (rows - 1) / 2) * 21.5 - 0.5);
    });
  }

  /* ------------------------------------------------ views */
  private fit(W: number, Hh: number) {
    const aw = Math.max(120, this.w - this.inset.right), ah = Math.max(120, this.h - this.inset.bottom - this.inset.top);
    return Math.max((Hh / TAN) * (this.h / ah), (W / TAN) * (this.h / aw));
  }
  private viewWorld(): View {
    const rows = Math.ceil(15 / this.cols), el = 0.98;
    return { at: new THREE.Vector3(0, 0.5, 0.6), dist: this.fit(this.cols * 7.65 * 1.1 + 1.5, rows * 10.6 * Math.sin(el) + 4), az: 0, el };
  }
  private viewHouse(p: Plot): View {
    const el = 0.56, t = this.stage instanceof House && this.stage.open ? p.top + 3 : p.top;
    return { at: p.pos.clone().add(new THREE.Vector3(0, t * 0.42, 0)), dist: this.fit(6.9, (t * Math.cos(el) + 11.5 * Math.sin(el)) / 2 + 0.7), az: 0, el };
  }
  private viewRoom(): View {
    const el = 0.56;
    return { at: new THREE.Vector3(0, this.stage?.target.y ?? 1.2, 0.1), dist: this.fit(5.7, (3.5 * Math.cos(el) + 10.6 * Math.sin(el)) / 2 + 0.35), az: 0, el };
  }
  home() {
    const m = get().mode;
    const c = get().country;
    this.go(m === 'world' ? () => this.viewWorld() : m === 'house' ? () => this.viewHouse(this.plotOf(c)) : () => this.viewRoom(), 1.1);
  }
  private plotOf(id: string) {
    return this.plots.find((p) => p.id === id)!;
  }
  /** the last view somebody asked for: re-applied when the window or the notebook changes size */
  private gen: () => View = () => this.viewWorld();
  private flight = 0;
  private go(g: () => View, d = 1.3, done?: () => void) {
    this.gen = g;
    this.fly(g(), d, done);
  }
  private cut(g: () => View) {
    this.gen = g;
    this.flight++;
    this.flying = false;
    this.place(g(), true);
  }
  private place(v: View, clamp = false) {
    this.cam.position.set(Math.sin(v.az) * Math.cos(v.el), Math.sin(v.el), Math.cos(v.az) * Math.cos(v.el)).multiplyScalar(v.dist).add(v.at);
    this.ctl.target.copy(v.at);
    if (clamp) {
      this.ctl.minDistance = 3;
      this.ctl.maxDistance = v.dist * 1.7;
    }
    this.cam.lookAt(v.at);
  }
  private fly(v: View, d = 1.5, done?: () => void) {
    const a = this.ctl.target.clone(), o = V.copy(this.cam.position).sub(a);
    const r0 = o.length();
    const e0 = Math.asin(THREE.MathUtils.clamp(o.y / r0, -1, 1));
    let z0 = Math.atan2(o.x, o.z) - v.az;
    z0 = Math.atan2(Math.sin(z0), Math.cos(z0)) + v.az;
    this.flying = true;
    const ticket = ++this.flight;
    this.ctl.minDistance = Math.min(3, v.dist * 0.4);
    this.ctl.maxDistance = Math.max(v.dist * 1.7, r0);
    const far = a.distanceTo(v.at);
    const lift = Math.min(far * 0.25, 14);
    anim(calm ? 0.01 : d, (k) => {
      if (!this.flying || ticket !== this.flight) return;
      const r = Math.exp(lerp(Math.log(r0), Math.log(v.dist), k)) + Math.sin(k * Math.PI) * lift;
      this.place({ at: a.clone().lerp(v.at, k), dist: r, az: lerp(z0, v.az, k), el: lerp(e0, v.el, k) });
    }, ease.io, () => {
      if (ticket !== this.flight) return;
      this.flying = false;
      this.ctl.maxDistance = v.dist * 1.7;
      done?.();
    }, 'fly');
  }

  /* ------------------------------------------------ navigation */
  /** pop-up book: only the chosen house stands, the others lie folded in the page */
  private fold(keep: string | null) {
    this.plots.forEach((p, i) => {
      const o = p.baked!;
      const up = keep === null;
      const a = o.scale.y, b = up ? 1 : 0.0001;
      if (p.id === keep || Math.abs(a - b) < 0.01) return;
      if (up) o.visible = true;
      anim(calm ? 0.01 : up ? 0.8 : 0.45, (k) => (o.scale.y = Math.max(0.0001, a + (b - a) * k)), up ? ease.back : ease.io, () => (o.visible = up), o, up ? (i % 5) * 0.05 : 0);
    });
  }
  private dayBefore: boolean | null = null;
  private leave() {
    if (this.dayBefore !== null) {
      this.setNight(this.dayBefore, true);
      this.dayBefore = null;
    }
    this.unhover();
    this.hush();
    clearFx();
    if (this.stage) {
      const s = this.stage;
      const p = this.plots.find((q) => q.id === get().country);
      if (p && s instanceof House) {
        p.baked!.visible = true;
        p.baked!.scale.y = 1;
      }
      s.dispose();
      this.stage = null;
      this.lamps = [];
    }
  }
  private enter(s: Stage) {
    this.stage = s;
    this.lamps = [...s.lamps().sort((a, b) => b.power - a.power), ...(s instanceof House ? s.warm : [])].slice(0, 4);
    const names = [...new Set(s.items.map((i) => i.name))];
    set({ names, seen: [], people: s.people.map((p) => ({ name: p.name, look: p.look })), active: 0, exploded: false, storeys: s instanceof House ? s.lv.length : 1 });
  }
  private keyFor(i: number) {
    const g = get();
    return g.mode === 'guide' ? g.who : `${g.country}:${i}`;
  }
  private dressUp(s: Stage) {
    s.people.forEach((p, i) => {
      const l = this.looks[this.keyFor(i)];
      if (l) p.setLook(l);
    });
  }

  goWorld() {
    const from = get().mode;
    if (from === 'world') return this.home();
    play('paper');
    if (from === 'house') {
      set({ mode: 'world', tab: 'place' });
      const s = this.stage as House;
      const wasOpen = s.open;
      if (wasOpen) s.explode(false);
      this.go(() => this.viewWorld(), 1.7);
      wait(wasOpen ? 1.1 : 0.3, () => get().mode === 'world' && this.leave());
      this.fold(null);
      set({ names: [], people: [], bubble: null });
      return;
    }
    this.turn(() => {
      this.leave();
      set({ mode: 'world', tab: 'place', names: [], people: [] });
      this.world.visible = true;
      for (const p of this.plots) {
        p.baked!.visible = true;
        p.baked!.scale.y = 1;
      }
      this.layout();
      this.cut(() => this.viewWorld());
    });
  }

  goHouse(id: string) {
    const from = get().mode;
    if (this.busy) return;
    if (from === 'house' && id === get().country && this.stage) return this.home();
    const open = () => {
      this.leave();
      set({ mode: 'house', country: id, tab: 'place' });
      const p = this.plotOf(id);
      const H = buildHouse(id);
      H.root.rotation.y = -Math.PI / 4;
      p.group.add(H.root);
      this.fold(id);
      anim(0.01, () => {}, ease.lin, undefined, p.baked);
      p.baked!.visible = false;
      this.dressUp(H);
      this.enter(H);
      return p;
    };
    if (from === 'room' || from === 'guide') {
      play('paper');
      return this.turn(() => {
        this.world.visible = true;
        this.layout();
        const p = open();
        this.cut(() => this.viewHouse(p));
      });
    }
    play('pop');
    const p = open();
    this.go(() => this.viewHouse(p), from === 'house' ? 1.9 : 1.8, () => this.stage?.people.forEach((q) => q.pose('wave', 1.8)));
  }

  goRoom(id: string) {
    if (this.busy) return;
    play('paper');
    this.turn(() => {
      this.leave();
      this.world.visible = false;
      set({ mode: 'room', country: id, tab: 'place' });
      this.openRoom(buildRoom(id));
    });
  }

  goGuide(who: Who, tab?: string) {
    if (this.busy) return;
    if (get().mode === 'guide' && get().who === who && this.stage) {
      if (tab) set({ tab });
      return;
    }
    play('paper');
    this.turn(() => {
      this.leave();
      this.world.visible = false;
      set({ mode: 'guide', who, tab: tab ?? (who === 'his' ? 'body' : 'worship') });
      this.openRoom(who === 'his' ? hisRoom() : herRoom());
      this.dayBefore = get().night;
      this.setNight(who === 'his', true);
      const t = get().tab;
      wait(1.5, () => get().mode === 'guide' && get().tab === t && this.spot(t));
    });
  }

  private openRoom(R: Room) {
    R.root.rotation.y = -Math.PI / 4;
    this.scene.add(R.root);
    this.dressUp(R);
    this.enter(R);
    this.cut(() => this.viewRoom());
    if (calm) return;
    // pop-up book: the room unfolds from the page
    R.items.forEach((it, i) => {
      const s = it.root.scale.clone();
      if (it === R.floor) return;
      const wall = it.root.parent !== R.root;
      it.root.scale.set(s.x, 0.001, s.z);
      anim(0.55, (k) => it.root.scale.set(s.x, Math.max(0.001, s.y * k), s.z), ease.back, () => it.root.scale.copy(s), it.root, (wall ? 0.25 : 0.45) + (i % 24) * 0.03);
    });
  }

  /** page turn: cover, swap, reveal */
  private turn(f: () => void) {
    if (this.busy) return;
    this.busy = true;
    const u = this.pipe.mat.uniforms.uWipe;
    anim(calm ? 0.01 : 0.55, (k) => (u.value = 0.001 + k * 0.998), ease.io, () => {
      f();
      // let the new stage compile behind the page before it turns
      wait(0.12, () => {
        this.busy = false;
        this.cut(this.gen);
        this.offs = { x: this.inset.right / 2, y: (this.inset.bottom - this.inset.top) / 2 };
        anim(calm ? 0.01 : 0.75, (k) => (u.value = 1 + k), ease.io, () => (u.value = 0), 'wipe');
      });
    }, 'wipe');
  }

  /* ------------------------------------------------ actions used by the notebook */
  setNight(n: boolean, now = false) {
    this.nightGoal = n ? 1 : 0;
    if (now) this.light((env.night = shared.uNight.value = this.nightGoal));
    set({ night: n });
  }
  mute(m: boolean) {
    setMuted(m);
    set({ muted: m });
  }
  explode() {
    if (!(this.stage instanceof House)) return;
    this.stage.explode();
    play('wood');
    set({ exploded: this.stage.open });
    this.home();
  }
  /** fire the next item that carries this name */
  private pokeAt = new Map<string, number>();
  poke(name: string) {
    const l = this.stage?.items.filter((i) => i.name === name) ?? [];
    if (!l.length) return;
    const n = this.pokeAt.get(name) ?? 0;
    this.pokeAt.set(name, n + 1);
    this.use(l[n % l.length]);
  }
  kit() {
    return (this.stage as GuideRoom | null)?.kit;
  }
  run(it: Item | undefined, f?: () => void, title?: string, text?: string) {
    if (!it) return;
    if (f) {
      f();
      this.say(it, title ?? it.name, text);
    } else this.use(it);
  }
  spot(k: string) {
    const s = (this.stage as GuideRoom | null)?.spots?.[k];
    if (!s) return this.home();
    const at = this.stage!.root.localToWorld(new THREE.Vector3(...s.at));
    this.go(() => {
      const aw = Math.max(200, this.w - this.inset.right), ah = Math.max(200, this.h - this.inset.bottom - this.inset.top);
      return { at, dist: s.dist * Math.max(1, this.h / ah / 1.1, (this.h / aw) * 1.05), az: 0, el: 0.5 };
    }, 1.3);
  }
  focusPerson(i: number) {
    const p = this.stage?.people[i];
    if (!p) return;
    set({ active: i });
    const at = p.root.getWorldPosition(new THREE.Vector3());
    at.y += p.seat ? p.seat + 0.35 : 0.92;
    const big = p.root.scale.x;
    at.y += (big - 1) * 0.9;
    this.go(() => ({ at, dist: this.fit(0.95 * big, 1.15 * big), az: p.seat ? p.root.rotation.y - Math.PI / 4 : 0, el: 0.2 }), 1.1);
  }
  greet(i: number) {
    const p = this.stage?.people[i];
    if (p) this.use(p);
  }
  setLook(i: number, l: Look) {
    const p = this.stage?.people[i];
    if (!p) return;
    this.unhover();
    p.setLook(l);
    p.hop(0.08);
    p.fx('heart', 1.5, { n: 3, up: 0.7, size: 0.13, g: -0.1, out: 0.35 });
    play('cloth');
    this.looks[this.keyFor(i)] = l;
    try {
      localStorage.setItem(KEY, JSON.stringify(this.looks));
    } catch {
      /* private mode: the outfit just lasts for this visit */
    }
    set({ people: this.stage!.people.map((q) => ({ name: q.name, look: q.look })) });
  }
  resetLook(i: number) {
    const g = get();
    const base = g.mode === 'guide' ? (g.who === 'his' ? guideM : guideF) : byId(g.country)[i ? 'f' : 'm'];
    this.setLook(i, base);
    delete this.looks[this.keyFor(i)];
    try {
      localStorage.setItem(KEY, JSON.stringify(this.looks));
    } catch {
      /* see above */
    }
  }
  party(i: number) {
    const p = this.stage?.people[i];
    if (!p) return;
    play('chime');
    p.pose('heart', 2.5);
    p.fx('heart', 1.5, { n: 10, up: 1, size: 0.15, g: -0.1, out: 0.6 });
    p.fx('star', 1.3, { n: 8, up: 0.9, size: 0.13, g: -0.1, out: 0.7 });
    this.say(p, 'تمام كده', 'لبسك حلو عليّا');
    this.home();
  }

  /* ------------------------------------------------ tapping things */
  private say(it: Item, title: string, text?: string, sub?: string) {
    const b = new THREE.Box3().setFromObject(it.root);
    const o = it.root.getWorldPosition(new THREE.Vector3());
    this.anchor = it.root;
    this.anchorY = Math.min(Math.max(0.25, b.max.y - o.y + 0.12), 3.2);
    this.bub++;
    const key = this.bub;
    set({ bubble: { title, text: text || undefined, sub: sub || undefined, key } });
    setTimeout(() => get().bubble?.key === key && this.hush(), 3600);
  }
  hush() {
    set({ bubble: null });
    this.anchor = null;
  }
  private use(it: Item, hit?: THREE.Vector3) {
    const s = this.stage;
    if (!s) return;
    if (s instanceof Room && it === s.floor && hit) {
      const g = get();
      const p = s.people[g.active] ?? s.people[0];
      if (p && !p.seat) {
        const l = s.root.worldToLocal(hit.clone());
        p.walkTo(THREE.MathUtils.clamp(l.x, s.walk.x0, s.walk.x1), THREE.MathUtils.clamp(l.z, s.walk.z0, s.walk.z1));
        spawn('star', hit, { n: 3, up: 0.5, size: 0.1, out: 0.2, g: -0.3, d: 0.9 });
        this.mark(it);
        play('step');
        return this.say(it, '', undefined);
      }
    }
    if (it instanceof Person) set({ active: Math.max(0, s.people.indexOf(it)) });
    const line = it.fire();
    if (s instanceof House) set({ exploded: s.open });
    this.mark(it);
    const c = get();
    if (it instanceof Person) this.say(it, line || it.name, it.name, c.mode === 'guide' ? undefined : byId(c.country).hi[1]);
    else this.say(it, it.name, line || it.note);
  }
  private mark(it: Item) {
    const g = get();
    if (!g.seen.includes(it.name)) set({ seen: [...g.seen, it.name] });
  }

  private pick(): { it?: Item; plot?: Plot; at?: THREE.Vector3 } {
    this.ray.setFromCamera(this.ptr, this.cam);
    if (this.stage) {
      const hits = this.ray.intersectObject(this.stage.root, true);
      for (const h of hits) {
        let o: THREE.Object3D | null = h.object;
        let hidden = false;
        let it: Item | undefined;
        while (o) {
          if (!o.visible) hidden = true;
          if (!it && o.userData.item) it = o.userData.item;
          o = o.parent;
        }
        if (!hidden && it) return { it, at: h.point };
      }
    }
    if (this.world.visible) {
      let best: { p: Plot; d: number } | null = null;
      for (const p of this.plots) {
        if (this.stage && p.id === get().country) continue;
        const h = this.ray.intersectObjects(this.stage ? [p.proxy.userData.extra] : [p.proxy, p.proxy.userData.extra], false)[0];
        if (h && (!best || h.distance < best.d)) best = { p, d: h.distance };
      }
      if (best) return { plot: best.p };
    }
    return {};
  }

  private paint(it: Item, on: boolean) {
    it.root.traverse((o) => {
      const m = o as THREE.Mesh;
      if (!m.isMesh) return;
      let q: THREE.Object3D | null = m;
      while (q && !q.userData.item) q = q.parent;
      if (q !== it.root) return;
      const mt = m.material as WMat;
      if (!mt.userData?.u) return;
      if (mt.userData.own) mt.userData.u.uHi.value = on ? 1 : 0;
      else if (on) {
        m.userData.m0 = mt;
        m.material = hiMat(mt);
      } else if (m.userData.m0) {
        m.material = m.userData.m0;
        m.userData.m0 = null;
      }
    });
  }
  private unhover() {
    if (this.hot) this.paint(this.hot, false);
    this.hot = null;
    this.hotPlot = null;
    this.canvas.style.cursor = '';
    if (get().hover) set({ hover: null });
  }
  private hoverStep() {
    if (!this.moved || this.busy || this.flying) return;
    this.moved = false;
    const { it, plot } = this.pick();
    if (it === this.hot && plot === (this.hotPlot ?? undefined)) return;
    this.unhover();
    if (it) {
      this.hot = it;
      this.paint(it, true);
      set({ hover: it.name });
    } else if (plot) {
      this.hotPlot = plot;
      const o = plot.group;
      anim(0.5, (k) => (o.position.y = Math.sin(k * Math.PI) * 0.5), ease.lin, () => (o.position.y = 0), o.uuid + 'up');
      set({ hover: byId(plot.id).name });
    }
    this.canvas.style.cursor = it || plot ? 'pointer' : '';
  }

  private bind() {
    const c = this.canvas;
    const at = (e: PointerEvent) => {
      const b = c.getBoundingClientRect();
      this.ptrPx = { x: e.clientX - b.left, y: e.clientY - b.top };
      this.ptr.set((this.ptrPx.x / b.width) * 2 - 1, -(this.ptrPx.y / b.height) * 2 + 1);
    };
    c.addEventListener('pointermove', (e) => {
      at(e);
      if (e.pointerType === 'mouse' && !e.buttons) this.moved = true;
      if (this.tagEl) this.tagEl.style.transform = `translate(${this.ptrPx.x}px,${this.ptrPx.y}px)`;
    });
    c.addEventListener('pointerleave', () => this.unhover());
    c.addEventListener('pointerdown', (e) => {
      at(e);
      this.down = { x: e.clientX, y: e.clientY, t: performance.now() };
    });
    c.addEventListener('pointerup', (e) => {
      if (e.button || Math.hypot(e.clientX - this.down.x, e.clientY - this.down.y) > 7 || performance.now() - this.down.t > 600 || this.busy) return;
      at(e);
      const h = this.pick();
      if (h.it) this.use(h.it, h.at);
      else if (h.plot) this.goHouse(h.plot.id);
      else this.hush();
    });
    c.addEventListener('webglcontextlost', (e) => {
      e.preventDefault();
      set({ failed: true });
    });
  }

  /* ------------------------------------------------ frame */
  setInset(right: number, bottom: number, top: number) {
    if (this.inset.right === right && this.inset.bottom === bottom && this.inset.top === top) return;
    this.inset = { right, bottom, top };
    if (get().ready && !this.busy) this.fly(this.gen(), 0.9);
  }
  private resize() {
    const w = this.canvas.clientWidth || 1, h = this.canvas.clientHeight || 1;
    if (w === this.w && h === this.h && this.pipe.rt.width > 8) return;
    this.w = w;
    this.h = h;
    this.r.setPixelRatio(this.dpr);
    this.r.setSize(w, h, false);
    this.pipe.size(w, h, this.dpr);
    this.cam.aspect = w / h;
    this.cam.updateProjectionMatrix();
    if (get().ready) {
      if (!this.stage) this.layout();
      if (!this.busy) this.fly(this.gen(), 0.6);
    }
  }
  private light(n: number) {
    this.hemi.intensity = lerp(1.7, 1.12, n);
    this.hemi.color.set('#fffcf8').lerp(C.set('#cdbbd8'), n);
    this.hemi.groundColor.set('#d9b48c').lerp(C.set('#96707a'), n);
    this.sun.intensity = lerp(2.1, 1.1, n);
    this.sun.color.set('#fff4e4').lerp(C.set('#d6c6e6'), n);
  }

  private loop = () => {
    requestAnimationFrame(this.loop);
    if (this.still) return;
    this.step();
  };
  private still = false;
  /** draw one settled frame, then hold it */
  freeze(sec = 0) {
    this.skip(sec);
    this.still = true;
    this.r.info.autoReset = false;
    this.r.info.reset();
    this.step();
    const { calls, triangles } = this.r.info.render;
    this.r.info.autoReset = true;
    return { calls, triangles };
  }
  thaw() {
    this.still = false;
  }
  private step() {
    this.clock.update();
    const raw = this.clock.getDelta();
    const dt = Math.min(raw, 0.05);
    this.t += dt;
    const t = this.t;
    shared.uTime.value = t;
    stepAnims(dt);
    if (Math.abs(env.night - this.nightGoal) > 0.001) {
      env.night += (this.nightGoal - env.night) * (1 - Math.exp(-dt * 2.6));
      shared.uNight.value = env.night;
      this.light(env.night);
    }
    if (!this.flying) this.ctl.update();
    this.stage?.tick(t, dt, this.cam.position);
    stepFx(dt);
    this.hoverStep();

    // camera offset so that the notebook never covers the subject
    const k = 1 - Math.exp(-dt * 6);
    this.offs.x += (this.inset.right / 2 - this.offs.x) * k;
    this.offs.y += ((this.inset.bottom - this.inset.top) / 2 - this.offs.y) * k;
    this.cam.setViewOffset(this.w, this.h, this.offs.x, this.offs.y, this.w, this.h);

    // sun follows the subject, its frustum hugs the scene
    const mode = get().mode, f = this.ctl.target;
    const ext = mode === 'world' ? 52 : mode === 'house' ? 15 : 7.6;
    const sc = this.sun.shadow.camera;
    if (sc.right !== ext) {
      sc.left = sc.bottom = -ext;
      sc.right = sc.top = ext;
      sc.near = 1;
      sc.far = 160;
      sc.updateProjectionMatrix();
    }
    const c = mode === 'house' ? this.plotOf(get().country).pos : mode === 'world' ? V.set(0, 0, 0) : V.set(0, 0, 0);
    this.sun.target.position.copy(c);
    this.sun.position.set(c.x - 18, c.y + 56, c.z + 42);

    warmth().opacity = env.night * 0.62;
    this.bulbs.forEach((b, i) => {
      const l = this.lamps[i];
      if (!l) return void (b.intensity = 0);
      l.at.getWorldPosition(b.position);
      b.color.set(l.color);
      b.intensity = l.power * 0.42 * l.on * lerp(0.2, 1, env.night) * (mode === 'house' ? 0.7 : 1);
    });

    const d = this.cam.position.distanceTo(f);
    const goalA = mode === 'world' ? d + 60 : d + (mode === 'house' ? 16 : 9), goalB = goalA + (mode === 'world' ? 90 : mode === 'house' ? 42 : 24);
    this.fogK.a += (goalA - this.fogK.a) * (this.busy ? 1 : k);
    this.fogK.b += (goalB - this.fogK.b) * (this.busy ? 1 : k);
    this.pipe.mat.uniforms.uFog.value.set(this.fogK.a, this.fogK.b);

    // the overview only moves while something animates, so its shadow map can rest
    this.r.shadowMap.autoUpdate = mode !== 'world' || busyAnims() || this.warmup < 20;
    if (get().ready) this.warmup++;
    if (this.w > 2 && !get().failed) this.pipe.render(this.scene, this.cam);
    this.bubble();
    this.tune(raw);
    if (this.queue.length && !this.busy && !this.flying) {
      this.urgent = Math.max(0, this.urgent - 1);
      this.queue.shift()!();
    }
  }

  private bubble() {
    const e = this.bubbleEl;
    if (!e || !this.anchor) return;
    this.anchor.getWorldPosition(V);
    V.y += this.anchorY;
    V.project(this.cam);
    const x = THREE.MathUtils.clamp(((V.x + 1) / 2) * this.w, 96, this.w - this.inset.right - 96), y = THREE.MathUtils.clamp(((1 - V.y) / 2) * this.h, 120, this.h - this.inset.bottom - 20);
    e.style.transform = `translate(${x}px,${y}px) translate(-50%,-100%)`;
  }

  /** drop the resolution on slow machines rather than the frame rate */
  private tune(dt: number) {
    if (document.hidden || !get().ready || dt > 0.5) return;
    this.slow = this.slow * 0.96 + dt * 0.04;
    if (this.t > 6 && this.slow > 0.03 && this.dpr > 0.85) {
      this.dpr = Math.max(0.85, this.dpr * 0.82);
      this.slow = 0.016;
      this.r.setPixelRatio(this.dpr);
      this.r.setSize(this.w, this.h, false);
      this.pipe.size(this.w, this.h, this.dpr);
    }
  }

  /** advance every animation without drawing (used when checking the scene in a slow software renderer) */
  skip(sec: number) {
    for (let i = 0; i < sec / 0.05; i++) {
      stepAnims(0.05);
      this.t += 0.05;
      this.stage?.tick(this.t, 0.05, this.cam.position);
      env.night += (this.nightGoal - env.night) * 0.15;
    }
    shared.uNight.value = env.night;
    this.light(env.night);
    this.offs = { x: this.inset.right / 2, y: (this.inset.bottom - this.inset.top) / 2 };
    this.fogK = { a: 900, b: 999 };
    this.ctl.update();
  }

  /* ------------------------------------------------ little portraits for the notebook */
  private tcam = new THREE.PerspectiveCamera(18, 1, 0.1, 60);
  private snap(o: THREE.Object3D, kind: 'full' | 'head' | 'house', top = 7) {
    const Z = -3000;
    o.position.set(0, 0, Z);
    this.scene.add(o);
    const c = this.tcam;
    const full = kind === 'full';
    c.aspect = full ? 0.6 : 1;
    c.fov = kind === 'house' ? 18 : 16;
    c.updateProjectionMatrix();
    if (kind === 'head') {
      c.position.set(0.25, 1.62, Z + 3.5);
      c.lookAt(0, 1.38, Z);
    } else if (full) {
      c.position.set(0.5, 1.5, Z + 7.2);
      c.lookAt(0, 0.92, Z);
    } else {
      const f = Math.max(1, top / 8.2);
      c.position.set(0, 27 * f, Z + 38 * f);
      c.lookAt(0, top * 0.4, Z);
    }
    const n = env.night;
    this.light(0);
    const b = this.bulbs.map((q) => q.intensity);
    this.bulbs.forEach((q) => (q.intensity = 0));
    warmth().opacity = 0;
    const sh = this.r.shadowMap;
    sh.autoUpdate = false;
    const url = this.pipe.snap(this.scene, c, full ? 168 : 200, full ? 280 : 200);
    this.light(n);
    this.bulbs.forEach((q, i) => (q.intensity = b[i]));
    this.scene.remove(o);
    return url;
  }
  private portraits = new Map<string, string>();
  /** portrait of a look, cached; returns null while it waits for its turn */
  portrait(l: Look, kind: 'full' | 'head', done: (u: string) => void) {
    const k = kind + JSON.stringify(l);
    const u = this.portraits.get(k);
    let on = true;
    const off = () => void (on = false);
    if (u) {
      done(u);
      return off;
    }
    const job = () => {
      if (!on) return;
      let v = this.portraits.get(k);
      if (!v) {
        detail.k = 0.8;
        const p = new Person('', l);
        detail.k = 1;
        v = this.snap(p.root, kind);
        p.root.traverse((o) => (o as THREE.Mesh).isMesh && (o as THREE.Mesh).geometry.dispose());
        this.portraits.set(k, v);
      }
      done(v);
    };
    // what the reader is looking at goes before the background pictures
    this.queue.splice(this.urgent++, 0, job);
    return off;
  }
  private urgent = 0;
  private idleThumbs() {
    for (const p of this.plots) this.queue.push(() => {
      const g = new THREE.Group();
      const b = p.baked!.clone();
      b.visible = true;
      b.scale.set(1, 1, 1); // it may be folded in the page right now
      g.add(b);
      const u = this.snap(g, 'house', p.top);
      set({ thumbs: { ...get().thumbs, [p.id]: u } });
    });
  }
}
const C = new THREE.Color();

let E: Engine | null = null;
export const engine = () => (E ??= new Engine());
if ((import.meta as unknown as { env: { DEV: boolean } }).env.DEV) (window as unknown as Record<string, unknown>).eng = engine;
