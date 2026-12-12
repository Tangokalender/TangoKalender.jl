# The event form on legg-til.html#skjema: fill in, check, preview and repeat in the browser, then hand the result to the
# JSON issue form on GitHub (prefilled through its link). The checking and the preview are this package's own code
# (`set_field`, `check`, `card_lines`, `recurrence_dates`, `repeat_event`), compiled to WebAssembly from wasm/form.jl
# into assets/form/skjema.wasm. `write_site` copies that module and its JavaScript host to skjema/ at the site root.
# **Only legg-til.html refers to them, and it fetches them when someone starts filling in the form**, so no other page
# and no visitor who came for the spreadsheet or the AI prompt pays for it. Without JavaScript, or in a browser that
# can't run the module, the link to the GitHub form is what is left.
const FORM_DIR="skjema"
const FORM_ASSETS=joinpath(@__DIR__,"..","..","assets","form")
"The module and its JavaScript host (WasmCodegen.jl's `julia.mjs`), as file names under `FORM_DIR`."
const FORM_FILES=("skjema.wasm","julia.mjs")
_strings!(
 "form.h2"=>("Ett arrangement – eller en serie","One event – or a series","Un evento – o una serie"),
 "form.when"=>("Når: én milonga, en workshop, eller noe som gjentas.","When: one milonga, a workshop, or something that repeats.","Cuándo: una milonga, un seminario, o algo que se repite."),
 "form.intro"=>("Fyll ut skjemaet. Det kontrolleres og forhåndsvises i nettleseren din, og ingenting sendes før du sender inn på GitHub i siste steg.",
  "Fill in the form. It is checked and previewed in your browser, and nothing is sent until you submit on GitHub in the last step.",
  "Completá el formulario. Se revisa y se previsualiza en tu navegador, y no se envía nada hasta que lo mandes en GitHub en el último paso."),
 "form.langs"=>("Jeg har tekst på","I have text in","Tengo texto en"),
 "form.title"=>("Tittel","Title","Título"),"form.title.hint"=>("uten arrangørens navn","without the organiser's name","sin el nombre del organizador"),
 "form.desc"=>("Beskrivelse","Description","Descripción"),
 "form.type"=>("Type","Type","Tipo"),"form.type.hint"=>("én eller flere","one or more","uno o más"),
 "form.date"=>("Dato","Date","Fecha"),"form.start"=>("Starttid","Start time","Hora de inicio"),"form.start.hint"=>("24-timers","24-hour","24 horas"),
 "form.end"=>("Sluttid","End time","Hora de fin"),"form.end.hint"=>("etter midnatt er greit","after midnight is fine","después de medianoche está bien"),
 "form.venue"=>("Sted","Venue","Lugar"),"form.address"=>("Adresse","Address","Dirección"),"form.org"=>("Arrangør","Organiser","Organiza"),
 "form.dj.hint"=>("skriv TBA hvis det ikke er bestemt ennå","write TBA if it isn't settled yet","escribí TBA si todavía no está definido"),
 "form.price"=>("Pris (kr)","Price (NOK)","Precio (NOK)"),"form.price.hint"=>("tom hvis ikke klar","empty if not settled","vacío si no está definido"),
 "form.link"=>("Lenke","Link","Enlace"),"form.link.hint"=>("arrangementets egen side, hvis det har en","the event's own page, if it has one","la página del evento, si tiene"),
 "form.more"=>("Flere opplysninger","More details","Más datos"),
 "form.more.hint"=>("lærere, musikk, studentpris, flere dager …","teachers, music, student price, several days …","profesores, música, precio para estudiantes, varios días …"),
 "form.teachers"=>("Lærere","Teachers","Profesores"),"form.teachers.hint"=>("skilt med komma","separated by commas","separados por comas"),
 "form.music"=>("Musikk","Music","Música"),"form.music.hint"=>("bare hvis arrangøren sier det","only if the organiser says so","solo si lo dice la organización"),
 "form.student"=>("Studentpris (kr)","Student price (NOK)","Precio para estudiantes (NOK)"),"form.class"=>("Kurspris (kr)","Class price (NOK)","Precio de la clase (NOK)"),
 "form.pwyc"=>("Betal det du kan","Pay what you can","A la gorra"),"form.pwyc.hint"=>("prisen er da et forslag","the price is then a suggestion","el precio es entonces una sugerencia"),
 "form.enddate"=>("Sluttdato","End date","Fecha final"),"form.enddate.hint"=>("bare over flere dager","only for several days","solo para varios días"),
 "form.flyer"=>("Flyer","Flyer","Flyer"),"form.flyer.hint"=>("lenke til bildet","link to the image","enlace a la imagen"),
 "form.rep"=>("Gjenta på flere datoer","Repeat on more dates","Repetir en más fechas"),
 "form.rep.unit"=>("Gjentas","Repeats","Se repite"),"form.rep.week"=>("Ukentlig","Weekly","Cada semana"),"form.rep.month"=>("Månedlig","Monthly","Cada mes"),
 "form.rep.every"=>("Hvor ofte","How often","Frecuencia"),"form.rep.n1"=>("hver","every","todas"),"form.rep.n2"=>("annenhver","every other","una de cada dos"),
 "form.rep.n3"=>("hver tredje","every third","una de cada tres"),"form.rep.n4"=>("hver fjerde","every fourth","una de cada cuatro"),
 "form.rep.on"=>("På","On","El"),"form.rep.sameday"=>("den {1}. hver gang","day {1} each time","el día {1} cada vez"),
 "form.rep.nth"=>("{1}. {2} i måneden","{2} no. {1} of the month","{2} n.º {1} del mes"),"form.rep.last"=>("siste {1} i måneden","last {1} of the month","último {1} del mes"),
 "form.rep.until"=>("Til og med","Until","Hasta"),"form.rep.until.hint"=>("tom: 6 måneder","empty: 6 months","vacío: 6 meses"),
 "form.rep.count"=>("eller antall nye datoer","or number of new dates","o cantidad de fechas nuevas"),
 "form.rep.except"=>("Unntatt datoer","Except dates","Excepto fechas"),"form.rep.except.hint"=>("ÅÅÅÅ-MM-DD, skilt med komma","YYYY-MM-DD, separated by commas","AAAA-MM-DD, separadas por comas"),
 "form.rep.sum"=>("{1} nye datoer i tillegg til {2}","{1} new dates in addition to {2}","{1} fechas nuevas además de {2}"),
 "form.rep.excepted"=>("{1} unntatt","{1} excepted","{1} exceptuadas"),"form.rep.more"=>("… og {1} til.","… and {1} more.","… y {1} más."),
 "form.preview"=>("Forhåndsvisning","Preview","Vista previa"),"form.preview.in"=>("Vis på","Show in","Ver en"),
 "form.idle"=>("Forhåndsvisningen kommer når du begynner å fylle ut.","The preview appears when you start filling in the form.","La vista previa aparece cuando empezás a completar."),
 "form.loading"=>("Laster skjemaet …","Loading the form …","Cargando el formulario …"),
 "form.failed"=>("Skjemaet kunne ikke startes i denne nettleseren. Bruk GitHub-skjemaet i stedet.","The form could not start in this browser. Use the GitHub form instead.",
  "El formulario no pudo iniciarse en este navegador. Usá el formulario de GitHub."),
 "form.ok"=>("Ser bra ut.","Looks good.","Se ve bien."),
 "form.msg.missing"=>("«{1}» mangler.","«{1}» is missing.","Falta «{1}»."),"form.msg.type"=>("«{1}»: velg minst én.","«{1}»: choose at least one.","«{1}»: elegí al menos uno."),
 "form.msg.past"=>("«{1}» ({2}) har allerede vært.","«{1}» ({2}) is in the past.","«{1}» ({2}) ya pasó."),
 "form.msg.starttime"=>("«{1}» mangler (bare arrangementer over flere dager kan være uten).","«{1}» is missing (only events over several days can do without).",
  "Falta «{1}» (solo los eventos de varios días pueden no tenerla)."),
 "form.msg.dj"=>("«DJ» mangler – skriv «TBA» hvis det ikke er bestemt ennå.","«DJ» is missing – write «TBA» if it isn't settled yet.","Falta «DJ»: escribí «TBA» si todavía no está definido."),
 "form.msg.http"=>("må være en nettadresse som begynner med https:// eller http://.","must be a web address that begins with https:// or http://.",
  "tiene que ser una dirección web que empiece con https:// o http://."),
 "form.msg.negative"=>("kan ikke være et negativt tall.","can't be a negative number.","no puede ser un número negativo."),
 "form.msg.youtube"=>("er ikke en YouTube-lenke.","is not a YouTube link.","no es un enlace de YouTube."),
 "form.msg.stamp"=>("er ikke en gyldig dato eller tid.","is not a valid date or time.","no es una fecha u hora válida."),
 "form.msg.empty"=>("mangler.","is missing.","falta."),"form.msg.one"=>("velg minst én.","choose at least one.","elegí al menos uno."),
 "form.msg.unread"=>("verdien kunne ikke leses.","the value could not be read.","no se pudo leer el valor."),
 "form.note.kept"=>("Lagret som «{1}».","Stored as «{1}».","Guardado como «{1}»."),
 "form.note.link"=>("Lagret som «{1}» – sjekk at lenken virker.","Stored as «{1}» – check that the link works.","Guardado como «{1}»: revisá que el enlace funcione."),
 "form.langreq"=>("Tittel og beskrivelse må finnes på norsk eller engelsk (spansk kan komme i tillegg).","Title and description must be in Norwegian or English (Spanish can be added).",
  "El título y la descripción tienen que estar en noruego o inglés (el castellano puede sumarse)."),
 "form.send"=>("Gå videre til GitHub ↗","Continue to GitHub ↗","Seguir a GitHub ↗"),
 "form.send.note"=>("Skjemaet på GitHub åpnes ferdig utfylt. Kryss av for samtykke og send inn der.","The GitHub form opens filled in. Tick the consent box and submit there.",
  "El formulario de GitHub se abre completo. Marcá el consentimiento y envialo ahí."),
 "form.toolong"=>("For mange datoer for en lenke: teksten er kopiert. Lim den inn i feltet «JSON» på GitHub.","Too many dates for a link: the text has been copied. Paste it into the «JSON» field on GitHub.",
  "Demasiadas fechas para un enlace: el texto se copió. Pegalo en el campo «JSON» de GitHub."),
 "form.copy"=>("Kopier JSON","Copy JSON","Copiar JSON"),"form.json"=>("JSON som sendes","JSON that is sent","JSON que se envía"),
 "form.github"=>("Vil du heller fylle ut direkte på GitHub?","Would you rather fill in the form on GitHub?","¿Preferís completar el formulario en GitHub?"),
 "form.github.link"=>("Åpne GitHub-skjemaet ↗","Open the GitHub form ↗","Abrir el formulario de GitHub ↗"),
 "form.noscript"=>("Uten JavaScript: bruk GitHub-skjemaet.","Without JavaScript: use the GitHub form.","Sin JavaScript: usá el formulario de GitHub."),
 "form.template"=>("Bruk et arrangement fra kalenderen som mal","Start from an event in the calendar","Usar un evento del calendario como modelo"),
 "form.template.find"=>("tittel, sted, arrangør eller dato","title, venue, organiser or date","título, lugar, organizador o fecha"),
 "form.template.none"=>("Ingen treff.","No matches.","Sin resultados."),
 "form.template.note"=>("Feltene er fylt ut fra «{1}». Sett ny dato.","The fields are filled in from «{1}». Set the new date.","Los campos se completaron con «{1}». Poné la fecha nueva."))
