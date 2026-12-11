local N=require("__super-item-pack__/names")
local T={}
local ranges={}
for n=6,120,6 do ranges[n==18 and N.tower or N.tower.."-"..n]=n end
function T.init() storage.turret_delays=storage.turret_delays or {} end
function T.sync(force)
  local v=force.get_turret_attack_modifier("gun-turret")
  for name in pairs(ranges) do force.set_turret_attack_modifier(name,v) end
end
function T.sync_all() for _,f in pairs(game.forces) do T.sync(f) end end
function T.clear(p)
  local f=p.gui.relative.sip_range_panel;if f then f.destroy() end
end
function T.panel(p,e)
  T.clear(p)
  local r=e and e.valid and ranges[e.name]
  if not r or e.force~=p.force then return end
  local f=p.gui.relative.add{type="frame",name="sip_range_panel",direction="vertical",caption={"sip.range-title"},
    anchor={gui=defines.relative_gui_type.turret_gui,position=defines.relative_gui_position.right}}
  local row=f.add{type="flow",direction="horizontal"}
  local minus=row.add{type="button",name="sip_range_minus",caption="−",tooltip={"sip.range-less"}}
  minus.enabled=r>6;minus.style.width=40
  local lab=row.add{type="label",caption={"sip.range-value",r}};lab.style.minimal_width=62;lab.style.horizontal_align="center"
  local plus=row.add{type="button",name="sip_range_plus",caption="+",tooltip={"sip.range-more"}}
  plus.enabled=r<120;plus.style.width=40
  rendering.draw_circle{color={r=.3,g=.95,b=.8,a=.8},radius=r,width=2,filled=false,target=e,
    surface=e.surface,players={p},time_to_live=150,draw_on_ground=true}
end
function T.set(e,n)
  if not (e and e.valid and ranges[e.name] and type(n)=="number" and n>=6 and n<=120 and n%6==0) then return nil end
  if ranges[e.name]==n then return e end
  local id=e.unit_number
  local name=n==18 and N.tower or N.tower.."-"..n
  local viewers={}
  for _,p in pairs(game.connected_players) do if p.opened==e then viewers[#viewers+1]=p end end
  -- Keep the original entity until the replacement exists. Never spill or recreate an ammo stack.
  local b=e.surface.create_entity{name=name,position=e.position,direction=e.direction,quality=e.quality,force=e.force,
    create_build_effect_smoke=false,raise_built=false}
  if not b then return nil end
  b.copy_settings(e)
  b.health=e.health;b.kills=e.kills;b.damage_dealt=e.damage_dealt;b.orientation=e.orientation
  if e.last_user then b.last_user=e.last_user end
  b.ignore_unprioritised_targets=e.ignore_unprioritised_targets
  for i,target in pairs(e.priority_targets or {}) do b.set_priority_target(i,target) end
  local oldWires=e.get_wire_connectors(false)
  for k,connector in pairs(oldWires) do
    for _,v in pairs(connector.connections) do
      if v.target.valid then b.get_wire_connector(k,true).connect_to(v.target,false,v.origin) end
    end
  end
  local old=e.get_inventory(defines.inventory.turret_ammo);local new=b.get_inventory(defines.inventory.turret_ammo)
  for i=1,#old do if old[i].valid_for_read then new[i].swap_stack(old[i]) end end
  local disabled=e.disabled_by_script
  if storage.turret_delays[id] then disabled=storage.turret_delays[id].previous; storage.turret_delays[id]=nil end
  b.disabled_by_script=true
  storage.turret_delays[b.unit_number]={entity=b,previous=disabled,tick=game.tick+6}
  e.destroy()
  for _,p in ipairs(viewers) do p.opened=b;T.panel(p,b) end
  return b
end
function T.click(event)
  local el=event.element
  if not (el and el.valid and (el.name=="sip_range_minus" or el.name=="sip_range_plus")) then return end
  local p=game.get_player(event.player_index);local e=p.opened
  if not (e and e.valid and e.object_name=="LuaEntity" and ranges[e.name] and p.force==e.force) then return end
  T.set(e,ranges[e.name]+(el.name=="sip_range_plus" and 6 or -6))
end
function T.update(tick)
  for id,v in pairs(storage.turret_delays) do
    if tick>=v.tick then if v.entity.valid then v.entity.disabled_by_script=v.previous end;storage.turret_delays[id]=nil end
  end
end
return T
