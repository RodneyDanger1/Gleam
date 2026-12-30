#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform float uTime;
uniform float uTilt;
uniform float uSparkle;

out vec4 fragColor;

vec3 rainbow(float t) {
  return 0.5 + 0.5 * cos(6.28318 * (t + vec3(0.0, 0.33, 0.67)));
}

void main() {
  vec2 uv = FlutterFragCoord().xy / max(uSize, vec2(1.0));
  float diag = uv.x * 0.82 + uv.y * 0.58;
  float band = sin((diag + uTime * 0.32 + uTilt) * 10.0) * 0.5 + 0.5;
  float spec = pow(clamp(1.0 - abs(fract(diag - uTime * 0.28) - 0.5) * 4.2, 0.0, 1.0), 3.0);

  vec3 holo = rainbow(diag * 1.4 + uTime * 0.22 + band * 0.18);
  vec3 col = mix(holo, vec3(1.0), spec * 0.72);
  float alpha = clamp((0.16 * band + 0.55 * spec) * uSparkle, 0.0, 0.72);
  fragColor = vec4(col * alpha, alpha);
}
