import type { LucideIcon } from 'lucide-react';
import { AlarmClockOff, BellRing, BookMarked, BookOpen, Cat, Clock3, Coffee, Flower2, Image, Laptop, Library, ListChecks, MoonStar, PanelsTopLeft, StickyNote, Sun, Lamp, CircleDotDashed } from 'lucide-react';
import { engine } from '../three/engine';
import type { Who } from '../store';
import type { Item } from '../three/core';
import type { Alarm, Clock, Curtain, Laptop as Lap, Misbaha, Notes } from '../three/props2';
import type { Lit } from '../three/props';
import { play } from '../three/sound';

export type Card = { icon: LucideIcon; text: string; tone: 'blue' | 'peach' | 'green' | 'lilac' | 'sand'; steps?: string[]; run: (step: (n: number) => void) => void };
export type Tab = { id: string; label: string; color: string; who: Who; title: string; badge: string; cards: Card[]; foot: string; footRun?: () => void; lighter?: boolean };

const k = () => engine().kit() ?? ({} as Record<string, Item>);
const e = () => engine();
const use = (n: string) => () => e().run(k()[n]);

/** content of "نومي بالدورات" and "أيام راحتي" follows the supplied screens; the other tabs drive objects in the two rooms */
export const tabs: Tab[] = [
  {
    id: 'day', label: 'يومي', color: '#f2c65c', who: 'his', title: 'يومي', badge: 'صفحة جديدة كل صبح', lighter: true,
    cards: [
      { icon: Sun, text: 'صحّي الأوضة', tone: 'sand', run: () => { (k().cur as Curtain).draw(false); e().setNight(false); e().run(k().cur, () => play('cloth'), 'الستارة', 'صباح الخير'); } },
      { icon: PanelsTopLeft, text: 'افتح الشباك', tone: 'blue', run: use('window_') },
      { icon: Clock3, text: 'لفّ الساعة', tone: 'lilac', run: use('clock') },
    ],
    foot: 'الساعة بتقلب الليل نهار',
  },
  {
    id: 'worship', label: 'عبادتي', color: '#9fd0b8', who: 'hers', title: 'أيام راحتي', badge: 'رحمة ورفع حرج',
    cards: [
      { icon: CircleDotDashed, text: 'ذكر وامتنان ودعاء اليوم', tone: 'peach', run: () => e().run(k().mis, () => (k().mis as Misbaha).count(), 'السبحة', 'حبّة حبّة، على مهلك') },
      { icon: ListChecks, text: 'تخفيف المهام تلقائياً في 4 تبويبات', tone: 'green', run: () => {} },
      { icon: BookMarked, text: 'دفتر القضاء محفوظ بهدوء لاحقاً', tone: 'lilac', run: () => e().poke('دفتر القضاء') },
    ],
    foot: 'مفيش سلسلة مكسورة.. راحتك عبادة',
    footRun: () => e().greet(0),
  },
  {
    id: 'body', label: 'جسمي', color: '#a9d8a6', who: 'his', title: 'نومي بالدورات', badge: '4–6 دورات × 90 دقيقة', lighter: true,
    cards: [
      {
        icon: MoonStar, text: '1. تهدئة 3 مراحل قبل النوم', tone: 'blue', steps: ['النور هدي', 'الشاشة اتقفلت', 'الستارة نزلت'],
        run: (step) => {
          e().setNight(true);
          step(1);
          (k().lamp as Lit).dim(0.45);
          e().run(k().lamp, () => play('click'), 'المرحلة 1', 'نور أهدى');
          setTimeout(() => {
            if (!k().lap) return;
            step(2);
            (k().lap as Lap).shut(true);
            e().run(k().lap, () => play('click'), 'المرحلة 2', 'الشاشة اتقفلت');
          }, 2300);
          setTimeout(() => {
            if (!k().cur) return;
            step(3);
            (k().cur as Curtain).draw(true);
            e().run(k().cur, () => play('cloth'), 'المرحلة 3', 'الستارة نزلت');
          }, 4600);
        },
      },
      { icon: AlarmClockOff, text: '2. بلا غفوة (No Snooze)', tone: 'peach', run: () => { e().run(k().alarm, () => { play('bell'); (k().alarm as Alarm).ring(); (k().clock as Clock).ring(); }, 'المنبّه', 'رنة واحدة، وقمنا'); } },
      { icon: BellRing, text: '3. منبّه هادئ بلا قرآن', tone: 'green', run: () => { (k().cur as Curtain).draw(false); (k().lamp as Lit).dim(1); e().setNight(false); e().run(k().lamp, () => play('chime'), 'صحيان هادي', 'النور بيطلع بالراحة'); } },
    ],
    foot: 'الوداع الليلي حتى الفجر',
    footRun: () => { e().setNight(true); (k().lamp as Lit).dim(0); (k().cur as Curtain).draw(false); e().greet(0); },
  },
  {
    id: 'heart', label: 'قلبي', color: '#f2b6cb', who: 'hers', title: 'قلبي', badge: 'لحظة ليكي',
    cards: [
      { icon: Flower2, text: 'شمّي الوردة', tone: 'peach', run: use('rose') },
      { icon: Lamp, text: 'نوّري الفوانيس', tone: 'sand', run: () => ['l0', 'l1', 'l2'].forEach((n, i) => setTimeout(() => k()[n] && e().run(k()[n]), i * 350)) },
      { icon: Cat, text: 'طبطبي على القطة', tone: 'lilac', run: () => e().poke('القطة') },
    ],
    foot: 'الحاجات الصغيرة بتفرق',
  },
  {
    id: 'family', label: 'أهلي', color: '#a9cdec', who: 'hers', title: 'أهلي', badge: 'لمّة حوالين الشاي', lighter: true,
    cards: [
      { icon: Coffee, text: 'اغلي المية', tone: 'peach', run: use('ket') },
      { icon: Coffee, text: 'فنجان لكل واحد', tone: 'blue', run: () => ['المج الكبير', 'فنجان أصفر', 'فنجان برتقالي'].forEach((n, i) => setTimeout(() => e().poke(n), i * 420)) },
      { icon: Image, text: 'بدّلي الصورة', tone: 'green', run: use('fam') },
    ],
    foot: 'البيت بناسه',
  },
  {
    id: 'tasks', label: 'مهامي', color: '#c9b3e0', who: 'his', title: 'مهامي', badge: 'واحدة واحدة', lighter: true,
    cards: [
      { icon: StickyNote, text: 'راجع الورق المتعلّق', tone: 'sand', run: () => e().run(k().notes, () => { play('paper'); (k().notes as Notes).flutter(); }, 'ورق الملاحظات', 'ابدأ بأصغر واحدة') },
      { icon: Laptop, text: 'افتح أو اقفل اللابتوب', tone: 'blue', run: use('lap') },
      { icon: ListChecks, text: 'رتّب أدراج المكتب', tone: 'green', run: use('desk') },
    ],
    foot: 'اللي يخلص النهارده كفاية',
  },
  {
    id: 'know', label: 'معرفتي', color: '#f0aaa0', who: 'his', title: 'معرفتي', badge: 'صفحة كل يوم',
    cards: [
      { icon: Library, text: 'قلّب في المكتبة', tone: 'peach', run: use('shelf') },
      { icon: BookOpen, text: 'افتح الكشكول', tone: 'sand', run: () => e().poke('الكشكول') },
      { icon: Image, text: 'بدّل اللوحة', tone: 'green', run: use('pic') },
    ],
    foot: 'كتاب مفتوح أحسن من رف مليان',
  },
];
