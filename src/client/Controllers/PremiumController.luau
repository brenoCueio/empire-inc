--!strict
--[[
	PremiumController: loja premium (DIRETRIZ_2026-12-29_INFRA §12 a §14).

	Nunca abre sozinha: só pelo "+" dos saldos ou pelo aviso de saldo curto.
	Tocar numa oferta mostra os detalhes; comprar é sempre um segundo toque.
	O cliente só pede a oferta pelo id; preço, regra e entrega são do servidor.
]]

local MarketplaceService = game:GetService("MarketplaceService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CashPacks = require(ReplicatedStorage.Shared.Config.CashPacks)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Premium = require(ReplicatedStorage.Shared.Config.Premium)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Net = require(script.Parent.Parent.Net)
local Celebration = require(script.Parent.Parent.UI.Celebration)
local OfferArt = require(script.Parent.Parent.UI.OfferArt)
local Panel = require(script.Parent.Parent.UI.Panel)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)

local PremiumController = {}

local PURPLE = Color3.fromRGB(112, 64, 190)
local CARD = Vector2.new(214, 236)

local panel: Panel.Panel
local modeLabel: TextLabel
local lists: { [string]: ScrollingFrame } = {}
local detail: Frame? = nil
local detailOffer: Premium.Offer? = nil
local boughtAt = -math.huge
local shownSignature = ""

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(v: number): string
	return Format.money(v, ClientState.locale())
end

-- Preço oficial do Roblox quando o produto existe; senão, o sugerido.
local official: { [string]: number } = {}
local function priceOf(offer: any): number
	return official[offer.id] or offer.robux
end

local function loadOfficialPrices()
	for _, offer in Premium.OFFERS do
		if offer.robloxId ~= 0 then
			local kind = if offer.kind == "pass"
				then Enum.InfoType.GamePass
				else Enum.InfoType.Product
			local ok, info = pcall(function()
				return MarketplaceService:GetProductInfo(offer.robloxId, kind)
			end)
			if ok and type(info) == "table" and type(info.PriceInRobux) == "number" then
				official[offer.id] = info.PriceInRobux
			end
		end
	end
end

local function nameOf(offer: Premium.Offer): string
	return t(if offer.pass then `pass.{offer.pass}.name` else `premium.{offer.id}.name`)
end

local function descOf(offer: Premium.Offer): string
	if offer.amount then
		return t("premium.exact", { amount = money(offer.amount) })
	end
	return t(if offer.pass then `pass.{offer.pass}.desc` else `premium.{offer.id}.desc`)
end

local function owns(offer: Premium.Offer): boolean
	local state = ClientState.get()
	return offer.pass ~= nil
		and state ~= nil
		and state.estate ~= nil
		and table.find((state.estate :: any).passes or {}, offer.pass) ~= nil
end

-- Texto do botão e se dá para comprar (o servidor confere de novo).
local function status(offer: Premium.Offer): (string, boolean)
	local state = ClientState.get()
	local premium = state and state.premium
	local mode = if premium then premium.mode else "off"
	if not offer.ready then
		return t("premium.soon"), false
	elseif owns(offer) then
		return t("premium.owned"), false
	elseif mode == "off" or (mode == "live" and offer.robloxId == 0) then
		return t("premium.closed"), false
	elseif offer.minSpots and premium and premium.spots < offer.minSpots then
		return t("premium.spots", { n = offer.minSpots, have = premium.spots }), false
	end
	return t(
		if mode == "sim" then "premium.simulate" else "premium.buy",
		{ robux = Format.integer(priceOf(offer), ClientState.locale()) }
	),
		true
end

local function closeDetail()
	if detail then
		detail:Destroy()
		detail = nil
		detailOffer = nil
	end
end

