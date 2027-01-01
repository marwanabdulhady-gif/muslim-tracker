import { useEffect, useRef, useState } from 'react';
import type { CSSProperties, ReactNode } from 'react';
import { clsx } from 'clsx';
import { Check, ChevronDown, ChevronLeft, ChevronRight, ChevronUp, DoorOpen, House, Layers, Leaf, Shirt } from 'lucide-react';
import { engine } from '../three/engine';
import { set, useApp } from '../store';
import { byId, countries } from '../data/countries';
import { tabs as guideTabs } from '../data/guide';
import type { Card } from '../data/guide';
import { Btn, H, Portrait } from './Bits';
import { Dress } from './Dress';

type T = { id: string; label: string; color: string };
const placeTabs: Record<string, T[]> = {
  world: [{ id: 'place', label: 'البيوت', color: '#f2c65c' }, { id: 'people', label: 'الأزياء', color: '#f2b6cb' }],
  house: [{ id: 'place', label: 'البيت', color: '#f2c65c' }, { id: 'things', label: 'كل حاجة هنا', color: '#9fd0b8' }, { id: 'people', label: 'الناس', color: '#f2b6cb' }, { id: 'dress', label: 'لبّسني', color: '#a9cdec' }],
};
placeTabs.room = [{ id: 'place', label: 'الأوضة', color: '#f2c65c' }, ...placeTabs.house.slice(1)];

const tone: Record<Card['tone'], string> = {
  blue: 'bg-[#d8e6f2] border-[#96b4d6]',
  peach: 'bg-[#fbe2d2] border-[#e6ad90]',
  green: 'bg-[#dfebd6] border-[#a3c398]',
  lilac: 'bg-[#eae1ef] border-[#c4b1d6]',
  sand: 'bg-[#f8eac2] border-[#dcc07a]',
};

const step = (d: number) => {
  const { country, mode } = useApp.getState();
  const i = (countries.findIndex((c) => c.id === country) + d + countries.length) % countries.length;
  mode === 'room' ? engine().goRoom(countries[i].id) : engine().goHouse(countries[i].id);
};

function World({ people }: { people: boolean }) {
  const thumbs = useApp((s) => s.thumbs);
  const [who, setWho] = useState<'m' | 'f'>('f');
  const group = (arab: boolean) => (
    <section className="flex flex-col gap-2">
      <h3 className={clsx('font-ruqaa text-[24px] leading-[30px]', arab ? 'text-clay' : 'text-[#37594a]')}>{arab ? 'الوطن العربي' : 'حول العالم'}</h3>
      <div className="grid grid-cols-3 gap-2">
        {countries.filter((c) => c.arab === arab).map((c) => (
          <button key={c.id} type="button" onClick={() => { if (people) set({ tab: 'people' }); engine().goHouse(c.id); if (people) set({ tab: 'people' }); if (innerWidth < 768) set({ open: false }); }} className={clsx('wob group flex flex-col items-center border-2 bg-card p-1 pb-1.5 transition duration-150 hover:bg-white active:scale-95', arab ? 'border-[#dcc6a6] hover:border-clay' : 'border-[#b4cdbd] hover:border-leaf')}>
            {people ? <Portrait look={who === 'm' ? c.m : c.f} kind="full" className="aspect-[3/5] w-full" /> : (
              <span className="relative block aspect-square w-full">{thumbs[c.id] ? <img src={thumbs[c.id]} alt="" draggable={false} className="absolute inset-0 h-full w-full object-contain transition-transform duration-200 group-hover:scale-105" /> : <span className="hatch absolute inset-1 rounded-xl bg-[#efe6cf]" />}</span>
            )}
            <span className="text-[15px] leading-6 font-bold text-ink">{c.name}</span>
          </button>
        ))}
      </div>
    </section>
  );
  return (
    <div className="flex flex-col gap-4">
      <div>
        <h2 className="font-ruqaa text-[30px] leading-[42px] text-ink">{people ? 'الشخصيات والأزياء' : 'كل البيوت حول العالم'}</h2>
        <p className="text-[15px] leading-[28px]">{people ? '30 شخصية بلبس بلدها. اختار حد تروح بيته.' : '15 بيت تقليدي على صفحة واحدة. اختار واحد وادخله.'}</p>
      </div>
      {people && (
        <div className="grid grid-cols-2 gap-2">
          {([['f', 'سيدات'], ['m', 'رجال']] as const).map(([k, n]) => <Btn key={k} onClick={() => setWho(k)} pressed={who === k} className={clsx(who === k && '!border-leaf !bg-[#dcebd6]')}>{n}</Btn>)}
        </div>
      )}
      {group(true)}
      {group(false)}
    </div>
  );
}

