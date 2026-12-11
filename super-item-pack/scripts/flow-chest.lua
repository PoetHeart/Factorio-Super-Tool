local N = require("names")
local Chest = {}
local belts = {"transport-belt", "underground-belt", "splitter"}
local belt_types = {["transport-belt"] = true, ["underground-belt"] = true, splitter = true}
local sides = {{0,-1}, {1,0}, {0,1}, {-1,0}}
local unit = 1/256 -- Factorio's belt coordinate resolution.
local gap = 0.25

function Chest.init()
  storage.flow_chests = storage.flow_chests or {}
  storage.flow_scratch = storage.flow_scratch or game.create_inventory(1)
end

function Chest.touch(entity)
  if entity.name == N.chest then
    storage.flow_chests[entity.unit_number] = {entity = entity, dirty = true, next_port = 1, slot = 1}
  elseif belt_types[entity.type] then
    local b = entity.bounding_box
    local area = {{b.left_top.x-2, b.left_top.y-2}, {b.right_bottom.x+2, b.right_bottom.y+2}}
    for _, chest in pairs(entity.surface.find_entities_filtered{area = area, name = N.chest}) do
      local r = storage.flow_chests[chest.unit_number]
      if r then r.dirty = true end
    end
  end
end

function Chest.remove(entity)
  if entity.name == N.chest then storage.flow_chests[entity.unit_number] = nil
  else Chest.touch(entity) end
end

local function near_face(point, cx, cy, dx, dy)
  local x, y = point.x - cx, point.y - cy
  return math.abs(x*dx + y*dy) < 0.04 and math.abs(x*dy - y*dx) < 0.43
end

local function connections(r)
  local e, inputs, outputs = r.entity, {}, {}
  local pos = e.position
  for _, side in ipairs(sides) do
    local dx, dy = side[1], side[2]
    local belt = e.surface.find_entities_filtered{type = belts, force = e.force,
      position = {pos.x + dx, pos.y + dy}, limit = 1}[1]
    if belt then
      local max_line = belt.type == "splitter" and belt.get_max_transport_line_index() or 2
      local cx, cy = pos.x + dx*.5, pos.y + dy*.5
      for i = 1, max_line do
        local line = belt.get_transport_line(i)
        -- Position zero is the leading end. Splitters have separate front and rear half-lines.
        local port = {line = line, belt = belt, speed = belt.prototype.belt_speed,
          position = belt.position, direction = belt.direction}
        if near_face(line.get_line_item_position(0), cx, cy, dx, dy) then
          inputs[#inputs+1] = port
        elseif near_face(line.get_line_item_position(line.line_length), cx, cy, dx, dy) then
          outputs[#outputs+1] = port
        end
      end
    end
  end
  r.inputs, r.outputs, r.dirty = inputs, outputs, false
end

local function ready(r, port)
  if not port.belt.valid or not port.line.valid then r.dirty = true; return false end
  local at = port.belt.position
  if at.x ~= port.position.x or at.y ~= port.position.y or port.belt.direction ~= port.direction
      or port.belt.surface_index ~= r.entity.surface_index then
    r.dirty = true
    return false
  end
  return port.belt.status ~= defines.entity_status.disabled_by_control_behavior
end

local function source_slot(r, inv)
  for _ = 1, #inv do
    local slot = inv[r.slot]
    if slot.valid_for_read then return slot end
    r.slot = r.slot % #inv + 1
  end
end

local function emit(r, inv, port, tick)
  local speed = port.speed
  -- Place each item at its sub-tick position. Emitting only at the tile edge caps a 90/s belt at 60/s.
  local distance = tick * speed
  if math.floor(distance / gap) == math.floor((distance - speed) / gap) then return false end
  local line = port.line
  local position = line.line_length - unit - distance % gap
  if not line.can_insert_at(position) then return false end
  local source = source_slot(r, inv)
  if not source then return false end
  local hand = storage.flow_scratch[1]
  hand.transfer_stack(source, 1)
  if not hand.valid_for_read then return false end
  if line.insert_at(position, hand) then
    -- insert_at copies the item. Swap the original onto the belt so an armor's hold,
    -- blueprint identity and partially used magazines travel with the physical item.
    local placed = line[#line]
    if not hand.item or placed.swap_stack(hand) then hand.clear(); return true end
    placed.clear()
  end
  source.transfer_stack(hand)
  return false
end

local function transfer(r, tick)
  if #r.inputs == 0 and #r.outputs == 0 then return end
  local inv = r.entity.get_inventory(defines.inventory.chest)
  for _, port in ipairs(r.inputs) do
    if ready(r, port) then
      local line = port.line
      if #line > 0 and line.get_item_position(1) <= math.max(0.125, port.speed) + unit then
        inv.transfer_from_stack(line[1])
      end
    end
  end
  local count = #r.outputs
  if count == 0 or inv.is_empty() then return end
  local first = r.next_port
  for offset = 0, count - 1 do
    local index = (first - 1 + offset) % count + 1
    local port = r.outputs[index]
    if ready(r, port) and emit(r, inv, port, tick) then
      r.next_port = index % count + 1
      if inv.is_empty() then break end
    end
  end
end

function Chest.update(tick)
  for id, r in pairs(storage.flow_chests) do
    if r.entity.valid then
      if r.dirty or (tick + id) % 241 == 0 then connections(r) end
      transfer(r, tick)
    else
      storage.flow_chests[id] = nil
    end
  end
end

return Chest
