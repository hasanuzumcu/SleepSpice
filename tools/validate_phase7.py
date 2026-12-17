#!/usr/bin/env python3
"""
Phase 7 Static Verification Suite for SleepSplice (Somnium)
Validates:
1. somnium_pixel.fnt glyph coverage for all tr.csv texts (with worst-case substitutions)
2. Zero leftover CR/Kredi currency tokens and all JSON/GDScript locale key coverage
3. Pixel-exact text wrap & bounding-box fit checks for TopBar, SpeechBubble, REM badge,
   MorningNotes, ShopOverlay, and ShiftLog
4. 270x480 Nearest-filter pixel grid, zero anti-aliasing on StyleBoxFlat, >=28x28 touch targets
5. WAV audio header check for token_chime.wav and schema check for all 8 case JSON files
"""

import csv
import json
from pathlib import Path
import re
import sys
import wave

REPO = Path(__file__).resolve().parent.parent
GAME_DIR = REPO / "game"
FNT_PATH = GAME_DIR / "assets" / "fonts" / "somnium_pixel.fnt"
CSV_PATH = GAME_DIR / "locales" / "tr.csv"
CASES_DIR = GAME_DIR / "data" / "cases"
SCRIPTS_DIR = GAME_DIR / "scripts"
PROJECT_PATH = GAME_DIR / "project.godot"
MAIN_TSCN_PATH = GAME_DIR / "scenes" / "main.tscn"
TOKEN_WAV_PATH = GAME_DIR / "assets" / "audio" / "token_chime.wav"


def load_font_advances(fnt_path: Path) -> dict[str, int]:
	advances: dict[str, int] = {}
	for line in fnt_path.read_text(encoding="utf-8").splitlines():
		if line.startswith("char "):
			m_id = re.search(r"\bid=(\d+)", line)
			m_adv = re.search(r"\bxadvance=(\d+)", line)
			if m_id and m_adv:
				ch = chr(int(m_id.group(1)))
				advances[ch] = int(m_adv.group(1))
	return advances


def c_unescape(s: str) -> str:
	return (
		s.replace("\\n", "\n")
		.replace("\\t", "\t")
		.replace('\\"', '"')
		.replace("\\\\", "\\")
	)


def load_tr_csv(csv_path: Path) -> dict[str, str]:
	entries: dict[str, str] = {}
	with csv_path.open("r", encoding="utf-8", newline="") as f:
		reader = csv.reader(f)
		header = next(reader, None)
		if not header or "tr" not in header:
			raise RuntimeError("Invalid tr.csv header")
		col_idx = header.index("tr")
		for row in reader:
			if len(row) > col_idx:
				key = row[0].strip()
				if key:
					entries[key] = c_unescape(row[col_idx])
	return entries


def measure_str_px(text: str, advances: dict[str, int]) -> int:
	return sum(advances.get(ch, 6) for ch in text)


def count_wrapped_lines(text: str, max_width: int, advances: dict[str, int]) -> int:
	if not text:
		return 1
	lines = 0
	for raw_line in text.split("\n"):
		if not raw_line:
			lines += 1
			continue
		words = [w for w in raw_line.split(" ") if w]
		if not words:
			lines += 1
			continue
		cur = ""
		for w in words:
			cand = w if not cur else f"{cur} {w}"
			if measure_str_px(cand, advances) <= max_width or not cur:
				cur = cand
			else:
				lines += 1
				cur = w
		if cur:
			lines += 1
	return max(1, lines)


