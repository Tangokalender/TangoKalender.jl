# The form model behind the form on legg-til.html (src/render/form.jl), compiled to assets/form/skjema.wasm by build.jl. The module keeps the form's event; the page starts
# over (`begin_form`) and sets the fields one at a time (bytes in) after every change, then reads back the problems,
# the card, the card against the stored event, the dates of a repeat rule and the JSON (bytes out). Everything about
# events is the package's own code: `set_field` (the editors' form: dates, «2030», capitals, «TDJ Ana»), `check`,
# `card_lines`, `recurrence_dates`, `repeat_event`, `_t`, `event_text`. What is written here is the plumbing and the
# rules of this page (what must be filled in, DJ for a new milonga).
using TangoKalender, Dates
import JSON
const TK=TangoKalender
include("overrides.jl")

const IN=UInt8[]; const OUT=UInt8[]
in_resize(n::Int32)::Int32=(resize!(IN,n); Int32(length(IN)))
in_set(i::Int32, b::Int32)::Int32=(IN[i]=b%UInt8; Int32(0))
out_byte(i::Int32)::Int32=Int32(OUT[i])
_out(s::String)=(resize!(OUT,ncodeunits(s)); copyto!(OUT,codeunits(s)); Int32(length(OUT)))

"The form's fields: the page sets field `i` of this list (build.jl gives it the keys in the same order)."
const FIELDS=TK.form_fields()
const EV=Ref(TK.Event())
const ERR=fill("",length(FIELDS))          # what `set_field` refused, per field
const NOTE=fill("",length(FIELDS))         # what `set_field` stored differently from what was typed, per field
const BEFORE=Ref{Union{Nothing,TK.Event}}(nothing)
const TODAY=Ref(Date(2026,1,1))
# repeat options
const R_UNIT=1; const R_N=2; const R_NTH=3; const R_WEEKDAY=4; const R_UNTIL=5; const R_COUNT=6; const R_EXCEPT=7; const R_TAKEN=8
const REP=fill("",8)

_req()=String(strip(String(copy(IN))))
"Start filling in the form from nothing."
begin_form()::Int32=(EV[]=TK.Event(); fill!(ERR,""); fill!(NOTE,""); Int32(0))
"Set field `i` of `FIELDS` from the request text, through the editors' `set_field`; 1 when the text was refused."
function set_field(i::Int32)::Int32
 1<=i<=length(FIELDS) || return Int32(0)
 try
  f=FIELDS[i]; typed=_req(); EV[]=TK.set_field(EV[],f,typed); ERR[i]=""
  if f.kind in (:text,:longtext,:url)   # tell the sender what was tidied: capitals, «TDJ Ana», https:// in front of «x.no»
   kept=_kept(EV[],f.key)
   NOTE[i]=kept==typed ? "" : TK._t(f.kind===:url ? "form.note.link" : "form.note.kept",kept)
  end
  Int32(0)
 catch err
  err isa ArgumentError || rethrow()
  m=err.msg; ERR[i]=m isa String ? m : "«$(TK.field_label(FIELDS[i]))»: $(TK._t("form.msg.unread"))"; Int32(1)
 end
end
"The text the event holds for form field `k` (the text fields; `field_text` reads through JSON and doesn't compile to Wasm yet)."
function _kept(e::TK.Event, k::String)
 v=e.venue; ts=e.translations; o=isnothing(ts) ? nothing : TK._other_lang(e)=="en" ? ts.en : ts.nb; es=isnothing(ts) ? nothing : ts.es
 x=k=="title" ? e.title : k=="description" ? e.description : k=="organizer" ? e.organizer : k=="dj" ? e.dj : k=="link" ? e.link :
  k=="flyer_url" ? e.flyer_url : k=="venue.name" ? (isnothing(v) ? nothing : v.name) : k=="venue.address" ? (isnothing(v) ? nothing : v.address) : k=="venue.city" ? (isnothing(v) ? nothing : v.city) :
  k=="other_title" ? (isnothing(o) ? nothing : o.title) : k=="other_description" ? (isnothing(o) ? nothing : o.description) :
  k=="es_title" ? (isnothing(es) ? nothing : es.title) : k=="es_description" ? (isnothing(es) ? nothing : es.description) : nothing
 something(x,"")
