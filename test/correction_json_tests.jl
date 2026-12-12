# Corrections from the form on the site: `{"correct": id, "scope": …, "event": …}` through the JSON issue form.
@testset "corrections as JSON (the form on the site)" begin
 T=Date(2026,10,1); TK=TangoKalender
 # a stored event as the form sends it back: local times, without the bot's fields
 sub(e)=(x=JSON.parse(JSON.json(e)); foreach(k->k=="video" || delete!(x,k),TK.BOT_FIELDS); delete!(x,"\$schema"); x["start"]=first(x["start"],16);
  isnothing(get(x,"end",nothing)) || (x["end"]=first(x["end"],min(16,length(x["end"])))); x)
 mktempdir() do d
  root=joinpath(d,"events"); cp(TREE,root)
  stored(id)=JSON.parsefile(only(f for f in TK.event_files(root) if JSON.parsefile(f)["id"]==id))
  e=stored("esa-2026-10-13"); corr(x;id=e["id"],kw...)=Dict{String,Any}("correct"=>id,"event"=>x,(string(k)=>v for (k,v) in kw)...)
  @test isnothing(TK.json_correction(JSON.json(sub(e)))) && isnothing(TK.json_correction("[]")) && isnothing(TK.json_correction("no json"))   # a new event, not a correction
  @test TK.json_correction("```json\n"*JSON.json(corr(sub(e)))*"\n```")["correct"]==e["id"]
  # no stored event comes back as a change
  same=[TK.apply_json_correction(corr(sub(o);id=o["id"]),root;today=T)[2] for o in JSON.parsefile.(TK.event_files(root)) if Date(first(o["start"],10))>=T]
  @test length(same)>20 && all(==(["Ingen endringer: arrangementet er likt det som er lagret."]),same)
  # one date: the changed fields, with the bot's own fields kept
  x=sub(e); x["dj"]="TDJ Ana"; x["price_nok"]=175; x["status"]="scheduled"; x["music_style"]=["alternative"]; notes=String[]   # the stored one is cancelled
  u,errs,ch=TK.apply_json_correction(corr(x),root;today=T,notes)
  @test isempty(errs) && length(u)==1 && Set(first.(ch))==Set(["Status","DJ","Pris (kr)","Musikk"]) && any(occursin("TDJ",n) for n in notes)
  n=u[1][2]; @test n["dj"]=="Ana" && n["price_nok"]==175 && n["status"]=="scheduled" && n["music_style"]==["alternative"] && n["last_verified"]==string(T)
  @test all(n[k]==e[k] for k in ("id","series","source","source_url","first_seen","published_date","video","title","start","end","venue"))
  x=sub(e); x["music_style"]=String[]; x["dj"]=nothing; n=TK.apply_json_correction(corr(x),root;today=T)[1][1][2]
  @test isempty(n["music_style"])==true && isnothing(n["dj"])
  # the video: set, changed and removed
  x=sub(e); x["video"]=Dict("platform"=>"youtube","id"=>"dQw4w9WgXcQ"); u,errs,ch=TK.apply_json_correction(corr(x),root;today=T)
  @test isempty(errs) && u[1][2]["video"]==x["video"] && first.(ch)==["Video"]
  x["video"]=Dict("platform"=>"youtube","id"=>"nope"); @test any(m->occursin("YouTube eller Vimeo",m),TK.apply_json_correction(corr(x),root;today=T)[2])
  # only the changed fields (what the form sends): the rest is the stored event; `null` removes
  for o in JSON.parsefile.(TK.event_files(root)); Date(first(o["start"],10))>=T || continue
   u,errs,ch=TK.apply_json_correction(Dict{String,Any}("correct"=>o["id"],"changes"=>Dict{String,Any}("organizer"=>"Ny Arrangør")),root;today=T)
   @test isempty(errs) && first.(ch)==["Arrangør"] && all(u[1][2][k]==o[k] for k in keys(o) if !(k in ("organizer","last_verified")))
  end
  u,errs,ch=TK.apply_json_correction(Dict{String,Any}("correct"=>e["id"],"changes"=>Dict{String,Any}("dj"=>nothing,"id"=>"x","end"=>nothing)),root;today=T)
  @test isempty(errs) && isnothing(u[1][2]["dj"]) && isnothing(u[1][2]["end"]) && u[1][2]["id"]==e["id"]
  @test any(m->occursin("«changes» eller «event»",m),TK.apply_json_correction(Dict{String,Any}("correct"=>e["id"]),root;today=T)[2])
  # the town of the venue (not in the issue form): changed by the form on the site, the rest of the venue kept
  x=sub(e); x["venue"]["city"]="Oppegård"; u,errs,ch=TK.apply_json_correction(corr(x),root;today=T)
  @test isempty(errs) && u[1][2]["venue"]==merge(e["venue"],Dict("city"=>"Oppegård")) && ch==[("By",e["venue"]["city"],"Oppegård")]
  # this and later dates of the series: later dates get the change and keep what is their own
  x=sub(e); x["venue"]["name"]="Nytt Sted"
  u,errs,_=TK.apply_json_correction(corr(x;scope="series"),root;today=T)
  later=[o for o in JSON.parsefile.(TK.event_files(root)) if get(o,"series",nothing)==e["series"] && o["start"]>=e["start"]]
  @test isempty(errs) && length(u)==length(later)>1 && all(y["venue"]["name"]=="Nytt Sted" for (_,y) in u) && Set(y["start"] for (_,y) in u)==Set(o["start"] for o in later)
  x["start"]="2026-10-14T19:00"; x["end"]=nothing
  @test any(occursin("én dato om gangen",m) for m in TK.apply_json_correction(corr(x;scope="series"),root;today=T)[2])
  u,errs,ch=TK.apply_json_correction(corr(x;scope="one"),root;today=T); @test isempty(errs) && first(u[1][2]["start"],10)=="2026-10-14" && u[1][2]["id"]==e["id"]
  # refused: unknown id, no event, bad scope, no consent, capitals in what was changed (but not in what was stored)
  bad(c;kw...)=TK.apply_json_correction(c,root;today=T,kw...)[2]
  @test any(occursin("Fant ikke",m) for m in bad(corr(sub(e);id="nope-2026-10-13")))
  @test any(occursin("«event» mangler",m) for m in bad(Dict("correct"=>e["id"]))) && any(occursin("«scope»",m) for m in bad(corr(sub(e);scope="all")))
  x=sub(e); x["dj"]="Ana"; @test any(occursin("Samtykke",m) for m in bad(corr(x);consent=false))
  x=sub(e); x["organizer"]="TaNgo KluBBen"; @test !isempty(bad(corr(x)))
  # through the command line: the JSON issue form with a correction in it gives the correction report and one changed file
  x=sub(e); x["dj"]="Ana"; issue=joinpath(d,"issue.md"); rep=joinpath(d,"report.md"); out=joinpath(d,"out.txt")
  write(issue,"### JSON\n\n```json\n$(JSON.json(corr(x;comment="Ny DJ denne kvelden")))\n```\n\n### Samtykke\n\n- [X] Personer som er nevnt har godtatt.\n")
  @test redirect_stdout(()->TangoKalender.main(["from-issue",issue,"--root=$root","--report=$rep","--today=$T","--author=ola","--outputs=$out"]),devnull)==0
  r=read(rep,String); @test occursin("Rettelsen ble lest uten feil",r) && occursin("| DJ |",r) && occursin("Ny DJ denne kvelden",r) && occursin("[ola]",r) && occursin("<ins>",r)
  @test occursin("pr_title=Rettelse: ",read(out,String)) && stored(e["id"])["dj"]=="Ana"
  write(issue,"### JSON\n\n$(JSON.json(corr(x)))\n\n### Samtykke\n\n- [ ] Personer som er nevnt har godtatt.\n")   # no consent: nothing written
  @test redirect_stdout(()->redirect_stderr(()->TangoKalender.main(["from-issue",issue,"--root=$root","--report=$rep","--today=$T"]),devnull),devnull)==1
 end
end
