-- This is both a deterministic in-flight checkpoint and the graphical-client preview scene.
local first=true
local function sum(s)
  local left,ground=0,0
  for _,v in ipairs(s.ores) do if v.valid then left=left+v.amount end end
  for _,v in ipairs(s.sf.find_entities_filtered{type="item-entity",area={{-17,-15},{17,16}}}) do ground=ground+v.stack.count end
  return left,ground
end
local function scene(s)
  s.sf=game.create_surface("sip-drill-gallery",{default_enable_all_autoplace_controls=false})
  local sf=s.sf;sf.generate_with_lab_tiles=true;sf.request_to_generate_chunks({0,0},2);sf.force_generate_chunk_requests()
  sf.always_day=true
  local tiles={}
  for y=-24,24 do for x=-30,30 do
    local rock=(x*x+3*y*y+7*x*y)%11
    local n=rock<3 and "grass-2" or "grass-1"
    if math.abs(x)<2 or y==0 or y==1 then n="stone-path" end
    tiles[#tiles+1]={name=n,position={x,y}}
  end end
  sf.set_tiles(tiles)
  local function make(n,x,y,dir,extra)
    local spec={name=n,position={x,y},force="player",direction=dir or 0,raise_built=true}
    for k,v in pairs(extra or {}) do spec[k]=v end
    return assert(sf.create_entity(spec),n)
  end
  s.ores={};s.drills={};s.initial=0
  for _,v in ipairs({{-4,-3,0,"iron-ore"},{4,-3,4,"copper-ore"},{-4,4,12,"coal"},{4,4,8,"stone"}}) do
    local x,y,dir,kind=table.unpack(v)
    for _,d in ipairs({{0,0},{-1,-1},{0,-1},{-1,0},{1,0},{0,1},{-2,0},{1,-1}}) do
      s.ores[#s.ores+1]=make(kind,x+d[1]+.5,y+d[2]+.5,0,{amount=7,force="neutral"})
      s.initial=s.initial+7
    end
    s.drills[#s.drills+1]=make("sip-twin-drill",x,y,dir)
  end
  make("substation",0,0)
  local p=make("electric-energy-interface",0,-7);p.electric_interface_mode=defines.electric_interface_mode.primary_output
  p.power_production=100000;p.energy=10000000
  local tower=make("sip-gun-turret",16,9);tower.get_inventory(defines.inventory.turret_ammo)[1].set_stack{name="firearm-magazine",count=9}
  tower.get_inventory(defines.inventory.turret_ammo)[1].ammo=4
  s.tower=assert(remote.call("super-item-pack","set_turret_range",tower,66))
end
script.on_event(defines.events.on_tick,function(e)
  local s=storage;if not s.sf then scene(s) end
  if first then
    first=false
    if script.test_arg=="drill-reload" then
      local left,ground=sum(s)
      assert(s.saved and ground+left<s.initial,"no real items in flight")
      assert(s.tower.name=="sip-gun-turret-66" and s.tower.get_inventory(defines.inventory.turret_ammo)[1].ammo==4,"turret save state")
      log("SIP-QA reopened spray checkpoint with "..(s.initial-ground-left).." mined ore not yet on ground")
    end
  end
  if not s.saved and e.tick>=24 then
    local left,ground=sum(s)
    if s.initial-left-ground>0 then s.saved=e.tick;game.server_save("sip-spray");log("SIP-QA saving airborne ore") end
  elseif s.saved and script.test_arg=="drill-reload" then
    if e.tick>s.saved+470 then
      local left,ground=sum(s);assert(left==0 and ground==s.initial,("ore balance %d/%d/%d"):format(left,ground,s.initial))
      log("SIP-QA PASS drill reload all "..ground.." ore recovered; range and partially used magazine preserved")
      script.finish_test(true)
    end
  elseif s.saved and not game.is_multiplayer() then
    local phase=e.tick-s.saved
    if phase==5 or phase==17 or phase==30 then
      game.take_screenshot{surface=s.sf,position={.1,.15},zoom=1.55,resolution={1100,790},daytime=0,
        show_gui=false,show_entity_info=false,anti_alias=true,force_render=true,path=("sip-gallery/drills-%02d.png"):format(phase)}
    end
  end
end)
