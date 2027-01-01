--!strict
--[[
	HelpController: ajuda por tema, com perguntas e respostas curtas. Abre pelo
	"?" de cada menu ou em Ajustes, por cima do que estiver aberto, e só quando
	o jogador pede.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Help = require(ReplicatedStorage.Shared.Config.Help)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local HelpButton = require(script.Parent.Parent.UI.HelpButton)
local Panel = require(script.Parent.Parent.UI.Panel)
local Theme = require(script.Parent.Parent.UI.Theme)

local HelpController = {}

local panel: Panel.Panel

local function t(key: string): string
	return Strings.get(key, ClientState.locale())
end

local function render(id: string)
	local page = panel.pages[id]
	local old = page:FindFirstChild("List")
	if old then
		old:Destroy()
	end
	local list = Instance.new("ScrollingFrame")
	list.Name = "List"
	list.Size = UDim2.fromScale(1, 1)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = page
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	local count = 0
	for _, topic in Help.TOPICS do
		if topic.id == id then
			count = topic.count
		end
	end
	for n = 1, count do
		local card = Instance.new("Frame")
		card.Name = `Q{n}`
		card.LayoutOrder = n
		card.BackgroundColor3 = Theme.colors.panel
		card.Size = UDim2.new(1, -10, 0, 0)
		card.AutomaticSize = Enum.AutomaticSize.Y
		Theme.corner(card, 10)
		Theme.padding(card, 10)
		card.Parent = list
		local inner = Instance.new("UIListLayout")
		inner.Padding = UDim.new(0, 4)
		inner.SortOrder = Enum.SortOrder.LayoutOrder
		inner.Parent = card
		for index, part in { "q", "a" } do
			local l = Theme.label(
				card,
				part,
				if part == "q" then 16 else 14,
				if part == "q" then Theme.fonts.bold else Theme.fonts.body,
				if part == "q" then Theme.colors.gold else Theme.colors.text
			)
			l.LayoutOrder = index
			l.Size = UDim2.fromScale(1, 0)
			l.AutomaticSize = Enum.AutomaticSize.Y
			l.Text = t(`help.{id}.{part}{n}`)
		end
	end
end

function HelpController.open(topic: string?)
	panel.open(topic)
end

function HelpController.init()
	local tabs = {}
	for _, topic in Help.TOPICS do
		table.insert(tabs, { id = topic.id, icon = topic.icon })
	end
	panel = Panel.new({
		name = "EmpireHelp",
		size = Vector2.new(720, 520),
		order = 40,
		title = "help.title",
		tabKey = "help.",
		text = t,
		tabs = tabs,
		overlay = true,
		onTab = render,
	})
	HelpButton.open = HelpController.open
end

return HelpController
