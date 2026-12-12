// node wasm/run.mjs FILE.wasm EXPORT [ints…] [--in=TEXT] : call an export, print the number and the answer text
import fs from 'node:fs';
const [file, name, ...rest] = process.argv.slice(2);
const input = rest.find(a => a.startsWith('--in='))?.slice(5);
const args = rest.filter(a => !a.startsWith('--in=')).map(Number);
const bytes = fs.readFileSync(file);
let instance;
if (file.includes('codegen')) ({ instance } = await (await import('./julia.mjs')).instantiate(bytes));
else {   // WasmTarget: its `dart` embedder imports; JS reads no WasmGC array, so a helper module makes the strings
  const helper = new WebAssembly.Instance(new WebAssembly.Module(Buffer.from(fs.readFileSync(new URL('./wt-helper.b64', import.meta.url), 'utf8').trim(), 'base64'), { builtins: ['js-string'] }));
  const dart = { stringFromAsciiBytes: (c, s, l) => helper.exports.stringFromAsciiBytes(c, s, l), stringFromCharCodeArray: (c, s, l) => helper.exports.stringFromCharCodeArray(c, s, l),
    print: (l) => console.log(String(l)), stackTraceGetCurrent: () => new Error().stack, stackTraceToString: (t) => String(t) };
  ({ instance } = await WebAssembly.instantiate(bytes, { dart }, { builtins: ['js-string'] }));
}
const x = instance.exports;
if (input !== undefined) { const b = new TextEncoder().encode(input); x.in_resize(b.length); b.forEach((v, i) => x.in_set(i + 1, v)); }
const t0 = performance.now(); const n = x[name](...args); const ms = (performance.now() - t0).toFixed(2);
let text = '';
if (x.out_byte && n > 0) { const o = new Uint8Array(n); for (let i = 0; i < n; i++) o[i] = x.out_byte(i + 1); text = new TextDecoder().decode(o); }
console.log(`${name}(${args}) = ${n} in ${ms} ms`); if (text) console.log(text);
