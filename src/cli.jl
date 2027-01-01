const USAGE="""
tangokalender - build the tango calendar as one static HTML page

Usage:
  tangokalender [build] [INPUT] [OUTPUT]   validate, then render (default: events public/index.html)
  tangokalender site [INPUT] [DIR]         validate, then write the whole site to DIR (default: events _site):
                                           index.html (list), uke.html, kart.html, kort.html (upcoming events only),
                                           tidligere.html + tidligere-YYYY.html (past events), arrangement/<id>/ pages and .ics,
                                           kalender.ics, rss.xml, … – in Norwegian, and again under en/ and es/ –
                                           plus events.json, for-ki.html, llms.txt, schema/*.json
  tangokalender validate [INPUT]           validate only (also venues.json, if present)
  tangokalender geocode [INPUT]            look up coordinates for new addresses (Nominatim, then Kartverket) into venues.json
  tangokalender from-issue BODY.md         apply a submitted issue form: new event(s) (form, «Tabell» or «JSON»), or a correction («Arrangement-ID»)
  tangokalender init-site DIR --slug=S --city=C --site-url=URL --repo-url=URL [--name=N]
                                           start a new city's data repo in DIR (site.toml, workflows, forms, …)
  tangokalender templates [DIR]            write the GitHub issue forms for the site into DIR/.github/ISSUE_TEMPLATE/
  tangokalender edit TERM… [KEY=VALUE…]   find upcoming events matching all TERMs; list them, or set KEY=VALUE on all
                                           of them (tangokalender edit --help)
  tangokalender repeat TERM… --every=RULE  copy an event to new dates: weekly, every N weeks/months, or on the Nth
                                           (last) weekday of the month (tangokalender repeat --help)

INPUT is an events directory or a single JSON array file. Paths are relative to the current directory.

Options (all but edit and repeat):
  --site=FILE          the site's settings (default: site.toml in the current directory, if there is one)

Options (build, site):
  --no-validate        render even if validation fails
  --title=TEXT         page title (default: "Tangokalender | Oslo")
  --subtitle=TEXT      page subtitle
  --submit-url=URL     target of the «Legg til arrangement» link (default: the repo's issue form; empty hides it)
  --correct-url=URL    base of each card's «Rett opp» link (default: the repo's correction form; empty hides it)
  --venues=FILE        coordinates for maps (default: venues.json if it exists)

Options (geocode):
  --venues=FILE        the coordinate cache to update (default: venues.json)
  --retry              also retry addresses stored as not found

Options (from-issue):
  --root=DIR           events directory to write into (default: events)
  --issue-url=URL      recorded as the events' source_url
  --report=FILE        write a Norwegian markdown report (for the issue comment)
  --author=LOGIN       the GitHub account that sent the form, named in the report
  --today=YYYY-MM-DD   reference date for "date has passed" checks (default: today)
  --outputs=FILE       append `pr_title=…` and `issue_title=…` (e.g. \$GITHUB_OUTPUT) on success

  -h, --help           show this help
"""
_md(s)=replace(string(s),'|'=>"\\|",'\n'=>' ','@'=>"@\u200b")
"Things the bot fixed on the way, as a «Merk:» list for the report (empty when there are none)."
_notes_md(notes)=isempty(notes) ? "" : "**Merk:**\n"*join(("- "*_md(n) for n in notes),"\n")*"\n\n"
"«Sendt inn av …» for the report: a link to the GitHub account, not an @mention (empty for no or an odd login)."
_author_md(a)=a isa AbstractString && occursin(r"^[A-Za-z0-9](?:[A-Za-z0-9-]{0,37}[A-Za-z0-9])?(?:\[bot\])?$",a) ? "Sendt inn av [$a](https://github.com/$(replace(a,"[bot]"=>""))).\n\n" : ""
"""
The preview of a submission for the report: the card of the first event (`md_card`) and, for several dates, a table of
the form fields that differ between them (the date apart).
"""
function _preview_md(events)
 isempty(events) && return ""
 es=Event[_as_event(e) for e in events]
 out="**Forhåndsvisning**$(length(es)>1 ? " (første dato)" : ""):\n\n"*md_text(card_lines(es[1];width=100))*"\n\n"
 length(es)==1 && return out
 fs=[f for f in form_fields() if !(f.key in ("date","series")) && any(x->_fieldvalue(x,f)!=_fieldvalue(es[1],f),es)]
 isempty(fs) && return out*"De $(length(es)) datoene er like bortsett fra datoen.\n\n"
 out*"Forskjeller mellom datoene:\n\n| Dato | "*join((f.label for f in fs)," | ")*" |\n|---|"*"---|"^length(fs)*"\n"*
  join(("| $(_md(_date_label(x))) | "*join(((v=_fieldvalue(x,f); isempty(v) ? "–" : _md_plain(replace(v,'\n'=>' '))) for f in fs)," | ")*" |" for x in es),"\n")*"\n\n"
