#!/usr/bin/env python3
"""
SleepSplice (Somnium) — Procedural Retro Lo-Fi SFX Generator
Uses only Python standard library modules (wave, math, random, array, pathlib)
to synthesize lightweight 16-bit mono PCM .wav files into game/assets/audio/.
"""

from array import array
import math
from pathlib import Path
import random
import wave

SAMPLE_RATE = 22050
TWO_PI = 2.0 * math.pi


def clamp(val: float, lo: float = -1.0, hi: float = 1.0) -> float:
	if val < lo:
		return lo
	if val > hi:
		return hi
	return val


def quantize_lofi(val: float, levels: int = 128) -> float:
	"""Subtle retro bit-depth quantization without harsh digital clipping."""
	return round(clamp(val) * levels) / float(levels)


def write_wav(path: Path, samples: list[float], gain: float = 0.85) -> None:
	path.parent.mkdir(parents=True, exist_ok=True)
	pcm = array("h")
	for s in samples:
		v = int(round(clamp(s * gain) * 32767.0))
		pcm.append(v)
	with wave.open(str(path), "wb") as wf:
		wf.setnchannels(1)
		wf.setsampwidth(2)
		wf.setframerate(SAMPLE_RATE)
		wf.writeframes(pcm.tobytes())


def gen_rain_loop() -> list[float]:
	"""Seamless 2.8s muffled night rain loop against a noir shop window."""
	rng = random.Random(101)
	n = int(SAMPLE_RATE * 2.8)
	raw_white = [rng.uniform(-1.0, 1.0) for _ in range(n)]

	# Soft windowpane droplets wrapped circularly modulo n for seamless loop
	droplets = [0.0] * n
	for _ in range(115):
		start = rng.randrange(n)
		freq = rng.uniform(650.0, 1850.0)
		amp = rng.uniform(0.05, 0.16)
		length = int(SAMPLE_RATE * rng.uniform(0.008, 0.020))
		for k in range(length):
			t = k / float(SAMPLE_RATE)
			env = math.exp(-k / max(1.0, length * 0.24))
			idx = (start + k) % n
			droplets[idx] += math.sin(TWO_PI * freq * t) * env * amp

	# Warm up cascaded band-pass filter across one full cycle so loop boundary is seamless
	lp1 = 0.0
	lp2 = 0.0
	hp_prev_in = 0.0
	hp_prev_out = 0.0
	out = [0.0] * n

	for pass_idx in range(2):
		for i in range(n):
			x = raw_white[i] * 0.52 + droplets[i]
			# Gentle high-pass (~180 Hz) to keep bass clean on mobile speakers
			hp = 0.945 * (hp_prev_out + x - hp_prev_in)
			hp_prev_in = x
			hp_prev_out = hp
			# Warm lo-fi low-pass (~2.1 kHz) for muffled rain-on-glass character
			lp1 += 0.24 * (hp - lp1)
			lp2 += 0.28 * (lp1 - lp2)
			if pass_idx == 1:
				# Subtle slow room air swell that completes an integer cycle over n
				swell = 0.90 + 0.10 * math.sin(TWO_PI * (i / float(n)))
				out[i] = quantize_lofi(lp2 * swell, 256)
	return out


def gen_tape_tick() -> list[float]:
	"""Short tactile sprocket/playhead tick when scrubbing between tape frames (~42 ms)."""
	rng = random.Random(202)
	n = int(SAMPLE_RATE * 0.042)
	out: list[float] = []
	lp = 0.0
	for i in range(n):
		t = i / float(SAMPLE_RATE)
		env_click = math.exp(-t * 145.0)
		env_body = math.exp(-t * 68.0)
		# Woody-metallic reel tooth impulse + subtle tape hiss
		tone = (
			0.55 * math.sin(TWO_PI * (1280.0 - 420.0 * (i / float(n))) * t) * env_click
			+ 0.35 * math.sin(TWO_PI * 310.0 * t) * env_body
			+ 0.22 * rng.uniform(-1.0, 1.0) * env_click
		)
		lp += 0.55 * (tone - lp)
		out.append(quantize_lofi(lp, 96))
	return out


def gen_btn_click() -> list[float]:
	"""Thocky two-stage mechanical cassette transport key press (~76 ms)."""
	rng = random.Random(303)
	n = int(SAMPLE_RATE * 0.076)
	latch_idx = int(SAMPLE_RATE * 0.015)
	out: list[float] = []
	lp = 0.0
	for i in range(n):
		t = i / float(SAMPLE_RATE)
		# Stage 1: crisp switch actuation snap
		e1 = math.exp(-t * 130.0)
		snap = (
			0.55 * math.sin(TWO_PI * (1550.0 * math.exp(-t * 45.0)) * t)
			+ 0.40 * rng.uniform(-1.0, 1.0)
		) * e1

		# Stage 2: warm low-mid chassis bottom-out thock at 15 ms
		thock = 0.0
		if i >= latch_idx:
			t2 = (i - latch_idx) / float(SAMPLE_RATE)
			e2 = math.exp(-t2 * 72.0)
			thock = (
				0.72 * math.sin(TWO_PI * 185.0 * t2)
				+ 0.34 * math.sin(TWO_PI * 390.0 * t2)
				+ 0.18 * rng.uniform(-1.0, 1.0) * math.exp(-t2 * 190.0)
			) * e2

		mix = snap + thock
		lp += 0.52 * (mix - lp)
		out.append(quantize_lofi(lp, 112))
	return out


