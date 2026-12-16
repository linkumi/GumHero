local G=GumHero
-- Full build (GumHero-full.toc.txt): the /gumhero window with Character export, Rotations (picker, line editor, code
-- exchange) and Live guide (strip settings, lanes, diagnostics), in the dark and gold look of Style.lua.
-- Shipped build (GumHero.toc, Exporter.lua loaded first so G.EXPORTER_MAIN is set): the same window becomes the hidden
-- guide window "GumHeroGuide", opened only by /gumhero guide: no Character tab, no diagnostics, own saved position.
local HIDDEN=G.EXPORTER_MAIN
local FRAME=HIDDEN and "GumHeroGuide" or "GumHeroOptions"
local WINDOW_KEY=HIDDEN and "guideWindow" or "window"
local W,PAD=560,18
local GOLD,MUTED,TEXT,GREEN,AMBER,RED=G.GOLD,G.MUTED,G.TEXT,G.GREEN,G.AMBER,G.RED
local panel=CreateFrame("Frame",FRAME,UIParent)
panel:SetWidth(W) panel:SetHeight(320)
panel:SetPoint("CENTER",UIParent,"CENTER",-260,60)
panel:SetFrameStrata("DIALOG") panel:SetMovable(true) panel:SetClampedToScreen(true) panel:EnableMouse(true)
if panel.SetToplevel then panel:SetToplevel(true) end
G.frameStyle(panel)
panel:RegisterForDrag("LeftButton")
panel:SetScript("OnDragStart",function() panel:StartMoving() end)
panel:SetScript("OnDragStop",function()
  panel:StopMovingOrSizing()
  local point,_,rel,x,y=panel:GetPoint()
  if point and GumHeroDB then GumHeroDB[WINDOW_KEY]={point,rel,x,y} end
end)
if UISpecialFrames then table.insert(UISpecialFrames,FRAME) end -- Escape closes it
local function page()
  local p=CreateFrame("Frame",nil,panel)
  p:SetAllPoints(panel)
  return p
end
local character,rotations,guide=page(),page(),page()
local parent=panel
local function place(w,x,y) w:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y) return w end
local function caption(x,y,msg,template,color)
  local t=G.label(parent,msg,template or "GameFontHighlightSmall",color)
  return place(t,x,y)
end
local function heading(x,y,msg) return caption(x,y,msg,"GameFontNormal",GOLD) end
local function button(x,y,w,msg,fn,h) return place(G.button(parent,msg,w,h,fn),x,y) end
local fieldsList={}
local function box(x,y,w,limit,h,font)
  local f=place(G.field(parent,w,h,limit,font),x,y)
  table.insert(fieldsList,f)
  return f
end
local function clearFocus() for _,f in ipairs(fieldsList) do f:ClearFocus() end end
local function check(x,y,msg,template,color) return place(G.check(parent,msg,template,color),x,y) end

-- Header and tabs
local _,sub=G.header(panel,"Gum Hero","ALPHA")
sub:SetWidth(W-64-PAD) sub:SetJustifyH("LEFT")
local status=G.label(panel,"","GameFontHighlightSmall",MUTED)
status:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",PAD,13)
status:SetWidth(W-2*PAD) status:SetJustifyH("LEFT")
local function notify(s,color)
  local c=color or MUTED
  status:SetText(s or "") status:SetTextColor(c[1],c[2],c[3])
end
local tabs,marks,switch={},{}
local function tab(i,msg)
  local b=G.button(panel,msg,92,22,function() switch(i) end)
  local mark=panel:CreateTexture(nil,"ARTWORK")
  mark:SetTexture(GOLD[1],GOLD[2],GOLD[3],1) mark:SetHeight(2)
  mark:SetPoint("TOPLEFT",b,"BOTTOMLEFT",4,-2) mark:SetPoint("TOPRIGHT",b,"BOTTOMRIGHT",-4,-2)
  tabs[i]=b marks[i]=mark
  return b
end
tab(3,"Live guide"):SetPoint("TOPRIGHT",panel,"TOPRIGHT",-38,-8)
tab(2,"Rotations"):SetPoint("TOPRIGHT",tabs[3],"TOPLEFT",-4,0)
tab(1,"Character"):SetPoint("TOPRIGHT",tabs[2],"TOPLEFT",-4,0)
if HIDDEN then tabs[1]:Hide() end

