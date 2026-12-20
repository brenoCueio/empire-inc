--!strict
--[[
	BuildController: modo Construir.

	- Câmera livre sobre o território (BuildCamera).
	- Catálogo por categoria (Estrutura, Móveis, Decoração) com preço.
	- Pré-visualização (fantasma) presa à grade: verde = pode, vermelho = não.
	- Ferramentas: Colocar, Vender (X), Pintar (C); Girar (R); Andar (PgUp/PgDn).
	- Cor e material escolhidos valem para o próximo item e para Pintar.
	- Pisos: segure o clique e arraste para colocar vários.
	- Celular: toque posiciona, botão Colocar confirma.

	O cliente só mostra e pede; o servidor (BuildService) decide e cobra.
]]

local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Build = require(ReplicatedStorage.Shared.Config.Build)
local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local BuildLogic = require(ReplicatedStorage.Shared.Logic.BuildLogic)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local ItemModel = require(ReplicatedStorage.Shared.Build.ItemModel)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Territory = require(script.Parent.Parent.Territory)
local BuildCamera = require(script.Parent.Parent.UI.BuildCamera)
local Theme = require(script.Parent.Parent.UI.Theme)

local BuildController = {}

local RBX =
	{ Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Enum = Enum }
local GREEN = Color3.fromRGB(76, 220, 120)
local RED = Color3.fromRGB(240, 80, 80)
local GOLD = Color3.fromRGB(255, 196, 61)

type Tool = "place" | "sell" | "paint"

local gui: ScreenGui
local bar: Frame
local itemsFrame: ScrollingFrame
local defaultButton: TextButton? = nil
local hintLabel: TextLabel
local countLabel: TextLabel
local floorLabel: TextLabel
local placeButton: TextButton
local toolButtons: { [string]: TextButton } = {}
local tabButtons: { [string]: TextButton } = {}
local swatches: { [number]: TextButton } = {}
local materialButton: TextButton

local category: Catalog.Category = "structure"
local selected: string? = nil
local rotation = 0
local floor = 0
local tool: Tool = "place"
local styleColor: number? = nil
local styleMaterial: number? = nil

local ghost: Model? = nil
local ghostHighlight: Highlight? = nil
local ghostCell: { x: number, z: number }? = nil
local ghostValid = false
local lastSignature = ""
local hoverHighlight: Highlight? = nil
local hovered: Model? = nil
local levelPlane: Part? = nil
local pointer: Vector2? = nil -- posição na tela (coordenadas de GUI)
local dragging = false
local lastPlaced = 0
local connections: { RBXScriptConnection } = {}
local isTouch = false

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(n: number): string
	return Format.money(n, ClientState.locale())
end

local function floorY(): number
	return Territory.SURFACE_Y + floor * Estate.FLOOR_HEIGHT
end

-- ------------------------------------------------------------------ fantasma

local function clearGhost()
	if ghost then
		ghost:Destroy()
	end
	ghost, ghostHighlight, ghostCell = nil, nil, nil
	lastSignature = ""
end

local function makeGhost()
	clearGhost()
	local item = selected and Catalog.get(selected)
	if not item or tool ~= "place" then
		return
	end
	local model = ItemModel.build(RBX, item, Estate.CELL, CFrame.new(0, -500, 0), {
		color = styleColor and Build.PALETTE[styleColor],
		material = styleMaterial and Build.MATERIALS[styleMaterial],
		floors = 1,
		floorHeight = Estate.FLOOR_HEIGHT,
	})
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Transparency = if p.Name == "Root" then 1 else math.max(p.Transparency, 0.35)
		elseif p:IsA("Light") then
			p.Enabled = false
		end
	end
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.65
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = model
	model.Parent = Workspace.CurrentCamera
	ghost, ghostHighlight = model, highlight
end

local function screenRay(position: Vector2): Ray
	return Workspace.CurrentCamera:ScreenPointToRay(position.X, position.Y)
end

-- Ponto onde o raio cruza o plano do andar atual.
local function planeHit(position: Vector2): Vector3?
	local ray = screenRay(position)
	local y = floorY()
	if math.abs(ray.Direction.Y) < 1e-4 then
		return nil
	end
	local k = (y - ray.Origin.Y) / ray.Direction.Y
	if k <= 0 then
		return nil
	end
	return ray.Origin + ray.Direction * k
