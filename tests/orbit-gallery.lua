-- This scene is driven by actual key-down/up messages to the isolated graphical client.
local inv=defines.inventory
local gun,armor="sip-orbit-lasers","sip-cargo-armor"
local function scene(p)
  local s=storage
  local sf=game.create_surface("sip-orbit-gallery",{default_enable_all_autoplace_controls=false})
  sf.generate_with_lab_tiles=true;sf.request_to_generate_chunks({0,0},2);sf.force_generate_chunk_requests()
  sf.always_day=true
  local tiles={}
  for y=-15,15 do for x=-20,20 do
    local band=math.sin(x*.54+y*.14)+math.cos(y*.62-x*.19)
    local name=band<-.80 and "grass-3" or band>.72 and "grass-2" or "grass-1"
    if y>3.3+math.sin(x*.45)*.9 then name="dirt-4" end
    tiles[#tiles+1]={name=name,position={x,y}}
  end end
  sf.set_tiles(tiles)
  local function plant(name,x,y) return sf.create_entity{name=name,position={x,y},force="neutral"} end
  for _,v in ipairs({{-7,-2.6},{-6.4,-3.1},{-5.3,-3.7},{-4.8,-3.0},{-3.8,-4.4},{-8,.3},{7.6,-3.2},{8,-2.5}}) do plant("tree-01",v[1],v[2]) end
  for _,v in ipairs({{6.8,3.9},{-6.3,3.7}}) do plant("big-rock",v[1],v[2]) end
  s.ores={};s.total=0
  for dy=-1,2 do for dx=-2,1 do
    if math.abs(dx+.5)+math.abs(dy-.5)<2.8 then
      local n=1200+71*(dx+2)+33*(dy+1)
      s.ores[#s.ores+1]=sf.create_entity{name="copper-ore",amount=n,position={dx-2.5,dy+1.5}}
      s.total=s.total+n
    end
  end end
  if not p.character then p.create_character() end
  p.teleport({0,0},sf);p.clear_items_inside();p.character.destructible=false
  p.get_inventory(inv.character_armor)[1].set_stack{name=armor,count=1}
  p.get_inventory(inv.character_guns)[1].set_stack{name=gun,count=1};p.character.selected_gun_index=1
  p.character.direction=defines.direction.east
  s.original=p.get_inventory(inv.character_armor)[1].item_number
  s.sf=sf;s.hits=0
  log("SIP-QA WINDOW READY")
end
local function shot(filename)
  game.take_screenshot{surface=storage.sf,position={.45,-.55},zoom=1.72,resolution={960,600},show_gui=false,
    show_entity_info=false,daytime=0,anti_alias=true,force_render=true,path="sip-orbit/"..filename..".png"}
end
local function amount()
  local n=0;for _,ore in ipairs(storage.ores) do if ore.valid then n=n+ore.amount end end
  return n
end
script.on_event(defines.events.on_entity_damaged,function(e)
  if e.damage_type.name=="laser" and e.entity.type=="unit" then
    assert(e.original_damage_amount==120);storage.hits=storage.hits+1
    if not storage.combat_shot then storage.combat_shot=true;shot("combat") end
  end
end)
script.on_event(defines.events.on_tick,function(e)
  local s=storage
  if script.test_arg=="armor-reload" then
    assert(s.saved and s.hold.valid and s.hold.get_item_count("steel-plate")==1001)
    assert(s.hold.get_item_count("copper-ore")==s.mined and s.mined>0)
    assert(s.garment.valid and s.garment.item_number==s.original,"same armor after real save reload")
    log("SIP-QA PASS armor hold save reopened with original armor, two stacks of steel, and all collected ore")
    script.finish_test(true);return
  end
  local p=game.get_player(1)
  if not p or not p.connected then return end
  if not s.sf then scene(p);return end
  if p.opened and p.opened.object_name=="LuaEntity" and p.opened.name=="sip-hold-access" and not s.hold then
    s.hold=p.opened.proxy_target_entity
    local input=s.hold.get_inventory(inv.chest)
    assert(#input==128 and input.insert{name="steel-plate",count=1001}==1001 and input[1].count==1000)
    log("SIP-QA ARMOR WINDOW OPEN")
  end
  if not s.hold then return end
  if not p.opened and not s.closed then
    s.closed=true;log("SIP-QA ARMOR WINDOW CLOSED")
  end
  local firing=p.shooting_state.state==defines.shooting.shooting_enemies
  if firing and not s.begin then s.begin=e.tick;log("SIP-QA PHYSICAL SPACE DOWN") end
  if not s.begin then return end
  local phase=e.tick-s.begin
  if firing and not s.released then
    if phase==12 then
      assert(s.hold.get_item_count("copper-ore")>0 and #p.get_inventory(inv.character_ammo)>0)
      assert(p.get_inventory(inv.character_ammo).is_empty(),"ammunition slots stay empty")
      assert(s.total-amount()==s.hold.get_item_count("copper-ore"))
    elseif phase==16 then shot("harvest")
    elseif phase==36 then
      for _,d in ipairs({{4.8,-.1},{6.6,1.5},{6.3,-1.45}}) do
        local enemy=s.sf.create_entity{name="behemoth-biter",position=d,force="enemy"}
        enemy.commandable.set_command{type=defines.command.stop,distraction=defines.distraction.none}
      end
      s.combat_mined=s.total-amount()
    elseif phase==90 then
      assert(s.hits>=9 and s.total-amount()==s.combat_mined,"combat takes priority")
      log("SIP-QA PHYSICAL SPACE RELEASE REQUEST")
    end
  end
  if phase%3==0 and phase<=102 then shot(("frame-%03d"):format(phase)) end
  if not firing and not s.released then
    s.released=e.tick;s.after=s.hits;s.mined=s.total-amount();log("SIP-QA PHYSICAL SPACE UP")
  end
  if s.released and e.tick>=s.released+24 and not s.saved then
    assert(s.hits==s.after and s.total-amount()==s.mined and s.hits>=9 and s.mined>0)
    assert(s.hold.get_item_count("copper-ore")==s.mined)
    s.garment=p.get_inventory(inv.character_armor)[1].item;s.saved=true
    game.auto_save("sip-armor-orbit")
    log("SIP-QA PASS physical key press and release, no-ammo harvest and combat, native pocket UI and daylight frames")
  end
end)