def gen_anomaly_buzz() -> list[float]:
	"""Short CRT oscilloscope / magnetic anomaly interference buzz (~185 ms)."""
	rng = random.Random(404)
	n = int(SAMPLE_RATE * 0.185)
	out: list[float] = []
	held_noise = 0.0
	lp = 0.0
	for i in range(n):
		t = i / float(SAMPLE_RATE)
		if i % 7 == 0:
			held_noise = rng.uniform(-1.0, 1.0)

		# Smooth 8 ms fade-in and exponential tail so it feels gritty, not ear-piercing
		attack = min(1.0, t / 0.008)
		release = min(1.0, (n - i) / (SAMPLE_RATE * 0.040))
		flutter = 0.68 + 0.32 * math.sin(TWO_PI * 34.0 * t)

		# Detuned low-mid pulse wave + sample-and-hold CRT static
		saw1 = 2.0 * ((t * 116.0) % 1.0) - 1.0
		saw2 = 2.0 * ((t * 121.5) % 1.0) - 1.0
		sub = math.sin(TWO_PI * 235.0 * t + 0.8 * held_noise)
		raw = (0.32 * saw1 + 0.28 * saw2 + 0.22 * sub + 0.36 * held_noise) * flutter * attack * release
		lp += 0.34 * (raw - lp)
		out.append(quantize_lofi(lp, 64))
	return out


def gen_play_ok() -> list[float]:
	"""Warm lo-fi analog synth chime for a successful dream tape repair (~390 ms)."""
	n = int(SAMPLE_RATE * 0.39)
	notes = [
		(0.00, 0.16, 440.00),   # A4
		(0.10, 0.20, 523.25),   # C5
		(0.20, 0.39, 659.25),   # E5
	]
	out: list[float] = []
	lp = 0.0
	for i in range(n):
		t = i / float(SAMPLE_RATE)
		# Subtle analog tape wow/vibrato
		wow = 1.0 + 0.0035 * math.sin(TWO_PI * 5.5 * t)
		sample = 0.0
		for t_start, t_end, freq in notes:
			if t >= t_start:
				dt = t - t_start
				dur = max(0.05, t_end - t_start + 0.10)
				if dt <= dur:
					att = min(1.0, dt / 0.010)
					dec = math.exp(-dt * 7.5)
					f = freq * wow
					# Warm triangle + soft octave sine
					tri = (2.0 / math.pi) * math.asin(math.sin(TWO_PI * f * dt))
					harm = 0.25 * math.sin(TWO_PI * (f * 2.0) * dt)
					sample += (0.72 * tri + harm) * att * dec * 0.52
		lp += 0.38 * (sample - lp)
		out.append(quantize_lofi(lp, 128))
	return out


def gen_play_fail() -> list[float]:
	"""Detuned tape-sag failure tone when anomaly persists or cassette burns (~430 ms)."""
	rng = random.Random(505)
	n = int(SAMPLE_RATE * 0.43)
	out: list[float] = []
	phase1 = 0.0
	phase2 = 0.0
	lp = 0.0
	for i in range(n):
		t = i / float(SAMPLE_RATE)
		# Two-step descending dissonant droop (311 Hz Eb4 -> 220 Hz -> sagging tape stop)
		base_f = 311.13 if t < 0.16 else 233.08 * (1.0 - 0.18 * ((t - 0.16) / 0.27))
		wobble = 1.0 + 0.014 * math.sin(TWO_PI * 11.0 * t)
		f1 = base_f * wobble
		f2 = f1 * 0.972

		phase1 += TWO_PI * f1 / float(SAMPLE_RATE)
		phase2 += TWO_PI * f2 / float(SAMPLE_RATE)

		att = min(1.0, t / 0.012)
		rel = min(1.0, (n - i) / (SAMPLE_RATE * 0.075))
		env = att * rel * math.exp(-t * 2.4)

		tri1 = (2.0 / math.pi) * math.asin(math.sin(phase1))
		saw2 = 2.0 * ((phase2 / TWO_PI) % 1.0) - 1.0
		grit = rng.uniform(-1.0, 1.0) * 0.08
		raw = (0.52 * tri1 + 0.32 * saw2 + grit) * env
		lp += 0.26 * (raw - lp)
		out.append(quantize_lofi(lp, 80))
	return out