end

local function updateGhost()
	local item = selected and Catalog.get(selected)
	if not ghost or not item or not pointer then
		if ghost then
			ghost:PivotTo(CFrame.new(0, -500, 0))
		end
		return
	end
	local hit = planeHit(pointer)
	if not hit then
		return
	end
	local lx, lz = Territory.toLocal(hit)
	local x, z = BuildLogic.cellAt(item, lx, lz, rotation, Estate.CELL, Estate.gridCells())
	ghostCell = { x = x, z = z }
	local cf = Territory.itemCFrame(item, x, z, floor, rotation)
	if cf then
		ghost:PivotTo(cf)
	end
	local state = ClientState.get()
	-- Revalida só quando algo mudou (posição, giro, andar, saldo ou itens):
	-- o layout pode ter 1.500 itens e isto roda a cada quadro.
	local items = Territory.items()
	local signature =
		`{item.id}|{x}|{z}|{floor}|{rotation}|{state and state.personalCash or 0}|{items and #items:GetChildren() or 0}`
	if signature == lastSignature then
		return
	end
	lastSignature = signature
	local ctx = Territory.ctx()
	local ok = false
	if ctx and state then
		ok = BuildLogic.validatePlace(
			Territory.layout(),
			ctx,
			item.id,
			x,
			z,
			floor,
			rotation,
			state.personalCash
		)
	end
	ghostValid = ok
	if ghostHighlight then
		ghostHighlight.FillColor = if ok then GREEN else RED
		ghostHighlight.OutlineColor = if ok then GREEN else RED
	end
	placeButton.Visible = isTouch and ok
end

local function placeNow()
	local item = selected and Catalog.get(selected)
	if not item or not ghostCell or not ghostValid then
		return
	end
	local now = os.clock()
	if now - lastPlaced < 0.12 then
		return
	end
	lastPlaced = now
	Net.fire(
		"PlaceItem",
		item.id,
		ghostCell.x,
		ghostCell.z,
		floor,
		rotation,
		styleColor,
		styleMaterial
	)
	ghostValid = false -- evita duplo clique na mesma célula antes da resposta
end

-- ------------------------------------------------------------------ vender / pintar

local function itemUnder(position: Vector2): Model?
	local items = Territory.items()
	if not items then
		return nil
	end
	local ray = screenRay(position)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { items }
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
	local inst: Instance? = result and result.Instance
	while inst and inst.Parent ~= items do
		inst = inst.Parent
	end
	return inst :: Model?
end

local function setHovered(model: Model?)
	if hovered == model then
		return
	end
	hovered = model
	if hoverHighlight then
		hoverHighlight:Destroy()
		hoverHighlight = nil
	end
	if model then
		local h = Instance.new("Highlight")
		h.FillTransparency = 0.6
		h.FillColor = if tool == "sell" then RED else GOLD
		h.OutlineColor = h.FillColor
		h.Parent = model
		hoverHighlight = h
	end
end

local function actOnHovered()
	local model = hovered
	local pid = model and model:GetAttribute("Pid")
	if type(pid) ~= "string" then
		return
	end
	if tool == "sell" then
		Net.fire("RemoveItem", pid)
	elseif tool == "paint" then
		Net.fire("PaintItem", pid, styleColor, styleMaterial)
	end
end

-- ------------------------------------------------------------------ interface

-- Miniatura 3D do item (ViewportFrame com o mesmo modelo do jogo).
local function thumbnail(parent: Instance, item: any)
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Thumb"
	viewport.Size = UDim2.new(1, -8, 0, 62)
	viewport.Position = UDim2.fromOffset(4, 4)
	viewport.BackgroundColor3 = Theme.colors.background
	viewport.BackgroundTransparency = 0.3
	viewport.Ambient = Color3.fromRGB(170, 170, 180)
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.LightDirection = Vector3.new(-1, -2, -1)
	Theme.corner(viewport, 8)
	viewport.Parent = parent
	local model = ItemModel.build(RBX, item, Estate.CELL, CFrame.new(), {
		floors = 2,
		floorHeight = Estate.FLOOR_HEIGHT,
	})
	for _, d in model:GetDescendants() do
		if d:IsA("Light") then
			d:Destroy()
		end
	end
	model.Parent = viewport
	local box, size = model:GetBoundingBox()
	local radius = math.max(size.X, size.Y, size.Z) * 0.5
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	local dir = Vector3.new(1, 0.8, 1).Unit
	local dist = radius / math.tan(math.rad(20)) + radius * 0.4
	camera.CFrame = CFrame.lookAt(box.Position + dir * dist, box.Position)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
