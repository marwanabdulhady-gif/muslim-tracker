import { useEffect, useState } from 'react';
import type { ReactNode } from 'react';
import { clsx } from 'clsx';
import { engine } from '../three/engine';
import type { Look } from '../data/countries';

/** small picture of a character, rendered by the same 3D engine */
export function Portrait({ look, kind, className }: { look: Look; kind: 'full' | 'head'; className?: string }) {
  const [src, setSrc] = useState('');
  const key = JSON.stringify(look);
  useEffect(() => {
    return engine().portrait(JSON.parse(key) as Look, kind, setSrc);
  }, [key, kind]);
  return (
    <span className={clsx('relative block overflow-hidden', className)}>
      {src ? <img src={src} alt="" className="absolute inset-0 h-full w-full object-contain" draggable={false} /> : <span className="hatch absolute inset-0 bg-[#e7e6da]" />}
    </span>
  );
}

export function Btn({ children, onClick, kind = 'soft', className, label, pressed, disabled }: { children: ReactNode; onClick: () => void; kind?: 'ink' | 'soft' | 'bare'; className?: string; label?: string; pressed?: boolean; disabled?: boolean }) {
  return (
    <button
      type="button"
      onClick={onClick}
      aria-label={label}
      aria-pressed={pressed}
      disabled={disabled}
      className={clsx(
        'wob inline-flex min-h-11 items-center justify-center gap-2 px-4 text-[15px] font-semibold whitespace-nowrap transition duration-150 active:scale-[.97] disabled:opacity-45',
        kind === 'ink' && 'bg-ink text-[#fdf3da] hover:bg-[#35426a]',
        kind === 'soft' && 'border-2 border-edge bg-card text-bark hover:border-bark hover:bg-white',
        kind === 'bare' && 'text-clay hover:bg-[#f3e3c3]',
        className,
      )}
    >
      {children}
    </button>
  );
}

export function Swatches({ list, value, onPick, name }: { list: [string, string][]; value: string; onPick: (c: string) => void; name: string }) {
  return (
    <div className="flex flex-wrap gap-x-2.5 gap-y-2" role="group" aria-label={name}>
      {list.map(([c, n]) => (
        <button
          key={c}
          type="button"
          onClick={() => onPick(c)}
          aria-label={n}
          title={n}
          aria-pressed={value === c}
          className={clsx('hatch h-10 w-10 border-2 transition duration-150 hover:-translate-y-0.5', value === c ? 'border-leaf ring-[3px] ring-leaf/80' : 'border-edge')}
          style={{ backgroundColor: c, borderRadius: '52% 48% 50% 50% / 49% 52% 48% 51%' }}
        />
      ))}
    </div>
  );
}

export const H = ({ children }: { children: ReactNode }) => <h3 className="font-ruqaa text-[23px] leading-[30px] text-ink">{children}</h3>;
