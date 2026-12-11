local inv = defines.inventory
local chest, belt, armor, gun = "sip-flow-chest", "sip-ore-belt", "sip-cargo-armor", "sip-orbit-lasers"
local function eq(value, expected, label)
  assert(value == expected, ("%s at %d: expected %s, got %s"):format(label,game.tick,tostring(expected),tostring(value)))
end
local function make(n,x,y,d,other)
  local spec = {name=n,position={x,y},direction=d or 4,force="player",raise_built=true}
  for k,v in pairs(other or {}) do spec[k]=v end
  return assert(storage.sf.create_entity(spec),n)
end
local function contents(e) return e.get_inventory(inv.chest) end
local function source(x,y,n)
  local c=make(chest,x+.5,y+.5)
  if n then contents(c).insert{name="copper-plate",count=n} end
  return c
end
local function make_lane(x,y,d,name) return make(name or belt,x+.5,y+.5,d) end
local function start()
  local s=storage
  s.sf=game.create_surface("sip-field-qa",{default_enable_all_autoplace_controls=false})
  s.sf.generate_with_lab_tiles=true;s.sf.request_to_generate_chunks({40,50},5);s.sf.force_generate_chunk_requests()
  local p=game.get_player(1);if not p.character then p.create_character() end
  p.teleport({80,80},s.sf)
  p.clear_items_inside()
  s.main_size=#p.get_main_inventory()
  for _,n in pairs({armor,gun,chest}) do assert(p.force.recipes[n].enabled,n) end
  p.insert{name="wood",count=1}
  eq(p.begin_crafting{recipe=chest,count=1},1,"wooden recipe")
  make("sip-long-pole",-9.5,100.5)
  s.inside=make("small-lamp",22.5,132.5);s.outside=make("small-lamp",23.5,132.5)
  local generator=make("electric-energy-interface",-8,102)
  generator.electric_interface_mode=defines.electric_interface_mode.primary_output
  generator.power_production=100000;generator.energy=1000000
  s.src=source(0,0,1500);s.middle=source(8,0);s.dst=source(18,0)
  for x=1,17 do if x~=8 then make_lane(x,0,4) end end
  s.ch=source(0,15);local ci=contents(s.ch)
  eq(#ci,256,"wooden chest slots");eq(ci.insert{name="stone",count=1001},1001,"custom stack")
  eq(ci[1].count,1000,"1000 per physical slot");eq(ci[2].count,1,"overflow")
  ci.clear()
  s.multi={}
  for i,v in ipairs({{0,-1,0},{1,0,4},{0,1,8},{-1,0,12}}) do
    s.multi[i]=make_lane(v[1],15+v[2],v[3])
  end
  s.ch.insert{name="steel-plate",count=900}
  s.raw=source(0,30,1000);s.ug=make("sip-ore-underground",1.5,30.5,4,{type="input"})
  make("sip-ore-underground",7.5,30.5,4,{type="output"});s.udst=source(8,30)
  s.split_src=source(0,40,500);s.split=make("sip-ore-splitter",1.5,41,4)
  s.sd1=source(2,40);s.sd2=source(2,41)
  s.parallel=source(0,48,50);s.pass=make_lane(1,48,0)
  s.clogsrc=source(0,55,500);make_lane(1,55,4)
  s.clogged=source(2,55)
  local cinv=contents(s.clogged);cinv.set_bar(2);cinv.insert{name="coal",count=1000}
  s.original=s.sf.create_entity{name="wooden-chest",position={75.5,83.5},force="player"}
  eq(contents(s.original).insert{name="iron-ore",count=1001},800,"ordinary wooden chest has vanilla capacity")
  s.ore=make("iron-ore",83.5,80.5,0,{amount=600,force="neutral"})
  s.uranium=make("uranium-ore",80.5,79.5,0,{amount=75,force="neutral"})
  s.friend=make("stone-wall",82.5,80.5)
  s.store=make(chest,30.5,30.5)
  make("iron-ore",65.5,10.5,0,{amount=12,force="neutral"})
  local drill=make("sip-twin-drill",65,10,4)
  s.drill_box=make(chest,drill.drop_position.x,drill.drop_position.y)
  make("substation",70,12)
  local supply=make("electric-energy-interface",72,13)
  supply.electric_interface_mode=defines.electric_interface_mode.primary_output
  supply.power_production=100000;supply.energy=1000000
  s.haul_source=source(47,69);s.haul_sink=source(52,69)
  s.low_rate=source(0,62);s.low_ports={}
  for i,v in ipairs({{0,-1,0},{1,0,4},{0,1,8},{-1,0,12}}) do
    s.low_ports[i]=make_lane(v[1],62+v[2],v[3])
  end
  s.enemy_damage=0
end
script.on_event(defines.events.on_entity_damaged,function(e)
 if e.entity == storage.enemy then
   eq(e.damage_type.name,"laser","damage type")
   eq(e.original_damage_amount,120,"single shot damage")
   eq(e.final_damage_amount,120,"resolved laser damage on behemoth biter")
   storage.enemy_damage=storage.enemy_damage+1
 end
end)
script.on_event(defines.events.on_tick,function(e)
 local s,t,p=storage,e.tick,game.get_player(1)
 if t==1 then start() end
 if not s.sf then return end
 local main=p.get_main_inventory()
 if t<=96 and t%12==0 then s.low_rate.insert{name="stone",count=1} end
 if t==40 then
  eq(s.inside.is_connected_to_electric_network(),true,"corner 32 tiles")
  eq(s.outside.is_connected_to_electric_network(),false,"corner 33 tiles")
  eq(main.get_item_count(chest),10,"one wood gives ten chests")
  main.clear();main.insert{name="iron-ore",count=28};main.insert{name="copper-ore",count=20}
  main.insert{name="wood",count=2};main.insert{name="stone",count=4}
  eq(p.begin_crafting{recipe=armor,count=1},1,"armor starter recipe")
  eq(p.begin_crafting{recipe=gun,count=1},1,"weapon starter recipe")
 end
 if t==110 then
  local a=p.get_inventory(inv.character_armor)[1];local g=p.get_inventory(inv.character_guns)[1]
  if not a.valid_for_read then a.transfer_stack(assert(main.find_item_stack(armor))) end
  if not g.valid_for_read or g.name~=gun then g.swap_stack(assert(main.find_item_stack(gun))) end
  p.character.selected_gun_index=1;s.armor_id=a.item_number
  eq(#main,s.main_size+120,"worn inventory bonus")
  eq(s.clogged.get_item_count("copper-plate"),0,"closed inventory bar")
  eq(contents(s.clogsrc).get_item_count("copper-plate")+s.sf.find_entity(belt,{1.5,55.5}).get_transport_line(1).get_item_count()+s.sf.find_entity(belt,{1.5,55.5}).get_transport_line(2).get_item_count(),500,"back pressure conserves cargo")
  contents(s.clogged).remove{name="coal",count=1000}
  s.baseline=contents(s.dst).get_item_count("copper-plate")
 end
 if t==170 then
  eq(contents(s.dst).get_item_count("copper-plate")-s.baseline,90,"actual 60-tick chest throughput")
  for _,port in ipairs(s.multi) do assert(port.get_transport_line(1).get_item_count()>0 and port.get_transport_line(2).get_item_count()>0,"four sides and both lanes") end
  for _,port in ipairs(s.low_ports) do eq(port.get_transport_line(1).get_item_count()+port.get_transport_line(2).get_item_count(),2,"sparse flow shares four outputs") end
  eq(s.drill_box.get_item_count("iron-ore"),12,"drill outputs directly into flow chest")
  assert(s.udst.get_item_count("copper-plate")>100 and s.sd1.get_item_count("copper-plate")>0 and s.sd2.get_item_count("copper-plate")>0,"real underground and both splitter outputs")
  eq(s.parallel.get_item_count("copper-plate"),50,"passing belt ignored")
  assert(s.clogged.get_item_count("copper-plate")>30,"unblocked")
  log("SIP-QA 65x65 supply, 256 x 1000 slots, 90/s through three chests, four sides, underground, splitter and back pressure")
 end
 local shooting=t>=120 and t<152 or t>=185 and t<267 or t>=300 and t<341 or t>=370 and t<409 or t>=465 and t<492 or t>=515 and t<535 or t>=560 and t<570 or t>=585 and t<598
 if t>=115 then p.shooting_state={state=shooting and defines.shooting.shooting_enemies or defines.shooting.not_shooting,position={84,80}} end
 if t==156 then
  local vault=assert(game.get_surface("sip-private-armor-storage"),"equipped armor creates a hold when collecting")
  s.hold=assert(vault.find_entities_filtered{name="sip-armor-hold"}[1])
  eq(#contents(s.hold),128,"portable slots")
  local obtained=s.hold.get_item_count("iron-ore")
  eq(obtained,9,"three guns x three pulses");eq(main.get_item_count("iron-ore"),0,"hold first")
  eq(s.ore.amount,600-obtained,"true ore depletion");eq(s.uranium.amount,75,"acid minerals excluded")
  s.left=s.ore.amount
 end
 if t==181 then
  eq(s.ore.amount,s.left,"release stops extraction")
  s.enemy=make("behemoth-biter",90,80,0,{force="enemy"})
  s.enemy.commandable.set_command{type=defines.command.stop,distraction=defines.distraction.none}
  s.hp=s.enemy.health
 end
 if t==231 then
  assert(s.enemy_damage>=9,"three lasers aimed at biter")
  assert(math.abs(s.hp-s.enemy.health-120*s.enemy_damage)<6,"damage including native regeneration")
  eq(s.ore.amount,s.left,"all combat before harvesting");eq(s.friend.health,s.friend.max_health,"friendly structure")
  s.enemy.destroy()
  s.tree=make("tree-01",81.5,81.5,0,{force="neutral"})
 end
 if t==277 then
  assert(not s.tree.valid and s.hold.get_item_count("wood")>0,"tree yields wood")
  local hold=contents(s.hold);hold.clear()
  eq(hold.insert{name="coal",count=128000},128000,"fill armor hold")
 end
 if t==345 then
  assert(main.get_item_count("iron-ore")>0,"full suit overflows to main inventory")
  main.insert{name="iron-ore",count=1000000};s.left=s.ore.amount
 end
 if t==416 then
  eq(s.ore.amount,s.left,"both full pauses extraction")
  main.clear();local hold=contents(s.hold);hold.clear();hold.insert{name="copper-ore",count=1001}
  local worn=p.get_inventory(inv.character_armor)[1]
  contents(s.store)[1].transfer_stack(worn)
  eq(#main,s.main_size,"unworn slot count")
  make_lane(31,30,4);s.identity_dest=source(32,30)
 end
 if t==449 then
  local copy=contents(s.identity_dest).find_item_stack(armor);assert(copy,"armor reached other chest")
  eq(copy.item_number,s.armor_id,"same physical armor after crossing belt")
  p.get_inventory(inv.character_armor)[1].transfer_stack(copy)
  eq(s.hold.get_item_count("copper-ore"),1001,"stored cargo follows physical armor")
  s.rock=make("big-rock",80.5,81.5,0,{force="neutral"})
 end
 if t==495 then
  assert(not s.rock.valid and s.hold.get_item_count("stone")>0,"native rock yield")
  local robot=make("sip-hauler",47.5,68.55)
  s.haul_source.insert{name="steel-plate",count=50}
  assert(remote.call("super-item-pack","set_route",robot,s.haul_source,s.haul_sink),"new hauler endpoints")
  s.left=s.ore.amount
  p.get_inventory(inv.character_guns)[1].clear()
 end
 if t==550 then
  eq(s.haul_source.get_item_count("steel-plate"),0,"hauler emptied flow chest")
  eq(s.haul_sink.get_item_count("steel-plate"),50,"hauler delivered all cargo to second flow chest")
  eq(s.ore.amount,s.left,"switching away from the weapon stops harvesting while shooting")
  p.get_inventory(inv.character_guns)[1].set_stack{name=gun,count=1}
  s.selected=make("coal",89.5,80.5,0,{force="neutral",amount=6});p.selected=s.selected
 end
 if t==575 then
  eq(s.selected.amount,3,"pointed ore has priority over nearer ore");eq(s.ore.amount,s.left,"near ore preserved")
  p.selected=nil
  local worn=p.get_inventory(inv.character_armor)[1]
  contents(s.haul_sink)[2].transfer_stack(worn)
 end
 if t==605 then
  eq(main.get_item_count("iron-ore"),3,"without armor harvest goes directly to the main inventory")
  log("SIP-QA three 120-point laser hits per volley, hold/release, combat priority, wood, rocks, ore, acid gate, full inventory, armor identity and cargo")
  log("SIP-QA PASS field equipment")
  script.finish_test(true)
 end
end)
