// node wasm/demo.mjs : drive the form model of step 7 (step7-codegen.wasm) as a page would
import fs from 'node:fs';
import { instantiate } from './julia.mjs';
const { instance } = await instantiate(fs.readFileSync(new URL('./step7-codegen.wasm', import.meta.url)));
const x = instance.exports;
const put = (s) => { const b = new TextEncoder().encode(s); x.in_resize(b.length); b.forEach((v, i) => x.in_set(i + 1, v)); };
const get = (n) => { const o = new Uint8Array(n); for (let i = 0; i < n; i++) o[i] = x.out_byte(i + 1); return new TextDecoder().decode(o); };
console.log(get(x.card()));
put('Ana & <Luis>'); x.set_text(2); put('180'); x.set_text(3); put('Åpen for alle. Ta med gode sko!'); x.set_text(4);
const t0 = performance.now(); const d = get(x.diff()); console.log(d, `(${(performance.now() - t0).toFixed(1)} ms)`);
x.set_lang(1); console.log(get(x.card()));
put('cancelled'); x.set_text(5); x.set_lang(2); console.log(get(x.diff()));
console.log(get(x.json()));
