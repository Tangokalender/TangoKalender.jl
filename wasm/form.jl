# Experimental: the form model behind wasm/demo/index.html. The module keeps the form's texts; the page sets one
# field at a time (bytes in), and reads back the problems, the card, the card against the stored event, the dates
# of a repeat rule and the JSON (bytes out). `check`, `card_lines`, `recurrence_dates`, `repeat_event`, `_t` and
# `event_text` are the package's own; reading the form's texts is written here by hand, because `set_field` needs
# regular expressions (wasm/README.md).
using TangoKalender, Dates
import JSON
const TK=TangoKalender
include("overrides.jl")

const IN=UInt8[]; const OUT=UInt8[]
in_resize(n::Int32)::Int32=(resize!(IN,n); Int32(length(IN)))
in_set(i::Int32, b::Int32)::Int32=(IN[i]=b%UInt8; Int32(0))
out_byte(i::Int32)::Int32=Int32(OUT[i])
_out(s::String)=(resize!(OUT,ncodeunits(s)); copyto!(OUT,codeunits(s)); Int32(length(OUT)))

# The form's fields, by number (the page's FIELDS list has the same order).
const NFIELDS=30
const F_TITLE=1; const F_TYPES=2; const F_STATUS=3; const F_DATE=4; const F_START=5; const F_END=6; const F_ENDDATE=7
const F_VENUE=8; const F_ADDRESS=9; const F_CITY=10; const F_ORG=11; const F_DJ=12; const F_TEACHERS=13; const F_MUSIC=14
const F_PRICE=15; const F_PWYC=16; const F_STUDENT=17; const F_CLASS=18; const F_DESC=19; const F_LANG=20
const F_OTITLE=21; const F_ODESC=22; const F_ESTITLE=23; const F_ESDESC=24; const F_LINK=25; const F_FLYER=26
const F_ID=27; const F_SERIES=28
# repeat options
const R_UNIT=1; const R_N=2; const R_NTH=3; const R_WEEKDAY=4; const R_UNTIL=5; const R_COUNT=6; const R_EXCEPT=7; const R_TAKEN=8
const FORM=fill("",NFIELDS)
const REP=fill("",8)
const BEFORE=Ref{Union{Nothing,TK.Event}}(nothing)
const TODAY=Ref(Date(2026,1,1))

_req()=String(strip(String(copy(IN))))
"Set form field `f` to the request text."
set_field(f::Int32)::Int32=(1<=f<=NFIELDS && (FORM[f]=_req()); Int32(0))
"Set repeat option `f` to the request text."
set_repeat(f::Int32)::Int32=(1<=f<=8 && (REP[f]=_req()); Int32(0))
"Empty the form (a new event)."
clear()::Int32=(fill!(FORM,""); fill!(REP,""); BEFORE[]=nothing; Int32(0))
"The page's date in Oslo, from the request (YYYY-MM-DD)."
set_today()::Int32=(d=TK._ymd(_req()); isnothing(d) || (TODAY[]=d); Int32(0))
"The interface language: 0 nb, 1 en, 2 es."
set_lang(l::Int32)::Int32=(TK.WASM_LANG[]=l==1 ? "en" : l==2 ? "es" : "nb"; l)

_opt(s::String)=isempty(s) ? nothing : s
_list(s::String)=String[String(strip(x)) for x in split(s,',') if !isempty(strip(x))]
_optlist(s::String)=(v=_list(s); isempty(v) ? nothing : v)
_int(s::String,what::String,p::Vector{String})=isempty(s) ? nothing : (v=tryparse(Int,s); isnothing(v) && push!(p,"$what: «$s» er ikke et helt tall"); v)
"""
`(h, m)` of a 24-hour time as people type it, like `_time` (issue.jl): «20:30», «20.30», «2030», «930», «20», with
or without «kl.» in front; nothing for anything else (also «8 pm»).
"""
function _hm(s0::String)
 s=lowercase(s0); startswith(s,"kl") && (s=String(lstrip(SubString(s,3),['.',' '])))
 ds=UInt8[]; sep=0
 for (i,c) in enumerate(codeunits(s))
  if 0x30<=c<=0x39; push!(ds,c-0x30)
  elseif (c==UInt8(':') || c==UInt8('.')) && sep==0 && 1<=length(ds)<=2; sep=length(ds)
  else return nothing end
 end
 n=length(ds); h=0; m=0
 if sep>0; n-sep==2 || return nothing; for d in ds[1:sep]; h=10h+d; end; m=10*ds[n-1]+ds[n]
 elseif n in (1,2); for d in ds; h=10h+d; end
 elseif n in (3,4); for d in ds[1:n-2]; h=10h+d; end; m=10*ds[n-1]+ds[n]
 else return nothing end
 h<=23 && m<=59 ? (Int(h),Int(m)) : nothing
