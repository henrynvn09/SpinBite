#!/usr/bin/env python3
"""
SpinBite Audio Effects Synthesizer
Generates clean, low-latency 16-bit PCM WAV sound effects using Python standard library.
"""

import math
import os
import struct
import wave

SAMPLE_RATE = 44100

def write_wav(filename, samples):
    os.makedirs(os.path.dirname(filename), exist_ok=True)
    with wave.open(filename, 'w') as wav_file:
        wav_file.setnchannels(1)        # Mono
        wav_file.setsampwidth(2)       # 16-bit
        wav_file.setframerate(SAMPLE_RATE)
        packed = bytearray()
        for s in samples:
            # Clamp to [-1.0, 1.0]
            val = max(-1.0, min(1.0, s))
            int_val = int(val * 32767.0)
            packed.extend(struct.pack('<h', int_val))
        wav_file.writeframes(packed)
    print(f"Generated {filename} ({len(samples)} samples, {len(samples)/SAMPLE_RATE:.3f}s)")

def generate_tick():
    """Short crisp mechanical peg ratchet tick."""
    duration = 0.025  # 25 ms
    num_samples = int(SAMPLE_RATE * duration)
    samples = []
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 220.0)  # Sharp decay
        # Frequency chirp: 1600Hz down to 600Hz
        freq = 1600.0 - (1000.0 * (i / num_samples))
        val = math.sin(2.0 * math.pi * freq * t) * env
        # Add subtle woodbody overtone
        val += 0.4 * math.sin(2.0 * math.pi * 850.0 * t) * env
        samples.append(val * 0.9)
    return samples

def generate_win():
    """Harmonic celebratory arpeggio chime: C6 (1046Hz), E6 (1318Hz), G6 (1568Hz) + C7 (2093Hz)."""
    duration = 0.85  # 850 ms
    num_samples = int(SAMPLE_RATE * duration)
    samples = [0.0] * num_samples
    
    notes = [
        (0.00, 1046.50, 0.65),  # C6
        (0.12, 1318.51, 0.75),  # E6
        (0.24, 1567.98, 0.85),  # G6
        (0.36, 2093.00, 0.95),  # C7
    ]
    
    for start_t, freq, amp in notes:
        start_idx = int(start_t * SAMPLE_RATE)
        for i in range(start_idx, num_samples):
            t = (i - start_idx) / SAMPLE_RATE
            env = math.exp(-t * 4.8)  # Ringing bell decay
            # Fundamental + soft octave overtone
            val = math.sin(2.0 * math.pi * freq * t) + 0.3 * math.sin(2.0 * math.pi * freq * 2.0 * t)
            samples[i] += val * env * amp * 0.35
            
    return samples

def generate_whoosh():
    """Tactile mechanical ratchet crank wind-up and spin release."""
    duration = 0.32  # 320 ms
    num_samples = int(SAMPLE_RATE * duration)
    samples = [0.0] * num_samples

    # Rapid accelerating burst of mechanical ratchet teeth clicks
    clicks = [0.00, 0.045, 0.085, 0.120, 0.150, 0.175, 0.195, 0.210]
    for idx, start_t in enumerate(clicks):
        start_idx = int(start_t * SAMPLE_RATE)
        base_freq = 1200.0 + idx * 160.0
        click_dur = 0.024
        click_samples = int(click_dur * SAMPLE_RATE)
        for i in range(click_samples):
            target_idx = start_idx + i
            if target_idx >= num_samples:
                break
            t = i / SAMPLE_RATE
            env = math.exp(-t * 260.0)
            val = (math.sin(2.0 * math.pi * base_freq * t) +
                   0.45 * math.sin(2.0 * math.pi * (base_freq * 1.85) * t) +
                   0.25 * math.sin(2.0 * math.pi * 3400.0 * t)) * env
            samples[target_idx] += val * 0.75

    # Smooth resonant mechanical release tail
    release_start = int(0.200 * SAMPLE_RATE)
    for i in range(release_start, num_samples):
        t = (i - release_start) / SAMPLE_RATE
        env = math.sin(math.pi * ((i - release_start) / (num_samples - release_start))) ** 1.5
        tail_val = math.sin(2.0 * math.pi * (520.0 + 380.0 * (1.0 - t / 0.12)) * t) * env * 0.35
        samples[i] += tail_val

    # Normalize max amplitude to avoid clipping
    max_val = max(abs(s) for s in samples) or 1.0
    return [s / max_val * 0.92 for s in samples]


