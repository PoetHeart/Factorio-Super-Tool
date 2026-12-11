local N=require("names")
local util=require("util")
local copy=table.deepcopy
local function scale_graphics(obj,f,seen)
  if type(obj)~="table" or seen[obj] then return end
  seen[obj]=true
  if obj.filename or obj.filenames or obj.stripes then obj.scale=(obj.scale or 1)*f end
  for _,k in ipairs({"shift","position"}) do
    local p=obj[k]
    if type(p)=="table" and type(p[1])=="number" and type(p[2])=="number" then
      obj[k]={p[1]*f,p[2]*f}
    end
  end
  for k,v in pairs(obj) do if k~="shift" and k~="position" then scale_graphics(v,f,seen) end end
end
local function footprint(p,ref,w,h)
  p.collision_box,p.selection_box=copy(ref.collision_box),copy(ref.selection_box)
  p.tile_width,p.tile_height=w,h
end
return function(register,icon,tint)
  local ice={.49,.94,.88}
  local gold={1,.76,.35}
  local f=data.raw.furnace[N.furnace]
  footprint(f,data.raw.furnace["stone-furnace"],2,2)
  scale_graphics(f.graphics_set,2/3,{})
  scale_graphics(f.water_reflection,2/3,{})
  f.circuit_connector=copy(data.raw.furnace["stone-furnace"].circuit_connector or f.circuit_connector)
  local gen=data.raw["burner-generator"][N.generator]
  footprint(gen,data.raw["solar-panel"]["solar-panel"],3,3)
  scale_graphics(gen.animation,.60,{})
  for _,sm in pairs(gen.burner.smoke or {}) do
    for _,k in ipairs({"north_position","east_position","south_position","west_position"}) do
      if sm[k] then sm[k]={sm[k][1]*.6,sm[k][2]*.6} end
    end
  end
  for _,spec in ipairs({{f,2,2/3},{gen,3,.6}}) do
    local owner,size,scale=spec[1],spec[2],spec[3]
    local remnants=copy(data.raw.corpse[owner.corpse])
    remnants.localised_name={"entity-name."..owner.corpse}
    remnants.name=owner.name.."-remnants";remnants.tile_width=size;remnants.tile_height=size
    remnants.selection_box=copy(owner.selection_box)
    scale_graphics(remnants.animation,scale,{})
    data:extend({remnants});owner.corpse=remnants.name
  end
  local function clone(kind,base,name,color)
    local p=copy(data.raw[kind][base])
    p.name,p.minable=name,{mining_time=.15,result=name}
    p.icon,p.icons=nil,icon(base,color)
    p.next_upgrade,p.factoriopedia_simulation=nil,nil
    return p
  end
  local belt=clone("transport-belt","express-transport-belt",N.belt,ice)
  local ug=clone("underground-belt","express-underground-belt",N.underground,ice)
  local split=clone("splitter","express-splitter",N.splitter,ice)
  belt.related_underground_belt=N.underground
  ug.max_distance=12
  for _,b in ipairs({belt,ug,split}) do
    b.speed=.1875
    tint(b.belt_animation_set,ice)
    tint(b.structure,ice); tint(b.structure_patch,ice)
  end
  local pole=clone("electric-pole","small-electric-pole",N.pole,gold)
  pole.supply_area_distance=32.5
  pole.maximum_wire_distance=64; tint(pole.pictures,gold)
  local arm=clone("inserter","bulk-inserter",N.arm,gold)
  arm.rotation_speed=.08; arm.extension_speed=.2; arm.stack_size_bonus=15
  arm.uses_inserter_stack_size_bonus=false; arm.wait_for_full_hand=false
  for _,k in ipairs({"platform_picture","hand_base_picture","hand_closed_picture","hand_open_picture"}) do tint(arm[k],gold) end
  local drill=clone("mining-drill","electric-mining-drill",N.drill,gold)
  footprint(drill,data.raw["mining-drill"]["burner-mining-drill"],2,2)
  drill.fast_replaceable_group=nil
  drill.icons={{icon="__super-item-pack__/graphics/drill/icon.png",icon_size=64}}
  drill.mining_speed=10; drill.energy_usage="360kW"; drill.resource_searching_radius=4.49
  drill.resource_searching_offset={.5,.5}; drill.vector_to_place_result={-.35,-1.3}
  drill.use_mirroring=false; drill.module_slots=0; drill.allowed_effects={}
  drill.water_reflection=nil;drill.integration_patch=nil;drill.corpse="burner-mining-drill-remnants"
  drill.input_fluid_box.pipe_connections={{direction=defines.direction.west,position={-.5,.5}},
    {direction=defines.direction.east,position={.5,.5}},{direction=defines.direction.south,position={-.5,.5}}}
  local frames,idle={},{}
  for _,d in ipairs({"north","east","south","west"}) do
    local sheet={filename="__super-item-pack__/graphics/drill/"..d..".png",width=256,height=256,
      line_length=6,frame_count=24,animation_speed=1/3,scale=.36,shift={0,-23*.36/32}}
    frames[d]=sheet;idle[d]=copy(sheet);idle[d].frame_count=1;idle[d].line_length=1;idle[d].repeat_count=24
  end
  drill.graphics_set={animation=frames,idle_animation=idle,animation_progress=1}
  -- The parent has a full 3x3 alternate animation for acid mining. Both modes use our 2x2 rig.
  drill.wet_mining_graphics_set=copy(drill.graphics_set)
  drill.graphics_set_flipped=nil;drill.wet_mining_graphics_set_flipped=nil
  drill.circuit_connector=copy(data.raw["mining-drill"]["burner-mining-drill"].circuit_connector or drill.circuit_connector)
  local buf={type="container",name=N.buffer,hidden=true,hidden_in_factoriopedia=true,
    icon="__base__/graphics/icons/wooden-chest.png",max_health=1,inventory_size=1,
    flags={"placeable-off-grid","not-on-map","not-blueprintable","not-deconstructable","not-flammable",
           "not-upgradable","hide-alt-info","no-automated-item-removal","no-automated-item-insertion"},
    selectable_in_game=false,collision_box={{-.08,-.08},{.08,.08}},collision_mask={layers={}},
    selection_box={{0,0},{0,0}},picture=util.empty_sprite()}
  data:extend({belt,ug,split,pole,arm,drill,buf})
  register(belt,"z-a",{{"iron-ore",2},{"copper-ore",1}},4,"belt",100)
  register(ug,"z-b",{{"iron-ore",6},{"stone",4},{"copper-ore",2}},2,"belt")
  register(split,"z-c",{{"iron-ore",8},{"copper-ore",4}},1,"belt")
  register(pole,"z-d",{{"wood",1}},10,"energy-pipe-distribution")
  register(arm,"z-e",{{"iron-ore",4},{"copper-ore",2}},1,"inserter")
  register(drill,"e",{{"iron-ore",16},{"copper-ore",8},{"stone",8}})
  for range=6,120,6 do
    local name=range==18 and N.tower or N.tower.."-"..range
    local p=clone("ammo-turret","gun-turret",name,ice)
    p.localised_name={"entity-name."..N.tower};p.localised_description={"entity-description."..N.tower}
    p.minable.result=N.tower; p.placeable_by={item=N.tower,count=1}
    p.attack_parameters.range=range;p.fast_replaceable_group="sip-turret-range"
    p.hidden_in_factoriopedia=range~=18
    if range~=18 then p.factoriopedia_alternative=N.tower end
    tint(p.graphics_set,ice)
    data:extend({p})
    if range==18 then register(p,"z-f",{{"iron-ore",12},{"copper-ore",6},{"stone",4}},1,"turret") end
  end
end
