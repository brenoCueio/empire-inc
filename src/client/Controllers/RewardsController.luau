--!strict
--[[
	RewardsController: painel do presente (V50, P2).

	Bônus e Conquistas. Abas: Diário (calendário do mês), Sequência (7 dias),
	Objetivos, Desafios, Conquistas, Eventos e Códigos.
	O servidor manda tudo pronto (RewardsSync); aqui só se desenha e se pede o
	resgate. O painel nunca abre sozinho: o botão do HUD mostra um ponto
	quando há prêmio esperando.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Missions = require(ReplicatedStorage.Shared.Config.Missions)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Net = require(script.Parent.Parent.Net)
local Celebration = require(script.Parent.Parent.UI.Celebration)
local EventPage = require(script.Parent.Parent.UI.EventPage)
local GoalPage = require(script.Parent.Parent.UI.GoalPage)
local ItemView = require(script.Parent.Parent.UI.ItemView)
local Panel = require(script.Parent.Parent.UI.Panel)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)

local RewardsController = {}

local ICONS: { [string]: string } = {
	cash = "💵",
	item = "🎁",
	goods = "📦",
	delivery = "🚚",
	boost = "📣",
	gems = "💎",
}
local SIMS = 12
local BLUE = Color3.fromRGB(58, 84, 140)
local GOLD_DARK = Color3.fromRGB(92, 74, 30)
local GREEN_DARK = Color3.fromRGB(28, 78, 54)

local panel: Panel.Panel
local view: any = nil
local nextAt = 0 -- os.clock() da próxima virada de dia
local claimAt = 0

-- Diário
local grid: Frame
local weekdays: { TextLabel } = {}
local monthLabel: TextLabel
local todayBox: Frame
local todayPrize: Frame
local todayName: TextLabel
local todayTitle: TextLabel
local countdown: TextLabel
local claimDaily: TextButton
local upcoming: TextLabel
local simBar: ScrollingFrame
-- Sequência
local streakTitle: TextLabel
local streakInfo: TextLabel
local streakRow: Frame
local streakBar: Frame
local claimStreak: TextButton
-- Códigos
local codeLabel: TextLabel
local codeBox: TextBox
local codeButton: TextButton
local giftsTitle: TextLabel
local giftsList: ScrollingFrame
local gemsTitle: TextLabel
local gemsList: ScrollingFrame

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function clear(parent: Instance)
	for _, c in parent:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
end

-- "$150,00", "2x Aquário", "2 caixas: Macarrão", "+25% por 30 min"...
local function describe(g: any): string
	if g.kind == "cash" then
		return Format.money(g.a or 0, ClientState.locale())
	elseif g.kind == "item" then
		local name = t("item." .. g.id)
		return if (g.n or 1) > 1 then `{g.n}x {name}` else name
	elseif g.kind == "goods" then
		return t("reward.goods", { n = g.n, name = t("product." .. g.id) })
	elseif g.kind == "delivery" then
		return t("reward.delivery", { n = g.n })
	elseif g.kind == "boost" then
		return t("reward.boost", { pct = g.pct, min = math.floor((g.sec or 0) / 60) })
	elseif g.kind == "gems" then
		return t("reward.gems", { n = Format.integer(g.n or 0, ClientState.locale()) })
	end
	return ""
end

-- Versão curta para o quadradinho do calendário.
local function short(g: any): string
	if g.kind == "cash" then
		return "$" .. Format.integer(g.a or 0, ClientState.locale())
	elseif g.kind == "boost" then
		return `+{g.pct}%`
	end
	return `x{g.n or 1}`
end

-- Desenho do prêmio: item em 3D, ou o símbolo do tipo.
local function picture(parent: Instance, g: any, textSize: number, spin: boolean?)
	local item = if g.kind == "item" then Catalog.get(g.id) else nil
	if item then
		local v = ItemView.new(parent, item, UDim2.fromScale(1, 1), UDim2.new(), spin)
		v.BackgroundTransparency = 1
		return
	end
	local icon = Theme.label(parent, "Icon", textSize, Theme.fonts.bold)
	icon.Size = UDim2.fromScale(1, 1)
	icon.TextXAlignment = Enum.TextXAlignment.Center
	icon.Text = ICONS[g.kind] or "🎁"
end

-- ------------------------------------------------------------------ montar

local function buildDaily(page: Frame)
	local left = Instance.new("Frame")
	left.Name = "Calendar"
	left.BackgroundTransparency = 1
	left.Size = UDim2.new(1, -262, 1, 0)
	left.Parent = page
	for n = 1, 7 do
		local w = Theme.label(left, `W{n}`, 12, Theme.fonts.bold, Theme.colors.textMuted)
		w.Position = UDim2.fromScale((n - 1) / 7, 0)
		w.Size = UDim2.new(1 / 7, 0, 0, 18)
		w.TextXAlignment = Enum.TextXAlignment.Center
		weekdays[n] = w
	end
	grid = Instance.new("Frame")
	grid.Name = "Grid"
	grid.BackgroundTransparency = 1
	grid.Position = UDim2.fromOffset(0, 20)
	grid.Size = UDim2.new(1, 0, 1, -20)
	grid.Parent = left

	todayBox = Instance.new("Frame")
	todayBox.Name = "Today"
	todayBox.AnchorPoint = Vector2.new(1, 0)
	todayBox.Position = UDim2.fromScale(1, 0)
	todayBox.Size = UDim2.new(0, 250, 1, 0)
	todayBox.BackgroundColor3 = Theme.colors.panel
	Theme.corner(todayBox, 12)
	Theme.padding(todayBox, 10)
	todayBox.Parent = page
	monthLabel = Theme.label(todayBox, "Month", 16, Theme.fonts.title, Theme.colors.gold)
	monthLabel.Size = UDim2.new(1, 0, 0, 20)
	todayTitle = Theme.label(todayBox, "TodayTitle", 13, Theme.fonts.bold, Theme.colors.textMuted)
	todayTitle.Position = UDim2.fromOffset(0, 22)
	todayTitle.Size = UDim2.new(1, 0, 0, 18)
	todayPrize = Instance.new("Frame")
	todayPrize.Name = "Prize"
	todayPrize.BackgroundColor3 = BLUE
	todayPrize.Position = UDim2.fromOffset(0, 44)
	todayPrize.Size = UDim2.new(1, 0, 1, -232)
	Theme.corner(todayPrize, 10)
	todayPrize.Parent = todayBox
	todayName = Theme.label(todayBox, "PrizeName", 16, Theme.fonts.bold)
	todayName.AnchorPoint = Vector2.new(0, 1)
	todayName.Position = UDim2.new(0, 0, 1, -140)
	todayName.Size = UDim2.new(1, 0, 0, 40)
	todayName.TextXAlignment = Enum.TextXAlignment.Center
	claimDaily = Theme.button(todayBox, "Claim", Theme.colors.action)
	claimDaily.AnchorPoint = Vector2.new(0, 1)
	claimDaily.Position = UDim2.new(0, 0, 1, -90)
	claimDaily.Size = UDim2.new(1, 0, 0, 46)
	countdown = Theme.label(todayBox, "Countdown", 13, Theme.fonts.bold, Theme.colors.textMuted)
	countdown.AnchorPoint = Vector2.new(0, 1)
	countdown.Position = UDim2.new(0, 0, 1, -62)
	countdown.Size = UDim2.new(1, 0, 0, 20)
	countdown.TextXAlignment = Enum.TextXAlignment.Center
	upcoming = Theme.label(todayBox, "Upcoming", 12, Theme.fonts.body, Theme.colors.textMuted)
	upcoming.AnchorPoint = Vector2.new(0, 1)
	upcoming.Position = UDim2.fromScale(0, 1)
	upcoming.Size = UDim2.new(1, 0, 0, 58)
	upcoming.TextYAlignment = Enum.TextYAlignment.Top

	-- Datas simuladas, só no Modo de teste.
	simBar = Instance.new("ScrollingFrame")
	simBar.Name = "Sims"
	simBar.AnchorPoint = Vector2.new(0, 1)
	simBar.Position = UDim2.fromScale(0, 1)
	simBar.Size = UDim2.new(1, -262, 0, 34)
	simBar.BackgroundColor3 = Theme.colors.actionDark
	simBar.BorderSizePixel = 0
	simBar.ScrollBarThickness = 3
	simBar.ScrollingDirection = Enum.ScrollingDirection.X
	simBar.AutomaticCanvasSize = Enum.AutomaticSize.X
	simBar.CanvasSize = UDim2.new()
	simBar.Visible = false
	simBar.Parent = page
	local list = Instance.new("UIListLayout")
	list.FillDirection = Enum.FillDirection.Horizontal
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = simBar
	for n = 1, SIMS do
		local b = Theme.button(simBar, `Sim{n}`, Theme.colors.panelLight)
		b.LayoutOrder = n
		b.Size = UDim2.fromOffset(104, 28)
		b.TextSize = 12
		b.Activated:Connect(function()
			Net.fire("DevCommand", "reward", n)
		end)
	end
end

local function buildStreak(page: Frame)
	streakTitle = Theme.label(page, "Title", 18, Theme.fonts.title)
	streakTitle.Size = UDim2.new(1, 0, 0, 24)
	streakInfo = Theme.label(page, "Info", 14, Theme.fonts.body, Theme.colors.textMuted)
	streakInfo.Position = UDim2.fromOffset(0, 26)
	streakInfo.Size = UDim2.new(1, 0, 0, 36)
	streakInfo.TextYAlignment = Enum.TextYAlignment.Top
	local track = Instance.new("Frame")
	track.Name = "Track"
	track.Position = UDim2.fromOffset(0, 68)
	track.Size = UDim2.new(1, 0, 0, 12)
	track.BackgroundColor3 = Theme.colors.panelLight
	Theme.corner(track, 6)
	track.Parent = page
	streakBar = Instance.new("Frame")
	streakBar.Name = "Fill"
	streakBar.BackgroundColor3 = Theme.colors.gold
	streakBar.Size = UDim2.fromScale(0, 1)
	Theme.corner(streakBar, 6)
	streakBar.Parent = track
	streakRow = Instance.new("Frame")
	streakRow.Name = "Week"
	streakRow.BackgroundTransparency = 1
	streakRow.Position = UDim2.fromOffset(0, 90)
	streakRow.Size = UDim2.new(1, 0, 1, -150)
	streakRow.Parent = page
	claimStreak = Theme.button(page, "Claim", Theme.colors.action)
	claimStreak.AnchorPoint = Vector2.new(0.5, 1)
	claimStreak.Position = UDim2.fromScale(0.5, 1)
	claimStreak.Size = UDim2.fromOffset(320, 48)
end

-- Metade de baixo da aba Códigos: título e lista rolável.
local function column(page: Frame, name: string, x: number): (TextLabel, ScrollingFrame)
	local title = Theme.label(page, name .. "Title", 16, Theme.fonts.title, Theme.colors.gold)
	title.Position = UDim2.new(x, if x > 0 then 6 else 0, 0, 106)
	title.Size = UDim2.new(0.5, -6, 0, 22)
	local s = Instance.new("ScrollingFrame")
	s.Name = name
	s.Position = UDim2.new(x, if x > 0 then 6 else 0, 0, 134)
	s.Size = UDim2.new(0.5, -6, 1, -134)
	s.BackgroundTransparency = 1
	s.BorderSizePixel = 0
	s.ScrollBarThickness = 5
	s.ScrollingDirection = Enum.ScrollingDirection.Y
	s.AutomaticCanvasSize = Enum.AutomaticSize.Y
	s.CanvasSize = UDim2.new()
	s.Parent = page
	local layout = Instance.new("UIListLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Padding = UDim.new(0, 6)
	layout.Parent = s
	return title, s
end

local function buildCodes(codes: Frame)
	codeLabel = Theme.label(codes, "Hint", 15, Theme.fonts.body, Theme.colors.textMuted)
	codeLabel.Size = UDim2.new(1, 0, 0, 40)
	codeBox = Instance.new("TextBox")
	Theme.quickFocus(codeBox)
	codeBox.Name = "Code"
	codeBox.Position = UDim2.fromOffset(0, 48)
	codeBox.Size = UDim2.new(1, -170, 0, 46)
	codeBox.BackgroundColor3 = Theme.colors.panel
	codeBox.TextColor3 = Theme.colors.text
	codeBox.PlaceholderColor3 = Theme.colors.textMuted
	codeBox.Font = Theme.fonts.bold
	codeBox.TextSize = 18
	codeBox.Text = ""
	codeBox.ClearTextOnFocus = false
	Theme.corner(codeBox, 8)
	codeBox.Parent = codes
	codeButton = Theme.button(codes, "Redeem", Theme.colors.action)
	codeButton.AnchorPoint = Vector2.new(1, 0)
	codeButton.Position = UDim2.new(1, 0, 0, 48)
	codeButton.Size = UDim2.fromOffset(160, 46)
	codeButton.Activated:Connect(function()
		if #codeBox.Text > 0 then
			Net.fire("RedeemCode", string.sub(codeBox.Text, 1, 40))
		end
	end)
	giftsTitle, giftsList = column(codes, "Gifts", 0)
	gemsTitle, gemsList = column(codes, "Gems", 0.5)
end

-- ------------------------------------------------------------------ desenhar

local function line(parent: Instance, order: number, title: string, detail: string): Frame
	local f = Instance.new("Frame")
	f.Name = `Row{order}`
	f.LayoutOrder = order
	f.BackgroundColor3 = Theme.colors.panel
	f.Size = UDim2.new(1, -8, 0, 54)
	Theme.corner(f, 10)
	f.Parent = parent
	local a = Theme.label(f, "Title", 14, Theme.fonts.bold)
	a.Position = UDim2.fromOffset(10, 6)
	a.Size = UDim2.new(1, -20, 0, 20)
	a.TextWrapped = false
	a.TextTruncate = Enum.TextTruncate.AtEnd
	a.Text = title
	local b = Theme.label(f, "Detail", 13, Theme.fonts.body, Theme.colors.textMuted)
	b.Position = UDim2.fromOffset(10, 28)
	b.Size = UDim2.new(1, -20, 0, 18)
	b.TextWrapped = false
	b.TextTruncate = Enum.TextTruncate.AtEnd
	b.Text = detail
	return f
end

local function nothing(parent: Instance, key: string)
	local l = Theme.label(parent, "Empty", 14, Theme.fonts.body, Theme.colors.textMuted)
	l.Size = UDim2.new(1, -8, 0, 44)
	l.Text = t(key)
end

-- Presentes de campanha para resgatar e de onde veio cada diamante.
local function renderCodes()
	giftsTitle.Text = t("gift.title")
	gemsTitle.Text = t("gems.title")
	clear(giftsList)
	clear(gemsList)
	for i, c in view.campaigns or {} do
		local names = {}
		for _, g in c.g do
			table.insert(names, describe(g))
		end
		local row = line(giftsList, i, t("gift.msg." .. c.m), table.concat(names, ", "))
		for _, name in { "Title", "Detail" } do
			(row:FindFirstChild(name) :: TextLabel).Size = UDim2.new(1, -130, 0, 20)
		end
		local b = Theme.button(row, "Claim")
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -6, 0.5, 0)
		b.Size = UDim2.fromOffset(108, Theme.TOUCH_MIN)
		b.TextSize = 14
		b.Text = t("reward.claim")
		b.Activated:Connect(function()
			if os.clock() - claimAt >= 1 then
				claimAt = os.clock()
				Net.fire("ClaimCampaign", c.id)
			end
		end)
	end
	if #(view.campaigns or {}) == 0 then
		nothing(giftsList, "gift.none")
	end
	for i, g in view.gems or {} do
		line(
			gemsList,
			i,
			"💎 +" .. Format.integer(g.n, ClientState.locale()),
			`{t("gems.from." .. g.s)} · {os.date("%Y-%m-%d", g.t)}`
		)
	end
	if #(view.gems or {}) == 0 then
		nothing(gemsList, "gems.none")
	end
end

local function dayCell(index: number, day: any)
	local slot = view.first + index - 1
	local rows = math.ceil((view.first + #view.days) / 7)
	local cell = Instance.new("Frame")
	cell.Name = `Day{index}`
	cell.Position = UDim2.new((slot % 7) / 7, 2, (slot // 7) / rows, 2)
	cell.Size = UDim2.new(1 / 7, -4, 1 / rows, -4)
	local state = day.s
	cell.BackgroundColor3 = if state == "claimed"
		then GREEN_DARK
		elseif day.g.big then GOLD_DARK
		else Theme.colors.panel
	Theme.corner(cell, 8)
	if state == "today" or day.g.big then
		Theme.stroke(cell, Theme.colors.gold, if state == "today" then 3 else 1)
	end
	cell.Parent = grid
	local art = Instance.new("Frame")
	art.Name = "Art"
	art.BackgroundTransparency = 1
	art.Position = UDim2.new(0.2, 0, 0, 4)
	art.Size = UDim2.new(0.6, 0, 1, -20)
	art.Parent = cell
	picture(art, day.g, 20)
	local number = Theme.label(cell, "Number", 12, Theme.fonts.title)
	number.Position = UDim2.fromOffset(6, 2)
	number.Size = UDim2.fromOffset(24, 14)
	number.Text = tostring(index)
	local value = Theme.label(cell, "Value", 11, Theme.fonts.bold)
	value.AnchorPoint = Vector2.new(0, 1)
	value.Position = UDim2.new(0, 2, 1, -2)
	value.Size = UDim2.new(1, -4, 0, 14)
	value.TextXAlignment = Enum.TextXAlignment.Center
	value.TextWrapped = false
	value.Text = short(day.g)
	local mark = Theme.label(cell, "Mark", 13, Theme.fonts.title)
	mark.AnchorPoint = Vector2.new(1, 0)
	mark.Position = UDim2.new(1, -4, 0, 2)
	mark.Size = UDim2.fromOffset(20, 16)
	mark.TextXAlignment = Enum.TextXAlignment.Right
	if state == "claimed" then
		mark.Text = "✅"
	elseif state == "future" then
		mark.Text = "🔒"
		mark.TextSize = 10
		mark.TextTransparency = 0.35
	elseif state == "missed" or state == "before" then
		-- Perdido: escurecido; só o dia realmente perdido leva a marca.
		local shade = Instance.new("Frame")
		shade.Name = "Shade"
		shade.BackgroundColor3 = Theme.colors.background
		shade.BackgroundTransparency = 0.35
		shade.Size = UDim2.fromScale(1, 1)
		Theme.corner(shade, 8)
		shade.Parent = cell
		if state == "missed" then
			local lost = Theme.label(shade, "Lost", 11, Theme.fonts.bold, Theme.colors.negative)
			lost.Size = UDim2.fromScale(1, 1)
			lost.TextXAlignment = Enum.TextXAlignment.Center
			lost.Text = t("reward.missed")
		end
	end
end

local function setClaim(button: TextButton, ready: boolean, done: string)
	button.Text = t(if ready then "reward.claim" else done)
	button.BackgroundColor3 = if ready then Theme.colors.action else Theme.colors.panelLight
	button.AutoButtonColor = ready
end

local function renderDaily()
	local date = view.date
	monthLabel.Text = `{t("month." .. date.m)} {date.y}`
	for n, w in weekdays do
		w.Text = t("weekday." .. n)
	end
	clear(grid)
	for index, day in view.days do
		dayCell(index, day)
	end
	local today = view.days[date.d]
	todayTitle.Text = t("reward.today", { d = date.d })
	clear(todayPrize)
	picture(todayPrize, today.g, 60, true)
	todayName.Text = describe(today.g)
	setClaim(claimDaily, view.daily, "reward.claimed")
	local lines = {}
	for d = date.d + 1, math.min(#view.days, date.d + 3) do
		table.insert(lines, `{d}: {describe(view.days[d].g)}`)
	end
	upcoming.Text = if #view.pend > 0
		then t("reward.held", { n = #view.pend })
		elseif #lines > 0 then `{t("reward.next")}\n{table.concat(lines, "\n")}`
		else t("reward.monthEnd")
	local state = ClientState.get()
	local sandbox = state ~= nil and state.sandbox == true
	simBar.Visible = sandbox
	grid.Size = UDim2.new(1, 0, 1, if sandbox then -58 else -20)
	for n = 1, SIMS do
		local b = simBar:FindFirstChild(`Sim{n}`) :: TextButton?
		if b then
			b.Text = t("dev.reward." .. n)
		end
	end
end

local function renderStreak()
	local s = view.streak
	streakTitle.Text = t("streak.day", { n = s.count })
	streakInfo.Text = t("streak.info", { best = s.best, cycles = s.cycles })
	streakBar.Size = UDim2.fromScale(s.count / 7, 1)
	clear(streakRow)
	for n, grants in s.week do
		local card = Instance.new("Frame")
		card.Name = `Day{n}`
		-- O 7º dia é o prêmio grande: ocupa o dobro da largura.
		card.Position = UDim2.new((n - 1) / 8, 3, 0, 0)
		card.Size = UDim2.new(if n == 7 then 2 / 8 else 1 / 8, -6, 1, 0)
		local done = n < s.count or (n == s.count and not s.ready)
		card.BackgroundColor3 = if done
			then GREEN_DARK
			elseif n == 7 then GOLD_DARK
			else Theme.colors.panel
		Theme.corner(card, 10)
		if n == s.count or n == 7 then
			Theme.stroke(card, Theme.colors.gold, if n == s.count then 3 else 1)
		end
		card.Parent = streakRow
		local head = Theme.label(card, "Head", 13, Theme.fonts.title)
		head.Position = UDim2.fromOffset(0, 6)
		head.Size = UDim2.new(1, 0, 0, 18)
		head.TextXAlignment = Enum.TextXAlignment.Center
		head.Text = t("streak.short", { n = n }) .. (if done then " ✅" else "")
		local lines = {}
		for i, g in grants do
			local art = Instance.new("Frame")
			art.Name = `Art{i}`
			art.BackgroundTransparency = 1
			art.Position = UDim2.new((i - 1) / #grants, 4, 0, 28)
			art.Size = UDim2.new(1 / #grants, -8, 1, -88)
			art.Parent = card
			picture(art, g, if #grants > 1 and n < 7 then 22 else 34)
			table.insert(lines, describe(g))
		end
		local text = Theme.label(card, "Text", 12, Theme.fonts.bold)
		text.AnchorPoint = Vector2.new(0, 1)
		text.Position = UDim2.new(0, 4, 1, -4)
		text.Size = UDim2.new(1, -8, 0, 54)
		text.TextXAlignment = Enum.TextXAlignment.Center
		text.Text = table.concat(lines, "\n")
		text.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 12
		limit.MinTextSize = 8
		limit.Parent = text
	end
	setClaim(claimStreak, s.ready, "streak.tomorrow")
end

local render: () -> ()
function render()
	if not panel.isOpen() then
		return
	end
	panel.refresh()
	codeLabel.Text = t("codes.hint")
	codeBox.PlaceholderText = t("codes.placeholder")
	codeButton.Text = t("codes.redeem")
	if not view then
		return
	end
	if panel.tab == "daily" then
		renderDaily()
	elseif panel.tab == "streak" then
		renderStreak()
	elseif panel.tab == "codes" then
		renderCodes()
	elseif table.find(Missions.TABS, panel.tab) then
		GoalPage.render(
			panel.pages[panel.tab],
			panel.tab,
			view,
			t,
			ClientState.locale(),
			function(id)
				-- Muda na hora; o servidor confirma em seguida.
				view.track = if id ~= "" then id else nil
				Net.fire("TrackGoal", id)
				render()
			end
		)
	elseif panel.tab == "events" then
		EventPage.render(panel.pages.events, view, {
			text = t,
			describe = describe,
			picture = picture,
			claim = function(what: string)
				if os.clock() - claimAt >= 1 then
					claimAt = os.clock()
					Net.fire("ClaimEvent", what)
				end
			end,
			store = function()
				HudController.openPremium("highlights")
			end,
		})
	end
end

local function renderCountdown()
	if not view or not panel.isOpen() or panel.tab ~= "daily" then
		return
	end
	local left = math.max(0, math.floor(nextAt - os.clock()))
	countdown.Text = t("reward.countdown", {
		time = string.format("%02d:%02d:%02d", left // 3600, left // 60 % 60, left % 60),
	})
end

-- ------------------------------------------------------------------ resgate

function RewardsController.celebrate(titleKey: string, grants: { any })
	local cards = {}
	local where, hasCash = "reward.where.cash", false
	for _, g in grants do
		table.insert(cards, {
			big = g.big == true,
			text = describe(g),
			draw = function(parent: Instance)
				picture(parent, g, 84, true)
			end,
		})
		if g.kind == "cash" then
			hasCash = true
		else
			where = "reward.where." .. g.kind
		end
	end
	Celebration.show(panel.gui, {
		title = t(titleKey),
		cards = cards,
		hint = `{t(where)}\n{t("reward.tapToClose")}`,
		cash = hasCash,
	})
end

local function claim(source: string, ready: boolean)
	-- Espera a resposta do servidor: cliques repetidos não mandam nada.
	if not ready or os.clock() - claimAt < 1.5 then
		return
	end
	claimAt = os.clock()
	Net.fire("ClaimReward", source)
end

function RewardsController.open(tab: string?)
	panel.open(tab)
end

function RewardsController.init()
	panel = Panel.new({
		name = "EmpireRewards",
		size = Vector2.new(960, 600),
		title = "reward.title",
		help = "bonus",
		tabKey = "reward.tab.",
		text = t,
		tabs = {
			{ id = "daily", icon = "📅" },
			{ id = "streak", icon = "🔥" },
			{ id = "goals", icon = "🎯" },
			{ id = "challenges", icon = "📈" },
			{ id = "achievements", icon = "🏆" },
			{ id = "events", icon = "🎉" },
			{ id = "codes", icon = "🎟" },
		},
		onOpen = function()
			HudController.setFocus(true)
			Net.fire("RequestRewards")
		end,
		onHide = function()
			Celebration.dismiss()
			HudController.setFocus(false)
		end,
		onTab = function()
			render()
			renderCountdown()
		end,
	})
	buildDaily(panel.pages.daily)
	buildStreak(panel.pages.streak)
	buildCodes(panel.pages.codes)
	claimDaily.Activated:Connect(function()
		claim("daily", view ~= nil and view.daily)
	end)
	claimStreak.Activated:Connect(function()
		claim("streak", view ~= nil and view.streak.ready)
	end)
end

function RewardsController.start()
	HudController.setRewardsToggle(panel.toggle)
	Net.remote("RewardsSync").OnClientEvent:Connect(function(data: any)
		view = data
		nextAt = os.clock() + data.next
		render()
		renderCountdown()
	end)
	Net.remote("RewardGranted").OnClientEvent:Connect(function(source: string, grants: { any })
		if #grants > 0 and panel.isOpen() then
			RewardsController.celebrate("reward.got." .. source, grants)
		end
	end)
	local locale = ClientState.locale()
	ClientState.subscribe(function()
		if ClientState.locale() ~= locale then
			locale = ClientState.locale()
			render()
		end
	end)
	task.spawn(function()
		while Players.LocalPlayer.Parent do
			renderCountdown()
			task.wait(1)
		end
	end)
end

return RewardsController
