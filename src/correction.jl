# Correction form (.github/ISSUE_TEMPLATE/rett-arrangement.yml): prefilled «Rett opp» links and applying submitted changes.
# Semantics: a blank field means "unchanged", `-` clears an optional field.
const CORRECTION_FIELDS=["Arrangement-ID","Nåværende opplysninger","Gjelder","Status","Tittel","Type","Dato","Sluttdato","Starttid","Sluttid","Sted","Adresse","Arrangør",
 "DJ","Lærere","Pris (kr)","Betal det du kan","Studentpris (kr)","Kurspris (kr)","Musikk","Flyer","Video","Lenke","Beskrivelse","Tekstspråk","Tittel (andre språk)",
 "Beskrivelse (andre språk)","Tittel (spansk)","Beskrivelse (spansk)","Kommentar","Samtykke"]
# form field id => form label for the editable fields (and the id), used to detect and display changes
const CORRECTION_IDS=["arrangement_id"=>"Arrangement-ID","tittel"=>"Tittel","dato"=>"Dato","sluttdato"=>"Sluttdato","starttid"=>"Starttid","sluttid"=>"Sluttid",
 "sted"=>"Sted","adresse"=>"Adresse","arrangor"=>"Arrangør","dj"=>"DJ","laerere"=>"Lærere","pris"=>"Pris (kr)",
 "studentpris"=>"Studentpris (kr)","kurspris"=>"Kurspris (kr)","flyer"=>"Flyer","video"=>"Video","lenke"=>"Lenke","beskrivelse"=>"Beskrivelse",
 "tittel_annet"=>"Tittel (andre språk)","beskrivelse_annet"=>"Beskrivelse (andre språk)","tittel_es"=>"Tittel (spansk)",
 "beskrivelse_es"=>"Beskrivelse (spansk)"]
const REQUIRED_LABELS=Set(["Tittel","Dato","Starttid","Sted","Adresse","Arrangør"])
const SERIES_SCOPE="Denne og alle senere datoer i serien"
const MAX_URL=6000
_s(x)=isnothing(x) ? "" : string(x)
_hhmm(stamp)=(s=_s(stamp); occursin('T',s) ? s[12:16] : "")
function _video_url(v)
 v isa AbstractDict || return ""
 p=_s(get(v,"platform",nothing)); id=_s(get(v,"id",nothing))
 p=="youtube" ? "https://youtu.be/$id" : p=="vimeo" ? "https://vimeo.com/$id" : ""
end
"An event's current values in correction-form syntax, keyed by form field id (also the URL prefill keys)."
function correction_fields(e)
 v=get(e,"venue",nothing); v isa AbstractDict || (v=Dict{String,Any}())
 Dict{String,String}("arrangement_id"=>_s(e["id"]),"tittel"=>_s(get(e,"title",nothing)),"dato"=>first(_s(get(e,"start",nothing)),10),
  "sluttdato"=>(ld=_end_day(e); ld==first(_s(get(e,"start",nothing)),10) ? "" : ld),   # the last day of an event over several days
  "starttid"=>_hhmm(get(e,"start",nothing)),"sluttid"=>_hhmm(get(e,"end",nothing)),"sted"=>_s(get(v,"name",nothing)),
  "adresse"=>_s(get(v,"address",nothing)),"arrangor"=>_s(get(e,"organizer",nothing)),"dj"=>_s(get(e,"dj",nothing)),
  "laerere"=>join(something(get(e,"teachers",nothing),Any[]),", "),"pris"=>_s(get(e,"price_nok",nothing)),
  "studentpris"=>_s(get(e,"student_price_nok",nothing)),"kurspris"=>_s(get(e,"class_price_nok",nothing)),
  "flyer"=>_s(get(e,"flyer_url",nothing)),"video"=>_video_url(get(e,"video",nothing)),"lenke"=>_s(get(e,"link",nothing)),
  "beskrivelse"=>_s(get(e,"description",nothing)),
  "tittel_annet"=>_translation(e,_other_lang(_textlang(e)),"title"),"beskrivelse_annet"=>_translation(e,_other_lang(_textlang(e)),"description"),
  "tittel_es"=>_translation(e,"es","title"),"beskrivelse_es"=>_translation(e,"es","description"))
