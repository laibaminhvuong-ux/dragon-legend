"""Layered combat sounds rendered offline from the cached ElevenLabs takes plus synthesized parts (numpy, no network).

Called by `tools/elevenlabs_sfx.py build`. Three jobs:
  polish()  repairs a weak single-take clip: late onset, inaudible sub-only impacts, loops that swell and dip
  HITS      one-shot families with 4+ genuinely different variants (each mixes other takes and other noise)
  LOOPS     seamless loops: every part is circular, so the wrap has no join
Everything is seeded: the same takes give the same files.
"""
import zlib
from pathlib import Path
import numpy as np

RATE = 44100
CACHE = Path(__file__).resolve().parents[1]/'art/elevenlabs/raw'
PEAK = .89            # one-shots are peak-normalized: RMS targets flatten exactly the transient that makes a hit
FINISHER_GAP = .045   # the hole between the finisher's first crack and its boom

# ---------------------------------------------------------------- building blocks

def n(seconds): return int(seconds*RATE)
def t(seconds): return np.arange(n(seconds))/RATE

def band(x, lo=0, hi=0, circular=False):
    """Zero-phase band-pass with soft (4th-order-like) slopes."""
    size = len(x) if circular else len(x)+n(.05)
    f = np.maximum(np.fft.rfftfreq(size, 1/RATE), 1e-3); g = np.ones_like(f)
    if lo: g /= np.sqrt(1+(lo/f)**6)
    if hi: g /= np.sqrt(1+(f/hi)**6)
    return np.fft.irfft(np.fft.rfft(x, size)*g, size)[:len(x)]

def unit(x): return x/max(np.abs(x).max(), 1e-9)
def drive(x, amount): return np.tanh(unit(x)*amount)/np.tanh(amount)

def raw(key):
    return np.frombuffer((CACHE/f'{key}.pcm').read_bytes(), '<i2').reshape(-1, 2).mean(1)/32768

