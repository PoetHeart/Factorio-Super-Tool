local N = require("names")
local Armor = {}
local surface_name = "sip-private-armor-storage"
local inventory = defines.inventory

function Armor.init()
  storage.holds = storage.holds or {}
  storage.hold_registrations = storage.hold_registrations or {}
  storage.hold_views = storage.hold_views or {}
end

local function worn(player)
  local character = player.character
  if not character or not character.valid then return end
  local slot = character.get_inventory(inventory.character_armor)[1]
  if slot.valid_for_read and slot.name == N.armor then return slot end
end

local function vault()
  local surface = game.get_surface(surface_name)
  if not surface then
    surface = game.create_surface(surface_name, {width = 32, height = 32, default_enable_all_autoplace_controls = false})
    surface.request_to_generate_chunks({0,0}, 0)
    surface.force_generate_chunk_requests()
    for _, force in pairs(game.forces) do force.set_surface_hidden(surface, true) end
  end
  return surface
end

function Armor.for_player(player)
  local slot = worn(player)
  if not slot then return end
  local id = slot.item_number
  local hold = storage.holds[id]
  if not hold or not hold.valid then
    hold = vault().create_entity{name = N.pocket, position = {0,0}, force = "neutral", create_build_effect_smoke = false}
    hold.destructible, hold.operable = false, false
    storage.holds[id] = hold
    local registration = script.register_on_object_destroyed(slot.item)
    storage.hold_registrations[registration] = id
  end
  return hold, id
end

function Armor.inventory(player)
  local hold = Armor.for_player(player)
  return hold and hold.get_inventory(inventory.chest)
end

local function rescue_self(player, view)
  local hold = storage.holds[view.id]
  if not hold or not hold.valid then return end
  local contents = hold.get_inventory(inventory.chest)
  if contents.get_item_count(N.armor) == 0 then return end
  for i = 1, #contents do
    local slot = contents[i]
    if slot.valid_for_read and slot.name == N.armor and slot.item_number == view.id then
      -- Shift-clicking the worn armor into its own panel must leave it accessible.
      local main = player.get_main_inventory()
      if main then main.transfer_from_stack(slot) end
      if slot.valid_for_read then
        local dropped = view.entity.surface.spill_item_stack{position = view.entity.position, stack = slot,
          enable_looted = true, allow_belts = false}
        if dropped[1] and dropped[1].valid and dropped[1].stack.swap_stack(slot) then slot.clear() end
      end
      break
    end
  end
end

function Armor.close(player)
  local view = storage.hold_views[player.index]
  if not view then return end
  storage.hold_views[player.index] = nil
  if view.entity.valid then
    rescue_self(player, view)
    if player.opened == view.entity then player.opened = nil end
    view.entity.destroy()
  end
end

function Armor.refresh(player)
  if not player then return end
  local slot = worn(player)
  player.set_shortcut_available(N.open_pocket, slot ~= nil)
  local view = storage.hold_views[player.index]
  if view and (not slot or slot.item_number ~= view.id) then Armor.close(player) end
end

function Armor.open(player)
  if storage.hold_views[player.index] then Armor.close(player); return end
  local hold, id = Armor.for_player(player)
  if not hold then return end
  local character = player.character
  if player.controller_type ~= defines.controllers.character then return end
  local proxy = character.surface.create_entity{name = "sip-hold-access", position = character.position,
    force = character.force, create_build_effect_smoke = false}
  proxy.destructible = false
  proxy.proxy_target_entity, proxy.proxy_target_inventory = hold, inventory.chest
  player.opened = proxy
  if player.opened ~= proxy then proxy.destroy(); return end
  storage.hold_views[player.index] = {entity = proxy, id = id}
end

function Armor.destroyed(registration)
  local id = storage.hold_registrations[registration]
  if not id then return end
  storage.hold_registrations[registration] = nil
  local hold = storage.holds[id]
  storage.holds[id] = nil
  if hold and hold.valid then hold.destroy() end
end

function Armor.update_views()
  for index, view in pairs(storage.hold_views) do
    local p = game.get_player(index)
    if p and (not p.character or not view.entity.valid or p.opened ~= view.entity) then Armor.close(p) end
  end
end

return Armor
