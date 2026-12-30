#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uIntensity;
uniform vec3 uPrimary;

out vec4 fragColor;

float hash21(vec2 p) {
  p = fract(p * vec2(123.34, 456.21));
  p += dot(p, p + 45.32);
  return fract(p.x * p.y);
}

void main() {
  vec2 uv = (FlutterFragCoord().xy / max(uSize, vec2(1.0))) * 2.0 - 1.0;
  float r = length(uv);
  if (r > 1.0) {
    fragColor = vec4(0.0);
    return;
  }

  float angle = atan(uv.y, uv.x);
  float swirl1 = sin(angle * 3.0 - uTime * 2.8 + r * 6.0);
  float swirl2 = cos(angle * 5.0 + uTime * 1.9 - r * 4.5);
  float core = smoothstep(0.65, 0.0, r);
  float rim = smoothstep(0.98, 0.68, r) * smoothstep(0.45, 0.90, r);

  vec3 prism = 0.52 + 0.48 * cos(uTime * 1.4 + angle + r * 3.2 + vec3(0.0, 2.1, 4.2));
  vec3 tint = mix(prism, uPrimary, 0.28);

  float plasma = (0.45 + 0.30 * swirl1 + 0.25 * swirl2) * smoothstep(1.0, 0.22, r);
  vec3 rgb = mix(tint * plasma, vec3(1.0, 0.98, 0.94), core * 0.72 + rim * 0.35);

  float spark = smoothstep(0.92, 1.0, sin(r * 18.0 - uTime * 5.0) * sin(angle * 4.0 + uTime * 2.2));
  rgb += vec3(0.9, 0.96, 1.0) * spark * 0.38;

  float alpha = clamp((smoothstep(1.0, 0.62, r) * (0.65 + 0.35 * plasma)) * uIntensity, 0.0, 1.0);
  fragColor = vec4(clamp(rgb, 0.0, 1.0) * alpha, alpha);
}