-- Character export
parent=character
heading(PAD,76,"Export to CombatGum")
caption(PAD,96,"Copy the selected link with Ctrl+C, then paste it into your browser.","GameFontHighlightSmall",TEXT)
caption(PAD,112,"Your race, equipment, enchants, coatings and talents travel in the link.","GameFontHighlightSmall",MUTED)
heading(PAD,136,"CombatGum link")
local url=box(PAD,154,W-2*PAD,12000,24)
caption(PAD,183,"Click > Ctrl+C > paste in browser","GameFontHighlightSmall",MUTED)
heading(PAD,204,"Character code for manual import")
local raw=box(PAD,222,W-2*PAD,8000,24)
local function highlight(field)
  field:SetFocus() field:HighlightText()
end
url:SetScript("OnMouseUp",function() highlight(url) end)
raw:SetScript("OnMouseUp",function() highlight(raw) end)
local function updateExport()
  local ok,text=pcall(G.character)
  if not ok then
    url:SetText("") raw:SetText("") notify("Export failed. "..tostring(text),RED)
    return
  end
  local link=G.characterLink(text)
  url:SetText(link) raw:SetText(text)
  if url:GetText()~=link then notify("URL shortened by the client. Copy the character code instead.",AMBER) return end
  notify("Build link done! Use Mix parts in CombatGum to try a different rotation or gear set.",TEXT)
  highlight(url)
end
button(PAD,258,170,"Refresh character",updateExport,24)
button(195,258,170,"Select link",function() highlight(url) end,24)
button(372,258,170,"Select code",function() highlight(raw) end,24)

-- Rotations
parent=rotations
local playing=caption(PAD,76,"","GameFontHighlight",GOLD)
playing:SetWidth(W-2*PAD)
local info=caption(PAD,94,"","GameFontHighlightSmall",MUTED)
info:SetWidth(W-2*PAD)
local selected,lane,deletePending=1,1,nil
local refreshRule,refreshGuide,refreshLanes,fit
local draft={}
local name,row,lineLabel,code,teaLabel,bleed,expose
local lineRows={}
local LINES=7
local function showLine()
  selected=math.max(1,math.min(selected,table.getn(draft)-4))
  lineLabel:SetText("Line "..selected.." / "..math.max(0,table.getn(draft)-4))
  row:SetText(draft[selected+4] or "")
  if row.SetCursorPosition then row:SetCursorPosition(0) end
  if refreshRule then refreshRule() end
end
local function storeLine()
  if table.getn(draft)>=5 then draft[selected+4]=row:GetText() end
end
local function showTea()
  local on=draft[2]=="1"
  teaLabel:SetText(on and ("Thistle Tea below "..tostring(draft[3]).." energy") or "Thistle Tea off")
  teaLabel:SetTextColor(on and GREEN[1] or MUTED[1],on and GREEN[2] or MUTED[2],on and GREEN[3] or MUTED[3])
end
local function load(r)
  draft=G.split(r and r.code or "GUMROT1!New;0;20;0;sinister_strike,0,always",";")
  name:SetText(r and r.name or "New")
  selected=1 showLine() showTea()
end
local function refresh()
  local d=GumHeroDB
  G.select()
  sub:SetText((d.enabled and "|cff8cd98cGuide on|r" or "|cffffb359Guide off|r").."   -   "..(G.rotation and G.rotation.name or "No compatible rotation"))
  playing:SetText(G.rotation and ("Playing: "..G.rotation.name) or "No compatible rotation. Pick one with Prev / Next.")
  info:SetText(G.reason)
  bleed:SetChecked(d.bleed and 1 or nil) expose:SetChecked(d.expose and 1 or nil)
  if refreshGuide then refreshGuide() end
end
local function choose(id)
  GumHeroDB.choice=id
  deletePending=nil refresh() load(G.rotation) notify("Playing selection. Save as a new name to duplicate.")
end
local function cycle(step)
  local ids={}
  for i=1,table.getn(G.presets) do table.insert(ids,i) end
  for i=1,20 do if GumHeroDB.custom[i+100] then table.insert(ids,i+100) end end
  local index=1
  for i,v in ipairs(ids) do if v==GumHeroDB.choice then index=i end end
  if not GumHeroDB.choice then choose(ids[step<0 and table.getn(ids) or 1]) else choose(ids[math.mod(index-1+step+table.getn(ids),table.getn(ids))+1]) end