end
"""
    _template_help(file) -> Vector{Tuple{String,String}}

What an issue form (`templates/ISSUE_TEMPLATE/<file>`) says beside each field, as `(label, text)`: the field's
description and its example (the placeholder). Fields with neither are left out.
"""
function _template_help(file::AbstractString)
 out=Tuple{String,String}[]; label=""; desc=""; ex=""
 unq(l,key)=String(strip(strip(l[ncodeunits(key)+1:end]),'"'))
 add!(label,desc,ex)=(t=strip(desc*(isempty(ex) || ex=="https://" ? "" : " Eksempel: "*replace(ex,r"^f\.eks\.\s*"=>""))); isempty(label) || isempty(t) || push!(out,(label,String(t))))
 for l in eachline(IOBuffer(render_template(read(joinpath(TEMPLATE_DIR,"ISSUE_TEMPLATE",file),String))))
  if startswith(l,"  - type:"); add!(label,desc,ex); label=""; desc=""; ex=""
  elseif startswith(l,"      label: "); label=unq(l,"      label: ")
  elseif startswith(l,"      description: "); desc=unq(l,"      description: ")
  elseif startswith(l,"      placeholder: "); ex=unq(l,"      placeholder: ")
  end
 end
 add!(label,desc,ex); out
end
"The spreadsheet guide of legg-til.html as `(columns, text)`, for the report on a pasted table (` *` there marks required columns)."
_column_help()=[(k,String(endswith(t," *") ? chop(t;tail=2)*" Må fylles ut." : replace(t," * ("=>" må fylles ut ("))) for (k,t) in _COLUMN_HELP["nb"]]
"""
    _help_md(errs, help) -> String

A tip box for the report on a form with errors: how to fill in each field that an error names («Type», «Dato» …),
from `help` (`(label, text)`; a label may hold several fields, «Starttid / Sluttid»). "" when no error names a field
with a help text.
"""
function _help_md(errs,help)
 rows=String[]
 for e in errs, m in eachmatch(r"«([^»]+)»",e)
  i=findfirst(h->m[1] in split(h[1],r" / |, "),help); isnothing(i) && continue
  row="> - **$(_md(help[i][1])):** $(_md(help[i][2]))"; row in rows || push!(rows,row)
 end
 isempty(rows) ? "" : "\n\n> [!TIP]\n> **Slik fylles $(length(rows)==1 ? "feltet" : "feltene") ut:**\n"*join(rows,"\n")
end
function _issue_report(events,files,errs;joined=String[],notes=String[],author=nothing,help=Tuple{String,String}[])
 isempty(errs) || return "❌ Skjemaet har feil som må rettes før arrangementet kan legges til:\n\n"*join(("- "*_md(e) for e in errs),"\n")*_help_md(errs,help)*
  "\n\nRediger saken (··· → Edit) og lagre, så prøver vi igjen automatisk."
 rows=join(("| $(_md(_date_label(e))) | $(_md(e["title"])) | $(_md(_venue(e)[1])) |" for e in events),"\n")
 "✅ Takk! Skjemaet ble lest uten feil. $(length(events)==1 ? "Dette arrangementet" : "Disse $(length(events)) arrangementene") blir foreslått lagt til:\n\n"*
  "| Dato | Tittel | Sted |\n|---|---|---|\n$rows\n\n"*_author_md(author)*_preview_md(events)*
  (isempty(joined) ? "" : "Legges til i den eksisterende $(length(joined)==1 ? "serien" : "seriene") $(join(("`$s`" for s in joined),", ")).\n\n")*_notes_md(notes)*"<details><summary>Filer</summary>\n\n"*join(("- `$f`" for f in files),"\n")*
  "\n</details>\n\nEn redaktør ser over forslaget før det publiseres."
