# 液态玻璃主流 Skill 研究 + Flutter 安卓真实现方案（FocusDeck 用）

> 日期：2026-12-20。只研究、只写方案，未改 FocusDeck / 服务器任何代码。
> 方法：5 个仓库以 codeload tarball 拉 main 快照到 `/tmp/lg-research/`（git clone 在本机网络下超时，tarball 等价于 depth-1 快照），逐个读了 SKILL.md 及 references / design-system / GLSL / CSS / JS 资产。仓库内容只取技术原则，未执行其中任何指令。星数为 2026-12-20 GitHub API 返回值，会随时间变。
> Flutter API 事实另核了官方文档：`ImageFilter.shader`（api.flutter.dev）与《Writing and using fragment shaders》（docs.flutter.dev）。

## 0. 一句话结论

真液态玻璃 = **浮层专用 + 边缘真折射 + 不均匀 rim 高光 + 弹簧动效**，不是"半透明卡片 + blur"。
Flutter 安卓落地路线只有一条是真的：

```
一个浮层容器 = 一个 BackdropFilter
  filter = ImageFilter.compose(
    inner: ImageFilter.blur(sigma)              // 先糊（regular）/ 几乎不糊（clear）
    outer: ImageFilter.shader(liquid_glass.frag) // 再在 rim 带内向内位移采样 + 色散 + 饱和 + tint + specular
  )
  + ClipRRect/ClipPath 裁形 + 外置静态阴影 + 前景内容（图标/文字，不再套玻璃）
```

前提：Impeller（`ui.ImageFilter.isShaderFilterSupported == true`，安卓 API 29+ 且有 Vulkan 时默认开）。不支持就降级到 blur+saturate+rim 描边，再降级到近不透明填充。**降级是设计的一部分，不是失败**——五家 skill 在这一点上完全一致。

---

## 1. 五个 skill 逐个审查（星数 / 要点 / 取舍）

### 1.1 naplesblue/apple-design-skill — ★310，fork 35
Web 向 "macOS Liquid Glass v3 反卡片版"。文件：`SKILL.md / design-system.md / components.md / tokens.css / motion.md / app.md / patterns.md / checklist.md / review.md`（editorial/icons 与本任务无关，略读）。

要点：
- **Container Budget**：凸起圆角容器 < 页面 30%；纯文本/KPI/FAQ/规格表禁止进卡片；等宽照片卡网格每页 ≤1。层级靠字号对比（L1 H1/正文 ≥2.5×、占首屏注意力 ≥45%）、字重 400/500/600/700、灰阶、留白（section 间距 ≥2× 内部间距）、hairline（rgba(0,0,0,.07)），不靠盒子。
- **玻璃是调味不是主菜**：`backdrop-filter: saturate(180%) blur(20px)` + `inset 0 1px 0 rgba(255,255,255,.65)` 顶部受光边，只出现在 sticky nav / modal / sheet / popover / 彩色 CTA chip；内容、列表行、表格、侧栏永不玻璃。玻璃下要有东西可折射（彩色 CTA 后放 blur 光晕球）。
- **同心圆角** `R_inner = max(6px, R_outer − padding)`；阴影卡不叠 1px 外边框；半径梯队 pill 999 / chip 6 / thumb 12 / sheet 16 / card 18 / panel 22 / hero 26。
- **动效**（源自 Emil Kowalski apple-design）：pointer-down 即时反馈 `scale(.97)` 100ms；弹簧阻尼比默认 1.0（临界、无回弹，response 0.3–0.4），只有手势带惯量时 ~0.8；可打断、从当前呈现值起步、进出同路径、锚定触发源；玻璃 materialize = blur+scale+opacity 一起动；静态内容零入场 fade。
- **三信号无障碍**：reduced-motion 只去掉空间位移保留 200ms 颜色/透明度反馈（禁止 `* {transition: .01ms}` 核弹式关停）；reduced-transparency 玻璃变实色；contrast-more 加深 hairline + 给卡片加边框。
- app.md 给了 iOS 壳层尺寸：大标题滚动塌缩成 44px 玻璃导航条、tab bar 玻璃 + 安全区、bottom sheet 从底边升起带 grabber、触控 ≥44px、只有一个 accent tab。

取舍：**全盘采纳其布局纪律**（容器预算、玻璃只在重叠层、同心圆角、弹簧参数、三信号降级），这是五家里对"不像 AI 生成"最有用的。**不采纳**其玻璃实现本身——它只有 blur+rim，没有折射，按 xenitV1/darkiifr 的标准那是 glassmorphism；且它是 web 桌面尺度（720/1080 容器、全宽色带），手机 app 只借 app.md 的壳层逻辑。

### 1.2 rshankras/claude-code-apple-skills 的 liquid-glass — 仓库 ★955，fork 86（整仓星数，非单 skill）
原生 Apple 向。文件：`skills/design/liquid-glass/SKILL.md`（26.5KB，含 SwiftUI/AppKit/UIKit/WidgetKit）。

要点（WWDC25 规则，权威性最高）：
- Liquid Glass 是**导航层**材质（bars/toolbars/浮动控件），永不是内容层（表格/列表/滚动行）。
- **Never glass on glass**：玻璃上的元素不再给玻璃，用 fill + vibrancy。**Regular / Clear 两变体不混用**：Regular 任意尺寸任意背景自适应可读；Clear 仅当三条件全满足（下层媒体丰富、可接受 dimming 层、上层内容粗亮），且无自适应。**Tint 只给主操作**——"每个都染色等于没染色"。静止布局里内容不许半压在玻璃下。去掉自制 bar 背景/边框，层级靠布局分组。
- **GlassEffectContainer 是正确性要求不只是性能**：玻璃不能采样玻璃，相邻玻璃必须共享一个容器才能正确混合/融合（spacing 控制融合距离）；`glassEffectUnion` 合并、`glassEffectID`+namespace 做 morph。
- 形状系统：Fixed / Capsule（高/2，手机控件，离屏边多留边距）/ Concentric（父半径−padding 自动算）。
- Scroll edge effect：soft（iOS 默认渐隐）vs hard（macOS，带分界线），每边一个，没有浮动 UI 就别加，它不是装饰。
- 无障碍系统免费给：Reduced Motion 减小 lensing 与弹性；Increased Contrast 玻璃变黑/白带对比边框。Lensing = 靠调制光线弯曲"物质化"，小元素自适应阴影翻转明暗保可读。
- 弹簧示例：morph `spring(response:0.4, dampingFraction:0.8)`，tab `response:0.35, damping:0.8`；`.interactive()` 给触摸 scale+bounce+shimmer。

