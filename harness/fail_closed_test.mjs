import { spawnSync } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, "..");
const moonJs = await import(
  path.join(rootDir, "_build/js/release/build/wasm/wasm.js")
);
const wasmPath = path.join(
  rootDir,
  "_build/wasm-gc/release/build/wasm/wasm.wasm"
);
const wasmBytes = fs.readFileSync(wasmPath);
const { instance: wasmInstance } = await WebAssembly.instantiate(
  wasmBytes,
  {},
  { builtins: ["js-string"], importedStringConstants: "_" }
);
const moonWasm = wasmInstance.exports;
const nativeBin = path.join(
  rootDir,
  "_build/native/release/build/cmd/main/main.exe"
);

const failClosedCases = [
  {
    name: "json: rejects // line comment in strict JSON",
    parser: "json",
    code: '// strict disallow\n{"a": 1}\n',
  },
  {
    name: "json: rejects trailing comma in strict JSON",
    parser: "json",
    code: '{"a": 1,}',
  },
  {
    name: "jsonc: rejects inline comment between object key and colon",
    parser: "jsonc",
    code: '{"a" /* keep */: 1}',
  },
  {
    name: "css: rejects inline comment inside declaration value",
    parser: "css",
    code: ".a { color: /* keep */ red; }",
  },
  {
    name: "css: rejects inline comment inside selector",
    parser: "css",
    code: ".a /* keep */ > .b { color: red; }",
  },
  {
    name: "js: rejects inline comment inside binary expression",
    parser: "js",
    code: "const x = 1 + /* keep */ 2;",
  },
  {
    name: "js: rejects same-line block comment before trailing tokens",
    parser: "js",
    code: "const x = a /* keep */ + b;",
  },
  {
    name: "js: rejects inline comment inside object literal",
    parser: "js",
    code: "const o = { /* keep */ a: 1 };",
  },
  {
    name: "js: rejects inline comment inside call argument list",
    parser: "js",
    code: "foo(1, /* keep */ 2);",
  },
  {
    name: "ts: rejects JSX syntax (Phase 3 roadmap)",
    parser: "ts",
    code: 'const el = <div className="a">hi</div>;',
  },
  {
    name: "ts: rejects TypeScript decorators (unsupported)",
    parser: "ts",
    code: "@sealed\nclass Foo {}\n",
  },
  {
    name: "facade: rejects unsupported extension/language",
    parser: "config.yaml",
    code: "key: value\n",
  },
];

let jsRejectPass = 0;
let wasmRejectPass = 0;
let nativeExit2Pass = 0;
const failures = [];

for (const tc of failClosedCases) {
  const jsRes = moonJs.format_code(tc.code, tc.parser, 80, 2, false, true);
  if (jsRes.startsWith("ERR:")) {
    jsRejectPass++;
  } else {
    failures.push({ name: `${tc.name} [JS]`, detail: `Expected ERR:, got ${jsRes}` });
  }

  const wasmRes = moonWasm.format_code(tc.code, tc.parser, 80, 2, false, true);
  if (wasmRes.startsWith("ERR:")) {
    wasmRejectPass++;
  } else {
    failures.push({ name: `${tc.name} [WASM-GC]`, detail: `Expected ERR:, got ${wasmRes}` });
  }

  const proc = spawnSync(nativeBin, ["--parser", tc.parser], {
    input: tc.code,
    encoding: "utf8",
  });
  if (proc.status === 2) {
    nativeExit2Pass++;
  } else {
    failures.push({
      name: `${tc.name} [CLI_EXIT]`,
      detail: `Expected exit 2, got ${proc.status} (${proc.stdout} ${proc.stderr})`,
    });
  }
}

// Verify CLI --check (exit 0 / 1 / 2) and --write non-destructive fail-closed invariant
let cliInvariantPass = 0;
const cliInvariantTotal = 4;
const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "moon-prettier-gate-"));
try {
  const validPath = path.join(tmpDir, "valid.json");
  const unformatted = '{"a":1}\n';
  const expectedFormatted = '{ "a": 1 }\n';
  fs.writeFileSync(validPath, unformatted, "utf8");

  const chk1 = spawnSync(nativeBin, ["--check", validPath], { encoding: "utf8" });
  if (chk1.status === 1) {
    cliInvariantPass++;
  } else {
    failures.push({ name: "cli --check unformatted file", detail: `Expected exit 1, got ${chk1.status}` });
  }

  const wr1 = spawnSync(nativeBin, ["--write", validPath], { encoding: "utf8" });
  const chk0 = spawnSync(nativeBin, ["--check", validPath], { encoding: "utf8" });
  if (wr1.status === 0 && chk0.status === 0 && fs.readFileSync(validPath, "utf8") === expectedFormatted) {
    cliInvariantPass++;
  } else {
    failures.push({ name: "cli --write + --check clean", detail: `wr=${wr1.status}, chk=${chk0.status}` });
  }

  const failPath = path.join(tmpDir, "inline_comment.ts");
  const failOriginal = "const x = 1 + /* keep */ 2;\n";
  fs.writeFileSync(failPath, failOriginal, "utf8");

  const chk2 = spawnSync(nativeBin, ["--check", failPath], { encoding: "utf8" });
  if (chk2.status === 2) {
    cliInvariantPass++;
  } else {
    failures.push({ name: "cli --check fail-closed file", detail: `Expected exit 2, got ${chk2.status}` });
  }

  const wr2 = spawnSync(nativeBin, ["--write", failPath], { encoding: "utf8" });
  const afterDisk = fs.readFileSync(failPath, "utf8");
  if (wr2.status === 2 && afterDisk === failOriginal) {
    cliInvariantPass++;
  } else {
    failures.push({
      name: "cli --write non-destructive on fail-closed",
      detail: `exit=${wr2.status}, mutated=${afterDisk !== failOriginal}`,
    });
  }
} finally {
  fs.rmSync(tmpDir, { recursive: true, force: true });
}

console.log(`=== MoonBit Prettier Fail-Closed Gate ===`);
console.log(`Total fail-closed cases : ${failClosedCases.length}`);
console.log(`JS target rejects (ERR) : ${jsRejectPass}/${failClosedCases.length}`);
console.log(`WASM-GC rejects (ERR)   : ${wasmRejectPass}/${failClosedCases.length}`);
console.log(`Native CLI exit(2)      : ${nativeExit2Pass}/${failClosedCases.length}`);
console.log(`CLI --check/--write gate: ${cliInvariantPass}/${cliInvariantTotal}`);

if (failures.length > 0) {
  console.log(`\n--- Fail-closed gate failures (${failures.length}) ---`);
  for (const f of failures) {
    console.log(`[FAIL] ${f.name}: ${f.detail}`);
  }
  process.exitCode = 1;
}