function Place() {
  const { country, mode, exploded, storeys, names, seen } = useApp();
  const c = byId(country);
  return (
    <div className="flex flex-col gap-[14px]">
      <div>
        <h2 className={clsx('font-ruqaa text-[40px] leading-[56px]', c.arab ? 'text-clay' : 'text-[#37594a]')}>{c.name}</h2>
        <p className="mt-2.5 inline-block rounded-md px-1.5 text-[17px] leading-7 font-semibold text-ink marker" style={{ '--m': c.arab ? '#f6d9c4' : '#cfe4d6' } as CSSProperties}>{c.house}</p>
      </div>
      <p className="text-[17px] leading-[30px]">{c.fact}</p>
      {mode === 'house' ? (
        <Btn kind="ink" className="!min-h-13 w-full !text-[18px]" onClick={() => engine().goRoom(country)}><DoorOpen size={21} />ادخل الأوضة</Btn>
      ) : (
        <Btn kind="ink" className="!min-h-13 w-full !text-[18px]" onClick={() => engine().goHouse(country)}><House size={21} />اطلع على البيت كله</Btn>
      )}
      {mode === 'house' && storeys > 1 && <Btn onClick={() => engine().explode()} pressed={exploded}><Layers size={19} />{exploded ? 'رجّع الأدوار مكانها' : 'افتح الأدوار وبصّ جوّه'}</Btn>}
      <button type="button" onClick={() => set({ tab: 'things' })} className="wob flex items-center gap-3 border-2 border-[#a3c398] bg-[#dfebd6] px-4 py-3 text-start transition hover:bg-[#e8f2e0]">
        <span className="min-w-8 text-center text-[32px] leading-9 font-bold text-leaf">{seen.length}</span>
        <span className="text-[15px] leading-6">حاجة لمستها، من أصل {names.length}.<br />دوس على اللي يعجبك وشوف هيعمل إيه.</span>
      </button>
      <div className="grid grid-cols-2 gap-2 pt-1">
        <Btn onClick={() => step(-1)}><ChevronRight size={19} />اللي قبله</Btn>
        <Btn onClick={() => step(1)}>اللي بعده<ChevronLeft size={19} /></Btn>
      </div>
    </div>
  );
}

function Things() {
  const { names, seen } = useApp();
  return (
    <div className="flex flex-col gap-3">
      <div>
        <h2 className="font-ruqaa text-[30px] leading-[42px] text-ink">كل حاجة هنا بتتحرّك</h2>
        <p className="text-[15px] leading-7">لمست {seen.length} من {names.length}. دوس عليها في المشهد أو من هنا.</p>
      </div>
      <ul className="flex flex-wrap gap-2">
        {names.map((n) => {
          const on = seen.includes(n);
          return (
            <li key={n}>
              <button type="button" onClick={() => engine().poke(n)} className={clsx('wob-s inline-flex min-h-11 items-center gap-1.5 border-2 px-3 text-[15px] font-semibold transition duration-150 active:scale-95', on ? 'border-[#a3c398] bg-[#dfebd6] text-leaf' : 'border-edge bg-card hover:border-bark')}>
                {on && <Check size={16} strokeWidth={3} />}
                {n}
              </button>
            </li>
          );
        })}
      </ul>
    </div>
  );
}

