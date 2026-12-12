# Put form.wasm and julia.mjs into the page template: julia wasm/page.jl (build.jl runs it after compiling)
using Base64
let dir=@__DIR__
 host=replace(read(joinpath(dir,"julia.mjs"),String),r"^export "m=>"")
 html=replace(read(joinpath(dir,"page.template.html"),String),"/*__HOST__*/"=>host,"__WASM_BASE64__"=>base64encode(read(joinpath(dir,"form.wasm"))))
 mkpath(joinpath(dir,"demo")); write(joinpath(dir,"demo","index.html"),html)
 println("demo/index.html: $(round(Int,ncodeunits(html)/1024)) KB")
end
