import { useState } from 'react';
import { clsx } from 'clsx';
import { RotateCcw } from 'lucide-react';
import { engine } from '../three/engine';
import { set, useApp } from '../store';
import { countries } from '../data/countries';
import type { Look } from '../data/countries';
import { Btn, H, Portrait, Swatches } from './Bits';

const headsM: [Look['head'], string, Partial<Look>][] = [
  ['shemagh', 'شماغ', { headC: '#c03a3f', headPat: 'check' }],
  ['turban', 'عمّة', { headC: '#fbf8f0', headPat: 'plain' }],
  ['fez', 'طربوش', { headC: '#8f2a3a', headPat: 'plain' }],
  ['taqiya', 'طاقية', { headC: '#f7efdf', headPat: 'lace' }],
  ['shemagh', 'غترة', { headC: '#fbf7ee', headPat: 'plain' }],
  ['none', 'من غير', { headPat: 'plain' }],
  ['gat', 'غات', { headC: '#35302e', headPat: 'plain' }],
  ['sidara', 'عرقجين', { headC: '#e3d0a6', headPat: 'lace' }],
];
const headsF: [NonNullable<Look['headPat']>, string, Look['extra'] | undefined][] = [
  ['plain', 'سادة', undefined],
  ['floral', 'مشجّرة', undefined],
  ['gold', 'منقّطة دهبي', 'coins'],
  ['big', 'ورد كبير', undefined],
  ['plain', 'بفيونكة', 'bow'],
  ['plain', 'بورد', 'flowers'],
];
const cols: [string, string][] = [
  ['#fbf7ee', 'أبيض'], ['#e9dabb', 'بيج'], ['#c4724b', 'طوبي'], ['#b93633', 'أحمر'], ['#842738', 'نبيتي'], ['#dda7ad', 'وردي'], ['#e5b84c', 'خردلي'], ['#33805b', 'أخضر'], ['#9fb894', 'زيتي فاتح'], ['#3f6fa8', 'أزرق'], ['#2f4a70', 'كحلي'], ['#45403d', 'أسود'],
];
const skins: [string, string][] = [['#f4cfae', 'فاتح'], ['#e6b084', 'قمحي فاتح'], ['#d9a06f', 'قمحي'], ['#b47a50', 'أسمر'], ['#8d5c3e', 'أسمر غامق']];
const hairs: [string, string][] = [['#2e2420', 'أسود'], ['#744b2c', 'بني'], ['#b98a4a', 'أشقر'], ['#8f8983', 'شايب']];
const beards: [NonNullable<Look['beard']>, boolean, string][] = [['full', true, 'دقن كاملة'], ['none', true, 'شنب بس'], ['goatee', true, 'سكسوكة'], ['stubble', false, 'خفيفة'], ['none', false, 'من غير']];
const overs: [NonNullable<Look['over']>['k'] | 'x', string][] = [['x', 'من غير'], ['vest', 'صدرية'], ['jacket', 'سترة'], ['coat', 'عباية'], ['cape', 'توب']];

function Tile({ on, look, label, onClick, kind = 'head' }: { on: boolean; look: Look; label: string; onClick: () => void; kind?: 'head' | 'full' }) {
  return (
    <button type="button" onClick={onClick} aria-pressed={on} className={clsx('wob flex flex-col items-center gap-1 border-[2.5px] p-1.5 pb-2 transition duration-150 active:scale-95', on ? 'border-leaf bg-[#f8e6a4]' : 'border-edge bg-card hover:border-bark')}>
      {kind === 'head' ? <Portrait look={look} kind="head" className="aspect-square w-full rounded-full border-2 border-[#8d979c] bg-[#dfe6df]" /> : <Portrait look={look} kind="full" className="aspect-[3/5] w-full" />}
      <span className="text-[14px] leading-5 font-semibold text-ink">{label}</span>
    </button>
  );
}

