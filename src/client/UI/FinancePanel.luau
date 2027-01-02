--!strict
--[[
	FinancePanel: painel de Finanças. Quatro indicadores, o gráfico das
	últimas 4 horas (toque ou passe o mouse numa barra para ver o valor), o
	resultado de cada negócio, as últimas movimentações e o empréstimo.
	Só mostra o estado que veio do servidor.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FinanceLogic = require(ReplicatedStorage.Shared.Logic.FinanceLogic)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local Types = require(ReplicatedStorage.Shared.Types)
local ClientState = require(script.Parent.Parent.ClientState)
local Net = require(script.Parent.Parent.Net)
local Panel = require(script.Parent.Panel)
local Theme = require(script.Parent.Theme)
local Tile = require(script.Parent.Tile)

local FinancePanel = {}

local AXIS = 58 -- largura da escala do gráfico
local COLUMNS = FinanceLogic.KEEP

local panel: Panel.Panel
local tiles: { Tile.Tile } = {}
local chartTitle: TextLabel
local axis: { TextLabel } = {}
local bars: { { hit: TextButton, r: Frame, e: Frame } } = {}
local chartEmpty: TextLabel
local fromLabel: TextLabel
local nowLabel: TextLabel
local legend: TextLabel
local side: ScrollingFrame
local selected: number? = nil

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(n: number): string
	return Format.money(n, ClientState.locale())
end

local function tint(n: number): Color3
	return if n < 0 then Theme.colors.negative else Theme.colors.positive
end

-- Teto "redondo" da escala (1, 1,5, 2, 3, 4, 5, 7,5 e 10 vezes a casa), para ler sem esforço.
local function ceiling(peak: number): number
	local step = 10 ^ math.floor(math.log10(math.max(peak, 10)))
	for _, k in { 1, 1.5, 2, 3, 4, 5, 7.5 } do
		if peak <= k * step then
			return k * step
		end
	end
	return 10 * step
end

local function renderLegend(series: { any })
	local b = if selected then series[selected] else nil
	if b then
		legend.Text = t("finance.point", {
			min = (#series - (selected :: number)) * (FinanceLogic.BUCKET // 60),
			income = money(b.r),
			expense = money(b.e),
			profit = money(b.r - b.e),
		})
		return
	end
	local income, expense = 0, 0
	for _, x in series do
		income += x.r
		expense += x.e
	end
	legend.Text = t("finance.chartLegend", { income = money(income), expense = money(expense) })
end

local function title(order: number, text: string)
	local l = Theme.label(side, `Title{order}`, 15, Theme.fonts.bold, Theme.colors.gold)
	l.LayoutOrder = order
	l.Size = UDim2.new(1, -8, 0, 22)
	l.Text = text
end

local function pair(order: number, left: string, right: string, color: Color3)
	local row = Instance.new("Frame")
	row.Name = `Row{order}`
	row.LayoutOrder = order
	row.BackgroundColor3 = Theme.colors.panel
	row.Size = UDim2.new(1, -8, 0, 30)
	Theme.corner(row, 6)
	row.Parent = side
	local name = Theme.label(row, "Name", 13, Theme.fonts.body)
	name.Position = UDim2.fromOffset(8, 0)
	name.Size = UDim2.new(0.58, -8, 1, 0)
	name.TextWrapped = false
	name.TextTruncate = Enum.TextTruncate.AtEnd
	name.Text = left
	local value = Theme.label(row, "Value", 13, Theme.fonts.bold, color)
	value.Position = UDim2.fromScale(0.58, 0)
	value.Size = UDim2.new(0.42, -8, 1, 0)
	value.TextXAlignment = Enum.TextXAlignment.Right
	value.TextWrapped = false
	value.Text = right
end

local function note(order: number, text: string)
	local l = Theme.label(side, `Note{order}`, 13, Theme.fonts.body, Theme.colors.textMuted)
	l.LayoutOrder = order
	l.Size = UDim2.new(1, -8, 0, 0)
	l.AutomaticSize = Enum.AutomaticSize.Y
	l.Text = text
end

local function renderSide(state: Types.ClientState)
	for _, c in side:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local ids = {}
	for id in state.businesses do
		table.insert(ids, id)
	end
	-- Do que mais lucra para o que mais perde.
	local function profit(id: string): number
		local b = state.businesses[id]
		return b.revenue - b.expenses
	end
	table.sort(ids, function(a, b)
		if profit(a) == profit(b) then
			return a < b
		end
		return profit(a) > profit(b)
	end)
	title(1, t("finance.byBusiness"))
	if #ids == 0 then
		note(2, t("finance.empty"))
	end
	for n, id in ids do
		pair(1 + n, t(`business.{id}`), money(profit(id)), tint(profit(id)))
	end
	-- Lucro sobre o vendido: mercadoria conta só quando vende (preço de
	-- tabela), a comprada e parada fica fora. O "?" explica a diferença.
	title(50, t("finance.soldTitle"))
	local sold = {}
	for _, id in ids do
		local b = state.businesses[id]
		local value = b.revenue - (b.cogs or 0) - (b.expenses - (b.bought or 0))
		table.insert(sold, { id = id, v = value })
	end
	table.sort(sold, function(a, b)
		if a.v == b.v then
			return a.id < b.id
		end
		return a.v > b.v
	end)
	for n, row in sold do
		pair(50 + n, t(`business.{row.id}`), money(row.v), tint(row.v))
	end
	title(100, t("finance.recent"))
	local recent = state.recent or {}
	if #recent == 0 then
		note(101, t("finance.noRecent"))
	end
	for n, entry in recent do
		local key = `tx.{entry.reason}`
		local text = t(key)
		pair(
			100 + n,
			if text == key then t("tx.other") else text,
			(if entry.amount > 0 then "+" else "") .. money(entry.amount),
			tint(entry.amount)
		)
	end
	local loan = (state :: any).loan
	if loan then
		title(200, t("finance.loan"))
		note(
			201,
			if loan.owe > 0
				then t("loan.owe", { owe = money(loan.owe), inst = money(loan.inst) })
				else t("loan.hint")
		)
		local b = Theme.button(side, "Loan", Theme.colors.actionDark)
		b.LayoutOrder = 202
		b.Size = UDim2.new(1, -8, 0, Theme.TOUCH_MIN)
		b.TextSize = 14
		b.Text = if loan.owe > 0
			then t("loan.repay", { amount = money(loan.owe) })
			else t("loan.take", { amount = money(loan.limit) })
		b.Activated:Connect(function()
			if loan.owe > 0 then
				Net.fire("RepayLoan")
			else
				Net.fire("TakeLoan", loan.limit)
			end
		end)
	end
end

local function render()
	local state = ClientState.get()
	if not state then
		return
	end
	local totals = state.totals
	tiles[1].set(t("finance.personal"), money(state.personalCash), nil, Theme.colors.positive)
	tiles[2].set(t("finance.revenue"), money(totals.revenue))
	tiles[3].set(t("finance.expenses"), money(totals.expenses))
	local soldTotal = 0
	for _, b in state.businesses do
		soldTotal += b.revenue - (b.cogs or 0) - (b.expenses - (b.bought or 0))
	end
	tiles[4].set(
		t("finance.cashProfit"),
		money(totals.profit),
		t("finance.soldProfit", { value = money(soldTotal) }),
		tint(totals.profit)
	)
	chartTitle.Text = t("finance.chart")
	fromLabel.Text = t("finance.from")
	nowLabel.Text = t("finance.now")
	chartEmpty.Text = t("finance.chartEmpty")
	local series: { { t: number, r: number, e: number } } = state.finance or {}
	local peak = 0
	for _, b in series do
		peak = math.max(peak, b.r, b.e)
	end
	chartEmpty.Visible = peak == 0
	local top = ceiling(peak)
	for n, l in axis do
		l.Text = Format.compact(top * (3 - n) / 2, ClientState.locale())
	end
	for k, bar in bars do
		local b = series[k]
		bar.r.Size = UDim2.fromScale(0.42, if b then b.r / top else 0)
		bar.e.Size = UDim2.fromScale(0.42, if b then b.e / top else 0)
		bar.hit.BackgroundTransparency = if selected == k then 0.4 else 1
	end
	renderLegend(series)
	renderSide(state)
end

local function pick(k: number?)
	selected = k
	for n, bar in bars do
		bar.hit.BackgroundTransparency = if k == n then 0.4 else 1
	end
	local state = ClientState.get()
	renderLegend(state and state.finance or {})
end

local function build(page: Frame)
	tiles = Tile.row(page, 4, 0)
	local top = Tile.HEIGHT + 10
	local left = Instance.new("Frame")
	left.Name = "Chart"
	left.BackgroundTransparency = 1
	left.Position = UDim2.fromOffset(0, top)
	left.Size = UDim2.new(0.58, -6, 1, -top)
	left.Parent = page
	chartTitle = Theme.label(left, "ChartTitle", 15, Theme.fonts.bold, Theme.colors.gold)
	chartTitle.Size = UDim2.new(1, 0, 0, 22)

	local box = Instance.new("Frame")
	box.Name = "Box"
	box.BackgroundColor3 = Theme.colors.panel
	box.Position = UDim2.fromOffset(0, 26)
	box.Size = UDim2.new(1, 0, 1, -26 - 44)
	Theme.corner(box, 10)
	box.Parent = left
	local plot = Instance.new("Frame")
	plot.Name = "Plot"
	plot.BackgroundTransparency = 1
	plot.Position = UDim2.fromOffset(AXIS, 14)
	plot.Size = UDim2.new(1, -AXIS - 10, 1, -14 - 26)
	plot.Parent = box
	for n = 1, 3 do
		local y = (n - 1) / 2
		local grid = Instance.new("Frame")
		grid.Name = `Line{n}`
		grid.BackgroundColor3 = Theme.colors.textMuted
		grid.BackgroundTransparency = if n == 3 then 0.4 else 0.8
		grid.BorderSizePixel = 0
		grid.Position = UDim2.fromScale(0, y)
		grid.Size = UDim2.new(1, 0, 0, 1)
		grid.Parent = plot
		local l = Theme.label(plot, `Axis{n}`, 12, Theme.fonts.body, Theme.colors.textMuted)
		l.AnchorPoint = Vector2.new(1, 0.5)
		l.Position = UDim2.new(0, -6, y, 0)
		l.Size = UDim2.fromOffset(AXIS - 8, 16)
		l.TextXAlignment = Enum.TextXAlignment.Right
		l.TextWrapped = false
		axis[n] = l
	end
	for k = 1, COLUMNS do
		-- A coluna inteira é o alvo do toque, não só a barra.
		local hit = Instance.new("TextButton")
		hit.Name = `Col{k}`
		hit.Text = ""
		hit.AutoButtonColor = false
		hit.BackgroundColor3 = Theme.colors.panelLight
		hit.BackgroundTransparency = 1
		hit.BorderSizePixel = 0
		hit.Position = UDim2.fromScale((k - 1) / COLUMNS, 0)
		hit.Size = UDim2.fromScale(1 / COLUMNS, 1)
		hit.Parent = plot
		local function bar(name: string, x: number, color: Color3): Frame
			local f = Instance.new("Frame")
			f.Name = name
			f.AnchorPoint = Vector2.new(0, 1)
			f.Position = UDim2.fromScale(x, 1)
			f.Size = UDim2.fromScale(0.42, 0)
			f.BackgroundColor3 = color
			f.BorderSizePixel = 0
			f.Parent = hit
			return f
		end
		bars[k] = {
			hit = hit,
			r = bar("In", 0.05, Theme.colors.positive),
			e = bar("Out", 0.53, Theme.colors.negative),
		}
		hit.Activated:Connect(function()
			pick(k)
		end)
		hit.MouseEnter:Connect(function()
			pick(k)
		end)
		hit.MouseLeave:Connect(function()
			if selected == k then
				pick(nil)
			end
		end)
	end
	fromLabel = Theme.label(box, "From", 12, Theme.fonts.body, Theme.colors.textMuted)
	fromLabel.Position = UDim2.new(0, AXIS, 1, -22)
	fromLabel.Size = UDim2.new(0.5, -AXIS, 0, 16)
	nowLabel = Theme.label(box, "Now", 12, Theme.fonts.body, Theme.colors.textMuted)
	nowLabel.AnchorPoint = Vector2.new(1, 0)
	nowLabel.Position = UDim2.new(1, -10, 1, -22)
	nowLabel.Size = UDim2.new(0.4, 0, 0, 16)
	nowLabel.TextXAlignment = Enum.TextXAlignment.Right
	chartEmpty = Theme.label(plot, "Empty", 14, Theme.fonts.body, Theme.colors.textMuted)
	chartEmpty.Size = UDim2.fromScale(1, 1)
	chartEmpty.TextXAlignment = Enum.TextXAlignment.Center
	chartEmpty.ZIndex = 3
	legend = Theme.label(left, "Legend", 13, Theme.fonts.body)
	legend.AnchorPoint = Vector2.new(0, 1)
	legend.Position = UDim2.fromScale(0, 1)
	legend.Size = UDim2.new(1, 0, 0, 38)

	side = Instance.new("ScrollingFrame")
	side.Name = "Side"
	side.AnchorPoint = Vector2.new(1, 0)
	side.Position = UDim2.new(1, 0, 0, top)
	side.Size = UDim2.new(0.42, -6, 1, -top)
	side.BackgroundTransparency = 1
	side.BorderSizePixel = 0
	side.ScrollBarThickness = 5
	side.AutomaticCanvasSize = Enum.AutomaticSize.Y
	side.CanvasSize = UDim2.new()
	side.Parent = page
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = side
end

function FinancePanel.init(onOpen: () -> (), onHide: () -> ()): Panel.Panel
	panel = Panel.new({
		name = "EmpireFinance",
		size = Vector2.new(900, 560),
		text = t,
		title = "finance.title",
		help = "finance",
		onOpen = function()
			selected = nil
			render()
			onOpen()
		end,
		onHide = onHide,
	})
	build(panel.pages.main)
	-- Loja cheia muda o estado várias vezes por segundo: refaz as listas no
	-- máximo uma vez por segundo e não troca as peças da tela durante o clique.
	local waiting = false
	ClientState.subscribe(function()
		if waiting or not panel.isOpen() then
			return
		end
		waiting = true
		task.delay(1, function()
			waiting = false
			if panel.isOpen() then
				panel.refresh()
				render()
			end
		end)
	end)
	return panel
end

return FinancePanel
