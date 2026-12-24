-- The chests a copper golem works with: every chest with a plain "main"
-- inventory except the locked ones (default, connected, protected, faction,
-- technic, TechAge TA2-TA4, tubelib, digilines and signs_bot chests), as long
-- as the golem's builder may use the chest, online or not.
local A = cb_mobs_animals
local FACTION = "serverfactions:chest"
local NAMES = { "default:chest", "default:chest_open", "default:chest_connected_left",
	"default:chest_connected_left_open", "protector:chest", FACTION, "digilines:chest", "signs_bot:chest",
	"techage:chest_ta2", "techage:chest_ta3", "techage:chest_ta4", "tubelib_addons1:chest", "tubelib_addons3:chest", }
local IS = {}
A.GOLEM_CHESTS = {} -- those of NAMES that exist here, and technic's

core.register_on_mods_loaded(function()
	for _, name in ipairs(NAMES) do
		if core.registered_nodes[name] then
			IS[name] = true
		end
	end
	-- technic:iron_chest, technic:gold_chest_red...; not technic:iron_locked_chest
	for name in pairs(core.registered_nodes) do
		if name:find("^technic:%l+_chest") then
			IS[name] = true
		end
	end
	for name in pairs(IS) do
		table.insert(A.GOLEM_CHESTS, name)
	end
end)

function A.is_golem_chest(name)
	return IS[name] == true
end

function A.golem_chest_inv(pos)
	local inv = IS[core.get_node(pos).name] and core.get_meta(pos):get_inventory()
	return inv and inv:get_size("main") > 0 and inv or nil
end

-- May the player called name (offline too) use the chest at pos?
function A.golem_access(name, pos)
	if core.is_protected(pos, name) then
		return false
	end
	if core.get_node(pos).name == FACTION then
		local F = rawget(_G, "factions")
		local can = F and F.chest and F.chest.name_can_access
		return can ~= nil and can(pos, name) == true
	end
	return true
end

-- A TA4 chest may have slots pre-assigned to items (its "conf" list): the
-- slots an item may go in, and whether they are its own; nil: any slot.
local function slots_for(inv, name)
	if inv:get_size("conf") == 0 or inv:is_empty("conf") then
		return nil
	end
	local own, free = {}, {}
	for i = 1, inv:get_size("main") do
		local conf = inv:get_stack("conf", i):get_name()
		if conf == name then
			own[#own + 1] = i
		elseif conf == "" then
			free[#free + 1] = i
		end
	end
	if #own > 0 then
		return own, true
	end
	return free, false
end

-- 1: the chest holds the item (or keeps slots for it), 2: it is empty; nil:
-- something else is in it or there is no room.
function A.golem_chest_rank(inv, name)
	local slots, own = slots_for(inv, name)
	local room = slots == nil and inv:room_for_item("main", ItemStack(name))
	for _, i in ipairs(slots or {}) do
		room = room or inv:get_stack("main", i):item_fits(ItemStack(name))
	end
	if not room then
		return nil
	end
	return (own or inv:contains_item("main", name)) and 1 or inv:is_empty("main") and 2 or nil
end

-- Returns what did not fit.
function A.golem_chest_add(inv, stack)
	local slots = slots_for(inv, stack:get_name())
	if not slots then
		return inv:add_item("main", stack)
	end
	for _, i in ipairs(slots) do
		local there = inv:get_stack("main", i)
		stack = there:add_item(stack)
		inv:set_stack("main", i, there)
	end
	return stack
end
