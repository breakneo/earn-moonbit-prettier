import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { execFileSync } from "node:child_process";
import { fileURLToPath, pathToFileURL } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, "..");
const distDir = path.join(__dirname, "dist");
const prettierDir = path.join(rootDir, "harness/node_modules/prettier");

const vendoredPrettierFiles = [
  "vendor/prettier/standalone.mjs",
  "vendor/prettier/plugins/babel.mjs",
  "vendor/prettier/plugins/estree.mjs",
  "vendor/prettier/plugins/typescript.mjs",
  "vendor/prettier/plugins/postcss.mjs",
  "vendor/prettier/plugins/html.mjs",
  "vendor/prettier/plugins/markdown.mjs",
];

const requiredPaths = [
  "index.html",
  "presets.js",
  "LICENSE",
  ".nojekyll",
  "assets/build-meta.json",
  "assets/moon_prettier.wasm",
  "assets/moon_prettier.js",
  "vendor/prettier/LICENSE",
  "vendor/prettier/THIRD-PARTY-NOTICES.md",
  ...vendoredPrettierFiles,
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

// 0. Open-source license & redistribution compliance gate
const rootLicenseBytes = fs.readFileSync(path.join(rootDir, "LICENSE"));
const distRootLicenseBytes = fs.readFileSync(path.join(distDir, "LICENSE"));
if (Buffer.compare(rootLicenseBytes, distRootLicenseBytes) !== 0) {
  throw new Error("dist/LICENSE does not match repository root LICENSE byte-for-byte");
}

const upstreamLicenseBytes = fs.readFileSync(path.join(prettierDir, "LICENSE"));
const distPrettierLicenseBytes = fs.readFileSync(
  path.join(distDir, "vendor/prettier/LICENSE")
);
if (Buffer.compare(upstreamLicenseBytes, distPrettierLicenseBytes) !== 0) {
  throw new Error(
    "dist/vendor/prettier/LICENSE does not match prettier@3.10.1 LICENSE byte-for-byte"
  );
}

const upstreamNoticesBytes = fs.readFileSync(
  path.join(prettierDir, "THIRD-PARTY-NOTICES.md")
);
const distPrettierNoticesBytes = fs.readFileSync(
  path.join(distDir, "vendor/prettier/THIRD-PARTY-NOTICES.md")
);
if (Buffer.compare(upstreamNoticesBytes, distPrettierNoticesBytes) !== 0) {
  throw new Error(
    "dist/vendor/prettier/THIRD-PARTY-NOTICES.md does not match prettier@3.10.1 THIRD-PARTY-NOTICES.md byte-for-byte"
  );
}

const requiredMitSnippets = [
  "Copyright © James Long and contributors",
  "The above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.",
  'THE SOFTWARE IS PROVIDED "AS IS"',
];

for (const rel of vendoredPrettierFiles) {
  const head = fs.readFileSync(path.join(distDir, rel), "utf8").slice(0, 1800);
  if (!head.startsWith("/*!\n")) {
    throw new Error(`Redistributed ${rel} is missing leading /*! legal license header`);
  }
  for (const snippet of requiredMitSnippets) {
    if (!head.includes(snippet)) {
      throw new Error(`Redistributed ${rel} header missing MIT notice text: ${snippet}`);
    }
  }
}

// 1. Validate index.html license footer and inline module JS syntax
const htmlText = fs.readFileSync(path.join(distDir, "index.html"), "utf8");
for (const expectedInHtml of [
  ...requiredMitSnippets,
  "./LICENSE",
  "./vendor/prettier/LICENSE",
  "./vendor/prettier/THIRD-PARTY-NOTICES.md",
]) {
  if (!htmlText.includes(expectedInHtml)) {
    throw new Error(`dist/index.html missing required license attribution: ${expectedInHtml}`);
  }
}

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

// 3. Spin up ephemeral HTTP server and verify all routes serve 200 OK with exact license content
const MIME = {
  ".html": "text/html; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".md": "text/markdown; charset=utf-8",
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
  res.writeHead(200, { "Content-Type": MIME[ext] || "text/plain; charset=utf-8" });
  fs.createReadStream(full).pipe(res);
});

await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
let checkedUrlsCount = 0;
try {
  const addr = server.address();
  const baseUrl = `http://127.0.0.1:${addr.port}`;
  const urlsToCheck = [
    "/",
    "/presets.js",
    "/LICENSE",
    "/assets/build-meta.json",
    "/assets/moon_prettier.wasm",
    "/assets/moon_prettier.js",
    "/vendor/prettier/LICENSE",
    "/vendor/prettier/THIRD-PARTY-NOTICES.md",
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
    const buf = Buffer.from(await resp.arrayBuffer());
    if (buf.byteLength === 0) {
      throw new Error(`Empty response body for ${u}`);
    }
    if (u === "/vendor/prettier/LICENSE" && Buffer.compare(buf, upstreamLicenseBytes) !== 0) {
      throw new Error("HTTP /vendor/prettier/LICENSE response body does not match upstream LICENSE byte-for-byte");
    }
    checkedUrlsCount++;
  }
} finally {
  await new Promise((resolve) => server.close(resolve));
}

console.log(
  `Verified playground/dist: ${passCount}/${parsers.length} presets 100% Exact Match (WASM-GC == JS == Prettier ${meta.prettierVersion}), ${checkedUrlsCount}/${checkedUrlsCount} HTTP 200 checks + MIT/THIRD-PARTY-NOTICES compliance gates passed, inline module syntax valid.`
);
