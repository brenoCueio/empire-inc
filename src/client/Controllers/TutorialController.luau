--!strict
--[[
	TutorialController: mostra o passo atual do tutorial num cartão no topo.
	Passos com "OK" (Tutorial.ACK_STEPS) avisam o servidor, que decide o
	próximo passo. O passo "build" termina sozinho quando o servidor confirma
	a primeira construção. No modo Construir/Expandir o cartão some para não
	cobrir a tela.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local Tutorial = require(ReplicatedStorage.Shared.Config.Tutorial)
local Types = require(ReplicatedStorage.Shared.Types)
local ClientState = require(script.Parent.Parent.ClientState)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Theme = require(script.Parent.Parent.UI.Theme)

local TutorialController = {}

local player = Players.LocalPlayer
local card: Frame
local titleLabel: TextLabel
local bodyLabel: TextLabel
local okButton: TextButton
local currentStep = "done"
local dismissed: { [string]: boolean } = {}

local function t(key: string): string
	return Strings.get(key, ClientState.locale())
end

local function buildCard(gui: ScreenGui)
	card = Instance.new("Frame")
	card.Name = "Tutorial"
	card.AnchorPoint = Vector2.new(0.5, 0)
	card.Position = UDim2.new(0.5, 0, 0, 66) -- abaixo da barra do modo Construir
	card.Size = UDim2.fromScale(0.5, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Theme.colors.background
	card.BackgroundTransparency = 0.05
	card.Visible = false
	Theme.corner(card, 14)
	Theme.stroke(card)
	Theme.padding(card, 12)
	card.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MinSize = Vector2.new(260, 0)
	limit.MaxSize = Vector2.new(440, math.huge)
	limit.Parent = card
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = card

	titleLabel = Theme.label(card, "Title", 18, Theme.fonts.title, Theme.colors.gold)
	titleLabel.LayoutOrder = 1
	titleLabel.Size = UDim2.new(1, 0, 0, 22)
	bodyLabel = Theme.label(card, "Body", 15, Theme.fonts.body)
	bodyLabel.LayoutOrder = 2
	bodyLabel.Size = UDim2.fromScale(1, 0)
	bodyLabel.AutomaticSize = Enum.AutomaticSize.Y
	okButton = Theme.button(card, "Ok")
	okButton.LayoutOrder = 3
	okButton.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	okButton.Activated:Connect(function()
		if Tutorial.ACK_STEPS[currentStep] then
			Net.fire("TutorialAck", currentStep)
			dismissed[currentStep] = true
			card.Visible = false
		end
	end)
end

local function render()
	local state: Types.ClientState? = ClientState.get()
	if not state then
		return
	end
	currentStep = state.tutorialStep
	local visible = currentStep ~= "done" and not dismissed[currentStep] and Mode.get() == "play"
	card.Visible = visible
	if visible then
		titleLabel.Text = t(`tutorial.{currentStep}.title`)
		bodyLabel.Text = t(`tutorial.{currentStep}.body`)
		okButton.Visible = Tutorial.ACK_STEPS[currentStep] == true
		okButton.Text = t("common.ok")
	end
end

function TutorialController.init()
	local gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "EmpireTutorial"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 2
	gui.Parent = player:WaitForChild("PlayerGui")
	buildCard(gui)
end

function TutorialController.start()
	ClientState.subscribe(function()
		render()
	end)
	Mode.subscribe(function()
		render()
	end)
end

return TutorialController