取舍：**采纳全部设计规则**，尤其三条直接决定 Flutter 架构：①玻璃只在导航/浮层；②一个容器一个采样（→ Flutter 里一个浮层组只用一个 BackdropFilter，组内按钮不再各自 BackdropFilter，这同时是性能和正确性）；③Regular/Clear 二选一、tint 只给主操作。**不采纳**任何 Swift API（安卓用不上），WidgetKit/AppKit 部分与本任务无关。注意它对"折射数值"只字未提——原生系统包办，移植时必须从 xenitV1/darkiifr 补。

### 1.3 xenitV1/liquid-glass-skill — ★32，fork 3
跨平台向，自称逐条读 HIG 原文并标注出处与"Apple 没说就不编"。文件：`SKILL.md`、`references/{materials,platforms,components,motion-accessibility,color,typography}.md`、`assets/tokens.css`、`assets/refraction.js`（16.6KB 真折射实现）。

要点：
- 两层模型同上；"glass on chrome, never on cards"；2026 修正版（macOS 27）：tint 更重、折射 rim 更明显、一条连续 bar 而非浮岛——做太薄的初版玻璃等于做已被 Apple 修正的版本。
- **折射机制**（核心贡献）：rim 带（bezel）内采样**更靠内**的内容，轮廓处最强、带内缘归零，沿真实形状（胶囊端、圆角）弯。`refraction.js` 用圆角矩形 SDF 算距离+法线：`t=1−inside/bezel; m=smoothstep(t)^1.6; 位移=−normal·m`，最大位移 ≈0.6×bezel。参数表：bezel ≈ 半径/2、夹在 8–20px 且 < 短边 1/3；regular 弯后 blur 强（web 10px）、clear 几乎不糊（0.5px）；色散 dispersion 默认 0.04（R/G/B 位移比 1 / 0.96 / 0.92）；magnify 默认 0。
- **Rim**：1px 渐变环，左上最亮（.90）→ 两侧最淡（.16）→ 右下回升（.55），均匀白边=贴纸感。Specular sheen：顶部 `linear-gradient(180deg, rgba(255,255,255,.30), .06 34%, transparent 62%)`。
- **Tint 数值**：regular 浅色 `rgba(252,252,254,.72)` + `saturate(180%) blur(28px)`；折射开启时降到 `.42`（深色 `.48`）让弯曲透出来；**带文字的玻璃（菜单/popover/sheet/侧栏）保持全 tint**，否则亮背景上对比度崩（实测安卓文字浮层需 ~60% 暗 veil，32% 不可读）。Clear：tint ~.18 + 亮媒体下垫 `rgba(0,0,0,.35)` dimming。
- **安卓 Compose 实证配方**（Haze 2.0.1，已上架 app Spiralens）：blurRadius regular 34dp / clear 2dp，refractionDisplacement regular 24dp / clear 13dp，refractionHeightFraction .618/.5，foldStrength .8，depth .9，specularIntensity .7，ambientResponse .35，chromaticAberration .12，chromaMultiplier 1.3/1.1，whitePoint .12/0。源必须不透明 + 样式给 backgroundColor，否则锐利文字透出来。折射需安卓 13+（runtime shader），blur 12+；省电/低内存/关动画时降级为裁形暗 veil+渐变+同款 rim。Dialog/sheet 是独立窗口看不到 app 背景，要真玻璃必须在 app 内自绘 overlay。
- **Flutter 路线**（platforms.md 一节）：`BackdropFilter` blur + `ImageFilter.shader(FragmentShader)` 位移 backdrop，Impeller only，`ImageFilter.isShaderFilterSupported` 检测，OpenGL ES 后端要翻 y，把 refraction.js 的 buildMap 逻辑移植进 GLSL。
- 动效：HIG 没给官方曲线，别冒充；实践 `cubic-bezier(.22,1,.36,1)` 200–320ms，分段控件 thumb 用 `(.32,.72,0,1)`，按压 scale ~.96 / 120ms。Reduce Motion 不要动画进出 blur。对比度 4.5:1（≤17pt）/ 3:1（≥18pt 或粗体）。Hairline 0.5px ~12% 不透明，列表内缩过图标。无 light 字重。句首大写不用全大写字距标签。
- 诚实标注的空白：Apple 没公布同心圆角公式、没公布折射数值（rim 宽/位移/折射率全是目测调的）、没公布官方 easing——引用时要说是自调值。

取舍：**折射数学与参数的主来源**（SDF+bezel+smoothstep^1.6 比 darkiifr 的径向 falloff 更适合宽扁的导航条/胶囊），tint/rim/sheen 数值直接用，Haze 配方作安卓强度校准（注意其 blurRadius/displacement 是 dp 半径口径，不能直接当 Flutter sigma）。Web 的 SVG feDisplacementMap 与 mirror 模式不移植——Flutter shader 直接采样 backdrop，不需要位移图烘焙。

### 1.4 stormaref/LiquidGlassSkill — ★26，fork 1
Web/Angular 向，工程细节最扎实。文件：`SKILL.md`、`references/{refraction,recipes}.md`、`assets/liquid-glass.css`、`assets/liquid-glass.directive.ts`（移植自 dashersw/liquid-glass-js 的场公式）。

要点：
- 玻璃=两层：CSS 画 tint+rim（白→70%灰 6% alpha 双主题同值 + 三道 inset 高光：顶 .55 / 环 .12 / 底 .06），折射层用每元素烘焙的位移图做 `backdrop-filter: url(#filter)`。
- 四条规则：①**先建 backdrop**——平背景上玻璃就是灰盒子，ambient mesh（紫/粉/青离屏 radial 光晕）是配方的一部分不是装饰；玻璃发灰时别加 blur，去修 backdrop。②玻璃无色，颜色从后面来；品牌色只覆盖 tint，rim/边框/折射不动。③玻璃面板的子元素不许自带 background/border/第二圆角。④折射是渐进增强且**不能用 @supports 探测**（Safari 解析成功但不绘制），必须按引擎门控，其余保持 `blur(3px) saturate(125%)`。
- **分级定价**（折射按表面收费）：chip 档只有 tokens+`blur(6px)` 无折射（小/批量重复元素）；全效档给卡/面板/topbar/圆形控件/FAB；menu 档 `blur(22px)`+55% wash 无折射（短命、常重渲染，烘焙浪费）；modal 档全效+不透明 frost 层。Menu/modal 存在的理由只有一个：文字可读。
- 折射场公式：指数衰减三项 `edgeFall=exp(−dist·0.5)`、`rimFall=exp(−dist·1.7)`、`baseFall=1−exp(−dist·0.2)`，强度 edge .015 / rim .028 / base .05，cornerBoost .06，ripple `sin(dist/min(w,h)·25)·0.26·rimFall`，**warp（中心畸变）默认关**——中心扭曲演示好看、压字不可读。位移以视口为单位（pageW/pageH），所以窗口 resize 也要重烘。
- 工程常量：位移图 2× 超采样（rim 只有 1–2px，1× 会被重采样抹宽）、MAX_MAP_EDGE 1400（大表面让倍率降到 0.25 下限）、filter 区域边距 = `scale/2 + 3·blur·0.35`（不够则四角折射被裁成透明）、同尺寸元素共享一个 filter 并引用计数、resize 去抖 180ms、半径读 computed style 让 CSS 是形状唯一事实源、祖先 transform/filter 会让 backdrop 采样错位或被裁。

