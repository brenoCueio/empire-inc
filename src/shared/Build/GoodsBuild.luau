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
local Brands = if script ~= nil
	then require(script.Parent.Parent.Config.Brands)
	else (require :: any)("../Config/Brands")
local CupBuild = if script ~= nil
	then require(script.Parent.CupBuild)
	else (require :: any)("./CupBuild")
local Packs = if script ~= nil
	then require(script.Parent.Parent.Config.Packs)
	else (require :: any)("../Config/Packs")

local GoodsBuild = {}

function GoodsBuild.levels(_rbx: any, model: any): { GoodsLayout.Level }
	local root = model.PrimaryPart
	if not root then
		return {}
	end
	-- Medidas do móvel de verdade (caixa das peças), não da pegada no grid:
	-- um modelo da Creator Store pode ser bem menor que as células que ocupa
	-- (QA 0bp: latas no chão em volta da geladeira importada).
	local parts = {}
	local top, minY = 0, math.huge
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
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
			local p = rel.Position
			top = math.max(top, p.Y + ey / 2)
			minY = math.min(minY, p.Y - ey / 2)
			minX, maxX = math.min(minX, p.X - ex / 2), math.max(maxX, p.X + ex / 2)
			minZ, maxZ = math.min(minZ, p.Z - ez / 2), math.max(maxZ, p.Z + ez / 2)
			table.insert(parts, { p = p, ex = ex, ey = ey, ez = ez })
		end
	end
	if #parts == 0 then
		-- Peças ainda não chegaram (streaming): sem níveis; o controlador tenta de novo.
		return {}
	end
	local W, D = maxX - minX, maxZ - minZ
	top -= 0.2
	-- Tábuas: peças baixas e fundas. Várias no mesmo nível (geladeira de
	-- várias portas) somam a largura antes do filtro.
	local boards = {}
	for _, b in parts do
		local y = b.p.Y + b.ey / 2
		if
			b.ey <= 0.6
			and b.ex >= 0.8
			and b.ez >= D * 0.3
			and y > minY + 0.25
			and y < top - 0.8
		then
			table.insert(boards, {
				y = y,
				w = b.ex,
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
	local merged = {}
	for _, b in boards do
		local last = merged[#merged]
		if last and math.abs(last.y - b.y) < 0.3 then
			last.y = math.max(last.y, b.y)
			last.w += b.w
			table.insert(last.segs, b)
		else
			table.insert(merged, { y = b.y, w = b.w, segs = { b } })
		end
	end
	local wide = {}
	for _, lv in merged do
		if lv.w >= W * 0.4 then
			table.insert(wide, lv)
		end
	end
	local out: { GoodsLayout.Level } = {}
	for i, lv in wide do
		local above = if wide[i + 1] then wide[i + 1].y - 0.15 else top
		-- Tábuas separadas por divisória (geladeira de várias portas) viram
		-- níveis separados: a mercadoria não atravessa a parede do meio.
		table.sort(lv.segs, function(a, b)
			return a.x0 < b.x0
		end)
		local spans = {}
		for _, b in lv.segs do
			local last = spans[#spans]
			if last and b.x0 <= last.x1 + 0.1 then
				last.x1 = math.max(last.x1, b.x1)
				last.z0, last.z1 = math.min(last.z0, b.z0), math.max(last.z1, b.z1)
			else
				table.insert(spans, { x0 = b.x0, x1 = b.x1, z0 = b.z0, z1 = b.z1 })
			end
		end
		for _, sp in spans do
			-- Teto do vão: a primeira peça acima da tábua no mesmo trecho
			-- (lâmpada, tampo), para a mercadoria não atravessá-la.
			local ceiling = above
			for _, q in parts do
				local bottom = q.p.Y - q.ey / 2
				if
					bottom > lv.y + 0.1
					and bottom < ceiling
					and q.p.X - q.ex / 2 < sp.x1
					and q.p.X + q.ex / 2 > sp.x0
					and q.p.Z - q.ez / 2 < sp.z1
					and q.p.Z + q.ez / 2 > sp.z0
					and q.ex * q.ez > 0.25 * (sp.x1 - sp.x0) * (sp.z1 - sp.z0)
				then
					ceiling = bottom - 0.05
				end
			end
			local level: GoodsLayout.Level = {
				y = lv.y,
				clear = math.min(ceiling - lv.y, 1.6),
				x0 = math.max(sp.x0, minX) + 0.2,
				x1 = math.min(sp.x1, maxX) - 0.2,
				z0 = math.max(sp.z0, minZ) + 0.15,
				z1 = math.min(sp.z1, maxZ) - 0.1,
			}
			if level.clear >= 0.55 and level.x1 - level.x0 > 0.6 and level.z1 - level.z0 > 0.4 then
				table.insert(out, level)
			end
		end
	end
	if #out == 0 then
		-- Sem tábuas reconhecíveis (móvel de malha única): quatro níveis por
		-- dentro da caixa do móvel, nunca fora dele.
		local h = math.max(top - minY, 2)
		for k = 0, 3 do
			table.insert(out, {
				y = minY + 0.3 + k * (h - 0.6) / 4,
				clear = math.min((h - 0.6) / 4 - 0.15, 1.4),
				x0 = minX + 0.4,
				x1 = maxX - 0.4,
				z0 = minZ + D * 0.5,
				z1 = maxZ - 0.1,
			})
		end
	end
	return out
end

-- Produtos que vêm dentro de um modelo da Creator Store (latas, garrafas,
-- potes): somem quando a mercadoria desenhada por nós aparece. size = caixa
-- do modelo. QA 0bp: a lata do modelo importado (1 x 1,2 x 1) passava do
-- limite de volume antigo (0,4%) e ficava à mostra; pelo nome ela entra.
-- Peças de porta e etiquetas de preço nunca são mercadoria.
local NAMED =
	{ "cola", "soda", "milk", "cream", "bottle", "can", "juice", "drink", "product", "food" }
local FITTING = { "hinge", "interactive", "label", "handle", "door", "price" }
function GoodsBuild.assetGoods(asset: any, size: any): { any }
	local whole = size.X * size.Y * size.Z
	local out = {}
	for _, d in asset:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			local biggest = math.max(d.Size.X, d.Size.Y, d.Size.Z)
			local name = string.lower(d.Name)
			local fitting, named = false, false
			for _, w in FITTING do
				fitting = fitting or string.find(name, w, 1, true) ~= nil
			end
			for _, w in NAMED do
				named = named or string.find(name, w, 1, true) ~= nil
			end
			local small = v < whole * 0.02 and biggest < size.Y * 0.25
			local tiny = v < whole * 0.004
				and not d:FindFirstChildWhichIsA("SurfaceGui")
				and not d:FindFirstChildWhichIsA("Decal")
			if small and not fitting and (named or tiny) then
				table.insert(out, d)
			end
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

-- Produto com receita própria (Config/Packs): roupa, calçado, ferramenta, peça.
local function packed(
	rbx: any,
	recipe: Packs.Recipe,
	size: { number },
	base: any,
	main: { number },
	accent: { number }
): any
	local function make(p: Packs.Piece): any
		local w, h, d = p.s[1] * size[1], p.s[2] * size[2], p.s[3] * size[3]
		local c = if p.c == "main" then main elseif p.c == "accent" then accent else p.c
		local part = newPart(rbx, "box", w, h, d, c :: any, p.m or "SmoothPlastic")
		local cf = base * rbx.CFrame.new(p.p[1] * size[1], p.p[2] * size[2], p.p[3] * size[3])
		if p.k ~= "box" then
			part.Shape = rbx.Enum.PartType.Cylinder
			if p.k == "cyl" then
				part.Size = rbx.Vector3.new(h, w, d)
				cf *= rbx.CFrame.Angles(0, 0, math.pi / 2)
			elseif p.k == "wheel" then
				part.Size = rbx.Vector3.new(d, h, w)
				cf *= rbx.CFrame.Angles(0, math.pi / 2, 0)
			end
		end
		part.CFrame = cf
		part.Name = p.n
		return part
	end
	local body = make(recipe.body)
	for _, p in recipe.pieces do
		make(p).Parent = body
	end
	return body
end

-- Posições de um expositor: os de moda têm barra e pilhas próprias.
function GoodsBuild.slots(
	levels: { GoodsLayout.Level },
	itemId: string,
	spec: any,
	product: any
): { GoodsLayout.Slot }
	if Packs.RACKS[itemId] then
		return GoodsLayout.rack(itemId, product, spec.units)
	end
	return GoodsLayout.slots(levels, spec.units, spec.sections or 1)
end

function GoodsBuild.unit(rbx: any, product: any, slot: GoodsLayout.Slot, cf: any): any
	local form = GoodsLayout.formOf(product)
	local w, h, d = GoodsLayout.fit(form, slot)
	local shape = GoodsLayout.SHAPES[form][4]
	local key = product.family or product.id
	local brand = GoodsLayout.colorOf((product.brand or "") .. key)
	local accent = GoodsLayout.colorOf(key .. "#")
	-- Embalagem da marca (Config/Brands): a cor principal é sempre a dela e a
	-- faixa muda com o tipo do produto.
	local main, second = Brands.packaging(product)
	if main and second then
		brand = main
		local filling = product.ingredient and CupBuild.COLORS[product.ingredient.key]
		if filling then
			accent = filling
		elseif product.segment == "acai" or accent == main then
			accent = second
		end
	end
	local recipe = if slot.hang then Packs.hung(product) else Packs.recipe(product)
	if recipe then
		accent = second or accent -- cinta, tampa e etiqueta sempre na cor da marca
		local at = cf * rbx.CFrame.new(slot.x, slot.y, slot.z)
		if slot.hang then
			w, h, d = slot.w, slot.h, slot.d
			at *= rbx.CFrame.new(0, -h - 0.12, 0)
		end
		return packed(rbx, recipe, { w, h, d }, at, brand, accent)
	end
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
