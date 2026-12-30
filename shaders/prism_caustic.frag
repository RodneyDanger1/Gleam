#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uIntensity;
uniform vec4 uAccentColor;

out vec4 fragColor;

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  vec2 p = uv * 4.5;

  // Dual-octave interference crystal caustic pattern
  float t = uTime * 0.65;
  float w1 = sin(p.x * 2.1 + t + cos(p.y * 1.9 - t * 0.8));
  float w2 = cos(p.y * 2.4 - t * 1.1 + sin(p.x * 1.7 + t * 0.6));
  float caustic = pow(clamp(0.5 + 0.5 * (w1 * w2), 0.0, 1.0), 4.0);

  // Diagonal prismatic sheen sweep
  float sweepPos = fract(uTime * 0.18) * 2.4 - 0.6;
  float sweep = exp(-pow((uv.x * 0.7 + uv.y * 0.5 - sweepPos) * 5.0, 2.0));

  float radialMask = 1.0 - smoothstep(0.15, 0.85, length(uv - vec2(0.5)));
  float alpha = clamp((caustic * 0.35 + sweep * 0.28) * uIntensity * (0.45 + 0.55 * radialMask), 0.0, 0.65);

  vec3 col = mix(uAccentColor.rgb, vec3(1.0, 0.96, 0.84), sweep * 0.65);
  fragColor = vec4(col * alpha, alpha);
}
