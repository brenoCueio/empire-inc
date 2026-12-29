--!strict
--[[
	GoodsBuild: monta as peças da mercadoria de um expositor (realismo R1).

	Compartilhado entre o GoodsController (no jogo, só no cliente) e o script
	de quadros de QA (Lune), por isso recebe a biblioteca `rbx` como o
	ItemModel. Não decide estoque: recebe produto e quantidade.

	- GoodsBuild.levels(rbx, model): prateleiras reconhecidas no móvel (peças
	  horizontais largas) em coordenadas da raiz; sem nenhuma, 4 níveis pela
	  altura do móvel.
	- GoodsBuild.unit(rbx, product, slot, rootCFrame): uma unidade (peça
	  principal com tampa ou faixa de rótulo dentro dela).
]]

-- No Roblox, pelo script; no Lune (testes e quadros), pelo caminho relativo.
local GoodsLayout = if script ~= nil
	then require(script.Parent.Parent.Logic.GoodsLayout)
	else (require :: any)("../Logic/GoodsLayout")

local GoodsBuild = {}

function GoodsBuild.levels(_rbx: any, model: any): { GoodsLayout.Level }
	local root = model.PrimaryPart
	if not root then
		return {}
	end
	local W, D = root.Size.X, root.Size.Z
	local parts = {}
	local top = 0
	for _, d in model:GetDescendants() do
		if
			d:IsA("BasePart")
			and d ~= root
			and d.Transparency < 1
			and not d:FindFirstAncestor("Goods")
		then
			local rel = root.CFrame:ToObjectSpace(d.CFrame)
			local s = d.Size
			local ex = math.abs(rel.XVector.X) * s.X
				+ math.abs(rel.YVector.X) * s.Y
				+ math.abs(rel.ZVector.X) * s.Z
			local ey = math.abs(rel.XVector.Y) * s.X
				+ math.abs(rel.YVector.Y) * s.Y
				+ math.abs(rel.ZVector.Y) * s.Z
			local ez = math.abs(rel.XVector.Z) * s.X
				+ math.abs(rel.YVector.Z) * s.Y
				+ math.abs(rel.ZVector.Z) * s.Z
			top = math.max(top, rel.Position.Y + ey / 2)
			table.insert(parts, { p = rel.Position, ex = ex, ey = ey, ez = ez })
		end
	end
	top -= 0.2
	local boards = {}
	for _, b in parts do
		local y = b.p.Y + b.ey / 2
		if b.ey <= 0.6 and b.ex >= W * 0.5 and b.ez >= D * 0.3 and y > 0.05 and y < top - 0.8 then
			table.insert(boards, {
				y = y,
				x0 = b.p.X - b.ex / 2,
				x1 = b.p.X + b.ex / 2,
				z0 = b.p.Z - b.ez / 2,
				z1 = b.p.Z + b.ez / 2,
			})
		end
	end
	table.sort(boards, function(a, b)
		return a.y < b.y
	end)
	local merged: { GoodsLayout.Level } = {}
	for _, b in boards do
		local last = merged[#merged]
		if last and math.abs(last.y - b.y) < 0.3 then
			last.y = math.max(last.y, b.y)
			last.x0, last.x1 = math.min(last.x0, b.x0), math.max(last.x1, b.x1)
			last.z0, last.z1 = math.min(last.z0, b.z0), math.max(last.z1, b.z1)
		else
			table.insert(merged, { y = b.y, clear = 0, x0 = b.x0, x1 = b.x1, z0 = b.z0, z1 = b.z1 })
		end
	end
	local out: { GoodsLayout.Level } = {}
	for i, lv in merged do
		local above = if merged[i + 1] then merged[i + 1].y - 0.15 else top
		lv.clear = math.min(above - lv.y, 1.6)
		lv.x0, lv.x1 = lv.x0 + 0.25, lv.x1 - 0.25
		lv.z0, lv.z1 = lv.z0 + 0.15, lv.z1 - 0.1
		if lv.clear >= 0.7 and lv.x1 - lv.x0 > 1 and lv.z1 - lv.z0 > 0.4 then
			table.insert(out, lv)
		end
	end
	if #out == 0 then
		local h = math.max(top, 2)
		for k = 0, 3 do
			table.insert(out, {
				y = 0.3 + k * (h - 0.6) / 4,
				clear = math.min((h - 0.6) / 4 - 0.15, 1.4),
				x0 = -W / 2 + 0.5,
				x1 = W / 2 - 0.5,
				z0 = -D / 2 + 0.5,
				z1 = D / 2 - 0.3,
			})
		end
	end
	return out
end

local function newPart(
	rbx: any,
	shape: string,
	w: number,
	h: number,
	d: number,
	rgb: { number },
	material: string
): any
	local p = rbx.Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = (rbx.Enum.Material :: any)[material]
	p.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	p.TopSurface = rbx.Enum.SurfaceType.Smooth
	p.BottomSurface = rbx.Enum.SurfaceType.Smooth
	if shape == "cyl" then
		p.Shape = rbx.Enum.PartType.Cylinder
		p.Size = rbx.Vector3.new(h, w, d)
	elseif shape == "ball" then
		p.Shape = rbx.Enum.PartType.Ball
		p.Size = rbx.Vector3.new(w, w, w)
	else
		p.Size = rbx.Vector3.new(w, h, d)
	end
	return p
end

function GoodsBuild.unit(rbx: any, product: any, slot: GoodsLayout.Slot, cf: any): any
	local form = GoodsLayout.formOf(product)
	local w, h, d = GoodsLayout.fit(form, slot)
	local shape = GoodsLayout.SHAPES[form][4]
	local key = product.family or product.id
	local brand = GoodsLayout.colorOf((product.brand or "") .. key)
	local accent = GoodsLayout.colorOf(key .. "#")
	if form == "fruit" then
		brand = GoodsLayout.FRUIT[key] or brand
	elseif form == "loaf" then
		brand = { 205, 150, 85 }
	end
	local material = if form == "bag" then "Fabric" else "SmoothPlastic"
	local body = newPart(rbx, shape, w, h, d, brand, material)
	local center = cf
		* rbx.CFrame.new(slot.x, slot.y + (if shape == "ball" then w / 2 else h / 2), slot.z)
	body.CFrame = if shape == "cyl" then center * rbx.CFrame.Angles(0, 0, math.pi / 2) else center
	body.Name = "Unit"
	if form == "bottle" or form == "jar" or form == "can" or form == "tub" then
		local capH = if form == "can" then h * 0.06 else h * 0.14
		local capW = if form == "bottle" then w * 0.45 else w * 0.96
		local capColor = if form == "can"
			then { 200, 200, 205 }
			elseif form == "bottle" then accent
			else { 240, 240, 235 }
		local cap = newPart(rbx, "cyl", capW, capH, capW, capColor, "SmoothPlastic")
		cap.CFrame = cf
			* rbx.CFrame.new(slot.x, slot.y + h + capH / 2, slot.z)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		cap.Parent = body
	elseif
		form == "box"
		or form == "pack"
		or form == "carton"
		or form == "bag"
		or form == "loaf"
	then
		local bandColor = if form == "loaf" then { 245, 235, 215 } else accent
		local band = newPart(rbx, "box", w * 1.01, h * 0.3, d * 1.01, bandColor, "SmoothPlastic")
		band.CFrame = cf * rbx.CFrame.new(slot.x, slot.y + h * 0.55, slot.z)
		band.Parent = body
	end
	return body
end

return GoodsBuild
