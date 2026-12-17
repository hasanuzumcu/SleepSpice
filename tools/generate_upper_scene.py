#!/usr/bin/env python3
"""
SleepSplice (Somnium) — Upper Shop Backdrop Generator
Generates the 270x222 4-shade indexed grayscale PNG (`game/assets/sprites/upper_scene_indexed.png`)
for `aura_palette_swap.gdshader` using strictly Python standard library (zlib, struct, pathlib).
"""

from pathlib import Path
import struct
import zlib

WIDTH = 270
HEIGHT = 222

# Exact 4 discrete RGBA shades expected by aura_palette_swap.gdshader
DARK = (0, 0, 0, 255)
MID = (85, 85, 85, 255)
LIGHT = (170, 170, 170, 255)
GLOW = (255, 255, 255, 255)

ALLOWED_COLORS = {DARK, MID, LIGHT, GLOW}

WINDOW_X, WINDOW_Y, WINDOW_W, WINDOW_H = 56, 15, 158, 114


class PixelCanvas:
	def __init__(self, width: int, height: int, fill: tuple[int, int, int, int]) -> None:
		self.width = width
		self.height = height
		self.buf = bytearray(fill * (width * height))

	def set_px(self, x: int, y: int, color: tuple[int, int, int, int]) -> None:
		if 0 <= x < self.width and 0 <= y < self.height:
			idx = (y * self.width + x) * 4
			self.buf[idx:idx + 4] = bytes(color)

	def get_px(self, x: int, y: int) -> tuple[int, int, int, int]:
		idx = (y * self.width + x) * 4
		return tuple(self.buf[idx:idx + 4])  # type: ignore[return-value]

	def set_px_clipped(
		self,
		x: int,
		y: int,
		color: tuple[int, int, int, int],
		rx: int,
		ry: int,
		rw: int,
		rh: int,
	) -> None:
		if rx <= x < rx + rw and ry <= y < ry + rh:
			self.set_px(x, y, color)

	def fill_rect(self, x: int, y: int, w: int, h: int, color: tuple[int, int, int, int]) -> None:
		x0 = max(0, x)
		y0 = max(0, y)
		x1 = min(self.width, x + w)
		y1 = min(self.height, y + h)
		if x0 >= x1 or y0 >= y1:
			return
		row_bytes = bytes(color) * (x1 - x0)
		stride = self.width * 4
		for py in range(y0, y1):
			start = py * stride + x0 * 4
			self.buf[start:start + len(row_bytes)] = row_bytes

	def stroke_rect(self, x: int, y: int, w: int, h: int, color: tuple[int, int, int, int]) -> None:
		if w <= 0 or h <= 0:
			return
		self.fill_rect(x, y, w, 1, color)
		self.fill_rect(x, y + h - 1, w, 1, color)
		self.fill_rect(x, y, 1, h, color)
		self.fill_rect(x + w - 1, y, 1, h, color)

	def draw_line(self, x0: int, y0: int, x1: int, y1: int, color: tuple[int, int, int, int]) -> None:
		dx = abs(x1 - x0)
		dy = -abs(y1 - y0)
		sx = 1 if x0 < x1 else -1
		sy = 1 if y0 < y1 else -1
		err = dx + dy
		while True:
			self.set_px(x0, y0, color)
			if x0 == x1 and y0 == y1:
				break
			e2 = 2 * err
			if e2 >= dy:
				err += dy
				x0 += sx
			if e2 <= dx:
				err += dx
				y0 += sy

	def fill_circle(self, cx: int, cy: int, r: int, color: tuple[int, int, int, int], pad: int = 0) -> None:
		r2 = r * r + pad
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if dx * dx + dy * dy <= r2:
					self.set_px(cx + dx, cy + dy, color)

	def stroke_circle(self, cx: int, cy: int, r: int, color: tuple[int, int, int, int]) -> None:
		r_out = r * r + r
		r_in = (r - 1) * (r - 1) + (r - 1) if r > 0 else -1
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				d2 = dx * dx + dy * dy
				if r_in < d2 <= r_out:
					self.set_px(cx + dx, cy + dy, color)