end
button(PAD,112,64,"Auto",function() choose(nil) end)
button(88,112,64,"Prev",function() cycle(-1) end)
button(158,112,64,"Next",function() cycle(1) end)
bleed=check(236,111,"Allow Rupture")
bleed:SetScript("OnClick",function() GumHeroDB.bleed=not GumHeroDB.bleed choose(nil) end)
expose=check(372,111,"Allow Expose Armor")
expose:SetScript("OnClick",function() GumHeroDB.expose=not GumHeroDB.expose choose(nil) end)

heading(PAD,146,"Edit rotation")
caption(130,148,"Edits stay a draft until you Save.","GameFontHighlightSmall",MUTED)
caption(PAD,171,"Name","GameFontHighlightSmall",MUTED)
name=box(62,166,W-PAD-62,96,22,ChatFontNormal)
local function build()
  storeLine()
  draft[1]="GUMROT1!"..G.encodeName(name:GetText())
  draft[4]="0" -- legacy encounter hint is ignored by the live guide
  return G.parse(table.concat(draft,";"))
end
local function save()
  local r,reason=build()
  if not r then notify(reason,RED) return end
  local free=nil
  for i=101,120 do
    local old=G.parse(GumHeroDB.custom[i])
    if old and old.name==r.name then
      if GumHeroDB.choice~=i then notify("Name already in use. Rename this draft.",AMBER) return end
      free=i break
    end
    if not old and not free then free=i end
  end
  if not free then notify("All 20 custom slots are full.",AMBER) return end
  GumHeroDB.custom[free]=r.code choose(free) notify("Saved and selected: "..r.name,GREEN)
end
local function showText(value)
  code:SetText(value) code:SetFocus() code:HighlightText()
end
button(PAD,194,58,"Save",save)
button(PAD+62,194,54,"New",function() load(nil) end)
button(PAD+120,194,62,"Delete",function()
  local id=GumHeroDB.choice
  if not id or not GumHeroDB.custom[id] then notify("Bundled presets are read only.",AMBER) return end
  if deletePending~=id then deletePending=id notify("Click Delete again to remove this saved rotation.",AMBER) return end
  GumHeroDB.custom[id]=nil choose(nil)
end)
button(PAD+186,194,92,"Export",function()
  local r,why=build()
  if r then showText(r.code) notify("Ctrl+C to copy rotation to CombatGum.",TEXT) else notify(why,RED) end
end)

-- The draft's lines, one row each; the selected line is edited below.
local auraNames={slice_and_dice="Slice and Dice",envenom_buff="Envenom",taste_for_blood_buff="Taste for Blood",
  rupture="Rupture",expose_armor_debuff="Expose Armor"}
local function str(v) return tostring(v or "?") end
local function seconds(ms)
  local v=tonumber(ms)
  if not v then return str(ms) end
  v=v/1000
  if math.floor(v)==v then return string.format("%d s",v) end
  return string.format("%.1f s",v)
end
local function conditionText(c)
  local a=G.split(c or "",":")
  local k=a[1]
  if k=="always" then return "always" end
  if k=="react" then return "when usable" end
  if k=="cd" then return (G.names[a[2]] or str(a[2])).." on cooldown" end
  if k=="aura" then return (auraNames[a[2]] or str(a[2])).." "..str(a[3]).." "..seconds(a[4]) end
  if k=="cp" then return "CP "..str(a[2]).." "..str(a[3]) end
  if k=="energy" then return "Energy "..str(a[2]).." "..str(a[3]) end
  if k=="hp" then return "Target HP "..str(a[2]).." "..str(a[3]).."%" end
  if k=="left" then return "Time left "..str(a[2]).." "..seconds(a[3]) end
  return str(c)
end
local function lineText(i,line)
  local f=G.split(line or "",",")
  local bits=tonumber(f[2]) or 0
  local parts={}
  for j=3,table.getn(f) do table.insert(parts,conditionText(f[j])) end
  local s=i..".  "..(G.names[f[1]] or str(f[1]))
  if math.mod(math.floor(bits/2),2)==1 then s=s.."  [Cold Blood]" end
  if math.mod(bits,2)==1 then s=s.."  [Tea after]" end
  if bits>=4 then s=s.."  [off]" end
  if table.getn(parts)>0 then s=s.."   -   "..table.concat(parts,", ") end
  if string.len(s)>84 then s=string.sub(s,1,81).."..." end
  return s,bits>=4