def generate_pop():
    """Light resonant bubble pop for veto/toggle."""
    duration = 0.040  # 40 ms
    num_samples = int(SAMPLE_RATE * duration)
    samples = []
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 120.0)
        freq = 900.0 + 1200.0 * math.exp(-t * 180.0)
        val = math.sin(2.0 * math.pi * freq * t) * env
        samples.append(val * 0.85)
    return samples

def generate_rattle():
    """Playful dice/maraca rattle for shake detection."""
    duration = 0.18  # 180 ms
    num_samples = int(SAMPLE_RATE * duration)
    samples = [0.0] * num_samples
    
    # 3 rapid mini-clicks
    clicks = [0.00, 0.05, 0.11]
    for start_t in clicks:
        start_idx = int(start_t * SAMPLE_RATE)
        for i in range(start_idx, min(start_idx + int(0.04 * SAMPLE_RATE), num_samples)):
            t = (i - start_idx) / SAMPLE_RATE
            env = math.exp(-t * 160.0)
            val = (math.sin(2.0 * math.pi * 2200.0 * t) + 0.5 * math.sin(2.0 * math.pi * 3800.0 * t)) * env
            samples[i] += val * 0.55
            
    return samples

import random

def generate_natural_wind():
    """Natural rushing air gust (wind swoosh)."""
    random.seed(42)
    duration = 0.35  # 350 ms
    num_samples = int(SAMPLE_RATE * duration)
    noise = [(random.random() * 2.0 - 1.0) for _ in range(num_samples)]
    samples = []
    y1, y2 = 0.0, 0.0
    for i in range(num_samples):
        prog = i / num_samples
        env = math.sin(math.pi * prog) ** 1.8
        cutoff = 250.0 + 2600.0 * (math.sin(math.pi * prog) ** 1.2)
        rc = 1.0 / (2.0 * math.pi * cutoff)
        dt = 1.0 / SAMPLE_RATE
        alpha = dt / (rc + dt)
        y1 = y1 + alpha * (noise[i] - y1)
        y2 = y2 + alpha * (y1 - y2)
        samples.append(y2 * env)
    max_val = max(abs(s) for s in samples) or 1.0
    return [s / max_val * 0.90 for s in samples]

def generate_slot_lever():
    """Casino slot machine lever arm pull with spring snap and heavy latch chunk."""
    duration = 0.38
    num_samples = int(SAMPLE_RATE * duration)
    samples = [0.0] * num_samples
    pull_samples = int(0.08 * SAMPLE_RATE)
    for i in range(pull_samples):
        t = i / SAMPLE_RATE
        env = math.sin(math.pi * (i / pull_samples))
        samples[i] += 0.35 * math.sin(2.0 * math.pi * (220.0 + 180.0 * t) * t) * env
    chunk_start = int(0.09 * SAMPLE_RATE)
    for i in range(chunk_start, num_samples):
        t = (i - chunk_start) / SAMPLE_RATE
        env = math.exp(-t * 85.0)
        val = 0.7 * math.sin(2.0 * math.pi * 110.0 * t) + \
              0.4 * math.sin(2.0 * math.pi * 680.0 * t) + \
              0.25 * math.sin(2.0 * math.pi * 1450.0 * t)
        samples[i] += val * env
    spring_start = int(0.16 * SAMPLE_RATE)
    for i in range(spring_start, num_samples):
        t = (i - spring_start) / SAMPLE_RATE
        env = math.exp(-t * 22.0)
        val = 0.25 * math.sin(2.0 * math.pi * 880.0 * t)
        samples[i] += val * env
    max_val = max(abs(s) for s in samples) or 1.0
    return [s / max_val * 0.92 for s in samples]

