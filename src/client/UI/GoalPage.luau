--!strict
--[[
	GoalPage: abas Objetivos, Desafios e Conquistas de Bônus e Conquistas.
	Cada linha mostra progresso e prêmio; "Acompanhar" põe aquele objetivo na
	tela, e só um por vez. O prêmio entra sozinho quando o servidor confere.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Missions = require(ReplicatedStorage.Shared.Config.Missions)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Theme = require(script.Parent.Theme)

local GoalPage = {}

local ROW = 62
local GREEN_DARK = Color3.fromRGB(28, 78, 54)

type Text = (key: string, params: { [string]: any }?) -> string

local function label(parent: Instance, name: string, size: number, font: any, color: Color3?)
	local l = Theme.label(parent, name, size, font, color)
	l.TextTruncate = Enum.TextTruncate.AtEnd
	l.TextWrapped = false
	return l
end

local function row(
	list: Instance,
	m: any,
	own: any,
	tracked: boolean,
	t: Text,
	locale: string,
	track: (id: string) -> ()
)
	local f = Instance.new("Frame")
	f.Name = m.id
	f.Size = UDim2.new(1, -10, 0, ROW)
	f.BackgroundColor3 = if own.got then GREEN_DARK else Theme.colors.panel
	-- Os que faltam primeiro; concluídos no fim.
	f.LayoutOrder = #list:GetChildren() + (if own.got then 1000 else 0)
	Theme.corner(f, 10)
	if tracked then
		Theme.stroke(f, Theme.colors.gold, 2)
	end
	f.Parent = list
	local icon = Theme.label(f, "Icon", 26, Theme.fonts.bold)
	icon.Size = UDim2.new(0, 56, 1, 0)
	icon.TextXAlignment = Enum.TextXAlignment.Center
	icon.Text = m.icon
	local name = label(f, "Name", 15, Theme.fonts.bold)
	name.Position = UDim2.fromOffset(60, 7)
	name.Size = UDim2.new(1, -200, 0, 20)
	name.Text = t(`mission.{m.id}`)
	local prize = label(f, "Prize", 13, Theme.fonts.body, Theme.colors.textMuted)
	prize.Position = UDim2.fromOffset(60, 27)
	prize.Size = UDim2.new(1, -200, 0, 16)
	prize.Text = t("goal.line", {
		reward = Format.money(m.reward, locale),
		n = Format.integer(own.n, locale),
		target = Format.integer(m.target, locale),
	})
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Position = UDim2.fromOffset(60, 47)
	bar.Size = UDim2.new(1, -200, 0, 7)
	bar.BackgroundColor3 = Theme.colors.panelLight
	Theme.corner(bar, 4)
	bar.Parent = f
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(math.clamp(own.n / m.target, 0, 1), 1)
	fill.BackgroundColor3 = if own.got then Theme.colors.positive else Theme.colors.gold
	Theme.corner(fill, 4)
	fill.Parent = bar
	if own.got then
		local done = Theme.label(f, "Done", 14, Theme.fonts.bold, Theme.colors.positive)
		done.AnchorPoint = Vector2.new(1, 0)
		done.Position = UDim2.fromScale(1, 0)
		done.Size = UDim2.new(0, 132, 1, 0)
		done.TextXAlignment = Enum.TextXAlignment.Center
		done.Text = t("goal.done")
		return
	end
	local pin =
		Theme.button(f, "Track", if tracked then Theme.colors.panelLight else Theme.colors.action)
	pin.AnchorPoint = Vector2.new(1, 0.5)
	pin.Position = UDim2.new(1, -8, 0.5, 0)
	pin.Size = UDim2.fromOffset(124, Theme.TOUCH_MIN)
	pin.TextSize = 14
	pin.Text = t(if tracked then "goal.untrack" else "goal.track")
	pin.Activated:Connect(function()
		track(if tracked then "" else m.id)
	end)
end

function GoalPage.render(
	page: Frame,
	tab: string,
	view: any,
	t: Text,
	locale: string,
	track: (id: string) -> ()
)
	local list = page:FindFirstChild("List") :: ScrollingFrame?
	if not list then
		local hint = Theme.label(page, "Hint", 13, Theme.fonts.body, Theme.colors.textMuted)
		hint.Size = UDim2.new(1, 0, 0, 22)
		local made = Instance.new("ScrollingFrame")
		made.Name = "List"
		made.Position = UDim2.fromOffset(0, 28)
		made.Size = UDim2.new(1, 0, 1, -28)
		made.BackgroundTransparency = 1
		made.BorderSizePixel = 0
		made.ScrollBarThickness = 6
		made.AutomaticCanvasSize = Enum.AutomaticSize.Y
		made.CanvasSize = UDim2.new()
		made.Parent = page
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 8)
		layout.SortOrder = Enum.SortOrder.LayoutOrder
		layout.Parent = made
		list = made
	end
	local target = list :: ScrollingFrame
	-- Só as linhas são refeitas: a rolagem fica onde estava.
	for _, child in target:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	local own: { [string]: any } = {}
	for _, g in view.goals or {} do
		own[g.id] = g
	end
	local done, total = 0, 0
	for _, m in Missions.LIST do
		local g = own[m.id]
		if m.tab == tab and g then
			total += 1
			done += if g.got then 1 else 0
			row(target, m, g, view.track == m.id, t, locale, track)
		end
	end
	local hint = page:FindFirstChild("Hint") :: TextLabel
	hint.Text = t("goal.hint", { n = done, total = total })
end

return GoalPage
