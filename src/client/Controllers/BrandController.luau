--!strict
--[[
	BrandController: desenha as marcas nos pontos de aplicação (peças com a
	etiqueta EmpireBrand, ver Config/BrandKits e Build/CupBuild).

	O servidor só diz "aqui vai a marca X". Cada aparelho resolve qual marca pode
	mostrar neste lugar (Config/Brands) e escreve a imagem do logotipo ou, sem
	imagem enviada, o nome nas cores da marca. Trocar o id da imagem no registro
	troca tudo. As placas somem à distância (MaxDistance), para não pesar.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Brands = require(ReplicatedStorage.Shared.Config.Brands)
local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local RecipeLogic = require(ReplicatedStorage.Shared.Logic.RecipeLogic)
local ClientState = require(script.Parent.Parent.ClientState)

local BrandController = {}

local TAG = "EmpireBrand"
local GUI = "EmpireBrandGui"
local PIXELS = 50 -- pontos por stud
local FONT = Enum.Font.FredokaOne
local MENU_LINES = 7

local studio = RunService:IsStudio()
local env = Environment.resolve(game.PlaceId, studio)
local locale = ""

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function text(
	parent: Instance,
	value: string,
	color: Color3,
	size: UDim2,
	at: UDim2
): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = FONT
	l.Text = value
	l.TextColor3 = color
	l.TextScaled = true
	l.Size = size
	l.Position = at
	l.Parent = parent
	return l
end

local function logo(parent: Instance, brand: Brands.Brand, size: UDim2, at: UDim2)
	if brand.logo ~= 0 then
		local image = Instance.new("ImageLabel")
		image.BackgroundTransparency = 1
		image.Image = `rbxassetid://{brand.logo}`
		-- Nunca estica: a logomarca mantém a proporção original.
		image.ScaleType = Enum.ScaleType.Fit
		image.Size = size
		image.Position = at
		image.Parent = parent
		return
	end
	local holder = Instance.new("Frame")
	holder.BackgroundTransparency = 1
	holder.Size = size
	holder.Position = at
	holder.Parent = parent
	local n = math.max(1, #brand.lines)
	for i, line in brand.lines do
		text(
			holder,
			line.text,
			rgb(line.color),
			UDim2.fromScale(0.9, 0.9 / n),
			UDim2.fromScale(0.05, 0.05 + (i - 1) * 0.9 / n)
		)
	end
end

local function menu(parent: Instance, brand: Brands.Brand)
	local accent, white = rgb(brand.accent), Color3.new(1, 1, 1)
	text(
		parent,
		Strings.get("brand.menu.title", locale),
		accent,
		UDim2.fromScale(0.9, 0.12),
		UDim2.fromScale(0.05, 0.03)
	)
	-- Especiais primeiro (fim da lista), depois os maiores tamanhos.
	local sizes = RecipeLogic.ACAI.sizes
	for i = 1, MENU_LINES do
		local size = sizes[#sizes - i + 1]
		if size then
			local y = 0.17 + (i - 1) * 0.8 / MENU_LINES
			local h = 0.68 / MENU_LINES
			local name = text(
				parent,
				Strings.get(`product.{size.id}`, locale),
				white,
				UDim2.fromScale(0.64, h),
				UDim2.fromScale(0.05, y)
			)
			name.TextXAlignment = Enum.TextXAlignment.Left
			local price = text(
				parent,
				`${size.price}`,
				accent,
				UDim2.fromScale(0.22, h),
				UDim2.fromScale(0.73, y)
			)
			price.TextXAlignment = Enum.TextXAlignment.Right
		end
	end
end

local function face(part: BasePart, brand: Brands.Brand, side: Enum.NormalId)
	local size = part.Size
	local gui = Instance.new("SurfaceGui")
	gui.Name = GUI
	gui.Face = side
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	local scale = PIXELS * math.clamp(4 / math.max(size.X, size.Y), 1, 6)
	gui.CanvasSize = Vector2.new(math.max(40, size.X * scale), math.max(40, size.Y * scale))
	-- Logotipo de copo só perto; letreiro de longe.
	gui.MaxDistance = math.clamp(math.max(size.X, size.Y) * 45, 25, 220)
	gui.LightInfluence = 0.3
	local mark = part:GetAttribute("BrandMark")
	if mark == "menu" then
		gui.LightInfluence = 0
		menu(gui, brand)
	elseif mark == "order" then
		text(
			gui,
			Strings.get("brand.order", locale),
			Color3.new(1, 1, 1),
			UDim2.fromScale(0.9, 0.7),
			UDim2.fromScale(0.05, 0.15)
		)
	else
		logo(gui, brand, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0))
	end
	gui.Parent = part
end

local function draw(instance: Instance)
	if not instance:IsA("BasePart") then
		return
	end
	for _, child in instance:GetChildren() do
		if child.Name == GUI then
			child:Destroy()
		end
	end
	local id = instance:GetAttribute("Brand")
	local brand = if type(id) == "string" then Brands.look(id, env, studio) else nil
	if not brand then
		return
	end
	if instance:GetAttribute("BrandBoth") then
		face(instance, brand, Enum.NormalId.Back)
		face(instance, brand, Enum.NormalId.Front)
	elseif instance:GetAttribute("BrandFace") == "Front" then
		face(instance, brand, Enum.NormalId.Front)
	else
		-- Frente dos itens é +Z, a face Back da peça.
		face(instance, brand, Enum.NormalId.Back)
	end
end

function BrandController.init()
	Strings.useBrands(Brands.enabled(env, studio))
	locale = ClientState.locale()
end

function BrandController.start()
	CollectionService:GetInstanceAddedSignal(TAG):Connect(function(instance)
		task.defer(draw, instance)
	end)
	for _, instance in CollectionService:GetTagged(TAG) do
		draw(instance)
	end
	ClientState.subscribe(function(state)
		if state.locale ~= locale then
			locale = state.locale
			for _, instance in CollectionService:GetTagged(TAG) do
				draw(instance)
			end
		end
	end)
end

return BrandController
