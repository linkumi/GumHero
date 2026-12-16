local G=GumHero
-- Guide events, OnUpdate and slash commands. Full build: registers /gumhero and PLAYER_LOGIN itself and runs the guide
-- all the time (on/off only hides the strip). Shipped build (Exporter.lua loaded, G.EXPORTER_MAIN): Exporter.lua owns
-- /gumhero and login and calls G.guideLogin; the guide does no work at all until "Enable combat guide" is ticked.
local f=CreateFrame("Frame")
local function say(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffffce40Gum Hero|r "..msg) end
G.say=say
G.lines=G.lines or {}
function G.select()
  local d=GumHeroDB
  local i,reason=G.best()
  local code=d.custom[d.choice] or (G.presets[d.choice or i] or {}).code
  G.rotation=G.parse(code)
  G.reason=d.choice and "Manual" or reason or "No compatible preset. Pick a rotation."
  G.lines=G.rotation and G.rotation.lines or {}
  G.layout()
end
local plan,stamp,nextRead={},0,0
local refreshAt
local function update()
  local now=GetTime()
  if refreshAt and now>=refreshAt then refreshAt=nil G.scanBook() G.select() end
  if (not G.rotation and not G.recording and not G.preview) or not (G.preview or G.recording or (GumHeroDB.enabled and not G.ended and UnitCanAttack("player","target") and not UnitIsDead("target") and not UnitIsDead("player"))) then
    G.bar:Hide() return
  end
  if now>=nextRead then
    stamp=now nextRead=now+0.12
    if G.preview then
      plan={}
      for i,id in ipairs(G.laneIds) do table.insert(plan,{id=id,at=math.mod(i*0.55+3-math.mod(now,3),3)}) end
      table.sort(plan,function(x,y) return x.at<y.at end) -- the soonest note leads, as in a fight
      G.msg="Preview" G.timer=nil
    else
      local s=G.snapshot(now)
      G.probe(s)
      local incomplete
      plan,incomplete=G.forecast(s,G.rotation or {lines={}})
      G.msg=(incomplete and "Incomplete  " or "")..((not s.cp or not s.energy) and "Paused" or (table.getn(plan)==0 and "Wait" or ""))
      G.timer=s.left and "~"..math.ceil(s.left).."s" or (s.hp and "Timing..." or nil)
    end
  end
  if G.preview or (GumHeroDB.enabled and G.rotation and not G.ended and UnitCanAttack("player","target") and not UnitIsDead("target") and not UnitIsDead("player")) then G.draw(plan,now-stamp,G.msg,G.timer) else G.bar:Hide() end
end
local function command(msg)
  if msg=="probe" or string.sub(msg,1,6)=="probe " then GumClientProbe.command(string.sub(msg,7)) return end
  if not G.active then say("Rogue only.") return end
  if msg=="character" or msg=="export" then G.openExport()
  elseif msg=="caps" then G.display(G.caps(G.snapshot(GetTime())))
  elseif msg=="replay" then
    local total,bad=G.replay()
    say(total>0 and (total.." snapshots, "..bad.." changed decisions.") or "Run /gumhero trace first.")
  elseif msg=="trace" then
    if G.recording then G.recording=nil G.display(table.concat(G.trace,"\n"))
    else G.trace={} G.frames={} G.recording=GetTime() say("Recording locally. /gumhero trace again to stop.") end
  elseif msg=="on" or msg=="off" then G.setGuide(msg=="on") say(msg)
  elseif msg=="reset" then GumHeroDB.pos=nil G.layout()
  elseif msg=="minimap" then
    if G.showMinimap then G.showMinimap() end
    say("Minimap icon shown.")
  else G.toggle(msg) end
end
local EVENTS={"PLAYER_TARGET_CHANGED","PLAYER_REGEN_DISABLED","PLAYER_REGEN_ENABLED","UNIT_ENERGY","PLAYER_COMBO_POINTS","UNIT_AURA",
  "SPELLS_CHANGED","CHARACTER_POINTS_CHANGED","PLAYER_EQUIPMENT_CHANGED","BAG_UPDATE","UPDATE_BINDINGS","ACTIONBAR_SLOT_CHANGED",
  "UNIT_HEALTH","CHAT_MSG_SPELL_SELF_DAMAGE","CHAT_MSG_SPELL_PERIODIC_CREATURE_DAMAGE"}
-- Start or stop all guide work: the combat events and the OnUpdate read loop.
local function start()
  if G.guideRunning then return end
  G.guideRunning=true G.ended=false
  G.scanBook() G.select()
  if G.read(UnitAffectingCombat,"player") then G.onFight("PLAYER_REGEN_DISABLED") end
  for _,e in ipairs(EVENTS) do pcall(f.RegisterEvent,f,e) end
  f:SetScript("OnUpdate",update)
end
local function stop()
  for _,e in ipairs(EVENTS) do pcall(f.UnregisterEvent,f,e) end
  f:SetScript("OnUpdate",nil)
  G.guideRunning=nil G.preview=false G.recording=nil
  G.bar:Hide()
end
-- Saves the guide switch. In the shipped build it is stored as GumHeroDB.combatGuide (missing = off, so the 0.4.x
-- "enabled" value is never reused) and mirrored into GumHeroDB.enabled, which the strip code reads.
function G.setGuide(on)
  local d=GumHeroDB
  d.enabled=on and true or false
  if G.EXPORTER_MAIN then
    d.combatGuide=d.enabled or nil
    if d.enabled then start() else stop() end
  end
end
local function prepare()
  if type(GumHeroDB)~="table" then GumHeroDB={} end
  local d=GumHeroDB
  d.version=2
  if type(d.custom)~="table" then d.custom={} end
  if type(d.hidden)~="table" then d.hidden={} end
  if type(d.keys)~="table" then d.keys={} end
  d.learn=nil d.history=nil
end
local function login()
  local _,class=UnitClass("player")
  if class~="ROGUE" then return end
  prepare()
  G.active=true
  if G.EXPORTER_MAIN then
    GumHeroDB.enabled=GumHeroDB.combatGuide==true
    if GumHeroDB.enabled then start() end
  else
    if G.setup then G.setup() end
    start()
  end
end
f:SetScript("OnEvent",function()
  if event=="PLAYER_LOGIN" then login()
  elseif event=="PLAYER_TARGET_CHANGED" then G.ended=false G.changedTarget()
  elseif event=="PLAYER_REGEN_ENABLED" then G.ended=true
  elseif event=="PLAYER_REGEN_DISABLED" then G.ended=false
  elseif event=="SPELLS_CHANGED" or event=="CHARACTER_POINTS_CHANGED" or event=="PLAYER_EQUIPMENT_CHANGED" or event=="UPDATE_BINDINGS" or event=="ACTIONBAR_SLOT_CHANGED" or event=="BAG_UPDATE" then
    refreshAt=GetTime()+0.3
  elseif event=="CHAT_MSG_SPELL_SELF_DAMAGE" and arg1 and string.find(arg1,"Your Rupture hits") then
    G.bleedUntil=GetTime()+6+2*G.lastCP+2*(G.ranks.taste_for_blood or 0)
  end
  if not G.guideRunning then return end
  if G.onFight then G.onFight(event) end
  if (event~="UNIT_HEALTH" and event~="UNIT_AURA") or arg1=="target" or arg1=="player" then nextRead=0 end
end)
if G.EXPORTER_MAIN then
  G.guideLogin=login
else
  SLASH_GUMHERO1="/gumhero"
  SlashCmdList["GUMHERO"]=command
  f:RegisterEvent("PLAYER_LOGIN")
end
