local G=GumHero
-- Minimap button, shared by both builds: left-click calls G.toggle, right-click opens a small menu, drag moves it
-- around the minimap. The window file that is loaded (Exporter.lua or Editor.lua) supplies G.toggle and G.miniMenu.
local GOLD=G.GOLD
local mini,menu
local function miniSettings()
  if type(GumHeroDB)~="table" then GumHeroDB={} end
  if type(GumHeroDB.minimap)~="table" then GumHeroDB.minimap={} end
  local m=GumHeroDB.minimap
  if type(m.angle)~="number" then m.angle=225 end
  return m
end
local function placeMini()
  local a=math.rad(miniSettings().angle)
  local r=(Minimap:GetWidth() or 140)/2+5
  mini:ClearAllPoints()
  mini:SetPoint("CENTER",Minimap,"CENTER",math.cos(a)*r,math.sin(a)*r)
end
local function dragMini()
  local mx,my=Minimap:GetCenter()
  local px,py=GetCursorPosition()
  local scale=Minimap:GetEffectiveScale() or 1
  if not (mx and my and px and py) then return end
  px,py=px/scale,py/scale
  miniSettings().angle=math.mod(math.deg(math.atan2(py-my,px-mx))+360,360)
  placeMini()
end
function G.hideMinimap()
  miniSettings().hide=true
  if mini then mini:Hide() end
  if menu then menu:Hide() end
  G.say("Minimap icon hidden. Type /gumhero minimap to show it again.")
end
function G.showMinimap()
  if not mini then return end
  miniSettings().hide=nil
  placeMini() mini:Show()
end
function G.resetMinimap()
  miniSettings().angle=225
  if mini then placeMini() end
end
local function menuItems()
  local items={}
  for _,item in ipairs(G.miniMenu and G.miniMenu() or {}) do table.insert(items,item) end
  table.insert(items,{"Hide icon",G.hideMinimap})
  table.insert(items,{"Reset icon position",G.resetMinimap})
  return items
end
local function showMenu()
  if not menu then
    menu=CreateFrame("Frame","GumHeroMiniMenu",UIParent)
    menu:SetFrameStrata("TOOLTIP") menu:SetClampedToScreen(true) menu:EnableMouse(true)
    G.frameStyle(menu)
    menu.items={}
    if UISpecialFrames then table.insert(UISpecialFrames,"GumHeroMiniMenu") end
  end
  local items=menuItems()
  for i,item in ipairs(items) do
    local b=menu.items[i]
    if not b then
      b=CreateFrame("Button",nil,menu)
      b:SetHeight(18)
      b:SetPoint("TOPLEFT",menu,"TOPLEFT",6,-6-(i-1)*18)
      b:SetPoint("RIGHT",menu,"RIGHT",-6,0)
      b.text=b:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
      b.text:SetPoint("LEFT",b,"LEFT",4,0) b.text:SetJustifyH("LEFT")
      local glow=b:CreateTexture(nil,"HIGHLIGHT") glow:SetAllPoints(b) glow:SetTexture(GOLD[1],GOLD[2],GOLD[3],0.25)
      b:SetScript("OnClick",function() menu:Hide() if b.action then b.action() end end)
      menu.items[i]=b
    end
    b.text:SetText(item[1]) b.action=item[2] b:Show()
  end
  for i=table.getn(items)+1,table.getn(menu.items) do menu.items[i]:Hide() end
  menu:SetWidth(160) menu:SetHeight(table.getn(items)*18+12)
  menu:ClearAllPoints() menu:SetPoint("TOPRIGHT",mini,"BOTTOMLEFT",8,8)
  menu:Show()
end
function G.setup()
  if not Minimap or mini then return end
  local b=CreateFrame("Button","GumHeroMini",Minimap)
  mini=b
  b:SetWidth(31) b:SetHeight(31)
  b:SetFrameStrata("MEDIUM") b:SetFrameLevel(8)
  b:RegisterForClicks("LeftButtonUp","RightButtonUp")
  b:RegisterForDrag("LeftButton")
  b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local back=b:CreateTexture(nil,"BACKGROUND")
  back:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
  back:SetWidth(20) back:SetHeight(20) back:SetPoint("TOPLEFT",b,"TOPLEFT",7,-5)
  local icon=b:CreateTexture(nil,"ARTWORK")
  icon:SetWidth(18) icon:SetHeight(18) icon:SetPoint("TOPLEFT",b,"TOPLEFT",7,-6)
  G.setLogo(icon)
  local border=b:CreateTexture(nil,"OVERLAY")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  border:SetWidth(53) border:SetHeight(53) border:SetPoint("TOPLEFT",b,"TOPLEFT",0,0)
  b:SetScript("OnClick",function()
    if arg1=="RightButton" then
      if menu and menu:IsShown() then menu:Hide() else showMenu() end
    else
      if menu then menu:Hide() end
      G.toggle()
    end
  end)
  -- OnUpdate runs only while the button is being dragged.
  b:SetScript("OnDragStart",function()
    b:LockHighlight() b.dragging=true
    if GameTooltip then GameTooltip:Hide() end
    b:SetScript("OnUpdate",dragMini)
  end)
  b:SetScript("OnDragStop",function()
    b:SetScript("OnUpdate",nil) b.dragging=nil b:UnlockHighlight()
  end)
  b:SetScript("OnEnter",function()
    if not GameTooltip or b.dragging then return end
    GameTooltip:SetOwner(b,"ANCHOR_LEFT")
    GameTooltip:SetText("Gum Hero",GOLD[1],GOLD[2],GOLD[3])
    GameTooltip:AddLine(G.miniHint or "Left-click: open - Right-click: menu - Drag: move",1,1,1)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
  placeMini()
  if miniSettings().hide then b:Hide() else b:Show() end
end
