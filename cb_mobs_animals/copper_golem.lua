-- Copper golem (spec cycle 4, 8b): a pumpkin on a copper block. The chest
-- next to where it was built (within 2 nodes) is its home: it takes up to 16
-- of one item from there and carries them to a chest within 16 nodes (8 up
-- or down) that already holds that item, or else to an empty one, and brings
-- back what does not fit. It walks round what is in its way (golem_path.lua)
-- and only to chests it can get next to, up to three on top of each other.
-- It uses every kind of chest but locked ones, if its builder may open them
-- (golem_chests.lua). After 10 tries with nowhere to go it rests for 7 s. It
-- oxidizes a stage every 7 hours of activity; fully oxidized it stands still
-- as a statue until an axe scrapes a stage off. An empty hand makes it drop
-- what it carries, if that player may open its home chest.
local S = cb_mobs_animals.S
local A = cb_mobs_animals
A.COPPER_GOLEM = "cb_mobs_animals:copper_golem"
local TAKE, RANGE, RISE = 16, 16, 8
local ARRIVE, STUCK, REROUTES, AVOID = 0.25, 3, 3, 60
local OX_TIME, STATUE, REST, TRIES = 7 * 3600, 4, 7, 10
local STAGES = { "cb_mobs_animals_copper_golem.png", "cb_mobs_animals_copper_golem_exposed.png",
	"cb_mobs_animals_copper_golem_weathered.png", "cb_mobs_animals_copper_golem_oxidized.png", }

local function retexture(self)
	self.base_texture = { STAGES[self._stage or 1], }
	self.object:set_properties({ textures = self.base_texture, })
end

local chest_inv = A.golem_chest_inv
-- Where each is walking and which chests it could not get to; not in the
-- entity, mobs_redo would save it: {path, i, t, tries, avoid = {hash = time}}
local walks = setmetatable({}, { __mode = "k", })

local function walk_of(self)
	walks[self] = walks[self] or { avoid = {}, }
	return walks[self]
end

local function may_use(self, pos)
	return A.golem_access(self.owner or "", pos)
end

-- Up to 16 of the first item in the home chest go in its hands.
function A.golem_take(self)
	local home = self._home
	local inv = home and may_use(self, home) and chest_inv(home)
	if self._carry or not inv then
		return false
	end
	for i, stack in ipairs(inv:get_list("main") or {}) do
		if not stack:is_empty() then
			local taken = stack:take_item(TAKE)
			inv:set_stack("main", i, stack)
			self._carry = taken:to_string()
			A.hold(self, self._carry)
			return true
		end
	end
	return false
end

-- The nearest chest it can walk to that holds the carried item, else the
-- nearest empty one; and the way there.
function A.golem_target(self)
	local pos = self.object:get_pos()
	local name = self._carry and ItemStack(self._carry):get_name()
	if not (pos and name) then
		return nil
	end
	local avoid, now = walk_of(self).avoid, core.get_gametime()
	local r = vector.new(RANGE, RISE, RANGE)
	local wanted = {}
	for _, p in ipairs(core.find_nodes_in_area(vector.subtract(pos, r), vector.add(pos, r), A.GOLEM_CHESTS)) do
		local h = core.hash_node_position(p)
		if not (self._home and vector.equals(p, self._home)) and (avoid[h] or 0) <= now then
			local inv = chest_inv(p)
			local rank = inv and A.golem_chest_rank(inv, name)
			wanted[h] = rank and may_use(self, p) and rank or nil
		end
	end
	if next(wanted) == nil then
		return nil
	end
	return A.golem_route(pos, wanted, RANGE, RISE)
end

-- Puts what it carries in the chest at pos; keeps what does not fit.
function A.golem_put(self, pos)
	local inv = self._carry and may_use(self, pos) and chest_inv(pos)
	if not inv then
		return false
	end
	local left = A.golem_chest_add(inv, ItemStack(self._carry))
	self._carry = not left:is_empty() and left:to_string() or nil
	A.hold(self, self._carry)
	self:set_animation("interact", true)
	core.sound_play("cb_mobs_animals_copper_golem_put", { pos = pos, gain = 0.6, }, true)
	return true
end

function A.golem_oxidize(self)
	self._stage = math.min(STATUE, (self._stage or 1) + 1)
	retexture(self)
end

function A.golem_scrape(self, clicker)
	local stack = clicker:get_wielded_item()
	if core.get_item_group(stack:get_name(), "axe") == 0 or (self._stage or 1) <= 1 then
		return false
	end
	self._stage, self._ox_t = self._stage - 1, 0
	retexture(self)
	if not core.is_creative_enabled(clicker:get_player_name()) then
		stack:add_wear(65535 / 250)
		clicker:set_wielded_item(stack)
	end
	core.sound_play("cb_mobs_animals_shear", { pos = self.object:get_pos(), pitch = 0.7, }, true)
	return true
end

-- Sets off to the chest at pos; path: the way there when it is known.
local function set_off(self, pos, path)
	local walk = walk_of(self)
	if not path then
		_, path = A.golem_route(self.object:get_pos(), { [core.hash_node_position(pos)] = 1, }, RANGE, RISE)
	end
	self._goto = path and pos or nil
	walk.path, walk.i, walk.t = path, 1, 0
	return path ~= nil
end

local function face(self, from, to)
	self.object:set_yaw(core.dir_to_yaw(vector.new(to.x - from.x, 0, to.z - from.z)) - (self.rotate or 0))
end