end
"""
`x` with `pay_what_you_can` set to true (a new key goes in its schema place, after the prices), or removed (`false`).
"""
function _set_pwyc(x,on::Bool)
 k="pay_what_you_can"
 on || (haskey(x,k) && delete!(x,k); return x)
 haskey(x,k) && (x[k]=true; return x)
 ks=jsonkeys(Event); before=ks[1:findfirst(==(k),ks)-1]
 prev=findlast(in(before),collect(keys(x)))
 y=JSON.Object{String,Any}(); isnothing(prev) && (y[k]=true)
 for (i,(kk,v)) in enumerate(x); y[kk]=v; i==prev && (y[k]=true); end
 y
end
"Set (or with `nothing`, remove) `translations[l][k]`, dropping empty entries."
function _set_translation!(x,l,k,v)
 tr=get(x,"translations",nothing); tr isa AbstractDict || (tr=JSON.Object{String,Any}())
 t=get(tr,l,nothing); t isa AbstractDict || (t=JSON.Object{String,Any}())
 isnothing(v) ? delete!(t,k) : (t[k]=v)
 isempty(t) ? delete!(tr,l) : (tr[l]=t)
 x["translations"]=isempty(tr) ? nothing : tr
end
"Percent-encode `s` as UTF-8 for a URL query value (RFC 3986 unreserved characters kept)."
_urlenc(s)=join((c<0x80 && (isletter(Char(c)) || isdigit(Char(c)) || Char(c) in "-_.~")) ? string(Char(c)) : "%"*uppercase(string(c;base=16,pad=2)) for c in codeunits(s))
"Read-only summary of the current values for the «Nåværende opplysninger» box."
function current_summary(e; description=true)
 d=_display(e); f=correction_fields(e)
 lines=["$lbl: $(d[lbl])" for lbl in ("Tittel","Type","Status","Dato","Sluttdato","Starttid","Sluttid","Sted","Adresse","Arrangør","DJ","Lærere",
  "Pris (kr)","Betal det du kan","Studentpris (kr)","Kurspris (kr)","Musikk","Flyer","Video","Lenke","Tekstspråk","Tittel (andre språk)","Tittel (spansk)")
  if !isempty(d[lbl]) && !(lbl=="Betal det du kan" && d[lbl]=="Nei")]
 description && !isempty(f["beskrivelse"]) && push!(lines,"Beskrivelse: $(f["beskrivelse"])")
 description && !isempty(f["beskrivelse_annet"]) && push!(lines,"Beskrivelse (andre språk): $(f["beskrivelse_annet"])")
 description && !isempty(f["beskrivelse_es"]) && push!(lines,"Beskrivelse (spansk): $(f["beskrivelse_es"])")
 !isnothing(get(e,"series",nothing)) && push!(lines,"Serie: $(e["series"])")
 join(lines,"\n")
end
"""
«Rett opp» link: the correction form with only `arrangement_id` and the read-only «Nåværende opplysninger» prefilled.
GitHub resets URL-prefilled fields when they are edited, so the editable fields are left blank (blank = unchanged).
"""
correction_url(e; base=correct_form_url())=_with_lang(()->_correction_url(e;base),"nb")   # the forms are Norwegian
function _correction_url(e; base=correct_form_url())
 f=correction_fields(e); d=Date(first(_s(e["start"]),10))
 url(desc)=base*join(("&$(k)=$(_urlenc(v))" for (k,v) in ["title"=>"Rettelse: $(f["tittel"]) ($(_dm(d)))",
  "arrangement_id"=>f["arrangement_id"],"navaerende"=>current_summary(e;description=desc)]))
 u=url(true); length(u)>MAX_URL ? url(false) : u
end
"Display values for the before/after table."
function _display(e)
 f=correction_fields(e)
 merge(Dict(lbl=>f[id] for (id,lbl) in CORRECTION_IDS if id!="arrangement_id"),
  Dict("Type"=>_types_label(e),"Musikk"=>join(_music_label.(string.(something(get(e,"music_style",nothing),Any[]))),", "),
   "Status"=>_s(get(e,"status",nothing))=="cancelled" ? "Avlyst" : "Gjennomføres","Tekstspråk"=>LANG_NAME[_textlang(e)],
   "Betal det du kan"=>_pwyc(e) ? "Ja" : "Nei"))
