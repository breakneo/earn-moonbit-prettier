# Verification, Differential Testing & Benchmark Report

本文档记录 `moon_prettier` 针对官方 **Prettier 3.x** 建立的自动化验证闭环，包括差分测试（Differential Testing）、幂等性校验、多目标一致性（`wasm-gc` / `js` / `native`）与真实性能/体积基准。

## 1. 差分测试闭环与实测捕获的 5 类缺陷

使用 `harness/diff_test.mjs` 以官方 `prettier@3.x` 作为参考预言机（Oracle），覆盖 JSON、JSONC、CSS、JavaScript、TypeScript 与 Markdown 共 31 组跨选项测试用例，同时校验：
1. **Exact Prettier Match**：`moon_prettier` 输出与 `prettier.format()` 逐字符一致；
2. **Idempotency**：`format(format(x)) === format(x)`；
3. **Cross-Target Parity**：Native CLI（`moon build --release --target native`）与 JS 产物（`moon build --release --target js`）输出完全一致。

### 首轮运行 vs 修复后对比

| 指标 | 首轮实测 | 修复后实测 |
| :--- | :---: | :---: |
| Exact Prettier Match | 21 / 31 (67.7%) | **31 / 31 (100.0%)** |
| Idempotency Pass | 31 / 31 (100.0%) | **31 / 31 (100.0%)** |
| Native == JS Parity | 29 / 31 (93.5%) | **31 / 31 (100.0%)** |
| `moon test`（`wasm-gc` / `js` / `native`） | 24 / 24 | **24 / 24 全绿** |

### Harness 实测捕获并修复的 5 类真实行为差异

1. **JSON 对象单行/多行意图规则**：初版强制展开所有非空 JSON 对象，差分测试捕获 `{"a":{"b":{"c":1}}}` 与官方输出不一致。修正为解析阶段记录 `{` 后首行换行意图 `multiline`，打印阶段结合 `@doc.group` 按 `print_width` 决定单行或展开。
2. **JSON 短对象数组内联规则**：初版无条件展开对象数组 `[{"id":1},{"id":2}]`，差分测试捕获官方输出允许在 `print_width` 内单行排版 `[{ "id": 1 }, { "id": 2 }]`，移除过严的数组强制展开条件。
3. **JSONC 尾随逗号与多目标参数一致性**：差分测试同时捕获 `Native == JS` 在 JSONC 上出现 2 例偏差，根因是顶层 `FormatOptions` 将 `Es5` 误映射为 JSONC 尾随逗号开启，而 CLI 侧传了 `none`。统一为仅在 `TrailingComma::All` 时对 JSONC 输出尾随逗号，多目标一致性立即回归 31/31。
4. **CSS 多选择器强制换行与 `@import` 间距**：初版按列宽决定多选择器是否换行并在 `@import` 后强制空行；差分测试捕获 Prettier 3.x 对多选择器始终逐行换行（`.btn,\n.link {`），且语句型 `@import` 与后续规则间不强插多余空行。
5. **Markdown 混用列表标记拆分规则**：初版将紧邻的 `* alpha` 与 `+ beta` 合并为同一列表；差分测试捕获 Prettier 遵循 CommonMark 规范将其视为两个相邻无序列表，并在相邻无序列表间交替使用 `-` 与 `*` 标记以避免二次解析合并。

## 2. 性能与产物体积实测基准（Apple Silicon macOS, MoonBit 1.0 RC1）

运行 `cd harness && npm run bench` 实测结果（同一 Node.js v24 进程内对比 `moon_prettier` JS 产物与官方 `prettier@3.x`）：

| 基准场景 | 输入大小 | 轮次 | Official Prettier 3.x | `moon_prettier` (JS target) | 相对加速比 |
| :--- | :---: | :---: | :---: | :---: | :---: |
| JSON（60 个对象） | 4,659 B | 60 | 106.4 ms | **37.2 ms** | **2.86×** |
| CSS（50 条多选择器规则） | 5,429 B | 60 | 406.9 ms | **44.8 ms** | **9.08×** |
| JS（40 个函数） | 5,220 B | 60 | 149.0 ms | **50.9 ms** | **2.93×** |

### 多目标发布产物体积实测

| 目标产物 | 文件路径 | 实测大小 |
| :--- | :--- | :---: |
| **WASM-GC（含 JS String Builtins）** | `_build/wasm-gc/release/build/wasm/wasm.wasm` | **71.9 KB** |
| **JS (ESM)** | `_build/js/release/build/wasm/wasm.js` | **430.0 KB** |
| **Native CLI（零 C FFI）** | `_build/native/release/build/cmd/main/main.exe` | **837.3 KB** |

## 3. 复现命令

```bash
moon check --deny-warn --target wasm-gc
moon check --deny-warn --target js
moon check --deny-warn --target native
moon test --target wasm-gc && moon test --target js && moon test --target native
moon build --release --target wasm-gc
moon build --release --target js
moon build --release --target native
cd harness && npm install && npm run diff && npm run bench
```
