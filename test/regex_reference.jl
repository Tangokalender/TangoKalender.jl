# The regular-expression versions of the form path's text functions, as they were before they were rewritten without
# `Regex` (src/scan.jl; Wasm compilers and PCRE2 don't mix). Kept only as the reference the «without regular
# expressions» testset compares the new ones with. Not maintained: when a rule changes on purpose, change the test.
module RegexRef
using TangoKalender, Dates
import JSON
using TangoKalender: Event, SearchTerm, TYPE_ORDER, _MUSIC, _two, _oslo_offset, _ymd_str, _SMALL_WORDS, _word_ok, _NO_PRICE, PWYC_PHRASES,
 _SEARCH_ALIAS, jsonkeys, _ORDINALS
function _ymd(s::AbstractString)
 m=match(r"^([0-9]{4})-([0-9]{2})-([0-9]{2})",s); isnothing(m) && return nothing
 y=parse(Int,something(m[1])); mo=parse(Int,something(m[2])); d=parse(Int,something(m[3]))
 1<=mo<=12 && 1<=d<=daysinmonth(y,mo) ? Date(y,mo,d) : nothing
end
const _ID=r"^[a-z0-9][a-z0-9-]*$"
const _STAMP=r"^[0-9]{4}-[0-9]{2}-[0-9]{2}(T[0-9]{2}:[0-9]{2}:[0-9]{2}(Z|[+-][0-9]{2}:[0-9]{2}))?$"
const _DAY=r"^[0-9]{4}-[0-9]{2}-[0-9]{2}$"
function check(e::Event)
 p=String[]; bad(k,v,what)=push!(p,"$k: $(JSON.json(v)) $what")
 occursin(_ID,e.id) || bad("id",e.id,"must be lowercase letters, digits and dashes")
 isempty(e.title) && bad("title",e.title,"must not be empty")
 isempty(e.types) && bad("types",e.types,"needs at least one type")
 for t in e.types; t in TYPE_ORDER || bad("types",t,"is not one of $(join(TYPE_ORDER,", "))"); end
 allunique(e.types) || bad("types",e.types,"has duplicates")
 e.status in (nothing,"scheduled","cancelled") || bad("status",e.status,"must be scheduled, cancelled or null")
 isnothing(e.series) || occursin(_ID,e.series) || bad("series",e.series,"must be lowercase letters, digits and dashes")
 occursin(_STAMP,e.start) && !isnothing(_ymd(e.start)) || bad("start",e.start,"must be YYYY-MM-DD or YYYY-MM-DDTHH:MM:SS+01:00")
 for (k,v) in (("end",e.end_),("crawl_timestamp",e.crawl_timestamp))
  isnothing(v) || occursin(_STAMP,v) || bad(k,v,"must be YYYY-MM-DD or YYYY-MM-DDTHH:MM:SS+01:00")
 end
 for (k,v) in (("published_date",e.published_date),("first_seen",e.first_seen),("last_verified",e.last_verified))
  isnothing(v) || occursin(_DAY,v) || bad(k,v,"must be YYYY-MM-DD")
 end
 for (k,v) in (("flyer_url",e.flyer_url),("link",e.link),("source_url",e.source_url))
  isnothing(v) || occursin(r"^https?://",v) || bad(k,v,"must start with http:// or https://")
 end
 for (k,v) in (("price_nok",e.price_nok),("student_price_nok",e.student_price_nok),("class_price_nok",e.class_price_nok))
  isnothing(v) || v>=0 || bad(k,v,"must not be negative")
 end
 e.lang in (nothing,"nb","en") || bad("lang",e.lang,"must be nb, en or null")
 if !isnothing(e.music_style)
  for m in e.music_style; haskey(_MUSIC,m) || bad("music_style",m,"is not one of $(join(sort(collect(keys(_MUSIC))),", "))"); end
  allunique(e.music_style) || bad("music_style",e.music_style,"has duplicates")
 end
 if !isnothing(e.translations)
  for (l,t) in (("nb",e.translations.nb),("en",e.translations.en),("es",e.translations.es))
   isnothing(t) || !(isnothing(t.title) && isnothing(t.description)) || push!(p,"translations.$l: needs a title or a description")
  end
 end
 v=e.video
 if !isnothing(v)
  v.platform in ("youtube","vimeo") || bad("video.platform",v.platform,"must be youtube or vimeo")
  v.platform=="youtube" && !occursin(r"^[A-Za-z0-9_-]{11}$",v.id) && bad("video.id",v.id,"is not a YouTube id")
 end
 isnothing(e.confidence) || 0<=e.confidence<=1 || bad("confidence",e.confidence,"must be between 0 and 1")
 p
end
function _parse_dt(raw)
 m=match(r"^([0-9]{4})-([0-9]{2})-([0-9]{2})(?:T([0-9]{2}):([0-9]{2})(?::([0-9]{2}))?)?(?:Z|[+-][0-9]{2}:[0-9]{2})?$",raw)
 isnothing(m) && return nothing
 n=[isnothing(c) ? 0 : parse(Int,c) for c in m.captures]
 try (DateTime(n[1],n[2],n[3],n[4],n[5],n[6]),occursin('T',raw)) catch; nothing end