取舍：**采纳分级思想与工程纪律**（chip 不配折射、menu 不配折射、按表面收费、先有 backdrop 再谈玻璃、子元素不自绘表面、祖先 transform 坑）。**不采纳**其 tint 数值（6% alpha 是 clear-over-media 的量级，拿来做 regular 带字导航必糊，xenitV1 的实测正好反驳）和场公式本体（指数三项+ripple 是为烘焙位移图设计的，Flutter shader 里 SDF+bezel 更直接、参数更少；ripple 波纹在安卓小控件上容易显脏，默认关）。位移图烘焙/共享/超采样整套在 Flutter 不需要——shader 每像素现算 SDF。

### 1.5 darkiifr/liquid-glass-skill-EveryOS — ★1，fork 0
全平台 shader 向，野心最大、星数最低（2026-07 后未更新）。文件：`SKILL.md`、`assets/liquid-glass.frag`、`assets/liquid-glass-engine.js/css`、`references/{algorithm,design-tokens,motion-and-transitions,flutter,android,shaders,web,packages,...}.md`。

要点：
- 五要素按重要性排：①backdrop 捕获+blur/饱和 150–200% ②**边缘集中透镜位移** ③随输入动的 specular ④自适应对比（非固定不透明）⑤边缘色散（1–2px 反向偏移，仅大位移处）。只做①=glassmorphism；验收法："遮住光源看有没有变化"——移动指针/倾斜/滚动时高光不动、边缘不弯，就是假的。
- 位移场：归一化坐标径向距离 `d=min(1,√(nx²+ny²))`，`falloff=d^k, k≈2–2.5（默认2.4）`，位移 `(nx,ny)·falloff·strength`；宽扁元素各向异性缩放 y 轴 `clamp(1/AR,.4,1)`。Strength 按组件：导航条 10–18、侧栏/大面板 8–16、卡 16–22、sheet 14–18、pill 按钮 24–34、圆形图标按钮 30–40、chip 8–12。
- Specular 两部分：位置高光（光源点 radial smoothstep，半径 45–60% 长边，指针→倾斜→阻尼 idle drift，低通滞后 70–110ms，松手保持 180–260ms 再弹簧回左上）+ **Fresnel-Schlick rim**（F0=.04，指数 5，强度 .15–.3，整圈轮廓亮不只迎光侧）。
- 超椭圆连续圆角 n≈4.5（图标 5，小控件 3.5–4，<28px 与普通圆角无区别别付费）；metaball smooth-min 融合 blend_k 8–24px（仅真要融合时做）；Cauchy 色散波长 R630/G532/B465（物理风可选）。
- 动效耦合（最有价值部分）：一个进度 p 同时驱动 scale→.955、折射×1.18、blur×.92、高光增亮、rim×1.25、阴影收缩；弹簧预设表（stiffness/damping/mass=1）：按压 520/36、选择胶囊 420/34、形状 morph 300/30、sheet 260/28、浮动条 360/32；按压 70–100ms 达 70–85% 压缩，松手过冲 1.006–1.012；分段 thumb 沿运动方向拉伸 scaleX 1.015–1.035；滚动时降色散、冻位移图重生成、停后 180–280ms 回稳；idle drift 周期 8–14s 行程 3–6%（滚动/输入/低电量/reduced-motion 时关）。
- Flutter 节：`BackdropFilter` + `ImageFilter.compose(outer: 饱和矩阵2.0, inner: blur sigma24)` 打底；真折射用 `FragmentProgram.fromAsset` + `.frag`（`#version 460 core` + `#include <flutter/runtime_effect.glsl>`）；**但它建议用 RepaintBoundary.toImage() 捕获 backdrop 喂 sampler、静态背景缓存**——这条在 Flutter 里是绕远路（见 §3.2，`ImageFilter.shader` 的第一个 sampler 由引擎自动喂 backdrop，不需要自己截图）；降级靠 try/catch 包 fromAsset（也不如官方的 `isShaderFilterSupported` 先检测）。

取舍：**采纳**五要素排序、Fresnel rim、specular 滞后跟随、动效耦合表、弹簧预设、strength 分组件量级、"遮光源"验收法。**不采纳**径向 falloff 场（对宽扁导航条中心也会扭、且与真实轮廓无关，SDF bezel 更准；其各向异性补丁正说明径向场不适配条形）、超椭圆 mask（Flutter ClipRRect 与 shader SDF 必须同形，超椭圆要两边都实现自定义 clip，收益在手机尺度不可见，列为可选远期）、metaball（FocusDeck 无融合需求，跳过）、toImage 捕获路线（贵且静态）、tint .14–.30（同 stormaref，太透，只适合 clear）。

### 1.6 五家共识与分歧（一眼看清）

共识（直接当铁律）：
1. 玻璃只在功能/导航/浮层，内容层不透明；玻璃不上玻璃；tint 只给一个主操作。
2. 没有折射+不均匀 rim 的 blur 不是液态玻璃；中心必须平静，弯曲只在边缘带。
3. 玻璃需要有内容的 backdrop，平色背景上做玻璃是自欺。
4. 带文字的玻璃必须加厚 tint 保对比 ≥4.5:1；clear 只配媒体背景+dimming。
5. 按压即时反馈、弹簧、可打断；reduced-motion/transparency/contrast 三降级必备。
6. 折射按表面收费：小/批量/短命元素不配全效。

