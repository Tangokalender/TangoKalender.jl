# Compare the regex-free replacements of overrides.jl with the package's own functions: julia --project=wasm wasm/cmp.jl
using TangoKalender, Dates
const TK=TangoKalender
es=getindex.(TK.find_events(String[];root=joinpath(@__DIR__,"..","test","fixtures","site","events"),from=nothing),2)
bad=TK.Event(id="A b",title="",types=["x","x"],start="2026-13-01",link="x",flyer_url="ftp://a",video=TK.Video(id="abc"),price_nok=-1,series="Æ",
 end_="2026-10-01T19:00",first_seen="1.2.2026",lang="es")
stamps=[[e.start for e in es];["2026-10-01T19:00:00Z","2026-10-01T19:00:00+2:00","2026-10-01T19:00:00+02:00x","2026-10-1","","2026-10-01T19:00"]]
run()=(checks=[TK.check(e) for e in [es;bad]],moved=[TK._move_stamp(s,Date(2027,3,28)) for s in stamps],ymd=[TK._ymd(s) for s in stamps],
 dt=[TK._parse_dt(s) for s in stamps],host=[TK._host(something(e.link,"")) for e in es],
 stamp=[TK.check(TK.Event(id="a",title="t",types=["milonga"],start=s)) for s in stamps])
a=run(); include("overrides.jl"); b=Base.invokelatest(run)
for k in keys(a); println(rpad(k,7),length(a[k])," values, equal: ",a[k]==b[k]); end
println(length(es)," events; the bad event has ",length(a.checks[end])," problems")
