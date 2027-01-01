# Issue form (.github/ISSUE_TEMPLATE/nytt-arrangement.yml) → v2 events. The body is untrusted input: parse it as data only.
const FORM_FIELDS=["Tekstspråk","Tittel","Type","Dato","Sluttdato","Starttid","Sluttid","Gjentas","Gjentas til","Unntatt datoer","Sted","Adresse","Arrangør",
 "DJ","Lærere","Pris (kr)","Betal det du kan","Studentpris (kr)","Kurspris (kr)","Musikk","Flyer","Video","Lenke","Beskrivelse","Tittel (andre språk)","Beskrivelse (andre språk)","Tittel (spansk)","Beskrivelse (spansk)","Samtykke"]
"Optional text in the other language (English for a Norwegian event, Norwegian for an English one): label => key."
const OTHER_TEXT_FIELDS=["Tittel (andre språk)"=>"title","Beskrivelse (andre språk)"=>"description"]
"Optional Spanish text (`translations.es`), whatever «Tekstspråk» is: label => key."
const SPANISH_TEXT_FIELDS=["Tittel (spansk)"=>"title","Beskrivelse (spansk)"=>"description"]
const MAX_WEEKS=53
"The longest event over several days the forms accept («Sluttdato» at most this many days after «Dato»)."
const MAX_DAYS=31
"Split an issue-form body into `heading => value`. GitHub's `_No response_` becomes an empty string."
function parse_issue_form(body::AbstractString)
 out=Dict{String,String}()
 for part in split(replace(body,"\r\n"=>"\n"),r"^### "m)[2:end]
  head,rest=occursin('\n',part) ? split(part,'\n';limit=2) : (part,"")
  v=strip(rest); out[strip(head)]= v=="_No response_" ? "" : v
 end
 out
end
_checked(v)=[strip(m[1]) for m in eachmatch(r"^\s*- \[[xX]\]\s*(.+?)\s*$"m,v)]
"A ticked checkbox («- [X] …»), or a yes in a spreadsheet cell («Ja», «x», «yes»)."
_ticked(v)=!isempty(_checked(v)) || lowercase(strip(v)) in ("ja","x","yes","y","1","true","sant")
function _slug(s)
 s=lowercase(replace(s,"æ"=>"ae","Æ"=>"ae","ø"=>"o","Ø"=>"o","å"=>"a","Å"=>"a"))
 s=strip(_squeeze(c->'a'<=c<='z' || _isdig(c),_unaccent(s),'-'),'-')
 s=String(rstrip(first(s,50),'-')); isempty(s) ? "arrangement" : s
end
"A date as `ÅÅÅÅ-MM-DD`, or `DD.MM.ÅÅÅÅ` (Norwegian Excel) / `DD/MM/YYYY` (UK, Argentina); `nothing` if invalid."
function _date(s)
 cs=collect(strip(s)); n=length(cs); i=1; nums=Int[]; lens=Int[]; seps=Char[]
 while i<=n   # three numbers with two separators between them
  a=i; v=0; while i<=n && _isdig(cs[i]); v=10v+Int(cs[i]-'0'); i+=1; end
  (i==a || i-a>4) && return nothing
  push!(nums,v); push!(lens,i-a); i>n && break
  push!(seps,cs[i]); i+=1; i>n && return nothing
 end
 length(nums)==3 || return nothing
 y,mo,d=if lens[1]==4 && lens[2]<=2 && lens[3]<=2 && seps[1]=='-' && seps[2]=='-'; (nums[1],nums[2],nums[3])
  elseif lens[1]<=2 && lens[2]<=2 && lens[3]==4 && all(in(('.','/')),seps); (nums[3],nums[2],nums[1])
  else return nothing end
 1<=mo<=12 && 1<=d<=daysinmonth(y,mo) ? Date(y,mo,d) : nothing
end
"""
A clock time as `"HH:MM"`, or `nothing`: «20:30», «20.30», «2030», «930», «20» (whole hours), optionally after «kl.».
24:00 only with `allow24` (an end time).
"""
function _time(s;allow24=false)
 c=_clock(s); isnothing(c) && return nothing
 h,mi=c; t="$(_two(h)):$(_two(mi))"
 (h<24 && mi<60) || (allow24 && t=="24:00") ? t : nothing