local function extraLines(offer: Premium.Offer): { string }
	local lines = { descOf(offer) }
	local side = Estate.CELL * Estate.PARCEL_CELLS
	local parcels = offer.pass and Estate.PREMIUM_PARCEL_PASSES[offer.pass]
	local locale = ClientState.locale()
	if parcels then
		table.insert(
			lines,
			t("premium.area", {
				n = #parcels,
				side = side,
				total = Format.integer(#parcels * side * side, locale),
			})
		)
		table.insert(lines, t("premium.areaUse", { floors = Estate.MAX_FLOORS }))
	elseif offer.pass == Estate.PREMIUM_FLOOR_PASS then
		local state = ClientState.get()
		local owned = 0
		for _ in (state and state.estate and (state.estate :: any).parcels) or {} do
			owned += 1
		end
		local floors = Estate.MAX_FLOORS - Estate.PREMIUM_FLOOR_FROM + 1
		table.insert(
			lines,
			t("premium.floors", {
				total = Format.integer(owned * floors * side * side, locale),
			})
		)
	end
	if offer.kind == "pass" then
		table.insert(lines, t("premium.permanent"))
	end
	return lines
end

local function showDetail(offer: Premium.Offer)
	closeDetail()
	local layer = Instance.new("Frame")
	layer.Name = "Detail"
	layer.Size = UDim2.new(1, 24, 1, 24)
	layer.Position = UDim2.fromOffset(-12, -12)
	layer.BackgroundColor3 = Theme.colors.background
	layer.Active = true
	layer.ZIndex = 10
	Theme.corner(layer, 16)
	Theme.padding(layer, 16)
	layer.Parent = panel.frame
	detail = layer
	detailOffer = offer
	local art = Instance.new("Frame")
	art.Name = "Art"
	art.BackgroundColor3 = Theme.colors.panel
	art.Size = UDim2.fromScale(0.46, 1)
	Theme.corner(art, 14)
	art.Parent = layer
	OfferArt.draw(art, offer.art, true)
	local side = Instance.new("Frame")
	side.Name = "Info"
	side.BackgroundTransparency = 1
	side.Position = UDim2.new(0.46, 18, 0, 0)
	side.Size = UDim2.new(0.54, -18, 1, 0)
	side.Parent = layer
	local title = Theme.label(side, "Title", 24, Theme.fonts.title, Theme.colors.gold)
	title.Size = UDim2.new(1, 0, 0, 56)
	title.Text = nameOf(offer)
	local body = Theme.label(side, "Body", 16)
	body.Position = UDim2.fromOffset(0, 62)
	body.Size = UDim2.new(1, 0, 1, -230)
	body.TextYAlignment = Enum.TextYAlignment.Top
	body.Text = table.concat(extraLines(offer), "\n\n")
	local note = Theme.label(side, "Note", 13, Theme.fonts.body, Theme.colors.textMuted)
	note.AnchorPoint = Vector2.new(0, 1)
	note.Position = UDim2.new(0, 0, 1, -112)
	note.Size = UDim2.new(1, 0, 0, 40)
	note.Text = modeLabel.Text
	local text, can = status(offer)
	local buy = Theme.button(side, "Buy", if can then PURPLE else Theme.colors.panelLight)
	buy.AnchorPoint = Vector2.new(0, 1)
	buy.Position = UDim2.new(0, 0, 1, -52)
	buy.Size = UDim2.new(1, 0, 0, 52)
	buy.AutoButtonColor = can
	buy.TextWrapped = true
	buy.Text = text
	buy.Activated:Connect(function()
		-- Um pedido por vez: o segundo toque não manda nada.
		if can and os.clock() - boughtAt > 2 then
			boughtAt = os.clock()
			Net.fire("PremiumBuy", offer.id)
		end
	end)
	local back = Theme.button(side, "Back", Theme.colors.panelLight)
	back.AnchorPoint = Vector2.new(0, 1)
	back.Position = UDim2.fromScale(0, 1)
	back.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	back.Text = t("premium.back")
	back.Activated:Connect(closeDetail)
end

local function card(parent: Instance, offer: Premium.Offer, order: number, best: boolean)
	local b = Theme.button(parent, offer.id, Theme.colors.panel)
	b.LayoutOrder = order
	if best then
		Theme.stroke(b, Theme.colors.gold, 2.5)
	end
	local art = Instance.new("Frame")
	art.Name = "Art"
	art.BackgroundTransparency = 1
	art.Position = UDim2.fromOffset(8, 8)
	art.Size = UDim2.new(1, -16, 0, 104)
	art.Parent = b
	OfferArt.draw(art, offer.art)
	if best then
		local ribbon = Theme.label(b, "Best", 11, Theme.fonts.title, Theme.colors.background)
		ribbon.BackgroundTransparency = 0
		ribbon.BackgroundColor3 = Theme.colors.gold
		ribbon.Position = UDim2.fromOffset(8, 6)
		ribbon.Size = UDim2.new(1, -16, 0, 20)
		ribbon.TextXAlignment = Enum.TextXAlignment.Center
		ribbon.ZIndex = 3
		ribbon.Text = t("premium.best")
		Theme.corner(ribbon, 6)
	end
	local function line(name: string, y: number, h: number, size: number, font: any, color: any)
		local l = Theme.label(b, name, size, font, color)
		l.Position = UDim2.fromOffset(8, y)
		l.Size = UDim2.new(1, -16, 0, h)
		l.TextXAlignment = Enum.TextXAlignment.Center
		return l
	end
	line("Name", 114, 20, 14, Theme.fonts.bold, Theme.colors.text).Text = nameOf(offer)
	if offer.amount then
		line("Amount", 134, 26, 20, Theme.fonts.title, Theme.colors.positive).Text =
			money(offer.amount)
		line("Rate", 160, 18, 12, Theme.fonts.body, Theme.colors.textMuted).Text =
			t("premium.rate", {
				rate = "$" .. Format.integer(
					math.floor(offer.amount / priceOf(offer) + 0.5),
					ClientState.locale()
				),
			})
	else
		line("Desc", 134, 46, 12, Theme.fonts.body, Theme.colors.textMuted).Text = descOf(offer)
	end
	local text, can = status(offer)
	local price = line("Price", 184, 44, 13, Theme.fonts.bold, Theme.colors.text)
	price.BackgroundTransparency = 0
	price.BackgroundColor3 = if can then PURPLE else Theme.colors.panelLight
	price.Text = if can
			or not offer.ready
			or owns(offer)
			or offer.minSpots
		then text
		else t(
			"premium.robux",
			{ robux = Format.integer(priceOf(offer), ClientState.locale()) }
		)
	Theme.corner(price, 8)
	b.Activated:Connect(function()
		showDetail(offer)
	end)
end

local function list(page: Frame, id: string): ScrollingFrame
	local s = Instance.new("ScrollingFrame")
	s.Name = "List"
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.Position = UDim2.fromOffset(0, 24)
	s.Size = UDim2.new(1, 0, 1, -24)
	s.ScrollBarThickness = 5
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	Theme.padding(s, 4) -- o contorno do destaque não é cortado
	s.Parent = page
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(CARD.X, CARD.Y)
	grid.CellPadding = UDim2.fromOffset(10, 10)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = s
	lists[id] = s
	return s
end

local function offersOf(tab: string): { Premium.Offer }
	local out = {}
	if tab == "highlights" then
		local best = CashPacks.bestValue(priceOf)
		local seen = {}
		local ids = table.clone(Premium.HIGHLIGHTS)
		if best then
			table.insert(ids, 1, best.id)
		end
		for _, id in ids do
			local offer = Premium.get(id)
			if offer and not seen[id] then
				seen[id] = true
				table.insert(out, offer)
			end
		end
		return out
	end
	for _, offer in Premium.OFFERS do
		if offer.tab == tab then
			table.insert(out, offer)
		end
	end
	return out
end

-- Só redesenha quando algo que aparece mudou (o estado chega toda hora).
local function signature(): string
	local state = ClientState.get()
	local premium = state and state.premium
	local passes = state and state.estate and (state.estate :: any).passes or {}
	local last = premium and premium.hist[1]
	return table.concat({
		panel.tab,
		ClientState.locale(),
		if premium then `{premium.mode}|{premium.spots}` else "",
		table.concat(passes, ","),
		if last then last.id else "",
	}, ";")
end

local function render(force: boolean?)
	if not panel.isOpen() then
		return
	end
	local sig = signature()
	if not force and sig == shownSignature then
		return
	end
	shownSignature = sig
	panel.refresh()
	local tab = panel.tab
	local state = ClientState.get()
	local premium = state and state.premium
	local mode = if premium then premium.mode else "off"
	modeLabel.Parent = panel.pages[tab]
	modeLabel.Text = if mode == "live" then "" else t("premium.mode." .. mode)
	local holder = lists[tab] or list(panel.pages[tab], tab)
	for _, c in holder:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local old = panel.pages[tab]:FindFirstChild("Empty")
	if old then
		old:Destroy()
	end
	local best = CashPacks.bestValue(priceOf)
	local offers = offersOf(tab)
	for n, offer in offers do
		card(holder, offer, n, best ~= nil and best.id == offer.id)
	end
	if #offers == 0 then
		local empty =
			Theme.label(panel.pages[tab], "Empty", 16, Theme.fonts.body, Theme.colors.textMuted)
		empty.Size = UDim2.fromScale(1, 0.7)
		empty.TextXAlignment = Enum.TextXAlignment.Center
		empty.Text = t(if tab == "diamonds" then "premium.diamonds" else "premium.empty")
	end
	-- Últimas compras do jogador, na vitrine.
	if tab == "highlights" and premium and #premium.hist > 0 then
		local box = Instance.new("Frame")
		box.Name = "History"
		box.LayoutOrder = 100
		box.BackgroundColor3 = Theme.colors.panel
		Theme.corner(box, 10)
		Theme.padding(box, 10)
		box.Parent = holder
		local lines = {}
		for n = 1, math.min(5, #premium.hist) do
			local e = premium.hist[n]
			local offer = Premium.get(e.o)
			table.insert(
				lines,
				t(
					if e.s then "premium.histSim" else "premium.histLine",
					{ name = if offer then nameOf(offer) else e.o, robux = e.r }
				)
			)
		end
		local title = Theme.label(box, "Title", 14, Theme.fonts.bold, Theme.colors.gold)
		title.Size = UDim2.new(1, 0, 0, 20)
		title.Text = t("premium.history")
		local text = Theme.label(box, "Lines", 12, Theme.fonts.body, Theme.colors.textMuted)
		text.Position = UDim2.fromOffset(0, 24)
		text.Size = UDim2.new(1, 0, 1, -24)
		text.TextYAlignment = Enum.TextYAlignment.Top
		text.Text = table.concat(lines, "\n")
	end
	if detailOffer then
		showDetail(detailOffer)
	end
end

function PremiumController.open(tab: string?)
	panel.open(tab)
end

function PremiumController.detail(id: string)
	local offer = Premium.get(id)
	if offer then
		showDetail(offer)
	end
end

function PremiumController.init()
	panel = Panel.new({
		name = "EmpirePremium",
		size = Vector2.new(980, 620),
		title = "premium.title",
		tabKey = "premium.tab.",
		text = t,
		tabs = Premium.TABS,
		onOpen = function()
			HudController.setFocus(true)
		end,
		onHide = function()
			closeDetail()
			Celebration.dismiss()
			HudController.setFocus(false)
		end,
		onTab = function()
			closeDetail()
			render(true)
		end,
	})
	modeLabel =
		Theme.label(panel.pages.highlights, "Mode", 13, Theme.fonts.body, Theme.colors.textMuted)
	modeLabel.Size = UDim2.new(1, 0, 0, 20)
end

function PremiumController.start()
	HudController.setPremiumOpen(function(tab)
		panel.open(tab)
	end)
	ClientState.subscribe(function()
		render()
	end)
	Net.remote("PremiumGranted").OnClientEvent:Connect(function(id: string, simulated: boolean)
		local offer = Premium.get(id)
		if not offer then
			return
		end
		closeDetail()
		Celebration.show(panel.gui, {
			title = t(if simulated then "premium.thanksSim" else "premium.thanks"),
			cards = {
				{
					big = true,
					text = if offer.amount then money(offer.amount) else nameOf(offer),
					draw = function(parent: Instance)
						OfferArt.draw(parent, offer.art, true)
					end,
				},
			},
			hint = (if offer.amount
				then t("premium.gotCash", { amount = money(offer.amount) })
				else t("premium.gotPass")) .. "\n" .. t("reward.tapToClose"),
			cash = offer.amount ~= nil,
		})
	end)
	task.spawn(function()
		loadOfficialPrices()
		render(true)
	end)
end

return PremiumController
