local inv=defines.inventory
local armor,gun="sip-cargo-armor","sip-orbit-lasers"
local function worn(p) return p.get_inventory(inv.character_armor)[1] end
local function tick_shoot(p) p.shooting_state={state=defines.shooting.shooting_enemies,position={3,0}} end
local function quiet(p) p.shooting_state={state=defines.shooting.not_shooting,position=p.position} end
local function equip(p)
  if not p.character then p.create_character() end
  p.teleport({0,0},storage.sf);p.clear_items_inside()
  worn(p).set_stack{name=armor,count=1}
  p.get_inventory(inv.character_guns)[1].set_stack{name=gun,count=1};p.character.selected_gun_index=1
end
local function setup()
  local sf=game.surfaces[1]
  storage.sf=sf;storage.ore=sf.create_entity{name="iron-ore",position={2.5,.5},amount=500}
  storage.swap=sf.create_entity{name="steel-chest",position={-2.5,.5},force="player"}
end
script.on_event(defines.events.on_player_joined_game,function(e)
 log("SIP-QA joined player "..e.player_index)
end)
local function test(e)
  local s=storage
  if not s.sf then setup() end
  if s.finished or #game.connected_players < 2 then return end
  local a,b=game.connected_players[1],game.connected_players[2]
  if not s.started then
    s.started=e.tick;equip(a);equip(b)
    s.id_a,s.id_b=worn(a).item_number,worn(b).item_number
    assert(s.id_a~=s.id_b)
  end
  local dt=e.tick-s.started
  if dt<8 then tick_shoot(a);quiet(b) end
  if dt==9 then
    local v=game.get_surface("sip-private-armor-storage");s.hold=assert(v.find_entities_filtered{name="sip-armor-hold"}[1])
    assert(s.hold.get_item_count("iron-ore")==3)
    s.hold.insert{name="steel-plate",count=1001};quiet(a)
  end
  if dt==10 then tick_shoot(b) end
  if dt==15 then
    quiet(b)
    local holds=game.get_surface("sip-private-armor-storage").find_entities_filtered{name="sip-armor-hold"}
    assert(#holds==2)
    s.other=holds[1]==s.hold and holds[2] or holds[1];assert(s.other.get_item_count("iron-ore")==3)
    s.other.insert{name="copper-plate",count=62}
    assert(worn(a).swap_stack(worn(b)));assert(worn(b).item_number==s.id_a and worn(a).item_number==s.id_b)
  end
  if dt>=24 and dt<32 then tick_shoot(b) end
  if dt==34 then
    quiet(b)
    assert(s.hold.get_item_count("iron-ore")==6 and s.other.get_item_count("iron-ore")==3,"player B harvested to player A's physical armor")
    b.character.die()
  end
  if dt==37 then
    local corpse=s.sf.find_entities_filtered{type="character-corpse"}[1]
    assert(corpse,"physical corpse")
    local recovered=assert(corpse.get_inventory(inv.character_corpse).find_item_stack(armor))
    assert(recovered.item_number==s.id_a)
    s.swap.get_inventory(inv.chest)[1].transfer_stack(recovered)
    if b.ticks_to_respawn then b.ticks_to_respawn=1 end
  end
  if dt==50 then
    if not b.character then b.create_character() end
    b.teleport({0,0},s.sf);worn(b).transfer_stack(s.swap.get_inventory(inv.chest)[1])
    assert(worn(b).item_number==s.id_a and s.hold.get_item_count("steel-plate")==1001 and s.other.get_item_count("copper-plate")==62)
    s.finished=true
    log("SIP-QA PASS two game players exchanged armor, collected into separate holds, recovered the same armor from a corpse")
  end
end
script.on_event(defines.events.on_tick,function(e)
  if storage.failed then return end
  local ok,err=pcall(test,e)
  if not ok then storage.failed=true;log("SIP-QA FAIL exchange "..tostring(err)) end
end)
