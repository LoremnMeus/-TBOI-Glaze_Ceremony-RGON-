local config = require("Qing_Remaster_scripts.items.minimal_mushroom.config")

local M = {}

local function clamp_room(pos)
	local room = Game():GetRoom()
	local tl = room:GetTopLeftPos()
	local br = room:GetBottomRightPos()
	local x = math.max(tl.X + 16, math.min(br.X - 16, pos.X))
	local y = math.max(tl.Y + 16, math.min(br.Y - 16, pos.Y))
	return Vector(x, y)
end

function M.random_dir(rng)
	local ang = rng:RandomFloat() * math.pi * 2
	return Vector(math.cos(ang), math.sin(ang))
end

-- Velocity-only float: do not also write Position (avoids double integration).
function M.float_step(ent, data, rng, accel, max_speed)
	data.vel = data.vel or M.random_dir(rng):Resized(max_speed * 0.5)
	if not data.steer_cd or data.steer_cd <= 0 then
		data.steer_cd = 20 + rng:RandomInt(40)
		data.steer_to = M.random_dir(rng):Resized(max_speed)
	else
		data.steer_cd = data.steer_cd - 1
	end
	local steer = data.steer_to or data.vel
	data.vel = data.vel * 0.92 + steer * accel
	local speed = data.vel:Length()
	if speed > max_speed then
		data.vel = data.vel:Resized(max_speed)
	end
	local room = Game():GetRoom()
	local predicted = ent.Position + data.vel
	if not room:IsPositionInRoom(predicted, 0) then
		-- Reflect using room occupancy rather than AABB edges (L-rooms).
		local px = Vector(ent.Position.X + data.vel.X, ent.Position.Y)
		local py = Vector(ent.Position.X, ent.Position.Y + data.vel.Y)
		if not room:IsPositionInRoom(px, 0) then
			data.vel = Vector(-data.vel.X, data.vel.Y)
		end
		if not room:IsPositionInRoom(py, 0) then
			data.vel = Vector(data.vel.X, -data.vel.Y)
		end
		if room:IsPositionInRoom(px, 0) and room:IsPositionInRoom(py, 0) then
			data.vel = -data.vel
		end
		data.steer_to = data.vel
	end
	ent.Velocity = data.vel
end

function M.seek_enemy(ent, data, speed, range)
	local best, best_d2
	local enemies = Isaac.FindInRadius(ent.Position, range or 220, EntityPartition.ENEMY)
	for _, e in ipairs(enemies) do
		if e and e:Exists() and not e:IsDead() and e:IsVulnerableEnemy()
			and not e:HasEntityFlags(EntityFlag.FLAG_FRIENDLY)
			and e.Type ~= EntityType.ENTITY_FIREPLACE then
			local d2 = ent.Position:DistanceSquared(e.Position)
			if not best_d2 or d2 < best_d2 then
				best, best_d2 = e, d2
			end
		end
	end
	if best then
		local dir = (best.Position - ent.Position)
		if dir:Length() > 0.1 then
			ent.Velocity = dir:Resized(speed)
		end
		data.target_hash = GetPtrHash(best)
		return best
	end
	data.target_hash = nil
	return nil
end

-- Ground seek via native Pathfinder when available.
function M.seek_enemy_ground(ent, data, speed, range)
	local best = M.seek_enemy(ent, data, speed, range)
	local npc = ent:ToNPC()
	if best and npc and npc.Pathfinder then
		npc.Pathfinder:FindGridPath(best.Position, speed / 2, 0, true)
		return best
	end
	return best
end

function M.wander(ent, data, rng, speed)
	if not data.wander_dir or (data.wander_cd or 0) <= 0 then
		data.wander_dir = M.random_dir(rng)
		data.wander_cd = 30 + rng:RandomInt(60)
	else
		data.wander_cd = data.wander_cd - 1
	end
	ent.Velocity = data.wander_dir:Resized(speed)
	local room = Game():GetRoom()
	if not room:IsPositionInRoom(ent.Position + ent.Velocity, 0) then
		data.wander_dir = -data.wander_dir
		ent.Velocity = data.wander_dir:Resized(speed)
	end
end

function M.wander_ground(ent, data, rng, speed)
	local npc = ent:ToNPC()
	if npc and npc.Pathfinder and npc.Pathfinder.MoveRandomly then
		if not data.wander_cd or data.wander_cd <= 0 then
			npc.Pathfinder:MoveRandomly(false)
			data.wander_cd = 20 + rng:RandomInt(40)
		else
			data.wander_cd = data.wander_cd - 1
		end
		local v = ent.Velocity
		if v:Length() > speed then
			ent.Velocity = v:Resized(speed)
		end
		return
	end
	M.wander(ent, data, rng, speed)
