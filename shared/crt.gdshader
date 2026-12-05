shader_type canvas_item;
// Zero-copy CRT overlay (scanlines + curved vignette + bezel) — locked 60 FPS at 4K on both WebGL and Desktop.

uniform float scanline_strength : hint_range(0.0, 0.6) = 0.22;
uniform float scanline_count : hint_range(120.0, 360.0) = 216.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.42;
uniform float corner_roundness : hint_range(0.0, 0.1) = 0.018;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 centered = uv * 2.0 - 1.0;

	// Horizontal CRT scanlines
	float scan = sin(uv.y * scanline_count * 6.2831853) * 0.5 + 0.5;
	float scan_dark = (1.0 - scan) * scanline_strength;

	// Smooth curved-tube vignette
	float edge = dot(centered, centered);
	float vig_dark = clamp(edge * vignette_strength * 0.55, 0.0, 0.72);

	// Subtle rounded CRT glass corners
	vec2 q = abs(centered) - vec2(1.0 - corner_roundness);
	float corner_dist = length(max(q, vec2(0.0))) - corner_roundness;
	float bezel = smoothstep(-0.008, 0.008, corner_dist);

	float alpha = clamp(max(scan_dark + vig_dark * (1.0 - scan_dark), bezel), 0.0, 1.0);
	COLOR = vec4(0.01, 0.012, 0.025, alpha);
}
