import { useEffect, useRef, useState } from 'react';
import { clsx } from 'clsx';
import { BedDouble, DoorOpen, Globe2, House, Maximize, Moon, NotebookTabs, Sun, Volume2, VolumeX } from 'lucide-react';
import { engine } from './three/engine';
import { get, set, useApp } from './store';
import { countries } from './data/countries';
import { Notebook } from './ui/Notebook';

const webgl = (() => {
  try {
    return !!document.createElement('canvas').getContext('webgl2');
  } catch {
    return false;
  }
})();

function Scene() {
  const box = useRef<HTMLDivElement>(null);
  useEffect(() => {
    const e = engine();
    box.current!.appendChild(e.canvas);
    if (!started) {
      started = true;
      void e.start();
    }
  }, []);
  return <div ref={box} className="absolute inset-0" />;
}
let started = false;

function Tags() {
  const { bubble, hover } = useApp();
  return (
    <div className="pointer-events-none absolute inset-0 z-10 overflow-hidden" aria-live="polite">
      <div ref={(el) => void (webgl && (engine().tagEl = el))} className="absolute top-0 left-0">
        {hover && !bubble && <span className="wob-s absolute -top-3 left-4 -translate-y-full border-2 border-bark/40 bg-[#fffaf0] px-2.5 py-0.5 text-[14px] leading-6 font-bold whitespace-nowrap text-ink">{hover}</span>}
      </div>
      <div ref={(el) => void (webgl && (engine().bubbleEl = el))} className="absolute top-0 left-0 w-max max-w-[260px]">
        {bubble?.title && (
          <div key={bubble.key} className="pop wob relative border-2 border-bark/50 bg-[#fffaf0] px-4 py-2 text-center">
            <p className="text-[16px] leading-7 font-bold text-ink">{bubble.title}</p>
            {bubble.sub && <p className="text-[15px] leading-6" dir="ltr">{bubble.sub}</p>}
            {bubble.text && <p className="text-[14px] leading-6">{bubble.text}</p>}
            <span className="absolute -bottom-[8px] left-1/2 h-3.5 w-3.5 -translate-x-1/2 rotate-45 border-r-2 border-b-2 border-bark/50 bg-[#fffaf0]" />
          </div>
        )}
      </div>
    </div>
  );
}

function Round({ label, onClick, children, on }: { label: string; onClick: () => void; children: React.ReactNode; on?: boolean }) {
  return (
    <button type="button" onClick={onClick} aria-label={label} title={label} aria-pressed={on} className="grid h-11 w-11 place-items-center border-2 border-edge bg-[#fffaf0] text-bark transition duration-150 hover:border-bark active:scale-95" style={{ borderRadius: '50% 48% 52% 49% / 49% 52% 48% 51%' }}>
      {children}
    </button>
  );
}

function Bar() {
  const { mode, night, muted, country, open } = useApp();
  const go: [string, string, typeof House, () => void][] = [
    ['world', 'العالم', Globe2, () => engine().goWorld()],
    ['house', 'البيت', House, () => engine().goHouse(country)],
    ['room', 'الأوضة', DoorOpen, () => (mode === 'room' ? engine().home() : engine().goRoom(country))],
    ['guide', 'المرشد', BedDouble, () => (mode === 'guide' ? engine().home() : engine().goGuide(get().who))],
  ];
  return (
    <header className="pointer-events-none absolute inset-x-0 top-0 z-30 flex flex-wrap items-center justify-between gap-x-4 gap-y-1.5 px-3 pt-3 md:px-5 lg:flex-nowrap">
      <h1 className="flex md:w-[372px] md:justify-start lg:w-[396px]">
        <span className="wob-pill border-2 border-edge bg-[#fffaf0] px-4 font-ruqaa text-[25px] leading-[40px] whitespace-nowrap text-ink md:px-5 md:text-[30px] md:leading-[46px]">بيوت المرشد</span>
      </h1>
      <nav aria-label="الأماكن" className={clsx('pointer-events-none order-3 flex w-full justify-center lg:order-none lg:w-auto', open && 'md:max-lg:ps-[392px]')}>
        <ul className="wob-pill pointer-events-auto flex items-center border-2 border-edge bg-[#fffaf0] p-1">
          {go.map(([id, n, I, f]) => (
            <li key={id}>
              <button type="button" onClick={f} aria-current={mode === id ? 'page' : undefined} className={clsx('wob-pill inline-flex min-h-10 items-center gap-1.5 px-3 text-[15px] font-semibold whitespace-nowrap transition-colors duration-200 lg:px-4', mode === id ? 'bg-ink text-[#fdf3da]' : 'text-bark hover:bg-[#f3e3c3]')}>
                <I size={17} strokeWidth={2} className="hidden min-[390px]:block md:max-lg:hidden" />
                {n}
              </button>
            </li>
          ))}
        </ul>
      </nav>
      <div className="pointer-events-auto flex items-center gap-1.5">
        <span className="hidden md:block"><Round label={open ? 'اطوي الدفتر' : 'افتح الدفتر'} onClick={() => set({ open: !open })} on={open}><NotebookTabs size={20} /></Round></span>
        <Round label={night ? 'خلّيها نهار' : 'خلّيها ليل'} onClick={() => engine().setNight(!night)} on={night}>{night ? <Sun size={20} /> : <Moon size={20} />}</Round>
        <Round label={muted ? 'شغّل الصوت' : 'اقفل الصوت'} onClick={() => engine().mute(!muted)} on={muted}>{muted ? <VolumeX size={20} /> : <Volume2 size={20} />}</Round>
        <Round label="رجّع الكاميرا" onClick={() => engine().home()}><Maximize size={19} /></Round>
      </div>
    </header>
  );
}

