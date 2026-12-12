# `moon_prettier`

[![Live Playground](https://img.shields.io/badge/Live_Playground-prettier.breakneo.cv-0f3d99?style=flat-square)](https://prettier.breakneo.cv)
[![CI](https://github.com/breakneo/earn-moonbit-prettier/actions/workflows/stable_check.yml/badge.svg)](https://github.com/breakneo/earn-moonbit-prettier/actions/workflows/stable_check.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-blue?style=flat-square)](LICENSE)

> **Live WASM-GC vs Prettier 3.10.1 Playground**: [https://prettier.breakneo.cv](https://prettier.breakneo.cv) · **Bundle Size**: `101.4 KB` WASM-GC vs `2.06 MB` Prettier (`~20×` smaller) · **Speed**: `5.94×–15.71×` faster in Node.js v24

A Prettier-compatible multi-language code formatter written from scratch in pure **MoonBit** (zero C FFI), built on a Wadler-Lindig optimal line-breaking engine supporting **JSON (RFC 8259) / JSONC, CSS3, HTML5, JavaScript / TypeScript, and Markdown (CommonMark)**. Compiles cleanly to **WASM-GC (`101.4 KB`)**, **JS (ESM)**, and **Native Async CLI** with a strict **Fail-Closed zero-silent-comment-loss contract** ([docs/COMPATIBILITY_CONTRACT.md](docs/COMPATIBILITY_CONTRACT.md)).

纯 MoonBit 实现的 Prettier 兼容多语言代码格式化引擎（零 C FFI），内置 Wadler-Lindig 最优换行打印内核，支持 **JSON / JSONC、CSS3、HTML5、JavaScript / TypeScript、Markdown**，可同时编译至 **WASM-GC（101.4 KB）**、**JS (ESM)** 与 **Native Async CLI**，面向编辑器保存与 CI 门禁提供 **Fail-Closed 零静默丢注释契约**。

## Highlights & Verified Benchmarks

- **20× Smaller WASM-GC & Up to 15.7× Faster**: Compiled with MoonBit 1.0 + JS String Builtins, the `wasm-gc` artifact is **101.4 KB** (vs **2.06 MB** for `prettier@3.10.1` Standalone + 6 plugins). In Node.js v24 same-process benchmarks, **WASM-GC runs `5.94×–15.71×` faster** than official Prettier 3.10.1, and the JS (ESM) target runs **`2.78×–8.44×` faster** ([docs/VERIFICATION.md](docs/VERIFICATION.md)).
- **100% Differential Conformance + Fail-Closed Safety**: Tested against `prettier@3.10.1` as oracle — **72/72 (100%) byte-identical**, **72/72 idempotent**, **72/72 zero drift across `native` / `js` / `wasm-gc`**, and **72/72 zero comment loss**. Any unmodeled inline comment or unsupported syntax is rejected explicitly across all 3 targets (**12/12 Fail-Closed gates**, CLI exit code `2` with zero file mutation under `--write`).
- **Interactive Side-by-Side Playground**: Try **[https://prettier.breakneo.cv](https://prettier.breakneo.cv)** (mirror: [breakneo.github.io/earn-moonbit-prettier](https://breakneo.github.io/earn-moonbit-prettier/)) — loads the native 101.4 KB WASM-GC binary directly in your browser alongside self-hosted, zero-CDN Prettier 3.10.1 with line-level diff highlighting and 7 language presets.

## Local Playground Preview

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
| `breakneo/moon_prettier/wasm` | `foreign_library` 导出层，编译为 `wasm-gc`（101.4 KB）与 `js` (ESM) |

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
  - 在线对比 Playground（由 `playground/build_site.mjs` 构建部署至 [prettier.breakneo.cv](https://prettier.breakneo.cv) 与 GitHub Pages）再分发锁定的 `prettier@3.10.1`（`standalone.mjs` 与 6 个语言插件）时，按上游 **MIT License** 要求原样携带并公开提供 [`vendor/prettier/LICENSE`](https://breakneo.github.io/earn-moonbit-prettier/vendor/prettier/LICENSE) 与 [`vendor/prettier/THIRD-PARTY-NOTICES.md`](https://breakneo.github.io/earn-moonbit-prettier/vendor/prettier/THIRD-PARTY-NOTICES.md)，在全部 7 个再分发 `.mjs` 文件头部内嵌完整 MIT 版权与授权正文，并在 Playground 页面页脚显式声明（完整许可边界与逐字原文见 [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md)）。
