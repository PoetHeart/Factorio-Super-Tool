local C=defines.inventory
local D,T,B,U,S,P,A="sip-twin-drill","sip-gun-turret","sip-ore-belt","sip-ore-underground","sip-ore-splitter","sip-long-pole","sip-batch-inserter"
local R="sip-hauler"
-- Exercise the exact GUI callback with actual in-game buttons. Route writes to the
-- release mod's own storage even though this copy of the callback runs in the scenario.
local ui=require("__super-item-pack__/scripts/turret")
ui.set=function(entity,n) return remote.call("super-item-pack","set_turret_range",entity,n) end
local function ck(x,m) assert(x,m.." at tick "..game.tick);return x end
local function eq(x,y,m) ck(x==y,m.." expected "..tostring(y).." got "..tostring(x)) end
local function note(x) log("SIP-QA "..x) end
local function make(n,x,y,dir,force,extra)
  local t={name=n,position={x,y},direction=dir or 0,force=force or "player",raise_built=true}
  for k,v in pairs(extra or {}) do t[k]=v end
  return ck(storage.sf.create_entity(t),"create "..n)
end
local function power(x,y)
  make("substation",x+6,y+4)
  local p=make("electric-energy-interface",x+7,y+7);p.electric_interface_mode=defines.electric_interface_mode.primary_output
  p.power_production=200000;p.output_flow_limit=200000;p.energy=10000000
end
local function mine(x,y,dir,amount,kind)
  local deposit=make(kind or "iron-ore",x+.5,y+.5,0,"neutral",{amount=amount})
  local d=make(D,x,y,dir);return {e=d,ore=deposit,p=d.drop_position,dir=dir,amount=amount}
