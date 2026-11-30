"""Generate the project's original sound effects and music using only the stdlib."""

from array import array
import math
from pathlib import Path
import random
import sys
import wave

SAMPLE_RATE = 22_050
SFX_PEAK = 0.88
MUSIC_PEAK = 0.78
TAU = math.tau
OUTPUT_DIR = Path(__file__).resolve().parents[1] / "assets" / "audio"


def track(duration: float) -> list[float]:
    return [0.0] * round(duration * SAMPLE_RATE)


def add_tone(
    target: list[float],
    start: float,
    duration: float,
    frequency: float,
    amplitude: float,
    *,
    end_frequency: float | None = None,
    shape: str = "sine",
    attack: float = 0.004,
    decay: float = 1.8,
) -> None:
    count = round(duration * SAMPLE_RATE)
    offset = round(start * SAMPLE_RATE)
    attack_samples = max(1, round(attack * SAMPLE_RATE))
    phase = 0.0
    for index in range(count):
        position = index / max(1, count - 1)
        current_frequency = frequency
        if end_frequency is not None:
            current_frequency += (end_frequency - frequency) * position
        phase += TAU * current_frequency / SAMPLE_RATE
        sine = math.sin(phase)
        if shape == "triangle":
            value = 2.0 / math.pi * math.asin(sine)
        elif shape == "square":
            value = 1.0 if sine >= 0.0 else -1.0
        else:
            value = sine
        envelope = min(1.0, (index + 1) / attack_samples)
        envelope *= (1.0 - position) ** decay
        target[offset + index] += amplitude * value * envelope


def add_noise(
    target: list[float],
    start: float,
    duration: float,
    amplitude: float,
    seed: int,
    *,
    decay: float = 2.0,
    lowpass: float = 1.0,
) -> None:
    rng = random.Random(seed)
    count = round(duration * SAMPLE_RATE)
    offset = round(start * SAMPLE_RATE)
    filtered = 0.0
    for index in range(count):
        position = index / max(1, count - 1)
        filtered += lowpass * (rng.uniform(-1.0, 1.0) - filtered)
        attack = min(1.0, index / 16.0)
        envelope = attack * (1.0 - position) ** decay
        target[offset + index] += amplitude * filtered * envelope


def add_music_note(
    target: list[float],
    start: float,
    duration: float,
    midi_note: int,
    amplitude: float,
    *,
    bass: bool = False,
) -> None:
    frequency = 440.0 * 2.0 ** ((midi_note - 69) / 12.0)
    count = round(duration * SAMPLE_RATE)
    offset = round(start * SAMPLE_RATE)
    for index in range(count):
        position = index / max(1, count - 1)
        phase = TAU * frequency * index / SAMPLE_RATE
        value = math.sin(phase) + 0.22 * math.sin(2.0 * phase)
        if not bass:
            value += 0.09 * math.sin(3.0 * phase)
        envelope = math.sin(math.pi * position) ** 2
        target[offset + index] += amplitude * value * envelope


def add_melody(
    target: list[float],
    notes: list[tuple[int | None, float]],
    beat: float,
    amplitude: float,
) -> None:
    cursor = 0.0
    for note, beats in notes:
        duration = beats * beat
        if note is not None:
            add_music_note(target, cursor, duration, note, amplitude)
        cursor += duration


def add_chords(
    target: list[float],
    chords: list[tuple[int, ...]],
    beat: float,
    amplitude: float,
) -> None:
    for chord_index, chord in enumerate(chords):
        for note in chord:
            add_music_note(
                target,
                chord_index * 4.0 * beat,
                4.0 * beat,
                note,
                amplitude,
            )


def add_bass(
    target: list[float],
    notes: list[int],
    beat: float,
    amplitude: float,
) -> None:
    for index, note in enumerate(notes):
        add_music_note(
            target,
            index * beat,
            beat,
            note,
            amplitude,
            bass=True,
        )


