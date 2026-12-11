local G = {}
local STATUS = defines.entity_status_diode
local JOULES_PER_TICK = 1000000 / 60

local function field(e, r)
  local box, c = e.bounding_box, r.tile
  if c and c.valid and c.surface == e.surface then
    local p = c.position
    if p.x >= box.left_top.x and p.x <= box.right_bottom.x
       and p.y >= box.left_top.y and p.y <= box.right_bottom.y then return c end
  end
  c = e.surface.find_entities_filtered{area = box, type = "resource", name = "coal", limit = 1}[1]
  r.tile = c
  return c
end

function G.add(e)
  storage.generators[e.unit_number] = {entity = e, due = 0}
end

function G.update(tick)
  for id, r in pairs(storage.generators) do
    if tick >= r.due then
      local e = r.entity
      if not e.valid then
        storage.generators[id] = nil
      else
        local burner = e.burner
        local left = burner.remaining_burning_fuel
        if burner.currently_burning and left > 0 then
          -- Earliest possible fuel exhaustion at full load. A low-load grid waits longer.
          r.due = tick + math.max(1, math.floor(left / JOULES_PER_TICK))
        else
          local coal = field(e, r)
          if not coal then
            e.custom_status = {diode = STATUS.red, label = {"sip.no-coal"}}
            r.due = tick + 60
          elseif not e.is_connected_to_electric_network() then
            e.custom_status = nil
            r.due = tick + 10
          else
            -- No coal item is created. The native burner carries unused energy across saves.
            if coal.amount == 1 then coal.deplete() else coal.amount = coal.amount - 1 end
            burner.currently_burning = {name = "coal", quality = "normal"}
            burner.remaining_burning_fuel = prototypes.item.coal.fuel_value
            e.custom_status = nil
            r.due = tick + 1
          end
        end
      end
    end
  end
end

return G
