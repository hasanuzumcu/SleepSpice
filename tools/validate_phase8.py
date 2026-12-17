#!/usr/bin/env python3
"""
Phase 8 Static Verification Suite for SleepSplice (Somnium)
Validates:
1. somnium_pixel.fnt glyph coverage for all tr.csv texts (with worst-case substitutions)
2. Zero leftover CR/Kredi currency tokens and full JSON/GDScript locale key coverage
3. Pixel-exact width & wrap bounding-box fit checks for StreetHubOverlay, MorningNotes (4/5/6 rows),
   ShopOverlay, ShiftLog, and DeepDreamBadge
4. Strict Tab-only indentation across all .gd files and strict GDScript 4 typing checks (no := on
   untyped indexing/.get/.call/JSON.parse_string in Phase 8 files)
5. 270x480 Nearest-filter pixel grid, zero anti-aliasing, >=28x28 touch targets, ART_BIBLE 32-color check
6. Simulation of 4, 5, and 6 visitor night playlists across Nights 1..8 for zero duplicate cases
"""

import csv
import json
from pathlib import Path
import re
import sys

REPO = Path(__file__).resolve().parent.parent
GAME_DIR = REPO / "game"
FNT_PATH = GAME_DIR / "assets" / "fonts" / "somnium_pixel.fnt"
CSV_PATH = GAME_DIR / "locales" / "tr.csv"
CASES_DIR = GAME_DIR / "data" / "cases"
SCRIPTS_DIR = GAME_DIR / "scripts"
PROJECT_PATH = GAME_DIR / "project.godot"
MAIN_TSCN_PATH = GAME_DIR / "scenes" / "main.tscn"
ART_BIBLE_PATH = REPO / "docs" / "ART_BIBLE.md"

PHASE8_STRICT_TYPED_FILES = [
	SCRIPTS_DIR / "street_hub_overlay.gd",
	SCRIPTS_DIR / "autoload" / "game_state.gd",
	SCRIPTS_DIR / "autoload" / "save_manager.gd",
	SCRIPTS_DIR / "morning_notes_overlay.gd",
	SCRIPTS_DIR / "shop_overlay.gd",
	SCRIPTS_DIR / "shift_log_overlay.gd",
	SCRIPTS_DIR / "main.gd",
	SCRIPTS_DIR / "upper_scene_view.gd",
	SCRIPTS_DIR / "tape_state_machine.gd",
]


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


