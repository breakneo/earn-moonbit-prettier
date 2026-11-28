import * as prettier from "prettier";
import { spawnSync } from "node:child_process";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, "..");
const moonJsModule = await import(
  path.join(rootDir, "_build/js/release/build/wasm/wasm.js")
);
const nativeBin = path.join(
  rootDir,
  "_build/native/release/build/cmd/main/main.exe"
);

const cases = [
  // --- JSON ---
  { name: "json: empty object", parser: "json", code: "{}" },
  { name: "json: empty array", parser: "json", code: "[]" },
  {
    name: "json: object with short primitive array",
    parser: "json",
    code: '{"name":"moon_prettier","tags":["wasm","js","native"],"ok":true,"n":42}',
  },
  {
    name: "json: nested objects",
    parser: "json",
    code: '{"a":{"b":{"c":1}},"d":[1,2,3]}',
  },
  {
    name: "json: array of objects forces break",
    parser: "json",
    code: '[{"id":1},{"id":2}]',
  },
  {
    name: "json: long string array wraps at 80",
    parser: "json",
    code: '["moonbit-language","wadler-lindig","prettier-compatible","differential-testing","webassembly-gc"]',
  },
  {
    name: "json: unicode and escape preservation",
    parser: "json",
    code: '{"zh":"月比特","esc":"line1\\nline2","num":1e10}',
  },
  {
    name: "json: custom printWidth=30",
    parser: "json",
    code: '["alpha","beta","gamma","delta","epsilon"]',
    options: { printWidth: 30 },
  },
  {
    name: "json: custom tabWidth=4",
    parser: "json",
    code: '{"a":1,"b":{"c":2}}',
    options: { tabWidth: 4 },
  },

  // --- JSONC ---
  {
    name: "jsonc: leading and inline comments",
    parser: "jsonc",
    code: '// header\n{\n  // option\n  "strict": true, // keep\n  "target": "wasm-gc"\n}\n',
  },
  {
    name: "jsonc: strip trailing comma when none",
    parser: "jsonc",
    code: '{\n  "a": [1, 2, 3],\n}\n',
  },

  // --- CSS ---
  {
    name: "css: single rule normalization",
    parser: "css",
    code: ".card{COLOR:#fff;margin:0   auto;padding:16px}",
  },
  {
    name: "css: multiple selectors",
    parser: "css",
    code: ".btn, .link { color: blue; display: inline-flex; }",
  },
  {
    name: "css: combinators and pseudo classes",
    parser: "css",
    code: ".card>h1+.subtitle:hover{font-size:14px !important;}",
  },
  {
    name: "css: media query nested rule",
    parser: "css",
    code: "@media (min-width: 768px){.container{max-width:720px;margin:0 auto;}}",
  },
  {
    name: "css: import and custom properties",
    parser: "css",
    code: "@import 'reset.css';\n:root { --Brand-Color: #0070f3; }",
  },
  {
    name: "css: singleQuote option",
    parser: "css",
    code: '@import "base.css";\n.a { content: "hello"; }',
    options: { singleQuote: true },
  },
  {
    name: "css: comment preservation",
    parser: "css",
    code: "/* header */\n.box { width: 100%; }",
  },

  // --- JS ---
  {
    name: "js: simple const and binary ops",
    parser: "js",
    code: "const total=1+2*3;",
  },
  {
    name: "js: import and function declaration",
    parser: "js",
    code: "import {a,b} from 'mod';\nexport function add(x,y){return x+y;}",
  },
  {
    name: "js: if/else control flow",
    parser: "js",
    code: "function check(n){if(n>0){return 'pos';}else{return 'neg';}}",
  },
  {
    name: "js: arrow function and object literal",
    parser: "js",
    code: "const make = (id, name) => ({ id, name, active: true });",
  },
  {
    name: "js: singleQuote and no semi",
    parser: "js",
    code: 'const msg = "hello";\nconst arr = [1, 2, 3];',
    options: { singleQuote: true, semi: false },
  },
  {
    name: "js: long object wraps with trailing comma",
    parser: "js",
    code: 'const config = { host: "localhost", port: 8080, protocol: "https", timeoutMs: 30000, retries: 3 };',
  },
  {
    name: "js: optional chaining and nullish coalescing",
    parser: "js",
    code: "const v = user?.profile?.name ?? 'anonymous';",
  },
  {
    name: "js: ternary expression",
    parser: "js",
    code: "const label = score >= 60 ? 'pass' : 'fail';",
  },
  {
    name: "js: async await call",
    parser: "js",
    code: "export async function load(url){const res=await fetch(url);return await res.json();}",
  },

  // --- TS ---
  {
    name: "ts: interface declaration",
    parser: "ts",
    code: "export interface User{id:number;name?:string;}",
  },
  {
    name: "ts: type alias and typed function",
    parser: "ts",
    code: "type ID = string | number;\nexport function getId(x: ID): string { return String(x); }",
  },

  // --- Markdown ---
  {
    name: "md: heading, list, code fence and hr",
    parser: "markdown",
    code: "#  Hello  ###\n\n\n* alpha\n+ beta\n\n~~~js\nconst x = 1;\n~~~\n\n***\n\n> quoted\n",
  },
  {
    name: "md: ordered list and paragraph",
    parser: "markdown",
    code: "## Guide\n\n1. First step\n2. Second step\n\nDone.\n",
  },
];

