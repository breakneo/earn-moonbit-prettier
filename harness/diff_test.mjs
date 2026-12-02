import * as prettier from "prettier";
import { spawnSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, "..");
const moonJsModule = await import(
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

  // --- JS/TS Phase 2 (for / try / switch / class / destructuring / ++--) ---
  {
    name: "js: classic for loop with i++",
    parser: "js",
    code: "function sum(n){let s=0;for(let i=0;i<n;i++){s+=i;}return s;}",
  },
  {
    name: "js: for-of and for-in loops",
    parser: "js",
    code: "for(const item of list){log(item);}for(const key in obj){log(key);}",
  },
  {
    name: "js: for-await-of loop",
    parser: "js",
    code: "async function drain(stream){for await(const chunk of stream){write(chunk);}}",
  },
  {
    name: "js: switch-case with fallthrough and default",
    parser: "js",
    code: "function route(code){switch(code){case 200:case 201:return 'ok';default:return 'err';}}",
  },
  {
    name: "js: try-catch-finally with error param",
    parser: "js",
    code: "try{run();}catch(err){log(err);}finally{cleanup();}",
  },
  {
    name: "js: try-catch optional binding",
    parser: "js",
    code: "try{parse();}catch{fallback();}",
  },
  {
    name: "js: single-stmt if and continue",
    parser: "js",
    code: "for(let i=0;i<10;i++){if(i===0)continue;if(i===5)break;work(i);}",
  },
  {
    name: "js: class extends with fields and async/static methods",
    parser: "js",
    code: "class Base{}class Child extends Base{count=0;static create(){return new Child();}async load(id){return await fetch(id);}}",
  },
  {
    name: "js: class getter and setter",
    parser: "js",
    code: "class Box{value=1;get current(){return this.value;}set current(v){this.value=v;}}",
  },
  {
    name: "js: object and array destructuring in const",
    parser: "js",
    code: "const {host,port=80,nested:{tls}}=cfg;const [first,,...rest]=items;",
  },
  {
    name: "js: destructuring in function params",
    parser: "js",
    code: "function connect({host,port},[primary,backup]){return host+primary+backup;}",
  },
  {
    name: "js: prefix and postfix ++/--",
    parser: "js",
    code: "let a=1;let b=a++;let c=++a;a--;--b;",
  },
  {
    name: "js: while loop with break and continue",
    parser: "js",
    code: "while(ready){if(skip){continue;}if(done){break;}tick();}",
  },
  {
    name: "ts: class with typed fields and return type",
    parser: "ts",
    code: "export class Counter{privateValue:number=0;inc(step:number=1):number{this.privateValue+=step;return this.privateValue;}}",
  },
  {
    name: "ts: destructuring with type annotation",
    parser: "ts",
    code: "const {id,name}:User=payload;",
  },

  // --- HTML5 (12 cases) ---
  {
    name: "html: full page with doctype, meta, comment and void tags",
    parser: "html",
    code: '<!DOCTYPE HTML><html><head><META charset="UTF-8" /><title>App</title></head><body><!-- note --><div id="app" class="main" disabled><p>Hello <b>World</b></p><input type="text" disabled /><br/></div></body></html>',
  },
  {
    name: "html: lowercase doctype preserved",
    parser: "html",
    code: "<!doctype html><html><body></body></html>",
  },
  {
    name: "html: multi-attribute element wraps across lines",
    parser: "html",
    code: '<div class="very-long-class-name-one two three four five six seven eight" id="main-panel" data-role="container" aria-label="Navigation bar" disabled><span>Hi</span></div>',
  },
  {
    name: "html: long void img tag wraps with closing slash",
    parser: "html",
    code: '<img src="https://example.com/assets/images/banner-hero-desktop.png" alt="Hero banner illustration" width="1200" height="630" loading="lazy" />',
  },
  {
    name: "html: empty body with wrapped attributes",
    parser: "html",
    code: '<div class="very-long-class-one two three four five six seven eight nine ten" id="empty"></div>',
  },
  {
    name: "html: uppercase tag and attr names normalized",
    parser: "html",
    code: '<DIV Class="card" ID="main">hi</DIV>',
  },
  {
    name: "html: boolean and empty string attributes",
    parser: "html",
    code: '<input type="checkbox" checked="" disabled>',
  },
  {
    name: "html: quote normalization with inner quotes",
    parser: "html",
    code: "<a href='/home' title=\"say 'hi'\">Home</a>",
  },
  {
    name: "html: inline children wrap cleanly",
    parser: "html",
    code: '<p>Welcome to <strong>MoonBit</strong> and <a href="https://moonbitlang.com">Prettier</a>!</p>',
  },
  {
    name: "html: nested section keeps short inline row on one line",
    parser: "html",
    code: '<section><div class="row"><span class="tag">A</span><span class="tag">B</span></div></section>',
  },
  {
    name: "html: embedded script and style formatting",
    parser: "html",
    code: "<script>function greet(name){return 'hi '+name;}</script><style>.a{color:red}</style>",
  },
  {
    name: "html: unordered list items",
    parser: "html",
    code: "<ul>\n  <li>one</li>\n  <li>two</li>\n</ul>",
  },

  // --- Phase 2+ Compatibility Contract: Nested + Comments + Wrapping (14 cases) ---
  {
    name: "jsonc: deep nested config with leading, trailing and dangling comments",
    parser: "jsonc",
    code: '// top comment\n{\n  // compiler section\n  "compilerOptions": {\n    "target": "ES2024", // target\n    "paths": ["src", "tests"]\n  },\n  // trailing array comment\n  "empty": [\n    // preserve me\n  ]\n}\n// eof\n',
  },
  {
    name: "jsonc: nested wrapping with printWidth=42 and dangling comment",
    parser: "jsonc",
    code: '{\n  // tight width\n  "items": ["alpha", "beta", "gamma", "delta"],\n  "meta": {\n    "nested": [\n      // empty\n    ]\n  }\n}\n',
    options: { printWidth: 42 },
  },
  {
    name: "css: top-level comment, nested @media and block comments",
    parser: "css",
    code: "/* theme */\n@media (min-width: 768px) {\n  /* responsive card */\n  .card {\n    /* padding note */\n    padding: 16px;\n    color: #222;\n  }\n}\n",
  },
  {
    name: "css: nested selectors with custom props and !important",
    parser: "css",
    code: "/* rules */\n.btn,.link{COLOR:#111;--Main-Bg:#fff;margin:0   auto !important}\n\n@media (max-width: 600px){.btn{width:100%}}\n",
  },
  {
    name: "html: nested containers, comments, wrapped attributes and inline run",
    parser: "html",
    code: '<!doctype html><html><body><!-- header --><section class="hero-section extra-wide-class-one two three" id="hero" data-track="main"><p>Hello <strong>MoonBit</strong></p><input type="text" disabled /><br /></section></body></html>',
  },
  {
    name: "html: embedded style comment and nested script formatting",
    parser: "html",
    code: '<!-- widget --><div><style>/* box */\n.box{color:red}</style><script>// init\nfunction boot(x){return x+1;}</script></div>',
  },
  {
    name: "js: top-level, switch-case, and trailing line comments",
    parser: "js",
    code: "// file header\nfunction route(code) {\n  switch (code) {\n    case 200:\n      // fast path\n      return 'ok'; // hit\n    default:\n      return 'err';\n  }\n}\n",
  },
  {
    name: "js: class with member comments and async trailing comment",
    parser: "js",
    code: "class Store {\n  // counter field\n  count = 0;\n  // async reader\n  async read() {\n    return await load(); // done\n  }\n}\n",
  },
  {
    name: "js: try-catch-finally and post-if standalone comment",
    parser: "js",
    code: "function safeRun(ok) {\n  try {\n    // critical step\n    run();\n  } catch (err) {\n    log(err); // report\n  } finally {\n    cleanup();\n  }\n  if (ok) {\n    commit();\n  }\n  // after if block\n  return true;\n}\n",
  },
  {
    name: "ts: nested object destructuring inside block with comments",
    parser: "ts",
    code: "export function init(cfg: Config): void {\n  // unpack nested config\n  const { host, port = 80, nested: { tls } } = cfg; // unpacked\n  connect(host, port, tls);\n}\n",
  },
  {
    name: "js: nested try/for-of/if-else wrapping at printWidth=45",
    parser: "js",
    code: 'export async function syncAll(items,endpoint){for(const item of items){if(item.ready){await send(endpoint,item.id,item.payload);}else{skip(item.id);}}}',
    options: { printWidth: 45 },
  },
  {
    name: "ts: exported interface and typed class with comments",
    parser: "ts",
    code: "// domain contract\nexport interface Task {\n  id: number;\n  done: boolean;\n}\nexport class Queue {\n  // items buffer\n  size: number = 0;\n}\n",
  },
  {
    name: "markdown: nested list splitting, code fence, hr and blockquote",
    parser: "markdown",
    code: "#  Contract Demo ###\n\n* json\n+ css\n\n~~~ts\nconst ok = true;\n~~~\n\n***\n\n> quoted note\n",
  },
  {
    name: "markdown: headings, ordered list and paragraph normalization",
    parser: "markdown",
    code: "##   Section\n\n1. First item\n2. Second item\n\nParagraph text.\n",
  },
];

