--!strict
--[[
	SupplySheet: ficha de um produto do fornecedor, por cima do painel.

	Números da compra, o que o jogador tem em cada lugar, vendas recentes e
	"Onde posso vender?": os equipamentos compatíveis com miniatura. Quem não
	tem nenhum vê o aviso e vai direto à peça no Construir. Embaixo, os pedidos
	automáticos do produto (contrato, contrato com prazo e rota de motorista).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local OrderLogic = require(ReplicatedStorage.Shared.Logic.OrderLogic)
local StockLogic = require(ReplicatedStorage.Shared.Logic.StockLogic)
local SupplyIndex = require(ReplicatedStorage.Shared.Logic.SupplyIndex)
local ItemView = require(script.Parent.Parent.UI.ItemView)
local Net = require(script.Parent.Parent.Net)
local Theme = require(script.Parent.Parent.UI.Theme)
local Kit = require(script.Parent.SupplyKit)
local Supply = require(script.Parent.SupplyStore)

local SupplySheet = {}

local t = Supply.t
local C = Theme.colors
local STATS = {
	"cost",
	"price",
	"gain",
	"margin",
	"perBox",
	"shelf",
	"storage",
	"transit",
	"sold",
	"storageType",
	"displayType",
}
local QUICK = { 5, 50, 100 }

function SupplySheet.new(frame: Frame, openItem: (itemId: string) -> ())
	local self = {}
	local current: string? = nil
	local views: { Instance } = {}

	local shade = Instance.new("TextButton")
	shade.Name = "SheetShade"
	shade.Text = ""
	shade.AutoButtonColor = false
	shade.BackgroundColor3 = Color3.new()
	shade.BackgroundTransparency = 0.45
	shade.Position = UDim2.fromOffset(-12, -12)
	shade.Size = UDim2.new(1, 24, 1, 24)
	shade.ZIndex = 30
	shade.Visible = false
	Theme.corner(shade, 16)
	shade.Parent = frame

	local panel = Kit.frame(shade, "Sheet", C.background)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.new(1, -40, 1, -40)
	panel.Active = true
	Theme.corner(panel, 14)
	Theme.stroke(panel)
	Theme.padding(panel, 14)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(900, 620)
	limit.Parent = panel

	local title = Kit.line(panel, "Title", 20, true, C.gold)
	title.Size = UDim2.new(1, -110, 0, 24)
	local subtitle = Kit.line(panel, "Subtitle", 13, false, C.textMuted)
	subtitle.Position = UDim2.fromOffset(0, 24)
	subtitle.Size = UDim2.new(1, -110, 0, 18)
	local close = Kit.button(panel, "CloseSheet", C.panelLight, 16)
	close.Text = "X"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Size = UDim2.fromOffset(44, 44)
	local star = Kit.button(panel, "Favorite", C.panelLight, 20)
	star.Text = "★"
	star.AnchorPoint = Vector2.new(1, 0)
	star.Position = UDim2.new(1, -50, 0, 0)
	star.Size = UDim2.fromOffset(44, 44)

	-- Esquerda: miniatura grande e compra.
	local left = Kit.frame(panel, "Left")
	left.Position = UDim2.fromOffset(0, 54)
	left.Size = UDim2.new(0, 250, 1, -54)
	local stage = Kit.frame(left, "Stage", C.panel)
	stage.Size = UDim2.new(1, 0, 1, -158)
	Theme.corner(stage, 10)
	local field = Kit.input(left, "Units", 18)
	field.AnchorPoint = Vector2.new(0, 1)
	field.Position = UDim2.new(0, 0, 1, -100)
	field.Size = UDim2.new(1, 0, 0, 46)
	field.PlaceholderText = "0"
	local quick = Kit.frame(left, "Quick")
	quick.AnchorPoint = Vector2.new(0, 1)
	quick.Position = UDim2.new(0, 0, 1, -50)
	quick.Size = UDim2.new(1, 0, 0, 44)
	for n, units in QUICK do
		local b = Kit.button(quick, `Quick{units}`, C.panelLight, 15)
		b.Text = `+{units}`
		b.Position = UDim2.new((n - 1) / 3, if n > 1 then 3 else 0, 0, 0)
		b.Size = UDim2.new(1 / 3, -4, 1, 0)
		Kit.press(b, function()
			field.Text = tostring(math.min(Kit.number(field.Text) + units, OrderLogic.MAX_UNITS))
		end)
	end
	local add = Kit.button(left, "Add", C.action, 14)
	add.AnchorPoint = Vector2.new(0, 1)
	add.Position = UDim2.fromScale(0, 1)
	add.Size = UDim2.new(1, 0, 0, 44)
	add.TextWrapped = true

	-- Direita: números, onde vender e pedidos automáticos.
	local right = Kit.scroll(panel, "Right")
	right.Position = UDim2.fromOffset(264, 54)
	right.Size = UDim2.new(1, -264, 1, -54)
	Kit.list(right, 8)
	local stats = Kit.frame(right, "Stats", C.panel)
	stats.LayoutOrder = 1
	stats.Size = UDim2.new(1, -8, 0, 0)
	stats.AutomaticSize = Enum.AutomaticSize.Y
	Theme.corner(stats, 10)
	Theme.padding(stats, 10)
	Kit.list(stats, 2)
	local pairsOf: { [string]: { TextLabel } } = {}
	for n, key in STATS do
		local a, b = Kit.pair(stats, key, n)
		pairsOf[key] = { a, b }
	end
	local sellTitle = Kit.line(right, "SellTitle", 16, true, C.gold)
	sellTitle.LayoutOrder = 2
	sellTitle.Size = UDim2.new(1, -8, 0, 22)
	local warning = Kit.paragraph(right, "Warning", 13, true, C.negative)
	warning.LayoutOrder = 3
	warning.Size = UDim2.new(1, -8, 0, 0)
	local sellers = Kit.scroll(right, "Sellers", true)
	sellers.LayoutOrder = 4
	sellers.Size = UDim2.new(1, -8, 0, 150)
	Kit.list(sellers, 8, true)
	local build = Kit.button(right, "OpenBuild", C.gold, 14)
	build.LayoutOrder = 5
	build.Size = UDim2.new(1, -8, 0, 44)
	local autoTitle = Kit.line(right, "AutoTitle", 16, true, C.gold)
	autoTitle.LayoutOrder = 6
	autoTitle.Size = UDim2.new(1, -8, 0, 22)
	local autoHint = Kit.paragraph(right, "AutoHint", 13, false, C.textMuted)
	autoHint.LayoutOrder = 7
	autoHint.Size = UDim2.new(1, -8, 0, 0)
	local auto = Kit.frame(right, "Auto")
	auto.LayoutOrder = 8
	auto.Size = UDim2.new(1, -8, 0, 52)
	local autoButtons: { TextButton } = {}
	for n, name in { "Contract", "Term", "Driver" } do
		local b = Kit.button(auto, name, C.panelLight, 13)
		b.TextWrapped = true
		b.Position = UDim2.new((n - 1) / 3, if n > 1 then 3 else 0, 0, 0)
		b.Size = UDim2.new(1 / 3, -4, 1, 0)
		autoButtons[n] = b
	end

	local firstSeller: string? = nil

	local function renderBuy()
		local e = current and Supply.index().byId[current]
		if not e then
			return
		end
		local units = math.min(Kit.number(field.Text), OrderLogic.MAX_UNITS)
		local full, rest = OrderLogic.split(units, e.product.unitsPerBox)
		if units == 0 then
			add.Text = t("supply.sheet.type")
			add.BackgroundColor3 = C.panelLight
		else
			add.Text =
				`{t("supply.row.add")} · {Supply.money(OrderLogic.goods(e.product, units))}\n{self.boxes(
					full,
					rest
				)}`
			add.BackgroundColor3 = C.action
		end
	end

	-- "1 caixa cheia + 1 com 5"
	function self.boxes(full: number, rest: number): string
		local one = if full == 1 then "1" else ""
		if rest == 0 then
			return t(`supply.boxes.full{one}`, { n = Supply.int(full) })
		elseif full == 0 then
			return t("supply.boxes.open", { u = rest })
		end
		return t(`supply.boxes.both{one}`, { n = Supply.int(full), u = rest })
	end

	local function numbers()
		local id = current
		local e = id and Supply.index().byId[id]
		if not e then
			return
		end
		local h = Supply.have()[e.id] or { shelf = 0, storage = 0, dock = 0, transit = 0 }
		local unit = function(n: number): string
			return t("supply.units", { n = Supply.int(n) })
		end
		local values: { [string]: string } = {
			cost = Supply.unitMoney(e.cost),
			price = Supply.unitMoney(e.product.refPrice),
			gain = Supply.unitMoney(e.gain),
			margin = `{math.floor(e.margin * 100 + 0.5)}%`,
			perBox = unit(e.product.unitsPerBox),
			shelf = unit(h.shelf),
			storage = unit(h.storage + h.dock),
			transit = unit(h.transit),
			sold = unit(Supply.book.sold[e.id] or 0),
			storageType = t(`supply.zone.{StockLogic.zoneOf(e.product)}`),
			displayType = t(`supply.display.{e.product.display}`),
		}
		for key, labels in pairsOf do
			labels[1].Text = t(`supply.stat.{key}`)
			labels[2].Text = values[key]
		end
		star.TextColor3 = if Supply.book.fav[e.id] then C.gold else C.textMuted
		local shop = Supply.shop()
		local active = shop.contracts and shop.contracts[e.id]
		autoButtons[1].Text = if active and active.t == nil
			then t("supply.contractOn", { min = active.every // 60 })
			else t("supply.contractOff")
		autoButtons[1].BackgroundColor3 = if active and active.t == nil
			then C.gold
			else C.panelLight
		autoButtons[2].Text = if active and active.t ~= nil
			then t("supply.contractLeft", { n = active.t })
			else t("supply.contractTerm", { n = 12 })
		autoButtons[2].BackgroundColor3 = if active and active.t ~= nil
			then C.gold
			else C.panelLight
		local driving = self.driving(e.id)
		autoButtons[3].Text = t(if driving then "supply.driverOn" else "supply.driverOff")
		autoButtons[3].BackgroundColor3 = if driving then C.gold else C.panelLight
		renderBuy()
	end

	function self.driving(id: string): boolean
		for _, d in Supply.shop().drivers or {} do
			if d.p == id then
				return true
			end
		end
		return false
	end

	function self.open(id: string)
		local e = Supply.index().byId[id]
		if not e then
			return
		end
		current = id
		for _, v in views do
			v:Destroy()
		end
		table.clear(views)
		field.Text = ""
		title.Text = e.title
		subtitle.Text = `{if e.brand then e.brand .. " · " else ""}{t(`supplycat.{e.at}`)}`
		sellTitle.Text = t("supply.sell.title")
		autoTitle.Text = t("supply.auto.title")
		autoHint.Text = t("supply.auto.hint")
		local view = Kit.goods(stage, e.product, UDim2.fromScale(1, 1), UDim2.new(), true)
		if view then
			table.insert(views, view)
		end
		-- Equipamentos: primeiro os que o jogador já tem.
		local owned = Supply.owned()
		local list = SupplyIndex.sellers(e.product, Store)
		table.sort(list, function(a, b)
			if (owned[a] == true) ~= (owned[b] == true) then
				return owned[a] == true
			end
			-- O móvel próprio do produto vem antes dos que só aceitam.
			local da, db = Store.DISPLAYS[a], Store.DISPLAYS[b]
			local ka = da ~= nil and da.kind == e.product.display
			local kb = db ~= nil and db.kind == e.product.display
			if ka ~= kb then
				return ka
			end
			local pa = Catalog.get(a)
			local pb = Catalog.get(b)
			return (pa and pa.price or 0) < (pb and pb.price or 0)
		end)
		firstSeller = list[1]
		local any = false
		for n, itemId in list do
			local item = Catalog.get(itemId)
			if item then
				any = any or owned[itemId] == true
				local card = Kit.button(sellers, `Seller_{itemId}`, C.panel, 12)
				card.LayoutOrder = n
				card.Size = UDim2.fromOffset(122, 146)
				local name = Theme.label(card, "Name", 12, Theme.fonts.bold)
				name.Position = UDim2.fromOffset(6, 92)
				name.Size = UDim2.new(1, -12, 0, 30)
				name.TextXAlignment = Enum.TextXAlignment.Center
				name.Text = t(`item.{itemId}`)
				local status = Kit.line(
					card,
					"Status",
					12,
					true,
					if owned[itemId] then C.positive else C.textMuted
				)
				status.Position = UDim2.fromOffset(6, 124)
				status.Size = UDim2.new(1, -12, 0, 16)
				status.TextXAlignment = Enum.TextXAlignment.Center
				status.Text = if owned[itemId]
					then t("supply.sell.owned")
					else Supply.money(item.price)
				Kit.press(card, function()
					self.close()
					openItem(itemId)
				end)
				table.insert(views, card)
				-- Miniaturas aos poucos, para a ficha abrir na hora.
				task.delay(0.05 * n, function()
					if card.Parent then
						pcall(
							ItemView.new,
							card,
							item,
							UDim2.new(1, -12, 0, 82),
							UDim2.fromOffset(6, 6)
						)
					end
				end)
			end
		end
		warning.Visible = not any
		warning.Text = t("supply.sell.none")
		build.Visible = firstSeller ~= nil
		build.Text = t(if any then "supply.sell.more" else "supply.sell.open")
		right.CanvasPosition = Vector2.zero
		numbers()
		shade.Visible = true
	end

	function self.close()
		shade.Visible = false
		current = nil
		for _, v in views do
			v:Destroy()
		end
		table.clear(views)
	end

	function self.refresh()
		if shade.Visible then
			numbers()
		end
	end

	field:GetPropertyChangedSignal("Text"):Connect(renderBuy)
	Kit.press(add, function()
		local units = Kit.number(field.Text)
		if current and units > 0 then
			Supply.setUnits(current, Supply.units(current) + units)
			self.close()
		else
			field:CaptureFocus()
		end
	end)
	Theme.onPress(close, self.close)
	-- O fundo contém a ficha inteira: com Kit.press, apertar nela fecharia.
	shade.Activated:Connect(self.close)
	Kit.press(star, function()
		if current then
			Supply.toggleFavorite(current)
			numbers()
		end
	end)
	Kit.press(build, function()
		local item = firstSeller
		if item then
			self.close()
			openItem(item)
		end
	end)
	Kit.press(autoButtons[1], function()
		local active = current and (Supply.shop().contracts or {})[current]
		Net.fire("SetContract", current, if active then 0 else 1, 600)
	end)
	Kit.press(autoButtons[2], function()
		local active = current and (Supply.shop().contracts or {})[current]
		if active then
			Net.fire("SetContract", current, 0, 600)
		else
			Net.fire("SetContract", current, 1, 600, 12)
		end
	end)
	Kit.press(autoButtons[3], function()
		if current then
			Net.fire("SetDriver", current, not self.driving(current))
		end
	end)
	return self
end

return SupplySheet
