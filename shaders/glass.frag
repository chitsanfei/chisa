#include <flutter/runtime_effect.glsl>

// chisa · 液态玻璃
//
// 由 ImageFilter.shader（Impeller）驱动：
//   - 第一个 uniform 必须是 vec2，引擎会写入待过滤纹理的尺寸；
//   - 第一个 sampler2D 由引擎绑定为背景；
//   - 其余 uniform 由 Dart 侧 setFloat 写入（从下标 2 开始）。
//
// 层次（对应设计稿 L0–L5）：
//   L0 降饱和 / L2 折射 / L3 边缘高光 / L4 色散 / L5 颗粒。

uniform vec2 u_size;
uniform vec4 u_tint;
uniform float u_radius;
uniform float u_refraction;
uniform float u_dispersion;
uniform float u_rim;
uniform float u_rim_intensity;
uniform float u_sheen;
uniform float u_light;
uniform float u_grain;
uniform float u_saturation;

uniform sampler2D u_texture;

out vec4 fragColor;

float sdRoundedBox(vec2 p, vec2 halfSize, float r) {
  vec2 q = abs(p) - halfSize + r;
  return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r;
}

float hash(vec2 p) {
  return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void main() {
  vec2 pos = FlutterFragCoord().xy;
  vec2 size = max(u_size, vec2(1.0));
  vec2 puv = pos / size;

  // GLES 后端的输入纹理是上下翻转的，只翻转采样坐标。
  vec2 uv = puv;
#ifdef IMPELLER_TARGET_OPENGLES
  uv.y = 1.0 - uv.y;
#endif

  vec2 halfSize = size * 0.5;
  vec2 p = pos - halfSize;
  float r = clamp(u_radius, 0.0, min(halfSize.x, halfSize.y));
  float d = sdRoundedBox(p, halfSize, r);

  // 圆角矩形 SDF 的梯度 = 指向外侧的法线。
  vec2 eps = vec2(1.0, 0.0);
  float dx = sdRoundedBox(p + eps.xy, halfSize, r) - d;
  float dy = sdRoundedBox(p + eps.yx, halfSize, r) - d;
  vec2 n = normalize(vec2(dx, dy) + vec2(1e-6));

  float inside = max(-d, 0.0);
  float rimMask = 1.0 - smoothstep(0.0, max(u_rim, 0.5), inside);
  rimMask = clamp(rimMask, 0.0, 1.0);

  // L2 折射：越靠近边缘，采样越向内侧偏移，形成透镜压缩。
  vec2 bend = n * (u_refraction * pow(rimMask, 1.6)) / size;
  vec2 sampleUV = uv - bend;

  // L4 色散：R / B 通道沿法线反向偏移，只在边缘生效。
  vec2 disp = n * (u_dispersion * rimMask) / size;
  vec3 col;
  col.r = texture(u_texture, clamp(sampleUV - disp, vec2(0.0), vec2(1.0))).r;
  col.g = texture(u_texture, clamp(sampleUV, vec2(0.0), vec2(1.0))).g;
  col.b = texture(u_texture, clamp(sampleUV + disp, vec2(0.0), vec2(1.0))).b;

  // L0 背景降饱和 + tint。
  float luma = dot(col, vec3(0.299, 0.587, 0.114));
  col = mix(vec3(luma), col, clamp(u_saturation, 0.0, 1.0));
  col = mix(col, u_tint.rgb, clamp(u_tint.a, 0.0, 1.0));

  // L3 边缘高光：朝向光源的一侧更亮。
  vec2 lightDir = normalize(vec2(-0.55, -1.0));
  float facing = clamp(dot(n, lightDir), 0.0, 1.0);
  float rimLight = pow(rimMask, 2.0) * (0.28 + 0.72 * facing) * u_rim_intensity;
  col += vec3(rimLight * 0.5);

  // 左上 45° 的缓慢扫光。
  float band = exp(-pow((puv.x * 0.72 + puv.y * 0.55 - (0.38 + 0.22 * u_light)) / 0.16, 2.0));
  col += vec3(band * u_sheen * 0.12);

  // L5 颗粒。
  float g = hash(floor(pos)) - 0.5;
  col += vec3(g * u_grain);

  fragColor = vec4(clamp(col, 0.0, 1.0), 1.0);
}