end

local cardsCategory: string? = nil
local cards: { [string]: TextButton } = {}

local function refreshItems()
	local state = ClientState.get()
	local cash = state and state.personalCash or 0
	if cardsCategory ~= category then
		-- Monta os cartões só quando a aba muda (miniaturas 3D custam caro).
		for _, child in itemsFrame:GetChildren() do
			if child:IsA("GuiButton") then
				child:Destroy()
			end
		end
		table.clear(cards)
		cardsCategory = category
		for index, item in Catalog.byCategory(category) do
			local card = Theme.button(itemsFrame, item.id, Theme.colors.panel)
			card.LayoutOrder = index
			card.Size = UDim2.fromOffset(112, 112)
			card.Text = ""
			thumbnail(card, item)
			local name = Theme.label(card, "Name", 12, Theme.fonts.bold)
			name.Position = UDim2.fromOffset(4, 68)
			name.Size = UDim2.new(1, -8, 0, 26)
			name.TextXAlignment = Enum.TextXAlignment.Center
			name.TextScaled = true
			name.Text = t("item." .. item.id)
			local price = Theme.label(card, "Price", 13, Theme.fonts.title, Theme.colors.gold)
			price.Position = UDim2.fromOffset(4, 94)
			price.Size = UDim2.new(1, -8, 0, 16)
			price.TextXAlignment = Enum.TextXAlignment.Center
			price.Text = money(item.price)
			local stroke = Instance.new("UIStroke")
			stroke.Color = Theme.colors.gold
			stroke.Thickness = 2
			stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
			stroke.Parent = card
			card.Activated:Connect(function()
				selected = item.id
				tool = "place"
				rotation = 0
				makeGhost()
				BuildController.refresh()
			end)
			cards[item.id] = card
		end
	end
	for id, card in cards do
		local item = Catalog.get(id)
		local on = selected == id
		card.BackgroundColor3 = if on then Theme.colors.panelLight else Theme.colors.panel
		local stroke = card:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = if on then 0 else 1
		end
		local price = card:FindFirstChild("Price") :: TextLabel?
		if price and item then
			price.TextColor3 = if cash >= item.price
				then Theme.colors.gold
				else Theme.colors.negative
		end
		local name = card:FindFirstChild("Name") :: TextLabel?
		if name then
			name.Text = t("item." .. id)
		end
	end
end

local function refreshTools()
	for name, button in toolButtons do
		local on = (name == tool)
		button.BackgroundColor3 = if on then Theme.colors.action else Theme.colors.panelLight
	end
	for name, button in tabButtons do
		button.BackgroundColor3 = if name == category
			then Theme.colors.gold
			else Theme.colors.panelLight
		button.TextColor3 = if name == category then Theme.colors.background else Theme.colors.text
	end
	for index, swatch in swatches do
		local strokeOn = (index == (styleColor or 0))
		local stroke = swatch:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = if strokeOn then 0 else 0.8
			stroke.Thickness = if strokeOn then 3 else 1
		end
	end
	if defaultButton then
		defaultButton.Text = t("build.default")
		defaultButton.BackgroundColor3 = if styleColor == nil
			then Theme.colors.gold
			else Theme.colors.panelLight
		defaultButton.TextColor3 = if styleColor == nil
			then Theme.colors.background
			else Theme.colors.text
	end
	local matName = styleMaterial and Build.MATERIALS[styleMaterial]
	materialButton.Text =
		`{t("build.material")}: {if matName then t("material." .. matName) else t("build.default")}`
end

