local N=require("names")
local D={}
local dirs={[0]={0,-1},[4]={1,0},[8]={0,1},[12]={-1,0}}
local types={"container","logistic-container","infinity-container","transport-belt","underground-belt","splitter","lane-splitter","linked-belt"}
local receiver={};for _,v in ipairs(types) do receiver[v]=true end
local function valid(e) return e and e.valid end
local function clear_art(f)
  if valid(f.art) then f.art.destroy() end
  f.art=nil
end
local function release(f)
  local c=f.key and storage.drill_claims[f.key]
  if c then c.count=c.count-f.count; if c.count<=0 then storage.drill_claims[f.key]=nil end end
  f.key=nil
end
local function ground(sf,x,y,f)
  if sf.get_tile(x,y).collides_with("water_tile") then return 0 end
  local count,existing=0,nil
  for _,v in ipairs(sf.find_entities_filtered{area={{x+.04,y+.04},{x+.96,y+.96}}}) do
    if v.type=="item-entity" then
      local p,s=v.position,v.stack
      if math.floor(p.x)==x and math.floor(p.y)==y and s.valid_for_read then
        if s.name~=f.name or s.quality.name~=f.quality then return 0 end
        count=count+s.count; existing=v
      end
    elseif v.name~=N.buffer and (v.type=="tree" or v.type=="cliff" or v.type=="simple-entity" or v.prototype.is_building) then
      return 0
    end
  end
  return math.max(0,prototypes.item[f.name].stack_size-count),existing
end
local function reserve(r,f)
  local p,dir=r.port,dirs[r.dir];local dx,dy=dir[1],dir[2]
  for i=0,8 do
    local n=(r.cursor+i)%9
    local x=math.floor(p.x)+dx*math.floor(n/3)-dy*(n%3-1)
    local y=math.floor(p.y)+dy*math.floor(n/3)+dx*(n%3-1)
    local key=r.surface.index.."/"..x.."/"..y;local c=storage.drill_claims[key]
    if not c or (c.name==f.name and c.quality==f.quality) then
      local room=ground(r.surface,x,y,f)-(c and c.count or 0)
      if room>=f.count then
        storage.drill_claims[key]={name=f.name,quality=f.quality,count=(c and c.count or 0)+f.count}
        r.cursor=(n+1)%9; f.x,f.y,f.key=x,y,key
        return true
      end
    end
  end
end
local function launch(r,f,tick)
  if not reserve(r,f) then return false end
  f.start=tick; f.from={x=r.port.x,y=r.port.y};f.finish=tick+14
  f.art=rendering.draw_sprite{sprite="item/"..f.name,surface=r.surface,target=f.from,
    sprite_width=.30,sprite_height=.30,render_layer="air-object"}
  return true
end
local function land(r,f)
  local room,stack=ground(r.surface,f.x,f.y,f)
  if room<f.count then return false end
  if stack then stack.stack.count=stack.stack.count+f.count
  else
    local made=r.surface.create_entity{name="item-on-ground",position={f.x+.5,f.y+.5},
      stack={name=f.name,quality=f.quality,count=f.count}}
    if not made then return false end
    made.to_be_looted=true
  end
  return true
end
local function handoff(e,f,port)
  if not valid(e) then return 0 end
  if e.type=="container" or e.type=="logistic-container" or e.type=="infinity-container" then
    local inv=e.get_inventory(defines.inventory.chest)
    local n=math.min(f.count,inv.get_insertable_count{name=f.name,quality=f.quality})
    return n>0 and inv.insert{name=f.name,quality=f.quality,count=n} or 0
  end
  local first=1
  if e.type=="splitter" then
    local dir=dirs[e.direction];local pos=e.position
    if dir and (port.x-pos.x)*(-dir[2])+(port.y-pos.y)*dir[1]>0 then first=defines.transport_line.secondary_left_line end
  end
  for i=first,first+1 do
    local line=e.get_transport_line(i)
    if line and line.valid and line.insert_at_back{name=f.name,quality=f.quality,count=1} then return 1 end
  end
  return 0