def add_drums(target: list[float], beat: float, beats: int, seed: int) -> None:
    for index in range(beats):
        start = index * beat
        add_tone(
            target,
            start,
            min(0.13, beat * 0.45),
            115.0,
            0.32,
            end_frequency=42.0,
            decay=3.2,
        )
        add_noise(
            target,
            start + beat * 0.5,
            min(0.055, beat * 0.2),
            0.12,
            seed + index,
            decay=3.0,
        )


def add_plucked_note(
    target: list[float],
    start: float,
    duration: float,
    midi_note: int,
    amplitude: float,
) -> None:
    """Bright guzheng / pipa plucked pentatonic timbre for New Year Fair BGM."""
    frequency = 440.0 * 2.0 ** ((midi_note - 69) / 12.0)
    count = round(duration * SAMPLE_RATE)
    offset = round(start * SAMPLE_RATE)
    limit = len(target)
    attack_n = max(1, round(0.005 * SAMPLE_RATE))
    for index in range(count):
        pos_idx = offset + index
        if pos_idx < 0 or pos_idx >= limit:
            continue
        p = index / max(1, count - 1)
        t = index / SAMPLE_RATE
        phase = TAU * frequency * t
        # Bright plucked overtones that gently mellow as the string rings out
        bright = math.exp(-p * 3.2)
        value = (
            math.sin(phase)
            + 0.42 * bright * math.sin(2.0 * phase)
            + 0.24 * bright * math.sin(3.0 * phase)
            + 0.10 * bright * math.sin(5.0 * phase)
        )
        env = min(1.0, (index + 1) / attack_n) * ((1.0 - p) ** 1.65)
        target[pos_idx] += amplitude * value * env


def add_musicbox_note(
    target: list[float],
    start: float,
    duration: float,
    midi_note: int,
    amplitude: float,
) -> None:
    """Crystalline celesta / music-box chime timbre for Christmas Town BGM."""
    frequency = 440.0 * 2.0 ** ((midi_note - 69) / 12.0)
    count = round(duration * SAMPLE_RATE)
    offset = round(start * SAMPLE_RATE)
    limit = len(target)
    attack_n = max(1, round(0.004 * SAMPLE_RATE))
    for index in range(count):
        pos_idx = offset + index
        if pos_idx < 0 or pos_idx >= limit:
            continue
        p = index / max(1, count - 1)
        t = index / SAMPLE_RATE
        phase = TAU * frequency * t
        shimmer = math.exp(-p * 4.5)
        value = (
            math.sin(phase)
            + 0.30 * shimmer * math.sin(2.0 * phase)
            + 0.16 * shimmer * math.sin(2.756 * phase)
            + 0.08 * shimmer * math.sin(4.0 * phase)
        )
        env = min(1.0, (index + 1) / attack_n) * ((1.0 - p) ** 2.1)
        target[pos_idx] += amplitude * value * env


def add_sleigh_bell(
    target: list[float],
    start: float,
    duration: float,
    amplitude: float,
    seed: int,
) -> None:
    """Crisp metallic sleigh-bell jingle burst for Christmas Town BGM."""
    rng = random.Random(seed)
    count = round(duration * SAMPLE_RATE)
    offset = round(start * SAMPLE_RATE)
    limit = len(target)
    freqs = (2960.0, 3520.0, 4186.0, 4978.0)
    phases = [rng.uniform(0.0, TAU) for _ in freqs]
    for index in range(count):
        pos_idx = offset + index
        if pos_idx < 0 or pos_idx >= limit:
            continue
        p = index / max(1, count - 1)
        t = index / SAMPLE_RATE
        ring = sum(math.sin(TAU * f * t + ph) for f, ph in zip(freqs, phases)) * 0.25
        sparkle = rng.uniform(-0.35, 0.35)
        env = min(1.0, index / 18.0) * ((1.0 - p) ** 2.6)
        target[pos_idx] += amplitude * (ring * 0.72 + sparkle * 0.28) * env


