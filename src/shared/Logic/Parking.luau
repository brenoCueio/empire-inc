--!strict
-- Busca única por chegada. Os centros válidos precisam de três células livres.
local Parking = {}
local dirs = { { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } }

function Parking.find(layout, catalog, build, size, occupied)
	local roads, blocked, spots = {}, {}, {}
	local function key(x, z)
		return z * (size + 8) + x
	end
	for pid, e in layout do
		local item = catalog.get(e.i)
		if not item or (e.f or 0) ~= 0 then
			continue
		end
		if e.i == "parking_spot" and not occupied[pid] then
			table.insert(spots, pid)
		elseif e.i == "road_1" or e.i == "road_3" or item.layer ~= "floor" then
			local map = if item.layer == "floor" then roads else blocked
			for _, c in build.cells(item, e.x, e.z, e.r) do
				map[key(c[1], c[2])] = true
			end
		end
	end
	if #spots == 0 then
		return nil
	end
	local queue, seen = {}, {}
	local function visit(x, z, prev)
		local k = key(x, z)
		if seen[k] or not roads[k] then
			return
		end
		for dx = -1, 1 do
			for dz = -1, 1 do
				local p = key(x + dx, z + dz)
				if blocked[p] or not roads[p] then
					return
				end
			end
		end
		local node = { x = x, z = z, prev = prev }
		seen[k] = node
		table.insert(queue, node)
	end
	local mid = size / 2
	for x = mid - 2, mid + 1 do
		visit(x, 1, nil)
	end
	local i = 1
	while i <= #queue do
		local p = queue[i]
		for _, d in dirs do
			visit(p.x + d[1], p.z + d[2], p)
		end
		i += 1
	end
	table.sort(spots)
	for _, pid in spots do
		local e = layout[pid]
		local clear = true
		for _, c in build.cells(catalog.get(e.i), e.x, e.z, e.r) do
			if blocked[key(c[1], c[2])] then
				clear = false
				break
			end
		end
		local d = dirs[e.r + 1]
		local x = e.x + 1 + math.abs(d[1])
		local z = e.z + 1 + math.abs(d[2])
		local node = seen[key(x + 4 * d[1], z + 4 * d[2])]
		local direct = e.r == 0 and e.z == 0 and math.abs(x + 0.5 - mid) <= 2
		if clear and (direct or node) then
			local route = { { x = x, z = z } }
			while node do
				table.insert(route, 1, { x = node.x, z = node.z })
				node = node.prev
			end
			return { pid = pid, route = route }
		end
	end
	return nil
end

return Parking
