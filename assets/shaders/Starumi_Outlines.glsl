// Part of Starumi, under the same licence as the app. The Anime4K files next to
// it have their own, in LICENSE.
//
// Runs after the Anime4K models. Brings the picture to the exact size of the
// screen, then draws the outlines darker and every edge crisper.

//!DESC Starumi size of the screen
//!HOOK MAIN
//!BIND HOOKED
//!WIDTH OUTPUT.w
//!HEIGHT OUTPUT.h
//!WHEN HOOKED.w OUTPUT.w = ! HOOKED.h OUTPUT.h = ! +
// A sharp resize that adds no halos.
float weight(float x) {
	const float a = -0.65;
	x = abs(x);
	if (x < 1.0) return ((a + 2.0) * x - (a + 3.0)) * x * x + 1.0;
	if (x < 2.0) return ((a * x - 5.0 * a) * x + 8.0 * a) * x - 4.0 * a;
	return 0.0;
}
vec4 hook() {
	vec2 p = HOOKED_pos * HOOKED_size - 0.5;
	vec2 f = fract(p);
	vec2 base = (floor(p) + 0.5) * HOOKED_pt;
	vec3 sum = vec3(0.0), lo = vec3(1e3), hi = vec3(-1e3);
	float all = 0.0;
	for (int y = -1; y <= 2; y++) {
		float wy = weight(float(y) - f.y);
		for (int x = -1; x <= 2; x++) {
			vec3 c = HOOKED_tex(base + vec2(float(x), float(y)) * HOOKED_pt).rgb;
			float w = wy * weight(float(x) - f.x);
			sum += c * w;
			all += w;
			if (x >= 0 && x <= 1 && y >= 0 && y <= 1) {
				lo = min(lo, c);
				hi = max(hi, c);
			}
		}
	}
	return vec4(clamp(sum / all, lo, hi), 1.0);
}

//!DESC Starumi outlines, brightness
//!HOOK MAIN
//!BIND HOOKED
//!SAVE STARUMI_LIGHT
//!COMPONENTS 1
vec4 hook() {
	return vec4(dot(HOOKED_tex(HOOKED_pos).rgb, vec3(0.299, 0.587, 0.114)), 0.0, 0.0, 1.0);
}

//!DESC Starumi outlines, blur across
//!HOOK MAIN
//!BIND HOOKED
//!BIND NATIVE
//!BIND STARUMI_LIGHT
//!SAVE STARUMI_BLUR
//!COMPONENTS 2
// x takes the finest grain away, y is wide enough to compare an edge with.
vec4 hook() {
	float s = max(1.0, HOOKED_size.y / NATIVE_size.y);
	vec2 sum = vec2(STARUMI_LIGHT_tex(HOOKED_pos).x);
	vec2 all = vec2(1.0);
	for (int i = 1; i <= 4; i++) {
		float d = float(i);
		vec2 o = vec2(d * HOOKED_pt.x, 0.0);
		vec2 w = exp(-d * d / (2.0 * s * s * vec2(0.09, 0.55)));
		sum += (vec2(STARUMI_LIGHT_tex(HOOKED_pos + o).x) + vec2(STARUMI_LIGHT_tex(HOOKED_pos - o).x)) * w;
		all += 2.0 * w;
	}
	return vec4(sum / all, 0.0, 1.0);
}

//!DESC Starumi outlines, blur down
//!HOOK MAIN
//!BIND HOOKED
//!BIND NATIVE
//!BIND STARUMI_BLUR
//!SAVE STARUMI_BLUR
//!COMPONENTS 2
// x takes the finest grain away, y is wide enough to compare an edge with.
vec4 hook() {
	float s = max(1.0, HOOKED_size.y / NATIVE_size.y);
	vec2 sum = STARUMI_BLUR_tex(HOOKED_pos).xy;
	vec2 all = vec2(1.0);
	for (int i = 1; i <= 4; i++) {
		float d = float(i);
		vec2 o = vec2(0.0, d * HOOKED_pt.y);
		vec2 w = exp(-d * d / (2.0 * s * s * vec2(0.09, 0.55)));
		sum += (STARUMI_BLUR_tex(HOOKED_pos + o).xy + STARUMI_BLUR_tex(HOOKED_pos - o).xy) * w;
		all += 2.0 * w;
	}
	return vec4(sum / all, 0.0, 1.0);
}

//!DESC Starumi outlines
//!HOOK MAIN
//!BIND HOOKED
//!BIND NATIVE
//!BIND STARUMI_LIGHT
//!BIND STARUMI_BLUR
vec4 hook() {
	float s = max(1.0, HOOKED_size.y / NATIVE_size.y);
	vec3 c = HOOKED_tex(HOOKED_pos).rgb;
	float light = STARUMI_LIGHT_tex(HOOKED_pos).x;
	vec2 blur = STARUMI_BLUR_tex(HOOKED_pos).xy;
	float lo = light, hi = light, line = 0.0, crest = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 dir = i == 0 ? vec2(1.0, 0.0) : i == 1 ? vec2(0.0, 1.0) : i == 2 ? vec2(0.7071, 0.7071) : vec2(0.7071, -0.7071);
		vec2 o = dir * s * HOOKED_pt;
		float p1 = STARUMI_BLUR_tex(HOOKED_pos + o * 0.75).x;
		float q1 = STARUMI_BLUR_tex(HOOKED_pos - o * 0.75).x;
		float p2 = STARUMI_BLUR_tex(HOOKED_pos + o * 1.6).x;
		float q2 = STARUMI_BLUR_tex(HOOKED_pos - o * 1.6).x;
		lo = min(lo, min(p1, q1));
		hi = max(hi, max(p1, q1));
		// An outline is darker than both of its sides. When one side is far
		// brighter than the other, it is the rim of a bright shape such as a
		// flame, which must not get a dark line around it.
		float p = max(p1, p2), q = max(q1, q2);
		float depth = min(p, q) - blur.x;
		line = max(line, depth * smoothstep(0.12, 0.35, depth / (abs(p - q) + 0.03)));
		crest = max(crest, blur.x - max(min(p1, p2), min(q1, q2)));
	}

	// Steeper edges, but never past what lies on either side of them.
	float fine = light - blur.y;
	fine *= smoothstep(0.003, 0.02, abs(fine));
	float to = clamp(light + fine * 2.8, lo, hi);
	line *= smoothstep(0.006, 0.04, line);
	crest *= smoothstep(0.012, 0.06, crest);
	to = clamp(max(to - line * 1.4, light * 0.35) + crest * 0.5, 0.0, 1.0);

	// Halfway between adding light and multiplying it, so that coloured lines
	// turn neither grey nor garish.
	c = light > 0.004 ? mix(c + to - light, c * (to / light), 0.5) : c;

	// A little noise hides the steps between neighbouring shades.
	vec2 pixel = floor(HOOKED_pos * HOOKED_size);
	float grain = fract(52.9829189 * fract(dot(pixel, vec2(0.06711056, 0.00583715)))) - 0.5;
	return vec4(clamp(c + grain / 255.0, 0.0, 1.0), 1.0);
}
