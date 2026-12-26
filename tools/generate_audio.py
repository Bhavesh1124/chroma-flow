#!/usr/bin/env python3
"""Procedural audio generator for CHROMA FLOW.

Generates original, warm, toy-like WAV sound effects and a calm, seamless
looping ambient background track using only Python standard library modules.
Zero external copyrighted audio assets are required.
"""

import math
import os
import struct
import wave

SAMPLE_RATE = 22050  # Lightweight, clean for mobile games, tiny APK size


def clamp(v: float, lo: float = -1.0, hi: float = 1.0) -> float:
    return max(lo, min(hi, v))


def write_wav(path: str, samples: list[float], sample_rate: int = SAMPLE_RATE) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)  # 16-bit PCM
        wf.setframerate(sample_rate)
        data = bytearray()
        for s in samples:
            val = int(clamp(s, -0.98, 0.98) * 32767)
            data.extend(struct.pack("<h", val))
        wf.writeframes(bytes(data))


def env_ad(t: float, attack: float, decay: float) -> float:
    if t < 0:
        return 0.0
    if t < attack:
        return t / max(attack, 1e-6)
    return math.exp(-(t - attack) / max(decay, 1e-6))


def synth_note(
    freq: float,
    duration: float,
    volume: float = 0.5,
    attack: float = 0.008,
    decay: float = 0.14,
    harmonic2: float = 0.25,
    harmonic3: float = 0.08,
    pitch_slide: float = 0.0,
) -> list[float]:
    n = int(duration * SAMPLE_RATE)
    out = []
    phase = 0.0
    for i in range(n):
        t = i / SAMPLE_RATE
        f = freq * (1.0 + pitch_slide * (t / max(duration, 1e-6)))
        phase += 2.0 * math.pi * f / SAMPLE_RATE
        sig = (
            math.sin(phase)
            + harmonic2 * math.sin(phase * 2.0)
            + harmonic3 * math.sin(phase * 3.0)
        )
        e = env_ad(t, attack, decay)
        out.append(sig * e * volume / (1.0 + harmonic2 + harmonic3))
    return out


def mix_into(dest: list[float], src: list[float], start_sec: float) -> None:
    offset = int(start_sec * SAMPLE_RATE)
    for i, s in enumerate(src):
        idx = offset + i
        if 0 <= idx < len(dest):
            dest[idx] += s