def onset(x, below_db=12):
    """Sample index of the first 1 ms block within `below_db` of the loudest one."""
    env = np.sqrt((x[:len(x)//44*44].reshape(-1, 44)**2).mean(1))
    return int(np.argmax(env >= env.max()*10**(-below_db/20)))*44

def take(key, lo, hi, seconds, pitch=1., skip=0.):
    """A band of a cached take starting at that band's own onset (+skip), resampled by `pitch`."""
    x = band(raw(key), lo, hi)
    x = x[max(0, onset(x)-22)+n(skip):][:int(n(seconds)*pitch)+2]
    out = np.interp(np.arange(int(len(x)/pitch))*pitch, np.arange(len(x)), x)
    return unit(np.pad(out, (0, max(0, n(seconds)-len(out))))[:n(seconds)])

def noise(rng, seconds, lo, hi): return unit(band(rng.standard_normal(n(seconds)), lo, hi))
def decay(x, tau): return x*np.exp(-np.arange(len(x))/RATE/tau)
def swell(x, attack): return x*np.minimum(1, np.arange(len(x))/max(1, n(attack)))**1.5

def drop(seconds, start, end, tau, amp_tau):
    """Pitch-dropping thump; the drive adds harmonics so small speakers still show it."""
    f = end+(start-end)*np.exp(-t(seconds)/tau)
    return drive(np.sin(2*np.pi*np.cumsum(f)/RATE)*np.exp(-t(seconds)/amp_tau), 2.2)

def sweep(rng, seconds, points, width=.45):
    """Noise through a moving resonant band. points = [(time 0..1, Hz)]."""
    size = 1024; hop = 256; x = rng.standard_normal(n(seconds)+size); out = np.zeros(len(x)); win = np.hanning(size)
    f = np.maximum(np.fft.rfftfreq(size, 1/RATE), 20)
    for i in range(0, n(seconds), hop):
        c = np.exp(np.interp(i/n(seconds), [p[0] for p in points], np.log([p[1] for p in points])))
        out[i:i+size] += np.fft.irfft(np.fft.rfft(x[i:i+size]*win)*np.exp(-.5*(np.log(f/c)/width)**2), size)*win
    return unit(out[size//2:size//2+n(seconds)])

def grains(rng, seconds, count, lo, hi, tau, spread=1.):
    """Debris / shards / sparks: short noise ticks, dense first and thinning out."""
    out = np.zeros(n(seconds)+n(.1))
    for _ in range(count):
        at = int(n(seconds)*rng.random()**(1+spread)*.9); c = np.exp(rng.uniform(np.log(lo), np.log(hi)))
        g = decay(np.sin(2*np.pi*c*t(.1)+rng.random()*6)*.6+rng.standard_normal(n(.1))*.4, tau*rng.uniform(.5, 1.5))
        out[at:at+n(.1)] += g*rng.uniform(.3, 1)*(1-at/len(out))
    return unit(out[:n(seconds)])

def mix(seconds, *parts):
    """parts: (signal, gain) or (signal, gain, start seconds). Each part's last quarter fades: no tick where it stops."""
    out = np.zeros(n(seconds))
    for part in parts:
        x, gain, at = (*part, 0.)[:3]; i = n(at); x = x[:len(out)-i]*np.minimum(1, np.arange(min(len(x), len(out)-i), 0, -1)/(len(x)*.25)); out[i:i+len(x)] += x*gain
    return out

def finish(x, fade=.04):
    """DC/sub cleanup, gentle saturation, tail fade, peak normalization."""
    x = drive(band(x, 38), 1.25); k = min(n(fade), len(x)//3)
    x[-k:] *= np.linspace(1, 0, k)**2
    x[:22] *= np.linspace(0, 1, 22)   # 0.5 ms: no click, still instant
    x[0] = 0; return unit(x)*PEAK

# ---------------------------------------------------------------- one-shots: f(rng, v) for variant v

CONTACT = ['impact_light', 'kick', 'guard', 'impact_impact', 'impact_heavy']
RUBBLE = ['heavy_impact', 'demon_impact', 'triad_impact', 'lance_impact', 'wave_impact']
def pick(names, v): return names[v % len(names)]

def crack(rng, v=0, bright=1.):
    return mix(.14, (decay(noise(rng, .14, 1800*bright, 9500), .007+.002*(v % 3)), 1.),
               (decay(noise(rng, .14, 700, 2600*bright), .018), .7),
               (decay(take(pick(CONTACT, v), 900, 9000, .14, 1+.06*(v % 3)), .03), .6))

def body(rng, v, low=1.):
    return mix(.24, (decay(take(pick(CONTACT, v), 220, 4500, .24, low), .06), 1.),
               (drop(.24, (380+25*v)*low, 150*low, .016, .035), .5),
               (decay(noise(rng, .24, 450, 3200), .028), 1.1))

def boom(rng, v, seconds=.6, low=1.):
    return mix(seconds, (drop(seconds, 240*low, (66+4*v)*low, .035, seconds*.2), .8),
               (decay(take(pick(RUBBLE, v), 160, 3500, seconds, low), seconds*.22), .9), (decay(noise(rng, seconds, 250, 2200), .07), .8))

def tail(rng, v, seconds=.9):
    air = decay(swell(sweep(rng, seconds, [(0, 2600), (.3, 1100), (1, 350)], .8), .03), seconds*.28)
    return mix(seconds, (decay(swell(take(pick(RUBBLE, v+1), 220, 7000, seconds, 1-.05*(v % 3), .04), .03), seconds*.3), 1.),
               (air, .7), (grains(rng, seconds, 26, 900, 5200, .012), .35))

def whoosh(rng, seconds, low, high, v):
    env = np.interp(t(seconds)/seconds, [0, .14, .4, 1], [.25, 1, .55, 0])
    return mix(seconds, (sweep(rng, seconds, [(0, low*1.3), (.18, high), (1, low)], .5)*env, 1.),
               (take(pick(['impact_release', 'swing', 'evade_release'], v), 300, 7000, seconds, 1+.08*(v % 3))*env, .45))

def ring(rng, seconds, base, tau):
    """Inharmonic partials: a hard energy surface, no musical pitch."""
    return unit(sum(decay(np.sin(2*np.pi*base*r*rng.uniform(.97, 1.03)*t(seconds)), tau/(1+.4*i))/(1+.5*i)
                    for i, r in enumerate([1, 1.83, 2.71, 3.94, 5.3])))

HITS = {
    'hit_crack': (6, lambda r, v: crack(r, v)),
    'impact_impact': (5, lambda r, v: mix(.24, (body(r, v), 1.), (crack(r, v+2), .35))),
    'impact_light': (4, lambda r, v: mix(.2, (body(r, v, 1.25), .9), (crack(r, v, 1.15), .6))),
    'kick': (4, lambda r, v: mix(.26, (body(r, v+1, .88), 1.), (crack(r, v+1, .9), .55))),
    'impact_heavy': (5, lambda r, v: mix(.6, (boom(r, v), 1.), (body(r, v, .8), .6), (crack(r, v, .85), .5))),
    'finisher_boom': (4, lambda r, v: mix(1.5, (crack(r, v, 1.1), .9), (boom(r, v, 1.1, .8), 1., FINISHER_GAP),
                                         (crack(r, v+3, .8), .8, FINISHER_GAP), (tail(r, v, 1.35), .5, FINISHER_GAP))),
    'blast_impact': (4, lambda r, v: mix(.6, (crack(r, v, 1.1), .9), (boom(r, v, .45, 1.35), .8), (decay(take('needle_impact', 1200, 9000, .5, .9+.06*v), .08), .4),
                                         (grains(r, .55, 26, 1600, 7500, .007), .35, .01))),
    'hit_tail': (4, lambda r, v: tail(r, v)),
    'guard': (4, lambda r, v: mix(.38, (crack(r, v, .9), .8), (body(r, v+2, 1.1), .5), (ring(r, .38, 610+45*v, .05), .45),
                                  (decay(take('shield_impact', 500, 8000, .38, 1+.05*v), .08), .5))),
    'guard_break': (4, lambda r, v: mix(1.1, (crack(r, v), 1.), (boom(r, v, .6, 1.1), .7), (ring(r, .6, 880+60*v, .11), .35),
                                        (grains(r, 1., 70, 2200, 9000, .02), .8, .012), (decay(take('disc_impact', 1200, 9000, .7), .15), .4))),
    'ground_slam': (4, lambda r, v: mix(1.4, (crack(r, v, .7), .7), (boom(r, v, .9, .85), 1.), (decay(take('landing', 120, 7000, .7, .9+.05*v), .2), .7),
                                        (grains(r, 1.3, 60, 400, 3200, .022), .5, .03), (tail(r, v+2, 1.2), .45, .02))),
    'landing': (4, lambda r, v: mix(.5, (body(r, v, .8), .9), (decay(take('landing', 150, 7000, .5, .95+.05*v), .1), .8), (decay(noise(r, .5, 400, 5000), .05), .35),
                                    (grains(r, .45, 18, 700, 4200, .01), .25, .02))),
    'swing': (5, lambda r, v: whoosh(r, .2, 700+90*v, 3600+280*v, v)),
    'swing_heavy': (4, lambda r, v: whoosh(r, .36, 260+30*v, 1700+160*v, v)),
    'dash': (4, lambda r, v: mix(.42, (whoosh(r, .42, 420, 4200+250*v, v), 1.), (drop(.2, 260, 90, .03, .05), .5), (decay(noise(r, .3, 2500, 9000), .02), .4))),
    'vanish': (4, lambda r, v: mix(.3, (sweep(r, .3, [(0, 7500), (.35, 2400+200*v), (1, 700)], .35)*np.exp(-t(.3)/.07), 1.),
                                   (decay(take('evade_impact', 1500, 9000, .3), .05), .4), (decay(noise(r, .1, 400, 1500), .012), .5))),
    'beam_end': (4, lambda r, v: mix(.8, (sweep(r, .8, [(0, 4200), (.4, 1200), (1, 260)], .6)*np.exp(-t(.8)/.2), 1.),
                                     (decay(take('wave_release', 200, 5000, .8, 1.05-.05*v), .16), .8), (grains(r, .7, 24, 1800, 7000, .008), .3))),
    'clash': (4, lambda r, v: mix(1.2, (crack(r, v), 1.), (boom(r, v, .8), .9), (decay(take('triad_release', 700, 8000, 1., 1+.05*v), .2), .6),
                                  (grains(r, 1.1, 60, 1800, 8500, .006, .5), .5), (tail(r, v, 1.1), .4))),
    'transform_build': (2, lambda r, v: build_up(r, v)),
}

def build_up(rng, v):
    """1.8 s of rising tension; the cue stops dead so the burst can answer it."""
    s = 1.8; u = t(s)/s
    flutter = 1-.45*(1+np.sin(2*np.pi*np.cumsum(7+17*u)/RATE))/2
    roar = take('transform_charge', 90, 6000, s, 1+.1*v)
    x = sweep(rng, s, [(0, 320), (1, 4200)], .5)*flutter+roar*(.4+.6*u)*.8+grains(rng, s, 60, 1500, 7000, .008)[::-1]*.4   # not mix(): no fade
    return x*(.12+.88*u**1.6)

# ---------------------------------------------------------------- loops (circular)

LOOP = 2.5   # seconds taken from a 3 s take; the other 0.5 s is the crossfade

def level(x, window=.25, strength=1.):
    """Even out slow swells: divide by the circular envelope."""
    f = np.fft.rfftfreq(len(x), 1/RATE)
    env = np.sqrt(np.maximum(np.fft.irfft(np.fft.rfft(x**2)*np.exp(-.5*(f*window)**2*6), len(x)), 1e-9))
    return x/np.maximum(env/env.mean(), .05)**strength

def bed(key, lo, hi, repeat=1):
    x = unit(raw(key)); a = n(LOOP); k = n(3.)-a-64; out = x[:a].copy(); w = (np.arange(k)+.5)/k
    out[:k] = x[a:a+k]*np.sqrt(1-w)+x[:k]*np.sqrt(w)
    return np.tile(rms1(level(band(out, lo, hi, True))), repeat)

def rms1(x): return x/np.sqrt((x**2).mean())
def ring_noise(rng, seconds, lo, hi): return rms1(band(rng.standard_normal(n(seconds)), lo, hi, True))
def flutter(rng, seconds, lo, hi, depth):
    """Slow random movement (flame licks, gusts), circular like the rest."""
    return 1+depth*np.clip(ring_noise(rng, seconds, lo, hi), -1.8, 1.8)/1.8

S2 = LOOP*2
LOOPS = {
    'charge_loop': lambda r: bed('transform_charge', 90, 5000, 2)*.8+bed('charge_loop', 90, 4000, 2)*.6+ring_noise(r, S2, 500, 5000)*flutter(r, S2, 6, 14, .5)*.45,
    'charge_high': lambda r: bed('flash_charge', 900, 9000, 2)*.8+bed('triad_charge', 1500, 9000, 2)*.4+ring_noise(r, S2, 2200, 6500)*flutter(r, S2, 9, 20, .6)*.4,
    'aura_calm': lambda r: ring_noise(r, S2, 350, 2600)*flutter(r, S2, .4, 1.6, .35)+bed('heal_charge', 700, 7000, 2)*.3+bed('focus_charge', 120, 1500, 2)*.4,
    'aura_strong': lambda r: ring_noise(r, S2, 140, 2400)*flutter(r, S2, 7, 13, .55)+bed('transform_charge', 90, 5000, 2)*.8+ring_noise(r, S2, 2500, 8000)*flutter(r, S2, 9, 18, .7)*.25,
    'beam_loop': lambda r: bed('wave_charge', 250, 8000, 2)*.6+bed('galick_charge', 90, 3000, 2)*.6+ring_noise(r, S2, 600, 6500)*flutter(r, S2, 14, 28, .4)*.8,
    'clash_loop': lambda r: bed('demon_charge', 300, 8000, 2)*.8+bed('lance_charge', 150, 6000, 2)*.6+ring_noise(r, S2, 900, 7500)*flutter(r, S2, 16, 34, .8)*.8,
    'wind_loop': lambda r: ring_noise(r, S2, 260, 1400)*flutter(r, S2, .4, 2, .3)+ring_noise(r, S2, 1400, 5000)*flutter(r, S2, .8, 4, .4)*.35,
}

def seed(key, v=0): return np.random.default_rng(zlib.crc32(f'{key}:{v}'.encode()))
def one_shot(key, v): return finish(HITS[key][1](seed(key, v), v))
def loop(key): return level(LOOPS[key](seed(key)), .4, .5)
FAMILIES = {**HITS, **LOOPS}

# ---------------------------------------------------------------- repair of single-take clips

def polish(key, x, is_loop):
    """A healthy clip comes back untouched."""
    x = np.asarray(x)
    if is_loop:
        e = np.sqrt((x[:len(x)//2205*2205].reshape(-1, 2205)**2).mean(1))
        if 20*np.log10(e.max()/max(e.min(), 1e-6)) > 6: x = level(level(band(x, 60, 0, True), .1), .1)
        return list(map(float, x))
    p = np.abs(np.fft.rfft(x*np.hanning(len(x))))**2; f = np.fft.rfftfreq(len(x), 1/RATE)
    impact = key.endswith('_impact'); dull = impact and (f*p).sum()/p.sum() < 350   # energy below what small speakers play
    start = max(onset(x), onset(band(x, 500, 9000)) if dull else 0); limit = n(.006 if impact else .04)
    if start > limit:
        x = x[start-limit//2:].copy(); k = limit//2; x[:k] *= np.linspace(0, 1, k)
    if dull:
        r = seed(key); top = np.abs(x).max()
        low = band(x, 65); high = band(x, 500, 9000)
        x = drive(mix(len(x)/RATE, (unit(low), .45), (drive(high, 2.5), .8), (crack(r, len(key), .85), .7)), 2.)*top
        env = np.abs(x[:len(x)//441*441]).reshape(-1, 441).max(1)
        x = x[:(np.nonzero(env > env.max()*.012)[0][-1]+1)*441]   # the sub that filled the tail is gone: drop the silence
        k = min(n(.05), len(x)//4); x[-k:] *= np.linspace(1, 0, k)**2
    return list(map(float, x))
