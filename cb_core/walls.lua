-- Walls for projectiles that are not physical and move a whole step at once:
-- looking only at the node they are in lets them jump over a wall in a slow step.

-- Whether p is inside the solid part of a node.
function cb_core.in_wall(p)
	local np = vector.round(p)
	local def = core.registered_nodes[core.get_node(np).name]
	if not def or not def.walkable then
		return false
	end
	for _, b in ipairs(core.get_node_boxes("collision_box", np)) do
		if p.x >= np.x + b[1] and p.x <= np.x + b[4] and p.y >= np.y + b[2] and p.y <= np.y + b[5]
				and p.z >= np.z + b[3] and p.z <= np.z + b[6] then
			return true
		end
	end
	return false
end

-- Where the way from a to b meets a walkable node (a little before it), or nil.
function cb_core.wall_between(a, b)
	if cb_core.in_wall(a) then
		return a
	end
	for thing in core.raycast(a, b, false, false) do
		local def = thing.type == "node" and core.registered_nodes[core.get_node(thing.under).name]
		if def and def.walkable then
			return vector.subtract(thing.intersection_point, vector.multiply(vector.direction(a, b), 0.05))
		end
	end
end
