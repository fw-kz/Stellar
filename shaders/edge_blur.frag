#version 460 core
#include <flutter/runtime_effect.glsl>

// A blur that grows towards the edge of the screen, in a single pass. Works in
// physical pixels of the whole screen.
precision highp float;

uniform vec2 uSize;      // set by the engine: size of the backdrop
uniform float uFull;     // y where the blur is strongest
uniform float uClear;    // y where it has faded away
uniform float uSigma;    // strongest blur
uniform sampler2D uBackdrop;

out vec4 fragColor;

const int kTaps = 56;
const mat2 kTurn = mat2(-0.73736888, 0.67549029, -0.67549029, -0.73736888);

void main() {
  vec2 p = FlutterFragCoord().xy;
  float t = clamp((p.y - uClear) / (uFull - uClear), 0.0, 1.0);
  float sigma = uSigma * smoothstep(0.0, 0.8, t);
  vec4 here = texture(uBackdrop, p / uSize);
  if (sigma < 0.4) {
    fragColor = here;
    return;
  }
  // Points on a spiral, turned a little differently at every pixel so that
  // the gaps between them never line up into ghost images.
  float noise = fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
  float angle = 6.2831853 * noise;
  vec2 d = vec2(cos(angle), sin(angle));
  vec4 sum = here;
  float total = 1.0;
  for (int i = 0; i < kTaps; i++) {
    float r = 2.2 * sqrt((float(i) + 0.5) / float(kTaps));
    float w = exp(-0.5 * r * r);
    vec2 q = clamp((p + d * r * sigma) / uSize, vec2(0.0), vec2(1.0));
    sum += w * texture(uBackdrop, q);
    total += w;
    d = kTurn * d;
  }
  fragColor = sum / total;
}
