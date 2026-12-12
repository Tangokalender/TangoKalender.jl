// node wasm/fixtest.mjs : 24-hour times as typed, the preview in the text's language, DJ for a new milonga
import fs from 'node:fs';
import { instantiate } from './julia.mjs';
const { instance } = await instantiate(fs.readFileSync(new URL('./form.wasm', import.meta.url)));
const x = instance.exports, enc = new TextEncoder(), dec = new TextDecoder();
const put = (s) => { const b = enc.encode(s); x.in_resize(b.length); b.forEach((v, i) => x.in_set(i + 1, v)); };
const get = (n) => { const o = new Uint8Array(n); for (let i = 0; i < n; i++) o[i] = x.out_byte(i + 1); return dec.decode(o); };
const F = (f, s) => { put(s); x.set_field(f); }, state = () => JSON.parse(get(x.state()));
const text = (h) => h.replace(/<[^>]+>/g, '').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');
F(1, 'Julemilonga'); F(2, 'milonga'); F(4, '2026-12-18'); F(8, 'Løkka Dans'); F(11, 'Løkka Tango'); F(19, 'Ta med noe godt.');
for (const t of ['20:30', '20.30', '2030', '930', '20', 'kl. 20:30', '8', '8 pm', '24:00', '20:60', '8:5', '12345', 'åtte'])
  { F(5, t); const s = state(); console.log(t.padEnd(10), JSON.parse(s.json).start, s.problems.filter((p) => p.startsWith('Starttid')).join()); }
F(5, '2030'); F(6, '0100'); let s = state(); console.log(JSON.parse(s.json).end, s.problems);
F(12, 'TBD'); s = state(); console.log(s.problems, JSON.parse(s.json).dj);
F(23, 'Milonga de Navidad'); F(24, 'Traé algo rico.'); F(21, 'Christmas milonga');
for (const l of [0, 1, 2]) { x.set_lang(l); console.log(text(state().card).split('\n').slice(0, 2).join('\n'), '\n', text(state().card).split('\n')[4]); }
F(2, 'practica'); F(12, ''); console.log('practica without DJ:', state().problems);