function BuildController.refresh()
	if not bar then
		return
	end
	local state = ClientState.get()
	local e = state and state.estate
	floorLabel.Text = t("build.floor", { n = floor + 1 })
	countLabel.Text = if e then t("build.items", { count = e.itemCount, max = e.maxItems }) else ""
	hintLabel.Text = if tool == "sell"
		then t("build.sellMode")
		elseif tool == "paint" then t("build.paintMode")
		elseif isTouch then t("build.hintTouch")
		else t("build.hintPC")
	toolButtons.place.Text = t("build.place")
	toolButtons.sell.Text = t("build.sell")
	toolButtons.paint.Text = t("build.paint")
	toolButtons.rotate.Text = `{t("build.rotate")} (R)`
	toolButtons.exit.Text = t("build.exit")
	for _, cat in Catalog.CATEGORIES do
		tabButtons[cat].Text = t("build.cat." .. cat)
	end
	refreshTools()
	refreshItems()
end

local function setTool(newTool: Tool)
	tool = newTool
	setHovered(nil)
	if tool == "place" then
		makeGhost()
	else
		clearGhost()
	end
	BuildController.refresh()
end

local function setFloor(newFloor: number)
	local state = ClientState.get()
	local top = state and state.estate and state.estate.topFloor or 0
	floor = math.clamp(newFloor, 0, top)
	BuildCamera.setFocusHeight(floorY())
	if levelPlane then
		levelPlane.Position =
			Vector3.new(levelPlane.Position.X, floorY() - 0.15, levelPlane.Position.Z)
		levelPlane.Transparency = if floor > 0 then 0.85 else 1
	end
	BuildController.refresh()
end

local function rotate()
	rotation = (rotation + 1) % 4
	updateGhost()
end