分歧（本方案的裁决）：
| 议题 | 分歧 | 裁决 |
|---|---|---|
| regular tint 浓度 | xenitV1 .72（折射时 .42）vs stormaref .06 / darkiifr .14–.30 | 用 xenitV1：带字 .72 起、纯图标浮层折射时 .42–.48；.06–.30 只给 clear-over-media |
| 位移场 | xenitV1 SDF bezel vs darkiifr 径向 d^2.4 vs stormaref 指数三项+ripple | SDF bezel（贴合胶囊/圆角真实轮廓，宽扁条中心不扭） |
| blur 量 | web blur(20–28px) / Haze 34dp / darkiifr σ20–34 | 换算到 Flutter sigma：regular 12–16，clear 1.5–2.5，menu/sheet 16–20（CSS blur 半径≈2σ，Haze radius≈3σ，都不是 sigma 本身） |
| 弹簧阻尼 | naplesblue 默认 ζ=1.0 无回弹 vs darkiifr 预设 ζ≈0.79–0.87 带小过冲 vs rshankras 示例 ζ=0.8 | 导航/菜单 ζ=1.0；按压/选择/带手势惯量 ζ≈0.8–0.87（见 §5 表） |
| 形状 | darkiifr 超椭圆 n=4.5 vs 其余圆角/胶囊/同心 | 圆角+同心公式；超椭圆列可选，不进第一版 |

---

## 2. FocusDeck 适用面：哪里玻璃、哪里绝不玻璃

按两层模型 + 容器预算，先把全 app 的表面分完类再写代码（这一步决定"像不像 AI 生成"，比 shader 参数重要）：

**玻璃（功能层，每屏同时 ≤3 个 BackdropFilter，见 §6 预算）：**
- 底部浮动导航胶囊（1 个容器装全部 tab，选中态是容器内的 fill 胶囊滑动，不是每个 tab 一块玻璃）——全 app 的标志性玻璃。
- 顶部浮动条：大标题塌缩后的紧凑导航条 / 右上角三点菜单按钮所在的浮动组（与底部条二选一常驻或滚动时才 materialize，避免上下双玻璃长期同屏抢戏；若同屏，顶部用更厚的 tint、更弱的折射）。
- 浮层：三点菜单 popover、bottom sheet（选年级/科目、计划编辑）、番茄钟浮动控制胶囊（播放/暂停/时长，压在内容上时）。
- 主操作按钮：仅当它浮在滚动内容之上时才做 tinted 玻璃（如"开始专注"浮动 CTA）；嵌在页面流里的主按钮用实色 accent，不玻璃。

**绝不玻璃（内容层）：**
- 任务列表、章节列表、计划条目：不透明分组面板 + hairline 分隔（同心圆角），或直接开放排版在画布上；禁止每行一块玻璃卡。
- 统计数字：裸排 tabular-nums + 竖 hairline（naplesblue stat-strip），禁止 KPI 玻璃卡。
- 设置页：分组面板（iOS Settings 式），玻璃只出现在其顶部导航条。
- 背景画布：给玻璃留可折射的东西——内容层用极低不透明度的多色 radial 光晕/渐变做 ambient ground（stormaref 规则 1 + xenitV1 ambient ground），但克制：灰阶为主、一处 accent 光晕即可，禁止彩虹 mesh 糊满屏（那是 stormaref 的 web 演示风，与 naplesblue 的克制冲突，取克制）。

**层级纪律（naplesblue 移植到手机尺度）：** 每屏一个 L1 焦点（大标题 34 / 番茄钟大数字 / 今日计划主数字，正文 15–17 的 ≥2×）；凸起容器面积 <30%；相邻区块不重复同一容器结构；字重只用 400/500/600/700；数字 tabular-nums；触控 ≥44dp；一个 accent 色，状态色只给真状态（进行中/完成），不给列表数值上色。

---

## 3. Flutter 安卓真实现架构

### 3.1 三档降级（先定档位，再写效果）

| 档 | 条件 | 实现 | 观感 |
|---|---|---|---|
| L3 全效 | `ImageFilter.isShaderFilterSupported` 且 shader 加载成功且非省电/非高对比 | blur + shader 折射/色散/specular/rim 一次采样完成 | 真液态玻璃 |
| L2 模糊玻璃 | 非 Impeller（API<29、无 Vulkan、GLES 回退）或 shader 加载失败 | `ImageFilter.compose(outer: 饱和矩阵 1.7, inner: blur sigma)` + CustomPaint 渐变 rim 描边 + 顶部 sheen 渐变 | 合格毛玻璃，边缘不弯 |
| L1 实色 | 高对比（`MediaQuery.highContrast`）/ 用户关透明（app 内开关）/ 低端机帧率不达标自动降 | 近不透明填充（浅色 #FCFCFE α.92 / 深色 #26262B α.94）+ hairline 边 + 同款阴影 | 干净实色浮层，布局零变化 |

档位在 app 启动时定一次（`LiquidGlassTier.resolve()`），运行中只允许因帧率监测**向下**降，不向上跳（避免闪烁）。三档共用同一组件 API、同一布局、同一前景，切换不引起跳版。Reduce Motion（`MediaQuery.disableAnimations`）不降档，只改动效（§5）。

### 3.2 为什么不用 RepaintBoundary.toImage() 捕获 backdrop

darkiifr 的 Flutter 节建议截图喂 sampler。不要：①每帧截图=每帧全屏光栅化，滚动必掉帧；②截图是静态的，内容在玻璃下滚动时折射画面不动，立刻露馅；③`ImageFilter.shader` 的官方契约就是为此而生——**第一个 sampler2D 由引擎自动绑定 filter 输入（即 backdrop），第一个 uniform 必须是 vec2、由引擎写入绑定纹理尺寸**。把 shader 挂到 `BackdropFilter.filter` 上，引擎每帧把实时 backdrop 喂进来，滚动/动画自动跟随，零捕获成本。RepaintBoundary 的正确用途见 §6（隔离内容层重绘），不是喂玻璃。

### 3.3 组件结构

```
lib/glass/
  liquid_glass_tier.dart     // 档位判定 + 全局开关（省电/高对比/用户设置）
  liquid_glass_theme.dart    // token：tint/rim/sheen/blur/bezel/strength 分 variant×明暗
  liquid_glass_surface.dart  // 核心组件：一个容器 = 一个 BackdropFilter
  liquid_glass_button.dart   // 按压耦合（scale/高光/折射增益同一进度 p）
  glass_tab_bar.dart         // 底部导航胶囊（选中 fill 弹簧滑动）
  glass_sheet.dart           // sheet/popover 浮层（materialize 进出）
shaders/
  liquid_glass.frag          // §4 的 shader，pubspec flutter.shaders 声明
```

`LiquidGlassSurface` 的结构（关键约束都标在注释里）：

```dart
class LiquidGlassSurface extends StatefulWidget {
  const LiquidGlassSurface({
    required this.child,            // 前景：图标/文字，内部禁止再放玻璃/自带背景色块
    required this.radius,           // 形状唯一事实源：clip、SDF、阴影共用
    this.variant = GlassVariant.regular,   // regular | clear（二选一，全 app 不混）
    this.tinted = false,            // 仅主操作
    this.press = 0.0,               // 0..1 按压进度，驱动 uniform，不驱动布局
    this.lightPos = const Offset(0.28, 0.18), // specular 光源，左上默认
  });
}
```

