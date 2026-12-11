-- Runs inside Factorio 2.1.25 against the shipping ZIP. No player saves are involved.
local A,F,R,G = "sip-instant-assembler","sip-instant-furnace","sip-hauler","sip-coal-generator"
local C = defines.inventory
local function eq(v,w,where)
  assert(v == w, ("%s: expected %s, got %s (tick %s)"):format(where,tostring(w),tostring(v),game.tick))
end
local function ok(v,where) assert(v, where.." (tick "..game.tick..")"); return v end
local function note(s) log("SIP-QA "..s) end
local function create(name,x,y,force)
  return ok(storage.lab.create_entity{name=name,position={x,y},force=force or "player",raise_built=true},"create "..name)
end
local function ore(name,x,y,n)
  local e=ok(storage.lab.create_entity{name=name,position={x,y},amount=n},"create resource")
  eq(e.amount,n,"initial resource")
  return e
end
local function add(e,id,name,n)
  eq(e.get_inventory(id).insert{name=name,count=n},n,"insert "..name)
end
local function items(e,id,name) return e.get_inventory(id).get_item_count(name) end
local function chest(e) return items(e,C.chest,"iron-ore") end
local function bind(e,a,b) return remote.call("super-item-pack","set_route",e,a,b) end
local function interface(x,y,producer)
  local e=create("electric-energy-interface",x,y)
  e.electric_interface_mode=producer and defines.electric_interface_mode.primary_output or defines.electric_interface_mode.primary_input
  e.energy=0; e.electric_buffer_size=producer and 100000 or 20000000
  e.power_production=producer and 100000 or 0
  e.power_usage=0
  e.input_flow_limit=producer and 0 or 100000
  e.output_flow_limit=producer and 100000 or 0
  return e
end