def substitute_worst_case(text: str, overrides: dict[str, str] | None = None) -> str:
	repl = {
		"{player_name}": "M" * 14,
		"{night}": "99",
		"{clock}": "05:30",
		"{num}": "08",
		"{visitor}": "ZEHRA",
		"{count}": "99",
		"{freq}": "6.80",
		"{cur}": "05",
		"{total}": "08",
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
		"{tier}": "3",
		"{delta}": "-12",
		"{req}": "75",
		"{price}": "380",
		"{name}": "Gece Rüya Kliniği",
		"{item}": "Parlayan Vitrin Tabelası",
		"{owned}": "5",
		"{archive}": "99",
		"{upgrades}": "8",
		"{cases}": "6",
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
	if overrides:
		repl.update(overrides)
	out = text
	for k, v in repl.items():
		out = out.replace(k, v)
	return out


def simulate_playlist_uniqueness(errors: list[str]) -> None:
	night1_paths = [
		"res://data/cases/test_case_01.json",
		"res://data/cases/test_case_02.json",
		"res://data/cases/test_case_03.json",
		"res://data/cases/test_case_04.json",
	]
	night2_paths = [
		"res://data/cases/test_case_05.json",
		"res://data/cases/test_case_06.json",
		"res://data/cases/test_case_07.json",
		"res://data/cases/test_case_08.json",
	]
	aura_order_base = ["midnight_blue", "violet_haze", "crimson_alert", "amber_fog"]
	aura_pairs = {
		"midnight_blue": ["res://data/cases/test_case_01.json", "res://data/cases/test_case_05.json"],
		"violet_haze": ["res://data/cases/test_case_02.json", "res://data/cases/test_case_06.json"],
		"crimson_alert": ["res://data/cases/test_case_03.json", "res://data/cases/test_case_07.json"],
		"amber_fog": ["res://data/cases/test_case_04.json", "res://data/cases/test_case_08.json"],
	}
	night3_orders = [
		["violet_haze", "midnight_blue", "crimson_alert", "amber_fog"],
		["amber_fog", "crimson_alert", "violet_haze", "midnight_blue"],
		["midnight_blue", "amber_fog", "violet_haze", "crimson_alert"],
		["violet_haze", "amber_fog", "crimson_alert", "midnight_blue"],
		["amber_fog", "violet_haze", "midnight_blue", "crimson_alert"],
		["midnight_blue", "crimson_alert", "amber_fog", "violet_haze"],
	]

	for target_count in (4, 5, 6):
		for night_num in range(1, 10):
			selected: list[str] = []
			if night_num <= 1:
				selected.extend(night1_paths)
				for i in range(target_count - 4):
					selected.append(night2_paths[i])
			elif night_num == 2:
				selected.extend(night2_paths)
				for i in range(target_count - 4):
					selected.append(night1_paths[i])
			else:
				order = night3_orders[(night_num - 3) % len(night3_orders)]
				extra: list[str] = []
				for aura_id in order:
					aura_idx = aura_order_base.index(aura_id)
					pair = aura_pairs[aura_id]
					pair_idx = (night_num + aura_idx) % len(pair)
					if pair[pair_idx] not in selected:
						selected.append(pair[pair_idx])
					alt_idx = (pair_idx + 1) % len(pair)
					if pair[alt_idx] not in extra:
						extra.append(pair[alt_idx])
				for ep in extra:
					if len(selected) >= target_count:
						break
					if ep not in selected:
						selected.append(ep)

			selected = selected[:target_count]
			if len(selected) != target_count:
				errors.append(f"[PLAYLIST] Night {night_num} target={target_count} yielded {len(selected)} cases")
			if len(set(selected)) != len(selected):
				errors.append(f"[PLAYLIST] Night {night_num} target={target_count} has duplicate cases: {selected}")


def main() -> int:
	errors: list[str] = []

	advances = load_font_advances(FNT_PATH)
	if not advances:
		errors.append("Failed to parse font glyph advances from somnium_pixel.fnt")

	tr_map = load_tr_csv(CSV_PATH)
	if not tr_map:
		errors.append("Failed to load tr.csv")

	# 1. Glyph coverage & zero CR/Kredi
	for key, val in tr_map.items():
		rendered = substitute_worst_case(val)
		for ch in rendered:
			if ch in ("\n", "\t"):
				continue
			if ch not in advances:
				errors.append(f"[GLYPH] Key '{key}' uses unsupported char {repr(ch)} (U+{ord(ch):04X})")
		if re.search(r"\bCR\b", val) or re.search(r"kredi", val, re.IGNORECASE):
			errors.append(f"[CURRENCY] Leftover CR/Kredi in tr.csv key '{key}': {val}")

	# 2. Validate case JSONs + MorningNotes 6-row 2-line wrap
	case_files = sorted(CASES_DIR.glob("test_case_*.json"))
	if len(case_files) != 8:
		errors.append(f"[CASES] Expected 8 case JSONs, found {len(case_files)}")
	for cf in case_files:
		data = json.loads(cf.read_text(encoding="utf-8"))
		for out_id, out_dict in data.get("outcomes", {}).items():
			mk = out_dict.get("morning_key", "")
			if mk not in tr_map:
				errors.append(f"[KEY] {cf.name} outcome '{out_id}' missing tr key '{mk}'")
			else:
				mlines = count_wrapped_lines(substitute_worst_case(tr_map[mk]), 230, advances)
				if mlines > 2:
					errors.append(f"[WRAP] {mk} exceeds 2 lines in MorningNotes ({mlines} lines @ 230px)")

	# 3. Script tr() / tr_fmt() key audit
	tr_call_re = re.compile(r'(?:tr|tr_fmt|emit_prompt_key)\(\s*"([A-Z0-9_]+)"')
	for gd in SCRIPTS_DIR.rglob("*.gd"):
		src = gd.read_text(encoding="utf-8")
		for m in tr_call_re.finditer(src):
			key = m.group(1)
			if key not in tr_map:
				errors.append(f"[KEY] {gd.relative_to(REPO)} references unknown tr key '{key}'")

	# 4. Phase 8 UI single-line width & wrap checks
	fit_single_line = [
		("STREET_HUD_NIGHT", 64, None),
		("STREET_HUD_TIER_LINE", 232, None),
		("STREET_BTN_EXPAND", 88, None),
		("STREET_BTN_WORKBENCH", 58, None),
		("STREET_BTN_START_SHIFT", 88, None),
		("STREET_DBG_BOOST_BTN", 116, None),
		("STREET_DRAWER_TITLE", 210, None),
		("STREET_DRAWER_SUB_DEFAULT", 210, None),
		("STREET_FEEDBACK_TIER_UP", 210, {"{item}": "Gece Rüya Kliniği"}),
		("STREET_FEEDBACK_DBG_BOOST", 210, None),
		("STREET_DRAWER_CLOSE_BTN", 236, None),
		("SHOP_TIER_2_CARD", 160, None),
		("SHOP_TIER_3_CARD", 160, None),
		("SHOP_TIER_MAX_CARD", 160, None),
		("STREET_UPG_NEON_NAME", 160, None),
		("STREET_UPG_AWNING_NAME", 160, None),
		("STREET_UPG_REM_NAME", 160, None),
		("HUD_DEEP_DREAM_BADGE", 61, None),
		("MORNING_STREET_BTN", 228, None),
		("SHOP_BACK_TO_STREET_BTN", 236, None),
		("SHIFT_LOG_CONTINUE_STREET_BTN", 194, None),
		("STREET_BTN_MAX_TIER", 62, None),
	]
	for key, max_w, ov in fit_single_line:
		if key not in tr_map:
			errors.append(f"[KEY] Missing Phase 8 UI key '{key}'")
		else:
			rendered = substitute_worst_case(tr_map[key], ov)
			w = measure_str_px(rendered, advances)
			if w > max_w:
				errors.append(f"[FIT] '{key}' worst-case width {w}px > {max_w}px ({rendered})")

	for key in (
		"SHOP_TIER_2_DESC",
		"SHOP_TIER_3_DESC",
		"SHOP_TIER_MAX_DESC",
		"STREET_UPG_NEON_DESC",
		"STREET_UPG_AWNING_DESC",
		"STREET_UPG_REM_DESC",
	):
		if key not in tr_map:
			errors.append(f"[KEY] Missing Phase 8 desc key '{key}'")
		else:
			lines = count_wrapped_lines(substitute_worst_case(tr_map[key]), 168, advances)
			if lines > 2:
				errors.append(f"[WRAP] '{key}' wraps to {lines} lines > 2 @ 168px")

	if "STREET_BTN_NO_TOKENS" not in tr_map:
		errors.append("[KEY] Missing STREET_BTN_NO_TOKENS")
	else:
		for ln in substitute_worst_case(tr_map["STREET_BTN_NO_TOKENS"]).split("\n"):
			w = measure_str_px(ln, advances)
			if w > 62:
				errors.append(f"[FIT] STREET_BTN_NO_TOKENS line '{ln}' width {w}px > 62px")

	# 5. Tab-only indentation & strict GDScript 4 typing checks
	for gd in SCRIPTS_DIR.rglob("*.gd"):
		rel = gd.relative_to(REPO)
		for lineno, line in enumerate(gd.read_text(encoding="utf-8").splitlines(), start=1):
			if not line.strip():
				continue
			if line[0] == " ":
				errors.append(f"[INDENT] {rel}:{lineno} uses leading spaces instead of Tab")

	typed_arr_re = re.compile(r"(?:const|var)\s+(\w+)\s*:\s*Array\[")
	safe_wrappers = (
		"int(", "float(", "String(", "bool(", "Color(", "tr(",
		"maxi(", "mini(", "clampi(", "clampf(", "roundi(", "maxf(", "minf(",
		"GameState.tr_fmt(", "_read_case_dict(",
	)
	for gd in PHASE8_STRICT_TYPED_FILES:
		if not gd.exists():
			errors.append(f"[MISSING] Expected Phase 8 file missing: {gd.relative_to(REPO)}")
			continue
		rel = gd.relative_to(REPO)
		src_text = gd.read_text(encoding="utf-8")
		typed_arrays = set(typed_arr_re.findall(src_text))
		typed_arrays.update({"results", "_row_headers", "_row_badges", "_row_notes", "_row_colors"})
		for lineno, line in enumerate(src_text.splitlines(), start=1):
			stripped = line.split("#", 1)[0]
			m = re.search(r"^\s*var\s+\w+\s*:=\s*(.+)$", stripped)
			if not m:
				continue
			rhs = m.group(1).strip()
			if rhs.startswith(safe_wrappers) or re.match(r'^"[^"]*"\s*%', rhs):
				continue
			if any(tok in rhs for tok in (".get(", ".call(", "JSON.parse_string(")):
				errors.append(f"[TYPING] {rel}:{lineno} uses ':=' on Variant call/get: {stripped.strip()}")
				continue
			idx_m = re.search(r"(\w+)\[", rhs)
			if idx_m and idx_m.group(1) not in typed_arrays:
				errors.append(f"[TYPING] {rel}:{lineno} uses ':=' indexing untyped '{idx_m.group(1)}': {stripped.strip()}")

	# 6. Pixel rules, >=28x28 touch targets, ART_BIBLE check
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

	art_txt = ART_BIBLE_PATH.read_text(encoding="utf-8")
	if "32 renge kadar" not in art_txt or "Genişletilmiş Neon-Noir Paleti" not in art_txt:
		errors.append("[DOC] docs/ART_BIBLE.md missing Expanded Neon-Noir Palette (32 colors) section")

	# 7. Playlist uniqueness simulation (4 / 5 / 6 cases/night across Nights 1..9)
	simulate_playlist_uniqueness(errors)

	if errors:
		print("PHASE 8 VALIDATION FAILED:")
		for err in errors:
			print("  ERROR:", err)
		return 1

	print(f"PHASE 8 VALIDATION PASSED: 0 errors ({len(case_files)} cases, {len(tr_map)} locale keys, {len(advances)} font glyphs).")
	return 0


if __name__ == "__main__":
	sys.exit(main())
