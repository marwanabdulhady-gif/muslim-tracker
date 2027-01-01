/**
 * Prints the book's drawings as PNG files: the fifteen houses, the thirty
 * characters (each country's man and woman), the fifteen rooms, and the two
 * guide rooms — painted by the same engine the interactive book uses.
 *
 * A small headless browser drives this one picture at a time (`__printList`,
 * `__printOne`) and saves what it gets to disk, so a slow software renderer
 * only costs one picture if it runs out of memory. Opening the book with
 * `?print` prints everything in one go for a quick look.
 */
import * as THREE from 'three';
import { countries } from './data/countries';
import type { Look } from './data/countries';
import { engine } from './three/engine';
import { detail } from './three/geo';
import { Person } from './three/person';
import { get, set, useApp } from './store';

export type Printed = { id: string; url: string };

/** The engine's private helpers, used read-only to frame each picture. */
type Inside = {
  tcam: THREE.PerspectiveCamera;
  scene: THREE.Scene;
  pipe: { snap: (scene: THREE.Scene, cam: THREE.PerspectiveCamera, w: number, h: number) => string };
  light: (n: number) => void;
  bulbs: THREE.PointLight[];
  plots: { id: string; baked?: THREE.Object3D; top: number; group: THREE.Group }[];
};

type Runner = Inside & {
  goRoom: (id: string) => void;
  goGuide: (who: 'his' | 'hers', tab?: string) => void;
  setNight: (n: boolean, now?: boolean) => void;
  skip: (sec: number) => void;
};

const Z = -3000;

/**
 * Render one object on its own in flat daylight with a transparent
 * background — the same trick the engine uses for its notebook pictures,
 * but at the size a phone screen needs.
 */
function frame(E: Inside, o: THREE.Object3D, cam: THREE.PerspectiveCamera, w: number, h: number): string {
  o.position.set(0, 0, Z);
  E.scene.add(o);
  const n = E.bulbs.map((q) => q.intensity);
  E.light(0);
  E.bulbs.forEach((q) => (q.intensity = 0));
  const url = E.pipe.snap(E.scene, cam, w, h);
  E.light(1);
  E.light(0);
  E.bulbs.forEach((q, i) => (q.intensity = n[i]));
  E.scene.remove(o);
  return url;
}

const wait = (ms: number) => new Promise((r) => setTimeout(r, ms));

/** Ids of every picture, in the order they are printed. */
export function pictureIds(): string[] {
  const list: string[] = [];
  for (const c of countries) list.push(`${c.id}_house`);
  for (const c of countries) list.push(`${c.id}_m_person`, `${c.id}_f_person`);
  for (const c of countries) list.push(`${c.id}_room`);
  list.push('guide_his_room', 'guide_hers_room');
  return list;
}

async function one(id: string): Promise<string> {
  const e = engine() as unknown as Runner;
  const [a, b, c] = id.split('_');
  if (b === 'house') {
    const p = e.plots.find((q) => q.id === a);
    if (!p) throw new Error(`no house ${a}`);
    const g = new THREE.Group();
    const baked = p.baked!.clone();
    baked.visible = true;
    baked.scale.set(1, 1, 1);
    g.add(baked);
    const cam = e.tcam;
    const f = Math.max(1, p.top / 8.2);
    cam.fov = 18;
    cam.aspect = 1;
    cam.updateProjectionMatrix();
    cam.position.set(0, 27 * f, Z + 38 * f);
    cam.lookAt(0, p.top * 0.4, Z);
    return frame(e, g, cam, 420, 420);
  }
  if (b === 'room') {
    e.goRoom(a);
    await wait(1200);
    e.setNight(false, true);
    e.skip(1.8);
    return shot(e, 760, 548);
  }
  if (c === 'person') {
    const country = countries.find((q) => q.id === a);
    if (!country) throw new Error(`no country ${a}`);
    const look: Look = b === 'f' ? country.f : country.m;
    detail.k = 0.8;
    const p = new Person('', look);
    detail.k = 1;
    const cam = e.tcam;
    cam.fov = 16;
    cam.aspect = 0.6;
    cam.updateProjectionMatrix();
    cam.position.set(0.5, 1.5, Z + 7.2);
    cam.lookAt(0, 0.92, Z);
    const url = frame(e, p.root, cam, 336, 560);
    p.root.traverse((o) => (o as THREE.Mesh).isMesh && (o as THREE.Mesh).geometry.dispose());
    return url;
  }
  if (a === 'guide' && c === 'room') {
    e.goGuide(b === 'hers' ? 'hers' : 'his', 'dress');
    await wait(1200);
    e.setNight(b === 'his', true);
    e.skip(1.8);
    return shot(e, 760, 548);
  }
  throw new Error(`unknown picture ${id}`);
}

/** Render whatever stands on the engine's stage right now, in daylight. */
function shot(E: Inside, w: number, h: number): string {
  const d = E.tcam;
  d.aspect = w / h;
  d.fov = 26;
  d.updateProjectionMatrix();
  // the room is built around the origin: stand in front of it, a little high
  d.position.set(6.2, 4.6, 10.6);
  d.lookAt(0, 1.15, 0);
  const u = (E.pipe as unknown as { mat: { uniforms: Record<string, { value: unknown }> } }).mat.uniforms;
  const wipe = u.uWipe.value, night = u.uNight.value;
  u.uWipe.value = 0;
  u.uNight.value = 0;
  const url = E.pipe.snap(E.scene, d, w, h);
  u.uWipe.value = wipe;
  u.uNight.value = night;
  return url;
}

type Win = Window & {
  __printList?: string[];
  __printOne?: (id: string) => Promise<string>;
  __printed?: Printed[];
  __printDone?: boolean;
};

let started = false;

/** Wait for the book to finish building its fifteen houses, then be ready. */
export async function prepare(): Promise<void> {
  if (started) return;
  started = true;
  await new Promise<void>((res) => {
    if (get().ready) return res();
    const off = useApp.subscribe((s) => {
      if (!s.ready) return;
      off();
      res();
    });
  });
  set({ muted: true });
  const w = window as unknown as Win;
  w.__printList = pictureIds();
  w.__printOne = one;
}

/** Print every picture in one go (opened by hand with `?print`). */
export async function printAll() {
  await prepare();
  const w = window as unknown as Win;
  const out: Printed[] = [];
  for (const id of w.__printList!) {
    try {
      out.push({ id, url: await one(id) });
      console.log('[print]', id);
    } catch (err) {
      console.error('[print] failed', id, err);
    }
  }
  w.__printed = out;
  w.__printDone = true;
}
