// Synthesizes the UI sound set of each UI style (TASK U2) into godot/assets/audio/ui/<style>/<event>.wav.
// Pure procedural DSP (no samples, nothing downloaded): sines, noise, simple filters and envelopes.
//   node tools/render_ui_sounds.mjs
// Events: hover, click, confirm, back, open, toast, error, crack (boss phase break). Mono 22.05 kHz 16-bit.
import fs from 'node:fs';
import path from 'node:path';

const RATE = 22050;
const out = path.resolve(new URL('../godot/assets/audio/ui/', import.meta.url).pathname);
let seed = 1;
const rnd = () => ((seed = (seed * 1103515245 + 12345) & 0x7fffffff) / 0x7fffffff) * 2 - 1;

const buf = (sec) => new Float32Array(Math.ceil(sec * RATE));
const env = (t, a, d) => (t < a ? t / a : Math.exp(-(t - a) / d));
// add a sine whose frequency glides f0 -> f1, envelope attack a / decay d, starting at `at` seconds
function tone(b, { f0, f1 = f0, at = 0, a = 0.002, d = 0.05, amp = 0.5, len = 0.3, shape = 'sine' }) {
  let ph = 0;
  const n0 = Math.floor(at * RATE);
  for (let i = 0; i < len * RATE && n0 + i < b.length; i++) {
    const t = i / RATE;
    const f = f0 + (f1 - f0) * Math.min(1, t / len);
    ph += (2 * Math.PI * f) / RATE;
    let s = Math.sin(ph);
    if (shape === 'square') s = Math.sign(s) * 0.6;
    if (shape === 'saw') s = ((ph / Math.PI) % 2) - 1;
    b[n0 + i] += s * env(t, a, d) * amp;
  }
}
// metallic hit: inharmonic partials
function metal(b, { f, at = 0, d = 0.08, amp = 0.4 }) {
  [[1, 1], [2.76, 0.6], [5.4, 0.4], [8.93, 0.25]].forEach(([k, g]) => tone(b, { f0: f * k, at, d: d / Math.sqrt(k), amp: amp * g, len: d * 6 }));
}
// filtered noise: state-variable band/low pass whose cutoff glides c0 -> c1
function noise(b, { at = 0, len = 0.2, a = 0.005, d = 0.08, c0 = 2000, c1 = c0, q = 0.7, amp = 0.4, mode = 'band', grain = 0 }) {
  let low = 0, band = 0;
  const n0 = Math.floor(at * RATE);
  for (let i = 0; i < len * RATE && n0 + i < b.length; i++) {
    const t = i / RATE;
    const c = c0 + (c1 - c0) * (t / len);
    const f = 2 * Math.sin((Math.PI * Math.min(c, RATE / 4)) / RATE);
    const x = rnd();
    low += f * band; const high = x - low - q * band; band += f * high;
    let s = mode === 'low' ? low : mode === 'high' ? high : band;
    if (grain > 0) s *= 0.5 + 0.5 * Math.abs(Math.sin(t * grain + Math.sin(t * grain * 0.37) * 3)); // paper crackle
    b[n0 + i] += s * env(t, a, d) * amp;
  }
}
function crush(b, step) { for (let i = 0; i < b.length; i++) b[i] = b[i - (i % step)]; }
function save(file, b) {
  let peak = 0, sq = 0; for (const s of b) { peak = Math.max(peak, Math.abs(s)); sq += s * s; }
  const rms = Math.sqrt(sq / b.length);
  const g = peak > 0 ? Math.min(0.85 / peak, 0.13 / rms) : 1; // even loudness across styles, no clipping
  const n = b.length;
  const data = Buffer.alloc(44 + n * 2);
  data.write('RIFF', 0); data.writeUInt32LE(36 + n * 2, 4); data.write('WAVE', 8); data.write('fmt ', 12);
  data.writeUInt32LE(16, 16); data.writeUInt16LE(1, 20); data.writeUInt16LE(1, 22); data.writeUInt32LE(RATE, 24);
  data.writeUInt32LE(RATE * 2, 28); data.writeUInt16LE(2, 32); data.writeUInt16LE(16, 34); data.write('data', 36); data.writeUInt32LE(n * 2, 40);
  for (let i = 0; i < n; i++) {
    const fade = Math.min(1, (n - i) / (RATE * 0.004)); // no click at the end
    data.writeInt16LE(Math.round(Math.max(-1, Math.min(1, b[i] * g * fade)) * 32767), 44 + i * 2);
  }
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, data);
}

