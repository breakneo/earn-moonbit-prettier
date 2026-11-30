export function mapPrettierParser(parser) {
  if (parser === "js") return "babel";
  if (parser === "ts") return "typescript";
  return parser;
}

export const PRESET_LABELS = {
  ts: "TypeScript",
  js: "JavaScript",
  json: "JSON",
  jsonc: "JSONC (含注释)",
  css: "CSS3",
  html: "HTML5",
  markdown: "Markdown",
};

export const PRESETS = {
  ts: `import {format_by_name,FormatOptions} from './prettier';
export interface User{id:number;name?:string;roles:string[];}
export class Greeter{prefix:string="Hi";async greet(user:User,verbose:boolean=false):Promise<string>{const {id,name}=user;const label=verbose?"verbose":'short';return await formatLabel(id,name??"anon",label);}}`,

  js: `const {host,port=80,nested:{tls}}=config;
class Base{}
class Worker extends Base{count=0;async process({host,port},items){try{for await(const chunk of items){switch(chunk.code){case 200:case 201:this.count++;break;default:continue;}}}catch(err){log(err);}finally{return host+(tls?"s":"")+":"+port;}}}`,

  json: `{"name":"moon_prettier","version":"0.1.0","targets":["wasm-gc","js","native"],"metrics":{"wasmKB":98.5,"diffCases":58,"exactMatch":"100%","idempotent":"58/58"}}`,

  jsonc: `// MoonBit Prettier config example
{
  // preserve leading and trailing comments
  "strict": true, // keep strict mode
  "targets": ["wasm-gc", "js", "native"],
  "include": ["doc", "json", "css", "html", "js", "markdown",],
}`,

  css: `@import 'reset.css';
.card>h1,.card>h2{COLOR:#222;margin:0   auto !important;--Brand-Color:#0070f3}

@media (min-width: 768px){.container{max-width:720px;padding:16px 24px;}}`,

  html: `<!DOCTYPE HTML><html><head><META charset="UTF-8" /><title>moon_prettier Demo</title><style>.badge{color:#7c6df2}</style></head><body><!-- hero section --><div class="card" id="app" disabled><p>Hello <b>MoonBit</b> world!</p><input type="text" disabled /><br/></div><script>function boot(name){return 'ready:'+name;}</script></body></html>`,

  markdown: `#   moon_prettier   ###


* alpha
+ beta

1. First step
2. Second step

~~~ts
const ok = true;
~~~

***

> Built in pure MoonBit with zero C FFI.`,
};