end
"Short date for titles: «2. okt»."
_short_day(e)=_dm(Date(first(string(e["start"]),10)))
_one_line(s)=replace(string(s),r"\s+"=>" ")
"Short one-line summary for PR/issue titles: «Milonga X (2. okt)» or «Kurs Y (8 datoer fra 20. okt)»."
function _summary_title(events)
 t=_one_line(events[1]["title"])
 length(events)==1 ? "$t ($(_short_day(events[1])))" : "$t ($(length(events)) datoer fra $(_short_day(events[1])))"
end
_write_outputs(opts,pr,issue)=haskey(opts,"outputs") && open(io->(println(io,"pr_title=",pr); println(io,"issue_title=",issue)),opts["outputs"],"a")
function _finish(opts,report,errs)
 haskey(opts,"report") ? write(opts["report"],report*"\n") : println(report)
 isempty(errs) || println(stderr,report)
 isempty(errs) ? 0 : 1
end
function _from_issue(body_file,opts)
 root=get(opts,"root","events")
 today=haskey(opts,"today") ? Date(opts["today"]) : Dates.today()
 form=parse_issue_form(read(body_file,String))
 haskey(form,"Arrangement-ID") && return _from_correction(form,root,today,opts)
 jc=haskey(form,"JSON") ? json_correction(form["JSON"]) : nothing   # from the form on the site: «correct» names a stored event
 isnothing(jc) || return _from_correction(form,root,today,opts;json=jc)
 notes=String[]
 events,errs=if haskey(form,"Tabell")   # «Nytt arrangement (fra tabell)»: cells pasted from a spreadsheet
  ev,er=events_from_table(form["Tabell"]; issue_url=get(opts,"issue-url",nothing), today, notes)
  isempty(_checked(get(form,"Samtykke",""))) ? (empty(ev),[er;"«Samtykke» må krysses av."]) : (ev,er)
 elseif haskey(form,"JSON")   # «Nytt arrangement (JSON)»: from the form on the site, or from an AI assistant
  ev,er=events_from_json(form["JSON"]; issue_url=get(opts,"issue-url",nothing), today, notes)
  isempty(_checked(get(form,"Samtykke",""))) ? (empty(ev),[er;"«Samtykke» må krysses av."]) : (ev,er)
 else
  events_from_form(form; issue_url=get(opts,"issue-url",nothing), today, notes)
 end
 joined=isempty(errs) ? join_existing_series!(events,root) : String[]
 paths=[event_path(e;root) for e in events]
 for p in paths; isfile(p) && push!(errs,"Arrangementet finnes allerede ($(relpath(p,root))). Bruk «Rett opp»-lenken på arrangementet for å endre det."); end
 if isempty(errs)   # the same start of a series under another id (e.g. added before the series was set)
  starts=series_starts(root)
  for (e,p) in zip(events,paths)
   s=get(e,"series",nothing); s isa AbstractString || continue
   for (f,_) in get(starts,(s,_start_key(string(e["start"]))),Tuple{String,String}[])
    normpath(f)==normpath(p) || push!(errs,"Arrangementet finnes allerede på samme tid ($(relpath(f,root))). Bruk «Rett opp»-lenken på arrangementet for å endre det.")
   end
  end
 end
 files=isempty(errs) ? save_event_tree(events,root) : String[]
 isempty(errs) || (events=empty(events))
 for (f,m) in (isempty(files) ? Tuple{String,String}[] : validate_event_tree(root)); push!(errs,"$f: $m"); end
 isempty(errs) || (foreach(rm,files); events=empty(events); files=String[])
 # the report on errors explains the fields they name, with the words of the route that was used (the JSON route has no fields to fill in)
 help=isempty(errs) || haskey(form,"JSON") ? Tuple{String,String}[] : haskey(form,"Tabell") ? _column_help() : _template_help("nytt-arrangement.yml")
 code=_finish(opts,_issue_report(events,files,errs;joined,notes,author=get(opts,"author",nothing),help),errs)
 code==0 && (t=_summary_title(events); _write_outputs(opts,"Nytt arrangement: $t","Arrangement: $t"); foreach(println,files))
 code
