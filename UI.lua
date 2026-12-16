local G=GumHero
-- Full build only (GumHero-full.toc.txt): key labels and the falling-notes strip. The shared look is in Style.lua.
local WHITE,QUESTION,GOLD=G.WHITE,G.QUESTION,G.GOLD

-- Key labels: "SHIFT-2" -> "S2", "BUTTON4" -> "M4", "NUMPAD1" -> "N1". Unbound lanes use a short ability name.
local SHORT={sinister_strike="SS",eviscerate="Evis",slice_and_dice="SnD",rupture="Rup",backstab="BS",hemorrhage="Hemo",
  garrote="Garr",ghostly_strike="GS",expose_armor="EA",cold_blood="CB",thistle_tea="Tea",ambush="Amb",adrenaline_rush="AR",
  riposte="Rip",preparation="Prep",envenom="Env",surprise_attack="SA",noxious_assault="NA",mark_for_death="MfD",shadow_of_death="SoD"}
function G.shortKey(key)
  if type(key)~="string" or key=="" then return nil end
  local k=string.upper(key)
  local mods=""
  local changed=true
  while changed do
    changed=false
    for _,m in ipairs({{"^SHIFT%-","S"},{"^CTRL%-","C"},{"^ALT%-","A"}}) do
      local s,n=string.gsub(k,m[1],"")
      if n>0 then mods=mods..m[2] k=s changed=true end
    end
  end
  k=(string.gsub(k,"^BUTTON(%d+)$","M%1"))
  k=(string.gsub(k,"^MOUSEWHEELUP$","MWU"))
  k=(string.gsub(k,"^MOUSEWHEELDOWN$","MWD"))
  k=(string.gsub(k,"^NUMPAD","N"))
  k=(string.gsub(k,"^SPACE$","Spc"))
  local out=mods..k
  if string.len(out)>5 then out=string.sub(out,1,5) end
  return out
end
function G.shortName(id)
  return SHORT[id] or string.sub(G.names[id] or id,1,4)
end

-- The strip ---------------------------------------------------------------------------------------------------------------
-- Transparent: a gold hit line, faint lane guides fading upwards, each lane's icon dim at the hit line with its key below,
-- notes falling onto the line. The next press is larger and bright with a gold ring when due; forecasts are dim.
local bar=CreateFrame("Frame","GumHeroStrip",UIParent)
G.bar=bar
bar:SetWidth(120) bar:SetHeight(175) bar:SetMovable(true) bar:SetClampedToScreen(true)
bar:SetFrameStrata("HIGH")
bar:RegisterForDrag("LeftButton")
bar:SetScript("OnDragStart",function() bar:StartMoving() end)
bar:SetScript("OnDragStop",function()
  bar:StopMovingOrSizing()
  local point,_,anchor,x,y=bar:GetPoint()
  GumHeroDB.pos={point,anchor,x,y}
end)
local hit=bar:CreateTexture(nil,"ARTWORK")
hit:SetTexture(GOLD[1],GOLD[2],GOLD[3],1) hit:SetHeight(2)
local grip=G.label(bar,"Drag to move","GameFontHighlightSmall")
grip:SetPoint("BOTTOM",bar,"TOP",0,16) grip:Hide()
local tag=G.label(bar,"","GameFontNormalSmall",{1,0.55,0.3})
tag:SetPoint("BOTTOMLEFT",bar,"TOPLEFT",0,2)
local clock=G.label(bar,"","GameFontNormalSmall",{1,0.95,0.5})
clock:SetPoint("BOTTOMRIGHT",bar,"TOPRIGHT",0,2) clock:SetJustifyH("RIGHT")
local keyFace=STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local geo={lane=46,icon=36,front=41,hit=44,top=26,fall=105,speed=45,height=175,x0=0}
local function geometry()
  local d=GumHeroDB
  geo.lane=d.width or 46
  geo.icon=math.max(20,geo.lane-10)
  geo.front=math.floor(geo.icon*1.15+0.5)
  geo.hit=math.floor((geo.front+8)/2)+20
  geo.top=math.floor(geo.front/2)+6
  geo.height=d.height or 175
  geo.fall=math.max(20,geo.height-geo.hit-geo.top)
  geo.speed=d.speed or 45
end
local function colX(k) return geo.x0+(k-0.5)*geo.lane end
local function center(tex,x,y,size)
  tex:SetWidth(size) tex:SetHeight(size)
  tex:ClearAllPoints() tex:SetPoint("CENTER",bar,"BOTTOMLEFT",x,y)
