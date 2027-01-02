import { create } from 'zustand';
import type { Look } from './data/countries';

export type Mode = 'world' | 'house' | 'room' | 'guide';
export type Who = 'his' | 'hers';
export type Bubble = { title: string; text?: string; sub?: string; key: number };

type S = {
  ready: boolean;
  progress: number;
  failed: boolean;
  mode: Mode;
  country: string;
  who: Who;
  night: boolean;
  muted: boolean;
  names: string[];
  seen: string[];
  people: { name: string; look: Look }[];
  active: number;
  thumbs: Record<string, string>;
  bubble: Bubble | null;
  hover: string | null;
  open: boolean;
  tab: string;
  exploded: boolean;
  storeys: number;
};

export const useApp = create<S>(() => ({
  ready: false,
  progress: 0,
  failed: false,
  mode: 'world',
  country: 'egypt',
  who: 'hers',
  night: false,
  muted: false,
  names: [],
  seen: [],
  people: [],
  active: 0,
  thumbs: {},
  bubble: null,
  hover: null,
  open: typeof innerWidth === 'undefined' || innerWidth >= 768,
  tab: 'place',
  exploded: false,
  storeys: 1,
}));
export const set = useApp.setState;
export const get = useApp.getState;
