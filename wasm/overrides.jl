# Experimental, build-time only: a replacement for what WasmCodegen doesn't take yet, evaluated into TangoKalender in
# the build process (never in the package): ScopedValues (`Core.current_scope`), which carry the language and the
# site. (The regular expressions that used to be replaced here are gone from the package: src/scan.jl.)
@eval TangoKalender begin
 const WASM_LANG=Ref("nb")
 _lang()=WASM_LANG[]
 const WASM_CITY=Ref("")
 site_city()=WASM_CITY[]
 function _t(key,args...)
  t=_T[key]; l=_lang(); s=l=="en" ? t.en : l=="es" ? t.es : t.nb
  occursin("{city}",s) && (s=replace(s,"{city}"=>site_city()))
  occursin("{CITY}",s) && (s=replace(s,"{CITY}"=>uppercase(site_city())))
  for (i,a) in enumerate(args); s=replace(s,"{$i}"=>string(a)); end
  s
 end
end
