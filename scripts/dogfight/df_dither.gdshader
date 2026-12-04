shader_type canvas_item;
// DfShell's PIXEL WIPE + menu DIM (docs/shell.md): a 4x4 Bayer dither in the pixel HUD layer
// (1 cell = 1 world pixel), so a fade is a dither pattern, never a smooth alpha.
// amount 0..1 = how much is covered. sweep > 0: the cover comes in from the top (a wipe).
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float sweep = 0.0;
uniform vec4 tint : source_color = vec4(0.07, 0.063, 0.102, 1.0);

void fragment() {
	int bx = int(mod(FRAGCOORD.x, 4.0));
	int by = int(mod(FRAGCOORD.y, 4.0));
	int bi = bx + by * 4;
	float bay = (float(bi == 0 ? 0 : bi == 1 ? 8 : bi == 2 ? 2 : bi == 3 ? 10 : bi == 4 ? 12 : bi == 5 ? 4 : bi == 6 ? 14 : bi == 7 ? 6 : bi == 8 ? 3 : bi == 9 ? 11 : bi == 10 ? 1 : bi == 11 ? 9 : bi == 12 ? 15 : bi == 13 ? 7 : bi == 14 ? 13 : 5) + 0.5) / 16.0;
	float a = clamp(amount * (1.0 + sweep) - UV.y * sweep, 0.0, 1.0);
	COLOR = vec4(tint.rgb, a > bay ? tint.a : 0.0);
}