end
# ── Capitals: no all-caps titles, no creative mixed case («ThIS iS …»); abbreviations (ESA, DJ, KTW) are fine ──
"""
    _word_ok(w) -> Bool

An ordinary word shape: all lower case («milonga»), capitalised, or capitalised parts of at least 3 letters joined
(«Milonga», «TangoAkutten», «OnsdagsPractica»; not «MiLonga», «TaNgo»), or an abbreviation of 1–4 capitals with at
most two lower-case letters after it («ESA», «KTW», «CCTM», «DJs»).
"""
function _word_ok(w::AbstractString)
 cs=collect(w); all(islowercase,cs) && return true
 m=something(findfirst(!isuppercase,cs),length(cs)+1)-1      # leading capitals
 1<=m<=4 && all(islowercase,cs[m+1:end]) && length(cs)-m<=2 && return true
 isuppercase(cs[1]) || return false
 caps=[i for i in eachindex(cs) if isuppercase(cs[i])]           # where the parts start
 all(diff([caps;length(cs)+1]).>=3)                               # each part: one capital and at least two lower-case letters
end
"""
    _caps_problem(label, text; kind=:title) -> message or nothing

The check against shouting and creative capitalisation. `kind` is `:title` (titles, organiser, venue, address:
more than half the letters capitals, from 6 letters, or a word of an unusual shape, see `_word_ok`), `:name`
(DJ, teachers: only the share of capitals, from 6 letters, since names like «DiStefano» have inner capitals) or
`:text` (descriptions: only the share of capitals, from 20 letters, ignoring links, @handles and #tags). The
Norwegian message names the field and suggests a spelling. Input routes use it; stored events aren't validated
against it.
"""
function _caps_problem(label::AbstractString, text::AbstractString; kind::Symbol=:title)
 long=kind===:text
 t=long ? _plain_words(text) : text
 letters=[c for c in t if isletter(c)]
 shouting=length(letters)>=(long ? 20 : 6) && count(isuppercase,letters)>length(letters)/2
 words=_words(t)
 odd=kind===:title ? [String(w) for w in words if !_word_ok(w)] : String[]
 (shouting || !isempty(odd)) || return nothing
 fix(w)=_capitalized(w)
 allcaps=!any(islowercase,letters)   # nothing in lower case: no guessing, every word capitalised (small words lower case)
 n=Ref(0)                                                          # the word's position: the first one is capitalised
 function respell(w)
  n[]+=1
  shouting && lowercase(w) in _SMALL_WORDS && return n[]==1 ? fix(w) : lowercase(w)   # «de», «og», «the» …
  allcaps || !_word_ok(w) || (shouting && all(isuppercase,w) && length(w)>3) ? fix(w) : w
 end
 sug=_map_words(respell,text)
 why=shouting ? _t("caps.shouting") : _t("caps.odd",join(String["«$w»" for w in first(odd,3)],", "))
 long ? _t("caps.text",label,why) : _t(kind===:name ? "caps.name" : "caps.title",label,why,String(strip(sug)))
end
# In the current language: Norwegian for the robot's answers (no language scope), the page's language in the form on the site.
_strings!(
 "caps.shouting"=>("har for mange store bokstaver","has too many capital letters","tiene demasiadas mayúsculas"),
 "caps.odd"=>("blander store og små bokstaver uvanlig ({1})","mixes capitals and small letters in an unusual way ({1})","mezcla mayúsculas y minúsculas de forma inusual ({1})"),
 "caps.text"=>("«{1}» {2}. Skriv vanlig tekst; korte ord som ESA er greit.","«{1}» {2}. Write ordinary text; short words like ESA are fine.",
  "«{1}» {2}. Escribí texto normal; las palabras cortas como ESA están bien."),
 "caps.name"=>("«{1}» {2}. Skriv for eksempel «{3}».","«{1}» {2}. Write, for example, «{3}».","«{1}» {2}. Escribí, por ejemplo, «{3}»."),
 "caps.title"=>("«{1}» {2}. Skriv for eksempel «{3}» – korte ord som ESA er greit.","«{1}» {2}. Write, for example, «{3}» – short words like ESA are fine.",
  "«{1}» {2}. Escribí, por ejemplo, «{3}»: las palabras cortas como ESA están bien."))
