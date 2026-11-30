# Verification, Differential Testing & Benchmark Report

本文档记录 `moon_prettier` 针对官方 **Prettier 3.x** 建立的自动化验证闭环，包括跨语言差分测试（Differential Testing）、幂等性校验、多目标一致性（`wasm-gc` / `js` / `native`）与真实性能/体积基准。

## 1. 差分测试闭环与实测捕获的 7 类缺陷

使用 `harness/diff_test.mjs` 以官方 `prettier@3.x` 作为参考预言机（Oracle），覆盖 JSON、JSONC、CSS、HTML5、JavaScript、TypeScript 与 Markdown 共 **58 组**跨选项测试用例，同时校验：
1. **Exact Prettier Match**：`moon_prettier` 输出与 `prettier.format()` 逐字符一致；
2. **Idempotency**：`format(format(x)) === format(x)`；
3. **Cross-Target Parity**：Native CLI（`native`）、JS 产物（`js`）与 WASM-GC 产物（`wasm-gc`，含 JS String Builtins）三端输出完全一致。

### Phase 1 与 Phase 2 验证汇总

| 阶段 | 用例规模 | 首轮捕获 | 修复后 Exact Match | Idempotency | Native == JS == WASM-GC | `moon test` |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| Phase 1（基础 4 语言） | 31 组 | 21 / 31 (67.7%) | **31 / 31 (100.0%)** | 31 / 31 | 31 / 31 | 25 / 25 |
| Phase 2（扩展 JS/TS + HTML5） | **58 组** | 56 / 58 (96.6%) | **58 / 58 (100.0%)** | **58 / 58** | **58 / 58** | **30 / 30 全绿** |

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
| JSON（60 个对象） | 4,659 B | 60 | 304.6 ms | 107.0 ms (2.85×) | **29.9 ms** | **10.20×** |
| CSS（50 条多选择器规则） | 5,429 B | 60 | 944.8 ms | 116.0 ms (8.14×) | **63.9 ms** | **14.79×** |
| HTML（40 组嵌套卡片） | 5,211 B | 60 | 775.6 ms | 106.4 ms (7.29×) | **61.0 ms** | **12.72×** |
| JS（40 个函数） | 5,220 B | 60 | 449.2 ms | 125.6 ms (3.58×) | **38.0 ms** | **11.83×** |

### 多目标发布产物体积实测

| 目标产物 | 文件路径 | 实测大小 |
| :--- | :--- | :---: |
| **WASM-GC（含 JS String Builtins）** | `_build/wasm-gc/release/build/wasm/wasm.wasm` | **98.5 KB** |
| **JS (ESM)** | `_build/js/release/build/wasm/wasm.js` | **584.9 KB** |
| **Native CLI（零 C FFI）** | `_build/native/release/build/cmd/main/main.exe` | **926.7 KB** |
| **对比基准：Prettier Standalone + 6 语言插件** | `playground/dist/vendor/prettier/` | **2.06 MB** |

## 3. 复现命令与发包预检

```bash
moon fmt --check
moon check --deny-warn --target wasm-gc
moon check --deny-warn --target js
moon check --deny-warn --target native
moon test --target wasm-gc && moon test --target js && moon test --target native
moon build --release --target wasm-gc && moon build --release --target js && moon build --release --target native
(cd harness && npm ci && npm run diff && npm run bench)
node playground/build_site.mjs && node playground/verify_site.mjs
moon package --list
```
