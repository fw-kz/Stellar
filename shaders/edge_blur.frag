#version 460 core
#include <flutter/runtime_effect.glsl>

// One direction of a blur that grows towards the edge of the screen. Run once
// across and once down. Works in physical pixels of the whole screen.
precision highp float;

uniform vec2 uSize;      // set by the engine: size of the backdrop
uniform vec2 uDirection;
uniform float uFull;     // y where the blur is strongest
uniform float uClear;    // y where it has faded away
uniform float uSigma;    // strongest blur
uniform sampler2D uBackdrop;

out vec4 fragColor;

void main() {
  vec2 p = FlutterFragCoord().xy;
  float t = clamp((p.y - uClear) / (uFull - uClear), 0.0, 1.0);
  float sigma = uSigma * smoothstep(0.0, 0.8, t);
  vec4 here = texture(uBackdrop, p / uSize);
  if (sigma < 0.4) {
    fragColor = here;
    return;
  }
  vec4 sum = here;
  float total = 1.0;
  for (int i = 1; i <= 14; i++) {
    float x = float(i) / 14.0 * 2.4;
    float w = exp(-0.5 * x * x);
    vec2 d = uDirection * x * sigma;
    sum += w * texture(uBackdrop, clamp((p + d) / uSize, vec2(0.0), vec2(1.0)));
    sum += w * texture(uBackdrop, clamp((p - d) / uSize, vec2(0.0), vec2(1.0)));
    total += 2.0 * w;
  }
  fragColor = sum / total;
}
