-- Loads before the guide. Only reads documented-style unit calls via an allowlist.
-- No dependency on a player class, a preset, a combat log parser or saved data.
if GumClientProbe and GumClientProbe.command then return end
GumClientProbe={}
local P=GumClientProbe
function P.luaVersion()
  return type(_VERSION)=="string" and _VERSION or "Lua version unavailable"
end
local function read(fn,a,b)
  if type(fn)~="function" then return nil,"missing API" end
  local ok,x,y,z,u,v,w,p,q,r,t
  if b~=nil then ok,x,y,z,u,v,w,p,q,r,t=pcall(fn,a,b)
  elseif a~=nil then ok,x,y,z,u,v,w,p,q,r,t=pcall(fn,a)
  else ok,x,y,z,u,v,w,p,q,r,t=pcall(fn) end
  if not ok then return nil,"call failed" end
  return x,nil,y,z,u,v,w,p,q,r,t
end
local function scale(h,m)
  if type(h)~="number" or type(m)~="number" or m<=0 or h<0 or h>m then
    return nil,"unavailable or inconsistent"
  end
  local pct=h*100/m
  if m==100 then return pct,"100 scale - may be percent" end
  if m<100 then return pct,"small scale - ambiguous" end
  return pct,"above 100 - verify against damage"
end
function P.health()
  local h,he,h2,h3=read(UnitHealth,"target")
  local m,me,m2,m3=read(UnitHealthMax,"target")
  local pct,kind=scale(h,m)
  return h,m,pct,kind,he,me,h2,h3,m2,m3
end
local function fmt(v)
  if type(v)=="string" then
    local cleaned=string.gsub(v,"[%c|]"," ")
    return string.sub(cleaned,1,80)
  end
  if type(v)=="number" or type(v)=="boolean" or v==nil then return tostring(v) end
  return "<"..type(v)..">"
end
local function raw(v,err) return err or fmt(v) end
local function summary(h,m,pct,kind,he,me)
  return raw(h,he).."/"..raw(m,me)..(pct and string.format(" (%.2f%%)",pct) or "").."  "..kind
end
-- Keep the order and nil holes of multi-value returns. With auras, report
-- numeric fields, texture and caster relation without copying player identifiers.
local function results(fn,a,b,aura)
  local x,err,y,z,u,v,w,p,q,r,t=read(fn,a,b)
  if err then return err,false end
  local values={x,y,z,u,v,w,p,q,r,t}
  local n=10
  while n>1 and values[n]==nil do n=n-1 end
  local out={}
  for i=1,n do
    local value=values[i]
    if aura and i>1 and type(value)=="string" and value~="player" and value~="target" then
      value="<string>"
    end
    table.insert(out,fmt(value))
  end
  return table.concat(out,", "),x~=nil
end
local function present()
  if type(UnitExists)=="function" then return read(UnitExists,"target") end
  local maximum=read(UnitHealthMax,"target")
  return type(maximum)=="number" and maximum>0
end
local function npc()
  local player,err=read(UnitIsPlayer,"target")
  return present() and not err and not player and not read(UnitPlayerControlled,"target")
end
local function auraRows(rows,unit,fn,label)
  for i=1,16 do
    local value,ok=results(fn,unit,i,true)
    if ok or i==1 then table.insert(rows,label.."["..i.."] = "..value) end
    if not ok then break end
    if i==16 then table.insert(rows,"Showing first 16 slots only") end
  end
end
local function targetRows(rows,brief)
  local function value(label,fn) table.insert(rows,label.." = "..results(fn,"target")) end
  if not brief then
    if npc() then table.insert(rows,"NPC = "..fmt((read(UnitName,"target")))) end
    value("UnitLevel",UnitLevel)
    value("UnitClassification",UnitClassification)
    value("UnitCreatureType",UnitCreatureType)
    value("UnitCreatureFamily",UnitCreatureFamily)
    value("UnitIsDead",UnitIsDead)
    value("UnitAffectingCombat",UnitAffectingCombat)
    local guid,err=read(UnitGUID,"target")
    local _,_,extra=read(UnitExists,"target")
    table.insert(rows,"UnitGUID = "..(err or (guid and "present" or "nil"))..", UnitExists second return = "..type(extra))
    value("UnitMana",UnitMana)
    value("UnitManaMax",UnitManaMax)
    value("UnitPowerType",UnitPowerType)
    value("UnitDefense",UnitDefense)
    value("UnitAttackPower",UnitAttackPower)
    value("UnitAttackSpeed",UnitAttackSpeed)
    value("UnitDamage",UnitDamage)
    value("UnitCastingInfo",UnitCastingInfo)
    value("UnitChannelInfo",UnitChannelInfo)
    for i,school in ipairs({"holy","fire","nature","frost","shadow","arcane"}) do
      table.insert(rows,"UnitResistance["..i.." "..school.."] = "..results(UnitResistance,"target",i))
    end
    auraRows(rows,"target",UnitBuff,"UnitBuff")
  end
  value("UnitArmor",UnitArmor)
  auraRows(rows,"target",UnitDebuff,"UnitDebuff")
