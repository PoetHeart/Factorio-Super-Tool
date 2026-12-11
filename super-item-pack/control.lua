local N = require("names")
local H = require("scripts.hauler")
local G = require("scripts.generator")
local D = require("scripts.drill")
local T = require("scripts.turret")
local Chest = require("scripts.flow-chest")
local Armor = require("scripts.armor")
local Orbit = require("scripts.orbit")
local ev = defines.events

local function init()
  storage.haulers = storage.haulers or {}
  storage.robot_registrations = storage.robot_registrations or {}
  storage.generators = storage.generators or {}
  storage.editors = storage.editors or {}
  storage.begin_next_tick = storage.begin_next_tick or {}
  D.init();T.init();T.sync_all()
  Chest.init();Armor.init();Orbit.init()
  for _, player in pairs(game.players) do Armor.refresh(player) end
end
script.on_init(init)
script.on_configuration_changed(init)

local function start_pick(player, robot)
  if not (player and player.valid and robot and robot.valid and robot.force == player.force
      and robot.surface == player.surface) then return end
  if not player.cursor_stack or not player.clear_cursor() then player.print({"sip.clear-hand"}); return end
  player.cursor_stack.set_stack{name = N.selector, count = 1}
  storage.editors[player.index] = {robot = robot}
  player.print({"sip.pick-source"})
end

local function build(e, player_index)
  if not (e and e.valid) then return end
  Chest.touch(e)
  if e.name == N.robot then
    H.add(e)
    -- The engine finishes consuming the placement stack before we put a tool in the hand.
    if player_index then storage.begin_next_tick[player_index] = e end
  elseif e.name == N.generator then G.add(e)
  elseif e.name == N.drill then D.add(e)
  else D.touch(e) end
end
script.on_event({ev.on_built_entity, ev.on_robot_built_entity, ev.script_raised_built, ev.script_raised_revive},
  function(event) build(event.entity, event.player_index) end)
script.on_event(ev.on_entity_cloned, function(event) build(event.destination) end)

script.on_event(N.configure, function(event)
  local p = game.get_player(event.player_index)
  local e = p and p.selected
  if e and e.valid and e.name == N.robot then start_pick(p, e)
  elseif p then p.print({"sip.hover-robot"}) end
end)

local function pick(event)
  if event.item ~= N.selector then return end
  local p = game.get_player(event.player_index)
  local edit = storage.editors[p.index]
  if not (edit and edit.robot.valid and edit.robot.force == p.force and edit.robot.surface == event.surface) then
    storage.editors[p.index] = nil
    p.clear_cursor()
    p.print({"sip.pick-cancelled"})
    return
  end
  local r = H.add(edit.robot)
  local chest = #event.entities == 1 and event.entities[1]
  if not H.allowed(r, chest) then p.print({"sip.only-chests"}); return end
  if not edit.source or not edit.source.valid then
    edit.source = chest
    p.print({"sip.pick-target"})
  elseif chest == edit.source then p.print({"sip.same-chest"})
  elseif H.bind(edit.robot, edit.source, chest) then
    storage.editors[p.index] = nil
    p.clear_cursor()
    p.print({"sip.route-set", math.floor(edit.source.position.x), math.floor(edit.source.position.y),
             math.floor(chest.position.x), math.floor(chest.position.y)})
  else p.print({"sip.only-chests"}) end
end
script.on_event({ev.on_player_selected_area, ev.on_player_alt_selected_area}, pick)
script.on_event(ev.on_player_cursor_stack_changed, function(event)
  if not storage.editors[event.player_index] then return end
  local c = game.get_player(event.player_index).cursor_stack
  if not (c and c.valid_for_read and c.name == N.selector) then storage.editors[event.player_index] = nil end
end)
script.on_event(ev.on_player_removed, function(event)
  storage.editors[event.player_index], storage.begin_next_tick[event.player_index] = nil, nil
  Orbit.clear(event.player_index)
end)

script.on_event({ev.on_player_mined_entity, ev.on_robot_mined_entity, ev.on_entity_died, ev.script_raised_destroy},
  function(event)
    local e = event.entity
    Chest.remove(e)
    D.touch(e)
    if e.name==N.drill then
      local player=event.player_index and game.get_player(event.player_index)
      D.remove(e.unit_number,player and player.get_main_inventory() or nil)
    end
    if e.name == N.generator then storage.generators[e.unit_number] = nil
    elseif e.name == N.robot then
      local p = event.player_index and game.get_player(event.player_index)
      H.remove(e.unit_number, p and p.get_main_inventory() or nil)
    end
  end)
script.on_event(ev.on_object_destroyed, function(event)
  Armor.destroyed(event.registration_number)
  local id = storage.robot_registrations[event.registration_number]
  if id then H.remove(id) end
  local drill=storage.drill_regs[event.registration_number];if drill then D.remove(drill) end
end)
script.on_event(ev.on_tick, function(event)
  for i, e in pairs(storage.begin_next_tick) do
    storage.begin_next_tick[i] = nil
    start_pick(game.get_player(i), e)
  end
  G.update(event.tick)
  D.update(event.tick);T.update(event.tick)
  Chest.update(event.tick)
  Orbit.update(event.tick)
  Armor.update_views()
  if event.tick % 2 == 0 then H.update(event.tick) end
end)

-- Same validation and atomic route replacement as the in-game picker, for scenarios.
script.on_event(ev.on_gui_opened,function(event)
  if event.entity then T.panel(game.get_player(event.player_index),event.entity) end
end)
script.on_event(ev.on_gui_closed,function(event)
  local p = game.get_player(event.player_index)
  T.clear(p)
  local view = storage.hold_views[p.index]
  if view and event.entity == view.entity then Armor.close(p) end
end)
script.on_event(ev.on_lua_shortcut, function(event)
  if event.prototype_name == N.open_pocket then Armor.open(game.get_player(event.player_index)) end
end)
script.on_event(N.open_pocket, function(event) Armor.open(game.get_player(event.player_index)) end)
script.on_event({ev.on_player_armor_inventory_changed,ev.on_player_joined_game,ev.on_player_created,
  ev.on_player_respawned,ev.on_player_controller_changed},function(event)
  Armor.refresh(game.get_player(event.player_index))
end)
script.on_event({ev.on_pre_player_died,ev.on_player_left_game,ev.on_player_changed_surface,ev.on_pre_player_removed},function(event)
  local p=game.get_player(event.player_index)
  if p then Armor.close(p) end
  Orbit.clear(event.player_index)
end)
script.on_event(ev.on_gui_click,T.click)
script.on_event({ev.on_research_finished,ev.on_research_reversed},function(event) T.sync(event.research.force) end)
script.on_event({ev.on_force_created,ev.on_technology_effects_reset},function(event) T.sync(event.force) end)
script.on_event(ev.on_forces_merged,function(event) T.sync(event.destination) end)
script.on_event({ev.on_player_rotated_entity,ev.on_player_flipped_entity,ev.script_raised_teleported},function(event)
  local e=event.entity
  Chest.touch(e)
  if e.name==N.drill then local r=storage.drills[e.unit_number];if r then r.dirty=true end else D.touch(e) end
end)
remote.add_interface("super-item-pack", {set_route = H.bind, set_turret_range = T.set})