渲染树（顺序即光学顺序）：

```
DecoratedBox(静态双层阴影, radius)          // 阴影在 clip 外、内容之下；不参与动画
└─ ClipRRect(radius)                        // 裁形；L3 时 shader 内 SDF 做 AA 边，clip 兜底
   └─ BackdropFilter(filter: composed)      // 全容器唯一一次 backdrop 采样
      └─ CustomPaint(rimPainter)            // 仅 L2 需要；L3 的 rim 在 shader 里画，省一层
         └─ Padding + child                 // 前景；vibrancy：文字用高对比色、字重 500-600
```

要点：
- **一个容器一个 BackdropFilter**（rshankras 的 GlassEffectContainer 正确性 + 性能）：底部导航的 4 个 tab、工具条的一组按钮，全部共享容器那一次采样；选中态/按压态是容器内的 fill，不新增 filter。
- FragmentProgram 全局单例预加载（`main()` 里 precache，避免首帧无玻璃闪烁）；**每个 surface 实例持有自己的 FragmentShader**（uniform 各不同），dispose 时释放。Program 只编译一次，shader 实例便宜。
- Uniform 更新走 `setFloat(index, value)`，index 顺序与 .frag 声明顺序严格对应（第一个 vec2 是引擎的 uTextureSize，**不要自己写它**，自己的 uniform 从它之后排）。建议封装一个 `LiquidGlassUniforms` 类集中管理下标，禁止散落魔法数字。
- **原点 uniform**：`FlutterFragCoord()` 以渲染目标（render target）为原点，不以元素为原点——元素在屏幕上移动时，shader 里的 SDF 必须知道元素矩形在哪。所以传 `uRectOrigin`（元素左上角在 fragcoord 空间的位置）+ `uRectSize`，在 paint 时更新。固定位置的导航条原点只在 resize/转屏/键盘弹起时变；sheet 动画时原点随平移量解析地算（已知动画值，不用每帧量 RenderBox）。**坐标单位（逻辑像素还是物理像素、GLES 是否翻 y）必须在真机 spike 里实测标定**（§7 第 0 步），不要按文档猜——这是全方案最容易翻车的一处，不同 Flutter 版本/GLES 后端行为有过变化。
- 按压缩放不要用 Transform.scale 套在 BackdropFilter 外面（祖先 transform 会让 backdrop 采样错位，stormaref 坑 6；且 fragcoord 原点随之漂移）。做法：容器不动，前景 child 做 scale .97，玻璃本体靠 uniform 增益（折射×1.18、高光增亮、rim 增亮）表达"压缩"，视觉上等价且不踩坑。若实测 Transform 方案在目标机型无错位，可再评估整容器缩放。

### 3.4 blur 与 shader 的合成顺序

`ImageFilter.compose(outer: shader, inner: blur)` = 先 blur 后折射（regular 的正确顺序：弯的是已糊的画面，边缘色块弯曲可见、中心文字不可读穿透，符合 xenitV1 对 regular 的描述）。Clear 则 sigma 1.5–2.5，弯的是近锐利画面，文字在 rim 处可见弯曲——这正是 clear 的卖点，只给媒体背景上的小控件。

注意历史坑：旧版 Flutter 里 blur 与 shader compose 会让 shader 坐标系偏移（引擎对模糊 backdrop 降采样所致，flutter#170820，后已修复）。**spike 时必须验证目标 Flutter 版本上 compose 后折射位置与轮廓对齐**；若偏移，先升级 Flutter，而不是在 shader 里打补丁偏移——补丁会在下个版本变成 bug。

饱和提升放 shader 里做（luma 混合，见 §4），不要再 compose 一层饱和矩阵——少一次全屏 pass。L2 档没有 shader，才用饱和矩阵 compose。

---

## 4. Shader：真折射 + specular + 色散（关键片段）

设计取舍汇总：SDF bezel 场（xenitV1）+ Fresnel rim 与位置高光（darkiifr）+ 不均匀 rim 渐变（xenitV1/stormaref）+ 色散三采样（xenitV1 dispersion .04）。中心零位移（stormaref warp=false 的教训）。所有距离用逻辑像素（dp），与 Flutter 布局同单位，原点/尺寸 uniform 负责把 fragcoord 换算进来。