end
local function report()
  local h,m,pct,kind,he,me,h2,h3,m2,m3=P.health()
  local head=summary(h,m,pct,kind,he,me)
  local rows={"GUMPROBE1  "..P.luaVersion(),"GetBuildInfo = "..results(GetBuildInfo),
    "GetLocale = "..results(GetLocale),"Client time = "..results(GetTime),
    "Targets and player stats are API returns. Zero and nil do not prove absence.",
    "[target]","UnitHealth = "..raw(h,he),"UnitHealthMax = "..raw(m,me),"Scale = "..kind}
  if h2~=nil or h3~=nil then table.insert(rows,"UnitHealth additional = "..fmt(h2)..", "..fmt(h3)) end
  if m2~=nil or m3~=nil then table.insert(rows,"UnitHealthMax additional = "..fmt(m2)..", "..fmt(m3)) end
  if present() then targetRows(rows,false)
  else head="No target selected" table.insert(rows,head) end
  table.insert(rows,"[player]")
  for _,pair in ipairs({{"UnitLevel",UnitLevel},{"UnitMana",UnitMana},{"UnitManaMax",UnitManaMax},
    {"UnitPowerType",UnitPowerType},{"UnitArmor",UnitArmor},{"UnitAttackPower",UnitAttackPower},
    {"UnitAttackSpeed",UnitAttackSpeed},{"UnitDamage",UnitDamage},{"UnitAttackBothHands",UnitAttackBothHands},
    {"UnitAffectingCombat",UnitAffectingCombat}}) do
    table.insert(rows,pair[1].." = "..results(pair[2],"player"))
  end
  for _,pair in ipairs({{"GetComboPoints",GetComboPoints},{"IsStealthed",IsStealthed},
    {"GetCritChance",GetCritChance},{"GetHitModifier",GetHitModifier},
    {"GetWeaponEnchantInfo",GetWeaponEnchantInfo},{"GetNumPartyMembers",GetNumPartyMembers},
    {"GetNumRaidMembers",GetNumRaidMembers}}) do
    table.insert(rows,pair[1].." = "..results(pair[2]))
  end
  auraRows(rows,"player",UnitBuff,"UnitBuff")
  table.insert(rows,"[optional API presence]")
  for _,pair in ipairs({{"UnitPower",UnitPower},{"UnitPowerMax",UnitPowerMax},{"UnitAura",UnitAura},
    {"GetSpellInfo",GetSpellInfo},{"GetSpellCooldown",GetSpellCooldown},{"IsUsableAction",IsUsableAction},
    {"GetPlayerBuffTimeLeft",GetPlayerBuffTimeLeft},{"CombatLogGetCurrentEventInfo",CombatLogGetCurrentEventInfo}}) do
    table.insert(rows,pair[1].." = "..(type(pair[2])=="function" and "present" or "missing API"))
  end
  return table.concat(rows,"\n"),head
end
-- A failed optional diagnostic must not block starting an HP recording.
function P.report()
  local ok,text,head=pcall(report)
  if ok then return text,head end
  local hp=summary(P.health())
  return "GUMPROBE1  HP only\nTarget HP = "..hp.."\nSnapshot error = "..fmt(text),hp
end