def write_rgba_png(path: Path, width: int, height: int, rgba: bytes) -> None:
	path.parent.mkdir(parents=True, exist_ok=True)
	raw_rows = bytearray()
	stride = width * 4
	for y in range(height):
		raw_rows.append(0)  # Filter type 0 (None) for crisp lossless pixel art
		start = y * stride
		raw_rows.extend(rgba[start:start + stride])

	compressed = zlib.compress(bytes(raw_rows), 9)

	def chunk(tag: bytes, payload: bytes) -> bytes:
		return (
			struct.pack(">I", len(payload))
			+ tag
			+ payload
			+ struct.pack(">I", zlib.crc32(tag + payload) & 0xFFFFFFFF)
		)

	ihdr = struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0)
	png_bytes = (
		b"\x89PNG\r\n\x1a\n"
		+ chunk(b"IHDR", ihdr)
		+ chunk(b"IDAT", compressed)
		+ chunk(b"IEND", b"")
	)
	path.write_bytes(png_bytes)


def draw_walls_and_wainscoting(c: PixelCanvas) -> None:
	# Base wall (x: 0..269, y: 0..183)
	c.fill_rect(0, 0, WIDTH, 184, MID)

	# Ceiling molding (top 4px)
	c.fill_rect(0, 0, WIDTH, 2, DARK)
	c.fill_rect(0, 2, WIDTH, 1, LIGHT)
	c.fill_rect(0, 3, WIDTH, 1, DARK)

	# Chair rail & wainscoting panels (y: 137..183)
	c.fill_rect(0, 137, WIDTH, 1, LIGHT)
	c.fill_rect(0, 138, WIDTH, 2, MID)
	c.fill_rect(0, 140, WIDTH, 1, DARK)

	# Subtle center-wall vertical wainscoting stiles behind counter
	for sx in (56, 86, 116, 146, 176, 206):
		c.fill_rect(sx, 142, 1, 37, DARK)
		c.fill_rect(sx + 1, 142, 1, 37, LIGHT)

	# Right wall explicit recessed wainscoting panels (x: 221..269, y: 137..183)
	for px, pw in ((223, 21), (247, 20)):
		c.stroke_rect(px, 143, pw, 35, DARK)
		c.fill_rect(px + 1, 144, pw - 2, 33, MID)
		c.fill_rect(px + 2, 176, pw - 3, 1, LIGHT)
		c.fill_rect(px + pw - 2, 145, 1, 31, LIGHT)

	# Baseboard molding at y: 180..183
	c.fill_rect(0, 179, WIDTH, 1, DARK)
	c.fill_rect(0, 180, WIDTH, 4, DARK)