end
local list=place(CreateFrame("Frame",nil,rotations),PAD,224)
list:SetWidth(W-2*PAD) list:SetHeight(LINES*18+8)
G.boxStyle(list,0.35,0.35)
local function renderLines()
  local total=table.getn(draft)-4
  local first=math.max(1,math.min(selected-math.floor(LINES/2),total-LINES+1))
  for i=1,LINES do
    local r=lineRows[i]
    local idx=first+i-1
    if idx<=total then
      local textValue=idx==selected and row:GetText() or draft[idx+4]
      local s,off=lineText(idx,textValue)
      r.idx=idx
      r.text:SetText(s)
      if idx==selected then r.text:SetTextColor(GOLD[1],GOLD[2],GOLD[3]) r.mark:Show()
      elseif off then r.text:SetTextColor(0.5,0.5,0.5) r.mark:Hide()
      else r.text:SetTextColor(TEXT[1],TEXT[2],TEXT[3]) r.mark:Hide() end
      r:Show()
    else
      r.idx=nil r:Hide()
    end
  end
end
for i=1,LINES do
  local r=CreateFrame("Button",nil,list)
  r:SetHeight(18) r:SetWidth(W-2*PAD-8)
  r:SetPoint("TOPLEFT",list,"TOPLEFT",4,-4-(i-1)*18)
  r.mark=r:CreateTexture(nil,"BACKGROUND") r.mark:SetAllPoints(r) r.mark:SetTexture(GOLD[1],GOLD[2],GOLD[3],0.16) r.mark:Hide()
  local glow=r:CreateTexture(nil,"HIGHLIGHT") glow:SetAllPoints(r) glow:SetTexture(GOLD[1],GOLD[2],GOLD[3],0.10)
  r.text=r:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
  r.text:SetPoint("LEFT",r,"LEFT",6,0) r.text:SetJustifyH("LEFT")
  r:SetScript("OnClick",function()
    if not r.idx then return end
    storeLine() selected=r.idx showLine()
  end)
  lineRows[i]=r
end
local function move(step,swap)
  storeLine()
  local to=selected+step
  if to<1 or to>table.getn(draft)-4 then return end
  if swap then draft[4+to],draft[4+selected]=draft[4+selected],draft[4+to] end
  selected=to showLine()
end
button(PAD,364,26,"<",function() move(-1) end)
button(48,364,26,">",function() move(1) end)
lineLabel=caption(82,369,"","GameFontHighlightSmall",TEXT)
button(156,364,48,"Up",function() move(-1,true) end)
button(208,364,56,"Down",function() move(1,true) end)
button(268,364,48,"Add",function() storeLine() table.insert(draft,"eviscerate,0,cp:>=:5") selected=table.getn(draft)-4 showLine() end)
button(320,364,70,"Remove",function() if table.getn(draft)>5 then table.remove(draft,4+selected) showLine() end end)
caption(PAD,397,"Line code","GameFontHighlightSmall",MUTED)
row=box(90,392,W-PAD-90,2000,22)

-- Edit the selected ability and condition without hand-writing the wire format.
local skills={}
for id in pairs(G.costs) do table.insert(skills,id) end
table.sort(skills)
local choices={"cp:>=:1","energy:>=:40","aura:slice_and_dice:<=:1000","aura:envenom_buff:<=:1000",
  "aura:taste_for_blood_buff:<=:1000","aura:rupture:<=:1000","aura:expose_armor_debuff:<=:1000",
  "cd:mark_for_death","cd:shadow_of_death","cd:preparation","react","hp:<=:20","left:>:4000","always"}
local function nextEntry(entries,current)
  for i,val in ipairs(entries) do if val==current then return entries[i+1] or entries[1] end end
  return entries[1]
end
local ci=3
local function fields() return G.split(row:GetText(),",") end
local function tokens() return G.split(fields()[ci] or "always",":") end
local function storeTokens(a)
  local fs=fields()
  if ci>table.getn(fs)+1 then ci=table.getn(fs)+1 end
  fs[ci]=table.concat(a,":")
  row:SetText(table.concat(fs,","))
  refreshRule()
