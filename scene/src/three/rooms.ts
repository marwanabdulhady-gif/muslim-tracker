import { Room } from './stage';
import { byId, guideF, guideM } from '../data/countries';
import type { Look } from '../data/countries';
import * as P from './props';
import * as Q from './props2';
import type { Item } from './core';
import type { Person } from './person';

const PI = Math.PI;
type V3 = [number, number, number];

/** rug, table and something on it, as one cosy centre */
function centre(R: Room, x: number, z: number, rug: Item, table: Item, h: number, ...on: [Item, number, number][]) {
  R.put(rug, x, 0, z, 0);
  R.put(table, x, 0, z, 0);
  for (const [it, dx, dz] of on) R.put(it, x + dx, h, z + dz, 0);
}

function couple(R: Room, id: string, m: [number, number] = [2.05, 1.45], f: [number, number] = [2.6, 0.3]) {
  const c = byId(id);
  const say = (p: () => Person) => () => {
    p().pose(c.pose, 2.4);
    return c.hi[0];
  };
  const big = (p: Person) => p.root.scale.setScalar(1.2);
  const a: Person = R.person(`${c.wear[0]}`, c.m, m[0], m[1], { greet: () => say(() => a)() });
  const b: Person = R.person(`${c.wear[1]}`, c.f, f[0], f[1], { greet: () => say(() => b)() });
  big(a);
  big(b);
}

