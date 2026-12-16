-- Only the current target's live loss of HP feeds time-left decisions.
-- Raw HP and percentage-only clients share the same ratio. Never blend scales.
local G=GumHero
local inFight=false
local previous,previousTime,maximum,rate,latest,lastLoss
function G.resetTarget()
  previous=nil previousTime=nil maximum=nil rate=nil latest=nil lastLoss=nil
end
function G.onFight(e)
  if e=="PLAYER_REGEN_DISABLED" or e=="PLAYER_REGEN_ENABLED" then
    inFight=e=="PLAYER_REGEN_DISABLED"
    G.resetTarget()
  end
end
function G.health(s)
  local h,m,pct,kind=GumClientProbe.health()
  s.rawHP=h s.rawMaxHP=m s.hp=pct s.hpScale=kind
  s.left=nil s.source.left=nil s.lossPerSecond=nil
  if pct then s.source.hp="observed" end
  if not pct or pct<=0 or not inFight then G.resetTarget() return end
  local t=s.now
  if m~=maximum or (latest and h>latest) or (lastLoss and t-lastLoss>=3) then
    G.resetTarget()
  end
  if not previous then
    maximum=m previous=h previousTime=t latest=h
    return
  end
  if h<latest then lastLoss=t end
  latest=h
  local dt=t-previousTime
  if dt>=2 then
    local recent=(previous-h)/dt
    if recent>0 then
      rate=rate and 0.65*rate+0.35*recent or recent
    else
      rate=nil
    end
    previous=h previousTime=t
  end
  if rate and rate>0 then
    s.left=h/rate
    s.source.left="live HP loss"
    if m>100 then s.lossPerSecond=rate end
  end
end