const _FORM_CSS=""".tkf{display:grid;grid-template-columns:minmax(0,1fr);gap:14px;margin-top:14px}
@media(min-width:900px){.tkf{grid-template-columns:minmax(0,1fr) minmax(0,1fr)}.tkf-side{position:sticky;top:10px;align-self:start;max-height:calc(100vh - 20px);overflow:auto}}
.tkf label{display:block;font-size:.82rem;font-weight:600;margin:10px 0 3px}.tkf label small,.tkf .hint{font-weight:400;color:var(--muted);font-size:.8rem}
.tkf input[type=text],.tkf input[type=date],.tkf input[type=number],.tkf input[type=search],.tkf select,.tkf textarea{width:100%;padding:8px 9px;border:1px solid #bfb3a8;border-radius:6px;font:inherit;background:#fff;color:inherit}
.tkf textarea{min-height:76px;resize:vertical}.tkf input:focus,.tkf select:focus,.tkf textarea:focus{outline:2px solid var(--wine);outline-offset:1px}
.tkf-row{display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));gap:0 12px}
.tkf-pills{display:flex;flex-wrap:wrap;gap:6px}.tkf-pills label{margin:0;font-weight:500;font-size:.85rem;border:1px solid #bfb3a8;border-radius:999px;padding:4px 11px;cursor:pointer;background:#fff;user-select:none}
.tkf-pills input{position:absolute;opacity:0;pointer-events:none}.tkf-pills label:has(input:checked){background:var(--wine);border-color:var(--wine);color:#fff}
.tkf-pills label:has(input:focus-visible){outline:2px solid var(--wine);outline-offset:2px}
.tkf details{border:1px solid var(--line);border-radius:8px;padding:8px 12px;margin-top:12px}.tkf details>summary{cursor:pointer;font-weight:600;font-size:.9rem}
.tkf-card{font:13px/1.55 ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;white-space:pre-wrap;overflow-wrap:anywhere;margin:0;background:#fbf9f6;border:1px solid var(--line);border-radius:8px;padding:10px 12px}
.tkf-card .sh{color:#9a918b}.tkf-card .b{font-weight:700}.tkf-card .it{font-style:italic}.tkf-card .date{color:var(--wine);font-weight:700}
.tkf-card .chip{background:#211d1c;color:#fff;border-radius:3px}.tkf-card .cancelchip{background:#a3261a;color:#fff;font-weight:700;border-radius:3px}
.tkf-card .cancelled{font-weight:700;text-decoration:line-through}.tkf-card .new{background:#fff1b8;font-weight:700;border-radius:2px}.tkf-card .old{color:#9a918b;text-decoration:line-through}
.tkf-card+.tkf-card{margin-top:8px}
.tkf-problems{margin:8px 0 0;padding:0;list-style:none}.tkf-problems li{border-left:3px solid #a3261a;background:#fbeceb;padding:5px 9px;margin:4px 0;font-size:.88rem;border-radius:0 5px 5px 0}
.tkf-ok{border-left:3px solid #2f7d4f;background:#e9f5ee;padding:5px 9px;margin:8px 0 0;font-size:.88rem;border-radius:0 5px 5px 0}
.tkf-note{font-size:.8rem;color:#6b4e00;background:#fff1b8;border-radius:5px;padding:3px 8px;margin:4px 0 0}
.tkf-dates{display:flex;flex-wrap:wrap;gap:5px;margin:8px 0}.tkf-dates span{font-size:.8rem;border-radius:5px;padding:2px 7px;border:1px solid var(--line);background:#fff}
.tkf-dates .new{background:#fff1b8;border-color:#e4cf6b}.tkf-dates .skip{color:#9a918b;text-decoration:line-through}
.tkf button{font:inherit;font-weight:600;border:1px solid var(--wine);background:var(--wine);color:#fff;border-radius:7px;padding:8px 14px;cursor:pointer}
.tkf button.plain{background:#fff;color:var(--wine)}.tkf button:disabled{opacity:.45;cursor:not-allowed}
.tkf-actions{display:flex;flex-wrap:wrap;gap:8px;margin-top:12px;align-items:center}
.tkf-json{font:12px/1.45 ui-monospace,Menlo,Consolas,monospace;background:#26151d;color:#f3e9ee;border-radius:8px;padding:10px 12px;overflow:auto;max-height:300px;margin:8px 0 0}
.tkf-found{max-height:200px;overflow:auto;margin-top:6px}.tkf-found button{display:block;width:100%;text-align:left;background:#fff;color:inherit;border:0;border-bottom:1px solid var(--line);border-radius:0;font-weight:400;padding:6px 4px;font-size:.88rem}
.tkf-langbar{display:flex;gap:6px;align-items:center;font-size:.82rem;color:var(--muted);margin-bottom:8px}.tkf-langbar button{padding:2px 9px;font-size:.8rem;background:#fff;color:var(--wine)}
.tkf-langbar button[aria-pressed=true]{background:var(--wine);color:#fff}.tkf .hidden{display:none!important}"""
_hint(key)=(h=_t(key); isempty(h) ? "" : " <small>$(_esc(h))</small>")
_form_input(id,label,hint="";attrs="")="""<div><label for="f-$id">$(_esc(label))$(isempty(hint) ? "" : " <small>$(_esc(hint))</small>")</label><input type="text" id="f-$id" autocomplete="off"$attrs></div>"""
_form_pills(name,items)=join(("<label><input type=\"checkbox\" name=\"f-$name\" value=\"$(_esc(v))\">$(_esc(l))</label>" for (v,l) in items),"")
"""
    _form_section(github_url) -> String

The form of legg-til.html#skjema in the current language: the controls, the preview column and the script. The module
is fetched on the first focus or click in the form (`skjema/` at the site root).
"""
function _form_section(github_url=submit_form_url())
 t=_t; root=_lang()=="nb" ? "" : "../"
 types=[(s,_type_label(s)) for s in TYPE_ORDER]; music=[(s,_music_label(s)) for s in sort(collect(keys(_MUSIC)))]
 lname=("nb"=>"norsk","en"=>"English","es"=>"español")
 texts(kind,tag)=join(("""<div data-lang="$l"$(l=="nb" ? "" : " class=\"hidden\"")><label for="f-$kind-$l">$(_esc(t(kind=="title" ? "form.title" : "form.desc"))) <small>$n$(kind=="title" && l=="nb" ? " · "*_esc(t("form.title.hint")) : "")</small></label>$(tag=="input" ? "<input type=\"text\" id=\"f-$kind-$l\" lang=\"$l\" autocomplete=\"off\">" : "<textarea id=\"f-$kind-$l\" lang=\"$l\"></textarea>")</div>""" for (l,n) in lname),"")
 cfg=JSON.json(Dict("keys"=>[f.key for f in form_fields()],"base"=>root*FORM_DIR*"/","feed"=>root*"events.json","jsonUrl"=>json_form_url(),"maxUrl"=>MAX_URL,
  "ui"=>findfirst(==(_lang()),["nb","en","es"])-1,"lang"=>findfirst(==(_lang()),["nb","en","es"])-1,"city"=>site_city(),"wd"=>_dn().wd,
  "T"=>merge(Dict(k=>t("form."*k) for k in ("idle","loading","failed","ok","langreq","toolong","rep.sameday","rep.nth","rep.last","rep.sum","rep.excepted","rep.more",
   "template.none","template.note")),Dict("copied"=>t("embed.copied")))))
 """<h2>$(_esc(t("form.h2")))</h2><p class="when">$(_esc(t("form.when")))</p><p>$(_esc(t("form.intro")))</p>
<noscript><p><b>$(_esc(t("form.noscript")))</b> <a href="$(_esc(github_url))">$(_esc(t("form.github.link")))</a></p></noscript>
<div class="tkf" id="f-form"><div>
<details id="f-tpl"><summary>$(_esc(t("form.template")))</summary><input type="search" id="f-q" placeholder="$(_esc(t("form.template.find")))" autocomplete="off" aria-label="$(_esc(t("form.template")))"><div class="tkf-found" id="f-found"></div></details>
<label>$(_esc(t("form.langs")))</label><div class="tkf-pills"><label><input type="checkbox" id="f-l-nb" checked>Norsk</label><label><input type="checkbox" id="f-l-en">English</label><label><input type="checkbox" id="f-l-es">Español</label></div>
$(texts("title","input"))
<label>$(_esc(t("form.type")))$(_hint("form.type.hint"))</label><div class="tkf-pills" id="f-types">$(_form_pills("type",types))</div>
<div class="tkf-row"><div><label for="f-date">$(_esc(t("form.date")))</label><input type="date" id="f-date"></div>
$(_form_input("start",t("form.start"),t("form.start.hint");attrs=" inputmode=\"numeric\" placeholder=\"20:00\" maxlength=\"9\""))$(_form_input("end",t("form.end"),t("form.end.hint");attrs=" inputmode=\"numeric\" placeholder=\"01:00\" maxlength=\"9\""))</div>
<div class="tkf-row">$(_form_input("venue",t("form.venue")))$(_form_input("address",t("form.address")))</div>
<div id="f-djbox" class="hidden">$(_form_input("dj","DJ",t("form.dj.hint")))</div>
<div class="tkf-row">$(_form_input("org",t("form.org")))$(_form_input("price",t("form.price"),t("form.price.hint");attrs=" inputmode=\"numeric\""))</div>
$(texts("desc","textarea"))
$(_form_input("link",t("form.link"),t("form.link.hint");attrs=" inputmode=\"url\" placeholder=\"https://\""))
<details id="f-more"><summary>$(_esc(t("form.more"))) <span class="hint">$(_esc(t("form.more.hint")))</span></summary>
$(_form_input("teachers",t("form.teachers"),t("form.teachers.hint")))
<label>$(_esc(t("form.music")))$(_hint("form.music.hint"))</label><div class="tkf-pills" id="f-music">$(_form_pills("music",music))</div>
<div class="tkf-row">$(_form_input("student",t("form.student");attrs=" inputmode=\"numeric\""))$(_form_input("class",t("form.class");attrs=" inputmode=\"numeric\""))</div>
<div class="tkf-pills" style="margin-top:10px"><label><input type="checkbox" id="f-pwyc">$(_esc(t("form.pwyc"))) <span class="hint">&nbsp;($(_esc(t("form.pwyc.hint"))))</span></label></div>
<label for="f-enddate">$(_esc(t("form.enddate")))$(_hint("form.enddate.hint"))</label><input type="date" id="f-enddate">
$(_form_input("flyer",t("form.flyer"),t("form.flyer.hint");attrs=" inputmode=\"url\" placeholder=\"https://\""))</details>
<details id="f-rep"><summary>$(_esc(t("form.rep"))) <span class="hint" id="f-repsum"></span></summary>
<div class="tkf-row"><div><label for="f-r-unit">$(_esc(t("form.rep.unit")))</label><select id="f-r-unit"><option value="week">$(_esc(t("form.rep.week")))</option><option value="month">$(_esc(t("form.rep.month")))</option></select></div>
<div><label for="f-r-n">$(_esc(t("form.rep.every")))</label><select id="f-r-n">$(join(("<option value=\"$i\">$(_esc(t("form.rep.n$i")))</option>" for i in 1:4),""))</select></div>
<div id="f-r-onbox" class="hidden"><label for="f-r-on">$(_esc(t("form.rep.on")))</label><select id="f-r-on"></select></div></div>
<div class="tkf-row"><div><label for="f-r-until">$(_esc(t("form.rep.until")))$(_hint("form.rep.until.hint"))</label><input type="date" id="f-r-until"></div>
<div><label for="f-r-count">$(_esc(t("form.rep.count")))</label><input type="number" id="f-r-count" min="1" max="200" step="1"></div></div>
$(_form_input("r-except",t("form.rep.except"),t("form.rep.except.hint");attrs=" placeholder=\"2026-12-24, 2026-12-31\""))
<div id="f-repout"></div></details>
</div><div class="tkf-side">
<div class="tkf-langbar">$(_esc(t("form.preview.in")))<button type="button" data-ui="0">NO</button><button type="button" data-ui="1">EN</button><button type="button" data-ui="2">ES</button></div>
<pre class="tkf-card" id="f-card" aria-live="polite" aria-label="$(_esc(t("form.preview")))"><span class="sh">$(_esc(t("form.idle")))</span></pre>
<div id="f-problems"></div>
<div class="tkf-actions"><button type="button" id="f-send" disabled>$(_esc(t("form.send")))</button><button type="button" class="plain" id="f-copy" disabled>$(_esc(t("form.copy")))</button></div>
<p class="hint" id="f-sendnote">$(_esc(t("form.send.note")))</p>
<details><summary class="hint">$(_esc(t("form.json")))</summary><pre class="tkf-json" id="f-json"></pre></details>
</div></div>
<p class="muted">$(_esc(t("form.github"))) <a href="$(_esc(github_url))" target="_blank" rel="noopener">$(_esc(t("form.github.link")))</a></p>
<script>var TKF=$(replace(cfg,"</"=>"<\\/"));
$_FORM_JS
</script>"""
end
const _FORM_JS=raw"""(function(){
'use strict';
var C=TKF,T=C.T,$=function(id){return document.getElementById('f-'+id)},form=$('form'),x=null,loading=null,last=null,lastRep=null,feed=null,tplNote='';
var R={unit:1,n:2,nth:3,weekday:4,until:5,count:6,except:7,taken:8};
var esc=function(s){return String(s).replace(/[&<>"]/g,function(c){return{'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]})};
var fmt=function(s){var a=arguments;return s.replace(/\{(\d)\}/g,function(_,i){return a[+i]})};
var enc=new TextEncoder(),dec=new TextDecoder();
function put(s){var b=enc.encode(s==null?'':String(s));x.in_resize(b.length);for(var i=0;i<b.length;i++)x.in_set(i+1,b[i])}
function get(n){var o=new Uint8Array(n);for(var i=0;i<n;i++)o[i]=x.out_byte(i+1);return dec.decode(o)}
// An empty control is not sent: the form starts empty (begin_form), and «» is not a date or a time.
function setField(key,s){var i=C.keys.indexOf(key);if(i<0)throw new Error('no form field '+key);if(s!==''&&s!=null){put(s);x.set_field(i+1)}}
function setRepeat(f,s){put(s);x.set_repeat(f)}
function checked(box){return Array.prototype.map.call(box.querySelectorAll('input:checked'),function(i){return i.value}).join(',')}
function osloToday(){return new Intl.DateTimeFormat('sv-SE',{timeZone:'Europe/Oslo'}).format(new Date())}
function langs(){return{nb:$('l-nb').checked,en:$('l-en').checked,es:$('l-es').checked}}
function mainLang(l){return l.nb||!l.en?'nb':'en'}
function val(id){return $(id).value.trim()}
// The module and its host are fetched the first time someone touches the form, never on page load.
function load(){
 if(loading)return loading;
 $('card').innerHTML='<span class="sh">'+esc(T.loading)+'</span>';
 loading=import(new URL(C.base+'julia.mjs',location.href).href).then(function(m){
  return fetch(C.base+'skjema.wasm').then(function(r){if(!r.ok)throw new Error(r.status);return r.arrayBuffer()}).then(function(b){return m.instantiate(b)})
 }).then(function(r){x=r.instance.exports;put(osloToday());x.set_today();put(C.city);x.set_city();x.set_ui_lang(C.ui);x.set_lang(C.lang);update()})   // the first update, when it is there
 .catch(function(e){x=null;$('card').innerHTML='<span class="sh">'+esc(T.failed)+'</span>';if(window.console)console.error(e)});
 return loading;
}
// The whole form into the module after every change, in the order the fields build on each other (language before
// the texts, date before the times). The language boxes decide which texts count.
function push(){
 var l=langs(),main=mainLang(l),other=main==='nb'?'en':'nb';
 x.begin_form();
 setField('lang',main);setField('title',val('title-'+main));setField('description',val('desc-'+main));
 if(l[other]){setField('other_title',val('title-'+other));setField('other_description',val('desc-'+other))}
 if(l.es){setField('es_title',val('title-es'));setField('es_description',val('desc-es'))}
 setField('types',checked($('types')));setField('music_style',checked($('music')));
 setField('date',val('date'));setField('start_time',val('start'));
 setField('end',[val('enddate'),val('end')].filter(Boolean).join(' '));   // «TT:MM», «ÅÅÅÅ-MM-DD» or both
 setField('venue.name',val('venue'));setField('venue.address',val('address'));
 setField('organizer',val('org'));setField('dj',val('dj'));setField('teachers',val('teachers'));
 setField('price_nok',val('price'));setField('pay_what_you_can',$('pwyc').checked?'ja':'');
 setField('student_price_nok',val('student'));setField('class_price_nok',val('class'));
 setField('link',val('link'));setField('flyer_url',val('flyer'));
}
function weekday(d){return((new Date(d+'T12:00').getDay()+6)%7)+1}   // Monday 1 … Sunday 7
function pushRepeat(){
 var d=val('date');
 setRepeat(R.unit,$('r-unit').value);setRepeat(R.n,$('r-n').value);
 setRepeat(R.nth,$('r-unit').value==='month'?$('r-on').value:'0');setRepeat(R.weekday,d?String(weekday(d)):'');
 setRepeat(R.until,val('r-until'));setRepeat(R.count,val('r-count'));setRepeat(R.except,val('r-except'));setRepeat(R.taken,'');
}
function monthOptions(){   // «the 16th each time», «3rd Friday», «last Friday», from the form's date
 var d=val('date'),on=$('r-on'),keep=on.value;
 if(!d){on.innerHTML='<option value="0">'+esc(fmt(T['rep.sameday'],'…'))+'</option>';return}
 var dt=new Date(d+'T12:00'),day=dt.getDate(),wd=C.wd[weekday(d)-1],nth=Math.ceil(day/7),isLast=new Date(dt.getFullYear(),dt.getMonth(),day+7).getMonth()!==dt.getMonth();
 on.innerHTML='<option value="0">'+esc(fmt(T['rep.sameday'],day))+'</option><option value="'+nth+'">'+esc(fmt(T['rep.nth'],nth,wd))+'</option>'+(isLast?'<option value="-1">'+esc(fmt(T['rep.last'],wd))+'</option>':'');
 if(Array.prototype.some.call(on.options,function(o){return o.value===keep}))on.value=keep;
}
function showLangs(){
 var l=langs();Array.prototype.forEach.call(form.querySelectorAll('[data-lang]'),function(el){el.classList.toggle('hidden',!l[el.getAttribute('data-lang')])});
 $('djbox').classList.toggle('hidden',!(checked($('types')).split(',').indexOf('milonga')>=0||$('dj').value));   // DJ: with milongas
 $('r-onbox').classList.toggle('hidden',$('r-unit').value!=='month');
}
function refresh(){if(x)update();else load()}
function setPreview(n){if(x)x.set_lang(n);C.lang=n;Array.prototype.forEach.call(form.querySelectorAll('[data-ui]'),function(o){o.setAttribute('aria-pressed',String(+o.getAttribute('data-ui')===n))})}
function update(){
 showLangs();if(!x)return;
 try{
  push();last=JSON.parse(get(x.state()));
  if($('rep').open){monthOptions();pushRepeat();lastRep=JSON.parse(get(x.repeat_state()))}else lastRep=null;
 }catch(e){$('card').innerHTML='<span class="sh">'+esc(T.failed)+'</span>';if(window.console)console.error(e);return}
 Array.prototype.forEach.call(form.querySelectorAll('.tkf-note'),function(n){n.parentNode.removeChild(n)});   // what was stored differently from what was typed, under its field
 var l=langs(),main=mainLang(l),other=main==='nb'?'en':'nb';
 var control={title:'title-'+main,description:'desc-'+main,other_title:'title-'+other,other_description:'desc-'+other,es_title:'title-es',es_description:'desc-es',
  'venue.name':'venue','venue.address':'address',organizer:'org',dj:'dj',link:'link',flyer_url:'flyer'};
 for(var i=0;i+1<last.notes.length;i+=2){
  var at=control[last.notes[i]]&&$(control[last.notes[i]]);if(!at)continue;
  var n=document.createElement('div');n.className='tkf-note';n.textContent=last.notes[i+1];at.parentNode.insertBefore(n,at.nextSibling);
 }
 $('card').innerHTML=last.card;
 var problems=last.problems.concat(lastRep?lastRep.problems.filter(function(p){return last.problems.indexOf(p)<0}):[]);
 if(!l.nb&&!l.en)problems.unshift(T.langreq);
 $('problems').innerHTML=(tplNote?'<p class="tkf-note">'+esc(tplNote)+'</p>':'')+(problems.length?'<ul class="tkf-problems">'+problems.map(function(p){return'<li>'+esc(p)+'</li>'}).join('')+'</ul>':'<p class="tkf-ok">'+esc(T.ok)+'</p>');
 var out='';
 if(lastRep){
  var all=lastRep.dates.map(function(d){return[d,'new']}).concat(lastRep.exists.concat(lastRep.excepted).map(function(d){return[d,'skip']})).sort();
  out='<p class="hint" style="margin:10px 0 0">'+esc(fmt(T['rep.sum'],lastRep.dates.length,val('date')||'–'))+(lastRep.excepted.length?', '+esc(fmt(T['rep.excepted'],lastRep.excepted.length)):'')+'.</p>'+
   '<div class="tkf-dates">'+all.map(function(a){return'<span class="'+a[1]+'">'+a[0]+'</span>'}).join('')+'</div>'+
   lastRep.cards.map(function(c){return'<pre class="tkf-card">'+c+'</pre>'}).join('')+(lastRep.dates.length>lastRep.cards.length?'<p class="hint">'+esc(fmt(T['rep.more'],lastRep.dates.length-lastRep.cards.length))+'</p>':'');
  $('repsum').textContent=lastRep.dates.length?'– '+fmt(T['rep.sum'],lastRep.dates.length,val('date')):'';
 }else $('repsum').textContent='';
 $('repout').innerHTML=out;
 var json=lastRep&&lastRep.dates.length?lastRep.json:last.json;
 $('json').textContent=json;
 var ok=!problems.length,url=C.jsonUrl+'&json='+encodeURIComponent(json);
 $('send').disabled=!ok;$('copy').disabled=!ok;
 $('send').setAttribute('data-url',url.length<=C.maxUrl?url:C.jsonUrl);
}
function fill(e){   // an event of the calendar (stored format) as the starting point of a new one: everything but its date
 var main=e.lang==='en'?'en':'nb',other=main==='nb'?'en':'nb',tr=e.translations||{},v=e.venue||{},s=e.start||'',en=e.end||'';
 ['nb','en','es'].forEach(function(l){$('title-'+l).value='';$('desc-'+l).value=''});
 $('title-'+main).value=e.title||'';$('desc-'+main).value=e.description||'';
 [other,'es'].forEach(function(l){if(tr[l]){$('title-'+l).value=tr[l].title||'';$('desc-'+l).value=tr[l].description||''}});
 $('l-nb').checked=main==='nb'||!!tr.nb;$('l-en').checked=main==='en'||!!tr.en;$('l-es').checked=!!tr.es;
 Array.prototype.forEach.call(form.querySelectorAll('input[name=f-type]'),function(i){i.checked=(e.types||[]).indexOf(i.value)>=0});
 Array.prototype.forEach.call(form.querySelectorAll('input[name=f-music]'),function(i){i.checked=(e.music_style||[]).indexOf(i.value)>=0});
 $('date').value='';$('enddate').value='';$('start').value=s.length>10?s.slice(11,16):'';$('end').value=en.length>10?en.slice(11,16):'';
 $('venue').value=v.name||'';$('address').value=v.address||'';$('org').value=e.organizer||'';$('dj').value='';$('teachers').value=(e.teachers||[]).join(', ');
 $('price').value=e.price_nok==null?'':e.price_nok;$('student').value=e.student_price_nok==null?'':e.student_price_nok;$('class').value=e.class_price_nok==null?'':e.class_price_nok;
 $('pwyc').checked=e.pay_what_you_can===true;$('link').value='';$('flyer').value='';
 if((e.teachers||[]).length||e.student_price_nok!=null||e.class_price_nok!=null||(e.music_style||[]).length)$('more').open=true;
 tplNote=fmt(T['template.note'],e.title||'');$('tpl').open=false;refresh();$('date').focus();
}
function search(){
 var words=val('q').toLowerCase().split(/\s+/).filter(Boolean),list=feed||[];
 var text=function(e){return[e.title,e.venue&&e.venue.name,e.organizer,e.start,e.dj].filter(Boolean).join(' ').toLowerCase()};
 var hits=list.filter(function(e){return words.every(function(w){return text(e).indexOf(w)>=0})}).slice(0,40);
 $('found').innerHTML=hits.map(function(e,i){return'<button type="button" data-i="'+i+'">'+esc((e.start||'').slice(0,10))+' · '+esc(e.title||'')+' <span class="hint">· '+esc((e.venue&&e.venue.name)||'')+'</span></button>'}).join('')||'<p class="hint">'+esc(T['template.none'])+'</p>';
 Array.prototype.forEach.call($('found').querySelectorAll('button'),function(b){b.onclick=function(){fill(hits[+b.getAttribute('data-i')])}});
}
setPreview(C.lang);
form.addEventListener('focusin',load);form.addEventListener('pointerdown',load);
form.addEventListener('input',function(ev){
 if(ev.target.id==='f-q'){search();return}
 var m=/^f-(?:title|desc)-(nb|en|es)$/.exec(ev.target.id);   // typing a text shows the preview in that text's language
 if(m)setPreview(['nb','en','es'].indexOf(m[1]));
 tplNote='';refresh();
});
$('rep').addEventListener('toggle',refresh);
$('tpl').addEventListener('toggle',function(){   // the calendar's own feed, fetched when the list is opened
 if(!$('tpl').open||feed)return;
 fetch(C.feed).then(function(r){return r.json()}).then(function(j){feed=Array.isArray(j)?j:j.events;search()}).catch(function(){feed=[];search()});
});
Array.prototype.forEach.call(form.querySelectorAll('[data-ui]'),function(b){b.onclick=function(){setPreview(+b.getAttribute('data-ui'));refresh()}});
$('copy').onclick=function(){navigator.clipboard.writeText($('json').textContent).then(function(){$('sendnote').textContent=T.copied})};
$('send').onclick=function(){
 var url=$('send').getAttribute('data-url'),go=function(){window.open(url,'_blank','noopener')};
 if(url.indexOf('&json=')>=0){go();return}
 $('sendnote').textContent=T.toolong;navigator.clipboard.writeText($('json').textContent).catch(function(){});go();   // too long for a link: copy, and open the empty form
};
})();"""
