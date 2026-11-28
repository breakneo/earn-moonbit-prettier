# 项目申报书：`moon_prettier`

## 1. 项目名称
`moon_prettier`（模块名：`breakneo/moon_prettier`）

## 2. 项目简介
一个使用纯 MoonBit（零 C FFI）编写的 Prettier 兼容多语言代码格式化引擎。内部基于 Wadler-Lindig 最优换行布局算法构建可复用的 `doc` 打印内核，支持 JSON / JSONC、CSS、JavaScript / TypeScript 与 Markdown 格式化，并同时输出 Native CLI、JS (ESM) 与超轻量 WASM-GC 产物（当前实测 `wasm-gc` 仅 71.9 KB，相比官方 Prettier 3.x 在 JS 目标下已实现 2.86×–9.08× 吞吐加速）。

## 3. 项目方向与通用性说明
属于「开发者工具 / 工具库」方向的基础设施组件。目前 `mooncakes.io` 已有 `codemirror`、`tailwindcss` 及若干单格式解析器，但尚无对齐 Prettier 规则的跨语言前端代码格式化库。本项目的 `doc` 打印内核与语言格式化包均采用零外部依赖纯 MoonBit 设计，可供编辑器插件、CI 格式检查、边缘服务及 Web Playground 直接复用。

## 4. 预期使用场景
1. **浏览器 / Web IDE 离线格式化**：将 71.9 KB 的 `wasm-gc` 产物嵌入基于 `codemirror.mbt` 或浏览器的在线编辑环境，零后端延迟完成 JS/TS/CSS/JSON/Markdown 实时排版，避免引入数 MB 的 JS/Rust WASM 体积。
2. **本地开发与 CI 风格门禁**：使用基于 MoonBit 1.0 `core/async` 编译的 Native 单文件 CLI（`--check` / `--write` / stdin），在项目提交钩子或 CI 流水线中高速完成格式一致性检查，无需安装 Node.js 运行时。
3. **AI 代码生成后处理与规则校验**：在代码生成 Agent 或脚手架工具链中作为确定性格式化层，对模型生成的配置文件（JSON/JSONC）与前端代码（JS/TS/CSS）做语法诊断与统一风格归一化。

## 5. 拟实现的核心功能
- **核心排版内核 (`doc`)**：完整 Wadler-Lindig Doc IR（`Group` / `Indent` / `Dedent` / `Line` / `SoftLine` / `HardLine` / `LiteralLine` / `IfBreak` / `LineSuffix` / `Fill`），支持自底向上断行传播与迭代式栈测量，避免深层嵌套栈溢出。
- **多语言前端与打印机**：
  - 首期已完成 JSON / JSONC（保注释、保留原始字面量、单行/多行意图保留）、CSS3（多选择器、嵌套规则、`@media`/`@import`、`!important`、引号归一化）、JS / TS 核心语法（ES 模块、Pratt 表达式、箭头函数、Interface/Type、最小转义引号与 `semi`/`trailingComma` 选项）及 Markdown 块级格式化；
  - 月度及季度迭代目标：扩展 JS/TS 完整语句（`class` / `try-catch` / `switch` / JSX / 复杂行内注释附着）、补充 HTML 格式化器、将 Prettier 官方快照测试集覆盖扩展至 200+ 用例并发布至 `mooncakes.io`。
- **自动化差分验证与基准 (`harness`)**：以官方 `prettier@3.x` 为 Oracle 自动比对逐字符一致性、幂等性（`fmt(fmt(x)) == fmt(x)`）、三目标（`wasm-gc`/`js`/`native`）输出一致性与性能/体积基准。

## 6. 原创 / 移植 / 参考说明
属于参考成熟规范的 MoonBit 原生重写项目：格式化排版行为对齐 Prettier 3.x，所有词法分析器、解析器、Wadler-Lindig 布局引擎、多语言打印机与 CLI/WASM 封装均为 MoonBit 从零编写。

## 7. 参考项目与开源合规
- 参考项目：`prettier/prettier`
- 来源链接：https://github.com/prettier/prettier
- 参考项目许可证：MIT License
- 本项目许可证：Apache-2.0 License

## 8. GitHub 仓库链接
- 仓库地址：`https://github.com/breakneo/earn-moonbit-prettier`（已完成 13 个连续有效 commits，覆盖内核、四语言解析/打印、CLI/WASM 导出、差分测试捕错修复与可执行文档）
