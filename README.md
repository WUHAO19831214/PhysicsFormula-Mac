<p align="center"><img src="docs/images/icon.png" width="100" alt="物理公式应用图标"></p>

# 物理公式 · PhysicsFormula for Mac

在 Mac 上编写中文物理讲义、试卷和教案时，用悬浮窗输入公式，再贴进 Microsoft Word。可选择 **Word 原生公式**，或生成方便 Windows 同事用 **经典 MathType 7** 继续编辑的嵌入对象。Mac 端无需安装 MathType。

## v0.5.0 · 2026-12-14

**[下载安装包 · Apple Silicon](https://github.com/WUHAO19831214/PhysicsFormula-Mac/releases/download/v0.5.0/PhysicsFormula-Mac-v0.5.0-arm64.dmg)**　·　[图文使用说明（Word）](https://github.com/WUHAO19831214/PhysicsFormula-Mac/releases/download/v0.5.0/PhysicsFormula-Guide-v0.5.0.docx)　·　[历次更新图解（Word）](https://github.com/WUHAO19831214/PhysicsFormula-Mac/releases/download/v0.5.0/PhysicsFormula-History-v0.5.0.docx)

[在线阅读全部版本图解](CHANGELOG.md)　·　[发行页与校验文件](https://github.com/WUHAO19831214/PhysicsFormula-Mac/releases/tag/v0.5.0)　·　[源码构建](#从源码构建)　·　[反馈问题](https://github.com/WUHAO19831214/PhysicsFormula-Mac/issues)

<img src="docs/images/editor.png" width="678" alt="主编辑区展示速度公式，顶部有输出格式、字体、字号、设置齿轮和折叠按钮">

## 安装

1. 确认 Mac 使用 Apple 芯片，系统为 macOS 13 或更高版本。要按本文操作，请使用桌面版 Microsoft Word。应用使用本机字体，建议先安装 Word。
2. 下载并打开 DMG，将 **物理公式.app** 拖到右侧的“应用程序”。如已运行旧版，先在菜单栏选择 **ƒx → 退出物理公式**，再替换。
3. 双击启动。屏幕顶部会出现 **ƒx** 菜单，程序常驻菜单栏。菜单内可查看版本、打开字体和快捷键设置或退出。正常使用无需安装开发工具。
4. 首次使用建议先试手动粘贴。只有需要自动回填时才考虑授予辅助功能权限。

此版本使用本地临时签名，未经过 Apple 开发者签名与公证。若 macOS 提示无法验证开发者，请先确认来源，可选择从源码构建，或阅读 [Apple 关于首次打开 App 的说明](https://support.apple.com/zh-cn/guide/mac-help/mh40616/mac)。无需关闭系统安全功能。

<details>
<summary>可选步骤 · 检查下载文件的 SHA-256</summary>

把发行页上的 DMG 和对应的 .sha256 文件下载到同一目录，在该目录运行以下命令。结果应显示 OK。校验值用来核对下载内容，不能代替开发者签名。

```sh
shasum -a 256 -c PhysicsFormula-Mac-v0.5.0-arm64.dmg.sha256
```
</details>

## 公式编号与扩展符号

- 新增独立的“编号”按钮。可复制含居中公式、右侧编号的一行，支持固定值和 Word SEQ 域、章号、节号、分隔符、括号与正文宽度。日常行内复制和快捷键保持原用法。
- “扩展”提供四角上下标、12 个花体字母、7 个双线字母、ℏ、量词和逻辑符号。“运算”和“关系”补充 ⊕、⊗、⊙、∮、∅、⊃、⊇、⇐。

### 在 Word 中给公式编号

点底部 **编号**。章和节可手填或留空。正文宽度按纸张宽度减去左右页边距填写。点 **复制带编号公式**，到桌面版 Word 的 .docx 空白段落保留源格式粘贴。本次只复制，窗口保持打开。需要行内公式时直接按 ⌘ 回车。

![独立公式的编号方式与宽度设置](docs/images/numbered.png)

- 选择 **Word 自动编号** 后，相同章和节共用一个序列。预览序号仅供显示。增删、粘贴或移动公式后，选中相关段落，在 Word 执行 **更新域**。固定编号不会参与重排。工具不读取章节标题，不管理交叉引用，不批量改号。
- 先粘到旧式 RTF 再另存可能使 Word 原生公式变为预览。请直接粘进 .docx。过长公式和窄栏需检查换行、缩进和制表位。

### 四角上下标和特殊字母

在 **扩展** 第一行最右侧点四角模板，用 Tab 依次填写左下、左上、主体、右下、右上。先选中主体可跳过中间一格。每个角标仍能单独设置字号和对齐。花体和双线字母按字符插入，仅提供面板上的常用字形。

![扩展符号与四角模板](docs/images/expanded.png)

已通过 204 项编辑与导出测试、84 项边缘检查。Mac Word 已实测两种格式粘贴进 .docx 后更新域、保存，Windows MathType 7 仍需复测新版结构。

## 在 Word 中写入第一条公式

1. 在 Word 的中文段落中放好光标。按 **⌃⌘E** 或从 **ƒx** 菜单呼出编辑器。
2. 选择输出格式。字号尽量与正文一致，小四可选 **12 磅**。
3. 输入大写 **F**，按 **⇧⌘L**，在底部输入框键入“合”，选好汉字后按回车确认，再输入 **=ma**。
4. 点 **复制公式** 或按 **⌘回车**。看到复制提示后，切回 Word 按 **⌘V**。使用常规粘贴，避免“仅保留文本”或“粘贴为图片”。保存为 DOCX。

<img src="docs/images/subscript.png" width="610" alt="在 F 下方的中文下标输入栏键入合，然后点确定">

### 选哪种输出格式

| 用途 | 顶部选项 | 日后怎样修改 |
| --- | --- | --- |
| 发给装有经典桌面版 MathType 7 的 Windows 同事 | **MathType 7**，默认 | Windows Word 中双击嵌入对象。在 Mac 上用下方的读回方法 |
| 在 Mac 或 Windows 版 Word 里直接修改结构 | **Word 原生** | 点进 Word 公式工具修改。字体与间距可能随 Word 的数学排版变化 |

同一份 DOCX 可以混用这两种格式。每条公式只保存为其中一种。初版样例经过 Windows MathType 7 双击、修改、保存和重开测试。新版自定义字体在收件人电脑上的效果仍需复核，建议双方先用一页样稿确认。

### 读回一个已有公式

在 Word 单击选中整个对象，按 **⌘C**。切到编辑区按 **⌘V** 或点 **从 Word 读入**。修改后确认顶部输出格式，重新选中 Word 中要替换的对象并粘贴。读入会替换编辑区的内容，按 **⌘Z** 可撤销。文档在粘贴前保持原样。

- 支持本工具生成的 MathType 对象、部分其他 MTEF 5 对象、常见 Word 原生结构和简单 MathML。图片缺少公式结构，无法读回。多选、特殊模板或经其他程序改写的对象也可能无法识别。
- 单击公式选中整个对象，再从边框内拖到编辑区或折叠小条。出现读入提示后松手。只接受复制型拖放。若 Word 没有提供拖放数据，用 **⌘C → 从 Word 读入**。v0.3.0 支持 Word 将长公式分散存储的情况。
- 应用没有接管 Mac Word 的双击操作。关于平台差异可参考 [Wiris 的 MathType 7 兼容说明](https://docs.wiris.com/en_US/mathtype-7/mathtype-7-overview)。

## 字体、单位和分式

选中一个或多个字母、数字、汉字，在字号左边选择字体。下排 **B** 切换加粗，**I** 切换正斜体，橡皮擦恢复自动格式。字号仍控制整条公式。下图只把分子里的 Φ 设成了 Book Antiqua 粗斜体。

<img src="docs/images/selection.png" width="678" alt="选区字体下拉框和加粗、斜体、上下标与恢复自动格式按钮">

选中 v0 中的 0，按 **x₂** 转成下标。选中 t2 中的 2，按 **x²** 转成上标。光标放在底数后按这两个按钮会插入空槽。

在字体下拉框底部、快捷键设置页或 **ƒx** 菜单中选择 **默认字体设置**，修改五类默认字体。点击“当前 ⇄ 示例”比较两条公式的字形，点“应用”保存。默认规则不会覆盖手动指定的字符。已插入文档的公式保持原样。

<img src="docs/images/fonts.png" width="610" alt="五类默认字体设置与当前公式字形预览">

| 内容 | 默认字形 |
| --- | --- |
| 物理量字母 F、m、a、t | Times New Roman 斜体 |
| 速度变量小写 v | Book Antiqua 斜体，大写 V、希腊字母 ν 和正体 v 除外 |
| 汉字及中文下标 | 宋体 SimSun 正体 |
| 数值及上下标数字 | Times New Roman 正体 |
| 单位、英文缩写和微分号 | 用 ⌘U 输入，默认 Times New Roman 正体 |

输入质量变量时直接键入 m。输入米时按 **⌘U**，在正体文字框输入 m 后确认。比如要排出下图的重力加速度，先输入 g=9.8，按空格加入细间距，按 **⌘F** 插入分式。分别用 **⌘U** 填入 m 和 s，中间用 **Tab** 切换槽位，在 s 后按 **⌘J** 输入 2。

<img src="docs/images/fraction.png" width="530" alt="重力加速度公式，分子米和分母秒均为正体，指数 2 为正体">

中文段落中若希望行距紧凑，可以用 **⌘U** 输入 m/s，再用 **⌘J** 输入 2。完整分式和方程组会增加所需行高，过小的固定行距可能裁掉上下标。为防止后面的正文继承下沉格式，嵌入对象后可能带一个零宽字符，移动光标时会多经过一处。

## 折叠、快捷键和自动回填

<img src="docs/images/compact.png" width="120" alt="绿色置顶小条与展开按钮">

**退出程序**　点右上角齿轮 → **退出物理公式**。已折叠时，右击绿色小条或按住 Control 单击，选择最后一项即可退出。齿轮菜单中的 **使用说明** 可离线查看。

点右上角 **折叠**，把小条拖到屏幕边上。单击 **展开** 回到原槽位。折叠可保留公式和撤销记录，退出前请复制需要保存的公式。复制后默认保持窗口打开，若想自动收起，可勾选 **ƒx → 复制后隐藏**。

从右上角齿轮或折叠小条的右键菜单选择 **查看和修改快捷键**，即可查看、停用或修改按键。除呼出键外，编辑快捷键只在本工具内生效。软件会检查重复组合和部分系统保留键。若其他程序拦截按键，可在这里改键。

<img src="docs/images/shortcuts.png" width="610" alt="快捷键与回填面板，显示全局呼出、复制后隐藏、自动粘贴与各组合键">

| 默认键 | 操作 |
| --- | --- |
| ⌃⌘E | 呼出或隐藏编辑器 |
| ⌘回车 | 复制公式或按设置尝试回填 |
| ⌘F | 创建分式，有选区时作为分子 |
| ⌘L / ⌘J | 下标 / 上标 |
| ⇧⌘L / ⌘U | 中文或说明性下标 / 正体文字 |
| ⌘R / ⌘9 | 平方根 / 自适应圆括号 |
| ⇧⌘Y / ⇧⌘B | 矢量 / 二元方程组 |
| ⌘G 后按 A、W 或 ⇧D | α、ω 或 Δ |
| Tab / ⇧Tab | 下一个或上一个空槽，填完后退出结构 |
| 方向键 / Esc | 在结构内移动 / 取消当前操作或收起窗口 |

**可选的自动回填**　从 Word 呼出工具，开启“自动粘贴到 Word”并在系统设置中授予辅助功能权限后，程序才会尝试向 Word 发送粘贴。请先看是否已插入，避免重复粘贴。没有权限时使用手动粘贴即可。此版本尚未完整验证授权后的自动回填。

## 版本历史

[查看全部更新前后对比与操作截图](CHANGELOG.md)

| 版本 | 内容 | Word 图解页码 |
| --- | --- | --- |
| v0.5.0 | 独立公式编号、四角上下标、花体和双线字母 | 2–3 |
| v0.4.1 | 设置齿轮与折叠后退出 | 4 |
| v0.4.0 | 左右标注、常用排序、微积分、矩阵与末字修复 | 5–7 |
| v0.3.0 | 选区字体与 Word 长公式读回 | 8 |
| v0.2.1 | 修复已填满的上下标误报空槽 | 9 |
| v0.2.0 | 首个公开版、中文下标与两种输出 | 10 |
| v0.1.1 | 公开发布前的试用构建 | 11 |

## 常见问题

- **看不到窗口**　先找菜单栏的 ƒx 或绿色小条。若同时启动了两份程序，请退出旧版以免全局快捷键被占用。
- **缺少字体**　检查 Word 和本机字体，在“默认字体设置”中选择可用字体。应用不会安装或附带 Microsoft 字体。编辑区与 Word 可能使用不同的中文回退字体。
- **想转换整份旧讲义**　目前支持单个公式读入和重新输出。整篇批量转换、可配置的物理公式库、单位栏、历史与收藏尚未提供。
- **报告问题**　请提供 macOS 与 Word 版本、输出模式和可复现的简单公式。请勿上传含有学生信息的文档或截图。

## 从源码构建

使用 Apple Silicon Mac、Xcode 或含 Swift 与 macOS SDK 的命令行工具。在终端运行以下命令。编辑器依赖已随源码提供，无需 npm、Python 或网络服务。

```sh
git clone https://github.com/WUHAO19831214/PhysicsFormula-Mac.git
cd PhysicsFormula-Mac
./build.command
open ./物理公式.app
```

默认字体、按键和符号分组在 [config](config) 中，修改源码内配置后重新构建。界面内的自定义设置保存在 `~/Library/Application Support/PhysicsFormula/settings.json`，优先于默认值。应用在本机处理公式，回读和复制会使用系统剪贴板。

<details>
<summary>开发者测试和打包</summary>

测试默认字体需要本机可用的 Times New Roman、Book Antiqua 和 SimSun。WebKit 测试与配图需要图形桌面会话。先生成样本，再运行编辑器测试。

```sh
./Tests/test.command
./build.command smoke
.build/Smoke.app/Contents/MacOS/PhysicsFormula
./build.command screenshots
.build/Guide.app/Contents/MacOS/PhysicsFormula
```

`./release.command` 使用当前 Git 提交的干净副本执行测试、构建、解压和签名校验，并输出 dist 目录下的 ZIP 与 SHA-256 文件。需要重绘图标时执行 `./Artwork/render.command`。

</details>

## 许可与致谢

项目源码采用 [MIT 许可](LICENSE)，请保留署名和许可声明。界面使用 Swift、AppKit、WebKit 和本地 [MathLive 0.111.4](Web/vendor/LICENSE.txt)，随附 [KaTeX 字体许可](Web/vendor/KaTeX-LICENSE.txt)。本项目独立开发，与 Microsoft 或 Wiris 无隶属关系。
