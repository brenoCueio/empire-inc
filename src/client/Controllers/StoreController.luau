--!strict
--[[
	StoreController: a loja do jogador (V0.3).

	- Painel "Minha loja" (botão 🏪 do menu): abrir/fechar, o que falta para
	  abrir, nota, clientes, vendas, faturamento, despesas e lucro, repor tudo
	  e atalho para o fornecedor. Lista de expositores com o que cada um tem.
	- Em cada expositor do próprio território: etiqueta com produto e unidades
	  e um ProximityPrompt "Repor" que abre a escolha de produto.
	Só envia intenções (ShopOpen, RestockAll, StockShelf); o servidor valida.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Territory = require(script.Parent.Parent.Territory)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)

local StoreController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local title: TextLabel
local status: TextLabel
local openButton: TextButton
local reqLabel: TextLabel
local statsLabel: TextLabel
local moneyLabel: TextLabel
local restockButton: TextButton
local supplyButton: TextButton
local closeButton: TextButton
local shelfTab: TextButton
local priceTab: TextButton
local shelfList: ScrollingFrame
local priceList: ScrollingFrame
local showPrices = false

local picker: Frame
local pickerTitle: TextLabel
local pickerList: Frame
local pickerClose: TextButton
local pickerPid: string? = nil

local watched: Instance? = nil
local connections: { RBXScriptConnection } = {}

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(n: number): string
	return Format.money(n, ClientState.locale())
end

local function productLabel(id: string?): string
	local p = id and Products.get(id)
	if not p then
		return t("store.empty")
	end
	return `{p.icon} {t(`product.{p.id}`)}`
end

-- ----------------------------------------------------------------- escolha

local function displayKind(pid: string): string?
	local entry = Territory.layout()[pid]
	local d = entry and Store.DISPLAYS[entry.i]
	return d and d.kind
end

local function openPicker(pid: string)
	local state = ClientState.get()
	local shop = state and state.shop
	local kind = displayKind(pid)
	if not shop or not kind then
		return
	end
	pickerPid = pid
	for _, c in pickerList:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local n = 0
	for _, p in Products.LIST do
		local boxes = shop.stock[p.id] or 0
		if boxes > 0 and Store.ACCEPTS[kind][p.display] then
			n += 1
			local b = Theme.button(pickerList, p.id, Theme.colors.action)
			b.LayoutOrder = n
			b.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
			b.TextSize = 15
			b.Text = t("store.pickLine", { name = productLabel(p.id), boxes = boxes })
			b.Activated:Connect(function()
				if pickerPid then
					Net.fire("StockShelf", pickerPid, p.id)
				end
				picker.Visible = false
			end)
		end
	end
	if n == 0 then
		local l = Theme.label(pickerList, "None", 14, Theme.fonts.body, Theme.colors.textMuted)
		l.Size = UDim2.fromScale(1, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.Text = t(if kind == "fridge" then "store.noStockFridge" else "store.noStockShelf")
	end
	pickerTitle.Text = t("store.pickTitle")
	pickerClose.Text = t("common.close")
	picker.Visible = true
end

-- ----------------------------------------------------------------- expositores no mundo

local function decorate(model: Instance)
	if not model:IsA("Model") or not Store.DISPLAYS[model:GetAttribute("ItemId") :: any] then
		return
	end
	local pid = model:GetAttribute("Pid")
	if type(pid) ~= "string" or model:FindFirstChild("ShelfTag") then
		return
	end
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	if not anchor then
		return
	end
	local tag = Instance.new("BillboardGui")
	tag.Name = "ShelfTag"
	tag.Size = UDim2.fromOffset(150, 30)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 4, 0)
	tag.MaxDistance = 45
	tag.AlwaysOnTop = false
	tag.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Theme.colors.background
	label.BackgroundTransparency = 0.25
	label.Font = Theme.fonts.bold
	label.TextScaled = true
	label.TextColor3 = Theme.colors.text
	label.Parent = tag
	Theme.corner(label, 8)
	tag.Parent = model
	local function refresh()
		local productId = model:GetAttribute("Product")
		local units: number = (model:GetAttribute("Units") :: number?) or 0
		if type(productId) == "string" and productId ~= "" then
			label.Text = `{productLabel(productId)} · {units}`
			label.TextColor3 = if units > 0 then Theme.colors.text else Theme.colors.negative
		else
			label.Text = t("store.emptyShelf")
			label.TextColor3 = Theme.colors.textMuted
		end
	end
	refresh()
	model:GetAttributeChangedSignal("Units"):Connect(refresh)
	model:GetAttributeChangedSignal("Product"):Connect(refresh)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Restock"
	prompt.ActionText = t("store.restock")
	prompt.ObjectText = t("store.display")
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	prompt.Triggered:Connect(function()
		if Mode.get() == "play" then
			openPicker(pid)
		end
	end)
end

local function watch()
	local items = Territory.items()
	if items == watched then
		return
	end
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	watched = items
	if not items then
		return
	end
	for _, model in items:GetChildren() do
		decorate(model)
	end
	table.insert(
		connections,
		items.ChildAdded:Connect(function(model)
			task.defer(decorate, model)
		end)
	)
end

-- ----------------------------------------------------------------- painel

local function render()
	if not panel then
		return
	end
	local state = ClientState.get()
	local store = state and state.store
	title.Text = t("store.title")
	restockButton.Text = t("store.restockAll")
	supplyButton.Text = t("store.buyGoods")
	closeButton.Text = t("common.close")
	shelfTab.Text = t("store.displays")
	priceTab.Text = t("store.prices")
	shelfTab.BackgroundColor3 = if showPrices then Theme.colors.panelLight else Theme.colors.gold
	priceTab.BackgroundColor3 = if showPrices then Theme.colors.gold else Theme.colors.panelLight
	shelfList.Visible = not showPrices
	priceList.Visible = showPrices
	if not state or not store then
		return
	end
	status.Text =
		`{t(if store.open then "store.isOpen" else "store.isClosed")}   ·   {t("store.level", {
			level = store.level,
			xp = store.xp,
			next = store.xpNext,
		})}`
	status.TextColor3 = if store.open then Theme.colors.positive else Theme.colors.negative
	openButton.Text = t(if store.open then "store.close" else "store.open")
	openButton.BackgroundColor3 = if store.open
		then Theme.colors.panelLight
		else Theme.colors.action
	local function mark(ok: boolean): string
		return if ok then "✅" else "❌"
	end
	reqLabel.Text = `{mark(store.req.door)} {t("store.req.door")}   {mark(store.req.checkout)} {t(
		"store.req.checkout"
	)}   {mark(store.req.stocked)} {t("store.req.stocked")}`
	local rating = if store.ratings > 0 then string.format("%.1f", store.rating) else "—"
	statsLabel.Text = t("store.stats", {
		rating = rating,
		ratings = store.ratings,
		customers = store.customers,
		queue = store.queue,
		arrivals = string.format("%.1f", store.arrivals),
		sales = store.stats.sales,
		units = store.stats.units,
		lost = store.stats.lost,
	})
	local b = state.businesses[Products.BUSINESS_ID]
	if b then
		moneyLabel.Text = t("store.money", {
			revenue = money(b.revenue),
			expenses = money(b.expenses),
			profit = money(b.revenue - b.expenses),
			cash = money(b.cash),
			upkeep = money(store.upkeep),
		})
	end
	for _, c in shelfList:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	-- Preços por produto.
	for _, c in priceList:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	for n, p in Products.LIST do
		local info = store.prices[p.id]
		if info then
			local row = Instance.new("Frame")
			row.Name = p.id
			row.LayoutOrder = n
			row.BackgroundColor3 = Theme.colors.panel
			row.Size = UDim2.new(1, -6, 0, 40)
			Theme.corner(row, 8)
			row.Parent = priceList
			local label = Theme.label(row, "Text", 14, Theme.fonts.body)
			label.Position = UDim2.fromOffset(10, 0)
			label.Size = UDim2.new(1, -200, 1, 0)
			label.TextWrapped = false
			label.TextTruncate = Enum.TextTruncate.AtEnd
			local sign = if info.pct > 0 then "+" else ""
			label.Text = `{productLabel(p.id)}: {money(info.price)} ({sign}{info.pct}%)`
			label.TextColor3 = if info.pct > Store.EXPENSIVE_PCT
				then Theme.colors.negative
				elseif info.pct < 0 then Theme.colors.positive
				else Theme.colors.text
			for k, delta in { -Store.PRICE_STEP_PCT, Store.PRICE_STEP_PCT } do
				local step =
					Theme.button(row, if delta < 0 then "Down" else "Up", Theme.colors.panelLight)
				step.AnchorPoint = Vector2.new(1, 0.5)
				step.Position = UDim2.new(1, if k == 1 then -96 else -4, 0.5, 0)
				step.Size = UDim2.fromOffset(88, 32)
				step.TextSize = 16
				step.Text = if delta < 0 then "−5%" else "+5%"
				local target = info.pct + delta
				local allowed = target >= Store.PRICE_MIN_PCT and target <= Store.PRICE_MAX_PCT
				step.AutoButtonColor = allowed
				step.TextTransparency = if allowed then 0 else 0.6
				step.Activated:Connect(function()
					if allowed then
						Net.fire("SetPrice", p.id, target)
					end
				end)
			end
		end
	end
	for n, s in store.shelves do
		local row = Instance.new("Frame")
		row.Name = s.pid
		row.LayoutOrder = n
		row.BackgroundColor3 = Theme.colors.panel
		row.Size = UDim2.new(1, -6, 0, 40)
		Theme.corner(row, 8)
		row.Parent = shelfList
		local label = Theme.label(row, "Text", 14, Theme.fonts.body)
		label.Position = UDim2.fromOffset(10, 0)
		label.Size = UDim2.new(1, -120, 1, 0)
		label.TextWrapped = false
		label.TextTruncate = Enum.TextTruncate.AtEnd
		local kind = t(`store.kind.{s.kind}`)
		label.Text = `{kind}: {productLabel(s.p)} ({s.u}/{s.capacity})`
		local button = Theme.button(row, "Restock", Theme.colors.actionDark)
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -4, 0.5, 0)
		button.Size = UDim2.fromOffset(100, 32)
		button.TextSize = 13
		button.Text = t("store.restock")
		button.Activated:Connect(function()
			openPicker(s.pid)
		end)
	end
