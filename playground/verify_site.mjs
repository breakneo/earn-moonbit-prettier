import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { fileURLToPath, pathToFileURL } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const distDir = path.join(__dirname, "dist");

const requiredPaths = [
  "index.html",
  "presets.js",
  ".nojekyll",
  "assets/build-meta.json",
  "assets/moon_prettier.wasm",
  "assets/moon_prettier.js",
  "vendor/prettier/standalone.mjs",
  "vendor/prettier/plugins/babel.mjs",
  "vendor/prettier/plugins/estree.mjs",
  "vendor/prettier/plugins/typescript.mjs",
  "vendor/prettier/plugins/postcss.mjs",
  "vendor/prettier/plugins/html.mjs",
  "vendor/prettier/plugins/markdown.mjs",
];

for (const rel of requiredPaths) {
  const full = path.join(distDir, rel);
  if (!fs.existsSync(full)) {
    throw new Error(`Missing built file in playground/dist: ${rel}`);
  }
  if (rel !== ".nojekyll" && fs.statSync(full).size === 0) {
    throw new Error(`Empty built file in playground/dist: ${rel}`);
  }
}

const meta = JSON.parse(
  fs.readFileSync(path.join(distDir, "assets/build-meta.json"), "utf8")
);
if (!(meta.wasmBytes > 0 && meta.jsBytes > 0 && meta.prettierVendorBytes > 0)) {
  throw new Error(`Invalid build-meta.json: ${JSON.stringify(meta)}`);
}

// 1. Validate index.html inline module JS syntax
const htmlText = fs.readFileSync(path.join(distDir, "index.html"), "utf8");
const scriptMatch = htmlText.match(
  /<script\s+type="module">([\s\S]*?)<\/script>/i
);
if (!scriptMatch) {
  throw new Error("Could not find <script type=\"module\"> in playground/dist/index.html");
}
const tmpScriptPath = path.join(distDir, "__verify_inline_check__.mjs");
try {
  fs.writeFileSync(tmpScriptPath, scriptMatch[1], "utf8");
  execFileSync(process.execPath, ["--check", tmpScriptPath], {
    stdio: "pipe",
  });
} finally {
  fs.rmSync(tmpScriptPath, { force: true });
}

// 2. Verify all 7 presets match Official Prettier 3.x across both WASM-GC and JS targets
const { PRESETS, mapPrettierParser } = await import(
  pathToFileURL(path.join(distDir, "presets.js")).href
);
const moonJs = await import(
  pathToFileURL(path.join(distDir, "assets/moon_prettier.js")).href
);
const wasmBytes = fs.readFileSync(path.join(distDir, "assets/moon_prettier.wasm"));
const { instance: wasmInstance } = await WebAssembly.instantiate(
  wasmBytes,
  {},
  { builtins: ["js-string"], importedStringConstants: "_" }
);
const moonWasm = wasmInstance.exports;

const prettier = await import(
  pathToFileURL(path.join(distDir, "vendor/prettier/standalone.mjs")).href
);
const pluginModules = await Promise.all([
  import(pathToFileURL(path.join(distDir, "vendor/prettier/plugins/babel.mjs")).href),
  import(pathToFileURL(path.join(distDir, "vendor/prettier/plugins/estree.mjs")).href),
  import(pathToFileURL(path.join(distDir, "vendor/prettier/plugins/typescript.mjs")).href),
  import(pathToFileURL(path.join(distDir, "vendor/prettier/plugins/postcss.mjs")).href),
  import(pathToFileURL(path.join(distDir, "vendor/prettier/plugins/html.mjs")).href),
  import(pathToFileURL(path.join(distDir, "vendor/prettier/plugins/markdown.mjs")).href),
]);
const plugins = pluginModules.map((m) => m.default || m);

const parsers = Object.keys(PRESETS);
let passCount = 0;
for (const parser of parsers) {
  const src = PRESETS[parser];
  const expected = await prettier.format(src, {
    parser: mapPrettierParser(parser),
    plugins,
    printWidth: 80,
    tabWidth: 2,
    singleQuote: false,
    semi: true,
    trailingComma: parser === "jsonc" ? "none" : "es5",
  });

  const jsOut = moonJs.format_code(src, parser, 80, 2, false, true);
  const wasmOut = moonWasm.format_code(src, parser, 80, 2, false, true);
  if (jsOut !== "OK:" + expected) {
    throw new Error(
      `JS preset mismatch for [${parser}]:\nEXPECTED: ${JSON.stringify(expected)}\nACTUAL  : ${JSON.stringify(jsOut)}`
    );
  }
  if (wasmOut !== "OK:" + expected) {
    throw new Error(
      `WASM-GC preset mismatch for [${parser}]:\nEXPECTED: ${JSON.stringify(expected)}\nACTUAL  : ${JSON.stringify(wasmOut)}`
    );
  }
  const second = moonWasm.format_code(expected, parser, 80, 2, false, true);
  if (second !== "OK:" + expected) {
    throw new Error(`Idempotency mismatch for [${parser}]`);
  }
  passCount++;
}

// 3. Spin up ephemeral HTTP server and verify all routes serve 200 OK with non-empty bodies
const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".wasm": "application/wasm",
};

const server = http.createServer((req, res) => {
  const reqPath = (req.url || "/").split("?")[0];
  const rel = reqPath === "/" ? "index.html" : reqPath.replace(/^\/+/, "");
  const full = path.resolve(distDir, rel);
  if (!full.startsWith(distDir) || !fs.existsSync(full) || fs.statSync(full).isDirectory()) {
    res.writeHead(404);
    res.end("Not Found");
    return;
  }
  const ext = path.extname(full);
  res.writeHead(200, { "Content-Type": MIME[ext] || "application/octet-stream" });
  fs.createReadStream(full).pipe(res);
});

await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
try {
  const addr = server.address();
  const baseUrl = `http://127.0.0.1:${addr.port}`;
  const urlsToCheck = [
    "/",
    "/presets.js",
    "/assets/build-meta.json",
    "/assets/moon_prettier.wasm",
    "/assets/moon_prettier.js",
    "/vendor/prettier/standalone.mjs",
    "/vendor/prettier/plugins/babel.mjs",
    "/vendor/prettier/plugins/estree.mjs",
    "/vendor/prettier/plugins/typescript.mjs",
    "/vendor/prettier/plugins/postcss.mjs",
    "/vendor/prettier/plugins/html.mjs",
    "/vendor/prettier/plugins/markdown.mjs",
  ];
  for (const u of urlsToCheck) {
    const resp = await fetch(`${baseUrl}${u}`);
    if (resp.status !== 200) {
      throw new Error(`HTTP ${resp.status} for ${u}`);
    }
    const buf = await resp.arrayBuffer();
    if (buf.byteLength === 0) {
      throw new Error(`Empty response body for ${u}`);
    }
  }
} finally {
  await new Promise((resolve) => server.close(resolve));
}

console.log(
  `Verified playground/dist: ${passCount}/${parsers.length} presets 100% Exact Match (WASM-GC == JS == Prettier ${meta.prettierVersion}), 12/12 HTTP 200 checks passed, inline module syntax valid.`
);