end
"""
A `check` message («link: "x" must start with …», English, by JSON key) as the page says it: the field's name and
a plain sentence in the page's language. Unknown messages keep their English text after the label.
"""
function _nb(m::String)
 i=findfirst(':',m); isnothing(i) && return m
 key=String(SubString(m,1,prevind(m,i))); label=key
 for f in FIELDS; (f.key==key || key in f.checks) && (label=TK.field_label(f); break); end
 why=endswith(m,"must not be empty") ? TK._t("form.msg.empty") : endswith(m,"needs at least one type") ? TK._t("form.msg.one") :
  endswith(m,"must start with http:// or https://") ? TK._t("form.msg.http") :
  endswith(m,"must not be negative") ? TK._t("form.msg.negative") : endswith(m,"is not a YouTube id") ? TK._t("form.msg.youtube") :
  occursin("must be YYYY-MM-DD",m) ? TK._t("form.msg.stamp") : String(strip(SubString(m,nextind(m,i))))
 "«$label»: $why"
end
"The id of the stored event being corrected (a new event gets its id from its title and date)."
set_id()::Int32=(EV[]=TK._put(EV[],Val(:id),_req()); Int32(0))
"Set repeat option `f` to the request text."
set_repeat(f::Int32)::Int32=(1<=f<=8 && (REP[f]=_req()); Int32(0))
"Forget the stored event and the repeat options (a new event)."
clear()::Int32=(begin_form(); fill!(REP,""); BEFORE[]=nothing; Int32(0))
"The page's date in Oslo, from the request (YYYY-MM-DD)."
set_today()::Int32=(d=TK._ymd(_req()); isnothing(d) || (TODAY[]=d); Int32(0))
"The site's city, from the request (for interface texts that name it)."
set_city()::Int32=(TK.WASM_CITY[]=_req(); Int32(0))
_langname(l::Int32)=l==1 ? "en" : l==2 ? "es" : "nb"
"The page's language (0 nb, 1 en, 2 es): messages and field names come in it."
set_ui_lang(l::Int32)::Int32=(TK.WASM_LANG[]=_langname(l); l)
"The preview's language, which the visitor can switch: the cards are drawn in it."
set_lang(l::Int32)::Int32=(PREVIEW[]=_langname(l); l)
const PREVIEW=Ref("nb")
"The card of `e` as HTML in the preview's language, with what differs from `before` marked."
function _card(e::TK.Event, before::Union{Nothing,TK.Event})
 ui=TK.WASM_LANG[]; TK.WASM_LANG[]=PREVIEW[]
 h=_html(TK.card_lines(_view(e);before=_view(before),width=64)); TK.WASM_LANG[]=ui; h
end
_label(k::String)=TK._t("field."*k)