function mapPrettierParser(p) {
  if (p === "js") return "babel";
  if (p === "ts") return "typescript";
  return p;
}

function extractComments(source, parser) {
  const comments = [];
  if (parser === "json" || parser === "markdown") return comments;
  if (parser === "html") {
    let i = 0;
    while (i < source.length) {
      if (source.startsWith("<!--", i)) {
        const end = source.indexOf("-->", i + 4);
        if (end === -1) break;
        comments.push(source.slice(i, end + 3));
        i = end + 3;
      } else if (source.slice(i, i + 7).toLowerCase() === "<style>") {
        const end = source.toLowerCase().indexOf("</style>", i + 7);
        if (end === -1) break;
        comments.push(...extractComments(source.slice(i + 7, end), "css"));
        i = end + 8;
      } else if (source.slice(i, i + 8).toLowerCase() === "<script>") {
        const end = source.toLowerCase().indexOf("</script>", i + 8);
        if (end === -1) break;
        comments.push(...extractComments(source.slice(i + 8, end), "js"));
        i = end + 9;
      } else {
        i++;
      }
    }
    return comments;
  }

  // Scanner for jsonc / css / js / ts that skips quoted & template strings
  let i = 0;
  let quote = null;
  while (i < source.length) {
    const ch = source[i];
    if (quote) {
      if (ch === "\\") {
        i += 2;
        continue;
      }
      if (ch === quote) quote = null;
      i++;
      continue;
    }
    if (ch === '"' || ch === "'" || (parser !== "css" && parser !== "jsonc" && ch === "`")) {
      quote = ch;
      i++;
      continue;
    }
    if (parser !== "css" && ch === "/" && source[i + 1] === "/") {
      const nl = source.indexOf("\n", i + 2);
      const end = nl === -1 ? source.length : nl;
      comments.push(source.slice(i, end));
      i = end;
      continue;
    }
    if (ch === "/" && source[i + 1] === "*") {
      const end = source.indexOf("*/", i + 2);
      if (end === -1) break;
      comments.push(source.slice(i, end + 2));
      i = end + 2;
      continue;
    }
    i++;
  }
  return comments;
}

