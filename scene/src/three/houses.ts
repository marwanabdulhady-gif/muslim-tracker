import { House } from './stage';
import { byId } from '../data/countries';
import * as P from './props';
import * as Q from './props2';
import type { Person } from './person';

const PI = Math.PI;
type Op = { u: number; y?: number; w: number; h: number; arch?: boolean; it?: ReturnType<typeof P.win>; niche?: boolean };

const win = (u: number, kind: P.WinKind, c: string, o: { w?: number; h?: number; y?: number; arch?: boolean; leaf?: string } = {}): Op => {
  const w = o.w ?? 0.85, h = o.h ?? 1.1;
  return { u, y: o.y ?? 1, w, h, arch: o.arch || kind === 'qamariya', it: P.win(w, h, kind, c, { arch: o.arch, leaf: o.leaf, thick: 0.2 }) };
};
const door = (u: number, c: string, o: { w?: number; h?: number; arch?: boolean; studs?: boolean; open?: number; frame?: string } = {}): Op => {
  const w = o.w ?? 0.85, h = o.h ?? 1.95;
  return { u, w, h, arch: o.arch, it: P.door(w, h, c, { ...o, thick: 0.2 }) as unknown as Op['it'] };
};
const nook = (u: number, c: string, y = 0.95, w = 0.7, h = 1.2, seed = 1): Op => ({ u, y, w, h, arch: true, niche: true, it: P.shelf(w * 0.88, c, seed, 2, false, 0.46) as unknown as Op['it'] });

/** low courtyard wall with a gate */
function yard(H: House, c: string, h = 0.55, gate = '#8a5a36', tex?: string) {
  const mk = (len: number) => {
    const r = Q.rail(len, c, h, 'wall');
    r.name = 'سور الحوش';
    return r;
  };
  void tex;
  H.in(1, 1, 0, mk(2.5), -0.75, 1.95);
  H.in(1, 1, 0, mk(3.9), 1.95, 0, PI / 2);
  const g = P.door(0.85, 1.05, gate, { thick: 0.1 });
  g.name = 'باب الحوش';
  H.in(1, 1, 0, g, 1.28, 1.97);
}

function people(H: House, id: string, m: [number, number] = [1.5, 1.9], f: [number, number] = [2.35, 1.35], y = 0) {
  const c = byId(id);
  [[c.m, c.wear[0], m], [c.f, c.wear[1], f]].forEach(([l, n, at]) => {
    const [x, z] = at as [number, number];
    const p: Person = H.person(n as string, l as never, x, z, { y, greet: () => {
      p.pose(c.pose, 2.2);
      return c.hi[0];
    } });
  });
}