def draw_window_and_cityscape(c: PixelCanvas) -> None:
	# Outer frame: Rect2i(50, 10, 170, 126) -> x: 50..219, y: 10..135
	c.fill_rect(50, 10, 170, 126, DARK)
	c.fill_rect(51, 11, 168, 120, MID)
	c.fill_rect(51, 11, 168, 1, LIGHT)
	c.fill_rect(51, 11, 1, 120, LIGHT)
	c.fill_rect(55, 14, 160, 116, DARK)

	# Inner glass: WINDOW_RECT = Rect2i(56, 15, 158, 114) -> x: 56..213, y: 15..128
	c.fill_rect(WINDOW_X, WINDOW_Y, WINDOW_W, WINDOW_H, DARK)

	# Distant skyline silhouettes (MID) for noir depth
	c.fill_rect(56, 56, 36, 73, MID)
	c.fill_rect(96, 68, 22, 61, MID)
	c.fill_rect(122, 74, 24, 55, MID)
	c.fill_rect(144, 66, 24, 63, MID)
	for dx, dy in ((148, 72), (153, 72), (148, 82), (153, 88), (128, 82), (135, 86)):
		c.fill_rect(dx, dy, 2, 3, LIGHT)

	# Wet alley & distant horizon glow band
	c.fill_rect(103, 114, 56, 15, DARK)
	c.fill_rect(124, 114, 34, 1, MID)

	# Left foreground apartment building (x: 56..102, y: 34..128)
	c.fill_rect(56, 34, 47, 95, DARK)
	c.fill_rect(56, 34, 47, 2, MID)
	c.fill_rect(56, 38, 46, 1, MID)
	c.fill_rect(102, 35, 1, 80, LIGHT)  # streetlamp rim light

	# Rooftop water tower on left building
	c.fill_rect(64, 21, 13, 10, DARK)
	c.fill_rect(64, 20, 13, 1, MID)
	c.fill_rect(65, 22, 11, 2, MID)
	c.fill_rect(66, 31, 1, 3, MID)
	c.fill_rect(74, 31, 1, 3, MID)
	c.draw_line(67, 31, 73, 33, MID)

	# Center-left lower building + rooftop antenna (x: 103..126, y: 76..128)
	c.fill_rect(103, 76, 23, 53, DARK)
	c.fill_rect(103, 76, 23, 2, MID)
	c.fill_rect(114, 60, 1, 16, MID)
	c.fill_rect(112, 64, 5, 1, MID)

	# Utility pole + sagging catenary wires across alley
	c.fill_rect(107, 42, 2, 87, DARK)
	c.fill_rect(108, 43, 1, 86, MID)
	c.fill_rect(101, 47, 15, 2, DARK)
	c.fill_rect(102, 46, 1, 1, LIGHT)
	c.fill_rect(114, 46, 1, 1, LIGHT)

	def draw_wire(x0: int, y0: int, x1: int, y1: int, sag: float) -> None:
		steps = max(1, x1 - x0)
		prev_x, prev_y = x0, y0
		for step in range(1, steps + 1):
			t = step / float(steps)
			px = x0 + step
			py = int(round(y0 + (y1 - y0) * t + sag * 4.0 * t * (1.0 - t)))
			for yy in range(min(prev_y, py), max(prev_y, py) + 1):
				c.set_px_clipped(px, yy, MID, WINDOW_X, WINDOW_Y, WINDOW_W, WINDOW_H)
			prev_x, prev_y = px, py

	draw_wire(56, 37, 102, 46, 4.5)
	draw_wire(56, 41, 102, 48, 3.0)
	draw_wire(114, 46, 159, 39, 5.5)
	draw_wire(114, 48, 159, 44, 4.0)

	# Distant streetlamp down the alley + wet pavement reflection
	c.fill_rect(141, 96, 1, 22, MID)
	c.fill_rect(139, 95, 4, 2, LIGHT)
	c.fill_rect(140, 94, 3, 3, GLOW)
	c.set_px(138, 95, LIGHT)
	c.set_px(144, 95, LIGHT)
	c.set_px(141, 92, LIGHT)
	c.set_px(141, 98, LIGHT)

	# Wet street reflections (y: 116..128)
	for ry, rx, rw, col in (
		(116, 139, 5, LIGHT),
		(117, 140, 3, GLOW),
		(119, 138, 6, LIGHT),
		(120, 140, 3, GLOW),
		(122, 139, 4, LIGHT),
		(124, 140, 2, GLOW),
		(126, 137, 5, MID),
		(118, 129, 4, MID),
		(123, 150, 5, MID),
	):
		c.fill_rect(rx, ry, rw, 1, col)

	# Right foreground apartment building (x: 159..213, y: 26..128)
	c.fill_rect(159, 26, 55, 103, DARK)
	c.fill_rect(159, 26, 55, 2, MID)
	c.fill_rect(159, 30, 55, 1, MID)
	c.fill_rect(159, 27, 1, 88, LIGHT)  # streetlamp rim highlight
	# Rooftop chimney
	c.fill_rect(197, 19, 7, 7, DARK)
	c.fill_rect(196, 19, 9, 1, MID)

	# Lit GLOW & dim MID apartment windows (left building)
	left_windows = [
		(62, 46, 5, 6, GLOW),
		(75, 46, 5, 6, MID),
		(89, 46, 5, 6, GLOW),
		(62, 62, 5, 6, MID),
		(75, 62, 5, 6, GLOW),
		(89, 62, 5, 6, LIGHT),
		(62, 78, 5, 6, GLOW),
		(89, 78, 5, 6, GLOW),
		(75, 94, 5, 6, GLOW),
		(62, 110, 5, 6, MID),
	]
	for wx, wy, ww, wh, wcol in left_windows:
		c.fill_rect(wx, wy, ww, wh, wcol)
		if wcol == GLOW:
			# Crisp 1px curtain/mullion silhouette
			c.fill_rect(wx + 2, wy, 1, wh, MID)
			c.fill_rect(wx, wy + 2, ww, 1, LIGHT)

	# Center building windows
	c.fill_rect(109, 85, 4, 5, GLOW)
	c.fill_rect(118, 85, 4, 5, MID)
	c.fill_rect(109, 98, 4, 5, LIGHT)
	c.fill_rect(118, 98, 4, 5, GLOW)

	# Right building windows
	right_windows = [
		(166, 38, 6, 7, GLOW),
		(183, 38, 6, 7, MID),
		(199, 38, 6, 7, GLOW),
		(166, 62, 6, 7, LIGHT),
		(183, 62, 6, 7, GLOW),
		(199, 62, 6, 7, MID),
		(166, 86, 6, 7, GLOW),
		(183, 86, 6, 7, MID),
		(199, 86, 6, 7, GLOW),
		(183, 110, 6, 7, GLOW),
	]
	for wx, wy, ww, wh, wcol in right_windows:
		c.fill_rect(wx, wy, ww, wh, wcol)
		if wcol == GLOW:
			c.fill_rect(wx + 3, wy, 1, wh, MID)

	# Fire escape balconies, railings, stairs & ladder on right building
	for by in (51, 75, 99):
		# Balcony platform & top handrail
		c.fill_rect(164, by, 42, 2, MID)
		c.fill_rect(164, by - 7, 42, 1, LIGHT)
		for px in range(164, 207, 4):
			c.fill_rect(px, by - 7, 1, 7, MID)
		c.fill_rect(164, by - 7, 1, 7, LIGHT)
		c.fill_rect(205, by - 7, 1, 7, LIGHT)

	# Diagonal fire escape stairs between balconies
	c.draw_line(195, 52, 179, 75, LIGHT)
	c.draw_line(196, 52, 180, 75, MID)
	c.draw_line(175, 76, 191, 99, LIGHT)
	c.draw_line(176, 76, 192, 99, MID)

	# Vertical drop ladder on right side of lowest balcony
	c.fill_rect(201, 100, 1, 23, LIGHT)
	c.fill_rect(205, 100, 1, 23, LIGHT)
	for ry in range(103, 123, 4):
		c.fill_rect(202, ry, 3, 1, MID)

	# Subtle crisp 1px glass reflection streaks in corners
	c.draw_line(58, 24, 64, 18, LIGHT)
	c.draw_line(59, 28, 66, 21, LIGHT)
	c.draw_line(205, 23, 211, 17, LIGHT)

	# Window sill (y: 130..136)
	c.fill_rect(48, 130, 174, 2, LIGHT)
	c.fill_rect(48, 132, 174, 3, MID)
	c.fill_rect(49, 135, 172, 2, DARK)


