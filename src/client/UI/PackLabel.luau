--!strict
--[[
	PackLabel: rótulo de frente das mercadorias, com o logotipo escrito da marca
	(Config/Brands.label). Mesmo desenho na prateleira e na miniatura do
	fornecedor. Só texto e cor: nenhuma imagem para carregar.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Brands = require(ReplicatedStorage.Shared.Config.Brands)
local Packs = require(ReplicatedStorage.Shared.Config.Packs)
local GoodsLayout = require(ReplicatedStorage.Shared.Logic.GoodsLayout)

local PackLabel = {}

local PIXELS = 160 -- pontos por stud
local SEEN = 24 -- studs; além disso o rótulo não se lê

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function write(parent: Instance, look: Brands.Label): TextLabel
	local l = Instance.new("TextLabel")
	l.Name = "Wordmark"
	l.BackgroundTransparency = 1
	l.Size = UDim2.fromScale(0.92, 0.86)
	l.Position = UDim2.fromScale(0.04, 0.07)
	l.Text = look.text
	l.TextColor3 = rgb(look.ink)
	l.TextScaled = true
	l.Font = Enum.Font.GothamBold
	pcall(function()
		l.Font = (Enum.Font :: any)[look.font]
	end)
	l.Parent = parent
	return l
end

-- Plaquinha na frente (+Z) da unidade. nil = este produto não leva rótulo.
function PackLabel.plate(unit: BasePart, product: any): BasePart?
	local form = GoodsLayout.formOf(product)
	if form == "fruit" or form == "ball" or form == "loaf" then
		return nil
	end
	local look = Brands.label(product)
	local _, _, brandId = Brands.packaging(product)
	if not look and not brandId then
		return nil
	end
	-- Embalagem com lugar próprio para a marca (Config/Packs). Peça no cabide só
	-- tem a etiqueta colorida.
	local front = unit:FindFirstChild("Front")
	if not front and Packs.recipe(product) then
		return nil
	end
	local face = if front then front :: BasePart else unit
	local wide = if front then 0.94 else 0.84
	local tall = if front then 0.9 else 0.36
	-- Cilindro do Roblox deita no eixo X: desfaz o giro do GoodsBuild.
	local round = face:IsA("Part") and face.Shape == Enum.PartType.Cylinder
	local w = if round then face.Size.Y else face.Size.X
	local h = if round then face.Size.X else face.Size.Y
	local up = if round then face.CFrame * CFrame.Angles(0, 0, -math.pi / 2) else face.CFrame
	local p = Instance.new("Part")
	p.Name = "PackLabel"
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Size = Vector3.new(w * (if round then 0.72 else wide), h * tall, 0.02)
	p.CFrame = up * CFrame.new(0, if front then 0 else h * 0.05, face.Size.Z / 2 + 0.015)
	if look then
		p.Color = rgb(look.paper)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(p.Size.X * PIXELS, p.Size.Y * PIXELS)
		gui.MaxDistance = SEEN + 4
		gui.LightInfluence = 0.6
		write(gui, look)
		gui.Parent = p
	else
		-- Produto da açaiteria: o BrandController desenha a marca liberada.
		p.Color = Color3.new(1, 1, 1)
		p:SetAttribute("Brand", brandId)
		p:AddTag("EmpireBrand")
	end
	p.Parent = unit
	return p
end

-- Faixa com o logotipo embaixo da miniatura.
function PackLabel.tag(view: GuiObject, product: any)
	local look = Brands.label(product)
	if not look then
		return
	end
	local f = Instance.new("Frame")
	f.Name = "BrandTag"
	f.AnchorPoint = Vector2.new(0.5, 1)
	f.Position = UDim2.fromScale(0.5, 1)
	f.Size = UDim2.fromScale(1, 0.24)
	f.BackgroundColor3 = rgb(look.paper)
	f.BorderSizePixel = 0
	f.ZIndex = view.ZIndex + 1
	write(f, look).ZIndex = view.ZIndex + 2
	f.Parent = view
end

-- Quais unidades levam rótulo agora: as da frente, mais perto do olho.
-- `units` = { { unit, product, x, y, z, d } } com a posição dentro do móvel.
export type Unit = {
	unit: BasePart,
	product: any,
	key: string,
	x: number,
	y: number,
	z: number,
	d: number,
}
function PackLabel.choose(units: { Unit }, max: number): { Unit }
	local front: { [string]: Unit } = {}
	for _, u in units do
		local k = `{u.key}|{math.floor(u.x * 5 + 0.5)}|{math.floor(u.y * 5 + 0.5)}`
		local now = front[k]
		if not now or u.z > now.z then
			front[k] = u
		end
	end
	local out: { Unit } = {}
	for _, u in front do
		table.insert(out, u)
	end
	table.sort(out, function(a, b)
		return a.d < b.d
	end)
	for i = #out, max + 1, -1 do
		out[i] = nil
	end
	return out
end

PackLabel.SEEN = SEEN
return PackLabel