end
local function configure(r)
  local e=r.entity;local port=e.drop_position
  local location={x=math.floor(port.x)+.5,y=math.floor(port.y)+.5}
  if not valid(r.buf) or r.buf.surface~=e.surface or r.buf.position.x~=location.x or r.buf.position.y~=location.y then
    local old=r.buf
    r.buf=assert(e.surface.create_entity{name=N.buffer,position=location,force=e.force,create_build_effect_smoke=false})
    r.buf.destructible=false;r.buf.operable=false;r.buf.minable_flag=false
    if valid(old) then
      r.buf.get_inventory(defines.inventory.chest)[1].swap_stack(old.get_inventory(defines.inventory.chest)[1])
      old.destroy()
    end
    for _,f in ipairs(r.jobs) do release(f);clear_art(f);f.finish=nil end
  end
  r.pos,r.surface,r.dir,r.port=e.position,e.surface,e.direction,port
  local native=e.drop_target
  r.target=nil
  if valid(native) and native.name~=N.buffer and receiver[native.type] and native.force==e.force then r.target=native
  else
    for _,v in ipairs(e.surface.find_entities_filtered{position=location,type=types,force=e.force}) do
      if v.name~=N.buffer then r.target=v;break end
    end
  end
  e.drop_target=r.target or r.buf
  r.dirty=false;r.wake=0
end
function D.init()
  storage.drills=storage.drills or {};storage.drill_regs=storage.drill_regs or {};storage.drill_claims=storage.drill_claims or {}
end
function D.add(e)
  if storage.drills[e.unit_number] then return end
  local r={entity=e,jobs={},cursor=0,reg=script.register_on_object_destroyed(e),wake=0}
  storage.drills[e.unit_number]=r;storage.drill_regs[r.reg]=e.unit_number
  configure(r)
end
function D.touch(e)
  if not receiver[e.type] or e.name==N.buffer or not next(storage.drills) then return end
  for _,d in ipairs(e.surface.find_entities_filtered{position=e.position,radius=5,name=N.drill}) do
    local r=storage.drills[d.unit_number];if r then r.dirty=true end
  end
end
local function freeze(r,on)
  if r.blocked~=on then
    r.blocked=on;r.entity.disabled_by_script=on
    r.entity.custom_status=on and {diode=defines.entity_status_diode.yellow,label={r.target and "sip.receiver-full" or "sip.ground-full"}} or nil
  end
end
function D.update(tick)
  for id,r in pairs(storage.drills) do
    local e=r.entity
    if valid(e) then
      local target=e.drop_target
      if r.dirty or r.dir~=e.direction or not valid(r.buf) or (r.target and not r.target.valid) or
        target~=(r.target or r.buf) or (tick+id)%120==0 then configure(r) end
      if r.target and not r.target.valid then r.target=nil end
      local blocked=false
      for i=#r.jobs,1,-1 do
        local f=r.jobs[i]
        if f.finish and tick<f.finish then
          local t=(tick-f.start)/14
          if valid(f.art) then f.art.target={f.from.x+(f.x+.5-f.from.x)*t,f.from.y+(f.y+.5-f.from.y)*t-3*t*(1-t)} end
        else
          clear_art(f)
          if r.target then
            release(f);f.finish=nil; f.count=f.count-handoff(r.target,f,r.port)
            if f.count==0 then table.remove(r.jobs,i) else blocked=true end
          elseif f.finish then
            release(f);f.finish=nil
            if land(r,f) then table.remove(r.jobs,i) else blocked=true end
          elseif tick>=r.wake and launch(r,f,tick) then
            -- A previously obstructed landing is now available.
          else blocked=true end
        end
      end
      local inv=r.buf.get_inventory(defines.inventory.chest);local s=inv[1]
      if s.valid_for_read then
        if tick<r.wake then blocked=true
        else
          local f={name=s.name,quality=s.quality.name,count=1}
          local n=0
          if r.target then f.count=s.count;n=handoff(r.target,f,r.port)
          elseif launch(r,f,tick) then r.jobs[#r.jobs+1]=f;n=1 end
          if n>0 then s.count=s.count-n else blocked=true end
        end
      end
      if blocked and tick>=r.wake then r.wake=tick+12 end
      freeze(r,blocked)
    end
  end
end
function D.remove(id,inv)
  local r=storage.drills[id];if not r then return end
  local function refund(name,quality,n)
    if inv and inv.valid then n=n-inv.insert{name=name,quality=quality,count=n} end
    if n>0 and valid(r.surface) then r.surface.spill_item_stack{position=r.pos,stack={name=name,quality=quality,count=n},enable_looted=true,allow_belts=false} end
  end
  if valid(r.buf) then local s=r.buf.get_inventory(defines.inventory.chest)[1]
    if s.valid_for_read then refund(s.name,s.quality.name,s.count);s.clear() end;r.buf.destroy() end
  for _,f in ipairs(r.jobs) do release(f);clear_art(f);refund(f.name,f.quality,f.count) end
  storage.drill_regs[r.reg]=nil;storage.drills[id]=nil
end
return D
