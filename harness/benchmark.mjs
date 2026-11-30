import * as prettier from "prettier";
import { performance } from "node:perf_hooks";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, "..");
const moonJs = await import(
  path.join(rootDir, "_build/js/release/build/wasm/wasm.js")
);
const wasmPath = path.join(rootDir, "_build/wasm-gc/release/build/wasm/wasm.wasm");
const wasmBytes = fs.readFileSync(wasmPath);
const { instance: wasmInstance } = await WebAssembly.instantiate(
  wasmBytes,
  {},
  { builtins: ["js-string"], importedStringConstants: "_" }
);
const moonWasm = wasmInstance.exports;

// 构造中等规模真实样本（JSON / CSS / JS）
const jsonItems = [];
for (let i = 0; i < 60; i++) {
  jsonItems.push(
    `{"id":${i},"name":"pkg-${i}","tags":["wasm","moonbit","prettier"],"active":${i % 2 === 0}}`
  );
}
const sampleJson = `{"version":"1.0.0","items":[${jsonItems.join(",")}]}`;

const cssRules = [];
for (let i = 0; i < 50; i++) {
  cssRules.push(
    `.card-${i}, .panel-${i} { color: #222; background: rgb(240, 244, 248); padding: 12px 16px; border-radius: 8px; }`
  );
}
const sampleCss = cssRules.join("\n");

const jsFuncs = [];
for (let i = 0; i < 40; i++) {
  jsFuncs.push(
    `export function compute${i}(a, b) { const res = a * ${i + 1} + b; return res > 100 ? { ok: true, value: res } : { ok: false, value: 0 }; }`
  );
}
const sampleJs = jsFuncs.join("\n");

const htmlCards = [];
for (let i = 0; i < 40; i++) {
  htmlCards.push(
    `<div class="card" id="card-${i}" data-index="${i}"><h2>Title ${i}</h2><p>Hello <b>MoonBit</b> world</p><img src="a.png" alt="pic"></div>`
  );
}
const sampleHtml = `<!DOCTYPE html><html><body>${htmlCards.join("")}</body></html>`;

async function benchSuite(label, parser, prettierParser, code, rounds) {
  // warmup
  await prettier.format(code, { parser: prettierParser });
  moonJs.format_code(code, parser, 80, 2, false, true);
  moonWasm.format_code(code, parser, 80, 2, false, true);

  const t0 = performance.now();
  for (let i = 0; i < rounds; i++) {
    await prettier.format(code, { parser: prettierParser });
  }
  const prettierMs = performance.now() - t0;

  const t1 = performance.now();
  for (let i = 0; i < rounds; i++) {
    const out = moonJs.format_code(code, parser, 80, 2, false, true);
    if (!out.startsWith("OK:")) throw new Error(out);
  }
  const moonJsMs = performance.now() - t1;

  const t2 = performance.now();
  for (let i = 0; i < rounds; i++) {
    const out = moonWasm.format_code(code, parser, 80, 2, false, true);
    if (!out.startsWith("OK:")) throw new Error(out);
  }
  const moonWasmMs = performance.now() - t2;

  const jsSpeedup = prettierMs / moonJsMs;
  const wasmSpeedup = prettierMs / moonWasmMs;
  console.log(
    `${label.padEnd(14)} | bytes=${String(code.length).padStart(5)} | rounds=${rounds} | Prettier=${prettierMs.toFixed(1).padStart(7)}ms | JS=${moonJsMs.toFixed(1).padStart(6)}ms (${jsSpeedup.toFixed(2)}x) | WASM-GC=${moonWasmMs.toFixed(1).padStart(6)}ms (${wasmSpeedup.toFixed(2)}x)`
  );
}

console.log("=== Throughput Benchmark (moon_prettier JS & WASM-GC vs Official Prettier 3.x) ===");
await benchSuite("JSON (60 obj)", "json", "json", sampleJson, 60);
await benchSuite("CSS (50 rule)", "css", "css", sampleCss, 60);
await benchSuite("HTML (40 div)", "html", "html", sampleHtml, 60);
await benchSuite("JS (40 fn)", "js", "babel", sampleJs, 60);

const jsPath = path.join(rootDir, "_build/js/release/build/wasm/wasm.js");
const nativePath = path.join(rootDir, "_build/native/release/build/cmd/main/main.exe");
console.log("\n=== Artifact Sizes ===");
console.log(`moon_prettier wasm-gc : ${(fs.statSync(wasmPath).size / 1024).toFixed(1)} KB`);
console.log(`moon_prettier js(esm) : ${(fs.statSync(jsPath).size / 1024).toFixed(1)} KB`);
console.log(`moon_prettier native  : ${(fs.statSync(nativePath).size / 1024).toFixed(1)} KB`);
