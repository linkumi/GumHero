local G=GumHero
-- Shared look (dark warm panel, 1 px gold edge, gold headings, muted hints), used by every Gum Hero window.
-- Written for the 1.12 client: SetTexture(r,g,b,a) for solid colour, Width/Height instead of SetSize, Show/Hide instead of SetShown.
G.GOLD={0.96,0.78,0.42}
G.EDGE={0.78,0.62,0.32}
G.MUTED={0.78,0.76,0.72}
G.TEXT={0.93,0.91,0.87}
G.GREEN={0.55,0.85,0.55}
G.AMBER={1,0.70,0.35}
G.RED={1,0.45,0.4}
G.LOGO="Interface\\AddOns\\GumHero\\media\\gum-logo"
local WHITE="Interface\\Buttons\\WHITE8X8"
local QUESTION="Interface\\Icons\\INV_Misc_QuestionMark"
G.WHITE=WHITE G.QUESTION=QUESTION
local GOLD=G.GOLD

local serial=0
function G.uniqueName(kind) serial=serial+1 return "GumHero"..kind..serial end

-- The logo, or a Rogue icon when the media file is missing (a texture file added while the game runs needs a client restart).
function G.setLogo(tex)
  if tex:SetTexture(G.LOGO) then return end
  local path=tex.GetTexture and tex:GetTexture()
  if not path or path=="" then tex:SetTexture("Interface\\Icons\\Ability_Rogue_SliceDice") tex:SetTexCoord(0.08,0.92,0.08,0.92) end
end
function G.frameStyle(f,alpha)
  f:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1,insets={left=1,right=1,top=1,bottom=1}})
  f:SetBackdropColor(0.055,0.05,0.045,alpha or 0.97)
  f:SetBackdropBorderColor(G.EDGE[1],G.EDGE[2],G.EDGE[3],1)
end
function G.boxStyle(f,bg,edge)
  f:SetBackdrop({bgFile=WHITE,edgeFile=WHITE,edgeSize=1,insets={left=1,right=1,top=1,bottom=1}})
  f:SetBackdropColor(0,0,0,bg or 0.6)
  f:SetBackdropBorderColor(GOLD[1],GOLD[2],GOLD[3],edge or 0.6)
end
function G.label(parent,text,template,color)
  local fs=parent:CreateFontString(nil,"OVERLAY",template or "GameFontNormal")
  fs:SetJustifyH("LEFT")
  fs:SetText(text or "")
  if color then fs:SetTextColor(color[1],color[2],color[3]) end
  return fs
end
local function text(parent,x,y)
  local f=parent:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")
  f:SetPoint("TOPLEFT",parent,"TOPLEFT",x,y)
  return f
end
G.text=text
-- A Blizzard panel button, widened when its label needs more room.
function G.button(parent,label,w,h,fn)
  local b=CreateFrame("Button",G.uniqueName("Button"),parent,"UIPanelButtonTemplate")
  b:SetWidth(w) b:SetHeight(h or 22)
  b:SetText(label)
  local tw=b.GetTextWidth and b:GetTextWidth()
  if type(tw)=="number" and tw+16>w then b:SetWidth(tw+16) end
  if fn then b:SetScript("OnClick",fn) end
  return b
end
function G.check(parent,label,template,color)
  local c=CreateFrame("CheckButton",G.uniqueName("Check"),parent,"UICheckButtonTemplate")
  c:SetWidth(24) c:SetHeight(24)
  c.label=G.label(parent,label,template or "GameFontHighlight",color)
  c.label:SetPoint("LEFT",c,"RIGHT",2,1)
  return c
end
function G.slider(parent,lo,hi,step,w)
  local name=G.uniqueName("Slider")
  local s=CreateFrame("Slider",name,parent,"OptionsSliderTemplate")
  s:SetOrientation("HORIZONTAL") s:SetMinMaxValues(lo,hi) s:SetValueStep(step)
  s:SetWidth(w) s:SetHeight(16)
  for _,part in ipairs({"Low","High","Text"}) do
    local fs
    if getglobal then fs=getglobal(name..part) else fs=_G[name..part] end -- the 1.12 client reads globals with getglobal
    if fs then fs:SetText("") end
  end
  return s
end
-- A visible text field: an EditBox draws nothing by itself.
function G.field(parent,w,h,limit,font)
  local f=CreateFrame("EditBox",G.uniqueName("Field"),parent)
  f:SetWidth(w) f:SetHeight(h or 22)
  f:SetFontObject(font or GameFontHighlightSmall) f:SetAutoFocus(false)
  f:SetMaxLetters(limit) if f.SetTextInsets then f:SetTextInsets(6,6,0,0) end
  G.boxStyle(f)
  f:SetScript("OnEscapePressed",function() f:ClearFocus() end)
  f:SetScript("OnEnterPressed",function() f:ClearFocus() end)
  return f
end
-- Window header: logo, gold title, small amber tag, muted subtitle, close X and a gold divider at 64 px.
function G.header(f,title,tag)
  local logo=f:CreateTexture(nil,"ARTWORK")
  logo:SetWidth(40) logo:SetHeight(40) logo:SetPoint("TOPLEFT",f,"TOPLEFT",14,-12)
  G.setLogo(logo)
  local name=G.label(f,title,"GameFontNormalLarge",GOLD)
  name:SetPoint("TOPLEFT",logo,"TOPRIGHT",10,-3)
  if tag then
    local t=G.label(f,tag,"GameFontNormalSmall",{1,0.6,0.1})
    t:SetPoint("LEFT",name,"RIGHT",6,-1)
  end
  local sub=G.label(f,"","GameFontHighlightSmall",G.MUTED)
  sub:SetPoint("TOPLEFT",name,"BOTTOMLEFT",0,-4)
  local close=CreateFrame("Button",G.uniqueName("Close"),f,"UIPanelCloseButton")
  close:SetPoint("TOPRIGHT",f,"TOPRIGHT",-2,-2)
  close:SetScript("OnClick",function() f:Hide() end)
  local line=f:CreateTexture(nil,"ARTWORK")
  line:SetTexture(G.EDGE[1],G.EDGE[2],G.EDGE[3],0.6) line:SetHeight(1)
  line:SetPoint("TOPLEFT",f,"TOPLEFT",10,-64) line:SetPoint("TOPRIGHT",f,"TOPRIGHT",-10,-64)
  return name,sub,close
end