_list(s::String)=String[String(strip(x)) for x in split(s,',') if !isempty(strip(x))]
"The event the form describes (with its id), and what is wrong with the input (Norwegian, naming the field)."
function build()
 e=EV[]; p=String[]; baddate=false; badstart=false
 for (i,m) in enumerate(ERR)   # a date that can't be read also stops the times; say it once
  isempty(m) && continue; k=FIELDS[i].key
  (k=="start_time" && baddate) || (k=="end" && (baddate || badstart)) || push!(p,m)
  k=="date" && (baddate=true); k=="start_time" && (badstart=true)
 end
 d=TK._ymd(e.start)
 miss(k)=push!(p,TK._t("form.msg.missing",_label(k)))
 isempty(e.title) && isempty(ERR[findfirst(f->f.key=="title",FIELDS)]) && miss("title")
 isempty(e.types) && push!(p,TK._t("form.msg.type",_label("types")))
 isnothing(d) && !baddate && miss("date")
 !isnothing(d) && isnothing(BEFORE[]) && d<TODAY[] && push!(p,TK._t("form.msg.past",_label("date"),TK._ymd_str(d)))   # as the robot answers
 !isnothing(d) && isnothing(TK._hm_of(e.start)) && isnothing(e.end_) && !badstart &&
  push!(p,TK._t("form.msg.starttime",_label("start_time")))
 b=BEFORE[]   # a stored event without a venue yet can be corrected without one
 (isnothing(e.venue) || isnothing(e.venue.name)) && (isnothing(b) || !isempty(_kept(b,"venue.name"))) && miss("venue.name"); isnothing(e.organizer) && miss("organizer")
 # a new milonga names its DJ; «TBA» is fine when it isn't settled and is stored as written (decided 2026-12-12: enforced in this form only for now, perhaps in the intake later; stored events are not held to it)
 isnothing(BEFORE[]) && "milonga" in e.types && isnothing(e.dj) && push!(p,TK._t("form.msg.dj"))
 isempty(e.id) && !isnothing(d) && (e=TK._put(e,Val(:id),TK.form_id(e)))
 (e,p)
end
"Keep the form as it is now as the stored event (after the page has filled in an existing event)."
mark_before()::Int32=(BEFORE[]=first(build()); Int32(0))

_face(f::Symbol)=f===:default ? "" : f===:shadow ? "sh" : f===:bold ? "b" : f===:italic ? "it" : String(f)[15:end]   # tangokalender_new → new
"The class of a card line by its frame piece: the page draws the frame with CSS borders, so it stays unbroken whatever the line height and when a long line wraps."
_frame(t::String)=t=="╭─ " ? "ft" : t=="│  " ? "fm" : t=="╰─ " ? "fb" : ""
"Card lines as HTML: a block `<span class>` per line (its frame piece as the class), a `<span class>` per face."
function _html(lines::Vector{Vector{TK.Seg}})
 io=IOBuffer()
 for l in lines
  c=isempty(l) ? "" : _frame(first(l)[1])
  print(io,"<span class=\"ln",isempty(c) ? "" : " ",c,"\">")
  for (i,(t,f)) in enumerate(l)
   i==1 && !isempty(c) && continue
   x=replace(t,"&"=>"&amp;","<"=>"&lt;",">"=>"&gt;"); g=_face(f)
   isempty(g) ? print(io,x) : print(io,"<span class=\"",g,"\">",x,"</span>")
  end
  print(io,"</span>")
 end
 String(take!(io))
end
"""
`e` as the page in the preview language shows it: title and description from `translations` when the event has them
in that language (Spanish pages fall back to English), as `_text` (i18n.jl) picks them for the site.
"""
function _view(e::TK.Event)
 l=TK._lang(); trs=e.translations; (isnothing(trs) || something(e.lang,"nb")==l) && return e
 t=l=="nb" ? trs.nb : l=="en" ? trs.en : something(trs.es,trs.en,Some(nothing))
 isnothing(t) && return e
 isnothing(t.title) || (e=TK._put(e,Val(:title),t.title))
 isnothing(t.description) ? e : TK._put(e,Val(:description),t.description)
end
_view(::Nothing)=nothing
_strings(io::IO,v::Vector{String})=(print(io,'['); for (i,s) in enumerate(v); i>1 && print(io,','); print(io,JSON.json(s)); end; print(io,']'))
"The event as JSON, with only the keys that have a value."
_json(e::TK.Event)=rstrip(TK.event_text(e,String[k for k in TK.new_event_keys() if !TK._withfield(isnothing,e,k)]))