end
function _form_hm(s::AbstractString; allow24::Bool=false)
 m=match(TIME_RE,s); isnothing(m) && return nothing
 h=parse(Int,something(m[1])); mi=isnothing(m[2]) ? 0 : parse(Int,something(m[2]))
 (0<=h<=23 && 0<=mi<=59) || (allow24 && h==24 && mi==0) ? (h,mi) : nothing
end
_hm_of(stamp)=(m=match(r"T([0-9]{2}):([0-9]{2})",something(stamp,"")); isnothing(m) ? nothing : (parse(Int,something(m[1])),parse(Int,something(m[2]))))
function _slug(s)
 s=lowercase(replace(s,"æ"=>"ae","Æ"=>"ae","ø"=>"o","Ø"=>"o","å"=>"a","Å"=>"a"))
 s=strip(replace(Base.Unicode.normalize(s;stripmark=true),r"[^a-z0-9]+"=>"-"),'-')
 s=String(rstrip(first(s,50),'-')); isempty(s) ? "arrangement" : s
end
function _date(s)
 m=match(r"^\s*(\d{4})-(\d{1,2})-(\d{1,2})\s*$",s); isnothing(m) || return tryparse(Date,"$(m[1])-$(lpad(m[2],2,'0'))-$(lpad(m[3],2,'0'))")
 m=match(r"^\s*(\d{1,2})[./](\d{1,2})[./](\d{4})\s*$",s); isnothing(m) || return tryparse(Date,"$(m[3])-$(lpad(m[2],2,'0'))-$(lpad(m[1],2,'0'))")
 nothing
end
const TIME_RE=r"^\s*(?:kl\.?\s*)?([0-9]{1,2})(?:[:.]?([0-9]{2}))?\s*$"i
function _time(s;allow24=false)
 m=match(TIME_RE,s); isnothing(m) && return nothing
 h,mi=parse(Int,m[1]),isnothing(m[2]) ? 0 : parse(Int,m[2]); t="$(lpad(h,2,'0')):$(lpad(mi,2,'0'))"
 (h<24 && mi<60) || (allow24 && t=="24:00") ? t : nothing
end
function _caps_problem(label::AbstractString, text::AbstractString; kind::Symbol=:title)
 long=kind===:text
 t=long ? replace(text,r"https?://\S+|[@#][\w.]+"=>"") : text
 letters=[c for c in t if isletter(c)]
 shouting=length(letters)>=(long ? 20 : 6) && count(isuppercase,letters)>length(letters)/2
 words=[m.match for m in eachmatch(r"\p{L}+",t)]
 odd=kind===:title ? [String(w) for w in words if !_word_ok(w)] : String[]
 (shouting || !isempty(odd)) || return nothing
 fix(w)=(cs=collect(lowercase(w)); string(uppercase(cs[1]),cs[2:end]...))
 allcaps=!any(islowercase,letters)   # nothing in lower case: no guessing, every word capitalised (small words lower case)
 n=Ref(0)                                                          # the word's position: the first one is capitalised
 function respell(w)
  n[]+=1
  shouting && lowercase(w) in _SMALL_WORDS && return n[]==1 ? fix(w) : lowercase(w)   # «de», «og», «the» …
  allcaps || !_word_ok(w) || (shouting && all(isuppercase,w) && length(w)>3) ? fix(w) : w
 end
 sug=replace(text,r"\p{L}+"=>respell)
 why=shouting ? "har for mange store bokstaver" : "blander store og små bokstaver uvanlig ($(join(("«$w»" for w in first(odd,3)),", ")))"
 long ? "«$label» $why. Skriv vanlig tekst; korte ord som ESA er greit." :
  kind===:name ? "«$label» $why. Skriv for eksempel «$(strip(sug))»." :
  "«$label» $why. Skriv for eksempel «$(strip(sug))» – korte ord som ESA er greit."
end
function _strip_dj_prefix(s::AbstractString)
 m=match(r"^\s*(?:t\.?\s?dj|dj)\b\s*[:.\-–]?\s*(\S.*)$"is,s)
 isnothing(m) && return (String(strip(s)),nothing)
 name=String(strip(m[1]))
 (name,"«DJ»: «$(strip(s))» er lagret som «$name» – feltet heter allerede DJ, så «DJ»/«TDJ» foran navnet trengs ikke.")
end
function _price_unknown(s::AbstractString)
 isempty(strip(s)) && return false
 t=strip(replace(Base.Unicode.normalize(String(s);stripmark=true,casefold=true),r"[^\p{L}\p{N}]+"=>" "))
 isempty(t) || t in _NO_PRICE || replace(t," "=>"") in _NO_PRICE   # «T.B.A.» → «t b a» → «tba»