def draw_left_wall_props(c: PixelCanvas) -> None:
	# Round wall clock: center (25, 24), r=11, hands at 03:00
	cx, cy = 25, 24
	c.fill_circle(cx, cy, 11, DARK, pad=4)
	c.fill_circle(cx, cy, 10, LIGHT, pad=3)
	c.fill_circle(cx, cy, 8, DARK, pad=3)
	# 12, 3, 6, 9 tick marks
	c.fill_rect(cx, cy - 7, 1, 2, LIGHT)
	c.fill_rect(cx + 6, cy, 2, 1, LIGHT)
	c.fill_rect(cx, cy + 6, 1, 2, LIGHT)
	c.fill_rect(cx - 7, cy, 2, 1, LIGHT)
	# Hands at 03:00 (minute up, hour right)
	c.draw_line(cx, cy, cx, cy - 6, GLOW)
	c.draw_line(cx, cy, cx + 4, cy, GLOW)
	c.set_px(cx, cy, LIGHT)

	# Metal 3-drawer filing cabinet (x: 2..32, y: 54..183)
	c.fill_rect(2, 54, 31, 130, DARK)
	c.fill_rect(3, 55, 29, 2, LIGHT)
	c.fill_rect(3, 57, 29, 121, MID)
	c.fill_rect(2, 178, 31, 6, DARK)

	for dy in (59, 99, 139):
		c.fill_rect(4, dy, 27, 38, MID)
		c.fill_rect(4, dy, 27, 1, LIGHT)
		c.fill_rect(4, dy, 1, 38, LIGHT)
		c.fill_rect(4, dy + 37, 27, 1, DARK)
		c.fill_rect(30, dy, 1, 38, DARK)
		c.fill_rect(3, dy + 38, 29, 2, DARK)
		# Label holder
		c.stroke_rect(12, dy + 7, 11, 6, DARK)
		c.fill_rect(13, dy + 8, 9, 4, LIGHT)
		c.fill_rect(14, dy + 9, 7, 1, MID)
		# Pull handle
		c.fill_rect(13, dy + 17, 9, 1, LIGHT)
		c.fill_rect(13, dy + 18, 9, 2, DARK)
		c.fill_rect(13, dy + 20, 9, 1, LIGHT)


