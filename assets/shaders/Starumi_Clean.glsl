// Part of Starumi, under the same licence as the app. The Anime4K files next to
// it have their own, in LICENSE.
//
// Runs before the Anime4K models. Takes away what strong compression leaves
// behind, so that they don't draw it larger: coloured squares, and blocks and
// noise around the lines.

//!DESC Starumi colour cleaning 1
//!HOOK CHROMA
//!BIND HOOKED
//!BIND LUMA
//!WHEN HOOKED.w LUMA.w <
// Averages colours that are close to each other. The brightness keeps them
// inside their outlines.
const float reach = 1.0;
vec4 hook() {
	vec2 here = HOOKED_tex(HOOKED_pos).xy;
	float light = LUMA_tex(HOOKED_pos).x;
	vec2 sum = here;
	float all = 1.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			if (x == 0 && y == 0) continue;
			vec2 o = vec2(float(x), float(y));
			vec2 at = HOOKED_pos + o * reach * HOOKED_pt;
			vec2 colour = HOOKED_tex(at).xy;
			vec2 dc = colour - here;
			float dl = LUMA_tex(at).x - light;
			float w = exp(-dot(o, o) / 5.0 - dl * dl / 0.00405 - dot(dc, dc) / 0.000968);
			sum += colour * w;
			all += w;
		}
	}
	return vec4(sum / all, 0.0, 1.0);
}

//!DESC Starumi colour cleaning 2
//!HOOK CHROMA
//!BIND HOOKED
//!BIND LUMA
//!WHEN HOOKED.w LUMA.w <
// Averages colours that are close to each other. The brightness keeps them
// inside their outlines.
const float reach = 2.0;
vec4 hook() {
	vec2 here = HOOKED_tex(HOOKED_pos).xy;
	float light = LUMA_tex(HOOKED_pos).x;
	vec2 sum = here;
	float all = 1.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			if (x == 0 && y == 0) continue;
			vec2 o = vec2(float(x), float(y));
			vec2 at = HOOKED_pos + o * reach * HOOKED_pt;
			vec2 colour = HOOKED_tex(at).xy;
			vec2 dc = colour - here;
			float dl = LUMA_tex(at).x - light;
			float w = exp(-dot(o, o) / 5.0 - dl * dl / 0.00405 - dot(dc, dc) / 0.000968);
			sum += colour * w;
			all += w;
		}
	}
	return vec4(sum / all, 0.0, 1.0);
}

//!DESC Starumi colour cleaning 3
//!HOOK CHROMA
//!BIND HOOKED
//!BIND LUMA
//!WHEN HOOKED.w LUMA.w <
// Averages colours that are close to each other. The brightness keeps them
// inside their outlines.
const float reach = 4.0;
vec4 hook() {
	vec2 here = HOOKED_tex(HOOKED_pos).xy;
	float light = LUMA_tex(HOOKED_pos).x;
	vec2 sum = here;
	float all = 1.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			if (x == 0 && y == 0) continue;
			vec2 o = vec2(float(x), float(y));
			vec2 at = HOOKED_pos + o * reach * HOOKED_pt;
			vec2 colour = HOOKED_tex(at).xy;
			vec2 dc = colour - here;
			float dl = LUMA_tex(at).x - light;
			float w = exp(-dot(o, o) / 5.0 - dl * dl / 0.00405 - dot(dc, dc) / 0.000968);
			sum += colour * w;
			all += w;
		}
	}
	return vec4(sum / all, 0.0, 1.0);
}

//!DESC Starumi colour in full size
//!HOOK CHROMA
//!BIND HOOKED
//!BIND LUMA
//!WIDTH LUMA.w
//!HEIGHT LUMA.h
//!WHEN HOOKED.w LUMA.w <
// Colours come at half the size of the picture. Enlarging them along the
// brightness stops them from spilling over the outlines.
vec4 hook() {
	float light = LUMA_tex(HOOKED_pos).x;
	vec2 p = HOOKED_pos * HOOKED_size - 0.5;
	vec2 f = fract(p);
	vec2 base = (floor(p) + 0.5) * HOOKED_pt;
	vec2 sum = HOOKED_tex(HOOKED_pos).xy * 0.02;
	float all = 0.02;
	for (int y = -1; y <= 2; y++) {
		for (int x = -1; x <= 2; x++) {
			vec2 o = vec2(float(x), float(y));
			vec2 at = base + o * HOOKED_pt;
			vec2 d = o - f;
			float dl = LUMA_tex(at).x - light;
			float w = exp(-dot(d, d) / 1.2 - dl * dl / 0.005);
			sum += HOOKED_tex(at).xy * w;
			all += w;
		}
	}
	return vec4(sum / all, 0.0, 1.0);
}

