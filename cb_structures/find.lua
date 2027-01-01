-- /cb_find: admins see which structures the world holds and go to them.
-- Without words: every type with its number and the nearest one, then the
-- types the world has none of. With a type: the nearest ones. tp <number or
-- type>: to that structure (the nearest of the type). Only the registry is
-- read, so it costs nothing however large the map is.
local S = cb_structures.S
local F = { LIST = 10, }
cb_structures.find = F

local function centre(rec)
	return vector.round(vector.divide(vector.add(rec.minp, rec.maxp), 2))
end

-- Records of type `what` (nil: all) as { id, rec, pos, d }, nearest first.
-- Another dimension lies far away in the same map: those come after.
function F.near(pos, what)
	local dim = cb_structures.dim_at(pos)
	local list = {}
	for id, rec in pairs(cb_structures.registry.all()) do
		if rec.minp and rec.maxp and rec.type and (not what or rec.type == what) then
			local c = centre(rec)
			list[#list + 1] = { id = id, rec = rec, pos = c, dim = cb_structures.dim_at(c), d = vector.distance(pos, c), }
			list[#list].far = list[#list].dim ~= dim
		end
	end
	table.sort(list, function(a, b)
		if a.far ~= b.far then
			return b.far
		end
		return a.d == b.d and a.id < b.id or a.d < b.d
	end)
	return list
end

-- The names of all types, without the internal ones ("a:b").
function F.types()
	local list = {}
	for _, n in ipairs(cb_structures.type_names()) do
		if not n:find(":", 1, true) then
			list[#list + 1] = n
		end
	end
	return list
end

local function line(e)
	local text = S("@1 #@2 at @3, @4 nodes away", e.rec.type, e.id, core.pos_to_string(e.pos), math.floor(e.d))
	if e.dim ~= "overworld" then
		text = text .. " [" .. e.dim .. "]"
	end
	if e.rec.state ~= "ready" then
		text = text .. " (" .. tostring(e.rec.state) .. ")"
	end
	return text
end

function F.summary(pos)
	local count, first = {}, {}
	for _, e in ipairs(F.near(pos)) do
		local t = e.rec.type
		count[t], first[t] = (count[t] or 0) + 1, first[t] or e
	end
	local lines, none = {}, {}
	for _, t in ipairs(F.types()) do
		if count[t] then
			lines[#lines + 1] = S("@1: @2, nearest @3", t, count[t], line(first[t]))
		else
			none[#none + 1] = t
		end
	end
	lines[#lines + 1] = #none > 0 and S("None in this world: @1", table.concat(none, ", "))
		or S("Every kind of structure is in this world.")
	return table.concat(lines, "\n"), none
end

-- Where to put a player at a loaded structure: the highest place to stand in
-- it or on it (a floor or water below, two free nodes), nearest to the middle.
function F.landing(rec)
	local c = centre(rec)
	local function free(p)
		local def = core.registered_nodes[core.get_node(p).name]
		return def and not def.walkable and (def.liquidtype or "none") == "none" and (def.damage_per_second or 0) <= 0
			and def.name ~= "ignore"
	end
	local function floor(p)
		local def = core.registered_nodes[core.get_node(p).name]
		return def and def.name ~= "ignore" and (def.damage_per_second or 0) <= 0
			and (def.walkable or core.get_item_group(def.name, "water") > 0)
	end
	for _, o in ipairs({ { 0, 0, }, { 4, 0, }, { -4, 0, }, { 0, 4, }, { 0, -4, }, { 8, 8, }, { -8, 8, }, { 8, -8, }, { -8, -8, }, }) do
		for y = rec.maxp.y + 2, rec.minp.y, -1 do
			local p = vector.new(c.x + o[1], y, c.z + o[2])
			if free(p) and free(vector.offset(p, 0, 1, 0)) and floor(vector.offset(p, 0, -1, 0)) then
				return vector.offset(p, 0, -0.5, 0)
			end
		end
	end
	return nil
end

local function go(name, e)
	local c = centre(e.rec)
	local a = vector.new(c.x - 9, e.rec.minp.y - 1, c.z - 9)
	local b = vector.new(c.x + 9, e.rec.maxp.y + 4, c.z + 9)
	core.emerge_area(a, b, function(_, _, left)
		local player = left == 0 and core.get_player_by_name(name)
		if not player then
			return
		end
		core.load_area(a, b)
		local pos = F.landing(e.rec)
		if not pos then
			return core.chat_send_player(name, S("No free place to stand at #@1, it is at @2.", e.id, core.pos_to_string(c)))
		end
		if player:get_attach() then
			player:set_detach()
		end
		player:set_pos(pos)
		core.log("action", "[cubeborn] " .. name .. " goes to structure #" .. e.id .. " (" .. e.rec.type .. ")")
		core.chat_send_player(name, line(e))
	end)
end

local USAGE = S("Usage: /cb_find [structure] | tp <number|structure>")

core.register_chatcommand("cb_find", {
	params = "[structure] | tp <number|structure>",
	description = S("Show which structures this world has and where, or go to one"),
	privs = { cb_admin = true, },
	func = function(name, param)
		local player = core.get_player_by_name(name)
		local pos = player and player:get_pos() or vector.new(0, 0, 0)
		local words = param:split(" ")
		local tp = words[1] == "tp"
		local what = words[tp and 2 or 1]
		if #words > (tp and 2 or 1) or tp and not what then
			return false, USAGE
		end
		if not what then
			return true, (F.summary(pos))
		end
		local id = tonumber((what:gsub("^#", "")))
		local list
		if id then
			list = {}
			for _, e in ipairs(F.near(pos)) do
				if e.id == id then
					list[1] = e
				end
			end
			if not list[1] then
				return false, S("No structure #@1.", id)
			end
		else
			if not cb_structures.get_type(what) then
				return false, S("Unknown structure '@1'.", what)
			end
			list = F.near(pos, what)
			if not list[1] then
				return false, S("None in this world: @1", what)
			end
		end
		if tp then
			if not player then
				return false, S("Only in the game.")
			end
			go(name, list[1])
			return true
		end
		local lines = { S("@1: @2", what, #list), }
		for i = 1, math.min(#list, F.LIST) do
			lines[#lines + 1] = line(list[i])
		end
		return true, table.concat(lines, "\n")
	end,
})
