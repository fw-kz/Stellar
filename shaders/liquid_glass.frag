#version 460 core
#include <flutter/runtime_effect.glsl>

// Liquid glass for systems without Apple's own material: a rounded slab whose
// bevelled edge bends what is behind it, with slight colour dispersion, a
// tint and a lit rim. Works in physical pixels of the whole screen.
precision highp float;

uniform vec2 uSize;     // set by the engine: size of the backdrop
uniform vec2 uCenter;   // centre of the glass
uniform vec2 uHalf;     // half its size
uniform float uRadius;  // corner radius
uniform float uBevel;   // width of the bent edge
uniform float uBend;    // how far the edge bends light
uniform float uPixel;   // physical pixels per logical pixel
uniform vec4 uTint;     // colour and strength of the tint
uniform float uVibrancy;
uniform sampler2D uBackdrop;

out vec4 fragColor;

vec3 backdrop(vec2 p) {
  return texture(uBackdrop, clamp(p / uSize, vec2(0.0), vec2(1.0))).rgb;
}

// Distance to the rounded rectangle's edge, negative inside.
float shape(vec2 p) {
  vec2 q = abs(p) - uHalf + uRadius;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - uRadius;
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 p = frag - uCenter;
  float d = shape(p);
  vec2 e = vec2(1.0, 0.0);
  vec2 slope = vec2(shape(p + e.xy) - shape(p - e.xy),
                    shape(p + e.yx) - shape(p - e.yx));
  vec2 n = slope / max(length(slope), 1e-4);

  // 0 where the slab is flat, 1 at the rim, along a quarter-circle bevel.
  float t = clamp(1.0 + d / uBevel, 0.0, 1.0);
  float lift = 1.0 - sqrt(max(1.0 - t * t, 0.0));
  vec2 shift = -n * lift * uBend;

  vec3 c;
  c.r = backdrop(frag + shift * 0.90).r;
  c.g = backdrop(frag + shift).g;
  c.b = backdrop(frag + shift * 1.10).b;

  float luma = dot(c, vec3(0.2126, 0.7152, 0.0722));
  c = mix(vec3(luma), c, uVibrancy);
  c = mix(c, uTint.rgb, uTint.a);

  // Light from the upper left, with its echo on the opposite edge.
  float facing = dot(n, normalize(vec2(-0.55, -0.83)));
  float rim = smoothstep(-1.6 * uPixel, -0.2 * uPixel, d);
  float glint = pow(max(facing, 0.0), 2.5) * 0.62 + pow(max(-facing, 0.0), 3.0) * 0.34;
  c += rim * (0.10 + glint);
  // A soft glow just inside the bevel gives the slab its thickness.
  c += t * t * t * 0.07 * (0.4 + max(facing, 0.0));

  fragColor = vec4(clamp(c, 0.0, 1.0), 1.0);
}
