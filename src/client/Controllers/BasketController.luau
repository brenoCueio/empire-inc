--!strict
--[[
	BasketController: cesta de compras e sacola na mão dos clientes NPC
	(diretriz de realismo, R1: "o produto sai da prateleira e vai para a
	cesta").

	- O servidor só diz o que há na cesta (atributo Basket do boneco:
	  "" = vazia, "produto:unidades;..." = cheia) ou na sacola (Bag), ver
	  CustomerVisuals.basket/bag. Nada disso mexe em estoque ou dinheiro.
	- A cesta e os produtos são peças só deste cliente, soldadas ao corpo
	  na altura da mão esquerda (o braço fica parado segurando, ver
	  CharacterController), sem colisão, toque, raio ou sombra. Só para bonecos a até
	  NEAR studs da câmera; longe, as peças são apagadas.
	- Até SHOWN unidades aparecem dentro da cesta (o resto fica "por baixo").
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local CupBuild = require(ReplicatedStorage.Shared.Build.CupBuild)
local GoodsBuild = require(ReplicatedStorage.Shared.Build.GoodsBuild)

local BasketController = {}

local NEAR = 60
local CHECK_EVERY = 0.4
local SHOWN = 6

local RBX = {
	Instance = Instance,
	Vector3 = Vector3,
	CFrame = CFrame,
	Color3 = Color3,
	Enum = Enum,
}

type State = { sig: string, folder: Folder }
local states: { [Model]: State } = {}

local function piece(
	folder: Folder,
	hand: BasePart,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material,
	transparency: number?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material
	p.Transparency = transparency or 0
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.CastShadow = false
	p.Massless = true
	p.CFrame = cf
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = p
	weld.Parent = p
	p.Parent = folder
	return p
end

-- Solda um produto (corpo + tampa/faixa) à mão.
local function attachUnit(folder: Folder, hand: BasePart, body: BasePart)
	local all = { body }
	for _, d in body:GetDescendants() do
		if d:IsA("BasePart") then
			table.insert(all, d)
		end
	end
	for _, p in all do
		p.Anchored = false
		p.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = hand
		weld.Part1 = p
		weld.Parent = p
	end
	body.Parent = folder
end

local function parse(items: string): { { id: string, u: number } }
	local out = {}
	for chunk in string.gmatch(items, "[^;]+") do
		local id, u = string.match(chunk, "^([^:]+):(%d+)$")
		if id and u then
			table.insert(out, { id = id, u = tonumber(u) :: number })
		end
	end
	return out
end

-- Produtos dentro do recipiente: grade 3 x 2 sobre o fundo (base = centro
-- do fundo, já orientado).
local function fill(folder: Folder, hand: BasePart, base: CFrame, items: string)
	local n = 0
	for _, line in parse(items) do
		local product = Products.get(line.id)
		if product then
			for _ = 1, math.min(line.u, SHOWN - n) do
				n += 1
				local col = (n - 1) % 3
				local row = math.floor((n - 1) / 3)
				local slot = {
					x = (col - 1) * 0.42,
					y = 0,
					z = (row - 0.5) * 0.4,
					w = 0.36,
					h = 0.55,
					d = 0.34,
					section = 1,
				}
				local ok, body = pcall(GoodsBuild.unit, RBX, product, slot, base)
				if ok and body then
					attachUnit(folder, hand, body)
				end
			end
		end
		if n >= SHOWN then
			break
		end
	end
end

local BASKET_RED = Color3.fromRGB(200, 40, 45)
local HANDLE = Color3.fromRGB(60, 60, 66)
local KRAFT = Color3.fromRGB(196, 160, 112)

-- Cesta de plástico pendurada na mão: alça na mão (grip), fundo uns 1,2 studs
-- abaixo. Peças soldadas à peça-raiz do boneco (hand = âncora).
local function buildBasket(folder: Folder, hand: BasePart, grip: CFrame, items: string)
	local top = grip
	local w, h, d = 1.5, 0.75, 1.0
	local center = top * CFrame.new(0, -0.45 - h / 2, 0)
	local plastic = Enum.Material.SmoothPlastic
	piece(
		folder,
		hand,
		"Bottom",
		Vector3.new(w, 0.08, d),
		center * CFrame.new(0, -h / 2, 0),
		BASKET_RED,
		plastic
	)
	for _, side in { -1, 1 } do
		piece(
			folder,
			hand,
			"Side",
			Vector3.new(0.08, h, d),
			center * CFrame.new(side * (w / 2 - 0.04), 0, 0),
			BASKET_RED,
			plastic
		)
		piece(
			folder,
			hand,
			"Wall",
			Vector3.new(w, h, 0.08),
			center * CFrame.new(0, 0, side * (d / 2 - 0.04)),
			BASKET_RED,
			plastic,
			0.1
		)
		-- Hastes da alça (sobem das bordas laterais até a mão).
		piece(
			folder,
			hand,
			"HandleArm",
			Vector3.new(0.07, 0.55, 0.07),
			center * CFrame.new(side * 0.35, h / 2 + 0.25, 0) * CFrame.Angles(0, 0, side * 0.5),
			HANDLE,
			plastic
		)
	end
	piece(folder, hand, "Handle", Vector3.new(0.5, 0.09, 0.12), top, HANDLE, plastic)
	-- Faixa clara na borda (dá leitura de "cesta de mercado" de longe).
	piece(
		folder,
		hand,
		"Rim",
		Vector3.new(w + 0.02, 0.08, d + 0.02),
		center * CFrame.new(0, h / 2 - 0.04, 0),
		Color3.fromRGB(235, 235, 235),
		plastic
	)
	fill(folder, hand, center * CFrame.new(0, -h / 2 + 0.04, 0), items)
end

-- Sacola de papel com alças, cheia até a boca.
local function buildBag(folder: Folder, hand: BasePart, grip: CFrame, items: string)
	local top = grip
	local w, h, d = 1.1, 1.2, 0.6
	local center = top * CFrame.new(0, -0.35 - h / 2, 0)
	piece(folder, hand, "Bag", Vector3.new(w, h, d), center, KRAFT, Enum.Material.Cardboard)
	for _, side in { -1, 1 } do
		piece(
			folder,
			hand,
			"Strap",
			Vector3.new(0.06, 0.45, 0.06),
			center * CFrame.new(side * 0.2, h / 2 + 0.2, 0) * CFrame.Angles(0, 0, side * 0.45),
			KRAFT,
			Enum.Material.Fabric
		)
	end
	-- Pontas dos produtos aparecendo na boca da sacola.
	fill(folder, hand, center * CFrame.new(0, h / 2 - 0.45, 0), items)
end

-- Sacola da marca com copos para viagem (Build/CupBuild).
local function buildCupBag(folder: Folder, hand: BasePart, grip: CFrame, codes: string)
	local h = CupBuild.BAG[2]
	local center = grip * CFrame.new(0, -0.4 - h / 2, 0)
	for _, p in CupBuild.bag(RBX, codes, center) do
		attachUnit(folder, hand, p)
	end
	for _, side in { -1, 1 } do
		piece(
			folder,
			hand,
			"Strap",
			Vector3.new(0.06, 0.5, 0.06),
			center * CFrame.new(side * 0.2, h / 2 + 0.22, 0) * CFrame.Angles(0, 0, side * 0.45),
			HANDLE,
			Enum.Material.Fabric
		)
	end
end

local function clear(model: Model)
	local st = states[model]
	if st then
		st.folder:Destroy()
		states[model] = nil
	end
end

local function update(model: Model, eye: Vector3)
	local root = model.PrimaryPart
	local basket = model:GetAttribute("Basket")
	local bag = model:GetAttribute("Bag")
	local cups = model:GetAttribute("BagCups")
	local sig = if type(basket) == "string"
		then "B" .. basket
		elseif type(bag) == "string" then `S{bag}|{cups or ""}`
		else nil
	if not root or not sig or (root.Position - eye).Magnitude > NEAR then
		clear(model)
		return
	end
	local st = states[model]
	if st and st.sig == sig then
		return
	end
	clear(model)
	local upper = model:FindFirstChild("LeftUpperArm")
	local lower = model:FindFirstChild("LeftLowerArm")
	local hand = model:FindFirstChild("LeftHand")
	local grip: CFrame
	if
		upper
		and upper:IsA("BasePart")
		and lower
		and lower:IsA("BasePart")
		and hand
		and hand:IsA("BasePart")
	then
		-- Ponto da mão com o braço reto ao lado do corpo (vale para qualquer
		-- altura/largura de boneco), sempre de pé e virado para a frente do corpo.
		local shoulder = root.CFrame:PointToObjectSpace(upper.Position)
		local reach = upper.Size.Y / 2 + lower.Size.Y + hand.Size.Y * 0.6
		grip = root.CFrame * CFrame.new(shoulder.X - 0.1, shoulder.Y - reach, 0.1)
	else
		-- Boneco simples da multidão (C2, braço de uma peça): QA de tela
		-- cb7785a, ninguém aparecia com cesta de perto.
		local arm = model:FindFirstChild("LeftArm")
		if not (arm and arm:IsA("BasePart")) then
			return
		end
		local at = root.CFrame:PointToObjectSpace(arm.Position)
		grip = root.CFrame * CFrame.new(at.X - 0.1, at.Y - arm.Size.Y * 0.45, 0.1)
	end
	local folder = Instance.new("Folder")
	folder.Name = "EmpireBasket"
	states[model] = { sig = sig, folder = folder }
	if type(basket) == "string" then
		buildBasket(folder, root, grip, basket)
	elseif type(cups) == "string" then
		buildCupBag(folder, root, grip, cups)
	else
		buildBag(folder, root, grip, bag :: string)
	end
	folder.Parent = model
end

function BasketController.start()
	while true do
		task.wait(CHECK_EVERY)
		local camera = Workspace.CurrentCamera
		if camera then
			local eye = camera.CFrame.Position
			local seen: { [Model]: boolean } = {}
			for _, root in CollectionService:GetTagged("EmpireWalker") do
				local model = root.Parent
				if model and model:IsA("Model") then
					seen[model] = true
					pcall(update, model, eye)
				end
			end
			for model, st in states do
				if not seen[model] or not model.Parent then
					st.folder:Destroy()
					states[model] = nil
				end
			end
		end
	end
end

return BasketController
