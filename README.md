# 百度翻译实时工具（Delphi 11.3 + WebView4Delphi）

一个用 Delphi 11.3（Alexandria）VCL 编写的桌面翻译工具，通过
[WebView4Delphi](https://github.com/salvadordf/WebView4Delphi) 内嵌 Edge WebView2
浏览器，直接驱动百度网页版翻译页面
`https://fanyi.baidu.com/mtpe-individual/transText?ext_channel=DuSearch`
完成实时翻译，无需申请任何 API Key。

## 一、为什么需要"分块翻译"（核心设计）

百度网页版翻译的**文本框有单次字符数上限**，这是本工具需要重点处理的问题。
根据页面自身脚本中的说明：

| 用户状态 | 单次文本长度上限 |
| --- | --- |
| 未登录用户 | 1000 字符/次 |
| 登录用户 / VIP | 5000 字符/次 |
| SVIP | 10000 字符/次 |
| AI 大模型翻译-深度思考模式 | 1000 字符/次 |

工具的处理方式：

1. 把源文本按**段落 → 句末标点 → 硬切分**的优先级，切成不超过"单次上限"的若干段；
2. 依次把每一段注入页面输入框，等待译文返回后读取；
3. 把所有分段译文按顺序拼接成完整结果。

顶部"单次上限"下拉框对应上表，默认 `1000`（未登录也能正常工作）。
如果你已在内嵌页面中登录百度账号，可切换到 `5000` 或 `10000` 以减少请求次数、提升速度。

> 字符数按 Delphi `string`（UTF-16 码元）计算，与网页 JS 的 `.length` 一致：一个汉字算一个字符。

## 二、环境要求

- Delphi 11.3（Alexandria）或更高版本（VCL）。
- Windows 10 / 11，并安装 **Microsoft Edge WebView2 Runtime**（Win11 通常已内置）。
- 无需单独安装 WebView4Delphi 组件包：本工程已把所需单元源码放在 `ThirdParty\WebView4Delphi`，
  并配置了单元搜索路径，可直接编译。

## 三、编译与运行

### 方式 A：Delphi IDE

1. 用 Delphi 11.3 打开 `BaiduTranslate.dproj`；
2. 在编译配置下拉框选择平台 `Win32` 或 `Win64`，二者均已配置好；
3. 按 F9 编译运行。输出目录按平台自动区分：
   - `bin\Win32\BaiduTranslate.exe`（32 位）
   - `bin\Win64\BaiduTranslate.exe`（64 位）

### 方式 B：命令行（一次构建两个平台）

在项目根目录执行（路径按本机 Delphi 安装位置调整）：

```bat
build.bat
```

脚本会依次调用 `dcc32.exe` 和 `dcc64.exe`，一次产出 32 位与 64 位两个版本：

- `bin\Win32\BaiduTranslate.exe`
- `bin\Win64\BaiduTranslate.exe`

> 工程采用 `UseInternalLoader = True`（WebView4Delphi 内置 WebView2 加载器），
> 不需要随程序附带 `WebView2Loader.dll`。根目录 `bin64\WebView2Loader.dll` 仅作为备选保留。

### 应用图标

程序与窗口使用 `AppIcon.ico`：百度蓝圆角底 + 白色「译」字 + 右下角青色实时圆点，
包含 16/24/32/48/64/128 六种尺寸。资源由 `AppIcon.rc` 以名称 `MAINICON` 定义，
经 `BaiduTranslate.dpr` 中的 `{$R AppIcon.res}` 链接，并由 `TfrmMain.FormCreate`
显式加载到 `Application.Icon` 与窗体 `Icon`（FormShow 中通过 `WM_SETICON` 刷新标题栏）。
注意：VCL 默认按名称 `MAINICON` 查找图标，仅使用数字 ID `1` 会导致标题栏显示 Delphi 默认图标。

若替换了 `AppIcon.ico`，需重新编译资源（注意老版 `brcc32` 可能报 `Allocate failed`，
请使用 Delphi 自带的 `cgrc.exe`）：

```bat
"C:\Program Files (x86)\Embarcadero\Studio\22.0\bin\cgrc.exe" -r -foAppIcon.res AppIcon.rc
```

之后重新执行 `build.bat` 即可。

## 四、使用方法

1. 启动后，底部网页会加载百度翻译页面，状态栏显示"页面已就绪"即可开始翻译；
2. 可在底部页面中**设置语言方向、登录百度账号**（登录后可把单次上限调到 5000/10000）；
3. 在左侧"源文本"框中输入或粘贴文本：
   - 勾选"实时翻译"时，停止输入约 0.9 秒后自动翻译；
   - 取消勾选后，点击"立即翻译"手动触发；
4. 顶部最右侧"翻译模式"下拉框按文本类型切换：
   - **逐行·行数一致**（默认）：源文本每行独立翻译，译文行数与源文本严格一一对应。
     适合特性列表、独立句、需要行对齐的场景。缺点是每行是独立请求，AI 看不到跨行上下文。
   - **整段·上下文连贯**：把整段文本作为整体交给 AI 大模型翻译，代词指代、术语统一、
     语气更连贯，速度也更快。换行采用**哨兵标记保护**：注入前把每个换行编码为带空格的
     标记 ` SLNBK `（无元音、AI 一般不会翻译），译文读出后大小写不敏感地还原为换行，
     从而兼顾整段上下文与行数一致。若 AI 改写了部分标记导致换行恢复不全，状态栏会提示
     实际恢复数，此时可改用逐行模式确保严格对齐。
5. 右侧"翻译结果"框实时显示译文；长文本会在状态栏显示"正在翻译第 x/y 段"；
6. "停止"可在当前分段完成后中止；"复制译文"把结果放入剪贴板。

## 五、实现要点

- `uMainForm.pas` / `uMainForm.dfm`：主窗体与全部逻辑。
- `TWVBrowser` + `TWVWindowParent`：内嵌浏览器；`GlobalWebView2Loader` 在单元 `initialization`
  段初始化。
- 通过 `ExecuteScript` 注入 JavaScript：
  - 检查页面 DOM 是否就绪（输入框 `#editor-text [contenteditable]`、结果区 `#machineResContent`）；
  - 百度输入框是 **Slate/React 编辑器**，用 `execCommand('delete')` 清空编辑器只会改 DOM、
    不更新 Slate 内部 state。因此采用**全真实输入链**：JS 仅聚焦编辑器 → CDP `Input.dispatchKeyEvent`
    发送 Ctrl+A 全选 → CDP `Input.insertText` 以真实输入替换选中内容，Slate 状态始终一致；
  - **"第一次能翻译、第二次失败"的根因与修复**：第二次翻译前结果区残留着上一次译文，
    早期版本在聚焦时用 `res.innerText=""` 直接清空结果区 DOM。百度翻译页是 React 应用，
    直接改写其管理的 DOM 会破坏虚拟 DOM 一致性，导致 React 组件异常、编辑器被重新挂载销毁
    （`no editor`）、百度停止发起翻译请求。现改为**绝不直接改写百度页面 DOM**：聚焦时只读取
    结果区当前文本作为基线 `baseline`，由 Delphi 侧用 `FBaselineOut` 比对——只有译文变化且
    区别于基线才算新结果，从而既能识别新译文，又不会破坏 React 状态。
  - 轮询读取结果区文本，连续多次一致视为该段翻译完成。
  - **多行行数保持一致（逐行独立翻译）**：实测发现百度把整段含 `\n` 的文本作为**一个**
    `query` 参数发送，会把多行合并翻译或只取第一行——因此仅在编辑器里分行并不能让译文
    分行。真正的解决是**按行拆分、逐行单独翻译、结果按行拼接**：`StartTranslation` 先把源文本
    按换行拆成行（每行一个翻译单元，超长行按字符切段并共享行号），`FinishTranslation` 按行号
    重组译文（同一行的多段直接连接、不同行加换行），从而译文行数与源文本严格一致。
    空行不发起翻译，直接产出空译文行。逐行之间间隔 400ms（轻量缓冲）——
    每行翻译本身耗时已形成天然节流，无需更长的固定等待；稳定判定由连续 3 轮缩到 2 轮、
    轮询间隔由 350ms 缩到 200ms，显著降低逐行翻译的总耗时。
    若你的网络/账号容易触发限流（errno 1022），可把 `uMainForm.pas` 中 `GAP_MS` 调回 800~1200。
  - 注入侧仍用 CDP 真实输入链；Enter 若使用必须是 `type="keyDown"` 带 `text:"\r"`（VK=13），
    仅 `rawKeyDown` 不会产生字符插入。
  - 诊断日志的 `Poll` 行会记录 `srcLines=` / `outLines=`（源文本/译文行数）便于排障。
  - **失败行不丢**：某行超时/重试耗尽后不再写空字符串，而是保留该行原文作为兜底，
    保证译文行数与源文本严格一致（此前失败行被置空导致译文"消失"）。同时修复了超时耗尽
    分支未关闭轮询定时器、200ms 后重复触发而吞掉后续行的问题。
  - **无字母数字的行**（如单独一行的 emoji `✨`、纯标点）百度不返回译文，程序直接保留原文
    并跳过翻译，避免白等 3×18 秒超时；此时状态栏提示"部分行保留原文"。
  - **整段模式的换行标记保护**：整段模式不再依赖百度对多段落的处理，而是注入前把每个
    `\n` 编码为 ` SLNBK `（`StringReplace`），`FExpectedMarkers` 记录换行数；切块时优先在
    标记后切分以保证标记完整。`FinishTranslation` 用 `RestoreMarkers` 大小写不敏感地
    （`UpperCase`）把译文中的标记还原为 CRLF，并向左/右吞掉紧贴的空格。还原数量与
    `FExpectedMarkers` 不符时置 `MarkerMismatch`，状态栏提示"仅恢复 x/y 个换行"，
    建议改用逐行模式——保证任何情况下都不隐藏问题、不丢译文内容。
- **重载自愈**：若编辑器 DOM 仍被百度重新挂载而消失（`no editor`），程序会自动重载页面
  （最多 2 次）并在页面就绪后重新执行当前段翻译，避免进入"之后每次都失败"的永久状态。
- `OnExecuteScriptCompleted` 与 `OnCallDevToolsProtocolMethodCompleted` 事件用
  `aExecutionID` 区分不同回调，解析返回的 JSON；CDP 回调串起 Ctrl+A → insertText 的时序。
- 页面就绪检测在 `OnNavigationCompleted`（而非 `OnAfterCreated`）后进行，且所有
  `ExecuteScript` 调用都要求 `FBrowser.Initialized = True`，避免浏览器未就绪时脚本静默失败。
- 稳定性措施：分段之间留间隔、实时翻译防抖约 1.4 秒、单段无结果自动重试 2 次，
  降低百度限流（errno 1022）概率；读取时检测页面上的"访问异常/验证码"提示并给出明确说明。
- 分块、结果拼接、防抖与超时保护均在 Delphi 侧完成。超时且未读到译文时明确提示失败，
  不再误报"翻译完成"。

## 六、故障排查

程序在 EXE 同目录生成 `translate_diag.log`，记录页面导航、就绪检测、每段注入与
译文读取的关键步骤。若翻译无结果，先看该日志：

- 只有 `NavigationCompleted source=about:blank` 或一直停在 `CheckPageReady`：
  说明内嵌浏览器没能加载百度页面，检查网络/代理，或点击底部页面手动刷新。
- `Page READY` 出现但某段 `Poll src=... out=...` 一直 `out=` 为空，最后 `Poll TIMEOUT after retries`：
  说明文本已注入但百度未返回译文。先看 `src=` 是否等于你输入的文本：
  - 若 `src` 正确但 `out` 一直空，多为百度限流或页面异常：登录百度账号、稍候再试，
    或观察日志中是否出现 `BAIDU LIMIT detected`。
  - 若 `src` 出现重复/错乱内容，可能是百度改版导致编辑器选择器失效，需更新 JS 选择器。
- 日志中出现 `Focus FAILED: no editor` 紧接 `ReloadAndRestart: reload page`：
  百度重新挂载了编辑器组件，程序正在自动重载页面自愈；若连续多次失败，说明百度页面结构变化较大，
  需检查选择器或稍后重试。
- 日志中出现 `Chunk N result=...` 或 `FinishTranslation: OK`：注入与读取链路正常。

## 七、注意事项

- 本工具依赖百度网页版的页面结构（元素 id、class）。若百度改版导致选择器失效，
  翻译会失败，需要更新 `uMainForm.pas` 中的 JS 选择器常量。
- 翻译速度、额度与是否登录由百度网页版决定；请求过于频繁可能触发百度的限流。
- 请遵守百度翻译服务的使用条款，不要用于高频/批量抓取。
