#version 460 core
#include <flutter/runtime_effect.glsl>

// The colours of a video: warmth, brightness, contrast and strength of colour,
// and the tints that give a preset its character. Every step keeps to what a
// person would call natural, so skin doesn't glow and white stays white.
precision highp float;

uniform vec2 uSize;        // set by the engine: size of the picture
uniform float uWarmth;     // -1 cool to 1 warm
uniform float uLift;       // -1 darker to 1 brighter
uniform float uContrast;   // below 0 flatter, above 0 stronger
uniform float uPivot;      // the shade that contrast leaves alone
uniform float uVibrance;   // more colour, mostly where there is little
uniform float uSaturation; // more or less colour everywhere, -1 is grey
uniform float uSplit;      // blue shadows and warm highlights
uniform float uBlack;      // what counts as black
uniform float uFade;       // turns black into dark grey
uniform sampler2D uPicture;

out vec4 fragColor;

const vec3 kLuma = vec3(0.2126, 0.7152, 0.0722);

float greatest(vec3 c) { return max(c.r, max(c.g, c.b)); }
float least(vec3 c) { return min(c.r, min(c.g, c.b)); }

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec4 source = texture(uPicture, frag / uSize);
  // Beside a video that doesn't fill the screen there is nothing to colour.
  if (source.a <= 0.0) {
    fragColor = vec4(0.0);
    return;
  }
  vec3 c = source.rgb / source.a;

  // Weakest on strong colours, so that yellow fire doesn't turn green.
  float top = greatest(c);
  float strength = (top - least(c)) / max(top, 0.001);
  float before = dot(c, kLuma);
  c *= 1.0 + pow(1.0 - strength, 1.2) * uWarmth * vec3(0.13, -0.015, -0.19);
  c *= before / max(dot(c, kLuma), 0.0001);

  c = max(c - uBlack, 0.0) / (1.0 - uBlack);

  // Brightness and contrast change the light, and colours follow it.
  float light = dot(c, kLuma);
  float t = clamp(light, 0.0, 1.0);
  t = uLift < 0.0 ? pow(t, 1.0 - 0.7 * uLift)
                  : t + uLift * t * pow(1.0 - t, 3.0) * 2.2;
  t = t < uPivot
      ? uPivot * pow(t / uPivot, 1.0 + uContrast)
      : 1.0 - (1.0 - uPivot) * pow((1.0 - t) / (1.0 - uPivot), 1.0 + uContrast);
  c *= light < 0.001 ? 1.0 : t / light;

  top = greatest(c);
  strength = (top - least(c)) / max(top, 0.001);
  float more = uVibrance * (1.0 - strength) * (1.0 - strength) * 1.6 *
               smoothstep(0.0, 0.12, strength);
  c = t + (c - t) * (1.0 + uSaturation + more);

  c = uFade + c * (1.0 - uFade);
  c += uSplit * (vec3(-0.030, 0.004, 0.045) * (1.0 - t) * (1.0 - t) *
                     smoothstep(0.0, 0.12, t) +
                 vec3(0.045, 0.012, -0.045) * t * t);

  // What the screen can't show loses colour instead of brightness.
  light = clamp(dot(c, kLuma), 0.0, 1.0);
  vec3 away = c - light;
  float fits = min(1.0, min((1.0 - light) / max(greatest(away), 0.00001),
                            light / max(-least(away), 0.00001)));
  c = light + away * fits;

  // A little noise hides the steps between neighbouring shades.
  float grain = fract(52.9829189 * fract(dot(floor(frag), vec2(0.06711056, 0.00583715)))) - 0.5;
  c += step(0.002, light) * grain / 255.0;

  fragColor = vec4(clamp(c, 0.0, 1.0), 1.0) * source.a;
}