"`text` without links, @handles and #tags, which the capitals rule doesn't count."
function _plain_words(text::AbstractString)
 cs=collect(text); n=length(cs); io=IOBuffer(); i=1
 at(k,w)=k+length(w)-1<=n && all(j->cs[k+j-1]==w[j],1:length(w))
 while i<=n
  k=at(i,"https://") ? i+8 : at(i,"http://") ? i+7 : 0
  if k>0 && k<=n && !isspace(cs[k])            # a link: to the next space
   i=k; while i<=n && !isspace(cs[i]); i+=1; end
  elseif (cs[i]=='@' || cs[i]=='#') && i<n && (_wordchar(cs[i+1]) || cs[i+1]=='.')   # @handle, #tag
   i+=1; while i<=n && (_wordchar(cs[i]) || cs[i]=='.'); i+=1; end
  else print(io,cs[i]); i+=1 end
 end
 String(take!(io))
end
"Short words that go to lower case in the suggested spelling of a shouting title (Norwegian, English, Spanish)."
const _SMALL_WORDS=Set(["og","i","på","med","for","til","av","om","the","of","and","in","on","at","to","a","de","del","la","las","el","los","y","en","con","al"])
"""
    _strip_dj_prefix(s) -> (name, note or nothing)

«DJ Ana», «TDJ Ana», «Tdj: Ana», «T.DJ - Ana» → «Ana»: the field is already called DJ. Only a standalone word
(«Djordje» stays), and only when a name is left. `note` is the Norwegian line for the bot's report.
"""
function _strip_dj_prefix(s::AbstractString)
 name=_after_dj(s)
 isnothing(name) && return (String(strip(s)),nothing)
 (name,"«DJ»: «$(strip(s))» er lagret som «$name» – feltet heter allerede DJ, så «DJ»/«TDJ» foran navnet trengs ikke.")
end
"What follows a «DJ»/«TDJ»/«T.DJ»/«T DJ» word at the start of `s` (any case; after an optional «:», «.», «-» or «–»), or nothing."
function _after_dj(s::AbstractString)
 cs=collect(lstrip(s)); n=length(cs); i=1; is(k,c)=k<=n && lowercase(cs[k])==c
 if is(1,'t'); i=2; i<=n && cs[i]=='.' && (i+=1); i<=n && isspace(cs[i]) && !is(i,'d') && (i+=1); end
 (is(i,'d') && is(i+1,'j')) || return nothing
 i+=2; (i<=n && !_wordchar(cs[i])) || return nothing          # a word of its own: «Djordje» and «DJs» stay
 j=i; while j<=n && isspace(cs[j]); j+=1; end
 if j<=n && cs[j] in (':','.','-','–')                         # the separator, unless nothing follows it
  k=j+1; while k<=n && isspace(cs[k]); k+=1; end
  k<=n && (j=k)
 end
 j<=n ? String(strip(String(cs[j:n]))) : nothing
end
"Price text meaning «not known yet» (after `_price_unknown`'s folding): stored without a price, with a note."
const _NO_PRICE=Set(["tba","tbd","tbc","tba kr","kommer","kommer senere","kommer snart","ukjent","ikke bestemt","ikke klart",
 "ikke avklart","ikke satt","annonseres senere","se lenke","n a","na","por confirmar","a confirmar"])
"""
    _price_unknown(s) -> Bool

«TBA», «kommer», «ukjent», «?» … in «Pris (kr)»: the organiser doesn't know the price yet. The price is optional,
so such entries are stored without one (Oslo #121) instead of refused.
"""
function _price_unknown(s::AbstractString)
 isempty(strip(s)) && return false
 t=strip(_squeeze(c->isletter(c) || isnumeric(c),_unaccent(s;casefold=true),' '))
 isempty(t) || t in _NO_PRICE || replace(t," "=>"") in _NO_PRICE   # «T.B.A.» → «t b a» → «tba»
end
"""
    _fix_link(label, s) -> (url, note or nothing)

A web address without `https://` («aftenposten.no», «www.x.no/milonga») gets it added, with a note; anything else is
returned unchanged (and refused later if it isn't a URL).
"""
function _fix_link(label::AbstractString, s::AbstractString)
 t=String(strip(s))
 l=lowercase(t)
 (isempty(t) || startswith(l,"http://") || startswith(l,"https://") || !_bare_address(t)) && return (t,nothing)
 u="https://"*t
 (u,"«$label»: «$t» er lagret som «$u».")
