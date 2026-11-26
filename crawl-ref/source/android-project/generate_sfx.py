#!/usr/bin/env python3
"""
Procedurally synthesize 11 original dark-fantasy RPG sound effects & dungeon ambience
(100% original royalty-free WAV assets) for DCSS Android HD Edition.
Outputs into app/src/main/res/raw/sfx_*.wav
"""
import math
import random
import struct
import wave
from pathlib import Path

SAMPLE_RATE = 22050
RAW_DIR = Path(__file__).resolve().parent / "app" / "src" / "main" / "res" / "raw"


def save_wav(name: str, samples: list[float], peak: float = 0.88) -> None:
    RAW_DIR.mkdir(parents=True, exist_ok=True)
    max_abs = max((abs(s) for s in samples), default=1.0)
    scale = (peak / max_abs) if max_abs > 1e-6 else 1.0
    pcm = bytearray()
    for s in samples:
        v = max(-1.0, min(1.0, s * scale))
        pcm += struct.pack("<h", int(v * 32767.0))
    out = RAW_DIR / name
    with wave.open(str(out), "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SAMPLE_RATE)
        wf.writeframes(bytes(pcm))
    print(f"SFX_OK={name} ({out.stat().st_size} bytes, {len(samples)/SAMPLE_RATE:.2f}s)")


def lowpass(samples: list[float], alpha: float) -> list[float]:
    out = []
    prev = 0.0
    for s in samples:
        prev = prev + alpha * (s - prev)
        out.append(prev)
    return out


def gen_sword_hit() -> None:
    """Crisp steel slash whoosh + solid meaty impact thump."""
    random.seed(101)
    dur = 0.24
    n = int(SAMPLE_RATE * dur)
    raw = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # Air whoosh (filtered noise sweep)
        whoosh_env = math.exp(-t * 16.0) * min(1.0, t / 0.015)
        noise = (random.random() * 2.0 - 1.0) * whoosh_env * 0.7
        # Metallic ring sweep (1800 Hz -> 620 Hz)
        freq = 1850.0 * math.exp(-t * 9.0) + 320.0
        blade = math.sin(2.0 * math.pi * freq * t) * math.exp(-t * 22.0) * 0.55
        # Impact thump (starts at 0.025s)
        thump = 0.0
        if t >= 0.022:
            tt = t - 0.022
            thump = math.sin(2.0 * math.pi * (145.0 * math.exp(-tt * 14.0) + 52.0) * tt) * math.exp(-tt * 20.0) * 1.15
        raw.append(noise + blade + thump)
    save_wav("sfx_sword_hit.wav", lowpass(raw, 0.52), peak=0.85)


def gen_sword_crit() -> None:
    """Heavy critical slash with bright metallic shimmer & deep punch."""
    random.seed(102)
    dur = 0.36
    n = int(SAMPLE_RATE * dur)
    raw = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 8.5)
        noise = (random.random() * 2.0 - 1.0) * math.exp(-t * 18.0) * 0.65
        ring1 = math.sin(2.0 * math.pi * (2400.0 * math.exp(-t * 5.0) + 580.0) * t) * math.exp(-t * 12.0) * 0.55
        ring2 = math.sin(2.0 * math.pi * 1180.0 * t) * math.exp(-t * 10.0) * 0.38
        punch = math.sin(2.0 * math.pi * (170.0 * math.exp(-t * 11.0) + 46.0) * t) * math.exp(-t * 12.0) * 1.25
        raw.append((noise + ring1 + ring2 + punch) * env)
    save_wav("sfx_sword_crit.wav", lowpass(raw, 0.58), peak=0.90)


def gen_player_hurt() -> None:
    """Heavy dull armor impact + low warning thud."""
    random.seed(103)
    dur = 0.28
    n = int(SAMPLE_RATE * dur)
    raw = []
    for i in range(n):
        t = i / SAMPLE_RATE
        thud = math.sin(2.0 * math.pi * (125.0 * math.exp(-t * 12.0) + 42.0) * t) * math.exp(-t * 12.0) * 1.1
        clank = math.sin(2.0 * math.pi * 410.0 * t) * math.exp(-t * 24.0) * 0.45
        grit = (random.random() * 2.0 - 1.0) * math.exp(-t * 22.0) * 0.55
        raw.append(thud + clank + grit)
    save_wav("sfx_player_hurt.wav", lowpass(raw, 0.35), peak=0.84)