function Hint() {
  const mode = useApp((s) => s.mode);
  const open = useApp((s) => s.open);
  const [gone, setGone] = useState<string[]>([]);
  useEffect(() => {
    const t = setTimeout(() => setGone((g) => [...g, mode]), 9000);
    return () => clearTimeout(t);
  }, [mode]);
  if (gone.includes(mode)) return null;
  const txt = { world: 'لفّ بالسحب، قرّب بالعجلة، ودوس على أي بيت', house: 'دوس على أي حاجة في البيت. حتى الحيطة', room: 'كل حاجة بتتحرّك. دوس على الأرض يمشوا لحد عندك', guide: 'كل كارت في الدفتر بيحرّك حاجة في الأوضة' }[mode];
  return (
    <p className={clsx('rise pointer-events-none absolute z-10 hidden w-max max-w-[90vw] text-[15px] leading-7 font-semibold md:bottom-6 md:block', open ? 'md:left-[calc((100%-424px)/2)] md:-translate-x-1/2' : 'left-1/2 -translate-x-1/2')}>
      <span className="wob-s border-2 border-edge bg-[#fffaf0] px-4 py-1.5 text-bark">{txt}</span>
    </p>
  );
}

function Loader() {
  const { ready, progress } = useApp();
  const [off, setOff] = useState(false);
  useEffect(() => {
    if (ready) {
      const t = setTimeout(() => setOff(true), 700);
      return () => clearTimeout(t);
    }
  }, [ready]);
  if (off) return null;
  const n = Math.round(progress * countries.length);
  return (
    <div className={clsx('sheet absolute inset-0 z-50 flex flex-col items-center justify-center gap-5 transition-opacity duration-700', ready && 'pointer-events-none opacity-0')}>
      <p className="font-ruqaa text-[52px] leading-[80px] text-ink">بيوت المرشد</p>
      <p className="text-[18px] leading-[30px]" role="status">بنرصّ البيوت على الصفحة… {n} من {countries.length}</p>
      <div className="wob-pill h-4 w-64 border-2 border-bark/50 bg-[#fffaf0] p-0.5">
        <div className="wob-pill hatch h-full bg-leaf transition-[width] duration-200" style={{ width: `${progress * 100}%` }} />
      </div>
    </div>
  );
}

export default function App() {
  const failed = useApp((s) => s.failed);
  useEffect(() => {
    if (!webgl) return;
    const f = (e: KeyboardEvent) => {
      if ((e.target as HTMLElement).closest('input,textarea,[role=tablist]')) return;
      const { mode, country } = get();
      const i = countries.findIndex((c) => c.id === country);
      const to = (d: number) => countries[(i + d + countries.length) % countries.length].id;
      if (e.key === 'Escape' && mode !== 'world') mode === 'room' ? engine().goHouse(country) : engine().goWorld();
      // right-to-left: the left arrow moves forward
      else if ((e.key === 'ArrowLeft' || e.key === 'ArrowRight') && (mode === 'house' || mode === 'room')) {
        const id = to(e.key === 'ArrowLeft' ? 1 : -1);
        mode === 'house' ? engine().goHouse(id) : engine().goRoom(id);
      }
    };
    addEventListener('keydown', f);
    return () => removeEventListener('keydown', f);
  }, []);
  if (!webgl || failed)
    return (
      <main className="sheet grid h-full place-items-center p-10 text-center">
        <div className="max-w-md">
          <p className="font-ruqaa text-[40px] leading-[60px] text-ink">{failed ? 'المشهد وقف' : 'المتصفح ده مش بيعرض 3D'}</p>
          <p className="text-[17px] leading-[30px]">{failed ? 'كارت الشاشة قفل المشهد. حدّث الصفحة وهيرجع.' : 'شغّل تسريع الرسوميات من إعدادات المتصفح، أو افتح الصفحة من متصفح أحدث.'}</p>
        </div>
      </main>
    );
  return (
    <main className="relative h-full overflow-clip select-none">
      <Scene />
      <Tags />
      <Bar />
      <Hint />
      <Notebook />
      <Loader />
    </main>
  );
}