//!DESC Starumi light cleaning 1
//!HOOK LUMA
//!BIND HOOKED
//!WHEN HOOKED.h 1100 <
// Evens out blocks and noise. Opposite neighbours are taken together, so that
// soft shading stays soft instead of turning into steps.
const float reach = 1.0;
vec4 hook() {
	float here = HOOKED_tex(HOOKED_pos).x;
	float sum = here;
	float all = 1.0;
	for (int i = 0; i < 12; i++) {
		// One half of the 5 x 5 square around the pixel. The other mirrors it.
		int n = i + 13;
		vec2 o = vec2(float(n - (n / 5) * 5 - 2), float(n / 5 - 2));
		float a = HOOKED_tex(HOOKED_pos + o * reach * HOOKED_pt).x;
		float b = HOOKED_tex(HOOKED_pos - o * reach * HOOKED_pt).x;
		float mid = 0.5 * (a + b);
		float d = mid - here;
		float slope = a - b;
		float w = 2.0 * exp(-dot(o, o) / 5.0 - d * d / 0.000128 - slope * slope / 0.000200);
		sum += mid * w;
		all += w;
	}
	return vec4(sum / all, 0.0, 0.0, 1.0);
}

//!DESC Starumi light cleaning 2
//!HOOK LUMA
//!BIND HOOKED
//!WHEN HOOKED.h 1100 <
// Evens out blocks and noise. Opposite neighbours are taken together, so that
// soft shading stays soft instead of turning into steps.
const float reach = 2.0;
vec4 hook() {
	float here = HOOKED_tex(HOOKED_pos).x;
	float sum = here;
	float all = 1.0;
	for (int i = 0; i < 12; i++) {
		// One half of the 5 x 5 square around the pixel. The other mirrors it.
		int n = i + 13;
		vec2 o = vec2(float(n - (n / 5) * 5 - 2), float(n / 5 - 2));
		float a = HOOKED_tex(HOOKED_pos + o * reach * HOOKED_pt).x;
		float b = HOOKED_tex(HOOKED_pos - o * reach * HOOKED_pt).x;
		float mid = 0.5 * (a + b);
		float d = mid - here;
		float slope = a - b;
		float w = 2.0 * exp(-dot(o, o) / 5.0 - d * d / 0.000128 - slope * slope / 0.000338);
		sum += mid * w;
		all += w;
	}
	return vec4(sum / all, 0.0, 0.0, 1.0);
}

//!DESC Starumi light cleaning 3
//!HOOK LUMA
//!BIND HOOKED
//!WHEN HOOKED.h 1100 <
// Evens out blocks and noise. Opposite neighbours are taken together, so that
// soft shading stays soft instead of turning into steps.
const float reach = 4.0;
vec4 hook() {
	float here = HOOKED_tex(HOOKED_pos).x;
	float sum = here;
	float all = 1.0;
	for (int i = 0; i < 12; i++) {
		// One half of the 5 x 5 square around the pixel. The other mirrors it.
		int n = i + 13;
		vec2 o = vec2(float(n - (n / 5) * 5 - 2), float(n / 5 - 2));
		float a = HOOKED_tex(HOOKED_pos + o * reach * HOOKED_pt).x;
		float b = HOOKED_tex(HOOKED_pos - o * reach * HOOKED_pt).x;
		float mid = 0.5 * (a + b);
		float d = mid - here;
		float slope = a - b;
		float w = 2.0 * exp(-dot(o, o) / 5.0 - d * d / 0.000128 - slope * slope / 0.000512);
		sum += mid * w;
		all += w;
	}
	return vec4(sum / all, 0.0, 0.0, 1.0);
}