def draw_right_wall_poster(c: PixelCanvas) -> None:
	# Framed cassette schematic poster (x: 228..260, y: 34..78)
	c.fill_rect(228, 34, 33, 45, DARK)
	c.stroke_rect(229, 35, 31, 43, LIGHT)
	c.fill_rect(230, 36, 29, 41, MID)
	c.fill_rect(232, 38, 25, 37, DARK)

	# Technical cassette schematic inside poster
	c.stroke_rect(234, 42, 21, 14, LIGHT)
	c.fill_rect(237, 53, 15, 3, MID)
	c.stroke_rect(238, 46, 5, 5, GLOW)
	c.stroke_rect(246, 46, 5, 5, GLOW)
	c.set_px(240, 48, LIGHT)
	c.set_px(248, 48, LIGHT)
	c.fill_rect(243, 47, 3, 3, MID)
	# Schematic bars & dimension lines
	c.fill_rect(234, 59, 13, 1, GLOW)
	c.fill_rect(234, 62, 19, 1, LIGHT)
	c.fill_rect(234, 65, 15, 1, MID)
	c.fill_rect(234, 68, 20, 1, LIGHT)
	c.fill_rect(234, 71, 10, 1, GLOW)


def draw_counter(c: PixelCanvas) -> None:
	# Wooden shop counter (y: 184..221, COUNTER_TOP_Y = 184)
	# Crisp 2px LIGHT top bevel (y: 184..185)
	c.fill_rect(0, 184, WIDTH, 2, LIGHT)

	# MID wood planks with horizontal grain & vertical seams (y: 186..215)
	c.fill_rect(0, 186, WIDTH, 30, MID)
	c.fill_rect(0, 186, WIDTH, 1, DARK)  # crisp overhang lip shadow

	# Vertical plank seams
	for seam_x in (38, 76, 114, 156, 194, 236):
		c.fill_rect(seam_x, 187, 1, 29, DARK)

	# Subtle horizontal pixel wood grain dashes
	grain_rows = [
		(189, 6, 12, DARK), (189, 44, 10, LIGHT), (189, 86, 14, DARK), (189, 124, 11, LIGHT), (189, 166, 12, DARK), (189, 204, 10, LIGHT), (189, 244, 14, DARK),
		(193, 18, 9, LIGHT), (193, 56, 11, DARK), (193, 100, 10, LIGHT), (193, 138, 12, DARK), (193, 180, 9, LIGHT), (193, 218, 10, DARK),
		(198, 8, 14, DARK), (198, 48, 12, LIGHT), (198, 88, 11, DARK), (198, 132, 14, LIGHT), (198, 170, 10, DARK), (198, 208, 12, LIGHT), (198, 246, 11, DARK),
		(203, 22, 10, LIGHT), (203, 60, 11, DARK), (203, 96, 12, LIGHT), (203, 142, 10, DARK), (203, 176, 11, LIGHT), (203, 222, 12, DARK),
		(208, 12, 11, DARK), (208, 52, 10, LIGHT), (208, 92, 13, DARK), (208, 128, 10, LIGHT), (208, 164, 13, DARK), (208, 202, 10, LIGHT), (208, 242, 12, DARK),
		(212, 26, 9, LIGHT), (212, 64, 10, DARK), (212, 104, 9, LIGHT), (212, 146, 9, DARK), (212, 184, 8, LIGHT), (212, 226, 9, DARK),
	]
	for gy, gx, gw, gcol in grain_rows:
		c.fill_rect(gx, gy, gw, 1, gcol)

	# Front molding lip LIGHT (y: 216..217)
	c.fill_rect(0, 215, WIDTH, 1, DARK)
	c.fill_rect(0, 216, WIDTH, 2, LIGHT)

	# DARK shadow base (y: 218..221)
	c.fill_rect(0, 218, WIDTH, 4, DARK)


