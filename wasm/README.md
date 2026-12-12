# Experiment: the event form in the browser, from the Julia code (branch `experimental/wasm-submission-form`)

An investigation of `update.md` (2026-12-12): can the submission page do input, validation, repeat and preview in the
browser with the package's own Julia code compiled to WebAssembly, and send JSON to GitHub? Nothing here is used by
the package or the site.

## What was tried

Julia 1.13.4, Node 26.13, 8 cores, 16 GB. `step.jl N [codegen|target]` compiles one small piece at a time;
`run.mjs` and `demo.mjs` run the modules in Node.

| Step | What it compiles | WasmCodegen.jl 0.1.0 (main, 2026-12-08) | WasmTarget.jl 0.8.1 |
|---|---|---|---|
| 1 | `recurrence_dates` (date arithmetic) | 5 KB, 69 s, right answer | 15 KB, 97 s, right answer |
| 2 | the dates as text («last Friday of the month») | 19 KB, 64 s, right answer | 22 KB, 98 s, right answer |
| 3 | `check(::Event)` | refused: regular expressions | not run (it has no PCRE either) |
| 4 | `card_lines` + `ansi_text` | refused: regular expressions, ScopedValues; with `overrides.jl`: 204 KB, 63 s, right card | refused: `[bar; segs…]` in `card_lines` (a mixed `vcat`) |
| 5 | `JSON.parse(text, Event)` + card | not finished after 14 min, 7 GB and growing | not run |
| 7 | form model: event kept in the module, set a field, card, before/after card, language, `event_text` | 503 KB (133 KB gzip), 69 s; 2.6 ms per update | not run |

The first attempt, everything at once with JSON requests parsed into structs, ran 22 minutes to 9 GB and was stopped.

Step 7 is the result that matters: the package's real `card_lines` (with `before=`, so changes come out as
insertions and deletions), `_t` in nb/en/es, `_date_label` and `event_text` run in Node from one 133 KB (gzip)
module plus WasmCodegen's 15 KB `julia.mjs`. `node wasm/demo.mjs` shows it.

## Findings

1. **Compiling the trim-safe code works**, with WasmCodegen, for dates, the card and JSON output. It is the code
   `tangoedit` already trims, so one version of the logic is realistic for these parts.
2. **Regular expressions block both compilers.** `Regex` is PCRE2, a C library. `check`, `_ymd`, `_parse_dt`,
   `_move_stamp`, `_repeat_series`, `_host` and all of `set_field`'s parsing (`TIME_RE`, capitals, DJ prefix) use it:
   about 25 uses in eventstruct/repeat/eventform/term and 42 in issue.jl. Ways out:
   - write the fixed-shape ones by hand (as `overrides.jl` does for `_ymd`, `_parse_dt`, `_host`; they gave the
     same answers natively on six sample values);
   - or give WasmCodegen PCRE2's functions in Julia (`Config(foreign_functions)`, its `test/foreign_functions.jl` has
     a toy engine) that hand the pattern and text to JavaScript's `RegExp` through an import. That keeps the source
     unchanged, but the two engines differ in places (inline flags, byte and UTF-16 offsets), so every pattern
     would need a native-against-Wasm test. Not tried.
3. **ScopedValues block WasmCodegen** (`Core.current_scope`): `LANG` and `SITE`. Reading them only through
   `_lang()` and one `_site()` accessor would let a Wasm build replace two methods (`overrides.jl` does it crudely).
