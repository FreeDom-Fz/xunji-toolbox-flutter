#version 460 core
#include <flutter/runtime_effect.glsl>

// iOS 26 液态玻璃底栏的单 pass 近似（参数取自 LiquidGlass-Pack v2 的算法骨架，
// 按 Flutter 的滤镜语义重接）。
//
// 分工：磨砂由外层原生 BackdropFilter 完成（质量最好、不会出现稀疏取样重影），
// 这个着色器只负责「窄带强折射 + 分通道色散 + 细白线 + 顶部纵向冷光 + 体亮度」。
//
// 与 v2 原始实现的差异（都是被迫的，不是选择）：
//  · v2 每帧把背景重画进离屏纹理；这里拿到的就是引擎给的 backdrop 快照。
//  · v2 在着色器里做 1.2px 五点模糊；这里模糊交给原生高斯，所以只单点采样。
//
// 坐标系约定（端上读数确认）：
//  · FlutterFragCoord() = 全局设备像素坐标（原点屏幕左上）。
//  · u_size 由引擎填 = backdrop 快照尺寸 = 整屏（1080×2400）。
//  · 玻璃自己的矩形由 Dart 实测后经 u_rect 传入，用于 SDF 与圆角。
//  · 这个后端下纹理坐标与屏幕同向，不需要翻 y。
//
// uniform 槽位（引擎占 0..1 给 u_size，Dart 从 2 开始写）：
//   vec4 u_rect → 2..5   vec4 u_fill → 6..9
//   vec4 u_params → 10..13   vec4 u_edge → 14..17

uniform vec2 u_size;   // 引擎填：backdrop 纹理尺寸
uniform vec4 u_rect;   // x,y = 玻璃左上角(全局 px)；z,w = 玻璃宽高(px)
uniform vec4 u_fill;   // 玻璃体染色 rgba：深色模式靠它补「体亮度」
uniform vec4 u_params; // x=折射带宽(px) y=最大折射位移(px) z=色散位移(px) w=圆角(px)
uniform vec4 u_edge;   // x=白线宽(px) y=白线不透明度 z=光源角度(rad) w=深色模式(0/1)
uniform sampler2D u_input;

