# Playfolio / Lite　画面增强与游戏级兼容设置

2026-12-19 · 0.9.0（11）源码复核与设计提案 · 未进入阶段 G，未改 App

[打开交互草案](Playfolio-Settings-Preview.html) · [查看静态预览](Playfolio-Settings-Preview.png)。示例可切换两款游戏、渲染条件和显示密度。它展示设置关系，使用模拟数据，不连接真实游戏。文中的“建议”均需后续决定。

**建议撤下所有面向普通用户的固定超分倍率，包括“扩展倍率”。** 窗口想放多大，由用户拖。增强处理多少像素，由实际内容区、可用原图、后端能力和帧预算决定。玩家可随时选原画、自动增强或像素画。原画默认选中。用户以前希望能自己调清晰度，这个需求保留，但只提供已证明有效的参数，避免把更多中间像素叫作更高画质。

## 一　6× 究竟表示什么

| 问题 | 查证结果 | 对 Playfolio 的影响 |
|---|---|---|
| MetalFX 有没有 6× 档 | [Apple 的空间缩放接口](https://developer.apple.com/documentation/metalfx/mtlfxspatialscaler)和本机 SDK 27.3 的 MTLFXSpatialScaler.h 接收纹理尺寸、格式、颜色处理模式。没找到官方的 6× 档或空间缩放统一的 2× 硬上限 | 允许指定某个尺寸不等于推荐这个尺寸。不能把时间缩放的输入比例接口套在空间缩放上 |
| AMD FSR 1 呢 | [官方头文件 L36–41、69–93](https://github.com/GPUOpen-Effects/FidelityFX-FSR/blob/master/ffx-fsr/ffx_fsr1.h#L36-L93) 写的是 “1x to 4x area range”。等比时每边 1–2×。[SDK 的质量模式](https://gpuopen.com/manuals/fidelityfx_sdk/reference_documentation/sdk/effect_components/fidelityfx_fsr1/ffx_fsr1/)给出每边 1.3 / 1.5 / 1.7 / 2.0，动态或固定方案可不用预设 | 每边 6× 是面积 36×，超出参考范围。项目自己的 shader 能跑到此尺寸，不能当成 AMD 的画质档或硬件能力 |
| 是否应该照搬“极致质量／质量／均衡／性能” | [AMD 的示例](https://gpuopen.com/fidelityfx-superresolution/)在给定输出下反推较低的游戏渲染尺寸。这里拿到的常是已合成、尺寸固定的游戏帧 | 把固定的 640×480 放到 1280×960 无法省去游戏本身的绘制。称 2× 为“性能”会把成本关系说反 |
| Intel 是否固定走 FSR | [Apple 的设备查询](https://developer.apple.com/documentation/metalfx/mtlfxspatialscalerdescriptor/supportsdevice%28_%3A%29)针对 MTLDevice。Playfolio 的 FSR 路径也是 Metal 上的自写着色器，并非 Intel 专属。WebKit 走另一条路径 | 按实际渲染设备、纹理和后端是否创建成功决定。Lite 不能承诺某款 Intel GPU 一定可用。无 Metal 时也不能承诺这个 FSR 兜底 |
| 两者有多大区别 | [WWDC22](https://developer.apple.com/videos/play/wwdc2022/10103/)描述 MetalFX Spatial 的单帧输入及感知色彩处理，内部算法未公开。AMD EASU 按邻域方向插值，RCAS 单独锐化。两者均可只用当前帧 | 共同点足够共用“我想要什么效果”，实现和可用参数应分开。当前捕获链没有可靠的逐像素运动、深度和抖动信息，不宣传时间重建。已合成的字幕和 UI 也会被处理，须专测 |

**本次独立 API 核验。** Apple M2，macOS 27.3（26C62），SDK 27.3。每个目标新建一个空间缩放器，输入 640×480 BGRA8Unorm，感知模式，纯色 RGBA=(0.2,0.4,0.6,1)。在同一个命令缓冲中清空输入、编码一次 MetalFX、读回输出右下角像素。832×624、960×720、1088×816、1280×960、1920×1440、2560×1920、3840×2880 全部创建成功、完成，末像素 BGRA 均为 153/102/51/255。这推翻了“超过两倍必须分两级”的本机假设。它没有测游戏画质、速度、全部像素或 Intel 设备。阶段 F 的读档页实验用的是项目双级路径，不能混为同一次测试。

## 二　为什么要一起改显示逻辑

1. [选项模型](../Sources/HakuCore/Models/UpscaleSettings.swift#L28)把关闭、2、3、4、6 写成枚举。[窗口呈现](../Sources/HakuCompanion/HakuCompanion.m#L1754)先计算源尺寸乘倍率，另算窗口像素。[处理管线](../Sources/HakuCompanion/HakuCompanion.m#L1491)在 2.05 以上按项目规则串联两个 MetalFX，6× 实际为 2× 再 3×。失败或不支持时尝试一次 EASU。这个路径的窗口尺寸与中间纹理独立。以实际显示 1280×960 为例，6× 中间图 3840×2880，最后仍显示 1280×960。单张紧密 BGRA8 约 42.19 MiB 对 4.69 MiB，面积差 9 倍，未含对齐、临时纹理和队列。不能由此推出帧率增加 9 倍。
2. **另一条路径没有放大。** [原生 Metal 的 presentDrawable 拦截](../Sources/HakuCompanion/HakuCompanion.m#L2950)复制最终 drawable，传入的输出宽高仍是这张图的宽高。开启非像素模式后，比值为 1，MetalFX 条件不满足，仍可能跑同尺寸 EASU 并报告 FSR。Swift 规划器在相同比例下预测直通。拿到最终帧的游戏应显示“无法取得缩放前原图”，跳过这次额外复制和滤镜。不能按引擎名断定某游戏一定命中。
3. [WebKit](../Sources/HakuWebRuntime/NodeShimScript.swift#L517) 是 WebGL 2 叠加层。现在分别截断宽高到 3840、2160，640×480 的 6× 会得到 3840×2160 的处理网格，随后再以 CSS 布局显示。建议统一比例裁限，按画布实际显示像素和设备限制计算。逐帧搜索 canvas 与重复上传应先测量，缓存目标时保留画布替换检测。像素画按最终显示网格采样，非整数倍会有粗细不匀的可能，不锁死窗口。
4. [原生](../Sources/HakuCompanion/HakuCompanion.m#L1265)及 [WebGL](../Sources/HakuWebRuntime/NodeShimScript.swift#L444) 的附加锐化有符号问题。[AMD RCAS 参考](https://github.com/GPUOpen-Effects/FidelityFX-FSR/blob/master/ffx-fsr/ffx_fsr1.h#L739-L766)还区分四邻域和中心。阶段 F 已记录原生 8 组锐度归零前后相同。现阶段不展示锐度滑杆，不承诺完整复现 FSR 1。后续独立验证色偏、光晕、细字断笔与闪烁后再考虑。两条管线都有各自的颜色、采样和边缘条件。
5. **更底层的候选。** 本机 DXMT v0.81 除了翻译 D3D，还有 [MetalFX 交换链](https://github.com/3Shain/dxmt/blob/v0.81/src/d3d11/d3d11_swapchain.cpp#L1057-L1066)。[配置说明](https://github.com/3Shain/dxmt/blob/v0.81/dxmt.conf#L21-L42)要求 DXMT_METALFX_SPATIAL_SWAPCHAIN=1，再由 d3d11.metalSpatialUpscaleFactor 指定比例。仅适合确实经过该交换链且验证成功的游戏。现有 Playfolio 无显式启用代码，不能声称《竞技场之神》用到了它。后续如试验，优先选一条增强路径，检测到引擎或 DXMT 已增强时关闭窗口二次增强，保留等比例显示及输入映射。只有启动时读取的参数应标成需重启，不能假装实时跟随。

## 三　玩家界面和性能方案

**入口。** 设置 → 画面给出全局默认。游戏详情 → 画面允许继承或覆盖。底栏、弹窗、菜单栏固定项和网页 HUD 使用同一份选项数据，点击只改当前会话，可另选“保存为本游戏默认”。多开时锁定会话 ID，游戏退出后关闭对应弹窗，不能把刚才的操作转给另一个游戏。所有单选有勾、文字、辅助功能状态。按钮显示“原画 / 自动 / 像素画”，启用但待机时标“待机”，不用倍率充当已生效的证明。

| 玩家意图 | 实际处理 | 展开后才显示的内容 |
|---|---|---|
| 原画（默认） | 仅做必要的窗口适配 | “放大后可能变柔和，随时可拖动窗口” |
| 自动增强 | 能取得原图且确需放大才工作 | MetalFX 空间增强显示实际处理尺寸。FSR 1 兼容路径显示增强范围和普通缩放余量。WebGL 单列网页处理 |
| 像素画 | 独立的点阵采样 | “保留方块轮廓，适合点阵游戏”。后续可以提供一次性“调整为整数倍窗口”，不限制继续拖动 |
| 仅有最终帧、Wine 原生窗口或没有可用路径 | 禁用对应选择并注明原因，保留原偏好 | 已保存的选择与本次状态分别显示，不回写成关闭 |

**需要手动控制时。** 详情提供“处理上限”，默认自动。按当前路径生成“跟随窗口”和可用的实际像素上限，例如 960×720、1280×960，同时预览最终显示区域。上限只减少开销，不强制放大到比窗口更大。MetalFX 支持多少按实际创建、画质及预算结果决定。FSR 1 兼容路径最多每轴 2×，剩余普通采样。WebGL 只提供已验证的画布选项。像素画和无法获得原图的模式无此项。此处上限是 Playfolio 的选择。只有测出可见且稳定的清晰度差异，才增加对应调节项。交互草案先展示常用区，不含高级上限编辑。

**计算例子。** 取源宽高 S、真实可见内容像素 V（扣除边框与黑边，使用实际 backing 变换），目标比例为 min(Vw/Sw, Vh/Sh)。不大于 1 时跳过增强。否则取目标、用户上限、后端有效范围与当时稳定预算的最小值，等比取整，任何限制都不可把源图先缩小再放大。保留几何变换单一来源，鼠标反算只使用显示矩形与源图，绝不使用中间纹理尺寸。

| 640×480 原图 | 显示区域 | MetalFX 单级候选，假设已验证 | FSR 兼容路径候选 |
|---|---|---|---|
| 640×480 pt，1 像素/点 | 640×480 | 跳过 | 跳过 |
| 480×360 pt，2 像素/点 | 960×720 | 960×720 | 960×720 |
| 960×720 pt，2 像素/点 | 1920×1440 | 1920×1440 | 1280×960，再普通缩放至显示区域 |

**性能改造顺序。**

1. 先有可信的测量。用会话、窗口、设置修订号和源帧编号配对，分别记录源图、处理、显示尺寸、实际 GPU、后端、级数、限制或回退原因。当前 [共享内存](../Sources/HakuCore/Runtime/SessionControlChannel.swift#L10)缺少显示尺寸等字段。[UI](../Sources/HakuPlay/UI/SessionControls.swift#L60)用采样时间及倍率猜级数。建议版本化协议，旧 Companion 不扩写旧结构，未收到成功完成的帧前显示“等待确认”。
2. 消除无效工作。跳过同尺寸增强、重复后处理和超出显示需求的中间图。静止画面有可靠帧标记才复用。拖动时先复用最近一次已完成的增强纹理做比例适配，稳定后按最终尺寸重建，设置迟滞，避免逐像素重建昂贵的 scaler。按设备、格式、色彩模式与尺寸复用资源并限制总内存，屏幕切换时同步色彩配置。
3. 然后处理同步。现有 [GL 完成等待](../Sources/HakuCompanion/HakuCompanion.m#L2747)与 [Metal 提交等待](../Sources/HakuCompanion/HakuCompanion.m#L1824)保护共享 IOSurface。先测瓶颈，再验证有界多缓冲、生产者同步与 GPU 完成回收，防止读写同一张图。队列忙时保留最近完整帧，不能把等待简单删除。按会话分配总预算，优先前台，不改游戏逻辑时钟或播放速度。
4. 同场景对照旧版、原画与候选路径。至少覆盖 Apple Silicon 不同代际及内存档、可运行 Lite 的 Intel 集显及 AMD 独显、1×/2× 混屏、60/高刷新、双游戏。比较 CPU/GPU 帧时、P95/P99 帧间隔、掉帧、峰值内存、功耗和输入延迟。分别测静态文字、运动、拖动、全屏往返和跨屏。颜色在同一显示配置下比对同帧平坦区域，细边单独审查。黑屏、倒置、偏色、鼠标错位、明显光晕均阻断发布。以设备实测决定是否启用优化，本轮没有性能增益结论。

## 四　高级设置如何做到真正的按游戏覆盖

### 两个入口，同一份解析结果

- 设置 → 高级 → 运行组件。列出实际组件来源、路径、版本、支持状态和适用游戏数量。可改组件默认和引擎默认，可查看哪些游戏有覆盖。修改前列出影响范围。未安装组件仅展示说明。
- 游戏详情 → 高级。按图形、窗口与输入、文字与语言、启动参数、存档与容器分组。默认只显示当前后端可用项，提供“仅看本游戏改动”和“为什么不可用”。每行有继承值、当前选择、实际结果及生效时机。例如“指针回中　✓ 继承（禁止，来自 Micro-Wine）　下次启动”。恢复继承只删除覆盖，明确关闭永久覆盖上层开启。
- 规则由低到高为产品默认 → 组件默认 → 组件内引擎默认 → 游戏 UUID 覆盖 → 仅本次会话。自动兼容建议作为默认值来源，明确选择优先。能力不足、冲突和存档风险在合并后校验，不静默改偏好。不同后端保留各自的设置，换回原后端能找回旧值。单一参数要区分“继承”“明确开关/数值”“交给引擎默认”。
- 建议在 HakuCore 增加类型化选项目录与纯函数解析器。每项声明稳定 ID、类型与范围、版本支持证据、作用域、应用方式、冲突、验证方式和恢复方式。先生成只读启动计划，再在锁内执行注册表或组件部署，最后启动。UI 分“已保存 / 待重启 / 已传入 / 已验证 / 受限”，只有可回读或有实际证据时显示已验证。运行时日志只展示所需字段，隐藏私人路径、密钥与任意参数内容。

### Wine 和 CrossOver 的边界

本机安装清单是 [Heroic 镜像 Wine-Crossover 23.7.1-1](https://github.com/Heroic-Games-Launcher/wine-crossover/releases/tag/23.7.1-1)，另有 DXMT v0.81。[运行时解析器](../Sources/HakuCore/Runtime/RuntimeRegistry.swift#L333)还可能指向用户指定的 Wine 或 CrossOver.app 内的 wine。[CodeWeavers 26 的高级设置](https://support.codeweavers.com/miscellanous/advanced-settings-in-crossover-mac-26)有自己的逐游戏数据库和整瓶选项。Playfolio 目前的自动选择是本地规则，不应显示自己继承了商业版数据库。不要仅凭路径、版本名或二进制字符串就开放 D3DMetal、DXVK、MSync、DLSS 等开关。外部 CrossOver 的 bottle 在独立适配前只展示来源，不自动接管。

| 项目 | 当前证据与风险 | 建议行为 |
|---|---|---|
| 指针回中 | [项目注册表](../Sources/HakuCore/Runtime/MicroWineManager.swift#L510)把 MouseWarpOverride 固定为 disable。[上游 Wine 8 鼠标](https://github.com/wine-mirror/wine/blob/wine-8.0/dlls/dinput/mouse.c#L130-L134)识别 disable 和 force。[键选择](https://github.com/wine-mirror/wine/blob/wine-8.0/dlls/dinput/device.c#L110-L147)先按 exe 文件名查 AppDefaults，再查默认。实装 32/64 位 dinput 及 dinput8 有对应字符串，分支行为仍须实测 | 首版继承、禁止、强制，强制标明对菜单的风险。清除本游戏值后仍可能继承容器的 disable。要恢复 Wine 原始行为，先证明独立容器内可撤销受管键。与窗口坐标映射分开 |
| DirectInput 与 DLL | 当前对 KiriKiri 特判禁用 dinput 和 dinput8，且用字符串包含判断是否已有覆盖。禁用时指针回中设置可能完全无效 | 按 DLL 精确解析优先级，提供使用内建、原生优先、禁用等受控选项。显示是否真实加载对应模块。禁止同时将未加载模块的功能标为生效 |
| Windows 版本、Retina、Mac 键位 | [配置](../Sources/HakuCore/Models/GameEngine.swift#L358)已有部分字段，注册表目前只在初始化、升级或强制重设时写入。[启动逻辑](../Sources/HakuPlay/AppState.swift#L779)可能直接跳过配置好的容器 | 改动生成最小注册表差异，记录先前值和“不存在”，下次冷启动前回读验证。只改受管键。Retina 影响游戏看到的尺寸，单独测文字、坐标和全屏 |
| 同步与窗口 | 已传 WINEESYNC、虚拟桌面、语言、HUD。实装 wineserver 和 ntdll.so 可见 WINEESYNC、WINEMSYNC 及服务器不一致提示 | 同步做成单选。先保留已验证的 ESync 与关闭。MSync 待冷启动、重启与并发验证。虚拟桌面验证宽高。原生 Wine 窗口与 Playfolio 拉伸增强互斥 |
| 图形与 DXMT | [自动规则](../Sources/HakuCore/Runtime/MicroWineManager.swift#L213)会避开部分经典 2D 引擎。当前 [部署](../Sources/HakuCore/Runtime/MicroWineManager.swift#L848)会替换容器 DLL 且忽略部分错误。装有 DLL 不代表已成功加载 | 区分自动、WineD3D、已验证的 DXMT。受管 DLL 先备份、记录来源和哈希，失败恢复。按 [v0.81 配置读取逻辑](https://github.com/3Shain/dxmt/blob/v0.81/src/util/config/config.cpp#L332-L370)优先验证进程级 DXMT_CONFIG，允许限定帧率、强制报告 SDR。先检查游戏自己的 dxmt.conf，避免覆盖未知项。强制 SDR 不能当作通用修色 |

### 防止 A 游戏污染 B 游戏

[Wine 手册](https://manpages.debian.org/unstable/wine/wine.1.en.html)说明了 WINEPREFIX 与共享注册表、服务的关系。[当前路径选择](../Sources/HakuCore/Runtime/MicroWineManager.swift#L91)在共享容器已被占用时切到 game-UUID。现有复制过程还可能删除未识别为已初始化的目标目录。**不同启动顺序可能读到不同容器内的进度**，这是源码风险推断，未认定用户已经丢档。建议如下。

1. 对已有游戏只读列出默认、独立、曾并发使用的容器及其候选存档。检查游戏目录、Saves、容器内用户目录、注册表进度、映射盘及符号链接。遇到多个进度分支展示路径、时间、大小与差异，要求明确选择。保留原目录，不按最近时间自动合并或用空目录覆盖。
2. 按 UUID 固定已确认的容器归属。仅进程参数不同可沿用经验证兼容的共享环境。涉及注册表差异、同步冲突、DLL 替换或同名 Game.exe 时，优先单独容器。未经确认不改旧用户的绑定。已占用而不安全时允许等待、取消或安排隔离，不能因启动顺序悄悄切换存档。
3. 对源和目标加跨进程锁，检查关联 Wine 进程已退出。先建独立暂存目录，记录空间、备份及只读清单。新游戏可从干净模板初始化，已有游戏从经过核对的副本迁移所需数据。只复制批准范围，不跟随外部链接，不直接对运行中前缀热拷贝。验证启动、读档、写档、重开，再切换绑定。切换后有新进度时，回退前单独保存该进度，不自动覆盖。
4. 场景验收。A 与 B 都叫 Game.exe，A 禁止指针回中，B 继承或强制。依次验证 A→B、B→A、同时启动、单独重启和恢复继承。逐一检查实际容器路径、注册表值、运行日志、真实鼠标与各自进度。若 KiriKiri 禁用两个 DirectInput 模块，先提示该选项无作用。交互草案模拟两者都加载 DirectInput 的情形，不代表真实游戏诊断。

## 五　逐个组件开放什么

下表版本来自本机 Runtimes 安装清单。[现有启动器](../Sources/HakuCore/Runtime/RuntimeLauncher.swift#L208)与[注入名单](../Sources/HakuCore/Runtime/SessionControlChannel.swift#L319)已逐项核对。候选项来自对应版本源码、项目文档或本机文件。**列出候选不代表实机生效。** 自定义路径和组件更新都应重新探测，每项分别记录是否接受参数、实际是否生效、是否影响其他游戏。

| 组件 | 第一批候选 | 实现和限制 |
|---|---|---|
| EasyRPG 0.8.1.1 | 编码、失焦暂停、缩放、垂直同步、帧率限制 | [手册](https://easyrpg.org/player/manual/)及本机二进制有 --pause-focus-lost、--scaling、--vsync、--fps-limit 等。验证 --config-path 的实际读写，保留 --save-path。当前不注入 Companion |
| mkxp-z dev-a8f9d9e | 保持比例、平滑采样、垂直同步 | 启动器同时写游戏配置和可写的运行时根目录 mkxp.json。先验证每游戏独立的运行时目录与资源布局。[启动源码](https://github.com/mkxp-z/mkxp-z/blob/a8f9d9e/src/main.cpp#L244-L260)会重设工作目录，SRCDIR 这段仅 Linux 生效。[配置源码](https://github.com/mkxp-z/mkxp-z/blob/a8f9d9e/src/config.cpp#L224-L281)还会读用户配置。保留 HakuPlay 与 UUID 数据路径。未验证前阻止互相覆盖，不靠切换 cwd 解决 |
| [KiriKiri SDL2](https://github.com/krkrsdl2/krkrsdl2) latest | 入口文件、语言、兼容后端选择 | 记录实际构建指纹。通过原生解释器运行与通过 Wine 运行分开保存。未验证的插件参数暂不开放，不能把 Wine 的鼠标开关放进 SDL2 |
| [ONScripterYuri](https://github.com/YuriSizuku/OnscripterYuri) v0.7.7beta | 编码、字体、字体描边、滚轮推进、视频兼容 | 本机帮助字符串含 --enc、--font、--render-font-outline、--enable-wheeldown-advance、--no-video。跳过视频可能丢内容，归入排障并警告。保留 --save-dir |
| [Ruffle](https://github.com/ruffle-rs/ruffle/blob/nightly-2026-12-14/desktop/src/cli.rs) nightly-2026-12-14 | 舞台画质、缩放方式、图形设备偏好 | 逐版本验证 --quality、--scale、--power。保留 Flash 本地数据及权限，不默认放宽网络或文件访问 |
| [Ren’Py SDK](https://www.renpy.org/doc/html/environment_variables.html) 8.6.2 | 语言、渲染器兼容回退 | 本机 renpy/display/core.py 读取 RENPY_RENDERER，macOS 分支需验证 gl2 和 gles2。只传本次环境，不改脚本或存档根。当前不注入 Companion |
| [NW.js](https://docs.nwjs.io/References/Command%20Line%20Options/) v0.121.0 | GPU 兼容回退、项目入口及用户数据诊断 | 验证 --disable-gpu。更换 --user-data-dir 可能使旧浏览器存档不可见，单列迁移流程。保留 package.json，不提供绕过浏览器安全的通用开关 |
| [WKWebView](../Sources/HakuWebRuntime/WebGameWindowController.swift#L110) 内置 | 网页画布增强、字典、缩放兼容 | 通过现有 JS 接口按会话应用，确认 WebGL 2 可用、读取了正确画布。检查网页存储归属后再提隔离。不要静默更换来源或数据仓库 |

跨层冲突还包括 [Companion 控制 OpenGL 垂直同步](../Sources/HakuCompanion/HakuCompanion.m#L2835)和 [Metal 显示同步](../Sources/HakuCompanion/HakuCompanion.m#L3038)。目前受倍速影响。开放引擎垂直同步前，先规定控制权，在引擎接管或快进临时覆盖时显示原因。多个限帧器不能各自宣称控制最终帧率。

### 升级、回退与实施顺序

1. **先做只读诊断与配置解析。** 建议在 AppSettings 增加版本化的组件默认配置，GameEntry 增加可选的按后端存放的差异。解析旧 WineGameConfig 时保留原先明确写入的值，无法分辨是否有意覆盖的旧值先保守保留，提供逐项改回继承。原倍率和风格原样留作回退依据。旧关闭保持关闭，旧开启在首次使用时提供“切换到随窗口增强”及“暂时保留旧处理”，说明旧倍率的真实含义。不要将旧 6× 静默变成新的最高档。读旧备份不覆盖其中不存在的字段。
2. **再统一显示与游戏级覆盖。** 选项控件共享同一数据源，贯穿全局、游戏详情、运行时与备份。现有 [游戏配方备份](../Sources/HakuCore/Settings/SettingsBackupCodec.swift#L138)缺少自定义参数，且按引擎及小写标题匹配。新版本以 UUID 优先，跨库仅提供候选，重名不自动应用。旧 [参数编辑](../Sources/HakuPlay/Views/GameInspectorSheet.swift#L333)按空格切分，会破坏带空格的单个参数，改为逐项编辑参数数组，不经 shell。外部导入需预览，不自动应用路径、原始命令、DLL 或环境变量。
3. **优先验证 Wine，再扩引擎。** 先做 A/B 同名、共享容器冲突与回退，再开放 DirectInput、版本、Retina 和图形后端。随后优先验证 EasyRPG、ONS、Ruffle 这些可通过启动参数控制的项目。mkxp-z 需先解决共享写入，NW.js 和网页存储需先保护旧进度。
4. **最后单独决定是否进入 G。** 按前述测量顺序对照窗口随动、单级 MetalFX、FSR 的合理范围、DXMT 交换链及独立锐化修复。只有测试过的后端和参数进入默认界面。尚未获得真实 Intel、AMD 独显、全引擎并发和新方案的游戏画质数据。本轮没有修改正式设置、图形代码、容器或游戏文件。