local function setup()
  local s=storage
  s.lab=game.create_surface("sip-verification-lab",{default_enable_all_autoplace_controls=false})
  s.lab.generate_with_lab_tiles=true
  s.lab.request_to_generate_chunks({48,8},3)
  s.lab.force_generate_chunk_requests()
  local p=game.get_player(1)
  if not p.character then p.create_character() end
  p.teleport({14,14},s.lab)
  local inv=p.get_main_inventory()
  inv.clear()
  for name,n in pairs({["iron-ore"]=20,["copper-ore"]=6,stone=10,["iron-plate"]=4,["iron-gear-wheel"]=8,["electronic-circuit"]=6}) do eq(inv.insert{name=name,count=n},n,"crafting ingredients") end
  local f=p.force
  eq(f.recipes[R].enabled,false,"hauler locked at spawn")
  f.technologies.logistics.researched=true
  for _,name in ipairs({A,F,R,G}) do
    ok(f.recipes[name].enabled,"available at spawn: "..name)
    ok(p.get_craftable_count(name)>=1,"handcraftable: "..name)
    eq(p.begin_crafting{recipe=name,count=1},1,"queue "..name)
  end
  eq(inv.get_item_count("iron-ore")+inv.get_item_count("copper-ore")+inv.get_item_count("stone"),0,"exact costs")
  f.recipes["processing-unit"].enabled=true
  f.recipes["steel-plate"].enabled=true
  s.a=create(A,0.5,0.5); s.a.set_recipe("iron-gear-wheel")
  s.fluid=create(A,5.5,0.5); s.fluid.set_recipe("processing-unit")
  s.f1=create(F,0.5,5.5); s.f2=create(F,5.5,5.5)
  create("substation",3,3); interface(-3,3,true)
  s.cold=create(A,38.5,0.5); s.cold.set_recipe("iron-gear-wheel")
  s.coldf=create(F,38.5,5.5)
  add(s.cold,C.crafter_input,"iron-plate",2); add(s.coldf,C.crafter_input,"iron-ore",1)
  eq(prototypes.entity["assembling-machine-3"].get_crafting_speed(),1.25,"original assembler unchanged")
  eq(prototypes.entity["electric-furnace"].get_crafting_speed(),2,"original furnace unchanged")
  s.coal=ore("coal",70.5,0.5,2); s.gen=create(G,70.5,0.5)
  s.iron=ore("iron-ore",74.5,0.5,12); s.wrong=create(G,74.5,0.5)
  s.empty=create(G,78.5,0.5)
  create("substation",74,4); s.sink=interface(71,5,false)
  s.offcoal=ore("coal",95.5,1.5,12); s.offgen=create(G,95.5,1.5)
  s.lowcoal=ore("coal",52.5,-21.5,12); s.lowgen=create(G,52.5,-21.5)
  create("substation",55,-19); s.lowsink=interface(55,-23,false)
  s.lowsink.input_flow_limit=250000/60
  -- Every base recipe in a supported category fits in a game tick at full power.
  for _,machine in ipairs({s.a,s.f1}) do
    local cats=machine.prototype.crafting_categories
    for name,recipe in pairs(prototypes.recipe) do
      for _,cat in ipairs(recipe.categories) do
        if cats[cat] then ok(recipe.energy*60<=machine.crafting_speed,"recipe exceeds one tick: "..name) end
      end
    end
  end
  eq(s.gen.get_fuel_inventory().can_insert{name="coal",count=1},false,"external coal refused")
  s.src=create("wooden-chest",14.5,10.5); s.dst=create("iron-chest",28.5,10.5)
  add(s.src,C.chest,"iron-ore",120)
  p.cursor_stack.set_stack{name=R,count=2}
  p.build_from_cursor{position={14.5,12.5}}
  s.bot=ok(s.lab.find_entities_filtered{name=R,position={14.5,12.5},radius=1}[1],"place from cursor")
  s.waitfrom=create("wooden-chest",1.5,21.5); s.waitto=create("steel-chest",3.5,21.5)
  s.waitbot=create(R,1.5,20.55)
  add(s.waitfrom,C.chest,"stone",9)
  s.waitto.get_inventory(C.chest).set_bar(1)
  ok(bind(s.waitbot,s.waitfrom,s.waitto),"waiting route")
  s.trips={}; s.last=0; s.energy_total=0; s.peak=0
end

