# The form path reads text by hand (src/scan.jl). Here each function is compared with its old regular-expression
# version (test/regex_reference.jl) on the test site's events, on typical input and on many small corruptions of it.
# SCAN_ROUNDS (default 150) sets how many corruptions each seed gets.
using Random
include("regex_reference.jl")
"`seeds` plus `rounds` copies of each with one to three characters replaced, removed or inserted from `alphabet`."
function corruptions(rng, seeds, alphabet, rounds)
 out=String[String(s) for s in seeds]; abc=collect(alphabet)
 for s in seeds, _ in 1:rounds
  cs=collect(String(s))
  for _ in 1:rand(rng,1:3)
   op=rand(rng,1:3); i=isempty(cs) ? 0 : rand(rng,1:length(cs))
   op==1 && i>0 ? (cs[i]=rand(rng,abc)) : op==2 && i>0 ? deleteat!(cs,i) : insert!(cs,rand(rng,1:length(cs)+1),rand(rng,abc))
  end
  push!(out,String(cs))
 end
 unique!(out)
end
"What `f(x)` gives, or the type of error it throws."
outcome(f,x)=try f(x) catch err; typeof(err) end
"The inputs on which `new` and `old` differ (the first few, for the failure message)."
differing(new,old,inputs)=first([(x,outcome(new,x),outcome(old,x)) for x in inputs if !isequal(outcome(new,x),outcome(old,x))],5)
@testset "without regular expressions" begin
 TK=TangoKalender; R=RegexRef; rng=Random.Xoshiro(20261212); rounds=parse(Int,get(ENV,"SCAN_ROUNDS","150"))
 es=[x[2] for x in TK.find_events(String[];root=TREE,from=nothing)]
 same(new,old,seeds,alphabet)=@test isempty(differing(new,old,corruptions(rng,seeds,alphabet,rounds)))
 texts(f)=unique!(String[f(e) for e in es if !isnothing(f(e))])
 # stamps, dates and ids (a final line break is left out: `$` allowed one, the new code doesn't, see below)
 stamps=[texts(e->e.start);texts(e->e.end_);"2026-10-01T19:00:00Z";"2026-10-01T19:00";"2026-03-29T02:30:00+02:00";"2026-10-01";"2026-02-30";"0000-01-01T24:00:00+01:00"]
 abc="0123456789-T:+Z. x"
 same(TK._ymd,R._ymd,stamps,abc); same(TK._parse_dt,R._parse_dt,stamps,abc); same(TK._hm_of,R._hm_of,stamps,abc)
 same(s->TK._move_stamp(s,Date(2027,3,28)),s->R._move_stamp(s,Date(2027,3,28)),stamps,abc)
 ev(k,v)=TK.set_path(TK.Event(id="a",title="t",types=["milonga"],start="2026-10-01"),[k],JSON.json(v))
 for k in ("start","end","crawl_timestamp","first_seen"); same(s->TK.check(ev(k,s)),s->R.check(ev(k,s)),stamps,abc); end
 ids=[texts(e->e.id);texts(e->e.series);"a";"-a";"a--b";"milonga-2026-10-01";"x2026-10-01";"-2026-10-01"]
 same(s->TK.check(ev("id",s)),s->R.check(ev("id",s)),ids,"abz019-_A æ")
 same(s->TK._repeat_series(ev("id",s)),s->R._repeat_series(ev("id",s)),ids,"abz019-_A æ")
 @test all(e->TK.check(e)==R.check(e),es)
 bad=TK.Event(id="A b",title="",types=["x","x"],start="2026-13-01",link="x",flyer_url="ftp://a",video=TK.Video(id="abc"),price_nok=-1,series="Æ",
  end_="2026-10-01T19:00",first_seen="1.2.2026",lang="es")
 @test TK.check(bad)==R.check(bad) && length(TK.check(bad))==14
 # what people type: dates, times, numbers
 dates=["2026-10-01","2026-1-2","1.2.2026","01/02/2026","31.12.2026"," 2026-10-01 ","29.02.2027","2026-10-1","1-2-2026","2026.10.01","1.2/2026"]
 same(TK._date,R._date,dates,"0123456789-./ x")
 # rules changed on purpose since the rewrite (Oslo #244): seconds from a spreadsheet's time cell are dropped, and
 # «Gratis»/«Free» is price 0. The reference gets the same rules laid over it here.
 nosec(s)=replace(s,r"^(\s*(?:kl\.?\s*)?[0-9]{1,2}:[0-9]{2}):[0-5][0-9](\s*)$"i=>s"\1\2")
 rtime(s;kw...)=R._time(nosec(s);kw...); rhm(s;kw...)=R._form_hm(nosec(s);kw...)
 function rprice(s)
  t=Base.Unicode.normalize(String(s);stripmark=true,casefold=true)
  !occursin(r"[0-9]",t) && strip(replace(t,r"[^\p{L}]+"=>" ")) in TK.FREE_PHRASES ? (0,false) : R._parse_price(s)
 end
 times=["19:00:00","9:30:00","kl. 20:30:15","24:00:00","20:30:60","20.30.00","20.30","2030","930","20","kl. 20:30","kl 9","KL.20","Kl.  7.05","24:00","0:00","9:5","12345","kl","20:3","klokka 20"," 20 "]
 tabc="0123456789:. klKL"
 same(TK._time,rtime,times,tabc); same(s->TK._time(s;allow24=true),s->rtime(s;allow24=true),times,tabc)
 same(TK._form_hm,rhm,times,tabc); same(s->TK._form_hm(s;allow24=true),s->rhm(s;allow24=true),times,tabc)
 prices=["150","150 kr","150kr","150,-","1 500","150 NOK","Betal det du kan","betal det du kan, forslag 100","Pay what you can (suggested 100 kr)","a la gorra",
  "donasjon ca 50","frivillig bidrag 100 200","gratis","Gratis!","Fri inngang","free entry","gratis 0","billig","100kr forslag","TBA","t.b.a.","kommer senere","?","ukjent","100 pwyc","pwyc_100","Á la gorra, sugerido 2000"]
 pabc="0123456789 ,.-_krnokKRabetgis!?()éÉßñÅşČ\u0301"
 same(TK._parse_int,R._parse_int,prices,pabc); same(TK._parse_price,rprice,prices,pabc); same(TK._price_unknown,R._price_unknown,prices,pabc)
 # capitals, the DJ prefix
 titles=[texts(e->e.title);texts(e->e.organizer);texts(e->e.dj);"NOCHE LOCA!";"ThIS iS WhAtImeAN";"TaNgo MiLonga";"DE LA MILONGA Y EL TANGO";"TangoAkutten med DJ ESA";"KTW 2027";
  "ÅPEN ØVING PÅ LØKKA";"Milonga";"MILONGA";"ana DE la rosa";"O'Connor-SMITH jr."]
 cabc="abcxyzABCXYZæøåÆØÅéÉßñşČǅ .,!?-'0123"
 for kind in (:title,:name)
  same(s->TK._caps_problem("Tittel",s;kind),s->R._caps_problem("Tittel",s;kind),titles,cabc)
  same(s->TK._caps_normalize("Tittel",s;kind),s->R._caps_normalize("Tittel",s;kind),titles,cabc)
 end
 same(TK._word_case,R._word_case,titles,cabc); same(TK._slug,R._slug,titles,cabc)
 descs=[texts(e->e.description);"SE INSTAGRAM FOR MER INFO OM KVELDEN! VI SEES.";"Se https://www.instagram.com/LOCATANGO og @LOCA_TANGO, #TANGOOSLO.";
  "KOM OG DANS!\nTA MED VENNER. hilsen OSS";"første. andre!  tredje?fjerde\n  femte .sjette";"HTTP://X.NO ER IKKE EN LENKE, MEN https:// ER DET HELLER IKKE @ # @."]
 dabc=cabc*"\n@#:/_"
 same(s->TK._caps_problem("Beskrivelse",s;kind=:text),s->R._caps_problem("Beskrivelse",s;kind=:text),descs,dabc)
 same(s->TK._caps_normalize("Beskrivelse",s;kind=:text),s->R._caps_normalize("Beskrivelse",s;kind=:text),descs,dabc)
 same(TK._sentence_case,R._sentence_case,descs,dabc)
 djs=["TDJ Ana","Tdj: Ana","DJ-Ana","T.DJ - Ana","t dj Ana","DJ","Djordje","DJs Ana","Ana og DJ Bo","DJ –  Ana García","dj.","DJ: : Ana","  tdj\tAna ","T. DJ Ana","TDJ_Ana","DJ9"]
 same(TK._strip_dj_prefix,R._strip_dj_prefix,djs,"tTdDjJ .:-–_aAn9\t")
 # links and videos
 links=[texts(e->e.link);texts(e->e.flyer_url);"aftenposten.no";"www.x.no/milonga?a=1#b";"x";"x.n";"http://";"https://www.";"HTTPS://WWW.Example.org/a";"https://www.example.org";
  "www.tango-oslo.no";"tangø.no/å b";"a..no";"x.no/ a"]
 labc="abcxyzWw./:?#- øHTPShtps1"
 same(TK._host,R._host,links,labc); same(s->TK._fix_link("Lenke",s),s->R._fix_link("Lenke",s),links,labc)
 for k in ("link","flyer_url"); same(s->TK.check(ev(k,s)),s->R.check(ev(k,s)),links,labc); end
 videos=["https://www.youtube.com/watch?v=dQw4w9WgXcQ","https://youtu.be/dQw4w9WgXcQ?t=3","https://www.youtube.com/watch?list=x&v=dQw4w9WgXcQ&v=aaaaaaaaaaa","https://www.youtube-nocookie.com/embed/dQw4w9WgXcQ",
  "https://youtube.com/shorts/dQw4w9WgXcQ","https://youtube.com/live/dQw4w9WgXcQ","https://vimeo.com/123456","https://player.vimeo.com/video/123456","https://vimeo.com/video/x vimeo.com/9",
  "https://www.youtube.com/watch?a=1#&v=dQw4w9WgXcQ","youtube.com/watch?v=short youtu.be/dQw4w9WgXcQ","https://example.org/x"]
 same(TK._video_from_url,R._video_from_url,videos,"abQw49_-/?&=#.: vVxy")
 same(s->TK.check(TK.Event(id="a",title="t",types=["milonga"],start="2026-10-01",video=TK.Video(id=s))),
      s->R.check(TK.Event(id="a",title="t",types=["milonga"],start="2026-10-01",video=TK.Video(id=s))),["dQw4w9WgXcQ","abc","dQw4w9WgXc!"],"aQ9_-! ")
 # the command line: --every, --on, key:text
 same(TK.parse_every,R.parse_every,["week","weeks","2weeks","2-weeks","weekly","biweekly","month","3months","monthly","0weeks","-week","2--weeks","weekss","2 weeks"],"0123456789-wekmonths ")
 same(TK._ordinal,R._ordinal,["1","2nd","3rd","4th","5","6th","first","fifth","1th","1stt",""],"123456stndrh fi")
 same(TK.SearchTerm,R.search_term,["org:Tango","type:milonga","løkka","dj:","Org:x","\$schema:x","x:y:z",":x","start:2026-10"],"abcxyz:_\$ Å")
 # every field of the form can be set, read back and emptied (typed setters: a new field needs one in eventform.jl)
 sample=Dict(:date=>"2026-11-14",:time=>"2030",:end=>"01:00",:int=>"100 kr",:price=>"150,-",:url=>"https://example.org/x",:video=>"https://youtu.be/dQw4w9WgXcQ",:list=>"Ana, Bo")
 e0=TK.set_field(TK.set_field(TK.new_event(;today=Date(2026,10,1)),TK._field("date"),"2026-11-14"),TK._field("start_time"),"20:00")
 for f in TK.form_fields()
  v=f.kind in (:choice,:multi) ? f.choices[end][2] : get(sample,f.kind,"Tekst her")
  e1=TK.set_field(e0,f,v); @test e1 isa TK.Event && (f.kind in (:choice,:multi) ? f.choices[end][1] in TK.field_values(e1,f) : !isempty(TK.field_text(e1,f)))
  f.key in ("date","title") || f.kind in (:choice,:multi) || @test isempty(TK.field_text(TK.set_field(e1,f,""),f))
 end
 @test TK.set_field(e0,TK._field("link"),"aftenposten.no/side").link=="https://aftenposten.no/side"   # as in the forms
 # field names and messages: Norwegian without a language scope (the robot, TangoTUI), the page's language in one
 @test all(f->TK.field_label(f)==f.label,TK.form_fields())
 msg(l,k,v)=TK._with_lang(()->try TK.set_field(e0,TK._field(k),v); "" catch err; err.msg end,l)
 @test msg("nb","date","31.02.2027")=="«Dato»: «31.02.2027» er ikke en dato (ÅÅÅÅ-MM-DD)." && msg("en","date","31.02.2027")=="«Date»: «31.02.2027» is not a date (YYYY-MM-DD)."
 @test msg("es","start_time","8 pm")=="«Hora de inicio»: «8 pm» no es una hora (HH:MM)." && msg("en","price_nok","cheap")=="«Price»: «cheap» is not a whole number. If entry is by contribution, choose «Pay what you can»."
 @test msg("en","title","TaNgo MiLonga")=="«Title» mixes capitals and small letters in an unusual way («TaNgo», «MiLonga»). Write, for example, «Tango Milonga» – short words like ESA are fine."
 @test startswith(msg("es","description","SE INSTAGRAM FOR MER INFO OM kVELDEN!"),"«Descripción» tiene demasiadas mayúsculas.")
 # on purpose stricter than `$` in the old patterns, which let a line break through at the end
 @test !isempty(TK.check(ev("id","milonga\n"))) && !isempty(TK.check(ev("first_seen","2026-10-01\n"))) && !isempty(TK.check(ev("start","2026-10-01\n")))
end
