# 项目申报书：`moon_prettier`

## 1. 项目名称
`moon_prettier`（模块名：`breakneo/moon_prettier`）

## 2. 项目简介与 Prettier 兼容契约（完整符合目标）
使用纯 MoonBit（零 C FFI）编写的跨语言代码格式化引擎，基于可复用的 Wadler-Lindig `doc` 布局内核，面向**编辑器保存格式化**与 **CI 样式门禁**提供确定性排版与 **Fail-Closed（绝不静默丢注释/语义）**保证，编译产出 **WASM-GC（101.4 KB）**、**JS (ESM)** 与 **Native Async CLI**。

- **固定对比基线**：锁定官方 **`prettier@3.10.1`** 与全部默认选项（`printWidth=80`、`tabWidth=2`、`semi=true`、`singleQuote=false`、`trailingComma="es5"`/JSONC `"none"`、`bracketSpacing=true`、LF 结尾）。
- **目标语言、精确标准版本与十二月赛完整符合目标**（详见仓库 `docs/COMPATIBILITY_CONTRACT.md`）：

| Parser | 语言与标准版本 | 十二月赛季完整符合目标与 Fail-Closed 门禁边界 |
| :--- | :--- | :--- |
| `json` | **JSON (RFC 8259)** | 100% 对齐 RFC 8259；严格拒绝注释/尾随逗号，输出经 `JSON.parse()` 语义等价校验 |
| `jsonc` | **JSONC (VS Code / tsconfig)** | 保留文件头尾、成员前导、同行尾与换行悬空 `//` 注释；键值间内联注释（`{"a" /* c */: 1}`）显式拒绝（Exit 2） |
| `css` | **CSS3 (Syntax L3 + Nesting)** | 规则/多选择器换行/嵌套/`@media`/`@import`/`!important`/`--Custom-Prop` + 顶层与块内注释；选择器/值内联注释显式拒绝 |
| `html` | **WHATWG HTML5** | `<!doctype>`/Void 标签/多属性折行/`<!-- ... -->`/行内连续组 + 内嵌 `<script>`/`<style>` 联合排版；非标准模板拒绝 |
| `js` / `ts` | **ECMAScript 2024 / TS 5.x** | `import`/`export`/复杂嵌套解构/控制流/`class`/`interface`/`type` + 顶层/块内/类内/同行尾注释（Phase 3 补 JSX/TSX 与 150+ 语料）；未建模表达式/对象/参数内联注释与 `@` 装饰器一律 Fail-Closed 拒绝 |
| `markdown` | **CommonMark 0.31.2** | ATX 标题/混用列表自动拆分/围栏代码块/分隔线/引用块；Gfm 表格纳入 Phase 3 |

- **门禁安全不变量（已全量自动化测试验证）**：**72/72 (100.0%)** 逐字符对齐 `prettier@3.10.1`、**72/72** 幂等、**72/72** 三端（`wasm-gc`/`js`/`native`）零偏差、**72/72** 零注释丢失、**12/12** 超界/内联注释统一 Exit `2` Fail-Closed（`--write` 原文件零篡改）。

## 3. 含换行、注释与嵌套结构的实测对照案例（`prettier@3.10.1` 逐字符一致）
**案例 1（JSONC 嵌套折行 + 尾随逗号 + 多处注释，`printWidth=42`）**：
- 输入：`// profile\n{"compilerOptions":{"target":"ES2024","strict":true,},// target\n"items":["alpha","beta","gamma","delta"]}`
- 输出：
```jsonc
// profile
{
  "compilerOptions": {
    "target": "ES2024",
    "strict": true
  }, // target
  "items": [
    "alpha",
    "beta",
    "gamma",
    "delta"
  ]
}
```
**案例 2（TypeScript 嵌套解构折行 + `try/for/if` + 块内与同行尾注释）**：
- 输入：`export async function init(cfg:Config):Promise<number>{const {host,port=80,nested:{tls}}=cfg;// unpacked\ntry{for(const x of [1,2]){if(x===1){return port;}}}catch(err){return 0;}}`
- 输出：
```ts
export async function init(cfg: Config): Promise<number> {
  const {
    host,
    port = 80,
    nested: { tls },
  } = cfg; // unpacked
  try {
    for (const x of [1, 2]) {
      if (x === 1) {
        return port;
      }
    }
  } catch (err) {
    return 0;
  }
}
```
**案例 3（HTML5 嵌套结构 + 注释 + 多属性折行 + 内嵌 CSS 注释 & JS 格式化）**：
- 输入：`<!-- box --><div><section class="hero-section extra-wide-class-one two three four five" id="hero" data-track="main"><p>Hello <b>MoonBit</b></p><input type="text" disabled /><br/></section><style>/* css */\n.box{color:red}</style><script>// js\nfunction boot(x){return x+1;}</script></div>`
- 输出：`<!-- box -->` 独占行，`<div>` 内 `<section>` 多属性逐行折行，`<input ... /><br />` 行内合并，`/* css */` 与 `// js` 注释随内嵌规则缩进保留（完整对照见 `docs/COMPATIBILITY_CONTRACT.md`）。
**案例 4（Fail-Closed 零丢注释门禁示例）**：
- 输入：`const x = 1 + /* keep */ 2;` → 返回 `SyntaxError(1:15): Unsupported inline comment position (fail-closed to preserve comments)`（CLI Exit `2`，`--write` 不改动原文件）。

## 4. 项目方向、预期使用场景与核心功能
属于「开发者工具 / 基础设施库」，填补 `mooncakes.io` 无跨语言 Prettier 兼容格式化引擎的空白，具备三大高频场景：**① 浏览器/Web IDE 离线格式化**（已上线零 CDN 并排对比 Playground：101.4 KB WASM-GC 对比 2.06 MB Prettier Standalone）；**② 本地与 CI 零 Node 风格门禁**（Native CLI 支持 `--check` 三态退出码 `0/1/2` 与 `--write`）；**③ AI 代码生成后处理校验**（兼作语法与语义契约检查器）。核心包含 `doc` 最优换行引擎、6 大 Parser/Printer、Native Async CLI、WASM-GC/ESM 导出与 Prettier 差分/Fail-Closed 双门禁（实测 WASM-GC 比 `prettier@3.10.1` 快 **5.94×–15.71×**）。

## 5. 原创说明、开源合规与仓库验证链接
`moon_prettier` 核心库、CLI 与 WASM/JS 产物全部使用纯 MoonBit 原生从零编写（零复制源码），采用 **Apache-2.0 License**（`LICENSE`）。差分测试（`harness/`）仅将 `prettier@3.10.1` 作为本地/CI `devDependency`；在线对比 Playground 再分发 `prettier@3.10.1`（`standalone.mjs` + 6 个插件）已按上游 **MIT License** 严格落实保留义务：构建脚本自动原样分发 `vendor/prettier/LICENSE` 与 `vendor/prettier/THIRD-PARTY-NOTICES.md`、在全部 7 个 `.mjs` 头部注入完整 MIT 声明、在页面页脚永久披露及附正文，并纳入 `playground/verify_site.mjs` 与 CI 字节级核验门禁（详见 `THIRD_PARTY_LICENSES.md`）。
- **GitHub 仓库**：https://github.com/breakneo/earn-moonbit-prettier （持续有效 commits + 跨 OS CI 全绿 + Issues/PR 记录）
- **在线对比 Playground**：https://breakneo.github.io/earn-moonbit-prettier/ （原生 WASM-GC vs 自托管 Prettier 3.10.1 + `vendor/prettier/LICENSE` 均 HTTP 200 可核验）