local function buildGui(parent: Instance)
	gui = Instance.new("ScreenGui")
	gui.Name = "EmpireBuild"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent

	bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.AnchorPoint = Vector2.new(0.5, 1)
	bar.Position = UDim2.new(0.5, 0, 1, -8)
	bar.Size = UDim2.new(1, -16, 0, 214)
	bar.BackgroundColor3 = Theme.colors.background
	bar.BackgroundTransparency = 0.08
	Theme.corner(bar, 14)
	Theme.stroke(bar)
	Theme.padding(bar, 8)
	bar.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(980, 214)
	limit.Parent = bar

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = bar

	-- Linha 1: categorias + andar + ferramentas
	local row1 = Instance.new("Frame")
	row1.BackgroundTransparency = 1
	row1.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	row1.LayoutOrder = 1
	row1.Parent = bar
	local l1 = Instance.new("UIListLayout")
	l1.FillDirection = Enum.FillDirection.Horizontal
	l1.Padding = UDim.new(0, 6)
	l1.SortOrder = Enum.SortOrder.LayoutOrder
	l1.Parent = row1
	for index, cat in Catalog.CATEGORIES do
		local b = Theme.button(row1, cat, Theme.colors.panelLight)
		b.LayoutOrder = index
		b.Size = UDim2.fromOffset(104, Theme.TOUCH_MIN)
		b.Activated:Connect(function()
			category = cat
			BuildController.refresh()
		end)
		tabButtons[cat] = b
	end
	local down = Theme.button(row1, "FloorDown", Theme.colors.panelLight)
	down.LayoutOrder = 10
	down.Size = UDim2.fromOffset(Theme.TOUCH_MIN, Theme.TOUCH_MIN)
	down.Text = "▼"
	down.Activated:Connect(function()
		setFloor(floor - 1)
	end)
	floorLabel = Theme.label(row1, "Floor", 15, Theme.fonts.bold, Theme.colors.gold)
	floorLabel.LayoutOrder = 11
	floorLabel.Size = UDim2.fromOffset(72, Theme.TOUCH_MIN)
	floorLabel.TextXAlignment = Enum.TextXAlignment.Center
	local up = Theme.button(row1, "FloorUp", Theme.colors.panelLight)
	up.LayoutOrder = 12
	up.Size = UDim2.fromOffset(Theme.TOUCH_MIN, Theme.TOUCH_MIN)
	up.Text = "▲"
	up.Activated:Connect(function()
		setFloor(floor + 1)
	end)
	for index, name in { "place", "rotate", "sell", "paint", "exit" } do
		local b = Theme.button(row1, name, Theme.colors.panelLight)
		b.LayoutOrder = 20 + index
		b.Size = UDim2.fromOffset(if name == "exit" then 70 else 84, Theme.TOUCH_MIN)
		toolButtons[name] = b
	end
	toolButtons.place.Activated:Connect(function()
		setTool("place")
	end)
	toolButtons.sell.Activated:Connect(function()
		setTool(if tool == "sell" then "place" else "sell")
	end)
	toolButtons.paint.Activated:Connect(function()
		setTool(if tool == "paint" then "place" else "paint")
	end)
	toolButtons.rotate.Activated:Connect(rotate)
	toolButtons.exit.BackgroundColor3 = Theme.colors.negative
	toolButtons.exit.Activated:Connect(function()
		Mode.set("play")
	end)

	-- Linha 2: cores e material
	local row2 = Instance.new("Frame")
	row2.BackgroundTransparency = 1
	row2.Size = UDim2.new(1, 0, 0, 30)
	row2.LayoutOrder = 2
	row2.Parent = bar
	local l2 = Instance.new("UIListLayout")
	l2.FillDirection = Enum.FillDirection.Horizontal
	l2.Padding = UDim.new(0, 4)
	l2.SortOrder = Enum.SortOrder.LayoutOrder
	l2.VerticalAlignment = Enum.VerticalAlignment.Center
	l2.Parent = row2
	local default = Theme.button(row2, "Default", Theme.colors.panelLight)
	default.Size = UDim2.fromOffset(64, 28)
	default.TextSize = 12
	default.LayoutOrder = 0
	default.Text = ""
	defaultButton = default
	default.Activated:Connect(function()
		styleColor = nil
		makeGhost()
		refreshTools()
	end)
	for index, rgb in Build.PALETTE do
		local s = Instance.new("TextButton")
		s.Name = `Color{index}`
		s.LayoutOrder = index
		s.Text = ""
		s.Size = UDim2.fromOffset(28, 28)
		s.BackgroundColor3 = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		Theme.corner(s, 14)
		Theme.stroke(s, Theme.colors.gold, 1)
		s.Parent = row2
		s.Activated:Connect(function()
			styleColor = index
			makeGhost()
			refreshTools()
		end)
		swatches[index] = s
	end
	materialButton = Theme.button(row2, "Material", Theme.colors.panelLight)
	materialButton.LayoutOrder = 100
	materialButton.Size = UDim2.fromOffset(180, 28)
	materialButton.TextSize = 13
	materialButton.Activated:Connect(function()
		local n = (styleMaterial or 0) + 1
		styleMaterial = if n > #Build.MATERIALS then nil else n
		makeGhost()
		refreshTools()
	end)

	-- Linha 3: itens da categoria
	itemsFrame = Instance.new("ScrollingFrame")
	itemsFrame.Name = "Items"
	itemsFrame.LayoutOrder = 3
	itemsFrame.Size = UDim2.new(1, 0, 0, 124)
	itemsFrame.BackgroundTransparency = 1
	itemsFrame.ScrollBarThickness = 6
	itemsFrame.ScrollingDirection = Enum.ScrollingDirection.X
	itemsFrame.AutomaticCanvasSize = Enum.AutomaticSize.X
	itemsFrame.CanvasSize = UDim2.new()
	itemsFrame.Parent = bar
	local l3 = Instance.new("UIListLayout")
	l3.FillDirection = Enum.FillDirection.Horizontal
	l3.Padding = UDim.new(0, 6)
	l3.SortOrder = Enum.SortOrder.LayoutOrder
	l3.Parent = itemsFrame

	-- Linha 4: dica e contagem
	local row4 = Instance.new("Frame")
	row4.BackgroundTransparency = 1
	row4.Size = UDim2.new(1, 0, 0, 20)
	row4.LayoutOrder = 4
	row4.Parent = bar
	hintLabel = Theme.label(row4, "Hint", 12, Theme.fonts.body, Theme.colors.textMuted)
	hintLabel.Size = UDim2.fromScale(0.8, 1)
	countLabel = Theme.label(row4, "Count", 12, Theme.fonts.bold, Theme.colors.textMuted)
	countLabel.Position = UDim2.fromScale(0.8, 0)
	countLabel.Size = UDim2.fromScale(0.2, 1)
	countLabel.TextXAlignment = Enum.TextXAlignment.Right

	-- Botão grande de confirmar (celular)
	placeButton = Theme.button(gui, "PlaceNow", Theme.colors.action)
	placeButton.AnchorPoint = Vector2.new(1, 1)
	placeButton.Position = UDim2.new(1, -16, 1, -236)
	placeButton.Size = UDim2.fromOffset(140, 56)
	placeButton.TextSize = 20
	placeButton.Visible = false
	placeButton.Activated:Connect(function()
		placeNow()
		placeButton.Text = t("build.place")
	end)
