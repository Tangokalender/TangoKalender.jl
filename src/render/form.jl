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
 "form.known"=>("Sted som er brukt før","A venue used before","Un lugar ya usado"),"form.known.hint"=>("fyller ut feltene under – eller skriv inn et nytt sted der","fills in the fields below – or type a new venue there","completa los campos de abajo, o escribí un lugar nuevo ahí"),
 "form.known.pick"=>("Velg sted …","Choose a venue …","Elegí un lugar …"),
 "form.venue"=>("Sted","Venue","Lugar"),"form.address"=>("Adresse","Address","Dirección"),"form.city"=>("Poststed","Town","Localidad"),"form.org"=>("Arrangør","Organiser","Organiza"),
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
 "form.flyer"=>("Flyer","Flyer","Flyer"),"form.video"=>("Video","Video","Video"),"form.video.hint"=>("lenke til YouTube eller Vimeo","YouTube or Vimeo link","enlace de YouTube o Vimeo"),"form.flyer.hint"=>("lenke til bildet","link to the image","enlace a la imagen"),
 "form.rep"=>("Gjenta på flere datoer","Repeat on more dates","Repetir en más fechas"),
 "form.rep.unit"=>("Gjentas","Repeats","Se repite"),"form.rep.week"=>("Ukentlig","Weekly","Cada semana"),"form.rep.month"=>("Månedlig","Monthly","Cada mes"),
 "form.rep.every"=>("Hvor ofte","How often","Frecuencia"),"form.rep.n1"=>("hver","every","todas"),"form.rep.n2"=>("annenhver","every other","una de cada dos"),
 "form.rep.n3"=>("hver tredje","every third","una de cada tres"),"form.rep.n4"=>("hver fjerde","every fourth","una de cada cuatro"),
 "form.rep.on"=>("På","On","El"),"form.rep.sameday"=>("den {1}. hver gang","day {1} each time","el día {1} cada vez"),
 "form.rep.nth"=>("{1}. {2} i måneden","{2} no. {1} of the month","{2} n.º {1} del mes"),"form.rep.last"=>("siste {1} i måneden","last {1} of the month","último {1} del mes"),
 "form.rep.until"=>("Til og med","Until","Hasta"),"form.rep.until.hint"=>("tom: 6 måneder","empty: 6 months","vacío: 6 meses"),
 "form.rep.count"=>("eller antall nye datoer","or number of new dates","o cantidad de fechas nuevas"),
 "form.rep.untick"=>("Fjern haken for datoer som utgår.","Untick the dates that don't apply.","Desmarcá las fechas que no van."),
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
 "form.send.note"=>("Skjemaet på GitHub åpnes ferdig utfylt. Kryss av for samtykke og send inn der. Teksten kopieres også: er feltet «JSON» tomt, lim den inn der.","The GitHub form opens filled in. Tick the consent box and submit there. The text is also copied: if the «JSON» field is empty, paste it there.",
  "El formulario de GitHub se abre completo. Marcá el consentimiento y envialo ahí. El texto también se copia: si el campo «JSON» está vacío, pegalo ahí."),
 "form.msg.long"=>("Teksten er for lang til å sendes inn herfra: kort ned beskrivelsen med omtrent {1} tegn.","The text is too long to send from here: shorten the description by about {1} characters.",
  "El texto es demasiado largo para enviarlo desde acá: acortá la descripción en unos {1} caracteres."),
 "form.toolong"=>("For mange datoer for en lenke: teksten er kopiert. Lim den inn i feltet «JSON» på GitHub.","Too many dates for a link: the text has been copied. Paste it into the «JSON» field on GitHub.",
  "Demasiadas fechas para un enlace: el texto se copió. Pegalo en el campo «JSON» de GitHub."),
 "form.copy"=>("Kopier JSON","Copy JSON","Copiar JSON"),"form.json"=>("JSON som sendes","JSON that is sent","JSON que se envía"),
 "form.github"=>("Vil du heller fylle ut direkte på GitHub?","Would you rather fill in the form on GitHub?","¿Preferís completar el formulario en GitHub?"),
 "form.github.link"=>("Åpne GitHub-skjemaet ↗","Open the GitHub form ↗","Abrir el formulario de GitHub ↗"),
 "form.noscript"=>("Uten JavaScript: bruk GitHub-skjemaet.","Without JavaScript: use the GitHub form.","Sin JavaScript: usá el formulario de GitHub."),
 "form.template"=>("Hent et arrangement fra kalenderen: rett det opp, eller bruk det som mal","Fetch an event from the calendar: correct it, or use it as a template",
  "Traer un evento del calendario: corregirlo o usarlo como modelo"),
 "form.pick.fix"=>("Rett opp","Correct","Corregir"),"form.pick.copy"=>("Bruk som mal","Use as template","Usar como modelo"),
 "form.edit.note"=>("Du retter «{1}» ({2}). Endringene er markert i forhåndsvisningen.","You are correcting «{1}» ({2}). The changes are marked in the preview.",
  "Estás corrigiendo «{1}» ({2}). Los cambios están marcados en la vista previa."),
 "form.edit.stop"=>("Avbryt rettelsen","Stop correcting","Dejar de corregir"),
 "form.edit.cancelled"=>("Arrangementet er avlyst","The event is cancelled","El evento está cancelado"),
 "form.edit.scope"=>("Gjelder","Applies to","Se aplica a"),"form.edit.one"=>("Bare denne datoen","This date only","Solo esta fecha"),
 "form.edit.series"=>("Denne og alle senere datoer i serien","This and all later dates in the series","Esta y todas las fechas posteriores de la serie"),
 "form.edit.comment"=>("Kommentar til redaktøren","Comment to the editor","Comentario para la redacción"),"form.edit.comment.hint"=>("valgfritt","optional","opcional"),
 "form.edit.send"=>("Send rettelsen via GitHub ↗","Send the correction via GitHub ↗","Enviar la corrección por GitHub ↗"),
 "form.edit.nochange"=>("Ingen endringer ennå.","No changes yet.","Todavía no hay cambios."),
 "form.edit.seriesdate"=>("«{1}» kan bare endres for én dato om gangen – velg «{2}».","«{1}» can only be changed for one date at a time – choose «{2}».",
  "«{1}» solo se puede cambiar de a una fecha: elegí «{2}»."),
 "form.edit.notfound"=>("Fant ikke arrangementet blant de kommende i kalenderen. Rett det opp på GitHub i stedet:","Couldn't find the event among the upcoming ones in the calendar. Correct it on GitHub instead:",
  "No se encontró el evento entre los próximos del calendario. Corregilo en GitHub:"),
 "form.edit.github"=>("Åpne rettelsesskjemaet på GitHub ↗","Open the correction form on GitHub ↗","Abrir el formulario de corrección en GitHub ↗"),
 "form.edit.title"=>("Rettelse","Correction","Corrección"),
 "form.template.find"=>("tittel, sted, arrangør eller dato","title, venue, organiser or date","título, lugar, organizador o fecha"),
 "form.template.none"=>("Ingen treff.","No matches.","Sin resultados."),
 "form.template.note"=>("Feltene er fylt ut fra «{1}». Sett ny dato.","The fields are filled in from «{1}». Set the new date.","Los campos se completaron con «{1}». Poné la fecha nueva."))
