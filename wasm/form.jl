# Experimental: the form model behind wasm/demo/index.html. The module keeps the form's event; the page starts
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
const BEFORE=Ref{Union{Nothing,TK.Event}}(nothing)
const TODAY=Ref(Date(2026,1,1))
# repeat options
const R_UNIT=1; const R_N=2; const R_NTH=3; const R_WEEKDAY=4; const R_UNTIL=5; const R_COUNT=6; const R_EXCEPT=7; const R_TAKEN=8
const REP=fill("",8)

_req()=String(strip(String(copy(IN))))
"Start filling in the form from nothing."
begin_form()::Int32=(EV[]=TK.Event(); fill!(ERR,""); Int32(0))
"Set field `i` of `FIELDS` from the request text, through the editors' `set_field`; 1 when the text was refused."
function set_field(i::Int32)::Int32
 1<=i<=length(FIELDS) || return Int32(0)
 try
  EV[]=TK.set_field(EV[],FIELDS[i],_req()); ERR[i]=""; Int32(0)
 catch err
  err isa ArgumentError || rethrow()
  m=err.msg; ERR[i]=m isa String ? m : "«$(FIELDS[i].label)»: verdien kunne ikke leses."; Int32(1)
 end
end
"The id of the stored event being corrected (a new event gets its id from its title and date)."
set_id()::Int32=(EV[]=TK._put(EV[],Val(:id),_req()); Int32(0))
"Set repeat option `f` to the request text."
set_repeat(f::Int32)::Int32=(1<=f<=8 && (REP[f]=_req()); Int32(0))
"Forget the stored event and the repeat options (a new event)."
clear()::Int32=(begin_form(); fill!(REP,""); BEFORE[]=nothing; Int32(0))
"The page's date in Oslo, from the request (YYYY-MM-DD)."
set_today()::Int32=(d=TK._ymd(_req()); isnothing(d) || (TODAY[]=d); Int32(0))
"The interface language: 0 nb, 1 en, 2 es."
set_lang(l::Int32)::Int32=(TK.WASM_LANG[]=l==1 ? "en" : l==2 ? "es" : "nb"; l)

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
 isnothing(d) && !baddate && push!(p,"«Dato» mangler.")
 !isnothing(d) && isnothing(BEFORE[]) && d<TODAY[] && push!(p,"«Dato» ($(TK._ymd_str(d))) har allerede vært.")   # as the robot answers
 !isnothing(d) && isnothing(TK._hm_of(e.start)) && isnothing(e.end_) && !badstart &&
  push!(p,"«Starttid» mangler (bare arrangementer over flere dager kan være uten).")
 (isnothing(e.venue) || isnothing(e.venue.name)) && push!(p,"«Sted» mangler."); isnothing(e.organizer) && push!(p,"«Arrangør» mangler.")
 # a new milonga names its DJ; «TBA» is fine when it isn't settled and is stored as written (decided 2026-12-12: enforced in this form only for now, perhaps in the intake later; stored events are not held to it)
 isnothing(BEFORE[]) && "milonga" in e.types && isnothing(e.dj) && push!(p,"«DJ» mangler – skriv «TBA» hvis det ikke er bestemt ennå.")
 isempty(e.id) && !isnothing(d) && (e=TK._put(e,Val(:id),TK.form_id(e)))
 (e,p)
end
"Keep the form as it is now as the stored event (after the page has filled in an existing event)."
mark_before()::Int32=(BEFORE[]=first(build()); Int32(0))

_face(f::Symbol)=f===:default ? "" : f===:shadow ? "sh" : f===:bold ? "b" : f===:italic ? "it" : String(f)[15:end]   # tangokalender_new → new
"Card lines as HTML: a `<span class>` per face."
function _html(lines::Vector{Vector{TK.Seg}})
 io=IOBuffer()
 for l in lines
  for (t,f) in l
   x=replace(t,"&"=>"&amp;","<"=>"&lt;",">"=>"&gt;"); g=_face(f)
   isempty(g) ? print(io,x) : print(io,"<span class=\"",g,"\">",x,"</span>")
  end
  print(io,'\n')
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

"The answer after every change: `{problems, card, changed, json}`; `card` marks changes when there is a stored event."
function state()::Int32
 e,p=build(); isempty(p) && append!(p,TK.check(e))
 b=BEFORE[]; io=IOBuffer()
 print(io,"{\"problems\":"); _strings(io,p)
 print(io,",\"card\":",JSON.json(_html(TK.card_lines(_view(e);before=_view(b),width=64))))
 print(io,",\"changed\":",isnothing(b) || _json(b)!=_json(e) ? "true" : "false",",\"json\":",JSON.json(_json(e)),"}")
 _out(String(take!(io)))
end

"Dates «2026-12-24, 2027-01-01» as one-day ranges; unreadable ones are reported."
function _days(s::String,p::Vector{String})
 out=Date[]
 for x in _list(s); d=TK._ymd(x); isnothing(d) || ncodeunits(x)!=10 ? push!(p,"«$x» er ikke en dato") : push!(out,d); end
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
   for m in TK.check(e); push!(p,"$(e.id): $m"); end
   push!(new,TK._ymd_str(d)); push!(texts,_json(e)); length(cards)<3 && push!(cards,_html(TK.card_lines(_view(e);before=_view(t),width=64)))
  end
 end
 print(io,"{\"dates\":"); _strings(io,new); print(io,",\"exists\":"); _strings(io,exists)
 print(io,",\"excepted\":"); _strings(io,String[TK._ymd_str(d) for d in excepted]); print(io,",\"problems\":"); _strings(io,p)
 print(io,",\"cards\":"); _strings(io,cards); print(io,",\"json\":",JSON.json("[\n"*join(texts,",\n")*"\n]"),"}")
 _out(String(take!(io)))
end

const ENTRIES=[(in_resize,(Int32,)),(in_set,(Int32,Int32)),(out_byte,(Int32,)),(begin_form,()),(set_field,(Int32,)),(set_id,()),(set_repeat,(Int32,)),(clear,()),
 (set_today,()),(set_lang,(Int32,)),(mark_before,()),(state,()),(repeat_state,())]
