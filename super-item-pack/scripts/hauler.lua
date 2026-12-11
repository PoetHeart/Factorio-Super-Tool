local N = require("names")
local H = {}
local S = defines.entity_status_diode
local STEP = 0.32 -- tiles per two game ticks

local function status(r, key, diode)
  if r.status == key then return end
  r.status = key
  r.entity.custom_status = {diode = diode, label = {"sip."..key}}
end

function H.add(e)
  local id = e.unit_number
  if storage.haulers[id] then return storage.haulers[id] end
  local r = {entity = e, cargo = game.create_inventory(N.capacity), count = 0, due = 0,
             pos = e.position, surface = e.surface, heading = 0, registration = script.register_on_object_destroyed(e)}
  storage.haulers[id], storage.robot_registrations[r.registration] = r, id
  status(r, "unbound", S.yellow)
  return r
end

function H.allowed(r, chest)
  return chest and chest.valid and N.chests[chest.name] and chest.force == r.entity.force and chest.surface == r.entity.surface
end

function H.bind(robot, source, target)
  if not (robot and robot.valid and robot.name == N.robot) then return false end
  local r = H.add(robot)
  if not H.allowed(r, source) or not H.allowed(r, target) or source == target then return false end
  r.source, r.target, r.bound, r.due = source, target, true, 0
  status(r, r.count > 0 and "delivering" or "collecting", S.green)
  return true
end

local function count(s) return s.valid_for_read and s.count or 0 end

-- Move actual stacks, including blueprint data, durability, ammo, tags and quality.
-- The red inventory bar applies to deliveries, exactly as for an inserter.
local function give(s, inv)
  if not inv or not inv.valid or not s.valid_for_read then return 0 end
  local before, name, quality = s.count, s.name, s.quality.name
  local last = inv.supports_bar() and math.min(#inv, inv.get_bar()-1) or #inv
  for pass = 1, 2 do
    for i = 1, last do
      local d = inv[i]
      if (pass == 1 and d.valid_for_read and d.name == name and d.quality.name == quality)
        or (pass == 2 and not d.valid_for_read) then
        d.transfer_stack(s)
        if not s.valid_for_read then return before end
      end
    end
  end
  return before - count(s)
end

local function load(r)
  local inv = r.source.get_inventory(defines.inventory.chest)
  local kind, quality, k = nil, nil, 1
  for i = 1, #inv do
    local s = inv[i]
    if s.valid_for_read then
      if not kind then kind, quality = s.name, s.quality.name end
      if s.name == kind and s.quality.name == quality then
        local slot = r.cargo[k]
        slot.transfer_stack(s, math.min(s.count, N.capacity-r.count))
        local moved = count(slot)
        if moved > 0 then k, r.count = k+1, r.count+moved end
        if r.count == N.capacity then break end
      end
    end
  end
end

local function fly(r, chest)
  local e, to = r.entity, chest.position
  -- Hover just north of the lid so the chest itself remains easy to click.
  local x, y = to.x, to.y - 0.95
  local pos = e.position
  local dx, dy = x-pos.x, y-pos.y
  local dist = math.sqrt(dx*dx + dy*dy)
  if dist > 0.001 then
    r.heading = math.floor(math.atan2(dx, -dy) * (8/math.pi) + 0.5) % 16
    local f = math.min(1, STEP/dist)
    if not e.teleport({pos.x+dx*f, pos.y+dy*f}) then return false end
    r.pos, r.surface = e.position, e.surface
  end
  e.graphics_variation = 1 + r.heading + (r.count > 0 and 16 or 0)
  return dist <= STEP
end

function H.update(tick)
  for _, r in pairs(storage.haulers) do
    if r.bound and tick >= r.due and r.entity.valid then
      if not H.allowed(r, r.source) or not H.allowed(r, r.target) then
        r.source, r.target, r.bound = nil, nil, false
        status(r, "route-lost", S.red)
        local p = r.entity.last_user
        if p and p.valid then p.print({"sip.route-lost-message", math.floor(r.pos.x), math.floor(r.pos.y)}) end
      elseif r.count == 0 then
        if fly(r, r.source) then
          load(r)
          if r.count == 0 then status(r, "empty-source", S.yellow); r.due = tick + 30
          else status(r, "delivering", S.green) end
        end
      elseif fly(r, r.target) then
        local inv = r.target.get_inventory(defines.inventory.chest)
        for i = 1, #r.cargo do
          local s = r.cargo[i]
          if s.valid_for_read then r.count = r.count - give(s, inv) end
        end
        if r.count > 0 then status(r, "full-target", S.yellow); r.due = tick + 30
        else status(r, "collecting", S.green) end
      end
    end
  end
end

function H.remove(id, recipient)
  local r = storage.haulers[id]
  if not r then return end
  local surface, pos = r.surface, r.pos
  if r.entity.valid then surface, pos = r.entity.surface, r.entity.position end
  -- For silent script destruction, the last valid location is kept in storage.
  for i = 1, #r.cargo do
    local s = r.cargo[i]
    if s.valid_for_read then
      give(s, recipient)
      if s.valid_for_read and surface.valid then
        surface.spill_item_stack{position = pos, stack = s, enable_looted = true, allow_belts = false,
                                 use_start_position_on_failure = true, max_radius = 16}
      end
    end
  end
  r.cargo.destroy()
  storage.robot_registrations[r.registration], storage.haulers[id] = nil, nil
end

return H
