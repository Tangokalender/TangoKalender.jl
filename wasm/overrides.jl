# Experimental, build-time only: replacements for the two things neither Wasm compiler takes yet, evaluated into
# TangoKalender in the build process (never in the package): ScopedValues (`Core.current_scope`) and regular
# expressions (PCRE2 is a C library). A real version would make these the package's own code (see wasm/README.md).
@eval TangoKalender begin
 const WASM_LANG=Ref("nb")
 _lang()=WASM_LANG[]
 site_city()="Oslo"
 function _t(key,args...)
  t=_T[key]; l=_lang(); s=l=="en" ? t.en : l=="es" ? t.es : t.nb
  occursin("{city}",s) && (s=replace(s,"{city}"=>site_city()))
  occursin("{CITY}",s) && (s=replace(s,"{CITY}"=>uppercase(site_city())))
  for (i,a) in enumerate(args); s=replace(s,"{$i}"=>string(a)); end
  s
 end
 # digits at fixed places, by hand
 _dig(s::String,i::Int)=(c=codeunit(s,i); 0x30<=c<=0x39)
 _num(s::String,i::Int,n::Int)=(v=0; for k in i:i+n-1; v=10v+Int(codeunit(s,k)-0x30); end; v)
 _digs(s::String,i::Int,n::Int)=ncodeunits(s)>=i+n-1 && all(k->_dig(s,k),i:i+n-1)
 _at(s::String,i::Int,c::Char)=ncodeunits(s)>=i && codeunit(s,i)==UInt8(c)
 function _ymd(s0::AbstractString)
  s=String(s0); (_digs(s,1,4) && _at(s,5,'-') && _digs(s,6,2) && _at(s,8,'-') && _digs(s,9,2)) || return nothing
  y=_num(s,1,4); mo=_num(s,6,2); d=_num(s,9,2)
  1<=mo<=12 && 1<=d<=daysinmonth(y,mo) ? Date(y,mo,d) : nothing
 end
 "Length of a zone at `i` («Z», «+02:00»), 0 if there is none."
 _zone(s::String,i::Int)=_at(s,i,'Z') ? 1 : (_at(s,i,'+') || _at(s,i,'-')) && _digs(s,i+1,2) && _at(s,i+3,':') && _digs(s,i+4,2) ? 6 : 0
 function _parse_dt(raw)
  s=String(raw); n=ncodeunits(s)
  (_digs(s,1,4) && _at(s,5,'-') && _digs(s,6,2) && _at(s,8,'-') && _digs(s,9,2)) || return nothing
  y=_num(s,1,4); mo=_num(s,6,2); d=_num(s,9,2); h=0; mi=0; se=0; i=11; timed=false
  if _at(s,i,'T')
   (_digs(s,i+1,2) && _at(s,i+3,':') && _digs(s,i+4,2)) || return nothing
   h=_num(s,i+1,2); mi=_num(s,i+4,2); i+=6; timed=true
   if _at(s,i,':'); _digs(s,i+1,2) || return nothing; se=_num(s,i+1,2); i+=3; end
  end
  i+=_zone(s,i); i==n+1 || return nothing
  (1<=mo<=12 && 1<=d<=daysinmonth(y,mo) && h<=23 && mi<=59 && se<=59) || return nothing
  (DateTime(y,mo,d,h,mi,se),timed)
 end
 function _host(u)
  s=String(u); l=lowercase(s); i=startswith(l,"https://") ? 9 : startswith(l,"http://") ? 8 : 0; i==0 && return s
  startswith(SubString(l,i),"www.") && (i+=4)
  j=i; while j<=ncodeunits(s) && !(codeunit(s,j) in (UInt8('/'),UInt8('?'),UInt8('#'))); j+=1; end
  j==i ? s : String(SubString(s,i,prevind(s,j)))
 end
end