const builders: Record<string, () => Room> = {
  egypt: () => {
    const R = new Room({
      wall: '#dcab72', tex: 'mud:#dcab72', floor: 'terra:#cf8a5c:#9a5c3c', cap: '#b57d48', base: '#9a6a42',
      n: [{ u: 1.55, y: 1.35, w: 0.9, h: 0.8, arch: true, niche: true, it: P.shelf(0.8, '#8a5a36', 2, 1, false) }, { u: 5.2, w: 1, h: 2.25, it: P.door(1, 2.25, '#4f9a93', { open: 1, frame: '#8a5a36' }) }],
      w: [{ u: 3.1, y: 1.2, w: 1.25, h: 1.15, it: P.win(1.25, 1.15, 'shutter', '#8a5a36', { leaf: '#4f9a93' }) }],
    });
    R.by('w', P.diwan(2.5, { h: 0.26, arms: '#8d5632', seat: 'fab:stripe:#a8392f:#d98a5a:#7a2a26', cush: ['fab:diamond:#a8392f:#efcf9a:#3f6a62', 'fab:stripe:#b5452f:#efcf9a:#7a2a26'] }), 3.2, 0.82);
    R.by('n', P.tv('#9a4a3c'), 1.55, 0.5);
    R.hang('n', P.picture(3), 2.9, 1.25);
    R.hang('w', P.plates(3, ['basket', 'basket:#b5702f:#3f6a62:#f0d9a8'], 0.17), 5.35, 1.9);
    R.hang('w', P.shelf(0.9, '#8a5a36', 1), 5.4, 1.15);
    centre(R, -0.6, 0.1, P.rug('rug:persian:#b23c30:#f0d9ae:#3a6a62', 2.7, 1.9, 'الكليم'), P.table({ r: 0.55, h: 0.36 }), 0.36, [P.pourSet('tea'), 0, 0]);
    R.put(P.jar('#b5744a', 1.15), 2.75, 0, -2.75);
    R.put(P.jar('#c98a58', 0.8, 'القلّة', ''), 2.2, 0, -2.95);
    R.put(P.cat(false), -0.3, 0, 2.1, -0.5);
    R.put(P.pouf('fab:stripe:#c8733f:#f0d9ae:#3f6a62'), 0.7, 0, -0.95);
    R.put(P.plant('leafy'), -3.0, 0, 2.55);
    R.drop(P.beams(4, 3.1, 2.7, '#8a5a36', true), -3.5, -3.4, -0.1);
    R.drop(P.lantern('fanous', 0.7), -0.95, -1.15);
    R.drop(P.ristra(), 0.2, -3.4, -0.35);
    couple(R, 'egypt');
    return R;
  },

  saudi: () => {
    const sadu = 'fab:sadu:#8c2333:#f3e6cc:#2f2422';
    const R = new Room({
      wall: '#d4a067', tex: 'mud:#d4a067', floor: 'mud:#dcb27c', fuv: 0.4, cap: '#a87240', base: '#946338',
      n: [{ u: 3.1, y: 1.25, w: 0.55, h: 0.7, niche: true, it: P.shelf(0.5, '#8a5a36', 2, 1, false) }, { u: 5.3, w: 1, h: 2.3, arch: true, it: P.door(1, 2.3, '#4b86a8', { arch: true, open: 1, studs: true, frame: '#7a4f30' }) }],
      w: [{ u: 2.2, y: 1.5, w: 0.4, h: 0.5, it: P.win(0.4, 0.5, 'plain', '#7a4f30', { name: 'فتحة تهوية', note: 'صغيرة عشان الحر يفضل برّه' }) }, { u: 3, y: 1.5, w: 0.4, h: 0.5, it: P.win(0.4, 0.5, 'plain', '#7a4f30', { name: 'فتحة تهوية' }) }, { u: 4.7, y: 1.2, w: 0.55, h: 0.7, niche: true, it: P.shelf(0.5, '#8a5a36', 4, 1, false) }],
    });
    R.by('w', P.diwan(4.3, { h: 0.02, seat: sadu, cush: [sadu, 'fab:sadu:#6f1d2b:#f3e6cc:#2f2422'], n: 6, name: 'جلسة المجلس', note: 'سدو أحمر وأسود' }), 2.9, 0.82);
    R.put(P.diwan(1.9, { h: 0.02, seat: sadu, cush: [sadu], n: 3, name: 'جلسة المجلس' }), -1.35, 0, -3.05);
    R.by('n', P.tv('#b23c34', '#7a4f30', false), 4.0, 0.5);
    R.hang('w', P.lantern('kerosene', 0.06), 3.85, 2.3, 0.25);
    R.hang('n', P.plates(2, ['basket:#c9853f:#8c2333:#f0d9a8'], 0.19), 2.1, 2.1);
    centre(R, -0.9, -0.3, P.rug('rug:kilim:#8c2333:#f0e0bd:#33302e', 2.6, 1.9, 'سجادة السدو'), P.table({ r: 0.46, h: 0.2, c: '#9a6840' }), 0.2, [P.pourSet('dallah'), 0, 0]);
    R.put(P.jar('#b5744a', 0.9), 2.95, 0, -2.9);
    R.put(Q.chest('#7d4a2e', 0.85), 3.0, 0, -1.3, -PI / 2);
    R.drop(P.beams(5, 3.2, 2.9, '#7d5232', true), -3.5, -3.4, -0.1);
    R.drop(P.fan(0.55), 0.35, -0.9);
    couple(R, 'saudi');
    return R;
  },

  syria: () => {
    const R = new Room({
      wall: '#dfc79c', tex: 'stone:#e2cba0', floor: 'flag:#e0c9a0:#a98a5f', cap: '#7d5232', base: '#b0946a',
      dado: { tex: 'panel:#8d5f3a', h: 0.95, uv: 0.9 },
      n: [{ u: 1.2, y: 1.1, w: 0.95, h: 1.7, arch: true, it: P.win(0.95, 1.7, 'qamariya', '#7d4e2d') }, { u: 2.6, y: 1.1, w: 0.95, h: 1.7, arch: true, it: P.win(0.95, 1.7, 'qamariya', '#7d4e2d') }, { u: 5.1, w: 1.35, h: 2.6, arch: true, it: P.door(1.35, 2.6, '#8a5a36', { arch: true, open: 1, name: 'باب الفناء' }) }],
      w: [{ u: 1.35, y: 1.1, w: 0.85, h: 1.6, arch: true, niche: true, it: P.shelf(0.75, '#7d4e2d', 1, 3, false, 0.5) }, { u: 2.9, y: 1.1, w: 1, h: 1.7, arch: true, it: P.win(1, 1.7, 'qamariya', '#7d4e2d') }, { u: 4.5, y: 1.1, w: 0.85, h: 1.6, arch: true, niche: true, it: P.shelf(0.75, '#7d4e2d', 4, 3, false, 0.5) }],
    });
    const s = 'fab:floral:#d9bf8c:#f5e7c8:#a8835a', c = ['fab:floral:#e6d2a4:#b58a5a:#7f8f5c', 'fab:stripe:#c9a66c:#f3e4c0:#8a6a44'];
    R.by('w', P.diwan(3.9, { h: 0.27, base: '#8d5f3a', seat: s, cush: c, n: 6, name: 'الديوان' }), 2.75, 0.82);
    R.put(P.diwan(2.3, { h: 0.27, base: '#8d5f3a', seat: s, cush: c, n: 4, name: 'الديوان' }), -1.1, 0, -3.05);
    R.hang('n', P.bougain(1.5, 1.3, ['#fbf6e6', '#7ba663', '#5f8f4c', '#f5efdc'], 'الياسمينة', 'الشام من غيرها مش الشام'), 5.2, 3);
    centre(R, -0.75, -0.3, P.rug('rug:persian:#8f4a35:#ecd6a8:#4f6a5a', 2.5, 1.8), P.table({ kind: 'oct', r: 0.5, h: 0.42, c: '#7d4a2e' }), 0.43, [P.pourSet('tea'), 0, 0]);
    R.put(P.fountain(0.5, 'zellige:#4f93a0:#2f6f8a', '#e6d4ae', 'البحرة'), 2.55, 0, -1.55, 0).root.scale.setScalar(0.8);
    R.put(P.plant('orange', '#b9633c', 1.35), 3.05, 0, -0.55);
    R.put(P.plant('jasmine', '#b9633c', 1.1), 1.2, 0, -3.05);
    R.put(P.cat(true), 0.1, 0, 2.2, -0.4);
    R.drop(P.beams(5, 3.3, 3, '#7d5232', true), -3.5, -3.4, -0.1);
    R.drop(P.lantern('brass', 0.75), -0.75, -0.9);
    couple(R, 'syria');
    return R;
  },

  morocco: () => {
    const R = new Room({
      wall: '#f0ddba', floor: 'terra:#cb7c54:#98573a', cap: '#b98a5c', base: '#b4764c', dado: { tex: 'zellige:#5aa39b:#2f7f86', h: 1.05, uv: 0.95 },
      n: [{ u: 2.0, y: 1.3, w: 0.9, h: 1.4, arch: true, it: P.win(0.9, 1.4, 'arch', '#8a5a36', { arch: true }) }, { u: 3.5, y: 1.3, w: 0.9, h: 1.4, arch: true, it: P.win(0.9, 1.4, 'arch', '#8a5a36', { arch: true }) }],
      w: [{ u: 1.5, y: 1.3, w: 0.75, h: 1.2, arch: true, niche: true, it: P.shelf(0.68, '#8a5a36', 3, 2, false, 0.5) }, { u: 4.6, w: 1.3, h: 2.55, arch: true, it: P.door(1.3, 2.55, '#8a5a36', { arch: true, open: 1, name: 'باب الرياض' }) }],
    });
    const c = ['fab:diamond:#d98468:#f6e3c0:#4f938c', 'fab:stripe:#e2a07c:#f6e3c0:#c0603f', 'fab:cross:#4f938c:#f0dcb4'];
    R.put(P.diwan(4.3, { h: 0.27, base: '#f0ddba', baseTex: 'zellige:#5aa39b:#2f7f86', seat: 'fab:stripe:#d27a5c:#efc49c:#a8503a', cush: c, n: 7, name: 'السدّاري' }), 0.15, 0, -3.05);
    R.by('w', Q.chest('#8a5a36', 1), 2.35, 0.45);
    R.hang('n', P.plates(3, ['plate:#2f7f86', 'plate:#c0603f'], 0.15), 5.3, 2);
    centre(R, 0.25, -0.6, P.rug('rug:berber:#f3e6c9:#a8684a:#5a4034', 3, 2.1, 'زربية أمازيغية', 'كل معيّن فيها حكاية'), P.table({ r: 0.55, h: 0.38, c: '#a8703f' }), 0.38, [P.pourSet('mint'), 0, 0]);
    R.put(P.pouf('fab:diamond:#c96548:#f0cfa0:#8f3f2c', 0.34, 0.32, 'البوف الجلد'), -1.25, 0, 0.75);
    R.put(P.pouf('fab:diamond:#3f8f94:#d9ecdf:#25666c', 0.34, 0.32, 'البوف الجلد'), 0.1, 0, 1.35);
    R.put(P.plant('palm', '#b9633c', 1.35), -3, 0, -2.6);
    R.put(P.plant('leafy', '#3f8f94', 1.2), -2.95, 0, 2.5);
    R.put(P.plant('bush', '#b9633c', 1), 3.05, 0, -2.3);
    R.put(P.cat(true), 1.9, 0, 2.5, -0.2);
    R.drop(P.beams(6, 4.6, 3, '#8a5a36'), -3.5, -3.4, -0.1);
    R.drop(P.lantern('fanous', 0.55), -1.3, -1.6);
    R.drop(P.lantern('fanous', 0.95), 0.25, -1.3);
    couple(R, 'morocco');
    return R;
  },

  iraq: () => {
    const R = new Room({
      wall: '#d8b274', tex: 'brick:#dbb476:#c39a60', uv: 0.55, floor: 'terra:#c27a52:#8c4f34', cap: '#7d4e2d', base: '#a87f4c',
      n: [{ u: 2.1, y: 0.95, w: 2.4, h: 2, it: P.win(2.4, 2, 'qamariya', '#7d4e2d', { name: 'الشناشيل', note: 'خشب محفور وزجاج ملوّن فوقه' }) }, { u: 4.7, y: 1.25, w: 0.65, h: 1.1, arch: true, niche: true, it: P.shelf(0.58, '#7d4e2d', 2, 2, false, 0.5) }, { u: 5.9, y: 1.25, w: 0.65, h: 1.1, arch: true, niche: true, it: P.shelf(0.58, '#7d4e2d', 5, 2, false, 0.5) }],
      w: [{ u: 2.6, y: 1.05, w: 1.5, h: 1.45, it: P.win(1.5, 1.45, 'lattice', '#7d4e2d') }, { u: 5.2, w: 1, h: 2.25, it: P.door(1, 2.25, '#8a5632', { studs: true }) }],
    });
    R.put(P.diwan(2.7, { h: 0.3, base: '#7d4e2d', baseTex: 'panel:#8d5c37', seat: 'fab:stripe:#c99a5c:#f0dcae:#8a5a3a', cush: ['fab:diamond:#3f7f86:#f0d9a4:#a8392f', 'fab:stripe:#d98a4a:#f0d9a4:#8a3a2c', 'fab:floral:#ecd6a4:#a8392f:#3f7f86'], n: 4, name: 'قعدة الشباك' }), -1.35, 0, -3.05);
    R.by('w', P.diwan(2.6, { h: 0.26, arms: '#7d4e2d', seat: 'fab:stripe:#a5352f:#e9b98a:#6a221f', cush: ['fab:diamond:#a5352f:#f0cf9a:#3f6a72', 'fab:sadu:#8a2c2a:#f0d9ae:#2f2422'] }), 2.55, 0.82);
    centre(R, -0.5, -0.1, P.rug('rug:persian:#a5352f:#efd6a6:#2f4f68', 2.9, 2, 'سجادة شرقية'), P.table({ r: 0.55, h: 0.4, c: '#7d4a2e' }), 0.4, [P.pourSet('turk'), -0.05, 0.05]);
    R.put(P.plant('palm', '#9a5a38', 1.6), 0.85, 0, -2.85);
    R.put(Q.chest('#6e4228', 1), 2.3, 0, -3.1);
    R.put(Q.openBook('ديوان شعر', true, '#7a2f2c'), 2.3, 0.5, -3.1, 0);
    R.hang('w', P.picture(2, 0.4, 0.5, '#7d4e2d'), 3.95, 1.45);
    R.put(P.cat(false), 0.55, 0, 2.3, -0.5);
    R.put(P.pouf('fab:sadu:#8a2c2a:#f0d9ae:#2f4f68'), 0.95, 0, -0.9);
    R.drop(P.beams(5, 4.2, 3, '#6e4429', true), -3.5, -3.4, -0.1);
    R.drop(P.lantern('fanous', 0.75, '#c08a36'), -0.5, -1);
    couple(R, 'iraq');
    return R;
  },

  yemen: () => {
    const q = (n = 'شباك القمرية') => P.win(1.05, 2, 'qamariya', '#8a5632', { name: n });
    const R = new Room({
      wall: '#c4704a', tex: 'yemen:#c4704a:#f8efdd', uv: 0.42, floor: 'terra:#b8694a:#83432d', cap: '#f5ead4', base: '#9a5234', skirt: '#f5ead4',
      n: [{ u: 1.3, y: 0.95, w: 1.05, h: 2, arch: true, it: q() }, { u: 3.1, y: 0.95, w: 1.05, h: 2, arch: true, it: q() }, { u: 5.2, w: 1, h: 2.2, it: P.door(1, 2.2, '#7d4a2e', { studs: true, frame: '#f5ead4' }) }],
      w: [{ u: 1.3, y: 0.95, w: 1.05, h: 2, arch: true, it: q() }, { u: 3.1, y: 0.95, w: 1.05, h: 2, arch: true, it: q() }, { u: 4.85, y: 1.1, w: 0.7, h: 1.2, arch: true, niche: true, it: P.shelf(0.62, '#8a5632', 2, 2, false, 0.52) }],
    });
    const s = 'fab:stripe:#a8303a:#e9a884:#6e1f28', c = ['fab:sadu:#a8303a:#f2dcae:#2f2422', 'fab:diamond:#8c2833:#f0cf9a:#d9a040'];
    R.by('w', P.diwan(4.6, { h: 0.06, base: '#8a4a30', seat: s, cush: c, n: 7, name: 'المفرج', note: 'أعلى أوضة في البيت، للضيوف والمنظر' }), 3.1, 0.82);
    R.put(P.diwan(3, { h: 0.06, base: '#8a4a30', seat: s, cush: c, n: 5, name: 'المفرج' }), -1.05, 0, -3.05);
    centre(R, -0.6, -0.3, P.rug('rug:kilim:#a8303a:#f0d9ae:#2f4f5c', 3, 2.1), P.table({ r: 0.5, h: 0.22, c: '#a8703f' }), 0.22, [P.pourSet('dallah'), 0, 0]);
    R.put(P.jar('#a8623c', 1), 3.0, 0, -2.9);
    R.put(Q.openBook('كتاب على الرحل', true, '#2f6f62'), 0.55, 0, 0.35, 0.4);
    R.put(P.plant('bush', '#a8623c', 0.95), -3, 0, 2.7);
    R.put(P.pouf('fab:sadu:#a8303a:#f2dcae:#2f2422'), -0.6, 0, 1.4);
    R.drop(P.beams(4, 4, 2.8, '#8a5632'), -3.5, -3.4, -0.1);
    R.drop(P.lantern('brass', 0.7), -0.6, -0.8);
    couple(R, 'yemen');
    return R;
  },

  palestine: () => {
    const R = new Room({
      wall: '#e6d2a6', tex: 'stone:#e8d5aa', uv: 0.5, floor: 'flag:#e9d8b2:#b59a6e', cap: '#d6bd8c', base: '#c2a878',
      n: [{ u: 1.55, y: 1.1, w: 1.1, h: 1.6, arch: true, it: P.win(1.1, 1.6, 'arch', '#7d5a3c', { arch: true }) }, { u: 4.9, w: 1.15, h: 2.4, arch: true, it: P.door(1.15, 2.4, '#4f857c', { arch: true, studs: true, frame: '#d6bd8c' }) }],
      w: [{ u: 1.45, y: 1.1, w: 1.1, h: 1.6, arch: true, niche: true, it: P.shelf(1, '#8a5a36', 1, 3, false, 0.5) }, { u: 3.5, y: 1.1, w: 1.1, h: 1.6, arch: true, niche: true, it: P.shelf(1, '#8a5a36', 3, 3, false, 0.5) }],
    });
    const t = 'fab:diamond:#f3e4c4:#c98f72:#a8433a', c = ['fab:cross:#f5e9ce:#b5543f', 'fab:sadu:#b23a35:#f3e0bc:#2f2b2b', 'fab:diamond:#f5e9ce:#c98f72:#5d7a52'];
    R.by('w', P.diwan(4, { h: 0.3, base: '#e0cb9c', baseTex: 'stone:#e0cb9c', seat: t, cush: c, n: 6, name: 'المصطبة', note: 'حجر من نفس الحيطة' }), 2.75, 0.82);
    R.put(P.diwan(2.5, { h: 0.3, base: '#e0cb9c', baseTex: 'stone:#e0cb9c', seat: t, cush: c, n: 4, name: 'المصطبة' }), -1.3, 0, -3.05);
    R.hang('n', P.plates(3, ['plate:#2f6a9c', 'plate:#3f7f78'], 0.15), 3.4, 2.55);
    centre(R, -0.6, -0.2, P.rug('rug:kilim:#b0392f:#f2dfb8:#2f4f5c', 2.8, 1.9, 'البساط'), P.table({ r: 0.5, h: 0.36 }), 0.36, [P.pourSet('tea'), 0, 0]);
    R.put(P.plant('olive', '#b9774a', 1.5), 3, 0, -2.75);
    R.put(P.cat(true, '#e3a45c'), 0.3, 0, 2.15, -0.4);
    R.put(P.jar('#c29a6a', 0.9, 'الجرّة', ''), 0.75, 0, -3.05);
    R.put(Q.chest('#8a5632', 0.9), 3, 0, -1.3, -PI / 2);
    R.hang('w', P.picture(5), 5.35, 1.5);
    R.drop(P.beams(2, 7, 2.2, '#8a6a44'), -3.5, -3.2, -0.05);
    R.drop(P.lantern('fanous', 0.95), -0.9, -1.55);
    R.hang('w', P.arch(2.12, 1.15), 2.48, 0);
    R.hang('n', P.arch(1.2, 1.5), 1.55, 0);
    couple(R, 'palestine');
    return R;
  },

  sudan: () => {
    const R = new Room({
      wall: '#cf8f5c', tex: 'mud:#d1925f', floor: 'mud:#dba978', fuv: 0.45, cap: '#a8683c', base: '#95582f',
      n: [{ u: 1.9, y: 1.2, w: 0.85, h: 1, it: P.win(0.85, 1, 'shutter', '#7d5232', { leaf: '#6f9a86' }) }, { u: 4.1, w: 0.95, h: 2.2, it: P.door(0.95, 2.2, '#6f9a86', { open: 1, frame: '#7d5232' }) }],
      w: [{ u: 1.5, y: 1.3, w: 0.6, h: 0.75, arch: true, niche: true, it: P.shelf(0.52, '#7d5232', 2, 1, false) }, { u: 5, y: 1.25, w: 0.6, h: 0.75, arch: true, niche: true, it: P.shelf(0.52, '#7d5232', 5, 1, false) }],
    });
    R.by('w', Q.angareb(2.5), 3.1, 0.8);
    R.hang('w', P.plates(4, ['basket:#d98f45:#8a2f2c:#f2dca8', 'basket:#c9733a:#3f6a62:#f2dca8', 'basket:#e0a850:#5a2f24:#f2dca8'], 0.2), 3.15, 1.95);
    R.hang('n', P.shelf(1, '#7d5232', 3), 2.95, 2.1);
    centre(R, -0.5, 0, P.rug('rug:kilim:#b5502f:#f2dcae:#5a3a2c', 2.5, 1.7, 'البرش', 'حصير سعف ملوّن'), P.table({ kind: 'low', w: 0.95, d: 0.55, h: 0.3, c: '#7d4a2e' }), 0.3, [P.pourSet('jabana'), 0, 0]);
    R.put(P.jar('#b0603a', 1.3), -3, 0, -2.9);
    R.put(P.jar('#9c4f30', 0.9), -2.35, 0, -3.1);
    R.put(Q.palm(2.9), 2.75, 0, -2.45, 0.4);
    R.put(P.jar('#c07a4a', 0.75), 1.75, 0, -3.1);
    R.put(P.plant('leafy', '#a8623c', 1.1), -3, 0, 2.6);
    R.put(P.pouf('fab:sadu:#b5502f:#f2dcae:#3f2a22', 0.27, 0.3, 'البنبر'), 0.75, 0, -0.9);
    R.drop(P.beams(5, 3.6, 3, '#7d5232', true), -3.5, -3.4, -0.1);
    R.drop(P.lantern('fanous', 0.75), -0.9, -1.2);
    couple(R, 'sudan');
    return R;
  },

  tunisia: () => {
    const R = new Room({
      wall: '#f8f5ec', floor: 'terra:#cd8159:#9c5b3d', cap: '#efe9da', base: '#d8cdb5', skirt: '#4f86b8', dado: { tex: 'talavera:#4f86b8:#9cc0dc:#f8f5ec', h: 1, uv: 0.95 },
      n: [{ u: 2.0, y: 1.25, w: 1.0, h: 1.4, arch: true, it: P.win(1, 1.4, 'arch', '#3f78ad', { arch: true }) }, { u: 4.9, w: 1.35, h: 2.55, arch: true, it: P.door(1.35, 2.55, '#3f78ad', { arch: true, studs: true, open: 1, frame: '#e9dcc0', note: 'المسامير السودا بترسم نجوم وهلال' }) }],
      w: [{ u: 2.9, y: 1.05, w: 2.3, h: 1.9, arch: true, niche: true, it: P.shelf(2.1, '#3f78ad', 1, 2, false, 0.5) }],
    });
    const s = 'fab:stripe:#f3ecd9:#8fb3cf:#d9b88a', c = ['fab:stripe:#7fa8c9:#f6f0de:#3f6f9c', 'fab:diamond:#f6f0de:#4f86b8:#d98a5a', 'fab:cross:#d99a6a:#f6ecd4'];
    R.by('w', P.diwan(3.1, { h: 0.27, base: '#f5f0e2', seat: s, cush: c, n: 5, name: 'البنك' }), 2.9, 0.82);
    R.hang('n', P.bougain(1.9, 1.5), 5.2, 3.25);
    R.hang('w', P.plates(3, ['plate:#3f78ad', 'plate:#4f9a93'], 0.16), 5.5, 1.9);
    centre(R, -0.6, 0, P.rug('rug:persian:#e9d6b0:#4f86b8:#c9764a', 2.7, 1.9, 'زربية القيروان'), P.table({ r: 0.55, h: 0.4, c: '#a8703f' }), 0.4, [P.pourSet('mint'), 0, 0]);
    R.put(P.plant('orange', '#3f78ad', 1.3), -0.3, 0, -3);
    R.put(P.plant('agave', '#3f78ad', 1.1), 3, 0, -2.6);
    R.put(P.cat(true), 0.35, 0, 2.2, -0.4);
    R.put(P.pouf('fab:stripe:#d98a5a:#f6ecd4:#4f86b8'), 0.75, 0, -0.95);
    R.put(Q.chest('#3f78ad', 0.9), -1.55, 0, -3.1);
    R.drop(P.beams(3, 2.6, 2, '#8a5a36'), -3.5, -3.4, -0.1);
    R.drop(P.lantern('fanous', 0.85), -0.8, -1.1);
    couple(R, 'tunisia');
    return R;
  },

  japan: () => {
    const R = new Room({
      wall: '#eadfbd', floor: 'tatami', fuv: 0.27, cap: '#6b4530', base: '#6b4530', skirt: '#6b4530', lip: '#8a5f40',
      n: [{ u: 1.7, y: 0.02, w: 2, h: 2.3, it: P.win(2, 2.3, 'shoji', '#6b4530') }, { u: 4.7, y: 0.02, w: 2, h: 2.3, it: P.win(2, 2.3, 'shoji', '#6b4530') }],
      w: [{ u: 4.9, y: 1, w: 1.3, h: 1.2, it: P.win(1.3, 1.2, 'shoji', '#6b4530', { name: 'شباك الشوجي' }) }],
    });
    R.hang('w', P.scroll(), 1.75, 1.15, 0.02);
    R.hang('w', P.posts(7, 3.5, [0.05, 1.0, 2.6, 3.9, 6.95], '#6b4530'), 0, 0);
    R.hang('n', P.posts(7, 3.5, [0.5, 2.9, 3.5, 5.9, 6.9], '#6b4530', [2.45]), 0, 0);
    R.by('w', Q.chest('#6b4530', 1.1), 1.75, 0.45);
    R.put(P.vase('#5d6a58', ['#f0b3bb', '#f6d3d6', '#e68f9c']), -3.05, 0.5, -1.5, 0);
    R.by('w', P.bench(1.35, '#7d5236'), 3.3, 0.42);
    R.put(P.fruit(), -3.05, 0.42, -0.2);
    R.put(Q.kotatsu(), -0.45, 0, -0.35);
    R.put(P.pourSet('matcha'), -0.45, 0.36, -0.35);
    for (const [x, z] of [[-1.55, -0.35], [0.65, -0.35], [-0.45, 0.8]]) R.put(P.zabuton('fab:cross:#4a5f8c:#8fa3c4'), x, 0, z);
    R.put(P.andon(), 1.9, 0, -2.5);
    R.put(Q.steppers(3), 1.1, 0.0, 3.05, 0);
    R.put(Q.toro(0.95), 3.0, 0, 2.75);
    R.put(P.plant('maple', '#5d6a58', 1.3), 3.0, 0, -0.9);
    R.put(P.cat(false, '#efe6d6'), -1.9, 0, 1.9, -0.3);
    R.drop(P.lantern('paper', 0.75), -0.45, -0.6);
    R.drop(P.beams(3, 7, 2.9, '#6b4530'), -3.5, -3.4, -0.1);
    couple(R, 'japan');
    return R;
  },

  korea: () => {
    const R = new Room({
      wall: '#f4e8cd', floor: 'wood:#c99660', cap: '#7a4e34', base: '#8a8578', skirt: '#7a4e34', lip: '#9a6a44', h: 3.1,
      n: [{ u: 1.7, y: 0.3, w: 1.7, h: 2, it: P.win(1.7, 2, 'shoji', '#7a4e34', { name: 'باب الهانجي', note: 'ورق من لحا شجر التوت' }) }, { u: 4.6, y: 0.3, w: 1.9, h: 2, it: P.win(1.9, 2, 'shoji', '#7a4e34', { name: 'باب الهانجي' }) }],
      w: [{ u: 4.6, y: 0.9, w: 1.3, h: 1.3, it: P.win(1.3, 1.3, 'shoji', '#7a4e34', { name: 'شباك الهانجي' }) }],
    });
    R.hang('w', P.posts(7, 3.1, [0.05, 3.5, 5.7, 6.95], '#7a4e34', [2.55]), 0, 0);
    R.hang('n', P.posts(7, 3.1, [0.6, 2.8, 3.4, 5.8, 6.9], '#7a4e34', [2.55]), 0, 0);
    R.put(Q.foldingScreen(), -3.1, 0, -1.7, PI / 2);
    R.by('w', Q.chest('#8a3f2c', 1.05), 4.9, 0.45);
    R.put(P.vase('#f4f0e4', ['#f0b3bb', '#f6d3d6', '#e68f9c']), -3.05, 0.5, 1.4);
    R.put(P.rug('rug:berber:#eadbb4:#c9a877:#9ab08a', 2.7, 1.9, 'الحصيرة', ''), -0.6, 0, -0.5);
    R.put(P.table({ kind: 'low', w: 1, d: 0.65, h: 0.32, c: '#8a4a2e' }), -0.6, 0, -0.5);
    R.put(P.pourSet('matcha'), -0.6, 0.32, -0.5);
    for (const [x, z, c] of [[-1.6, -0.5, '#e8a79a'], [0.4, -0.5, '#a9cdaa'], [-0.6, 0.55, '#e8c97a']] as const) R.put(P.zabuton(`fab:floral:${c}:#fbf3e0:#8a5a4a`), x, 0, z);
    R.put(Q.onggi(4, 0.9), 2.65, 0, -2.75);
    R.put(P.plant('plum', '#6a7a70', 1.7), 3.05, 0, -0.75);
    R.put(Q.steppers(3, '#aaa596'), 1.3, 0, 3.05, 0);
    R.put(P.andon('#7a4e34'), 1.15, 0, -2.7);
    R.put(Q.roof(8.6, 3, 0.95, '#5d6468', { curl: 0.55, name: 'سقف الغيوا' }), 0.5, 3.1, -0.05, 0, R.north);
    R.put(Q.roof(8.6, 3, 0.95, '#5d6468', { curl: 0.55, name: 'سقف الغيوا' }), -0.05, 3.11, 0.5, PI / 2, R.west);
    R.drop(P.lantern('paper', 0.55), -0.6, -0.9);
    couple(R, 'korea');
    R.target.y = 1.5;
    return R;
  },

  turkey: () => {
    const R = new Room({
      wall: '#f3e6ca', floor: 'wood:#a86f43', cap: '#7d4e2d', base: '#7d4e2d', skirt: '#7d4e2d',
      n: [{ u: 1.6, y: 1.25, w: 0.9, h: 1.5, arch: true, niche: true, it: P.shelf(0.82, '#7d4e2d', 1, 3, false, 0.46) }, { u: 5.4, w: 1, h: 2.25, it: P.door(1, 2.25, '#7d4e2d') }],
      w: [1.1, 2.35, 3.6, 4.85].map((u) => ({ u, y: 1.02, w: 1, h: 1.6, it: P.win(1, 1.6, 'plain', '#7d4e2d', { name: 'شباك الجُمبة', note: 'بارز على الشارع من تلات نواحي' }) })),
    });
    const s = 'fab:stripe:#b5382f:#e09a6a:#7a2420', c = ['fab:floral:#b5382f:#f3d9a8:#2f5f7a', 'fab:diamond:#8f2c2a:#f0cf9a:#2f5f7a'];
    R.by('w', P.diwan(5.2, { h: 0.28, base: '#8a5632', baseTex: 'panel:#8a5632', seat: s, cush: c, n: 8, name: 'السدير' }), 3, 0.82);
    R.put(P.diwan(2.4, { h: 0.28, base: '#8a5632', baseTex: 'panel:#8a5632', seat: s, cush: c, n: 4, name: 'السدير' }), -1.1, 0, -3.05);
    R.hang('n', P.plates(3, ['plate:#2b5f9e', 'plate:#2f8a8c', 'plate:#b5382f'], 0.17), 3.35, 2);
    R.hang('n', P.shelf(1.1, '#7d4e2d', 2), 3.35, 1.25);
    centre(R, -0.5, -0.1, P.rug('rug:persian:#a8342c:#efd8aa:#27506e', 2.9, 2, 'سجادة أوشاك'), P.table({ kind: 'oct', r: 0.48, h: 0.44, c: '#6e3f26' }), 0.45, [P.pourSet('turk'), 0, 0]);
    R.put(P.plant('leafy', '#2b5f9e', 1.2), 0.75, 0, -2.95);
    R.drop(P.hanging(), 2.9, -2.9);
    R.put(P.pouf('fab:floral:#b5382f:#f3d9a8:#2f5f7a'), 0.8, 0, -0.9);
    R.put(Q.chest('#6e3f26', 1), 3, 0, -1, -PI / 2);
    R.put(P.cat(false, '#b9a48c'), 0.4, 0, 2.2, -0.4);
    R.drop(P.coffer(3.9), -1.55, -1.55, 0.02);
    R.drop(P.lantern('brass', 0.6), -0.5, -0.9);
    couple(R, 'turkey');
    return R;
  },

  italy: () => {
    const R = new Room({
      wall: '#d8be8c', tex: 'stone:#dcc394', uv: 0.55, floor: 'terra:#c9704a:#914a2f', cap: '#8a5a36', base: '#a8875a',
      n: [{ u: 4.6, y: 1.15, w: 1.35, h: 1.35, arch: true, it: P.win(1.35, 1.35, 'shutter', '#8a5a36', { leaf: '#6f9460', arch: true }) }],
      w: [{ u: 5.4, w: 1, h: 2.2, arch: true, it: P.door(1, 2.2, '#8a5a36', { arch: true }) }],
    });
    R.by('w', P.fireplace(1.6, 2.1, '#cdb483'), 2.1, 0.4).root.position.x = -3.48;
    R.hang('w', P.potRack(1.5), 3.75, 2.35);
    R.hang('w', P.shelf(1, '#8a5a36', 3), 3.9, 1.35);
    R.by('n', P.counter(2.1, 'talavera:#d9a24a:#7f9460:#f4e8cc', '#8a5a36', '#a8703f'), 1.55, 0.6);
    R.hang('n', P.shelf(1.9, '#8a5a36', 1, 2, true, 0.5), 1.5, 1.75);
    R.put(P.table({ kind: 'rect', w: 1.9, d: 0.95, h: 0.74, c: '#9a643b', cloth: 'fab:check:#f6e9d0:#d98a8a' }), 0.15, 0, 0.1);
    R.put(P.fruit(), -0.35, 0.755, 0.1);
    R.put(P.vase('#d9a24a', ['#b58ac4', '#8f6fb0', '#f5efe0']), 0.25, 0.755, 0.05);
    R.put(P.pourSet('tea'), 0.75, 0.745, 0.15);
    R.put(Q.chair('#9a643b', 'fab:check:#f3e6c6:#d9a24a'), -0.3, 0, -0.75, 0);
    R.put(Q.chair('#9a643b', 'fab:check:#f3e6c6:#d9a24a'), 0.6, 0, -0.75, 0);
    R.put(Q.chair('#9a643b', 'fab:check:#f3e6c6:#d9a24a'), -1.2, 0, 0.1, PI / 2);
    R.by('n', P.diwan(1.2, { h: 0.26, arms: '#9a643b', seat: 'fab:floral:#e9d3a4:#b5704a:#7f9460', cush: ['fab:floral:#e9d3a4:#b5704a:#7f9460'], n: 2, name: 'الكرسي الكبير' }), 4.7, 0.82);
    R.hang('n', P.ristra(), 3.15, 2.9);
    R.put(P.plant('olive', '#c9704a', 1.3), 3, 0, -2.6);
    R.put(P.plant('leafy', '#c9704a', 1), -3, 0, 2.95);
    R.put(P.cat(false), 0.15, 0, 2.3, -0.4);
    R.drop(P.beams(5, 3.6, 3, '#7d5232', true), -3.5, -3.4, -0.1);
    R.drop(P.lantern('copper', 0.9), 0.15, -0.6);
    couple(R, 'italy');
    return R;
  },

  india: () => {
    const R = new Room({
      wall: '#e0b678', tex: 'carve:#e2b97c', uv: 0.42, floor: 'flag:#e6c48c:#b58a52', cap: '#c9975a', base: '#b5854a',
      n: [{ u: 2, y: 0.95, w: 1.1, h: 1.8, arch: true, it: P.win(1.1, 1.8, 'lattice', '#a8733c', { name: 'الجالي', note: 'شباك حجر مخرّم بيدخّل نسمة' }) }, { u: 5, w: 1.25, h: 2.5, arch: true, it: P.door(1.25, 2.5, '#8a5632', { arch: true, studs: true, open: 1, frame: '#c9975a' }) }],
      w: [{ u: 1.3, y: 1, w: 0.75, h: 1.6, arch: true, niche: true, it: P.shelf(0.66, '#a8733c', 2, 3, false, 0.48) }, { u: 2.8, y: 1, w: 1, h: 1.8, arch: true, it: P.win(1, 1.8, 'lattice', '#a8733c', { name: 'الجالي' }) }, { u: 4.3, y: 1, w: 0.75, h: 1.6, arch: true, niche: true, it: P.shelf(0.66, '#a8733c', 5, 3, false, 0.48) }],
    });
    R.by('w', P.diwan(2.9, { h: 0.27, arms: '#8a5632', seat: 'fab:floral:#d98a3c:#f6dca0:#8c2f3a', cush: ['fab:diamond:#2f5f94:#f0cf8a:#f6ecd4', 'fab:floral:#e0973c:#f6e3b0:#8c2f3a', 'fab:sadu:#8c2f3a:#f0cf8a:#2f5f94'], n: 5, name: 'الديوان' }), 2.8, 0.82);
    R.drop(P.jhoola('fab:floral:#8c2f3a:#f0cf8a:#2f7f7c'), 0.35, -1.95, -2.48);
    centre(R, -0.9, 0.35, P.rug('rug:persian:#9c3038:#f0d6a0:#1f6a6c', 2.6, 1.8, 'الدُرّي'), P.table({ kind: 'oct', r: 0.46, h: 0.36, c: '#8a5632' }), 0.37, [P.pourSet('tea'), 0, 0]);
    R.hang('w', Q.curtains(1.2, 2.1, '#e9a94a', '#a8733c'), 2.8, 2.95, 0);
    R.put(P.pouf('fab:diamond:#d9533f:#f6dca0:#2f7f7c', 0.32, 0.3), 0.6, 0, 1.15);
    R.put(P.plant('bush', '#c98a3c', 1.2), 3, 0, -2.7);
    R.put(P.jar('#c98a3c', 0.9, 'الماتكا', 'جرّة بتبرّد المية'), 3, 0, -2);
    R.put(Q.chest('#8a5632', 0.95), 3, 0, -1.05, -PI / 2);
    R.put(P.cat(true), 0.2, 0, 2.4, -0.3);
    R.drop(P.lantern('fanous', 0.9, '#c9973c'), -1.3, -0.9);
    R.drop(P.lantern('fanous', 0.5, '#c9973c'), -2.7, 0.9);
    R.drop(P.beams(2, 3.9, 1.6, '#8a5632'), -3.5, -2.9, -0.1);
    couple(R, 'india');
    return R;
  },

  mexico: () => {
    const R = new Room({
      wall: '#d98a5a', tex: 'mud:#dc8d5c', floor: 'terra:#c8643f:#8f412a', cap: '#a8583a', base: '#9c4f32',
      n: [{ u: 2.9, y: 1.45, w: 0.95, h: 0.95, it: P.win(0.95, 0.95, 'shutter', '#7d4a2c', { leaf: '#a8703f' }) }, { u: 5.1, w: 1.3, h: 2.5, arch: true, it: P.door(1.3, 2.5, '#3f6fa8', { arch: true, open: 1, frame: '#c9704a' }) }],
      w: [{ u: 5.3, y: 1.25, w: 0.8, h: 1, arch: true, niche: true, it: P.shelf(0.7, '#8a5632', 2, 2, false, 0.46) }],
    });
    R.by('w', P.counter(3.1, 'talavera', '#c9704a', '#d98a5a'), 2, 0.6);
    R.hang('w', P.potRack(1.7), 2, 2.35);
    R.hang('w', P.shelf(1.7, '#7d4a2c', 2), 2, 1.65);
    R.by('n', P.counter(1.5, 'talavera', '#c9704a', '#d98a5a', false), 1.55, 0.6);
    R.hang('n', P.ristra(), 1.85, 2.95);
    R.hang('n', P.ristra(), 3.85, 2.95);
    R.hang('n', P.bougain(1.9, 1.4), 5.35, 3.2);
    R.put(P.rug('rug:serape:#c8402f:#f6e3b8:#2f6a8c', 2.9, 1.8, 'السيرابي'), -0.3, 0, 0.35);
    R.put(P.table({ kind: 'rect', w: 1.7, d: 0.9, h: 0.72, c: '#8a4f30', cloth: 'rug:serape:#d9533f:#f6e3b8:#2f7f7c' }), -0.3, 0, 0.35);
    R.put(P.fruit(), -0.7, 0.735, 0.35);
    R.put(P.vase('#3f6fa8', ['#e0503f', '#f2b040', '#e86fa0']), 0.05, 0.735, 0.35);
    R.put(Q.chair('#8a4f30', 'rug:serape:#d9533f:#f6e3b8:#2f7f7c'), -0.75, 0, -0.45, 0);
    R.put(Q.chair('#8a4f30', 'rug:serape:#d9533f:#f6e3b8:#2f7f7c'), 0.2, 0, -0.45, 0);
    R.put(P.rocker('#8a4f30'), 2.85, 0, -0.6, -PI / 2 + 0.3);
    R.put(P.plant('cactus', '#3f6fa8', 1.35), 3, 0, -2.75);
    R.put(P.plant('agave', '#c9704a', 1.15), -3, 0, 2.7);
    R.put(P.plant('cactus', '#c9704a', 0.9), 1.0, 0, -3.1);
    R.put(P.cat(false), -0.1, 0, 2.5, -0.4);
    R.drop(P.beams(5, 3.8, 3, '#6e4028'), -3.5, -3.4, -0.1);
    R.drop(P.lantern('copper', 0.9), -0.3, -0.5);
    couple(R, 'mexico', [1.9, 1.9], [2.65, 0.95]);
    return R;
  },
};

