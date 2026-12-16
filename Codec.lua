local G = GumHero
G.auras = {slice_and_dice=true, envenom_buff=true, taste_for_blood_buff=true, rupture=true, expose_armor_debuff=true}
local cds = {preparation=true, mark_for_death=true, shadow_of_death=true}
local ops = {["<"]=true,[">"]=true,["=="]=true,["<="]=true,[">="]=true}
local function split(s,sep)
  local a, pos = {},1
  while true do
    local i=string.find(s,sep,pos,true)
    if not i then table.insert(a,string.sub(s,pos)) return a end
    table.insert(a,string.sub(s,pos,i-1))
    pos=i+1
  end
end
G.split=split
local function number(v,cap,integer)
  if not v or not (string.find(v,"^%d+$") or string.find(v,"^%d+%.%d+$")) then return nil end
  local n=tonumber(v)
  if n and n<=cap and (not integer or math.floor(n)==n) then return n end
end
local function check(text)
  local a=split(text,":")
  local k=a[1]
  if text=="always" or text=="react" then return a end
  if k=="cd" and table.getn(a)==2 and cds[a[2]] then return a end
  local cap=({cp=5,energy=200,hp=100,left=600000,aura=30000})[k]
  local j=3
  if k=="aura" then
    if not G.auras[a[2]] then return nil end
    j=4
  end
  if not cap or table.getn(a)~=j or not ops[a[j-1]] then return nil end
  if k=="cp" and (a[2]=="<" or a[2]==">") then return nil end
  a[j]=number(a[j],cap,k~="energy" and k~="hp")
  if a[j] then return a end
end
function G.parse(code)
  if type(code)~="string" or string.len(code)>8000 or string.sub(code,1,8)~="GUMROT1!" then return nil,"Expected a Gum Hero code, up to 8000 characters." end
  local a=split(string.sub(code,9),";")
  local n=table.getn(a)
  if n<5 or n>68 then return nil,"Use 1 to 64 lines." end
  local encoded=string.gsub(a[1],"%%%x%x","")
  if string.find(encoded,"[^%w_.~%-]") then return nil,"Bad name encoding." end
  local name=string.gsub(a[1],"%%(%x%x)",function(h) return string.char(tonumber(h,16)) end)
  local tea,threshold,hint=number(a[2],1,true),number(a[3],100),number(a[4],600000,true)
  if not string.find(name,"%S") or string.find(name,"[%c|]") or string.len(name)>96 or not tea or not threshold or not hint then return nil,"Invalid rotation header." end
  local r={name=name,tea=tea==1,threshold=threshold,hint=hint/1000,lines={},code=code}
  local active=0
  for i=5,n do
    local fields=split(a[i],",")
    local bits=number(fields[2],7,true)
    if not bits or not G.costs[fields[1]] or table.getn(fields)>18 then return nil,"Invalid ability or flags on line "..(i-4) end
    local line={id=fields[1],off=bits>=4,cb=math.mod(math.floor(bits/2),2)==1,tt=math.mod(bits,2)==1,conditions={}}
    for j=3,table.getn(fields) do
      local c=check(fields[j])
      if not c then return nil,"Invalid condition on line "..(i-4) end
      table.insert(line.conditions,c)
    end
    if not line.off then active=active+1 end
    table.insert(r.lines,line)
  end
  if active==0 then return nil,"Enable a line first." end
  return r
end
function G.encodeName(text)
  return (string.gsub(text,"[^%w_.~%-]",function(c) return string.format("%%%02X",string.byte(c)) end))
end