end
local skill=button(PAD,420,150,"Ability",function()
  local a=fields() a[1]=nextEntry(skills,a[1])
  row:SetText(table.concat(a,",")) refreshRule()
end)
local condition=button(172,420,200,"Condition",function()
  local c=tokens()
  for i,key in ipairs(choices) do
    local v=G.split(key,":")
    if v[1]==c[1] and ((v[1]~="aura" and v[1]~="cd") or v[2]==c[2]) then
      storeTokens(G.split(choices[i+1] or choices[1],":")) return
    end
  end
  storeTokens(G.split(choices[1],":"))
end)
local op=button(376,420,50,"Op",function()
  local c=tokens() local n=table.getn(c)
  if n>=3 then
    c[n-1]=nextEntry(c[1]=="cp" and {">=","==","<="} or {">=",">","==","<=","<"},c[n-1])
    storeTokens(c)
  end
end)
local value=box(430,420,W-PAD-430,8,22,ChatFontNormal)
local function setNumber()
  local c=tokens()
  if table.getn(c)>=3 and tonumber(value:GetText()) then c[table.getn(c)]=value:GetText() storeTokens(c) end
  value:ClearFocus()
end
value:SetScript("OnEnterPressed",setNumber)
value:SetScript("OnEditFocusLost",function()
  local c=tokens()
  if table.getn(c)>=3 and tonumber(value:GetText()) then c[table.getn(c)]=value:GetText() storeTokens(c) end
end)
local counter=button(PAD,448,150,"Next condition",function()
  ci=ci+1
  if ci>table.getn(fields()) then ci=3 end
  refreshRule()
end)
button(172,448,110,"+ Condition",function()
  local a=fields()
  if table.getn(a)>=18 then notify("Maximum 16 conditions.",AMBER) return end
  if a[3]=="always" then a[3]="cp:>=:1" ci=3
  else table.insert(a,"cp:>=:1") ci=table.getn(a) end
  row:SetText(table.concat(a,",")) refreshRule()
end)
button(286,448,110,"- Condition",function()
  local a=fields()
  if a[ci] then table.remove(a,ci) end
  if table.getn(a)<3 then a[3]="always" end
  ci=3 row:SetText(table.concat(a,",")) refreshRule()
end)
button(400,448,W-PAD-400,"Move condition left",function()
  if ci<=3 then return end
  local a=fields()
  a[ci],a[ci-1]=a[ci-1],a[ci]
  ci=ci-1 row:SetText(table.concat(a,",")) refreshRule()
end)
local function flag(bit)
  local a=G.split(row:GetText(),",")
  local n=tonumber(a[2])
  if not n then notify("Expected ability,flags,conditions",RED) return end
  if math.mod(math.floor(n/bit),2)==0 then n=n+bit else n=n-bit end
  a[2]=tostring(n) row:SetText(table.concat(a,","))
  refreshRule()