end
function _correction_report(updates,files,changed,errs,comment;notes=String[],author=nothing,before=nothing,help=Tuple{String,String}[])
 isempty(errs) || return "❌ Rettelsen har feil som må rettes:\n\n"*join(("- "*_md(e) for e in errs),"\n")*_help_md(errs,help)*
  "\n\nRediger saken (··· → Edit) og lagre, så prøver vi igjen automatisk."
 rows=join(("| $(_md(l)) | $(_md(isempty(a) ? "–" : a)) | $(_md(isempty(b) ? "–" : b)) |" for (l,a,b) in changed),"\n")
 dates=join((_md(_date_label(x)) for (_,x) in updates),", ")
 quote_=isempty(strip(comment)) ? "" : "\n\n**Kommentar:**\n"*join(("> "*_md(l) for l in split(strip(comment),'\n')),"\n")
 "✅ Takk! Rettelsen ble lest uten feil. Disse endringene blir foreslått:\n\n| Felt | Før | Etter |\n|---|---|---|\n$rows\n\n"*_author_md(author)*
  (isnothing(before) || isempty(updates) ? "" : "**Forhåndsvisning**$(length(updates)>1 ? " (første dato)" : ""):\n\n"*md_card(updates[1][2];before)*"\n\n")*_notes_md(notes)*
  "Gjelder $(length(updates)==1 ? "én dato" : "$(length(updates)) datoer"): $dates$quote_\n\n<details><summary>Filer</summary>\n\n"*
  join(("- `$f`" for f in files),"\n")*"\n</details>\n\nEn redaktør ser over forslaget før det publiseres."
end
function _from_correction(form,root,today,opts;json=nothing)
 notes=String[]
 updates,errs,changed=isnothing(json) ? apply_correction(form,root;today,notes) :
  apply_json_correction(json,root;today,notes,consent=!isempty(_checked(get(form,"Samtykke",""))))
 comment=isnothing(json) ? get(form,"Kommentar","") : (c=get(json,"comment",nothing); c isa AbstractString ? c : "")
 written=String[]
 before=isempty(errs) && !isempty(updates) && isfile(updates[1][1]) ? first(read_event(updates[1][1])) : nothing   # as stored, for the preview
 if isempty(errs)
  files=[(old,event_path(x;root),sprint(io->(JSON.print(io,x,4); write(io,'\n')))) for (old,x) in updates]
  written,errs=_write_files!(files,root; taken=p->"Det finnes allerede et arrangement på $p.")
 end
 isempty(errs) || (updates=empty(updates))
 code=_finish(opts,_correction_report(updates,written,changed,errs,comment;notes,author=get(opts,"author",nothing),before,
  help=isempty(errs) || !isnothing(json) ? Tuple{String,String}[] : _template_help("rett-arrangement.yml")),errs)
 if code==0
  x=updates[1][2]; n=length(updates)
  t="$(_one_line(x["title"])) ($(_short_day(x))$(n>1 ? " og $(n-1) senere" : ""))"
  _write_outputs(opts,"Rettelse: $t","Rettelse: $t"); foreach(println,written)
 end
 code
end
_report(problems)=(for (f,m) in problems; println(stderr,"$f: $m"); end; isempty(problems) || println(stderr,"$(length(problems)) problem(s)"))
_warn(warnings)=foreach(((f,m),)->println(stderr,"Warning: $f: $m"),warnings)
"`tangokalender init-site DIR --slug=… --city=… --site-url=… --repo-url=…`: see `init_site`."
function _init_site_cli(args)
 opts=Dict{String,String}(); pos=String[]
 for a in args
  m=match(r"^--(slug|city|site-url|repo-url|name|version)=(.+)$",a)
  isnothing(m) ? (startswith(a,"--") ? (println(stderr,"unknown option $a"); return 2) : push!(pos,a)) : (opts[m[1]]=m[2])
 end
 missing_=[k for k in ("slug","city","site-url","repo-url") if !haskey(opts,k)]
 (length(pos)!=1 || !isempty(missing_)) && (println(stderr,"usage: tangokalender init-site DIR --slug=S --city=C --site-url=URL --repo-url=URL [--name=N]",
  isempty(missing_) ? "" : "\nmissing: "*join(("--"*k for k in missing_),", ")); return 2)
 kw=(slug=opts["slug"],city=opts["city"],site_url=opts["site-url"],repo_url=opts["repo-url"])
 files=try init_site(pos[1];kw...,(Symbol(k)=>v for (k,v) in opts if k in ("name","version"))...)
 catch err; err isa ArgumentError || rethrow(); println(stderr,err.msg); return 2 end
 foreach(println,files); 0
