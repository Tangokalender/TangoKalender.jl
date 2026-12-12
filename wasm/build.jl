# Build the demo page: julia --project=wasm wasm/build.jl → wasm/form.wasm and wasm/demo/index.html (one file, opens
# from disk: the module and WasmCodegen's JavaScript host are inside it)
using WasmCodegen, Base64
include("form.jl")
t=@elapsed c=Base.invokelatest() do
 WasmCodegen.with_trim_patches() do _,_
  WasmCodegen.compile([WasmCodegen.Entry(f,at) for (f,at) in ENTRIES])
 end
end
dir=@__DIR__; write(joinpath(dir,"form.wasm"),c.bytes); cp(WasmCodegen.JS_HOST,joinpath(dir,"julia.mjs");force=true)
println("form.wasm: $(length(c.bytes)) bytes, $(length(c.cgm.funcs)) functions, $(round(t,digits=1)) s")
include("page.jl")
