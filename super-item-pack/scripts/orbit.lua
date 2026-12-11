local N = require("names")
local Armor = require("scripts.armor")
local Orbit = {}
local period, damage, tau = 15, 120, 2 * math.pi
local ores = {["iron-ore"] = true, ["copper-ore"] = true, coal = true, stone = true}

function Orbit.init()
  storage.orbits = storage.orbits or {}
  storage.harvest_buffer = storage.harvest_buffer or game.create_inventory(8)
end

local function equipped(player)
  local body = player.character
  if not body or player.controller_type ~= defines.controllers.character or body.vehicle then return end
  local guns = body.get_inventory(defines.inventory.character_guns)
  local slot = guns[body.selected_gun_index]
  if slot.valid_for_read and slot.name == N.gun then return body end
end

local function destroy(object)
  if object and object.valid then object.destroy() end
end

local function clear_pulse(pod)
  if pod.lines then
    for _, line in ipairs(pod.lines) do destroy(line) end
    destroy(pod.flash)
    pod.lines, pod.flash = nil, nil
  end
end

function Orbit.clear(index)
  local formation = storage.orbits[index]
  if not formation then return end
  for _, pod in ipairs(formation.pods) do
    clear_pulse(pod)
    destroy(pod.sprite)
    destroy(pod.shadow)
  end
  storage.orbits[index] = nil
end

local function form(body)
  local formation = {body = body, surface = body.surface, pods = {}, next_shot = 0}
  for i = 1, 3 do
    local function sprite(name, layer)
      return rendering.draw_sprite{sprite = name, surface = body.surface, target = body.position, render_layer = layer}
    end
    formation.pods[i] = {sprite = sprite("sip-pod-0", "air-object"), shadow = sprite("sip-pod-shadow", "object-under")}
  end
  return formation
end

local function distance(a, b)
  return (a.x-b.x)^2 + (a.y-b.y)^2
end

local function positions(formation, tick)
  local center = formation.body.position
  for i, pod in ipairs(formation.pods) do
    local angle = tau * ((tick % 180) / 180 + (i-1)/3)
    local x = center.x + 1.80 * math.cos(angle)
    local ground = center.y + 1.46 * math.sin(angle)
    pod.position = {x = x, y = ground - 1.05 + 0.07 * math.sin(2*angle)}
    pod.shadow.target = {x + 0.30, ground + 0.14}
    pod.sprite.target = pod.position
    pod.azimuth = angle / tau + .25
  end
end

local function resource(e)
  if not e or not e.valid or not e.minable then return false end
  if e.type == "resource" then return ores[e.name] end
  if e.type ~= "tree" and not (e.type == "simple-entity" and e.prototype.count_as_rock_for_filtered_deconstruction) then return false end
  local products = e.prototype.mineable_properties.products
  return products and #products > 0 and e.force.name == "neutral"
end

local function ordered(entities, center)
  table.sort(entities, function(a, b)
    local ap, bp = a.position, b.position
    local da, db = distance(ap, center), distance(bp, center)
    if da ~= db then return da < db end
    if ap.x ~= bp.x then return ap.x < bp.x end
    if ap.y ~= bp.y then return ap.y < bp.y end
    return (a.unit_number or 0) < (b.unit_number or 0)
  end)
  return entities
end