function mapPrettierParser(p) {
  if (p === "js") return "babel";
  if (p === "ts") return "typescript";
  return p;
}

let exactMatches = 0;
let idempotentPass = 0;
let nativeParityPass = 0;
const diffs = [];

for (const tc of cases) {
  const pw = tc.options?.printWidth ?? 80;
  const tw = tc.options?.tabWidth ?? 2;
  const sq = tc.options?.singleQuote ?? false;
  const semi = tc.options?.semi ?? true;

  const expected = await prettier.format(tc.code, {
    parser: mapPrettierParser(tc.parser),
    printWidth: pw,
    tabWidth: tw,
    singleQuote: sq,
    semi,
    trailingComma: tc.parser === "jsonc" ? "none" : "es5",
  });

  const rawRes = moonJsModule.format_code(tc.code, tc.parser, pw, tw, sq, semi);
  if (!rawRes.startsWith("OK:")) {
    diffs.push({ name: tc.name, error: rawRes, expected });
    continue;
  }
  const actual = rawRes.slice(3);

  // Idempotency check
  const second = moonJsModule.format_code(actual, tc.parser, pw, tw, sq, semi);
  if (second === "OK:" + actual) {
    idempotentPass++;
  } else {
    diffs.push({ name: `${tc.name} [IDEMPOTENCY]`, actual, second });
  }

  // Native CLI parity check
  const cliArgs = [
    "--parser",
    tc.parser,
    "--print-width",
    String(pw),
    "--tab-width",
    String(tw),
  ];
  if (sq) cliArgs.push("--single-quote");
  if (!semi) cliArgs.push("--no-semi");
  if (tc.parser === "jsonc") cliArgs.push("--trailing-comma", "none");

  const proc = spawnSync(nativeBin, cliArgs, {
    input: tc.code,
    encoding: "utf8",
  });
  if (proc.status === 0 && proc.stdout === actual) {
    nativeParityPass++;
  }

  if (actual === expected) {
    exactMatches++;
  } else {
    diffs.push({ name: tc.name, expected, actual });
  }
}

console.log(`=== MoonBit Prettier Differential Harness ===`);
console.log(`Total cases        : ${cases.length}`);
console.log(
  `Exact Prettier match: ${exactMatches}/${cases.length} (${((exactMatches / cases.length) * 100).toFixed(1)}%)`
);
console.log(`Idempotency pass   : ${idempotentPass}/${cases.length}`);
console.log(`Native==JS parity  : ${nativeParityPass}/${cases.length}`);

if (diffs.length > 0) {
  console.log(`\n--- Differences detected (${diffs.length}) ---`);
  for (const d of diffs) {
    console.log(`\n[DIFF] ${d.name}`);
    if (d.error) {
      console.log(`  ERROR: ${d.error}`);
    } else {
      console.log(`  EXPECTED:\n${JSON.stringify(d.expected)}`);
      console.log(`  ACTUAL  :\n${JSON.stringify(d.actual)}`);
    }
  }
  process.exitCode = 1;
}
