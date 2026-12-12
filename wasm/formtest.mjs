// node wasm/formtest.mjs : drive form.wasm as the page does: a new event, what the editors' form refuses or tidies,
// the preview language, a repeat rule, an edit. Prints what the page would show.
import fs from 'node:fs';
import { instantiate } from './julia.mjs';
const { instance } = await instantiate(fs.readFileSync(new URL('./form.wasm', import.meta.url)));
const KEYS = JSON.parse(fs.readFileSync(new URL('./demo/index.html', import.meta.url), 'utf8').match(/const KEYS = (\[.*?\]);/)[1]);
const x = instance.exports, enc = new TextEncoder(), dec = new TextDecoder();
const put = (s) => { const b = enc.encode(s); x.in_resize(b.length); b.forEach((v, i) => x.in_set(i + 1, v)); };
const get = (n) => { const o = new Uint8Array(n); for (let i = 0; i < n; i++) o[i] = x.out_byte(i + 1); return dec.decode(o); };
const fill = (fields, id) => { x.begin_form(); for (const [k, v] of Object.entries(fields)) { put(v); x.set_field(KEYS.indexOf(k) + 1); } if (id) { put(id); x.set_id(); } return JSON.parse(get(x.state())); };
const R = (f, s) => { put(s); x.set_repeat(f); };
const text = (h) => h.replace(/<span class="(new|old)">(.*?)<\/span>/g, (_, c, t) => c === 'new' ? `{+${t}+}` : `[-${t}-]`).replace(/<[^>]+>/g, '').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');
put('2026-10-01'); x.set_today();
console.log('empty form:', fill({}).problems);
const ev = { lang: 'nb', title: 'MILONGA PÅ LØKKA', other_title: 'Milonga at Løkka', es_title: 'Milonga en Løkka', es_description: 'Traé algo rico.', types: 'milonga,class',
  date: '16.10.2026', start_time: 'kl. 20', end: '0030', 'venue.name': 'Løkka Dans', 'venue.address': 'Thorvald Meyers gate 1', organizer: 'Løkka Tango', dj: 'TDJ Ana', price_nok: '150 kr',
  description: 'Åpen for alle.', link: 'https://example.org/m' };
let s = fill({ ...ev, link: 'aftenposten.no/m' }); console.log('notes:', s.notes);
s = fill(ev); console.log(text(s.card)); console.log('problems:', s.problems, 'notes:', s.notes); console.log(s.json);
for (const [k, v] of [['title', 'TaNgo MiLonga'], ['date', '31.02.2026'], ['date', '2026-09-30'], ['start_time', '8 pm'], ['end', '25:00'], ['price_nok', 'gratis'], ['price_nok', 'betal det du kan, forslag 100'], ['dj', ''], ['link', 'aftenposten.no']])
  console.log(`${k} = «${v}» →`, fill({ ...ev, [k]: v }).problems.join(' | ') || 'ok', k === 'price_nok' ? JSON.parse(fill({ ...ev, [k]: v }).json).pay_what_you_can : '');
for (const l of [1, 2, 0]) { x.set_lang(l); console.log(text(fill(ev).card).split('\n').slice(0, 2).join('\n')); }
fill(ev); R(1, 'week'); R(2, '1'); R(5, '2026-11-13'); R(7, '2026-11-06');
let r = JSON.parse(get(x.repeat_state())); console.log(r.dates, r.excepted, r.problems);
console.log(JSON.parse(r.json).map((e) => e.id + ' ' + e.start + ' → ' + e.end + ' ' + e.series).join('\n'));
x.clear(); const stored = { ...ev, status: 'scheduled', series: 'milonga-pa-lokka' }; fill(stored, 'milonga-pa-lokka-2026-10-16'); x.mark_before();
s = fill({ ...stored, dj: 'Bo', price_nok: '180', status: 'cancelled' }, 'milonga-pa-lokka-2026-10-16'); console.log(text(s.card), s.changed, s.problems);
fs.writeFileSync(new URL('./sample-submission.json', import.meta.url), r.json);
