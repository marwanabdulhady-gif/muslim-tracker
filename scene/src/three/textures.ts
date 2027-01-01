import * as THREE from 'three';

type G = CanvasRenderingContext2D;
type Painter = (g: G, w: number, h: number, a: string[], r: () => number) => void;

const INK = '#5a3a24';

function rng(seed: number) {
  let s = seed >>> 0;
  return () => {
    s = (s + 0x6d2b79f5) >>> 0;
    let t = Math.imul(s ^ (s >>> 15), 1 | s);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

const hash = (s: string) => {
  let h = 2166136261;
  for (let i = 0; i < s.length; i++) h = Math.imul(h ^ s.charCodeAt(i), 16777619);
  return h >>> 0;
};

/** lighten (k>0) or darken (k<0) a hex colour */
export function shade(hex: string, k: number) {
  const c = new THREE.Color(hex);
  const t = new THREE.Color(k > 0 ? '#fff6e0' : '#3a2016');
  return '#' + c.lerp(t, Math.abs(k)).getHexString();
}

const fill = (g: G, c: string, x = 0, y = 0, w = g.canvas.width, h = g.canvas.height) => {
  g.fillStyle = c;
  g.fillRect(x, y, w, h);
};
const line = (g: G, c: string, lw: number, ...p: number[]) => {
  g.strokeStyle = c;
  g.lineWidth = lw;
  g.beginPath();
  g.moveTo(p[0], p[1]);
  for (let i = 2; i < p.length; i += 2) g.lineTo(p[i], p[i + 1]);
  g.stroke();
};
const poly = (g: G, c: string, ...p: number[]) => {
  g.fillStyle = c;
  g.beginPath();
  g.moveTo(p[0], p[1]);
  for (let i = 2; i < p.length; i += 2) g.lineTo(p[i], p[i + 1]);
  g.closePath();
  g.fill();
};
const dot = (g: G, c: string, x: number, y: number, r: number, ry = r) => {
  g.fillStyle = c;
  g.beginPath();
  g.ellipse(x, y, r, ry, 0, 0, 7);
  g.fill();
};
const diamond = (g: G, c: string, x: number, y: number, rx: number, ry = rx) => poly(g, c, x, y - ry, x + rx, y, x, y + ry, x - rx, y);
const star8 = (g: G, c: string, x: number, y: number, r: number) => {
  g.fillStyle = c;
  g.beginPath();
  for (let i = 0; i < 16; i++) {
    const a = (i * Math.PI) / 8;
    const q = i % 2 ? r * 0.72 : r;
    g.lineTo(x + Math.cos(a) * q, y + Math.sin(a) * q);
  }
  g.fill();
};
const flower = (g: G, c: string, mid: string, x: number, y: number, r: number, n = 5) => {
  for (let i = 0; i < n; i++) {
    const a = (i / n) * Math.PI * 2;
    dot(g, c, x + Math.cos(a) * r * 0.55, y + Math.sin(a) * r * 0.55, r * 0.42);
  }
  dot(g, mid, x, y, r * 0.3);
};
const zig = (g: G, c: string, lw: number, y: number, amp: number, step: number, x0: number, x1: number) => {
  g.strokeStyle = c;
  g.lineWidth = lw;
  g.beginPath();
  let up = false;
  for (let x = x0; x <= x1 + 0.1; x += step) {
    g.lineTo(x, y + (up ? -amp : amp));
    up = !up;
  }
  g.stroke();
};
const blotch = (g: G, r: () => number, n: number, c: string, alpha: number, max = 60) => {
  const { width: w, height: h } = g.canvas;
  g.save();
  g.globalAlpha = alpha;
  for (let i = 0; i < n; i++) {
    const x = r() * w;
    const y = r() * h;
    const s = 8 + r() * max;
    for (const ox of [-w, 0, w]) for (const oy of [-h, 0, h]) dot(g, c, x + ox, y + oy, s, s * (0.4 + r() * 0.5));
  }
  g.restore();
};

/* ---------- dress specs (registered by person.ts) ---------- */
export type Dress = {
  c: string;
  c2?: string; // gradient towards the hem
  front?: string; // contrast front panel
  placket?: string;
  band?: string; // vertical centre embroidery
  chest?: string;
  chest2?: string;
  sides?: string;
  hem?: string;
  hem2?: string;
  motif?: string;
  motifKind?: 'flower' | 'paisley' | 'dot' | 'vine';
  folds?: string;
};
const dresses = new Map<string, Dress>();
export function dressKey(d: Dress) {
  const k = 'dress:' + hash(JSON.stringify(d)).toString(36);
  dresses.set(k, d);
  return k;
}

const P: Record<string, [number, number, Painter]> = {
  wood: [256, 256, (g, w, h, [c = '#b9814f'], r) => {
    fill(g, c);
    for (let i = 0; i < 4; i++) {
      const y = (i * h) / 4;
      fill(g, shade(c, (r() - 0.5) * 0.22), 0, y, w, h / 4);
      const j = (r() * w) | 0;
      for (let k = 0; k < 5; k++) line(g, 'rgba(90,50,25,.16)', 1.2, 0, y + 8 + k * 12 + r() * 4, w, y + 8 + k * 12 + r() * 4);
      line(g, 'rgba(74,44,24,.6)', 2.2, j, y, j, y + h / 4);
      line(g, 'rgba(74,44,24,.6)', 2.4, 0, y + 1, w, y + 1);
    }
  }],
  brick: [256, 256, (g, w, h, [c = '#c98f5c', m = '#e2c79c'], r) => {
    fill(g, m);
    const n = 8;
    for (let y = 0; y < n; y++)
      for (let x = -1; x < 4; x++) {
        const bx = x * 64 + (y % 2) * 32;
        g.fillStyle = shade(c, (r() - 0.5) * 0.35);
        g.beginPath();
        g.roundRect(bx + 2, (y * h) / n + 2, 60, h / n - 4, 4);
        g.fill();
      }
    line(g, 'rgba(0,0,0,0)', 1, 0, 0, w, 0);
  }],
  stone: [256, 256, (g, w, h, [c = '#d9c39a'], r) => {
    fill(g, shade(c, -0.28));
    const rows = [0, 52, 100, 156, 204, 256];
    for (let i = 0; i < 5; i++) {
      const cuts = [0];
      while (cuts[cuts.length - 1] < w - 70) cuts.push(cuts[cuts.length - 1] + 44 + r() * 46);
      cuts.push(w);
      for (let k = 0; k < cuts.length - 1; k++) {
        g.fillStyle = shade(c, (r() - 0.45) * 0.34);
        g.beginPath();
        g.roundRect(cuts[k] + 1.5, rows[i] + 1.5, cuts[k + 1] - cuts[k] - 3, rows[i + 1] - rows[i] - 3, 7);
        g.fill();
      }
    }
    void h;
  }],
  mud: [256, 256, (g, _w, _h, [c = '#d6a468'], r) => {
    fill(g, c);
    blotch(g, r, 16, shade(c, -0.3), 0.09);
    blotch(g, r, 14, shade(c, 0.5), 0.12);
    for (let i = 0; i < 46; i++) {
      const x = r() * 256, y = r() * 256, a = r() * 6.3, l = 3 + r() * 8;
      line(g, 'rgba(110,70,35,.2)', 1.3, x, y, x + Math.cos(a) * l, y + Math.sin(a) * l);
    }
  }],
  terra: [256, 256, (g, _w, _h, [c = '#c9764a', m = '#8c4a2c'], r) => {
    fill(g, m);
    for (let y = 0; y < 4; y++) for (let x = 0; x < 4; x++) {
      g.fillStyle = shade(c, (r() - 0.45) * 0.3);
      g.beginPath();
      g.roundRect(x * 64 + 1.5, y * 64 + 1.5, 61, 61, 4);
      g.fill();
    }
  }],
  flag: [256, 256, (g, _w, _h, [c = '#e0cca2', m = '#a98a5f'], r) => {
    fill(g, m);
    const t = [[0, 0, 100, 84], [100, 0, 90, 60], [190, 0, 66, 110], [100, 60, 90, 90], [0, 84, 100, 100], [190, 110, 66, 80], [100, 150, 90, 106], [0, 184, 100, 72], [190, 190, 66, 66]];
    for (const [x, y, w, h] of t) {
      g.fillStyle = shade(c, (r() - 0.45) * 0.24);
      g.beginPath();
      g.roundRect(x + 1.5, y + 1.5, w - 3, h - 3, 8);
      g.fill();
    }
  }],
  tatami: [256, 256, (g, w, h, [c = '#d3c684', e = '#5a6540'], r) => {
    fill(g, c);
    for (let i = 0; i < 128; i++) line(g, `rgba(120,110,50,${0.08 + r() * 0.1})`, 1, 0, i * 2, w, i * 2);
    fill(g, e, 0, 0, w, 9);
    fill(g, e, 0, h / 2 - 4, w, 9);
    line(g, INK, 1.5, 128, 0, 128, 128);
    line(g, INK, 1.5, 0, 128, 0, 256);
  }],
  zellige: [256, 256, (g, _w, _h, [c = '#4f9d98', c2 = '#2f6f8a', bg = '#f3ead2']) => {
    fill(g, bg);
    for (let y = 0; y <= 4; y++) for (let x = 0; x <= 4; x++) {
      star8(g, (x + y) % 2 ? c : c2, x * 64, y * 64, 25);
      star8(g, bg, x * 64, y * 64, 12);
      dot(g, '#c98a4b', x * 64, y * 64, 5);
      diamond(g, (x + y) % 2 ? c2 : c, x * 64 + 32, y * 64 + 32, 13);
      line(g, c, 2, x * 64 + 32, y * 64, x * 64 + 32, y * 64 + 18);
      line(g, c, 2, x * 64, y * 64 + 32, x * 64 + 18, y * 64 + 32);
    }
  }],
  talavera: [256, 256, (g, _w, _h, [c = '#2f62a8', c2 = '#e0a13c', bg = '#f5ecd6']) => {
    fill(g, bg);
    for (let y = 0; y < 4; y++) for (let x = 0; x < 4; x++) {
      const X = x * 64 + 32, Y = y * 64 + 32;
      if ((x + y) % 2) {
        flower(g, c, c2, X, Y, 24, 4);
        for (const [a, b] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) dot(g, c2, X + a * 24, Y + b * 24, 6);
      } else {
        diamond(g, c, X, Y, 27);
        diamond(g, bg, X, Y, 18);
        flower(g, c2, c, X, Y, 12, 6);
      }
      g.strokeStyle = 'rgba(90,70,50,.45)';
      g.lineWidth = 1.5;
      g.strokeRect(x * 64, y * 64, 64, 64);
    }
  }],
  ablaq: [128, 256, (g, w, _h, [c = '#efe3c4', c2 = '#4b443e'], r) => {
    for (let i = 0; i < 8; i++) {
      fill(g, shade(i % 2 ? c2 : c, (r() - 0.5) * 0.14), 0, i * 32, w, 32);
      line(g, 'rgba(70,45,25,.4)', 1.5, 0, i * 32, w, i * 32);
      line(g, 'rgba(70,45,25,.3)', 1.5, (i * 47) % 128, i * 32, (i * 47) % 128, i * 32 + 32);
    }
  }],
  yemen: [256, 256, (g, w, h, [c = '#b9653f', wht = '#f6eddb'], r) => {
    fill(g, shade(c, -0.15));
    for (let y = 0; y < 12; y++) for (let x = -1; x < 6; x++) {
      g.fillStyle = shade(c, (r() - 0.5) * 0.25);
      g.fillRect(x * 46 + (y % 2) * 23 + 1, (y * h) / 12 + 1, 44, h / 12 - 2);
    }
    zig(g, wht, 7, 40, 12, 16, 0, w);
    line(g, wht, 6, 0, 16, w, 16);
    line(g, wht, 6, 0, 64, w, 64);
    for (let x = 16; x < w; x += 32) diamond(g, wht, x, 40, 4);
  }],
  carve: [256, 256, (g, _w, _h, [c = '#dcb273'], r) => {
    fill(g, c);
    blotch(g, r, 10, shade(c, 0.5), 0.14);
    for (let y = 0; y < 2; y++) for (let x = 0; x < 2; x++) {
      const X = x * 128, Y = y * 128;
      g.strokeStyle = 'rgba(128,82,38,.38)';
      g.lineWidth = 3;
      g.strokeRect(X + 8, Y + 8, 112, 112);
      for (let i = 0; i < 4; i++) for (let j = 0; j < 4; j++) {
        g.beginPath();
        g.arc(X + 22 + i * 28, Y + 22 + j * 28, 12, 0, 7);
        g.lineWidth = 1.8;
        g.stroke();
        dot(g, 'rgba(128,82,38,.3)', X + 22 + i * 28, Y + 22 + j * 28, 3.5);
      }
    }
  }],
  panel: [256, 256, (g, w, h, [c = '#8d5c37'], r) => {
    fill(g, c);
    for (let x = 0; x < 4; x++) {
      fill(g, shade(c, (r() - 0.5) * 0.2), x * 64, 0, 64, h);
      line(g, 'rgba(60,34,18,.6)', 2.5, x * 64, 0, x * 64, h);
      g.strokeStyle = 'rgba(60,34,18,.4)';
      g.lineWidth = 2;
      g.strokeRect(x * 64 + 12, 16, 40, h / 2 - 28);
      g.strokeRect(x * 64 + 12, h / 2 + 12, 40, h / 2 - 28);
    }
    line(g, 'rgba(60,34,18,.5)', 2, 0, h / 2, w, h / 2);
  }],
  coffer: [256, 256, (g, _w, _h, [c = '#9a673d', c2 = '#c89a5c']) => {
    fill(g, c);
    for (let y = 0; y < 2; y++) for (let x = 0; x < 2; x++) {
      const X = x * 128 + 64, Y = y * 128 + 64;
      star8(g, c2, X, Y, 48);
      star8(g, c, X, Y, 32);
      star8(g, '#a5483a', X, Y, 14);
      g.strokeStyle = 'rgba(60,34,18,.6)';
      g.lineWidth = 4;
      g.strokeRect(X - 62, Y - 62, 124, 124);
    }
  }],
  roof: [256, 256, (g, w, _h, [c = '#c8643f'], r) => {
    fill(g, shade(c, -0.45));
    for (let y = 0; y < 5; y++) for (let x = 0; x < 8; x++) {
      const X = x * 32 + 16, Y = y * 51.2;
      const k = shade(c, (r() - 0.45) * 0.4);
      const gr = g.createLinearGradient(X - 15, 0, X + 15, 0);
      gr.addColorStop(0, shade(k, -0.25));
      gr.addColorStop(0.45, shade(k, 0.16));
      gr.addColorStop(1, shade(k, -0.28));
      g.fillStyle = gr;
      g.beginPath();
      g.roundRect(X - 14.5, Y + 1, 29, 49, [2, 2, 14, 14]);
      g.fill();
    }
    void w;
  }],
  shoji: [256, 256, (g, w, h, [f = '#7a5132', p = '#fbf1d8']) => {
    fill(g, p);
    for (let i = 0; i <= 4; i++) line(g, f, i % 4 ? 5 : 14, (i * w) / 4, 0, (i * w) / 4, h);
    for (let i = 0; i <= 5; i++) line(g, f, i % 5 ? 5 : 14, 0, (i * h) / 5, w, (i * h) / 5);
  }],
  lattice: [256, 256, (g, _w, _h, [c = '#7d4e2d', b = '#f4cf86']) => {
    fill(g, b);
    for (let i = -8; i < 16; i++) {
      line(g, c, 7, i * 32, 0, i * 32 + 256, 256);
      line(g, c, 7, i * 32 + 256, 0, i * 32, 256);
    }
    for (let y = 0; y <= 8; y++) for (let x = 0; x <= 8; x++) dot(g, shade(c, 0.15), x * 32, y * 32, 7);
  }],
  stained: [256, 128, (g, w, h, [fr = '#fbf3e1']) => {
    fill(g, fr);
    const cs = ['#3f84b5', '#d2553f', '#e8b23f', '#4f9a66', '#8c5a9c'];
    const cx = w / 2;
    for (let ring = 3; ring >= 1; ring--)
      for (let i = 0; i < 4 + ring * 2; i++) {
        const n = 4 + ring * 2;
        const a0 = Math.PI + (i / n) * Math.PI + 0.05, a1 = Math.PI + ((i + 1) / n) * Math.PI - 0.05;
        g.fillStyle = cs[(i + ring) % 5];
        g.beginPath();
        g.arc(cx, h, ring * 38 + 4, a0, a1);
        g.arc(cx, h, ring * 38 - 26, a1, a0, true);
        g.fill();
      }
  }],
  rug: [256, 384, (g, w, h, [kind = 'persian', c = '#a8392f', c2 = '#f0d9ae', c3 = '#3a6a72'], r) => {
    fill(g, c2);
    const inset = (m: number, col: string) => fill(g, col, m, m, w - 2 * m, h - 2 * m);
    if (kind === 'serape') {
      const cs = [c, c2, c3, '#e3a53e', '#4f8a5f', c, '#7d3a63', c2, '#d9733f', c3];
      let y = 0, i = 0;
      while (y < h) {
        const t = 8 + r() * 22;
        fill(g, cs[i++ % cs.length], 0, y, w, t);
        y += t;
      }
      for (let y2 = 30; y2 < h; y2 += 80) zig(g, c2, 5, y2, 8, 12, 0, w);
      return;
    }
    if (kind === 'berber') {
      inset(0, c);
      g.globalAlpha = 0.85;
      for (let y = 0; y < 5; y++) for (let x = 0; x < 3; x++) {
        const X = 43 + x * 85, Y = 38 + y * 77;
        diamond(g, c2, X, Y, 34, 30);
        diamond(g, c, X, Y, 24, 21);
        diamond(g, c3, X, Y, 11, 10);
      }
      zig(g, c2, 4, 8, 5, 12, 0, w);
      zig(g, c2, 4, h - 8, 5, 12, 0, w);
      g.globalAlpha = 1;
      return;
    }
    inset(7, c);
    inset(22, c2);
    for (let x = 36; x < w - 30; x += 18) {
      diamond(g, c3, x, 31, 6);
      diamond(g, c3, x, h - 31, 6);
    }
    for (let y = 36; y < h - 30; y += 18) {
      diamond(g, c3, 31, y, 6);
      diamond(g, c3, w - 31, y, 6);
    }
    inset(40, c3);
    inset(46, c);
    const cx = w / 2, cy = h / 2;
    if (kind === 'prayer') {
      g.fillStyle = c3;
      g.beginPath();
      g.moveTo(64, h - 60);
      g.lineTo(64, 150);
      g.quadraticCurveTo(64, 110, cx, 70);
      g.quadraticCurveTo(w - 64, 110, w - 64, 150);
      g.lineTo(w - 64, h - 60);
      g.fill();
      line(g, c2, 4, 64, h - 60, 64, 150, cx, 74, w - 64, 150, w - 64, h - 60);
      line(g, c2, 2, cx, 78, cx, 120);
      dot(g, '#e8b95a', cx, 134, 12, 16);
      for (let i = 0; i < 4; i++) flower(g, c2, '#e8b95a', 92 + i * 24, h - 84, 9);
      return;
    }
    if (kind === 'kilim') {
      for (let y = 66; y < h - 50; y += 42) {
        zig(g, c2, 6, y, 12, 20, 48, w - 48);
        zig(g, c3, 5, y + 16, 12, 20, 48, w - 48);
      }
      for (const y of [cy - 84, cy, cy + 84]) {
        diamond(g, c2, cx, y, 46, 38);
        diamond(g, c, cx, y, 34, 27);
        diamond(g, '#e0a040', cx, y, 18, 14);
      }
      return;
    }
    diamond(g, c2, cx, cy, 78, 118);
    diamond(g, c, cx, cy, 68, 104);
    diamond(g, c3, cx, cy, 52, 78);
    star8(g, c2, cx, cy, 34);
    star8(g, c, cx, cy, 24);
    flower(g, c2, '#e0a040', cx, cy, 14, 6);
    for (const [x, y] of [[66, 72], [w - 66, 72], [66, h - 72], [w - 66, h - 72]]) {
      star8(g, c2, x, y, 16);
      star8(g, c3, x, y, 10);
    }
    for (let i = 0; i < 26; i++) flower(g, i % 2 ? '#e0a040' : c2, c3, 60 + r() * (w - 120), 60 + r() * (h - 120), 5);
  }],
  roundrug: [256, 256, (g, _w, _h, [c = '#b5522f', c2 = '#f3e4c2', c3 = '#c9ab58']) => {
    fill(g, c);
    dot(g, c, 128, 128, 128);
    for (let i = 0; i < 36; i++) {
      const a = (i / 36) * 6.283;
      line(g, c2, 3, 128 + Math.cos(a) * 108, 128 + Math.sin(a) * 108, 128 + Math.cos(a) * 124, 128 + Math.sin(a) * 124);
    }
    dot(g, c2, 128, 128, 100);
    for (let i = 0; i < 12; i++) {
      const a = (i / 12) * 6.283;
      diamond(g, '#4f8c80', 128 + Math.cos(a) * 88, 128 + Math.sin(a) * 88, 6);
    }
    dot(g, c3, 128, 128, 76);
    for (let i = 0; i < 24; i++) {
      const a = (i / 24) * 6.283;
      dot(g, c2, 128 + Math.cos(a) * 62, 128 + Math.sin(a) * 62, 4);
    }
    star8(g, c2, 128, 128, 30);
    star8(g, c, 128, 128, 20);
  }],
  fab: [128, 128, (g, w, h, [kind = 'sadu', c = '#8c2f33', c2 = '#f2e0bd', c3 = '#2f2a2a']) => {
    fill(g, c);
    if (kind === 'sadu') {
      fill(g, c3, 0, 0, w, 10);
      fill(g, c2, 0, 12, w, 4);
      for (let x = 0; x <= w; x += 32) {
        diamond(g, c2, x, 54, 15, 20);
        diamond(g, c, x, 54, 8, 11);
        diamond(g, c3, x + 16, 54, 7, 10);
      }
      fill(g, c2, 0, 90, w, 4);
      zig(g, c2, 4, 108, 7, 8, 0, w);
    } else if (kind === 'stripe') {
      for (let y = 0; y < h; y += 32) {
        fill(g, c2, 0, y, w, 12);
        fill(g, c3, 0, y + 20, w, 4);
      }
    } else if (kind === 'diamond') {
      for (let y = 0; y <= 4; y++) for (let x = 0; x <= 4; x++) {
        diamond(g, c2, x * 32, y * 32, 12);
        diamond(g, c3, x * 32, y * 32, 5);
        diamond(g, c3, x * 32 + 16, y * 32 + 16, 4);
      }
    } else if (kind === 'floral') {
      for (let y = 0; y <= 4; y++) for (let x = 0; x <= 4; x++) flower(g, (x + y) % 2 ? c2 : c3, c, x * 32 + (y % 2) * 16, y * 32, 10);
    } else if (kind === 'cross') {
      for (let i = -4; i < 8; i++) {
        line(g, c2, 2.5, i * 24, 0, i * 24 + 128, 128);
        line(g, c2, 2.5, i * 24 + 128, 0, i * 24, 128);
      }
    } else if (kind === 'check') {
      for (let y = 0; y < 8; y++) for (let x = 0; x < 8; x++) if ((x + y) % 2) fill(g, c2, x * 16, y * 16, 16, 16);
    } else if (kind === 'tabby') {
      for (let x = 0; x < w; x += 26) line(g, c2, 9, x, 0, x + 8, h * 0.5, x, h);
    }
  }],
  check: [64, 64, (g, _w, _h, [c = '#c03a3f', bg = '#fbf6ec']) => {
    fill(g, bg);
    for (let y = 0; y < 4; y++) for (let x = 0; x < 4; x++) {
      fill(g, c, x * 16, y * 16, 9, 9);
      line(g, c, 2, x * 16 + 9, y * 16 + 9, x * 16 + 16, y * 16 + 16);
    }
  }],
  lace: [256, 64, (g, w, h, [c = '#f7efdf', c2 = '#cdb98e']) => {
    fill(g, c);
    line(g, c2, 4, 0, h - 8, w, h - 8);
    line(g, c2, 2, 0, 8, w, 8);
    zig(g, c2, 3, 34, 11, 8, 0, w);
    for (let x = 8; x < w; x += 16) diamond(g, c2, x, 36, 4);
  }],
  scarf: [128, 128, (g, _w, _h, [kind = 'plain', c = '#c0714c', c2 = '#f2d9b8', c3 = '#d9a93f'], r) => {
    fill(g, c);
    blotch(g, r, 8, shade(c, -0.25), 0.1, 30);
    if (kind === 'floral') for (let i = 0; i < 13; i++) {
      const x = (i * 47) % 128, y = (i * 29) % 128;
      flower(g, i % 3 ? c2 : c3, c3, x, y, 8);
    }
    if (kind === 'gold') for (let y = 0; y < 4; y++) for (let x = 0; x < 4; x++) {
      diamond(g, c3, x * 32 + 16, y * 32 + 16, 6, 9);
      dot(g, c3, x * 32, y * 32, 2.5);
    }
    if (kind === 'big') for (let i = 0; i < 5; i++) {
      flower(g, c2, c3, (i * 55) % 128, (i * 73) % 128, 14, 5);
      dot(g, '#4f8a5f', ((i * 55) % 128) + 15, ((i * 73) % 128) + 8, 6, 3);
    }
  }],
  dress: [384, 384, (g, w, h, [id], r) => {
    const d = dresses.get('dress:' + id) ?? { c: '#eee' };
    const cx = w / 2;
    const gr = g.createLinearGradient(0, 0, 0, h);
    gr.addColorStop(0, d.c);
    gr.addColorStop(0.45, d.c);
    gr.addColorStop(1, d.c2 ?? d.c);
    g.fillStyle = gr;
    g.fillRect(0, 0, w, h);
    // soft pencil folds
    for (let i = 0; i < 26; i++) {
      const x = r() * w;
      g.globalAlpha = 0.1;
      line(g, d.folds ?? '#5b3b25', 1.5 + r() * 3, x, h * (0.45 + r() * 0.2), x + (r() - 0.5) * 12, h);
      g.globalAlpha = 1;
    }
    if (d.motif) for (let i = 0; i < 64; i++) {
      const row = (i / 8) | 0, x = ((i % 8) + (row % 2) * 0.5) * (w / 8) + 12, y = 40 + row * 44;
      if (d.motifKind === 'dot') dot(g, d.motif, x, y, 3.5);
      else if (d.motifKind === 'paisley') {
        dot(g, d.motif, x, y, 4, 8);
        dot(g, d.c, x, y + 1, 1.8, 4);
      } else if (d.motifKind === 'vine') {
        line(g, d.motif, 2, x - 10, y + 16, x, y, x + 9, y - 14);
        dot(g, d.motif, x + 6, y, 3.4, 6);
        dot(g, d.motif, x - 7, y + 4, 3.4, 6);
      } else flower(g, d.motif, d.c, x, y, 7);
    }
    if (d.front) {
      poly(g, d.front, cx - 10, 0, cx + 10, 0, cx + 34, h, cx - 34, h);
      line(g, INK + '88', 2, cx - 10, 0, cx - 34, h);
      line(g, INK + '88', 2, cx + 10, 0, cx + 34, h);
    }
    if (d.sides) for (const s of [-1, 1]) {
      const x = cx + s * 52;
      fill(g, d.sides, x - 8, h * 0.44, 16, h);
      for (let y = h * 0.44; y < h; y += 14) diamond(g, d.c, x, y + 6, 4.5, 5);
    }
    if (d.band) {
      const s = d.front ? [-1, 1] : [0];
      for (const q of s) {
        for (let y = 0; y < h; y += 10) {
          const x = cx + q * (10 + (y / h) * 24);
          fill(g, d.band, x - (q ? 5 : 8), y, q ? 10 : 16, 10.5);
          dot(g, q ? d.c : shade(d.band, -0.4), x, y + 5, 2.2);
        }
      }
    }
    if (d.placket) {
      line(g, d.placket, 3, cx - 8, 0, cx - 8, h * 0.27, cx, h * 0.3, cx + 8, h * 0.27, cx + 8, 0);
      for (let i = 0; i < 4; i++) dot(g, shade(d.placket, -0.2), cx, 18 + i * 24, 2.6);
    }
    if (d.chest) {
      const c2 = d.chest2 ?? shade(d.chest, 0.4);
      g.fillStyle = d.chest;
      g.beginPath();
      g.moveTo(cx - 34, 26);
      g.lineTo(cx + 34, 26);
      g.lineTo(cx + 34, 120);
      g.lineTo(cx, 146);
      g.lineTo(cx - 34, 120);
      g.fill();
      for (let y = 0; y < 5; y++) for (let x = -2; x <= 2; x++) diamond(g, c2, cx + x * 14, 40 + y * 18, 5, 6.5);
      line(g, c2, 2.5, cx - 30, 30, cx - 30, 118, cx, 140, cx + 30, 118, cx + 30, 30);
    }
    if (d.hem) {
      const H = 46;
      fill(g, d.hem, 0, h - H, w, H);
      const c2 = d.hem2 ?? shade(d.hem, 0.5);
      line(g, c2, 3, 0, h - H + 4, w, h - H + 4);
      if (d.motifKind === 'flower' || d.hem2 === '#f6e6c8') for (let x = 16; x < w; x += 32) flower(g, c2, d.hem, x, h - H / 2, 11);
      else {
        zig(g, c2, 3, h - H / 2, 9, 12, 0, w);
        for (let x = 12; x < w; x += 24) diamond(g, c2, x, h - H / 2, 4);
      }
      line(g, c2, 3, 0, h - 5, w, h - 5);
    }
  }],
  plate: [128, 128, (g, _w, _h, [c = '#2f6a9c', bg = '#f8f0dc']) => {
    fill(g, bg);
    dot(g, c, 64, 64, 62);
    dot(g, bg, 64, 64, 54);
    for (let i = 0; i < 12; i++) {
      const a = (i / 12) * 6.283;
      dot(g, c, 64 + Math.cos(a) * 44, 64 + Math.sin(a) * 44, 5);
    }
    star8(g, c, 64, 64, 30);
    star8(g, bg, 64, 64, 20);
    flower(g, c, '#d9913c', 64, 64, 13, 6);
  }],
  basket: [128, 128, (g, _w, _h, [c = '#c9853f', c2 = '#7d3a2c', c3 = '#f0d9a8']) => {
    fill(g, c);
    [60, 50, 40, 30, 20, 10].forEach((r, i) => dot(g, [c, c2, c3, c, c2, c3][i], 64, 64, r));
    for (let i = 0; i < 28; i++) {
      const a = (i / 28) * 6.283;
      line(g, 'rgba(70,40,20,.28)', 1.6, 64, 64, 64 + Math.cos(a) * 62, 64 + Math.sin(a) * 62);
    }
  }],
  pic: [192, 192, (g, w, h, [n = '0']) => {
    fill(g, '#f6ecd2');
    const k = +n;
    if (k === 0) {
      line(g, '#5f8a5a', 5, 96, 168, 96, 90);
      dot(g, '#6fa09a', 74, 138, 24, 12);
      dot(g, '#6fa09a', 120, 126, 24, 12);
      flower(g, '#e0875f', '#f0b35a', 96, 76, 38, 7);
    } else if (k === 1) {
      fill(g, '#cfe0d6', 0, 0, w, 110);
      dot(g, '#f0b35a', 138, 44, 18);
      poly(g, '#a8b88c', 0, 120, 60, 60, 120, 110, 192, 70, 192, 192, 0, 192);
      poly(g, '#7f9a62', 0, 150, 90, 120, 192, 150, 192, 192, 0, 192);
    } else if (k === 2) {
      star8(g, '#3f7f88', 96, 96, 78);
      star8(g, '#f6ecd2', 96, 96, 60);
      star8(g, '#c4683e', 96, 96, 44);
      star8(g, '#f0c060', 96, 96, 22);
    } else if (k === 3) {
      fill(g, '#f3cf9a', 0, 0, w, 120);
      fill(g, '#d9a661', 0, 120, w, h);
      line(g, '#7d5230', 8, 92, 150, 100, 76);
      for (let i = 0; i < 7; i++) {
        const a = Math.PI + (i / 6) * Math.PI;
        g.strokeStyle = '#5d8a4f';
        g.lineWidth = 8;
        g.beginPath();
        g.moveTo(100, 76);
        g.quadraticCurveTo(100 + Math.cos(a) * 30, 54, 100 + Math.cos(a) * 52, 76 + Math.sin(a) * 14 + 16);
        g.stroke();
      }
    } else if (k === 4) {
      fill(g, '#f4e8cc');
      poly(g, '#8a9aa0', 30, 130, 96, 44, 162, 130);
      poly(g, '#fbf6ea', 74, 73, 96, 44, 118, 73, 106, 82, 96, 72, 86, 84);
      dot(g, '#c9523f', 146, 46, 15);
      for (let i = 0; i < 3; i++) line(g, '#8a9aa0', 2, 20, 146 + i * 10, 172, 146 + i * 10);
    } else {
      line(g, '#7d5a3c', 9, 96, 168, 92, 110, 104, 86);
      for (const [x, y, q] of [[70, 84, 26], [110, 66, 32], [134, 96, 22], [92, 100, 24]]) dot(g, '#7f9a62', x, y, q, q * 0.75);
      for (const [x, y] of [[70, 86], [112, 62], [130, 98], [96, 82]]) dot(g, '#4a5a34', x, y, 4);
    }
  }],
  scroll: [128, 256, (g, w, h) => {
    fill(g, '#d9c48c');
    fill(g, '#fbf5e4', 12, 30, w - 24, h - 60);
    for (let i = 0; i < 4; i++) {
      g.strokeStyle = '#5d7a52';
      g.lineWidth = 5;
      g.beginPath();
      g.moveTo(40 + i * 14, 210);
      g.quadraticCurveTo(44 + i * 10, 140, 36 + i * 20, 70 + i * 10);
      g.stroke();
      dot(g, '#5d7a52', 34 + i * 20, 90 + i * 12, 12, 4);
    }
    fill(g, '#c0463a', 90, 200, 12, 12);
  }],
  screen: [512, 256, (g, w, h) => {
    fill(g, '#f5ead0');
    for (let i = 0; i < 4; i++) {
      const x = i * 128 + 64;
      g.strokeStyle = '#6b4a34';
      g.lineWidth = 7;
      g.beginPath();
      g.moveTo(x - 30, h);
      g.quadraticCurveTo(x + 10, 170, x - 12 + i * 8, 90);
      g.stroke();
      for (let k = 0; k < 6; k++) flower(g, k % 2 ? '#e79aa6' : '#f2c0c4', '#e0a040', x - 34 + ((k * 31) % 76), 60 + ((k * 43) % 110), 12);
      line(g, '#7a5132', 6, i * 128, 0, i * 128, h);
    }
    void w;
  }],
  page: [128, 128, (g, w) => {
    fill(g, '#fdf7e6');
    for (let i = 0; i < 9; i++) line(g, 'rgba(90,70,60,.5)', 2.4, 14, 18 + i * 12, w - 14 - ((i * 17) % 34), 18 + i * 12);
  }],
  note: [64, 64, (g, w, h, [c = '#f3cf63']) => {
    fill(g, c);
    for (let i = 0; i < 4; i++) line(g, 'rgba(90,60,40,.55)', 2.2, 10, 18 + i * 10, w - 12 - i * 5, 18 + i * 10);
    void h;
  }],
  clock: [256, 256, (g, w) => {
    fill(g, '#fbf4e0');
    for (let i = 0; i < 12; i++) {
      const a = (i / 12) * 6.283;
      const r0 = i % 3 ? 100 : 90;
      line(g, INK, i % 3 ? 4 : 8, w / 2 + Math.cos(a) * r0, 128 + Math.sin(a) * r0, w / 2 + Math.cos(a) * 112, 128 + Math.sin(a) * 112);
    }
  }],
  tv: [128, 96, (g, w, h, [n = '0'], r) => {
    const k = +n;
    if (k === 0) return fill(g, '#39434a');
    if (k === 1) {
      fill(g, '#9fd0d8');
      fill(g, '#e9c987', 0, 62, w, 40);
      poly(g, '#c99850', 20, 64, 52, 22, 84, 64);
      poly(g, '#b8823f', 66, 64, 92, 36, 118, 64);
      dot(g, '#f6d873', 104, 18, 9);
    } else if (k === 2) {
      fill(g, '#5aa05a');
      line(g, '#f4f4e6', 2, 64, 0, 64, h);
      g.strokeStyle = '#f4f4e6';
      g.beginPath();
      g.arc(64, 48, 18, 0, 7);
      g.stroke();
      dot(g, '#fff', 84, 60, 5);
      for (let i = 0; i < 6; i++) fill(g, i % 2 ? '#c03a3f' : '#2f5f9c', 14 + i * 18, 20 + ((i * 31) % 54), 6, 10);
    } else for (let i = 0; i < 700; i++) fill(g, `hsl(30 10% ${20 + r() * 70}%)`, r() * w, r() * h, 4, 3);
  }],
  laptop: [192, 128, (g, w, h, [n = '1']) => {
    if (n === '0') return fill(g, '#34404a');
    fill(g, '#eef2ea');
    fill(g, '#9fc7bf', 0, 0, w, 16);
    for (let i = 0; i < 5; i++) {
      fill(g, i < 3 ? '#7fb38e' : '#cfd6cc', 150, 30 + i * 18, 12, 12);
      fill(g, '#b9c2ba', 30 + ((i * 23) % 40), 33 + i * 18, 110 - ((i * 23) % 40), 6);
    }
    void h;
  }],
  viewday: [256, 256, (g, w, h) => {
    const s = g.createLinearGradient(0, 0, 0, h);
    s.addColorStop(0, '#a9d6e0');
    s.addColorStop(0.55, '#f6efd2');
    g.fillStyle = s;
    g.fillRect(0, 0, w, h);
    for (const [x, y, r] of [[60, 50, 22], [86, 56, 16], [180, 76, 18], [200, 80, 13]]) dot(g, 'rgba(255,252,240,.85)', x, y, r * 1.5, r * 0.7);
    for (let i = 0; i < 9; i++) dot(g, i % 2 ? '#a3b96a' : '#8aa858', i * 32, 160 + (i % 3) * 8, 32, 26);
    fill(g, '#b9c775', 0, 172, w, 84);
    for (let i = 0; i < 9; i++) dot(g, '#7f9d4c', (i * 61) % w, 190 + ((i * 29) % 60), 14, 7);
  }],
  viewnight: [256, 256, (g, w, h, _a, r) => {
    const s = g.createLinearGradient(0, 0, 0, h);
    s.addColorStop(0, '#26366b');
    s.addColorStop(0.6, '#5a5490');
    s.addColorStop(1, '#8f6a8c');
    g.fillStyle = s;
    g.fillRect(0, 0, w, h);
    for (let i = 0; i < 40; i++) dot(g, '#fbf0c8', r() * w, r() * h * 0.6, 0.8 + r() * 1.6);
    dot(g, '#fbe59a', 168, 62, 27);
    dot(g, '#2c3b70', 157, 55, 24);
    for (let i = 0; i < 9; i++) dot(g, i % 2 ? '#3d4868' : '#343e5e', i * 32, 196 + (i % 3) * 12, 34, 30);
    fill(g, '#343e5e', 0, 214, w, 50);
  }],
  paper: [512, 512, (g, w, h, _a, r) => {
    fill(g, '#faf1de');
    blotch(g, r, 14, '#ecd3ac', 0.06, 90);
    blotch(g, r, 10, '#fffaf0', 0.16, 90);
    for (let i = 0; i < 4; i++) line(g, 'rgba(140,165,182,.55)', 2.4, 0, i * 128 + 64, w, i * 128 + 64);
    for (let i = 0; i < 7; i++) dot(g, 'rgba(205,160,80,.28)', r() * w, r() * h, 1.5 + r() * 2.5);
  }],
  /* ---------- sprites ---------- */
  glow: [128, 128, (g) => {
    g.clearRect(0, 0, 128, 128);
    const s = g.createRadialGradient(64, 64, 0, 64, 64, 64);
    s.addColorStop(0, 'rgba(255,236,190,.95)');
    s.addColorStop(0.25, 'rgba(255,214,140,.42)');
    s.addColorStop(0.6, 'rgba(255,196,110,.11)');
    s.addColorStop(1, 'rgba(255,190,100,0)');
    g.fillStyle = s;
    g.fillRect(0, 0, 128, 128);
  }],
  puff: [64, 64, (g) => {
    g.clearRect(0, 0, 64, 64);
    const s = g.createRadialGradient(32, 32, 0, 32, 32, 32);
    s.addColorStop(0, 'rgba(255,252,244,.75)');
    s.addColorStop(0.6, 'rgba(255,250,238,.3)');
    s.addColorStop(1, 'rgba(255,250,238,0)');
    g.fillStyle = s;
    g.fillRect(0, 0, 64, 64);
  }],
  heart: [64, 64, (g, _w, _h, [c = '#dd6f78']) => {
    g.clearRect(0, 0, 64, 64);
    g.beginPath();
    g.moveTo(32, 56);
    g.bezierCurveTo(2, 34, 8, 8, 24, 10);
    g.bezierCurveTo(30, 11, 32, 18, 32, 20);
    g.bezierCurveTo(32, 18, 34, 11, 40, 10);
    g.bezierCurveTo(56, 8, 62, 34, 32, 56);
    g.fillStyle = c;
    g.fill();
    g.strokeStyle = '#8c3a3f';
    g.lineWidth = 3.5;
    g.stroke();
  }],
  star: [64, 64, (g, _w, _h, [c = '#f6cf62']) => {
    g.clearRect(0, 0, 64, 64);
    g.beginPath();
    for (let i = 0; i < 8; i++) {
      const a = (i * Math.PI) / 4 - Math.PI / 2, q = i % 2 ? 8 : 28;
      g.lineTo(32 + Math.cos(a) * q, 32 + Math.sin(a) * q);
    }
    g.closePath();
    g.fillStyle = c;
    g.fill();
    g.strokeStyle = '#9a6b2a';
    g.lineWidth = 2.5;
    g.stroke();
  }],
  leaf: [64, 64, (g, _w, _h, [c = '#86a35a']) => {
    g.clearRect(0, 0, 64, 64);
    g.beginPath();
    g.moveTo(10, 54);
    g.quadraticCurveTo(8, 14, 54, 10);
    g.quadraticCurveTo(54, 52, 10, 54);
    g.fillStyle = c;
    g.fill();
    g.strokeStyle = INK;
    g.lineWidth = 2.5;
    g.stroke();
    line(g, INK, 2, 10, 54, 44, 20);
  }],
  zz: [64, 64, (g) => {
    g.clearRect(0, 0, 64, 64);
    line(g, '#5f7f92', 7, 16, 16, 46, 16, 16, 48, 48, 48);
  }],
  tone: [64, 64, (g, _w, _h, [c = '#3f7f78']) => {
    g.clearRect(0, 0, 64, 64);
    dot(g, c, 22, 48, 10, 8);
    line(g, c, 5, 31, 48, 31, 12, 50, 18, 50, 28);
  }],
  drop: [64, 64, (g, _w, _h, [c = '#8fc6d6']) => {
    g.clearRect(0, 0, 64, 64);
    dot(g, c, 32, 36, 14, 18);
    dot(g, '#eafaff', 27, 30, 4, 6);
  }],
};

const cache = new Map<string, THREE.Texture>();

export function paintTo(g: G, key: string) {
  const [name, ...args] = key.split(':');
  const p = P[name];
  if (!p) throw new Error('unknown texture ' + name);
  g.lineCap = 'round';
  g.lineJoin = 'round';
  p[2](g, p[0], p[1], args, rng(hash(key)));
}

export function tex(key: string): THREE.Texture {
  let t = cache.get(key);
  if (t) return t;
  const p = P[key.split(':')[0]];
  const cv = document.createElement('canvas');
  cv.width = p[0];
  cv.height = p[1];
  paintTo(cv.getContext('2d')!, key);
  t = new THREE.CanvasTexture(cv);
  t.colorSpace = THREE.SRGBColorSpace;
  t.wrapS = t.wrapT = THREE.RepeatWrapping;
  t.anisotropy = 4;
  cache.set(key, t);
  return t;
}

/** country card that lies under each house, with the country title written on it */
export function cardTexture(num: string, name: string, house: string, arab: boolean) {
  const cv = document.createElement('canvas');
  cv.width = 768;
  cv.height = 832;
  const g = cv.getContext('2d')!;
  const edge = arab ? '#dcc6a6' : '#b4cdbd';
  const ink = arab ? '#8a4526' : '#37594a';
  g.fillStyle = '#fffcf3';
  g.beginPath();
  g.roundRect(12, 12, 744, 808, 54);
  g.fill();
  g.strokeStyle = edge;
  g.lineWidth = 9;
  g.stroke();
  line(g, edge, 4, 50, 684, 718, 684);
  g.direction = 'rtl';
  g.textBaseline = 'middle';
  g.textAlign = 'right';
  g.fillStyle = ink;
  g.font = '700 100px "Aref Ruqaa", serif';
  g.fillText(`${num}. ${name}`, 716, 744);
  g.textAlign = 'left';
  g.fillStyle = '#6f594a';
  g.font = '600 46px "Playpen Sans Arabic", sans-serif';
  g.fillText(house, 52, 756);
  const t = new THREE.CanvasTexture(cv);
  t.colorSpace = THREE.SRGBColorSpace;
  t.anisotropy = 8;
  return t;
}
