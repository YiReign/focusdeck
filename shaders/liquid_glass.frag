#version 460 core
#include <flutter/runtime_effect.glsl>

// Impeller supplies the first two floats and the first sampler.
uniform vec2 uTextureSize;
uniform vec2 uRectOrigin;
uniform vec2 uRectSize;
uniform float uRadius;
uniform float uBezel;
uniform float uMaxShift;
uniform float uDispersion;
uniform float uSaturation;
uniform vec4 uTint;
uniform vec2 uLightPos;
uniform float uPress;
uniform float uSpecular;
uniform float uDpr;
uniform sampler2D uBackdrop;

out vec4 fragColor;

// Signed distance and unit outward normal of the clipped rounded rect.
vec3 roundedRectField(vec2 p, vec2 halfSize, float r) {
  vec2 q = abs(p) - (halfSize - r);
  vec2 s = sign(p);
  if (q.x > 0.0 && q.y > 0.0) {
    float len = max(length(q), 1e-4);
    return vec3(len - r, (q / len) * s);
  } else if (q.x > q.y) {
    return vec3(q.x - r, s.x, 0.0);
  } else {
    return vec3(q.y - r, 0.0, s.y);
  }
}

void main() {
  // Default to physical render-target pixels. Origin, compose alignment
  // and GLES orientation still need calibration on real tablets.
  vec2 frag = FlutterFragCoord().xy;
  vec2 local = (frag - uRectOrigin) / uDpr;
  vec3 field = roundedRectField(local - uRectSize * 0.5, uRectSize * 0.5, uRadius);
  float inside = -field.x;
  vec2 normal = field.yz;

  float t = clamp(1.0 - inside / uBezel, 0.0, 1.0);
  float m = pow(t * t * (3.0 - 2.0 * t), 1.6);
  float gain = 1.0 + 0.18 * uPress;
  vec2 shift = -normal * m * uMaxShift * gain * uDpr;
  vec2 uv = (frag + shift) / uTextureSize;
  vec2 shiftUv = shift / uTextureSize;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
  shiftUv.y = -shiftUv.y;
#endif

  // Inward displacement ratios 1, .96, .92. The center stays stationary.
  vec3 col;
  col.r = texture(uBackdrop, uv).r;
  col.g = texture(uBackdrop, uv - shiftUv * uDispersion).g;
  col.b = texture(uBackdrop, uv - shiftUv * uDispersion * 2.0).b;
  float luma = dot(col, vec3(0.299, 0.587, 0.114));
  col = mix(vec3(luma), col, uSaturation);
  col = mix(col, uTint.rgb, uTint.a);

  // Keep smoothstep edges in increasing order on every backend.
  vec2 nUv = local / uRectSize;
  float sheen = (1.0 - smoothstep(0.0, 0.62, nUv.y)) * 0.30;
  float specPos = 1.0 - smoothstep(0.0, 0.55, distance(nUv, uLightPos));
  float rimBand = 1.0 - smoothstep(0.0, 1.5, inside);
  float fresnel = 0.04 + 0.96 * pow(m, 5.0);
  float facing = dot(normal, normalize(vec2(-0.7, -0.7)));
  float rimDir = 0.16 + max(facing, 0.0) * 0.74 + max(-facing, 0.0) * 0.39;
  float rim = rimBand * fresnel * rimDir;
  float spec = (sheen + specPos * 0.55 + rim * 0.9) * uSpecular
             * (1.0 + 0.25 * uPress);
  col += spec;
  col -= (1.0 - smoothstep(0.0, 6.0, uRectSize.y - local.y)) * 0.05;
  float alpha = 1.0 - smoothstep(-0.5, 0.5, field.x);
  fragColor = vec4(clamp(col, 0.0, 1.0) * alpha, alpha);
}
