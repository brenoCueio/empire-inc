--!strict
--[[
	SupplyController: painel do centro de distribuição (V0.3a).

	Mostra as mercadorias (caixas, unidades, custo com entrega), o caixa da
	loja com aporte e retirada, a ocupação do depósito, os pedidos a caminho
	(com contagem regressiva) e o que já está guardado. Só envia INTENÇÕES:
	SupplyBuy(produto, caixas). Saldo único do jogador. Preço,
	espaço e saldo são conferidos no servidor.

	Modo picape (V0.3b): mesmas mercadorias pelo preço de tabela; os botões
	enviam LoadCargo(produto, caixas) e só funcionam com a picape no pátio do
	centro. Também chama a picape (CallVehicle) e descarrega (UnloadCargo).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local StockLogic = require(ReplicatedStorage.Shared.Logic.StockLogic)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Modal = require(script.Parent.Parent.Modal)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)
local MapController = require(script.Parent.MapController)

local SupplyController = {}

local BUY_STEPS = { 1, 5 }
-- Retirada: o 3º botão faz um pedido maior que a caçamba (viagens parciais).
local PICKUP_STEPS = { 1, 5, 30 }

local gui: ScreenGui
local panel: Frame
local titleLabel: TextLabel
local subtitleLabel: TextLabel
local cashLabel: TextLabel
local storageLabel: TextLabel
local warningLabel: TextLabel
local modeButton: TextButton
local cargoLabel: TextLabel
local callButton: TextButton
local fleetTitle: TextLabel
local fleetButtons: { [string]: TextButton } = {}
local navigateButton: TextButton
local unloadButton: TextButton
local collectButton: TextButton
local pickupMode = false
local closeButton: TextButton
type Card = {
	frame: Frame,
	name: TextLabel,
	info: TextLabel,
	cost: TextLabel,
	buttons: { TextButton },
	contract: TextButton,
	term: TextButton,
	driver: TextButton,
}
local searchKeys: { [string]: string } = {}
local cards: { [string]: Card } = {}
local MAX_CARDS = 40
local BUY_HEIGHT = 44
local AUTO_HEIGHT = 40
local CARD_HEIGHT = 16 + 64 + BUY_HEIGHT -- sem a fileira de automação
local grid: UIGridLayout
local productsFrame: ScrollingFrame
local searchBox: TextBox
local moreLabel: TextLabel
local category: string? = nil
local categoryButtons: { [string]: TextButton } = {}
local makeCard: (p: any, index: number) -> Card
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
	-- Pedido de retirada com caixas ainda no centro (pago / em viagens).
	local order = shop.pickup
	if order then
		row(
			pendingList,
			#shop.pending + 1,
			t(`supply.pickupState.{order.state or "paid"}`, {
				name = t(`product.{order.p}`),
				got = order.got,
				n = order.n,
			}),
			Theme.colors.gold
		)
	end
	collectButton.Visible = order ~= nil
	collectButton.Text = t("supply.collect", { left = if order then order.n - order.got else 0 })
	pendingTitle.Visible = #shop.pending > 0 or order ~= nil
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

local function navigateToSupplier()
	local loading = Vehicles.LOADING
	MapController.setDestination(t("place.distribution"), Vector3.new(loading.x, 0, loading.z))
	panel.Visible = false
	HudController.setFocus(false)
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
	navigateButton.Text = t("supply.navigate")
	unloadButton.Text = t("supply.unload")
	fleetTitle.Text = t("fleet.title")
	for _, v in Vehicles.FLEET do
		local b = fleetButtons[v.id]
		local name = t(`vehicle.{v.id}`)
		local owned = vehicle and vehicle.owned and vehicle.owned[v.id]
		if owned and vehicle.active == v.id then
			b.Text = t("fleet.inUse", { name = name, capacity = v.capacity })
			b.BackgroundColor3 = Theme.colors.gold
		elseif owned then
			b.Text = t("fleet.use", { name = name, capacity = v.capacity })
			b.BackgroundColor3 = Theme.colors.action
		else
			b.Text = t("fleet.buy", {
				name = name,
				amount = money(v.price or 0),
				level = v.unlockLevel or 1,
			})
			local level = shop and shop.level or 1
			b.BackgroundColor3 = if level >= (v.unlockLevel or 1)
				then Theme.colors.actionDark
				else Theme.colors.panelLight
		end
	end
	cashLabel.Text = t("supply.businessCash", { amount = money(state and state.personalCash or 0) })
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
	-- Filtro por categoria e busca; só os primeiros MAX_CARDS viram cartão
	-- (centenas de SKUs). Cartões são criados na primeira vez que aparecem.
	local query = Format.searchKey(searchBox.Text)
	local shown = 0
	local hidden = 0
	local visible: { [string]: boolean } = {}
	for _, p in Products.LIST do
		local match = (category == nil or p.category == category)
		if match and query ~= "" then
			local key = searchKeys[p.id]
			if not key then
				-- Calculada uma vez por SKU (busca em PT e EN ao mesmo tempo).
				key = Format.searchKey(
					`{p.id} {Strings.get(`product.{p.id}`, "pt-br")} {Strings.get(
						`product.{p.id}`,
						"en"
					)}`
				)
				searchKeys[p.id] = key
			end
			match = string.find(key, query, 1, true) ~= nil
		end
		if match then
			if shown < MAX_CARDS then
				shown += 1
				visible[p.id] = true
			else
				hidden += 1
			end
		end
	end
	for id, card in cards do
		card.frame.Visible = visible[id] == true
	end
	moreLabel.Text = if hidden > 0 then t("supply.more", { n = hidden }) else ""
	moreLabel.Visible = hidden > 0
	searchBox.PlaceholderText = t("supply.search")
	for c, b in categoryButtons do
		b.Text = if c == "all" then t("supply.all") else t(`product.cat.{c}`)
		b.BackgroundColor3 = if (category or "all") == c
			then Theme.colors.action
			else Theme.colors.panelLight
	end
	for index, p in Products.LIST do
		if not visible[p.id] then
			continue
		end
		local card = cards[p.id] or makeCard(p, index)
		card.name.Text = `{p.icon} {t(`product.{p.id}`)}`
		card.info.Text =
			`{t(`product.cat.{p.category}`)} · {t("supply.box", { units = p.unitsPerBox })}`
		local unit = if pickupMode
			then StockLogic.loadCost(p, 1)
			else StockLogic.orderCost(p, 1, Products)
		card.cost.Text = t("supply.cost", { amount = money(unit) })
		local active = shop and shop.contracts and shop.contracts[p.id]
		card.contract.Text = if active
			then t("supply.contractOn", { min = active.every // 60 })
			else t("supply.contractOff")
		card.contract.BackgroundColor3 = if active
			then Theme.colors.gold
			else Theme.colors.panelLight
		card.contract.Visible = not pickupMode and not (active and active.t ~= nil)
		card.term.Visible = not pickupMode and not (active and active.t == nil)
		card.term.Text = if active and active.t ~= nil
			then t("supply.contractLeft", { n = active.t })
			else t("supply.contractTerm", { n = 12 })
		card.term.BackgroundColor3 = if active and active.t ~= nil
			then Theme.colors.gold
			else Theme.colors.panelLight
		local driving = false
		for _, d in (shop and shop.drivers) or {} do
			if d.p == p.id then
				driving = true
			end
		end
		card.driver.Text = t(if driving then "supply.driverOn" else "supply.driverOff")
		card.driver.BackgroundColor3 = if driving
			then Theme.colors.gold
			else Theme.colors.panelLight
		card.driver.Visible = not pickupMode
		local steps = if pickupMode then PICKUP_STEPS else BUY_STEPS
		for n, b in card.buttons do
			b.Visible = steps[n] ~= nil
			b.Position = UDim2.new((n - 1) / #steps, if n > 1 then 2 else 0, 0, 64)
			b.Size = UDim2.new(1 / #steps, -4, 0, BUY_HEIGHT)
			if steps[n] then
				b.Text = t(if pickupMode then "supply.load" else "supply.buy", { boxes = steps[n] })
			end
			-- Três botões na retirada: letra menor, em duas linhas.
			b.TextSize = if pickupMode then 13 else 16
			b.TextWrapped = pickupMode
			b.BackgroundColor3 = if pickupMode then Theme.colors.actionDark else Theme.colors.action
		end
	end
	-- Na retirada não há automação: o cartão encolhe.
	grid.CellSize =
		UDim2.new(0.5, -6, 0, if pickupMode then CARD_HEIGHT else CARD_HEIGHT + 6 + AUTO_HEIGHT)
	renderLists()
end

-- Automação do produto (contrato, prazo, motorista): fileira própria embaixo
-- da compra, com altura de toque.
local function autoButton(b: TextButton, n: number)
	b.Position = UDim2.new((n - 1) / 3, if n > 1 then 2 else 0, 0, 64 + BUY_HEIGHT + 6)
	b.Size = UDim2.new(1 / 3, -4, 0, AUTO_HEIGHT)
	b.TextSize = 12
	b.TextWrapped = true
end

makeCard = function(p: any, index: number): Card
	local products = productsFrame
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
	info.TextWrapped = false
	info.TextTruncate = Enum.TextTruncate.AtEnd
	info.Position = UDim2.fromOffset(0, 22)
	info.Size = UDim2.new(1, 0, 0, 16)
	local cost = Theme.label(card, "Cost", 14, Theme.fonts.bold, Theme.colors.positive)
	cost.Position = UDim2.fromOffset(0, 40)
	cost.Size = UDim2.new(1, 0, 0, 18)
	local buttons = {}
	for n = 1, #PICKUP_STEPS do
		local b = Theme.button(card, `Buy{n}`, Theme.colors.action)
		b.TextSize = 16
		b.Activated:Connect(function()
			if pickupMode then
				Net.fire("LoadCargo", p.id, PICKUP_STEPS[n])
			elseif BUY_STEPS[n] then
				Net.fire("SupplyBuy", p.id, BUY_STEPS[n])
			end
		end)
		table.insert(buttons, b)
	end
	-- Contrato: o mesmo pedido de 1 caixa a cada 10 min (toque de novo cancela).
	local contract = Theme.button(card, "Contract", Theme.colors.panelLight)
	autoButton(contract, 1)
	contract.Activated:Connect(function()
		local state = ClientState.get()
		local shop = state and (state :: any).shop
		local active = shop and shop.contracts and shop.contracts[p.id]
		Net.fire("SetContract", p.id, if active then 0 else 1, 600)
	end)
	-- Contrato com prazo: 12 entregas por +2% (cancelar antes tem multa).
	local term = Theme.button(card, "Term", Theme.colors.panelLight)
	autoButton(term, 2)
	term.Activated:Connect(function()
		local state = ClientState.get()
		local shop = state and (state :: any).shop
		local active = shop and shop.contracts and shop.contracts[p.id]
		if active then
			Net.fire("SetContract", p.id, 0, 600)
		else
			Net.fire("SetContract", p.id, 1, 600, 12)
		end
	end)
	-- Motorista da frota (fila 23): busca este produto sozinho, sem acréscimo.
	local driver = Theme.button(card, "Driver", Theme.colors.panelLight)
	autoButton(driver, 3)
	driver.Activated:Connect(function()
		local state = ClientState.get()
		local shop = state and (state :: any).shop
		local on = false
		for _, d in (shop and shop.drivers) or {} do
			if d.p == p.id then
				on = true
			end
		end
		Net.fire("SetDriver", p.id, not on)
	end)
	local entry = {
		frame = card,
		name = name,
		info = info,
		cost = cost,
		buttons = buttons,
		contract = contract,
		term = term,
		driver = driver,
	}
	cards[p.id] = entry
	return entry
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
	Theme.onPress(closeButton, function()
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

	-- Coluna da esquerda: busca, categorias e mercadorias.
	searchBox = Instance.new("TextBox")
	Theme.quickFocus(searchBox)
	searchBox.Name = "Search"
	searchBox.Position = UDim2.fromOffset(0, 86)
	searchBox.Size = UDim2.new(0.62, -8, 0, 32)
	searchBox.BackgroundColor3 = Theme.colors.panel
	searchBox.TextColor3 = Theme.colors.text
	searchBox.PlaceholderColor3 = Theme.colors.textMuted
	searchBox.Font = Theme.fonts.body
	searchBox.TextSize = 15
	searchBox.Text = ""
	searchBox.ClearTextOnFocus = false
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	Theme.corner(searchBox, 8)
	Theme.padding(searchBox, 6)
	searchBox.Parent = panel
	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		render()
	end)
	-- Abas roláveis na horizontal (muitas categorias; celular arrasta).
	local tabs = Instance.new("ScrollingFrame")
	tabs.Name = "Categories"
	tabs.Position = UDim2.fromOffset(0, 120)
	tabs.Size = UDim2.new(0.62, -8, 0, 40)
	tabs.BackgroundTransparency = 1
	tabs.BorderSizePixel = 0
	tabs.ScrollBarThickness = 3
	tabs.ScrollingDirection = Enum.ScrollingDirection.X
	tabs.AutomaticCanvasSize = Enum.AutomaticSize.X
	tabs.CanvasSize = UDim2.new()
	tabs.Parent = panel
	local tabList = Instance.new("UIListLayout")
	tabList.FillDirection = Enum.FillDirection.Horizontal
	tabList.Padding = UDim.new(0, 4)
	tabList.SortOrder = Enum.SortOrder.LayoutOrder
	tabList.Parent = tabs
	local cats = { "all" }
	for _, c in Products.CATEGORIES do
		table.insert(cats, c)
	end
	for n, c in cats do
		local b = Theme.button(tabs, c, Theme.colors.panelLight)
		b.LayoutOrder = n
		b.Size = UDim2.fromOffset(0, 36)
		b.AutomaticSize = Enum.AutomaticSize.X
		b.TextSize = 13
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 12)
		pad.PaddingRight = UDim.new(0, 12)
		pad.Parent = b
		b.Activated:Connect(function()
			category = if c == "all" then nil else c
			render()
		end)
		categoryButtons[c] = b
	end
	local products = Instance.new("ScrollingFrame")
	productsFrame = products
	products.Name = "Products"
	products.Position = UDim2.fromOffset(0, 164)
	products.Size = UDim2.new(0.62, -8, 1, -164)
	products.BackgroundTransparency = 1
	products.BorderSizePixel = 0
	products.ScrollBarThickness = 5
	products.AutomaticCanvasSize = Enum.AutomaticSize.Y
	products.CanvasSize = UDim2.new()
	products.Parent = panel
	grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0.5, -6, 0, CARD_HEIGHT)
	grid.CellPadding = UDim2.fromOffset(8, 8)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = products
	moreLabel = Theme.label(products, "More", 13, Theme.fonts.body, Theme.colors.textMuted)
	moreLabel.LayoutOrder = 1_000_000
	moreLabel.Visible = false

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

	cargoLabel = Theme.label(side, "Cargo", 15, Theme.fonts.bold, Theme.colors.gold)
	cargoLabel.LayoutOrder = 4
	cargoLabel.Size = UDim2.new(1, 0, 0, 20)
	callButton = Theme.button(side, "CallPickup", Theme.colors.actionDark)
	callButton.LayoutOrder = 5
	callButton.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	callButton.TextSize = 14
	callButton.Activated:Connect(function()
		Net.fire("CallVehicle")
		pickupMode = true
		navigateToSupplier()
	end)
	navigateButton = Theme.button(side, "NavigateSupplier", Theme.colors.panelLight)
	navigateButton.LayoutOrder = 3
	navigateButton.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	navigateButton.TextSize = 14
	navigateButton.TextWrapped = true
	navigateButton.Activated:Connect(navigateToSupplier)
	unloadButton = Theme.button(side, "Unload", Theme.colors.action)
	unloadButton.LayoutOrder = 6
	unloadButton.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	unloadButton.TextSize = 14
	unloadButton.Visible = false
	unloadButton.Activated:Connect(function()
		Net.fire("UnloadCargo")
	end)

	collectButton = Theme.button(side, "CollectPickup", Theme.colors.gold)
	collectButton.LayoutOrder = 6
	collectButton.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	collectButton.TextSize = 14
	collectButton.TextColor3 = Theme.colors.background
	collectButton.Visible = false
	collectButton.Activated:Connect(function()
		Net.fire("CollectPickup")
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

	-- Frota: comprar veículos maiores e escolher qual chamar.
	fleetTitle = Theme.label(side, "FleetTitle", 15, Theme.fonts.bold, Theme.colors.gold)
	fleetTitle.LayoutOrder = 13
	fleetTitle.Size = UDim2.new(1, 0, 0, 20)
	for n, v in Vehicles.FLEET do
		local b = Theme.button(side, `Fleet_{v.id}`, Theme.colors.panelLight)
		b.LayoutOrder = 13 + n
		b.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
		b.TextSize = 13
		b.TextWrapped = true
		b.Activated:Connect(function()
			local state = ClientState.get()
			local vehicle = state and (state :: any).vehicle
			if vehicle and vehicle.owned and vehicle.owned[v.id] then
				if vehicle.active ~= v.id then
					Net.fire("SelectVehicle", v.id)
				end
			else
				Net.fire("BuyVehicle", v.id)
			end
		end)
		fleetButtons[v.id] = b
	end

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
	if panel then
		Modal.register(panel)
	end
end

function SupplyController.start()
	HudController.setSupplyToggle(SupplyController.toggle)
	ClientState.subscribe(function()
		syncedAt = os.clock()
		-- Fechado não redesenha: abrir já monta a tela com o estado atual.
		if panel.Visible then
			render()
		end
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