export function Dress() {
  const { people, active, mode, seen } = useApp();
  void seen;
  const [part, setPart] = useState<'face' | 'wear'>('wear');
  const p = people[active] ?? people[0];
  if (!p) return null;
  const l = p.look;
  const i = Math.min(active, people.length - 1);
  const up = (q: Partial<Look>) => engine().setLook(i, { ...l, ...q });
  const man = l.g === 'm';
  const tint = (c: string): Partial<Look> => ({ c, c2: l.robe === 'thobe' || l.robe === 'dress' ? undefined : l.c2 });
  const setOver = (k: (typeof overs)[number][0]) => up({ over: k === 'x' ? undefined : { k, c: l.over?.c ?? (man ? '#3d3835' : '#45403d'), trim: l.over?.trim ?? '#d2a24a' } });

  return (
    <div className="flex flex-col gap-[14px]">
      <div className="flex items-center justify-between gap-2">
        <h2 className="font-ruqaa text-[32px] leading-[44px] text-ink">{man ? 'لبّس المرشد' : 'لبّسي المرشدة'}</h2>
        <button type="button" onClick={() => engine().resetLook(i)} aria-label="رجّع اللبس الأصلي" title="رجّع اللبس الأصلي" className="wob-s grid h-11 w-11 place-items-center text-clay hover:bg-[#f3e3c3]">
          <RotateCcw size={20} strokeWidth={2} />
        </button>
      </div>
      {people.length > 1 && (
        <div className="grid grid-cols-2 gap-2">
          {people.map((q, n) => (
            <Btn key={n} onClick={() => engine().focusPerson(n)} pressed={n === i} className={clsx(n === i && '!border-leaf !bg-[#dcebd6]')}>
              {q.look.g === 'm' ? 'المرشد' : 'المرشدة'}
            </Btn>
          ))}
        </div>
      )}
      <div className="grid grid-cols-2" role="tablist">
        {([['face', man ? 'شكله' : 'شكلها'], ['wear', man ? 'لبسه' : 'لبسها']] as const).map(([k, n]) => (
          <button key={k} type="button" role="tab" aria-selected={part === k} onClick={() => setPart(k)} className={clsx('min-h-11 border-b-[4px] font-ruqaa text-[22px] leading-9 transition-colors', part === k ? 'border-leaf text-ink' : 'border-edge/70 text-[#7c6c5c] hover:text-ink')}>
            {n}
          </button>
        ))}
      </div>

      {part === 'face' ? (
        <>
          <H>لون البشرة</H>
          <Swatches name="لون البشرة" list={skins} value={l.skin} onPick={(skin) => up({ skin })} />
          {man && (
            <>
              <H>الدقن والشنب</H>
              <div className="grid grid-cols-3 gap-2">
                {beards.map(([b, s, n]) => (
                  <Tile key={n} on={(l.beard ?? 'none') === b && !!l.stache === s} look={{ ...l, beard: b, stache: s, head: 'none', headC: l.hair ?? '#2e2420' }} label={n} onClick={() => up({ beard: b, stache: s })} />
                ))}
              </div>
              <H>لون الشعر</H>
              <Swatches name="لون الشعر" list={hairs} value={l.beardC ?? l.hair ?? ''} onPick={(c) => up({ hair: c, beardC: c })} />
            </>
          )}
        </>
      ) : (
        <>
          <H>{man ? 'على الراس' : 'الطرحة'}</H>
          <div className="grid grid-cols-3 gap-2">
            {man
              ? headsM.map(([h, n, q]) => <Tile key={n} on={l.head === h && (h !== 'shemagh' || (l.headPat === 'check') === (q.headPat === 'check'))} look={{ ...l, head: h, ...q }} label={n} onClick={() => up({ head: h, ...q })} />)
              : headsF.map(([h, n, x]) => <Tile key={n} on={(l.headPat ?? 'plain') === h && (x ? l.extra === x : !['coins', 'bow', 'flowers'].includes(l.extra ?? ''))} look={{ ...l, headPat: h, extra: x }} label={n} onClick={() => up({ headPat: h, extra: x })} />)}
          </div>
          {l.head !== 'none' && (
            <>
              <H>لونها</H>
              <Swatches name="لون غطاء الراس" list={cols} value={l.headC} onPick={(headC) => up({ headC })} />
            </>
          )}
          <H>لون الهدوم</H>
          <Swatches name="لون الهدوم" list={cols} value={l.c} onPick={(c) => up(tint(c))} />
          {!(mode === 'guide') && (
            <>
              <H>فوق الهدوم</H>
              <div className="flex flex-wrap gap-2">
                {overs.filter(([k]) => (man ? k !== 'cape' : k !== 'jacket')).map(([k, n]) => (
                  <Btn key={k} onClick={() => setOver(k)} pressed={(l.over?.k ?? 'x') === k} className={clsx('!px-3.5', (l.over?.k ?? 'x') === k && '!border-leaf !bg-[#f8e6a4]')}>
                    {n}
                  </Btn>
                ))}
              </div>
              {l.over && <Swatches name="لون القطعة اللي فوق" list={cols} value={l.over.c} onPick={(c) => up({ over: { ...l.over!, c } })} />}
            </>
          )}
          <H>جرّب لبس بلد</H>
          <div className="grid grid-cols-3 gap-2">
            {countries.map((c) => {
              const q = man ? c.m : c.f;
              return <Tile key={c.id} kind="full" on={JSON.stringify(q) === JSON.stringify(l)} look={q} label={c.name} onClick={() => up({ ...blank, ...q })} />;
            })}
          </div>
        </>
      )}
      <div className="sticky -bottom-6 -mx-1 -mb-6 bg-gradient-to-t from-page via-page via-75% to-transparent px-1 pt-5 pb-5">
        <Btn
          kind="ink"
          className="!min-h-13 w-full !text-[19px]"
          onClick={() => {
            engine().party(i);
            set({ tab: mode === 'guide' ? (man ? 'body' : 'worship') : 'people', open: innerWidth >= 768 });
          }}
        >
          تمام كده
        </Btn>
      </div>
    </div>
  );
}
/** keys that must be cleared when a whole outfit is swapped */
const blank: Partial<Look> = { beardC: undefined, headPat: undefined, under: undefined, c2: undefined, emb: undefined, over: undefined, sash: undefined, obi: undefined, shawl: undefined, drape: undefined, hood: undefined, extra: undefined };
