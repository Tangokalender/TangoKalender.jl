# Reading text by hand, without `Regex`. Everything the event form reaches (check, set_field, repeat, the card) is
# written on these, so that it compiles to WebAssembly as well as with `juliac --trim`: `Regex` is PCRE2, a C library
# that a Wasm module doesn't have. test/regex_reference.jl keeps the old regular expressions, and the testset «without
# regular expressions» compares the two. Patterns here are ASCII where the data is (dates, times, ids, URLs).
_isdig(b::UInt8)=0x30<=b<=0x39
_isdig(c::Char)='0'<=c<='9'
"Are there `n` ASCII digits at byte `i` of `s`?"
function _digs(s::String, i::Int, n::Int)
 ncodeunits(s)>=i+n-1 || return false
 for k in i:i+n-1; _isdig(codeunit(s,k)) || return false; end
 true
end
"The number written with the `n` digits at byte `i` (check with `_digs` first)."
_num(s::String, i::Int, n::Int)=(v=0; for k in i:i+n-1; v=10v+Int(codeunit(s,k)-0x30); end; v)
"Is byte `i` of `s` the ASCII character `c`?"
_at(s::String, i::Int, c::Char)=ncodeunits(s)>=i && codeunit(s,i)==UInt8(c)
"`YYYY-MM-DD` at byte `i`?"
_day_at(s::String, i::Int)=_digs(s,i,4) && _at(s,i+4,'-') && _digs(s,i+5,2) && _at(s,i+7,'-') && _digs(s,i+8,2)
"`HH:MM` at byte `i`?"
_hm_at(s::String, i::Int)=_digs(s,i,2) && _at(s,i+2,':') && _digs(s,i+3,2)
"Length in bytes of a zone at byte `i` («Z», «+02:00»), 0 if there is none."
_zone(s::String, i::Int)=_at(s,i,'Z') ? 1 : (_at(s,i,'+') || _at(s,i,'-')) && _hm_at(s,i+1) ? 6 : 0
_idbyte(b::UInt8)=0x61<=b<=0x7a || _isdig(b)
"An id or series: lower-case letters, digits and dashes, not starting with a dash."
function _is_id(s0::AbstractString)
 s=String(s0); n=ncodeunits(s); (n>0 && _idbyte(codeunit(s,1))) || return false
 for i in 2:n; b=codeunit(s,i); _idbyte(b) || b==UInt8('-') || return false; end
 true
end
"`YYYY-MM-DD`, nothing more (the date itself is checked by `_ymd`)."
_is_day(s0::AbstractString)=(s=String(s0); ncodeunits(s)==10 && _day_at(s,1))
"`YYYY-MM-DD` or `YYYY-MM-DDTHH:MM:SS` with `Z` or an offset."
function _is_stamp(s0::AbstractString)
 s=String(s0); n=ncodeunits(s); n==10 && return _day_at(s,1)
 _day_at(s,1) && _at(s,11,'T') && _hm_at(s,12) && _at(s,17,':') && _digs(s,18,2) && (z=_zone(s,20); z>0 && 19+z==n)
end
"Does `s` start with `http://` or `https://` (lower case, as the schema asks)?"
_is_http(s::AbstractString)=startswith(s,"http://") || startswith(s,"https://")
_ytbyte(b::UInt8)=0x41<=b<=0x5a || 0x61<=b<=0x7a || _isdig(b) || b==UInt8('_') || b==UInt8('-')
"Eleven characters of a YouTube id at byte `i`?"
function _yt_at(s::String, i::Int)
 ncodeunits(s)>=i+10 || return false
 for k in i:i+10; _ytbyte(codeunit(s,k)) || return false; end
 true
end
"A YouTube id: exactly eleven letters, digits, `_` or `-`."
_is_youtube_id(s0::AbstractString)=(s=String(s0); ncodeunits(s)==11 && _yt_at(s,1))
"A character of a word as `\\b` and `\\w` see it: a letter, a digit or `_`."
_wordchar(c::Char)=isletter(c) || isnumeric(c) || c=='_'
"""
    _map_words(f, s) -> String

`s` with every word (a run of letters) replaced by `f(word)`; everything between the words is kept.
"""
function _map_words(f::F, s::AbstractString) where {F}
 io=IOBuffer(); w=IOBuffer(); inword=false
 for c in s
  if isletter(c); print(w,c); inword=true
  else
   inword && (print(io,f(String(take!(w)))); inword=false)
   print(io,c)
  end
 end
 inword && print(io,f(String(take!(w))))
 String(take!(io))
end
"The words (runs of letters) of `s`."
function _words(s::AbstractString)
 out=String[]; w=IOBuffer(); inword=false
 for c in s
  if isletter(c); print(w,c); inword=true
  elseif inword; push!(out,String(take!(w))); inword=false end
 end
 inword && push!(out,String(take!(w)))
 out
end
"`s` with every run of characters that `keep` refuses replaced by one `sep`."
function _squeeze(keep::F, s::AbstractString, sep::Char) where {F}
 io=IOBuffer(); gap=false
 for c in s
  if keep(c); gap && print(io,sep); gap=false; print(io,c)
  else gap=true end
 end
 gap && print(io,sep)
 String(take!(io))
end
"The runs of ASCII digits in `s`."
function _digit_runs(s::AbstractString)
 out=String[]; w=IOBuffer(); on=false
 for c in s
  if _isdig(c); print(w,c); on=true
  elseif on; push!(out,String(take!(w))); on=false end
 end
 on && push!(out,String(take!(w)))
 out
