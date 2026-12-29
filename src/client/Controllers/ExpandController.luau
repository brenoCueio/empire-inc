--!strict
--[[
	ExpandController: modo "Expandir território".

	- Câmera livre vista de cima (mesma do modo Construir).
	- Cada parcela ganha uma camada colorida com o estado:
	    dourado = sua • verde = à venda agora • cinza = bloqueada (compre uma
	    vizinha antes) • roxo = premium (Game Pass, sem sorteio).
	- Tocar numa parcela verde abre a confirmação com o preço; o servidor
	  valida tudo de novo (posse, vizinhança, saldo).
	- Painel lateral: andares liberados, botão do próximo andar e os
	  Game Passes de expansão com descrição completa.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Passes = require(ReplicatedStorage.Shared.Config.Passes)
local Premium = require(ReplicatedStorage.Shared.Config.Premium)
local EstateLogic = require(ReplicatedStorage.Shared.Logic.EstateLogic)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Territory = require(script.Parent.Parent.Territory)
local BuildCamera = require(script.Parent.Parent.UI.BuildCamera)
local Theme = require(script.Parent.Parent.UI.Theme)

local ExpandController = {}

local player = Players.LocalPlayer

local STATE_COLORS: { [string]: Color3 } = {
	owned = Color3.fromRGB(255, 196, 61),
	available = Color3.fromRGB(76, 201, 122),
	blocked = Color3.fromRGB(120, 126, 140),
	maxed = Color3.fromRGB(120, 126, 140),
	premium = Color3.fromRGB(160, 96, 240),
}
local PASS_ORDER = { "expansionI", "expansionII", "skyscraper" }

local gui: ScreenGui
local panel: Frame
local titleLabel: TextLabel
local hintLabel: TextLabel
local floorsLabel: TextLabel
local floorButton: TextButton
local floorNote: TextLabel
local passesTitle: TextLabel
local passCards: { [string]: { frame: Frame, name: TextLabel, desc: TextLabel, buy: TextButton } } =
	{}
local exitButton: TextButton
local confirm: Frame
local confirmText: TextLabel
local confirmBuy: TextButton
local confirmCancel: TextButton

local overlay: Folder? = nil
local tiles: { [string]: { part: Part, label: TextLabel } } = {}
local selected: { px: number, pz: number }? = nil
local connections: { RBXScriptConnection } = {}

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(n: number): string
	return Format.money(n, ClientState.locale())
end

local function passFor(px: number, pz: number): string?
	local key = EstateLogic.key(px, pz)
	for passKey, list in Estate.PREMIUM_PARCEL_PASSES do
		if table.find(list, key) then
			return passKey
		end
	end
	return nil
end

local function ownsPass(key: string): boolean
	local state = ClientState.get()
	local e = state and state.estate
	return e ~= nil and table.find(e.passes or {}, key) ~= nil
end

-- ------------------------------------------------------------------ interface

local function buildGui(parent: Instance)
	gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "EmpireExpand"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.DisplayOrder = 4
	gui.Parent = parent

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(1, 0)
	panel.Position = UDim2.new(1, -12, 0, 12)
	panel.Size = UDim2.new(0.34, 0, 1, -24)
	panel.BackgroundColor3 = Theme.colors.background
	panel.BackgroundTransparency = 0.05
	Theme.corner(panel, 14)
	Theme.stroke(panel)
	panel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(240, 0)
	limit.MaxSize = Vector2.new(340, math.huge)
	limit.Parent = panel

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Scroll"
	-- Deixa espaço embaixo para o botão Sair, que fica sempre visível.
	scroll.Size = UDim2.new(1, 0, 1, -(Theme.TOUCH_MIN + 16))
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = panel
	Theme.padding(scroll, 12)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = scroll

	titleLabel = Theme.label(scroll, "Title", 20, Theme.fonts.title, Theme.colors.gold)
	titleLabel.LayoutOrder = 1
	titleLabel.Size = UDim2.new(1, 0, 0, 26)

	hintLabel = Theme.label(scroll, "Hint", 14, Theme.fonts.body, Theme.colors.textMuted)
	hintLabel.LayoutOrder = 2
	hintLabel.Size = UDim2.fromScale(1, 0)
	hintLabel.AutomaticSize = Enum.AutomaticSize.Y

	-- Legenda de cores.
	local legend = Instance.new("Frame")
	legend.Name = "Legend"
	legend.LayoutOrder = 3
	legend.BackgroundTransparency = 1
	legend.Size = UDim2.fromScale(1, 0)
	legend.AutomaticSize = Enum.AutomaticSize.Y
	legend.Parent = scroll
	local legendGrid = Instance.new("UIGridLayout")
	legendGrid.CellSize = UDim2.new(0.5, -4, 0, 20)
	legendGrid.CellPadding = UDim2.fromOffset(8, 4)
	legendGrid.SortOrder = Enum.SortOrder.LayoutOrder
	legendGrid.Parent = legend
	for index, state in { "owned", "available", "blocked", "premium" } do
		local row = Instance.new("Frame")
		row.Name = state
		row.LayoutOrder = index
		row.BackgroundTransparency = 1
		row.Parent = legend
		local dot = Instance.new("Frame")
		dot.Size = UDim2.fromOffset(14, 14)
		dot.Position = UDim2.fromOffset(0, 3)
		dot.BackgroundColor3 = STATE_COLORS[state]
		Theme.corner(dot, 7)
		dot.Parent = row
		local label = Theme.label(row, "Label", 13, Theme.fonts.body, Theme.colors.text)
		label.Position = UDim2.fromOffset(20, 0)
		label.Size = UDim2.new(1, -20, 1, 0)
		label.TextScaled = true
	end

	floorsLabel = Theme.label(scroll, "Floors", 16, Theme.fonts.bold)
	floorsLabel.LayoutOrder = 4
	floorsLabel.Size = UDim2.new(1, 0, 0, 22)

	floorButton = Theme.button(scroll, "BuyFloor", Theme.colors.action)
	floorButton.LayoutOrder = 5
	floorButton.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	floorButton.TextScaled = true
	floorButton.Activated:Connect(function()
		Net.fire("BuyFloor")
	end)

	floorNote = Theme.label(scroll, "FloorNote", 13, Theme.fonts.body, Theme.colors.textMuted)
	floorNote.LayoutOrder = 6
	floorNote.Size = UDim2.fromScale(1, 0)
	floorNote.AutomaticSize = Enum.AutomaticSize.Y

	passesTitle = Theme.label(scroll, "PassesTitle", 16, Theme.fonts.bold, Theme.colors.gold)
	passesTitle.LayoutOrder = 7
	passesTitle.Size = UDim2.new(1, 0, 0, 22)

	for index, key in PASS_ORDER do
		local frame = Instance.new("Frame")
		frame.Name = key
		frame.LayoutOrder = 7 + index
		frame.BackgroundColor3 = Theme.colors.panel
		frame.Size = UDim2.fromScale(1, 0)
		frame.AutomaticSize = Enum.AutomaticSize.Y
		Theme.corner(frame, 10)
		Theme.padding(frame, 10)
		frame.Parent = scroll
		local fl = Instance.new("UIListLayout")
		fl.SortOrder = Enum.SortOrder.LayoutOrder
		fl.Padding = UDim.new(0, 4)
		fl.Parent = frame
		local name = Theme.label(
			frame,
			"Name",
			15,
			Theme.fonts.bold,
			STATE_COLORS.premium:Lerp(Color3.new(1, 1, 1), 0.35)
		)
		name.LayoutOrder = 1
		name.Size = UDim2.new(1, 0, 0, 20)
		local desc = Theme.label(frame, "Desc", 13, Theme.fonts.body, Theme.colors.textMuted)
		desc.LayoutOrder = 2
		desc.Size = UDim2.fromScale(1, 0)
		desc.AutomaticSize = Enum.AutomaticSize.Y
		local buy = Theme.button(frame, "Buy", Color3.fromRGB(112, 64, 190))
		buy.LayoutOrder = 3
		buy.Size = UDim2.new(1, 0, 0, 38)
		buy.Activated:Connect(function()
			local pass = Passes[key]
			if Premium.REAL_PURCHASES and pass and pass.id ~= 0 and not ownsPass(key) then
				MarketplaceService:PromptGamePassPurchase(player, pass.id)
			end
		end)
		passCards[key] = { frame = frame, name = name, desc = desc, buy = buy }
	end

	exitButton = Theme.button(panel, "Exit", Theme.colors.panelLight)
	exitButton.AnchorPoint = Vector2.new(0.5, 1)
	exitButton.Position = UDim2.new(0.5, 0, 1, -8)
	exitButton.Size = UDim2.new(1, -24, 0, Theme.TOUCH_MIN)
	exitButton.Activated:Connect(function()
		Mode.set("play")
	end)

	-- Confirmação de compra (centro da tela, embaixo).
	confirm = Instance.new("Frame")
	confirm.Name = "Confirm"
	confirm.AnchorPoint = Vector2.new(0.5, 1)
	confirm.Position = UDim2.new(0.5, 0, 1, -16)
	confirm.Size = UDim2.fromOffset(340, 0)
	confirm.AutomaticSize = Enum.AutomaticSize.Y
	confirm.BackgroundColor3 = Theme.colors.background
	confirm.Visible = false
	Theme.corner(confirm, 14)
	Theme.stroke(confirm)
	Theme.padding(confirm, 12)
	confirm.Parent = gui
	local cl = Instance.new("UIListLayout")
	cl.SortOrder = Enum.SortOrder.LayoutOrder
	cl.Padding = UDim.new(0, 8)
	cl.Parent = confirm
	confirmText = Theme.label(confirm, "Text", 16, Theme.fonts.bold)
	confirmText.LayoutOrder = 1
	confirmText.Size = UDim2.fromScale(1, 0)
	confirmText.AutomaticSize = Enum.AutomaticSize.Y
	confirmText.TextXAlignment = Enum.TextXAlignment.Center
	local row = Instance.new("Frame")
	row.LayoutOrder = 2
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	row.Parent = confirm
	local rl = Instance.new("UIListLayout")
	rl.FillDirection = Enum.FillDirection.Horizontal
	rl.Padding = UDim.new(0, 8)
	rl.Parent = row
	confirmBuy = Theme.button(row, "Buy", Theme.colors.action)
	confirmBuy.Size = UDim2.new(0.6, -4, 1, 0)
	confirmCancel = Theme.button(row, "Cancel", Theme.colors.panelLight)
	confirmCancel.Size = UDim2.new(0.4, -4, 1, 0)
	confirmBuy.Activated:Connect(function()
		local s = selected
		if s then
			Net.fire("BuyParcel", s.px, s.pz)
		end
		selected = nil
		confirm.Visible = false
	end)
	confirmCancel.Activated:Connect(function()
		selected = nil
		confirm.Visible = false
	end)
end

-- ------------------------------------------------------------------ camada das parcelas

local function clearOverlay()
	if overlay then
		overlay:Destroy()
	end
	overlay = nil
	table.clear(tiles)
end

local function makeOverlay()
	clearOverlay()
	local spec = Territory.spec()
	if not spec then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = "EmpireParcelOverlay"
	local size = Estate.PARCEL_CELLS * Estate.CELL
	for px = 0, Estate.PARCELS - 1 do
		for pz = 0, Estate.PARCELS - 1 do
			local x, z = City.parcelCenter(spec, px, pz, Estate)
			local p = Instance.new("Part")
			p.Name = `P{px}_{pz}`
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = true
			p.CastShadow = false
			p.Material = Enum.Material.SmoothPlastic
			p.Size = Vector3.new(size - 3, 0.4, size - 3)
			-- Girada como o território e mais 180°: o texto deitado no chão fica
			-- de pé para quem olha da rua (sem rótulos flutuando uns sobre os outros).
			p.CFrame = CFrame.new(x, Territory.SURFACE_Y + 0.6, z)
				* CFrame.Angles(0, City.yaw(spec) + math.pi, 0)
			p:SetAttribute("Px", px)
			p:SetAttribute("Pz", pz)
			p.Parent = folder
			local surface = Instance.new("SurfaceGui")
			surface.Face = Enum.NormalId.Top
			surface.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
			surface.PixelsPerStud = 4
			surface.LightInfluence = 0
			surface.Parent = p
			local label = Instance.new("TextLabel")
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = UDim2.fromScale(0.5, 0.5)
			label.Size = UDim2.fromScale(0.84, 0.34)
			label.BackgroundColor3 = Theme.colors.background
			label.BackgroundTransparency = 0.2
			label.Font = Theme.fonts.title
			label.TextScaled = true
			label.TextColor3 = Theme.colors.text
			label.Parent = surface
			Theme.corner(label, 14)
			Theme.padding(label, 8)
			tiles[EstateLogic.key(px, pz)] = { part = p, label = label }
		end
	end
	folder.Parent = Workspace.CurrentCamera
	overlay = folder
end

local function stateText(state: string, px: number, pz: number, price: number?): string
	-- Curto: cabe deitado na parcela e lê de longe.
	if state == "owned" then
		return t("expand.owned")
	elseif state == "available" then
		return `🛒 {money(price or 0)}`
	elseif state == "premium" then
		local passKey = passFor(px, pz)
		return if passKey then `💎 {t(`pass.{passKey}.name`)}` else `💎 {t("expand.premium")}`
	elseif state == "maxed" then
		return t("expand.maxed")
	end
	return "🔒"
end

function ExpandController.refresh()
	local state = ClientState.get()
	local e = state and state.estate
	local estate = Territory.estateLike()
	if not state or not e or not estate then
		return
	end
	titleLabel.Text = t("expand.title")
	hintLabel.Text = t("expand.hint")
	local legend = panel:FindFirstChild("Legend", true)
	if legend then
		for _, s in { "owned", "available", "blocked", "premium" } do
			local row = legend:FindFirstChild(s)
			local label = row and row:FindFirstChild("Label") :: TextLabel?
			if label then
				label.Text = t(`expand.legend.{s}`)
			end
		end
	end

	-- Parcelas
	for _, tile in tiles do
		local px, pz =
			tile.part:GetAttribute("Px") :: number, tile.part:GetAttribute("Pz") :: number
		local s = EstateLogic.parcelState(estate, px, pz, Estate)
		tile.part.Color = STATE_COLORS[s] or STATE_COLORS.blocked
		tile.part.Transparency = if s == "owned" then 0.8 elseif s == "available" then 0.45 else 0.6
		tile.label.Text = stateText(s, px, pz, e.nextParcelPrice)
		tile.label.TextColor3 = if s == "available"
			then STATE_COLORS.available:Lerp(Color3.new(1, 1, 1), 0.4)
			else Theme.colors.text
		local surface = tile.label.Parent :: SurfaceGui
		surface.Enabled = s ~= "owned"
	end

	-- Andares
	local usable = 0
	for f = 0, Estate.MAX_FLOORS - 1 do
		if EstateLogic.floorAllowed(estate, f, Estate) then
			usable += 1
		end
	end
	floorsLabel.Text = t("expand.floors", { n = usable, max = Estate.MAX_FLOORS })
	if e.nextFloorNumber and e.nextFloorPrice then
		floorButton.Visible = true
		floorButton.Text =
			t("expand.buyFloor", { floor = e.nextFloorNumber, price = money(e.nextFloorPrice) })
		floorButton.BackgroundColor3 = if state.personalCash >= e.nextFloorPrice
			then Theme.colors.action
			else Theme.colors.panelLight
	else
		floorButton.Visible = false
	end
	floorNote.Text = if e.premiumFloors then t("expand.floorsMax") else t("expand.floorPremium")

	-- Game Passes
	passesTitle.Text = t("expand.passes")
	for key, card in passCards do
		local pass = Passes[key]
		card.name.Text = t(`pass.{key}.name`)
		card.desc.Text = t(`pass.{key}.desc`)
		if ownsPass(key) then
			card.buy.Text = t("pass.owned")
			card.buy.AutoButtonColor = false
			card.buy.BackgroundColor3 = Theme.colors.actionDark
		elseif not pass or pass.id == 0 then
			card.buy.Text = t("common.soon")
			card.buy.AutoButtonColor = false
			card.buy.BackgroundColor3 = Theme.colors.panelLight
		else
			card.buy.Text = t("pass.buy", { robux = pass.price })
			card.buy.AutoButtonColor = true
			card.buy.BackgroundColor3 = Color3.fromRGB(112, 64, 190)
		end
	end
	exitButton.Text = t("build.exit")
	confirmCancel.Text = t("common.close")
	confirmBuy.Text = t("expand.confirm")
end

local function onPick(screen: Vector2)
	if not overlay then
		return
	end
	local ray = Workspace.CurrentCamera:ScreenPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { overlay :: Folder }
	local hit = Workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
	if not hit then
		return
	end
	local px, pz = hit.Instance:GetAttribute("Px"), hit.Instance:GetAttribute("Pz")
	local estate = Territory.estateLike()
	local state = ClientState.get()
	if
		type(px) ~= "number"
		or type(pz) ~= "number"
		or not estate
		or not state
		or not state.estate
	then
		return
	end
	local s = EstateLogic.parcelState(estate, px, pz, Estate)
	local price = state.estate.nextParcelPrice
	if s == "available" and price then
		selected = { px = px, pz = pz }
		confirmText.Text = t("expand.available", { price = money(price) })
		confirmBuy.Visible = true
		confirmBuy.BackgroundColor3 = if state.personalCash >= price
			then Theme.colors.action
			else Theme.colors.panelLight
		confirm.Visible = true
	elseif s == "premium" then
		selected = nil
		local passKey = passFor(px, pz)
		confirmText.Text = if passKey
			then t("pass.contains", { name = t(`pass.{passKey}.name`) })
			else t("expand.premium")
		confirmBuy.Visible = false
		confirm.Visible = true
	elseif s ~= "owned" then
		selected = nil
		confirmText.Text = stateText(s, px, pz, price)
		confirmBuy.Visible = false
		confirm.Visible = true
	else
		confirm.Visible = false
	end
end

-- ------------------------------------------------------------------ entrar / sair

local function enter()
	local spec = Territory.spec()
	if not spec then
		Mode.set("play")
		return
	end
	gui.Enabled = true
	confirm.Visible = false
	selected = nil
	local half = City.TERRITORY / 2
	BuildCamera.enter(Vector3.new(spec.x, Territory.SURFACE_Y, spec.z), {
		minX = spec.x - half,
		maxX = spec.x + half,
		minZ = spec.z - half,
		maxZ = spec.z + half,
	}, 330, 55)
	makeOverlay()
	ExpandController.refresh()
	-- Toque/clique curto escolhe a parcela; arrastar só move a câmera.
	local downAt: Vector2? = nil
	local function isPointer(input: InputObject): boolean
		return input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch
	end
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if not processed and isPointer(input) then
				downAt = Vector2.new(input.Position.X, input.Position.Y)
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input)
			if not isPointer(input) or not downAt then
				return
			end
			local upAt = Vector2.new(input.Position.X, input.Position.Y)
			if (upAt - (downAt :: Vector2)).Magnitude < 14 then
				onPick(upAt)
			end
			downAt = nil
		end)
	)
end

local function exit()
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	clearOverlay()
	if gui then
		gui.Enabled = false
	end
	if Mode.get() ~= "build" then
		BuildCamera.exit()
	end
end

function ExpandController.init()
	buildGui(player:WaitForChild("PlayerGui"))
end

function ExpandController.start()
	Mode.subscribe(function(mode, previous)
		if mode == "expand" then
			enter()
		elseif previous == "expand" then
			exit()
		end
	end)
	ClientState.subscribe(function()
		if Mode.get() == "expand" then
			ExpandController.refresh()
		end
	end)
end

return ExpandController
