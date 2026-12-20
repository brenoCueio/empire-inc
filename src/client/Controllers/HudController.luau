--!strict
--[[
	HudController: interface principal.
	- Cartão no topo à esquerda: patrimônio, diamantes e ambiente (DEV/TEST).
	- Botões: "Meu terreno" e "Finanças".
	- Painel financeiro: patrimônio pessoal, caixa das empresas, faturamento,
	  despesas e lucro (contas separadas, como no GDD).
	- Avisos rápidos (toasts) enviados pelo servidor.
	- Botão de teste "+E$ 1.000", só fora da produção.
	Layout pensado para celular primeiro: botões com 44 px de altura ou mais.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local Types = require(ReplicatedStorage.Shared.Types)
local ClientState = require(script.Parent.Parent.ClientState)
local Theme = require(script.Parent.Parent.UI.Theme)

local HudController = {}

local player = Players.LocalPlayer
local remotes: Folder
local gui: ScreenGui
local cashLabel: TextLabel
local diamondLabel: TextLabel
local envLabel: TextLabel
local homeButton: TextButton
local financeButton: TextButton
local devButton: TextButton
local financePanel: Frame
local financeRows: { [string]: TextLabel } = {}
local financeTitle: TextLabel
local financeEmpty: TextLabel
local financeClose: TextButton
local toastHolder: Frame

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function remote(name: string): RemoteEvent
	return remotes:WaitForChild(name) :: RemoteEvent
end

local function buildCard()
	local card = Instance.new("Frame")
	card.Name = "Card"
	card.Position = UDim2.fromOffset(12, 12)
	card.Size = UDim2.fromOffset(260, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Theme.colors.background
	card.BackgroundTransparency = 0.1
	Theme.corner(card)
	Theme.stroke(card)
	Theme.padding(card, 12)
	card.Parent = gui

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = card

	cashLabel = Theme.label(card, "Cash", 22, Theme.fonts.title, Theme.colors.gold)
	cashLabel.LayoutOrder = 1
	cashLabel.Size = UDim2.new(1, 0, 0, 28)

	diamondLabel = Theme.label(card, "Diamonds", 15, Theme.fonts.bold, Theme.colors.textMuted)
	diamondLabel.LayoutOrder = 2
	diamondLabel.Size = UDim2.new(1, 0, 0, 20)

	envLabel = Theme.label(card, "Environment", 13, Theme.fonts.bold, Theme.colors.gold)
	envLabel.LayoutOrder = 3
	envLabel.Size = UDim2.new(1, 0, 0, 16)

	local row = Instance.new("Frame")
	row.Name = "Buttons"
	row.LayoutOrder = 4
	row.BackgroundTransparency = 1
	row.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	row.Parent = card
	local rowLayout = Instance.new("UIListLayout")
	rowLayout.FillDirection = Enum.FillDirection.Horizontal
	rowLayout.Padding = UDim.new(0, 8)
	rowLayout.Parent = row

	homeButton = Theme.button(row, "Home", Theme.colors.panelLight)
	homeButton.Size = UDim2.new(0.5, -4, 1, 0)
	homeButton.Visible = false
	homeButton.Activated:Connect(function()
		remote("GoHome"):FireServer()
	end)

	financeButton = Theme.button(row, "Finance", Theme.colors.panelLight)
	financeButton.Size = UDim2.new(0.5, -4, 1, 0)
	financeButton.Activated:Connect(function()
		financePanel.Visible = not financePanel.Visible
	end)

	devButton = Theme.button(card, "DevAddCash", Theme.colors.action)
	devButton.LayoutOrder = 5
	devButton.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	devButton.Visible = false
	devButton.Activated:Connect(function()
		remote("DevCommand"):FireServer("addCash", 1000)
	end)
end

local FINANCE_KEYS = { "personal", "businessCash", "revenue", "expenses", "profit" }
local financeNames: { [string]: TextLabel } = {}

local function buildFinancePanel()
	financePanel = Instance.new("Frame")
	financePanel.Name = "FinancePanel"
	financePanel.AnchorPoint = Vector2.new(0.5, 0.5)
	financePanel.Position = UDim2.fromScale(0.5, 0.5)
	financePanel.Size = UDim2.fromScale(0.9, 0)
	financePanel.AutomaticSize = Enum.AutomaticSize.Y
	financePanel.BackgroundColor3 = Theme.colors.background
	financePanel.Visible = false
	Theme.corner(financePanel, 16)
	Theme.stroke(financePanel)
	Theme.padding(financePanel, 16)
	financePanel.Parent = gui

	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(420, math.huge)
	limit.Parent = financePanel

	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = financePanel

	financeTitle = Theme.label(financePanel, "Title", 22, Theme.fonts.title, Theme.colors.gold)
	financeTitle.LayoutOrder = 0
	financeTitle.Size = UDim2.new(1, 0, 0, 28)

	for index, key in FINANCE_KEYS do
		local row = Instance.new("Frame")
		row.Name = key
		row.LayoutOrder = index
		row.BackgroundColor3 = Theme.colors.panel
		row.Size = UDim2.new(1, 0, 0, 40)
		Theme.corner(row, 8)
		Theme.padding(row, 10)
		row.Parent = financePanel
		local name = Theme.label(row, "Name", 15, Theme.fonts.body, Theme.colors.textMuted)
		name.Size = UDim2.fromScale(0.55, 1)
		financeNames[key] = name
		local value = Theme.label(row, "Value", 16, Theme.fonts.bold)
		value.Position = UDim2.fromScale(0.55, 0)
		value.Size = UDim2.fromScale(0.45, 1)
		value.TextXAlignment = Enum.TextXAlignment.Right
		financeRows[key] = value
	end

	financeEmpty = Theme.label(financePanel, "Empty", 14, Theme.fonts.body, Theme.colors.textMuted)
	financeEmpty.LayoutOrder = 10
	financeEmpty.Size = UDim2.new(1, 0, 0, 36)

	financeClose = Theme.button(financePanel, "Close", Theme.colors.panelLight)
	financeClose.LayoutOrder = 11
	financeClose.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	financeClose.Activated:Connect(function()
		financePanel.Visible = false
	end)
end

local function buildToasts()
	toastHolder = Instance.new("Frame")
	toastHolder.Name = "Toasts"
	toastHolder.AnchorPoint = Vector2.new(0.5, 1)
	toastHolder.Position = UDim2.new(0.5, 0, 1, -24)
	toastHolder.Size = UDim2.new(0.9, 0, 0, 200)
	toastHolder.BackgroundTransparency = 1
	toastHolder.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(480, 200)
	limit.Parent = toastHolder
	local list = Instance.new("UIListLayout")
	list.VerticalAlignment = Enum.VerticalAlignment.Bottom
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 6)
	list.Parent = toastHolder
end

function HudController.toast(text: string)
	local toast = Instance.new("TextLabel")
	toast.Size = UDim2.new(1, 0, 0, 40)
	toast.BackgroundColor3 = Theme.colors.background
	toast.BackgroundTransparency = 0.05
	toast.Font = Theme.fonts.bold
	toast.TextSize = 16
	toast.TextColor3 = Theme.colors.text
	toast.TextWrapped = true
	toast.Text = text
	Theme.corner(toast, 10)
	Theme.stroke(toast)
	toast.Parent = toastHolder
	task.delay(3.5, function()
		local fade = TweenService:Create(
			toast,
			TweenInfo.new(0.4),
			{ TextTransparency = 1, BackgroundTransparency = 1 }
		)
		fade:Play()
		fade.Completed:Wait()
		toast:Destroy()
	end)
end

local function render(state: Types.ClientState)
	local locale = state.locale
	cashLabel.Text = Format.money(state.personalCash, locale)
	diamondLabel.Text = `{t("hud.diamonds")}: {Format.integer(state.diamonds, locale)}`
	envLabel.Text = t("hud.environment", { env = string.upper(state.environment) })
	envLabel.Visible = state.environment ~= "prod"
	homeButton.Text = t("hud.home")
	homeButton.Visible = state.homeSlotId ~= nil
	financeButton.Text = t("hud.finance")
	devButton.Text = t("dev.addCash")
	devButton.Visible = state.devTools

	financeTitle.Text = t("finance.title")
	financeClose.Text = t("common.close")
	financeEmpty.Text = t("finance.empty")
	local values: { [string]: number } = {
		personal = state.personalCash,
		businessCash = state.totals.businessCash,
		revenue = state.totals.revenue,
		expenses = state.totals.expenses,
		profit = state.totals.profit,
	}
	for _, key in FINANCE_KEYS do
		financeNames[key].Text = t(`finance.{key}`)
		financeRows[key].Text = Format.money(values[key], locale)
	end
	financeRows.profit.TextColor3 = if values.profit < 0
		then Theme.colors.negative
		else Theme.colors.positive
	financeEmpty.Visible = next(state.businesses) == nil
end

function HudController.init()
	remotes = ReplicatedStorage:WaitForChild("Remotes") :: Folder
	gui = Instance.new("ScreenGui")
	gui.Name = "EmpireHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	buildCard()
	buildFinancePanel()
	buildToasts()
	gui.Parent = player:WaitForChild("PlayerGui")
end

function HudController.start()
	remote("StateSync").OnClientEvent:Connect(function(state: Types.ClientState)
		ClientState.set(state)
	end)
	remote("Notify").OnClientEvent:Connect(function(key: string, params: { [string]: any }?)
		if type(key) == "string" then
			HudController.toast(t(key, params))
		end
	end)
	ClientState.subscribe(render)
	remote("RequestState"):FireServer()
end

return HudController
