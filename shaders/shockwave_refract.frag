#include <flutter/runtime_effect.glsl>

uniform vec2 uSize;
uniform vec2 uOrigin;     // normalized [0..1] shockwave origin
uniform float uProgress;  // 0.0 .. 1.0
uniform float uStrength;  // distortion magnitude (0.0 .. 0.08)
uniform sampler2D uTexture;

out vec4 fragColor;

void main() {
  vec2 pos = FlutterFragCoord().xy;
  vec2 safeSize = max(uSize, vec2(1.0));
  vec2 uv = clamp(pos / safeSize, 0.001, 0.999);

  float aspect = safeSize.x / safeSize.y;
  vec2 uvAspect = vec2(uv.x * aspect, uv.y);
  vec2 originAspect = vec2(uOrigin.x * aspect, uOrigin.y);

  vec2 delta = uvAspect - originAspect;
  float dist = length(delta);

  float waveRadius = uProgress * 0.92;
  float bandWidth = 0.14;
  float ringDelta = dist - waveRadius;

  if (abs(ringDelta) >= bandWidth || dist < 0.0005 || uStrength <= 0.0001) {
    fragColor = texture(uTexture, uv);
  } else {
    float falloff = 1.0 - smoothstep(0.0, bandWidth, abs(ringDelta));
    float decay = (1.0 - uProgress) * (1.0 - uProgress * 0.35);
    float waveShape = sin(ringDelta / bandWidth * 3.14159265) * falloff * decay;

    vec2 dir = vec2(delta.x / (dist * aspect), delta.y / dist);
    vec2 refractUv = clamp(uv - dir * waveShape * uStrength, 0.001, 0.999);

    // Subtle chromatic prism dispersion across wave crest
    vec2 caOffset = dir * (waveShape * uStrength * 0.32);
    float r = texture(uTexture, clamp(refractUv + caOffset, 0.001, 0.999)).r;
    float g = texture(uTexture, refractUv).g;
    float b = texture(uTexture, clamp(refractUv - caOffset, 0.001, 0.999)).b;
    float a = texture(uTexture, refractUv).a;

    // Bright crisp crest highlight
    float highlight = falloff * falloff * decay * 0.18;
    vec3 outRgb = clamp(vec3(r, g, b) + vec3(highlight * a), 0.0, 1.0);
    fragColor = vec4(outRgb, a);
  }
}
