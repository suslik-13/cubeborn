-- Achievements for Cubeborn content, registered in the awards mod.
--
-- hooks.lua reports events: cb_awards.count(player, key, n) adds to a counter,
-- cb_awards.count(player, key, nil, what) counts different things (each `what`
-- once), cb_awards.reach(player, key, value) keeps the highest value.
-- list.lua names the awards and the counter each one waits for. The counters
-- live in the awards mod's own player data ("cubeborn"), so its window shows
-- the progress and clearing a player's awards clears them too.
if not core.get_modpath("awards") or not rawget(_G, "awards") then
	return
end

cb_awards = { S = core.get_translator("cb_awards"), }
local AW = cb_awards
local waiting = {} -- key -> list of { award =, target = }
AW.waiting = waiting

local function counters(data)
	data.cubeborn = data.cubeborn or {}
	return data.cubeborn
end

awards.register_trigger("cubeborn", {
	type = "custom",
	on_register = function(_, def)
		local key, target = def.trigger.key, def.trigger.target
		waiting[key] = waiting[key] or {}
		table.insert(waiting[key], { award = def.name, target = target, })
		function def.get_progress(_, data)
			local now = math.min(counters(data)[key] or 0, target)
			return { current = now, target = target, label = now .. "/" .. target, }
		end
	end,
})

local function real_player(player)
	return player and player.is_player and player:is_player() and not player.is_fake_player
		and core.get_player_by_name(player:get_player_name()) ~= nil
end

local function check(name, key, value)
	for _, w in ipairs(waiting[key]) do
		if value >= w.target then
			awards.unlock(name, w.award)
		end
	end
end

function AW.count(player, key, n, what)
	if not waiting[key] or not real_player(player) then
		return
	end
	local name = player:get_player_name()
	local c = counters(awards.player(name))
	if what then
		local seen = c[key .. "_seen"] or {}
		if seen[what] then
			return
		end
		seen[what] = true
		c[key .. "_seen"] = seen
	end
	c[key] = (c[key] or 0) + (n or 1)
	check(name, key, c[key])
end

function AW.reach(player, key, value)
	if not waiting[key] or not real_player(player) then
		return
	end
	local name = player:get_player_name()
	local c = counters(awards.player(name))
	if value > (c[key] or 0) then
		c[key] = value
	end
	check(name, key, c[key] or 0)
end

local path = core.get_modpath("cb_awards")
AW.hooked = dofile(path .. "/hooks.lua")
dofile(path .. "/list.lua")
