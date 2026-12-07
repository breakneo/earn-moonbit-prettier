import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const rootDir = path.resolve(__dirname, "..");
const distDir = path.join(__dirname, "dist");

const rootLicenseSrc = path.join(rootDir, "LICENSE");
const wasmSrc = path.join(rootDir, "_build/wasm-gc/release/build/wasm/wasm.wasm");
const jsSrc = path.join(rootDir, "_build/js/release/build/wasm/wasm.js");
const prettierDir = path.join(rootDir, "harness/node_modules/prettier");
const standaloneSrc = path.join(prettierDir, "standalone.mjs");
const prettierLicenseSrc = path.join(prettierDir, "LICENSE");
const prettierNoticesSrc = path.join(prettierDir, "THIRD-PARTY-NOTICES.md");
const prettierPkgPath = path.join(prettierDir, "package.json");
const pluginNames = [
  "babel.mjs",
  "estree.mjs",
  "typescript.mjs",
  "postcss.mjs",
  "html.mjs",
  "markdown.mjs",
];

function ensureExists(filePath, hint) {
  if (!fs.existsSync(filePath)) {
    throw new Error(`Missing required artifact: ${filePath}\nHint: ${hint}`);
  }
}

ensureExists(rootLicenseSrc, "Missing repository root LICENSE");
ensureExists(wasmSrc, "Run: moon build --release --target wasm-gc");
ensureExists(jsSrc, "Run: moon build --release --target js");
ensureExists(standaloneSrc, "Run: cd harness && npm ci");
ensureExists(prettierLicenseSrc, "Run: cd harness && npm ci");
ensureExists(prettierNoticesSrc, "Run: cd harness && npm ci");
ensureExists(prettierPkgPath, "Run: cd harness && npm ci");
for (const name of pluginNames) {
  ensureExists(
    path.join(prettierDir, "plugins", name),
    "Run: cd harness && npm ci"
  );
}

const prettierPkg = JSON.parse(fs.readFileSync(prettierPkgPath, "utf8"));
const prettierVersion = prettierPkg.version || "3.10.1";
const prettierLicenseText = fs
  .readFileSync(prettierLicenseSrc, "utf8")
  .trim();

function makePrettierBanner(versionStr, relLicensePath, relNoticesPath) {
  const commented = prettierLicenseText
    .split(/\r?\n/)
    .map((line) => (line ? ` * ${line}` : " *"))
    .join("\n");
  return (
    `/*!\n` +
    ` * Prettier v${versionStr} (https://prettier.io)\n` +
    ` * @license MIT\n` +
    ` * Upstream license: ${relLicensePath}\n` +
    ` * Bundled third-party notices: ${relNoticesPath}\n` +
    ` *\n` +
    `${commented}\n` +
    ` */\n`
  );
}

fs.rmSync(distDir, { recursive: true, force: true });
fs.mkdirSync(path.join(distDir, "assets"), { recursive: true });
fs.mkdirSync(path.join(distDir, "vendor/prettier/plugins"), { recursive: true });

fs.copyFileSync(path.join(__dirname, "index.html"), path.join(distDir, "index.html"));
fs.copyFileSync(path.join(__dirname, "presets.js"), path.join(distDir, "presets.js"));
fs.copyFileSync(rootLicenseSrc, path.join(distDir, "LICENSE"));
fs.writeFileSync(path.join(distDir, ".nojekyll"), "", "utf8");

const wasmDest = path.join(distDir, "assets/moon_prettier.wasm");
const jsDest = path.join(distDir, "assets/moon_prettier.js");
fs.copyFileSync(wasmSrc, wasmDest);
fs.copyFileSync(jsSrc, jsDest);

fs.copyFileSync(
  prettierLicenseSrc,
  path.join(distDir, "vendor/prettier/LICENSE")
);
fs.copyFileSync(
  prettierNoticesSrc,
  path.join(distDir, "vendor/prettier/THIRD-PARTY-NOTICES.md")
);

const standaloneBanner = makePrettierBanner(
  prettierVersion,
  "./LICENSE",
  "./THIRD-PARTY-NOTICES.md"
);
const standaloneDest = path.join(distDir, "vendor/prettier/standalone.mjs");
fs.writeFileSync(
  standaloneDest,
  standaloneBanner + fs.readFileSync(standaloneSrc, "utf8"),
  "utf8"
);

const pluginBanner = makePrettierBanner(
  prettierVersion,
  "../LICENSE",
  "../THIRD-PARTY-NOTICES.md"
);
let prettierVendorBytes = fs.statSync(standaloneDest).size;
for (const name of pluginNames) {
  const src = path.join(prettierDir, "plugins", name);
  const dest = path.join(distDir, "vendor/prettier/plugins", name);
  fs.writeFileSync(dest, pluginBanner + fs.readFileSync(src, "utf8"), "utf8");
  prettierVendorBytes += fs.statSync(dest).size;
}

const moonMod = fs.readFileSync(path.join(rootDir, "moon.mod"), "utf8");
const verMatch = moonMod.match(/^version\s*=\s*"([^"]+)"/m);
const version = verMatch ? verMatch[1] : "0.1.0";

const wasmBytes = fs.statSync(wasmDest).size;
const jsBytes = fs.statSync(jsDest).size;

const meta = {
  name: "moon_prettier",
  version,
  license: "Apache-2.0",
  prettierVersion,
  prettierLicense: "MIT",
  prettierLicensePath: "vendor/prettier/LICENSE",
  prettierThirdPartyNoticesPath: "vendor/prettier/THIRD-PARTY-NOTICES.md",
  wasmBytes,
  jsBytes,
  prettierVendorBytes,
  wasmKB: Number((wasmBytes / 1024).toFixed(1)),
  jsKB: Number((jsBytes / 1024).toFixed(1)),
  prettierVendorKB: Number((prettierVendorBytes / 1024).toFixed(1)),
  prettierVendorMB: Number((prettierVendorBytes / (1024 * 1024)).toFixed(2)),
  builtAt: new Date().toISOString(),
};

fs.writeFileSync(
  path.join(distDir, "assets/build-meta.json"),
  JSON.stringify(meta, null, 2) + "\n",
  "utf8"
);

console.log(
  `Built playground/dist (${meta.name} v${meta.version}): wasm-gc=${meta.wasmKB} KB, js=${meta.jsKB} KB, vendored Prettier ${meta.prettierVersion}=${meta.prettierVendorMB} MB (MIT LICENSE & THIRD-PARTY-NOTICES preserved)`
);
