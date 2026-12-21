--!strict
--[[
	SupplyController: painel do centro de distribuição (V0.3a).

	Mostra as mercadorias (caixas, unidades, custo com entrega), o caixa da
	loja com aporte e retirada, a ocupação do depósito, os pedidos a caminho
	(com contagem regressiva) e o que já está guardado. Só envia INTENÇÕES:
	SupplyBuy(produto, caixas) e BusinessTransfer(direção, valor). Preço,
	espaço e saldo são conferidos no servidor.

	Modo picape (V0.3b): mesmas mercadorias pelo preço de tabela; os botões
	enviam LoadCargo(produto, caixas) e só funcionam com a picape no pátio do
	centro. Também chama a picape (CallVehicle) e descarrega (UnloadCargo).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local StockLogic = require(ReplicatedStorage.Shared.Logic.StockLogic)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)

local SupplyController = {}

local FUND_STEPS = { 1_000, 10_000 }
local BUY_STEPS = { 1, 5 }

local gui: ScreenGui
local panel: Frame
local titleLabel: TextLabel
local subtitleLabel: TextLabel
local cashLabel: TextLabel
local storageLabel: TextLabel
local warningLabel: TextLabel
local fundButtons: { TextButton } = {}
local withdrawButton: TextButton
local modeButton: TextButton
local cargoLabel: TextLabel
local callButton: TextButton
local unloadButton: TextButton
local pickupMode = false
local closeButton: TextButton
local cards: { [string]: { name: TextLabel, info: TextLabel, cost: TextLabel, buttons: { TextButton } } } =
	{}
local pendingTitle: TextLabel
local pendingList: Frame
local stockTitle: TextLabel
local stockList: Frame

local syncedAt = os.clock() -- quando o último estado chegou (para a contagem)

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(n: number): string
	return Format.money(n, ClientState.locale())
end

local function clock(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	return string.format("%d:%02d", s // 60, s % 60)
end

local function clearRows(holder: Instance)
	for _, c in holder:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
end

local function row(holder: Instance, order: number, text: string, color: Color3?)
	local l = Theme.label(holder, `Row{order}`, 14, Theme.fonts.body, color)
	l.LayoutOrder = order
	l.Size = UDim2.fromScale(1, 0)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.Text = text
end

local function renderLists()
	local state = ClientState.get()
	local shop = state and (state :: any).shop
	if not shop then
		return
	end
	local elapsed = os.clock() - syncedAt
	clearRows(pendingList)
	for n, d in shop.pending do
		local name = t(`product.{d.p}`)
		local left = d.eta - elapsed
		local text = if left > 0
			then t("supply.eta", { boxes = d.b, name = name, time = clock(left) })
			else t("supply.arriving", { boxes = d.b, name = name })
		row(pendingList, n, text, Theme.colors.gold)
	end
	pendingTitle.Visible = #shop.pending > 0
	clearRows(stockList)
	local ids = {}
	for id, boxes in shop.stock do
		if boxes > 0 then
			table.insert(ids, id)
		end
	end
	table.sort(ids)
	for n, id in ids do
		row(
			stockList,
			n,
			t("supply.stockLine", { name = t(`product.{id}`), boxes = shop.stock[id] })
		)
	end
	if #ids == 0 then
		row(stockList, 1, t("supply.empty"), Theme.colors.textMuted)
	end
end

local function render()
	if not panel then
		return
	end
	local state = ClientState.get()
	local shop = state and (state :: any).shop
	local vehicle = state and (state :: any).vehicle
	titleLabel.Text = t("supply.title")
	modeButton.Text = t(if pickupMode then "supply.mode.pickup" else "supply.mode.delivery")
	modeButton.BackgroundColor3 = if pickupMode then Theme.colors.gold else Theme.colors.panelLight
	if pickupMode then
		subtitleLabel.Text = if vehicle and vehicle.nearDC
			then t("supply.subtitlePickup", { boxes = vehicle.boxes, capacity = vehicle.capacity })
			else t("supply.pickupFar")
	else
		subtitleLabel.Text = t("supply.subtitle", { min = Products.DELIVERY_SECONDS // 60 })
	end
	if vehicle then
		cargoLabel.Text = t("supply.cargo", { boxes = vehicle.boxes, capacity = vehicle.capacity })
		unloadButton.Visible = vehicle.nearDock and vehicle.boxes > 0
	end
	callButton.Text = t("supply.callPickup")
	unloadButton.Text = t("supply.unload")
	local business = state and state.businesses[Products.BUSINESS_ID]
	cashLabel.Text = t("supply.businessCash", { amount = money(business and business.cash or 0) })
	for n, b in fundButtons do
		b.Text = t("supply.fund", { amount = money(FUND_STEPS[n]) })
	end
	withdrawButton.Text = t("supply.withdraw")
	closeButton.Text = t("supply.close")
	pendingTitle.Text = t("supply.pending")
	stockTitle.Text = t("supply.stock")
	if shop then
		storageLabel.Text = t("supply.storage", {
			stored = shop.stored,
			capacity = shop.capacity,
			pending = shop.pendingBoxes,
		})
		local warning = if not shop.hasDock
			then t("supply.needDock")
			elseif shop.capacity <= 0 then t("supply.needStorage")
			else ""
		warningLabel.Text = warning
		warningLabel.Visible = warning ~= ""
	end
	for _, p in Products.LIST do
		local card = cards[p.id]
		card.name.Text = `{p.icon} {t(`product.{p.id}`)}`
		card.info.Text =
			`{t(`product.cat.{p.category}`)} · {t("supply.box", { units = p.unitsPerBox })}`
		local unit = if pickupMode
			then StockLogic.loadCost(p, 1)
			else StockLogic.orderCost(p, 1, Products)
		card.cost.Text = t("supply.cost", { amount = money(unit) })
		for n, b in card.buttons do
			b.Text = t(if pickupMode then "supply.load" else "supply.buy", { boxes = BUY_STEPS[n] })
			b.BackgroundColor3 = if pickupMode then Theme.colors.actionDark else Theme.colors.action
		end
	end
	renderLists()
end

local function section(parent: Instance, name: string, order: number): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.LayoutOrder = order
	f.BackgroundTransparency = 1
	f.Size = UDim2.fromScale(1, 0)
	f.AutomaticSize = Enum.AutomaticSize.Y
	f.Parent = parent
	local l = Instance.new("UIListLayout")
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Padding = UDim.new(0, 4)
	l.Parent = f
	return f
end

local function build()
	gui = Instance.new("ScreenGui")
	gui.Name = "EmpireSupply"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 8
	-- Respeita a barra do Roblox e o entalhe do iPhone (o título ficava atrás).
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	local scale = Instance.new("UIScale")
	scale.Parent = gui

	panel = Instance.new("Frame")
	panel.Name = "Panel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(900, 560)
	panel.BackgroundColor3 = Theme.colors.background
	panel.Visible = false
	Theme.corner(panel, 16)
	Theme.stroke(panel)
	Theme.padding(panel, 14)
	panel.Parent = gui

	-- Celular: letra nunca abaixo de 0,8 da escala; o painel encolhe para caber
	-- na tela (as listas rolam) em vez de a letra ficar minúscula.
	local function rescale()
		-- Área útil da tela (sem a barra do Roblox), quando já conhecida.
		local size = if gui.AbsoluteSize.Y > 0
			then gui.AbsoluteSize
			else workspace.CurrentCamera.ViewportSize
		local touch = game:GetService("UserInputService").TouchEnabled
		local k = math.clamp(math.min(size.X / 1000, size.Y / 640), if touch then 0.8 else 0.6, 1.1)
		scale.Scale = k
		panel.Size =
			UDim2.fromOffset(math.min(900, size.X / k - 16), math.min(560, size.Y / k - 16))
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)

	titleLabel = Theme.label(panel, "Title", 22, Theme.fonts.title, Theme.colors.gold)
	titleLabel.Size = UDim2.new(1, -390, 0, 28)
	subtitleLabel = Theme.label(panel, "Subtitle", 13, Theme.fonts.body, Theme.colors.textMuted)
	subtitleLabel.Position = UDim2.fromOffset(0, 30)
	subtitleLabel.Position = UDim2.fromOffset(0, Theme.TOUCH_MIN + 4)
	subtitleLabel.Size = UDim2.new(1, 0, 0, 30)

	closeButton = Theme.button(panel, "Close", Theme.colors.panelLight)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.fromScale(1, 0)
	closeButton.Size = UDim2.fromOffset(120, Theme.TOUCH_MIN)
	closeButton.Activated:Connect(function()
		panel.Visible = false
		HudController.setFocus(false)
	end)

	-- Entrega do fornecedor x picape (preço de tabela, buscar no centro).
	modeButton = Theme.button(panel, "Mode", Theme.colors.panelLight)
	modeButton.AnchorPoint = Vector2.new(1, 0)
	modeButton.Position = UDim2.new(1, -128, 0, 0)
	modeButton.Size = UDim2.fromOffset(250, Theme.TOUCH_MIN)
	modeButton.TextSize = 14
	modeButton.Activated:Connect(function()
		pickupMode = not pickupMode
		render()
	end)

	-- Coluna da esquerda: mercadorias.
	local products = Instance.new("ScrollingFrame")
	products.Name = "Products"
	products.Position = UDim2.fromOffset(0, 86)
	products.Size = UDim2.new(0.62, -8, 1, -86)
	products.BackgroundTransparency = 1
	products.BorderSizePixel = 0
	products.ScrollBarThickness = 5
	products.AutomaticCanvasSize = Enum.AutomaticSize.Y
	products.CanvasSize = UDim2.new()
	products.Parent = panel
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -6, 0, 112)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = products

	for index, p in Products.LIST do
		local card = Instance.new("Frame")
		card.Name = p.id
		card.LayoutOrder = index
		card.BackgroundColor3 = Theme.colors.panel
		Theme.corner(card, 10)
		Theme.padding(card, 8)
		card.Parent = products
		local name = Theme.label(card, "Name", 16, Theme.fonts.bold)
		name.Size = UDim2.new(1, 0, 0, 22)
		name.TextTruncate = Enum.TextTruncate.AtEnd
		name.TextWrapped = false
		local info = Theme.label(card, "Info", 12, Theme.fonts.body, Theme.colors.textMuted)
		info.Position = UDim2.fromOffset(0, 22)
		info.Size = UDim2.new(1, 0, 0, 16)
		local cost = Theme.label(card, "Cost", 14, Theme.fonts.bold, Theme.colors.positive)
		cost.Position = UDim2.fromOffset(0, 40)
		cost.Size = UDim2.new(1, 0, 0, 18)
		local buttons = {}
		for n, boxes in BUY_STEPS do
			local b = Theme.button(card, `Buy{boxes}`, Theme.colors.action)
			b.AnchorPoint = Vector2.new(0, 1)
			b.Position = UDim2.new((n - 1) * 0.5, if n > 1 then 4 else 0, 1, 0)
			b.Size = UDim2.new(0.5, -4, 0, 36)
			b.TextSize = 16
			b.Activated:Connect(function()
				if pickupMode then
					Net.fire("LoadCargo", p.id, boxes)
				else
					Net.fire("SupplyBuy", p.id, boxes)
				end
			end)
			table.insert(buttons, b)
		end
		cards[p.id] = { name = name, info = info, cost = cost, buttons = buttons }
	end

	-- Coluna da direita: caixa da loja, depósito, pedidos e estoque.
	local side = Instance.new("ScrollingFrame")
	side.Name = "Side"
	side.AnchorPoint = Vector2.new(1, 0)
	side.Position = UDim2.new(1, 0, 0, 86)
	side.Size = UDim2.new(0.38, 0, 1, -86)
	side.BackgroundColor3 = Theme.colors.panel
	side.BorderSizePixel = 0
	side.ScrollBarThickness = 4
	side.AutomaticCanvasSize = Enum.AutomaticSize.Y
	side.CanvasSize = UDim2.new()
	Theme.corner(side, 10)
	Theme.padding(side, 10)
	side.Parent = panel
	local sideList = Instance.new("UIListLayout")
	sideList.SortOrder = Enum.SortOrder.LayoutOrder
	sideList.Padding = UDim.new(0, 8)
	sideList.Parent = side

	cashLabel = Theme.label(side, "Cash", 17, Theme.fonts.bold, Theme.colors.positive)
	cashLabel.LayoutOrder = 1
	cashLabel.Size = UDim2.new(1, 0, 0, 22)

	local funds = Instance.new("Frame")
	funds.Name = "Funds"
	funds.LayoutOrder = 2
	funds.BackgroundTransparency = 1
	funds.Size = UDim2.new(1, 0, 0, 36)
	funds.Parent = side
	local fl = Instance.new("UIListLayout")
	fl.FillDirection = Enum.FillDirection.Horizontal
	fl.Padding = UDim.new(0, 6)
	fl.Parent = funds
	for _, amount in FUND_STEPS do
		local b = Theme.button(funds, `Fund{amount}`, Theme.colors.actionDark)
		b.Size = UDim2.new(0.5, -3, 1, 0)
		b.TextSize = 13
		b.Activated:Connect(function()
			Net.fire("BusinessTransfer", "fund", amount)
		end)
		table.insert(fundButtons, b)
	end
	withdrawButton = Theme.button(side, "Withdraw", Theme.colors.panelLight)
	withdrawButton.LayoutOrder = 3
	withdrawButton.Size = UDim2.new(1, 0, 0, 32)
	withdrawButton.TextSize = 13
	withdrawButton.Activated:Connect(function()
		Net.fire("BusinessTransfer", "withdraw")
	end)

	cargoLabel = Theme.label(side, "Cargo", 15, Theme.fonts.bold, Theme.colors.gold)
	cargoLabel.LayoutOrder = 4
	cargoLabel.Size = UDim2.new(1, 0, 0, 20)
	callButton = Theme.button(side, "CallPickup", Theme.colors.actionDark)
	callButton.LayoutOrder = 5
	callButton.Size = UDim2.new(1, 0, 0, 36)
	callButton.TextSize = 14
	callButton.Activated:Connect(function()
		Net.fire("CallVehicle")
		pickupMode = true
		panel.Visible = false
		HudController.setFocus(false)
	end)
	unloadButton = Theme.button(side, "Unload", Theme.colors.action)
	unloadButton.LayoutOrder = 6
	unloadButton.Size = UDim2.new(1, 0, 0, 36)
	unloadButton.TextSize = 14
	unloadButton.Visible = false
	unloadButton.Activated:Connect(function()
		Net.fire("UnloadCargo")
	end)

	storageLabel = Theme.label(side, "Storage", 14, Theme.fonts.bold)
	storageLabel.LayoutOrder = 7
	storageLabel.Size = UDim2.fromScale(1, 0)
	storageLabel.AutomaticSize = Enum.AutomaticSize.Y

	warningLabel = Theme.label(side, "Warning", 13, Theme.fonts.bold, Theme.colors.negative)
	warningLabel.LayoutOrder = 8
	warningLabel.Size = UDim2.fromScale(1, 0)
	warningLabel.AutomaticSize = Enum.AutomaticSize.Y

	pendingTitle = Theme.label(side, "PendingTitle", 15, Theme.fonts.bold, Theme.colors.gold)
	pendingTitle.LayoutOrder = 9
	pendingTitle.Size = UDim2.new(1, 0, 0, 20)
	pendingList = section(side, "Pending", 10)

	stockTitle = Theme.label(side, "StockTitle", 15, Theme.fonts.bold, Theme.colors.gold)
	stockTitle.LayoutOrder = 11
	stockTitle.Size = UDim2.new(1, 0, 0, 20)
	stockList = section(side, "Stock", 12)

	-- Celular: painel ocupa quase a tela toda.
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(900, 560)
	limit.Parent = panel

	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function SupplyController.toggle()
	if not panel then
		return
	end
	panel.Visible = not panel.Visible
	if panel.Visible then
		Mode.set("play")
		render()
	end
	HudController.setFocus(panel.Visible)
end

-- Aviso do pátio do centro: abre direto no modo picape.
function SupplyController.openPickup()
	if not panel then
		return
	end
	pickupMode = true
	if not panel.Visible then
		SupplyController.toggle()
	else
		render()
	end
end

function SupplyController.init()
	build()
end

function SupplyController.start()
	HudController.setSupplyToggle(SupplyController.toggle)
	ClientState.subscribe(function()
		syncedAt = os.clock()
		render()
	end)
	Mode.subscribe(function(mode)
		if mode ~= "play" and panel.Visible then
			panel.Visible = false
			HudController.setFocus(false)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			if panel.Visible then
				renderLists()
			end
		end
	end)
end

return SupplyController