/* ------------------------------------------------------------------ the guide's own two rooms */
export type GuideRoom = Room & { spots: Record<string, { at: V3; dist: number }>; kit: Record<string, Item> };

export function hisRoom(look: Look = guideM): GuideRoom {
  const window_ = P.win(1.5, 1.45, 'plain', '#9a6a44', { name: 'الشباك' });
  const R = new Room({
    wall: '#e3cdb8', wWall: '#d9c6c4', floor: 'wood:#c08a58', cap: '#a8765a', base: '#8f5f3e', skirt: '#f0dfc6',
    w: [{ u: 3.2, y: 1.15, w: 1.5, h: 1.45, it: window_ }],
  }) as GuideRoom;
  const cur = R.hang('w', Q.curtains(1.55, 1.95, '#f5e3bb'), 3.2, 2.85, 0);
  const bed = R.put(Q.bed(1.7, 2.3), 0.55, 0, -2.25);
  const ns = R.put(Q.nightstand(), -0.85, 0, -3.15);
  const lamp = R.put(Q.tableLamp(), -0.88, 0.65, -3.15);
  const alarm = R.put(Q.alarm(), -0.68, 0.65, -2.98, 0.2);
  const clock = R.hang('n', Q.clock(), 2.65, 2.45);
  const pic = R.hang('n', P.picture(0), 1.15, 2.0);
  R.put(P.plant('leafy', '#cf9a58', 1.4), -2.0, 0, -2.95);
  const shelf = R.by('n', Q.bookshelf('#a06a3e', 1.3, 2.2, 5), 5.6, 0.4);
  const desk = R.by('w', Q.desk('#a8703f', 1.7), 5.5, 0.72);
  const lap = R.put(Q.laptop(), -3.12, 0.78, 1.85, PI / 2);
  R.put(Q.books('كتب الشغل', 0, 3), -3.3, 0.78, 1.25, PI / 2);
  R.put(Q.openBook('الكشكول'), -2.98, 0.78, 2.45, PI / 2 + 0.2);
  R.put(Q.pens(), -3.3, 0.78, 2.3);
  R.put(Q.chair('#8d4f34', 'fab:cross:#b5524f:#dd9a90'), -2.25, 0, 2, -PI / 2);
  R.hang('w', P.shelf(1.1, '#a8703f', 3), 5.6, 2.15);
  const notes = R.hang('w', Q.notes(), 4.75, 1.72);
  const rug = R.put(P.rug('rug:persian:#e0936c:#f6e6c8:#d9b07a', 2.3, 1.5, 'السجادة'), -0.9, 0, 0.9);
  R.put(P.rug('rug:berber:#f0d2a8:#dd9168:#c9774f', 1.7, 1.1, 'السجادة'), 2.45, 0, -0.55, 0);
  const slippers = R.put(P.slippers(), 2.35, 0.02, -1.1, PI / 2);
  const me = R.person('المرشد', look, 1.28, -1.35, { seat: 0.62, eyes: true, ry: PI / 2 - 0.5, greet: () => {
    me.pose('heart', 2.4);
    return 'تصبح على خير';
  } });
  void slippers;
  R.kit = { window_, cur, bed, ns, lamp, alarm, clock, pic, shelf, desk, lap, notes, rug };
  R.spots = {
    day: { at: [-1.6, 1.6, -1.2], dist: 12 },
    body: { at: [0.2, 1.1, -1.2], dist: 14 },
    tasks: { at: [-2.6, 1.2, 1.9], dist: 8.5 },
    know: { at: [2.1, 1.3, -2.9], dist: 9 },
  };
  return R;
}

