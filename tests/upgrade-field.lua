local first=true
local I=defines.inventory
local function make(sf,name,x,y,force)
  return assert(sf.create_entity{name=name,position={x,y},force=force or "player",raise_built=true})
end
script.on_event(defines.events.on_tick,function(event)
 local s=storage
 if not s.pole then
  assert(script.active_mods["super-item-pack"]=="1.1.0","fixture must use the installed predecessor")
  local sf=game.create_surface("sip-v11-upgrade",{default_enable_all_autoplace_controls=false})
  sf.generate_with_lab_tiles=true;sf.request_to_generate_chunks({14,14},2);sf.force_generate_chunk_requests()
  s.pole=make(sf,"sip-long-pole",.5,.5)
  s.inside=make(sf,"small-lamp",32.5,32.5);s.outside=make(sf,"small-lamp",33.5,32.5)
  local power=make(sf,"electric-energy-interface",-1,-1)
  power.electric_interface_mode=defines.electric_interface_mode.primary_output;power.power_production=100000;power.energy=1000000
  local tower=make(sf,"sip-gun-turret",8,10)
  s.turret=assert(remote.call("super-item-pack","set_turret_range",tower,66))
  s.turret.get_inventory(I.turret_ammo)[1].set_stack{name="firearm-magazine",count=2}
  s.turret.get_inventory(I.turret_ammo)[1].ammo=5
  local a=make(sf,"wooden-chest",5.5,9.5);s.b=make(sf,"steel-chest",22.5,9.5)
  a.insert{name="stone",count=50};s.robot=make(sf,"sip-hauler",5.5,8.55)
  assert(remote.call("super-item-pack","set_route",s.robot,a,s.b))
  s.furnace=make(sf,"sip-instant-furnace",1,8);s.furnace.get_output_inventory().insert{name="iron-plate",count=4}
 end
 if first then
   first=false
   if script.test_arg=="upgrade-field" then assert(s.saved and s.robot.valid and s.turret.valid) end
 end
 if not s.saved and event.tick>12 then
  assert(not s.inside.is_connected_to_electric_network(),"old pole should cover five tiles")
  s.saved=true;game.server_save("sip-v11-upgrade")
 elseif script.test_arg=="upgrade-field" and event.tick>220 then
  assert(script.active_mods["super-item-pack"]=="1.2.0")
  assert(s.pole.valid and s.inside.is_connected_to_electric_network() and not s.outside.is_connected_to_electric_network(),"existing pole changed coverage without rebuilding")
  assert(s.turret.name=="sip-gun-turret-66" and s.turret.get_inventory(I.turret_ammo)[1].ammo==5)
  assert(s.b.get_item_count("stone")==50 and s.furnace.get_output_inventory().get_item_count("iron-plate")==4)
  for _,n in ipairs({"sip-flow-chest","sip-cargo-armor","sip-orbit-lasers"}) do assert(game.forces.player.recipes[n].enabled) end
  log("SIP-QA PASS upgraded original 1.1.0 archive: old pole supplies its new corner, existing routes, cargo, turret range and ammo, machines and new recipes")
  script.finish_test(true)
 end
end)