end
-- Lane guide: a white gradient from the hit line to nothing at the top; a solid faint line if the client has no gradients.
local gradient
local function shade(tex,a)
  if gradient~=false then
    tex:SetTexture(WHITE)
    local ok=tex.SetGradientAlpha and pcall(tex.SetGradientAlpha,tex,"VERTICAL",1,1,1,a,1,1,1,0)
    if ok then gradient=true return end
    gradient=false
  end
  tex:SetTexture(1,1,1,a*0.5)
end
local function paintGuide(c,active)
  if c.painted and c.active==active then return end
  c.painted=true c.active=active
  c.guide:SetWidth(active and 2 or 1)
  shade(c.guide,active and 0.6 or 0.3)
end
local cols={}
local function column(k)
  if cols[k] then return cols[k] end
  local c={}
  c.guide=bar:CreateTexture(nil,"BACKGROUND")
  c.ring=bar:CreateTexture(nil,"BACKGROUND") c.ring:SetTexture(WHITE)
  c.icon=bar:CreateTexture(nil,"ARTWORK") c.icon:SetTexCoord(0.08,0.92,0.08,0.92)
  c.key=bar:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
  c.key:SetTextColor(1,0.97,0.86)
  cols[k]=c
  return c
end
local notes={}
local function noteAt(i)
  if notes[i] then return notes[i] end
  local n={ring=bar:CreateTexture(nil,"ARTWORK"),icon=bar:CreateTexture(nil,"OVERLAY")}
  n.ring:SetTexture(WHITE)
  n.icon:SetTexCoord(0.08,0.92,0.08,0.92)
  notes[i]=n
  return n
end
local columnOf,count={},0
local function learned(id) return G.book[id] or (id=="thistle_tea" and G.teaBag) end
function G.layout()
  local d=GumHeroDB
  local p=d.pos or {"CENTER","CENTER",0,-100}
  bar:ClearAllPoints() bar:SetPoint(p[1],UIParent,p[2],p[3],p[4])
  bar:SetScale(d.scale or 1) bar:SetAlpha(d.alpha or 1)
  local movable=G.preview or d.unlocked
  bar:EnableMouse(movable or false)
  -- While previewing, the strip sits above the settings window so it can always be seen and dragged.
  bar:SetFrameStrata(G.preview and "FULLSCREEN_DIALOG" or "HIGH")
  if movable then grip:Show() else grip:Hide() end
  geometry()
  bar:SetHeight(geo.height)
  columnOf={} count=0
  local groups={}
  G.laneIds={}
  local seen={}
  local function add(id)
    if seen[id] then return end
    seen[id]=true
    table.insert(G.laneIds,id)
    if d.hidden[id] then return end
    local key=d.keys[id] or G.keys[id]
    local group=key or id
    if not groups[group] then
      count=count+1
      groups[group]=count
      local c=column(count)
      c.id=id
      c.label=d.keys[id] or G.shortKey(G.keys[id]) or G.shortName(id)
      c.learned=learned(id)
    end
    columnOf[id]=groups[group]
  end
  local active={}
  for _,l in ipairs(G.lines) do
    if not l.off then table.insert(active,l.id) if l.cb and G.book.cold_blood then table.insert(active,"cold_blood") end end
  end
  if G.rotation and G.rotation.tea then table.insert(active,"thistle_tea") end
  for _,id in ipairs(d.order or {}) do for _,a in ipairs(active) do if a==id then add(id) end end end
  for _,id in ipairs(active) do add(id) end
  local content=count*geo.lane
  local width=math.max(120,content)
  geo.x0=(width-content)/2
  bar:SetWidth(width)
  hit:ClearAllPoints()
  hit:SetPoint("BOTTOMLEFT",bar,"BOTTOMLEFT",0,geo.hit)
  hit:SetPoint("BOTTOMRIGHT",bar,"BOTTOMRIGHT",0,geo.hit)
  local keyTop=geo.hit-math.floor((geo.front+8)/2)-1
  local keySize=count>5 and 11 or 12
  for k,c in ipairs(cols) do
    if k<=count then
      local x=colX(k)
      c.guide:ClearAllPoints() c.guide:SetPoint("BOTTOM",bar,"BOTTOMLEFT",x,geo.hit)
      c.guide:SetHeight(geo.fall+geo.icon/2)
      c.painted=nil paintGuide(c,false) c.guide:Show()
      center(c.ring,x,geo.hit,geo.icon+4)
      c.ring:SetVertexColor(GOLD[1],GOLD[2],GOLD[3]) c.ring:SetAlpha(c.learned and 0.25 or 0.1) c.ring:Show()
      c.icon:SetTexture(G.icons[c.id] or QUESTION) c.icon:SetTexCoord(0.08,0.92,0.08,0.92)
      center(c.icon,x,geo.hit,geo.icon)
      c.icon:SetAlpha(c.learned and 0.35 or 0.15) c.icon:Show()
      if c.key.SetFont and c.keySize~=keySize then c.key:SetFont(keyFace,keySize,"OUTLINE") c.keySize=keySize end
      c.key:SetText(c.label)
      c.key:ClearAllPoints() c.key:SetPoint("TOP",bar,"BOTTOMLEFT",x,keyTop)
      c.key:SetAlpha(c.learned and 1 or 0.55)
      if d.hideLabels then c.key:Hide() else c.key:Show() end
    else
      c.guide:Hide() c.ring:Hide() c.icon:Hide() c.key:Hide()
    end
  end