def gen_block_miss() -> None:
    """Crisp buckler/steel deflect clink."""
    random.seed(104)
    dur = 0.22
    n = int(SAMPLE_RATE * dur)
    raw = []
    for i in range(n):
        t = i / SAMPLE_RATE
        c1 = math.sin(2.0 * math.pi * 1420.0 * t) * math.exp(-t * 19.0) * 0.6
        c2 = math.sin(2.0 * math.pi * 2130.0 * t) * math.exp(-t * 26.0) * 0.45
        wood = math.sin(2.0 * math.pi * 320.0 * t) * math.exp(-t * 30.0) * 0.55
        raw.append(c1 + c2 + wood)
    save_wav("sfx_block_miss.wav", lowpass(raw, 0.65), peak=0.72)


def gen_spell_cast() -> None:
    """Arcane crystalline shimmer sweep."""
    random.seed(105)
    dur = 0.38
    n = int(SAMPLE_RATE * dur)
    raw = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = min(1.0, t / 0.03) * math.exp(-t * 6.5)
        f1 = 520.0 + 480.0 * (1.0 - math.exp(-t * 8.0))
        f2 = f1 * 1.5
        s = (math.sin(2.0 * math.pi * f1 * t) * 0.6
             + math.sin(2.0 * math.pi * f2 * t) * 0.35
             + math.sin(2.0 * math.pi * 1560.0 * t) * math.exp(-t * 12.0) * 0.25)
        shimmer = (random.random() * 2.0 - 1.0) * 0.14
        raw.append((s + shimmer) * env)
    save_wav("sfx_spell_cast.wav", lowpass(raw, 0.55), peak=0.78)


def gen_step() -> None:
    """Soft stone flagstone footstep tap (subtle, never fatiguing)."""
    random.seed(106)
    dur = 0.085
    n = int(SAMPLE_RATE * dur)
    raw = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 58.0) * min(1.0, t / 0.005)
        stone = math.sin(2.0 * math.pi * (165.0 * math.exp(-t * 22.0) + 65.0) * t) * 0.75
        scuff = (random.random() * 2.0 - 1.0) * 0.45
        raw.append((stone + scuff) * env)
    save_wav("sfx_step.wav", lowpass(raw, 0.28), peak=0.42)


def gen_pickup() -> None:
    """Pleasant bright coin/item chime (two quick golden notes)."""
    dur = 0.26
    n = int(SAMPLE_RATE * dur)
    raw = []
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        # Note 1: A5 (880 Hz)
        s += math.sin(2.0 * math.pi * 880.0 * t) * math.exp(-t * 18.0) * 0.65
        s += math.sin(2.0 * math.pi * 1760.0 * t) * math.exp(-t * 26.0) * 0.25
        # Note 2: E6 (1318.5 Hz) after 0.065s
        if t >= 0.065:
            tt = t - 0.065
            s += math.sin(2.0 * math.pi * 1318.5 * tt) * math.exp(-tt * 15.0) * 0.75
            s += math.sin(2.0 * math.pi * 2637.0 * tt) * math.exp(-tt * 24.0) * 0.22
        raw.append(s)
    save_wav("sfx_pickup.wav", raw, peak=0.72)


def gen_potion() -> None:
    """Warm bubbling gulp + gentle healing harp arpeggio."""
    dur = 0.48
    n = int(SAMPLE_RATE * dur)
    notes = [(0.0, 523.25), (0.09, 659.25), (0.18, 783.99), (0.27, 1046.5)]
    raw = []
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        for t0, freq in notes:
            if t >= t0:
                tt = t - t0
                s += (math.sin(2.0 * math.pi * freq * tt) * 0.6
                      + math.sin(2.0 * math.pi * freq * 2.0 * tt) * 0.2) * math.exp(-tt * 9.5)
        raw.append(s)
    save_wav("sfx_potion.wav", raw, peak=0.74)


