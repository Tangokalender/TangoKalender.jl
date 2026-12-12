// node wasm/domtest.mjs : run the page's own script against a small stand-in for the DOM (no browser here), type
// into the fields and print what the page would show
import fs from 'node:fs';
const html = fs.readFileSync(new URL('./demo/index.html', import.meta.url), 'utf8');
const script = html.match(/<script type="module">([\s\S]*)<\/script>/)[1];
const els = new Map();
function el(id) {
  if (!els.has(id)) {
    const cls = new Set(), kids = [];
    els.set(id, { id, value: '', checked: false, open: false, textContent: '', dataset: {}, options: [], listeners: {}, attrs: {}, kids,
      classList: { add: (c) => cls.add(c), remove: (c) => cls.delete(c), contains: (c) => cls.has(c), toggle: (c, on) => (on ? cls.add(c) : cls.delete(c)) },
      set innerHTML(h) { this._html = h; if (id === 'types' || id === 'music') { kids.length = 0; for (const m of h.matchAll(/value="([^"]+)"/g)) kids.push({ value: m[1], checked: false }); } },
      get innerHTML() { return this._html || ''; },
      querySelectorAll(sel) { return sel === 'input:checked' ? kids.filter((k) => k.checked) : []; },
      addEventListener(t, f) { this.listeners[t] = f; }, after(n) { this.note = n.textContent; }, setAttribute(k, v) { this.attrs[k] = v; }, focus() {}, scrollIntoView() {} });
  }
  return els.get(id);
}
globalThis.document = { createElement: () => ({}), getElementById: el, querySelector: (s) => el(s), querySelectorAll: (s) => s === 'input[name=type]' ? el('types').kids : s === 'input[name=music]' ? el('music').kids : [] };
globalThis.window = { open: (u) => console.log('OPEN', u.length, u.slice(0, 110)) };
globalThis.fetch = async () => { throw new Error('offline'); };
el('l-nb').checked = true;
await import('data:text/javascript;base64,' + Buffer.from(script).toString('base64'));
await new Promise((r) => setTimeout(r, 300));
const input = () => el('main').listeners.input({ target: { id: 'x' } });
const strip = (h) => h.replace(/<[^>]+>/g, '').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/&amp;/g, '&');
console.log('fatal:', el('fatal').textContent || '-', '| start:', strip(el('problems').innerHTML));
Object.assign(el('title-nb'), { value: 'Milonga på Løkka' }); el('types').kids[2].checked = true; el('date').value = '2026-12-18'; el('start').value = '20:00'; el('end').value = '00:30';
el('link').value = 'x.no/m'; el('venue').value = 'Løkka Dans'; el('address').value = 'Thorvald Meyers gate 1'; el('org').value = 'Løkka Tango'; el('price').value = '150'; input();
console.log(strip(el('card').innerHTML)); console.log('problems:', strip(el('problems').innerHTML), '| send disabled:', el('send').disabled, '| note under link:', el('link').note);
el('rep').open = true; el('r-unit').value = 'week'; el('r-n').value = '1'; el('r-count').value = '3'; input();
console.log(strip(el('repout').innerHTML).slice(0, 160)); el('send').listeners; await el('send').onclick();
el('r-count').value = '30'; input(); console.log('long:', el('sendnote').textContent);