let exactMatches = 0;
let idempotentPass = 0;
let nativeParityPass = 0;
let wasmParityPass = 0;
let semanticPass = 0;
let semanticTotal = 0;
let commentPass = 0;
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
    diffs.push({ name: `${tc.name} [IDEMPOTENCY]`, expected: actual, actual: second });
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
  } else {
    diffs.push({
      name: `${tc.name} [NATIVE_PARITY]`,
      expected: actual,
      actual: proc.status === 0 ? proc.stdout : `EXIT(${proc.status}): ${proc.stderr}`,
    });
  }

  // WASM-GC parity check
  const wasmRes = moonWasm.format_code(tc.code, tc.parser, pw, tw, sq, semi);
  if (wasmRes === "OK:" + actual) {
    wasmParityPass++;
  } else {
    diffs.push({
      name: `${tc.name} [WASM_GC_PARITY]`,
      expected: "OK:" + actual,
      actual: wasmRes,
    });
  }

  // Semantic check for JSON
  if (tc.parser === "json") {
    semanticTotal++;
    const inNorm = JSON.stringify(JSON.parse(tc.code));
    const outNorm = JSON.stringify(JSON.parse(actual));
    if (inNorm === outNorm) {
      semanticPass++;
    } else {
      diffs.push({ name: `${tc.name} [JSON_SEMANTIC]`, expected: inNorm, actual: outNorm });
    }
  }

  // Zero-comment-loss invariant check
  const inComments = extractComments(tc.code, tc.parser);
  const outComments = extractComments(actual, tc.parser);
  if (JSON.stringify(inComments) === JSON.stringify(outComments)) {
    commentPass++;
  } else {
    diffs.push({
      name: `${tc.name} [COMMENT_INVARIANT]`,
      expected: JSON.stringify(inComments),
      actual: JSON.stringify(outComments),
    });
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
console.log(`WASM-GC==JS parity : ${wasmParityPass}/${cases.length}`);
console.log(`JSON semantic eq   : ${semanticPass}/${semanticTotal}`);
console.log(`Comment zero-loss  : ${commentPass}/${cases.length}`);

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