def generate_retro_arcade_rev():
    """Chiptune arcade motor spin-up rev."""
    duration = 0.28
    num_samples = int(SAMPLE_RATE * duration)
    samples = []
    for i in range(num_samples):
        prog = i / num_samples
        t = i / SAMPLE_RATE
        env = math.sin(math.pi * prog) ** 1.3
        freq = 180.0 + 920.0 * (prog ** 1.8)
        phase = (t * freq) % 1.0
        val = 0.6 if phase < 0.28 else -0.6
        samples.append(val * env * 0.75)
    return samples

def generate_whip_crack():
    """Sharp dynamic whip crack with snappy transient snap."""
    duration = 0.24
    num_samples = int(SAMPLE_RATE * duration)
    samples = [0.0] * num_samples
    snap_samples = int(0.018 * SAMPLE_RATE)
    for i in range(snap_samples):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 400.0)
        val = (math.sin(2.0 * math.pi * 3200.0 * t) + 0.6 * math.sin(2.0 * math.pi * 5400.0 * t)) * env
        samples[i] += val * 0.9
    swish_start = int(0.015 * SAMPLE_RATE)
    for i in range(swish_start, num_samples):
        t = (i - swish_start) / SAMPLE_RATE
        env = math.exp(-t * 28.0)
        val = math.sin(2.0 * math.pi * (800.0 - 450.0 * (t / 0.2)) * t) * env * 0.4
        samples[i] += val
    max_val = max(abs(s) for s in samples) or 1.0
    return [s / max_val * 0.90 for s in samples]

def generate_sci_fi_surge():
    """Futuristic hyper-drive energy surge."""
    duration = 0.30
    num_samples = int(SAMPLE_RATE * duration)
    samples = []
    for i in range(num_samples):
        prog = i / num_samples
        t = i / SAMPLE_RATE
        env = math.sin(math.pi * prog) ** 1.6
        freq = 220.0 * (2.8 ** (prog * 3.0))
        val = math.sin(2.0 * math.pi * freq * t) * (1.0 + 0.5 * math.sin(2.0 * math.pi * 45.0 * t))
        samples.append(val * env * 0.75)
    max_val = max(abs(s) for s in samples) or 1.0
    return [s / max_val * 0.90 for s in samples]

def peg_strike_timber(t, intensity=1.0, freq_scale=1.0):
    env = math.exp(-t * 240.0)
    freq = (1500.0 - (900.0 * min(1.0, t * 50.0))) * freq_scale
    val = (math.sin(2.0 * math.pi * freq * t) + 0.4 * math.sin(2.0 * math.pi * 850.0 * freq_scale * t)) * env
    return val * intensity

