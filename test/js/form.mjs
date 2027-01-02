// Runs the form script of a built legg-til.html with the real module (skjema/skjema.wasm) against a small stand-in
// for the DOM:   node form.mjs SITE_DIR PAGE '{"values":{"title-nb":"…",…},"checks":["l-en"],"types":["milonga"],"open":["rep"]}'
// With "rett":"<id>" the page is opened as ?rett=<id> (correcting that event of events.json), and the scenario is
// applied to the form it filled in.
// "untick":["2027-01-22"] then unticks those dates in the repeat list. "known":3 picks that entry of the venue list;
// "then":{"venue":"…"} types into those fields after the form has answered.
// Prints {loadedBefore, fetched, card, problems, notes, json, repeat, sendUrl, sendDisabled} as JSON. Needs a Node
// that runs WasmGC modules with exception handling (24+); exits 3 when this Node can't run the module, 1 when the page's script fails.
import fs from 'node:fs';
import path from 'node:path';
import { pathToFileURL } from 'node:url';
const [site, page, scenarioText] = process.argv.slice(2);
const scenario = JSON.parse(scenarioText || '{}');
const html = fs.readFileSync(path.join(site, page), 'utf8');
const script = html.match(/<script>(var TKF=[\s\S]*?)<\/script>/)[1];
const els = new Map(), fetched = [], notes = [];
function make(id) {
  const cls = new Set(), listeners = {};
  const e = { id, value: '', checked: false, open: false, textContent: '', attrs: {}, kids: [], listeners, options: [], disabled: false,
    classList: { add: (c) => cls.add(c), remove: (c) => cls.delete(c), contains: (c) => cls.has(c), toggle: (c, on) => (on ? cls.add(c) : cls.delete(c)) },
    set innerHTML(h) { this._html = h; this.options = [...h.matchAll(/<option value="([^"]*)"/g)].map((m) => ({ value: m[1] })); },
    get innerHTML() { return this._html || ''; },
    querySelector() { return null; }, querySelectorAll(sel) { return sel === 'input:checked' ? this.kids.filter((k) => k.checked) : sel === 'button' ? [] : query(sel); },
    addEventListener(t, f) { listeners[t] = f; }, setAttribute(k, v) { this.attrs[k] = String(v); }, getAttribute(k) { return this.attrs[k]; }, focus() {},
    parentNode: { insertBefore: (n) => notes.push([id, n.textContent]), removeChild() {} }, nextSibling: null };
  return e;
}
const el = (id) => { if (!els.has(id)) els.set(id, make(id)); return els.get(id); };
for (const m of html.matchAll(/<input type="checkbox" name="f-(type|music)" value="([^"]+)"/g)) el(m[1] === 'type' ? 'f-types' : 'f-music').kids.push({ value: m[2], checked: false });
const langDivs = [...html.matchAll(/<div data-lang="(nb|en|es)"/g)].map((m) => { const d = make('lang-' + m[1]); d.attrs['data-lang'] = m[1]; return d; });
const uiButtons = [0, 1, 2].map((n) => { const b = make('ui-' + n); b.attrs['data-ui'] = String(n); return b; });
function query(sel) {
  return sel === '[data-lang]' ? langDivs : sel === '[data-ui]' ? uiButtons : sel === 'input[name=f-type]' ? el('f-types').kids : sel === 'input[name=f-music]' ? el('f-music').kids : [];
}
el('f-l-nb').checked = true; el('f-r-unit').value = 'week'; el('f-r-n').value = '1';
globalThis.document = { getElementById: el, createElement: () => ({}) };
globalThis.location = { href: pathToFileURL(path.resolve(site, page)).href, search: scenario.rett ? '?rett=' + encodeURIComponent(scenario.rett) : '' };
let opened = null;
globalThis.window = { open: (u) => { opened = u; }, console };
globalThis.fetch = async (u) => {
  fetched.push(u); const f = path.resolve(site, path.dirname(page), u);
  return { ok: fs.existsSync(f), status: 200, arrayBuffer: async () => fs.readFileSync(f), json: async () => JSON.parse(fs.readFileSync(f, 'utf8')) };
};
try {   // can this Node run the module at all? If not, that is not the page's fault: exit 3
  const host = await import(pathToFileURL(path.resolve(site, 'skjema', 'julia.mjs')).href);
  await host.instantiate(fs.readFileSync(path.resolve(site, 'skjema', 'skjema.wasm')));
} catch (e) { console.error('this Node cannot run the module: ' + e); process.exit(3); }
(0, eval)(script);
const form = el('f-form'), loadedBefore = fetched.length;   // nothing may be fetched before the form is touched
const answered = async () => { for (let i = 0; i < 200 && !el('f-json').textContent && !/tkf-problems|tkf-note/.test(el('f-problems').innerHTML); i++) await new Promise((r) => setTimeout(r, 50)); };
let filled = null;
if (scenario.rett) { await answered(); filled = { title: el('f-title-nb').value || el('f-title-en').value, date: el('f-date').value, start: el('f-start').value, end: el('f-end').value, dj: el('f-dj').value, sendDisabled: el('f-send').disabled, problems: el('f-problems').innerHTML }; }
for (const [k, v] of Object.entries(scenario.values || {})) el('f-' + k).value = v;
for (const k of scenario.checks || []) el('f-' + k).checked = true;
for (const k of scenario.unchecks || []) el('f-' + k).checked = false;
for (const t of scenario.types || []) el('f-types').kids.find((k) => k.value === t).checked = true;
for (const k of scenario.open || []) el('f-' + k).open = true;
if (scenario.known != null) { el('f-known').value = String(scenario.known); form.listeners.input({ target: el('f-known') }); }   // a venue picked from the list
el('f-problems').innerHTML = ''; el('f-json').textContent = '';
form.listeners.input({ target: { id: 'f-' + (scenario.typing || 'venue') } });
await answered();
if (scenario.then) { for (const [k, v] of Object.entries(scenario.then)) { el('f-' + k).value = v; el('f-json').textContent = ''; form.listeners.input({ target: { id: 'f-' + k } }); await answered(); } }   // typed afterwards
for (const d of scenario.untick || []) form.listeners.input({ target: { id: '', checked: false, getAttribute: (k) => (k === 'data-d' ? d : null) } });
if (!el('f-json').textContent) { console.error('the form did not answer: ' + el('f-card').innerHTML); process.exit(1); }
if (!el('f-send').disabled) el('f-send').onclick();
const strip = (h) => h.replace(/<[^>]+>/g, '').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&quot;/g, '"').replace(/&amp;/g, '&');
console.log(JSON.stringify({ loadedBefore, fetched, card: strip(el('f-card').innerHTML), problems: [...el('f-problems').innerHTML.matchAll(/<li>(.*?)<\/li>/g)].map((m) => strip(m[1])),
  notes, json: el('f-json').textContent, repeat: strip(el('f-repout').innerHTML), boxes: [...el('f-repout').innerHTML.matchAll(/data-d="([^"]+)"( checked)?/g)].map((m) => [m[1], !!m[2]]), sendUrl: opened, sendDisabled: el('f-send').disabled,
  filled, editNote: el('f-editnote').textContent, sendText: el('f-send').textContent, repHidden: el('f-rep').classList.contains('hidden'),
  known: el('f-known').value, preview: uiButtons.map((b) => b.attrs['aria-pressed']).indexOf('true') }));
