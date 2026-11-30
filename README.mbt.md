# `moon_prettier`

纯 MoonBit 实现的 Prettier 兼容多语言代码格式化引擎（零 C FFI），内置 Wadler-Lindig 最优换行打印内核，支持 **JSON / JSONC、CSS、HTML5、JavaScript / TypeScript、Markdown**，可同时编译至 **WASM-GC（98.5 KB）**、**JS (ESM)** 与 **Native Async CLI**。

## 为什么做 `moon_prettier`

- **填补 `mooncakes.io` 空白**：MoonBit 生态已有编辑器（`codemirror`）、CSS 工具（`tailwindcss`）与单格式打印库，但缺少一套对齐 Prettier 行为的跨语言前端代码格式化引擎。
- **极小 WASM 体积与高吞吐**：基于 MoonBit 1.0 + JS String Builtins 编译的 `wasm-gc` 发布产物仅 **98.5 KB**；在 Node.js 实测中，JS 编译产物相比官方 Prettier 3.x 达到 **2.65×–9.47×** 加速（详见 [docs/VERIFICATION.md](docs/VERIFICATION.md)）。
- **可复现的差分验证闭环**：以官方 `prettier@3.x` 为 Oracle，58 组跨语言/跨选项差分测试 **58/58（100%）逐字符一致**，**58/58 幂等**，**Native 与 JS 产物 58/58 零偏差**。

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

# 运行官方 Prettier 差分测试与性能基准
cd harness && npm install && npm run diff && npm run bench
```

### CLI 使用示例

```bash
echo 'const x={a:1,b:2};' | ./_build/native/release/build/cmd/main/main.exe --parser js --single-quote --no-semi
./_build/native/release/build/cmd/main/main.exe --check src/app.ts
```

## 开源协议与参考声明

- 本项目基于 **Apache-2.0** 协议开源。
- 格式化行为规范参考开源项目 [Prettier](https://github.com/prettier/prettier)（MIT License），所有词法、语法解析、Wadler-Lindig 布局算法与打印机均使用 MoonBit 原生从零编写。