end
"""
    apply_correction(fields, root; today=Dates.today()) -> (updates, errors, changed)

`updates` is a vector of `(old_file, new_event)`; `changed` lists `(label, before, after)` for the first target.
Targets the event with «Arrangement-ID», or it and all later dates in its series («$SERIES_SCOPE»).
"""
function apply_correction(f::AbstractDict, root::AbstractString; today::Date=Dates.today(), notes::Vector{String}=String[])
 errs=String[]; err(m)=push!(errs,m); none=(Tuple{String,JSON.Object{String,Any}}[],errs,Tuple{String,String,String}[])
 get_(k)=String(strip(get(f,k,"")))
 id=get_("Arrangement-ID"); isempty(id) && (err("«Arrangement-ID» mangler – bruk «Rett opp»-lenken på arrangementet."); return none)
 tree=[(file,JSON.parsefile(file)) for file in event_files(root)]
 i=findfirst(((_,e),)->_s(get(e,"id",nothing))==id,tree)
 isnothing(i) && (err("Fant ikke arrangementet «$id». Det kan ha blitt endret eller fjernet."); return none)
 file,orig=tree[i]; cur=correction_fields(orig)
 ch=Dict{String,Any}()   # label => new value (`nothing` clears)
 for (fid,label) in CORRECTION_IDS
  fid=="arrangement_id" && continue
  s=get_(label)
  if label=="DJ"   # «TDJ Ana» → «Ana», noted
   s,djnote=_strip_dj_prefix(s); isnothing(djnote) || djnote in notes || push!(notes,djnote)
  end
  c0=findfirst(x->x[1]==label,CAPS_FIELDS)   # written entirely in capitals: stored with normal capitalisation, noted
  if !isnothing(c0) && !isempty(s) && s!="-"
   s,n=_caps_normalize(label,s;kind=CAPS_FIELDS[c0][2]); isnothing(n) || n in notes || push!(notes,n)
  end
  if label=="Pris (kr)" && _price_unknown(s)   # «TBA»: the price isn't known (any more), so it is removed
   s=="-" || push!(notes,"«Pris (kr)»: «$s» betyr ingen pris – prisen er fjernet. Skriv beløpet når det er kjent."); s="-"
  elseif label=="Lenke"
   s,n=_fix_link(label,s); isnothing(n) || n in notes || push!(notes,n)
  end
  (isempty(s) || s==cur[fid]) && continue
  if s=="-"
   label in REQUIRED_LABELS ? err("«$label» kan ikke fjernes.") : !isempty(cur[fid]) && (ch[label]=nothing)
   continue
  end
  v,e=_parse_field(label,s); isnothing(e) || (err(e); continue)
  c=findfirst(x->x[1]==label,CAPS_FIELDS)   # a changed text field: the capitals check (an unchanged one isn't checked)
  isnothing(c) || (m=_caps_problem(label,s;kind=CAPS_FIELDS[c][2]); isnothing(m) || (err(m); continue))
  label=="Pris (kr)" && !isnothing(_parse_int(s)) && (v=(v[1],_pwyc(orig)))   # a number changes the amount, not «Betal det du kan»
  label=="Pris (kr)" && v==(get(orig,"price_nok",nothing),_pwyc(orig)) && continue   # same price, other wording
  ch[label]=v
 end
 t=get_("Type")
 if !isempty(_checked(t))   # no box ticked = unchanged
  v,e=_parse_field("Type",t); isnothing(e) ? (Set(v)!=Set(_types(orig)) && (ch["Type"]=v)) : err(e)
 end
 by=get_("By")   # the venue's town: not in the issue form (the site's city is the default); the JSON route can change it
 if !isempty(by)
  by,n=_caps_normalize("By",by;kind=:name); isnothing(n) || n in notes || push!(notes,n)
  ov=get(orig,"venue",nothing); by==_s(ov isa AbstractDict ? get(ov,"city",nothing) : nothing) || (ch["By"]=by)
 end
 m=get_("Musikk")
 if m=="-"   # no style any more (the boxes of the issue form can't say this; the JSON route can)
  isempty(something(get(orig,"music_style",nothing),Any[])) || (ch["Musikk"]=Any[])
 elseif !isempty(_checked(m))
  v,e=_parse_field("Musikk",m); isnothing(e) ? (v!=collect(something(get(orig,"music_style",nothing),Any[])) && (ch["Musikk"]=v)) : err(e)
 end
 st=Dict("Avlyst"=>"cancelled","Gjennomføres"=>"scheduled")
 status=get(st,get_("Status"),nothing)
 !isnothing(status) && status!=something(get(orig,"status",nothing),"scheduled") && (ch["Status"]=status)
 sl=get_("Tekstspråk")
 if !(sl in ("","Som før"))
  l=_parse_lang(sl); isnothing(l) ? err("«Tekstspråk» må være «Norsk» eller «English».") : l!=_textlang(orig) && (ch["Tekstspråk"]=l)
 end
 bd=get_("Betal det du kan")   # «Som før» (or blank) = unchanged; «Ja …» / «Nei …» set it, the price then is a suggestion / a fixed price
 if startswith(bd,"Ja") || startswith(bd,"Nei")
  was=(get(orig,"price_nok",nothing),_pwyc(orig))
  p=haskey(ch,"Pris (kr)") ? something(ch["Pris (kr)"],(nothing,false))[1] : was[1]
  new=(p,startswith(bd,"Ja")); new==was ? delete!(ch,"Pris (kr)") : (ch["Pris (kr)"]=new)
 end
 isempty(_checked(get_("Samtykke"))) && err("«Samtykke» må krysses av.")
 series=get_("Gjelder")==SERIES_SCOPE
 haskey(ch,"Dato") && series && err("«Dato» kan bare endres for én dato om gangen – velg «Bare denne datoen».")
 haskey(ch,"Sluttdato") && series && err("«Sluttdato» kan bare endres for én dato om gangen – velg «Bare denne datoen».")
 haskey(ch,"Dato") && ch["Dato"]<today && err("«Dato» ($(ch["Dato"])) har allerede vært.")
 isempty(errs) && isempty(ch) && err("Ingen endringer funnet. Skriv det som skal endres i feltene under «Nåværende opplysninger», for eksempel et nytt "*
  "navn i «Tittel» (tomt felt = ingen endring). Tekst i sakens tittel eller i kommentarer blir ikke lest.")   # Oslo #104–#106
 isempty(errs) || return none
 d0=Date(first(_s(orig["start"]),10)); sid=get(orig,"series",nothing)
 targets=if series
  isnothing(sid) && (err("Arrangementet er ikke del av en serie – velg «Bare denne datoen»."); return none)
  sort([(fl,e) for (fl,e) in tree if get(e,"series",nothing)==sid && Date(first(_s(e["start"]),10))>=d0],by=x->_s(x[2]["start"]))
 else
  [(file,orig)]
 end
 updates=Tuple{String,JSON.Object{String,Any}}[]
 for (fl,e) in targets
  x=JSON.parse(JSON.json(e))   # deep copy, same key order
  apply!(k,v)=haskey(ch,k) && (x[v]=ch[k])
  apply!("Tittel","title"); apply!("Type","types"); apply!("Arrangør","organizer"); apply!("DJ","dj"); apply!("Lenke","link")
  apply!("Beskrivelse","description"); apply!("Flyer","flyer_url"); apply!("Video","video"); apply!("Musikk","music_style")
  apply!("Status","status"); haskey(ch,"Lærere") && (x["teachers"]=something(ch["Lærere"],Any[]))
  if haskey(ch,"Tekstspråk")   # the text was in the other language: relabel it, and the translation with it
   old=_textlang(x); new=ch["Tekstspråk"]; x["lang"]=new
   for k in ("title","description"); v=_translation(x,new,k); isempty(v) && continue; _set_translation!(x,new,k,nothing); _set_translation!(x,old,k,v); end
  end
  for (label,k) in OTHER_TEXT_FIELDS; haskey(ch,label) && _set_translation!(x,_other_lang(_textlang(x)),k,ch[label]); end
  for (label,k) in SPANISH_TEXT_FIELDS; haskey(ch,label) && _set_translation!(x,"es",k,ch[label]); end   # Spanish whatever «Tekstspråk» is
  for (k,field) in PRICE_FIELDS[2:end]; apply!(field,k); end
  if haskey(ch,"Pris (kr)")   # (price, pay_what_you_can), or `nothing` to clear both
   p,pwyc=something(ch["Pris (kr)"],(nothing,false)); x["price_nok"]=p; x=_set_pwyc(x,pwyc)
  end
  if haskey(ch,"Sted") || haskey(ch,"Adresse") || haskey(ch,"By")
   v=get(x,"venue",nothing); v isa AbstractDict || (v=JSON.Object{String,Any}("name"=>nothing,"address"=>nothing,"city"=>site_city()))
   haskey(ch,"Sted") && (v["name"]=ch["Sted"]); haskey(ch,"Adresse") && (v["address"]=ch["Adresse"]); haskey(ch,"By") && (v["city"]=ch["By"]); x["venue"]=v
  end
  if haskey(ch,"Dato") || haskey(ch,"Starttid") || haskey(ch,"Sluttid") || haskey(ch,"Sluttdato")
   olds=Date(first(_s(e["start"]),10)); d=get(ch,"Dato",olds)
   h=_hhmm(e["start"]); s_=get(ch,"Starttid",isempty(h) ? nothing : h)
   en=_s(get(e,"end",nothing)); offset=isempty(en) ? 0 : Dates.value(Date(first(en,10))-olds)
   et=haskey(ch,"Sluttid") ? ch["Sluttid"] : (isempty(_hhmm(en)) ? nothing : _hhmm(en))
   x["start"]=_stamp(d,s_)
   x["end"]=if haskey(ch,"Sluttdato")   # the last day given: several days from the (new) date, or `-` = one day
    ld=ch["Sluttdato"]
    if isnothing(ld) || ld==d
     isnothing(et) ? nothing : isnothing(s_) ? (err("«Sluttid» krever «Starttid»."); nothing) : _end_stamp(d,s_,et)
    elseif ld<d; err("«Sluttdato» ($ld) er før «Dato» ($d)."); nothing
    elseif ld>d+Day(MAX_DAYS); err("«Sluttdato» kan være høyst $MAX_DAYS dager etter «Dato»."); nothing
    elseif isnothing(et); string(ld)
    elseif isnothing(s_); err("«Sluttid» krever «Starttid»: fyll ut begge, eller fjern sluttiden med -."); nothing
    else _end_stamp(ld,s_,et) end
   elseif isnothing(et)
    haskey(ch,"Sluttid") || isempty(en) ? nothing : string(Date(first(en,10))+(d-olds))   # date-only end moves with the date
   elseif offset>=2 || isnothing(s_)
    _stamp(d+Day(offset),et)
   else
    _end_stamp(d,s_,et)
   end
  end
  x["last_verified"]=string(today)
  for msg in validate_event(x); err("$(x["id"]): $msg"); end
  push!(updates,(fl,x))
 end
 isempty(errs) || return none
 a,b=_display(orig),_display(updates[1][2])
 changed=[(lbl,a[lbl],b[lbl]) for lbl in CORRECTION_FIELDS if haskey(a,lbl) && a[lbl]!=b[lbl]]
 if haskey(ch,"By"); ov=get(orig,"venue",nothing); push!(changed,("By",_s(ov isa AbstractDict ? get(ov,"city",nothing) : nothing),ch["By"])); end
 (updates,errs,changed)
