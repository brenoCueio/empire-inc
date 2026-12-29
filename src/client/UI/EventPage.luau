--!strict
--[[
	EventPage: aba Eventos do painel do presente. Banner nas cores do evento,
	presente de participação, missões com barra, produtos em alta e próximos
	eventos. Só desenha o que o servidor mandou (RewardsSync).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Events = require(ReplicatedStorage.Shared.Config.Events)
local Theme = require(script.Parent.Theme)

local EventPage = {}

export type Tools = {
	text: (key: string, params: { [string]: any }?) -> string,
	describe: (grant: any) -> string,
	picture: (parent: Instance, grant: any, textSize: number, spin: boolean?) -> (),
	claim: (what: string) -> (),
	store: () -> (),
}

local BANNER = 80
local GIFT = 232
local FOOT = 46

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function frame(parent: Instance, name: string, color: Color3?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	if color then
		f.BackgroundColor3 = color
		Theme.corner(f, 12)
	else
		f.BackgroundTransparency = 1
	end
	f.Parent = parent
	return f
end

local function banner(page: Frame, event: Events.Event, data: any?, tools: Tools)
	local b = frame(page, "Banner", Color3.new(1, 1, 1))
	b.Size = UDim2.new(1, 0, 0, BANNER)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new(
		rgb(event.accent):Lerp(Color3.new(), 0.35),
		rgb(event.accent2):Lerp(Color3.new(), 0.45)
	)
	g.Rotation = 15
	g.Parent = b
	Theme.stroke(b, rgb(event.accent), 2)
	local icon = Theme.label(b, "Icon", 52, Theme.fonts.title)
	icon.Position = UDim2.fromOffset(12, 0)
	icon.Size = UDim2.new(0, 72, 1, 0)
	icon.TextXAlignment = Enum.TextXAlignment.Center
	icon.Text = event.icon
	local name = Theme.label(b, "Name", 24, Theme.fonts.title)
	name.Position = UDim2.fromOffset(94, 10)
	name.Size = UDim2.new(1, -320, 0, 28)
	name.Text = tools.text(`event.{event.id}.name`)
	local desc = Theme.label(b, "Desc", 14, Theme.fonts.body)
	desc.Position = UDim2.fromOffset(94, 40)
	desc.Size = UDim2.new(1, -320, 1, -48)
	desc.TextYAlignment = Enum.TextYAlignment.Top
	desc.Text = tools.text(`event.{event.id}.desc`)
	if data then
		local left = Theme.label(b, "Left", 15, Theme.fonts.bold)
		left.AnchorPoint = Vector2.new(1, 0)
		left.Position = UDim2.new(1, -16, 0, 14)
		left.Size = UDim2.fromOffset(200, 34)
		left.TextXAlignment = Enum.TextXAlignment.Right
		left.Text = if data.left > 0
			then tools.text("event.left", { n = data.left + 1 })
			else tools.text("event.lastDay")
		local boost = Theme.label(b, "Boost", 15, Theme.fonts.bold, Theme.colors.gold)
		boost.AnchorPoint = Vector2.new(1, 1)
		boost.Position = UDim2.new(1, -16, 1, -12)
		boost.Size = UDim2.fromOffset(200, 34)
		boost.TextXAlignment = Enum.TextXAlignment.Right
		boost.Text = tools.text("event.boost", { pct = data.boost })
	end
end

local function claimButton(parent: Instance, ready: boolean, text: string): TextButton
	local b = Theme.button(parent, "Claim")
	b.BackgroundColor3 = if ready then Theme.colors.action else Theme.colors.panelLight
	b.TextColor3 = if ready then Theme.colors.text else Theme.colors.textMuted
	b.AutoButtonColor = ready
	b.TextSize = 15
	b.Text = text
	return b
end

local function giftCard(page: Frame, data: any, tools: Tools)
	local card = frame(page, "Gift", Theme.colors.panel)
	card.Position = UDim2.fromOffset(0, BANNER + 10)
	card.Size = UDim2.new(0, GIFT, 1, -BANNER - 10)
	Theme.padding(card, 10)
	local title = Theme.label(card, "Title", 15, Theme.fonts.title, Theme.colors.gold)
	title.Size = UDim2.new(1, 0, 0, 20)
	title.TextXAlignment = Enum.TextXAlignment.Center
	title.Text = tools.text("event.gift")
	local art = frame(card, "Art")
	art.Position = UDim2.fromOffset(0, 26)
	art.Size = UDim2.new(1, 0, 1, -124)
	tools.picture(art, data.gift, 56, true)
	local name = Theme.label(card, "Name", 15, Theme.fonts.bold)
	name.AnchorPoint = Vector2.new(0, 1)
	name.Position = UDim2.new(0, 0, 1, -54)
	name.Size = UDim2.new(1, 0, 0, 38)
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.Text = tools.describe(data.gift)
	local b = claimButton(
		card,
		not data.got,
		tools.text(if data.got then "event.got" else "reward.claim")
	)
	b.AnchorPoint = Vector2.new(0, 1)
	b.Position = UDim2.fromScale(0, 1)
	b.Size = UDim2.new(1, 0, 0, 46)
	if not data.got then
		b.Activated:Connect(function()
			tools.claim("gift")
		end)
	end
end

local function missionRow(parent: Frame, index: number, count: number, m: any, tools: Tools)
	local row = frame(parent, m.id, Theme.colors.panel)
	row.Position = UDim2.fromScale(0, (index - 1) / count)
	row.Size = UDim2.new(1, 0, 1 / count, -8)
	local art = frame(row, "Art")
	art.AnchorPoint = Vector2.new(0, 0.5)
	art.Position = UDim2.new(0, 8, 0.5, 0)
	art.Size = UDim2.new(0, 50, 1, -8)
	tools.picture(art, m.g, 30)
	local title = Theme.label(row, "Title", 15, Theme.fonts.bold)
	title.Position = UDim2.new(0, 68, 0.5, -27)
	title.Size = UDim2.new(1, -214, 0, 20)
	title.Text = tools.text(`event.goal.{m.stat}`, { n = m.target })
	local prize = Theme.label(row, "Prize", 13, Theme.fonts.body, Theme.colors.textMuted)
	prize.Position = UDim2.new(0, 68, 0.5, -9)
	prize.Size = UDim2.new(1, -214, 0, 18)
	prize.Text = tools.describe(m.g)
	local track = frame(row, "Track", Theme.colors.panelLight)
	track.Position = UDim2.new(0, 68, 0.5, 13)
	track.Size = UDim2.new(1, -214, 0, 8)
	local fill = frame(track, "Fill", if m.got then Theme.colors.positive else Theme.colors.gold)
	fill.Size = UDim2.fromScale(m.n / m.target, 1)
	local ready = not m.got and m.n >= m.target
	local b = claimButton(
		row,
		ready,
		if m.got
			then tools.text("event.got")
			elseif ready then tools.text("reward.claim")
			else `{m.n}/{m.target}`
	)
	b.AnchorPoint = Vector2.new(1, 0.5)
	b.Position = UDim2.new(1, -8, 0.5, 0)
	b.Size = UDim2.fromOffset(124, Theme.TOUCH_MIN)
	if ready then
		b.Activated:Connect(function()
			tools.claim(m.id)
		end)
	end
end

local function dates(e: any, tools: Tools): string
	return tools.text("event.dates", {
		from = tools.text("event.date", { d = e.from.d, m = tools.text(`month.{e.from.m}`) }),
		to = tools.text("event.date", { d = e.to.d, m = tools.text(`month.{e.to.m}`) }),
	})
end

local function soon(page: Frame, view: any, tools: Tools)
	local title = Theme.label(page, "Title", 18, Theme.fonts.title, Theme.colors.gold)
	title.Size = UDim2.new(1, 0, 0, 26)
	title.Text = tools.text("event.upcoming")
	for index, e in view.upcoming do
		local event = Events.get(e.id)
		if event then
			local slot = frame(page, `Soon{index}`)
			slot.Position = UDim2.fromOffset(0, 34 + (index - 1) * (BANNER + 36))
			slot.Size = UDim2.new(1, 0, 0, BANNER + 26)
			banner(slot, event, nil, tools)
			local when = Theme.label(slot, "When", 14, Theme.fonts.bold, Theme.colors.textMuted)
			when.Position = UDim2.fromOffset(4, BANNER + 2)
			when.Size = UDim2.new(1, -8, 0, 22)
			when.Text = dates(e, tools)
		end
	end
end

function EventPage.render(page: Frame, view: any, tools: Tools)
	for _, c in page:GetChildren() do
		if c:IsA("GuiObject") then
			c:Destroy()
		end
	end
	local data = view and view.event
	local event = data and Events.get(data.id)
	if not data or not event then
		if view and #(view.upcoming or {}) > 0 then
			soon(page, view, tools)
		else
			local empty = Theme.label(page, "Empty", 16, Theme.fonts.body, Theme.colors.textMuted)
			empty.Size = UDim2.fromScale(1, 0.6)
			empty.TextXAlignment = Enum.TextXAlignment.Center
			empty.Text = tools.text("reward.noEvents")
		end
		return
	end
	banner(page, event, data, tools)
	giftCard(page, data, tools)
	local list = frame(page, "Missions")
	list.Position = UDim2.fromOffset(GIFT + 10, BANNER + 10)
	list.Size = UDim2.new(1, -GIFT - 10, 1, -BANNER - 10 - FOOT)
	for index, m in data.missions do
		missionRow(list, index, #data.missions, m, tools)
	end
	local foot = frame(page, "Foot", Theme.colors.panel)
	foot.AnchorPoint = Vector2.new(1, 1)
	foot.Position = UDim2.fromScale(1, 1)
	foot.Size = UDim2.new(1, -GIFT - 10, 0, FOOT)
	local offers = #event.offers > 0
	local names = {}
	for _, id in event.hot do
		table.insert(names, tools.text("product." .. id))
	end
	local hot = Theme.label(foot, "Hot", 13, Theme.fonts.bold)
	hot.Position = UDim2.fromOffset(12, 0)
	hot.Size = UDim2.new(1, if offers then -160 else -24, 1, 0)
	hot.Text = tools.text("event.hot", { list = table.concat(names, ", ") })
	if offers then
		local b = Theme.button(foot, "Store", rgb(event.accent))
		b.AnchorPoint = Vector2.new(1, 0.5)
		b.Position = UDim2.new(1, -2, 0.5, 0)
		b.Size = UDim2.fromOffset(140, Theme.TOUCH_MIN)
		b.TextSize = 14
		b.Text = tools.text("event.store")
		b.Activated:Connect(tools.store)
	end
end

return EventPage
