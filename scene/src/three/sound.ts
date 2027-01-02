export type Snd = 'pop' | 'wood' | 'metal' | 'chime' | 'cloth' | 'water' | 'paper' | 'cat' | 'leaf' | 'clay' | 'tv' | 'click' | 'pluck' | 'bell' | 'fire' | 'step' | 'door';

let ac: AudioContext | null = null;
let out: GainNode;
let muted = false;
let noiseBuf: AudioBuffer;

export const setMuted = (m: boolean) => {
  muted = m;
};

function ctx() {
  if (!ac) {
    ac = new AudioContext();
    out = ac.createGain();
    out.gain.value = 0.32;
    out.connect(ac.destination);
    noiseBuf = ac.createBuffer(1, ac.sampleRate, ac.sampleRate);
    const d = noiseBuf.getChannelData(0);
    for (let i = 0; i < d.length; i++) d[i] = Math.random() * 2 - 1;
  }
  if (ac.state === 'suspended') void ac.resume();
  return ac;
}

function tone(f: number, d: number, v = 0.5, type: OscillatorType = 'sine', at = 0, f2 = f) {
  const a = ctx();
  const t = a.currentTime + at;
  const o = a.createOscillator();
  const g = a.createGain();
  o.type = type;
  o.frequency.setValueAtTime(f, t);
  if (f2 !== f) o.frequency.exponentialRampToValueAtTime(f2, t + d);
  g.gain.setValueAtTime(0, t);
  g.gain.linearRampToValueAtTime(v, t + 0.006);
  g.gain.exponentialRampToValueAtTime(0.0005, t + d);
  o.connect(g).connect(out);
  o.start(t);
  o.stop(t + d + 0.02);
}

function noise(d: number, v: number, freq: number, q = 1, at = 0, type: BiquadFilterType = 'bandpass', f2 = freq) {
  const a = ctx();
  const t = a.currentTime + at;
  const s = a.createBufferSource();
  s.buffer = noiseBuf;
  const fl = a.createBiquadFilter();
  fl.type = type;
  fl.Q.value = q;
  fl.frequency.setValueAtTime(freq, t);
  fl.frequency.exponentialRampToValueAtTime(f2, t + d);
  const g = a.createGain();
  g.gain.setValueAtTime(0, t);
  g.gain.linearRampToValueAtTime(v, t + d * 0.15);
  g.gain.exponentialRampToValueAtTime(0.0005, t + d);
  s.connect(fl).connect(g).connect(out);
  s.start(t, Math.random() * 0.5);
  s.stop(t + d + 0.02);
}

// hijaz on D, so random taps still sound like one melody
const SCALE = [293.66, 311.13, 369.99, 392, 440, 466.16, 523.25, 587.33];
let step = 0;

const table: Record<Snd, () => void> = {
  pop: () => tone(330, 0.16, 0.4, 'sine', 0, 620),
  click: () => tone(900, 0.05, 0.2, 'triangle'),
  wood: () => {
    tone(190 + Math.random() * 40, 0.12, 0.6, 'triangle', 0, 120);
    noise(0.05, 0.4, 1400, 2);
  },
  step: () => {
    tone(120, 0.08, 0.3, 'sine', 0, 80);
    noise(0.05, 0.14, 700, 1);
  },
  door: () => {
    noise(0.35, 0.18, 420, 6, 0, 'bandpass', 760);
    tone(130, 0.16, 0.5, 'triangle', 0.3, 90);
  },
  clay: () => {
    tone(520, 0.2, 0.35, 'sine', 0, 470);
    tone(1240, 0.1, 0.12);
  },
  metal: () => [660, 1320, 1985, 2790].forEach((f, i) => tone(f, 0.9 - i * 0.15, 0.2 / (i + 1))),
  chime: () => {
    const f = SCALE[step++ % 8] * 2;
    tone(f, 1.3, 0.28);
    tone(f * 2.76, 0.6, 0.08);
  },
  bell: () => [0, 0.5, 1].forEach((t) => {
    tone(587, 1.4, 0.26, 'sine', t);
    tone(1174, 0.9, 0.08, 'sine', t);
  }),
  cloth: () => noise(0.22, 0.28, 900, 0.7, 0, 'bandpass', 380),
  paper: () => {
    noise(0.16, 0.3, 3200, 0.8, 0, 'bandpass', 5200);
    noise(0.14, 0.2, 2600, 0.8, 0.12, 'bandpass', 4200);
  },
  leaf: () => [0, 0.07, 0.15].forEach((t) => noise(0.11, 0.18, 4200, 1.2, t)),
  water: () => {
    for (let i = 0; i < 6; i++) tone(500 + Math.random() * 700, 0.1, 0.18, 'sine', i * 0.07, 900 + Math.random() * 900);
  },
  fire: () => {
    for (let i = 0; i < 7; i++) noise(0.04, 0.35, 1200 + Math.random() * 1800, 3, Math.random() * 0.5);
  },
  tv: () => {
    noise(0.16, 0.18, 5000, 0.4, 0, 'highpass');
    tone(780, 0.12, 0.15, 'square', 0.1);
  },
  cat: () => {
    const a = ctx(), t = a.currentTime;
    const o = a.createOscillator(), f = a.createBiquadFilter(), g = a.createGain();
    o.type = 'sawtooth';
    o.frequency.setValueAtTime(420, t);
    o.frequency.linearRampToValueAtTime(700, t + 0.16);
    o.frequency.linearRampToValueAtTime(430, t + 0.5);
    f.type = 'bandpass';
    f.Q.value = 3;
    f.frequency.setValueAtTime(800, t);
    f.frequency.linearRampToValueAtTime(1900, t + 0.2);
    f.frequency.linearRampToValueAtTime(900, t + 0.5);
    g.gain.setValueAtTime(0, t);
    g.gain.linearRampToValueAtTime(0.4, t + 0.08);
    g.gain.linearRampToValueAtTime(0.0005, t + 0.52);
    o.connect(f).connect(g).connect(out);
    o.start(t);
    o.stop(t + 0.55);
  },
  pluck: () => {
    const f = SCALE[step++ % 8];
    [1, 2, 3, 4.02].forEach((m, i) => tone(f * m, 0.8 / (i * 0.6 + 1), 0.3 / (i + 1), 'triangle'));
  },
};

export function play(s: Snd) {
  if (muted) return;
  try {
    table[s]();
  } catch {
    /* audio is a bonus: the scene works without it */
  }
}
