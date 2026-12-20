--!strict
--[[
	HudController: interface principal.
	- Cartão no topo à esquerda: patrimônio ($), diamantes e ambiente (DEV/TEST).
	- Botões: Meu território, Construir, Expandir, Mapa e Finanças.
	- Painel financeiro: patrimônio pessoal, caixa das empresas, faturamento,
	  despesas, lucro e as últimas movimentações.
	- Avisos rápidos (toasts) enviados pelo servidor; valores em $ formatados.
	- Botões de teste (+$1.000,00 e liberar premium), só fora da produção.
	Layout pensado para celular primeiro: botões com 44 px de altura ou mais.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local Types = require(ReplicatedStorage.Shared.Types)
local ClientState = require(script.Parent.Parent.ClientState)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Theme = require(script.Parent.Parent.UI.Theme)

local HudController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local card: Frame
local cashLabel: TextLabel
local diamondLabel: TextLabel
local envLabel: TextLabel
local buttons: { [string]: TextButton } = {}
local devCash: TextButton
local devPremium: TextButton
local financePanel: Frame
local financeRows: { [string]: TextLabel } = {}
local financeNames: { [string]: TextLabel } = {}
local financeTitle: TextLabel
local financeEmpty: TextLabel
local recentTitle: TextLabel
local recentList: Frame
local financeClose: TextButton
local toastHolder: Frame

-- Outros controllers registram a ação do botão "Mapa" aqui.
local mapToggle: (() -> ())? = nil

local FINANCE_KEYS = { "personal", "businessCash", "revenue", "expenses", "profit" }
local MONEY_PARAMS = { price = true, amount = true }
local BUTTONS = { "home", "build", "expand", "map", "finance" }

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

-- Parâmetros numéricos de dinheiro viram "$1.234,00" no idioma do jogador.
local function formatParams(params: { [string]: any }?): { [string]: any }?
	if type(params) ~= "table" then
		return nil
	end
	local out = {}
	for k, v in params do
		if MONEY_PARAMS[k] and type(v) == "number" then
			out[k] = Format.money(v, ClientState.locale())
		else
			out[k] = v
		end
	end
	return out
end

function HudController.setMapToggle(callback: () -> ())
	mapToggle = callback
end

local function onButton(name: string)
	if name == "home" then
		Mode.set("play")
		Net.fire("GoHome")
	elseif name == "build" then
		Mode.toggle("build")
	elseif name == "expand" then
		Mode.toggle("expand")
	elseif name == "map" then
		if mapToggle then
			mapToggle()
		end
	elseif name == "finance" then
		financePanel.Visible = not financePanel.Visible
	end
end

local function buildCard()
	card = Instance.new("Frame")
	card.Name = "Card"
	card.Position = UDim2.fromOffset(12, 12)
	card.Size = UDim2.fromOffset(270, 0)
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
	cashLabel.TextScaled = true

	diamondLabel = Theme.label(card, "Diamonds", 15, Theme.fonts.bold, Theme.colors.textMuted)
	diamondLabel.LayoutOrder = 2
	diamondLabel.Size = UDim2.new(1, 0, 0, 20)

	envLabel = Theme.label(card, "Environment", 13, Theme.fonts.bold, Theme.colors.gold)
	envLabel.LayoutOrder = 3
	envLabel.Size = UDim2.new(1, 0, 0, 16)

	local grid = Instance.new("Frame")
	grid.Name = "Buttons"
	grid.LayoutOrder = 4
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.Parent = card
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.new(0.5, -4, 0, Theme.TOUCH_MIN)
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	for index, name in BUTTONS do
		local color = if name == "build" or name == "expand"
			then Theme.colors.action
			else Theme.colors.panelLight
		local b = Theme.button(grid, name, color)
		b.LayoutOrder = index
		b.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 16
		limit.Parent = b
		b.Activated:Connect(function()
			onButton(name)
		end)
		buttons[name] = b
	end

	devCash = Theme.button(card, "DevAddCash", Theme.colors.actionDark)
	devCash.LayoutOrder = 5
	devCash.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	devCash.Visible = false
	devCash.Activated:Connect(function()
		Net.fire("DevCommand", "addCash", 1000)
	end)

	devPremium = Theme.button(card, "DevPremium", Theme.colors.actionDark)
	devPremium.LayoutOrder = 6
	devPremium.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	devPremium.Visible = false
	devPremium.Activated:Connect(function()
		Net.fire("DevCommand", "unlockPremium")
	end)
end

local function buildFinancePanel()
	financePanel = Instance.new("Frame")
	financePanel.Name = "FinancePanel"
	financePanel.AnchorPoint = Vector2.new(0.5, 0.5)
	financePanel.Position = UDim2.fromScale(0.5, 0.5)
	financePanel.Size = UDim2.fromScale(0.9, 0)
	financePanel.AutomaticSize = Enum.AutomaticSize.Y
	financePanel.BackgroundColor3 = Theme.colors.background
	financePanel.Visible = false
	financePanel.ZIndex = 5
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
		name.Size = UDim2.fromScale(0.5, 1)
		financeNames[key] = name
		local value = Theme.label(row, "Value", 16, Theme.fonts.bold)
		value.Position = UDim2.fromScale(0.5, 0)
		value.Size = UDim2.fromScale(0.5, 1)
		value.TextXAlignment = Enum.TextXAlignment.Right
		financeRows[key] = value
	end

	financeEmpty = Theme.label(financePanel, "Empty", 14, Theme.fonts.body, Theme.colors.textMuted)
	financeEmpty.LayoutOrder = 10
	financeEmpty.Size = UDim2.new(1, 0, 0, 36)

	recentTitle = Theme.label(financePanel, "RecentTitle", 16, Theme.fonts.bold, Theme.colors.gold)
	recentTitle.LayoutOrder = 11
	recentTitle.Size = UDim2.new(1, 0, 0, 22)

	recentList = Instance.new("Frame")
	recentList.Name = "Recent"
	recentList.LayoutOrder = 12
	recentList.BackgroundTransparency = 1
	recentList.Size = UDim2.fromScale(1, 0)
	recentList.AutomaticSize = Enum.AutomaticSize.Y
	recentList.Parent = financePanel
	local rl = Instance.new("UIListLayout")
	rl.SortOrder = Enum.SortOrder.LayoutOrder
	rl.Padding = UDim.new(0, 2)
	rl.Parent = recentList

	financeClose = Theme.button(financePanel, "Close", Theme.colors.panelLight)
	financeClose.LayoutOrder = 13
	financeClose.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	financeClose.Activated:Connect(function()
		financePanel.Visible = false
	end)
end

local function buildToasts()
	toastHolder = Instance.new("Frame")
	toastHolder.Name = "Toasts"
	toastHolder.AnchorPoint = Vector2.new(0.5, 0)
	toastHolder.Position = UDim2.new(0.5, 0, 0, 120)
	toastHolder.Size = UDim2.new(0.9, 0, 0, 200)
	toastHolder.BackgroundTransparency = 1
	toastHolder.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(480, 200)
	limit.Parent = toastHolder
	local list = Instance.new("UIListLayout")
	list.VerticalAlignment = Enum.VerticalAlignment.Top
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
	-- No máximo 4 avisos na tela.
	local children = {}
	for _, c in toastHolder:GetChildren() do
		if c:IsA("TextLabel") then
			table.insert(children, c)
		end
	end
	if #children > 4 then
		children[1]:Destroy()
	end
	task.delay(3.5, function()
		if not toast.Parent then
			return
		end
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

local function renderRecent(state: Types.ClientState)
	for _, c in recentList:GetChildren() do
		if c:IsA("Frame") or c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	local recent = state.recent or {}
	if #recent == 0 then
		local empty = Theme.label(recentList, "None", 14, Theme.fonts.body, Theme.colors.textMuted)
		empty.Size = UDim2.new(1, 0, 0, 22)
		empty.Text = t("finance.noRecent")
		return
	end
	for index, entry in recent do
		local row = Instance.new("Frame")
		row.LayoutOrder = index
		row.BackgroundTransparency = 1
		row.Size = UDim2.new(1, 0, 0, 22)
		row.Parent = recentList
		local key = `tx.{entry.reason}`
		local text = t(key)
		local name = Theme.label(row, "Name", 14, Theme.fonts.body, Theme.colors.textMuted)
		name.Size = UDim2.fromScale(0.6, 1)
		name.Text = if text == key then t("tx.other") else text
		local value = Theme.label(row, "Value", 14, Theme.fonts.bold)
		value.Position = UDim2.fromScale(0.6, 0)
		value.Size = UDim2.fromScale(0.4, 1)
		value.TextXAlignment = Enum.TextXAlignment.Right
		value.Text = (if entry.amount > 0 then "+" else "")
			.. Format.money(entry.amount, state.locale)
		value.TextColor3 = if entry.amount < 0 then Theme.colors.negative else Theme.colors.positive
	end
end

local function render(state: Types.ClientState)
	local locale = state.locale
	cashLabel.Text = Format.money(state.personalCash, locale)
	diamondLabel.Text = `{t("hud.diamonds")}: {Format.integer(state.diamonds, locale)}`
	envLabel.Text = t("hud.environment", { env = string.upper(state.environment) })
	envLabel.Visible = state.environment ~= "prod"
	for _, name in BUTTONS do
		buttons[name].Text = t(`hud.{name}`)
	end
	local hasLand = state.estate ~= nil
	buttons.home.Visible = hasLand
	buttons.build.Visible = hasLand
	buttons.expand.Visible = hasLand
	devCash.Text = t("dev.addCash")
	devCash.Visible = state.devTools
	devPremium.Text = t("dev.unlockPremium")
	devPremium.Visible = state.devTools

	financeTitle.Text = t("finance.title")
	financeClose.Text = t("common.close")
	financeEmpty.Text = t("finance.empty")
	recentTitle.Text = t("finance.recent")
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
	renderRecent(state)
end

local function renderMode(mode: Mode.Name)
	-- A lista de jogadores do Roblox some nos modos de edição (não cobre os painéis).
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, mode == "play")
	end)
	-- Nos modos de edição o cartão encolhe para não cobrir o território.
	devCash.Visible = mode == "play"
		and (ClientState.get() and (ClientState.get() :: any).devTools or false)
	devPremium.Visible = devCash.Visible
	buttons.build.BackgroundColor3 = if mode == "build"
		then Theme.colors.gold
		else Theme.colors.action
	buttons.expand.BackgroundColor3 = if mode == "expand"
		then Theme.colors.gold
		else Theme.colors.action
	buttons.build.TextColor3 = if mode == "build"
		then Theme.colors.background
		else Theme.colors.text
	buttons.expand.TextColor3 = if mode == "expand"
		then Theme.colors.background
		else Theme.colors.text
end

function HudController.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "EmpireHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	buildCard()
	buildFinancePanel()
	buildToasts()
	gui.Parent = player:WaitForChild("PlayerGui")
end

function HudController.start()
	Net.remote("StateSync").OnClientEvent:Connect(function(state: Types.ClientState)
		ClientState.set(state)
	end)
	Net.remote("Notify").OnClientEvent:Connect(function(key: string, params: { [string]: any }?)
		if type(key) == "string" then
			HudController.toast(t(key, formatParams(params)))
		end
	end)
	ClientState.subscribe(function(state)
		render(state)
		renderMode(Mode.get())
	end)
	Mode.subscribe(function(mode)
		renderMode(mode)
	end)
	Net.fire("RequestState")
end

return HudController
