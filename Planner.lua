local G=GumHero
local function compare(x,op,v)
  if not x then return false end
  if op=="<" then return x<v elseif op==">" then return x>v elseif op=="==" then return x==v elseif op==">=" then return x>=v else return x<=v end
end
local function passes(s,line)
  local id=line.id
  if line.off or not s.known[id] or s.blocked[id] or (s.cd[id] or 0)>0 then return false end
  if (s.costs[id] or G.costs[id])>s.energy or (G.finish[id] and s.cp==0) then return false end
  if (id=="ambush" or id=="backstab") and not s.dagger then return false end
  if (id=="ambush" or id=="garrote") and not s.stealth then return false end
  if (id=="riposte" or id=="surprise_attack") and not s.ready[id] then return false end
  for _,c in ipairs(line.conditions) do
    local k=c[1]
    if k=="cd" then
      if (s.cd[c[2]] or 0)<=0 then return false end
    elseif k=="aura" then
      local v=s.auras[c[2]]
      if not v then s.incomplete=true return false end
      if not compare(math.floor(v*1000+0.5),c[3],c[4]) then return false end
    elseif k~="always" and k~="react" then
      local v=s[k]
      if not v then s.incomplete=true return false end
      if k=="left" then v=math.floor(v*1000+0.5) end
      if not compare(v,c[2],c[3]) then return false end
    end
  end
  return true
end
function G.pick(s,lines)
  if not s.energy or not s.cp or s.gcd>0 then return nil end
  for _,line in ipairs(lines) do if passes(s,line) then return line end end
end
local function clone(t)
  local r={}
  for k,v in pairs(t) do r[k]=v end
  return r
end
local function advance(s,dt)
  s.gcd=math.max(0,s.gcd-dt)
  s.tick=s.tick-dt
  if s.tick<=0 then s.energy=math.min(s.cap,s.energy+20) s.tick=s.tick+s.interval end
  if s.left then
    if s.hp and s.left>0 then s.hp=s.hp*math.max(0,1-dt/s.left) end
    s.left=math.max(0,s.left-dt)
  end
  for id,v in pairs(s.auras) do s.auras[id]=math.max(0,v-dt) end
  for id,v in pairs(s.cd) do s.cd[id]=math.max(0,v-dt) end
end
function G.forecast(input,r)
  if not input.energy or not input.cp then return {},true end
  local s=clone(input)
  s.auras=clone(input.auras) s.cd=clone(input.cd) s.ready=clone(input.ready)
  local override=false
  for _,l in ipairs(r.lines) do if l.tt and not l.off then override=true end end
  local notes,t,casts={},0,0
  local function note(id,delay)
    table.insert(notes,{id=id,at=t+delay})
  end
  local function tea()
    if r.tea and s.tea and s.energy<r.threshold then
      note("thistle_tea",0) s.tea=false s.energy=math.min(s.cap,s.energy+100)
    end
  end
  while casts<3 and t<6 and (not s.left or s.left>0) do
    if not override then tea() end
    local l=G.pick(s,r.lines)
    if l then
      local id=l.id
      if l.cb and s.cold then note("cold_blood",0) s.cold=false end
      note(id,0)
      local cp=s.cp
      s.energy=s.energy-(s.costs[id] or G.costs[id])
      if G.finish[id] then s.cp=0 else s.cp=math.min(5,s.cp+G.gain[id]) end
      if id=="slice_and_dice" then s.auras.slice_and_dice=(6+3*cp)*(1+0.15*(s.ibt or 0))
      elseif id=="envenom" then s.auras.envenom_buff=8+4*cp
      elseif id=="rupture" then
        s.auras.rupture=6+2*cp+2*(s.tfb or 0)
        if (s.tfb or 0)>0 then s.auras.taste_for_blood_buff=s.auras.rupture end
      elseif id=="expose_armor" then s.auras.expose_armor_debuff=30
      elseif id=="adrenaline_rush" then s.interval=s.interval/2 s.tick=math.min(s.tick,s.interval)
      elseif id=="preparation" then s.cd={} s.cold=s.known.cold_blood end
      s.cd[id]=G.cd[id]
      s.ready[id]=nil
      s.stealth=false s.gcd=1
      if l.tt then tea() end
      casts=casts+1
    end
    local dt=math.min(s.gcd>0 and s.gcd or 0.1,math.max(0.01,s.tick))
    advance(s,dt) t=t+dt
  end
  return notes,s.incomplete
end
