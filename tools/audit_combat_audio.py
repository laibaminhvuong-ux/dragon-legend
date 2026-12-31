#!/usr/bin/env python3
"""Per-clip audit of the combat + game banks: RMS, peak, crest, A-weighted loudest 50 ms, length, spectral centroid, onset, loop seam (numpy).

  python3 tools/audit_combat_audio.py [--bank godot/assets/audio] [--json out.json]

Onset = first 1 ms block within 12 dB of the clip's loudest block: the time until the sound is really heard."""
import argparse, json, wave
from pathlib import Path
import numpy as np

ROOT = Path(__file__).resolve().parents[1]
HITS = ('hit_', 'impact_light', 'impact_heavy', 'impact_impact', 'kick', 'guard', 'landing', 'ground_slam', 'finisher')

def db(v): return round(20*np.log10(max(float(v), 1e-6)), 1)

def read(path):
    with wave.open(str(path)) as w:
        return np.frombuffer(w.readframes(w.getnframes()), '<i2')/32768, w.getframerate()

def blocks(x, size):
    n = len(x)//size
    return np.sqrt((x[:n*size].reshape(n, size)**2).mean(1))

def onset_ms(x, rate):
    env = blocks(x, rate//1000)
    return int(np.argmax(env >= env.max()*10**(-12/20)))

def centroid(x, rate):
    p = np.abs(np.fft.rfft(x*np.hanning(len(x))))**2
    return int((np.fft.rfftfreq(len(x), 1/rate)*p).sum()/max(p.sum(), 1e-12))

def a_weighted(x, rate):
    """Signal as the ear (and a laptop speaker) weighs it: IEC A curve."""
    f2 = np.fft.rfftfreq(len(x), 1/rate)**2
    a = 12194**2*f2**2/((f2+20.6**2)*np.sqrt((f2+107.7**2)*(f2+737.9**2))*(f2+12194**2))*1.2589
    return np.fft.irfft(np.fft.rfft(x)*a, len(x))

def measure(x, rate, loop):
    r = {'seconds': round(len(x)/rate, 3), 'peak_db': db(np.abs(x).max()), 'rms_db': db(np.sqrt((x**2).mean())),
         'a50_db': db(blocks(a_weighted(x, rate), rate//20).max()), 'centroid_hz': centroid(x, rate)}
    r['crest_db'] = round(r['peak_db']-r['rms_db'], 1)
    if loop:
        inner = np.abs(np.diff(x))
        r['seam_step'] = round(float(abs(x[0]-x[-1])/max(np.percentile(inner, 99), 1e-6)), 2)  # >1: a step larger than the clip's own
        e = blocks(np.concatenate([x, x]), rate//20)   # 50 ms blocks across the wrap
        r['wobble_db'] = round(float(20*np.log10(e.max()/max(e.min(), 1e-6))), 1)
        w = rate//20
        r['seam_level_db'] = round(abs(db(np.sqrt((x[:w]**2).mean()))-db(np.sqrt((x[-w:]**2).mean()))), 1)
    else: r['onset_ms'] = onset_ms(x, rate)
    return r

def flags(key, r, loop):
    f = []
    if loop:
        if r['seam_step'] > 1: f.append('seam step')
        if r['wobble_db'] > 9: f.append('level wobble')
    else:
        impact = key.startswith(HITS) or key.endswith('_impact')
        if r['onset_ms'] > (10 if impact else 60): f.append('late onset')
        if impact and r['crest_db'] < 12 and r['seconds'] < 1: f.append('flat (low crest)')
        if impact and r['centroid_hz'] < 350: f.append('dull')
    return f

def audit(bank):
    out = {}
    combat = json.loads((bank/'combat/manifest.json').read_text())['families']
    game = json.loads((bank/'game/manifest.json').read_text())['sounds']
    for folder, rows in (('combat', combat), ('game', {k: [v] for k, v in game.items()})):
        for key, entries in rows.items():
            for e in entries:
                x, rate = read(bank/folder/e['file'])
                r = measure(x, rate, e['loop'])
                r['flags'] = flags(key, r, e['loop']); out[f"{folder}/{e['file']}"] = r
    return out

if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument('--bank', type=Path, default=ROOT/'godot/assets/audio'); p.add_argument('--json', type=Path)
    a = p.parse_args(); rows = audit(a.bank)
    if a.json: a.json.write_text(json.dumps(rows, indent=1)+'\n')
    for name, r in rows.items():
        print(f"{name:40}{r['seconds']:6.2f}s pk{r['peak_db']:6.1f} rms{r['rms_db']:6.1f} crest{r['crest_db']:5.1f} A50{r['a50_db']:6.1f} {r['centroid_hz']:5d}Hz "
              + (f"seam{r['seam_step']:5.2f} wob{r['wobble_db']:5.1f}" if 'seam_step' in r else f"onset{r['onset_ms']:4d}ms") + '  ' + ', '.join(r['flags']))
    print(f"{len(rows)} clips, {sum(bool(r['flags']) for r in rows.values())} flagged")
