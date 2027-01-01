--!strict
--[[
	AdminController: painel administrativo (V50, P4). Só abre para as contas
	que o servidor marca com `admin` no estado; o AdminService confere a conta
	de novo em cada pedido. À esquerda o formulário, à direita a lista.

	Todo pedido pede um segundo toque ("Confirmar") antes de sair.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Events = require(ReplicatedStorage.Shared.Config.Events)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local AdminLogic = require(ReplicatedStorage.Shared.Logic.AdminLogic)
local CatalogSearch = require(ReplicatedStorage.Shared.Logic.CatalogSearch)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Net = require(script.Parent.Parent.Net)
local Panel = require(script.Parent.Parent.UI.Panel)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)
local SettingsController = require(script.Parent.SettingsController)

local AdminController = {}

local FORM = 392
local ROW = 46
local CONFIRM = 3 -- segundos para o segundo toque
local KINDS = { "cash", "gems", "item", "goods", "delivery", "boost" }
local CALENDAR_KINDS = { "cash", "item", "goods", "delivery", "boost" }
local ICONS: { [string]: string } = {
	cash = "💵",
	item = "🎁",
	goods = "📦",
	delivery = "🚚",
	boost = "📣",
	gems = "💎",
}

local panel: Panel.Panel
local data: { [string]: any } = {}
local lists: { [string]: ScrollingFrame } = {}
local relabel: { () -> () } = {} -- textos fixos, refeitos ao trocar de idioma

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function integer(n: number): string
	return Format.integer(n, ClientState.locale())
end

local function request(tab: string)
	Net.fire("AdminRequest", tab)
end

local function describe(r: any): string
	if r.kind == "cash" then
		return if r.amount
			then Format.money(r.amount, ClientState.locale())
			else t("admin.cashMinutes", { n = r.minutes })
	elseif r.kind == "gems" then
		return t("reward.gems", { n = integer(r.n) })
	elseif r.kind == "item" then
		return `{r.n}x {t("item." .. r.id)}`
	elseif r.kind == "goods" then
		return t("reward.goods", { n = r.boxes, name = t("product." .. r.id) })
	elseif r.kind == "delivery" then
		return t("reward.delivery", { n = r.n })
	end
	return t("reward.boost", { pct = r.pct, min = r.minutes })
end

local function describeAll(list: { any }): string
	local out = {}
	for _, r in list do
		table.insert(out, describe(r))
	end
	return table.concat(out, ", ")
end

-- ------------------------------------------------------------- formulários

local function box(parent: Instance, name: string, key: string): TextBox
	local b = Instance.new("TextBox")
	Theme.quickFocus(b)
	b.Name = name
	b.BackgroundColor3 = Theme.colors.panelLight
	b.TextColor3 = Theme.colors.text
	b.PlaceholderColor3 = Theme.colors.textMuted
	b.Font = Theme.fonts.bold
	b.TextSize = 15
	b.Text = ""
	b.ClearTextOnFocus = false
	Theme.corner(b, 8)
	b.Parent = parent
	table.insert(relabel, function()
		b.PlaceholderText = t(key)
	end)
	return b
end

-- Botão que roda por uma lista de opções a cada toque.
local function cycle(parent: Instance, name: string, options: { string }, label: (string) -> string)
	local index = 1
	local b = Theme.button(parent, name, Theme.colors.panelLight)
	b.TextSize = 14
	local listeners: { () -> () } = {}
	local function paint()
		b.Text = label(options[index])
		for _, fn in listeners do
			fn()
		end
	end
	b.Activated:Connect(function()
		index = index % #options + 1
		paint()
	end)
	table.insert(relabel, paint)
	return b,
		function(): string
			return options[index]
		end,
		function(fn: () -> ())
			table.insert(listeners, fn)
		end
end

-- Nome digitado (ou id) -> id do item ou produto mais parecido.
local function find(kind: string, text: string): string?
	local wanted = CatalogSearch.normalize(text)
	if wanted == "" then
		return nil
	end
	local best, size = nil, math.huge
	local function try(id: string, name: string)
		local plain = CatalogSearch.normalize(name)
		if id == text or (string.find(plain, wanted, 1, true) and #plain < size) then
			best, size = id, if id == text then 0 else #plain
		end
	end
	if kind == "item" then
		for _, item in Catalog.all() do
			if item.layer ~= "floor" and item.layer ~= "edge" then
				try(item.id, t("item." .. item.id))
			end
		end
	else
		for _, p in Products.LIST do
			try(p.id, t("product." .. p.id))
		end
	end
	return best
end

-- Linha de prêmio: tipo, qual e quanto. read() devolve nil se vazia.
local function rewardLine(parent: Frame, y: number, kinds: { string }): () -> any?
	local kindButton, kind, onKind = cycle(parent, `Kind{y}`, kinds, function(k)
		return `{ICONS[k]} {t("admin.kind." .. k)}`
	end)
	kindButton.Position = UDim2.fromOffset(0, y)
	kindButton.Size = UDim2.new(0.38, -4, 0, Theme.TOUCH_MIN)
	local amount = box(parent, `Amount{y}`, "admin.amount")
	amount.Position = UDim2.new(0.38, 0, 0, y)
	amount.Size = UDim2.new(0.2, -4, 0, Theme.TOUCH_MIN)
	local which = box(parent, `Which{y}`, "admin.which")
	which.Position = UDim2.new(0.58, 0, 0, y)
	which.Size = UDim2.new(0.42, 0, 0, Theme.TOUCH_MIN)
	which.TextTruncate = Enum.TextTruncate.AtEnd
	local chosen: string? = nil
	local function needs(): boolean
		return kind() == "item" or kind() == "goods"
	end
	onKind(function()
		which.Visible = needs()
		chosen = nil
		which.Text = ""
	end)
	which.FocusLost:Connect(function()
		chosen = find(kind(), which.Text)
		if chosen then
			which.Text = t((if kind() == "item" then "item." else "product.") .. chosen)
		end
	end)
	return function(): any?
		local n = tonumber(amount.Text)
		if not n then
			return nil
		end
		return { kind = kind(), n = n, id = if needs() then chosen else nil }
	end
end

local function rewardsOf(lines: { () -> any? }): { any }
	local out = {}
	for _, read in lines do
		local r = read()
		if r then
			table.insert(out, r)
		end
	end
	return out
end

-- Botão que só envia no segundo toque.
local function submit(parent: Instance, name: string, key: string, action: () -> ()): TextButton
	local b = Theme.button(parent, name)
	b.TextSize = 15
	local armed = 0
	local function paint()
		b.Text = t(if armed > 0 then "admin.confirm" else key)
		b.BackgroundColor3 = if armed > 0 then Theme.colors.gold else Theme.colors.action
		b.TextColor3 = if armed > 0 then Theme.colors.background else Theme.colors.text
	end
	table.insert(relabel, paint)
	b.Activated:Connect(function()
		if armed > 0 then
			armed = 0
			paint()
			action()
			return
		end
		local token = os.clock()
		armed = token
		paint()
		task.delay(CONFIRM, function()
			if armed == token then
				armed = 0
				paint()
			end
		end)
	end)
	return b
end

local function form(page: Frame, help: string): Frame
	local f = Instance.new("Frame")
	f.Name = "Form"
	f.BackgroundColor3 = Theme.colors.panel
	f.Size = UDim2.new(0, FORM, 1, 0)
	Theme.corner(f, 12)
	Theme.padding(f, 10)
	f.Parent = page
	local l = Theme.label(f, "Help", 13, Theme.fonts.body, Theme.colors.textMuted)
	l.Size = UDim2.new(1, 0, 0, 32)
	l.TextYAlignment = Enum.TextYAlignment.Top
	table.insert(relabel, function()
		l.Text = t(help)
	end)
	return f
end

local function list(page: Frame, tab: string, left: number)
	local s = Instance.new("ScrollingFrame")
	s.Name = "List"
	s.Position = UDim2.fromOffset(left, 0)
	s.Size = UDim2.new(1, -left, 1, 0)
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 6
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.Parent = page
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = s
	lists[tab] = s
end

local function two(y: number, a: TextBox, b: TextBox)
	a.Position = UDim2.fromOffset(0, y)
	a.Size = UDim2.new(0.5, -3, 0, Theme.TOUCH_MIN)
	b.Position = UDim2.new(0.5, 3, 0, y)
	b.Size = UDim2.new(0.5, -3, 0, Theme.TOUCH_MIN)
end

local function wide(o: GuiObject, y: number)
	o.Position = UDim2.fromOffset(0, y)
	o.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
end

local function fire(action: string, payload: any, tab: string)
	Net.fire("AdminAction", action, payload, tab)
end

local function buildCalendar(page: Frame)
	local f = form(page, "admin.help.calendar")
	local date = box(f, "Date", "admin.date")
	wide(date, 44)
	local read = rewardLine(f, 94, CALENDAR_KINDS)
	local big = cycle(f, "Big", { "no", "yes" }, function(v)
		return t("admin.big." .. v)
	end)
	local isBig = false
	big.Activated:Connect(function()
		isBig = not isBig
	end)
	wide(big, 144)
	wide(
		submit(f, "Save", "admin.calendarSet", function()
			fire("calendarSet", { date = date.Text, reward = read(), big = isBig }, "calendar")
		end),
		194
	)
	list(page, "calendar", FORM + 10)
end

local function eventIds(): { string }
	local ids = {}
	for _, e in Events.LIST do
		table.insert(ids, e.id)
	end
	return ids
end

local function buildEvents(page: Frame)
	local f = form(page, "admin.help.events")
	local pick, id = cycle(f, "Event", eventIds(), function(v)
		return `{(Events.get(v) :: Events.Event).icon} {t(`event.{v}.name`)}`
	end)
	wide(pick, 44)
	local from, to = box(f, "From", "admin.from"), box(f, "To", "admin.to")
	two(94, from, to)
	wide(
		submit(f, "Save", "admin.eventAdd", function()
			fire("eventAdd", { id = id(), from = from.Text, to = to.Text }, "events")
		end),
		144
	)
	list(page, "events", FORM + 10)
end

local function buildCodes(page: Frame)
	local f = form(page, "admin.help.codes")
	local code = box(f, "Code", "admin.code")
	wide(code, 34)
	local from, to = box(f, "From", "admin.from"), box(f, "To", "admin.to")
	two(80, from, to)
	local max, per = box(f, "Max", "admin.max"), box(f, "Per", "admin.per")
	two(126, max, per)
	local lines = { rewardLine(f, 172, KINDS), rewardLine(f, 218, KINDS) }
	wide(
		submit(f, "Save", "admin.codeAdd", function()
			fire("codeAdd", {
				code = code.Text,
				from = from.Text,
				to = to.Text,
				max = tonumber(max.Text) or 0,
				per = tonumber(per.Text) or 1,
				rewards = rewardsOf(lines),
			}, "codes")
		end),
		264
	)
	list(page, "codes", FORM + 10)
end

local function message(f: Frame, y: number): () -> string
	local b, value = cycle(f, "Message", AdminLogic.MESSAGES, function(v)
		return t("gift.msg." .. v)
	end)
	wide(b, y)
	return value
end

local function buildCampaigns(page: Frame)
	local f = form(page, "admin.help.campaigns")
	local msg = message(f, 40)
	local from, to = box(f, "From", "admin.from"), box(f, "To", "admin.to")
	two(88, from, to)
	local lines = { rewardLine(f, 136, KINDS), rewardLine(f, 184, KINDS) }
	wide(
		submit(f, "Save", "admin.campaignAdd", function()
			fire(
				"campaignAdd",
				{ message = msg(), from = from.Text, to = to.Text, rewards = rewardsOf(lines) },
				"campaigns"
			)
		end),
		232
	)
	list(page, "campaigns", FORM + 10)
end

local target: TextBox
local function buildSend(page: Frame)
	local f = form(page, "admin.help.send")
	target = box(f, "Player", "admin.player")
	wide(target, 40)
	local msg = message(f, 88)
	local lines = { rewardLine(f, 136, KINDS), rewardLine(f, 184, KINDS) }
	wide(
		submit(f, "Save", "admin.sendNow", function()
			fire(
				"send",
				{ userId = tonumber(target.Text), message = msg(), rewards = rewardsOf(lines) },
				"send"
			)
		end),
		232
	)
	list(page, "send", FORM + 10)
end

-- ------------------------------------------------------------------ listas

local function clear(parent: Instance)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

local function row(
	tab: string,
	order: number,
	title: string,
	detail: string,
	button: { text: string, on: boolean?, act: () -> () }?
)
	local r = Instance.new("Frame")
	r.Name = `Row{order}`
	r.LayoutOrder = order
	r.BackgroundColor3 = Theme.colors.panel
	r.Size = UDim2.new(1, -10, 0, ROW + 10)
	Theme.corner(r, 10)
	r.Parent = lists[tab]
	local right = if button then 128 else 12
	local a = Theme.label(r, "Title", 15, Theme.fonts.bold)
	a.Position = UDim2.fromOffset(12, 6)
	a.Size = UDim2.new(1, -right - 12, 0, 20)
	a.TextWrapped = false
	a.TextTruncate = Enum.TextTruncate.AtEnd
	a.Text = title
	local b = Theme.label(r, "Detail", 13, Theme.fonts.body, Theme.colors.textMuted)
	b.Position = UDim2.fromOffset(12, 28)
	b.Size = UDim2.new(1, -right - 12, 0, 20)
	b.TextWrapped = false
	b.TextTruncate = Enum.TextTruncate.AtEnd
	b.Text = detail
	if button then
		local k = Theme.button(
			r,
			"Act",
			if button.on == false then Theme.colors.action else Theme.colors.panelLight
		)
		k.AnchorPoint = Vector2.new(1, 0.5)
		k.Position = UDim2.new(1, -8, 0.5, 0)
		k.Size = UDim2.fromOffset(112, Theme.TOUCH_MIN)
		k.TextSize = 14
		k.Text = button.text
		k.Activated:Connect(button.act)
	end
end

local function empty(tab: string)
	local l = Theme.label(lists[tab], "Empty", 15, Theme.fonts.body, Theme.colors.textMuted)
	l.Size = UDim2.new(1, -10, 0, 60)
	l.TextXAlignment = Enum.TextXAlignment.Center
	l.Text = t("admin.empty")
end

local function toggle(on: boolean, act: () -> ())
	return { text = t(if on then "admin.turnOff" else "admin.turnOn"), on = on, act = act }
end

local function span(e: any): string
	return t("event.dates", { from = e.from, to = e.to })
end

local RENDER: { [string]: (d: any) -> number } = {
	calendar = function(d)
		local dates = {}
		for date in d.calendar do
			table.insert(dates, date)
		end
		table.sort(dates)
		for i, date in dates do
			local r = d.calendar[date]
			row(
				"calendar",
				i,
				date .. (if r.big then " ⭐" else ""),
				describe(r),
				if date > d.today
					then {
						text = t("admin.clear"),
						act = function()
							fire("calendarClear", { date = date }, "calendar")
						end,
					}
					else nil
			)
		end
		return #dates
	end,
	events = function(d)
		for i, e in d.events do
			local event = Events.get(e.id) :: Events.Event
			local note = if e.extra then t("admin.scheduled") else t("admin.yearly")
			row(
				"events",
				i,
				`{event.icon} {t(`event.{e.id}.name`)}`,
				`{span(e)} · {note}`,
				toggle(e.on, function()
					fire("eventToggle", { key = e.key, on = not e.on }, "events")
				end)
			)
		end
		return #d.events
	end,
	codes = function(d)
		for i, c in d.codes do
			local used = if c.max > 0
				then t("admin.used", { n = integer(c.used or 0), max = integer(c.max) })
				else t("admin.noLimit")
			row(
				"codes",
				i,
				`{c.code} · {describeAll(c.r)}`,
				`{span(c)} · {used} · {t("admin.perPlayer", { n = c.per })}`,
				toggle(c.on, function()
					fire("codeToggle", { code = c.code, on = not c.on }, "codes")
				end)
			)
		end
		return #d.codes
	end,
	campaigns = function(d)
		for i, c in d.campaigns do
			row(
				"campaigns",
				i,
				t("gift.msg." .. c.m),
				`{span(c)} · {describeAll(c.r)}`,
				toggle(c.on, function()
					fire("campaignToggle", { id = c.id, on = not c.on }, "campaigns")
				end)
			)
		end
		return #d.campaigns
	end,
	send = function(d)
		for i, p in d.players do
			row("send", i, p.name, tostring(p.id), {
				text = t("admin.choose"),
				act = function()
					target.Text = tostring(p.id)
				end,
			})
		end
		return #d.players
	end,
	log = function(d)
		for i, e in d.log do
			local failed = string.match(e.a, "^(%a+)%.failed$")
			local name = t("admin.act." .. (failed or e.a))
			row(
				"log",
				i,
				if failed then t("admin.failed", { name = name }) else name,
				`{os.date("%Y-%m-%d %H:%M", e.t)} · {e.by} · {e.p}`
			)
		end
		return #d.log
	end,
}

-- ------------------------------------------------------------------ números

local STATS = {
	{ "active", "new", "d1", "d7", "d30" },
	{ "daily", "streak", "event", "code", "campaign" },
	{ "cash", "gems", "buys", "robux", "conversion" },
	{ "parcels", "floors" },
}
local statCells: { [string]: TextLabel } = {}
local chart: Frame

local function buildStats(page: Frame)
	for y, line in STATS do
		for x, id in line do
			local c = Instance.new("Frame")
			c.Name = id
			c.BackgroundColor3 = Theme.colors.panel
			c.Position = UDim2.new((x - 1) / 5, 0, 0, (y - 1) * 62)
			c.Size = UDim2.new(0.2, -6, 0, 56)
			Theme.corner(c, 10)
			c.Parent = page
			local v = Theme.label(c, "Value", 18, Theme.fonts.title)
			v.Position = UDim2.fromOffset(10, 6)
			v.Size = UDim2.new(1, -20, 0, 24)
			v.TextWrapped = false
			statCells[id] = v
			local n = Theme.label(c, "Name", 12, Theme.fonts.body, Theme.colors.textMuted)
			n.Position = UDim2.fromOffset(10, 32)
			n.Size = UDim2.new(1, -14, 0, 18)
			n.TextWrapped = false
			table.insert(relabel, function()
				n.Text = t("admin.stat." .. id)
			end)
		end
	end
	local title = Theme.label(page, "ChartTitle", 13, Theme.fonts.bold, Theme.colors.textMuted)
	title.Position = UDim2.fromOffset(0, 190)
	title.Size = UDim2.new(1, 0, 0, 20)
	table.insert(relabel, function()
		title.Text = t("admin.chart")
	end)
	chart = Instance.new("Frame")
	chart.Name = "Chart"
	chart.BackgroundTransparency = 1
	chart.Position = UDim2.fromOffset(0, 214)
	chart.Size = UDim2.new(1, 0, 1, -214)
	chart.Parent = page
end

local function renderStats(d: any)
	local days = d.stats
	local sum: { [string]: number } = {}
	local cohort = { d1 = 0, d7 = 0, d30 = 0 }
	for i, day in days do
		if i > #days - 7 then
			for name, n in day.n do
				sum[name] = (sum[name] or 0) + n
			end
			-- Retenção: quem voltou, sobre quem era novo 1 ou 7 dias antes.
			for name, back in { d1 = 1, d7 = 7 } do
				local before = days[i - back]
				cohort[name] += if before then before.n.new or 0 else 0
			end
		end
	end
	local function pct(a: number, b: number): string
		return if b > 0 then `{math.floor(a / b * 100 + 0.5)}%` else "-"
	end
	for id, cell in statCells do
		if id == "cash" then
			cell.Text = Format.money(sum.cash or 0, ClientState.locale())
		elseif id == "d1" or id == "d7" then
			cell.Text = pct(sum[id] or 0, cohort[id])
		elseif id == "conversion" then
			cell.Text = pct(sum.buys or 0, sum.active or 0)
		else
			cell.Text = integer(sum[id] or 0)
		end
	end
	clear(chart)
	local top = 1
	for _, day in days do
		top = math.max(top, day.n.active or 0)
	end
	for i, day in days do
		local n = day.n.active or 0
		local slot = Instance.new("Frame")
		slot.Name = `Day{i}`
		slot.BackgroundTransparency = 1
		slot.Position = UDim2.fromScale((i - 1) / #days, 0)
		slot.Size = UDim2.fromScale(1 / #days, 1)
		slot.Parent = chart
		local bar = Instance.new("Frame")
		bar.Name = "Bar"
		bar.BackgroundColor3 = if i == #days then Theme.colors.gold else Theme.colors.positive
		bar.AnchorPoint = Vector2.new(0.5, 1)
		bar.Position = UDim2.new(0.5, 0, 1, -18)
		bar.Size = UDim2.new(0.6, 0, n / top, -36 * n / top + 2)
		Theme.corner(bar, 4)
		bar.Parent = slot
		local date = Theme.label(slot, "Date", 11, Theme.fonts.body, Theme.colors.textMuted)
		date.AnchorPoint = Vector2.new(0, 1)
		date.Position = UDim2.fromScale(0, 1)
		date.Size = UDim2.new(1, 0, 0, 16)
		date.TextXAlignment = Enum.TextXAlignment.Center
		date.Text = `{string.sub(day.date, 9)}/{string.sub(day.date, 6, 7)}`
		local value = Theme.label(slot, "Value", 11, Theme.fonts.bold)
		value.AnchorPoint = Vector2.new(0, 1)
		value.Position = UDim2.new(0, 0, 1 - n / top, 36 * n / top - 20)
		value.Size = UDim2.new(1, 0, 0, 14)
		value.TextXAlignment = Enum.TextXAlignment.Center
		value.Text = integer(n)
	end
end

-- ------------------------------------------------------------------ geral

local function render()
	if not panel.isOpen() then
		return
	end
	panel.refresh()
	local tab = panel.tab
	local d = data[tab]
	if tab == "stats" then
		if d then
			renderStats(d)
		end
		return
	end
	clear(lists[tab])
	if d and RENDER[tab](d) == 0 then
		empty(tab)
	end
end

local function retext()
	for _, fn in relabel do
		fn()
	end
end

function AdminController.open(tab: string?)
	panel.open(tab)
end

function AdminController.init()
	panel = Panel.new({
		name = "EmpireAdmin",
		size = Vector2.new(1040, 620),
		title = "admin.title",
		tabKey = "admin.tab.",
		text = t,
		tabs = {
			{ id = "calendar", icon = "📅" },
			{ id = "events", icon = "🎉" },
			{ id = "codes", icon = "🎟" },
			{ id = "campaigns", icon = "📣" },
			{ id = "send", icon = "📨" },
			{ id = "log", icon = "📜" },
			{ id = "stats", icon = "📊" },
		},
		onOpen = function()
			HudController.setFocus(true)
		end,
		onHide = function()
			HudController.setFocus(false)
		end,
		onTab = function(tab)
			request(tab)
			render()
		end,
	})
	buildCalendar(panel.pages.calendar)
	buildEvents(panel.pages.events)
	buildCodes(panel.pages.codes)
	buildCampaigns(panel.pages.campaigns)
	buildSend(panel.pages.send)
	list(panel.pages.log, "log", 0)
	buildStats(panel.pages.stats)
	retext()
end

function AdminController.start()
	SettingsController.setAdminOpen(function()
		panel.open()
	end)
	Net.remote("AdminSync").OnClientEvent:Connect(function(d: any)
		data[d.tab] = d
		render()
	end)
	local locale = ClientState.locale()
	ClientState.subscribe(function()
		if ClientState.locale() ~= locale then
			locale = ClientState.locale()
			retext()
			render()
		end
	end)
end

return AdminController