def fade_edges(samples: list[float], fade_sec: float = 0.015) -> list[float]:
    n = min(int(fade_sec * SAMPLE_RATE), len(samples) // 2)
    for i in range(n):
        k = i / max(n, 1)
        samples[i] *= k
        samples[-1 - i] *= k
    return samples


def generate_tap(out_dir: str) -> None:
    dur = 0.065
    n = int(dur * SAMPLE_RATE)
    buf = [0.0] * n
    mix_into(buf, synth_note(620, dur, volume=0.35, attack=0.003, decay=0.018, harmonic2=0.15, pitch_slide=-0.25), 0.0)
    write_wav(os.path.join(out_dir, "tap.wav"), fade_edges(buf, 0.004))


def generate_ball_move(out_dir: str) -> None:
    dur = 0.055
    buf = synth_note(340, dur, volume=0.18, attack=0.005, decay=0.02, harmonic2=0.05, harmonic3=0.0, pitch_slide=0.12)
    write_wav(os.path.join(out_dir, "ball_move.wav"), fade_edges(buf, 0.005))


def generate_switch_tap(out_dir: str) -> None:
    dur = 0.11
    buf = [0.0] * int(dur * SAMPLE_RATE)
    mix_into(buf, synth_note(480, 0.06, volume=0.36, attack=0.002, decay=0.022, harmonic2=0.22, pitch_slide=0.22), 0.0)
    mix_into(buf, synth_note(760, 0.06, volume=0.22, attack=0.002, decay=0.025, harmonic2=0.12), 0.028)
    write_wav(os.path.join(out_dir, "switch_tap.wav"), fade_edges(buf, 0.004))


def generate_ball_enter(out_dir: str) -> None:
    dur = 0.22
    buf = [0.0] * int(dur * SAMPLE_RATE)
    mix_into(buf, synth_note(523.25, 0.16, volume=0.42, attack=0.004, decay=0.075, harmonic2=0.28, pitch_slide=0.04), 0.0)
    mix_into(buf, synth_note(659.25, 0.18, volume=0.30, attack=0.005, decay=0.09, harmonic2=0.2), 0.035)
    write_wav(os.path.join(out_dir, "ball_enter.wav"), fade_edges(buf, 0.006))


def generate_container_full(out_dir: str) -> None:
    dur = 0.48
    buf = [0.0] * int(dur * SAMPLE_RATE)
    notes = [523.25, 659.25, 783.99, 1046.50]
    for i, f in enumerate(notes):
        mix_into(buf, synth_note(f, 0.28, volume=0.34, attack=0.006, decay=0.13, harmonic2=0.2, harmonic3=0.06), i * 0.058)
    write_wav(os.path.join(out_dir, "container_full.wav"), fade_edges(buf, 0.008))


def generate_star_reward(out_dir: str) -> None:
    dur = 0.34
    buf = [0.0] * int(dur * SAMPLE_RATE)
    mix_into(buf, synth_note(880.0, 0.28, volume=0.32, attack=0.004, decay=0.14, harmonic2=0.3, harmonic3=0.15), 0.0)
    mix_into(buf, synth_note(1318.5, 0.28, volume=0.24, attack=0.004, decay=0.16, harmonic2=0.25), 0.035)
    write_wav(os.path.join(out_dir, "star_reward.wav"), fade_edges(buf, 0.006))


def generate_level_complete(out_dir: str) -> None:
    dur = 0.95
    buf = [0.0] * int(dur * SAMPLE_RATE)
    melody = [
        (523.25, 0.00, 0.30, 0.34),  # C5
        (659.25, 0.09, 0.30, 0.34),  # E5
        (783.99, 0.18, 0.32, 0.36),  # G5
        (1046.50, 0.28, 0.58, 0.38),  # C6
        (1318.51, 0.32, 0.56, 0.22),  # E6 sparkle
        (783.99, 0.28, 0.56, 0.18),  # G5 chord
    ]
    for f, t, d, v in melody:
        mix_into(buf, synth_note(f, d, volume=v, attack=0.008, decay=d * 0.45, harmonic2=0.22, harmonic3=0.08), t)
    write_wav(os.path.join(out_dir, "level_complete.wav"), fade_edges(buf, 0.01))


def generate_error(out_dir: str) -> None:
    dur = 0.24
    buf = [0.0] * int(dur * SAMPLE_RATE)
    mix_into(buf, synth_note(220.0, 0.11, volume=0.32, attack=0.004, decay=0.048, harmonic2=0.35, pitch_slide=-0.08), 0.0)
    mix_into(buf, synth_note(174.61, 0.13, volume=0.30, attack=0.004, decay=0.06, harmonic2=0.3, pitch_slide=-0.1), 0.09)
    write_wav(os.path.join(out_dir, "error.wav"), fade_edges(buf, 0.006))


def generate_bgm_loop(out_dir: str) -> None:
    """Gentle 16-second seamless looping ambient marimba/pad track (C major / Am / F / G)."""
    bpm = 96.0
    beat = 60.0 / bpm  # 0.625s
    total_beats = 16
    dur = total_beats * beat  # 10.0s seamless loop
    n = int(dur * SAMPLE_RATE)
    buf = [0.0] * n

    chords = [
        [261.63, 329.63, 392.00],  # C
        [220.00, 261.63, 329.63],  # Am
        [174.61, 220.00, 261.63],  # F
        [196.00, 246.94, 293.66],  # G
    ]
    arp_notes = [
        523.25, 659.25, 783.99, 659.25,
        440.00, 523.25, 659.25, 523.25,
        349.23, 440.00, 523.25, 440.00,
        392.00, 493.88, 587.33, 493.88,
    ]

    # Soft pad chords
    for bar, chord in enumerate(chords):
        bar_start = bar * 4 * beat
        bar_dur = 4 * beat
        for freq in chord:
            pad_n = int(bar_dur * SAMPLE_RATE)
            for i in range(pad_n):
                t = i / SAMPLE_RATE
                env = math.sin(math.pi * t / bar_dur) ** 1.4
                s = math.sin(2.0 * math.pi * freq * t) * 0.045 * env
                idx = int(bar_start * SAMPLE_RATE) + i
                if 0 <= idx < n:
                    buf[idx] += s

    # Gentle plucked marimba arpeggio
    for step, freq in enumerate(arp_notes):
        t0 = step * beat
        note = synth_note(freq, beat * 1.15, volume=0.075, attack=0.01, decay=0.28, harmonic2=0.14, harmonic3=0.03)
        mix_into(buf, note, t0)

    # Extra high sparkle on beats 2, 6, 10, 14
    sparkles = [(2, 1046.5), (6, 880.0), (10, 1046.5), (14, 1174.66)]
    for step, freq in sparkles:
        note = synth_note(freq, beat * 0.9, volume=0.04, attack=0.015, decay=0.24, harmonic2=0.1, harmonic3=0.0)
        mix_into(buf, note, step * beat)

    # Smooth wrap-around fade
    write_wav(os.path.join(out_dir, "bgm_loop.wav"), fade_edges(buf, 0.04))


def main() -> None:
    out_dir = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
    os.makedirs(out_dir, exist_ok=True)
    generate_tap(out_dir)
    generate_ball_move(out_dir)
    generate_switch_tap(out_dir)
    generate_ball_enter(out_dir)
    generate_container_full(out_dir)
    generate_star_reward(out_dir)
    generate_level_complete(out_dir)
    generate_error(out_dir)
    generate_bgm_loop(out_dir)
    print(f"Generated 9 WAV audio files in {out_dir}")


if __name__ == "__main__":
    main()