const _FORM_CSS=""".tkf{display:grid;grid-template-columns:minmax(0,1fr);gap:14px;margin-top:14px}
@media(min-width:900px){.tkf{grid-template-columns:minmax(0,1fr) minmax(0,1fr)}.tkf-side{position:sticky;top:10px;align-self:start;max-height:calc(100vh - 20px);overflow:auto}}
.tkf label{display:block;font-size:.82rem;font-weight:600;margin:10px 0 3px}.tkf label small,.tkf .hint{font-weight:400;color:var(--muted);font-size:.8rem}
.tkf input[type=text],.tkf input[type=date],.tkf input[type=number],.tkf input[type=search],.tkf select,.tkf textarea{width:100%;padding:8px 9px;border:1px solid #bfb3a8;border-radius:6px;font:inherit;background:#fff;color:inherit}
.tkf textarea{min-height:76px;resize:vertical}.tkf input:focus,.tkf select:focus,.tkf textarea:focus{outline:2px solid var(--wine);outline-offset:1px}
.tkf-row{display:grid;grid-template-columns:repeat(auto-fit,minmax(130px,1fr));gap:0 12px;align-items:end}
.tkf-when{grid-template-columns:repeat(2,minmax(0,1fr))}.tkf-where{grid-template-columns:minmax(0,2fr) minmax(0,1fr)}.tkf-where>:first-child{grid-column:1/-1}.tkf-when>:first-child{grid-column:1/-1}
@media(min-width:900px){main,.hero .wrap{max-width:1312px}}
@media(min-width:1200px){.tkf-when{grid-template-columns:1.2fr 1fr 1fr}.tkf-when>:first-child,.tkf-where>:first-child{grid-column:auto}.tkf-where{grid-template-columns:minmax(0,1fr) minmax(0,1.3fr) minmax(0,.7fr)}}
.tkf-pills{display:flex;flex-wrap:wrap;gap:6px}.tkf-pills label{margin:0;font-weight:500;font-size:.85rem;border:1px solid #bfb3a8;border-radius:999px;padding:4px 11px;cursor:pointer;background:#fff;user-select:none}
.tkf-pills input{position:absolute;opacity:0;pointer-events:none}.tkf-pills label:has(input:checked){background:var(--wine);border-color:var(--wine);color:#fff}
.tkf-pills label:has(input:focus-visible){outline:2px solid var(--wine);outline-offset:2px}
.tkf details{border:1px solid var(--line);border-radius:8px;padding:8px 12px;margin-top:12px}.tkf details>summary{cursor:pointer;font-weight:600;font-size:.9rem}
.tkf-card{font:13px/1.55 ui-monospace,SFMono-Regular,Menlo,Consolas,monospace;white-space:pre-wrap;overflow-wrap:anywhere;margin:0;background:#fbf9f6;border:1px solid var(--line);border-radius:8px;padding:10px 12px}
.tkf-card .sh{color:#9a918b}.tkf-card .b{font-weight:700}.tkf-card .it{font-style:italic}.tkf-card .date{color:var(--wine);font-weight:700}
.tkf-card .chip{background:#211d1c;color:#fff;border-radius:3px}.tkf-card .cancelchip{background:#a3261a;color:#fff;font-weight:700;border-radius:3px}
.tkf-card .cancelled{font-weight:700;text-decoration:line-through}.tkf-card .new{background:#fff1b8;font-weight:700;border-radius:2px}.tkf-card .old{color:#9a918b;text-decoration:line-through}
.tkf-card+.tkf-card{margin-top:8px}
.tkf-card .ln{display:block;position:relative;padding-left:3ch;min-height:1.55em}
.tkf-card .ln::before{content:"";position:absolute;left:.5ch;width:1.4ch;border:0 solid #c9c0b9}
.tkf-card .fm::before{top:0;bottom:0;border-left-width:1px}
.tkf-card .ft::before{top:.78em;bottom:0;border-left-width:1px;border-top-width:1px;border-top-left-radius:5px}
.tkf-card .fb::before{top:0;height:.78em;border-left-width:1px;border-bottom-width:1px;border-bottom-left-radius:5px}
.tkf-problems{margin:8px 0 0;padding:0;list-style:none}.tkf-problems li{border-left:3px solid #a3261a;background:#fbeceb;padding:5px 9px;margin:4px 0;font-size:.88rem;border-radius:0 5px 5px 0}
.tkf-ok{border-left:3px solid #2f7d4f;background:#e9f5ee;padding:5px 9px;margin:8px 0 0;font-size:.88rem;border-radius:0 5px 5px 0}
.tkf-note{font-size:.8rem;color:#6b4e00;background:#fff1b8;border-radius:5px;padding:3px 8px;margin:4px 0 0}
.tkf-dates{display:flex;flex-wrap:wrap;gap:5px;margin:8px 0}
.tkf-dates label{display:inline-flex;align-items:center;gap:5px;margin:0;font-size:.8rem;font-weight:400;border-radius:5px;padding:3px 8px 3px 6px;border:1px solid var(--line);background:#fff;cursor:pointer;user-select:none}
.tkf-dates input{margin:0;accent-color:var(--wine)}.tkf-dates .new{background:#fff1b8;border-color:#e4cf6b}.tkf-dates .skip{color:#9a918b;text-decoration:line-through}
.tkf button{font:inherit;font-weight:600;border:1px solid var(--wine);background:var(--wine);color:#fff;border-radius:7px;padding:8px 14px;cursor:pointer}
.tkf button.plain{background:#fff;color:var(--wine)}.tkf button:disabled{opacity:.45;cursor:not-allowed}
.tkf-actions{display:flex;flex-wrap:wrap;gap:8px;margin-top:12px;align-items:center}
.tkf-json{font:12px/1.45 ui-monospace,Menlo,Consolas,monospace;background:#26151d;color:#f3e9ee;border-radius:8px;padding:10px 12px;overflow:auto;max-height:300px;margin:8px 0 0}
.tkf-found{max-height:220px;overflow:auto;margin-top:6px}.tkf-hit{display:flex;gap:6px;align-items:center;border-bottom:1px solid var(--line);padding:5px 2px;font-size:.88rem}
.tkf-hit>span{flex:1;min-width:0}.tkf-hit button{padding:3px 9px;font-size:.8rem;white-space:nowrap}
.tkf-edit{border:1px solid var(--wine);border-radius:8px;padding:8px 12px;margin-top:12px;background:#fbf9f6}.tkf-edit p{margin:2px 0 8px;font-weight:600;font-size:.9rem}
.tkf-langbar{display:flex;gap:6px;align-items:center;font-size:.82rem;color:var(--muted);margin-bottom:8px}.tkf-langbar button{padding:2px 9px;font-size:.8rem;background:#fff;color:var(--wine)}
.tkf-langbar button[aria-pressed=true]{background:var(--wine);color:#fff}.tkf .hidden{display:none!important}"""
_hint(key)=(h=_t(key); isempty(h) ? "" : " <small>$(_esc(h))</small>")
_form_input(id,label,hint="";attrs="")="""<div><label for="f-$id">$(_esc(label))$(isempty(hint) ? "" : " <small>$(_esc(hint))</small>")</label><input type="text" id="f-$id" autocomplete="off"$attrs></div>"""
_form_pills(name,items)=join(("<label><input type=\"checkbox\" name=\"f-$name\" value=\"$(_esc(v))\">$(_esc(l))</label>" for (v,l) in items),"")
_squeeze_key(s)=filter(c->isletter(c) || isdigit(c),_unaccent(string(s);casefold=true))
"Edit distance between two strings (insert, delete, replace)."
function _editdist(a::AbstractString,b::AbstractString)
 x=collect(a); y=collect(b); row=collect(0:length(y))
 for i in eachindex(x)
  prev=row[1]; row[1]=i
  for j in eachindex(y); cur=row[j+1]; row[j+1]=min(row[j+1]+1,row[j]+1,prev+(x[i]==y[j] ? 0 : 1)); prev=cur; end
 end
 row[end]
