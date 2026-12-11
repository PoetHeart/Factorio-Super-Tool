local N = require("names")
local copy = table.deepcopy
local util = require("util")
local gfx = "__super-item-pack__/graphics/orbit/"

local function gear_recipe(name, ingredients)
  local inputs = {}
  for _, part in ipairs(ingredients) do
    inputs[#inputs + 1] = {type = "item", name = part[1], amount = part[2]}
  end
  return {type = "recipe", name = name, enabled = true, energy_required = 0.5,
    ingredients = inputs, results = {{type = "item", name = name, amount = 1}}, allow_productivity = false}
end

return function(register, icon, tint_images)
  local chest = copy(data.raw.container["wooden-chest"])
  chest.name = N.chest
  chest.minable = {mining_time = 0.2, result = N.chest}
  chest.icon, chest.icons = nil, icon("wooden-chest", {1, 0.84, 0.58}, "transport-belt")
  chest.inventory_size = 256
  chest.inventory_type = "with_custom_stack_size"
  chest.inventory_properties = {stack_size_min = 1000, stack_size_max = 1000, with_bar = true}
  chest.quality_affects_inventory_size = false
  chest.next_upgrade, chest.fast_replaceable_group = nil, nil
  tint_images(chest.picture, {0.92, 0.83, 0.65})
  data:extend({chest})
  register(chest, "z[sip-flow]", {{"wood", 1}}, 10, "storage", 50)

  local hold = copy(chest)
  hold.name, hold.inventory_size = N.pocket, 128
  hold.inventory_properties.with_bar = false
  hold.hidden, hold.hidden_in_factoriopedia = true, true
  hold.flags = {"placeable-off-grid", "not-on-map", "not-blueprintable", "not-deconstructable",
    "not-upgradable", "hide-alt-info", "no-automated-item-insertion", "no-automated-item-removal"}
  hold.minable, hold.corpse, hold.dying_explosion = nil, nil, nil
  hold.collision_mask, hold.collision_box = {layers = {}}, {{0,0},{0,0}}
  hold.selection_box, hold.selectable_in_game = {{0,0},{0,0}}, false
  hold.picture, hold.circuit_connector = util.empty_sprite(), nil
  local access = {type = "proxy-container", name = "sip-hold-access", hidden = true,
    hidden_in_factoriopedia = true, icons = copy(chest.icons), flags = copy(hold.flags),
    max_health = 1, collision_box = copy(hold.collision_box), collision_mask = {layers = {}},
    selection_box = {{0,0},{0,0}}, selectable_in_game = false, picture = util.empty_sprite()}

  local armor = copy(data.raw.armor["light-armor"])
  armor.name, armor.inventory_size_bonus = N.armor, 120
  armor.icon, armor.icons = nil, icon("light-armor", {0.58, 0.98, 0.92}, "wooden-chest")
  armor.order, armor.equipment_grid, armor.factoriopedia_simulation = "a[sip-cargo]", "sip-armor-identity", nil
  local gun = copy(data.raw.gun.pistol)
  gun.name, gun.stack_size, gun.order = N.gun, 1, "a[sip-orbit]"
  gun.icon, gun.icons = gfx .. "icon.png", nil
  gun.flags = nil
  gun.attack_parameters = {type = "projectile", ammo_category = N.gun, range = 24, cooldown = 15,
    movement_slow_down_factor = 0, ammo_consumption_modifier = 0,
    ammo_type = {target_type = "position", action = {type = "direct", action_delivery = {type = "instant"}}}}
  data:extend({hold, access, armor, gun, {type = "ammo-category", name = N.gun},
    {type = "sprite", name = "sip-pod-shadow", filename = gfx .. "shadow.png", size = 64, scale = 0.65},
    {type = "sprite", name = "sip-pod-flare", filename = gfx .. "flare.png", size = 64, scale = 0.39},
    {type = "sound", name = "sip-pod-shot", category = "weapon",
      variations = {{filename = "__base__/sound/fight/laser-1.ogg", volume = 0.55},
                    {filename = "__base__/sound/fight/laser-2.ogg", volume = 0.55}}},
    {type = "equipment-category", name = "sip-armor-identity"},
    {type = "equipment-grid", name = "sip-armor-identity", width = 1, height = 1, locked = true,
      equipment_categories = {"sip-armor-identity"}},
    {type = "shortcut", name = N.open_pocket, action = "lua", order = "z[sip-hold]",
      icon = "__base__/graphics/icons/wooden-chest.png", icon_size = 64,
      small_icon = "__base__/graphics/icons/wooden-chest.png", small_icon_size = 64,
      localised_name = {"sip.open-hold"}, associated_control_input = N.open_pocket},
    {type = "custom-input", name = N.open_pocket, key_sequence = "CONTROL + ALT + B", consuming = "none"},
    gear_recipe(N.armor, {{"iron-ore",16},{"copper-ore",8},{"wood",2}}),
    gear_recipe(N.gun, {{"iron-ore",12},{"copper-ore",12},{"stone",4}})})
  for i = 0, 15 do
    data:extend({{type = "sprite", name = "sip-pod-" .. i, filename = gfx .. "pods.png",
      width = 128, height = 128, x = (i % 4) * 128, y = math.floor(i / 4) * 128, scale = 0.39}})
  end
end