const SETS = {
  // punchy metallic hits and whooshes
  arena_edge: {
    hover: () => { const b = buf(0.07); noise(b, { len: 0.06, c0: 6000, d: 0.012, amp: 0.3, mode: 'high' }); metal(b, { f: 2400, d: 0.02, amp: 0.25 }); return b; },
    click: () => { const b = buf(0.18); metal(b, { f: 900, d: 0.05, amp: 0.5 }); tone(b, { f0: 160, f1: 70, d: 0.04, amp: 0.6, len: 0.1 }); return b; },
    confirm: () => { const b = buf(0.35); noise(b, { len: 0.18, c0: 800, c1: 5000, a: 0.06, d: 0.05, amp: 0.35, q: 0.4 }); metal(b, { f: 1050, at: 0.07, d: 0.09, amp: 0.5 }); metal(b, { f: 1575, at: 0.13, d: 0.12, amp: 0.45 }); return b; },
    back: () => { const b = buf(0.25); noise(b, { len: 0.22, c0: 5000, c1: 500, a: 0.01, d: 0.08, amp: 0.5, q: 0.35 }); metal(b, { f: 700, at: 0.02, d: 0.03, amp: 0.25 }); return b; },
    open: () => { const b = buf(0.4); noise(b, { len: 0.3, c0: 500, c1: 6000, a: 0.15, d: 0.06, amp: 0.5, q: 0.3 }); metal(b, { f: 620, at: 0.17, d: 0.1, amp: 0.5 }); tone(b, { f0: 110, f1: 60, at: 0.17, d: 0.06, amp: 0.5, len: 0.15 }); return b; },
    toast: () => { const b = buf(0.45); metal(b, { f: 1760, d: 0.14, amp: 0.45 }); metal(b, { f: 2640, at: 0.06, d: 0.12, amp: 0.3 }); return b; },
    error: () => { const b = buf(0.3); tone(b, { f0: 120, at: 0, d: 0.06, amp: 0.4, len: 0.11, shape: 'square' }); tone(b, { f0: 105, at: 0.13, d: 0.07, amp: 0.4, len: 0.13, shape: 'square' }); metal(b, { f: 400, d: 0.03, amp: 0.2 }); return b; },
    crack: () => { const b = buf(0.8); noise(b, { len: 0.5, c0: 3000, c1: 900, d: 0.09, amp: 0.7, q: 0.5 }); tone(b, { f0: 90, f1: 40, d: 0.18, amp: 0.8, len: 0.45 }); for (let k = 0; k < 5; k++) metal(b, { f: 1800 + k * 530, at: 0.04 + k * 0.05, d: 0.04, amp: 0.25 }); return b; },
  },
  // paper rustle, soft wood/brush taps, a small bell
  sky_scroll: {
    hover: () => { const b = buf(0.09); noise(b, { len: 0.08, c0: 3500, a: 0.01, d: 0.025, amp: 0.35, q: 1.2, grain: 900 }); return b; },
    click: () => { const b = buf(0.15); tone(b, { f0: 820, f1: 760, d: 0.025, amp: 0.5, len: 0.1 }); tone(b, { f0: 1640, d: 0.012, amp: 0.25, len: 0.05 }); noise(b, { len: 0.02, c0: 2500, d: 0.005, amp: 0.3 }); return b; },
    confirm: () => { const b = buf(0.9); tone(b, { f0: 780, d: 0.02, amp: 0.45, len: 0.08 }); [[1, 1], [2.0, 0.4], [3.01, 0.25], [4.2, 0.12]].forEach(([k, g]) => tone(b, { f0: 1320 * k, at: 0.05, d: 0.35 / k, amp: 0.35 * g, len: 0.8 })); return b; },
    back: () => { const b = buf(0.25); noise(b, { len: 0.22, c0: 2400, c1: 700, a: 0.03, d: 0.07, amp: 0.45, q: 1.0, grain: 500 }); return b; },
    open: () => { const b = buf(0.5); noise(b, { len: 0.45, c0: 1500, c1: 4000, a: 0.08, d: 0.14, amp: 0.45, q: 1.1, grain: 1300 }); tone(b, { f0: 520, at: 0.36, d: 0.03, amp: 0.3, len: 0.1 }); return b; },
    toast: () => { const b = buf(1.0); [[1, 1], [2.0, 0.35], [3.01, 0.2]].forEach(([k, g]) => tone(b, { f0: 1568 * k, d: 0.4 / k, amp: 0.35 * g, len: 0.95 })); return b; },
    error: () => { const b = buf(0.3); tone(b, { f0: 300, f1: 280, d: 0.03, amp: 0.55, len: 0.1 }); tone(b, { f0: 260, f1: 240, at: 0.11, d: 0.04, amp: 0.55, len: 0.12 }); noise(b, { len: 0.03, c0: 900, d: 0.008, amp: 0.3 }); return b; },
    crack: () => { const b = buf(0.8); noise(b, { len: 0.08, c0: 2200, d: 0.02, amp: 0.8, q: 0.6 }); for (let k = 0; k < 4; k++) tone(b, { f0: 640 - k * 90, at: k * 0.06, d: 0.03, amp: 0.5, len: 0.08 }); tone(b, { f0: 130, f1: 80, d: 0.15, amp: 0.6, len: 0.4 }); noise(b, { at: 0.1, len: 0.5, c0: 1800, c1: 600, a: 0.02, d: 0.15, amp: 0.3, grain: 700 }); return b; },
  },
  // synthetic blips and chirps
  neon_ki: {
    hover: () => { const b = buf(0.05); tone(b, { f0: 1900, f1: 2100, d: 0.012, amp: 0.35, len: 0.04 }); return b; },
    click: () => { const b = buf(0.1); tone(b, { f0: 900, f1: 1500, d: 0.03, amp: 0.4, len: 0.07, shape: 'square' }); return b; },
    confirm: () => { const b = buf(0.3); [988, 1319, 1976].forEach((f, k) => tone(b, { f0: f, at: k * 0.055, d: 0.05, amp: 0.4, len: 0.12, shape: 'square' })); return b; },
    back: () => { const b = buf(0.15); tone(b, { f0: 1500, f1: 600, d: 0.05, amp: 0.4, len: 0.12, shape: 'square' }); return b; },
    open: () => { const b = buf(0.35); tone(b, { f0: 300, f1: 2200, a: 0.05, d: 0.08, amp: 0.35, len: 0.3 }); tone(b, { f0: 305, f1: 2230, a: 0.05, d: 0.08, amp: 0.25, len: 0.3, shape: 'saw' }); return b; },
    toast: () => { const b = buf(0.35); [1319, 1760, 2637].forEach((f, k) => tone(b, { f0: f, at: k * 0.07, d: 0.06, amp: 0.35, len: 0.14 })); return b; },
    error: () => { const b = buf(0.3); tone(b, { f0: 220, f1: 140, d: 0.1, amp: 0.45, len: 0.25, shape: 'saw' }); tone(b, { f0: 233, f1: 147, d: 0.1, amp: 0.3, len: 0.25, shape: 'square' }); return b; },
    crack: () => { const b = buf(0.7); noise(b, { len: 0.45, c0: 4000, c1: 800, d: 0.12, amp: 0.6, q: 0.3 }); tone(b, { f0: 1800, f1: 90, d: 0.2, amp: 0.5, len: 0.6, shape: 'saw' }); crush(b, 6); return b; },
  },
};

for (const [style, events] of Object.entries(SETS)) {
  for (const [event, make] of Object.entries(events)) {
    seed = event.length * 97 + style.length;
    save(path.join(out, style, `${event}.wav`), make());
  }
}
console.log('UI sounds written to', out);
