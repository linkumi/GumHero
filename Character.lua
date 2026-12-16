local G=GumHero
local slots={"head","neck","shoulder","","chest","waist","legs","feet","wrist","hands","finger1","finger2","trinket1","trinket2","back","mainhand","offhand","ranged"}
local poisons={"Instant Poison VI","Deadly Poison IV","Deadly Poison V","Dissolvent Poison II","Corrosive Poison II","Corrosive Poison","Agitating Poison","Elemental Sharpening Stone"}
local scanner=CreateFrame("GameTooltip","GumHeroGearScan",UIParent,"GameTooltipTemplate")
local function scan(slot)
  scanner:SetOwner(UIParent,"ANCHOR_NONE")
  scanner:ClearLines()
  scanner:SetInventoryItem("player",slot)
  local poison=""
  local text=""
  for j=2,math.min(30,scanner:NumLines()) do
    local f=getglobal("GumHeroGearScanTextLeft"..j)
    local line=f and f:GetText()
    if line then
      if slot==16 or slot==17 then
        for _,id in ipairs(poisons) do
          if string.sub(line,1,string.len(id))==id and (line==id or string.find(line,"(",1,true)) then
            poison=string.lower(string.gsub(id," ","_")) break
          end
        end
      end
      for _,name in ipairs(G.enchants[slots[slot]] or {}) do
        if line==name.text then text=name.id end
      end
    end
  end
  scanner:Hide()
  return poison,text
end
-- Talent ranks for the export. The full build refreshes them through G.scanBook (State.lua); the exporter-only
-- build does not load State.lua and reads them here.
local function talentRanks()
  local ranks={}
  for tab=1,3 do
    local ok,n=pcall(GetNumTalents,tab)
    for i=1,(ok and tonumber(n) or 0) do
      local fine,_,_,row,col,rank=pcall(GetTalentInfo,tab,i)
      local id=fine and row and col and G.talents[tab.."-"..row.."-"..col]
      if id then ranks[id]=rank or 0 end
    end
  end
  return ranks
end
function G.character()
  if G.scanBook then G.scanBook() else G.ranks=talentRanks() end
  local race,token=UnitRace("player")
  local r=string.lower(string.gsub(token or race," ","_"))
  if r=="nightelf" then r="night_elf" elseif r=="highelf" then r="high_elf" elseif r=="scourge" then r="undead" end
  local code={"GUMCHAR1!",r,tostring(UnitLevel("player"))}
  for i,slot in ipairs(slots) do
    if slot~="" then
      local link=GetInventoryItemLink("player",i)
      local _,_,id,enchant=string.find(link or "","item:(%d+):(%d+)")
      local poison,text="",""
      if id then poison,text=scan(i) end
      table.insert(code,slot..","..(id or "0")..","..(enchant or "0")..","..text..","..poison)
    end
  end
  for id,rank in pairs(G.ranks) do if rank>0 then table.insert(code,"t,"..id..","..rank) end end
  return table.concat(code,";")
end
function G.characterLink(code)
  return "https://combatgum.app/rogue#import="..(code or G.character())
end