local function enemies(body)
  local found = {}
  for _, e in pairs(body.surface.find_entities_filtered{position = body.position, radius = 24,
    type = {"unit", "unit-spawner", "turret"}}) do
    if e.destructible and body.force.is_enemy(e.force) and distance(e.position,body.position) <= 24^2 then
      found[#found+1] = e
    end
  end
  return ordered(found, body.position)
end

local function targets(player, body)
  local selected, found = player.selected, {}
  for _, e in pairs(body.surface.find_entities_filtered{position = body.position, radius = 12,
    type = {"tree","resource","simple-entity"}}) do
    if resource(e) and distance(e.position, body.position) <= 12^2 and e ~= selected then found[#found+1] = e end
  end
  ordered(found, body.position)
  if resource(selected) and selected.surface == body.surface and distance(selected.position,body.position) <= 12^2 then
    table.insert(found, 1, selected)
  end
  return found
end

local function deposit(inventories, item, count)
  for _, inv in ipairs(inventories) do
    count = count - inv.insert{name = item, count = count}
    if count == 0 then return true end
  end
  return false
end

local function space_for(inventories, products)
  -- Count the same empty slot only once when a rock can produce several different items.
  local used = {}
  for _, spec in ipairs(products) do
    if spec.type ~= "item" then return false end
    local need = spec.amount or spec.amount_max or 1
    for i, inv in ipairs(inventories) do
      local size = inv.entity_owner and inv.entity_owner.name == N.pocket and 1000 or prototypes.item[spec.name].stack_size
      local empty = inv.count_empty_stacks()
      local capacity = inv.get_insertable_count(spec.name)
      local partial = math.max(0, capacity - empty * size)
      local take = math.min(need, math.max(0, capacity - (used[i] or 0)*size))
      used[i] = (used[i] or 0) + math.ceil(math.max(0, take - partial)/size)
      need = need - take
      if need == 0 then break end
    end
    if need > 0 then return false end
  end
  return true
end

local function harvest(target, inventories)
  if target.type == "resource" then
    if not deposit(inventories, target.name, 1) then return false end
    if target.amount == 1 then target.deplete() else target.amount = target.amount - 1 end
    return true
  end
  if not space_for(inventories, target.prototype.mineable_properties.products) then return false end
  if target.health and target.health > damage then
    target.health = target.health - damage
    return true
  end
  local buffer = storage.harvest_buffer
  local surface, position = target.surface, target.position
  if not target.mine{inventory = buffer, force = false, raise_destroyed = true} then return false end
  for _, inv in ipairs(inventories) do inv.transfer_from_inventory(buffer) end
  -- Other mods can change inventory capacity synchronously during the mined-entity event.
  if not buffer.is_empty() then
    for i = 1, #buffer do
      if buffer[i].valid_for_read then
        surface.spill_item_stack{position = position, stack = buffer[i], allow_belts = false, enable_looted = true}
        buffer[i].clear()
      end
    end
  end
  return true
end

local function aim(pod, point)
  local dx, dy = point.x - pod.position.x, point.y - pod.position.y
  return math.atan2(dx, -dy) / tau
end

local function muzzle(pod, heading)
  local angle = heading * tau
  return {pod.position.x + .59*math.sin(angle), pod.position.y - .59*math.cos(angle)}
end

local function pulse(formation, pod, point, tick)
  clear_pulse(pod)
  pod.until_tick, pod.point = tick + 6, point
  local from = muzzle(pod, aim(pod, point))
  local function ray(width, color)
    return rendering.draw_line{surface = formation.surface, from = from, to = point, width = width, color = color,
      time_to_live = 7}
  end
  pod.lines = {ray(7, {.04,.50,.52,.32}), ray(3.7, {.18,.97,.92,.87}), ray(1.4, {.95,1,.88,1})}
  pod.flash = rendering.draw_sprite{surface = formation.surface, target = from, sprite = "sip-pod-flare",
    render_layer = "air-object", time_to_live = 7}
end

local function volley(player, formation, tick)
  local body = formation.body
  local candidates = enemies(body)
  local fighting = #candidates > 0
  local inventories
  if not fighting then
    candidates = targets(player, body)
    if #candidates == 0 then return end
    local main, hold = body.get_main_inventory(), Armor.inventory(player)
    inventories = hold and {hold, main} or {main}
  end
  local fired, index = false, 1
  for _, pod in ipairs(formation.pods) do
    while candidates[index] and not candidates[index].valid do index = index + 1 end
    local target = candidates[index]
    if not target then break end
    local pos = target.position
    local center = {x = pos.x, y = pos.y - (fighting and .32 or target.type == "tree" and .65 or 0)}
    if fighting then target.damage(damage, body.force, "laser", body)
    elseif not harvest(target, inventories) then break end
    pulse(formation, pod, center, tick)
    fired = true
  end
  if fired then formation.surface.play_sound{path = "sip-pod-shot", position = body.position, volume_modifier = .52} end
end

local function draw(pod, tick, firing)
  local heading = pod.azimuth
  if pod.lines and (not firing or tick >= pod.until_tick) then clear_pulse(pod) end
  if pod.lines then
    heading = aim(pod, pod.point)
    local at = muzzle(pod, heading)
    for _, line in ipairs(pod.lines) do if line.valid then line.from = at end end
    if pod.flash.valid then pod.flash.target = at end
  end
  local frame = math.floor(heading * 16 + .5) % 16
  if pod.frame ~= frame then pod.sprite.sprite = "sip-pod-" .. frame; pod.frame = frame end
end

function Orbit.update(tick)
  for _, player in pairs(game.connected_players) do
    local body = equipped(player)
    local index, formation = player.index, storage.orbits[player.index]
    if formation and (formation.body ~= body or not body or body.surface ~= formation.surface) then
      Orbit.clear(index); formation = nil
    end
    if body then
      if not formation then formation = form(body); storage.orbits[index] = formation end
      positions(formation, tick)
      local firing = player.shooting_state.state == defines.shooting.shooting_enemies
      if firing and tick >= formation.next_shot then
        formation.next_shot = tick + period
        volley(player, formation, tick)
      end
      for _, pod in ipairs(formation.pods) do draw(pod, tick, firing) end
    end
  end
end

return Orbit
