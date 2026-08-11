# FigBest — MATLAB 图表美化工具箱（Plot Style Studio）

> 一站式 MATLAB 绘图美化工具：图形化界面 + 命令行双模式，内置多套预设风格、配色方案与模板系统，支持论文级高清导出、局部放大插图、中英混排字体处理，让 MATLAB 图表一键达到期刊 / 学位论文排版水准。

---

## 目录

- [项目简介](#项目简介)
- [功能特性](#功能特性)
- [环境要求](#环境要求)
- [安装与目录结构](#安装与目录结构)
- [快速开始](#快速开始)
- [图形界面使用指南（GUI）](#图形界面使用指南gui)
  - [样式页（一键美化）](#样式页)
  - [调整页（精细调参）](#调整页)
  - [导出页（高清出图）](#导出页)
- [命令行调用](#命令行调用)
- [函数参考](#函数参考)
  - [核心美化引擎](#核心美化引擎-fb_apply)
  - [配色方案管理](#配色方案管理-fb_color)
  - [预设风格管理](#预设风格管理-fb_presets)
  - [字体管理](#字体管理-fb_font)
  - [图片导出](#图片导出-fb_export)
  - [局部放大](#局部放大-fb_inset)
  - [增强绘图函数](#增强绘图函数)
  - [公共工具](#公共工具-fb_util)
- [模板系统详解](#模板系统详解)
- [自定义扩展指南](#自定义扩展指南)
  - [新增预设风格](#新增预设风格)
  - [新增配色方案](#新增配色方案)
  - [新增用户模板](#新增用户模板)
  - [新增常用函数](#新增常用函数)
- [示例脚本](#示例脚本)
- [常见问题（FAQ）](#常见问题faq)
- [注意事项与已知问题](#注意事项与已知问题)
- [许可证](#许可证)

---

## 项目简介

FigBest 是一个基于 MATLAB 的图表美化工具箱，核心目标是把"论文投稿 / 学位论文 / 项目报告"中反复出现的图表美化工作自动化。它提供两种使用方式：

1. **图形界面（GUI）**：通过 `FigS` 启动"Plot Style Studio"面板，三个选项卡（样式 / 调整 / 导出）覆盖从一键套用风格到精细微调再到高清导出的完整流程。
2. **命令行（API）**：通过 `fb_*` 系列函数直接在脚本中调用，支持预设、配色、字体、导出、局部放大等全部能力，方便批量处理与二次开发。

整个工具箱采用**模板驱动**架构：预设风格、配色方案、用户模板、常用函数均以 `.m` 文件形式存放在 `templates/` 目录，修改模板文件即可扩展，无需改动主程序。

---

## 功能特性

- **图形化界面（GUI）**：`Plot Style Studio` 面板，三个选项卡，全部操作点按完成。
- **一键美化**：对已绘制的图窗应用内置预设风格（通用 / 细线简约 / 细线全框 / 粗线半框等）。
- **内置 4 套预设风格**、**19 套配色方案**、**3 个用户模板**、**2 个常用函数**。
- **全子图支持**：自动遍历 `subplot` / `tiledlayout` 中的所有子图，不遗漏任一坐标轴。
- **智能配色**：自动识别线图 / 柱状图 / 散点图等离散对象与 `imagesc` / `surf` / `contourf` 等依赖 colormap 的对象，对后者自动将配色插值为 256 级 colormap，colorbar 同步更新。
- **中英混排字体**：一个按钮自动处理中文（宋体）与英文（Times New Roman）混排标签，无需手动写 `\fontname{}`。
- **局部放大插图**：交互式框选、自动放大、指定区域放大三种模式，支持在原图中绘制放大区域框与连接线。
- **高清导出**：PNG / JPG / TIFF / BMP / PDF / EPS / SVG / EMF 八种格式，DPI 72–1200 可调，矢量格式自动使用 painters 渲染器。
- **撤销机制**：最多 6 步撤销，误操作可回退。
- **多线型 / 多标记自动轮换**：多条曲线自动分配不同线型、标记与颜色。
- **灵活扩展**：预设、配色、用户模板、常用函数全部为外部 `.m` 文件，可自由添加。

---

## 环境要求

- **MATLAB R2016b 及以上版本**（推荐 R2020a 或更高）。程序广泛使用图形对象句柄、`string` 类型、`tiledlayout` 兼容的坐标轴收集方式等特性。
- 支持 Windows / macOS / Linux 全平台。
- 无需任何第三方工具箱依赖，纯官方内置函数实现。

> 说明：导出功能优先使用 `print` 函数（MATLAB 全版本可用）；在代码中也为新版 `exportgraphics`（R2020a+）保留了自动回退逻辑，低版本也能正常出图。

---

## 安装与目录结构

### 安装（路径配置）

工具箱不强制安装，只需要把整个 `FigBest` 文件夹加入 MATLAB 搜索路径即可。有两种方式：

**方式一：临时添加（推荐用于先试用）**

```matlab
% 将下面路径改成你解压后的 FigBest 实际路径
addpath(genpath('C:\path\to\FigBest'));
```

**方式二：永久添加（推荐长期使用）**

在 MATLAB 中点击 `主页` → `设置路径` → `添加并包含子文件夹`，选择 `FigBest` 文件夹，保存即可。之后每次启动 MATLAB 都自动可用。

> 无论哪种方式，请**务必包含 `templates` 子文件夹**（使用 `genpath` 会自动包含）。主程序在运行时也会尝试自动定位 `templates` 目录并加入路径，但提前配好更稳妥。

### 验证安装

```matlab
% 在 MATLAB 命令窗口运行，若弹出 "Plot Style Studio" 窗口即安装成功
FigS
```

### 目录结构

```
FigBest/
│
├── FigS.m                  ★ 主程序（GUI 入口）。可加密为 FigS.p 后分发
├── Eexample.m              示例脚本（演示所有功能，见"示例脚本"章节）
│
├── fb_apply.m              核心美化引擎（figure / axes / data 三层设置）
├── fb_presets.m            预设风格引擎
├── fb_color.m              配色方案引擎
├── fb_font.m               字体管理
├── fb_export.m             高质量图片导出
├── fb_inset.m              局部放大插图
├── fb_util.m               公共工具（坐标轴收集、路径初始化等）
│
├── fb_line.m               增强折线图
├── fb_bar.m                增强柱状图
├── fb_boxplot.m            增强箱线图
├── fb_errorbar.m           增强误差棒图
├── fb_hist.m               增强直方图
├── fb_scatter.m            增强散点图
├── fb_stem.m               增强离散序列图
├── fb_surface.m            增强曲面图
│
└── templates/              ★ 模板文件夹（修改后重启或点击"刷新列表"生效）
    ├── preset_styles.m      预设风格定义
    ├── color_schemes.m      配色方案定义
    ├── user_styles.m        用户自定义模板
    ├── common_functions.m   常用函数定义
    ├── dissertation.m       大论文自适应多图字号回调
    └── 使用说明.txt          模板系统使用说明
```

---

## 快速开始

### 1. 启动 GUI

```matlab
FigS
```

弹出 `Plot Style Studio` 面板后，保持其打开，先正常绘制你的数据图，然后在面板中点按钮即可实时美化。

### 2. 最简单的一键美化

```matlab
% 画一张普通的图
figure;
plot(1:20, rand(1,20), '-o', 1:20, rand(1,20), '-s');
legend('数据A', '数据B');

% 一键套用"通用模板"预设
FigS('apply');

% 或指定应用某个预设
FigS('preset', 'academic');
```

### 3. 一条命令出图

```matlab
figure;
plot(1:10);
% 直接导出 600 DPI 的高清 PNG 到桌面
FigS('export');
```

### 4. 更完整的脚本式体验

```matlab
addpath(genpath('C:\path\to\FigBest'));

%% 增强绘图函数
figure;
x = linspace(0, 2*pi, 100);
fb_line(x, sin(x), 'DisplayName', 'sin(x)');
fb_line(x, cos(x), 'DisplayName', 'cos(x)');
legend;

%% 应用预设 + 配色 + 字体
FigS('preset', 'ieee');      % 应用 IEEE 风格预设
fb_color('apply', 'default'); % 应用默认配色
fb_font('apply', 'Times New Roman', 11, 12, 'normal', 'normal');

%% 添加局部放大插图
fb_inset('auto');            % 自动在右上方添加放大区域

%% 高清导出
fb_export('format', 'png', 'dpi', 600, 'filename', 'my_figure', 'path', pwd);
```

---

## 图形界面使用指南（GUI）

GUI 主面板由 **样式**、**调整**、**导出** 三个选项卡组成，界面语言为中文，所有按钮均支持鼠标直接操作。

> **多图窗行为**：GUI 会智能识别"普通绘图图窗"（自动排除 GUI 自身窗口）。每次操作后，目标图窗会自动被带到最前面。如果你打开了多个数据图，所有操作会**同时作用于所有普通图窗**；部分操作（如局部放大）会要求你先选择目标图窗。

### 样式页

样式页是"一键美化"的核心页面，从上到下分为：

#### 快速操作（顶部按钮）

| 按钮 | 功能 |
| --- | --- |
| **应用预设** | 将左侧"预设风格"列表当前选中的预设，应用到所有图窗 |
| **应用模板** | 将右上"用户模板"列表当前选中的模板，应用到所有图窗 |
| **配色: 启用 / 停用** | 切换配色方案的启用状态。启用时选中配色立即生效；停用后保持默认颜色 |

#### 预设风格（左上列表）

内置 4 套预设，数据来自 `templates/preset_styles.m`：

| 名称（key） | 中文名 | 特点 |
| --- | --- | --- |
| `default` | 通用模板 | 白底、带网格、Times New Roman、18pt，适合大多数场景 |
| `academic` | 细线简约 | 细线、无网格、全白底，学术极简风格 |
| `ieee` | 细线全框 | 细线、全边框、带网格，适合 IEEE 双栏排版 |
| `minimal` | 粗线半框 | 粗线、无框无网格、Helvetica 加粗，极简风格 |

选中预设后，下方"颜色模板"区域会同步显示该预设关联的配色预览。

#### 用户模板（右上列表）

自定义模板，数据来自 `templates/user_styles.m`，默认包含：

| 名称（key） | 中文名 | 功能 |
| --- | --- | --- |
| `my_style_1` | Line_虚线 | 多条曲线自动轮换虚线线型 `-- : -.` |
| `my_style_2` | Line_标记 | 多条曲线自动轮换标记 `o s ^ d v ...` |
| `my_style_3` | 大论文_自适应多图 | 学位论文模板，根据子图数量自动缩放字号（详见 [模板系统详解](#模板系统详解)） |

用户模板可包含 `callback` 字段，实现更复杂的自定义逻辑（如 `dissertation.m`）。

#### 颜色模板（左下列表 + 预览色块）

内置 19 套配色，数据来自 `templates/color_schemes.m`（完整清单见 [配色方案列表](#配色方案列表)）。选中即应用；勾选"配色: 启用"时立即生效。面板底部的 5×2 色块实时预览当前配色的前 10 种颜色。

#### 常用函数（右下列表 + 按钮）

数据来自 `templates/common_functions.m`，默认包含：

| 名称 | 功能 |
| --- | --- |
| **GradientColor 临时渐变色** | 输入 2 个或多个颜色节点（支持 `#RRGGBB` 或 RGB 矩阵），生成渐变配色并应用，可适配线图、柱图、散点、曲面、云图等 |
| **LegendTrans 图例顺序** | 输入新的图例顺序（如 `[2 1 3]`），调整当前图窗图例条目顺序 |

- **双击**列表项：直接运行该函数；
- **单击**列表项：仅选中（预览）；
- **运行选中**按钮：运行当前选中的函数；
- **刷新列表**按钮：**修改 `templates/*.m` 后点击此按钮**，无需重启即可加载新配置。

### 调整页

调整页用于对图窗进行精细参数调节，分为五个功能区：

#### 视图 / 画布

| 按钮 | 功能 |
| --- | --- |
| XY / XZ / YZ | 切换到对应二维视图方向 |
| 3D | 标准三维视图 |
| 透视 | 开启透视投影（`camproj('perspective')`） |
| 比例 | 弹窗自定义画布宽高（单位：厘米），自动同步 Paper 尺寸 |
| 3:2 | 一键设为 20cm × 13.34cm 的 3:2 比例画布 |

#### 默认标签

四个输入框（X轴标签 / Y轴标签 / Z轴标签 / 图标题），带灰色占位提示文字。在输入框中填写内容后点击 **应用标签**，即可批量写入所有子图的标签；输入框留空则对应标签不会被修改。

#### 标签 / 字体 / 解析器

| 按钮 | 功能 |
| --- | --- |
| 应用标签 | 将上方"默认标签"输入框的内容写入所有子图 |
| 修正刻度 | 恢复刻度标签为自动模式 |
| TeX / LaTeX | 将所有文字（刻度、标题、标签、图例、色条）的解释器切换为 tex / latex |
| 中英字体 | **自动处理中英混排**：中文段用宋体（SimSun），英文段用 Times New Roman；再次点击可清除已写入的 `\fontname{}` 指令 |
| 全局字体 | 弹窗列出系统所有字体，选择后应用到全部图窗 |
| 全局字号 | 弹窗输入统一字号，应用到全部图窗 |
| 字号+ / 字号- | 对所有图窗的全部文字按 1.15 / 0.85 倍同步缩放 |
| TimesNR / Arial | 一键将所有文字字体切换为 Times New Roman / Arial |
| 撤销 | 撤销上一次操作（最多 6 步） |

#### 数据对象 / 标记 / 局部放大

| 按钮 | 功能 |
| --- | --- |
| 线宽 | 弹窗输入数值，设置全部数据对象线宽 |
| 柱宽 | 弹窗输入数值（建议 0.3～1.0），设置柱状图宽度 |
| 标记大小 | 弹窗输入数值，设置全部标记大小 |
| 添加标记 | 弹窗输入数量 n，为每条线在等距位置添加 n 个圆形标记 |
| 清除标记 | 清除所有线条上的标记 |
| 局部放大 | 对目标图窗启用交互式局部放大（详细用法见 [局部放大](#局部放大-fb_inset)） |

#### 坐标轴 / 网格 / 背景

| 按钮 | 功能 |
| --- | --- |
| 坐标轴边框 | 切换边框（Box）开/关 |
| 粗 / 细 | 坐标轴线宽 +0.5 / -0.5 |
| 轴范围 | 坐标轴紧凑适配数据内容（`axis tight`） |
| 刻度 | 切换刻度方向向内 / 向外 |
| 网格X / 网格Y | 切换 X / Y 方向网格开/关 |
| 内容适配 | 以标签为边界自动调整坐标轴位置，避免标签被裁切 |
| 小刻度X / 小刻度Y | 切换 X / Y 方向小刻度开/关 |
| X标签旋转 | 在 0° 与 45° 之间切换 X 轴刻度标签旋转角度 |
| 透明背景 | 坐标轴背景设为透明 |
| 白底黑线 / 黑底白线 | 一键切换浅色 / 深色主题（背景与文字颜色互换） |

#### 底部信息栏

实时显示当前目标图窗的字体、字号、线宽、网格、边框状态及打开图窗总数，方便核对修改是否生效。

### 导出页

导出页用于将当前图窗导出为高质量图片：

| 控件 | 说明 |
| --- | --- |
| **导出格式** | PNG / JPG / TIFF / EPS / PDF / EMF 六种，单击按钮切换，右侧显示格式说明 |
| **分辨率 (DPI)** | 滑块 72–1200，或直接输入数值，另有 300 / 600 / 900 / 1200 快捷按钮 |
| **保存路径** | 默认桌面，可手动输入或点击"浏览"选择 |
| **文件名** | 默认 `figure_export`，可修改 |
| **导 出 图 片** | 橙色大按钮，一键导出；状态栏显示导出结果 |

导出特性说明：

- **默认保留完整画布**，不会自动裁剪留白（导出效果与屏幕上看到的一致）；
- 保持图窗背景色，不会被强制改为白底（`InvertHardcopy` 关闭）；
- 矢量格式（PDF / EPS / EMF / SVG）自动使用 **painters** 渲染器，保证文字清晰可编辑；
- 位图格式（PNG / JPG / TIFF）使用 **opengl** 渲染器。

> 命令行导出支持更多格式（含 SVG、BMP），见 [图片导出 fb_export](#图片导出-fb_export)。

---

## 命令行调用

主程序 `FigS` 支持多种无 GUI 的命令行调用方式：

| 命令 | 功能 |
| --- | --- |
| `FigS` | 打开 GUI 面板 |
| `FigS('apply')` | 对所有图窗应用默认预设 |
| `FigS('preset', name)` | 对图窗应用指定预设（如 `FigS('preset','ieee')`）；缺省名为 `default` |
| `FigS('export')` | 导出当前图窗 |
| `FigS('inset')` | 对当前图窗执行局部放大 |

---

## 函数参考

### 核心美化引擎 `fb_apply`

`fb_apply` 是全部美化操作的底层引擎，按"图窗 → 坐标轴 → 数据对象"三个层级工作，并自动遍历 `subplot` / `tiledlayout` 的所有子图。

```matlab
fb_apply()                              % 应用 default 预设
fb_apply('default')                     % 同上
fb_apply('preset', 'ieee')              % 应用指定预设
fb_apply('axes', settings)              % 仅应用坐标轴设置
fb_apply('data', settings)              % 仅应用数据对象设置
fb_apply('figure', settings)            % 仅应用图窗设置
fb_apply('all', settings)               % 同时应用 figure/axes/data 三层设置
```

`settings` 是结构体，常用字段：

**图窗层**：`figureColor`、`figureUnits`、`figureWidth`、`figureHeight`、`name`、`position`

**坐标轴层**：

| 字段 | 说明 | 示例 |
| --- | --- | --- |
| `axesLineWidth` | 坐标轴线宽 | `1.0` |
| `grid` | 网格开关 | `'on'` / `'off'` |
| `gridMinor` | 次网格开关 | `'on'` / `'off'` |
| `gridLineStyle` | 主网格线型 | `'--'` |
| `gridAlpha` | 网格透明度 | `0.15` |
| `minorTick` | 小刻度开关 | `'on'` / `'off'` |
| `box` | 边框开关 | `'on'` / `'off'` |
| `tickDir` | 刻度方向 | `'in'` / `'out'` |
| `tickLength` | 刻度长度 | `0.01` |
| `fontName` / `fontSize` / `fontWeight` / `fontAngle` | 字体设置 | `'Times New Roman'`, `12`, `'normal'` |
| `xlabel` / `ylabel` / `zlabel` / `title` | 标签文字 | `'Time (s)'` |
| `titleFontSize` | 标题字号 | `14` |
| `axesColor` / `xColor` / `yColor` / `zColor` | 各部位颜色 | `[1 1 1]` |

**数据对象层**：

| 字段 | 说明 | 示例 |
| --- | --- | --- |
| `dataLineWidth` | 数据线宽 | `1.5` |
| `dataLineStyle` | 单一线型 | `'--'` |
| `dataLineStyles` | 多线型轮换 | `{'-', '--', ':'}` |
| `marker` | 单一标记 | `'o'` |
| `markers` | 多标记轮换 | `{'o','s','^'}` |
| `markerSize` | 标记大小 | `6` |
| `markerFaceColor` | 标记填充色 | `'auto'` / `'none'` / `[1 0 0]` |
| `markerEdgeColor` | 标记描边色 | `[0 0 0]` |
| `faceAlpha` | 填充透明度 | `0.5` |
| `edgeColor` | 描边颜色 | `[0.15 0.15 0.15]` |
| `barWidth` | 柱宽 | `0.8` |
| `colorScheme` | 关联配色方案 | `'default'` |

**示例：**

```matlab
% 自定义一套样式并应用
s = struct( ...
    'figureColor',    [1 1 1], ...
    'figureWidth',    16, ...
    'figureHeight',   9, ...
    'axesLineWidth',  1.0, ...
    'dataLineWidth',  1.2, ...
    'fontName',       'Times New Roman', ...
    'fontSize',       12, ...
    'grid',           'on', ...
    'box',            'on', ...
    'tickDir',        'in', ...
    'dataLineStyles', {'-', '--', ':'}, ...
    'markers',        {'o', 's', '^'}, ...
    'markerSize',     6);
fb_apply('all', s);
```

### 配色方案管理 `fb_color`

```matlab
S = fb_color('list');               % 返回全部配色方案结构体
fb_color('apply', 'default');       % 应用指定配色方案到所有图窗
fb_color('reload');                 % 重新读取 templates/color_schemes.m（修改后使用）
fb_color('show');                   % 弹窗展示所有配色的色板
rgb = fb_color('rgb', 'red');       % 通过颜色名称获取 RGB 值
cmap = fb_color('colormap','default',256);  % 将配色插值为 256 级 colormap
fb_color('custom', [1 0 0], [0 1 0]);       % 用自定义颜色创建 'custom' 方案
```

**核心特性**：自动识别坐标轴中的"色图型对象"（`imagesc` / `heatmap` / `surf` / `contourf` 以及带数值 `CData` 映射的 `scatter` / `patch`）。对这些对象，普通改 `Color` / `FaceColor` 无效，程序会自动将所选配色线性插值为 256 级 colormap 应用到坐标轴，并同步刷新 colorbar。对于线图 / 柱图 / 散点图等普通对象，则按离散颜色逐个应用。

### 预设风格管理 `fb_presets`

```matlab
presets = fb_presets();             % 返回全部预设结构体
names   = fb_presets('list');       % 打印并返回预设名列表
fb_presets('apply', 'academic');    % 应用指定预设
```

### 字体管理 `fb_font`

```matlab
fb_font('apply', fontName, fontSize, titleSize, fontWeight, fontAngle);
% 示例：fb_font('apply', 'Times New Roman', 11, 12, 'normal', 'normal')

fb_font('list');                    % 打印系统可用字体（每行 10 个）
fb_font('scale', 1.2);              % 将全部文字字号乘以 1.2
```

会自动同时设置坐标轴、标题、X/Y/Z 标签、图例与色条的字体。

### 图片导出 `fb_export`

```matlab
fb_export('format', 'png', 'dpi', 600, 'filename', 'fig', 'path', pwd);
fb_export('format', 'tiff', 'dpi', 900, 'filename', 'paper_fig', 'path', 'C:\export');
fb_export('figure', f, 'format', 'pdf');          % 指定图窗句柄导出
fb_export('format', 'eps', 'width', 16, 'height', 9);  % 指定导出尺寸（cm）
fb_export('format', 'png', 'preserveCanvas', false);   % 紧凑边界导出
```

参数说明：

| 参数 | 默认值 | 说明 |
| --- | --- | --- |
| `format` | `'png'` | 支持 `png` / `jpg` / `tiff` / `bmp` / `pdf` / `eps` / `svg` / `emf`（GUI 提供前六种） |
| `dpi` | `300` | 分辨率，自动 `max(72, round(dpi))` |
| `width` / `height` | 当前尺寸 | 导出画布尺寸（单位：厘米） |
| `filename` | 图窗 Name | 多图导出时自动追加图窗编号 |
| `path` | `pwd` | 保存目录，不存在则自动创建 |
| `figure` | 全部普通图窗 | 指定要导出的图窗句柄 |
| `preserveCanvas` | `true` | `true` 保留完整画布；`false` 用紧凑边界导出 |

### 局部放大 `fb_inset`

```matlab
fb_inset('interactive');   % 交互式：鼠标取点
fb_inset('auto');          % 自动在右上方添加局部放大
fb_inset('rect', zoomArea, 'pos', insetPos);
fb_inset('magnify', 2);    % 直接放大当前坐标轴视图 2 倍
```

**交互式操作流程**：

1. 光标变为十字形，在原图中点击 2 个点，框出需要放大的区域（出现虚线框）；
2. 再点击 2 个点，确定放大插图在画布中的放置位置；
3. 弹出确认框，选择"保留"或"取消"。

放大会自动在原图中绘制红色区域框与虚线连接线，插图继承主图的坐标轴样式（字体、刻度、网格、坐标系），支持 log 坐标与反向坐标轴。

**取消方式**：按下 `Esc` 键，或右键 / 中键点击，即可取消本次操作。

**rect 模式参数**：`zoomArea` 与 `insetPos` 均使用源坐标轴的数据坐标 `[x1 x2 y1 y2]`。可选参数：`'figure', f`、`'axes', ax`、`'color', [R G B]`、`'lineWidth', 1.2`、`'confirm', true/false`。

**自动模式**：`fb_inset('auto')` 自动选择主坐标轴中心偏右的区域放大，并把插图放到右上方。

### 增强绘图函数

这些函数是对 MATLAB 原生绘图命令的封装：内部会调用 `fb_util('styleaxes', ax)` 为坐标轴套用统一样式（线宽 1.0、边框 on、刻度向内、Helvetica 10pt、网格 on、hold on），并在数据对象上施加默认美化。所有函数都支持**将坐标轴句柄作为第一个参数**传入。

| 函数 | 对应原生命令 | 增强行为 |
| --- | --- | --- |
| `fb_line(X, Y, ...)` | `plot` | 默认线宽 1.5、标记大小 6 |
| `fb_bar(...)` | `bar` | 分组柱图逐柱上色，描边深灰 |
| `fb_boxplot(x, g)` | `boxplot` | 加粗箱体，每箱叠加半透明彩色填充，中位线红色加粗 |
| `fb_errorbar(x, y, e, ...)` | `errorbar` | 默认线宽 1.5、标记填充、加粗端帽 |
| `fb_hist(x, nbins)` | `histogram` | 默认蓝色填充、半透明、深色描边，自动添加"频数" y 轴标签 |
| `fb_scatter(X, Y, ...)` | `scatter` | 默认点径 36，蓝色填充带透明度 |
| `fb_stem(X, Y)` | `stem` | 默认蓝色、线宽 1.5、填充标记，基线灰色 |
| `fb_surface(X, Y, Z)` | `surf` | 去网格线、`shading interp`、Gouraud 光照、parula 色图，自动补 XYZ 标签 |

**示例：**

```matlab
% 基础用法
figure;
x = linspace(0, 2*pi, 100);
fb_line(x, sin(x), 'DisplayName', 'sin(x)');
fb_line(x, cos(x), 'DisplayName', 'cos(x)');
legend;

% 指定坐标轴句柄（适合 subplot）
figure;
ax = subplot(1,2,1);
fb_scatter(ax, randn(80,1), randn(80,1));

% 箱线图（按分组）
figure;
x = [randn(30,1)*0.5; randn(30,1)*0.8+1; randn(30,1)*0.3-0.5];
g = [ones(30,1); 2*ones(30,1); 3*ones(30,1)];
fb_boxplot(x, g);
set(gca, 'XTickLabel', {'A组','B组','C组'});
```

### 公共工具 `fb_util`

底层公共工具，供 GUI 与各 `fb_*` 函数共享。一般用户不需要直接调用，二次开发时可使用：

```matlab
figs = fb_util('targetfigs');          % 获取全部普通图窗（排除 GUI）
axs  = fb_util('targetaxes', f);       % 获取某图窗全部有效坐标轴（含所有子图）
P    = fb_util('initpath');            % 初始化项目路径，返回 rootDir / templateDir
```

---

## 模板系统详解

模板系统是 FigBest 的扩展核心，全部配置以 `.m` 文件形式存放在 `templates/` 目录：

| 文件 | 作用 | 内容 |
| --- | --- | --- |
| `preset_styles.m` | 预设风格 | 4 套内置预设（可扩展） |
| `color_schemes.m` | 配色方案 | 19 套配色 |
| `user_styles.m` | 用户模板 | 3 个内置模板（可扩展） |
| `common_functions.m` | 常用函数 | GradientColor、LegendTrans |
| `dissertation.m` | 大论文回调 | 学位论文自适应多图字号脚本 |

**修改模板后如何生效？**

- 若 GUI 已打开：点击样式页右下角的 **刷新列表** 按钮即可，无需重启；
- 若使用命令行：执行 `fb_color('reload')` 重新读取配色，其余函数重启 MATLAB 或 `clear` 对应函数后生效。

### 预设风格参数说明

`preset_styles.m` 中每个预设是一个结构体，常用字段含义：

| 字段 | 说明 | 推荐值 |
| --- | --- | --- |
| `figureColor` | 图窗背景色 `[R G B]` | `[1 1 1]` 白色 |
| `figureWidth` / `figureHeight` | 图窗尺寸（厘米） | `16` / `9` |
| `axesLineWidth` | 坐标轴线宽 | `0.5 ~ 1.5` |
| `dataLineWidth` | 数据线条线宽 | `1.0 ~ 2.5` |
| `fontName` | 字体 | `'Helvetica'` / `'Arial'` / `'Times New Roman'` |
| `fontSize` | 坐标轴字号 | `7 ~ 14` |
| `titleFontSize` | 标题字号 | `9 ~ 18` |
| `fontWeight` | 字体粗细 | `'normal'` / `'bold'` |
| `grid` / `gridMinor` | 主 / 次网格开关 | `'on'` / `'off'` |
| `box` | 边框开关 | `'on'` / `'off'` |
| `tickDir` | 刻度方向 | `'in'` / `'out'` |
| `tickLength` | 刻度长度 | `0.01` |
| `colorScheme` | 关联配色方案名称 | 见 color_schemes.m |
| `markerSize` | 标记大小 | `6` |
| `faceAlpha` | 填充透明度 | `0.5` |

### 配色方案列表

内置 19 套配色（key → GUI 名称）：

| key | 中文名 | 特点 |
| --- | --- | --- |
| `default` | 默认 (蓝-红-黄-紫-绿) | MATLAB 风格，8 色 |
| `blue_red_pair` | 蓝红双色 | 2 色对比 |
| `blue_red_gradient` | 蓝红渐变 | 11 色渐变 |
| `red_blue_diverging` | 红蓝渐变 | 发散型（适合色图） |
| `blue_yellow_gradient` | 蓝黄渐变 | 10 色渐变（适合色图） |
| `purple_pink_yellow` | 紫粉黄 | 4 色 |
| `coral_blue` | 珊瑚蓝绿 | 4 色 |
| `gray_rose` | 青灰玫红 | 2 色 |
| `retro_warm` | 复古暖色 | 6 色 |
| `gray_orange_blue` | 灰橙浅蓝 | 4 色 |
| `red_purple_green` | 红粉紫蓝绿 | 7 色 |
| `green_black` | 绿黑渐变 | 4 色 |
| `red_black` | 红黑暗红 | 4 色 |
| `warm_cool` | 暖冷渐变 | 6 色 |
| `soft_contrast` | 柔和对比 | 4 色 |
| `morandi_cool` | 莫兰迪冷色 | 5 色 |
| `pastel_quad` | 马卡龙四色 | 4 色 |
| `orange_blue_extended` | 橙蓝扩展 | 11 色 |
| `purple_blue_rose` | 紫蓝玫瑰 | 3 色 |

> 运行 `fb_color('show')` 可在 MATLAB 中直观预览全部色板。

---

## 自定义扩展指南

以下操作均**不需要修改主程序**，只需编辑 `templates/` 下的 `.m` 文件。

### 新增预设风格

1. 打开 `templates/preset_styles.m`；
2. 复制文件末尾"新增预设示例"代码块，修改三处：
   - `defs.my_style` → 改为你的英文 key 名（无空格）；
   - `names.my_style` → 改为 GUI 中显示的中文名；
   - 修改各参数值（颜色、线宽、字体、字号等）；
3. 保存后在 GUI 中点击 **刷新列表**，新预设即出现在"预设风格"列表中。
   （排序按定义顺序自动生成，无需手动维护 key 列表。）

### 新增配色方案

1. 打开 `templates/color_schemes.m`；
2. 在文件中添加：
   ```matlab
   names.my_colors = '我的配色 (蓝-橙-绿)';
   schemes.my_colors = {
       [0.0 0.3 0.6],   % 蓝
       [1.0 0.5 0.1],   % 橙
       [0.1 0.6 0.2],   % 绿
   };
   ```
3. 将该 key 加入文件末尾的 `keys` 列表（控制显示顺序）；
4. 保存后点击 GUI 的 **刷新列表**（命令行可用 `fb_color('reload')`）。

> RGB 颜色值范围 0~1；建议每个方案包含 6~8 种颜色以保证多曲线区分度。

### 新增用户模板

**方法一（推荐）：手动编辑 `templates/user_styles.m`**

1. 复制文件末尾示例代码块；
2. 修改 `styles.my_new_style`（key 名）、`names.my_new_style`（GUI 显示名）及各参数值；
3. 保存后点击 **刷新列表**。

**方法二：利用 GUI 现场保存**

1. 绘制图窗并手动调整到满意的样式；
2. 在样式页选中当前预设，点击"应用预设"；
3. 之后可在用户模板列表中选用（更精细的自定义仍建议直接编辑文件）。

**带 callback 的高级模板**

用户模板支持 `callback` 字段，可用于实现任意自定义逻辑。callback 函数必须放在 `templates/` 文件夹中作为独立 `.m` 文件：

```matlab
% templates/my_callback.m
function my_callback(ctx)
    fig = ctx.getFigure();          % 当前目标图窗
    axs = ctx.getAxes(fig);         % 该图窗全部坐标轴
    ctx.toast('自定义模板已应用');  % 状态栏提示
end
```

在 `user_styles.m` 中关联：

```matlab
names.my_advanced = '我的高级模板';
styles.my_advanced = struct(...
    'figureColor', [1 1 1], ...
    'fontName', 'Times New Roman', ...
    'fontSize', 12, ...
    'callback', @my_callback);
```

多图场景下，callback 会为每个目标图窗各执行一次，确保所有图片都与模板严格一致。内置的 `dissertation.m`（大论文模板）就是典型示例：它会根据子图行列数自动缩放刻度、标签、标题与图例字号。

### 新增常用函数

1. 在 `templates/common_functions.m` 中新增定义，或在 `templates/` 中新建独立 `.m` 函数；
2. 常用函数以 `ctx` 结构体为参数，可用的上下文方法：
   ```matlab
   ctx.getFigure()         % 获取当前目标 Fig
   ctx.getAxes(fig)        % 获取目标 Fig 的坐标轴
   ctx.toast(msg)          % GUI 状态栏提示
   ctx.bringToFront(fig)   % 将目标 Fig 置顶
   ```
3. 在 `common_functions.m` 中添加条目：
   ```matlab
   names.myfunc = 'MyFunc  我的功能';
   defs.myfunc = struct(...
       'name', names.myfunc, ...
       'description', '功能说明', ...
       'callback', @myfunc);
   ```
4. 保存后点击 **刷新列表**，即可在"常用函数"列表中双击运行。

---

## 示例脚本

`Eexample.m` 提供完整的示例演示，运行前请确保 `FigBest` 已加入路径：

```matlab
run('Eexample.m')
```

脚本依次演示：

1. `fb_line` 增强折线图；
2. `fb_bar` 增强柱状图；
3. `fb_scatter` + `fb_stem`；
4. `fb_boxplot` + `fb_hist`；
5. `fb_errorbar` + `fb_surface`；
6. 快速美化已有图表（应用 `academic` 预设）；
7. 局部放大功能（`fb_inset('auto')`）。

> 说明：示例脚本末尾的提示文本引用了 `figure_best_v2(...)` 旧版函数名。本项目当前入口为 `FigS`，二者等价：`figure_best_v2('apply')` 对应 `FigS('apply')`，`figure_best_v2('preset','ieee')` 对应 `FigS('preset','ieee')`，`fb_color('show')` 与 `fb_export('dpi',600,'format','tiff')` 均有效。

---

## 常见问题（FAQ）

**Q1：运行 `FigS` 提示找不到 `templates` 文件夹？**

请确认 `templates/` 目录与 `FigS.m` 位于同一目录下，且该目录（或 `FigS.p` 所在目录）已加入 MATLAB 路径。推荐使用 `addpath(genpath('...\FigBest'))`。程序会自动向上级目录最多搜索 5 层定位 `templates`，但仍建议按目录结构正确摆放。

**Q2：点击"应用预设"提示"当前没有可应用预设的普通图窗"？**

请先绘制一张数据图（如执行 `plot(1:10)`）再操作。GUI 只作用于普通绘图图窗，会主动排除自身的面板窗口。

**Q3：修改了 `templates/*.m` 但没有效果？**

- GUI 已打开：点击样式页 **刷新列表**；
- 命令行使用配色：执行 `fb_color('reload')`；
- 若仍无效，执行 `clear all` 后重试。

**Q4：颜色应用到 `surf` / `contourf` / `imagesc` 无效？**

这类图依赖坐标轴的 colormap，直接改对象颜色无效。FigBest 已自动处理：检测到色图型对象时会把所选配色插值为 colormap 应用。如果仍未生效，请确认配色确实选中（不是"停用"状态）。

**Q5：导出的图片被裁切 / 出现多余留白？**

默认 `preserveCanvas = true`，导出保留完整画布、不裁剪，与屏幕所见一致。若需要紧凑裁剪，命令行可加 `'preserveCanvas', false`（走 `exportgraphics` 紧凑导出）。

**Q6：局部放大取点时总被中断 / 无法连续点击？**

请尽量直接在数据图窗中操作，而不是在图窗中先切换到其他工具。按 `Esc` 或右键可随时取消。若从 GUI 按钮启动，程序已改用图窗鼠标回调取点（而非 `ginput`），兼容性更好。

**Q7：中文字体显示为方框（乱码）？**

点击调整页的 **中英字体** 按钮，程序会自动为中文段设置宋体（SimSun）、英文段设置 Times New Roman。若系统中无宋体，可先通过 **全局字体** 选择系统中存在的中文字体。

**Q8：能否批量美化多张图？**

可以。所有操作默认作用于全部普通图窗。也可以写脚本循环调用：

```matlab
for i = 1:10
    figure; plot(rand(10)); 
end
FigS('preset', 'academic');   % 一次性美化全部 10 张图
fb_export('format','png','dpi',600,'path','C:\figs');  % 全部导出
```

---

## 注意事项与已知问题

1. **入口函数名**：当前主程序为 `FigS`（早期/示例中的 `figure_best_v2` 为旧名，二者可互换使用，详见[示例脚本](#示例脚本)）。
2. **`fb_bar` / `fb_boxplot` 默认配色**：这两个函数的内部默认取色引用了一个名为 `presentation` 的配色方案。当前 `templates/color_schemes.m` 未包含该方案，若调用报错"字段不存在"，可在 `color_schemes.m` 中自行添加一套名为 `presentation` 的配色，或使用 `fb_apply('all', ...)` 结合 `colorScheme` 字段代替。
3. **预设数量**：`preset_styles.m` 顶部注释提到 7 种预设，当前实际内置 4 种（通用 / 细线简约 / 细线全框 / 粗线半框），其余以注释形式给出扩展示例。
4. **撤销层数**：GUI 最多保留 6 步撤销，且只记录样式属性（不记录数据），防止大数据图卡顿。
5. **加密分发**：主程序设计上支持通过 MATLAB `pcode` 将 `FigS.m` 编译为 `FigS.p` 后分发，`templates/` 保持明文即可正常读取；路径定位逻辑已做加密兼容。
6. **GUI 语言**：界面文案为中文；如用于非中文环境，可自行修改 `FigS.m` 中的按钮字符串。

---


## 致谢与反馈

如果本项目对你有所帮助，欢迎 Star ⭐。使用过程中如有问题或建议，欢迎提交 Issue 或通过 Pull Request 贡献代码。