def substitute_worst_case(text: str) -> str:
	# 14-char widest name ('M' = 6px) + worst-case numbers/placeholders
	repl = {
		"{player_name}": "M" * 14,
		"{night}": "99",
		"{clock}": "05:30",
		"{num}": "08",
		"{visitor}": "ZEHRA",
		"{count}": "99",
		"{freq}": "6.80",
		"{cur}": "05",
		"{total}": "05",
		"{sec}": "48",
		"{step}": "ORTA",
		"{patch}": "Sıcak Işık",
		"{time}": "03:15",
		"{cr}": "999",
		"{xp}": "9999",
		"{next_xp}": "1200",
		"{pct}": "100",
		"{level}": "5",
		"{title}": "Baş Arşivci",
		"{rem}": "999",
		"{trust}": "100",
		"{tier}": "Huzur Sığınağı",
		"{delta}": "-12",
		"{req}": "75",
		"{price}": "210",
		"{name}": "Bakır Soğutma Fanı",
		"{item}": "REM Sabitleyici Anten",
		"{owned}": "5",
		"{archive}": "99",
		"{upgrades}": "5",
		"{target}": "+12V",
		"{v}": "8",
		"{cuts}": "2",
		"{max_cuts}": "2",
		"{errs}": "2",
		"{max_errs}": "2",
		"{burns}": "2",
		"{max_burns}": "2",
		"{hits}": "4",
		"{max_hits}": "4",
		"{miss}": "2",
		"{max_miss}": "2",
	}
	out = text
	for k, v in repl.items():
		out = out.replace(k, v)
	return out


