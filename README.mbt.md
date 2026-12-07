# `moon_prettier`

[![CI](https://github.com/breakneo/earn-moonbit-prettier/actions/workflows/stable_check.yml/badge.svg)](https://github.com/breakneo/earn-moonbit-prettier/actions/workflows/stable_check.yml)
[![Playground](https://img.shields.io/badge/Playground-WASM--GC%20vs%20Prettier-7c6df2)](https://breakneo.github.io/earn-moonbit-prettier/)
[![License](https://img.shields.io/badge/License-Apache--2.0-blue.svg)](LICENSE)

纯 MoonBit 实现的 Prettier 兼容多语言代码格式化引擎（零 C FFI），内置 Wadler-Lindig 最优换行打印内核，支持 **JSON（RFC 8259）/ JSONC、CSS3、HTML5、JavaScript / TypeScript、Markdown（CommonMark）**，可同时编译至 **WASM-GC（101.4 KB）**、**JS (ESM)** 与 **Native Async CLI**。面向编辑器保存与 CI 门禁提供 **Fail-Closed 零静默丢注释契约**（完整规格见 [docs/COMPATIBILITY_CONTRACT.md](docs/COMPATIBILITY_CONTRACT.md)）。

## 为什么做 `moon_prettier`

- **填补 `mooncakes.io` 空白**：MoonBit 生态已有编辑器（`codemirror`）、CSS 工具（`tailwindcss`）与单格式打印库，但缺少一套对齐 Prettier 行为的跨语言前端代码格式化引擎。
- **极小 WASM 体积与高吞吐**：基于 MoonBit 1.0 + JS String Builtins 编译的 `wasm-gc` 发布产物仅 **101.4 KB**（对比浏览器端 `prettier@3.10.1` Standalone + 6 语言插件 **2.06 MB**）；在 Node.js v24 同进程实测中，**WASM-GC 产物达到官方 Prettier 3.10.1 的 5.94×–15.71×**，JS 产物达到 **2.78×–8.44×** 加速（详见 [docs/VERIFICATION.md](docs/VERIFICATION.md)）。
- **契约完备与 Fail-Closed 双重门禁**：以 `prettier@3.10.1` 为 Oracle，**72/72（100%）逐字符一致**、**72/72 幂等**、**72/72 三端（`native`/`js`/`wasm-gc`）零偏差**、**72/72 零注释丢失**；任何未建模行内注释或超界语法在三端均通过 **12/12 Fail-Closed 门禁**显式拒识（CLI 返回 Exit `2` 绝不静默丢注释或篡改文件）。

## 在线对比 Playground

- **线上地址**：[breakneo.github.io/earn-moonbit-prettier](https://breakneo.github.io/earn-moonbit-prettier/)（随 `main` 分支通过 `.github/workflows/pages.yml` 自动构建发布）。
- **核心特性**：浏览器优先原生加载 **101.4 KB WASM-GC**（基于 JS String Builtins；不支持的浏览器自动降级至 JS ESM），与自托管、零外部 CDN 依赖的官方 Prettier 3.10.1 **三栏并排实时对比**，支持行级差异高亮与一键核验 7 语言预设。
- **本地预览**：

```bash
moon build --release --target wasm-gc && moon build --release --target js
(cd harness && npm ci)
node playground/build_site.mjs && node playground/verify_site.mjs
npx --yes serve playground/dist
```

## 快速上手（可执行文档示例）

以下示例会随 `moon test` 自动编译与执行校验：

```mbt check
///|
test "format JSON, CSS, HTML, TypeScript and Markdown" {
  let json_out = @moon_prettier.format_by_name(
    "{\"name\":\"moon_prettier\",\"tags\":[\"wasm\",\"native\"]}", "package.json",
  )
  assert_eq(
    json_out, "{ \"name\": \"moon_prettier\", \"tags\": [\"wasm\", \"native\"] }\n",
  )

  let css_out = @moon_prettier.format_by_name(
    ".btn,.link{COLOR:#fff;margin:0   auto}", "style.css",
  )
  assert_eq(css_out, ".btn,\n.link {\n  color: #fff;\n  margin: 0 auto;\n}\n")

  let html_out = @moon_prettier.format_by_name(
    "<DIV class='card'><p>Hello <b>MoonBit</b></p><br></DIV>", "index.html",
  )
  assert_eq(
    html_out, "<div class=\"card\">\n  <p>Hello <b>MoonBit</b></p>\n  <br />\n</div>\n",
  )

  let ts_out = @moon_prettier.format(
    "class App{async run({id}:User){for(const x of [id])return x;}}",
    TypeScript,
    options={ ..@moon_prettier.FormatOptions::default(), semi: false, },
  )
  assert_eq(
    ts_out, "class App {\n  async run({ id }: User) {\n    for (const x of [id]) return x\n  }\n}\n",
  )

  assert_true(@moon_prettier.check(html_out, Html))
}
```

## 包结构

| 包路径 | 职责 |
| :--- | :--- |
| `breakneo/moon_prettier` | 统一入口 `format` / `format_by_name` / `check`、`FormatOptions`、`FormatError` |
| `breakneo/moon_prettier/doc` | Wadler-Lindig Doc IR（`Group` / `Indent` / `IfBreak` / `LineSuffix` / `Fill`）与迭代式打印器 |
| `breakneo/moon_prettier/json` | 保注释 JSON / JSONC 词法、语法解析与 Prettier 兼容打印 |
| `breakneo/moon_prettier/css` | CSS3 规则/嵌套/`@rule`/`!important`/注释解析与打印 |
| `breakneo/moon_prettier/html` | HTML5 Void 标签、内联混排、`<!doctype>` 与内嵌 `<script>`/`<style>` 联合格式化 |
| `breakneo/moon_prettier/js` | JS / TS 词法、Pratt 表达式、控制流（`for`/`switch`/`try`）、`class`、解构与更新运算符 |
| `breakneo/moon_prettier/markdown` | CommonMark 块级解析与 Prettier 兼容 Markdown 打印 |
| `breakneo/moon_prettier/cmd/main` | 基于 MoonBit 1.0 `core/async` 的 Native CLI（支持文件/stdin/`--check`/`--write`） |
| `breakneo/moon_prettier/wasm` | `foreign_library` 导出层，编译为 `wasm-gc`（98.5 KB）与 `js` (ESM) |

## 构建、测试与差分验证

```bash
# 全目标零警告检查与单元测试
moon check --deny-warn --target wasm-gc
moon check --deny-warn --target js
moon check --deny-warn --target native
moon test --target wasm-gc && moon test --target js && moon test --target native

# 编译发布产物并预检 mooncakes.io 发包清单
moon build --release --target wasm-gc
moon build --release --target js
moon build --release --target native
moon package --list

# 运行官方 Prettier 差分测试、Fail-Closed 门禁与性能基准
(cd harness && npm ci && npm run diff && npm run gate && npm run bench)

# 构建并校验零 CDN Playground 静态站
node playground/build_site.mjs && node playground/verify_site.mjs
```

### CLI 使用示例与三态退出码

CLI 退出码：`0` 格式化成功 / `--check` 无样式差异；`1` `--check` 存在格式差异；`2` 语法错误 / Fail-Closed 拒绝 / IO 错误（`--write` 遇错时原文件零修改）。

```bash
echo 'const x={a:1,b:2};' | ./_build/native/release/build/cmd/main/main.exe --parser js --single-quote --no-semi
./_build/native/release/build/cmd/main/main.exe --check src/app.ts
```

## 开源协议与参考声明

- **自有代码与发包范围（Apache-2.0）**：本项目 `moon_prettier` 核心库、CLI 与 WASM/JS 产物基于 [**Apache-2.0**](LICENSE) 协议开源；所有词法、语法解析、Wadler-Lindig 布局算法与打印机均使用 MoonBit 原生从零编写，不包含复制自 Prettier 源码的代码。
- **差分测试与在线 Playground 再分发声明（MIT + Third-Party Notices）**：
  - `harness/` 仅将 `prettier@3.10.1` 作为本地与 CI 对比测试的 `devDependency`（不随代码库或 `mooncakes.io` 包分发）；
  - 在线对比 Playground（由 `playground/build_site.mjs` 与 `.github/workflows/pages.yml` 部署至 GitHub Pages）再分发锁定的 `prettier@3.10.1`（`standalone.mjs` 与 6 个语言插件）时，按上游 **MIT License** 要求原样携带并公开提供 [`vendor/prettier/LICENSE`](https://breakneo.github.io/earn-moonbit-prettier/vendor/prettier/LICENSE) 与 [`vendor/prettier/THIRD-PARTY-NOTICES.md`](https://breakneo.github.io/earn-moonbit-prettier/vendor/prettier/THIRD-PARTY-NOTICES.md)，在全部 7 个再分发 `.mjs` 文件头部内嵌完整 MIT 版权与授权正文，并在 Playground 页面页脚显式声明（完整许可边界与逐字原文见 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)）。