end
local RING={cold_blood={0.45,0.62,0.95},thistle_tea={0.55,0.8,0.55}}
-- Smooth falling: the forecast is re-read every 0.12 s and its times move by a few hundredths each read (0.1 s planner
-- steps, energy tick estimate), which made notes hop up and down. Each note (ability + its nth occurrence) keeps the time
-- it showed last frame and falls at full speed; small corrections are eased in and can only slow a note, never lift it.
-- A correction over 0.5 s is a real change of plan and snaps.
local track,lastFrame={},nil
local function smoothed(key,raw,fdt)
  local tr=track[key]
  if not tr then tr={} track[key]=tr tr.rem=raw return raw end
  local expected=tr.rem-fdt
  local rem
  if math.abs(raw-expected)>0.5 then rem=raw
  else
    rem=expected+(raw-expected)*math.min(1,fdt*8)
    rem=math.min(rem,tr.rem-0.3*fdt)
  end
  rem=math.max(0,rem)
  tr.rem=rem tr.seen=true
  return rem
end
function G.draw(plan,elapsed,message,timer)
  local used,due=0,nil
  local lit={}
  local now=GetTime()
  if lastFrame and now-lastFrame>0.5 then track={} end -- strip was hidden: start fresh
  local fdt=lastFrame and math.min(0.1,math.max(0,now-lastFrame)) or 0
  lastFrame=now
  for _,tr in pairs(track) do tr.seen=nil end
  local nth={}
  for i,item in ipairs(plan) do
    local k=columnOf[item.id]
    nth[item.id]=(nth[item.id] or 0)+1
    local raw=math.max(0,item.at-elapsed)
    local t=smoothed(item.id..":"..nth[item.id],raw,fdt)
    local rise=t*geo.speed
    if k and rise<=geo.fall and used<24 then
      used=used+1
      local n=noteAt(used)
      local x,y=colX(k),geo.hit+rise
      local front=i==1
      local isDue=front and raw<=0.05
      local fade=1-0.6*rise/geo.fall
      local size=front and geo.front or geo.icon
      local alpha=front and 1 or 0.65*fade
      local ring=isDue and GOLD or RING[item.id] or GOLD
      center(n.ring,x,y,size+(isDue and 8 or 4))
      n.ring:SetVertexColor(ring[1],ring[2],ring[3]) n.ring:SetAlpha(isDue and 1 or (front and 0.85 or alpha*0.8))
      n.ring:Show()
      n.icon:SetTexture(G.icons[item.id] or QUESTION) n.icon:SetTexCoord(0.08,0.92,0.08,0.92)
      center(n.icon,x,y,size)
      n.icon:SetAlpha(alpha) n.icon:Show()
      lit[k]=true
      if isDue then due=k end
    end
  end
  for i=used+1,table.getn(notes) do notes[i].ring:Hide() notes[i].icon:Hide() end
  for key,tr in pairs(track) do if not tr.seen then track[key]=nil end end
  for k=1,count do
    local c=cols[k]
    paintGuide(c,lit[k] and true or false)
    c.icon:SetAlpha(due==k and 1 or (c.learned and 0.35 or 0.15))
  end
  tag:SetText(message or "")
  clock:SetText(timer or "")
  bar:Show()
end
bar:Hide()