-- A step along its way: "there" once beside the chest, "lost" when there is
-- no way (any more).
local function walk_on(self, dtime)
	local walk = walk_of(self)
	if not walk.path and not set_off(self, self._goto) then -- just loaded
		return "lost"
	end
	local at = self.object:get_pos()
	local cell = walk.path[walk.i]
	while cell and math.hypot(cell.x - at.x, cell.z - at.z) <= ARRIVE do
		walk.i, walk.t = walk.i + 1, 0
		cell = walk.path[walk.i]
	end
	if not cell then
		self:set_velocity(0)
		face(self, at, self._goto)
		return "there"
	end
	walk.t = walk.t + dtime
	if walk.t > STUCK then
		walk.tries = (walk.tries or 0) + 1
		if walk.tries > REROUTES then
			walk.avoid[core.hash_node_position(self._goto)] = core.get_gametime() + AVOID
			return "lost"
		end
		return set_off(self, self._goto) and "walking" or "lost"
	end
	face(self, at, cell)
	self:set_velocity(self.walk_velocity)
	self:set_animation(self._carry and "carry" or "walk")
	return "walking"
end

function A.golem_tick(self, dtime)
	self._ox_t = (self._ox_t or 0) + dtime
	if self._ox_t >= OX_TIME then
		self._ox_t = 0
		A.golem_oxidize(self)
	end
	if (self._stage or 1) >= STATUE then
		local v = self.object:get_velocity() or vector.zero()
		self.object:set_velocity({ x = 0, y = v.y, z = 0, })
		self:set_animation("stand")
		return false
	end
	if self._rest then
		self._rest = self._rest - dtime
		if self._rest <= 0 then
			self._rest = nil
		end
		return true
	end
	if self._goto then
		local how = walk_on(self, dtime)
		if how == "there" then
			A.golem_put(self, self._goto)
		end
		if how ~= "walking" then
			local walk = walk_of(self)
			self:set_velocity(0)
			self._goto, walk.path, walk.tries = nil, nil, nil
		end
		return false
	end
	self._work_t = (self._work_t or 0) + dtime
	if self._work_t < 3 then
		return true
	end
	self._work_t = 0
	if not self._carry then
		A.golem_take(self)
		return true
	end
	local target, path = A.golem_target(self)
	if not target and (self._fails or 0) >= TRIES then
		target = self._home
	end
	if target and set_off(self, target, path) then
		self._fails = 0
		return false
	end
	self._fails = (self._fails or 0) + 1
	if self._fails >= TRIES then
		self._rest = REST
	end
	return true
end

-- What it carries came from its home chest: only who may open that gets it.
local function may_handle(self, name)
	return name == self.owner or not self._home or A.golem_access(name, self._home)
end

mobs:register_mob(A.COPPER_GOLEM, {
	type = "npc", passive = true, attack_players = false, attack_npcs = false, hp_min = 12, hp_max = 12, armor = 100,
	collisionbox = { -0.3, 0, -0.3, 0.3, 0.98, 0.3, },
	visual = "mesh", mesh = "cb_mobs_animals_copper_golem.b3d", visual_size = { x = 1, y = 1, },
	textures = { { STAGES[1], }, },
	makes_footstep_sound = true, walk_velocity = 1, run_velocity = 1.5, jump = true, view_range = 8,
	water_damage = 0, lava_damage = 5, light_damage = 0, fall_damage = false,
	drops = { { name = "default:copper_ingot", chance = 1, min = 1, max = 3, }, },
	sounds = { damage = "cb_mobs_animals_copper_golem_hurt", death = "cb_mobs_animals_copper_golem_death",
		distance = 16, },
	animation = { speed_normal = 30, stand_start = 0, stand_end = 20, stand_speed = 15, walk_start = 21, walk_end = 41,
		run_start = 21, run_end = 41, carry_start = 42, carry_end = 62, interact_start = 63, interact_end = 93,
		interact_speed = 10, interact_loop = false, },
	do_custom = function(self, dtime)
		return A.golem_tick(self, dtime)
	end,
	on_rightclick = function(self, clicker)
		if not (clicker and clicker:is_player()) or A.golem_scrape(self, clicker) then
			return
		end
		if self._carry and clicker:get_wielded_item():is_empty() and may_handle(self, clicker:get_player_name()) then
			core.add_item(self.object:get_pos(), self._carry)
			self._carry, self._goto, walk_of(self).path = nil, nil, nil
			A.hold(self, nil)
		end
	end,
	on_die = function(self)
		if self._carry and self._home then
			A.golem_put(self, self._home) -- not a way into somebody's chest
		end
		if self._carry then
			A.drop_held(self)
		end
	end,
	after_activate = function(self)
		-- it steps up a node by itself; mobs_redo's leap would throw it off its way
		local jump = self.do_jump
		self.do_jump = function(this)
			return this._goto == nil and jump(this)
		end
		self._held, self._held_bone, self._held_at = self._carry, "wield_item", { x = 0, y = 0, z = 0, }
		retexture(self)
		A.show_held(self)
	end,
})
mobs:register_egg(A.COPPER_GOLEM, S("Copper Golem"), "default_copper_block.png", 1)

A.register_golem(A.COPPER_GOLEM, { "default:copperblock", }, function(e, who, base)
	e.owner, e.tamed, e.static_save, e._stage = who, true, true, 1
	e._home = core.find_node_near(base, 2, A.GOLEM_CHESTS, true)
	e._held_bone, e._held_at = "wield_item", { x = 0, y = 0, z = 0, }
end)