out vec4 fragColor;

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
  vec2 halfBox = box * 0.5;
  float radius = min(u_params.w, min(halfBox.x, halfBox.y));
  float d = sdRoundBox(local - halfBox, halfBox, radius);
  if (d > 0.0) {
    // 圆角之外原样还回背景：Impeller 的 backdrop filter 会画到比 clip 略大
    // 的范围，这里返回 alpha 0 时那块是未定义的，端上会冒出彩色噪点
    fragColor = texture(u_input, clampUV(px / u_size));
    return;
  }

  // 折射衰减：t = 0 在边缘、1 在带宽边界；(1 - t^0.30)^2 让弯折集中在最外
  // 一两像素里，形成极窄但极强的透镜边，而不是宽而软的一圈提亮
  float band = max(u_params.x, 1.0);
  float t = clamp(-d / band, 0.0, 1.0);
  float k = pow(1.0 - pow(t, 0.30), 2.0);

  // SDF 梯度就是边缘法线（指外）；中心差分给 1.5px 步长，抵消 1px 量化误差
  float e = 1.5;
  float gx = sdRoundBox(local - halfBox + vec2(e, 0.0), halfBox, radius)
           - sdRoundBox(local - halfBox - vec2(e, 0.0), halfBox, radius);
  float gy = sdRoundBox(local - halfBox + vec2(0.0, e), halfBox, radius)
           - sdRoundBox(local - halfBox - vec2(0.0, e), halfBox, radius);
  vec2 n = normalize(vec2(gx, gy) + vec2(1e-6));

  vec2 uvBase = clampUV(px / u_size);
  vec2 dir = n / u_size;

  // 折射：沿法线向内推，位移随 k 衰减
  vec2 off = -dir * (k * u_params.y);
  // 色散：红往外、蓝往里。权重用 k² 而不是 k：底栏背后的列表有图标底块、
  // 白色文字这类高对比硬边，色散只要有一两像素的扩散就会在它们周围糊出
  // 绿紫色雾；k² 把它压成贴着边缘的一条亚像素彩线
  vec2 ca = -dir * (k * k * u_params.z);

  // 三个通道各自取偏移后的像素并直接替换：采样点本身落在已模糊的背景上，
  // 不存在锐利与模糊并存，因此不会再出现字形硬边跳红紫块的问题
  vec3 bg;
  bg.r = texture(u_input, clampUV(uvBase + off + ca)).r;
  bg.g = texture(u_input, clampUV(uvBase + off)).g;
  bg.b = texture(u_input, clampUV(uvBase + off - ca)).b;

  float dark = u_edge.w;

  // 底色：清透型取向。背景透出近半数，玻璃体色只补剩下的一半，
  // 于是底下的内容能认出形状（图标块、行的位置、文字方向），但被整体压淡，
  // 不会压过 tab 自己的图标和标签。体色系数随之大幅下调，否则会顶到纯白。
  //
  // 透上来之前把背景饱和度压掉四成：打卡紫点、待办红点这类高饱和小块
  // 在清透档下更扎眼，但完全去色又会让玻璃显得死板，四成是能同时留住
  // 颜色倾向和压住纯度的那一档
  float bgLum = dot(bg, vec3(0.299, 0.587, 0.114));
  bg = mix(vec3(bgLum), bg, 0.40);

  // 深色底本身暗，同样透出量下有色小块对比反而更强，所以深色再压一档。
  //
  // 浅色 0.43（曾是 0.45）：这一档只做轻微压暗，把栏体从 241 拉到约 234，
  // 与白色胶囊的 253 差 19/255（7.5%）。剩下的分离交给胶囊自己那条
  // 0.8px 极淡暗边（见 app_tab_bar.dart 的 indicator 描边）—— 苹果在浅色下
  // 也是靠边缘定义而不是靠加大亮度差，否则栏体会被压成一块灰板，
  // 清透档那点「底下内容被压淡但仍认得出形状」的取向就没了
  //
  // 深色 0.58（曾 0.50、再早 0.28）：压得太狠时背后内容全被抹平，剩下一条同色同亮的
  // 灰块，端上读成注塑件而不是玻璃。背景这一路的权重提到五成八，滑动时
  // 能看见卡片边缘在玻璃下面走，材质才立得住；字形那一档由 Dart 侧加深
  // 磨砂去消化
  vec3 col = bg * mix(0.43, 0.58, dark);

  // 体色只取明度、不留彩度：深色容器色 #161B24 是偏蓝的，原样做加法会把
  // 整条染成一块蓝灰板。颜色交给背景自己带上来，玻璃只负责提亮
  vec3 fillRgb = mix(
    vec3(dot(u_fill.rgb, vec3(0.299, 0.587, 0.114))),
    u_fill.rgb,
    mix(1.0, 0.30, dark)
  );
  // 深色只用 0.70：体色是加法项，权重一高就把背景带来的明暗差异压平，
  // 又变回一块匀质板。玻璃的「体」应该是背景的提亮版，不是覆盖层
  col += fillRgb * u_fill.a * mix(0.79, 0.70, dark);
  col += vec3(0.008, 0.014, 0.028) * mix(0.55, 0.42, dark);

  // 纵向厚度：顶端最亮、往下收一点。收得太狠（曾 0.78）整条就变成上亮
  // 下暗的两截色，反而像磨砂亚克力；12% 的渐差足够读出弧面
  float flow = clamp(local.y / box.y, 0.0, 1.0);
  col *= mix(1.0, mix(1.12, 0.92, smoothstep(0.0, 1.0, flow)), dark);

  // 斜向柔光带：左上 45° 一条极淡的提亮，只做 3% 量级。它是「会反光的板」
  // 与「均匀磨砂片」的分界，给多了就成了油光
  float gpos = (local.x / box.x) * 0.85 + (local.y / box.y) * 1.25;
  float gloss = exp(-pow((gpos - 0.30) * 2.4, 2.0));
  col += gloss * 0.030 * dark;

  // 顶部纵向冷光：从顶边往下渐隐，给玻璃一点厚度感（不是贴边的一条亮带）
  float yy = local.y;
  float topFade = 1.0 - smoothstep(0.0, box.y * 0.85, yy);
  col += topFade * topFade * vec3(0.032, 0.044, 0.062) * mix(0.45, 0.55, dark);

  // 方向性边缘光：只做主光、强度压低，避免与顶部冷光叠成一片死白。
  // 浅色下玻璃体本身接近背景色、没有对比，这一圈反而要更强才立得起来
  vec2 lightDir = vec2(cos(u_edge.z), sin(u_edge.z));
  float ndl = max(dot(n, lightDir), 0.0);
  float rim = 1.0 - smoothstep(0.0, 8.0, -d);
  col += rim * mix(0.28, 0.09, dark) * pow(ndl, 2.0);

  // 顶边内高光：1~2px 的一条白线压在玻璃上沿。深色底上这条亮线是「玻璃板」
  // 的关键一笔；浅色底上方本来就是白卡，加白等于把轮廓糊掉，所以只在深色用
  float topEdge = 1.0 - smoothstep(0.0, 2.5, local.y);
  col += topEdge * 0.07 * dark;

  // 细白边：等距一条线，不是环状光晕。线色必须按主题反着来——
  // 深色背景上玻璃要亮，白线才有对比；浅色背景上玻璃本身就是近白，
  // 再描白线等于没画，只能压成中灰线才看得出轮廓
  //
  // 深色下这道线要跟着法线走：迎光那一侧亮、背光那一侧几乎消失。
  // 一圈亮度相同的描边是塑料件喷漆才有的效果，真实玻璃的轮廓是断续的
  float line = 1.0 - smoothstep(0.0, max(u_edge.x, 0.5), abs(d));
  vec3 lineColor = mix(vec3(0.70), vec3(0.94), dark);
  float lineAlpha = u_edge.y * mix(1.0, 0.55, dark);
  lineAlpha *= mix(1.0, mix(0.45, 1.0, pow(ndl, 2.0)), dark);
  col = mix(col, lineColor, line * lineAlpha);

  // 极轻的颗粒：玻璃不是数学上的理想面，一条完美平滑的渐差反而像 3D 渲染。
  // 幅度只给 1/255 量级——看不见点在闪，但能压掉大面积渐变里的色带，
  // 也让磨砂面从「一块匀质塑料」变成有材质的那种粗粝感。
  // px 每像素不变，所以这层颗粒是钉死的，不会随帧跳动
  float grain = fract(sin(dot(px, vec2(12.9898, 78.233)) + 13.7) * 43758.5453) - 0.5;
  col += grain * mix(0.004, 0.007, dark);

  // 边缘抗锯齿。覆盖度只认几何，不跟着线的浓淡走：线的浓度是按光照方向
  // 调的，若拿它当 alpha，背光那半圈会变成半透明缝，透出底下没处理过的背景
  float inside = 1.0 - smoothstep(-0.8, 0.8, d);
  fragColor = vec4(min(col, vec3(1.0)), max(inside, line));
}
