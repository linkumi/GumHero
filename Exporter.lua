local G=GumHero
-- The main window when this file is loaded (shipped GumHero.toc and the exporter-only list): /gumhero, the minimap
-- button and /gumhero help show only the character link for CombatGum.
-- Shipped build: Editor.lua and Core.lua load after this file and add a hidden combat guide. Its only way in is
-- /gumhero guide (G.openGuide); it is off until "Enable combat guide" is ticked (Core.lua G.setGuide).
-- This file registers PLAYER_LOGIN only and never sets OnUpdate. The full 0.4 build does not load it.
G.EXPORTER_MAIN=true
-- /gumprobe stays hidden: ClientProbe.lua is loaded for the guide's health reads, but its command is removed.
SLASH_GUMPROBE1=nil
if SlashCmdList then SlashCmdList["GUMPROBE"]=nil end
local W,PAD=560,18
local GOLD,MUTED,TEXT,AMBER,RED=G.GOLD,G.MUTED,G.TEXT,G.AMBER,G.RED
local function say(msg) DEFAULT_CHAT_FRAME:AddMessage("|cffffce40Gum Hero|r "..msg) end
G.say=say

local panel=CreateFrame("Frame","GumHeroOptions",UIParent)
panel:SetWidth(W) panel:SetHeight(254)
panel:SetPoint("CENTER",UIParent,"CENTER",-260,60)
panel:SetFrameStrata("DIALOG") panel:SetMovable(true) panel:SetClampedToScreen(true) panel:EnableMouse(true)
if panel.SetToplevel then panel:SetToplevel(true) end
G.frameStyle(panel)
panel:RegisterForDrag("LeftButton")
panel:SetScript("OnDragStart",function() panel:StartMoving() end)
panel:SetScript("OnDragStop",function()
  panel:StopMovingOrSizing()
  local point,_,rel,x,y=panel:GetPoint()
  if point and type(GumHeroDB)=="table" then GumHeroDB.window={point,rel,x,y} end
end)
if UISpecialFrames then table.insert(UISpecialFrames,"GumHeroOptions") end -- Escape closes it

local function place(w,x,y) w:SetPoint("TOPLEFT",panel,"TOPLEFT",x,-y) return w end
local function caption(x,y,msg,template,color) return place(G.label(panel,msg,template or "GameFontHighlightSmall",color),x,y) end
local function heading(x,y,msg) return caption(x,y,msg,"GameFontNormal",GOLD) end

local _,sub=G.header(panel,"Gum Hero","ALPHA")
sub:SetWidth(W-64-PAD) sub:SetJustifyH("LEFT")
sub:SetText("Character export for CombatGum   -   v"..G.VERSION)
local status=G.label(panel,"","GameFontHighlightSmall",MUTED)
status:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",PAD,13)
status:SetWidth(W-2*PAD) status:SetJustifyH("LEFT")
local function notify(s,color)
  local c=color or MUTED
  status:SetText(s or "") status:SetTextColor(c[1],c[2],c[3])
end

heading(PAD,76,"Export to CombatGum")
caption(PAD,96,"Copy the selected link with Ctrl+C, then paste it into your browser's address bar.","GameFontHighlightSmall",TEXT)
caption(PAD,112,"Your race, equipment, enchants, coatings and talents travel in the link.","GameFontHighlightSmall",MUTED)
heading(PAD,136,"CombatGum link")
local url=place(G.field(panel,W-2*PAD,24,12000),PAD,154)
caption(PAD,183,"Click > Ctrl+C > paste in browser","GameFontHighlightSmall",MUTED)
local function highlight(field) field:SetFocus() field:HighlightText() end
url:SetScript("OnMouseUp",function() highlight(url) end)
local function updateExport()
  local ok,text=pcall(G.character)
  if not ok then
    url:SetText("") notify("Export failed. "..tostring(text),RED)
    return
  end
  local link=G.characterLink(text)
  url:SetText(link)
  if url:GetText()~=link then notify("The game cut the link short. Please report this on the Gum Hero GitHub page.",AMBER) return end
  notify("Build link done! Paste it into your browser to open your Rogue in CombatGum.",TEXT)
  highlight(url)
end
-- The character-code box and Select code button were removed: the link is all players need (user, 2026-12-16)
place(G.button(panel,"Refresh character",170,24,updateExport),PAD,206)
place(G.button(panel,"Select link",170,24,function() highlight(url) end),195,206)
panel:SetScript("OnHide",function() url:ClearFocus() end)
panel:Hide()

local function placeWindow()
  local w=type(GumHeroDB)=="table" and GumHeroDB.window
  if type(w)~="table" or type(w[1])~="string" then return end
  panel:ClearAllPoints()
  panel:SetPoint(w[1],UIParent,type(w[2])=="string" and w[2] or w[1],tonumber(w[3]) or 0,tonumber(w[4]) or 0)
end
function G.open()
  if not panel:IsShown() then placeWindow() panel:Show() end
  updateExport()
end
function G.toggle()
  if panel:IsShown() then panel:Hide() else G.open() end
end
G.openExport=G.open
G.miniHint="Left-click: character export - Right-click: menu - Drag: move"
function G.miniMenu() return {{"Character export",G.open}} end

local function command(msg)
  msg=string.lower(string.gsub(msg or "","^%s*(.-)%s*$","%1"))
  if not G.active then say("Rogue only.") return end
  if msg=="" then G.toggle()
  elseif msg=="character" or msg=="export" then G.open()
  elseif msg=="minimap" then G.showMinimap() say("Minimap icon shown.")
  elseif msg=="guide" and G.openGuide then G.openGuide()
  elseif msg=="help" then
    say("v"..G.VERSION..": /gumhero opens the character export. /gumhero minimap shows the minimap button again.")
  else say("This version only exports your character. Type /gumhero to open it.") end
end
SLASH_GUMHERO1="/gumhero"
SlashCmdList["GUMHERO"]=command

-- Saved data from the 0.4 build (rotations, strip settings) is kept. Core.lua (when loaded) prepares it in G.guideLogin.
local f=CreateFrame("Frame","GumHeroEvents")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent",function()
  if event~="PLAYER_LOGIN" then return end
  f:UnregisterEvent("PLAYER_LOGIN")
  local _,class=UnitClass("player")
  if class~="ROGUE" then return end
  if type(GumHeroDB)~="table" then GumHeroDB={} end
  G.active=true
  G.setup()
  if G.guideLogin then G.guideLogin() end
end)
