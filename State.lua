local G=GumHero
local function read(fn,a,b,c)
  if not fn then return nil end
  local ok,x,y,z,w,v,u,l
  if c~=nil then ok,x,y,z,w,v,u,l=pcall(fn,a,b,c)
  elseif b~=nil then ok,x,y,z,w,v,u,l=pcall(fn,a,b)
  elseif a~=nil then ok,x,y,z,w,v,u,l=pcall(fn,a)
  else ok,x,y,z,w,v,u,l=pcall(fn) end
  if ok then return x,y,z,w,v,u,l end
end
G.read=read
local tip=CreateFrame("GameTooltip","GumHeroScanner",UIParent,"GameTooltipTemplate")
local function scan(method,unit,index)
  if not method then return nil end
  tip:SetOwner(UIParent,"ANCHOR_NONE")
  tip:ClearLines()
  pcall(method,tip,unit,index)
  local name=GumHeroScannerTextLeft1:GetText()
  tip:Hide()
  return name
end
local auraNames={["Slice and Dice"]="slice_and_dice",["Envenom"]="envenom_buff",["Taste for Blood"]="taste_for_blood_buff",
  ["Rupture"]="rupture",["Expose Armor"]="expose_armor_debuff"}
G.names.cold_blood="Cold Blood"
G.names.thistle_tea="Thistle Tea"
G.book={} G.ranks={} G.icons={} G.keys={}
function G.scanBook()
  G.book={} G.ranks={} G.icons={} G.keys={}
  for i=1,500 do
    local name=read(GetSpellName,i,BOOKTYPE_SPELL)
    if not name then break end
    for id,n in pairs(G.names) do
      if name==n then G.book[id]=i G.icons[id]=read(GetSpellTexture,i,BOOKTYPE_SPELL) end
    end
  end
  G.bookCost={}
  if tip.SetSpell then
    for id,index in pairs(G.book) do
      tip:SetOwner(UIParent,"ANCHOR_NONE")
      tip:ClearLines()
      pcall(tip.SetSpell,tip,index,BOOKTYPE_SPELL)
      local _,_,amount=string.find(GumHeroScannerTextLeft2 and GumHeroScannerTextLeft2:GetText() or "","^(%d+) Energy")
      if amount and G.costs[id] then G.bookCost[id]=tonumber(amount) end
      tip:Hide()
    end
  end
  for tab=1,3 do
    for i=1,(read(GetNumTalents,tab) or 0) do
      local _,_,row,col,rank=read(GetTalentInfo,tab,i)
      if row and col then
        local id=G.talents[tab.."-"..row.."-"..col]
        if id then G.ranks[id]=rank or 0 end
      end
    end
  end
  local page=read(GetActionBarPage) or 1
  G.actions={}
  for i=1,120 do
    local texture=read(GetActionTexture,i)
    if texture then
      local b=math.mod(i-1,12)+1
      local bar=math.floor((i-1)/12)+1
      local prefix=({[3]="MULTIACTIONBAR3BUTTON",[4]="MULTIACTIONBAR4BUTTON",[5]="MULTIACTIONBAR2BUTTON",[6]="MULTIACTIONBAR1BUTTON"})[bar]
      if bar==page then prefix="ACTIONBUTTON" end
      local key=prefix and read(GetBindingKey,prefix..b)
      for id,icon in pairs(G.icons) do
        if icon==texture and not read(GetActionText,i) then
          G.actions[id]=i
          if key then G.keys[id]=key end
        end
      end
    end
  end
  local link=read(GetInventoryItemLink,"player",16)
  local _,_,number=string.find(link or "","item:(%d+)")
  local _,_,_,_,_,six,seven=read(GetItemInfo,tonumber(number))
  local sub=(seven=='Dagger' or seven=='Daggers') and seven or six
  G.dagger=sub=="Daggers" or sub=="Dagger"
  G.teaBag=nil
  for bag=0,4 do
    for slot=1,(read(GetContainerNumSlots,bag) or 0) do
      if string.find(read(GetContainerItemLink,bag,slot) or "","item:7676:") then
        G.teaBag={bag,slot} G.icons.thistle_tea=read(GetContainerItemInfo,bag,slot)
      end
    end
  end
end
function G.best()
  local best,score,reason
  for i,p in ipairs(G.presets) do
    local r=G.parse(p.code)
    local fit=0
    local allowed=true
    for id,rank in pairs(p.talents) do fit=fit+math.min(rank,G.ranks[id] or 0) end
    for _,line in ipairs(r.lines) do
      if not G.book[line.id] or (line.id=="backstab" and not G.dagger) then allowed=false end
      if line.id=="backstab" and G.dagger then fit=fit+2 end
      if line.id=="rupture" and not GumHeroDB.bleed then allowed=false end
      if line.id=="expose_armor" and not GumHeroDB.expose then allowed=false end
    end
    if allowed and (not score or fit>score) then
      score=fit best=i reason=fit.." match points, "..(G.dagger and "dagger" or "non-dagger")
    end
  end
  return best,reason
end

local function remain(now,start,dur)
  if type(start)~="number" or type(dur)~="number" then return nil end
  return math.max(0,start+dur-now)
