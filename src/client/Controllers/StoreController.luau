--!strict
--[[
	StoreController: a loja do jogador (V0.3).

	- Painel "Minha loja" (botão 🏪 do menu): abrir/fechar, o que falta para
	  abrir, nota, clientes, vendas, faturamento, despesas e lucro, repor tudo
	  e atalho para o fornecedor. Lista de expositores com o que cada um tem.
	- Em cada expositor do próprio território: etiqueta com produto e unidades
	  e um ProximityPrompt "Repor" que abre a escolha de produto.
	- Caixas físicas: aviso na área de recebimento (pegar caixa), nos
	  porta-paletes (guardar / pegar) e nos expositores (repor com a caixa da
	  mão). Aba de funcionários (contratar / demitir).
	Só envia intenções; o servidor confere distância, estoque e saldo.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PromptText = require(ReplicatedStorage.Shared.Logic.PromptText)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local GoodsBuild = require(ReplicatedStorage.Shared.Build.GoodsBuild)
local StockLogic = require(ReplicatedStorage.Shared.Logic.StockLogic)
local Bakery = require(ReplicatedStorage.Shared.Config.Bakery)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local UniformLogic = require(ReplicatedStorage.Shared.Logic.UniformLogic)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.ShopLogic)
local BrandLogic = require(ReplicatedStorage.Shared.Logic.BrandLogic)
local CampaignLogic = require(ReplicatedStorage.Shared.Logic.CampaignLogic)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Modal = require(script.Parent.Parent.Modal)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Territory = require(script.Parent.Parent.Territory)
local HelpButton = require(script.Parent.Parent.UI.HelpButton)
local Theme = require(script.Parent.Parent.UI.Theme)
local Tile = require(script.Parent.Parent.UI.Tile)
local HudController = require(script.Parent.HudController)

local StoreController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local title: TextLabel
local status: TextLabel
local openButton: TextButton
local reqLabel: TextLabel
local tiles: { Tile.Tile } = {}
local body: Frame -- abas e listas; desce quando falta algo para abrir
local staffTab: TextButton
local supplyButton: TextButton
local closeButton: TextButton
local shelfTab: TextButton
local priceTab: TextButton
local shelfList: ScrollingFrame
local priceList: ScrollingFrame
local showPrices = false
local showBrand = false
local brandTab: TextButton
local machineTab: TextButton
local openMachines: (() -> ())? = nil
local openMenu: ((pid: string) -> ())? = nil -- RecipeMenuController
local openOven: ((pid: string) -> ())? = nil -- OvenController
local brandPane: ScrollingFrame
local brandTitle: TextLabel
local brandHint: TextLabel
local brandBox: TextBox
local brandSave: TextButton
local brandCurrent: TextLabel
local brandSwatches: { TextButton } = {}
local brandColor = 1
local campaignTitle: TextLabel
local campaignButtons: { [string]: TextButton } = {}
local showStaff = false
local staffList: ScrollingFrame
local dropGui: ScreenGui

local picker: Frame
local pickerTitle: TextLabel
local pickerList: Frame
local pickerClose: TextButton

local watched: Instance? = nil
local connections: { RBXScriptConnection } = {}

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(n: number): string
	return Format.money(n, ClientState.locale())
end

-- Placas e avisos criados no mundo, refeitos quando o idioma muda.
local tagRefreshers: { [Instance]: () -> () } = {}
local promptRefreshers: { [Instance]: () -> () } = {}
local lastLocale: string? = nil
ClientState.subscribe(function(state: any)
	if state.locale ~= lastLocale then
		local first = lastLocale == nil
		lastLocale = state.locale
		if not first then
			for _, fn in tagRefreshers do
				task.spawn(fn)
			end
			for _, fn in promptRefreshers do
				task.spawn(fn)
			end
		end
	end
end)

local function productLabel(id: string?): string
	local p = id and Products.get(id)
	if not p then
		return t("store.empty")
	end
	return `{p.icon} {t(`product.{p.id}`)}`
end

-- ----------------------------------------------------------------- escolha

-- Lista de produtos com caixas para escolher; onPick(productId).
local function openPicker(
	titleKey: string,
	counts: { [string]: number },
	filter: ((any) -> boolean)?,
	onPick: (string) -> ()
)
	for _, c in pickerList:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local n = 0
	for _, p in Products.LIST do
		local boxes = counts[p.id] or 0
		if boxes > 0 and (not filter or filter(p)) then
			n += 1
			local b = Theme.button(pickerList, p.id, Theme.colors.action)
			b.LayoutOrder = n
			b.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
			b.TextSize = 15
			b.Text = t("store.pickLine", { name = productLabel(p.id), boxes = boxes })
			b.Activated:Connect(function()
				picker.Visible = false
				onPick(p.id)
			end)
		end
	end
	if n == 0 then
		local l = Theme.label(pickerList, "None", 14, Theme.fonts.body, Theme.colors.textMuted)
		l.Size = UDim2.fromScale(1, 0)
		l.AutomaticSize = Enum.AutomaticSize.Y
		l.Text = t("store.nothingHere")
	end
	pickerTitle.Text = t(titleKey)
	pickerClose.Text = t("common.close")
	picker.Visible = true
end

-- Escolher o produto fixo de um expositor (todos os compatíveis, com ou sem caixas).
local function openAssign(pid: string, kind: string)
	for _, c in pickerList:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local function option(order: number, text: string, productId: string)
		local b = Theme.button(pickerList, "Opt" .. order, Theme.colors.action)
		b.LayoutOrder = order
		b.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
		b.TextSize = 15
		b.Text = text
		b.Activated:Connect(function()
			picker.Visible = false
			Net.fire("SetDisplayProduct", pid, productId)
		end)
	end
	option(0, t("store.assignAny"), "")
	local n = 0
	for _, p in Products.LIST do
		if ShopLogic.accepts(kind, p, Store) then
			n += 1
			option(n, productLabel(p.id), p.id)
		end
	end
	pickerTitle.Text = t("store.assignTitle")
	pickerClose.Text = t("common.close")
	picker.Visible = true
end

local function carrying(): boolean
	local character = player.Character
	return character ~= nil and character:GetAttribute("Carrying") == true
end

-- Aviso nos porta-paletes: com caixa na mão guarda; sem, escolhe o que pegar.
local function onStorage(pid: string)
	if carrying() then
		Net.fire("StoreBox", pid)
		return
	end
	local state = ClientState.get()
	local shop = state and state.shop
	if shop then
		-- Caixa aberta (sobra) conta como uma caixa para escolher.
		local counts = table.clone(shop.stock)
		for id, units in (shop :: any).partial or {} do
			if units > 0 then
				counts[id] = (counts[id] or 0) + 1
			end
		end
		openPicker("store.pickStorage", counts, nil, function(productId)
			Net.fire("TakeBox", "storage", productId, pid)
		end)
	end
end

-- Aviso da área de recebimento da doca.
local function onDock()
	if carrying() then
		HudController.toast(t("notify.carry.hands_full"))
		return
	end
	local state = ClientState.get()
	local shop = state and (state.shop :: any)
	if not shop then
		return
	end
	-- Caixas abertas (compra por unidade) também esperam na doca.
	local dock: { [string]: number } = table.clone(shop.dock)
	for id, units in shop.dockOpen or {} do
		if units > 0 then
			dock[id] = (dock[id] or 0) + 1
		end
	end
	local only: string? = nil
	local kinds = 0
	for id, n in dock do
		if n > 0 then
			kinds += 1
			only = id
		end
	end
	if kinds == 1 and only then
		Net.fire("TakeBox", "dock", only)
	else
		openPicker("store.pickDock", dock, nil, function(productId)
			Net.fire("TakeBox", "dock", productId)
		end)
	end
end

-- ----------------------------------------------------------------- expositores no mundo

-- Expositores com modelo da Creator Store (geladeira de bebidas, gôndola...)
-- trazem produtos fixos dentro. Eles somem conforme o estoque cai e todos
-- somem com o expositor vazio (só visual, neste cliente). "Mercadoria" = peça
-- pequena perto do volume do móvel, sem etiqueta de texto.
local goodsCache: { [Model]: { BasePart } } = setmetatable({}, { __mode = "k" }) :: any
local function goodsOf(model: Model): { BasePart }
	local cached = goodsCache[model]
	if cached then
		return cached
	end
	local list: { BasePart } = {}
	local asset = model:FindFirstChild("Asset")
	if asset then
		local _, size = (asset :: Model):GetBoundingBox()
		for _, d in GoodsBuild.assetGoods(asset, size) do
			d:SetAttribute("GoodsAlpha", d.Transparency)
			table.insert(list, d)
		end
		-- De cima para baixo: o que sobra fica nas prateleiras de baixo.
		table.sort(list, function(a: BasePart, b: BasePart): boolean
			return a.Position.Y > b.Position.Y
		end)
	end
	goodsCache[model] = list
	return list
end

local function showGoods(model: Model, units: number, capacity: number)
	local list = goodsOf(model)
	if #list == 0 then
		return
	end
	local fill = if capacity > 0 then math.clamp(units / capacity, 0, 1) else 0
	local visible = if units <= 0 then 0 else math.max(1, math.ceil(#list * fill))
	-- GoodsController desenha a mercadoria unidade por unidade: a do asset some.
	if model:GetAttribute("OwnGoods") == true then
		visible = 0
	end
	local hidden = #list - visible
	for i, part in list do
		local alpha = part:GetAttribute("GoodsAlpha")
		part.Transparency = if i <= hidden
			then 1
			else (if type(alpha) == "number" then alpha else 0)
	end
end

local decorate: (Instance) -> ()
-- Com StreamingEnabled as peças chegam depois do modelo (e podem sair e
-- voltar): toda peça nova tenta decorar de novo. As verificações de "já tem
-- aviso" deixam isso barato.
local watchedModels: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local function watchParts(model: Instance)
	if watchedModels[model] then
		return
	end
	watchedModels[model] = true
	model.DescendantAdded:Connect(function(d)
		if d:IsA("BasePart") then
			-- Lista de mercadoria do modelo importado: refeita com a peça nova.
			goodsCache[model :: any] = nil
			task.defer(decorate, model)
		end
	end)
end

-- Etiqueta do rack (12.4): endereço e o que está guardado, legível de perto.
-- Atributos do servidor: Address ("A-01-02") e Contents ("p:caixas:aberta;...").
local ZONE_KEY = { dry = "store.zone.dry", cold = "store.zone.cold", frozen = "store.zone.frozen" }

local function rackTag(model: Model, anchor: BasePart)
	local tag = Instance.new("BillboardGui")
	tag.Name = "RackTag"
	tag.Size = UDim2.fromOffset(220, 96)
	tag.StudsOffsetWorldSpace = Vector3.new(0, model:GetExtentsSize().Y + 1.6, 0)
	tag.MaxDistance = 18
	tag.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = Theme.colors.background
	label.BackgroundTransparency = 0.2
	label.Font = Theme.fonts.body
	label.TextSize = 14
	label.TextWrapped = true
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.TextColor3 = Theme.colors.text
	label.Parent = tag
	Theme.corner(label, 8)
	Theme.padding(label, 6)
	tag.Parent = model
	local function refresh()
		local address = model:GetAttribute("Address")
		local contents = model:GetAttribute("Contents")
		if type(address) ~= "string" then
			label.Text = ""
			tag.Enabled = false
			return
		end
		tag.Enabled = true
		local c, r = string.match(address, "^A%-(%d+)%-(%d+)$")
		local lines = { t("store.rackAddress", { corridor = c or "?", rack = r or "?" }) }
		if type(contents) == "string" and contents ~= "" then
			for entry in string.gmatch(contents, "[^;]+") do
				local id, n, open = string.match(entry, "^([^:]+):(%d+):(%d+)$")
				if id then
					local product = Products.get(id)
					local zone = ZONE_KEY[StockLogic.zoneOf(product)]
					local text = t("store.rackLine", { product = productLabel(id), boxes = n })
					local openUnits = tonumber(open)
					if openUnits and openUnits > 0 then
						text ..= " " .. t("store.rackOpen", { units = open })
					end
					if zone ~= ZONE_KEY.dry then
						text ..= ` ({t(zone)})`
					end
					table.insert(lines, text)
				end
			end
		else
			table.insert(lines, t("store.rackEmpty"))
		end
		label.Text = table.concat(lines, "\n")
		tag.Size = UDim2.fromOffset(220, 26 + 18 * #lines)
	end
	refresh()
	local c1 = model:GetAttributeChangedSignal("Address"):Connect(refresh)
	local c2 = model:GetAttributeChangedSignal("Contents"):Connect(refresh)
	tagRefreshers[tag] = refresh
	tag.Destroying:Connect(function()
		c1:Disconnect()
		c2:Disconnect()
		tagRefreshers[tag] = nil
	end)
end

function decorate(model: Instance)
	local itemId = model:GetAttribute("ItemId") :: any
	if
		model:IsA("Model")
		and (
			Products.STORAGE[itemId]
			or Store.DISPLAYS[itemId]
			or Store.STATIONS[itemId]
			or Bakery.OVENS[itemId]
		)
	then
		watchParts(model)
	end
	if model:IsA("Model") and Products.STORAGE[itemId] then
		local pid = model:GetAttribute("Pid")
		local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
		if anchor and not model:FindFirstChild("RackTag") then
			rackTag(model, anchor)
		end
		if type(pid) == "string" and anchor and not anchor:FindFirstChild("Storage") then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "Storage"
			PromptText.set(prompt, "store.storageAction", "store.storage")
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.MaxActivationDistance = 10
			prompt.RequiresLineOfSight = false
			prompt.Parent = anchor
			prompt.Triggered:Connect(function()
				if Mode.get() == "play" then
					onStorage(pid)
				end
			end)
		end
		return
	end
	local isStation = Store.STATIONS[itemId] ~= nil
	local isOven = Bakery.OVENS[itemId] ~= nil
	if not model:IsA("Model") or not (Store.DISPLAYS[itemId] or isStation or isOven) then
		return
	end
	local pid = model:GetAttribute("Pid")
	local anchor = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart")
	-- Já decorado nesta peça? (o aviso vive na peça; se ela saiu do streaming
	-- e voltou, decora de novo.)
	if type(pid) ~= "string" or not anchor or anchor:FindFirstChild("Restock") then
		return
	end
	local oldTag = model:FindFirstChild("ShelfTag")
	if oldTag then
		oldTag:Destroy()
	end
	local tag = Instance.new("BillboardGui")
	tag.Name = "ShelfTag"
	tag.Size = if (Store.DISPLAYS[itemId] and Store.DISPLAYS[itemId].sections or 1) > 1
		then UDim2.fromOffset(260, 30)
		else UDim2.fromOffset(150, 30)
	local height = model:GetExtentsSize().Y
	tag.StudsOffsetWorldSpace = Vector3.new(0, height + 0.85, 0)
	tag.MaxDistance = 24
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
		-- Gôndola com 2 seções: as duas na mesma placa.
		local product2 = model:GetAttribute("Product2")
		local units2: number = (model:GetAttribute("Units2") :: number?) or 0
		if type(product2) == "string" and product2 ~= "" then
			local first = if type(productId) == "string" and productId ~= ""
				then `{productLabel(productId)} · {units}`
				else t("store.emptyShelf")
			label.Text = `{first} | {productLabel(product2)} · {units2}`
			label.TextColor3 = Theme.colors.text
		elseif type(productId) == "string" and productId ~= "" then
			-- Unidades nas cestas dos clientes já saíram da prateleira.
			local held: number = (model:GetAttribute("Held") :: number?) or 0
			label.Text = if held > 0
				then `{productLabel(productId)} · {units - held} ({t(
					"store.inBaskets",
					{ n = held }
				)})`
				else `{productLabel(productId)} · {units}`
			label.TextColor3 = if units > 0 then Theme.colors.text else Theme.colors.negative
		else
			label.Text = if isStation then t("store.stationEmpty") else t("store.emptyShelf")
			label.TextColor3 = Theme.colors.textMuted
		end
		-- Forno: a fornada vem antes dos kits de pratos.
		local oven = model:GetAttribute("OvenState")
		local state, recipe =
			string.match(if type(oven) == "string" then oven else "", "^(%a+):(.+)$")
		if isOven and state and recipe then
			label.Text = t(`oven.tag.{state}`, { name = productLabel(recipe) })
			label.TextColor3 = if state == "ready" then Theme.colors.positive else Theme.colors.gold
		elseif isOven and (productId == nil or productId == "") then
			label.Text = t("oven.tag.idle")
		end
		-- Brasa acesa enquanto assa.
		if isOven then
			local glow = anchor:FindFirstChild("OvenGlow") :: PointLight?
			if not glow then
				local light = Instance.new("PointLight")
				light.Name = "OvenGlow"
				light.Color = Color3.fromRGB(255, 140, 50)
				light.Range = 10
				light.Brightness = 2
				light.Shadows = false
				light.Parent = anchor
				glow = light
			end
			(glow :: PointLight).Enabled = state == "bake"
		end
	end
	local spec = Store.DISPLAYS[itemId]
	local function refreshGoods()
		if spec then
			local u1: number = (model:GetAttribute("Units") :: number?) or 0
			local u2: number = (model:GetAttribute("Units2") :: number?) or 0
			showGoods(model, u1 + u2, spec.units)
		end
	end
	local plain = refresh
	refresh = function()
		plain()
		refreshGoods()
	end
	refresh()
	local c1 = model:GetAttributeChangedSignal("Units"):Connect(refresh)
	local c2 = model:GetAttributeChangedSignal("Product"):Connect(refresh)
	local c3 = model:GetAttributeChangedSignal("Product2"):Connect(refresh)
	local c4 = model:GetAttributeChangedSignal("Units2"):Connect(refresh)
	local c5 = model:GetAttributeChangedSignal("OwnGoods"):Connect(refreshGoods)
	local c6 = model:GetAttributeChangedSignal("Held"):Connect(refresh)
	local c7 = model:GetAttributeChangedSignal("OvenState"):Connect(refresh)
	-- Troca de idioma refaz a placa (QA: ficava no idioma de quando nasceu).
	tagRefreshers[tag] = refresh
	tag.Destroying:Connect(function()
		c1:Disconnect()
		c2:Disconnect()
		c3:Disconnect()
		c4:Disconnect()
		c5:Disconnect()
		c6:Disconnect()
		c7:Disconnect()
		tagRefreshers[tag] = nil
	end)

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Restock"
	local function promptText()
		PromptText.set(
			prompt,
			if isStation
				then "store.restockOrMenu"
				elseif isOven then "oven.action"
				else "store.restock",
			if isStation then "store.station" elseif isOven then "oven.name" else "store.display"
		)
	end
	promptText()
	promptRefreshers[prompt] = promptText
	prompt.Destroying:Connect(function()
		promptRefreshers[prompt] = nil
	end)
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	prompt.Triggered:Connect(function()
		if Mode.get() ~= "play" then
			return
		end
		if carrying() then
			Net.fire("FillShelf", pid)
		elseif isStation and openMenu then
			openMenu(pid)
		elseif isOven and openOven then
			openOven(pid)
		else
			HudController.toast(t("notify.carry.needBox"))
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

local TILES_Y = 62 -- indicadores, logo abaixo do título

local function render()
	if not panel then
		return
	end
	local state = ClientState.get()
	local store = state and state.store
	title.Text = t("store.title")
	staffTab.Text = t("store.staffShort")
	staffTab.BackgroundColor3 = if showStaff and not showBrand
		then Theme.colors.gold
		else Theme.colors.panelLight
	supplyButton.Text = t("store.buyGoods")
	closeButton.Text = t("common.close")
	shelfTab.Text = t("store.displays")
	priceTab.Text = t("store.prices")
	shelfTab.BackgroundColor3 = if showPrices
			or showStaff
			or showBrand
		then Theme.colors.panelLight
		else Theme.colors.gold
	priceTab.BackgroundColor3 = if showPrices and not showBrand
		then Theme.colors.gold
		else Theme.colors.panelLight
	brandTab.Text = t("store.brandTab")
	machineTab.Text = t("machine.title")
	brandTab.BackgroundColor3 = if showBrand then Theme.colors.gold else Theme.colors.panelLight
	shelfList.Visible = not showPrices and not showStaff and not showBrand
	priceList.Visible = showPrices and not showStaff and not showBrand
	staffList.Visible = showStaff and not showBrand
	brandPane.Visible = showBrand
	brandTitle.Text = t("brand.title")
	brandHint.Text = t("brand.hint")
	brandBox.PlaceholderText = t("brand.placeholder")
	brandSave.Text = t("brand.save")
	local brand = state and (state :: any).brand
	brandCurrent.Text = if brand then t("brand.current", { name = brand.n }) else t("brand.none")
	for n, b in brandSwatches do
		b.Text = if n == brandColor then "✓" else ""
	end
	local shopState = state and (state :: any).shop
	local campaigns = shopState and shopState.campaigns or {}
	campaignTitle.Text = t("campaign.title", {
		pct = math.floor(((shopState and shopState.boost or 1) - 1) * 100 + 0.5),
	})
	local level = store and store.level or 1
	local now = workspace:GetServerTimeNow()
	for _, c in CampaignLogic.LIST do
		local b = campaignButtons[c.id]
		local ends = campaigns[c.id]
		if ends and ends > now then
			b.Text = t("campaign.active", {
				name = t(`campaign.{c.id}`),
				min = math.ceil((ends - now) / 60),
			})
			b.BackgroundColor3 = Theme.colors.gold
		else
			b.Text = t("campaign.offer", {
				name = t(`campaign.{c.id}`),
				amount = Format.money(c.cost, ClientState.locale()),
				min = c.seconds // 60,
				pct = math.floor(c.boost * 100 + 0.5),
				level = c.level,
			})
			b.BackgroundColor3 = if level >= c.level
				then Theme.colors.actionDark
				else Theme.colors.panelLight
		end
	end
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
	local missing = {}
	for _, key in { "door", "checkout", "stocked" } do
		if not (store.req :: any)[key] then
			table.insert(missing, t(`store.req.{key}`))
		end
	end
	reqLabel.Visible = #missing > 0
	reqLabel.Text = `{t("store.missing")} {table.concat(missing, " · ")}`
	local top = TILES_Y + Tile.HEIGHT + (if #missing > 0 then 32 else 10)
	body.Position = UDim2.fromOffset(0, top)
	body.Size = UDim2.new(1, 0, 1, -top)
	tiles[1].set(
		t("store.tile.rating"),
		if store.ratings > 0 then string.format("★ %.1f", store.rating) else "—",
		t("store.tile.ratings", { n = store.ratings }),
		Theme.colors.gold
	)
	tiles[2].set(
		t("store.tile.customers"),
		tostring(store.customers),
		t(
			"store.tile.queue",
			{ queue = store.queue, arrivals = string.format("%.1f", store.arrivals) }
		)
	)
	tiles[3].set(
		t("store.tile.sales"),
		tostring(store.stats.sales),
		t("store.tile.units", { units = store.stats.units, lost = store.stats.lost })
	)
	local b = state.businesses[Products.BUSINESS_ID]
	local profit = if b then b.revenue - b.expenses else 0
	tiles[4].set(
		t("store.tile.profit"),
		money(profit),
		t("store.tile.revenue", { revenue = money(if b then b.revenue else 0) }),
		if profit < 0 then Theme.colors.negative else Theme.colors.positive
	)
	tiles[5].set(
		t("store.tile.cash"),
		money(state.personalCash),
		t("store.tile.upkeep", { upkeep = money(store.upkeep) }),
		Theme.colors.positive
	)
	-- Funcionários: contratar / demitir, salário e o que cada um faz.
	for _, c in staffList:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local storeAny = store :: any
	-- Por categoria: um título e as funções dela embaixo.
	local order = 0
	local roleOrder: { [string]: number } = {}
	for _, cat in Store.STAFF_CATEGORIES do
		order += 1
		local heading = Theme.label(staffList, "Cat_" .. cat.id, 15, Theme.fonts.bold)
		heading.LayoutOrder = order
		heading.Size = UDim2.new(1, -6, 0, 26)
		heading.Text = `{cat.icon} {t(`staff.cat.{cat.id}`)}`
		for _, role in cat.roles do
			order += 1
			roleOrder[role] = order
		end
	end
	for _, role in Store.STAFF_ROLES do
		local n = roleOrder[role] or (order + 1)
		local spec = Store.STAFF[role]
		local count = storeAny.staff and storeAny.staff[role] or 0
		local row = Instance.new("Frame")
		row.Name = role
		row.LayoutOrder = n
		row.BackgroundColor3 = Theme.colors.panel
		-- 13.1: equipe com nome e candidatos (habilidade, velocidade, salário).
		local crew = (storeAny.crew and storeAny.crew[role]) or {}
		local candidates = (storeAny.candidates and storeAny.candidates[role]) or {}
		local names = {}
		for _, m in crew do
			table.insert(names, `{m.n} ({t(`staff.skill.{m.k}`)}, {money(m.w)}/min)`)
		end
		row.Size = UDim2.new(1, -6, 0, 0)
		row.AutomaticSize = Enum.AutomaticSize.Y
		Theme.corner(row, 8)
		Theme.padding(row, 6)
		row.Parent = staffList
		local rowList = Instance.new("UIListLayout")
		rowList.SortOrder = Enum.SortOrder.LayoutOrder
		rowList.Padding = UDim.new(0, 4)
		rowList.Parent = row
		local head = Instance.new("Frame")
		head.LayoutOrder = 1
		head.BackgroundTransparency = 1
		head.Size = UDim2.new(1, 0, 0, 52)
		head.Parent = row
		local label = Theme.label(head, "Text", 14, Theme.fonts.body)
		label.Position = UDim2.fromOffset(4, 0)
		label.Size = UDim2.new(1, -100, 1, 0)
		label.TextWrapped = true
		label.Text = `{spec.icon} {t(`staff.{role}`)}: {count}/{spec.max}\n{t(`staff.{role}.desc`)}`
		local fire = Theme.button(head, "Fire", Theme.colors.panelLight)
		fire.AnchorPoint = Vector2.new(1, 0.5)
		fire.Position = UDim2.fromScale(1, 0.5)
		fire.Size = UDim2.fromOffset(88, 40)
		fire.TextSize = 14
		fire.Text = t("staff.fire")
		fire.Visible = count > 0
		fire.Activated:Connect(function()
			Net.fire("HireStaff", role, -1)
		end)
		if #names > 0 then
			local team = Theme.label(row, "Team", 13, Theme.fonts.body, Theme.colors.textMuted)
			team.LayoutOrder = 2
			team.Size = UDim2.fromScale(1, 0)
			team.AutomaticSize = Enum.AutomaticSize.Y
			team.TextWrapped = true
			team.Text = table.concat(names, " · ")
		end
		-- 13.6: uniforme da função (peça, cor, boné). Cada toque troca e salva.
		local uni = storeAny.uniforms and storeAny.uniforms[role]
		if uni then
			local line = Instance.new("Frame")
			line.LayoutOrder = 4
			line.BackgroundTransparency = 1
			line.Size = UDim2.new(1, 0, 0, 34)
			line.Parent = row
			local pieces = UniformLogic.PIECES
			local pieceButton = Theme.button(line, "UniPiece", Theme.colors.panelLight)
			pieceButton.Size = UDim2.new(0.45, -3, 1, 0)
			pieceButton.TextSize = 13
			pieceButton.Text = `{t("staff.uniform")}: {t(`staff.uniform.{uni.p}`)}`
			pieceButton.Activated:Connect(function()
				local k = table.find(pieces, uni.p) or 1
				Net.fire("SetUniform", role, pieces[k % #pieces + 1], uni.c, uni.h)
			end)
			local c = UniformLogic.COLORS[uni.c]
			local colorButton = Theme.button(line, "UniColor", Color3.fromRGB(c[1], c[2], c[3]))
			colorButton.Position = UDim2.fromScale(0.45, 0)
			colorButton.Size = UDim2.new(0.25, -3, 1, 0)
			colorButton.TextSize = 13
			colorButton.Text = t(
				if UniformLogic.BRAND_COLORS[uni.c]
					then "staff.uniform.brand"
					else "staff.uniform.color"
			)
			colorButton.TextColor3 = if c[1] + c[2] + c[3] > 520
				then Color3.fromRGB(20, 20, 24)
				else Color3.new(1, 1, 1)
			colorButton.Activated:Connect(function()
				Net.fire("SetUniform", role, uni.p, uni.c % #UniformLogic.COLORS + 1, uni.h)
			end)
			local capButton = Theme.button(line, "UniCap", Theme.colors.panelLight)
			capButton.Position = UDim2.fromScale(0.7, 0)
			capButton.Size = UDim2.fromScale(0.3, 1)
			capButton.TextSize = 13
			capButton.Text = t(if uni.h then "staff.uniform.capOn" else "staff.uniform.capOff")
			capButton.Activated:Connect(function()
				Net.fire("SetUniform", role, uni.p, uni.c, not uni.h)
			end)
		end
		if count < spec.max and #candidates > 0 then
			local pick = Instance.new("Frame")
			pick.LayoutOrder = 3
			pick.BackgroundTransparency = 1
			pick.Size = UDim2.new(1, 0, 0, 52)
			pick.Parent = row
			for k, c in candidates do
				local hb = Theme.button(pick, `Hire{k}`, Theme.colors.action)
				hb.Position = UDim2.new((k - 1) / 3, if k > 1 then 3 else 0, 0, 0)
				hb.Size = UDim2.new(1 / 3, -3, 1, 0)
				hb.TextSize = 13
				hb.TextWrapped = true
				hb.Text = `{t("staff.hire")}: {c.n}\n{t(`staff.skill.{c.k}`)} · {money(c.w)}/min`
				hb.Activated:Connect(function()
					Net.fire("HireStaff", role, 1, k)
				end)
			end
		end
	end
	local staffInfo = Theme.label(
		staffList,
		"Info",
		13,
		Theme.fonts.body,
		if storeAny.unpaid then Theme.colors.negative else Theme.colors.textMuted
	)
	staffInfo.LayoutOrder = 10
	staffInfo.Size = UDim2.new(1, -6, 0, 0)
	staffInfo.AutomaticSize = Enum.AutomaticSize.Y
	staffInfo.Text = t(
		if storeAny.unpaid then "staff.unpaid" else "staff.info",
		{ amount = money(storeAny.salary or 0) }
	)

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
			label.Size = UDim2.new(0.65, -10, 1, 0)
			label.TextWrapped = false
			label.TextTruncate = Enum.TextTruncate.AtEnd
			label.Text = productLabel(p.id)
			local value = Theme.label(row, "Price", 15, Theme.fonts.bold, Theme.colors.positive)
			value.Position = UDim2.fromScale(0.65, 0)
			value.Size = UDim2.new(0.35, -10, 1, 0)
			value.TextXAlignment = Enum.TextXAlignment.Right
			value.Text = money(info.price)
		end
	end
	-- Estações de receita: botão do cardápio (personalização no balcão).
	for n, st in store.stations or {} do
		local row = Instance.new("Frame")
		row.Name = st.pid
		row.LayoutOrder = 1000 + n
		row.BackgroundColor3 = Theme.colors.panel
		row.Size = UDim2.new(1, -6, 0, 40)
		Theme.corner(row, 8)
		row.Parent = shelfList
		local label = Theme.label(row, "Text", 14, Theme.fonts.body)
		label.Position = UDim2.fromOffset(10, 0)
		label.Size = UDim2.new(1, -170, 1, 0)
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.Text = t(`store.station.{st.menu}`)
		local button = Theme.button(row, "Menu", Theme.colors.actionDark)
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -4, 0.5, 0)
		button.Size = UDim2.fromOffset(150, 32)
		button.TextSize = 12
		button.Text = if #st.off > 0
			then t("store.menuOffCount", { n = #st.off })
			else t("store.menu")
		local pid = st.pid
		button.Activated:Connect(function()
			if openMenu then
				openMenu(pid)
			end
		end)
	end
	-- Fornos da padaria: receitas e fornadas.
	for n, oven in (state :: any).ovens or {} do
		local row = Instance.new("Frame")
		row.Name = `Oven_{oven.pid}`
		row.LayoutOrder = 2000 + n
		row.BackgroundColor3 = Theme.colors.panel
		row.Size = UDim2.new(1, -6, 0, 40)
		Theme.corner(row, 8)
		row.Parent = shelfList
		local label = Theme.label(row, "Text", 14, Theme.fonts.body)
		label.Position = UDim2.fromOffset(10, 0)
		label.Size = UDim2.new(1, -170, 1, 0)
		label.TextTruncate = Enum.TextTruncate.AtEnd
		label.Text = t("machine.name", { name = t(`item.{oven.item}`), n = oven.num })
		local button = Theme.button(row, "Bake", Theme.colors.actionDark)
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -4, 0.5, 0)
		button.Size = UDim2.fromOffset(150, 32)
		button.TextSize = 12
		button.Text = t("oven.title")
		local pid = oven.pid
		button.Activated:Connect(function()
			if openOven then
				openOven(pid)
			end
		end)
	end
	-- Nome da peça, com número quando há mais de uma igual (ou com seções).
	local total: { [string]: number }, seen: { [string]: number } = {}, {}
	for _, s in store.shelves do
		local key = s.i or s.kind
		total[key] = (total[key] or 0) + 1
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
		label.Size = UDim2.new(1, -170, 1, 0)
		label.TextWrapped = false
		label.TextTruncate = Enum.TextTruncate.AtEnd
		local key = s.i or s.kind
		seen[key] = (seen[key] or 0) + 1
		local piece = t(if s.i then `item.{s.i}` else `store.kind.{s.kind}`)
		if total[key] > 1 then
			piece ..= ` {seen[key]}`
		end
		-- No forno a conta é dos kits de pratos; as fornadas ficam em Produção.
		local what = if not s.p
				and s.i
				and Bakery.OVENS[s.i]
			then t("oven.noKits")
			else productLabel(s.p)
		label.Text = `{piece}: {what} ({s.u}/{s.capacity})`
		-- Produto fixo do expositor: o repositor só traz esse produto.
		local button = Theme.button(row, "Assign", Theme.colors.actionDark)
		button.AnchorPoint = Vector2.new(1, 0.5)
		button.Position = UDim2.new(1, -4, 0.5, 0)
		button.Size = UDim2.fromOffset(150, 32)
		button.TextSize = 12
		button.TextTruncate = Enum.TextTruncate.AtEnd
		button.Text = if s.assign
			then t("store.assign", { name = productLabel(s.assign) })
			else t("store.assignFree")
		local shelfPid, shelfKind = s.pid, s.kind
		button.Activated:Connect(function()
			openAssign(shelfPid, shelfKind)
		end)
	end
end

local TAB = Theme.TOUCH_MIN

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
	Theme.onPress(closeButton, function()
		panel.Visible = false
		picker.Visible = false
	end)

	local help = HelpButton.new(panel, "company")
	help.AnchorPoint = Vector2.new(1, 0)
	help.Position = UDim2.new(1, -320, 0, 4)
	tiles = Tile.row(panel, 5, TILES_Y)
	reqLabel = Theme.label(panel, "Requirements", 14, Theme.fonts.bold, Theme.colors.negative)
	reqLabel.Position = UDim2.fromOffset(0, TILES_Y + Tile.HEIGHT + 4)
	reqLabel.Size = UDim2.new(1, 0, 0, 22)
	body = Instance.new("Frame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.Parent = panel

	supplyButton = Theme.button(body, "Supply", Theme.colors.action)
	supplyButton.AnchorPoint = Vector2.new(1, 0)
	supplyButton.Position = UDim2.fromScale(1, 0)
	supplyButton.Size = UDim2.new(0.28, 0, 0, TAB)
	supplyButton.TextSize = 14
	supplyButton.Activated:Connect(function()
		panel.Visible = false
		picker.Visible = false
		HudController.setFocus(false)
		HudController.openSupply()
	end)

	shelfTab = Theme.button(body, "ShelfTab", Theme.colors.panelLight)
	shelfTab.Position = UDim2.fromScale(0, 0)
	shelfTab.Size = UDim2.new(0.145, -6, 0, TAB)
	shelfTab.TextSize = 14
	shelfTab.Activated:Connect(function()
		showPrices = false
		showStaff = false
		showBrand = false
		render()
	end)
	priceTab = Theme.button(body, "PriceTab", Theme.colors.panelLight)
	priceTab.Position = UDim2.fromScale(0.145, 0)
	priceTab.Size = UDim2.new(0.175, -6, 0, TAB)
	priceTab.TextSize = 14
	priceTab.Activated:Connect(function()
		showPrices = true
		showStaff = false
		showBrand = false
		render()
	end)
	staffTab = Theme.button(body, "StaffTab", Theme.colors.panelLight)
	staffTab.Position = UDim2.fromScale(0.32, 0)
	staffTab.Size = UDim2.new(0.135, -6, 0, TAB)
	staffTab.TextSize = 14
	staffTab.Activated:Connect(function()
		showPrices = false
		showStaff = true
		showBrand = false
		render()
	end)

	shelfList = Instance.new("ScrollingFrame")
	shelfList.Name = "Shelves"
	shelfList.Position = UDim2.fromOffset(0, TAB + 8)
	shelfList.Size = UDim2.new(1, 0, 1, -TAB - 8)
	shelfList.BackgroundTransparency = 1
	shelfList.BorderSizePixel = 0
	shelfList.ScrollBarThickness = 5
	shelfList.AutomaticCanvasSize = Enum.AutomaticSize.Y
	shelfList.CanvasSize = UDim2.new()
	shelfList.Parent = body
	local sl = Instance.new("UIListLayout")
	sl.SortOrder = Enum.SortOrder.LayoutOrder
	sl.Padding = UDim.new(0, 4)
	sl.Parent = shelfList

	brandTab = Theme.button(body, "BrandTab", Theme.colors.panelLight)
	brandTab.Position = UDim2.fromScale(0.455, 0)
	brandTab.Size = UDim2.new(0.135, -6, 0, TAB)
	brandTab.TextSize = 14
	brandTab.Activated:Connect(function()
		showBrand = not showBrand
		local state = ClientState.get()
		local brand = state and (state :: any).brand
		if showBrand and brand then
			brandBox.Text = brand.n
			brandColor = brand.c
		end
		render()
	end)

	-- As máquinas de venda têm painel próprio (MachineController).
	machineTab = Theme.button(body, "MachineTab", Theme.colors.panelLight)
	machineTab.Position = UDim2.fromScale(0.59, 0)
	machineTab.Size = UDim2.new(0.13, -6, 0, TAB)
	machineTab.TextSize = 14
	machineTab.Activated:Connect(function()
		if openMachines then
			openMachines()
		end
	end)

	-- Marca: nome (filtrado no servidor) e cor do letreiro.
	-- Rolagem: em telas baixas os botões de divulgação passavam da borda.
	brandPane = Instance.new("ScrollingFrame")
	brandPane.Name = "Brand"
	brandPane.BorderSizePixel = 0
	brandPane.ScrollBarThickness = 6
	brandPane.ScrollingDirection = Enum.ScrollingDirection.Y
	brandPane.Position = UDim2.fromOffset(0, TAB + 8)
	brandPane.Size = UDim2.new(1, 0, 1, -TAB - 8)
	brandPane.BackgroundTransparency = 1
	brandPane.Visible = false
	brandPane.Parent = body
	brandTitle = Theme.label(brandPane, "Title", 18, Theme.fonts.bold, Theme.colors.gold)
	brandTitle.Size = UDim2.new(1, 0, 0, 24)
	brandCurrent = Theme.label(brandPane, "Current", 14, Theme.fonts.body)
	brandCurrent.Position = UDim2.fromOffset(0, 26)
	brandCurrent.Size = UDim2.new(1, 0, 0, 20)
	brandBox = Instance.new("TextBox")
	Theme.quickFocus(brandBox)
	brandBox.Name = "Name"
	brandBox.Position = UDim2.fromOffset(0, 52)
	brandBox.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	brandBox.BackgroundColor3 = Theme.colors.panel
	brandBox.TextColor3 = Color3.new(1, 1, 1)
	brandBox.PlaceholderColor3 = Theme.colors.textMuted
	brandBox.Font = Theme.fonts.bold
	brandBox.TextSize = 18
	brandBox.ClearTextOnFocus = false
	brandBox.Text = ""
	Theme.corner(brandBox, 8)
	brandBox.Parent = brandPane
	for n, rgb in BrandLogic.COLORS do
		local b = Theme.button(brandPane, `Color{n}`, Color3.fromRGB(rgb[1], rgb[2], rgb[3]))
		b.Position = UDim2.fromOffset((n - 1) * 50, 52 + Theme.TOUCH_MIN + 8)
		b.Size = UDim2.fromOffset(44, 36)
		b.TextColor3 = Color3.new(0, 0, 0)
		b.TextSize = 20
		b.Activated:Connect(function()
			brandColor = n
			render()
		end)
		brandSwatches[n] = b
	end
	brandSave = Theme.button(brandPane, "Save", Theme.colors.action)
	brandSave.Position = UDim2.fromOffset(0, 52 + Theme.TOUCH_MIN + 52)
	brandSave.Size = UDim2.new(0.5, 0, 0, Theme.TOUCH_MIN)
	brandSave.Activated:Connect(function()
		Net.fire("SetBrand", brandBox.Text, brandColor)
	end)
	brandHint = Theme.label(brandPane, "Hint", 13, Theme.fonts.body, Theme.colors.textMuted)
	brandHint.Position = UDim2.fromOffset(0, 52 + Theme.TOUCH_MIN * 2 + 60)
	brandHint.Size = UDim2.new(1, 0, 0, 40)
	brandHint.TextWrapped = true

	-- Divulgação: campanhas por tempo (o servidor cobra e confere o nível).
	local y = 52 + Theme.TOUCH_MIN * 2 + 104
	campaignTitle = Theme.label(brandPane, "CampaignTitle", 16, Theme.fonts.bold, Theme.colors.gold)
	campaignTitle.Position = UDim2.fromOffset(0, y)
	campaignTitle.Size = UDim2.new(1, 0, 0, 22)
	for n, c in CampaignLogic.LIST do
		local b = Theme.button(brandPane, `Campaign_{c.id}`, Theme.colors.actionDark)
		b.Position = UDim2.new((n - 1) / #CampaignLogic.LIST, if n > 1 then 4 else 0, 0, y + 26)
		b.Size = UDim2.new(1 / #CampaignLogic.LIST, -4, 0, 52)
		b.TextSize = 13
		b.TextWrapped = true
		b.Activated:Connect(function()
			Net.fire("StartCampaign", c.id)
		end)
		campaignButtons[c.id] = b
	end
	brandPane.CanvasSize = UDim2.fromOffset(0, y + 26 + 52 + 12)

	priceList = shelfList:Clone()
	priceList.Name = "Prices"
	priceList.Visible = false
	priceList.Parent = body
	staffList = shelfList:Clone()
	staffList.Name = "Staff"
	staffList.Visible = false
	staffList.Parent = body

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
	Theme.onPress(pickerClose, function()
		picker.Visible = false
	end)

	gui.Parent = parent
end

function StoreController.setMachinesOpen(callback: () -> ())
	openMachines = callback
end

-- Cardápio das estações de receita (RecipeMenuController).
function StoreController.setMenuOpen(callback: (pid: string) -> ())
	openMenu = callback
end

-- Produção da padaria (OvenController).
function StoreController.setOvenOpen(callback: (pid: string) -> ())
	openOven = callback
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
	Modal.register(panel, function()
		picker.Visible = false
	end)
end

-- Botão "Largar caixa" enquanto carrega (PC e celular).
local function buildDrop()
	dropGui = Instance.new("ScreenGui")
	dropGui.Name = "EmpireCarry"
	dropGui.ResetOnSpawn = false
	dropGui.DisplayOrder = 5
	local b = Theme.button(dropGui, "Drop", Theme.colors.panelLight)
	b.AnchorPoint = Vector2.new(0.5, 1)
	b.Position = UDim2.new(0.5, 0, 1, -64)
	b.Size = UDim2.fromOffset(300, 44)
	b.TextSize = 15
	b.TextScaled = true
	b.TextWrapped = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 15
	limit.MinTextSize = 9
	limit.Parent = b
	local bpad = Instance.new("UIPadding")
	bpad.PaddingLeft = UDim.new(0, 10)
	bpad.PaddingRight = UDim.new(0, 10)
	bpad.Parent = b
	b.Activated:Connect(function()
		Net.fire("DropBox")
	end)
	dropGui.Enabled = false
	dropGui.Parent = player:WaitForChild("PlayerGui")
	task.spawn(function()
		while true do
			task.wait(0.3)
			local character = player.Character
			local on = carrying()
			dropGui.Enabled = on and Mode.get() ~= "build"
			if on and character then
				local productId = character:GetAttribute("CarryProduct")
				local units = character:GetAttribute("CarryUnits")
				b.Text = t("store.carrying", {
					name = productLabel(if type(productId) == "string" then productId else nil),
					units = units or 0,
				})
			end
		end
	end)
end

function StoreController.start()
	HudController.setStoreToggle(StoreController.toggle)
	buildDrop()
	game:GetService("ProximityPromptService").PromptTriggered
		:Connect(function(prompt: ProximityPrompt)
			if prompt.Name == "EmpireDock" and prompt:GetAttribute("Owner") == player.UserId then
				onDock()
			end
		end)
	game:GetService("ProximityPromptService").PromptShown:Connect(function(prompt: ProximityPrompt)
		if prompt.Name == "EmpireDock" then
			if prompt:GetAttribute("Owner") ~= player.UserId then
				prompt.Enabled = false
			end
		end
	end)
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
