# Third-Party Licenses & Redistribution Notices

本文件明确区分 `breakneo/moon_prettier` 自有源代码与测试/Playground 场景下引用或再分发的第三方软件的许可边界与保留义务。

---

## 1. 许可边界划分（自有源码 vs 测试依赖 vs Playground 再分发）

1. **自有 MoonBit 源代码与发布包（Apache-2.0）**
   - 范围：根目录及 `doc/`、`json/`、`css/`、`html/`、`js/`、`markdown/`、`cmd/main/`、`wasm/` 下的全部 MoonBit 源码、CLI 及 `wasm-gc` / `js` 编译产物，以及发布至 `mooncakes.io` 的模块包（`breakneo/moon_prettier`）。
   - 许可：**Apache License, Version 2.0**（见根目录 [`LICENSE`](LICENSE)）。
   - 声明：上述代码全部采用纯 MoonBit（零 C FFI）从零编写，参考了 Prettier 的外部格式化输出规范，不包含任何复制或改自 Prettier 源码的代码。

2. **本地与 CI 差分测试依赖（不随代码库或 `mooncakes.io` 分发）**
   - 范围：`harness/package.json` 与 `harness/package-lock.json` 中声明的 `devDependencies.prettier`（精确锁定为 `prettier@3.10.1`）。
   - 许可：**MIT License**。仅在开发者本地或 GitHub Actions CI 中通过 `npm ci` 安装用于 Oracle 差分测试与性能对比，已通过 `.gitignore` 排除出 Git 仓库与 `moon package` 发布包。

3. **GitHub Pages Playground 静态站再分发（MIT + Bundled Notices）**
   - 范围：由 [`playground/build_site.mjs`](playground/build_site.mjs) 构建并经 [`.github/workflows/pages.yml`](.github/workflows/pages.yml) 部署至 GitHub Pages（`https://breakneo.github.io/earn-moonbit-prettier/`）的静态站点产物 `playground/dist/vendor/prettier/`：
     - `vendor/prettier/standalone.mjs`
     - `vendor/prettier/plugins/babel.mjs`
     - `vendor/prettier/plugins/estree.mjs`
     - `vendor/prettier/plugins/typescript.mjs`
     - `vendor/prettier/plugins/postcss.mjs`
     - `vendor/prettier/plugins/html.mjs`
     - `vendor/prettier/plugins/markdown.mjs`
   - 许可：**MIT License**（`prettier@3.10.1`）及其上游打包声明的第三方依赖许可（`MIT`、`BlueOak-1.0.0`、`ISC`、`BSD-3-Clause`、`Apache-2.0`、`BSD-2-Clause`）。

---

## 2. 再分发保留与自动化校验机制

为严格履行 `prettier@3.10.1` MIT 许可证中「上述版权声明和本许可声明应包含在软件的所有副本或实质性部分中」的保留条件，本项目在构建、页面与 CI 门禁中落实四重控制：

1. **原样携带上游许可文件**：`playground/build_site.mjs` 每次构建静态站时，从 `harness/node_modules/prettier/` 原样逐字节复制 `LICENSE` 至 `playground/dist/vendor/prettier/LICENSE`，原样复制 `THIRD-PARTY-NOTICES.md` 至 `playground/dist/vendor/prettier/THIRD-PARTY-NOTICES.md`，并复制根目录 `LICENSE` 至 `playground/dist/LICENSE`。
2. **全部分发 JS 文件头部内嵌 MIT 声明**：`playground/build_site.mjs` 为全部 7 个再分发 `.mjs` 文件头部统一注入 `/*! ... */` 法律声明注释，内含 `Prettier v3.10.1`、`@license MIT`、`./LICENSE` / `../LICENSE` 与 `THIRD-PARTY-NOTICES.md` 相对路径指针及下方完整 MIT 原文。
3. **页面永久版权栏与完整正文**：[`playground/index.html`](playground/index.html) 页脚永久展示自身 `Apache-2.0` 与 Prettier 3.10.1 `MIT` 版权归属、直链及可展开的完整 MIT 版权与授权正文。
4. **CI 字节级合规门禁**：[`playground/verify_site.mjs`](playground/verify_site.mjs)（同时运行于 `stable_check.yml` 与 `pages.yml`）强制校验：
   - `dist/LICENSE`、`dist/vendor/prettier/LICENSE`、`dist/vendor/prettier/THIRD-PARTY-NOTICES.md` 与源文件逐字节完全一致；
   - 7/7 个 `.mjs` 产物均以包含完整 MIT 声明的 `/*! ... */` 注释开头；
   - `dist/index.html` 包含完整版权与链接；
   - 本地临时 HTTP 服务对 `/LICENSE`、`/vendor/prettier/LICENSE`、`/vendor/prettier/THIRD-PARTY-NOTICES.md` 全部返回 `200 OK`。

---

## 3. Prettier 3.10.1 上游 MIT 许可证全文（Verbatim）

- 上游包与版本：`prettier@3.10.1`
- 上游仓库：<https://github.com/prettier/prettier>
- 上游官方许可页：<https://unpkg.com/prettier@3.10.1/LICENSE>
- 线上静态站直链：
  - <https://breakneo.github.io/earn-moonbit-prettier/vendor/prettier/LICENSE>
  - <https://breakneo.github.io/earn-moonbit-prettier/vendor/prettier/THIRD-PARTY-NOTICES.md>

```text
Copyright © James Long and contributors

Permission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the "Software"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
```