end

function M.bounce_slide(ent, data, rng, speed)
	data.dir = data.dir or M.random_dir(rng)
	local turn = (rng:RandomFloat() - 0.5) * 0.12
	local ang = math.atan(data.dir.Y, data.dir.X) + turn
	data.dir = Vector(math.cos(ang), math.sin(ang))
	ent.Velocity = data.dir:Resized(speed)
	local room = Game():GetRoom()
	local next_pos = ent.Position + ent.Velocity
	if not room:IsPositionInRoom(next_pos, 0) then
		local px = Vector(ent.Position.X + data.dir.X * speed, ent.Position.Y)
		local py = Vector(ent.Position.X, ent.Position.Y + data.dir.Y * speed)
		if not room:IsPositionInRoom(px, 0) then
			data.dir = Vector(-data.dir.X, data.dir.Y)
		end
		if not room:IsPositionInRoom(py, 0) then
			data.dir = Vector(data.dir.X, -data.dir.Y)
		end
		if room:IsPositionInRoom(px, 0) and room:IsPositionInRoom(py, 0) then
			data.dir = -data.dir
		end
		ent.Velocity = data.dir:Resized(speed)
	end
end

local function peer_collision_ready(data)
	local min_s = (config.CONTACT and config.CONTACT.combat_scale_min) or 0.35
	return data and (data.visual_scale or 0) >= min_s
end

-- Bounce off peer entities (paramecium).
function M.bounce_peers(ent, data, peers, radius, speed)
	if not peer_collision_ready(data) then return nil end
	radius = radius or 14
	for _, other in ipairs(peers) do
		if other and other:Exists() and GetPtrHash(other) ~= GetPtrHash(ent) then
			local odata = other:GetData()[config.DATA_KEY]
			if peer_collision_ready(odata) then
				local delta = ent.Position - other.Position
				local dist = delta:Length()
				if dist > 0.01 and dist < radius then
					local n = delta:Resized(1)
					data.dir = n
					data.vel = n:Resized(speed or 2)
					ent.Velocity = data.vel + n:Resized(0.8)
					return other
				end
			end
		end
	end
	return nil
end

-- Simple elastic response for molecules; each unordered pair once per update.
-- processed: optional set keyed by "minHash:maxHash".
function M.molecule_collide(ent, data, peers, radius, processed)
	if not peer_collision_ready(data) then return nil end
	radius = radius or 14
	local ha = GetPtrHash(ent)
	for _, other in ipairs(peers) do
		if other and other:Exists() then
			local hb = GetPtrHash(other)
			if hb ~= ha then
				local key = (ha < hb) and (ha .. ":" .. hb) or (hb .. ":" .. ha)
				if not (processed and processed[key]) then
					local odata = other:GetData()[config.DATA_KEY]
					if peer_collision_ready(odata) then
						local delta = ent.Position - other.Position
						local dist = delta:Length()
						if dist > 0.01 and dist < radius then
							if processed then processed[key] = true end
							local n = delta:Resized(1)
							local va = data.vel or ent.Velocity
							local vb = (odata and odata.vel) or other.Velocity
							-- Equal-mass 1D elastic along normal.
							local va_n = va.X * n.X + va.Y * n.Y
							local vb_n = vb.X * n.X + vb.Y * n.Y
							local va2 = va + n:Resized(vb_n - va_n)
							local vb2 = vb + n:Resized(va_n - vb_n)
							-- Soft separate.
							va2 = va2 + n:Resized(0.6)
							vb2 = vb2 - n:Resized(0.6)
							data.vel = va2
							ent.Velocity = va2
							if odata then odata.vel = vb2 end
							other.Velocity = vb2
							return other
						end
					end
				end
			end
		end
	end
	return nil
end

function M.follow_chain(head, nodes, spacing)
	if not head or not nodes then return end
	local prev = head.Position
	for _, node in ipairs(nodes) do
		if node and node:Exists() and not node:IsDead() then
			local delta = prev - node.Position
			local dist = delta:Length()
			if dist > spacing then
				node.Position = prev - delta:Resized(spacing)
				node.Velocity = Vector(0, 0)
			end
			prev = node.Position
		end
	end
end

function M.clamp_room_pos(pos)
	return clamp_room(pos)
end

return M