end
function _fix_link(label::AbstractString, s::AbstractString)
 t=String(strip(s))
 (isempty(t) || occursin(r"^https?://"i,t) || !occursin(r"^(?:www\.)?[\p{L}\d-]+(?:\.[\p{L}\d-]+)*\.\p{L}{2,}(?:[/?#]\S*)?$",t)) && return (t,nothing)
 u="https://"*t
 (u,"«$label»: «$t» er lagret som «$u».")
end
function _word_case(s::AbstractString)
 n=Ref(0)
 replace(s,r"\p{L}+"=>function(w)
  n[]+=1; cs=collect(lowercase(w))
  n[]>1 && String(cs) in _SMALL_WORDS ? String(cs) : string(uppercase(cs[1]),cs[2:end]...)
 end)
end
_sentence_case(s::AbstractString)=replace(lowercase(s),r"(^|[.!?]\s+|\n\s*)(\p{L})"=>m->m[1:end-1]*uppercase(m[end:end]))
function _caps_normalize(label::AbstractString, text::AbstractString; kind::Symbol=:title)
 s=String(strip(text))
 (any(isletter,s) && !any(islowercase,s) && !isnothing(_caps_problem(label,s;kind))) || return (s,nothing)
 fixed=kind===:text ? _sentence_case(s) : _word_case(s)
 (fixed,kind===:text ? "«$label» var skrevet med bare store bokstaver og er lagret med vanlige store og små bokstaver." :
  "«$label»: «$s» er lagret som «$fixed» – skriv gjerne med vanlige store og små bokstaver neste gang.")
end
_parse_int(s)=tryparse(Int,replace(strip(s),r"(?i)\s*(kr|nok|,-)\s*$"=>"",r"\s"=>""))
function _parse_price(s)
 n=_parse_int(s); isnothing(n) || return n<0 ? nothing : (n,false)
 t=Base.Unicode.normalize(String(s);stripmark=true,casefold=true)
 nums=[m.match for m in eachmatch(r"\d+",t)]; length(nums)>1 && return nothing
 t=strip(replace(t,r"\d+|\b(forslag|foreslatt|anbefalt|veiledende|suggested|suggestion|recommended|sugerido|sugerida|kr|nok|ca)\b"=>" ",r"[^\p{L}]+"=>" "))
 t in PWYC_PHRASES ? (isempty(nums) ? nothing : parse(Int,nums[1]),true) : nothing
end
function _video_from_url(s)
 m=match(r"(?:youtube(?:-nocookie)?\.com/(?:watch\?(?:[^#\s]*&)?v=|embed/|shorts/|live/)|youtu\.be/)([A-Za-z0-9_-]{11})",s)
 isnothing(m) || return JSON.Object{String,Any}("platform"=>"youtube","id"=>String(m[1]))
 m=match(r"vimeo\.com/(?:video/)?([0-9]+)",s)
 isnothing(m) ? nothing : JSON.Object{String,Any}("platform"=>"vimeo","id"=>String(m[1]))
end
_host(u)=(m=match(r"^https?://(?:www\.)?([^/?#]+)"i,u); isnothing(m) ? String(u) : String(something(m[1])))
function parse_every(s::AbstractString)
 t=lowercase(s)
 t=="weekly" && return (:week,1); t=="biweekly" && return (:week,2); t=="monthly" && return (:month,1)
 m=match(r"^([0-9]+)?-?(week|month)s?$",t)
 isnothing(m) && throw(ArgumentError("--every needs week, Nweeks, month or Nmonths (e.g. 2weeks), got \"$s\""))
 n=isnothing(m[1]) ? 1 : parse(Int,something(m[1]))
 n>=1 || throw(ArgumentError("--every needs a number of at least 1, got \"$s\""))
 (something(m[2])=="week" ? :week : :month,n)
end
function _ordinal(s::AbstractString)
 m=match(r"^([1-5])(st|nd|rd|th)?$",s); isnothing(m) || return parse(Int,something(m[1]))
 i=findfirst(==(s),_ORDINALS); isnothing(i) ? nothing : i
end
function _move_stamp(s::String, d::Date)
 m=match(r"^[0-9]{4}-[0-9]{2}-[0-9]{2}T([0-9]{2}):([0-9]{2}):([0-9]{2})",s)
 isnothing(m) && return _ymd_str(d)
 h=something(m[1])
 "$(_ymd_str(d))T$h:$(something(m[2])):$(something(m[3]))$(_oslo_offset(d,parse(Int,h)))"
end
_repeat_series(t::Event)=something(t.series,replace(t.id,r"-[0-9]{4}-[0-9]{2}-[0-9]{2}$"=>""))
function search_term(s::AbstractString)
 m=match(r"^([a-z_$]+):(.*)$",s)
 if !isnothing(m)
  k=get(_SEARCH_ALIAS,m[1],String(m[1]))
  k in jsonkeys(Event) && return SearchTerm(k,lowercase(m[2]))
 end
 SearchTerm(nothing,lowercase(s))
end
end
