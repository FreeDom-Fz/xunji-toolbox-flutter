#version 460 core
#include <flutter/runtime_effect.glsl>

// iOS 26 液态玻璃底栏的单 pass 近似。
// 分工：磨砂由外层原生 BackdropFilter 完成（质量最好、不会出现稀疏取样重影），
// 这个着色器只负责「极轻折射 + 背景自适应染色 + 菲涅尔边缘 + 顶边亮带」。
//
// 坐标系约定（端上读数确认）：
//  · FlutterFragCoord() = 全局设备像素坐标（原点屏幕左上）。
//  · u_size 由引擎填 = backdrop 快照尺寸 = 整屏（1080×2400）。
//  · u_size 一旦与实际纹理不一致，采样就会整体错位（端上表现为内容双影、
//    边缘冒彩色噪点），所以这里不猜、不换、只按它归一化。
//  · 玻璃自己的矩形由 Dart 实测后经 u_rect 传入，用于 SDF 与圆角。
//  · 这个后端下纹理坐标与屏幕同向，不需要翻 y。
//
// uniform 槽位（引擎占 0..1 给 u_size，Dart 从 2 开始写）：
//   vec4 u_rect → 2..5   vec4 u_fill → 6..9   vec4 u_params → 10..13

uniform vec2 u_size;   // 引擎填：backdrop 纹理尺寸
uniform vec4 u_rect;   // x,y = 玻璃左上角(全局 px)；z,w = 玻璃宽高(px)
uniform vec4 u_fill;   // 玻璃体填充色 rgba
uniform vec4 u_params; // x=边缘厚度(px) y=折射率 z=光源角度(rad) w=圆角(px)
uniform sampler2D u_input;

out vec4 fragColor;

/// 色散强度开关：0 = 关闭
const float DISPERSION = 1.0;

/// 边缘折射的最大位移（px）。只做「轻微扭曲」，给大了内容就会错位
const float MAX_BEND_PX = 3.0;

float sdRoundBox(vec2 p, vec2 halfSize, float r) {
  vec2 q = abs(p) - halfSize + vec2(r);
  return min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - r;
}

vec2 clampUV(vec2 v) {
  return clamp(v, vec2(0.0), vec2(1.0));
}

void main() {
  vec2 px = FlutterFragCoord().xy;
  vec2 box = u_rect.zw;
  if (box.x < 1.0 || box.y < 1.0) {
    // 几何还没测出来（首帧）：铺一层中性底色，等下一帧再上玻璃
    fragColor = texture(u_input, vec2(0.5));
    return;
  }

  vec2 local = px - u_rect.xy;
  float radius = min(u_params.w, box.x * 0.5);
  float d = sdRoundBox(local - box * 0.5, box * 0.5, radius);
  if (d > 0.0) {
    // 圆角之外原样还回背景：Impeller 的 backdrop filter 会画到比 clip 略大
    // 的范围，这里返回 alpha 0 时那块是未定义的，端上会冒出彩色噪点
    fragColor = texture(u_input, clampUV(px / u_size));
    return;
  }

  // 到边缘的距离归一化：边缘 1、带内边界 0；平方让效果集中在最外缘那一圈
  float thickness = max(u_params.x, 1.0);
  float edge = clamp(1.0 + d / thickness, 0.0, 1.0);
  edge = edge * edge;

  // SDF 梯度就是边缘法线（指外），取反指向内部
  float e = 1.0;
  float gx = sdRoundBox(local - box * 0.5 + vec2(e, 0.0), box * 0.5, radius) - d;
  float gy = sdRoundBox(local - box * 0.5 + vec2(0.0, e), box * 0.5, radius) - d;
  vec2 n = normalize(-vec2(gx, gy) + vec2(1e-6));

  vec2 uv = clampUV(px / u_size);

  // 折射：位移硬性封顶在 MAX_BEND_PX，保证内容不会整体跑位
  float bend = edge * MAX_BEND_PX;
  vec2 off = n * bend / u_size;
  vec3 bg = texture(u_input, clampUV(uv + off)).rgb;

  // 色散：只在最外一圈，幅度亚像素级；对已模糊的颜色做混合，避免硬边跳色
  if (DISPERSION > 0.0) {
    float splitAmt = edge * edge * MAX_BEND_PX * 0.4 * DISPERSION;
    vec2 splitUV = n * splitAmt / u_size;
    bg.r = mix(bg.r, texture(u_input, clampUV(uv + off + splitUV)).r, 0.30);
    bg.b = mix(bg.b, texture(u_input, clampUV(uv + off - splitUV)).b, 0.30);
  }

  // 背景亮度自适应：深背景把玻璃提亮，浅背景压一点，保证两种背景下都读得出
  float lum = dot(bg, vec3(0.299, 0.587, 0.114));
  float lift = mix(1.22, 0.94, lum);

  vec3 col = mix(bg * lift, u_fill.rgb, u_fill.a);

  // 菲涅尔：深背景提亮成亮线；浅背景压暗成细灰线，否则白底上这条边根本看不见
  float lightBg = smoothstep(0.55, 0.95, lum);
  vec2 lightDir = vec2(cos(u_params.z), sin(u_params.z));
  float ndl = max(dot(n, lightDir), 0.0);
  float ring = edge * (0.32 + 0.68 * ndl);
  col += ring * 0.62 * (1.0 - lightBg);
  col -= ring * 0.22 * lightBg;

  // 贴着顶边的一条细高光：只在深背景下加，浅背景下加白等同于没有
  col += smoothstep(9.0, 0.0, local.y) * 0.14 * (1.0 - lightBg);

  fragColor = vec4(min(col, vec3(1.0)), 1.0);
}
