local N = require("names")
local copy = table.deepcopy
local teal, amber, mint, copper = {0.40, 0.95, 1}, {1, 0.70, 0.28}, {0.48, 1, 0.64}, {1, 0.64, 0.40}

local function icon(name, tint, badge)
  local icons = {{icon = "__base__/graphics/icons/" .. name .. ".png", icon_size = 64, tint = tint}}
  if badge then
    icons[2] = {icon = "__base__/graphics/icons/" .. badge .. ".png", icon_size = 64, scale = 0.25, shift = {8, 8}}
  end
  return icons
end

local function tint_images(node, color)
  if type(node) ~= "table" or node.draw_as_shadow or node.draw_as_light or node.draw_as_glow then return end
  if node.filename or node.filenames or node.stripes then node.tint = color end
  for _, child in pairs(node) do
    if type(child) == "table" and child ~= color then tint_images(child, color) end
  end
end

data:extend({
  {type = "item-subgroup", name = N.group, group = "production", order = "z[sip]"},
  {type = "fuel-category", name = N.fuel}
})

local function machine(kind, base, name, tint, badge)
  local p = copy(data.raw[kind][base])
  p.name, p.minable = name, {mining_time = 0.2, result = name}
  p.icon, p.icons = nil, icon(base == "burner-generator" and "steam-engine" or base, tint, badge)
  p.hidden, p.hidden_in_factoriopedia = false, false
  p.next_upgrade, p.fast_replaceable_group, p.factoriopedia_simulation = nil, nil, nil
  tint_images(p.graphics_set or p.animation, tint)
  return p
end

local assembler = machine("assembling-machine", "assembling-machine-3", N.assembler, teal)
local furnace = machine("furnace", "electric-furnace", N.furnace, amber)
for _, p in ipairs({assembler, furnace}) do
  p.module_slots, p.allowed_effects = 0, {}
  p.effect_receiver = {uses_module_effects = false, uses_beacon_effects = false}
  p.crafting_speed = 3600
end

local generator = machine("burner-generator", "burner-generator", N.generator, copper, "coal")
generator.flags = {"placeable-neutral", "placeable-player", "player-creation"}
generator.max_power_output = "1MW"
generator.burner.effectivity = 1
-- No inventory item uses this category. Only the script can ignite mined coal.
generator.burner.fuel_categories = {N.fuel}
generator.burner.initial_fuel, generator.burner.initial_fuel_percent = nil, nil

local robot = {
  type = "simple-entity-with-owner", name = N.robot, icons = icon("logistic-robot", mint),
  flags = {"placeable-player", "player-creation", "placeable-off-grid", "not-blueprintable"},
  max_health = 150, minable = {mining_time = 0.12, result = N.robot},
  collision_box = copy(data.raw["logistic-robot"]["logistic-robot"].collision_box), collision_mask = {layers = {}},
  selection_box = {{-0.50,-0.65},{0.50,0.40}}, render_layer = "air-object",
  lower_render_layer = "object", random_variation_on_create = false,
  pictures = {}, lower_pictures = {}, subgroup = N.group, order = "c"
}
-- 16 headings, with separate empty and loaded frames from the original sprite sheet.
for load = 0, 1 do
  for d = 0, 15 do
    robot.pictures[#robot.pictures + 1] = {
      filename = "__base__/graphics/entity/logistic-robot/logistic-robot.png",
      width = 80, height = 84, x = d*80, y = load == 1 and 168 or 252,
      shift = {0,-0.10}, scale = 0.5, tint = mint
    }
    robot.lower_pictures[#robot.lower_pictures + 1] = {
      filename = "__base__/graphics/entity/logistic-robot/logistic-robot-shadow.png",
      width = 115, height = 57, x = d*115, y = load == 1 and 0 or 57,
      scale = 0.5, shift = {0.99,0.61}, draw_as_shadow = true
    }
  end
end
data:extend({assembler, furnace, robot, generator})

local function register(p, order, ingredients, amount, group, stack)
  local inputs = {}
  for _, v in ipairs(ingredients) do
    inputs[#inputs+1] = {type = "item", name = v[1], amount = v[2]}
  end
  data:extend({
    {type = "item", name = p.name, icons = copy(p.icons), subgroup = group or N.group, order = order,
     stack_size = stack or 50, place_result = p.name, localised_name = {"entity-name."..p.name},
     localised_description = {"entity-description."..p.name}},
    {type = "recipe", name = p.name, enabled = true, energy_required = 0.5, ingredients = inputs,
     results = {{type = "item", name = p.name, amount = amount or 1}}, localised_name = {"entity-name."..p.name},
     allow_productivity = false}
  })
end
register(assembler, "a", {{"iron-ore",8},{"copper-ore",4}})
register(furnace, "b", {{"stone",6},{"iron-ore",4}})
register(robot, "c", {{"iron-gear-wheel",8},{"electronic-circuit",6},{"iron-plate",4}})
data.raw.recipe[N.robot].enabled = false
table.insert(data.raw.technology.logistics.effects,{type="unlock-recipe",recipe=N.robot})
register(generator, "d", {{"iron-ore",8},{"stone",4},{"copper-ore",2}})
require("prototypes.expansion")(register, icon, tint_images)
require("prototypes.field-kit")(register, icon, tint_images)

local pick = {
  border_color = mint, mode = {"any-entity"}, cursor_box_type = "copy", entity_filter_mode = "whitelist",
  entity_filters = {"wooden-chest","iron-chest","steel-chest",N.chest}
}
data:extend({
  {type = "selection-tool", name = N.selector, icons = icon("logistic-robot", mint, "wooden-chest"),
   flags = {"only-in-cursor", "not-stackable", "spawnable"}, hidden = true, stack_size = 1,
   select = pick, alt_select = copy(pick)},
  {type = "custom-input", name = N.configure, key_sequence = "CONTROL + SHIFT + R", consuming = "none"}
})