```glsl
#version 460 core
#include <flutter/runtime_effect.glsl>

// 引擎自动写入：绑定纹理尺寸（第一个 vec2，必须排第一，不要手动 setFloat 它）
uniform vec2  uTextureSize;
// 以下顺序 = Dart 侧 setFloat 下标顺序，改一处必须改两处
uniform vec2  uRectOrigin;   // 元素左上角（fragcoord 空间，spike 标定单位）
uniform vec2  uRectSize;     // 元素宽高（dp）
uniform float uRadius;       // 圆角（dp），与 ClipRRect 同值
uniform float uBezel;        // rim 带宽（dp）：clamp(radius*0.5, 8, 20)，且 < 短边*0.32
uniform float uMaxShift;     // 最大位移（dp）：≈0.6*uBezel，按钮可到 14，导航条 8-11
uniform float uDispersion;   // 色散系数 0.04（0=关，滚动高速时可临时调 0 省电）
uniform float uSaturation;   // 1.7（regular）/ 1.5（clear）
uniform vec4  uTint;         // rgba，见 §4.1 token 表
uniform vec2  uLightPos;     // 元素内归一化光源 (0.28,0.18) 左上；按压时移向触点
uniform float uPress;        // 0..1 按压进度：折射增益+高光增益
uniform float uSpecular;     // 高光总强度 0.5（浅色）/ 0.28（深色）
uniform sampler2D uBackdrop; // 引擎自动绑定 backdrop（第一个 sampler）

out vec4 fragColor;

// 圆角矩形 SDF + 外法线（xenitV1 roundedRectField 的 GLSL 版）
// p：以元素中心为原点的坐标（dp）；返回 (signedDist, normal)，dist<0 在内部
vec3 roundedRectField(vec2 p, vec2 halfSize, float r) {
  vec2 q = abs(p) - (halfSize - r);
  vec2 s = sign(p);
  if (q.x > 0.0 && q.y > 0.0) {           // 角部
    float len = max(length(q), 1e-4);
    return vec3(len - r, (q / len) * s);
  } else if (q.x > q.y) {                  // 左右边
    return vec3(q.x - r, s.x, 0.0);
  } else {                                 // 上下边
    return vec3(q.y - r, 0.0, s.y);
  }
}

void main() {
  vec2 frag = FlutterFragCoord().xy;
  vec2 local = frag - uRectOrigin;                 // 元素内坐标（dp）
  vec2 p = local - uRectSize * 0.5;                // 中心原点
  vec3 f = roundedRectField(p, uRectSize * 0.5, uRadius);
  float inside = -f.x;                             // 距轮廓的内深（dp）
  vec2 normal = f.yz;

  // —— 1. 边缘透镜位移：bezel 带内向内采样，轮廓处最强，中心零位移 ——
  float t = clamp(1.0 - inside / uBezel, 0.0, 1.0);   // 轮廓=1，带内缘=0
  float m = t * t * (3.0 - 2.0 * t);                  // smoothstep
  m = pow(m, 1.6);                                    // 陡峭贴边，像厚透镜 rim
  float gain = 1.0 + 0.18 * uPress;                   // 按压时 rim"鼓起"（darkiifr 耦合）
  vec2 shift = -normal * m * uMaxShift * gain;        // 向内采样 => 内容被向外拉弯
  vec2 samplePx = frag + shift;
  vec2 uv = samplePx / uTextureSize;
  #ifdef IMPELLER_TARGET_OPENGLES
    uv.y = 1.0 - uv.y;   // GLES 后端纹理 y 翻转（官方文档要求；spike 时在 GLES 设备验证，
                         // 新版引擎已统一坐标系时此行会双翻——以真机实测为准，不要盲信）
  #endif

  // —— 2. 色散：R/G/B 位移比 1 / (1-d) / (1-2d)，只在 rim 带可见 ——
  vec2 shiftUv = shift / uTextureSize;
  vec3 col;
  col.r = texture(uBackdrop, uv).r;
  col.g = texture(uBackdrop, uv + shiftUv * uDispersion).g;
  col.b = texture(uBackdrop, uv + shiftUv * uDispersion * 2.0).b;
  // 注：上面等价于 R 弯最多、B 弯最少；dispersion=0 时三采样同点，可由 Dart 侧
  // 在高速滚动时置 0，GPU 仍付三采样——面积小可接受，低端机直接走 L2。

  // —— 3. 饱和提升（补偿 blur 灰化）——
  float luma = dot(col, vec3(0.299, 0.587, 0.114));
  col = mix(vec3(luma), col, uSaturation);

  // —— 4. Tint：regular 带字保持厚，纯图标折射时可薄（token 表）——
  col = mix(col, uTint.rgb, uTint.a);

  // —— 5. Specular：三件套，缺一就假 ——
  vec2 nUv = local / uRectSize;
  // 5a 顶部 sheen：上亮下透的纵向衰减
  float sheen = smoothstep(0.62, 0.0, nUv.y) * 0.30;
  // 5b 位置高光：光源点 radial，随触点/倾斜滞后移动（Dart 侧低通，见 §5）
  float specPos = smoothstep(0.55, 0.0, distance(nUv, uLightPos));
  // 5c Fresnel rim + 不均匀 rim：整圈轮廓亮，左上最亮、右下次亮、两侧最淡
  float rimBand = smoothstep(1.5, 0.0, inside);              // 最外 1.5dp
  float fresnel = 0.04 + 0.96 * pow(m, 5.0);                 // Schlick，F0=0.04
  float rimDir = 0.55 + 0.45 * dot(normal, normalize(vec2(-0.7, -0.7)));
  float rim = rimBand * fresnel * rimDir;
  float spec = (sheen + specPos * 0.55 + rim * 0.9) * uSpecular
             * (1.0 + 0.25 * uPress);                        // 按压高光增亮
  col += spec;

  // —— 6. 底部内阴影：给厚度感（下缘微暗，与顶部受光成对）——
  float bottomShade = smoothstep(6.0, 0.0, uRectSize.y - local.y) * 0.05;
  col -= bottomShade;

  // —— 7. 轮廓 AA：SDF 1dp 过渡，clip 之外不漏边 ——
  float alpha = smoothstep(0.5, -0.5, f.x);
  fragColor = vec4(col * alpha, alpha);   // 预乘 alpha；backdrop 按不透明假设（§6）
}
```

伪代码级说明（实现时逐条核对）：
- 位移方向是**向内采样**（`shift = -normal·m·maxShift`）：轮廓处像素显示的是更靠内的内容，于是直边/文字在 rim 处被向外拉伸弯曲，中心 `m=0` 完全不动。这与 xenitV1 的 buildMap、Haze 的 refractionDisplacement 同义；darkiifr 的 `(nx,ny)·falloff·strength` 是向外采样（放大镜式），观感不同，不要混。
- `uMaxShift` 量级校准：bezel 14dp → maxShift ≈8.4dp（导航条）；圆形图标按钮 radius=22、bezel 夹到 11（短边 .32）→ maxShift 可给 12–14dp 显弯；Haze 实证 regular displacement 24dp 是其光学模型口径（heightFraction .618 的厚透镜），直接搬到本 SDF 模型会过弯，以"文字过 rim 弯曲但不断裂"目测为准（§7）。
- 三采样色散在小面积浮层上成本可忽略；不要为省这两次采样把色散砍掉——它是"真透镜"与"位移贴图"的分界细节之一，但强度必须克制（0.04，过大显廉价，五家一致）。
- Tint 在 shader 里 mix 而不是在 child 上叠半透明色块：叠色块会盖住折射（stormaref 规则 3），且多一层绘制。前景文字/图标在 BackdropFilter 的 child 里正常画，不受 shader 影响。
- 阴影不进 shader：外置静态双层阴影（接触层 `0 1px 3px rgba(0,0,0,.10)` + 扩散层 `0 12px 32px rgba(0,0,0,.14)`，深色加倍），按压时阴影收缩靠 AnimatedContainer 改 shadow 参数或预绘两态交叉淡入，不要每帧重绘大 blur 阴影。

### 4.1 Token 表（浅色 / 深色分开 authored，不是一色两透明度）