def add_newyear_drums(target: list[float], beat: float, beats: int, seed: int) -> None:
    """Festive tanggu drum, wooden clapper, and brass cymbal rhythm."""
    for i in range(beats):
        t = i * beat
        bar_pos = i % 4
        if bar_pos == 0:
            # Deep festive tanggu downbeat + tiny brass shimmer on phrase start
            add_tone(target, t, min(0.16, beat * 0.48), 135.0, 0.36, end_frequency=58.0, decay=2.8)
            if i % 8 == 0:
                add_sleigh_bell(target, t, min(0.20, beat * 0.55), 0.14, seed + i)
        elif bar_pos == 2:
            add_tone(target, t, min(0.13, beat * 0.40), 152.0, 0.28, end_frequency=68.0, decay=3.0)
        # Bouncy woodblock / festive clapper syncopation
        if bar_pos in (1, 3):
            add_tone(target, t, 0.055, 740.0, 0.16, end_frequency=620.0, shape="triangle", decay=3.8)
        if bar_pos == 3:
            add_tone(target, t + beat * 0.5, 0.05, 880.0, 0.13, end_frequency=740.0, shape="triangle", decay=3.8)


def add_party_drums(target: list[float], step: float, steps: int, seed: int) -> None:
    """Energetic 138 BPM party electronic drum groove for Sky Drop BGM."""
    for i in range(steps):
        t = i * step
        bar8 = i % 8
        if bar8 in (0, 4):
            # Punchy 4-on-the-floor kick
            add_tone(target, t, min(0.12, step * 0.55), 148.0, 0.44, end_frequency=44.0, decay=3.2)
        if bar8 in (2, 6):
            # Crisp upbeat party clap/snare
            add_noise(target, t, min(0.085, step * 0.42), 0.24, seed + i * 3, decay=2.6, lowpass=0.62)
            add_tone(target, t, min(0.05, step * 0.25), 240.0, 0.16, end_frequency=150.0, decay=3.5)
        # Driving 8th-note closed hi-hat
        add_noise(target, t, min(0.032, step * 0.18), 0.09 if bar8 % 2 == 1 else 0.05, seed + i * 7, decay=3.6, lowpass=0.92)