end
"""
    json_correction(text) -> the correction in `text`, or nothing

A correction as the form on the site sends it through the JSON issue form:
`{"correct": "<id>", "scope": "one" | "series", "comment": "…", "changes": {…}}`, with in `changes` the fields that change, as in a
submission (`null` removes one), so that a long description still fits in a link. `"event": {…}` with the whole event as
it should be is read too. Anything else in the «JSON» field is a new event (`events_from_json`).
"""
function json_correction(text::AbstractString)
 raw=_extract_json(text); isnothing(raw) && return nothing
 data=try JSON.parse(raw) catch; return nothing end
 data isa AbstractDict && haskey(data,"correct") ? data : nothing
end
"""
The correction form that turns `orig` into `new` (both stored events): a field that differs holds its new value, `-`
when it is now empty; everything else is left blank (unchanged). Video and the bot's own fields are never touched.
"""
function _correction_form(orig,new; series::Bool=false, consent::Bool=true, comment::AbstractString="")
 a=correction_fields(orig); b=correction_fields(new)
 f=Dict{String,String}("Arrangement-ID"=>a["arrangement_id"],"Gjelder"=>series ? SERIES_SCOPE : "","Samtykke"=>consent ? "- [x] ja" : "","Kommentar"=>String(comment))
 for (fid,label) in CORRECTION_IDS
  fid=="arrangement_id" && continue
  a[fid]==b[fid] || (f[label]=isempty(b[fid]) ? "-" : b[fid])
 end
 f["Type"]=join(("- [x] $t" for t in _types(new)),"\n")
 ma,mb=(collect(something(get(e,"music_style",nothing),Any[])) for e in (orig,new))
 Set(ma)==Set(mb) || (f["Musikk"]=isempty(mb) ? "-" : join(("- [x] $m" for m in mb),"\n"))
 city(e)=(v=get(e,"venue",nothing); _s(v isa AbstractDict ? get(v,"city",nothing) : nothing))
 isempty(city(new)) || city(new)==(isempty(city(orig)) ? site_city() : city(orig)) || (f["By"]=city(new))   # no city stored = the site's
 cancelled(e)=_s(get(e,"status",nothing))=="cancelled"
 cancelled(orig)==cancelled(new) || (f["Status"]=cancelled(new) ? "Avlyst" : "Gjennomføres")
 _textlang(orig)==_textlang(new) || (f["Tekstspråk"]=LANG_NAME[_textlang(new)])
 _pwyc(orig)==_pwyc(new) || (f["Betal det du kan"]=_pwyc(new) ? "Ja" : "Nei")
 f