def generate_wheel_push_flutter():
    """Tactile wheel rim grab/push with accelerating peg flapper flutter matching tick.wav."""
    duration = 0.36
    num_samples = int(SAMPLE_RATE * duration)
    samples = [0.0] * num_samples

    # 1. Hand push impulse on the rim (0ms - 45ms)
    for i in range(int(0.045 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        env = math.sin(math.pi * (t / 0.045))
        thud = 0.45 * math.sin(2.0 * math.pi * 160.0 * t) + 0.25 * math.sin(2.0 * math.pi * 420.0 * t)
        samples[i] += thud * env

    # 2. Rapid peg flutter accelerating into top rolling speed
    t_curr = 0.025
    interval = 0.024
    while t_curr < duration - 0.03:
        start_idx = int(t_curr * SAMPLE_RATE)
        for j in range(int(0.015 * SAMPLE_RATE)):
            idx = start_idx + j
            if idx < num_samples:
                t = j / SAMPLE_RATE
                samples[idx] += peg_strike_timber(t, intensity=0.72)
        t_curr += interval
        interval = max(0.013, interval * 0.94)

    # 3. Smooth bearing friction whir beneath the pegs
    for i in range(num_samples):
        t = i / SAMPLE_RATE
        prog = i / num_samples
        env = math.sin(math.pi * prog) ** 1.5
        bearing = math.sin(2.0 * math.pi * (320.0 + 140.0 * prog) * t) * 0.15
        samples[i] += bearing * env

    m = max(abs(s) for s in samples) or 1.0
    return [s / m * 0.92 for s in samples]

def generate_carnival_spinup():
    """Resonant wooden carnival wheel launch with heavy rim contact and wooden peg whir."""
    duration = 0.38
    num_samples = int(SAMPLE_RATE * duration)
    samples = [0.0] * num_samples

    for i in range(int(0.05 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        env = math.sin(math.pi * (t / 0.05))
        slap = 0.55 * math.sin(2.0 * math.pi * 130.0 * t) + 0.35 * math.sin(2.0 * math.pi * 310.0 * t)
        samples[i] += slap * env

    t_curr = 0.030
    interval = 0.026
    while t_curr < duration - 0.02:
        start_idx = int(t_curr * SAMPLE_RATE)
        for j in range(int(0.016 * SAMPLE_RATE)):
            idx = start_idx + j
            if idx < num_samples:
                t = j / SAMPLE_RATE
                samples[idx] += peg_strike_timber(t, intensity=0.75, freq_scale=0.92)
        t_curr += interval
        interval = max(0.011, interval * 0.92)

    m = max(abs(s) for s in samples) or 1.0
    return [s / m * 0.92 for s in samples]

def generate_roulette_bearing():
    """Crisp metallic ball-bearing glide with rapid pointer clicks."""
    duration = 0.34
    num_samples = int(SAMPLE_RATE * duration)
    samples = [0.0] * num_samples

    for i in range(int(0.025 * SAMPLE_RATE)):
        t = i / SAMPLE_RATE
        env = math.exp(-t * 180.0)
        samples[i] += (0.6 * math.sin(2.0 * math.pi * 1850.0 * t) + 0.3 * math.sin(2.0 * math.pi * 3200.0 * t)) * env

    t_curr = 0.018
    interval = 0.020
    while t_curr < duration - 0.02:
        start_idx = int(t_curr * SAMPLE_RATE)
        for j in range(int(0.012 * SAMPLE_RATE)):
            idx = start_idx + j
            if idx < num_samples:
                t = j / SAMPLE_RATE
                samples[idx] += peg_strike_timber(t, intensity=0.68, freq_scale=1.15)
        t_curr += interval
        interval = max(0.009, interval * 0.93)

    for i in range(num_samples):
        t = i / SAMPLE_RATE
        prog = i / num_samples
        env = math.sin(math.pi * prog) ** 1.4
        bearing = math.sin(2.0 * math.pi * (540.0 + 260.0 * prog) * t) * 0.12
        samples[i] += bearing * env

    m = max(abs(s) for s in samples) or 1.0
    return [s / m * 0.92 for s in samples]

def main():
    target_dir = "app/assets/audio"
    write_wav(os.path.join(target_dir, "tick.wav"), generate_tick())
    write_wav(os.path.join(target_dir, "win.wav"), generate_win())
    # whoosh.wav is now the acoustically matching physical wheel push & flutter
    write_wav(os.path.join(target_dir, "whoosh.wav"), generate_wheel_push_flutter())
    write_wav(os.path.join(target_dir, "pop.wav"), generate_pop())
    write_wav(os.path.join(target_dir, "rattle.wav"), generate_rattle())

    # Export selectable variants for spin launch button
    var_dir = os.path.join(target_dir, "variants")
    write_wav(os.path.join(var_dir, "wheel_push_flutter.wav"), generate_wheel_push_flutter())
    write_wav(os.path.join(var_dir, "carnival_wheel_spinup.wav"), generate_carnival_spinup())
    write_wav(os.path.join(var_dir, "roulette_bearing_spin.wav"), generate_roulette_bearing())
    write_wav(os.path.join(var_dir, "1_ratchet_crank.wav"), generate_whoosh())
    write_wav(os.path.join(var_dir, "2_natural_wind_whoosh.wav"), generate_natural_wind())
    write_wav(os.path.join(var_dir, "3_casino_slot_lever.wav"), generate_slot_lever())
    write_wav(os.path.join(var_dir, "4_retro_arcade_rev.wav"), generate_retro_arcade_rev())
    write_wav(os.path.join(var_dir, "5_whip_crack.wav"), generate_whip_crack())
    write_wav(os.path.join(var_dir, "6_sci_fi_surge.wav"), generate_sci_fi_surge())
    print("All SpinBite sound effects and launch variants generated successfully!")

if __name__ == "__main__":
    main()
