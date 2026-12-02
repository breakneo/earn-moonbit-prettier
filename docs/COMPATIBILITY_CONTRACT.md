# `moon_prettier` Prettier 兼容契约与门禁保证规范

本文档定义 `moon_prettier` 面向**代码编辑器保存格式化**与 **CI 格式门禁**的精确兼容契约：明确目标语言、标准规范版本、对齐的官方 Prettier 基线版本、完整符合目标，以及针对契约边界外输入的 **Fail-Closed（零静默丢语义/零静默丢注释）**行为。

---

## 1. 固定参考基线、配置契约与 CLI 退出码

- **参考基线（Oracle）**：官方 **`prettier@3.10.1`**（由 `harness/package-lock.json` 精确锁定，并内嵌于 [在线 Playground](https://breakneo.github.io/earn-moonbit-prettier/) 实时逐字符比对）。
- **核心选项默认值**（与 Prettier 3.x 默认契约对齐）：

| 选项 (`FormatOptions`) | Prettier 对应项 | 默认值 | 说明 |
| :--- | :--- | :---: | :--- |
| `print_width` | `printWidth` | `80` | 最大目标行宽 |
| `tab_width` | `tabWidth` | `2` | 每级缩进空格数 |
| `use_tabs` | `useTabs` | `false` | 空格 / Tab 缩进 |
| `semi` | `semi` | `true` | JS/TS 语句末尾分号 |
| `single_quote` | `singleQuote` | `false` | JS/TS/CSS 字符串引号偏好 |
| `trailing_comma` | `trailingComma` | `Es5`（JSONC 为 `None`） | 尾随逗号策略 |
| `bracket_spacing` | `bracketSpacing` | `true` | 对象字面量花括号内边距 `{ a: 1 }` |
| `insert_final_newline` | 固定对齐 Prettier | `true` | 非空文件统一 `\n` 结尾（LF） |

- **隐含固定行为（对齐 Prettier 默认值）**：`endOfLine = "lf"`、`arrowParens = "always"`（当前仅保留显式 `()` 与多参数、单参数无括号按 AST 保留或规范化规则见下）、`htmlWhitespaceSensitivity = "css"`、`proseWrap = "preserve"`。
- **Native CLI 三态退出码契约（`cmd/main`）**：
  - `0`：格式化成功，或 `--check` 检查目标文件已完全符合格式；
  - `1`：`--check` 检测到样式差异（源码合法，需格式化）；
  - `2`：参数/文件 IO 错误、`UnsupportedLanguage`、`SyntaxError` 或 **Fail-Closed 契约拒绝**（`--write` 在返回 `2` 时保证**原文件零字节篡改**）。

---

## 2. 目标语言、格式规范版本与完整符合目标

| Parser (`format_by_name`) | 目标语言与格式规范版本 | 当前已闭环支持范围（100% 对齐 `prettier@3.10.1`） | 十二月赛季完整符合目标（验收终态） | 明确排除 / Fail-Closed 拒绝边界 |
| :--- | :--- | :--- | :--- | :--- |
| `json` (`.json`) | **JSON (RFC 8259 / ECMA-404)** | 全部合法 RFC 8259 值、原样科学计数与转义保留、`multiline` 意图保留、空容器/短数组单行内联与超宽折行 | **100% 覆盖 RFC 8259 全子集** | 严格拒绝任何注释与尾随逗号（`SyntaxError` / Exit 2） |
| `jsonc` (`.jsonc`, `tsconfig.json`) | **JSON with Comments (VS Code / TypeScript `tsconfig.json`)** | 文档头尾注释、成员前导注释、同行尾注释、空数组/对象中换行 `//` 悬空注释、`trailingComma` 控制 | 补全空容器单行内联块注释 `[/* c */]` 后达到 **VS Code/tsconfig 通用配置全集** | 键名与冒号之间或冒号与值之间的行内注释（如 `{"a" /* c */: 1}`）显式 Fail-Closed 拒绝 |
| `css` (`.css`) | **CSS Syntax Level 3 + CSS Nesting** | 规则集、多选择器换行、组合器/伪类（`:is()`）、嵌套规则、`@import`/`@media`、`!important`、`--Custom-Prop` 大小写保留、顶层与块内 `/* ... */` 注释 | 补全复杂选择器换行（`:has()`/`:where()`）与 `@keyframes`/`@layer` 等 `@rule` 后达到常用 CSS3 样式表完备子集 | `@rule` 参数/选择器/声明值内部的嵌入式注释（如 `.a { color: /* c */ red; }`）显式 Fail-Closed 拒绝 |
| `html` (`.html`, `.htm`) | **WHATWG HTML5** | `<!doctype>` 大小写保真、空/Void 元素闭合 (`<br />`)、多属性自动折行、引号转义归一化、`<!-- ... -->` 注释、混排行内连续组、内嵌 `<script>`/`<style>` 联合排版 | 补全 `<pre>`/`<textarea>` 原始内容敏感标签与跨块混合边界后达到常用 HTML5 模板完备子集 | `<svg>` / `<math>` SVG 属性特化与 Jinja/Vue/Handlebars 等非标准模板语法拒绝 |
| `js` / `ts` (`.js`, `.mjs`, `.cjs`, `.ts`, `.mts`, `.cts`, 含 `babel` / `typescript`) | **ECMAScript 2024 & TypeScript 5.x 核心子集** | `import`/`export`、变量与复杂嵌套对象/数组解构、`function`/`async`/箭头函数、`if`/`else`/`while`/`for`/`for-of`/`for-in`/`for await...of`/`try-catch-finally`/`switch-case-default`、`class extends`（字段/方法/`get`/`set`）、前/后缀 `++`/`--`、`type`/`interface`/类型标注；独立注释、块内注释、类成员间注释与同行尾注释 | Phase 3 扩充支持 **JSX / TSX**（`.jsx`/`.tsx`）、泛型函数参数（`<T extends U>`）、模板字符串插值表达式及 150+ 官方 Prettier 测试语料 | JSX/TSX（落地前）、Decorators (`@dec`)、CommonJS 混合宏、以及表达式内部/对象内部/参数内/类型标注内/同类成员同行尾注释均显式 Fail-Closed 拒绝 |
| `markdown` (`.md`, `.markdown`) | **CommonMark 0.31.2** | ATX 标题 `#..######` 规范化（含尾部 `#` 清除）、空行压缩、混用 `*`/`+` 无序列表自动拆分与 `-`/`*` 交替、有序列表、围栏代码块（`~~~` -> ```` ``` ````）、分隔线 `***` -> `---`、引用块 `>` | 补全 GFM 表格对齐与有序列表 `tabWidth` 缩进边缘场景后达到 CommonMark 通用文档完备子集 | Frontmatter（YAML/TOML）、MDX 与内联 HTML/数学公式块保留原文边界外输入报错或归属 GFM Phase 3 扩展 |

---

## 3. 编辑器保存与 CI 门禁四重安全不变量

任何被 `moon_prettier` 接受（返回 `Ok` / Exit 0 / Exit 1）的源码必须同时满足以下 4 条自动化验证不变量：

1. **Oracle 逐字符契约一致**：所有契约内测试用例与 `prettier@3.10.1` 逐字符完全一致（当前 `harness/diff_test.mjs`：**72 / 72，100.0%**）。
2. **AST / 数据语义等价与零注释静默丢失**：
   - `json` 解析结果与格式化输出经 `JSON.parse()` 校验 100% 结构与值等价（**9 / 9**）；
   - 所有带注释语言（JSONC、CSS3、HTML5、JS/TS）的输入注释序列与输出注释序列逐条比对 100% 相等（**72 / 72 零丢失**）。
   - **Fail-Closed 保证**：凡未建模位置的注释（如表达式中缀 `1 + /* c */ 2`、对象字面量内 `{ /* c */ a: 1 }`、参数列表 `(1, /* c */ 2)`、类型标注 `x: /* c */ number`、CSS 声明值 `color: /* c */ red;`、JSONC 键值间 `{"a" /* c */: 1}`、JS 同行前置代码块注释 `/* c */ const x = 1;`）一律抛出 `FormatError::SyntaxError`（WASM/JS 返回 `ERR:`，CLI 返回 **Exit 2**），绝不静默丢弃；在 `--write` 模式下遭遇 Reject 时磁盘原文件 **0 字节修改**（`harness/fail_closed_test.mjs`：**12 / 12** + **4 / 4** CLI 门禁实测通过）。
3. **严格幂等性**：`format(format(x)) == format(x)`（**72 / 72**）。
4. **三编译目标零偏差**：`wasm-gc`（101.4 KB）、`js` (ESM) 与 `native` CLI 对全部测试输入与拒绝案例行为完全一致（**72 / 72** 一致 + **12 / 12** 一致拒绝）。

---

## 4. 实测验证输入 / 输出与 Fail-Closed 对照案例（含换行、注释与嵌套结构）

以下案例全部由本仓库实际编译的 `moon_prettier` 与官方 `prettier@3.10.1` 同进程实测对比通过（可运行 `node harness/diff_test.mjs` 与 `node harness/fail_closed_test.mjs` 复现）。

### 案例 1：JSONC（多层嵌套 + 尾随逗号 + 前导/同行尾注释 + `printWidth=42` 自动折行）

- **输入（`--parser jsonc --print-width 42 --trailing-comma none`）**：
```jsonc
// compiler profile
{"compilerOptions":{"target":"ES2024","strict":true,},// target array
"items":["alpha","beta","gamma","delta"]}
```
- **`moon_prettier` 输出（与 `prettier@3.10.1` 逐字符一致）**：
```jsonc
// compiler profile
{
  "compilerOptions": {
    "target": "ES2024",
    "strict": true
  }, // target array
  "items": [
    "alpha",
    "beta",
    "gamma",
    "delta"
  ]
}
```

### 案例 2：CSS3（顶层注释 + `@media` 嵌套 + 块内注释 + 多选择器换行 + 自定义属性 + `!important`）

- **输入（`--parser css`）**：
```css
/* theme */
@media (min-width: 768px){/* card */
.btn,.link{COLOR:#222;--Main-Bg:#fff;margin:0   auto !important}}
```
- **`moon_prettier` 输出（与 `prettier@3.10.1` 逐字符一致）**：
```css
/* theme */
@media (min-width: 768px) {
  /* card */
  .btn,
  .link {
    color: #222;
    --Main-Bg: #fff;
    margin: 0 auto !important;
  }
}
```

### 案例 3：HTML5（文档注释 + 多层嵌套 + 多属性折行 + 混排行内元素 + 内嵌 `<style>`/`<script>` 注释联合格式化）

- **输入（`--parser html`）**：
```html
<!-- widget --><div><section class="hero-section extra-wide-class-one two three four five" id="hero" data-track="main"><p>Hello <b>MoonBit</b></p><input type="text" disabled /><br/></section><style>/* css */
.box{color:red}</style><script>// js
function boot(x){return x+1;}</script></div>
```
- **`moon_prettier` 输出（与 `prettier@3.10.1` 逐字符一致）**：
```html
<!-- widget -->
<div>
  <section
    class="hero-section extra-wide-class-one two three four five"
    id="hero"
    data-track="main"
  >
    <p>Hello <b>MoonBit</b></p>
    <input type="text" disabled /><br />
  </section>
  <style>
    /* css */
    .box {
      color: red;
    }
  </style>
  <script>
    // js
    function boot(x) {
      return x + 1;
    }
  </script>
</div>
```

### 案例 4：TypeScript / JavaScript（嵌套对象解构强制折行 + `try-catch` / `for-of` / `if-else` + 同行尾注释）

- **输入（`--parser ts`）**：
```ts
// config loader
export async function init(cfg:Config):Promise<number>{const {host,port=80,nested:{tls}}=cfg;// unpacked
try{for(const x of [1,2]){if(x===1){return port;}else{continue;}}}catch(err){return 0;}}
```
- **`moon_prettier` 输出（与 `prettier@3.10.1` 逐字符一致）**：
```ts
// config loader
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
      } else {
        continue;
      }
    }
  } catch (err) {
    return 0;
  }
}
```

### 案例 5：Markdown（CommonMark 标题归一化 + 混用列表标记拆分 + 围栏代码块 + 引用）

- **输入（`--parser markdown`）**：
```markdown
#  Release Notes ###

* jsonc
+ css

~~~ts
const ok = true;
~~~

> Built in pure MoonBit.
```
- **`moon_prettier` 输出（与 `prettier@3.10.1` 逐字符一致）**：
```markdown
# Release Notes

- jsonc

* css

```ts
const ok = true;
```

> Built in pure MoonBit.
```

### 案例 6–7：Fail-Closed 门禁拒绝示例（绝不静默丢注释或篡改文件）

- **输入 A（`--parser ts` 含未建模中缀表达式注释）**：
  `const x = 1 + /* keep */ 2;`
  → 返回 **`ERR:`** / CLI **Exit `2`**：
  `SyntaxError(1:15): Unsupported inline comment position (fail-closed to preserve comments)`（`--write` 保持原文件不变）
- **输入 B（`--parser css` 含声明值行内注释）**：
  `.a { color: /* keep */ red; }`
  → 返回 **`ERR:`** / CLI **Exit `2`**：
  `SyntaxError(1:13): Unsupported inline comment inside selector/declaration value (fail-closed to preserve comments)`