const builders: Record<string, () => House> = {
  egypt: () => {
    const w = '#deae74', t = '#4f9a93', wd = '#8a5a36';
    const H = new House({ wall: w, tex: 'mud:#deae74', cap: '#b98250', base: '#a87446' });
    H.cell(0, 0, 0, { floor: 'terra:#cf8a5c:#9a5c3c', n: [win(2, 'shutter', wd, { leaf: t })], w: null });
    H.cell(0, 1, 0, { floor: 'terra:#cf8a5c:#9a5c3c', n: [nook(2.9, wd)], w: [win(1.8, 'shutter', wd, { leaf: t, w: 1.1 })], lip: '#b98250', name: 'المندرة' });
    H.cell(1, 0, 0, { floor: 'mud:#d6a468', w: null, n: [nook(1, wd, 0.95, 0.7, 1.2, 4)], lip: '#b98250', name: 'المطبخ' });
    H.cell(1, 1, 0, { floor: 'mud:#e0b67e', n: null, w: null, name: 'الحوش' });
    H.cell(0, 0, 1, { floor: 'wood:#b98450', n: [win(1.6, 'shutter', wd, { leaf: t })], w: [win(1.8, 'shutter', wd, { leaf: t })], lip: '#b98250', name: 'أوضة النوم' });
    H.cell(1, 0, 1, { floor: 'mud:#dcae74', n: null, w: null, name: 'السطح' });
    H.in(0, 1, 0, P.diwan(2, { h: 0.26, arms: wd, seat: 'fab:stripe:#a8392f:#d98a5a:#7a2a26', cush: ['fab:diamond:#a8392f:#efcf9a:#3f6a62'], n: 3 }), -1.5, -0.2, PI / 2);
    H.in(0, 1, 0, P.rug('rug:persian:#b23c30:#f0d9ae:#3a6a62', 1.9, 1.3), 0.2, 0.3);
    H.in(0, 1, 0, P.table({ r: 0.42, h: 0.34 }), 0.1, 0.3);
    H.in(0, 1, 0, P.pourSet('tea'), 0.1, 0.3, 0, 0.34);
    H.in(0, 1, 0, P.tv(), -0.3, -1.55, 0, 0, 0.85);
    H.in(1, 0, 0, P.oven(), 0.6, -1.2, 0, 0, 1.1);
    H.in(1, 0, 0, P.jar('#b5744a', 1), 1.5, -1.5);
    H.in(1, 0, 0, P.shelf(1, wd, 2, 2), -1.1, -1.98, 0, 0.9);
    H.in(0, 0, 1, Q.bed(1.3, 1.9, { quilt: 'fab:diamond:#f5e6c9:#c8733f:#4f9a93' }), 0.3, -0.85);
    H.in(0, 0, 1, Q.chest('#8a5a36', 0.8), -1.6, 0.9, PI / 2);
    H.in(1, 0, 1, Q.vines(3, 2.6, 1.9, wd, 'palm'), 0, 0);
    H.in(1, 0, 1, P.diwan(1.7, { h: 0.1, seat: 'fab:stripe:#c8733f:#f0d9ae:#3f6a62', cush: ['fab:stripe:#c8733f:#f0d9ae:#3f6a62'], n: 3 }), 0, -0.9);
    H.in(1, 0, 1, Q.rail(3.9, '#deae74', 0.35, 'wall'), 0, 1.92);
    H.in(1, 0, 1, Q.rail(3.9, '#deae74', 0.35, 'wall'), 1.92, 0, PI / 2);
    yard(H, '#deae74');
    H.in(1, 1, 0, Q.tree(), 1.2, -1.1, 0, 0, 1.05);
    H.in(1, 1, 0, P.jar('#c98a58', 0.85, 'القلّة', ''), -1.5, -1.5);
    H.in(1, 1, 0, P.cat(false), -1.1, 1.2, -0.3);
    H.in(1, 0, 1, Q.laundry(2.2), 0.1, 1.2, 0, 1.5);
    people(H, 'egypt');
    return H;
  },

  saudi: () => {
    const wd = '#7a4f30', s = 'fab:sadu:#8c2333:#f3e6cc:#2f2422';
    const H = new House({ wall: '#d8a66c', tex: 'mud:#d8a66c', cap: '#b57f48', base: '#a06c3e' });
    H.cell(0, 0, 0, { floor: 'mud:#dcb27c', n: [], w: null });
    H.cell(0, 1, 0, { floor: 'mud:#dcb27c', n: [nook(2.8, wd)], w: [win(1.2, 'plain', wd, { w: 0.4, h: 0.5, y: 1.6 }), win(2.4, 'plain', wd, { w: 0.4, h: 0.5, y: 1.6 })], lip: '#b57f48', name: 'المجلس' });
    H.cell(1, 0, 0, { floor: 'mud:#dcb27c', w: [door(2.2, '#4b86a8', { studs: true })], n: [win(1.4, 'plain', wd, { w: 0.4, h: 0.5, y: 1.6 })], lip: '#b57f48' });
    H.cell(1, 1, 0, { floor: 'flag:#e2c08c:#b58d5c', n: null, w: null, name: 'الحوش' });
    H.cell(0, 0, 1, { floor: 'mud:#dcb27c', n: [win(2, 'shutter', wd, { w: 0.7, h: 0.8 })], w: [win(2, 'shutter', wd, { w: 0.7, h: 0.8 })], lip: '#b57f48', name: 'أوضة النوم' });
    H.cell(1, 0, 1, { floor: 'mud:#dcb27c', n: null, w: null, name: 'السطح' });
    H.in(0, 0, 1, Q.crenels(4.2, '#e0b47c', 'tri', 0.5), 0, -2.1, 0, 2.72);
    H.in(0, 0, 1, Q.crenels(4.2, '#e0b47c', 'tri', 0.5), -2.1, 0, PI / 2, 2.72);
    H.in(1, 0, 1, Q.crenels(4, '#e0b47c', 'tri', 0.5), 0, -1.95);
    H.in(1, 0, 1, Q.crenels(4, '#e0b47c', 'tri', 0.5), 1.95, 0, PI / 2);
    H.in(0, 1, 0, P.diwan(3.3, { h: 0.02, seat: s, cush: [s], n: 5, name: 'المجلس' }), -1.5, 0, PI / 2);
    H.in(0, 1, 0, P.diwan(1.7, { h: 0.02, seat: s, cush: [s], n: 3, name: 'المجلس' }), 0.2, -1.5);
    H.in(0, 1, 0, P.rug('rug:kilim:#8c2333:#f0e0bd:#33302e', 1.9, 1.5), 0.3, 0.3);
    H.in(0, 1, 0, P.pourSet('dallah'), 0.3, 0.3, 0, 0.02, 1.2);
    H.in(1, 0, 0, P.tv('#b23c34', wd, false), 0.8, -1.5, 0, 0, 0.9);
    H.in(1, 0, 0, P.diwan(1.9, { h: 0.02, seat: s, cush: [s], n: 3 }), 1.3, 0.4, -PI / 2);
    H.in(0, 0, 1, Q.bed(1.3, 1.9, { wood: wd, quilt: s, throwT: 'fab:stripe:#f3e6cc:#8c2333:#2f2422' }), -0.2, -0.85);
    H.in(0, 0, 1, P.lantern('fanous', 0.2), 1.4, -1.6, 0, 2.4);
    H.in(1, 1, 0, Q.palm(3), 0.6, -0.7);
    H.in(1, 0, 1, P.rug('rug:kilim:#8c2333:#f0e0bd:#33302e', 2, 1.4), 0, 0);
    H.in(1, 0, 1, P.jar('#b5744a', 0.8), 1.3, -1.3);
    yard(H, '#d8a66c', 0.6, '#4b86a8');
    H.in(1, 1, 0, P.jar('#b5744a', 1), -1.5, -1.5);
    people(H, 'saudi');
    return H;
  },

  syria: () => {
    const wd = '#7d4e2d', s = 'fab:floral:#d9bf8c:#f5e7c8:#a8835a';
    const H = new House({ wall: '#e6d2a8', tex: 'stone:#e6d2a8', cap: '#c9b184', base: '#b59c6c' });
    H.cell(0, 0, 0, { floor: 'flag:#e0c9a0:#a98a5f', n: [], w: null, tex: 'ablaq', wall: '#e6d2a8', name: 'الإيوان' });
    H.cell(0, 1, 0, { floor: 'flag:#e0c9a0:#a98a5f', n: [nook(2, wd)], w: [win(2, 'qamariya', wd, { h: 1.5 })], tex: 'panel:#9a6a42', wall: '#9a6a42', lip: wd, name: 'القاعة' });
    H.cell(1, 0, 0, { floor: 'flag:#e0c9a0:#a98a5f', w: null, n: [win(2, 'qamariya', wd, { h: 1.5 })], tex: 'ablaq', wall: '#e6d2a8', lip: '#c9b184', name: 'الإيوان' });
    H.cell(1, 1, 0, { floor: 'zellige:#a8b8ac:#c9a878:#efe3c6', n: null, w: null, name: 'أرض الديار' });
    H.cell(0, 0, 1, { floor: 'wood:#b07c4c', n: [win(1.4, 'qamariya', wd, { h: 1.5 })], w: [win(2, 'lattice', wd)], name: 'أوضة النوم' });
    H.in(1, 0, 0, Q.arcade(3.9, 1, 2.65, '#efe3c6', '#d9c29a', { tex: 'ablaq', pointed: true, thick: 0.3 }), 0, 1.85);
    H.in(1, 0, 0, P.diwan(2.8, { h: 0.28, base: wd, seat: s, cush: [s, 'fab:stripe:#c9a66c:#f3e4c0:#8a6a44'], n: 5 }), 0, -1.5);
    H.in(1, 0, 0, P.table({ kind: 'oct', r: 0.38, h: 0.38 }), 0, -0.3);
    H.in(0, 1, 0, P.diwan(2.4, { h: 0.25, base: wd, seat: 'fab:stripe:#a8453a:#e9c08a:#6a2a22', cush: ['fab:floral:#a8453a:#e9c08a:#3f6a5a'], n: 4 }), -1.5, 0.1, PI / 2);
    H.in(0, 1, 0, P.rug('rug:persian:#8f4a35:#ecd6a8:#4f6a5a', 1.9, 1.4), 0.3, 0.2);
    H.in(0, 1, 0, P.table({ kind: 'oct', r: 0.36, h: 0.36 }), 0.2, 0.2);
    H.in(0, 1, 0, P.pourSet('tea'), 0.2, 0.2, 0, 0.37, 0.9);
    H.in(0, 0, 1, Q.bed(1.3, 1.9, { wood: wd }), 0.3, -0.85);
    H.in(0, 0, 1, Q.rail(3.9, wd, 0.55, 'bar'), 0, 1.92);
    H.in(0, 0, 1, Q.rail(3.9, wd, 0.55, 'bar'), 1.92, 0, PI / 2);
    H.in(0, 0, 1, P.beams(4, 3.8, 2.4, wd), -1.9, -1.9, 0, 2.55);
    H.in(1, 1, 0, P.fountain(0.75, 'zellige:#4f93a0:#2f6f8a', '#e6d4ae', 'البحرة'), 0, -0.2);
    H.in(1, 1, 0, P.plant('orange', '#b9633c', 1.5), 1.35, -1.35);
    H.in(1, 1, 0, P.plant('jasmine', '#b9633c', 1.3), -1.4, 1.4);
    H.in(1, 1, 0, P.plant('bush', '#b9633c', 1.1), 1.5, 0.5);
    H.in(1, 0, 0, P.bougain(1.5, 1.5, ['#fbf6e6', '#7ba663', '#5f8f4c'], 'الياسمينة'), 1.2, 2.05, 0, 2.7);
    yard(H, '#e0caa0', 0.45, wd);
    people(H, 'syria');
    return H;
  },

  morocco: () => {
    const wd = '#8a5a36', z = 'zellige:#5aa39b:#2f7f86';
    const H = new House({ wall: '#edd2ae', cap: '#c9966a', base: '#b87f56' });
    H.cell(0, 0, 0, { floor: z, n: [door(2, wd, { arch: true, studs: true })], w: null });
    H.cell(0, 1, 0, { floor: 'terra:#cb7c54:#98573a', n: null, w: [nook(1, wd), nook(2.8, wd, 0.95, 0.7, 1.2, 3)], lip: '#c9966a', name: 'الصالون' });
    H.cell(1, 0, 0, { floor: 'terra:#cb7c54:#98573a', n: [win(1.2, 'arch', wd, { arch: true })], w: null, lip: '#c9966a', name: 'المطبخ' });
    H.cell(1, 1, 0, { floor: z, n: null, w: null, lip: '#e9dcc0', lipH: 0.16, name: 'الرياض' });
    H.cell(0, 0, 1, { floor: 'terra:#cb7c54:#98573a', n: [win(2, 'arch', wd, { arch: true })], w: [win(2, 'lattice', wd)], name: 'الدور التاني' });
    H.cell(0, 1, 1, { floor: 'terra:#cb7c54:#98573a', n: null, w: [win(1.2, 'arch', wd, { arch: true }), win(2.8, 'arch', wd, { arch: true })] });
    H.cell(1, 0, 1, { floor: 'terra:#cb7c54:#98573a', w: null, n: [win(2, 'arch', wd, { arch: true })], name: 'أوضة النوم' });
    H.cell(0, 0, 2, { floor: 'terra:#d68a60:#a86544', n: null, w: null, lip: '#edd2ae', lipH: 0.3, name: 'السطح' });
    H.in(0, 1, 0, Q.arcade(3.9, 2, 2.62, '#edd2ae', '#e2c8a0'), 1.88, 0, PI / 2);
    H.in(1, 0, 0, Q.arcade(3.9, 2, 2.62, '#edd2ae', '#e2c8a0'), 0, 1.88);
    H.in(0, 1, 0, P.diwan(2.9, { h: 0.27, base: '#edd2ae', baseTex: z, seat: 'fab:stripe:#d27a5c:#efc49c:#a8503a', cush: ['fab:diamond:#d98468:#f6e3c0:#4f938c'], n: 5 }), -1.5, 0, PI / 2);
    H.in(0, 1, 0, P.table({ r: 0.4, h: 0.34 }), 0, 0.1);
    H.in(0, 1, 0, P.pourSet('mint'), 0, 0.1, 0, 0.34, 0.9);
    H.in(1, 0, 0, P.counter(2, z, '#e9d9b4', '#d2926a'), 0.8, -1.6);
    H.in(0, 1, 1, Q.rail(3.9, wd, 0.55, 'lattice'), 1.92, 0, PI / 2);
    H.in(0, 1, 1, P.diwan(1.7, { h: 0.2, seat: 'fab:stripe:#3f8f94:#d9ecdf:#25666c', cush: ['fab:diamond:#3f8f94:#d9ecdf:#25666c'], n: 3 }), -1.5, 0.3, PI / 2);
    H.in(1, 0, 1, Q.bed(1.3, 1.9, { quilt: 'fab:diamond:#f6e6cc:#d98468:#4f938c' }), 0.5, -0.85);
    H.in(1, 0, 1, Q.rail(3.9, wd, 0.55, 'lattice'), 0, 1.92);
    H.in(0, 0, 1, P.rug('rug:berber:#f3e6c9:#a8684a:#5a4034', 2.2, 1.6), 0.4, 0.5);
    H.in(0, 0, 1, Q.chest(wd, 0.9), -0.7, -1.6);
    H.in(0, 1, 1, P.rug('rug:kilim:#c96548:#f6e3c0:#2f7f86', 1.9, 1.3), 0.3, 0.2);
    H.in(0, 0, 2, Q.vines(2.2, 2, 1.7, wd, 'vine'), -0.5, -0.5);
    H.in(0, 0, 2, P.plant('palm', '#b9633c', 1.4), 1.3, -1.4);
    H.in(0, 0, 2, P.plant('agave', '#3f8f94', 1.1), -1.5, 1.4);
    H.in(0, 0, 2, P.pouf('fab:diamond:#c96548:#f0cfa0:#8f3f2c'), 0.9, 0.6);
    H.in(1, 1, 0, P.fountain(0.8, z), 0, 0);
    for (const [x, zz] of [[1.45, -1.4], [-1.4, 1.45], [1.45, 1.45]]) H.in(1, 1, 0, P.plant('orange', '#b9633c', 1.05), x, zz);
    H.in(0, 1, 1, P.bougain(1.8, 1.2), 1.95, 0.4, PI / 2, 0.1);
    people(H, 'morocco', [1.0, 3.3], [3.3, 1.1]);
    return H;
  },

  iraq: () => {
    const wd = '#7d4e2d';
    const H = new House({ wall: '#dcb67c', tex: 'brick:#dcb67c:#c39a60', cap: '#a8804c', base: '#a07a48' });
    const bal = (len: number) => Q.rail(len, wd, 0.6, 'lattice');
    H.cell(0, 0, 0, { floor: 'terra:#c27a52:#8c4f34', n: [door(2, wd)], w: null });
    H.cell(0, 1, 0, { floor: 'terra:#c27a52:#8c4f34', n: null, w: [win(2, 'lattice', wd, { w: 1.3 })], lip: '#a8804c', name: 'الديوانية' });
    H.cell(1, 0, 0, { floor: 'terra:#c27a52:#8c4f34', n: [nook(1.1, wd), nook(2.8, wd, 0.95, 0.7, 1.2, 4)], w: null, lip: '#a8804c' });
    H.cell(1, 1, 0, { floor: 'flag:#dcc08c:#a88858', n: null, w: null, lip: '#a8804c', lipH: 0.4, name: 'الحوش' });
    H.cell(0, 0, 1, { floor: 'wood:#a8703f', n: [win(2, 'qamariya', wd, { w: 1, h: 1.6 })], w: [win(2, 'lattice', wd)], name: 'الطارمة' });
    H.cell(0, 1, 1, { floor: 'wood:#a8703f', n: [], w: [win(1.1, 'lattice', wd, { h: 1.4, y: 0.7 }), win(2.5, 'lattice', wd, { h: 1.4, y: 0.7 })], name: 'أوضة الشناشيل' });
    H.cell(1, 0, 1, { floor: 'wood:#a8703f', n: [win(1.2, 'qamariya', wd, { h: 1.6 }), win(2.8, 'qamariya', wd, { h: 1.6 })], w: [], name: 'أوضة النوم' });
    const sh = Q.rail(2.6, wd, 2, 'lattice');
    sh.name = 'الشناشيل';
    sh.note = 'بلكونة خشب معلّقة على الشارع';
    H.in(0, 1, 1, sh, -2.75, 0, PI / 2, 0.2);
    for (const a of [-1, 1]) H.in(0, 1, 1, bal(0.55), -2.48, a * 1.28, 0, 0.2);
    H.in(0, 1, 1, bal(3.9), 1.92, 0, PI / 2);
    H.in(0, 1, 1, bal(3.9), 0, 1.92);
    H.in(1, 0, 1, bal(3.9), 0, 1.92);
    H.in(0, 1, 0, Q.arcade(3.9, 3, 2.62, '#dcb67c', wd, { tex: 'brick:#dcb67c:#c39a60' }), 1.88, 0, PI / 2);
    H.in(1, 0, 0, Q.arcade(3.9, 3, 2.62, '#dcb67c', wd, { tex: 'brick:#dcb67c:#c39a60' }), 0, 1.88);
    H.in(0, 1, 0, P.diwan(2.3, { h: 0.26, arms: wd, seat: 'fab:stripe:#a5352f:#e9b98a:#6a221f', cush: ['fab:diamond:#a5352f:#f0cf9a:#3f6a72'], n: 4 }), -1.5, 0, PI / 2);
    H.in(1, 0, 0, P.diwan(2.3, { h: 0.26, arms: wd, seat: 'fab:stripe:#a5352f:#e9b98a:#6a221f', cush: ['fab:diamond:#a5352f:#f0cf9a:#3f6a72'], n: 4 }), 0.3, -1.45);
    H.in(0, 1, 1, P.diwan(2, { h: 0.2, seat: 'fab:sadu:#8a2c2a:#f0d9ae:#2f2422', cush: ['fab:sadu:#8a2c2a:#f0d9ae:#2f2422'], n: 3 }), -1.5, 0.1, PI / 2);
    H.in(0, 1, 1, P.rug('rug:persian:#a5352f:#efd6a6:#2f4f68', 1.7, 1.2), 0.3, 0.2);
    H.in(1, 0, 1, Q.bed(1.3, 1.9, { wood: wd }), 0.7, -0.85);
    H.in(1, 0, 1, P.beams(4, 3.8, 2.2, wd), -1.9, -1.9, 0, 2.55);
    H.in(0, 1, 1, P.beams(4, 3.8, 2.2, wd), -1.9, -1.9, 0, 2.55);
    H.in(1, 1, 0, P.fountain(0.65, 'zellige:#4f93a0:#2f6f8a'), -0.1, -0.1);
    H.in(1, 1, 0, P.plant('palm', '#9a5a38', 1.6), 1.4, -1.35);
    H.in(1, 1, 0, P.plant('bush', '#9a5a38', 1.1), -1.4, 1.4);
    people(H, 'iraq');
    return H;
  },

  yemen: () => {
    const wd = '#8a5632', r = 'fab:stripe:#a8303a:#e9a884:#6e1f28', c = ['fab:sadu:#a8303a:#f2dcae:#2f2422'];
    const H = new House({ wall: '#c97a50', tex: 'yemen:#c97a50:#f8efdd', cap: '#f5ead4', base: '#f0e2c6' });
    H.C = 5.2;
    H.LH = 2.5;
    const i = 0.5;
    H.cell(i, i, 0, { floor: 'flag:#8f8577:#5f574e', wall: '#857a6e', tex: 'stone:#857a6e', cap: '#6a6056', base: '#5f564c', n: [win(3.6, 'plain', wd, { w: 0.5, h: 0.6, y: 1.3 })], w: [win(2.6, 'plain', wd, { w: 0.5, h: 0.6, y: 1.3 })], h: 2.5, lip: '#857a6e', name: 'المخزن' });
    for (const l of [1, 2, 3]) H.cell(i, i, l, { floor: 'terra:#b8694a:#83432d', h: 2.5, n: [win(1.5, 'qamariya', wd, { h: 1.6, y: 0.6 }), win(3.6, 'qamariya', wd, { h: 1.6, y: 0.6 })], w: [win(1.5, 'qamariya', wd, { h: 1.6, y: 0.6 }), win(3.6, 'qamariya', wd, { h: 1.6, y: 0.6 })], name: ['', 'الديوان', 'الدور العائلي', 'المفرج'][l] });
    H.in(i, i, 0, Q.arcade(5, 2, 2.42, '#857a6e', '#6a6056', { tex: 'stone:#857a6e' }), 0, 2.35);
    for (const [x, z] of [[-1.7, -1.6], [-1, -1.8], [-1.9, -0.8]]) H.in(i, i, 0, P.jar('#b5744a', 1), x, z);
    H.in(i, i, 0, Q.stairs(6, 2.3, 0.9, '#8f8577', '', 0.4), 2.2, -1.9, PI);
    H.in(i, i, 0, Q.chest(wd, 0.9), -0.6, 0.4, 0.4);
    for (const l of [1, 2, 3]) {
      H.in(i, i, l, P.diwan(4, { h: 0.05, seat: r, cush: c, n: 6 }), -2.1, 0.2, PI / 2);
      H.in(i, i, l, Q.rail(5.1, '#f5ead4', 0.22, 'wall'), 0, 2.5);
      H.in(i, i, l, Q.rail(5.1, '#f5ead4', 0.22, 'wall'), 2.5, 0, PI / 2);
    }
    H.in(i, i, 1, P.rug('rug:kilim:#a8303a:#f0d9ae:#2f4f5c', 2.6, 1.8), 0.2, 0.1);
    H.in(i, i, 1, P.pourSet('dallah'), 0.1, 0.1, 0, 0.03, 1.3);
    H.in(i, i, 2, P.oven('#a8623c'), 1.6, -1.8, 0, 0, 0.9);
    H.in(i, i, 2, P.shelf(1.2, wd, 2, 2), -0.1, -2.58, 0, 0.9);
    H.in(i, i, 2, P.rug('rug:berber:#e9c99a:#a8303a:#2f4f5c', 2.2, 1.5), 0, 0.3);
    H.in(i, i, 3, P.diwan(2.6, { h: 0.05, seat: r, cush: c, n: 4 }), 0.5, -2.1);
    H.in(i, i, 3, P.rug('rug:persian:#a8303a:#f0d9ae:#2f4f5c', 2.6, 1.8), 0.3, 0.3);
    H.in(i, i, 3, P.table({ r: 0.4, h: 0.22 }), 0.3, 0.3);
    H.in(i, i, 3, P.plant('bush', '#a8623c', 1), 1.9, 1.7);
    H.in(i, i, 3, P.lantern('brass', 0.3), -0.6, -0.9, 0, 2.5);
    H.in(i, i, 3, Q.crenels(5.4, '#fbf4e4', 'yemen', 0.9), 0, -2.7, 0, 2.52);
    H.in(i, i, 3, Q.crenels(5.4, '#fbf4e4', 'yemen', 0.9), -2.7, 0, PI / 2, 2.52);
    people(H, 'yemen', [1.0, 3.5], [1.9, 3.4], -0.36);
    H.target.y = 4.5;
    H.dist = 33;
    return H;
  },

  palestine: () => {
    const wd = '#7d5a3c', d = '#4f857c', c = '#ead8b0';
    const H = new House({ wall: c, tex: 'stone:#ead8b0', cap: '#d6bd8c', base: '#c2a878' });
    const s = { h: 0.28, base: '#e0cb9c', baseTex: 'stone:#e0cb9c', seat: 'fab:diamond:#f3e4c4:#c98f72:#a8433a', cush: ['fab:cross:#f5e9ce:#b5543f', 'fab:sadu:#b23a35:#f3e0bc:#2f2b2b'] };
    H.cell(0, 0, 0, { floor: 'flag:#e9d8b2:#b59a6e', n: [], w: null });
    H.cell(0, 1, 0, { floor: 'flag:#e9d8b2:#b59a6e', n: [nook(2, wd, 0.9, 1, 1.4)], w: [win(2, 'arch', wd, { arch: true, h: 1.3 })], lip: '#d6bd8c', name: 'العقد' });
    H.cell(1, 0, 0, { floor: 'flag:#e9d8b2:#b59a6e', n: [nook(2.9, wd, 0.9, 0.9, 1.3, 3)], w: [door(2.4, d, { arch: true })], lip: '#d6bd8c', name: 'المطبخ' });
    H.cell(1, 1, 0, { floor: 'flag:#eddfbe:#bda57c', n: null, w: null, name: 'الحوش' });
    H.cell(0, 0, 1, { floor: 'flag:#e9d8b2:#b59a6e', n: [win(2, 'arch', wd, { arch: true, h: 1.3 })], w: [win(2, 'shutter', wd, { leaf: d })], name: 'العلّية' });
    H.cell(1, 0, 1, { floor: 'flag:#eddfbe:#bda57c', n: null, w: null, lip: c, lipH: 0.35, name: 'السطح' });
    H.in(0, 0, 1, Q.arcade(4, 1, 2.6, c, '#d6bd8c', { tex: 'stone:#ead8b0', thick: 0.35 }), 0, 0.4);
    H.in(0, 0, 1, Q.dome(1.95, '#eddcb6', 0.5, '#c9a45a'), 0, -0.85, 0, 2.66);
    H.in(0, 1, 0, P.diwan(2.9, { ...s, n: 5, name: 'المصطبة' }), -1.5, 0, PI / 2);
    H.in(0, 1, 0, P.rug('rug:kilim:#b0392f:#f2dfb8:#2f4f5c', 1.9, 1.3), 0.3, 0.2);
    H.in(0, 1, 0, P.table({ r: 0.4, h: 0.34 }), 0.2, 0.2);
    H.in(0, 1, 0, P.pourSet('tea'), 0.2, 0.2, 0, 0.34, 0.9);
    H.in(1, 0, 0, P.oven('#dcc594'), 0.9, -1.3);
    H.in(1, 0, 0, P.jar('#c29a6a', 0.95, 'الجرّة', ''), -0.2, -1.6);
    H.in(0, 0, 1, Q.bed(1.3, 1.9, { quilt: 'fab:cross:#f5e9ce:#b5543f' }), 0.1, -0.85);
    H.in(1, 0, 1, P.plant('olive', '#b9774a', 1.5), 1.2, -1.2);
    H.in(1, 0, 1, P.diwan(1.6, { ...s, n: 3 }), -0.2, -1.4);
    H.in(1, 0, 1, Q.laundry(2.6), 0, 0.8, 0, 1.5);
    H.in(1, 1, 0, Q.stairs(8, 2.7, 0.85, '#e6d2a4', '#4a4038', 0.42), 1.5, 1.85, PI / 2);
    yard(H, '#e0cb9c', 0.45, d);
    H.in(1, 1, 0, Q.tree(['#94a67c', '#7f9468', '#a8b890'], 1.1, 'الزيتونة', '#5a6a3c'), -0.7, -0.4, 0, 0, 1.1);
    H.in(1, 1, 0, P.plant('bush', '#b9774a', 1), -1.4, 1.45);
    people(H, 'palestine', [1.0, 3.2], [2.3, 3.2]);
    return H;
  },

  sudan: () => {
    const wd = '#7d5232', d = '#6f9a86';
    const H = new House({ wall: '#d6955f', tex: 'mud:#d6955f', cap: '#b57444', base: '#9a5c34' });
    H.cell(0, 0, 0, { floor: 'mud:#dba978', n: [win(1.2, 'shutter', wd, { leaf: d, w: 0.7, h: 0.9 })], w: [nook(2, wd)], name: 'الديوان' });
    H.cell(0, 1, 0, { floor: 'mud:#e0b284', n: [door(2.8, d, { open: 1 })], w: null, name: 'البرندة' });
    H.cell(1, 0, 0, { floor: 'mud:#dba978', n: [nook(1.2, wd), nook(2.8, wd, 0.95, 0.7, 1.2, 4)], w: [door(2.2, d)], lip: '#b57444', name: 'التُكُل' });
    H.cell(1, 1, 0, { floor: 'mud:#e6bd90', n: null, w: null, name: 'الحوش' });
    H.cell(0, 0, 1, { floor: 'mud:#dba978', n: [win(2, 'shutter', wd, { leaf: d })], w: [win(2, 'shutter', wd, { leaf: d, w: 0.7, h: 0.9 })], lip: '#b57444', name: 'الأوضة الفوقانية' });
    H.in(0, 0, 1, Q.angareb(2), -1.5, 0.1, PI / 2);
    H.in(0, 0, 1, P.rug('rug:kilim:#b5502f:#f2dcae:#5a3a2c', 1.8, 1.2), 0.3, 0.2);
    H.in(0, 0, 1, P.plates(3, ['basket:#d98f45:#8a2f2c:#f2dca8', 'basket:#c9733a:#3f6a62:#f2dca8'], 0.18), 0.9, -1.97, 0, 2);
    H.in(0, 0, 1, P.beams(4, 3.8, 2, wd), -1.9, -1.9, 0, 2.55);
    H.in(0, 1, 0, Q.vines(3.2, 2.6, 2, wd, 'palm'), 0, 0.2);
    H.in(0, 1, 0, Q.angareb(1.9), -1, 0.1, PI / 2);
    H.in(0, 1, 0, P.pourSet('jabana'), 0.35, 0.4, 0, 0.02, 1.3);
    H.in(0, 1, 0, P.pouf('fab:sadu:#b5502f:#f2dcae:#3f2a22', 0.25, 0.28, 'البنبر'), 1, 0.9);
    H.in(1, 0, 0, P.oven('#c27a48'), 1, -1.3);
    H.in(1, 0, 0, P.jar('#b0603a', 1.2), -0.3, -1.55);
    H.in(1, 0, 0, P.jar('#9c4f30', 0.9), 0.1, -1.1);
    const wl = (len: number) => {
      const r = Q.rail(len, '#d6955f', 1, 'wall');
      r.name = 'سور الحوش';
      return r;
    };
    H.in(1, 1, 0, wl(3.9), 1.95, 0, PI / 2);
    H.in(1, 1, 0, wl(1.9), -1, 1.95);
    H.in(1, 1, 0, P.door(0.95, 1.5, wd, { open: 1, thick: 0.1 }), 0.55, 1.95);
    H.in(1, 1, 0, wl(0.85), 1.5, 1.95);
    H.in(0, 1, 0, wl(3.9), 0, 1.95);
    H.in(1, 1, 0, Q.tree(['#7f9a52', '#94ad62', '#6f8a48'], 0.95, 'شجرة النيم'), 1, -0.9, 0, 0, 1);
    H.in(0, 1, 0, Q.palm(3.2), -3.1, 0.9, 0, -0.35);
    H.in(0, 1, 0, Q.palm(2.5), -2.8, 2.6, 1, -0.35);
    people(H, 'sudan', [0.9, 2.3], [1.9, 2.0]);
    return H;
  },

  tunisia: () => {
    const b = '#3f78ad', w = '#f8f5ec', t = 'talavera:#4f86b8:#9cc0dc:#f8f5ec';
    const H = new House({ wall: w, tex: undefined, cap: '#efe9da', base: '#ddd2ba' });
    H.cell(0, 0, 0, { floor: 'terra:#cd8159:#9c5b3d', n: [], w: null });
    H.cell(0, 1, 0, { floor: 'terra:#cd8159:#9c5b3d', n: [nook(2, b, 0.9, 1, 1.4)], w: [win(2, 'arch', b, { arch: true, h: 1.3 })], lip: '#efe9da', name: 'بيت القعاد' });
    H.cell(1, 0, 0, { floor: t, n: [win(2.6, 'arch', b, { arch: true })], w: [door(2.4, b, { arch: true, studs: true })], lip: '#efe9da', name: 'الكوجينة' });
    H.cell(1, 1, 0, { floor: 'flag:#f0e6cf:#c9b896', n: null, w: null, name: 'وسط الدار' });
    H.cell(0, 0, 1, { floor: 'terra:#cd8159:#9c5b3d', n: [door(1.2, b, { arch: true, studs: true }), win(2.9, 'arch', b, { arch: true })], w: [win(2, 'arch', b, { arch: true })], name: 'العلي' });
    H.cell(1, 0, 1, { floor: t, n: [], w: null, name: 'السطحة', h: 1.1 });
    H.in(0, 1, 0, P.diwan(2.6, { h: 0.27, base: '#f5f0e2', seat: 'fab:stripe:#f3ecd9:#8fb3cf:#d9b88a', cush: ['fab:stripe:#7fa8c9:#f6f0de:#3f6f9c', 'fab:cross:#d99a6a:#f6ecd4'], n: 4 }), -1.5, 0, PI / 2);
    H.in(0, 1, 0, P.rug('rug:persian:#e9d6b0:#4f86b8:#c9764a', 1.9, 1.3), 0.3, 0.2);
    H.in(0, 1, 0, P.table({ r: 0.4, h: 0.34, c: '#a8703f' }), 0.2, 0.2);
    H.in(0, 1, 0, P.pourSet('mint'), 0.2, 0.2, 0, 0.34, 0.9);
    H.in(1, 0, 0, P.counter(1.9, t, '#f3ead6', b), 0.9, -1.6);
    H.in(0, 0, 1, Q.rail(3.9, b, 0.6, 'bar'), 0, 1.92);
    H.in(0, 0, 1, P.plant('agave', b, 1.1), 1.4, 1.4);
    H.in(0, 0, 1, P.diwan(1.7, { h: 0.2, base: w, seat: 'fab:stripe:#f3ecd9:#8fb3cf:#d9b88a', cush: ['fab:stripe:#7fa8c9:#f6f0de:#3f6f9c'], n: 3 }), -1.45, 0.2, PI / 2);
    H.in(1, 0, 1, Q.vines(3, 2.6, 2, '#8a5a36', 'pink'), 0.2, -0.3);
    H.in(1, 0, 1, Q.bed(1.2, 1.8, { wood: b, quilt: 'fab:stripe:#f6f0de:#8fb3cf:#d9b88a', throwT: 'fab:stripe:#4f86b8:#f6f0de:#3f6f9c' }), 0.2, -0.7);
    H.in(1, 0, 1, Q.rail(3.9, b, 0.6, 'bar'), 0, 1.92);
    H.in(1, 0, 1, Q.rail(3.9, b, 0.6, 'bar'), 1.92, 0, PI / 2);
    H.in(1, 1, 0, Q.stairs(8, 2.7, 0.85, '#f5f0e2', b, 0.42), 1.5, 1.85, PI / 2);
    H.in(0, 0, 1, P.bougain(2.2, 1.6), 0.2, -1.95, 0, 3);
    H.in(0, 1, 0, P.bougain(1.8, 1.3), 1, 2.02, 0, 2.5);
    H.in(1, 1, 0, P.fountain(0.55, t, '#f0e6cf'), -0.4, -0.2);
    H.in(1, 1, 0, P.plant('orange', b, 1.2), -1.4, -1.4);
    H.in(1, 1, 0, P.plant('bush', b, 1), -1.45, 1.4);
    H.in(1, 1, 0, P.cat(true), 0.3, 1.3, -0.3);
    people(H, 'tunisia', [1.3, 3.2], [2.3, 2.6]);
    return H;
  },

  japan: () => {
    const wd = '#6b4530', rc = '#5b6269';
    const H = new House({ wall: '#e6dab8', cap: wd, base: wd });
    H.LH = 2.6;
    const fr = (k = 0) => P.posts(4, 2.6, [0.05, 2 + k, 3.95], wd, [0.05, 2.1]);
    H.cell(0, 0, 0, { floor: 'wood:#a8754a', n: [], w: null });
    H.cell(0, 1, 0, { floor: 'tatami', n: null, w: [win(2, 'shoji', wd, { w: 1.5, h: 1.3, y: 0.7 })], lip: wd, lipH: 0.12, name: 'أوضة التاتامي' });
    H.cell(1, 0, 0, { floor: 'wood:#a8754a', n: [nook(2.6, wd)], w: null, lip: wd, lipH: 0.12, name: 'الدوما' });
    H.cell(1, 1, 0, { floor: 'mud:#a9b27c', n: null, w: null, name: 'التسوبونيوا', lip: '#a8a595', lipH: 0.1 });
    H.cell(0, 0, 1, { floor: 'tatami', n: [win(2, 'shoji', wd, { w: 1.7, h: 1.4, y: 0.6 })], w: [win(2, 'shoji', wd, { w: 1.7, h: 1.4, y: 0.6 })], name: 'الدور التاني' });
    H.cell(1, 0, 1, { floor: 'tatami', n: [win(2, 'shoji', wd, { w: 1.7, h: 1.4, y: 0.6 })], w: null, name: 'أوضة النوم' });
    H.in(0, 0, 1, fr(), -2, -1.98);
    H.in(1, 0, 1, fr(), -2, -1.98);
    H.in(0, 1, 0, fr(), -1.98, -2, PI / 2);
    H.in(0, 0, 1, Q.roof(8.9, 3.6, 1.25, rc, { curl: 0.16, name: 'سقف الكاوارا' }), 2, -1.15, 0, 2.62);
    H.in(0, 1, 0, Q.roof(4.6, 2.6, 0.8, rc, { curl: 0.16, name: 'سقف الكاوارا' }), -1.6, 0.1, PI / 2, 2.66);
    H.in(0, 1, 0, P.table({ kind: 'low', w: 0.9, d: 0.7, h: 0.3, c: wd }), 0.2, 0);
    H.in(0, 1, 0, P.pourSet('matcha'), 0.2, 0, 0, 0.3);
    for (const [x, z] of [[-0.8, 0], [1.15, 0], [0.2, 1]]) H.in(0, 1, 0, P.zabuton('fab:cross:#4a5f8c:#8fa3c4', 0.5), x, z);
    H.in(1, 0, 0, P.counter(1.8, 'fab:cross:#b7a98a:#8f8266', '#8a5a36', '#7d6a50'), 0.9, -1.6);
    H.in(1, 0, 0, P.potRack(1.2), -0.9, -1.98, 0, 1.9);
    H.in(1, 0, 1, Q.futon(), 0.3, -0.6);
    H.in(1, 0, 1, P.andon(), 1.5, -1.3);
    H.in(0, 0, 1, Q.kotatsu(), -0.1, 0);
    H.in(0, 0, 1, Q.rail(3.9, wd, 0.5, 'bar'), 0, 1.92);
    H.in(1, 0, 1, Q.rail(3.9, wd, 0.5, 'bar'), 0, 1.92);
    H.in(1, 1, 0, Q.pool(1.2, 0.8), 0.5, -0.6);
    H.in(1, 1, 0, Q.toro(0.95), -1.4, -1.3);
    H.in(1, 1, 0, Q.steppers(6), -1.5, 1.2);
    H.in(1, 1, 0, P.plant('maple', '#5d6a58', 1.5), 1.4, -1.4);
    H.in(1, 1, 0, P.plant('bush', '#5d6a58', 1), 1.5, 0.7);
    H.in(0, 1, 0, P.lantern('paper', 0.25), 0.3, -0.5, 0, 2.5);
    people(H, 'japan', [0.9, 2.9], [2.5, 2.6]);
    return H;
  },

  korea: () => {
    const wd = '#7a4e34', rc = '#585f63';
    const H = new House({ wall: '#f4e8cd', cap: wd, base: '#a8a090' });
    H.LH = 2.5;
    const sj = (u: number, w = 1.3) => win(u, 'shoji', wd, { w, h: 1.5, y: 0.35 });
    H.cell(0, 0, 0, { floor: 'wood:#c99660', n: [sj(2, 1.6)], w: [sj(2, 1.6)], h: 2.4, name: 'الدايتشونغ', lip: '#9a6a44', lipH: 0.1 });
    H.cell(0, 1, 0, { floor: 'wood:#d3a36c', n: null, w: [sj(1.1), sj(2.8)], h: 2.4, name: 'أوضة الأوندول', lip: '#9a6a44', lipH: 0.1 });
    H.cell(1, 0, 0, { floor: 'wood:#c99660', n: [sj(1.1), sj(2.8)], w: null, h: 2.4, name: 'المطبخ', lip: '#9a6a44', lipH: 0.1 });
    H.cell(1, 1, 0, { floor: 'mud:#e2d3ae', n: null, w: null, name: 'المادانغ' });
    H.in(0, 0, 0, P.posts(8, 2.4, [0.05, 2, 4, 6, 7.95], wd, [2.0]), -2, -1.98);
    H.in(0, 0, 0, P.posts(8, 2.4, [0.05, 2, 4, 6, 7.95], wd, [2.0]), -1.98, -2, PI / 2);
    H.in(0, 0, 0, Q.roof(9.8, 3.9, 1.35, rc, { curl: 0.6, name: 'سقف الغيوا' }), 2.1, -1.25, 0, 2.42);
    H.in(0, 0, 0, Q.roof(9.8, 3.9, 1.35, rc, { curl: 0.6, name: 'سقف الغيوا' }), -1.25, 2.1, PI / 2, 2.43);
    H.in(0, 1, 0, P.table({ kind: 'low', w: 0.9, d: 0.6, h: 0.3 }), 0.2, 0.2);
    H.in(0, 1, 0, P.pourSet('matcha'), 0.2, 0.2, 0, 0.3);
    for (const [x, z, c] of [[-0.8, 0.2, '#e8a79a'], [1.15, 0.2, '#a9cdaa'], [0.2, 1.2, '#e8c97a']] as const) H.in(0, 1, 0, P.zabuton(`fab:floral:${c}:#fbf3e0:#8a5a4a`, 0.5), x, z);
    H.in(0, 1, 0, Q.chest('#8a3f2c', 0.95), -1.65, 1, PI / 2);
    H.in(1, 0, 0, P.counter(1.8, 'fab:cross:#c9b894:#a8977a', '#8a5a36', '#c9b490'), 0.6, -1.6);
    H.in(1, 0, 0, P.rug('rug:berber:#eadbb4:#c9a877:#9ab08a', 2, 1.4, 'الحصيرة'), 0.2, 0.5);
    H.in(1, 0, 0, P.table({ kind: 'low', w: 0.8, d: 0.5, h: 0.3 }), 0.2, 0.5);
    H.in(1, 0, 0, P.fruit(), 0.2, 0.5, 0, 0.3, 0.9);
    H.in(0, 0, 0, Q.chest('#8a3f2c', 1), 0.9, 0.9, 0.4);
    H.in(0, 0, 0, P.andon(), -0.6, 1.2);
    H.in(0, 0, 0, Q.foldingScreen(), 0.3, -1.6);
    H.in(0, 0, 0, P.lantern('paper', 0.15), 0.6, 0.6, 0, 2.4);
    const wl = (len: number) => {
      const r = Q.stoneWall(len);
      return r;
    };
    H.in(1, 1, 0, wl(3.9), 1.95, 0, PI / 2);
    H.in(1, 1, 0, wl(1.5), -1.2, 1.95);
    H.in(1, 1, 0, wl(0.8), 1.5, 1.95);
    H.in(0, 1, 0, wl(3.9), 0, 2.2);
    H.in(1, 1, 0, P.door(1.05, 1.25, wd, { open: 0, thick: 0.1 }), 0.3, 1.95);
    H.in(1, 1, 0, Q.roof(1.9, 0.9, 0.35, rc, { curl: 0.4, name: 'بوابة الهانوك' }), 0.3, 1.95, 0, 1.35);
    H.in(1, 1, 0, Q.onggi(5), 1.1, -1.25);
    H.in(1, 1, 0, Q.tree(['#f0b3bb', '#f6d0d4', '#e79aa6'], 1, 'شجرة البرقوق'), -1.2, 0.6, 0, 0, 0.9);
    H.in(1, 1, 0, Q.steppers(5), -0.9, -1.1, -0.9);
    people(H, 'korea', [1.9, 2.9], [3.1, 2.2]);
    H.target.y = 1.6;
    return H;
  },

  turkey: () => {
    const wd = '#7d4e2d', rc = '#c5623f', s = { h: 0.28, base: '#8a5632', seat: 'fab:stripe:#b5382f:#e09a6a:#7a2420', cush: ['fab:floral:#b5382f:#f3d9a8:#2f5f7a'] };
    const H = new House({ wall: '#f5ead0', cap: wd, base: wd });
    const g = { wall: '#cbb994', tex: 'stone:#cbb994', cap: '#a8946c', base: '#9a875f' };
    const pw = (u: number) => win(u, 'plain', wd, { w: 0.8, h: 1.4, y: 0.85 });
    H.cell(0, 0, 0, { ...g, floor: 'flag:#d6c49c:#a08c64', n: [], w: null });
    H.cell(0, 1, 0, { ...g, floor: 'flag:#d6c49c:#a08c64', n: [nook(2, wd)], w: [win(2, 'plain', wd, { w: 0.7, h: 0.8, y: 1.2 })], lip: '#a8946c', name: 'المطبخ' });
    H.cell(1, 0, 0, { ...g, floor: 'flag:#d6c49c:#a08c64', n: [win(2.8, 'plain', wd, { w: 0.7, h: 0.8, y: 1.2 })], w: [door(2.4, wd)], lip: '#a8946c', name: 'الطاشلِك' });
    H.cell(1, 1, 0, { ...g, floor: 'flag:#dccba6:#a8946c', n: null, w: null, name: 'الحوش' });
    H.cell(0, 0, 1, { floor: 'wood:#a86f43', n: [pw(1.2), pw(2.7)], w: [pw(1.2), pw(2.7)], name: 'الصوفا' });
    H.cell(0, 1, 1, { floor: 'wood:#a86f43', n: null, w: [pw(0.7), pw(1.8), pw(2.9)], name: 'الباش أودا' });
    H.cell(1, 0, 1, { floor: 'wood:#a86f43', n: [pw(1.2), pw(2.7)], w: [], name: 'أوضة النوم' });
    H.in(0, 1, 0, P.fireplace(1.3, 1.9, '#cbb994'), -0.6, -1.98, 0, 0, 0.9);
    H.in(0, 1, 0, P.counter(1.7, 'talavera:#2b5f9e:#b5382f:#f5ecd6', '#e9dcc0', '#8a5632'), -1.55, 0.7, PI / 2);
    H.in(1, 0, 0, Q.stairs(8, 2.7, 0.9, '#a8703f', wd, 0.38), 1.6, -1.45, PI);
    H.in(1, 0, 0, P.jar('#b5744a', 1), 1.4, 0.9);
    H.in(0, 1, 1, P.diwan(3.4, { ...s, n: 6, name: 'السدير' }), -1.5, 0.1, PI / 2);
    H.in(0, 1, 1, P.rug('rug:persian:#a8342c:#efd8aa:#27506e', 2, 1.5), 0.35, 0.2);
    H.in(0, 1, 1, P.table({ kind: 'oct', r: 0.38, h: 0.4, c: '#6e3f26' }), 0.35, 0.2);
    H.in(0, 1, 1, P.pourSet('turk'), 0.35, 0.2, 0, 0.41, 0.9);
    H.in(0, 0, 1, P.diwan(2.2, { ...s, n: 4, name: 'السدير' }), 0, -1.45);
    H.in(1, 0, 1, Q.bed(1.3, 1.9, { wood: wd, quilt: 'fab:floral:#f6ecd4:#b5382f:#2f5f7a' }), 0.6, -0.85);
    H.in(0, 1, 1, Q.rail(3.9, wd, 0.45, 'bar'), 0, 1.92);
    H.in(1, 0, 1, Q.rail(3.9, wd, 0.45, 'bar'), 1.92, 0, PI / 2);
    H.in(0, 0, 1, Q.roof(9.4, 3.5, 1.15, rc, {}), 2, -1.25, 0, 2.72);
    H.in(0, 0, 1, Q.roof(9.4, 3.5, 1.15, rc, {}), -1.25, 2, PI / 2, 2.73);
    H.in(0, 0, 1, Q.chimney(), -0.6, 1.4, 0, 3.3);
    H.in(1, 0, 1, Q.chimney(), 1.1, -1.7, 0, 3.3);
    yard(H, '#cbb994', 0.7, wd);
    H.in(1, 1, 0, P.plant('bush', '#c9724a', 1.2), -1.4, 1.4);
    H.in(1, 1, 0, P.plant('leafy', '#c9724a', 1.2), 1.4, -1.4);
    H.in(1, 1, 0, Q.tree(['#7f9a52', '#94ad62', '#6f8a48'], 0.9, 'شجرة الرمان', '#c0463a'), -0.9, -0.5, 0, 0, 0.9);
    people(H, 'turkey', [1.9, 2.9], [3, 2]);
    return H;
  },

  italy: () => {
    const wd = '#8a5a36', rc = '#cb6a42', gr = '#6f9460';
    const H = new House({ wall: '#dcc394', tex: 'stone:#dcc394', cap: '#b59a68', base: '#a88c5c' });
    H.cell(0, 0, 0, { floor: 'terra:#c9704a:#914a2f', n: [], w: null });
    H.cell(0, 1, 0, { floor: 'terra:#c9704a:#914a2f', n: [nook(2.9, wd)], w: [win(2, 'shutter', wd, { leaf: gr })], lip: '#b59a68', name: 'المطبخ' });
    H.cell(1, 0, 0, { floor: 'terra:#c9704a:#914a2f', n: [win(2.6, 'shutter', wd, { leaf: gr })], w: null, lip: '#b59a68', name: 'أوضة الأكل' });
    H.cell(1, 1, 0, { floor: 'mud:#c2c088', n: null, w: null, name: 'الجنينة' });
    H.cell(0, 0, 1, { floor: 'wood:#b07c4c', n: [win(2, 'shutter', wd, { leaf: gr })], w: [win(2, 'shutter', wd, { leaf: gr })], lip: '#b59a68', name: 'أوضة النوم' });
    H.in(0, 1, 0, P.fireplace(1.4, 2, '#cdb483'), -0.8, -1.98);
    H.in(0, 1, 0, P.counter(1.8, 'talavera:#d9a24a:#7f9460:#f4e8cc', wd, '#a8703f'), -1.6, 0.4, PI / 2);
    H.in(0, 1, 0, P.table({ kind: 'rect', w: 1.2, d: 0.7, h: 0.7, c: '#9a643b', cloth: 'fab:check:#f6e9d0:#d98a8a' }), 0.6, 0.5);
    H.in(0, 1, 0, P.fruit(), 0.5, 0.5, 0, 0.715);
    H.in(1, 0, 0, P.table({ kind: 'rect', w: 1.5, d: 0.8, h: 0.72, c: '#9a643b', cloth: 'fab:check:#f6e9d0:#d98a8a' }), 0.3, -0.2);
    H.in(1, 0, 0, P.vase('#d9a24a'), 0.3, -0.2, 0, 0.73);
    H.in(1, 0, 0, P.chair('#9a643b', 'fab:check:#f3e6c6:#d9a24a'), -0.1, -0.95);
    H.in(1, 0, 0, P.chair('#9a643b', 'fab:check:#f3e6c6:#d9a24a'), 0.75, -0.95);
    H.in(1, 0, 0, P.potRack(1.3), 0.2, -1.98, 0, 2.2);
    H.in(0, 0, 1, Q.bed(1.4, 1.9, { quilt: 'fab:floral:#f6ecd4:#b5704a:#7f9460' }), 0.3, -0.85);
    H.in(0, 0, 1, Q.chest(wd, 0.9), -1.55, 0.8, PI / 2);
    H.in(0, 0, 1, Q.roof(4.9, 3.5, 1.15, rc, {}), 0, -1.25, 0, 2.72);
    H.in(0, 0, 1, Q.chimney('#dcc394'), 1.2, -1.9, 0, 3);
    H.in(1, 0, 0, Q.stairs(9, 2.7, 0.9, '#d9c08c', '#4a4038', 0.36), 1.75, -2.75, PI, -0.05);
    H.in(1, 1, 0, Q.vines(2.6, 2.2, 1.9, wd, 'vine'), -0.5, -0.5);
    H.in(1, 1, 0, P.table({ r: 0.4, h: 0.5 }), -0.5, -0.5);
    H.in(1, 1, 0, P.pourSet('tea'), -0.5, -0.5, 0, 0.5, 0.9);
    const f = Q.rail(3.9, wd, 0.5, 'bar');
    f.name = 'سور الجنينة';
    H.in(1, 1, 0, f, 1.95, 0, PI / 2);
    const f2 = Q.rail(2.4, wd, 0.5, 'bar');
    f2.name = 'سور الجنينة';
    H.in(1, 1, 0, f2, -0.75, 1.95);
    H.in(1, 1, 0, P.plant('olive', '#c9704a', 1.5), 1.4, -1.35);
    H.in(1, 1, 0, P.plant('leafy', '#c9704a', 1), -1.45, 1.45);
    H.in(1, 1, 0, P.cat(false), 0.3, 1.3, -0.3);
    people(H, 'italy', [2.9, 2.9], [3.1, 1.9]);
    return H;
  },

  india: () => {
    const c = '#e6bd80', wd = '#a8733c';
    const H = new House({ wall: c, tex: 'carve:#e6bd80', cap: '#cf9f60', base: '#bd8f52' });
    const a = (n = 3) => Q.arcade(3.9, n, 2.62, '#ebc68c', '#d9a868', { pointed: true });
    const fl = 'flag:#e6c48c:#b58a52', r = 'fab:floral:#d98a3c:#f6dca0:#8c2f3a';
    H.cell(0, 0, 0, { floor: fl, n: [door(2, '#8a5632', { arch: true, studs: true })], w: null });
    H.cell(0, 1, 0, { floor: fl, n: null, w: [nook(1.1, wd), nook(2.8, wd, 0.95, 0.7, 1.2, 4)], lip: '#cf9f60', name: 'البرندا' });
    H.cell(1, 0, 0, { floor: fl, n: [nook(1.1, wd, 0.95, 0.7, 1.2, 2), nook(2.8, wd, 0.95, 0.7, 1.2, 5)], w: null, lip: '#cf9f60', name: 'البرندا' });
    H.cell(1, 1, 0, { floor: 'flag:#ecd09c:#c29a60', n: null, w: null, lip: '#cf9f60', lipH: 0.26, name: 'التشوك' });
    H.cell(0, 0, 1, { floor: fl, n: [win(2, 'lattice', wd, { h: 1.4, y: 0.7 })], w: [win(2, 'lattice', wd, { h: 1.4, y: 0.7 })] });
    H.cell(0, 1, 1, { floor: fl, n: null, w: [win(1.1, 'lattice', wd, { h: 1.4, y: 0.7 }), win(2.8, 'lattice', wd, { h: 1.4, y: 0.7 })], name: 'الجاروكا' });
    H.cell(1, 0, 1, { floor: fl, n: [win(1.1, 'lattice', wd, { h: 1.4, y: 0.7 }), win(2.8, 'lattice', wd, { h: 1.4, y: 0.7 })], w: null, name: 'أوضة النوم' });
    H.cell(0, 0, 2, { floor: fl, n: null, w: null, lip: c, lipH: 0.35, name: 'السطح' });
    H.in(0, 1, 0, a(), 1.88, 0, PI / 2);
    H.in(1, 0, 0, a(), 0, 1.88);
    H.in(0, 1, 0, P.diwan(2, { h: 0.26, arms: '#8a5632', seat: r, cush: ['fab:diamond:#2f5f94:#f0cf8a:#f6ecd4'], n: 3 }), -1.5, 0, PI / 2);
    H.in(1, 0, 0, P.jar('#c98a3c', 1, 'الماتكا', 'جرّة بتبرّد المية'), 1.3, -1.5);
    H.in(1, 0, 0, P.rug('rug:persian:#9c3038:#f0d6a0:#1f6a6c', 2, 1.4), 0, 0);
    H.in(0, 1, 1, P.diwan(1.9, { h: 0.2, seat: r, cush: [r, 'fab:diamond:#2f5f94:#f0cf8a:#f6ecd4'], n: 3 }), -1.5, 0.1, PI / 2);
    H.in(0, 1, 1, Q.rail(3.9, '#ebc68c', 0.5, 'wall'), 1.92, 0, PI / 2);
    H.in(1, 0, 1, Q.rail(3.9, '#ebc68c', 0.5, 'wall'), 0, 1.92);
    H.in(1, 0, 1, Q.bed(1.3, 1.9, { wood: '#8a5632', quilt: r, throwT: 'fab:sadu:#8c2f3a:#f0cf8a:#2f5f94' }), 0.6, -0.85);
    H.in(0, 0, 1, P.rug('rug:berber:#f0d6a0:#9c3038:#1f6a6c', 2, 1.4), 0.2, 0.2);
    H.in(0, 0, 2, Q.chhatri(), -0.4, -0.4);
    H.in(0, 0, 2, Q.bulbs([[-2, 1.1, 1.9], [-0.4, 1.9, 0.4], [2, 1.1, 1.9]]), 0, 0);
    H.in(0, 0, 2, P.plant('palm', '#c98a3c', 1.1), 1.5, -1.5);
    H.in(1, 1, 0, P.fountain(0.65, 'fab:diamond:#dcae6c:#c98a4a:#f0d6a0', '#ebc68c'), 0, 0);
    for (const [x, z] of [[1.35, -1.3], [-1.3, 1.35]]) H.in(1, 1, 0, P.plant('bush', '#c98a3c', 1.1), x, z);
    H.in(1, 1, 0, P.cat(true), 1.2, 1.2, -0.3);
    people(H, 'india', [1.0, 3.2], [3.2, 1.1]);
    return H;
  },

  mexico: () => {
    const wd = '#8a4f30', rc = '#cc603c', t = 'talavera';
    const H = new House({ wall: '#dd9468', tex: 'mud:#dd9468', cap: '#b5623f', base: '#a85636' });
    H.cell(0, 0, 0, { floor: 'terra:#c8643f:#8f412a', n: [], w: null });
    H.cell(0, 1, 0, { floor: 'terra:#c8643f:#8f412a', n: [nook(3, wd)], w: [win(2, 'shutter', wd, { leaf: '#3f6fa8' })], lip: '#b5623f', name: 'الكوسينا' });
    H.cell(1, 0, 0, { floor: 'terra:#c8643f:#8f412a', n: [win(2, 'arch', wd, { arch: true })], w: null, name: 'البورتال' });
    H.cell(1, 1, 0, { floor: 'terra:#d2764e:#9c4f32', n: null, w: null, name: 'الباتيو' });
    H.cell(0, 0, 1, { floor: 'wood:#a8683f', n: [win(2, 'shutter', wd, { leaf: '#3f6fa8' })], w: [win(2, 'shutter', wd, { leaf: '#3f6fa8' })], name: 'أوضة النوم' });
    H.cell(1, 0, 1, { floor: 'terra:#d2764e:#9c4f32', n: null, w: null, lip: '#dd9468', lipH: 0.4, name: 'التراس' });
    H.in(0, 1, 0, P.counter(2.6, t, '#c9704a', '#d98a5a'), -1.6, -0.2, PI / 2);
    H.in(0, 1, 0, P.potRack(1.4), -1.98, -0.2, PI / 2, 2.2);
    H.in(0, 1, 0, P.table({ kind: 'rect', w: 1.2, d: 0.75, h: 0.7, c: wd, cloth: 'rug:serape:#d9533f:#f6e3b8:#2f7f7c' }), 0.5, 0.2);
    H.in(0, 1, 0, P.fruit(), 0.5, 0.2, 0, 0.715);
    H.in(0, 1, 0, P.chair(wd, 'rug:serape:#d9533f:#f6e3b8:#2f7f7c'), 0.5, -0.6);
    H.in(0, 1, 0, Q.roof(4.6, 2.1, 0.6, rc, { one: false }), -1.75, 0, PI / 2, 2.72);
    H.in(1, 0, 0, Q.arcade(3.9, 2, 2.62, '#dd9468', '#c9785a'), 0, 1.88);
    H.in(1, 0, 0, P.rocker(wd), 0.9, 0.2, 0.2);
    H.in(1, 0, 0, Q.chest(wd, 0.9), -0.8, -1.6);
    H.in(0, 0, 1, Q.bed(1.4, 1.9, { wood: wd, quilt: 'rug:serape:#d9533f:#f6e3b8:#2f7f7c', throwT: 'fab:stripe:#3f6fa8:#f6e3b8:#d9533f' }), 0.2, -0.85);
    H.in(0, 0, 1, Q.roof(4.9, 3.5, 1.1, rc, {}), 0, -1.25, 0, 2.72);
    H.in(0, 0, 1, Q.rail(3.9, '#4a3a34', 0.5, 'bar'), 0, 1.92);
    H.in(0, 0, 1, P.bougain(2, 1.6), 1.1, 2.0, 0, 2.5);
    H.in(1, 0, 1, P.plant('cactus', '#3f6fa8', 1.4), 1.3, -1.2);
    H.in(1, 0, 1, P.diwan(1.7, { h: 0.24, arms: wd, seat: 'fab:stripe:#d9533f:#f6e3b8:#2f7f7c', cush: ['fab:stripe:#d9533f:#f6e3b8:#2f7f7c'], n: 3 }), -0.3, -1.4);
    H.in(1, 0, 1, P.bougain(1.8, 1.4), 1.0, 2.05, 0, 0.3);
    H.in(1, 1, 0, Q.stairs(8, 2.7, 0.85, '#dd9468', '#4a3a34', 0.42), 1.5, 1.85, PI / 2);
    H.in(1, 1, 0, P.fountain(0.7, t, '#e9b48c'), -0.5, 0);
    H.in(1, 1, 0, P.plant('cactus', '#c9704a', 1.2), -1.45, -1.4);
    H.in(1, 1, 0, P.plant('agave', '#3f6fa8', 1.2), -1.4, 1.45);
    yard(H, '#dd9468', 0.5, '#3f6fa8');
    people(H, 'mexico', [1.3, 3.3], [2.2, 3.1]);
    return H;
  },
};

export const buildHouse = (id: string) => builders[id]();
