# Compile one small piece at a time, to see what each compiler takes and what it costs:
#   julia --project=wasm wasm/step.jl N [codegen|target]
using TangoKalender, Dates
import JSON
const TK=TangoKalender
const BACKEND=length(ARGS)>1 ? ARGS[2] : "codegen"
"--plain" in ARGS || include("overrides.jl")   # without: the package as it is
const OUT=UInt8[]
_out(s::String)=(resize!(OUT,ncodeunits(s)); copyto!(OUT,codeunits(s)); Int32(length(OUT)))
out_byte(i::Int32)::Int32=Int32(OUT[i])
const IN=UInt8[]
in_resize(n::Int32)::Int32=(resize!(IN,n); Int32(length(IN)))
in_set(i::Int32, b::Int32)::Int32=(IN[i]=b%UInt8; Int32(0))

# 1: date arithmetic only → the number of dates of «every 2 weeks»
dates_n(day::Int32,count::Int32)::Int32=(a=Date(2026,1,1)+Day(day); Int32(length(first(TK.recurrence_dates(TK.Recurrence(:week,2,0,0),a;from=a,count=Int(count))))))
# 2: text out: the last Fridays as a list
function dates_text(day::Int32,count::Int32)::Int32
 a=Date(2026,1,1)+Day(day); ds,_=TK.recurrence_dates(TK.Recurrence(:month,1,-1,5),a;from=a,count=Int(count))
 _out(join(String[TK._ymd_str(d) for d in ds],","))
end
# 3: regular expressions and JSON output: `check` on an event built in code
function check_n(price::Int32)::Int32
 e=TK.Event(id="a-b",title="Milonga",types=["milonga"],start="2026-10-01T19:00:00+02:00",price_nok=Int(price),link="x")
 _out(join(TK.check(e),"\n"))
end
# 4: the card (string table `_T`, the language and site ScopedValues, text width); no link: its host is read by a regex
function card_n(price::Int32)::Int32
 e=TK.Event(id="a-b",title="Milonga på Løkka",types=["class","milonga"],start="2026-10-01T19:00:00+02:00",end_="2026-10-02T00:30:00+02:00",
  price_nok=Int(price),venue=TK.Venue(name="Løkka Dans",address="Thorvald Meyers gate 1"),organizer="Løkka Tango",dj="Ana",description="Kom og dans.")
 _out(TK.ansi_text(TK.card_lines(e;width=72);color=false))
end
# 5: JSON in: parse an event from the request bytes, then draw its card
function check_json()::Int32
 e=try JSON.parse(String(copy(IN)),TK.Event) catch; return Int32(-1) end
 _out(TK.ansi_text(TK.card_lines(e;width=72);color=false))
end
# 6: a copy on another date, written as JSON text
function repeat_json(day::Int32)::Int32
 e=try JSON.parse(String(copy(IN)),TK.Event) catch; return Int32(-1) end
 _out(TK.event_text(TK.repeat_event(e,Date(2026,1,1)+Day(day);today=Date(2026,1,1)),TK.new_event_keys()))
end
# 7: the form model: the module keeps the event, the page sets one field at a time (the request bytes are the text) and
# reads back the card, the card against the event as it was (changes marked), the problems and the JSON to submit
const EV=Ref(TK.Event(id="milonga-pa-lokka-2026-10-01",title="Milonga på Løkka",types=["milonga"],start="2026-10-01T19:00:00+02:00",
 venue=TK.Venue(name="Løkka Dans",address="Thorvald Meyers gate 1"),organizer="Løkka Tango",price_nok=150))
const BEFORE=Ref(EV[])
function set_text(field::Int32)::Int32
 v=String(copy(IN)); e=EV[]
 EV[]=field==1 ? TK._put(e,Val(:title),v) : field==2 ? TK._put(e,Val(:dj),isempty(v) ? nothing : v) :
  field==3 ? TK._put(e,Val(:price_nok),tryparse(Int,v)) : field==4 ? TK._put(e,Val(:description),isempty(v) ? nothing : v) :
  field==5 ? TK._put(e,Val(:status),v) : e
 Int32(0)
end
_face(f::Symbol)=f===:tangokalender_new ? "ins" : f===:tangokalender_old ? "del" : f===:shadow ? "i" : f===:default ? "" : "b"
function _html(lines::Vector{Vector{TK.Seg}})
 io=IOBuffer()
 for l in lines
  for (t,f) in l
   x=replace(t,"&"=>"&amp;","<"=>"&lt;",">"=>"&gt;"); g=_face(f); isempty(g) ? print(io,x) : print(io,"<",g,">",x,"</",g,">")
  end
  print(io,'\n')
 end
 String(take!(io))
end
card()::Int32=_out(_html(TK.card_lines(EV[];width=72)))
diff()::Int32=_out(_html(TK.card_lines(EV[];before=BEFORE[],width=72)))
json()::Int32=_out(TK.event_text(EV[],TK.new_event_keys()))
set_lang(l::Int32)::Int32=(TK.WASM_LANG[]=l==1 ? "en" : l==2 ? "es" : "nb"; l)
const STEPS=Dict(7=>[(in_resize,(Int32,)),(in_set,(Int32,Int32)),(set_text,(Int32,)),(card,()),(diff,()),(json,()),(set_lang,(Int32,)),(out_byte,(Int32,))],
 1=>[(dates_n,(Int32,Int32))],2=>[(dates_text,(Int32,Int32)),(out_byte,(Int32,))],3=>[(check_n,(Int32,)),(out_byte,(Int32,))],
 4=>[(card_n,(Int32,)),(out_byte,(Int32,))],5=>[(in_resize,(Int32,)),(in_set,(Int32,Int32)),(check_json,()),(out_byte,(Int32,))],
 6=>[(in_resize,(Int32,)),(in_set,(Int32,Int32)),(repeat_json,(Int32,)),(out_byte,(Int32,))])
n=parse(Int,ARGS[1]); file=joinpath(@__DIR__,"step$n-$BACKEND.wasm")
if BACKEND=="codegen"
 @eval using WasmCodegen
 t=@elapsed c=Base.invokelatest() do
  WasmCodegen.with_trim_patches() do _,_
   WasmCodegen.compile([WasmCodegen.Entry(f,at) for (f,at) in STEPS[n]])
  end
 end
 write(file,c.bytes); cp(WasmCodegen.JS_HOST,joinpath(@__DIR__,"julia.mjs");force=true)
 println("$(basename(file)): $(length(c.bytes)) bytes, $(length(c.cgm.funcs)) functions, $(round(t,digits=1)) s")
else
 @eval using WasmTarget
 t=@elapsed bytes=Base.invokelatest() do
  WasmTarget.compile([WasmTarget.Entry(f,at) for (f,at) in STEPS[n]])
 end
 write(file,bytes)
 println("$(basename(file)): $(length(bytes)) bytes, $(round(t,digits=1)) s")
end