end

local function buildGui(parent: Instance)
	gui = Instance.new("ScreenGui")
	gui.Name = "EmpireStore"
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
	panel.Size = UDim2.fromOffset(780, 560)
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
		local k = math.clamp(math.min(size.X / 900, size.Y / 640), if touch then 0.8 else 0.6, 1.1)
		scale.Scale = k
		panel.Size =
			UDim2.fromOffset(math.min(780, size.X / k - 16), math.min(560, size.Y / k - 16))
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(rescale)

	title = Theme.label(panel, "Title", 22, Theme.fonts.title, Theme.colors.gold)
	title.Size = UDim2.new(0.5, 0, 0, 28)
	status = Theme.label(panel, "Status", 18, Theme.fonts.bold)
	status.Position = UDim2.fromOffset(0, 30)
	status.Size = UDim2.new(0.5, 0, 0, 24)

	openButton = Theme.button(panel, "Open", Theme.colors.action)
	openButton.AnchorPoint = Vector2.new(1, 0)
	openButton.Position = UDim2.new(1, -130, 0, 0)
	openButton.Size = UDim2.fromOffset(180, 52)
	openButton.TextSize = 18
	openButton.Activated:Connect(function()
		local state = ClientState.get()
		local store = state and state.store
		Net.fire("ShopOpen", not (store and store.open))
	end)
	closeButton = Theme.button(panel, "Close", Theme.colors.panelLight)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.fromScale(1, 0)
	closeButton.Size = UDim2.fromOffset(120, 52)
	closeButton.Activated:Connect(function()
		panel.Visible = false
		picker.Visible = false
		HudController.setFocus(false)
	end)

	reqLabel = Theme.label(panel, "Requirements", 14, Theme.fonts.bold)
	reqLabel.Position = UDim2.fromOffset(0, 62)
	reqLabel.Size = UDim2.new(1, 0, 0, 22)

	statsLabel = Theme.label(panel, "Stats", 14, Theme.fonts.body)
	statsLabel.Position = UDim2.fromOffset(0, 90)
	statsLabel.Size = UDim2.new(1, 0, 0, 40)

	moneyLabel = Theme.label(panel, "Money", 15, Theme.fonts.bold, Theme.colors.positive)
	moneyLabel.Position = UDim2.fromOffset(0, 134)
	moneyLabel.Size = UDim2.new(1, 0, 0, 40)

	restockButton = Theme.button(panel, "RestockAll", Theme.colors.action)
	restockButton.Position = UDim2.fromOffset(0, 180)
	restockButton.Size = UDim2.new(0.5, -4, 0, Theme.TOUCH_MIN)
	restockButton.Activated:Connect(function()
		Net.fire("RestockAll")
	end)
	supplyButton = Theme.button(panel, "Supply", Theme.colors.actionDark)
	supplyButton.AnchorPoint = Vector2.new(1, 0)
	supplyButton.Position = UDim2.new(1, 0, 0, 180)
	supplyButton.Size = UDim2.new(0.5, -4, 0, Theme.TOUCH_MIN)
	supplyButton.Activated:Connect(function()
		panel.Visible = false
		picker.Visible = false
		HudController.setFocus(false)
		HudController.openSupply()
	end)

	shelfTab = Theme.button(panel, "ShelfTab", Theme.colors.gold)
	shelfTab.Position = UDim2.fromOffset(0, 230)
	shelfTab.Size = UDim2.fromOffset(170, 26)
	shelfTab.TextSize = 14
	shelfTab.Activated:Connect(function()
		showPrices = false
		render()
	end)
	priceTab = Theme.button(panel, "PriceTab", Theme.colors.panelLight)
	priceTab.Position = UDim2.fromOffset(176, 230)
	priceTab.Size = UDim2.fromOffset(170, 26)
	priceTab.TextSize = 14
	priceTab.Activated:Connect(function()
		showPrices = true
		render()
	end)

	shelfList = Instance.new("ScrollingFrame")
	shelfList.Name = "Shelves"
	shelfList.Position = UDim2.fromOffset(0, 258)
	shelfList.Size = UDim2.new(1, 0, 1, -258)
	shelfList.BackgroundTransparency = 1
	shelfList.BorderSizePixel = 0
	shelfList.ScrollBarThickness = 5
	shelfList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	shelfList.CanvasSize = UDim2.new()
	shelfList.Parent = panel
	local sl = Instance.new("UIListLayout")
	sl.SortOrder = Enum.SortOrder.LayoutOrder
	sl.Padding = UDim.new(0, 4)
	sl.Parent = shelfList

	priceList = shelfList:Clone()
	priceList.Name = "Prices"
	priceList.Visible = false
	priceList.Parent = panel

	-- Escolha de produto para um expositor.
	picker = Instance.new("Frame")
	picker.Name = "Picker"
	picker.AnchorPoint = Vector2.new(0.5, 0.5)
	picker.Position = UDim2.fromScale(0.5, 0.5)
	picker.Size = UDim2.fromOffset(340, 0)
	picker.AutomaticSize = Enum.AutomaticSize.Y
	picker.BackgroundColor3 = Theme.colors.background
	picker.Visible = false
	picker.ZIndex = 10
	Theme.corner(picker, 14)
	Theme.stroke(picker)
	Theme.padding(picker, 12)
	picker.Parent = gui
	local pl = Instance.new("UIListLayout")
	pl.SortOrder = Enum.SortOrder.LayoutOrder
	pl.Padding = UDim.new(0, 6)
	pl.Parent = picker
	pickerTitle = Theme.label(picker, "Title", 18, Theme.fonts.title, Theme.colors.gold)
	pickerTitle.LayoutOrder = 1
	pickerTitle.Size = UDim2.new(1, 0, 0, 24)
	pickerList = Instance.new("Frame")
	pickerList.Name = "List"
	pickerList.LayoutOrder = 2
	pickerList.BackgroundTransparency = 1
	pickerList.Size = UDim2.fromScale(1, 0)
	pickerList.AutomaticSize = Enum.AutomaticSize.Y
	pickerList.Parent = picker
	local pll = Instance.new("UIListLayout")
	pll.SortOrder = Enum.SortOrder.LayoutOrder
	pll.Padding = UDim.new(0, 4)
	pll.Parent = pickerList
	pickerClose = Theme.button(picker, "Close", Theme.colors.panelLight)
	pickerClose.LayoutOrder = 3
	pickerClose.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	pickerClose.Activated:Connect(function()
		picker.Visible = false
	end)

	gui.Parent = parent
end

function StoreController.toggle()
	panel.Visible = not panel.Visible
	picker.Visible = false
	if panel.Visible then
		Mode.set("play")
		render()
	end
	HudController.setFocus(panel.Visible)
end

function StoreController.init()
	buildGui(player:WaitForChild("PlayerGui"))
end

function StoreController.start()
	HudController.setStoreToggle(StoreController.toggle)
	ClientState.subscribe(function()
		watch()
		if panel.Visible then
			render()
		end
	end)
	Mode.subscribe(function(mode)
		if mode ~= "play" and panel.Visible then
			panel.Visible = false
			picker.Visible = false
			HudController.setFocus(false)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(3)
			watch()
		end
	end)
end

return StoreController
