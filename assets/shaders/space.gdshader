shader_type canvas_item;

uniform float time = 0.0;
uniform float energy = 0.0;
uniform vec2 focus = vec2(0.5, 0.5);

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.2);
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	float aspect = 16.0 / 9.0;
	vec2 p = vec2(uv.x * aspect, uv.y);
	float t = time * 0.03;

	float n1 = fbm(p * 1.7 + vec2(t, -t * 0.7));
	float n2 = fbm(p * 2.6 + vec2(-t * 0.8, t * 0.55) + n1 * 1.6);

	vec3 col = vec3(0.010, 0.015, 0.040);
	col = mix(col, vec3(0.050, 0.040, 0.160), smoothstep(0.28, 0.82, n1));
	col = mix(col, vec3(0.250, 0.085, 0.390), smoothstep(0.52, 0.90, n2) * 0.42);
	col += vec3(0.000, 0.240, 0.300) * smoothstep(0.48, 0.86, n1 * n2 * 2.1) * (0.46 + energy * 0.3);

	// Star field, two depths
	vec2 sp = vec2(uv.x * aspect, uv.y) * 150.0;
	vec2 cell = floor(sp);
	vec2 f = fract(sp) - 0.5;
	float rnd = hash21(cell);
	float twinkle = 0.55 + 0.45 * sin(time * (0.8 + rnd * 2.2) + rnd * 40.0);
	float star = smoothstep(0.07, 0.0, length(f)) * step(0.965, rnd);
	col += vec3(0.62, 0.86, 1.0) * star * twinkle * 0.85;

	vec2 sp2 = sp * 0.45 + 11.3;
	vec2 cell2 = floor(sp2);
	vec2 f2 = fract(sp2) - 0.5;
	float rnd2 = hash21(cell2 + 3.7);
	float star2 = smoothstep(0.06, 0.0, length(f2)) * step(0.982, rnd2);
	col += vec3(1.0, 0.88, 0.66) * star2 * (0.6 + 0.4 * sin(time * 1.3 + rnd2 * 25.0));

	// Soft light following the player
	vec2 focus_p = vec2(focus.x * aspect, focus.y);
	float d = distance(p, focus_p);
	col += vec3(0.015, 0.070, 0.110) * (1.0 - smoothstep(0.0, 0.70, d)) * (0.75 + energy * 0.7);

	// Vignette
	float v = distance(uv, vec2(0.5));
	col *= mix(0.52, 1.0, smoothstep(0.92, 0.32, v));

	COLOR = vec4(col, 1.0);
}