def draw_desk_lamp(c: PixelCanvas) -> None:
	# Warm light wash cast on left wall/cabinet edge under shade (keep x < 64)
	for row_i, py in enumerate(range(137, 183)):
		x_left = max(31, 31 - row_i // 4)
		x_right = min(56, 44 + row_i // 3)
		for px in range(x_left, x_right + 1):
			# Subtle ordered-dither outer edge, solid LIGHT core
			if px <= x_left + 2 or px >= x_right - 2:
				if (px + py) % 2 == 0 and c.get_px(px, py) == MID:
					c.set_px(px, py, LIGHT)
			elif c.get_px(px, py) == MID:
				c.set_px(px, py, LIGHT)

	# Articulated desk lamp base (x: 10..34, y: 178..187)
	c.fill_rect(10, 186, 25, 2, DARK)  # cast shadow on counter bevel
	c.fill_rect(10, 183, 25, 3, DARK)
	c.fill_rect(11, 183, 23, 2, MID)
	c.fill_rect(13, 181, 19, 2, DARK)
	c.fill_rect(14, 181, 17, 2, LIGHT)
	c.fill_rect(19, 178, 7, 3, DARK)
	c.fill_rect(20, 179, 5, 2, MID)
	c.set_px(21, 179, LIGHT)

	# Articulated lower arm: (21, 178) -> (13, 148)
	for dx in (-1, 0, 1):
		c.draw_line(21 + dx, 178, 13 + dx, 148, DARK)
	c.draw_line(21, 178, 13, 148, LIGHT)
	c.fill_circle(13, 148, 2, DARK)
	c.set_px(13, 148, LIGHT)

	# Articulated upper arm: (13, 148) -> (28, 118)
	for dx in (-1, 0, 1):
		c.draw_line(13 + dx, 148, 28 + dx, 118, DARK)
	c.draw_line(13, 148, 28, 118, LIGHT)

	# Lamp shade (x: 22..50, y: 114..136)
	# Brass swivel cap
	c.fill_rect(26, 114, 8, 5, DARK)
	c.fill_rect(27, 115, 6, 3, LIGHT)

	# Slanted conical shade body
	for row in range(15):
		py = 118 + row
		lx = 25 - (row * 3) // 14
		rx = 34 + (row * 16) // 14
		c.fill_rect(lx, py, rx - lx + 1, 1, DARK)
		if rx - lx >= 4:
			c.fill_rect(lx + 1, py, rx - lx - 1, 1, MID)
			c.fill_rect(lx + 2, py, max(1, (rx - lx) // 3), 1, LIGHT)

	# Bottom rim & warm GLOW bulb cone (y: 132..136)
	c.fill_rect(22, 132, 29, 2, DARK)
	c.fill_rect(23, 133, 27, 1, LIGHT)
	c.fill_rect(26, 134, 21, 2, GLOW)
	c.fill_rect(32, 132, 7, 4, GLOW)
	c.fill_rect(29, 136, 13, 1, GLOW)


def draw_counter_props(c: PixelCanvas) -> None:
	# Left prop: Pixel ashtray + glowing cigarette (x: 42..66, y: 189..201) + smoke wisp
	c.fill_rect(42, 200, 19, 2, DARK)  # shadow
	c.fill_rect(42, 193, 18, 7, DARK)
	c.fill_rect(43, 193, 16, 6, LIGHT)
	c.fill_rect(43, 197, 16, 2, MID)
	c.fill_rect(45, 193, 12, 3, DARK)  # recessed ash bowl
	c.fill_rect(47, 194, 4, 1, MID)

	# Cigarette resting on right edge of ashtray (x: 52..65, y: 189..194)
	c.fill_rect(52, 192, 4, 2, MID)    # filter
	c.fill_rect(56, 191, 4, 2, LIGHT)  # paper shaft
	c.fill_rect(60, 190, 4, 2, LIGHT)
	c.fill_rect(64, 189, 2, 2, GLOW)   # glowing ember

	# Thin smoke wisp rising above cigarette (x: 59..66, y: 164..188)
	smoke_pts = [
		(64, 187, GLOW), (64, 186, LIGHT), (63, 184, LIGHT),
		(62, 182, LIGHT), (62, 180, LIGHT), (63, 178, LIGHT),
		(64, 176, LIGHT), (63, 174, LIGHT), (61, 172, LIGHT),
		(60, 170, LIGHT), (61, 168, LIGHT), (62, 166, LIGHT), (61, 164, LIGHT),
	]
	for sx, sy, scol in smoke_pts:
		c.set_px(sx, sy, scol)

	# Right prop 1: Ceramic coffee mug (x: 212..234, y: 182..203)
	c.fill_rect(212, 202, 18, 2, DARK)  # shadow
	c.fill_rect(212, 182, 18, 20, DARK)
	c.fill_rect(213, 183, 16, 18, LIGHT)
	c.fill_rect(225, 184, 4, 17, MID)   # right-side cylindrical shading
	# Mug top rim & dark coffee
	c.fill_rect(215, 183, 12, 3, DARK)
	c.fill_rect(214, 182, 14, 1, LIGHT)
	c.fill_rect(214, 186, 14, 1, LIGHT)
	# Mug handle (x: 229..234, y: 186..197)
	c.fill_rect(229, 186, 5, 11, DARK)
	c.fill_rect(229, 187, 4, 9, LIGHT)
	c.fill_rect(230, 189, 2, 5, MID)

	# LIGHT pixel steam wisps above mug (y: 164..179)
	steam_pts = [
		(217, 179), (217, 177), (218, 175), (217, 173), (216, 171), (217, 169), (218, 167), (217, 165),
		(223, 178), (224, 176), (223, 174), (222, 172), (223, 170), (224, 168), (223, 166), (222, 164),
	]
	for sx, sy in steam_pts:
		c.set_px(sx, sy, LIGHT)

	# Right prop 2: Mini wrench & precision screwdriver (x: 238..263, y: 195..209)
	# Mini wrench (x: 238..258, y: 195..202)
	c.fill_rect(238, 196, 21, 5, DARK)  # subtle outline/shadow
	c.fill_rect(238, 195, 5, 5, LIGHT)  # open jaw
	c.fill_rect(238, 197, 3, 1, DARK)   # jaw opening
	c.fill_rect(243, 197, 12, 2, LIGHT) # shaft
	c.fill_rect(245, 198, 8, 1, MID)
	c.fill_rect(255, 196, 4, 4, LIGHT)  # box end
	c.fill_rect(256, 197, 2, 2, DARK)

	# Precision screwdriver (x: 241..263, y: 202..209)
	c.fill_rect(241, 206, 22, 2, DARK)  # drop shadow
	c.fill_rect(241, 204, 11, 2, DARK)  # metal blade outline
	c.fill_rect(241, 205, 10, 1, LIGHT) # metal blade + tip
	c.fill_rect(251, 202, 12, 6, DARK)  # handle outline
	c.fill_rect(252, 203, 10, 4, MID)   # knurled handle body
	c.fill_rect(252, 203, 2, 4, LIGHT)  # ferrule collar
	c.fill_rect(260, 203, 2, 4, LIGHT)  # swivel end cap
	c.fill_rect(255, 204, 4, 1, LIGHT)  # handle highlight


def verify_canvas(c: PixelCanvas) -> None:
	assert c.width == WIDTH and c.height == HEIGHT
	colors_seen: set[tuple[int, int, int, int]] = set()
	for y in range(c.height):
		for x in range(c.width):
			px = c.get_px(x, y)
			if px not in ALLOWED_COLORS:
				raise AssertionError(f"Forbidden color {px} at ({x}, {y})")
			colors_seen.add(px)
	if colors_seen != ALLOWED_COLORS:
		raise AssertionError(f"Expected all 4 palette colors, saw {colors_seen}")


def main() -> None:
	repo_root = Path(__file__).resolve().parent.parent
	out_path = repo_root / "game" / "assets" / "sprites" / "upper_scene_indexed.png"

	canvas = PixelCanvas(WIDTH, HEIGHT, MID)
	draw_walls_and_wainscoting(canvas)
	draw_window_and_cityscape(canvas)
	draw_left_wall_props(canvas)
	draw_right_wall_poster(canvas)
	draw_counter(canvas)
	draw_desk_lamp(canvas)
	draw_counter_props(canvas)

	verify_canvas(canvas)
	write_rgba_png(out_path, WIDTH, HEIGHT, bytes(canvas.buf))
	print(f"Generated {out_path.relative_to(repo_root)} ({WIDTH}x{HEIGHT}, 4 discrete RGBA shades)")


if __name__ == "__main__":
	main()