function People() {
  const { people, mode, country } = useApp();
  return (
    <div className="flex flex-col gap-3">
      <h2 className="font-ruqaa text-[30px] leading-[42px] text-ink">{mode === 'guide' ? 'المرشد' : `أهل البيت في ${byId(country).name}`}</h2>
      {people.map((p, i) => (
        <article key={i} className="wob flex items-center gap-3 border-2 border-[#dcc6a6] bg-card p-3">
          <Portrait look={p.look} kind="full" className="h-40 w-24 shrink-0" />
          <div className="flex min-w-0 flex-1 flex-col gap-2">
            <p className="text-[16px] leading-6 font-bold text-ink">{p.name}</p>
            <Btn onClick={() => engine().greet(i)}>سلّم عليّا</Btn>
            <Btn onClick={() => { engine().focusPerson(i); set({ tab: 'dress' }); }}><Shirt size={18} />{p.look.g === 'm' ? 'لبّسه' : 'لبّسها'}</Btn>
          </div>
        </article>
      ))}
      {mode === 'room' && <p className="text-[15px] leading-7">دوس على الأرض واللي اخترته منهم هيمشي لحد عندك.</p>}
    </div>
  );
}

function Guide({ light, setLight }: { light: boolean; setLight: (b: boolean) => void }) {
  const id = useApp((s) => s.tab);
  const t = guideTabs.find((q) => q.id === id) ?? guideTabs[1];
  const [at, setAt] = useState(0);
  const timer = useRef(0);
  useEffect(() => setAt(0), [id]);
  const list = light && t.lighter ? t.cards.slice(0, 1) : t.cards;
  return (
    <div className="flex flex-col gap-[14px]">
      <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
        <h2 className="font-ruqaa text-[36px] leading-[52px] text-ink">{t.title}</h2>
        <span className="rounded-md px-1.5 text-[15px] leading-7 font-semibold text-ink marker" style={{ '--m': t.color + '99' } as CSSProperties}>{t.badge}</span>
      </div>
      {light && t.lighter && <p className="flex items-center gap-2 text-[15px] leading-7 text-leaf"><Leaf size={17} />مخفّف النهارده: حاجة واحدة تكفي.</p>}
      {list.map((c) => {
        const relax = c.text.startsWith('تخفيف');
        return (
          <button
            key={c.text}
            type="button"
            aria-pressed={relax ? light : undefined}
            onClick={() => {
              if (relax) return setLight(!light);
              c.run((n) => {
                setAt(n);
                clearTimeout(timer.current);
                timer.current = window.setTimeout(() => setAt(0), 6000);
              });
            }}
            className={clsx('wob hatch flex min-h-[76px] items-center gap-3.5 border-[2.5px] px-4 py-3 text-start transition duration-150 hover:-translate-y-0.5 active:scale-[.98]', tone[c.tone])}
          >
            <c.icon size={34} strokeWidth={1.6} className="shrink-0 text-bark" />
            <span className="flex-1 text-[17px] leading-7 font-semibold text-bark">
              {c.text}
              {relax && light && <span className="block text-[14px] leading-6 text-leaf">شغّال: يومي، جسمي، أهلي، مهامي</span>}
              {c.steps && at > 0 && (
                <span className="mt-1 flex flex-wrap gap-x-3 text-[14px] leading-6">
                  {c.steps.map((s, i) => <span key={s} className={clsx('inline-flex items-center gap-1', i < at ? 'text-leaf' : 'text-bark/55')}>{i < at && <Check size={14} strokeWidth={3} />}{s}</span>)}
                </span>
              )}
            </span>
          </button>
        );
      })}
      {t.footRun ? <Btn kind="bare" onClick={t.footRun} className="!whitespace-normal !text-[16px]"><Leaf size={18} />{t.foot}</Btn> : <p className="py-2 text-center text-[16px] leading-7">{t.foot}</p>}
      <Btn onClick={() => { engine().focusPerson(0); set({ tab: 'dress' }); }}><Shirt size={18} />{t.who === 'his' ? 'لبّس المرشد' : 'لبّسي المرشدة'}</Btn>
      <div className="h-1" />
      <H>أوضة تانية</H>
      <Btn onClick={() => engine().goGuide(t.who === 'his' ? 'hers' : 'his')}>{t.who === 'his' ? 'أوضة المرشدة بالنهار' : 'أوضة المرشد بالليل'}</Btn>
    </div>
  );
}