local function say(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cffffce40Gum Probe|r "..msg)
end
local active,last
local watcher=CreateFrame("Frame","GumProbeWatcher")
local function finish(reason)
  if not active then return end
  watcher:SetScript("OnUpdate",nil)
  watcher:UnregisterAllEvents()
  active.reason=reason
  last=active
  active=nil
  say(reason..". Use /gumprobe last to copy the results.")
end
local function sample(source)
  local a=active
  if not a then return end
  if not present() then finish("Target lost") return end
  local h,m,pct,kind,he,me=P.health()
  local elapsed=GetTime()-a.start
  local dead=read(UnitIsDead,"target")
  if source=="UNIT_HEALTH" or source=="UNIT_MAXHEALTH" then a.events=a.events+1 end
  if (source=="UNIT_AURA" or source=="poll") and not a.debuff and read(UnitDebuff,"target",1) then
    a.debuff={string.format("[first observed target debuffs at %.2fs]",elapsed)}
    targetRows(a.debuff,true)
    auraRows(a.debuff,"player",UnitBuff,"player UnitBuff")
  end
  if h~=a.hp or m~=a.max or not a.head or dead or source=="PLAYER_REGEN_DISABLED" or source=="PLAYER_REGEN_ENABLED" or source=="stop" then
    local delta="-"
    if pct and a.pct and m==a.max then delta=tostring(h-a.hp) end
    if a.max and m and m~=a.max then a.changed=true end
    a.hp=h a.max=m a.pct=pct
    a.head=summary(h,m,pct,kind,he,me)
    local line=string.format("%.3f %s %s/%s %s %s %s",elapsed,source,raw(h,he),raw(m,me),delta,
      fmt((read(UnitMana,"player"))),fmt((read(GetComboPoints))))
    -- Keep the first sample and the most recent changes, without saving any
    -- raw combat messages, account or character identifiers.
    if table.getn(a.rows)>=150 then table.remove(a.rows,2) a.omitted=a.omitted+1 end
    table.insert(a.rows,line)
  end
  if dead then finish("Target dead")
  elseif elapsed>=120 then finish("120 second limit") end
end
watcher:SetScript("OnEvent",function()
  if not active then return end
  if event=="PLAYER_TARGET_CHANGED" then finish("Target changed") return end
  if event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" or arg1=="target" then sample(event) end
end)
local function poll()
  local now=GetTime()
  if active and now>=active.next then active.next=now+0.20 sample("poll") end
end
local function start()
  if active then say("Already recording. Use /gumprobe stop first.") return end
  if not npc() or read(UnitIsDead,"target") then say("Select a living NPC first.") return end
  local now=GetTime()
  active={start=now,next=now+0.20,rows={},initial=P.report(),omitted=0,events=0}
  for _,e in ipairs({"PLAYER_TARGET_CHANGED","UNIT_HEALTH","UNIT_MAXHEALTH","UNIT_AURA","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED"}) do
    local ok=pcall(watcher.RegisterEvent,watcher,e)
    if not ok and e=="PLAYER_TARGET_CHANGED" then
      finish("Target changes cannot be tracked")
      return
    end
  end
  watcher:SetScript("OnUpdate",poll)
  sample("start")
  if active then say("Recording one NPC, up to 120s. HP "..active.head) end
end
local function capture()
  local a=active or last
  if not a then return nil end
  local rows={a.initial}
  if a.debuff then table.insert(rows,table.concat(a.debuff,"\n")) end
  table.insert(rows,"[HP changes] "..(a.reason or "recording"))
  table.insert(rows,"Health events = "..a.events..", omitted middle rows = "..a.omitted)
  if a.changed then table.insert(rows,"WARNING - maximum changed during capture") end
  table.insert(rows,"seconds source HP/max delta energy CP")
  table.insert(rows,table.concat(a.rows,"\n"))
  return table.concat(rows,"\n"),a.head or "No readings"
end
P.capture=capture

-- A separate copy box keeps the rotation editor's draft and paste field intact.
local panel,heading,box,body,pageLabel
local lines,page={},1
local function displayPage(index)
  local pages=math.max(1,math.ceil(table.getn(lines)/12))
  page=math.max(1,math.min(index,pages))
  local chunk={}
  for i=(page-1)*12+1,math.min(page*12,table.getn(lines)) do
    local line=lines[i]
    -- Truncate long texture paths only in the on-screen preview.
    if string.len(line)>76 then line=string.sub(line,1,73).."..." end
    table.insert(chunk,line)
  end
  body:SetText(table.concat(chunk,"\n"))
  pageLabel:SetText("Page "..page.." / "..pages)
end
local function selectReport()
  box:SetFocus() box:HighlightText()
end
local function show(text,head)
  if not text then say("No recording yet. Target an NPC and use /gumprobe start.") return end
  if not panel then
    -- Same dark and gold look as the Gum Hero window, kept self-contained so the standalone probe needs no other file.
    local WHITE="Interface\\Buttons\\WHITE8X8"
    local GOLD,MUTED={0.96,0.78,0.42},{0.78,0.76,0.72}
    local function edge(f,r,g,b,a,bg)
      f:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1,insets={left=1,right=1,top=1,bottom=1}})
      if bg then f:SetBackdropColor(bg[1],bg[2],bg[3],bg[4]) end
      f:SetBackdropBorderColor(r,g,b,a)
    end
    panel=CreateFrame("Frame","GumProbeReport",UIParent)
    panel:SetWidth(500) panel:SetHeight(402)
    panel:SetPoint("CENTER",UIParent,"CENTER",0,0)
    panel:SetFrameStrata("FULLSCREEN_DIALOG") panel:EnableMouse(true)
    panel:SetMovable(true) panel:SetClampedToScreen(true) panel:RegisterForDrag("LeftButton")
    panel:SetScript("OnDragStart",function() panel:StartMoving() end)
    panel:SetScript("OnDragStop",function() panel:StopMovingOrSizing() end)
    edge(panel,0.78,0.62,0.32,1,{0.055,0.05,0.045,0.98})
    if UISpecialFrames then table.insert(UISpecialFrames,"GumProbeReport") end
    local function caption(y,msg,template,color,x)
      local t=panel:CreateFontString(nil,"OVERLAY",template or "GameFontHighlightSmall")
      t:SetPoint("TOPLEFT",panel,"TOPLEFT",x or 16,-y)
      t:SetJustifyH("LEFT")
      t:SetText(msg)
      if color then t:SetTextColor(color[1],color[2],color[3]) end
      return t
    end
    caption(14,"Gum Probe","GameFontNormalLarge",GOLD)
    caption(36,"Client data. Ctrl+C copies the entire selected report.","GameFontHighlightSmall",MUTED)
    local close=CreateFrame("Button","GumProbeReportClose",panel,"UIPanelCloseButton")
    close:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-2,-2)
    close:SetScript("OnClick",function() panel:Hide() end)
    local line=panel:CreateTexture(nil,"ARTWORK")
    line:SetTexture(0.78,0.62,0.32,0.6) line:SetHeight(1)
    line:SetPoint("TOPLEFT",panel,"TOPLEFT",10,-56) line:SetPoint("TOPRIGHT",panel,"TOPRIGHT",-10,-56)
    heading=caption(66,"","GameFontNormal",GOLD)
    local frame=CreateFrame("Frame",nil,panel)
    frame:SetWidth(468) frame:SetHeight(196) frame:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-84)
    edge(frame,GOLD[1],GOLD[2],GOLD[3],0.35,{0,0,0,0.35})
    body=caption(90,"","GameFontHighlightSmall",nil,22)
    body:SetWidth(456) body:SetHeight(184)
    body:SetJustifyV("TOP")
    pageLabel=caption(292,"","GameFontHighlightSmall",MUTED)
    box=CreateFrame("EditBox","GumProbeCopy",panel)
    box:SetWidth(468) box:SetHeight(24) box:SetPoint("TOPLEFT",panel,"TOPLEFT",16,-316)
    box:SetAutoFocus(false) box:SetFontObject(GameFontHighlightSmall)
    box:SetMaxLetters(32000)
    if box.SetTextInsets then box:SetTextInsets(6,6,0,0) end
    edge(box,GOLD[1],GOLD[2],GOLD[3],0.6,{0,0,0,0.6})
    box:SetScript("OnEscapePressed",function() panel:Hide() end)
    panel:SetScript("OnHide",function() box:ClearFocus() end)
    local function button(x,title,fn,y)
      local b=CreateFrame("Button","GumProbeButton"..string.gsub(title,"[^%a]",""),panel,"UIPanelButtonTemplate")
      b:SetWidth(112) b:SetHeight(22) b:SetPoint("TOPLEFT",panel,"TOPLEFT",x,y or -348)
      b:SetText(title) b:SetScript("OnClick",fn)
    end
    button(16,"Snapshot",function() P.command("") end)
    button(134,"Start",function() P.command("start") end)
    button(252,"Stop / copy",function() P.command("stop") end)
    button(370,"Close",function() panel:Hide() end)
    button(134,"Previous",function() displayPage(page-1) end,-288)
    button(252,"Next page",function() displayPage(page+1) end,-288)
    button(370,"Select all",selectReport,-288)
    caption(380,"Record one NPC. Use /gumprobe last to reopen a finished capture.","GameFontHighlightSmall",MUTED)
  end
  panel:Show()
  lines={}
  local pos=1
  while pos<=string.len(text) do
    local stop=string.find(text,"\n",pos,true) or string.len(text)+1
    table.insert(lines,string.sub(text,pos,stop-1))
    pos=stop+1
  end
  displayPage(1)
  heading:SetText("Target HP:  "..head)
  box:SetText(text) selectReport()
  if box:GetText()~=text then say("Client shortened the report. Check the copied text.") end
end
function P.command(msg)
  if msg=="start" then
    start()
    if active and panel then panel:Hide() end
  elseif msg=="stop" then
    if active then sample("stop") finish("Stopped") end
    show(capture())
  elseif msg=="last" then show(capture())
  elseif msg=="clear" then
    if active then finish("Stopped") end
    last=nil
    lines={}
    if panel then box:SetText("") body:SetText("") heading:SetText("") panel:Hide() end
    say("Capture cleared.")
  elseif msg=="hp" then say("Target HP "..summary(P.health()))
  else show(P.report()) end
end
SLASH_GUMPROBE1="/gumprobe"
SlashCmdList["GUMPROBE"]=P.command