def gen_level_up() -> None:
    """Heroic dark-fantasy ascending triad fanfare."""
    dur = 0.82
    n = int(SAMPLE_RATE * dur)
    notes = [(0.0, 392.0), (0.12, 493.88), (0.24, 587.33), (0.36, 783.99)]
    raw = []
    for i in range(n):
        t = i / SAMPLE_RATE
        s = 0.0
        for idx, (t0, freq) in enumerate(notes):
            if t >= t0:
                tt = t - t0
                decay = 3.8 if idx == 3 else 7.5
                env = min(1.0, tt / 0.015) * math.exp(-tt * decay)
                s += (math.sin(2.0 * math.pi * freq * tt) * 0.65
                      + math.sin(2.0 * math.pi * freq * 2.0 * tt) * 0.25
                      + math.sin(2.0 * math.pi * freq * 0.5 * tt) * 0.25) * env
        raw.append(s)
    save_wav("sfx_level_up.wav", lowpass(raw, 0.62), peak=0.85)


def gen_ui_click() -> None:
    """Tactile dark-gold metallic/wood click."""
    dur = 0.055
    n = int(SAMPLE_RATE * dur)
    raw = []
    for i in range(n):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 82.0) * min(1.0, t / 0.003)
        s = (math.sin(2.0 * math.pi * 680.0 * t) * 0.6
             + math.sin(2.0 * math.pi * 1480.0 * t) * 0.35) * env
        raw.append(s)
    save_wav("sfx_ui_click.wav", raw, peak=0.55)


def gen_dungeon_ambience() -> None:
    """Seamless 6-second subtle dark-fantasy cavern wind + warm distant torch crackle + low drone."""
    random.seed(2026)
    dur = 6.0
    n = int(SAMPLE_RATE * dur)
    # Build seamless periodic frequencies (multiples of 1/dur)
    f_base = 1.0 / dur
    drone_freqs = [
        (round(55.0 / f_base) * f_base, 0.38),   # Deep A1 cavern resonance
        (round(82.4 / f_base) * f_base, 0.24),   # E2 fifth
        (round(110.0 / f_base) * f_base, 0.16),  # A2 subtle warmth
        (round(130.8 / f_base) * f_base, 0.09),  # C3 minor dark color
    ]
    # Filtered noise for subterranean air draft
    noise_buf = [(random.random() * 2.0 - 1.0) for _ in range(n)]
    wind = lowpass(lowpass(noise_buf, 0.045), 0.045)
    # Sparse gentle torch crackle pops
    crackles = [0.0] * n
    for _ in range(28):
        pos = random.randint(200, n - 400)
        amp = 0.18 + random.random() * 0.25
        for k in range(180):
            crackles[pos + k] += (random.random() * 2.0 - 1.0) * amp * math.exp(-k / 38.0)

    raw = []
    for i in range(n):
        t = i / SAMPLE_RATE
        # Slow seamless breathing swell (1 cycle per loop)
        swell = 0.72 + 0.28 * math.sin(2.0 * math.pi * f_base * t)
        drone = 0.0
        for freq, gain in drone_freqs:
            drone += math.sin(2.0 * math.pi * freq * t) * gain
        s = drone * 0.42 * swell + wind[i] * 1.25 * swell + crackles[i] * 0.40
        raw.append(s)

    # Smooth crossfade loop boundary (last 0.25s blended into start)
    xf = int(SAMPLE_RATE * 0.25)
    for k in range(xf):
        a = k / float(xf)
        raw[k] = raw[k] * a + raw[n - xf + k] * (1.0 - a)
    save_wav("sfx_dungeon_ambience.wav", lowpass(raw, 0.35), peak=0.36)


def main() -> None:
    gen_sword_hit()
    gen_sword_crit()
    gen_player_hurt()
    gen_block_miss()
    gen_spell_cast()
    gen_step()
    gen_pickup()
    gen_potion()
    gen_level_up()
    gen_ui_click()
    gen_dungeon_ambience()


if __name__ == "__main__":
    main()
