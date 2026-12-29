--!strict
--[[
	GoodsController: desenha a mercadoria dos expositores, unidade por
	unidade (diretriz de realismo, R1).

	- O servidor diz só o produto e a quantidade (atributos Product/Units e,
	  na gôndola de 2 seções, Product2/Units2). Estoque e vendas não passam
	  por aqui.
	- As prateleiras do móvel (peças horizontais largas, do modelo próprio ou
	  do asset da Creator Store) viram níveis; GoodsLayout espalha uma posição
	  por unidade até a capacidade do expositor.
	- 50 unidades = 50 peças; quando a quantidade cai, a última posição some
	  (com um encolher rápido quando o jogador está olhando de perto).
	- Só expositores a até NEAR studs da câmera têm mercadoria; longe, as
	  peças são apagadas. Peças sem colisão, sem toque, sem raio e sem sombra.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Store = require(ReplicatedStorage.Shared.Config.Store)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local GoodsLayout = require(ReplicatedStorage.Shared.Logic.GoodsLayout)

local GoodsController = {}

local NEAR = 70
local CHECK_EVERY = 0.5
-- Tipos de expositor com mercadoria desenhada aqui.
local KINDS = { shelf = true, fridge = true, bakery = true }

type Section = { product: string?, parts: { BasePart } }
type Display = {
	model: Model,
	spec: { kind: string, units: number, sections: number? },
	levels: { GoodsLayout.Level }?,
	slots: { GoodsLayout.Slot }?,
	folder: Folder?,
	sections: { Section },
	conns: { RBXScriptConnection },
}

local displays: { [Model]: Display } = {}

-- Níveis: peças horizontais e largas do móvel, em coordenadas da raiz.
local function findLevels(model: Model): { GoodsLayout.Level }
	local root = model.PrimaryPart
	if not root then
		return {}
	end
	local W, D = root.Size.X, root.Size.Z
	local _, box = model:GetBoundingBox()
	local top = box.Y - 0.2
	local boards: { { y: number, x0: number, x1: number, z0: number, z1: number } } = {}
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
			local y = rel.Position.Y + ey / 2
			if ey <= 0.6 and ex >= W * 0.5 and ez >= D * 0.3 and y > 0.05 and y < top - 0.8 then
				table.insert(boards, {
					y = y,
					x0 = rel.Position.X - ex / 2,
					x1 = rel.Position.X + ex / 2,
					z0 = rel.Position.Z - ez / 2,
					z1 = rel.Position.Z + ez / 2,
				})
			end
		end
	end
	table.sort(boards, function(a, b)
		return a.y < b.y
	end)
	-- Junta tábuas na mesma altura e mede o vão até a de cima.
	local levels: { GoodsLayout.Level } = {}
	for _, b in boards do
		local last = levels[#levels]
		if last and math.abs(last.y - b.y) < 0.3 then
			last.x0, last.x1 = math.min(last.x0, b.x0), math.max(last.x1, b.x1)
			last.z0, last.z1 = math.min(last.z0, b.z0), math.max(last.z1, b.z1)
		else
			table.insert(levels, { y = b.y, clear = 0, x0 = b.x0, x1 = b.x1, z0 = b.z0, z1 = b.z1 })
		end
	end
	local out: { GoodsLayout.Level } = {}
	for i, lv in levels do
		local above = if levels[i + 1] then levels[i + 1].y - 0.15 else top
		lv.clear = math.min(above - lv.y, 1.6)
		-- Margem das laterais e do fundo do móvel.
		lv.x0, lv.x1 = lv.x0 + 0.25, lv.x1 - 0.25
		lv.z0, lv.z1 = lv.z0 + 0.15, lv.z1 - 0.1
		if lv.clear >= 0.7 and lv.x1 - lv.x0 > 1 and lv.z1 - lv.z0 > 0.4 then
			table.insert(out, lv)
		end
	end
	if #out == 0 then
		-- Sem prateleira reconhecível: quatro níveis pela altura do móvel.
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

local function c3(rgb: { number }): Color3
	return Color3.fromRGB(rgb[1], rgb[2], rgb[3])
end

local function newPart(
	shape: string,
	size: Vector3,
	color: Color3,
	material: Enum.Material
): BasePart
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = material
	p.Color = color
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape == "cyl" then
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(size.Y, size.X, size.Z)
	elseif shape == "ball" then
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * size.X
	else
		p.Size = size
	end
	return p
end

-- Uma unidade: corpo na cor da marca e, conforme a forma, tampa, rótulo ou
-- miolo. Devolve a peça principal (as outras ficam dentro dela).
local function makeUnit(
	product: any,
	form: GoodsLayout.Form,
	slot: GoodsLayout.Slot,
	cf: CFrame
): BasePart
	local w, h, d = GoodsLayout.fit(form, slot)
	local shape = GoodsLayout.SHAPES[form][4]
	local brand = GoodsLayout.colorOf((product.brand or "") .. (product.family or product.id))
	local accent = GoodsLayout.colorOf(product.family or product.id)
	if form == "fruit" then
		brand = GoodsLayout.FRUIT[product.family or product.id] or brand
	end
	local material = if form == "bag" then Enum.Material.Fabric else Enum.Material.SmoothPlastic
	local body = newPart(shape, Vector3.new(w, h, d), c3(brand), material)
	local center = cf * CFrame.new(slot.x, slot.y + h / 2, slot.z)
	body.CFrame = if shape == "cyl" then center * CFrame.Angles(0, 0, math.pi / 2) else center
	if form == "bottle" or form == "jar" or form == "can" or form == "tub" then
		-- Tampa (garrafa, pote) ou aro de metal (lata).
		local capH = if form == "can" then h * 0.06 else h * 0.14
		local capW = if form == "bottle" then w * 0.45 else w * 0.96
		local capColor = if form == "can"
			then Color3.fromRGB(200, 200, 205)
			elseif form == "bottle" then c3(accent)
			else Color3.fromRGB(240, 240, 235)
		local cap =
			newPart("cyl", Vector3.new(capW, capH, capW), capColor, Enum.Material.SmoothPlastic)
		cap.CFrame = cf
			* CFrame.new(slot.x, slot.y + h + capH / 2, slot.z)
			* CFrame.Angles(0, 0, math.pi / 2)
		cap.Parent = body
	elseif form == "box" or form == "pack" or form == "carton" or form == "bag" then
		-- Faixa do rótulo na frente (cor da família).
		local band = newPart(
			"box",
			Vector3.new(w * 1.01, h * 0.3, d * 1.01),
			c3(accent),
			Enum.Material.SmoothPlastic
		)
		band.CFrame = cf * CFrame.new(slot.x, slot.y + h * 0.55, slot.z)
		band.Parent = body
	end
	return body
end

local function clearSection(sec: Section)
	for _, p in sec.parts do
		p:Destroy()
	end
	table.clear(sec.parts)
	sec.product = nil
end

local function attr(model: Model, name: string): any
	return model:GetAttribute(name)
end

-- Ajusta o que aparece: refaz a seção se o produto mudou; senão só liga e
-- desliga posições (a última que sumiu encolhe e some).
local function refresh(disp: Display, animate: boolean)
	local folder = disp.folder
	local slots = disp.slots
	local root = disp.model.PrimaryPart
	if not folder or not slots or not root then
		return
	end
	local sections = disp.spec.sections or 1
	for s = 1, sections do
		local sec = disp.sections[s]
		local productId = attr(disp.model, if s == 1 then "Product" else "Product2")
		local units = attr(disp.model, if s == 1 then "Units" else "Units2")
		local pid = if type(productId) == "string" and productId ~= "" then productId else nil
		local product = pid and Products.get(pid)
		if sec.product ~= pid then
			clearSection(sec)
			sec.product = pid
			if product then
				local form = GoodsLayout.formOf(product)
				for _, slot in slots do
					if slot.section == s then
						local unit = makeUnit(product, form, slot, root.CFrame)
						unit.Parent = folder
						table.insert(sec.parts, unit)
					end
				end
			end
			animate = false
		end
		local capacity = math.ceil(disp.spec.units / sections)
		local show =
			GoodsLayout.visible(if type(units) == "number" then units else 0, capacity, #sec.parts)
		for i, p in sec.parts do
			local want = i <= show
			local now = p.Parent == folder
			if want and not now then
				p.Parent = folder
			elseif not want and now then
				if animate then
					local size = p.Size
					local tween = TweenService:Create(p, TweenInfo.new(0.25), { Size = size * 0.2 })
					tween.Completed:Once(function()
						p.Size = size
						if not (i <= show) then
							p.Parent = nil
						end
					end)
					tween:Play()
				else
					p.Parent = nil
				end
			end
		end
	end
	-- Asset da Creator Store com produtos próprios: some quando os nossos aparecem.
	disp.model:SetAttribute("OwnGoods", true)
end

local function build(disp: Display)
	if disp.folder then
		return
	end
	disp.levels = disp.levels or findLevels(disp.model)
	disp.slots = disp.slots
		or GoodsLayout.slots(disp.levels :: any, disp.spec.units, disp.spec.sections or 1)
	local folder = Instance.new("Folder")
	folder.Name = "Goods"
	folder.Parent = disp.model
	disp.folder = folder
	for s = 1, disp.spec.sections or 1 do
		disp.sections[s] = { product = nil, parts = {} }
	end
	refresh(disp, false)
end

local function unbuild(disp: Display)
	if disp.folder then
		disp.folder:Destroy()
		disp.folder = nil
	end
	for _, sec in disp.sections do
		table.clear(sec.parts)
	end
	table.clear(disp.sections)
	disp.model:SetAttribute("OwnGoods", nil)
end

local function track(model: Instance)
	if not model:IsA("Model") or displays[model] then
		return
	end
	local itemId = model:GetAttribute("ItemId")
	local spec = type(itemId) == "string" and Store.DISPLAYS[itemId]
	if not spec or not KINDS[spec.kind] then
		return
	end
	local disp: Display = { model = model, spec = spec, sections = {}, conns = {} }
	displays[model] = disp
	for _, name in { "Units", "Units2", "Product", "Product2" } do
		table.insert(
			disp.conns,
			model:GetAttributeChangedSignal(name):Connect(function()
				if disp.folder then
					refresh(disp, true)
				end
			end)
		)
	end
	table.insert(
		disp.conns,
		model.AncestryChanged:Connect(function()
			if not model:IsDescendantOf(Workspace) then
				unbuild(disp)
				for _, c in disp.conns do
					c:Disconnect()
				end
				displays[model] = nil
			end
		end)
	)
end

function GoodsController.start()
	for _, d in Workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("ItemId") ~= nil then
			track(d)
		end
	end
	Workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			-- O atributo chega junto; o modelo pode chegar antes das peças.
			task.defer(track, d)
		end
	end)
	while true do
		task.wait(CHECK_EVERY)
		local camera = Workspace.CurrentCamera
		if camera then
			local eye = camera.CFrame.Position
			for model, disp in displays do
				local root = model.PrimaryPart
				if root then
					local near = (root.Position - eye).Magnitude <= NEAR
					if near and not disp.folder then
						pcall(build, disp)
					elseif not near and disp.folder then
						unbuild(disp)
					end
				end
			end
		end
	end
end

return GoodsController