end
"Street (letters before the house number), house number with letter, and the rest of an address, for comparing spellings."
function _addr_parts(addr)
 k=_addrkey(replace(lowercase(string(addr)),r"\b(norway|norge)\b"=>" ")); m=match(r"^(\D*?)\s*(\d+\s?[a-zæøå]?)\b(.*)$",k)
 isnothing(m) ? (_squeeze_key(k),"","") : (_squeeze_key(m[1]),_squeeze_key(m[2]),_squeeze_key(m[3]))
end
"Two spellings of one place: names at most `VENUE_NAME_DIST` edits apart, same house number, streets at most `VENUE_STREET_DIST` apart."
function _same_venue(a,b)
 _editdist(_squeeze_key(a[1]),_squeeze_key(b[1]))<=VENUE_NAME_DIST || return false
 (sa,ha,ra),(sb,hb,rb)=_addr_parts(a[2]),_addr_parts(b[2])
 ha==hb && _editdist(sa,sb)<=VENUE_STREET_DIST && (isempty(ra) || isempty(rb) || ra==rb)
end
const VENUE_NAME_DIST=2
const VENUE_STREET_DIST=3
"""
    known_venues(events) -> Vector{NTuple{3,String}}

The venues (name, address, town) of `events` for the form's «a venue used before» list, sorted by name. Spellings
of one place («Studio 64, Kirkeveien 64A» / «Studio64, Kirkeveien 64A, 0364 Oslo»; see `_same_venue`) are one entry:
the one of the newest event (by `first_seen`, then `start`). Venues without a name or an address are left out.
"""
function known_venues(events)
 seen=Dict{NTuple{3,String},Tuple{String,String}}()   # venue => (first_seen, start) of its newest event
 for e in events
  v=_val(e,"venue",nothing); v isa AbstractDict || continue
  n,a,c=(String(strip(string(something(get(v,k,nothing),"")))) for k in ("name","address","city"))
  (isempty(n) || isempty(a)) && continue
  age=(string(_val(e,"first_seen","")),string(_val(e,"start","")))
  age>get(seen,(n,a,c),("","")) && (seen[(n,a,c)]=age)
 end
 out=NTuple{3,String}[]   # newest first: a later spelling of a place already in the list is dropped
 for v in sort!(collect(keys(seen)),by=v->(seen[v],v),rev=true); any(o->_same_venue(o,v),out) || push!(out,v); end
 sort!(out,by=v->(lowercase(v[1]),v[2]))
