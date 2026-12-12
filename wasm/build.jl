# Build the form's module for the site: julia --project=wasm wasm/build.jl
# → assets/form/skjema.wasm (wasm/form.jl compiled with WasmCodegen.jl) and assets/form/julia.mjs (WasmCodegen's
# JavaScript host, MIT). Both are committed: `write_site` copies them to skjema/, and only legg-til.html loads them.
# Rerun and commit after changing the form path (src/scan.jl, eventform.jl, eventstruct.jl, repeat.jl, the card, `_T`)
# or wasm/form.jl; the «form module» test compares the committed module with the package when Node can run it.
using WasmCodegen
include("form.jl")
t=@elapsed c=Base.invokelatest() do
 WasmCodegen.with_trim_patches() do _,_
  WasmCodegen.compile([WasmCodegen.Entry(f,at) for (f,at) in ENTRIES])
 end
end
dir=joinpath(@__DIR__,"..","assets","form"); mkpath(dir)
write(joinpath(dir,"skjema.wasm"),c.bytes); cp(WasmCodegen.JS_HOST,joinpath(dir,"julia.mjs");force=true)
println("assets/form/skjema.wasm: $(length(c.bytes)) bytes, $(length(c.cgm.funcs)) functions, $(round(t,digits=1)) s")