export function herRoom(look: Look = guideF): GuideRoom {
  const window_ = P.win(1.7, 1.55, 'plain', '#f3e6cc', { name: 'الشباك', note: 'باصص على الجنينة' });
  const R = new Room({
    wall: '#f2d9bd', wWall: '#cfdcd2', floor: 'wood:#c9905c', cap: '#b98a60', base: '#95633f', skirt: '#f6ead2',
    n: [{ u: 3.1, y: 1.2, w: 1.7, h: 1.55, it: window_ }],
  }) as GuideRoom;
  const cur = R.hang('n', Q.curtains(1.75, 1.95, '#ef9f74', '#9a6a44'), 3.1, 2.95, 0);
  const shelf = R.by('w', Q.bookshelf('#9a6a40', 1.5, 1.75, 4, false), 1.75, 0.42);
  R.put(P.plant('agave', '#c9724a', 1.3), -3.1, 1.81, -1.75);
  const desk = R.by('n', Q.desk('#a8703f', 2), 3.1, 0.72);
  const dl = R.put(Q.deskLamp(), -1.0, 0.78, -3.2, -0.5);
  R.put(Q.openBook('الكشكول'), -0.75, 0.78, -2.95, 0.15);
  R.put(Q.pens(), -0.3, 0.78, -3.3);
  const lap = R.put(Q.laptop(), 0.12, 0.78, -3.1, 0);
  R.put(Q.books('دفتر القضاء', 3, 1, true), 0.62, 0.78, -2.98, -0.3);
  R.put(Q.chair('#8d5c37', 'fab:cross:#b5566a:#e6a0a4'), -0.35, 0, -2.15, PI);
  const cab = R.by('n', Q.cabinet('#7fab9c', 1.35), 5.5, 0.62);
  const ket = R.put(Q.kettle(), 1.75, 0.87, -3.2, PI);
  const mugs = R.put(Q.mug('#8fb6dd', 1.5, 'المج الكبير'), 2.35, 0.87, -3.2);
  R.put(Q.mug('#d9a53c', 0.85, 'فنجان أصفر'), 1.9, 0.87, -2.9);
  R.put(Q.mug('#c9603f', 0.85, 'فنجان برتقالي'), 2.35, 0.87, -2.86);
  R.hang('n', P.shelf(1.25, '#9a6a40', 1), 5.55, 2.1);
  const fam = R.hang('n', P.picture(1, 0.5, 0.42), 1.35, 2.25);
  const mat = R.put(P.rug('rug:prayer:#2f7f76:#f0d9ae:#256a64', 2.0, 1.25, 'سجادة الصلاة'), -2.45, 0, 1.55, -PI / 2);
  const quran = R.put(Q.openBook('المصحف على الرحل', true), -1.65, 0, 0.05, PI / 4);
  R.put(P.roundRug('roundrug', 1.05), 0.55, 0, 0.35);
  const mis = R.put(Q.misbaha(), 0.95, 0.03, 0.95);
  R.put(P.cat(true), 2.35, 0, 1.75, -0.4);
  const pf = R.put(P.pouf('fab:diamond:#f3e4c6:#dd9a6a:#8fb0a4', 0.5, 0.44, 'البوف الكبير'), -0.45, 0, -0.35);
  void pf;
  const me = R.person('المرشدة', look, -0.38, -0.28, { seat: 0.46, eyes: true, greet: () => {
    me.pose('heart', 2.4);
    return 'راحتك عبادة';
  } });
  const rose = R.put(Q.rose(), 0.55, 1.15, 0.15);
  // lantern string on the left wall
  const pts: V3[] = [[0, 0, 0], [1.9, -0.32, 0], [3.9, -0.1, 0]];
  R.hang('w', Q.rope(pts.map(([x, y, z]) => [-x, y, z] as V3)), 2.95, 3.2, 0.14);
  const ls = [[3.35, 3.08], [4.5, 2.9], [5.6, 2.9]].map(([u, y]) => R.hang('w', Q.stringLantern(0.14), u, y, 0.16));
  R.put(P.diwan(1.6, { h: 0.24, base: '#b5522f', seat: 'fab:diamond:#b5522f:#f3e0b8:#d9a53c', cush: ['fab:diamond:#b5522f:#f3e0b8:#d9a53c'], n: 2, name: 'الشلتة' }), 3.02, 0, -0.55, -PI / 2);
  R.kit = { window_, cur, shelf, desk, dl, lap, cab, ket, mugs, fam, mat, quran, mis, rose, l0: ls[0], l1: ls[1], l2: ls[2] };
  R.spots = {
    worship: { at: [-0.4, 1, 0.1], dist: 14.5 },
    heart: { at: [0.2, 1, -0.1], dist: 7.5 },
    family: { at: [1.9, 1.4, -2.9], dist: 9 },
  };
  return R;
}

export const buildRoom = (id: string) => builders[id]();
