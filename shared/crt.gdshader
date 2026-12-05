shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

uniform float curvature : hint_range(0.0, 0.2) = 0.020;
uniform float scanline_strength : hint_range(0.0, 0.6) = 0.16;
uniform float scanline_count : hint_range(120.0, 324.0) = 216.0;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.28;
uniform float aberration : hint_range(0.0, 0.006) = 0.0010;
uniform float bloom_strength : hint_range(0.0, 1.0) = 0.30;
uniform float brightness_boost : hint_range(1.0, 1.3) = 1.06;

vec2 warp_uv(vec2 uv) {
	vec2 centered = uv * 2.0 - 1.0;
	vec2 offset = centered.yx * centered.yx * curvature;
	centered += centered * offset;
	return centered * 0.5 + 0.5;
}

void fragment() {
	vec2 uv = warp_uv(SCREEN_UV);

	// Dark cabinet bezel outside the curved glass
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.015, 0.015, 0.03, 1.0);
	} else {
		// Subtle edge-weighted RGB chromatic fringe
		vec2 centered = uv * 2.0 - 1.0;
		float edge = dot(centered, centered);
		float shift = aberration * (0.35 + edge * 0.85);

		float r = texture(screen_texture, clamp(uv + vec2(shift, 0.0), 0.0, 1.0)).r;
		float g = texture(screen_texture, uv).g;
		float b = texture(screen_texture, clamp(uv - vec2(shift, 0.0), 0.0, 1.0)).b;
		vec3 col = vec3(r, g, b);

		// Ultra-fast 1-tap hardware mipmap phosphor halo (keeps native canvas_items 60 FPS in WebGL fullscreen)
		if (bloom_strength > 0.001) {
			vec3 mip = textureLod(screen_texture, uv, 1.8).rgb;
			col += max(mip - vec3(0.18), vec3(0.0)) * bloom_strength;
		}

		// Clean horizontal CRT scanlines (216 lines avoids Nyquist moire at 960x540 and 1080p)
		float scan = sin(uv.y * scanline_count * 6.2831853) * 0.5 + 0.5;
		col *= mix(1.0 - scanline_strength, 1.0, scan);

		// Curved-tube vignette
		float vig = clamp(1.0 - edge * vignette_strength, 0.30, 1.0);
		col *= vig * brightness_boost;

		// Soft rounded edge mask where glass meets bezel
		vec2 border = smoothstep(vec2(0.0), vec2(0.010), uv) * smoothstep(vec2(0.0), vec2(0.010), 1.0 - uv);
		col *= border.x * border.y;

		COLOR = vec4(col, 1.0);
	}
}