end
button(PAD,476,80,"Toggle",function() flag(4) end)
button(102,476,96,"Cold Blood",function() flag(2) end)
button(202,476,90,"Tea after",function() flag(1) end)
caption(300,481,"Flags: Tea 1, Cold Blood 2, off 4","GameFontHighlightSmall",MUTED)
caption(PAD,504,"Example: eviscerate,0,cp:>=:3,left:<=:4000   (times in milliseconds)","GameFontHighlightSmall",MUTED)
heading(PAD,526,"Rotation code")
caption(130,528,"Paste a GUMROT1! code and Import, or Export the draft.","GameFontHighlightSmall",MUTED)
code=box(PAD,544,W-2*PAD,32000,24)
button(PAD,574,90,"Import",function()
  local r,why=G.parse(code:GetText())
  if not r then notify(why,RED) return end
  -- Import saves it to a custom slot (replacing a saved rotation of the same name) and makes it active.
  local slot=nil
  for i=101,120 do
    local old=G.parse(GumHeroDB.custom[i])
    if old and old.name==r.name then slot=i break end
    if not old and not slot then slot=i end
  end
  if not slot then load(r) notify("All 20 custom slots are full. Delete one, then Import again.",AMBER) return end
  GumHeroDB.custom[slot]=r.code choose(slot)
  if not (G.rotation and G.rotation.name==r.name) then notify("Imported "..r.name..", but it cannot run now: "..(G.reason or "check talents"),AMBER) return end
  notify("Imported and active: "..r.name.." ("..table.getn(r.lines).." lines, Tea "..(r.tea and "below "..r.threshold or "off")..")",GREEN)
end)
button(114,574,90,"Tea mode",function() draft[2]=draft[2]=="1" and "0" or "1" showTea() notify(draft[2]=="1" and "Tea below "..draft[3] or "Tea off") end)
button(208,574,64,"Tea -5",function() draft[3]=tostring(math.max(0,tonumber(draft[3])-5)) showTea() notify("Tea below "..draft[3]) end)
button(276,574,64,"Tea +5",function() draft[3]=tostring(math.min(100,tonumber(draft[3])+5)) showTea() notify("Tea below "..draft[3]) end)
teaLabel=caption(350,579,"","GameFontHighlightSmall",MUTED)
refreshRule=function()
  local a=fields()
  if not a[ci] then ci=3 end
  local c=tokens()
  local n=table.getn(c)
  counter:SetText("Condition "..(ci-2).."/"..math.max(1,table.getn(a)-2).." >")
  skill:SetText(G.names[a[1]] or "Ability")
  condition:SetText(c[1]..((c[1]=="aura" or c[1]=="cd") and " "..(c[2] or "") or ""))
  op:SetText(n>=3 and c[n-1] or "-")
  value:SetText(n>=3 and c[n] or "")
  renderLines()
end
row:SetScript("OnEditFocusLost",function() refreshRule() end)

-- Live guide
parent=guide
local gstatus=caption(PAD,76,"","GameFontHighlight",TEXT)
gstatus:SetWidth(W-2*PAD)
local enable=check(PAD-4,103,"Enable combat guide","GameFontNormal",GOLD)
-- G.setGuide (Core.lua) saves the choice and, in the shipped build, starts or stops all combat work.
enable:SetScript("OnClick",function() G.setGuide(not GumHeroDB.enabled) refresh() end)
local labels=check(200,103,"Key labels under the lanes")
labels:SetScript("OnClick",function() GumHeroDB.hideLabels=not GumHeroDB.hideLabels G.layout() refreshGuide() end)
local preview=button(PAD,132,120,"Preview",function()
  if not G.guideRunning then notify("Tick Enable combat guide first.",AMBER) return end
  G.preview=not G.preview G.layout() refreshGuide()
end)
local lock=button(144,132,120,"Unlock",function()
  GumHeroDB.unlocked=not GumHeroDB.unlocked G.preview=false G.layout()
  refreshGuide() notify(GumHeroDB.unlocked and "Unlocked: drag the strip. Lock it to click through it." or "Locked: the strip is click-through.")
end)
button(270,132,120,"Reset strip",function()
  local d=GumHeroDB
  d.pos=nil d.alpha=nil d.width=nil d.speed=nil d.height=nil d.scale=nil d.unlocked=nil d.order=nil d.hidden={} d.keys={} d.hideLabels=nil
  G.layout() refreshGuide() notify("Strip position, size, lanes and key labels reset.")
end)
heading(PAD,166,"Strip")
local sliders={}
local updating=false
local function sliderRow(y,label,field,start,lo,hi,step,fmt)
  local t=caption(PAD,y+5,"","GameFontHighlightSmall",TEXT)
  t:SetWidth(128)
  local s=place(G.slider(guide,lo,hi,step,W-2*PAD-140),PAD+136,y+3)
  local entry={s=s,t=t,field=field,start=start,fmt=fmt}
  s:SetScript("OnValueChanged",function()
    local v=s:GetValue()
    if not v then return end
    v=lo+math.floor((v-lo)/step+0.5)*step
    t:SetText(fmt(v))
    if updating then return end
    GumHeroDB[field]=v G.layout()
  end)
  table.insert(sliders,entry)