end
"""
    main(args) -> exit code

Command-line entry point (`julia -m TangoKalender ...` or the installed `tangokalender` app).
Returns 0 on success, 1 on validation errors, 2 on usage errors.
"""
function (@main)(args)
 args=String.(args)
 !isempty(args) && args[1]=="edit" && return edit_main(args[2:end])
 !isempty(args) && args[1]=="repeat" && return repeat_main(args[2:end])
 !isempty(args) && args[1]=="init-site" && return _init_site_cli(args[2:end])
 any(in(("-h","--help")),args) && (print(USAGE); return 0)
 i=findfirst(startswith("--site="),args); file=isnothing(i) ? "" : popat!(args,i)[8:end]
 site=try _cli_site(file) catch err
  err isa ArgumentError || rethrow(); println(stderr,err.msg); return 2
 end
 _with_site(()->_main(args),site)
end
function _main(args)
 cmd=!isempty(args) && args[1] in ("build","site","validate","from-issue","geocode","templates") ? popfirst!(args) : "build"
 pos=filter(!startswith("--"),args); opts=Dict{String,String}(); novalidate=false; retry=false; venues=VENUES_FILE
 for a in filter(startswith("--"),args)
  k,v=occursin('=',a) ? split(a[3:end],'=';limit=2) : (a[3:end],"")
  if cmd in ("build","site") && k=="no-validate" && isempty(v); novalidate=true
  elseif cmd in ("build","site") && k in ("title","subtitle"); opts[k]=v
  elseif cmd in ("build","site") && k=="submit-url"; opts["submit_url"]=v
  elseif cmd in ("build","site") && k=="correct-url"; opts["correct_url"]=v
  elseif cmd=="from-issue" && k in ("root","issue-url","report","today","outputs","author") && !isempty(v); opts[k]=v
  elseif cmd in ("build","site","geocode","validate") && k=="venues" && !isempty(v); venues=v
  elseif cmd=="geocode" && k=="retry" && isempty(v); retry=true
  else println(stderr,"unknown option $a\n"); print(stderr,USAGE); return 2 end
 end
 maxpos=cmd in ("validate","from-issue","geocode","templates") ? 1 : 2
 length(pos)>maxpos && (println(stderr,"too many arguments\n"); print(stderr,USAGE); return 2)
 if cmd=="from-issue"
  isempty(pos) && (println(stderr,"from-issue needs an issue body file\n"); print(stderr,USAGE); return 2)
  return _from_issue(pos[1],opts)
 end
 if cmd=="templates"
  files=write_templates(get(pos,1,".")); foreach(println,files); return 0
 end
 input=get(pos,1,"events")
 if cmd=="geocode"
  v=load_venues(venues); added,failed=geocode!(v,load_events(input);retry)
  isempty(added) || save_venues(v,venues)
  for a in added; x=v[_addrkey(a)]; println("$(rpad(x["precision"],6)) $a", isnothing(x["lat"]) ? "" : "  ($(x["lat"]), $(x["lon"]))", x["source"]=="kartverket" ? "  [Kartverket]" : ""); end
  foreach(f->println(stderr,"failed: $f"),failed)
  println("$(length(added)) new, $(length(failed)) failed → $venues"); return 0   # never fail the caller (e.g. intake) on a network problem
 end
 problems=[validate_event_tree(input);validate_venues(venues)]
 _warn(series_start_warnings(input))
 if cmd=="validate"
  _report(problems); isempty(problems) && println("OK: $input"); return isempty(problems) ? 0 : 1
 end
 if !isempty(problems)
  _report(problems); novalidate || return 1
 end
 if cmd=="site"
  dir=get(pos,2,"_site"); files=write_site(dir,load_events(input);venues=load_venues(venues),(Symbol(k)=>v for (k,v) in opts)...)
  println("Wrote $(length(files)) files to $dir"); return 0
 end
 output=get(pos,2,joinpath("public","index.html"))
 _with_venues(load_venues(venues)) do; render_events_file(input,output;from=Dates.today(),(Symbol(k)=>v for (k,v) in opts)...); end; println("Wrote $output")
 0
end