end

-- ------------------------------------------------------------------ entrar / sair

local function enter()
	local spec = Territory.spec()
	if not spec then
		Mode.set("play")
		return
	end
	isTouch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	gui.Enabled = true
	placeButton.Text = t("build.place")
	local half = City.TERRITORY / 2
	BuildCamera.enter(Vector3.new(spec.x, floorY(), spec.z), {
		minX = spec.x - half,
		maxX = spec.x + half,
		minZ = spec.z - half,
		maxZ = spec.z + half,
	}, 140)
	local plane = Instance.new("Part")
	plane.Name = "EmpireLevelPlane"
	plane.Anchored = true
	plane.CanCollide = false
	plane.CanQuery = false
	plane.CanTouch = false
	plane.CastShadow = false
	plane.Material = Enum.Material.ForceField
	plane.Color = GOLD
	plane.Size = Vector3.new(City.TERRITORY, 0.2, City.TERRITORY)
	plane.Position = Vector3.new(spec.x, floorY() - 0.15, spec.z)
	plane.Transparency = if floor > 0 then 0.85 else 1
	plane.Parent = Workspace.CurrentCamera
	levelPlane = plane
	setTool("place")

	table.insert(
		connections,
		RunService.RenderStepped:Connect(function()
			if not isTouch then
				pointer = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
			end
			if tool == "place" then
				local before = ghostCell
				updateGhost()
				if
					dragging
					and ghostCell
					and before
					and (before.x ~= ghostCell.x or before.z ~= ghostCell.z)
				then
					local item = selected and Catalog.get(selected)
					if item and item.layer == "floor" then
						placeNow()
					end
				end
			elseif pointer then
				setHovered(itemUnder(pointer))
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if processed then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				if tool == "place" then
					dragging = true
					placeNow()
				else
					actOnHovered()
				end
			elseif input.UserInputType == Enum.UserInputType.Touch then
				pointer = Vector2.new(input.Position.X, input.Position.Y)
				if tool ~= "place" then
					setHovered(itemUnder(pointer))
					actOnHovered()
				end
			elseif input.KeyCode == Enum.KeyCode.R then
				rotate()
			elseif input.KeyCode == Enum.KeyCode.X then
				setTool(if tool == "sell" then "place" else "sell")
			elseif input.KeyCode == Enum.KeyCode.C then
				setTool(if tool == "paint" then "place" else "paint")
			elseif input.KeyCode == Enum.KeyCode.PageUp then
				setFloor(floor + 1)
			elseif input.KeyCode == Enum.KeyCode.PageDown then
				setFloor(floor - 1)
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
			end
		end)
	)
	BuildController.refresh()
end

local function exit()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	clearGhost()
	setHovered(nil)
	if levelPlane then
		levelPlane:Destroy()
		levelPlane = nil
	end
	dragging = false
	pointer = nil
	if gui then
		gui.Enabled = false
	end
	if Mode.get() ~= "expand" then
		BuildCamera.exit()
	end
end

function BuildController.init()
	local player = game:GetService("Players").LocalPlayer
	buildGui(player:WaitForChild("PlayerGui"))
end

function BuildController.start()
	Mode.subscribe(function(mode, previous)
		if mode == "build" then
			enter()
		elseif previous == "build" then
			exit()
		end
	end)
	ClientState.subscribe(function()
		if Mode.get() == "build" then
			BuildController.refresh()
		end
	end)
end

return BuildController