end
const _TIME_HELP="er ikke et klokkeslett (24-timers klokke, f.eks. 20:30)"
"The slug of a title, as `_slug` (issue.jl) for the letters Norwegian, English and Spanish titles have."
function _slug(s::String)
 io=IOBuffer(); dash=false
 for c in lowercase(s)
  r=c in ('æ','ä') ? "ae" : c in ('ø','ö','ó','ò','ô') ? "o" : c in ('å','á','à','â') ? "a" : c in ('é','è','ê','ë') ? "e" : c in ('í','ì','ï') ? "i" :
    c in ('ú','ù','ü') ? "u" : c=='ñ' ? "n" : ('a'<=c<='z' || '0'<=c<='9') ? string(c) : ""
  if isempty(r); dash=true; else (dash && position(io)>0) && print(io,'-'); dash=false; print(io,r); end
 end
 t=String(take!(io)); t=String(rstrip(first(t,50),'-')); isempty(t) ? "arrangement" : t
end
_tr(title::String,desc::String)=isempty(title) && isempty(desc) ? nothing : TK.Translation(title=_opt(title),description=_opt(desc))

"The event the form describes, and what could not be read (Norwegian, naming the field)."
function build()
 p=String[]; f=FORM
 d=TK._ymd(f[F_DATE]); isnothing(d) && push!(p,isempty(f[F_DATE]) ? "Dato: mangler" : "Dato: «$(f[F_DATE])» er ikke en dato")
 start=""; end_=nothing
 if !isnothing(d)
  st=_hm(f[F_START]); en=_hm(f[F_END]); last=isempty(f[F_ENDDATE]) ? nothing : TK._ymd(f[F_ENDDATE])
  isempty(f[F_START]) || !isnothing(st) || push!(p,"Starttid: «$(f[F_START])» $_TIME_HELP")
  isempty(f[F_END]) || !isnothing(en) || push!(p,"Sluttid: «$(f[F_END])» $_TIME_HELP")
  isempty(f[F_ENDDATE]) || !isnothing(last) || push!(p,"Sluttdato: «$(f[F_ENDDATE])» er ikke en dato")
  !isnothing(last) && last<d && (push!(p,"Sluttdato: er før Dato"); last=nothing)
  start=isnothing(st) ? TK._ymd_str(d) : TK._stamp_at(d,st[1],st[2])
  isempty(f[F_START]) && isnothing(last) && push!(p,"Starttid: mangler (bare arrangementer over flere dager kan være uten)")
  if !isnothing(en) && isnothing(st); push!(p,"Sluttid: kan ikke stå uten Starttid")
  elseif !isnothing(en)   # at or before the start time: the night after
   ed=something(last,d); (isnothing(last) && en<=st) && (ed=d+Day(1)); end_=TK._stamp_at(ed,en[1],en[2])
  elseif !isnothing(last); end_=TK._ymd_str(last) end
 end
 lang=f[F_LANG]=="en" ? "en" : "nb"; other=_tr(f[F_OTITLE],f[F_ODESC]); es=_tr(f[F_ESTITLE],f[F_ESDESC])
 trs=isnothing(other) && isnothing(es) ? nothing : TK.Translations(nb=lang=="en" ? other : nothing,en=lang=="en" ? nothing : other,es=es)
 venue=isempty(f[F_VENUE]) && isempty(f[F_ADDRESS]) ? nothing : TK.Venue(name=_opt(f[F_VENUE]),address=_opt(f[F_ADDRESS]),city=_opt(f[F_CITY]))
 isempty(f[F_VENUE]) && push!(p,"Sted: mangler"); isempty(f[F_ORG]) && push!(p,"Arrangør: mangler")
 # a new milonga names its DJ; «TBA» is fine when it isn't settled and is stored as written (decided 2026-12-12: enforced in this form only for now, perhaps in the intake later; stored events are not held to it)
 isnothing(BEFORE[]) && "milonga" in _list(f[F_TYPES]) && isempty(f[F_DJ]) && push!(p,"DJ: mangler – skriv «TBA» hvis det ikke er bestemt ennå")
 series=_opt(f[F_SERIES])
 id=!isempty(f[F_ID]) ? f[F_ID] : isnothing(d) ? "" : "$(something(series,_slug(f[F_TITLE])))-$(TK._ymd_str(d))"
 e=TK.Event(id=id,title=f[F_TITLE],types=_list(f[F_TYPES]),status=_opt(f[F_STATUS]),series=series,start=start,end_=end_,venue=venue,
  organizer=_opt(f[F_ORG]),dj=_opt(f[F_DJ]),teachers=_optlist(f[F_TEACHERS]),music_style=_optlist(f[F_MUSIC]),
  price_nok=_int(f[F_PRICE],"Pris",p),student_price_nok=_int(f[F_STUDENT],"Studentpris",p),class_price_nok=_int(f[F_CLASS],"Kurspris",p),
  pay_what_you_can=f[F_PWYC]=="ja" ? true : nothing,description=_opt(f[F_DESC]),lang=lang=="en" || !isnothing(trs) ? lang : nothing,
  translations=trs,link=_opt(f[F_LINK]),flyer_url=_opt(f[F_FLYER]))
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
  series=something(t.series,_slug(t.title)); t=TK._put(t,Val(:series),series); texts[1]=_json(t)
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

const ENTRIES=[(in_resize,(Int32,)),(in_set,(Int32,Int32)),(out_byte,(Int32,)),(set_field,(Int32,)),(set_repeat,(Int32,)),(clear,()),
 (set_today,()),(set_lang,(Int32,)),(mark_before,()),(state,()),(repeat_state,())]
