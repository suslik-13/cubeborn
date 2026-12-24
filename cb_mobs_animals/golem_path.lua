-- A copper golem's way to a chest: one breadth-first search over the cells it
-- can stand in finds the nearest chest it can really walk to and the way
-- round whatever is between. It climbs and descends one node at a time (so
-- that it can always come back), keeps out of liquids and of what burns, and
-- does not walk over chests, fences or through doors.
local A = cb_mobs_animals
local STEP = 1.05 -- mobs_redo's stepheight is 1.1
local STACK = 3 -- chests on top of each other it reaches from the floor
local DIRS = { { 1, 0, }, { -1, 0, }, { 0, 1, }, { 0, -1, }, }
local OPEN, LOW, SOLID, BARRIER = 1, 2, 3, 4
local shapes = {} -- by node name: kind, height of its top

-- The top of a fixed box list.
local function box_top(def)
	local box = def.collision_box or def.drawtype == "nodebox" and def.node_box or nil
	if not box or box.type == "regular" then
		return 0.5
	elseif box.type ~= "fixed" or type(box.fixed) ~= "table" then
		return nil
	end
	local top = -0.5
	for _, b in ipairs(type(box.fixed[1]) == "table" and box.fixed or { box.fixed, }) do
		top = math.max(top, b[5])
	end
	return top
end

local function shape_of(name)
	local def = core.registered_nodes[name]
	if not def or name == "ignore" or (def.liquidtype or "none") ~= "none" then
		return { BARRIER, 0.5, }
	elseif def.walkable == false then
		return { (def.damage_per_second or 0) > 0 and BARRIER or OPEN, -0.5, }
	end
	-- (damage_per_second of a solid node hurts only inside it: stone on the TA server)
	local g = def.groups or {}
	local top = box_top(def)
	if not top or top > 0.5 or A.is_golem_chest(name) or (g.fence or 0) > 0 or (g.wall or 0) > 0 or (g.door or 0) > 0 then
		return { BARRIER, 0.5, }
	end
	return { top <= -0.2 and LOW or SOLID, top, } -- low: snow, carpets
end

-- pos: where the golem is; wanted: chest position hash -> 1 (good) or 2
-- (only when no good one can be reached). Returns the chest's position and
-- the cells to walk through, the first being where it stands.
function A.golem_route(pos, wanted, range, rise)
	local cells, hash = {}, core.hash_node_position
	local function shape(x, y, z)
		local h = hash({ x = x, y = y, z = z, })
		local s = cells[h]
		if not s then
			local name = core.get_node({ x = x, y = y, z = z, }).name
			s = shapes[name]
			if not s then
				s = shape_of(name)
				shapes[name] = s
			end
			cells[h] = s
		end
		return s
	end
	local function open(x, y, z)
		return shape(x, y, z)[1] == OPEN
	end
	-- the height of its feet when it stands in this cell; nil: it cannot
	local function feet(x, y, z)
		local s = shape(x, y, z)
		if s[1] == LOW then
			return open(x, y + 1, z) and y + s[2] or nil
		elseif s[1] == OPEN then
			local under = shape(x, y - 1, z)
			return under[1] == SOLID and y - 1 + under[2] or nil
		end
	end

	local best = 2
	for _, rank in pairs(wanted) do
		best = math.min(best, rank)
	end

	local sx, sy, sz = math.floor(pos.x + 0.5), math.floor(pos.y + 0.6), math.floor(pos.z + 0.5)
	local start, start_d
	for dx = -1, 1 do
		for dz = -1, 1 do
			-- its own column first; another one only when it hangs over an edge
			local d = math.max(math.abs(sx + dx - pos.x), math.abs(sz + dz - pos.z))
			for _, dy in ipairs({ 0, 1, -1, }) do
				local f = d < 0.85 and (not start or d < start_d) and feet(sx + dx, sy + dy, sz + dz)
				if f and math.abs(f - pos.y) < 0.6 then
					start, start_d = { x = sx + dx, y = sy + dy, z = sz + dz, f = f, }, d
				end
			end
		end
	end
	if not start then
		return nil
	end

	local function finish(cell, chest)
		local path = {}
		while cell do
			table.insert(path, 1, vector.new(cell.x, cell.y, cell.z))
			cell = cell.from
		end
		return chest, path
	end
	local queue, qi, seen = { start, }, 1, { [hash(start)] = true, }
	local second, second_chest
	while queue[qi] do
		local c = queue[qi]
		qi = qi + 1
		for _, d in ipairs(DIRS) do
			local x, z = c.x + d[1], c.z + d[2]
			-- a chest beside it: up to STACK high, or one sunk in the floor
			for up = -1, STACK - 1 do
				if up > 0 and not open(c.x, c.y + up, c.z) then
					break
				end
				local p = { x = x, y = c.y + up, z = z, }
				local rank = wanted[hash(p)]
				if rank and (up >= 0 or open(x, c.y, z)) then
					if rank == best then
						return finish(c, vector.new(p))
					elseif not second then
						second, second_chest = c, vector.new(p)
					end
				end
			end
			if math.abs(x - sx) <= range and math.abs(z - sz) <= range then
				for dy = -1, 1 do
					local y = c.y + dy
					local h = hash({ x = x, y = y, z = z, })
					if not seen[h] and math.abs(y - sy) <= rise
							and (dy ~= 1 or open(c.x, y, c.z)) and (dy ~= -1 or open(x, c.y, z)) then
						local f = feet(x, y, z)
						if f and math.abs(f - c.f) <= STEP then
							seen[h] = true
							queue[#queue + 1] = { x = x, y = y, z = z, f = f, from = c, }
						end
					end
				end
			end
		end
	end
	if second then
		return finish(second, second_chest)
	end
	return nil
end