def main() -> int:
	errors: list[str] = []

	advances = load_font_advances(FNT_PATH)
	if not advances:
		errors.append("Failed to parse font glyph advances from somnium_pixel.fnt")

	tr_map = load_tr_csv(CSV_PATH)
	if not tr_map:
		errors.append("Failed to load tr.csv")

	# 1. Glyph coverage check
	for key, val in tr_map.items():
		rendered = substitute_worst_case(val)
		for ch in rendered:
			if ch in ("\n", "\t"):
				continue
			if ch not in advances:
				errors.append(f"[GLYPH] Key '{key}' uses unsupported char {repr(ch)} (U+{ord(ch):04X})")

	# 2. Zero leftover CR / Kredi currency strings
	for key, val in tr_map.items():
		if re.search(r"\bCR\b", val) or re.search(r"kredi", val, re.IGNORECASE):
			errors.append(f"[CURRENCY] Leftover CR/Kredi in tr.csv key '{key}': {val}")

	# 3. Validate all 8 case JSONs + wake_fx + key presence + bubble wrapping
	case_files = sorted(CASES_DIR.glob("test_case_*.json"))
	if len(case_files) != 8:
		errors.append(f"[CASES] Expected 8 case JSONs, found {len(case_files)}")

	required_outcomes = {"PATCH", "CUT", "COPY", "COPY_PATCH", "COPY_CUT", "WRONG_FRAME", "UNTOUCHED"}
	for cf in case_files:
		data = json.loads(cf.read_text(encoding="utf-8"))
		for field in ("visitor_name_key", "intro_dialogue_key"):
			k = data.get(field, "")
			if k not in tr_map:
				errors.append(f"[KEY] {cf.name} missing tr key '{k}' ({field})")

		intro_k = data.get("intro_dialogue_key", "")
		if intro_k in tr_map:
			txt = substitute_worst_case(tr_map[intro_k])
			lines = count_wrapped_lines(txt, 242, advances)
			if lines > 3:
				errors.append(f"[WRAP] {intro_k} exceeds 3 lines in Mode A bubble ({lines} lines @ 242px)")

		for ch in data.get("intro_choices", []):
			lk = ch.get("label_key", "")
			rk = ch.get("reply_dialogue_key", "")
			for k in (lk, rk):
				if k not in tr_map:
					errors.append(f"[KEY] {cf.name} choice missing tr key '{k}'")
			if lk in tr_map:
				clines = count_wrapped_lines(substitute_worst_case(tr_map[lk]), 116, advances)
				if clines > 2:
					errors.append(f"[WRAP] {lk} exceeds 2 lines in choice btn ({clines} lines @ 116px)")
			if rk in tr_map:
				rlines = count_wrapped_lines(substitute_worst_case(tr_map[rk]), 242, advances)
				if rlines > 4:
					errors.append(f"[WRAP] {rk} exceeds 4 lines in Mode B bubble ({rlines} lines @ 242px)")

		for fr in data.get("frames", []):
			tk = fr.get("title_key", "")
			if tk not in tr_map:
				errors.append(f"[KEY] {cf.name} frame missing tr key '{tk}'")
			else:
				w = measure_str_px(tr_map[tk], advances)
				if w > 52:
					errors.append(f"[WIDTH] Frame title '{tk}' ({tr_map[tk]}) is {w}px > 52px")

		outcomes = data.get("outcomes", {})
		for req_o in required_outcomes:
			if req_o not in outcomes:
				errors.append(f"[CASE] {cf.name} missing outcome '{req_o}'")
		for out_id, out_dict in outcomes.items():
			if out_dict.get("wake_fx") not in ("peaceful", "fading", "harsh"):
				errors.append(f"[CASE] {cf.name} outcome '{out_id}' missing valid wake_fx")
			for fkey in ("dialogue_key", "morning_key", "status_key"):
				tk = out_dict.get(fkey, "")
				if tk not in tr_map:
					errors.append(f"[KEY] {cf.name} outcome '{out_id}' missing tr key '{tk}'")
			dk = out_dict.get("dialogue_key", "")
			if dk in tr_map:
				dlines = count_wrapped_lines(substitute_worst_case(tr_map[dk]), 242, advances)
				if dlines > 4:
					errors.append(f"[WRAP] {dk} exceeds 4 lines in Mode B bubble ({dlines} lines @ 242px)")
			mk = out_dict.get("morning_key", "")
			if mk in tr_map:
				mlines = count_wrapped_lines(substitute_worst_case(tr_map[mk]), 230, advances)
				if mlines > 2:
					errors.append(f"[WRAP] {mk} exceeds 2 lines in MorningNotes ({mlines} lines @ 230px)")

	# 4. Script tr() / tr_fmt() key audit
	tr_call_re = re.compile(r'(?:tr|tr_fmt|emit_prompt_key)\(\s*"([A-Z0-9_]+)"')
	for gd in SCRIPTS_DIR.rglob("*.gd"):
		src = gd.read_text(encoding="utf-8")
		for m in tr_call_re.finditer(src):
			key = m.group(1)
			if key not in tr_map:
				errors.append(f"[KEY] {gd.relative_to(REPO)} references unknown tr key '{key}'")

	# 5. Specific UI fit checks
	fit_single_line = [
		("GAME_TITLE", 58),
		("HUD_TOKENS_SHORT", 28),
		("HUD_TRUST_PCT", 28),
		("HUD_SHIFT_INFO", 90),
		("HUD_REM_DEEP", 107),
		("HUD_REM_RESTLESS", 107),
		("HUD_REM_CRITICAL", 107),
		("MORNING_NIGHT_CR", 147),
		("MORNING_NIGHT_XP", 68),
		("MORNING_TOTAL_CR", 146),
		("MORNING_RANK_BONUS", 84),
		("MORNING_TRUST_STATE", 152),
		("MORNING_TRUST_DELTA_POS", 64),
		("MORNING_TRUST_DELTA_NEG", 64),
		("SHOP_SUBTITLE", 242),
		("SHOP_UPG_FAN", 159),
		("SHOP_UPG_SCOPE", 159),
		("SHOP_UPG_MOTOR", 159),
		("SHOP_UPG_ANTENNA", 159),
		("SHOP_UPG_LAMP", 159),
		("SHIFT_LOG_SAVE_LINE1", 202),
		("SHIFT_LOG_SAVE_LINE2", 202),
		("SHIFT_LOG_SAVE_LINE3", 202),
	]
	for key, max_w in fit_single_line:
		if key not in tr_map:
			errors.append(f"[KEY] Missing UI key '{key}'")
		else:
			w = measure_str_px(substitute_worst_case(tr_map[key]), advances)
			if w > max_w:
				errors.append(f"[FIT] '{key}' worst-case width {w}px > {max_w}px ({substitute_worst_case(tr_map[key])})")

	for key in (
		"SHOP_DESC_FAN",
		"SHOP_DESC_SCOPE",
		"SHOP_DESC_MOTOR",
		"SHOP_DESC_ANTENNA",
		"SHOP_DESC_LAMP",
	):
		if key in tr_map:
			lines = count_wrapped_lines(substitute_worst_case(tr_map[key]), 169, advances)
			if lines > 2:
				errors.append(f"[WRAP] '{key}' wraps to {lines} lines > 2 @ 169px")

	if "SHOP_BTN_TRUST_LOCKED" in tr_map:
		locked_txt = substitute_worst_case(tr_map["SHOP_BTN_TRUST_LOCKED"])
		for ln in locked_txt.split("\n"):
			w = measure_str_px(ln, advances)
			if w > 60:
				errors.append(f"[FIT] SHOP_BTN_TRUST_LOCKED line '{ln}' width {w}px > 60px")

	# 6. 270x480 Nearest & pixel rules + >=28x28 touch targets
	proj_txt = PROJECT_PATH.read_text(encoding="utf-8")
	for required_setting in (
		"window/size/viewport_width=270",
		"window/size/viewport_height=480",
		'window/stretch/mode="viewport"',
		'window/stretch/aspect="expand"',
		"textures/canvas_textures/default_texture_filter=0",
		"2d/snap/snap_2d_transforms_to_pixel=true",
		"2d/snap/snap_2d_vertices_to_pixel=true",
	):
		if required_setting not in proj_txt:
			errors.append(f"[PROJECT] Missing setting: {required_setting}")

	for gd in SCRIPTS_DIR.rglob("*.gd"):
		src = gd.read_text(encoding="utf-8")
		if "TEXTURE_FILTER_LINEAR" in src:
			errors.append(f"[FILTER] {gd.relative_to(REPO)} uses TEXTURE_FILTER_LINEAR")
		if "anti_aliasing = true" in src:
			errors.append(f"[AA] {gd.relative_to(REPO)} enables anti_aliasing")
		for m in re.finditer(r"custom_minimum_size\s*=\s*Vector2\(\s*(\d+)\s*,\s*(\d+)\s*\)", src):
			bw, bh = int(m.group(1)), int(m.group(2))
			if bw < 28 or bh < 28:
				errors.append(f"[TOUCH] {gd.relative_to(REPO)} custom_minimum_size Vector2({bw},{bh}) < 28x28")

	tscn_txt = MAIN_TSCN_PATH.read_text(encoding="utf-8")
	for m in re.finditer(r"custom_minimum_size\s*=\s*Vector2\(\s*(\d+)\s*,\s*(\d+)\s*\)", tscn_txt):
		bw, bh = int(m.group(1)), int(m.group(2))
		if bw < 28 or bh < 28:
			errors.append(f"[TOUCH] main.tscn custom_minimum_size Vector2({bw},{bh}) < 28x28")

	# 7. Check token_chime.wav format
	if not TOKEN_WAV_PATH.exists():
		errors.append("[AUDIO] Missing game/assets/audio/token_chime.wav")
	else:
		with wave.open(str(TOKEN_WAV_PATH), "rb") as wf:
			if wf.getnchannels() != 1 or wf.getsampwidth() != 2 or wf.getframerate() != 22050 or wf.getnframes() < 1000:
				errors.append(
					f"[AUDIO] token_chime.wav invalid params: ch={wf.getnchannels()}, sw={wf.getsampwidth()}, sr={wf.getframerate()}, frames={wf.getnframes()}"
				)

	if errors:
		print("PHASE 7 VALIDATION FAILED:")
		for err in errors:
			print("  ERROR:", err)
		return 1

	print(f"PHASE 7 VALIDATION PASSED: 0 errors ({len(case_files)} cases, {len(tr_map)} locale keys, {len(advances)} font glyphs).")
	return 0


if __name__ == "__main__":
	sys.exit(main())