end
"A web address without its scheme: «x.no», «www.x.no/milonga?a=1» (labels of letters, digits and «-», a last one of letters)."
function _bare_address(t::AbstractString)
 i=findfirst(in(('/','?','#')),t)
 host=isnothing(i) ? t : SubString(t,1,prevind(t,i))
 isnothing(i) || !any(isspace,SubString(t,i)) || return false
 p=split(host,'.'); length(p)>=2 || return false
 all(x->!isempty(x) && all(c->isletter(c) || isnumeric(c) || c=='-',x),p) && length(p[end])>=2 && all(isletter,p[end])
end
"Every word capitalised, small words («de», «og», «la» …) in lower case after the first: «ANA DE LA ROSA» → «Ana de la Rosa»."
function _word_case(s::AbstractString)
 n=Ref(0)
 _map_words(s) do w
  n[]+=1; l=lowercase(w)
  n[]>1 && l in _SMALL_WORDS ? l : _capitalized(w)
 end
end
"Sentence case: lower case, with a capital at the start and after «.», «!», «?» or a line break."
function _sentence_case(s::AbstractString)
 io=IOBuffer(); cap=false; punct=false; first_=true   # cap: the next letter starts a sentence; punct: «.», «!» or «?» was just seen
 for c in lowercase(s)
  if isletter(c); print(io,cap || first_ ? uppercase(c) : c); cap=false; punct=false; first_=false
  else
   first_=false
   print(io,c)
   if c=='\n'; cap=true
   elseif isspace(c); cap=cap || punct
   else cap=false; punct=c in ('.','!','?') end
  end
 end
 String(take!(io))
end
"""
    _caps_normalize(label, text; kind=:title) -> (text, note or nothing)

A value written entirely in capitals that `_caps_problem` would refuse is stored with normal capitalisation instead
(`_word_case`; descriptions, `kind=:text`, in `_sentence_case`), and `note` says so for the bot's report. Anything else
is returned unchanged (short capitals such as «KTW 2027» pass anyway; mixed case like «ThIS iS» is still refused).
"""
function _caps_normalize(label::AbstractString, text::AbstractString; kind::Symbol=:title)
 s=String(strip(text))
 (any(isletter,s) && !any(islowercase,s) && !isnothing(_caps_problem(label,s;kind))) || return (s,nothing)
 fixed=kind===:text ? _sentence_case(s) : _word_case(s)
 (fixed,kind===:text ? "«$label» var skrevet med bare store bokstaver og er lagret med vanlige store og små bokstaver." :
  "«$label»: «$s» er lagret som «$fixed» – skriv gjerne med vanlige store og små bokstaver neste gang.")
end
"Text fields checked by `_caps_problem` in the forms: label => kind (`:title`, `:name`, `:text`)."
const CAPS_FIELDS=["Tittel"=>:title,"Tittel (andre språk)"=>:title,"Tittel (spansk)"=>:title,
 "Arrangør"=>:title,"Sted"=>:title,"Adresse"=>:title,"DJ"=>:name,"Lærere"=>:name,
 "Beskrivelse"=>:text,"Beskrivelse (andre språk)"=>:text,"Beskrivelse (spansk)"=>:text]
_parse_int(s)=tryparse(Int,_spaceless(_chop_suffix(strip(s),("kr","nok",",-");fold=true)))
"Words that may stand around a suggested amount in «Pris (kr)» (after folding to lower case without accents)."
const _PRICE_WORDS=("forslag","foreslatt","anbefalt","veiledende","suggested","suggestion","recommended","sugerido","sugerida","kr","nok","ca")
"Pay-what-you-can wordings accepted in «Pris (kr)», in lower case without accents (Norwegian, English, Spanish)."
const PWYC_PHRASES=Set(["betal det du kan","betal hva du kan","betal det du vil","betal hva du vil","frivillig bidrag","frivillig betaling",
 "donasjon","pay what you can","pay what you want","pay as you wish","donation","by donation","pwyc","a la gorra","gorra","a voluntad"])