end
sliderRow(184,"Scale","scale",1,0.6,1.6,0.1,function(v) return string.format("Scale %.1f",v) end)
sliderRow(210,"Opacity","alpha",1,0.3,1,0.05,function(v) return "Opacity "..math.floor(v*100+0.5).."%" end)
sliderRow(236,"Height","height",175,100,300,5,function(v) return "Height "..math.floor(v+0.5).." px" end)
sliderRow(262,"Speed","speed",45,25,100,5,function(v) return "Note speed "..math.floor(v+0.5).." px/s" end)
sliderRow(288,"Width","width",46,34,78,2,function(v) return "Lane width "..math.floor(v+0.5).." px" end)
heading(PAD,322,"Lanes")
button(W-PAD-110,318,110,"Auto order",function() GumHeroDB.order=nil G.layout() refreshLanes() end)
caption(PAD,340,"Untick to hide a lane (the rotation keeps it). A label replaces the bound key.","GameFontHighlightSmall",MUTED)
local laneRows={}
local function change(kind,label)
  local id=G.laneIds[lane]
  if not id then return end
  local d=GumHeroDB
  if kind=="show" then d.hidden[id]=not d.hidden[id]
  elseif kind=="key" then d.keys[id]=label~="" and label or nil
  else
    local j=math.max(1,math.min(table.getn(G.laneIds),lane+kind))
    local order=G.laneIds
    order[lane],order[j]=order[j],order[lane] d.order=order lane=j
  end
  G.layout() refreshLanes()
end
local LANE_TOP=358
local function laneRow(i)
  parent=guide
  local y=LANE_TOP+(i-1)*22
  local r={}
  r.show=check(PAD-3,y,"")
  r.show:SetWidth(20) r.show:SetHeight(20)
  r.show:SetScript("OnClick",function() lane=i change("show") end)
  r.icon=guide:CreateTexture(nil,"ARTWORK")
  r.icon:SetWidth(18) r.icon:SetHeight(18) r.icon:SetTexCoord(0.08,0.92,0.08,0.92)
  place(r.icon,PAD+22,y+1)
  r.name=caption(PAD+46,y+5,"","GameFontHighlightSmall",TEXT)
  r.name:SetWidth(150)
  r.key=box(PAD+200,y,58,12,20)
  local function commit() lane=i change("key",r.key:GetText() or "") end
  r.key:SetScript("OnEnterPressed",function() r.key:ClearFocus() end)
  r.key:SetScript("OnEditFocusLost",commit)
  -- The list runs top to bottom in strip order (left to right), so Up/Down move a lane earlier/later.
  r.left=button(PAD+264,y,50,"Up",function() lane=i change(-1) end,20)
  r.right=button(PAD+318,y,56,"Down",function() lane=i change(1) end,20)
  r.bound=caption(PAD+382,y+5,"","GameFontHighlightSmall",MUTED)
  laneRows[i]=r
  return r
end
local diag={}
if not HIDDEN then -- diagnostics stay out of the shipped build
  diag[1]=button(PAD,0,150,"Show live readings",function() G.display(G.caps(G.snapshot(GetTime()))) end)
  diag[2]=button(172,0,110,"Client data",function() GumClientProbe.command("") end)
end
local note=caption(PAD,0,"Bright icon: the next press. Dim icons forecast the presses after it. Time left comes from this target's HP loss; no previous kill times are used.","GameFontHighlightSmall",MUTED)
note:SetWidth(W-2*PAD)
refreshLanes=function()
  local d=GumHeroDB
  local ids=G.laneIds or {}
  local n=table.getn(ids)
  for i=1,math.max(n,table.getn(laneRows)) do
    local r=laneRows[i] or (i<=n and laneRow(i))
    if r then
      local id=ids[i]
      local widgets={r.show,r.show.label,r.icon,r.name,r.key,r.left,r.right,r.bound}
      if id then
        r.show:SetChecked((not d.hidden[id]) and 1 or nil)
        r.icon:SetTexture(G.icons[id] or G.QUESTION) r.icon:SetTexCoord(0.08,0.92,0.08,0.92) r.icon:SetAlpha(d.hidden[id] and 0.4 or 1)
        r.name:SetText(G.names[id] or id)
        if not (r.key.HasFocus and r.key:HasFocus()) then r.key:SetText(d.keys[id] or "") end
        r.bound:SetText(G.keys[id] and ("bound "..(G.shortKey(G.keys[id]) or "")) or "no key bound")
        for _,w in ipairs(widgets) do w:Show() end
      else
        for _,w in ipairs(widgets) do w:Hide() end
      end
    end
  end
  local y=LANE_TOP+22*n+8
  parent=guide
  if diag[1] then
    diag[1]:ClearAllPoints() place(diag[1],PAD,y)
    diag[2]:ClearAllPoints() place(diag[2],172,y)
  end
  note:ClearAllPoints() place(note,PAD,y+32)
  if fit then fit() end