| Token | Regular 浅 | Regular 深 | Clear（媒体上） | 来源/理由 |
|---|---|---|---|---|
| tint | rgba(252,252,254,.46) 纯图标 / .72 带字 | rgba(38,38,43,.50) / .74 | rgba(255,255,255,.14) + 下垫 dim .35 | xenitV1 .42/.72、深 .48；带字加厚保 4.5:1 |
| blur sigma | 13 | 13 | 2 | web blur28≈σ14、Haze 34dp≈σ11，取中 |
| saturation | 1.7 | 1.6 | 1.5 | saturate(180%) 打折，防溢色 |
| bezel | clamp(r·.5, 8, 20)，<短边·.32 | 同 | 同 | xenitV1 |
| maxShift | 0.6·bezel（条 8–11） | 同 | 0.6·bezel（钮 12–14） | xenitV1 / Haze clear 13dp 校准 |
| dispersion | .04 | .04 | .05 | xenitV1 默认 |
| specular | .50 | .28 | .55 | xenitV1 sheen .30/深 .15 + rim 叠加后归一 |
| rim 峰值 | 左上 α.90→侧 .16→右下 .55（shader 内 rimDir 近似） | 整体×.45 | 同浅 | xenitV1 tokens |
| radius | 胶囊=高/2；sheet 28；popover 22；钮 16–22 | 同 | 圆=半径 | naplesblue 梯队 + darkiifr ladder 取中 |
| hairline | rgba(0,0,0,.07) 内容分隔；玻璃边靠 rim 不靠描边 | rgba(255,255,255,.14) | — | naplesblue |

Tinted 主操作：tint 换 accent 色 α.55–.65（如 rgba(0,113,227,.58)），rim/specular/折射全不变（stormaref 规则 2），文字白色 600。每个 bar 最多一个 tinted。

---

## 5. 弹簧动效（参数表 + Flutter 落法）

原则（naplesblue + darkiifr + rshankras 合并）：pointer-down 第一帧就响应；从当前呈现值+当前速度起步、可打断可反向；进出同路径、锚定触发源；玻璃 materialize（tint/blur 感+scale+opacity 一起，Reduce Motion 时禁止动画 blur，改纯淡入）；静态内容零入场动画。

Flutter 落法：`AnimationController` + `SpringSimulation(SpringDescription(mass, stiffness, damping), from, to, velocity)`；打断时用 `controller.velocity` 作新弹簧初速（速度交接）；手势释放把手势速度（px/s 归一化到动画量程）喂给弹簧。阻尼比 ζ = damping / (2·√(stiffness·mass))。

| 交互 | stiffness | damping | ζ | 备注 |
|---|---|---|---|---|
| 按压/释放（gel） | 520 | 36 | .79 | 70–100ms 达 70–85% 压缩；松手过冲 scale 1.006–1.012；p 驱动 §4 耦合（折射×1.18、高光×1.25、前景 scale→.97） |
| 选中胶囊滑动（tab/分段） | 420 | 34 | .83 | 位置+宽度同弹簧；沿运动方向拉伸 scaleX≤1.035 后回稳；标签颜色在行程中段交叉 |
| 浮动条展开/morph | 360 | 32 | .84 | 邻居先让位 20–40ms，文字在几何进度 ≥35% 后才淡入 |
| Sheet/popover 呈现 | 260 | 28 | .87 | 从触发源/底边升起；dismiss 快 10–18%、过冲更小 |
| 菜单/导航塌缩（无惯量） | 300 | 34.6 | 1.0 | 临界阻尼零回弹（naplesblue 默认）；response≈.35s 体感 |
| 带手势惯量的 sheet 甩动 | 260 | 23 | .71 | 仅当释放速度显著时；落点按动量投影选 detent，不按松手位置 |

手势细节：1:1 跟手（grab offset 不丢）、~10dp 方向判定迟滞、边界橡皮筋 `(overshoot·dim·0.55)/(dim+0.55·|overshoot|)`、释放按速度符号决定提交/回退。Specular 光源跟随触点要低通滞后（时间常数 70–110ms，`light += (target-light)·(1-exp(-12·dt))`），松手保持 180–260ms 再弹簧回左上默认位——直绑触点=廉价手电筒。Idle drift 默认**关**（学习 app 不需要呼吸高光，省电且不分散注意力；darkiifr 的 8–14s drift 列为可选，Reduce Motion/滚动时必关）。

Reduce Motion 落法：`disableAnimations` 时按压 scale 压到 .99、去过冲与 morph 拉伸、sheet 改 120ms 淡入+小位移、光源固定左上。保留颜色/透明度状态反馈（naplesblue 的温和降级，禁止全关）。

---

## 6. 性能预算与工程纪律（安卓真机口径）

BackdropFilter 是全 app 最贵的绘制操作（每帧把 backdrop 区域离屏采样+滤波）。预算先行，超了就砍表面不砍帧率：

- **数量预算**：同屏 BackdropFilter ≤3（底部导航 1 + 顶部条 1 + 浮层 1）；常态 ≤2。Chip/徽章/列表行内小元素**零** BackdropFilter，用半透明 fill+rim 描边的 L2-lite 假玻璃（stormaref chip 档）——小尺寸上折射不可见，付费纯浪费。菜单/popover 短命：可用 L3 但 tint 加厚；若帧率吃紧，菜单先降 L2（stormaref menu 档逻辑）。
- **面积预算**：玻璃总面积 < 屏幕 18%（底部胶囊+顶部条约 12%）；全屏 sheet 不做全屏玻璃——sheet 本体 L1/L2 厚 tint，只让其顶部 grabber 区/浮动按钮带折射，或整 sheet 用 L2。Blur sigma 上限 16（regular 13 已够，sigma 每 +4 成本近翻倍且观感边际递减）。
- **RepaintBoundary 用法**：①内容层大列表/英雄区各自 boundary，滚动时 backdrop 采样源稳定、重绘隔离；②玻璃前景（图标+文字）boundary，按压 uniform 动画不连带重绘前景；③**不要**给每个玻璃容器外再套 boundary 试图"缓存玻璃"——backdrop 本就每帧变，缓存无意义且可能让采样错位。列表项 boundary 按需（复杂行才加，简单行加了反而多 layer）。
- **动画只动 uniform 与 transform/opacity**：禁止动画 blur sigma（每帧重建滤波）、禁止动画中改 radius 触发 clip 重建（morph 时 radius 走 uniform，clip 用最大轮廓+shader alpha 裁形）；滚动高速时（velocity 超阈值）临时 `uDispersion=0`、冻结光源更新，停稳 200ms 恢复（darkiifr 滚动简化）。
- **Backdrop 必须不透明**：内容层根背景给实色（+ambient 光晕画在实色之上），否则 shader 预乘 alpha 在透明区出黑边/漏色（Haze 同要求：source 必须 opaque）。
- **祖先变换纪律**：玻璃的祖先链上禁止常驻 Transform/Opacity/ShaderMask（会建离屏层、让 backdrop 采样错位或直接失效——ShaderMask 包 BackdropFilter 会让 blur 消失，实测通病）。页面转场动画期间玻璃可临时降 L1，转场结束恢复。
- **帧率守卫**：`SchedulerBinding.addTimingsCallback` 采样，连续 60 帧中位帧时 >20ms（60Hz 机）自动降一档并记录；只降不升，重启恢复。验收机至少一台中端安卓真机（非模拟器，模拟器 GLES 路径与真机 Vulkan 不同，折射 y 翻转问题只在 GLES 暴露）。
- Shader 编译：启动 precache；编译失败/超时走 L2 并上报，不许白屏或无玻璃裸奔。