"Free-entry wordings accepted in «Pris (kr)», in lower case without accents (Norwegian, English, Spanish): price 0."
const FREE_PHRASES=Set(["gratis","gratis inngang","fri inngang","free","free entry","free entrance","free admission","entrada gratis","entrada libre"])
"""
    _parse_price(s) -> (price, pay_what_you_can) or nothing

The «Pris (kr)» field: «150» or «150 kr» → `(150, false)`; «Gratis» (or «fri inngang», «free» …) → `(0, false)`;
«Betal det du kan» (or «pay what you can», «a la gorra» …) → `(nothing, true)`; with a suggested amount,
«betal det du kan, forslag 100» → `(100, true)`.
"""
function _parse_price(s)
 n=_parse_int(s); isnothing(n) || return n<0 ? nothing : (n,false)
 t=_unaccent(String(s);casefold=true)
 nums=_digit_runs(t); length(nums)>1 && return nothing
 isempty(nums) && strip(_squeeze(isletter,t,' ')) in FREE_PHRASES && return (0,false)   # «Gratis!», «Fri inngang.»
 cs=collect(t); n=length(cs); io=IOBuffer(); i=1   # numbers, the words above and everything that isn't a letter become spaces
 while i<=n
  a=i
  if _isdig(cs[i]); while i<=n && _isdig(cs[i]); i+=1; end; print(io,' ')
  elseif isletter(cs[i])
   while i<=n && isletter(cs[i]); i+=1; end
   w=String(cs[a:i-1]); own=(a==1 || !_wordchar(cs[a-1])) && (i>n || !_wordchar(cs[i]))   # not glued to a digit or «_»
   print(io,own && w in _PRICE_WORDS ? " " : w)
  else while i<=n && !isletter(cs[i]); i+=1; end; print(io,' ') end
 end
 t=strip(String(take!(io)))
 t in PWYC_PHRASES ? (isempty(nums) ? nothing : parse(Int,nums[1]),true) : nothing
end
"«Pris (kr)» as text for an entry price and the pay-what-you-can flag (read back by `_parse_price`)."
_price_form_text(p,pwyc::Bool)=pwyc ? (isnothing(p) ? "Betal det du kan" : "Betal det du kan, forslag $p") : isnothing(p) ? "" : string(p)
"Is entry pay what you can?"
_pwyc(e::AbstractDict)=get(e,"pay_what_you_can",nothing)===true
"First image URL in a drag-and-drop textarea (markdown or <img>), or a bare http(s) URL."
function _image_url(s)
 for r in (r"!\[[^\]]*\]\((https?://[^)\s]+)\)", r"<img[^>]*\bsrc=\"(https?://[^\"]+)\"", r"^\s*(https?://\S+)\s*$")
  m=match(r,s); isnothing(m) || return String(m[1])
 end
 nothing
end
function _video_from_url(s)
 v=_video_id(s)
 isnothing(v) ? nothing : JSON.Object{String,Any}("platform"=>v[1],"id"=>v[2])
end
_lookup(d,label)=(k=findfirst(==(label),d); isnothing(k) ? nothing : k)
"Other words people write for a type in the spreadsheet (lower case) => slug: «Undervisning & praktika» is class + practica."
const TYPE_ALIASES=Dict("undervisning"=>"class","klasse"=>"class","klasser"=>"class","praktika"=>"practica","praktikk"=>"practica")
"Slug for a type or music label in any language («Kurs», «Class», «clase», «class»), or `nothing`."
function _label_slug(nb::AbstractDict,i18n::AbstractDict,label)
 k=lowercase(strip(label)); haskey(nb,k) && return k
 for d in (nb,values(i18n)...); s=findfirst(v->lowercase(v)==k,d); isnothing(s) || return s; end
 for d in (nb,values(i18n)...); s=findfirst(v->lowercase(first(split(v," / ")))==k,d); isnothing(s) || return s; end   # «Alternativ» for «Alternativ / neo»
 nothing
end
"Language of the title/description from «Tekstspråk» (blank = Norwegian), or `nothing` if unknown."
_parse_lang(s)=(k=lowercase(strip(s)); k in ("","norsk","nb","no","norwegian","bokmål") ? "nb" : k in ("english","engelsk","en","inglés","ingles") ? "en" : nothing)
_other_lang(l)=l=="nb" ? "en" : "nb"
"`translations` for the other-language and the Spanish fields (`nothing` when all are blank)."
function _translations(lang,f)
 texts(fields)=JSON.Object{String,Any}(k=>String(strip(get(f,label,""))) for (label,k) in fields if !isempty(strip(get(f,label,""))))
 out=JSON.Object{String,Any}()
 for (l,fields) in (_other_lang(lang)=>OTHER_TEXT_FIELDS,"es"=>SPANISH_TEXT_FIELDS)
  tr=texts(fields); isempty(tr) || (out[l]=tr)
 end
 isempty(out) ? nothing : out