def gen_overheat_beep() -> list[float]:
	"""Retro double-pip thermal alarm beep for crimson cassette final 10s (~125 ms)."""
	n = int(SAMPLE_RATE * 0.125)
	out: list[float] = []
	lp = 0.0
	for i in range(n):
		t = i / float(SAMPLE_RATE)
		# Crisp two-pip pulse: 0..52ms (1040 Hz) and 66..120ms (1180 Hz)
		amp = 0.0
		freq = 1040.0
		if 0.002 <= t <= 0.052:
			local_t = t - 0.002
			amp = min(1.0, local_t / 0.004) * min(1.0, (0.052 - t) / 0.008)
			freq = 1040.0
		elif 0.066 <= t <= 0.120:
			local_t = t - 0.066
			amp = min(1.0, local_t / 0.004) * min(1.0, (0.120 - t) / 0.010)
			freq = 1175.0

		# Softened square/triangle hybrid so it cuts through rain cleanly without harshness
		s1 = math.sin(TWO_PI * freq * t)
		s3 = 0.28 * math.sin(TWO_PI * (freq * 3.0) * t)
		raw = (s1 + s3) * amp * 0.72
		lp += 0.48 * (raw - lp)
		out.append(quantize_lofi(lp, 96))
	return out


def gen_speech_tick() -> list[float]:
	"""Soft, warm muffled retro speech/typewriter blip (~24 ms)."""
	rng = random.Random(606)
	n = int(SAMPLE_RATE * 0.024)
	out: list[float] = []
	lp = 0.0
	phase = 0.0
	for i in range(n):
		t = i / float(SAMPLE_RATE)
		progress = i / float(max(1, n - 1))
		freq = 660.0 - 120.0 * progress
		phase += TWO_PI * freq / float(SAMPLE_RATE)

		att = min(1.0, t / 0.003)
		rel = min(1.0, (n - i) / (SAMPLE_RATE * 0.003))
		env = att * rel * math.exp(-t * 155.0)

		woody = 0.78 * math.sin(phase) + 0.22 * math.sin(phase * 2.0)
		tap = 0.10 * rng.uniform(-1.0, 1.0) * math.exp(-t * 420.0)
		raw = (woody + tap) * env
		lp += 0.34 * (raw - lp)
		out.append(quantize_lofi(lp, 96))
	return out


def gen_token_chime() -> list[float]:
	"""Crystalline lo-fi dream-token chime (~270 ms) with ascending 3-note bell arpeggio."""
	n = int(SAMPLE_RATE * 0.27)
	notes = [
		(0.000, 880.00, 0.42),
		(0.065, 1174.66, 0.46),
		(0.130, 1567.98, 0.54),
	]
	out: list[float] = []
	lp = 0.0
	for i in range(n):
		t = i / float(SAMPLE_RATE)
		sample = 0.0
		for t_start, freq, amp in notes:
			if t >= t_start:
				dt = t - t_start
				att = min(1.0, dt / 0.005)
				dec = math.exp(-dt * 12.5)
				f = freq * (1.0 + 0.002 * math.sin(TWO_PI * 7.0 * dt))
				sine_bell = math.sin(TWO_PI * f * dt)
				tri = (2.0 / math.pi) * math.asin(math.sin(TWO_PI * f * dt))
				sparkle = 0.22 * math.sin(TWO_PI * (f * 2.0) * dt) * math.exp(-dt * 18.0)
				sample += (0.62 * sine_bell + 0.28 * tri + sparkle) * att * dec * amp
		lp += 0.52 * (sample - lp)
		out.append(quantize_lofi(lp, 128))
	return out


def main() -> None:
	repo_root = Path(__file__).resolve().parent.parent
	audio_dir = repo_root / "game" / "assets" / "audio"
	audio_dir.mkdir(parents=True, exist_ok=True)

	specs = [
		("rain_loop.wav", gen_rain_loop(), 0.55),
		("tape_tick.wav", gen_tape_tick(), 0.75),
		("btn_click.wav", gen_btn_click(), 0.82),
		("anomaly_buzz.wav", gen_anomaly_buzz(), 0.68),
		("play_ok.wav", gen_play_ok(), 0.80),
		("play_fail.wav", gen_play_fail(), 0.78),
		("overheat_beep.wav", gen_overheat_beep(), 0.72),
		("speech_tick.wav", gen_speech_tick(), 0.62),
		("token_chime.wav", gen_token_chime(), 0.76),
	]

	for filename, samples, gain in specs:
		target = audio_dir / filename
		write_wav(target, samples, gain=gain)
		size_kb = target.stat().st_size / 1024.0
		print(f"Generated {target.relative_to(repo_root)} ({size_kb:.1f} KB, {len(samples)} samples)")


if __name__ == "__main__":
	main()
