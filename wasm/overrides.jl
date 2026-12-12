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
# `check` (eventstruct.jl) and `_move_stamp` (repeat.jl) without regular expressions. `check` is the package's own
# source text with its five patterns swapped for the hand-written tests below, so its rules and messages can't drift.
@eval TangoKalender begin
 _idchar(c::UInt8)=0x61<=c<=0x7a || 0x30<=c<=0x39
 _rx_id(s0)=(s=String(s0); n=ncodeunits(s); n>0 && _idchar(codeunit(s,1)) && all(i->_idchar(codeunit(s,i)) || codeunit(s,i)==UInt8('-'),1:n))
 _rx_day(s0)=(s=String(s0); ncodeunits(s)==10 && _digs(s,1,4) && _at(s,5,'-') && _digs(s,6,2) && _at(s,8,'-') && _digs(s,9,2))
 function _rx_stamp(s0)
  s=String(s0); n=ncodeunits(s); n==10 && return _rx_day(s)
  n>=20 && _rx_day(String(SubString(s,1,10))) && _at(s,11,'T') && _digs(s,12,2) && _at(s,14,':') && _digs(s,15,2) && _at(s,17,':') && _digs(s,18,2) &&
   (z=_zone(s,20); z>0 && 19+z==n)
 end
 _rx_http(s0)=(s=String(s0); startswith(s,"http://") || startswith(s,"https://"))
 _rx_yt(s0)=(s=String(s0); ncodeunits(s)==11 && all(i->(c=codeunit(s,i); 0x41<=c<=0x5a || 0x61<=c<=0x7a || 0x30<=c<=0x39 || c==UInt8('_') || c==UInt8('-')),1:11))
 function _move_stamp(s::String, d::Date)
  (ncodeunits(s)>=19 && _rx_day(String(SubString(s,1,10))) && _at(s,11,'T') && _digs(s,12,2) && _at(s,14,':') && _digs(s,15,2) && _at(s,17,':') && _digs(s,18,2)) || return _ymd_str(d)
  "$(_ymd_str(d))T$(SubString(s,12,19))$(_oslo_offset(d,_num(s,12,2)))"
 end
end
let src=read(joinpath(pkgdir(TangoKalender),"src","eventstruct.jl"),String)
 a=findfirst("function check(e::Event)",src); b=findnext("\n p\nend",src,first(a)); body=src[first(a):last(b)]
 swaps=["occursin(_ID,"=>"_rx_id(","occursin(_STAMP,"=>"_rx_stamp(","occursin(_DAY,"=>"_rx_day(","occursin(r\"^https?://\","=>"_rx_http(",
        "occursin(r\"^[A-Za-z0-9_-]{11}\$\","=>"_rx_yt("]
 for s in swaps; occursin(first(s),body) || error("check has changed: no $(first(s))"); end
 body=replace(body,swaps...); occursin("r\"",body) && error("check has a pattern that is not replaced")
 Core.eval(TangoKalender,Meta.parse(body))
end