end
const PRICE_FIELDS=["price_nok"=>"Pris (kr)","student_price_nok"=>"Studentpris (kr)","class_price_nok"=>"Kurspris (kr)"]
"""
    _parse_field(label, s) -> (value, error)

Parse one non-empty form field into its event value. `error` is a Norwegian message or `nothing`.
Fields without special syntax are returned as text. Shared by new-event and correction forms.
"""
function _parse_field(label::AbstractString,s::AbstractString)
 bad(m)=(nothing,m)
 if label=="Type"
  # ticked boxes from the forms, or a list from the spreadsheet: «Kurs, Milonga» / «Kurs og milonga» / slugs
  items=occursin(r"^\s*- \[",s) ? _checked(s) : split(s,r"\s*(?:[,;+&/]|\b(?:og|and)\b)\s*"i;keepempty=false)
  ts=String[]
  for it in items
   k=strip(it); t=something(_lookup(_TYPES,k),_label_slug(_TYPES,_TYPES_I18N,k),get(TYPE_ALIASES,lowercase(k),nothing),Some(nothing))
   isnothing(t) ? (return bad("Ukjent «Type»: $k.")) : (t in ts || push!(ts,t))
  end
  isempty(ts) ? bad("Velg minst én «Type».") : (sort!(ts,by=t->findfirst(==(t),TYPE_ORDER)),nothing)
 elseif label in ("Dato","Sluttdato","Gjentas til")
  d=_date(s); isnothing(d) ? bad("«$label» må være en dato, ÅÅÅÅ-MM-DD eller DD.MM.ÅÅÅÅ (fikk «$s»).") : (d,nothing)
 elseif label in ("Starttid","Sluttid")
  t=_time(s;allow24=label=="Sluttid"); isnothing(t) ? bad("«$label» må være et klokkeslett, f.eks. 20:30 eller 2030 (fikk «$s»).") : (t,nothing)
 elseif label=="Lenke"
  occursin(r"^https?://\S+$",s) ? (s,nothing) : bad("«Lenke» må være en nettadresse som begynner med https:// eller http://.")
 elseif label=="Pris (kr)"   # (price, pay_what_you_can)
  v=_parse_price(s); isnothing(v) ? bad("«Pris (kr)» må være et helt tall (fikk «$s»), eller «Gratis». Er inngangen frivillig, kryss av for «Betal det du kan»; prisen er da et forslag og kan stå tom.") : (v,nothing)
 elseif label in last.(PRICE_FIELDS)
  v=_parse_int(s); isnothing(v) || v<0 ? bad("«$label» må være et helt tall (fikk «$s»).") : (v,nothing)
 elseif label=="Flyer"
  u=_image_url(s); isnothing(u) ? bad("Fant ingen bildelenke i «Flyer». Dra og slipp bildet i feltet, eller lim inn en https-lenke.") : (u,nothing)
 elseif label=="Video"
  v=_video_from_url(s); isnothing(v) ? bad("«Video» må være en lenke til YouTube eller Vimeo.") : (v,nothing)
 elseif label=="Lærere"
  (Any[String(strip(t)) for t in split(s,',') if !isempty(strip(t))],nothing)
 elseif label=="Musikk"
  music=Any[]
  for l in _checked(s)
   m=something(_lookup(_MUSIC,l),_label_slug(_MUSIC,_MUSIC_I18N,l),Some(nothing)); isnothing(m) && return bad("Ukjent «Musikk»: $l."); push!(music,m)
  end
  (music,nothing)
 else
  (s,nothing)
 end