end
"""
    _clock(s) -> (h, m) or nothing

A clock time as people type it, not yet checked for range: «20:30», «20.30», «2030», «930» (9:30), «20» (whole
hours), with or without «kl»/«kl.» in front (any case) and spaces around. One or two digits for the hour, and two
for the minutes when there are any. Seconds as spreadsheets write them («19:00:00») are accepted and dropped.
"""
function _clock(s0::AbstractString)
 cs=collect(strip(s0)); i=1; n=length(cs)
 if n>=2 && lowercase(cs[1])=='k' && lowercase(cs[2])=='l'
  i=3; i<=n && cs[i]=='.' && (i+=1)
  while i<=n && isspace(cs[i]); i+=1; end
 end
 a=i; while i<=n && _isdig(cs[i]); i+=1; end
 d=i-a; h=0; m=0
 val(lo,hi)=(v=0; for k in lo:hi; v=10v+Int(cs[k]-'0'); end; v)
 if i>n   # digits only: H, HH, HMM, HHMM
  d in 1:2 ? (h=val(a,i-1)) : d in 3:4 ? (h=val(a,i-3); m=val(i-2,i-1)) : return nothing
 else     # H:MM, HH:MM, HH.MM
  # … and HH:MM:SS, a time cell copied from a spreadsheet: the seconds (00–59) are dropped
  n-i==5 && cs[i]==':' && cs[i+3]==':' && _isdig(cs[i+4]) && _isdig(cs[i+5]) && cs[i+4]<'6' && (n-=3)
  (d in 1:2 && (cs[i]==':' || cs[i]=='.') && i+2==n && _isdig(cs[i+1]) && _isdig(cs[i+2])) || return nothing
  h=val(a,i-1); m=val(i+1,i+2)
 end
 (h,m)
end
"`s` without its whitespace."
_spaceless(s::AbstractString)=filter(!isspace,s)
"`s` without one of the ASCII `suffixes` at its end (the first that fits; `fold`: whatever its case)."
function _chop_suffix(s::AbstractString, suffixes; fold::Bool=false)
 t=fold ? lowercase(s) : s
 for x in suffixes
  endswith(t,x) && length(t)==length(s) && return String(chop(s;tail=length(x)))
 end
 String(s)
end
"""
    _video_id(url) -> (platform, id) or nothing

The video a YouTube (watch, embed, shorts, live, youtu.be, youtube-nocookie) or Vimeo link points to.
"""
function _video_id(s0::AbstractString)
 s=String(s0)
 for i in eachindex(s)
  id=_youtube_at(s,i); isnothing(id) || return ("youtube",id)
 end
 for i in eachindex(s)
  startswith(SubString(s,i),"vimeo.com/") || continue
  j=i+10; a=startswith(SubString(s,j),"video/") ? j+6 : j
  for b in (a,j)   # «video/» is optional; without digits after it, it isn't taken
   e=b; while e<=ncodeunits(s) && _isdig(codeunit(s,e)); e+=1; end
   e>b && return ("vimeo",s[b:e-1])
  end
 end
 nothing
end
function _youtube_at(s::String, i::Int)
 r=SubString(s,i); n=ncodeunits(s)
 j=startswith(r,"youtu.be/") ? i+9 : startswith(r,"youtube.com/") ? i+12 : startswith(r,"youtube-nocookie.com/") ? i+21 : 0
 j==0 && return nothing
 if j==i+9; return _yt_at(s,j) ? s[j:j+10] : nothing; end
 r=SubString(s,j)
 for p in ("embed/","shorts/","live/")
  startswith(r,p) && return _yt_at(s,j+length(p)) ? s[j+length(p):j+length(p)+10] : nothing
 end
 startswith(r,"watch?") || return nothing
 q=j+6; e=q   # the query: up to a «#» or a space; the last «&v=» in it wins, then a «v=» right at its start
 while e<=n && (c=s[e]; c!='#' && !isspace(c)); e=nextind(s,e); end
 k=e-1
 while k>=q
  isvalid(s,k) && s[k]=='&' && _at(s,k+1,'v') && _at(s,k+2,'=') && _yt_at(s,k+3) && return s[k+3:k+13]
  k-=1
 end
 _at(s,q,'v') && _at(s,q+1,'=') && _yt_at(s,q+2) ? s[q+2:q+12] : nothing
end
# Accents and case, without utf8proc's normalisation (a C call that a Wasm module doesn't have). The tables are made
# with it once, when the package is compiled, for the Latin letters with marks (U+0080–U+024F, U+1E00–U+1EFF), so
# `_unaccent` gives what `Unicode.normalize(s; stripmark=true[, casefold=true])` gives for text in those letters.
function _fold_table(casefold::Bool)
 d=Dict{Char,String}()
 for r in (0x0080:0x024f,0x1e00:0x1eff), u in r
  c=Char(u); t=Base.Unicode.normalize(string(c);stripmark=true,casefold)
  t==string(c) || (d[c]=t)
 end
 d
end
const _STRIPMARK=_fold_table(false)
const _CASEFOLD=_fold_table(true)
"""
    _unaccent(s; casefold=false) -> String

`s` without diacritical marks («é» → «e», «å» → «a»; «ø» and «æ» have none), and with `casefold` also in lower case
(«ß» → «ss»).
"""
function _unaccent(s::AbstractString; casefold::Bool=false)
 io=IOBuffer(); table=casefold ? _CASEFOLD : _STRIPMARK
 for c in s
  if c<'\u80'; print(io,casefold ? lowercase(c) : c)
  elseif '̀'<=c<='ͯ'   # a combining mark
  else t=get(table,c,nothing); isnothing(t) ? print(io,casefold ? lowercase(c) : c) : print(io,t) end
 end
 String(take!(io))
end
"`w` in lower case with a capital first letter."
function _capitalized(w::AbstractString)
 io=IOBuffer(); first_=true
 for c in lowercase(w); print(io,first_ ? uppercase(c) : c); first_=false; end
 String(take!(io))
end