end
local function cells(m)
  local a={};local dx,dy=0,-1
  if m.dir==4 then dx,dy=1,0 elseif m.dir==8 then dx,dy=0,1 elseif m.dir==12 then dx,dy=-1,0 end
  for f=0,2 do for i=-1,1 do a[#a+1]={x=math.floor(m.p.x)+.5+dx*f-dy*i,y=math.floor(m.p.y)+.5+dy*f+dx*i} end end
  return a
end
local function drops(x,y,rad)
  local n=0;for _,e in pairs(storage.sf.find_entities_filtered{type="item-entity",position={x,y},radius=rad or 6}) do n=n+e.stack.count end;return n
end
local function change(e,n) return ck(remote.call("super-item-pack","set_turret_range",e,n),"set turret range "..n) end
local function ammo(e) return e.get_inventory(C.turret_ammo)[1] end
local function victim(range)
  if storage.victim and storage.victim.valid then storage.victim.destroy() end
  storage.victim=make("gun-turret",80+range,85,0,"enemy");storage.shots={}
end
local function fired(label)
  local hits=storage.shots;ck(#hits>=3,label.." hits "..#hits)
  local dmg=hits[1].d
  for i=2,#hits do eq(hits[i].d,dmg,label.." uniform damage");eq(hits[i].t-hits[i-1].t,6,label.." shot interval") end
  return dmg
end
local function setup()
  local s=storage;s.sf=game.create_surface("sip-expansion-test",{default_enable_all_autoplace_controls=false})
  s.sf.generate_with_lab_tiles=true;s.sf.request_to_generate_chunks({60,72},6);s.sf.force_generate_chunk_requests()
  local p=game.get_player(1);if not p.character then p.create_character() end;p.teleport({63,75},s.sf)
  local specs={{B,1,1},{U,1,1},{S,2,1},{P,1,1},{A,1,1},{D,2,2},{T,2,2},
    {"sip-instant-furnace",2,2},{"sip-instant-assembler",3,3},{"sip-coal-generator",3,3}}
  for _,z in ipairs(specs) do local proto=prototypes.entity[z[1]]
    eq(proto.tile_width,z[2],z[1].." width");eq(proto.tile_height,z[3],z[1].." height")
    ck(p.force.recipes[z[1]].enabled,"starter "..z[1])
  end
  ck(not p.force.recipes[R].enabled,"Logistics required")
  local inv=p.get_main_inventory();inv.clear();inv.insert{name="wood",count=1}
  eq(p.begin_crafting{recipe=P,count=1},1,"one wood")
  for _,n in ipairs({B,U,S}) do eq(prototypes.entity[n].belt_speed*480,90,"belt speed") end
  eq(prototypes.entity[U].max_underground_distance,12,"underground reach")
  local a=make(P,0.5,130.5);local b=make(P,64.5,130.5)
  eq(a.electric_network_id,b.electric_network_id,"64 tiles connected")
  local c=make(P,.5,204.5);local d=make(P,65.5,204.5)
  ck(c.electric_network_id~=d.electric_network_id,"65 tiles disconnected")
  s.under=make(U,0.5,45.5,4,nil,{type="input"});s.under2=make(U,12.5,45.5,4,nil,{type="output"})
  s.split=make(S,18,45.5,0);s.split.splitter_input_priority="left";s.split.splitter_output_priority="right"
  s.track={};for i=0,45 do local b=make(B,i+.5,-25.5,4);s.track[i]=b end
  for i=0,23 do for line=1,2 do for j=0,3 do s.track[i].get_transport_line(line).force_insert_at(.125+j*.25,{name="copper-ore",count=1}) end end end
  s.dr={};for i=0,3 do local x=i*16;s.dr[i+1]=mine(x,0,i*4,18);power(x,0) end
  s.ch=mine(0,25,0,300);s.chest=make("steel-chest",s.ch.p.x,s.ch.p.y);power(0,25)
  s.bd=mine(20,25,4,18);s.belts={}
  for i=0,8 do s.belts[i+1]=make(B,math.floor(s.bd.p.x)+i+.5,math.floor(s.bd.p.y)+.5,4) end;power(20,25)
  s.full=mine(48,25,8,100);power(48,25)
  for _,v in ipairs(cells(s.full)) do make("item-on-ground",v.x,v.y,0,"neutral",{stack={name="iron-ore",count=50}}) end
  s.dark=mine(80,0,0,30)
  s.clog=mine(82,25,4,90);s.shortbelt=make(B,s.clog.p.x,s.clog.p.y,4);power(82,25)
  s.turn=mine(101,-40,0,40);power(101,-40)
  s.acid=mine(120,25,0,5,"uranium-ore");power(120,25)
  s.pipe=make("pipe",121.5,25.5)
  s.patch={};for dy=-5,5 do for dx=-5,5 do
    local o=make("iron-ore",116.5+dx,-10.5+dy,0,"neutral",{amount=1});s.patch[#s.patch+1]={e=o,x=dx,y=dy}
  end end
  s.survey=make(D,116,-11);power(116,-11)
  local surveyport=s.survey.drop_position;s.surveych=make("steel-chest",surveyport.x,surveyport.y)
  s.shore=mine(100,48,0,15);local spaces=cells(s.shore)
  s.sf.set_tiles({{name="water",position=spaces[1]}})
  s.wall=make("stone-wall",spaces[2].x,spaces[2].y);power(100,48)
  local rich=game.create_force("sip-productivity");rich.mining_drill_productivity_bonus=1
  s.prode=make("iron-ore",134.5,53.5,0,"neutral",{amount=6})
  local prod=make(D,134,53,0,rich);local pp=prod.drop_position;s.prodc=make("iron-chest",pp.x,pp.y,0,rich)
  make("substation",140,57,0,rich)
  local ps=make("electric-energy-interface",141,60,0,rich);ps.electric_interface_mode=defines.electric_interface_mode.primary_output
  ps.power_production=200000;ps.energy=10000000
  s.arm=make(A,0.5,66.5,0);power(0,66)
  local pick=s.arm.pickup_position;local drop=s.arm.drop_position
  s.from=make("iron-chest",pick.x,pick.y);s.into=make("iron-chest",drop.x,drop.y)
  s.from.insert{name="stone",count=34};s.hands={}
  s.tower=make("gun-turret",80,85);ammo(s.tower).set_stack{name="firearm-magazine",count=50}
  victim(13)
end
script.on_event(defines.events.on_entity_damaged,function(e)
  if storage.victim and e.entity==storage.victim and e.cause==storage.tower then
    storage.shots[#storage.shots+1]={t=game.tick,d=e.final_damage_amount}
    e.entity.health=e.entity.max_health
  end
end)
script.on_event(defines.events.on_tick,function(event)
  local s=storage;local t=event.tick;if not s.sf then setup() end
  if s.arm.held_stack.valid_for_read then s.hands[s.arm.held_stack.count]=true end
  if t==30 then
    s.turn.e.direction=defines.direction.east
  elseif t==60 then
    local produced=s.turn.amount-s.turn.ore.amount
    s.turn.e.destroy{raise_destroy=true}
    eq(drops(101,-40,7),produced,"turn then dismantle during spray, cargo conserved")
    local n=0;for i=24,45 do for j=1,2 do n=n+s.track[i].get_transport_line(j).get_item_count("copper-ore") end end
    eq(n,90,"items crossing belt boundary in 60 ticks")
    eq(game.get_player(1).get_item_count(P),10,"ten poles handcrafted")
    local pl=game.get_player(1)
    for k,nitems in pairs({["iron-ore"]=48,["copper-ore"]=23,stone=16}) do pl.insert{name=k,count=nitems} end
    for _,name in ipairs({B,U,S,A,D,T}) do eq(pl.begin_crafting{recipe=name,count=1},1,"starter handcraft "..name) end
    eq(pl.get_item_count("iron-ore")+pl.get_item_count("copper-ore")+pl.get_item_count("stone"),0,"exact raw costs")
    ck(s.under.underground_belt_neighbour==s.under2,"underground pair");eq(s.split.splitter_output_priority,"right","splitter priority")
    note("footprints; 10 poles/wood and 64/65 spacing; 90 items/s across a belt; 12-tile underground pair")
  elseif t==100 then
    ck(s.hands[16] and s.hands[2],"full and partial hands");eq(s.into.get_item_count("stone"),34,"arm delivered")
    s.base_damage=fired("original gun turret");s.tower.destroy()
    s.tower=make(T,80,85);ammo(s.tower).set_stack{name="firearm-magazine",count=40};victim(13)
  elseif t==140 then
    for i,m in ipairs(s.dr) do
      eq(m.ore.valid,false,"ore depleted "..i);eq(drops(m.e.position.x,m.e.position.y),18,"spray yield "..i)
      for _,v in ipairs(cells(m)) do
        local it=s.sf.find_entities_filtered{position=v,radius=.15,type="item-entity"}[1]
        ck(it,"missing landing cell "..i.." "..v.x..","..v.y);eq(it.stack.count,2,"even spray")
      end
    end
    eq(s.dark.ore.amount,30,"unpowered drill")
    eq(s.acid.ore.amount,5,"uranium requires acid")
    eq(s.pipe.insert_fluid{name="sulfuric-acid",amount=90},90,"acid delivered through compact external port")
    local shore=cells(s.shore)
    for i=1,2 do eq(#s.sf.find_entities_filtered{position=shore[i],radius=.2,type="item-entity"},0,"water/wall blocked") end
    eq(drops(100,48),15,"items redistributed around water and wall")
    eq(drops(s.ch.e.position.x,s.ch.e.position.y),0,"no spray with chest")
    local chest=s.chest.get_inventory(C.chest);ck(chest.get_item_count("iron-ore")>=21,"10 ore/s chest throughput")
    s.chest_before=chest.get_item_count("iron-ore");chest.set_bar(1)
    local n=0;for _,e in pairs(s.belts) do for i=1,2 do n=n+e.get_transport_line(i).get_item_count("iron-ore") end end
    eq(n,18,"drill to moving belt");eq(drops(20,25),0,"no belt spill")
    eq(drops(48,25),450,"ground cap");ck(s.full.e.disabled_by_script,"full nine tiles pause")
    s.held_resource=s.full.ore.amount
    note("four real 2x2 drill orientations; each sprayed 18 ore to exactly nine cells; belt and chest feed")
  elseif t==180 then
    eq(fired("new default tower"),s.base_damage,"original damage and rate")
    s.tower.health=211;s.tower.kills=7
    ammo(s.tower).ammo=3
    local rounds=ammo(s.tower).count
    s.wire=make("small-electric-pole",82.5,84.5)
    local wire=defines.wire_connector_id.circuit_red
    ck(s.tower.get_wire_connector(wire,true).connect_to(s.wire.get_wire_connector(wire,true)),"test wire")
    s.tower.set_priority_target(1,"small-biter")
    s.tower.get_or_create_control_behavior().read_ammo=true
    s.tower=change(s.tower,6)
    eq(ammo(s.tower).ammo,3,"partial magazine");eq(ammo(s.tower).count,rounds,"magazines")
    ck(math.abs(s.tower.health-211)<.001,"tower health");eq(s.tower.kills,7,"tower stats")
    eq(s.tower.get_priority_target(1).name,"small-biter","target list")
    eq(s.tower.get_wire_connector(wire,false).connection_count,1,"wire retained")
    eq(s.tower.get_or_create_control_behavior().read_ammo,true,"circuit setting retained")
    victim(9)
    s.ch_wait=s.ch.ore.amount
    s.clog_before=s.clog.ore.amount
  elseif t==250 then
    eq(#s.shots,0,"outside six tiles");victim(5)
    eq(s.ch.ore.amount,s.ch_wait,"chest blocked stops mining")
    eq(drops(0,25),0,"full chest no spray")
    eq(s.clog.ore.amount,s.clog_before,"full belt stops drill");eq(drops(82,25),0,"full belt no overflow")
    for name,qty in pairs({[B]=4,[U]=2,[S]=1,[D]=1,[A]=1,[T]=1}) do eq(game.get_player(1).get_item_count(name),qty,"handcrafted "..name) end
    eq(s.prodc.get_item_count("iron-ore"),12,"6 resource with +100% mining productivity")
    ck(not s.acid.ore.valid,"uranium extracted via adjacent supply pipe");eq(drops(120,25),5,"uranium delivered")
    eq(s.full.ore.amount,s.held_resource,"ground blocked stops mining")
    s.chest.get_inventory(C.chest).set_bar()
    local q=cells(s.full)[5];s.sf.find_entities_filtered{position=q,type="item-entity",radius=.2}[1].destroy()
  elseif t==320 then
    eq(fired("six tile turret"),s.base_damage,"short range damage")
    ck(s.chest.get_item_count("iron-ore")>s.chest_before,"chest resumes")
    ck(s.full.ore.amount<s.held_resource and drops(48,25)>400,"picked up ground resumes")
    s.tower=change(s.tower,120);victim(123)
  elseif t==400 then
    eq(#s.shots,0,"outside 120");victim(118)
    local inv=game.create_inventory(1);inv[1].set_stack{name="blueprint",count=1}
    inv[1].create_blueprint{surface=s.sf,force="player",area={{78.9,83.9},{81.1,86.1}}}
    eq(inv[1].get_blueprint_entities()[1].name,T.."-120","blueprint encodes range")
    local ghosts=inv[1].build_blueprint{surface=s.sf,force="player",position={94,96},skip_fog_of_war=true}
    ck(ghosts[1],"blueprint placement");local _,built=ghosts[1].revive{raise_revive=true}
    eq(built.name,T.."-120","blueprint restores range");inv.destroy()
    local p=game.get_player(1);p.teleport({82,86},s.sf);p.opened=s.tower
  elseif t==405 then
    local p=game.get_player(1);local panel=ck(p.gui.relative.sip_range_panel,"native turret GUI range buttons")
    eq(panel.children[1].sip_range_plus.enabled,false,"upper limit button disabled")
    ui.click{player_index=p.index,element=panel.children[1].sip_range_minus}
    s.tower=p.opened;eq(s.tower.name,T.."-114","minus button")
    ui.click{player_index=p.index,element=p.gui.relative.sip_range_panel.children[1].sip_range_plus}
    s.tower=p.opened;eq(s.tower.name,T.."-120","plus button");p.opened=nil
  elseif t==475 then
    eq(fired("120 tile turret"),s.base_damage,"long range damage");victim(22);s.tower=change(s.tower,18)
  elseif t==550 then
    eq(#s.shots,0,"outside default 18")
    game.forces.player.technologies["physical-projectile-damage-1"].researched=true
    s.tower=change(s.tower,120);victim(14)
  elseif t==635 then
    s.upgraded=fired("upgraded variant");ck(s.upgraded>s.base_damage,"research applied")
    s.tower.destroy();s.tower=make("gun-turret",80,85);ammo(s.tower).set_stack{name="firearm-magazine",count=30};victim(14)
  elseif t==730 then
    eq(fired("upgraded vanilla"),s.upgraded,"same researched single shot")
    note("16-item arm and partial hand; turret 6/18/120, native and researched shot damage/cadence, wire, partial ammo, GUI and blueprint")
    local consumed=0;local minx,maxx,miny,maxy=100,-100,100,-100
    for _,cell in ipairs(s.patch) do if not cell.e.valid then
      consumed=consumed+1;minx=math.min(minx,cell.x);maxx=math.max(maxx,cell.x);miny=math.min(miny,cell.y);maxy=math.max(maxy,cell.y)
    end end
    eq(consumed,81,"9x9 true footprint");eq(maxx-minx+1,9,"9 wide");eq(maxy-miny+1,9,"9 deep")
    eq(s.surveych.get_item_count("iron-ore"),81,"81 extracted inside footprint")
    note("9x9 resources, 2x2 pipe-fed uranium, water and wall exclusion, full belt back-pressure, rotating and dismantling in flight")
    note("PASS expansion");script.finish_test(true)
  end
end)