"The answer after every change: `{problems, notes, card, changed, json}`; `card` marks changes when there is a stored event."
function state()::Int32
 e,p=build(); isempty(p) && append!(p,String[_nb(m) for m in TK.check(e)])
 b=BEFORE[]; io=IOBuffer()
 print(io,"{\"problems\":"); _strings(io,p)
 notes=String[]; for (i,m) in enumerate(NOTE); isempty(m) || push!(notes,FIELDS[i].key,m); end   # key, note, key, note …
 print(io,",\"notes\":"); _strings(io,notes)
 print(io,",\"card\":",JSON.json(_card(e,b)))
 print(io,",\"changed\":",isnothing(b) || _json(b)!=_json(e) ? "true" : "false",",\"json\":",JSON.json(_json(e)),"}")
 _out(String(take!(io)))
end

"Dates «2026-12-24, 2027-01-01» as one-day ranges; unreadable ones are reported."
function _days(s::String,p::Vector{String})
 out=Date[]
 for x in _list(s); d=TK._ymd(x); isnothing(d) || ncodeunits(x)!=10 ? push!(p,TK._t("msg.date",x)) : push!(out,d); end
 out
end
"""
The repeat preview: `{dates, exists, excepted, problems, cards, json}`. The form's event is the first date; the copies
come from `recurrence_dates` and `repeat_event`. `cards` are the copies' cards against the form's event, so what
differs (the date, the summer/winter offset) is marked.
"""
function repeat_state()::Int32
 t,p=build(); io=IOBuffer(); new=String[]; exists=String[]; cards=String[]; texts=String[_json(t)]; excepted=Date[]
 a=TK._ymd(t.start)
 if isempty(p) && !isnothing(a)
  n=something(tryparse(Int,REP[R_N]),1); nth=something(tryparse(Int,REP[R_NTH]),0); wd=something(tryparse(Int,REP[R_WEEKDAY]),dayofweek(a))
  rule=TK.Recurrence(REP[R_UNIT]=="month" ? :month : :week,max(n,1),nth,nth==0 ? 0 : wd)
  count=something(tryparse(Int,REP[R_COUNT]),0); until=TK._ymd(REP[R_UNTIL])
  isnothing(until) && count==0 && (until=TODAY[]+Month(6))
  ex=Tuple{Date,Date}[(d,d) for d in _days(REP[R_EXCEPT],p)]; taken=_days(REP[R_TAKEN],String[])
  dates,excepted=TK.recurrence_dates(rule,a;from=a+Day(1),until=something(until,Date(9999,12,31)),count=count==0 ? typemax(Int) : min(count,200),except=ex)
  series=something(t.series,TK._undated(t.id)); t=TK._put(t,Val(:series),series); texts[1]=_json(t)
  for d in dates
   if d in taken; push!(exists,TK._ymd_str(d)); continue; end
   e=TK.repeat_event(t,d;series,today=TODAY[])
   e=TK._put(e,Val(:status),t.status); e=TK._put(e,Val(:first_seen),nothing)   # the robot sets these on arrival
   for m in TK.check(e); push!(p,"$(TK._ymd_str(d)): $(_nb(m))"); end
   push!(new,TK._ymd_str(d)); push!(texts,_json(e)); length(cards)<3 && push!(cards,_card(e,t))
  end
 end
 print(io,"{\"dates\":"); _strings(io,new); print(io,",\"exists\":"); _strings(io,exists)
 print(io,",\"excepted\":"); _strings(io,String[TK._ymd_str(d) for d in excepted]); print(io,",\"problems\":"); _strings(io,p)
 print(io,",\"cards\":"); _strings(io,cards); print(io,",\"json\":",JSON.json("[\n"*join(texts,",\n")*"\n]"),"}")
 _out(String(take!(io)))
end

const ENTRIES=[(in_resize,(Int32,)),(in_set,(Int32,Int32)),(out_byte,(Int32,)),(begin_form,()),(set_field,(Int32,)),(set_id,()),(set_repeat,(Int32,)),(clear,()),
 (set_today,()),(set_city,()),(set_ui_lang,(Int32,)),(set_lang,(Int32,)),(mark_before,()),(state,()),(repeat_state,())]
