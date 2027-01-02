--!strict
--[[
	SupplyCart: aba Carrinho. À esquerda, as linhas do pedido (quantidade
	editável, caixas que isso vira e custo) e as listas salvas. À direita, as
	três formas de receber com vantagem, custo e prazo, o resumo completo e o
	botão de confirmar. O valor mostrado é o que o servidor vai cobrar.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local OrderLogic = require(ReplicatedStorage.Shared.Logic.OrderLogic)
local SupplyIndex = require(ReplicatedStorage.Shared.Logic.SupplyIndex)
local Net = require(script.Parent.Parent.Net)
local Theme = require(script.Parent.Parent.UI.Theme)
local Kit = require(script.Parent.SupplyKit)
local Supply = require(script.Parent.SupplyStore)

local SupplyCart = {}

local t = Supply.t
local C = Theme.colors
local MODE_ICON = { pickup = "🚚", driver = "👷", delivery = "📦" }
local SUMMARY = {
	"products",
	"boxes",
	"vehicle",
	"trips",
	"free",
	"goods",
	"freight",
	"total",
	"left",
	"revenue",
	"profit",
}

function SupplyCart.new(
	page: Frame,
	sheet: any,
	entries: (filter: string) -> { SupplyIndex.Entry },
	openCatalog: () -> ()
)
	local self = {}
	local how: { [string]: boolean } = {}
	local made: { Instance } = {}
	local listMade: { Instance } = {}

	local left = Kit.frame(page, "Left")
	left.Size = UDim2.new(1, -390, 1, 0)
	local lines = Kit.scroll(left, "Lines")
	lines.Size = UDim2.new(1, 0, 1, -142)
	Kit.list(lines, 4)
	local empty = Kit.paragraph(lines, "Empty", 15, false, C.textMuted)
	empty.LayoutOrder = 0
	local goShop = Kit.button(lines, "GoShop", C.action, 15)
	goShop.LayoutOrder = 1
	goShop.Size = UDim2.fromOffset(260, 44)
	Kit.press(goShop, openCatalog)

	-- Atalhos: esvaziar, repetir, completar estoque, guardar lista.
	local tools = Kit.scroll(left, "Tools", true)
	tools.AnchorPoint = Vector2.new(0, 1)
	tools.Position = UDim2.new(0, 0, 1, -94)
	tools.Size = UDim2.new(1, 0, 0, 44)
	Kit.list(tools, 6, true)
	local function tool(name: string, order: number, act: () -> ()): TextButton
		local b = Kit.chip(tools, name, 44)
		b.LayoutOrder = order
		Kit.press(b, act)
		return b
	end
	local clear = tool("Clear", 1, function()
		Supply.clear()
	end)
	local again = tool("Repeat", 2, function()
		Supply.addLines(Supply.book.last or {})
	end)
	local low = tool("Low", 3, function()
		Supply.addLines(SupplyIndex.topUp(entries("low"), Supply.context(), nil))
	end)

	local fill = Kit.frame(left, "Fill")
	fill.AnchorPoint = Vector2.new(0, 1)
	fill.Position = UDim2.new(0, 0, 1, -48)
	fill.Size = UDim2.new(1, 0, 0, 42)
	local target = Kit.input(fill, "Target", 14)
	target.Size = UDim2.new(0, 70, 1, 0)
	target.Text = "50"
	local fillButton = Kit.button(fill, "FillTo", C.panelLight, 13)
	fillButton.Position = UDim2.fromOffset(76, 0)
	fillButton.Size = UDim2.new(0.5, -80, 1, 0)
	fillButton.TextWrapped = true
	Kit.press(fillButton, function()
		local n = Kit.number(target.Text)
		if n > 0 then
			Supply.addLines(SupplyIndex.topUp(entries("low"), Supply.context(), n))
		end
	end)
	local listName = Kit.input(fill, "ListName", 13)
	listName.Font = Theme.fonts.body
	listName.Position = UDim2.new(0.5, 2, 0, 0)
	listName.Size = UDim2.new(0.5, -132, 1, 0)
	local saveList = Kit.button(fill, "SaveList", C.panelLight, 13)
	saveList.AnchorPoint = Vector2.new(1, 0)
	saveList.Position = UDim2.fromScale(1, 0)
	saveList.Size = UDim2.new(0, 124, 1, 0)
	saveList.TextWrapped = true
	Kit.press(saveList, function()
		if string.match(listName.Text, "%S") and #Supply.cart() > 0 then
			Net.fire("SaveSupplyList", string.sub(listName.Text, 1, 100), Supply.cart())
			listName.Text = ""
		else
			listName:CaptureFocus()
		end
	end)
	local saved = Kit.scroll(left, "Saved", true)
	saved.AnchorPoint = Vector2.new(0, 1)
	saved.Position = UDim2.fromScale(0, 1)
	saved.Size = UDim2.new(1, 0, 0, 42)
	Kit.list(saved, 6, true)
	local savedHint = Kit.line(saved, "Hint", 13, false, C.textMuted)
	savedHint.Size = UDim2.fromOffset(420, 42)

	-- Direita: modos + resumo + confirmar.
	local right = Kit.scroll(page, "Right")
	right.AnchorPoint = Vector2.new(1, 0)
	right.Position = UDim2.fromScale(1, 0)
	right.Size = UDim2.new(0, 380, 1, -56)
	Kit.list(right, 6)
	type ModeCard = {
		button: TextButton,
		title: TextLabel,
		cost: TextLabel,
		info: TextLabel,
		how: TextButton,
		steps: TextLabel,
	}
	local modes: { [string]: ModeCard } = {}
	for n, mode in { "delivery", "driver", "pickup" } do
		local b = Kit.button(right, `Mode_{mode}`, C.panel)
		b.Text = ""
		b.LayoutOrder = n
		b.Size = UDim2.new(1, -8, 0, 0)
		b.AutomaticSize = Enum.AutomaticSize.Y
		Theme.padding(b, 8)
		Kit.list(b, 3)
		local head = Kit.frame(b, "Head")
		head.Size = UDim2.new(1, 0, 0, 22)
		local title = Kit.line(head, "Title", 15, true)
		title.Size = UDim2.new(1, -130, 1, 0)
		local cost = Kit.line(head, "Cost", 15, true, C.positive)
		cost.AnchorPoint = Vector2.new(1, 0)
		cost.Position = UDim2.fromScale(1, 0)
		cost.Size = UDim2.new(0, 126, 1, 0)
		cost.TextXAlignment = Enum.TextXAlignment.Right
		local second = Kit.frame(b, "Second")
		second.LayoutOrder = 2
		second.Size = UDim2.new(1, 0, 0, 36)
		local info = Kit.paragraph(second, "Info", 12, false, C.textMuted)
		info.AutomaticSize = Enum.AutomaticSize.None
		info.Size = UDim2.new(1, -122, 1, 0)
		local more = Kit.button(second, "How", C.background, 12)
		more.AnchorPoint = Vector2.new(1, 0)
		more.Position = UDim2.fromScale(1, 0)
		more.Size = UDim2.fromOffset(116, 36)
		local steps = Kit.paragraph(b, "Steps", 13, false, C.text)
		steps.LayoutOrder = 4
		-- Contém o botão "Como funciona": com Kit.press, ele escolheria o modo.
		b.Activated:Connect(function()
			Supply.setMode(mode)
		end)
		Kit.press(more, function()
			how[mode] = not how[mode]
			self.refresh()
		end)
		modes[mode] =
			{ button = b, title = title, cost = cost, info = info, how = more, steps = steps }
	end
	local summary = Kit.frame(right, "Summary", C.panel)
	summary.LayoutOrder = 10
	summary.Size = UDim2.new(1, -8, 0, 0)
	summary.AutomaticSize = Enum.AutomaticSize.Y
	Theme.corner(summary, 10)
	Theme.padding(summary, 10)
	Kit.list(summary, 1)
	local sums: { [string]: { TextLabel } } = {}
	for n, key in SUMMARY do
		local a, b = Kit.pair(summary, key, n)
		sums[key] = { a, b }
	end

	local confirm = Kit.button(page, "Confirm", C.action, 15)
	confirm.AnchorPoint = Vector2.new(1, 1)
	confirm.Position = UDim2.fromScale(1, 1)
	confirm.Size = UDim2.fromOffset(380, 50)
	confirm.TextWrapped = true
	Kit.press(confirm, function()
		if not Supply.problem(Supply.mode, Supply.quote(Supply.mode)) then
			Supply.send()
		end
	end)

	local function renderLines()
		for _, x in made do
			x:Destroy()
		end
		table.clear(made)
		for n, line in Supply.cart() do
			local e = Supply.index().byId[line.p]
			if not e then
				continue
			end
			local f = Kit.frame(lines, `Line_{line.p}`, C.panel)
			f.LayoutOrder = n + 1
			f.Size = UDim2.new(1, -8, 0, 56)
			Theme.corner(f, 8)
			table.insert(made, f)
			local icon = Theme.label(f, "Icon", 22)
			icon.Position = UDim2.fromOffset(6, 0)
			icon.Size = UDim2.new(0, 34, 1, 0)
			icon.Text = e.product.icon or "📦"
			local name = Kit.line(f, "Name", 14, true)
			name.Position = UDim2.fromOffset(44, 6)
			name.Size = UDim2.new(1, -356, 0, 20)
			name.Text = if e.brand then `{e.title} · {e.brand}` else e.title
			local full, rest = OrderLogic.split(line.u, e.product.unitsPerBox)
			local boxes = Kit.line(f, "Boxes", 12, false, C.textMuted)
			boxes.Position = UDim2.fromOffset(44, 28)
			boxes.Size = UDim2.new(1, -356, 0, 18)
			boxes.Text = sheet.boxes(full, rest)
			local function change(units: number)
				Supply.setUnits(line.p, units)
			end
			local function small(text: string, x: number, act: () -> ()): TextButton
				local b = Kit.button(f, text, C.panelLight, 16)
				b.Text = text
				b.AnchorPoint = Vector2.new(1, 0.5)
				b.Position = UDim2.new(1, x, 0.5, 0)
				b.Size = UDim2.fromOffset(40, 44)
				Kit.press(b, act)
				return b
			end
			small("−", -262, function()
				change(line.u - 1)
			end)
			local field = Kit.input(f, "Units", 15)
			field.BackgroundColor3 = C.background
			field.AnchorPoint = Vector2.new(1, 0.5)
			field.Position = UDim2.new(1, -188, 0.5, 0)
			field.Size = UDim2.fromOffset(70, 44)
			field.Text = tostring(line.u)
			field.FocusLost:Connect(function()
				change(Kit.number(field.Text))
			end)
			small("+", -144, function()
				change(line.u + 1)
			end)
			local cost = Kit.line(f, "Cost", 14, true)
			cost.AnchorPoint = Vector2.new(1, 0)
			cost.Position = UDim2.new(1, -50, 0, 0)
			cost.Size = UDim2.new(0, 90, 1, 0)
			cost.TextXAlignment = Enum.TextXAlignment.Right
			cost.Text = Supply.money(OrderLogic.goods(e.product, line.u))
			small("×", -4, function()
				change(0)
			end)
		end
		local none = #Supply.cart() == 0
		empty.Visible, goShop.Visible = none, none
		empty.Text = t("supply.cart.emptyHint")
		goShop.Text = t("supply.cart.goShop")
	end

	local function renderModes()
		for mode, card in modes do
			local quote = Supply.quote(mode)
			local on = Supply.mode == mode
			card.button.BackgroundColor3 = if on then C.panelLight else C.panel
			card.title.Text =
				`{if on then "● " else "○ "}{MODE_ICON[mode]} {t(`supply.mode.{mode}`)}`
			card.title.TextColor3 = if on then C.gold else C.text
			local vehicle = if mode == "driver"
				then Supply.driverVehicle()
				else Supply.activeVehicle()
			card.cost.Text = if quote.freight > 0
				then `+{Supply.money(quote.freight)}`
				elseif vehicle then t("supply.mode.free")
				else ""
			card.cost.TextColor3 = if quote.freight > 0 then C.text else C.positive
			card.info.Text = if mode == "driver" and not vehicle
				then t("supply.mode.driver.none")
				else t(`supply.mode.{mode}.info`, {
					time = Supply.clock(quote.seconds),
					vehicle = if vehicle then t(`vehicle.{vehicle.id}`) else "",
					boxes = if vehicle then vehicle.capacity else 0,
				})
			card.how.Text = t(if how[mode] then "supply.mode.hide" else "supply.mode.how")
			card.steps.Visible = how[mode] == true
			card.steps.Text = t(`supply.mode.{mode}.steps`)
		end
	end

	local function renderSummary()
		local mode = Supply.mode
		local quote = Supply.quote(mode)
		local vehicle = if mode == "driver" then Supply.driverVehicle() else Supply.activeVehicle()
		local own = mode ~= "delivery" and vehicle ~= nil
		local values: { [string]: string } = {
			products = t("supply.sum.productsValue", {
				n = quote.products,
				u = Supply.int(quote.units),
			}),
			boxes = Supply.int(quote.boxes),
			vehicle = if own then `{quote.boxes} / {vehicle.capacity}` else "",
			trips = if own then tostring(quote.trips) else "",
			free = Supply.int(Supply.shop().free or 0),
			goods = Supply.money(quote.goods),
			freight = Supply.money(quote.freight),
			total = Supply.money(quote.total),
			left = Supply.money(Supply.cash() - quote.total),
			revenue = Supply.money(quote.revenue),
			profit = Supply.money(quote.profit),
		}
		for key, labels in sums do
			labels[1].Text =
				t(if key == "freight" then `supply.sum.freight.{mode}` else `supply.sum.{key}`)
			labels[2].Text = values[key]
			local row = labels[1].Parent :: Frame
			row.Visible = values[key] ~= ""
		end
		sums.total[2].TextColor3 = C.gold
		sums.left[2].TextColor3 = if Supply.cash() < quote.total then C.negative else C.text
		sums.free[2].TextColor3 = if quote.boxes > (Supply.shop().free or 0)
			then C.negative
			else C.text
		sums.profit[2].TextColor3 = if quote.profit >= 0 then C.positive else C.negative
		local problem = Supply.problem(mode, quote)
		confirm.Text = if Supply.sending
			then t("supply.cart.sending")
			else problem or t(
				`supply.cart.confirm.{mode}`,
				{ amount = Supply.money(quote.total) }
			)
		confirm.BackgroundColor3 = if problem or Supply.sending then C.panelLight else C.action
	end

	local function renderLists()
		for _, x in listMade do
			x:Destroy()
		end
		table.clear(listMade)
		for n, list in Supply.book.lists do
			local b = Kit.chip(saved, `List{n}`, 42)
			b.LayoutOrder = n * 2
			b.Text = `{list.n} ({#list.l})`
			Kit.press(b, function()
				Supply.addLines(list.l)
			end)
			local x = Kit.button(saved, `Remove{n}`, C.panelLight, 14)
			x.LayoutOrder = n * 2 + 1
			x.Text = "×"
			x.Size = UDim2.fromOffset(36, 42)
			Kit.press(x, function()
				Net.fire("RemoveSupplyList", list.n)
			end)
			table.insert(listMade, b)
			table.insert(listMade, x)
		end
		savedHint.Visible = #Supply.book.lists == 0
		savedHint.Text = t("supply.list.none")
	end

	function self.refresh()
		if not page.Visible then
			return
		end
		clear.Text = t("supply.cart.clear")
		again.Text = t("supply.cart.repeat")
		low.Text = t("supply.cart.low")
		fillButton.Text = t("supply.cart.fill")
		listName.PlaceholderText = t("supply.list.name")
		saveList.Text = t("supply.list.save")
		again.Visible = #(Supply.book.last or {}) > 0
		renderLines()
		renderModes()
		renderSummary()
		renderLists()
	end
	page:GetPropertyChangedSignal("Visible"):Connect(self.refresh)
	return self
end

return SupplyCart
