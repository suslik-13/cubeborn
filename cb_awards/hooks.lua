-- Where the events come from. The other mods' functions are wrapped and called
-- with the same arguments; what they return is passed on unchanged.
-- Returns the set of keys that can happen on this server: list.lua registers no
-- award for the others (a part of the modpack that is switched off).
local AW = cb_awards
local count, reach = AW.count, AW.reach
local has = {}

local function mod(name)
	return rawget(_G, name) or {}
end

-- after(result..., the arguments...) is given as after(ret, ...)
local function wrap(tbl, field, keys, after)
	local old = tbl and tbl[field]
	if type(old) ~= "function" then
		core.log("warning", "[cb_awards] nothing to hook: " .. field)
		return
	end
	for _, k in ipairs(keys) do
		has[k] = true
	end
	tbl[field] = function(...)
		local ret, ret2 = old(...)
		after(ret, ...)
		return ret, ret2
	end
end

local function near(pos, r)
	local out = {}
	for _, p in ipairs(core.get_connected_players()) do
		if vector.distance(p:get_pos(), pos) <= r then
			out[#out + 1] = p
		end
	end
	return out
end

-- mobs killed by a player -------------------------------------------------------
local KILL = {
	["cb_mobs_dim:blaze"] = "blaze", ["cb_mobs_dim:enderman"] = "enderman", ["cb_mobs_dim:shulker"] = "shulker",
	["cb_mobs_overworld:creeper"] = "creeper", ["cb_mobs_deep:warden"] = "warden", ["cb_mobs_trial:breeze"] = "breeze",
	["cb_mobs_water:elder_guardian"] = "elder_guardian", ["cb_mobs_illager:evoker"] = "evoker",
	["cb_mobs_illager:ravager"] = "ravager",
}
local BOSS_R = 64

if rawget(_G, "mobs") and mobs.mob_class then
	core.register_on_mods_loaded(function()
		local item_drop = mobs.mob_class.item_drop
		mobs.mob_class.item_drop = function(self, ...)
			local killer = self.cause_of_death and self.cause_of_death.puncher
			if killer and killer.is_player and killer:is_player() then
				if KILL[self.name] then
					count(killer, KILL[self.name])
				end
				if self.type == "monster" and self.name:sub(1, 3) == "cb_" then
					count(killer, "hunter", nil, self.name)
				end
			end
			return item_drop(self, ...)
		end
	end)
	has.hunter = true
	for name, key in pairs(KILL) do
		has[key] = core.registered_entities[name] ~= nil or nil
	end
end

-- the shulker and the wither are entities of their own, not mobs_redo mobs
local function on_death(name, fn)
	local def = core.registered_entities[name]
	if def then
		local old = def.on_death
		def.on_death = function(self, killer, ...)
			fn(self, killer)
			if old then
				return old(self, killer, ...)
			end
		end
	end
	return def ~= nil or nil
end

on_death("cb_mobs_dim:shulker", function(self, killer)
	count(killer, "shulker")
	count(killer, "hunter", nil, self.name)
end)
has.wither = on_death("cb_mobs_nether:wither", function(self)
	-- everybody who stood in the fight
	for _, p in ipairs(near(self.object:get_pos(), BOSS_R)) do
		count(p, "wither")
	end
end)

if mod("cb_mobs_dim").dragon then
	wrap(cb_mobs_dim.dragon.hooks, "on_death", { "dragon", }, function(_, pos)
		for _, p in ipairs(pos and near(pos, 128) or {}) do
			count(p, "dragon")
		end
	end)
end

if mod("cb_mobs_nether").fireball_hit then
	wrap(cb_mobs_nether, "fireball_hit", { "fireball", }, function(ret, ball)
		if ret == "killed" then
			count(ball._returned_by, "fireball")
		end
	end)
end

if mod("cb_mobs_trial").mace then
	local MACE = cb_mobs_trial.mace
	local hit = MACE.hit
	has.mace = true
	MACE.hit = function(user, obj, ...)
		-- the blow itself stops the fall
		local h = MACE.fallen(user:get_velocity().y)
		local dmg = hit(user, obj, ...)
		if dmg and h >= 10 then
			count(user, "mace")
		end
		return dmg
	end
end

-- places ------------------------------------------------------------------------
if mod("cb_structures").dim_at then
	has.nether, has["end"], has.places = true, true, true
	local EVERY, t = 3, 0
	core.register_globalstep(function(dtime)
		t = t + dtime
		if t < EVERY then
			return
		end
		t = 0
		for _, player in ipairs(core.get_connected_players()) do
			local pos = player:get_pos()
			local dim = cb_structures.dim_at(pos)
			if dim == "nether" or dim == "end" then
				count(player, dim, nil, "x")
			end
			cb_structures.registry.parts_near(pos, 2, function(_, _, rec)
				if rec.type and rec.state == "ready" then
					count(player, "places", nil, rec.type)
				end
			end)
		end
	end)
end

-- villages and raids --------------------------------------------------------------
if mod("cb_mobs_village").trade_ui then
	local buyer
	local complete = cb_mobs_village.trade_ui.complete
	cb_mobs_village.trade_ui.complete = function(player, ...)
		buyer = player
		local r = complete(player, ...)
		buyer = nil
		return r
	end
	wrap(cb_mobs_village.trading, "use", { "trade", }, function()
		if buyer then
			count(buyer, "trade")
		end
	end)
end

if mod("cb_mobs_village").golem_shape then
	local shaped
	wrap(cb_mobs_village, "golem_shape", { "iron_golem", }, function(ret, head)
		shaped = ret and head
	end)
	-- runs after the golem's own callback, which takes the blocks away
	core.register_on_placenode(function(pos, _, placer)
		if shaped and vector.equals(shaped, pos) and core.get_node(pos).name == "air" then
			count(placer, "iron_golem")
		end
		shaped = nil
	end)
end

if mod("cb_raids").raid then
	wrap(cb_raids.raid, "finish", { "raid", }, function(_, _, outcome, players)
		if outcome == "victory" then
			for _, p in ipairs(players) do
				count(p, "raid")
			end
		end
	end)
end

-- animals and helpers ---------------------------------------------------------------
if mod("cb_mobs_animals").tame_wolf then
	local A = cb_mobs_animals
	wrap(A, "tame_wolf", { "wolf", }, function(_, _, owner)
		count(type(owner) == "string" and core.get_player_by_name(owner), "wolf")
	end)
	wrap(A, "build_golem", { "copper_golem", "snow_golem", }, function(ret, _, placer)
		if ret and ret.name == A.COPPER_GOLEM then
			count(placer, "copper_golem")
		elseif ret and ret.name == A.SNOW_GOLEM then
			count(placer, "snow_golem")
		end
	end)
	wrap(A, "perch", { "parrot", }, function(ret, _, player)
		if ret then
			count(player, "parrot")
		end
	end)
	wrap(A, "bucket_mob", { "axolotl", }, function(ret, _, player, item)
		if ret and item == A.AXOLOTL_BUCKET then
			count(player, "axolotl")
		end
	end)
	wrap(A, "horn_play", { "horn", }, function(ret, _, player)
		if ret then
			count(player, "horn")
		end
	end)
end

if mod("cb_mobs_trial").ghast then
	wrap(cb_mobs_trial.ghast, "mount", { "happy_ghast", }, function(ret, _, player)
		if ret then
			count(player, "happy_ghast")
		end
	end)
end

if mod("cb_mobs_trial").trial then
	wrap(cb_mobs_trial.trial, "open_vault", { "vault", }, function(ret, _, player)
		if ret then
			count(player, "vault")
		end
	end)
end

-- items -------------------------------------------------------------------------------
if mod("cb_items").totem_save then
	wrap(cb_items, "totem_save", { "totem", }, function(ret, player, hp_change)
		if ret ~= hp_change then
			count(player, "totem")
		end
	end)
end

if mod("cb_items").elytra then
	wrap(cb_items.elytra, "start", { "elytra", }, function(ret, player)
		if ret then
			count(player, "elytra")
		end
	end)
	wrap(cb_items.elytra, "boost", { "rocket", }, function(_, player)
		count(player, "rocket")
	end)
end

if mod("cb_items").jukebox then
	local J = cb_items.jukebox
	local insert = J.insert
	has.discs = true
	J.insert = function(pos, stack, player, ...)
		local disc = stack:get_name() -- the stack is empty afterwards
		local ret = insert(pos, stack, player, ...)
		if ret then
			count(player, "discs", nil, disc)
		end
		return ret
	end
end

if mod("cb_items").netherite and core.registered_nodes["cb_blocks:smithing_table"] then
	local T, made = cb_items.trims, {}
	has.netherite, has.trim = true, true
	core.register_on_mods_loaded(function()
		for _, to in pairs(cb_items.netherite.UPGRADE) do
			made[to] = true
		end
		local take = core.registered_nodes["cb_blocks:smithing_table"].on_metadata_inventory_take
		core.override_item("cb_blocks:smithing_table", {
			on_metadata_inventory_take = function(pos, list, index, stack, player)
				if list == "out" then
					-- a template on the table: the piece was trimmed, not upgraded
					local trimmed = not core.get_meta(pos):get_inventory():is_empty("template") and T.get(stack)
					if trimmed then
						count(player, "trim")
					elseif made[stack:get_name()] then
						count(player, "netherite", nil, stack:get_name())
					end
				end
				if take then
					return take(pos, list, index, stack, player)
				end
			end,
		})
	end)
end

if core.registered_nodes["cb_blocks:ancient_debris"] then
	has.debris = true
	core.register_on_dignode(function(_, oldnode, digger)
		if oldnode.name == "cb_blocks:ancient_debris" then
			count(digger, "debris")
		end
	end)
end

if mod("cb_archaeology").brush then
	local A = cb_archaeology
	local brush = A.brush
	has.brush = true
	local function suspicious(pos)
		local def = core.registered_nodes[core.get_node(pos).name]
		return def and def._cb_main ~= nil
	end
	A.brush = function(pos, user, ...)
		local before = suspicious(pos)
		local ret = brush(pos, user, ...)
		if before and not suspicious(pos) then
			count(user, "brush")
		end
		return ret
	end
end

-- magic ---------------------------------------------------------------------------------
if mod("cb_enchanting").do_enchant then
	wrap(cb_enchanting, "do_enchant", { "enchant", }, function(ret, _, player)
		if ret then
			count(player, "enchant")
		end
	end)
end

if mod("cb_potions").try_start then
	wrap(cb_potions, "try_start", { "brew", }, function(ret, pos)
		if ret then
			count(core.get_player_by_name(core.get_meta(pos):get_string("brewer")), "brew")
		end
	end)
	wrap(cb_potions, "drink", { "potions", }, function(_, player, item)
		local kind = cb_potions.parse(item)
		if kind and kind ~= "water" then
			count(player, "potions", nil, kind)
		end
	end)
end

if mod("cb_beacon").confirm then
	local B = cb_beacon
	wrap(B, "confirm", { "beacon", }, function(ret, pos)
		if ret then
			for _, p in ipairs(near(pos, 10)) do
				count(p, "beacon")
			end
		end
	end)
	wrap(B, "conduit_players", { "conduit", }, function(ret)
		for _, p in ipairs(ret or {}) do
			count(p, "conduit", nil, "x")
		end
	end)
	wrap(B, "anchor_use", { "anchor", }, function(_, pos, player)
		if player:get_meta():get_string("cb_anchor") == core.pos_to_string(pos) then
			count(player, "anchor", nil, "x")
		end
	end)
end

if mod("cb_xp").register_on_change then
	has.level = true
	local function level(player)
		reach(player, "level", (cb_xp.level_of(cb_xp.get(player:get_player_name()))))
	end
	cb_xp.register_on_change(function(name, old, new)
		local player = new > old and core.get_player_by_name(name)
		if player then
			level(player)
		end
	end)
	-- the level reached before these awards existed
	core.register_on_joinplayer(function(player)
		local name = player:get_player_name()
		core.after(5, function()
			local p = core.get_player_by_name(name)
			if p then
				level(p)
			end
		end)
	end)
end

return has