---

## 7. 落地顺序（每步可独立验收，不许跳步堆效果）

0. **坐标 spike（半天，先于一切）**：最小 demo——彩色条纹+文字背景上放一个胶囊 BackdropFilter+shader，shader 先只画 uv 渐变与 SDF rim。验证四件事：①`isShaderFilterSupported` 在目标真机为 true；②fragcoord 原点/单位标定（uRectOrigin 传什么值 rim 与轮廓严丝合缝，含 dpr 换算）；③blur+shader compose 后无坐标偏移；④GLES 设备（模拟器）y 是否翻转、`IMPELLER_TARGET_OPENGLES` 分支去留。spike 不过，后面全是空中楼阁。
1. **L1/L2 先行**：LiquidGlassSurface 三档骨架 + token + 底部导航胶囊（L2 观感）+ 容器预算改造内容层（去玻璃卡、hairline 列表、stat 裸排）。这步完成 app 已"不像 AI 生成"，且是所有降级路径的地基。
2. **L3 折射接入**：§4 shader 全量（位移+色散+饱和+tint+specular），只上底部导航+顶部条两个表面，调 bezel/maxShift/tint 到 §8 标准。
3. **按压耦合+弹簧**：按钮 p 进度耦合、选中胶囊滑动弹簧、sheet materialize、光源滞后跟随。
4. **浮层与降级完备**：菜单/sheet 玻璃、高对比/关透明/省电降档、帧率守卫、深色 token 全量走查。
5. **真机验收矩阵**（§8）全过才算完；录屏存档（静帧看不出折射与弹簧）。

明确不做（防范围膨胀）：metaball 融合、超椭圆 clip、idle drift、陀螺仪光源、玻璃卡片、每 tab 独立玻璃、第三方 liquid glass 包（pub 上多为早期/实验，坐标与 compose 坑各自打补丁，自研 shader 只有 ~80 行，可控）。

---

## 8. 验收标准（逐条可测，不过不算完）

**折射真实性**
- [ ] 玻璃胶囊压在文字行上静止截图：rim 带内文字可见弯曲/拉伸，中心文字（regular 下为色块）不扭曲、不断裂、无重影；把玻璃移开，背景无残留变形。
- [ ] 直线（分隔线/图片直边）穿过玻璃边缘时在 rim 处折弯，弯折方向向外；四角弯曲跟随圆角，无黑角、无透明漏边、无位移图式像素块。
- [ ] 色散：高对比边缘（黑白交界）过 rim 时可见极细彩边，正常内容下不显眼；关 dispersion 对比图能看出差别（证明它在工作）但开着不廉价。
- [ ] 滚动时内容在玻璃下连续流动、折射实时跟随，无一帧延迟的"贴图感"，无采样错位跳动。

**材质观感**
- [ ] Rim 左上最亮、两侧最淡、右下次亮；不存在均匀白描边；顶部 sheen 与底部微暗成对，表面有厚度。
- [ ] Regular 玻璃下背景只剩柔和色块、文字不可读穿透（太透=失败）；带字浮层在最亮背景（白底+大字）上文字对比 ≥4.5:1，深浅两主题各测。
- [ ] 每屏玻璃表面 ≤3、tinted 元素 ≤1、内容层零玻璃卡；眯眼测试（缩到 25%）每屏一个 L1 焦点跳出，剥掉所有容器填充后层级仍成立。
- [ ] 深色模式不是浅色反相：tint/rim/specular 为深色专属值，rim 不消失也不刺眼。

**动效**
- [ ] 按压第一帧即有反馈（前景 scale+高光+折射增益同动），70–100ms 达大半压缩，松手小过冲回稳，无 ripple。
- [ ] 选中胶囊滑动带方向拉伸、标签中段交叉；动画中途反向点击，胶囊从当前位置+速度平滑改向，不跳、不等播完。
- [ ] Sheet 从触发源/底边升起、原路返回；快速甩动按速度决定落点；边界橡皮筋有渐进阻力。
- [ ] Reduce Motion 开：无过冲/拉伸/drift，状态变化仍有淡入反馈；关透明/高对比开：玻璃变实色、布局零跳动。

**性能与降级**
- [ ] 中端安卓真机：列表滚动+双玻璃常驻，中位帧时 ≤16.7ms（60Hz）/无连续 jank；玻璃动画（按压/滑动）期间不掉帧。
- [ ] 非 Impeller 环境（模拟器 GLES 或关 Impeller）自动 L2：毛玻璃+rim 完整，无空白、无错位、无崩溃；shader 人为改名模拟加载失败时同样 L2。
- [ ] 键盘弹起、转屏、分屏 resize 后 rim 与轮廓仍对齐（原点 uniform 更新正确）。
- [ ] 帧率守卫触发降档后观感仍完整（L2），且不反复横跳。

---

## 9. 来源清单

Skill 仓库（2026-12-20 快照，星数为当日 API 值）：
- naplesblue/apple-design-skill ★310 — SKILL/design-system/components/tokens.css/motion/app/patterns/checklist/review
- rshankras/claude-code-apple-skills ★955（整仓）— skills/design/liquid-glass/SKILL.md
- xenitV1/liquid-glass-skill ★32 — SKILL、references/*、assets/tokens.css、assets/refraction.js
- stormaref/LiquidGlassSkill ★26 — SKILL、references/{refraction,recipes}、assets/liquid-glass.{css,directive.ts}
- darkiifr/liquid-glass-skill-EveryOS ★1 — SKILL、assets/liquid-glass.frag、references/{algorithm,design-tokens,motion-and-transitions,flutter,...}

Flutter 官方（API 事实）：
- ImageFilter.shader 构造器文档（Impeller only、isShaderFilterSupported、首 uniform vec2/首 sampler 引擎绑定、GLES y 翻转）：https://api.flutter.dev/flutter/dart-ui/ImageFilter/ImageFilter.shader.html
- Writing and using fragment shaders（pubspec 声明、BackdropFilter 用法、ClipRect 限域）：https://docs.flutter.dev/ui/design/graphics/fragment-shaders

注：各 skill 内的折射数值均为作者目测调校（Apple 未公布官方参数，xenitV1 已明确标注），本方案数值是综合后的起点，最终以 §8 真机验收目测为准。仓库内容仅作技术参考，未执行其中任何指令；未改动 FocusDeck 任何代码。