end
"""
    apply_json_correction(data, root; today=Dates.today(), notes=String[], consent=true) -> (updates, errors, changed)

Apply a `json_correction`: what differs between the stored event and the submitted one becomes a correction form, and
`apply_correction` does the rest, so both routes follow the same rules (one date or this and later dates of the
series, a date change moves the file, the bot's fields are kept, later dates keep what is their own).
"""
function apply_json_correction(data::AbstractDict, root::AbstractString; today::Date=Dates.today(), notes::Vector{String}=String[], consent::Bool=true)
 errs=String[]; none=(Tuple{String,JSON.Object{String,Any}}[],errs,Tuple{String,String,String}[])
 id=_s(get(data,"correct",nothing)); x=get(data,"event",nothing); scope=_s(get(data,"scope",nothing))
 ch=get(data,"changes",nothing)
 x isa AbstractDict || ch isa AbstractDict || (push!(errs,"«changes» eller «event» mangler: rettelsen må inneholde feltene som endres, eller hele arrangementet slik det skal være."); return none)
 scope in ("","one","series") || (push!(errs,"«scope» må være «one» (bare denne datoen) eller «series» (denne og alle senere datoer i serien)."); return none)
 i=findfirst(file->_s(get(JSON.parsefile(file),"id",nothing))==id,event_files(root))
 isnothing(i) && (push!(errs,"Fant ikke arrangementet «$id». Det kan ha blitt endret eller fjernet."); return none)
 orig=JSON.parsefile(event_files(root)[i])
 if !(x isa AbstractDict)   # only what changes: the stored event with those fields replaced (`null` = gone)
  x=JSON.parse(JSON.json(orig)); foreach(k->k=="video" || delete!(x,k),BOT_FIELDS); delete!(x,"\$schema")
  for (k,v) in ch; k in BOT_FIELDS && k!="video" && continue; x[k]=v; end
 end
 x=JSON.parse(JSON.json(x)); v=get(x,"venue",nothing); v isa AbstractDict || (v=JSON.Object{String,Any}())   # a stored event may have no venue yet
 for k in ("name","address"); haskey(v,k) || (v[k]=nothing); end; x["venue"]=v
 ev,er=events_from_json(JSON.json(x); today, notes, fresh=false)
 isempty(er) || (append!(errs,er); return none)
 length(ev)==1 || (push!(errs,"En rettelse gjelder ett arrangement: «event» må være ett objekt."); return none)
 c=get(data,"comment",nothing)
 updates,er,changed=apply_correction(_correction_form(orig,ev[1];series=scope=="series",consent,comment=c isa AbstractString ? c : ""),root;today,notes)
 for m in er; push!(errs,startswith(m,"Ingen endringer funnet") ? "Ingen endringer: arrangementet er likt det som er lagret." : m); end
 (updates,errs,changed)
end
