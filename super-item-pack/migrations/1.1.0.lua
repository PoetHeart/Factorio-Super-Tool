-- Change only the unlock of future haulers. Do not touch deployed robots or their cargo.
for _,f in pairs(game.forces) do
  local r=f.recipes["sip-hauler"]
  if r then r.enabled=f.technologies.logistics.researched end
end

-- An even-size building placed on the old odd grid would still obstruct three rows.
-- Move the existing entity (and its inventory) within its old footprint. Prefer the
-- corner which keeps the most existing inserter endpoints; ties go north-west.
local function align(e)
  local p=e.position
  if p.x%1==0 and p.y%1==0 then return end
  local endpoints={}
  for _,arm in pairs(e.surface.find_entities_filtered{position=p,radius=4,type="inserter",force=e.force}) do
    for _,q in ipairs({arm.pickup_position,arm.drop_position}) do
      if math.abs(q.x-p.x)<1.5 and math.abs(q.y-p.y)<1.5 then endpoints[#endpoints+1]=q end
    end
  end
  local options={}
  for y=math.floor(p.y),math.ceil(p.y) do for x=math.floor(p.x),math.ceil(p.x) do
    local score=0
    for _,q in ipairs(endpoints) do if math.abs(q.x-x)<1 and math.abs(q.y-y)<1 then score=score+1 end end
    options[#options+1]={x=x,y=y,score=score}
  end end
  table.sort(options,function(a,b)
    if a.score~=b.score then return a.score>b.score end
    if a.y~=b.y then return a.y<b.y end
    return a.x<b.x
  end)
  for _,q in ipairs(options) do if e.teleport({q.x,q.y}) then return end end
  log("Could not align legacy super furnace at "..p.x..","..p.y.."; left intact.")
end
for _,sf in pairs(game.surfaces) do
  for _,e in pairs(sf.find_entities_filtered{name="sip-instant-furnace"}) do align(e) end
  for _,g in pairs(sf.find_entities_filtered{name="entity-ghost",ghost_name="sip-instant-furnace"}) do align(g) end
end