script.on_event(defines.events.on_tick,function(event)
  local t=event.tick
  if not storage.lab then setup() end
  local s=storage
  local p=game.get_player(1)
  if t==4 then
    eq(p.cursor_stack.name,"sip-route-selector","player placement activates picker")
    eq(p.get_main_inventory().get_item_count(R),1,"remaining placement stack was put away")
    p.clear_cursor()
    eq(bind(s.bot,s.src,s.src),false,"reject same chest")
    eq(bind(s.bot,s.gen,s.dst),false,"reject non-chest")
    local foreign=create("steel-chest",12.5,8.5,"enemy")
    eq(bind(s.bot,foreign,s.dst),false,"reject wrong force")
    ok(bind(s.bot,s.src,s.dst),"bind wooden and iron chests")
  end
  if t==12 then
    ok(s.a.energy>0 and s.fluid.energy>0 and s.f1.energy>0 and s.f2.energy>0,"charged machines")
    add(s.a,C.crafter_input,"iron-plate",2)
    add(s.fluid,C.crafter_input,"electronic-circuit",20); add(s.fluid,C.crafter_input,"advanced-circuit",2)
    eq(s.fluid.insert_fluid{name="sulfuric-acid",amount=5},5,"fluid accepted")
    add(s.f1,C.crafter_input,"iron-ore",1); add(s.f2,C.crafter_input,"iron-plate",5)
  end
  if t==13 then
    eq(items(s.a,C.crafter_output,"iron-gear-wheel"),1,"one-tick gear")
    eq(items(s.fluid,C.crafter_output,"processing-unit"),1,"one-tick fluid craft")
    eq(items(s.f1,C.crafter_output,"iron-plate"),1,"one-tick iron")
    eq(items(s.f2,C.crafter_output,"steel-plate"),1,"one-tick steel")
    note("one-tick gear, processing unit, iron and steel confirmed")
    -- Keep outputs full while supplying a new batch. Record completion counters.
    for _,v in ipairs({{s.a,"iron-gear-wheel","iron-plate",2},{s.f1,"iron-plate","iron-ore",1}}) do
      local out=v[1].get_output_inventory()
      for i=1,#out do out[i].set_stack{name=v[2],count=prototypes.item[v[2]].stack_size} end
      add(v[1],C.crafter_input,v[3],v[4])
    end
    s.adone,s.fdone=s.a.products_finished,s.f1.products_finished
  end
  if t==60 then
    eq(s.a.products_finished,s.adone,"assembler full"); eq(s.f1.products_finished,s.fdone,"furnace full")
    eq(s.fluid.products_finished,1,"no ingredients"); eq(s.f2.products_finished,1,"no more steel")
    eq(s.cold.products_finished,0,"no power assembler"); eq(s.coldf.products_finished,0,"no power furnace")
    note("no power, no ingredients and blocked outputs verified")
    eq(items(s.waitto,C.chest,"stone"),0,"completely blocked chest")
    eq(s.waitbot.custom_status.label[1],"sip.full-target","waiting robot kept its load")
    s.waitto.get_inventory(C.chest).set_bar()
  elseif t==100 then
    eq(items(s.waitto,C.chest,"stone"),9,"automatic delivery after freeing space")
  end
  local amount=s.sink.energy-s.energy_total
  s.energy_total=s.sink.energy; s.peak=math.max(s.peak,amount)
  eq(s.wrong.burner.currently_burning,nil,"no power from iron")
  eq(s.empty.burner.currently_burning,nil,"no power from empty ground")
  local n=chest(s.dst)
  if not s.main_done and n~=s.last then
    table.insert(s.trips,n-s.last); s.last=n
    if n==120 then
      eq(table.concat(s.trips,","),"50,50,20","three actual deliveries")
      eq(chest(s.src),0,"empty at end")
      s.main_done=true
      note("deliveries 50,50,20; source empty")
      -- Only three items can fit into a barred steel chest. Leave 47 in flight.
      s.small=create("steel-chest",32.5,10.5)
      local inv=s.small.get_inventory(C.chest); inv.set_bar(2)
      eq(inv.insert{name="iron-ore",count=47},47,"small chest initial")
      add(s.src,C.chest,"iron-ore",50)
      ok(bind(s.bot,s.src,s.small),"assign partial-unload route")
    end
  end
  if s.small and not s.rebound and chest(s.small)==50 then
    if s.src.valid then eq(chest(s.src),0,"50 picked up") end
    if not s.blocked_at then s.blocked_at=t end
    if t==s.blocked_at+35 then
      eq(chest(s.small),50,"bar respected")
      eq(s.bot.custom_status.label[1],"sip.full-target","blocked status")
      s.src.destroy{raise_destroy=true}
    elseif t==s.blocked_at+75 then
      eq(s.bot.custom_status.label[1],"sip.route-lost","lost chest status")
      s.newsrc=create("iron-chest",29.5,15.5); s.rescue=create("wooden-chest",34.5,10.5)
      ok(bind(s.bot,s.newsrc,s.rescue),"rebind retaining cargo")
      s.rebound=true
    end
  end
  if s.rescue and not s.rescued and chest(s.rescue)==47 then
    s.rescued=true
    note("full chest accepted 3, retained and recovered 47 after removing source")
    -- A different stack size and metadata, followed by mining with cargo onboard.
    local src=s.newsrc.get_inventory(C.chest)
    src[1].set_stack{name="firearm-magazine",count=1}; src[1].ammo=3
    src[2].set_stack{name="copper-ore",count=17}
    s.mine_target=create("steel-chest",57.5,15.5)
    ok(bind(s.bot,s.newsrc,s.mine_target),"new route for mining")
  end
  if s.rescued and not s.mined and s.newsrc.get_inventory(C.chest).get_item_count("firearm-magazine")==0 then
    eq(items(s.newsrc,C.chest,"copper-ore"),17,"single first item kind")
    p.teleport(s.bot.position,s.lab)
    ok(p.mine_entity(s.bot,true),"mine with cargo")
    local stack=ok(p.get_main_inventory().find_item_stack("firearm-magazine"),"cargo returned to player")
    eq(stack.ammo,3,"ammo metadata preserved")
    s.mined=true
    note("mining returned carried item with ammo metadata")
  end
  if t==180 then
    local inv=p.get_main_inventory()
    for _,name in ipairs({A,F,G}) do eq(inv.get_item_count(name),1,"actual handcrafted "..name) end
    eq(inv.get_item_count(R),2,"handcrafted and remaining hauler")
    note("hauler unlocked by Logistics; all four original units hand-crafted")
  end
  if t==280 then
    eq(s.lowcoal.amount,11,"only one coal primed at quarter load")
    ok(s.lowsink.energy>1100000 and s.lowsink.energy<1200000,"quarter-load electrical delivery")
    s.lowsink.input_flow_limit=0
  elseif t==320 then
    s.idle_fuel=s.lowgen.burner.remaining_burning_fuel
  end
  if t==520 then
    eq(s.coal.valid,false,"last unit was depleted")
    eq(s.iron.amount,12,"iron untouched"); eq(s.offcoal.amount,12,"unwired coal untouched")
    eq(s.gen.custom_status.label[1],"sip.no-coal","empty generator feedback")
    eq(amount,0,"generator stopped at depletion")
    eq(s.wrong.custom_status.label[1],"sip.no-coal","wrong ore feedback")
    eq(s.empty.custom_status.label[1],"sip.no-coal","empty ground feedback")
    ok(math.abs(s.peak*60-1000000)<5,"1 MW peak, got "..s.peak*60)
    ok(math.abs(s.energy_total-8000000)<35000,"two coal yield 8 MJ, got "..s.energy_total)
    s.power_ok=true
    note(("two coal %.0f J; peak %.0f W; depleted and stopped"):format(s.energy_total,s.peak*60))
  end
  if s.power_ok and s.mined and not s.extra_test then
    eq(s.lowcoal.amount,11,"idle coal deposit")
    ok(math.abs(s.idle_fuel-s.lowgen.burner.remaining_burning_fuel)<1,"idle burner preserves fuel")
    note("quarter load and idle preserve coal")
    s.extra_test=true
    -- Drop cargo on the map when the miner has no free slot for that item.
    s.bot2=create(R,10.5,16.5)
    s.drop_src=create("wooden-chest",11.5,16.5)
    add(s.drop_src,C.chest,"copper-ore",23)
    ok(bind(s.bot2,s.drop_src,s.mine_target),"prepare spill test")
  elseif s.extra_test and items(s.drop_src,C.chest,"copper-ore")==0 then
    local inv=p.get_main_inventory()
    inv.clear()
    for i=1,#inv do inv[i].set_stack{name="stone",count=50} end
    inv[1].set_stack{name=R,count=1} -- space for the robot only
    local pos=s.bot2.position
    p.teleport(pos,s.lab)
    ok(p.mine_entity(s.bot2,true),"mine with full inventory")
    local total=0
    for _,e in ipairs(s.lab.find_entities_filtered{type="item-entity",position=pos,radius=20}) do
      if e.stack.name=="copper-ore" then total=total+e.stack.count end
    end
    eq(total,23,"no-space spill")
    note("PASS "..script.test_arg)
    script.finish_test(true)
  end
end)