end
"""
    events_from_form(fields; issue_url=nothing, today=Dates.today(), notes=String[]) -> (events, errors)

Turn parsed form fields into dated v2 events (one per week for «Gjentas: Ukentlig»).
`errors` are Norwegian messages naming the form fields; `events` is empty when there are errors. Things fixed on the
way (a «DJ»/«TDJ» prefix removed) are added to `notes`, for the bot's report.
"""
function events_from_form(f::AbstractDict; issue_url=nothing, today::Date=Dates.today(), notes::Vector{String}=String[])
 errs=String[]; err(m)=push!(errs,m)
 note!(n)=isnothing(n) || n in notes || push!(notes,n)
 # fixed on the way, with a note: a «DJ»/«TDJ» prefix, values written entirely in capitals, a price that isn't known
 # yet («TBA»: stored without one) and a web address without https://
 f=Dict{String,String}(String(k)=>String(v) for (k,v) in f)
 f["DJ"],djnote=_strip_dj_prefix(get(f,"DJ","")); note!(djnote)
 for (label,kind) in CAPS_FIELDS
  haskey(f,label) || continue
  f[label],n=_caps_normalize(label,f[label];kind); note!(n)
 end
 if _price_unknown(get(f,"Pris (kr)",""))
  note!("«Pris (kr)»: «$(strip(f["Pris (kr)"]))» er lagret uten pris – bruk «Rett opp» på arrangementet når prisen er kjent.")
  f["Pris (kr)"]=""
 end
 f["Lenke"],n=_fix_link("Lenke",get(f,"Lenke","")); note!(n)
 get_(k)=String(strip(get(f,k,"")))
 req(k)=(v=get_(k); isempty(v) && err("«$k» må fylles ut."); v)
 val(k;required=false)=(s=required ? req(k) : get_(k); isempty(s) ? nothing : ((v,e)=_parse_field(k,s); isnothing(e) || err(e); v))
 title=req("Tittel"); typ=val("Type";required=true); date=val("Dato";required=true)
 # «Sluttdato»: the last day of an event over several days (a festival); «Starttid» may then be empty (dates only)
 lastday=val("Sluttdato"); multi=!isnothing(lastday) && !isnothing(date) && lastday>date
 if !isnothing(lastday) && !isnothing(date)
  lastday<date && err("«Sluttdato» ($lastday) er før «Dato» ($date).")
  lastday>date+Day(MAX_DAYS) && err("«Sluttdato» kan være høyst $MAX_DAYS dager etter «Dato».")
 end
 st=val("Starttid")
 isnothing(st) && !multi && isempty(get_("Starttid")) && err("«Starttid» må fylles ut (den kan bare stå tom for arrangementer over flere dager, med «Sluttdato»).")
 venue=req("Sted"); address=req("Adresse"); org=req("Arrangør"); link=val("Lenke")   # optional: one-off events may have no page of their own (Oslo #121)
 lang=_parse_lang(get_("Tekstspråk")); isnothing(lang) && (err("«Tekstspråk» må være «Norsk» eller «English» (fikk «$(get_("Tekstspråk"))»)."); lang="nb")
 !isnothing(date) && date<today && err("«Dato» ($date) har allerede vært.")
 et=val("Sluttid")
 multi && isnothing(st) && !isnothing(et) && err("«Sluttid» krever «Starttid»: fyll ut begge, eller la begge stå tomme for et arrangement med bare datoer.")
 weekly=get_("Gjentas")=="Ukentlig"; until=nothing; except=Date[]
 weekly && multi && err("«Sluttdato» kan ikke brukes sammen med «Gjentas: Ukentlig». Send heller ett skjema per helg/festival.")
 if weekly
  until=val("Gjentas til";required=true)
  if !isnothing(until) && !isnothing(date)
   until<date && err("«Gjentas til» ($until) er før «Dato» ($date).")
   until>date+Week(MAX_WEEKS-1) && err("«Gjentas til» kan være høyst ett år etter «Dato».")
  end
  for s in split(get_("Unntatt datoer"),r"[,;\s]+";keepempty=false)
   d=_date(s); isnothing(d) ? err("«Unntatt datoer»: «$s» er ikke en dato (ÅÅÅÅ-MM-DD).") : push!(except,d)
  end
 elseif !isempty(get_("Gjentas til")) || !isempty(get_("Unntatt datoer"))
  err("«Gjentas til»/«Unntatt datoer» brukes bare når «Gjentas» er «Ukentlig».")
 end
 prices=Dict{String,Any}(k=>val(field) for (k,field) in PRICE_FIELDS)
 entry,pwyc=something(prices["price_nok"],(nothing,false))
 pwyc=pwyc || _ticked(get_("Betal det du kan"))   # the checkbox; «betal det du kan, 100» in «Pris (kr)» still works
 music=something(val("Musikk"),Any[]); flyer=val("Flyer"); video=val("Video")
 dj=get_("DJ")
 for (label,kind) in CAPS_FIELDS   # creatively capitalised text is refused (all capitals were normalised above)
  s=get_(label); isempty(s) || (m=_caps_problem(label,s;kind); isnothing(m) || err(m))
 end
 isempty(_checked(get_("Samtykke"))) && err("«Samtykke» må krysses av.")
 isempty(errs) || return (JSON.Object{String,Any}[],errs)
 slug=_slug(title); none(s)=isempty(s) ? nothing : s
 base=JSON.Object{String,Any}("id"=>"$slug-$(Dates.format(date,"yyyy-mm-dd"))","title"=>title,"types"=>typ,"status"=>"scheduled","series"=>weekly ? slug : nothing,
  "start"=>_stamp(date,st),"end"=>multi ? (isnothing(et) ? string(lastday) : _end_stamp(lastday,st,et)) : isnothing(et) ? nothing : _end_stamp(date,st,et),
  "venue"=>JSON.Object{String,Any}("name"=>venue,"address"=>address,"city"=>site_city()),"organizer"=>org,"dj"=>none(dj),
  "teachers"=>something(val("Lærere"),Any[]),
  "price_nok"=>entry,"student_price_nok"=>prices["student_price_nok"],"class_price_nok"=>prices["class_price_nok"],
  (pwyc ? ["pay_what_you_can"=>true] : Pair{String,Bool}[])...,
  "description"=>none(get_("Beskrivelse")),"lang"=>lang,"translations"=>_translations(lang,f),"music_style"=>music,"flyer_url"=>flyer,"video"=>video,"link"=>link,
  "source"=>"Innsendt via skjema","source_url"=>isnothing(issue_url) ? nothing : string(issue_url),"published_date"=>string(today),
  "first_seen"=>string(today),"last_verified"=>string(today),"crawl_timestamp"=>nothing,"confidence"=>1.0)
 events=if weekly
  t=JSON.Object{String,Any}(k=>v for (k,v) in base if !(k in ("start","end","status","series")))
  t["id"]=slug; t["weekday"]=WEEKDAYS[dayofweek(date)]; t["start_time"]=st; t["end_time"]=et
  expand_weekly(t; from=date, until=until, except=except, series=slug)
 else
  [base]
 end
 isempty(events) && return (events,["Ingen datoer igjen etter «Unntatt datoer»."])
 for e in events, m in validate_event(e); err("$(e["id"]): $m"); end
 isempty(errs) ? (events,errs) : (JSON.Object{String,Any}[],errs)