export function Notebook() {
  const { mode, tab, open } = useApp();
  const [light, setLight] = useState(false);
  const box = useRef<HTMLDivElement>(null);
  const guide = mode === 'guide';
  const list: (T & { dim?: boolean })[] = guide ? guideTabs.map((t) => ({ ...t, dim: light && t.lighter })) : placeTabs[mode];
  const body = useRef<HTMLDivElement>(null);
  useEffect(() => {
    body.current?.scrollTo({ top: 0 });
  }, [tab, mode]);

  // tell the camera how much of the page the notebook covers
  useEffect(() => {
    const f = () => {
      const desk = innerWidth >= 768;
      const el = box.current;
      if (!el) return;
      engine().setInset(desk && open ? el.offsetWidth + 28 : 0, desk ? 0 : open ? Math.round(innerHeight * 0.46) : 62, innerWidth >= 1024 ? 70 : 116);
    };
    f();
    addEventListener('resize', f);
    return () => removeEventListener('resize', f);
  }, [open]);

  const choose = (id: string) => {
    set({ open: true });
    if (tab === id && open && innerWidth < 768) return set({ open: false });
    const g = guideTabs.find((t) => t.id === id);
    if (guide && g) {
      if (g.who !== useApp.getState().who) return engine().goGuide(g.who, id);
      set({ tab: id });
      return engine().spot(id);
    }
    if (id === 'dress') engine().focusPerson(useApp.getState().active);
    else if (tab === 'dress') engine().home();
    set({ tab: id });
  };

  let inner: ReactNode;
  if (mode === 'world') inner = <World people={tab === 'people'} />;
  else if (tab === 'dress') inner = <Dress />;
  else if (guide) inner = <Guide light={light} setLight={setLight} />;
  else if (tab === 'things') inner = <Things />;
  else if (tab === 'people') inner = <People />;
  else inner = <Place />;

  return (
    <aside
      ref={box}
      aria-label="الدفتر"
      className={clsx(
        'pointer-events-none absolute z-20 flex flex-col transition-[transform,visibility] duration-300 ease-out',
        'inset-x-0 bottom-0 h-[46dvh] md:inset-x-auto md:top-[76px] md:right-5 md:bottom-5 md:h-auto md:w-[372px] lg:w-[396px]',
        !open && 'translate-y-[calc(46dvh-58px)] md:invisible md:translate-x-[calc(100%+40px)] md:translate-y-0',
      )}
    >
      <div className={clsx('noscroll pointer-events-auto flex shrink-0 items-end overflow-x-auto pt-2 md:gap-1 md:px-4', guide ? 'gap-0.5 px-1.5' : 'gap-1 px-3')} role="tablist">
        {list.map((t) => {
          const on = tab === t.id || (tab === 'dress' && guide && false);
          return (
            <button
              key={t.id}
              type="button"
              role="tab"
              aria-selected={on}
              onClick={() => choose(t.id)}
              className={clsx('hatch min-w-max flex-1 rounded-t-[15px] border-2 border-b-0 border-bark/35 px-2 font-semibold text-[#3b2c25] transition-all duration-200', guide ? 'text-[13px] !px-1 md:text-[14px] md:!px-1.5' : 'text-[15px]', on ? 'h-[52px] pb-1' : 'h-11 hover:h-12', t.dim && 'opacity-60')}
              style={{ backgroundColor: t.color }}
            >
              {t.label}
            </button>
          );
        })}
        <button type="button" onClick={() => set({ open: !open })} aria-label={open ? 'اطوي الدفتر' : 'افتح الدفتر'} className="grid h-11 w-9 shrink-0 place-items-center rounded-t-[13px] border-2 border-b-0 border-bark/35 bg-page text-bark md:hidden">
          {open ? <ChevronDown size={20} /> : <ChevronUp size={20} />}
        </button>
      </div>
      <div inert={!open} className="pointer-events-auto relative min-h-0 flex-1 rounded-t-[22px] border-2 border-[#5b2f45] bg-page shadow-[0_14px_38px_-14px_rgb(74_44_24/.55)] md:rounded-[22px_16px_22px_18px]">
        <div ref={body} key={mode + tab} className="sheet scroll absolute inset-0 overflow-y-auto rounded-[inherit] ps-10 pe-4 pt-4 pb-6 md:pe-5">
          <div className="rise">{inner}</div>
        </div>
      </div>
    </aside>
  );
}
