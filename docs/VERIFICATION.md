# Verification, Differential Testing & Benchmark Report

本文档记录 `moon_prettier` 针对官方 **Prettier 3.x** 建立的自动化验证闭环，包括跨语言差分测试（Differential Testing）、幂等性校验、多目标一致性（`wasm-gc` / `js` / `native`）与真实性能/体积基准。

## 1. 差分测试闭环与实测捕获的 7 类缺陷

使用 `harness/diff_test.mjs` 与 `harness/fail_closed_test.mjs` 以官方 `prettier@3.10.1` 作为参考预言机（Oracle），覆盖 JSON（RFC 8259）、JSONC、CSS3、HTML5、JavaScript/TypeScript 与 Markdown 共 **72 组**正向复杂测试 + **12 组** Fail-Closed 拒绝测试，校验详细兼容契约（[docs/COMPATIBILITY_CONTRACT.md](COMPATIBILITY_CONTRACT.md)）：
1. **Exact Prettier Match**：`moon_prettier` 输出与 `prettier.format()` 逐字符一致；
2. **Idempotency**：`format(format(x)) === format(x)`；
3. **Cross-Target Parity**：Native CLI（`native`）、JS 产物（`js`）与 WASM-GC 产物（`wasm-gc`，含 JS String Builtins）三端输出完全一致；
4. **语义等价与零注释丢失 + Fail-Closed 门禁**：JSON `JSON.parse` 结构等价（9/9）、72/72 全量零注释丢失；12 组超界/内联注释输入三端一致 Reject（CLI 退出码 `2`，`--write` 原文件零篡改）。

### Phase 1、Phase 2 与契约加固验证汇总

| 阶段 | 用例规模 | Exact Match | Idempotency | Native == JS == WASM-GC | 语义/注释不变量 & Fail-Closed | `moon test` |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| Phase 1（基础 4 语言） | 31 组 | **31 / 31 (100.0%)** | 31 / 31 | 31 / 31 | — | 25 / 25 |
| Phase 2（扩展 JS/TS + HTML5） | 58 组 | **58 / 58 (100.0%)** | 58 / 58 | 58 / 58 | — | 30 / 30 |
| Phase 2+（Fail-Closed & 契约加固） | **72 + 12 组** | **72 / 72 (100.0%)** | **72 / 72** | **72 / 72** | **9/9 JSON + 72/72 零丢注释 + 12/12 拒识 + 4/4 CLI 门禁** | **33 / 33 全绿** |

### Harness 实测捕获并修复的 7 类真实行为差异

1. **JSON 对象单行/多行意图规则**：初版强制展开非空对象；差分测试捕获 `{"a":{"b":{"c":1}}}` 差异后改为解析阶段记录首行换行意图 `multiline`，结合 `@doc.group` 按 `print_width` 展开。
2. **JSON 短对象数组内联规则**：初版无条件展开对象数组 `[{"id":1},{"id":2}]`；差分测试捕获官方允许在 `print_width` 内单行排版后放开限制。
3. **JSONC 尾随逗号与多目标参数一致性**：差分测试捕获 CLI 与 JS 在 JSONC 的 2 例偏差，统一为仅 `TrailingComma::All` 时对 JSONC 输出尾随逗号。
4. **CSS 多选择器强制换行与 `@import` 间距**：修正多选择器始终逐行换行（`.btn,\n.link {`），且 `@import` 与后续规则间不强插多余空行。
5. **Markdown 混用列表标记拆分规则**：将相邻不同标记（`*` 与 `+`）拆分为独立无序列表并交替使用 `-` 与 `*`。
6. **JS 对象解构含嵌套模式时的强制展开**：Phase 2 差分集捕获 `const { host, port = 80, nested: { tls } } = cfg;` 时官方 Prettier 会因嵌套解构强制多行展开并附尾随逗号；升级 `binding_to_doc` 识别嵌套 `{`/`[` 并设置 `should_break=true`。
7. **HTML5 混排子节点连续行内元素分组**：Phase 2 差分集捕获 `<div><p>...</p><input /><br /></div>` 时官方 Prettier 将相邻行内元素 `<input /><br />` 合并为连续行内组同行排版；修正 `html/printer.mbt` 按连续 `is_inline_node` 切片并用 `@doc.group` 排版。

## 2. 性能与产物体积实测基准（Apple Silicon macOS, MoonBit 1.0 RC1, Node.js v24）

运行 `cd harness && npm run bench` 实测结果（同一 Node.js v24 进程内对比 `moon_prettier` JS / WASM-GC 产物与官方 `prettier@3.10.1`）：

| 基准场景 | 输入大小 | 轮次 | Official Prettier | `moon_prettier` (JS) | `moon_prettier` (WASM-GC) | WASM-GC 加速比 |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| JSON（60 个对象） | 4,659 B | 60 | 104.1 ms | 37.4 ms (2.78×) | **17.5 ms** | **5.94×** |
| CSS（50 条多选择器规则） | 5,429 B | 60 | 425.0 ms | 50.4 ms (8.44×) | **27.1 ms** | **15.71×** |
| HTML（40 组嵌套卡片） | 5,211 B | 60 | 227.3 ms | 43.6 ms (5.21×) | **23.5 ms** | **9.65×** |
| JS（40 个函数） | 5,220 B | 60 | 153.2 ms | 54.4 ms (2.81×) | **22.4 ms** | **6.84×** |

### 多目标发布产物体积实测

| 目标产物 | 文件路径 | 实测大小 |
| :--- | :--- | :---: |
| **WASM-GC（含 JS String Builtins）** | `_build/wasm-gc/release/build/wasm/wasm.wasm` | **101.4 KB** |
| **JS (ESM)** | `_build/js/release/build/wasm/wasm.js` | **600.1 KB** |
| **Native CLI（零 C FFI）** | `_build/native/release/build/cmd/main/main.exe` | **943.5 KB** |
| **对比基准：Prettier Standalone + 6 语言插件** | `playground/dist/vendor/prettier/` | **2.06 MB** |

## 3. 复现命令与发包预检

```bash
moon fmt --check
moon check --deny-warn --target wasm-gc
moon check --deny-warn --target js
moon check --deny-warn --target native
moon test --target wasm-gc && moon test --target js && moon test --target native
moon build --release --target wasm-gc && moon build --release --target js && moon build --release --target native
(cd harness && npm ci && npm run diff && npm run gate && npm run bench)
node playground/build_site.mjs && node playground/verify_site.mjs
moon package --list
```