end
_lc(x)=isnothing(x) ? "" : lowercase(strip(string(x)))
_venue_name(e)=(v=get(e,"venue",nothing); v isa AbstractDict ? _lc(get(v,"name",nothing)) : "")
"Same organiser or same venue name (both given): what makes two events with the same title the same series."
_same_host(a,b)=(o=_lc(get(a,"organizer",nothing)); !isempty(o) && o==_lc(get(b,"organizer",nothing))) ||
 (v=_venue_name(a); !isempty(v) && v==_venue_name(b))
"""
    join_existing_series!(events, root) -> [series ids joined]

Put newly submitted `events` into a series that is already under `root`, so a single new date of a regular milonga
or practica joins its series. The events are grouped by their own series (or their id without the date). A group
joins the series of the latest existing event that has the same series id or the same title (by `_slug`) **and** the
same organiser or venue name. Joined events get that `series` and the id `<series>-YYYY-MM-DD`.
"""
function join_existing_series!(events, root::AbstractString)
 joined=String[]
 (isempty(events) || !isdir(root)) && return joined
 existing=sort!([e for e in load_event_tree(root) if !isnothing(get(e,"series",nothing))],by=e->string(e["start"]))
 key(e)=something(get(e,"series",nothing),replace(string(e["id"]),r"-[0-9]{4}-[0-9]{2}-[0-9]{2}$"=>""))
 for k in unique(key.(events))
  group=[e for e in events if key(e)==k]; x=group[1]
  i=findlast(e->(e["series"]==k || _slug(_s(e["title"]))==_slug(_s(x["title"]))) && _same_host(e,x),existing)
  isnothing(i) && continue
  s=string(existing[i]["series"]); push!(joined,s)
  for e in group; e["series"]=s; e["id"]="$s-$(first(string(e["start"]),10))"; end
 end
 joined
end
