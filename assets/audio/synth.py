#!/usr/bin/env python3
# Original CC0 chiptune SFX + lobby loop for COPY CHAOS. Pure Python, no deps.
import math, random, struct, wave

SR = 22050

def envelope(i, n, attack, release):
    a = max(1, int(attack * SR))
    r = max(1, int(release * SR))
    if i < a: return i / a
    if i >= n - r: return max(0.0, (n - i) / r)
    return 1.0

def wave_at(t, freq, kind):
    s = math.sin(2 * math.pi * freq * t)
    if kind == 'sine': return s
    if kind == 'square': return math.copysign(1.0, math.sin(2 * math.pi * freq * t)) * 0.85
    if kind == 'tri': return (2 / math.pi) * math.asin(max(-1, min(1, s)))
    if kind == 'saw': return 2 * (freq * t - math.floor(0.5 + freq * t))
    if kind == 'noise': return random.uniform(-1, 1)
    raise ValueError(kind)

def tone(freq, dur, vol=0.7, kind='square', attack=0.005, release=0.05):
    n = int(dur * SR)
    return [wave_at(i / SR, freq, kind) * envelope(i, n, attack, release) * vol for i in range(n)]

def sweep(f0, f1, dur, vol=0.7, kind='square', attack=0.005, release=0.06):
    n = int(dur * SR)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / n
        freq = f0 * (f1 / f0) ** t
        phase += freq / SR
        s = wave_at(phase, 1.0, kind) if kind == 'noise' else wave_at(phase, 1.0, kind)
        out.append(s * envelope(i, n, attack, release) * vol)
    return out

def seq(parts, gap=0.0):
    out = []
    silence = [0.0] * int(gap * SR)
    for p in parts:
        out.extend(p); out.extend(silence)
    return out

def mix(*tracks):
    length = max(len(t) for t in tracks)
    out = [0.0] * length
    for t in tracks:
        for i, s in enumerate(t): out[i] += s
    peak = max(1e-9, max(abs(s) for s in out))
    gain = min(1.0, 0.92 / peak)
    return [s * gain for s in out]

def place(track, offset, into):
    start = int(offset * SR)
    for i, s in enumerate(track):
        if start + i < len(into): into[start + i] += s
    return into

def write(name, samples):
    pcm = b''.join(struct.pack('<h', int(max(-1, min(1, s)) * 32760)) for s in samples)
    with wave.open('/home/user/CopyChaos/assets/audio/' + name, 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes(pcm)
    print('wrote', name, round(len(samples) / SR, 2), 's')

random.seed(20270101)

# --- UI / rewards ---
write('ui_click.wav', tone(1800, 0.035, 0.5, 'square', 0.002, 0.02))
write('coin.wav', seq([tone(1319, 0.07, 0.6, 'sine', 0.002, 0.03), tone(1760, 0.16, 0.6, 'sine', 0.002, 0.06)], gap=0.055))
write('gift.wav', seq([tone(1568, 0.10, 0.55, 'sine'), tone(2093, 0.10, 0.55, 'sine'), tone(2637, 0.22, 0.6, 'sine')], gap=0.045))

# --- Copying ---
write('copy_on.wav', seq([tone(660, 0.06, 0.6, 'square'), tone(880, 0.06, 0.6, 'square'), tone(1320, 0.12, 0.6, 'square')], gap=0.03))
write('copy_off.wav', seq([tone(880, 0.06, 0.6, 'square'), tone(660, 0.06, 0.6, 'square'), tone(440, 0.12, 0.55, 'square')], gap=0.03))
jump_sfx = sweep(280, 720, 0.22, 0.65, 'square', attack=0.004, release=0.07)
write('jump.wav', jump_sfx)

# --- Hazards ---
write('warn.wav', seq([tone(196, 0.10, 0.6, 'square', 0.004, 0.03), tone(196, 0.10, 0.6, 'square', 0.004, 0.03)], gap=0.10))
collapse = mix(sweep(120, 46, 0.9, 0.8, 'saw', attack=0.01, release=0.45),
               [wave_at(i / SR, 1, 'noise') * max(0.0, 1 - i / int(0.9 * SR)) ** 2 * 0.5 for i in range(int(0.9 * SR))])
write('collapse.wav', collapse)
write('countdown.wav', tone(1050, 0.05, 0.55, 'square', 0.002, 0.025))

# --- Outcomes ---
write('out.wav', seq([tone(392, 0.16, 0.55, 'saw'), tone(370, 0.16, 0.55, 'saw'), tone(311, 0.34, 0.55, 'saw')], gap=0.07))
write('win.wav', seq([tone(523, 0.12, 0.6, 'square'), tone(659, 0.12, 0.6, 'square'), tone(784, 0.12, 0.6, 'square'),
                      tone(1047, 0.42, 0.62, 'square')], gap=0.05))

# --- Lobby theme (loopable chiptune, ~17 s, C-Am-F-G) ---
BPM = 112
EIGHTH = 60 / BPM / 2
NOTES = {'G4': 67, 'C5': 72, 'D5': 74, 'E5': 76, 'F5': 77, 'G5': 79, 'A5': 81, 'B5': 83, 'C6': 84, 'REST': 0}
def midi_freq(m): return 440 * 2 ** ((m - 69) / 12)

# 64 eighth slots, 8 bars
lead_names = ['E5','E5','G5','E5','A5','A5','G5','0', 'E5','E5','D5','E5','C5','REST','D5','0',
              'E5','E5','G5','G5','A5','A5','C6','0', 'B5','B5','A5','G5','E5','REST','G5','0',
              'A5','A5','G5','G5','E5','E5','D5','0', 'F5','F5','E5','D5','E5','REST','D5','0',
              'C5','REST','C5','D5','E5','D5','C5','0', 'C5','REST','REST','REST','G4','0','0','0']
lead_names = [n for n in lead_names]
assert len(lead_names) == 64
bass_roots = [36, 33, 29, 31]  # C2 A1 F1 G1
bass = []
for bar in range(16):
    root = bass_roots[(bar // 4) % 4]
    for slot in range(4):
        bass.append(root if slot % 2 == 0 else root + 7)
total = 64 * EIGHTH
lead_track = [0.0] * int(total * SR)
bass_track = [0.0] * int(total * SR)
hat_track = [0.0] * int(total * SR)
for i, name in enumerate(lead_names):
    if name != 'REST' and name != '0':
        t = tone(midi_freq(NOTES[name]), EIGHTH * 0.92, 0.34, 'square', 0.004, 0.05)
        place(t, i * EIGHTH, lead_track)
for bar in range(16):
    root = bass_roots[(bar // 4) % 4]
    for slot in range(4):
        m = bass[bar * 4 + slot]
        t = tone(midi_freq(m), EIGHTH * 0.88, 0.42, 'tri', 0.004, 0.04)
        place(t, (bar * 4 + slot) * EIGHTH, bass_track)
for i in range(64):
    t = tone(6000, 0.02, 0.10, 'noise', 0.001, 0.015)
    place(t, i * EIGHTH, hat_track)
write('lobby_theme.wav', mix(lead_track, bass_track, hat_track))
print('done')