end
local function auras(s)
  local t=s.now
  local own=UnitBuff and tip.SetUnitBuff
  local other=UnitDebuff and tip.SetUnitDebuff
  if own then s.auras.slice_and_dice=0 s.auras.envenom_buff=0 s.auras.taste_for_blood_buff=0 end
  if G.bleedUntil and t>=G.bleedUntil then G.bleedUntil=nil end
  if other then s.auras.rupture=0 s.auras.expose_armor_debuff=0 end
  for pass=1,2 do
    local player=pass==1
    local unit=player and "player" or "target"
    for i=1,48 do
      local query,method=UnitDebuff,other
      if player then query,method=UnitBuff,own end
      local texture,_,third,fourth=read(query,unit,i)
      if not texture then break end
      if player and (string.find(string.lower(tostring(texture)),"ability_stealth",1,true)
        or third==1784 or third==1785 or third==1786 or third==1787) then s.stealth=true end
      local name=scan(method,unit,i)
      if player and name=="Stealth" then s.stealth=true end
      if not name or name=="" then
        -- A texture without a readable tooltip cannot prove the aura is absent.
        if player then
          s.auras.slice_and_dice=nil s.auras.envenom_buff=nil s.auras.taste_for_blood_buff=nil
        else
          s.auras.rupture=nil s.auras.expose_armor_debuff=nil
        end
      end
      local id=auraNames[name] or (not player and fourth==11275 and "rupture")
      if id then
        local left=nil
        if player and GetPlayerBuff then
          for j=0,47 do
            local slot=read(GetPlayerBuff,j,"HELPFUL")
            if not slot or slot<0 then break end
            if read(GetPlayerBuffTexture,slot)==texture then left=read(GetPlayerBuffTimeLeft,slot) break end
          end
        end
        if left and left>0 then s.source[id]="observed"
        elseif not player and id=="rupture" and (read(GetNumPartyMembers) or 0)+(read(GetNumRaidMembers) or 0)>0 and not G.bleedUntil then
          s.source[id]="unknown owner" left=nil
        else
          local d=({rupture=6+2*G.lastCP+2*s.tfb,expose_armor_debuff=30,envenom_buff=8+4*G.lastCP,
            slice_and_dice=(6+3*G.lastCP)*(1+0.15*s.ibt),taste_for_blood_buff=6+2*G.lastCP+2*s.tfb})[id]
          if not G.ends[id] then G.ends[id]=t+d end
          left=math.max(0,(id=="rupture" and G.bleedUntil or G.ends[id])-t)
          s.source[id]="estimated"
        end
        s.auras[id]=left
      end
    end
  end
  for id,v in pairs(s.auras) do
    if v==0 then G.ends[id]=nil s.source[id]="absent" end
  end
end
G.ends={} G.lastCP=1
local prior, tickAt,interval
function G.snapshot(now)
  local s={now=now,energy=read(UnitMana,"player"),cap=read(UnitManaMax,"player") or 100,cp=read(GetComboPoints),
    known=G.book,dagger=G.dagger,stealth=read(IsStealthed),ready={},blocked={},cd={},costs={},gcd=0,auras={},source={},
    ibt=G.ranks.improved_blade_tactics or 0,tfb=G.ranks.taste_for_blood or 0}
  if s.energy and prior and prior.energy and s.energy-prior.energy==20 then
    local dt=tickAt and now-tickAt
    if dt and dt>=0.25 and dt<=2.15 then interval=dt end
    tickAt=now
  end
  if prior and prior.cp and prior.cp>0 then
    G.lastCP=prior.cp
    if s.cp and s.cp<prior.cp then
      for id in pairs(G.auras) do
        if prior.auras[id]==0 then G.ends[id]=nil end
      end
    end
  end
  local _,agi=read(UnitStat,"player",2)
  local base=math.max(0.25,2-0.0006*(G.ranks.blade_rush or 0)*(agi or 0))
  s.interval=interval or base
  s.tick=tickAt and s.interval-math.mod(now-tickAt,s.interval) or s.interval
  s.source.tick="estimated"
  for id,cost in pairs(G.bookCost or {}) do s.costs[id]=cost end
  if not s.costs.hemorrhage then s.costs.hemorrhage=40-(({[1]=2,[2]=5})[G.ranks.bloody_mess] or 0) end
  for id,index in pairs(G.book) do
    local start,dur=read(GetSpellCooldown,index,BOOKTYPE_SPELL)
    local left=remain(now,start,dur)
    if left and dur<=1.5 then s.gcd=math.max(s.gcd,left)
    elseif left then s.cd[id]=left end
    if G.actions[id] then
      local usable,low=read(IsUsableAction,G.actions[id])
      if usable==1 or usable==true then s.ready[id]=true
      elseif not low then s.blocked[id]=true end
    end
  end
  s.cold=G.book.cold_blood and (s.cd.cold_blood or 0)==0
  if G.teaBag then
    local start,dur=read(GetContainerItemCooldown,G.teaBag[1],G.teaBag[2])
    s.tea=remain(now,start,dur)==0
  end
  auras(s)
  if G.health then G.health(s) end
  prior=s
  return s
end
function G.changedTarget()
  prior=nil G.ends.rupture=nil G.ends.expose_armor_debuff=nil G.bleedUntil=nil G.lastCP=1
  if G.resetTarget then G.resetTarget() end
end