end
"""
    _form_section(github_url; venues) -> String

The form of legg-til.html#skjema in the current language: the controls, the preview column and the script. The module
is fetched on the first focus or click in the form (`skjema/` at the site root).
"""
function _form_section(github_url=submit_form_url(); venues=NTuple{3,String}[])
 t=_t; root=_lang()=="nb" ? "" : "../"
 types=[(s,_type_label(s)) for s in TYPE_ORDER]; music=[(s,_music_label(s)) for s in sort(collect(keys(_MUSIC)))]
 lname=("nb"=>"norsk","en"=>"English","es"=>"español")
 texts(kind,tag)=join(("""<div data-lang="$l"$(l=="nb" ? "" : " class=\"hidden\"")><label for="f-$kind-$l">$(_esc(t(kind=="title" ? "form.title" : "form.desc"))) <small>$n$(kind=="title" && l=="nb" ? " · "*_esc(t("form.title.hint")) : "")</small></label>$(tag=="input" ? "<input type=\"text\" id=\"f-$kind-$l\" lang=\"$l\" autocomplete=\"off\">" : "<textarea id=\"f-$kind-$l\" lang=\"$l\"></textarea>")</div>""" for (l,n) in lname),"")
 cfg=JSON.json(Dict("keys"=>[f.key for f in form_fields()],"base"=>root*FORM_DIR*"/","feed"=>root*"events.json","jsonUrl"=>json_form_url(),"fixUrl"=>json_correct_form_url(),"maxUrl"=>MAX_URL,
  "ui"=>findfirst(==(_lang()),["nb","en","es"])-1,"lang"=>findfirst(==(_lang()),["nb","en","es"])-1,"city"=>site_city(),"venues"=>[collect(v) for v in venues],"wd"=>_dn().wd,"wd3"=>_dn().wd3,"correctUrl"=>correct_form_url(),
  "T"=>merge(Dict(k=>t("form."*k) for k in ("idle","loading","failed","ok","langreq","toolong","msg.long","rep.sameday","rep.nth","rep.last","rep.sum","rep.excepted","rep.untick","rep.more",
   "template.none","template.note","send","pick.fix","pick.copy",
   "edit.note","edit.send","edit.nochange","edit.notfound","edit.github","edit.title")),
   Dict("copied"=>t("embed.copied"),"edit.seriesdate"=>t("form.edit.seriesdate",t("form.date"),t("form.edit.one"))))))
 """<h2>$(_esc(t("form.h2")))</h2><p class="when">$(_esc(t("form.when")))</p><p>$(_esc(t("form.intro")))</p>
<noscript><p><b>$(_esc(t("form.noscript")))</b> <a href="$(_esc(github_url))">$(_esc(t("form.github.link")))</a></p></noscript>
<div class="tkf" id="f-form"><div>
<details id="f-tpl"><summary>$(_esc(t("form.template")))</summary><input type="search" id="f-q" placeholder="$(_esc(t("form.template.find")))" autocomplete="off" aria-label="$(_esc(t("form.template")))"><div class="tkf-found" id="f-found"></div></details>
<div class="tkf-edit hidden" id="f-edit"><p id="f-editnote"></p>
<div class="tkf-pills"><label><input type="checkbox" id="f-cancelled">$(_esc(t("form.edit.cancelled")))</label></div>
<div id="f-scopebox" class="hidden"><label>$(_esc(t("form.edit.scope")))</label><div class="tkf-pills"><label><input type="radio" name="f-scope" id="f-scope-one" checked>$(_esc(t("form.edit.one")))</label><label><input type="radio" name="f-scope" id="f-scope-series">$(_esc(t("form.edit.series")))</label></div></div>
$(_form_input("comment",t("form.edit.comment"),t("form.edit.comment.hint")))
<div class="tkf-actions"><button type="button" class="plain" id="f-stop">$(_esc(t("form.edit.stop")))</button></div></div>
<label>$(_esc(t("form.langs")))</label><div class="tkf-pills"><label><input type="checkbox" id="f-l-nb" checked>Norsk</label><label><input type="checkbox" id="f-l-en">English</label><label><input type="checkbox" id="f-l-es">Español</label></div>
$(texts("title","input"))
<label>$(_esc(t("form.type")))$(_hint("form.type.hint"))</label><div class="tkf-pills" id="f-types">$(_form_pills("type",types))</div>
<div class="tkf-row tkf-when"><div><label for="f-date">$(_esc(t("form.date")))</label><input type="date" id="f-date"></div>
$(_form_input("start",t("form.start"),t("form.start.hint");attrs=" inputmode=\"numeric\" placeholder=\"20:00\" maxlength=\"9\""))$(_form_input("end",t("form.end"),t("form.end.hint");attrs=" inputmode=\"numeric\" placeholder=\"01:00\" maxlength=\"9\""))</div>
$(isempty(venues) ? "" : """<div><label for="f-known">$(_esc(t("form.known"))) <small>$(_esc(t("form.known.hint")))</small></label><select id="f-known"><option value="">$(_esc(t("form.known.pick")))</option>$(join(("<option value=\"$(i-1)\">$(_esc(v[1]*" – "*v[2]*(v[3] in ("",site_city()) || occursin(lowercase(v[3]),lowercase(v[2])) ? "" : ", "*v[3])))</option>" for (i,v) in enumerate(venues)),""))</select></div>
""")<div class="tkf-row tkf-where">$(_form_input("venue",t("form.venue")))$(_form_input("address",t("form.address")))$(_form_input("city",t("form.city");attrs=" value=\"$(_esc(site_city()))\""))</div>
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
$(_form_input("flyer",t("form.flyer"),t("form.flyer.hint");attrs=" inputmode=\"url\" placeholder=\"https://\""))
$(_form_input("video",t("form.video"),t("form.video.hint");attrs=" inputmode=\"url\" placeholder=\"https://\""))</details>
<details id="f-rep"><summary>$(_esc(t("form.rep"))) <span class="hint" id="f-repsum"></span></summary>
<div class="tkf-row"><div><label for="f-r-unit">$(_esc(t("form.rep.unit")))</label><select id="f-r-unit"><option value="week">$(_esc(t("form.rep.week")))</option><option value="month">$(_esc(t("form.rep.month")))</option></select></div>
<div><label for="f-r-n">$(_esc(t("form.rep.every")))</label><select id="f-r-n">$(join(("<option value=\"$i\">$(_esc(t("form.rep.n$i")))</option>" for i in 1:4),""))</select></div>
<div id="f-r-onbox" class="hidden"><label for="f-r-on">$(_esc(t("form.rep.on")))</label><select id="f-r-on"></select></div></div>
<div class="tkf-row"><div><label for="f-r-until">$(_esc(t("form.rep.until")))$(_hint("form.rep.until.hint"))</label><input type="date" id="f-r-until"></div>
<div><label for="f-r-count">$(_esc(t("form.rep.count")))</label><input type="number" id="f-r-count" min="1" max="200" step="1"></div></div>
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
var C=TKF,T=C.T,$=function(id){return document.getElementById('f-'+id)},form=$('form'),x=null,loading=null,last=null,lastRep=null,feed=null,tplNote='',edit=null,off={},focusDate='';   // edit: the stored event being corrected; off: the dates of the repeat rule that were unticked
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
function mainLang(l){if(edit){var m=edit.lang==='en'?'en':'nb';if(l[m])return m}return l.nb||!l.en?'nb':'en'}   // a correction keeps the event's language while its box is ticked
function val(id){return $(id).value.trim()}
// The module and its host are fetched the first time someone touches the form, never on page load.
function load(){
 if(loading)return loading;
 $('card').innerHTML='<span class="sh">'+esc(T.loading)+'</span>';
 loading=import(new URL(C.base+'julia.mjs',location.href).href).then(function(m){
  return fetch(C.base+'skjema.wasm').then(function(r){if(!r.ok)throw new Error(r.status);return r.arrayBuffer()}).then(function(b){return m.instantiate(b)})
 }).then(function(r){x=r.instance.exports;put(osloToday());x.set_today();put(C.city);x.set_city();x.set_ui_lang(C.ui);x.set_lang(C.lang);update()})   // the first update, when it is there
 .catch(function(e){x=null;$('card').innerHTML='<span class="sh">'+esc(T.failed)+'</span>';if(edit)onGitHub(edit.id);if(window.console)console.error(e)});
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
 setField('venue.name',val('venue'));setField('venue.address',val('address'));setField('venue.city',val('city')||C.city);
 setField('organizer',val('org'));setField('dj',val('dj'));setField('teachers',val('teachers'));
 setField('price_nok',val('price'));setField('pay_what_you_can',$('pwyc').checked?'ja':'');
 setField('student_price_nok',val('student'));setField('class_price_nok',val('class'));
 setField('link',val('link'));setField('flyer_url',val('flyer'));setField('video',val('video'));
 if(edit){setField('status',$('cancelled').checked?'cancelled':'scheduled');put(edit.id);x.set_id()}   // a correction: the stored event's id
}
function weekday(d){return((new Date(d+'T12:00').getDay()+6)%7)+1}   // Monday 1 … Sunday 7
function pushRepeat(){
 var d=val('date');
 setRepeat(R.unit,$('r-unit').value);setRepeat(R.n,$('r-n').value);
 setRepeat(R.nth,$('r-unit').value==='month'?$('r-on').value:'0');setRepeat(R.weekday,d?String(weekday(d)):'');
 setRepeat(R.until,val('r-until'));setRepeat(R.count,val('r-count'));setRepeat(R.except,'');
 setRepeat(R.taken,Object.keys(off).join(','));   // unticked dates go in as «taken»: left out but still counted, so «5 dates» doesn't grow a sixth at the end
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
 $('edit').classList.toggle('hidden',!edit);$('rep').classList.toggle('hidden',!!edit);$('scopebox').classList.toggle('hidden',!(edit&&edit.series));
 $('send').textContent=edit?T['edit.send']:T.send;
}
function scope(){return edit&&edit.series&&$('scope-series').checked?'series':'one'}
// A correction travels as {"correct": id, "scope": …, "comment": …, "event": the whole event as it should be}.
// A correction carries only what changed (a long description would not fit in a link): the fields that differ from the
// event as the form was filled in, `null` for one that is gone.
function correction(json){
 var cur=JSON.parse(json),b=edit.before,ch={},k,o={correct:edit.id,scope:scope()};
 if(val('comment'))o.comment=val('comment');
 if(!b){o.event=cur;return JSON.stringify(o,null,1)}
 for(k in cur)if(JSON.stringify(cur[k])!==JSON.stringify(b[k]))ch[k]=cur[k];
 for(k in b)if(!(k in cur))ch[k]=null;
 o.changes=ch;return JSON.stringify(o,null,1)
}
function onGitHub(id){   // the way out when the form can't correct this event: the correction form on GitHub
 $('problems').innerHTML='<p class="tkf-note">'+esc(T['edit.notfound'])+' <a href="'+esc(C.correctUrl+'&arrangement_id='+encodeURIComponent(id))+'" target="_blank" rel="noopener">'+esc(T['edit.github'])+'</a></p>';
}
function refresh(){if(x)update();else load()}
function setPreview(n){if(x)x.set_lang(n);C.lang=n;Array.prototype.forEach.call(form.querySelectorAll('[data-ui]'),function(o){o.setAttribute('aria-pressed',String(+o.getAttribute('data-ui')===n))})}
function update(){
 showLangs();if(!x)return;
 try{
  push();last=JSON.parse(get(x.state()));
  if($('rep').open&&!edit){monthOptions();pushRepeat();lastRep=JSON.parse(get(x.repeat_state()));
   if(lastRep.dates.length||lastRep.exists.length)Object.keys(off).forEach(function(d){if(lastRep.exists.indexOf(d)<0)delete off[d]});   // a tick removed under another rule is forgotten
  }else lastRep=null;
 }catch(e){$('card').innerHTML='<span class="sh">'+esc(T.failed)+'</span>';if(window.console)console.error(e);return}
 Array.prototype.forEach.call(form.querySelectorAll('.tkf-note'),function(n){n.parentNode.removeChild(n)});   // what was stored differently from what was typed, under its field
 var l=langs(),main=mainLang(l),other=main==='nb'?'en':'nb';
 var control={title:'title-'+main,description:'desc-'+main,other_title:'title-'+other,other_description:'desc-'+other,es_title:'title-es',es_description:'desc-es',
  'venue.name':'venue','venue.address':'address','venue.city':'city',organizer:'org',dj:'dj',link:'link',flyer_url:'flyer'};
 for(var i=0;i+1<last.notes.length;i+=2){
  var at=control[last.notes[i]]&&$(control[last.notes[i]]);if(!at)continue;
  var n=document.createElement('div');n.className='tkf-note';n.textContent=last.notes[i+1];at.parentNode.insertBefore(n,at.nextSibling);
 }
 $('card').innerHTML=last.card;
 var problems=last.problems.concat(lastRep?lastRep.problems.filter(function(p){return last.problems.indexOf(p)<0}):[]);
 if(!l.nb&&!l.en)problems.unshift(T.langreq);
 if(edit&&scope()==='series'&&(val('date')!==(edit.start||'').slice(0,10)||val('enddate')!==edit.enddate))problems.push(T['edit.seriesdate']);
 // The link to GitHub carries the JSON, and GitHub refuses addresses over about 8 000 characters (`maxUrl` keeps a
 // margin): indented JSON if it fits, else compact. A text that still doesn't fit is a problem to fix here; only a
 // series with many dates goes by the clipboard.
 var json=edit?correction(last.json):lastRep&&lastRep.dates.length?lastRep.json:last.json;
 var base=edit?C.fixUrl+'&title='+encodeURIComponent(T['edit.title']+': '+(edit.title||'')+' ('+(edit.start||'').slice(0,10)+')'):C.jsonUrl;
 var mk=function(j){return base+'&json='+encodeURIComponent(j)},tight=function(j){try{return JSON.stringify(JSON.parse(j))}catch(e){return j}};
 var url=mk(json);if(url.length>C.maxUrl)url=mk(tight(json));
 if(url.length>C.maxUrl){
  var one=edit?url:mk(tight(last.json));
  if(one.length>C.maxUrl)problems.push(fmt(T['msg.long'],Math.ceil((one.length-C.maxUrl)/10)*10));
  url=base;
 }
 var same=edit&&!last.changed;
 $('problems').innerHTML=(tplNote?'<p class="tkf-note">'+esc(tplNote)+'</p>':'')+(same&&!problems.length?'<p class="tkf-note">'+esc(T['edit.nochange'])+'</p>':problems.length?'<ul class="tkf-problems">'+problems.map(function(p){return'<li>'+esc(p)+'</li>'}).join('')+'</ul>':'<p class="tkf-ok">'+esc(T.ok)+'</p>');
 var out='';
 if(lastRep){
  // every date of the rule as a ticked box; unticking one leaves that date out (`off`)
  var all=lastRep.dates.map(function(d){return[d,'new']}).concat(lastRep.exists.map(function(d){return[d,'skip']})).sort();
  out='<p class="hint" style="margin:10px 0 0">'+esc(fmt(T['rep.sum'],lastRep.dates.length,val('date')||'–'))+(lastRep.exists.length?', '+esc(fmt(T['rep.excepted'],lastRep.exists.length)):'')+'.'+(all.length?' '+esc(T['rep.untick']):'')+'</p>'+
   '<div class="tkf-dates">'+all.map(function(a){return'<label class="'+a[1]+'"><input type="checkbox" data-d="'+a[0]+'"'+(a[1]==='new'?' checked':'')+'>'+esc(C.wd3[weekday(a[0])-1])+' '+a[0]+'</label>'}).join('')+'</div>'+
   lastRep.cards.map(function(c){return'<pre class="tkf-card">'+c+'</pre>'}).join('')+(lastRep.dates.length>lastRep.cards.length?'<p class="hint">'+esc(fmt(T['rep.more'],lastRep.dates.length-lastRep.cards.length))+'</p>':'');
  $('repsum').textContent=lastRep.dates.length?'– '+fmt(T['rep.sum'],lastRep.dates.length,val('date')):'';
 }else $('repsum').textContent='';
 $('repout').innerHTML=out;
 if(focusDate){var box=$('repout').querySelector('input[data-d="'+focusDate+'"]');focusDate='';if(box)box.focus()}   // the list was redrawn: the box just used keeps the focus
 $('json').textContent=json;
 var ok=!problems.length&&!(edit&&!last.changed);
 $('send').disabled=!ok;$('copy').disabled=!ok;
 $('send').setAttribute('data-url',url);
}
function nextDay(d){var p=d.split('-');return new Date(Date.UTC(+p[0],+p[1]-1,+p[2]+1)).toISOString().slice(0,10)}
function stopEdit(){if(!edit)return;edit=null;if(x)x.clear();$('cancelled').checked=false;$('scope-one').checked=true;$('scope-series').checked=false;$('comment').value=''}
// An event of the calendar (stored format) into the form: as the template of a new one (everything but its date, DJ and
// links), or with `fix` to correct it (everything; the module then keeps it as «before» and marks what changes).
function fill(e,fix){
 stopEdit();off={};
 var main=e.lang==='en'?'en':'nb',other=main==='nb'?'en':'nb',tr=e.translations||{},v=e.venue||{},s=e.start||'',en=e.end||'';
 ['nb','en','es'].forEach(function(l){$('title-'+l).value='';$('desc-'+l).value=''});
 $('title-'+main).value=e.title||'';$('desc-'+main).value=e.description||'';
 [other,'es'].forEach(function(l){if(tr[l]){$('title-'+l).value=tr[l].title||'';$('desc-'+l).value=tr[l].description||''}});
 $('l-nb').checked=main==='nb'||!!tr.nb;$('l-en').checked=main==='en'||!!tr.en;$('l-es').checked=!!tr.es;
 Array.prototype.forEach.call(form.querySelectorAll('input[name=f-type]'),function(i){i.checked=(e.types||[]).indexOf(i.value)>=0});
 Array.prototype.forEach.call(form.querySelectorAll('input[name=f-music]'),function(i){i.checked=(e.music_style||[]).indexOf(i.value)>=0});
 $('date').value='';$('enddate').value='';$('start').value=s.length>10?s.slice(11,16):'';$('end').value=en.length>10?en.slice(11,16):'';
 $('venue').value=v.name||'';$('address').value=v.address||'';$('city').value=v.city||C.city;$('org').value=e.organizer||'';$('dj').value='';$('teachers').value=(e.teachers||[]).join(', ');
 $('price').value=e.price_nok==null?'':e.price_nok;$('student').value=e.student_price_nok==null?'':e.student_price_nok;$('class').value=e.class_price_nok==null?'':e.class_price_nok;
 $('pwyc').checked=e.pay_what_you_can===true;$('link').value='';$('flyer').value='';$('video').value='';
 if((e.teachers||[]).length||e.student_price_nok!=null||e.class_price_nok!=null||(e.music_style||[]).length)$('more').open=true;
 $('tpl').open=false;syncKnown();
 if(!fix){tplNote=fmt(T['template.note'],e.title||'');refresh();$('date').focus();return}
 var d0=s.slice(0,10),d1=en.slice(0,10),t0=s.length>10?s.slice(11,16):'',t1=en.length>10?en.slice(11,16):'';   // an end before 06-ish the next day is the same evening
 var several=en&&!(t1&&t0&&(d1===d0||(d1===nextDay(d0)&&t1<=t0)));
 $('date').value=d0;$('enddate').value=several?d1:'';$('dj').value=e.dj||'';$('link').value=e.link||'';$('flyer').value=e.flyer_url||'';$('video').value=e.video?(e.video.platform==='vimeo'?'https://vimeo.com/':'https://youtu.be/')+e.video.id:'';
 $('cancelled').checked=e.status==='cancelled';if(several||e.flyer_url||e.video)$('more').open=true;$('rep').open=false;
 tplNote='';$('editnote').textContent=fmt(T['edit.note'],e.title||'',d0);
 edit={id:e.id,title:e.title,start:s,series:e.series,lang:e.lang,enddate:$('enddate').value};
 return load().then(function(){if(!x){onGitHub(e.id);return}showLangs();push();x.mark_before();update();if(edit&&last&&last.json)edit.before=JSON.parse(last.json)});   // the form as filled in is «before»
}
// The «a venue used before» list shows the venue whose name, address and town are in the fields, else nothing.
function syncKnown(){
 if(!C.venues.length)return;var n=val('venue'),a=val('address'),c=val('city')||C.city,k='';
 C.venues.forEach(function(v,i){if(v[0]===n&&v[1]===a&&(v[2]||C.city)===c)k=String(i)});$('known').value=k;
}
function search(){
 var words=val('q').toLowerCase().split(/\s+/).filter(Boolean),list=feed||[];
 var text=function(e){return[e.title,e.venue&&e.venue.name,e.organizer,e.start,e.dj].filter(Boolean).join(' ').toLowerCase()};
 var hits=list.filter(function(e){return words.every(function(w){return text(e).indexOf(w)>=0})}).slice(0,40);
 $('found').innerHTML=hits.map(function(e,i){return'<div class="tkf-hit"><span>'+esc((e.start||'').slice(0,10))+' · '+esc(e.title||'')+' <span class="hint">· '+esc((e.venue&&e.venue.name)||'')+'</span></span>'+
  '<button type="button" data-i="'+i+'" data-fix="1">'+esc(T['pick.fix'])+'</button><button type="button" class="plain" data-i="'+i+'">'+esc(T['pick.copy'])+'</button></div>'}).join('')||'<p class="hint">'+esc(T['template.none'])+'</p>';
 Array.prototype.forEach.call($('found').querySelectorAll('button'),function(b){b.onclick=function(){fill(hits[+b.getAttribute('data-i')],!!b.getAttribute('data-fix'))}});
}
setPreview(C.lang);
form.addEventListener('focusin',load);form.addEventListener('pointerdown',load);
form.addEventListener('input',function(ev){
 if(ev.target.id==='f-q'){search();return}
 if(ev.target.id==='f-known'){var kv=C.venues[+ev.target.value];if(ev.target.value!==''&&kv){$('venue').value=kv[0];$('address').value=kv[1];$('city').value=kv[2]||C.city}}
 else if(/^f-(venue|address|city)$/.test(ev.target.id))syncKnown();
 var day=ev.target.getAttribute&&ev.target.getAttribute('data-d');   // a date of the repeat list ticked or unticked
 if(day){if(ev.target.checked)delete off[day];else off[day]=1;focusDate=day}
 var m=/^f-(?:title|desc)-(nb|en|es)$/.exec(ev.target.id);   // typing a text shows the preview in that text's language
 if(m)setPreview(['nb','en','es'].indexOf(m[1]));
 tplNote='';refresh();
});
$('rep').addEventListener('toggle',refresh);
function getFeed(){   // the calendar's own feed (upcoming events), fetched when it is first needed
 return feed?Promise.resolve(feed):fetch(C.feed).then(function(r){return r.json()}).then(function(j){feed=Array.isArray(j)?j:j.events;return feed}).catch(function(){feed=[];return feed});
}
$('tpl').addEventListener('toggle',function(){if($('tpl').open)getFeed().then(search)});
$('stop').onclick=function(){stopEdit();refresh()};
// «Rett opp» on an event's card leads here with ?rett=<id>: the form opens with that event loaded.
var want=/[?&]rett=([^&#]*)/.exec(location.search||'');
if(want){want=decodeURIComponent(want[1]);getFeed().then(function(list){
 var e=list.filter(function(v){return v.id===want})[0];if(e)fill(e,true);else onGitHub(want);
})}
Array.prototype.forEach.call(form.querySelectorAll('[data-ui]'),function(b){b.onclick=function(){setPreview(+b.getAttribute('data-ui'));refresh()}});
$('copy').onclick=function(){navigator.clipboard.writeText($('json').textContent).then(function(){$('sendnote').textContent=T.copied})};
$('send').onclick=function(){
 var url=$('send').getAttribute('data-url'),go=function(){window.open(url,'_blank','noopener')};
 try{navigator.clipboard.writeText($('json').textContent).catch(function(){})}catch(e){}   // always copied, in case the GitHub form opens without the text
 if(url.indexOf('&json=')<0)$('sendnote').textContent=T.toolong;   // too long for a link: the empty form opens
 go();
};
})();"""