end
refreshGuide=function()
  local d=GumHeroDB
  local text,c
  if not d.enabled then text,c="Guide is off: no strip in fights. Tick Enable combat guide.",AMBER
  elseif not G.rotation then text,c="No compatible rotation. Pick one under Rotations.",AMBER
  elseif G.preview then text,c="Preview: drag the strip where you want it. It stays there in fights.",{1,0.95,0.5}
  else text,c="Ready: the strip shows in combat with a living hostile target.",GREEN end
  gstatus:SetText(text) gstatus:SetTextColor(c[1],c[2],c[3])
  enable:SetChecked(d.enabled and 1 or nil) labels:SetChecked((not d.hideLabels) and 1 or nil)
  preview:SetText(G.preview and "Stop preview" or "Preview")
  lock:SetText(d.unlocked and "Lock" or "Unlock")
  updating=true
  for _,e in ipairs(sliders) do
    local v=d[e.field] or e.start
    e.s:SetValue(v) e.t:SetText(e.fmt(v))
  end
  updating=false
  refreshLanes()
end

-- Tabs
local current=1
fit=function()
  if current==1 then panel:SetHeight(320)
  elseif current==2 then panel:SetHeight(640)
  else panel:SetHeight(LANE_TOP+22*table.getn(G.laneIds or {})+96) end
end
local function inCombat() return G.read(UnitAffectingCombat,"player") end
switch=function(which)
  clearFocus()
  current=which
  for i,p in ipairs({character,rotations,guide}) do
    if i==which then p:Show() tabs[i]:LockHighlight() marks[i]:Show() else p:Hide() tabs[i]:UnlockHighlight() marks[i]:Hide() end
  end
  if which~=3 then G.preview=false G.layout() end
  if which==1 then updateExport()
  elseif which==2 then notify("Paste a rotation under Rotation code. Save to apply changes.")
  else
    -- Like the reference guide panel: the strip previews where it sits while this tab is open (never in a fight).
    if not inCombat() and GumHeroDB.enabled and G.rotation then G.preview=true G.layout() end
    refreshGuide()
    notify("Live timing uses this target's HP loss. No previous kill times are used.")
  end
  fit()
end
panel:SetScript("OnHide",function() clearFocus() G.preview=false if G.active then G.layout() end end)
panel:Hide()
local function placeWindow()
  local w=GumHeroDB and GumHeroDB[WINDOW_KEY]
  if type(w)~="table" or type(w[1])~="string" then return end
  panel:ClearAllPoints()
  panel:SetPoint(w[1],UIParent,w[2] or w[1],w[3] or 0,w[4] or 0)
end
local function openWindow(which)
  if not panel:IsShown() then
    placeWindow() refresh() load(G.rotation) panel:Show()
  end
  switch(which or 1)
end
if HIDDEN then
  -- The only way in: /gumhero guide (Exporter.lua). Reads the spell book first when the guide isn't running.
  function G.openGuide()
    if not G.guideRunning then G.scanBook() end
    openWindow(3)
  end
else
G.open=openWindow
function G.toggle(msg)
  if panel:IsShown() then panel:Hide() return end
  G.open(msg=="rotations" and 2 or msg=="guide" and 3 or 1)
end
function G.openExport()
  if panel:IsShown() then switch(1) else G.toggle() end
end
function G.display(value)
  if not panel:IsShown() then G.toggle() else switch(1) end
  raw:SetText(value) highlight(raw) notify("Diagnostics selected. Press Ctrl+C to copy. Refresh character to restore its code.",TEXT)
end

-- Minimap menu entries for the full build (Minimap.lua adds Hide icon and Reset icon position).
function G.miniMenu()
  return {
    {"Character export",function() G.open(1) end},
    {"Rotations",function() G.open(2) end},
    {"Live guide",function() G.open(3) end},
    {GumHeroDB.enabled and "Turn guide off" or "Turn guide on",function()
      G.setGuide(not GumHeroDB.enabled)
      G.say(GumHeroDB.enabled and "on" or "off")
      if panel:IsShown() then refresh() end
    end},
  }
end
end
