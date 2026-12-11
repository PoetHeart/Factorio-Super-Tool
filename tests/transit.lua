-- A loopback-only headless server takes a real save while this hauler is in flight.
-- The same script runs again when the save is opened by a separate --test-save process.
local first = true
local function count(e) return e.get_inventory(defines.inventory.chest).get_item_count("iron-ore") end
script.on_event(defines.events.on_tick, function(event)
  local s=storage
  if not s.robot then
    assert(script.test_arg ~= "reload","expected persisted robot")
    local sf=game.create_surface("sip-transit-lab",{default_enable_all_autoplace_controls=false})
    sf.generate_with_lab_tiles=true; sf.request_to_generate_chunks({8,0},1); sf.force_generate_chunk_requests()
    local function make(n,x,y)
      return assert(sf.create_entity{name=n,position={x,y},force="player",raise_built=true})
    end
    s.a,s.b=make("wooden-chest",0.5,0.5),make("steel-chest",16.5,0.5)
    s.a.get_inventory(defines.inventory.chest).insert{name="iron-ore",count=120}
    s.robot=make("sip-hauler",0.5,-0.45)
    s.old_version=script.active_mods["super-item-pack"]
    assert(s.old_version=="1.0.0","checkpoint must be written by the original release")
    local learned=game.create_force("sip-researched")
    learned.technologies.logistics.researched=true
    s.old_furnace=make("sip-instant-furnace",5.5,7.5)
    s.fghost=sf.create_entity{name="entity-ghost",inner_name="sip-instant-furnace",position={6.5,16.5},force="player"}
    s.old_furnace.get_output_inventory().insert{name="iron-plate",count=5}
    s.old_generator=make("sip-coal-generator",13.5,7.5)
    s.old_assembler=make("sip-instant-assembler",20.5,8.5)
    s.old_assembler.set_recipe("iron-gear-wheel")
    s.old_assembler.get_inventory(defines.inventory.crafter_input).insert{name="iron-plate",count=2}
    assert(remote.call("super-item-pack","set_route",s.robot,s.a,s.b))
    s.last,s.trips=0,{}
  end
  if first then
    first=false
    if script.test_arg=="reload" then
      assert(s.checkpoint and count(s.a)==70 and count(s.b)==0 and s.robot.position.x>2,"wrong checkpoint")
      assert(script.active_mods["super-item-pack"]=="1.2.0" and s.old_version=="1.0.0","wrong migration")
      assert(not game.forces.player.recipes["sip-hauler"].enabled and game.forces["sip-researched"].recipes["sip-hauler"].enabled,"per-force unlock migration")
      assert(s.old_furnace.valid and s.old_furnace.prototype.tile_width==2 and s.old_furnace.get_output_inventory().get_item_count("iron-plate")==5,"old furnace contents/footprint")
      assert(s.old_furnace.position.x%1==0 and s.old_furnace.position.y%1==0,"old furnace must fit the even placement grid at "..s.old_furnace.position.x..","..s.old_furnace.position.y)
      assert(s.fghost.valid and s.fghost.position.x%1==0 and s.fghost.position.y%1==0,"legacy ghost alignment")
      assert(s.old_generator.valid and s.old_generator.prototype.tile_height==3,"old generator footprint")
      s.old_assembler.energy=s.old_assembler.electric_buffer_size
      log("SIP-QA real save reopened in mid-flight at tick "..event.tick)
    end
  end
  if not s.checkpoint and s.robot.position.x>2.5 and count(s.a)==70 and count(s.b)==0 then
    s.checkpoint=true
    game.server_save("sip-transit")
    log("SIP-QA saving first 50 in flight")
  end
  if script.test_arg=="reload" then
    local n=count(s.b)
    if n~=s.last then s.trips[#s.trips+1]=n-s.last; s.last=n end
    if n==120 then
      assert(count(s.a)==0 and table.concat(s.trips,",")=="50,50,20","cargo conservation after reload")
      assert(s.old_assembler.get_output_inventory().get_item_count("iron-gear-wheel")==1,"old assembler works after upgrade")
      log("SIP-QA upgraded original 1.0.0 ZIP save to 1.2.0; both force unlock states, prior machines and cargo preserved")
      log("SIP-QA PASS reload 50,50,20 from the saved route")
      script.finish_test(true)
    end
  end
end)
