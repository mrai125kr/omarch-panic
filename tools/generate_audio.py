"""Generate Omarch Panic's deterministic, original PCM audio assets."""

import math
import struct
import wave
from pathlib import Path


SAMPLE_RATE = 44_100
ATTACK_RELEASE_SECONDS = 0.004
OUTPUT_DIRECTORY = Path(__file__).resolve().parents[1] / "assets" / "audio"

CUES = {
    "move.wav": [(880, 0.025)],
    "retract.wav": [(660, 0.035), (520, 0.035)],
    "claim.wav": [(440, 0.06), (660, 0.06), (880, 0.10)],
    "hit.wav": [(180, 0.10), (120, 0.16)],
    "attack.wav": [(310, 0.04), (465, 0.06)],
    "item.wav": [(660, 0.05), (990, 0.10)],
    "warning.wav": [(920, 0.045)],
    "clear.wav": [(440, 0.08), (554, 0.08), (659, 0.08), (880, 0.20)],
    "ending.wav": [(220, 0.10), (330, 0.10), (440, 0.10), (660, 0.15), (880, 0.30)],
}


def note_samples(frequency, duration, level=0.28):
    count = round(duration * SAMPLE_RATE)
    edge = max(1, round(ATTACK_RELEASE_SECONDS * SAMPLE_RATE))
    samples = []
    for index in range(count):
        phase = math.sin(2 * math.pi * frequency * index / SAMPLE_RATE)
        envelope = min(1.0, index / edge, (count - 1 - index) / edge)
        samples.append((1.0 if phase >= 0 else -1.0) * level * max(0.0, envelope))
    return samples


def append_note(buffer, frequency, duration, level=0.28):
    buffer.extend(note_samples(frequency, duration, level))


def append_silence(buffer, duration):
    buffer.extend([0.0] * round(duration * SAMPLE_RATE))


def fit_duration(samples, seconds):
    target = round(seconds * SAMPLE_RATE)
    if len(samples) < target:
        samples.extend([0.0] * (target - len(samples)))
    del samples[target:]
    fade = round(0.020 * SAMPLE_RATE)
    for index in range(fade):
        sample_index = target - fade + index
        samples[sample_index] *= (fade - 1 - index) / max(1, fade - 1)
    return samples


def title_loop():
    samples = []
    notes = (220.00, 261.63, 329.63, 261.63)
    for pulse in range(8):
        append_note(samples, notes[pulse % len(notes)], 0.105, 0.16)
        append_silence(samples, 0.895)
    return fit_duration(samples, 8)


def play_loop():
    samples = []
    notes = (110.00, 164.81, 130.81, 164.81)
    for pulse in range(32):
        append_note(samples, notes[pulse % len(notes)], 0.075, 0.13)
        append_silence(samples, 0.175)
    return fit_duration(samples, 8)


def write_wave(path, samples):
    path.parent.mkdir(parents=True, exist_ok=True)
    frames = bytearray()
    for sample in samples:
        value = round(max(-1.0, min(1.0, sample)) * 32767)
        frames.extend(struct.pack("<h", value))
    with wave.open(str(path), "wb") as output:
        output.setnchannels(1)
        output.setsampwidth(2)
        output.setframerate(SAMPLE_RATE)
        output.writeframes(frames)


def main():
    for filename, notes in CUES.items():
        samples = []
        for frequency, duration in notes:
            append_note(samples, frequency, duration)
        write_wave(OUTPUT_DIRECTORY / filename, samples)
    write_wave(OUTPUT_DIRECTORY / "title-loop.wav", title_loop())
    write_wave(OUTPUT_DIRECTORY / "play-loop.wav", play_loop())


if __name__ == "__main__":
    main()