4. **`JSON.parse(text, Event)` is too heavy** to compile (StructUtils' generic machinery). Writing JSON is fine. So
   the module should not take JSON in: the page sets fields one at a time, as TangoTUI does through `set_field`.
5. **WasmTarget is stricter than `juliac --trim=safe`**: it refused `card_lines`, which `tangoedit` builds. Its
   repo is in the middle of a rebuild (see its `AGENTS.md`), and its modules import a `dart` embedder that the
   package does not ship as a file (`run.mjs` borrows the helper module from its `test/runner.jl`). It passes
   strings to JavaScript directly (`to_js_string`), which WasmCodegen does not (bytes are read one at a time
   here; `Config(import_libraries)` can hand over a whole buffer). Therapy.jl builds on WasmTarget and was not tried.
6. **WasmCodegen is early**: 0.1.0, not registered, «experimental», WasmBuilder and IRStructurizer by git
   revision. A build takes about 65 s here, most of it the compiler loading, and failures are slow to show.
7. **Browsers were not tested**, only Node 26. The modules need WasmGC (Chrome 119, Firefox 120, Safari 18.2
   according to WasmCodegen's README) and, with `try`/`catch`, `exnref`; the form must keep working without them
   (the GitHub forms stay as the fallback).

## A way to build it

1. **Form model in the module**, one state `Event` plus the original for edits: `set(field, text)` through
   `set_field` (so «2030», «kl. 20», capitals and «TDJ Ana» are handled by the same code), `problems()` through
   `field_problems`, `card()`, `diff()`, `repeat(rule…)` → dates, existing and excepted dates and the first card,
   `json()`. This needs points 2 and 3 above solved in the package first; that work also benefits `tangoedit`.
2. **The page** (`legg-til.html`, `src/render/submit.jl`): fields from `form_fields()` (labels need nb/en/es, as
   TODO.md already says for TangoTUI), language tick boxes that show the NO/EN/ES text fields, repeat options
   folded away, the preview beside the form. Editing: fetch `events.json`, set the fields from the event.
3. **Sending to GitHub** without a server: open `issues/new?template=nytt-arrangement-json.yml&json=…` with the
   JSON prefilled, as `correction_url` prefills fields today (`MAX_URL` 6000; longer: copy to the clipboard and
   open the empty form). Whether a `render: json` textarea takes a prefill was not checked. A series should travel
   as one event plus the rule (`{"event": …, "repeat": {"every": …, "until": …, "except": …}}`), expanded by
   `recurrence_dates` in `from-issue`: short, and the same code as the preview. Edits need a new JSON correction
   route (an `id` that exists = a correction).
4. **The module in CI**: built in `site-pages.yml` or, better, once per release and attached to it, since a build
   adds a minute and unregistered dependencies to every site build. A Node test should compare the module with
   native Julia on the fixture events.

## Already in this branch (plain Julia, tested)

The reviewing part of the plan needs no WebAssembly: `from-issue --author=LOGIN` (the intake workflow passes the
issue's author) adds «Sendt inn av» to the report, and the report previews the event as a card (`md_text` in
`src/render/term.jl`, the terminal card as markdown); several dates show the first card and a table of the fields
that differ; corrections show the card with insertions and deletions next to the before/after table.

## The demo page

`julia --project=wasm wasm/build.jl` compiles `wasm/form.jl` (573 KB, 78 s) and writes `wasm/demo/index.html`: one
786 KB file with the module and WasmCodegen's JavaScript host inside, so it opens from disk. A form (language tick
boxes, folded extra fields, a folded repeat panel), the card, the problems and the JSON; «Rette et som finnes» fills
the form from the calendar's `events.json` and marks changes in the card. The button opens the JSON issue form with
the JSON prefilled (for a new event; nothing is sent before that).

- `check`, `card_lines`, `recurrence_dates`, `repeat_event`, `_t` and `event_text` are the package's. `check` is
  its source text with the five patterns swapped for hand-written tests (`overrides.jl`); `cmp.jl` compares the
  replacements with the originals on the 206 fixture events and some odd stamps (all equal).
- Reading the form's texts (`build` in `form.jl`) is written for the demo, since `set_field` needs regular
  expressions. So there is no capitals rule, no «TDJ» fix and no «2030» for a time here, and messages from `check`
  are in English.
- Decided 2026-12-12: times are typed as 24-hour text («20:30», «2030», «kl. 20»; no AM/PM); no city field (the
  robot fills in the site's city); a new milonga must name its DJ, and «TBA» is accepted and stored as written. The DJ
  rule is enforced in this form only for now (the issue forms, the spreadsheet and JSON don't have it); adding it to
  the intake is a later question.
- `formtest.mjs` drives the module in Node, `domtest.mjs` runs the page's own script against a stand-in for the DOM.
  The JSON of a three-date series went through `events_from_json` without errors. **No browser has run the page.**

## Running it

```sh
julia --project=wasm -e 'using Pkg; Pkg.instantiate()'
julia --project=wasm wasm/step.jl 7            # → wasm/step7-codegen.wasm and julia.mjs (WasmCodegen's host)
node wasm/demo.mjs
julia --project=wasm wasm/step.jl 2 target     # WasmTarget; wasm/run.mjs then needs wt-helper.b64: the base64
node wasm/run.mjs wasm/step2-target.wasm dates_text 10 6   # module in WasmTarget's test/runner.jl ('AGFzbQ…')
```
