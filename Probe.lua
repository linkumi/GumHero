-- Local, anonymous capture. No unit names, chat or raw combat messages.
local G = GumHero
function G.probe(s)
  if not G.recording then return end
  local line = string.format("%.2f E:%s CP:%s GCD:%.2f HP:%s TTD:%s", s.now-G.recording,
    tostring(s.energy), tostring(s.cp), s.gcd, tostring(s.hp), tostring(s.left))
  line=line.." raw="..tostring(s.rawHP).."/"..tostring(s.rawMaxHP)
  for id, left in pairs(s.auras) do
    if left > 0 then line = line .. " " .. id .. "=" .. string.format("%.1f",left) end
  end
  local action = G.pick(s,G.lines)
  line = line .. " > " .. (action and action.id or "wait")
  -- Snapshots and compiled lines are replaced on each read/edit. Retain the
  -- originals only for the current session. Keep copied output within the box.
  if table.getn(G.trace) >= 150 then table.remove(G.trace,1) table.remove(G.frames,1) end
  table.insert(G.frames,{state=s,lines=G.lines,id=action and action.id})
  table.insert(G.trace,line)
end

function G.replay()
  local total,bad=0,0
  for _,frame in ipairs(G.frames or {}) do
    local action=G.pick(frame.state,frame.lines)
    if (action and action.id)~=frame.id then bad=bad+1 end
    total=total+1
  end
  return total,bad
end

function G.caps(s)
  local ver, build = G.read(GetBuildInfo)
  local lines = {"Gum Hero " .. G.VERSION .. " - " .. tostring(ver or "unknown client") .. " " .. tostring(build or "") .. " - " .. GumClientProbe.luaVersion(),
    "UnitHealth / UnitHealthMax = "..tostring(s.rawHP).."/"..tostring(s.rawMaxHP).." ("..s.hpScale..")",
    "Use /gumprobe for raw client results or /gumprobe start to capture one target."}
  for _,k in ipairs({"energy","cap","cp","hp","left","gcd","tick"}) do
    table.insert(lines,k .. " = " .. tostring(s[k] or "unavailable") .. " " .. (s.source[k] or ""))
  end
  for id in pairs(G.auras) do
    table.insert(lines,id .. " = " .. (s.source[id] or "unknown"))
  end
  for id in pairs(G.costs) do
    table.insert(lines,id .. " = " .. (G.book[id] and "learned" or "unmapped / unlearned"))
  end
  return table.concat(lines,"\n")
end