def finish_music(samples: list[float]) -> list[float]:
    fade_samples = min(round(0.02 * SAMPLE_RATE), len(samples) // 2)
    for index in range(fade_samples):
        gain = 0.5 - 0.5 * math.cos(math.pi * index / (fade_samples - 1))
        samples[index] *= gain
        samples[-1 - index] *= gain
    # Identical zero endpoints prevent a click when the looping tracks wrap.
    samples[0] = 0.0
    samples[-1] = 0.0
    return samples


def build_sound_effects() -> dict[str, list[float]]:
    effects: dict[str, list[float]] = {}

    samples = track(0.20)
    add_tone(samples, 0.0, 0.18, 190.0, 0.72, end_frequency=90.0, shape="triangle", decay=3.0)
    add_tone(samples, 0.0, 0.11, 520.0, 0.20, decay=4.0)
    add_noise(samples, 0.0, 0.025, 0.24, 101, lowpass=0.3, decay=2.0)
    effects["token_place"] = samples

    samples = track(0.90)
    add_noise(samples, 0.0, 0.86, 1.0, 202, lowpass=0.18, decay=2.7)
    add_noise(samples, 0.025, 0.30, 0.42, 203, lowpass=0.7, decay=3.2)
    add_tone(samples, 0.0, 0.78, 95.0, 0.82, end_frequency=34.0, decay=2.8)
    effects["explosion"] = samples

    samples = track(0.55)
    add_noise(samples, 0.0, 0.46, 0.78, 304, lowpass=0.45, decay=2.2)
    for index, frequency in enumerate((230.0, 175.0, 310.0, 145.0, 265.0)):
        add_tone(samples, index * 0.045, 0.20, frequency, 0.28, shape="triangle", decay=3.4)
    effects["crate_break"] = samples

    samples = track(0.48)
    for start, frequency in ((0.0, 660.0), (0.09, 880.0), (0.18, 1320.0)):
        add_tone(samples, start, 0.28, frequency, 0.34, decay=2.0)
    effects["pickup"] = samples

    samples = track(0.36)
    add_tone(samples, 0.0, 0.33, 235.0, 0.72, end_frequency=72.0, shape="triangle", decay=1.5)
    add_noise(samples, 0.0, 0.14, 0.24, 505, lowpass=0.5, decay=2.0)
    effects["hurt"] = samples

    samples = track(0.90)
    for index, frequency in enumerate((392.0, 311.0, 233.0, 156.0)):
        add_tone(samples, index * 0.13, 0.39, frequency, 0.32, shape="triangle", decay=1.9)
    add_tone(samples, 0.40, 0.45, 110.0, 0.52, end_frequency=52.0, decay=2.4)
    effects["eliminate"] = samples

    samples = track(0.25)
    add_tone(samples, 0.0, 0.23, 135.0, 0.66, end_frequency=62.0, shape="triangle", decay=1.7)
    add_noise(samples, 0.0, 0.21, 0.34, 707, lowpass=0.15, decay=1.5)
    effects["push"] = samples

    samples = track(0.78)
    add_tone(samples, 0.0, 0.74, 240.0, 0.38, end_frequency=960.0, attack=0.04, decay=0.7)
    add_tone(samples, 0.025, 0.70, 360.0, 0.25, end_frequency=1440.0, attack=0.05, decay=0.8)
    add_tone(samples, 0.05, 0.66, 480.0, 0.17, end_frequency=1920.0, attack=0.06, decay=0.9)
    effects["portal"] = samples

    samples = track(0.58)
    for start in (0.0, 0.28):
        add_tone(samples, start, 0.19, 740.0, 0.28, shape="square", decay=0.5)
        add_tone(samples, start, 0.19, 1110.0, 0.18, decay=0.6)
    effects["gate_warning"] = samples

    samples = track(0.50)
    for index in range(4):
        start = index * 0.11
        add_tone(samples, start, 0.085, 175.0, 0.38, shape="triangle", decay=3.2)
        add_noise(samples, start, 0.038, 0.18, 900 + index, lowpass=0.35, decay=2.8)
    effects["conveyor"] = samples

    samples = track(0.46)
    add_tone(samples, 0.0, 0.43, 220.0, 0.52, end_frequency=1320.0, attack=0.012, decay=0.8)
    add_tone(samples, 0.04, 0.37, 440.0, 0.18, end_frequency=1760.0, attack=0.015, decay=1.0)
    add_noise(samples, 0.0, 0.32, 0.15, 1010, lowpass=0.8, decay=1.8)
    effects["boost"] = samples

    samples = track(0.09)
    add_tone(samples, 0.0, 0.08, 880.0, 0.38, decay=1.2)
    effects["ui_hover"] = samples

    samples = track(0.21)
    add_tone(samples, 0.0, 0.13, 660.0, 0.34, decay=1.4)
    add_tone(samples, 0.07, 0.13, 990.0, 0.34, decay=1.5)
    effects["ui_confirm"] = samples

    samples = track(1.12)
    for start, duration, frequency in (
        (0.0, 0.30, 523.25),
        (0.16, 0.30, 659.25),
        (0.32, 0.30, 783.99),
        (0.52, 0.55, 1046.50),
    ):
        add_tone(samples, start, duration, frequency, 0.34, shape="triangle", decay=1.3)
    add_tone(samples, 0.52, 0.52, 130.81, 0.34, decay=1.6)
    effects["round_start"] = samples

    samples = track(1.00)
    for start in (0.0, 0.30, 0.60):
        add_tone(samples, start, 0.21, 880.0, 0.25, shape="square", decay=0.55)
        add_tone(samples, start, 0.21, 1320.0, 0.20, decay=0.65)
    effects["last_30_warning"] = samples

    # 专属激光发射音效：高频水晶射线扫频 + 轻微电弧噪声
    samples = track(0.32)
    add_tone(samples, 0.0, 0.28, 1980.0, 0.44, end_frequency=340.0, shape="square", attack=0.004, decay=1.8)
    add_tone(samples, 0.0, 0.24, 2640.0, 0.26, end_frequency=680.0, attack=0.005, decay=2.1)
    add_noise(samples, 0.0, 0.14, 0.20, 1401, lowpass=0.65, decay=2.8)
    effects["laser"] = samples

    # 专属护盾抵挡音效：清脆水晶弹反和弦
    samples = track(0.38)
    for start, freq in ((0.0, 659.25), (0.04, 987.77), (0.09, 1318.51), (0.14, 1760.0)):
        add_tone(samples, start, 0.22, freq, 0.28, shape="triangle", attack=0.006, decay=1.6)
    effects["shield_block"] = samples

    # 专属落石砸地音效：厚重低频重击 + 碎石闷响
    samples = track(0.40)
    add_tone(samples, 0.0, 0.34, 118.0, 0.72, end_frequency=36.0, attack=0.003, decay=2.0)
    add_noise(samples, 0.0, 0.28, 0.42, 1505, lowpass=0.14, decay=2.2)
    effects["stone_drop"] = samples

    # 专属踢弹合体音效：金色充能上行琶音
    samples = track(0.50)
    for idx, freq in enumerate((523.25, 659.25, 783.99, 1046.50, 1318.51)):
        add_tone(samples, idx * 0.055, 0.24, freq, 0.30, shape="triangle", attack=0.005, decay=1.4)
    add_tone(samples, 0.22, 0.26, 261.63, 0.28, decay=1.5)
    effects["fuse_merge"] = samples

    # 专属幽灵复仇复活音效：空灵上行魔力回响
    samples = track(0.68)
    for idx, freq in enumerate((440.0, 554.37, 659.25, 880.0, 1108.73)):
        add_tone(samples, idx * 0.08, 0.32, freq, 0.28, attack=0.015, decay=1.2)
    effects["ghost_revive"] = samples

    # 专属寒冰冻结音效：清脆高音冰晶碎裂与霜冻和弦
    samples = track(0.42)
    for start, freq in ((0.0, 1567.98), (0.045, 2093.00), (0.09, 2637.02)):
        add_tone(samples, start, 0.26, freq, 0.28, shape="triangle", attack=0.004, decay=1.9)
    add_noise(samples, 0.0, 0.22, 0.24, 1612, lowpass=0.85, decay=2.4)
    effects["freeze"] = samples

    # 专属炎爆散射音效：灼热火焰喷射轰鸣 + 火星爆裂
    samples = track(0.40)
    add_tone(samples, 0.0, 0.34, 340.0, 0.56, end_frequency=92.0, shape="triangle", attack=0.006, decay=1.8)
    add_noise(samples, 0.0, 0.32, 0.44, 1717, lowpass=0.45, decay=1.9)
    add_tone(samples, 0.04, 0.16, 680.0, 0.22, end_frequency=220.0, decay=2.5)
    effects["fireball"] = samples

    return effects


def build_music() -> dict[str, list[float]]:
    music: dict[str, list[float]] = {}

    beat = 0.5
    samples = track(16 * beat)
    add_chords(samples, [(60, 64, 67), (57, 60, 64), (53, 57, 60), (55, 59, 62)], beat, 0.12)
    add_melody(
        samples,
        [(72, 1), (76, 1), (79, 1), (76, 1), (69, 1), (72, 1), (76, 1), (72, 1),
         (69, 1), (72, 1), (77, 1), (76, 1), (74, 1), (71, 1), (67, 1), (71, 1)],
        beat,
        0.20,
    )
    add_bass(samples, [36, 36, 33, 33, 29, 29, 31, 31] * 2, beat, 0.16)
    music["menu"] = finish_music(samples)

    samples = track(16 * beat)
    add_chords(samples, [(57, 60, 64), (53, 57, 60), (60, 64, 67), (55, 59, 62)], beat, 0.09)
    add_melody(
        samples,
        [(69, 0.5), (72, 0.5), (76, 1), (72, 0.5), (71, 0.5), (69, 1),
         (69, 0.5), (72, 0.5), (77, 1), (76, 0.5), (72, 0.5), (69, 1),
         (76, 0.5), (79, 0.5), (76, 1), (72, 0.5), (76, 0.5), (79, 1),
         (74, 0.5), (71, 0.5), (67, 1), (71, 0.5), (74, 0.5), (79, 1)],
        beat,
        0.18,
    )
    add_bass(samples, [33, 33, 33, 36, 29, 29, 29, 32, 36, 36, 36, 40, 31, 31, 31, 35], beat, 0.17)
    add_drums(samples, beat, 16, 1200)
    music["match"] = finish_music(samples)

    beat = 0.25
    samples = track(16 * beat)
    add_chords(samples, [(57, 60, 64), (57, 60, 64), (53, 57, 60), (55, 59, 62)], beat, 0.10)
    add_melody(
        samples,
        [(81, 0.5), (79, 0.5), (76, 0.5), (72, 0.5), (76, 0.5), (79, 0.5), (81, 1),
         (81, 0.5), (79, 0.5), (76, 0.5), (72, 0.5), (77, 0.5), (76, 0.5), (72, 1),
         (77, 0.5), (81, 0.5), (79, 0.5), (76, 0.5), (72, 0.5), (76, 0.5), (79, 1),
         (79, 0.5), (77, 0.5), (74, 0.5), (71, 0.5), (74, 0.5), (77, 0.5), (79, 1)],
        beat,
        0.19,
    )
    add_bass(samples, [33, 45, 33, 45, 33, 45, 33, 45, 29, 41, 29, 41, 31, 43, 31, 43], beat, 0.18)
    add_drums(samples, beat, 16, 1300)
    music["final_30"] = finish_music(samples)

    beat = 0.3
    samples = track(12 * beat)
    add_chords(samples, [(60, 64, 67), (65, 69, 72), (60, 64, 67)], beat, 0.13)
    add_melody(
        samples,
        [(72, 1), (76, 1), (79, 1), (84, 1), (81, 1), (77, 1), (81, 1), (84, 1),
         (79, 1), (76, 1), (72, 2)],
        beat,
        0.24,
    )
    add_bass(samples, [36, 36, 36, 36, 41, 41, 41, 41, 36, 36, 36, 36], beat, 0.15)
    music["victory"] = finish_music(samples)

    beat = 0.35
    samples = track(8 * beat)
    add_chords(samples, [(57, 60, 64), (55, 59, 62)], beat, 0.13)
    add_melody(samples, [(76, 1), (72, 1), (69, 1), (71, 1), (74, 1), (71, 1), (67, 2)], beat, 0.20)
    add_bass(samples, [33, 33, 33, 33, 31, 31, 31, 31], beat, 0.14)
    music["draw"] = finish_music(samples)

    # 新春庙会专属 BGM：喜庆五声民乐古筝弹拨 + 堂鼓木鱼切分律动（32 拍无缝循环）
    ny_beat = 0.36
    samples = track(32 * ny_beat)
    ny_melody = [
        (79, 0.5), (81, 0.5), (84, 1.0), (81, 0.5), (79, 0.5), (76, 1.0),
        (74, 0.5), (76, 0.5), (79, 1.0), (76, 0.5), (74, 0.5), (72, 1.0),
        (74, 0.5), (76, 0.5), (79, 0.5), (81, 0.5), (84, 1.0), (79, 1.0),
        (81, 0.5), (79, 0.5), (76, 0.5), (74, 0.5), (79, 2.0),
        (84, 0.5), (81, 0.5), (79, 0.5), (81, 0.5), (76, 1.0), (79, 1.0),
        (74, 0.5), (76, 0.5), (72, 0.5), (74, 0.5), (69, 1.0), (72, 1.0),
        (74, 0.5), (76, 0.5), (79, 0.5), (84, 0.5), (81, 1.0), (79, 1.0),
        (76, 0.5), (74, 0.5), (72, 0.5), (74, 0.5), (72, 2.0),
    ]
    cursor = 0.0
    for note, beats in ny_melody:
        dur = beats * ny_beat
        add_plucked_note(samples, cursor, dur * 1.15, note, 0.24)
        cursor += dur
    # Pentatonic arpeggio companion strings + warm octave bass
    ny_arp = [60, 64, 67, 72, 62, 67, 69, 74, 60, 64, 67, 72, 67, 64, 62, 67] * 2
    for idx, n in enumerate(ny_arp):
        add_plucked_note(samples, idx * ny_beat, ny_beat * 0.9, n, 0.09)
    ny_bass = [48, 48, 43, 43, 45, 45, 43, 43, 48, 48, 45, 45, 43, 43, 48, 48] * 2
    add_bass(samples, ny_bass, ny_beat, 0.14)
    add_newyear_drums(samples, ny_beat, 32, 2100)
    music["newyear"] = finish_music(samples)

    # 圣诞雪镇专属 BGM：晶莹八音盒主旋律 + 暖冬和弦铺底 + 清脆雪橇铃铛（32 拍无缝循环）
    cm_beat = 0.38
    samples = track(32 * cm_beat)
    cm_chords = [
        (60, 64, 67, 71), (57, 60, 64, 67), (53, 57, 60, 64), (55, 59, 62, 65),
        (60, 64, 67, 71), (62, 65, 69, 72), (55, 59, 62, 67), (60, 64, 67, 72),
    ]
    add_chords(samples, cm_chords, cm_beat, 0.085)
    cm_melody = [
        (76, 1.0), (79, 0.5), (84, 0.5), (83, 1.0), (79, 1.0),
        (76, 1.0), (79, 0.5), (81, 0.5), (76, 2.0),
        (77, 1.0), (81, 0.5), (84, 0.5), (83, 1.0), (79, 1.0),
        (74, 1.0), (76, 0.5), (79, 0.5), (74, 2.0),
        (76, 1.0), (79, 0.5), (84, 0.5), (86, 1.0), (84, 1.0),
        (81, 1.0), (77, 0.5), (81, 0.5), (84, 2.0),
        (83, 1.0), (79, 0.5), (81, 0.5), (79, 1.0), (74, 1.0),
        (72, 1.0), (76, 0.5), (79, 0.5), (72, 2.0),
    ]
    cursor = 0.0
    for note, beats in cm_melody:
        dur = beats * cm_beat
        add_musicbox_note(samples, cursor, dur * 1.35, note, 0.25)
        cursor += dur
    cm_bass = [48, 48, 48, 48, 45, 45, 45, 45, 41, 41, 41, 41, 43, 43, 43, 43,
               48, 48, 48, 48, 50, 50, 50, 50, 43, 43, 43, 43, 48, 48, 43, 43]
    add_bass(samples, cm_bass, cm_beat, 0.12)
    for i in range(32):
        # Iconic cheerful sleigh-bell jingle shimmer on every beat & offbeat pickup
        add_sleigh_bell(samples, i * cm_beat, 0.16, 0.12 if i % 2 == 0 else 0.08, 2500 + i)
        if i % 4 == 3:
            add_sleigh_bell(samples, (i + 0.5) * cm_beat, 0.12, 0.10, 2600 + i)
    music["christmas"] = finish_music(samples)

    # 落板求生专属 BGM：138 BPM 活力派对电子鼓点 + 弹性八度贝斯 + 跃动跳跃音阶（32 步无缝循环）
    sd_step = 0.217
    samples = track(32 * sd_step)
    sd_bass_line = [
        36, 48, 36, 48, 36, 48, 43, 48,
        43, 55, 43, 55, 43, 55, 47, 55,
        45, 57, 45, 57, 45, 57, 48, 57,
        41, 53, 41, 53, 43, 55, 47, 55,
    ]
    for idx, n in enumerate(sd_bass_line):
        add_tone(
            samples,
            idx * sd_step,
            sd_step * 0.82,
            440.0 * 2.0 ** ((n - 69) / 12.0),
            0.22,
            shape="triangle",
            attack=0.004,
            decay=1.5,
        )
    sd_lead = [
        (72, 1), (76, 1), (79, 1), (84, 1), (79, 1), (76, 1), (79, 2),
        (74, 1), (79, 1), (83, 1), (86, 1), (83, 1), (79, 1), (83, 2),
        (76, 1), (81, 1), (84, 1), (88, 1), (84, 1), (81, 1), (84, 2),
        (77, 1), (81, 1), (84, 1), (83, 1), (79, 1), (76, 1), (74, 2),
    ]
    cursor = 0.0
    for note, steps in sd_lead:
        dur = steps * sd_step
        add_tone(
            samples,
            cursor,
            dur * 0.85,
            440.0 * 2.0 ** ((note - 69) / 12.0),
            0.18,
            shape="square",
            attack=0.004,
            decay=1.9,
        )
        add_musicbox_note(samples, cursor, dur * 0.9, note + 12, 0.10)
        cursor += dur
    add_party_drums(samples, sd_step, 32, 2900)
    music["sky_drop"] = finish_music(samples)

    # Boss 合作突袭专属 BGM：144 BPM 史诗冒险 Boss 战主题（英雄弦乐琶音 + 燃系铜管主旋律 + 强力定音鼓，32 拍无缝循环）
    bs_step = 0.2083
    samples = track(32 * bs_step)
    bs_chords = [
        (57, 60, 64), (53, 57, 60), (55, 59, 62), (52, 56, 59),
        (57, 60, 64), (50, 53, 57), (53, 57, 60), (52, 56, 59),
    ]
    add_chords(samples, bs_chords, bs_step, 0.10)
    bs_bass = [
        33, 33, 45, 33, 33, 45, 40, 45,
        29, 29, 41, 29, 31, 31, 43, 31,
        33, 33, 45, 33, 26, 26, 38, 26,
        29, 29, 41, 29, 28, 31, 35, 40,
    ]
    for idx, n in enumerate(bs_bass):
        add_tone(
            samples,
            idx * bs_step,
            bs_step * 0.88,
            440.0 * 2.0 ** ((n - 69) / 12.0),
            0.22,
            shape="triangle",
            attack=0.004,
            decay=1.4,
        )
    bs_lead = [
        (69, 1.5), (72, 0.5), (76, 1.0), (81, 1.0), (79, 1.0), (76, 1.0), (74, 2.0),
        (72, 1.5), (76, 0.5), (79, 1.0), (77, 1.0), (76, 1.0), (74, 1.0), (76, 2.0),
        (81, 1.5), (79, 0.5), (76, 1.0), (81, 1.0), (83, 1.0), (84, 1.0), (81, 2.0),
        (79, 1.0), (77, 1.0), (76, 1.0), (74, 1.0), (76, 1.5), (74, 0.5), (71, 2.0),
    ]
    cursor = 0.0
    for note, steps in bs_lead:
        dur = steps * bs_step
        freq = 440.0 * 2.0 ** ((note - 69) / 12.0)
        add_tone(samples, cursor, dur * 0.90, freq, 0.17, shape="square", attack=0.006, decay=1.3)
        add_tone(samples, cursor, dur * 0.92, freq * 0.5, 0.12, shape="triangle", attack=0.008, decay=1.2)
        cursor += dur
    add_party_drums(samples, bs_step, 32, 3300)
    music["boss"] = finish_music(samples)

    return music


def write_wav(path: Path, samples: list[float], peak: float) -> None:
    if not samples or not any(samples):
        raise ValueError(f"Refusing to write empty audio: {path.name}")
    if not all(math.isfinite(sample) for sample in samples):
        raise ValueError(f"Non-finite sample in {path.name}")

    maximum = max(abs(sample) for sample in samples)
    scale = peak / maximum
    pcm = array(
        "h",
        (
            round(max(-1.0, min(1.0, sample * scale)) * 32_767)
            for sample in samples
        ),
    )
    if sys.byteorder != "little":
        pcm.byteswap()

    temporary_path = path.with_name(path.name + ".tmp")
    try:
        with wave.open(str(temporary_path), "wb") as output:
            output.setparams((1, 2, SAMPLE_RATE, 0, "NONE", "not compressed"))
            output.writeframes(pcm.tobytes())
        temporary_path.replace(path)
    finally:
        if temporary_path.exists():
            temporary_path.unlink()


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    effects = build_sound_effects()
    music = build_music()
    for name, samples in effects.items():
        write_wav(OUTPUT_DIR / f"sfx_{name}.wav", samples, SFX_PEAK)
    for name, samples in music.items():
        write_wav(OUTPUT_DIR / f"music_{name}.wav", samples, MUSIC_PEAK)
    print(f"Generated {len(effects)} sound effects and {len(music)} music tracks in {OUTPUT_DIR}")


if __name__ == "__main__":
    main()