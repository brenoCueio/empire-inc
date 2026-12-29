--!strict
--[[
	HudController: interface principal.
	- Canto de cima à esquerda: saldo ($), diamantes e ambiente (DEV/TEST).
	- Menu em trilho de ícones à esquerda: Meu território, Construir,
	  Expandir, Mapa e Finanças (some nos modos de edição).
	- A interface inteira escala com a tela (UIScale), do celular ao monitor.
	- Painel financeiro: patrimônio pessoal, caixa das empresas, faturamento,
	  despesas, lucro e as últimas movimentações.
	- Avisos rápidos (toasts) enviados pelo servidor; valores em $ formatados.
	- Botões de teste (+$1.000,00 e liberar premium), só fora da produção.
	Layout pensado para celular primeiro: botões com 44 px de altura ou mais.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local Types = require(ReplicatedStorage.Shared.Types)
local ClientState = require(script.Parent.Parent.ClientState)
local Modal = require(script.Parent.Parent.Modal)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local PerfController = require(script.Parent.PerfController)
local SoundController = require(script.Parent.SoundController)
local Theme = require(script.Parent.Parent.UI.Theme)

local HudController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local card: Frame
local menuRail: Frame
local cashLabel: TextLabel
local diamondLabel: TextLabel
local rewardDot: TextLabel
local envLabel: TextLabel
local missionLabel: TextLabel
local buttons: { [string]: TextButton } = {}
local devCash: TextButton
local devPremium: TextButton
local devDemo: TextButton
local devRush: TextButton
local devPerf: TextButton
local devSandbox: TextButton
local devMall: TextButton
local devDusk: TextButton
local devScenes: { TextButton } = {}
local devCrowd: TextButton
local crowdSizes = { 12, 20, 30, 40, 60, 100, 150, 200 }
local crowdIndex = 1
local devCrowdDevice: TextButton
local crowdOnDevice = false
local devToggle: TextButton
local devOpen = false
local renderMode: (mode: Mode.Name) -> ()
local financePanel: ScrollingFrame
local financeRows: { [string]: TextLabel } = {}
local financeNames: { [string]: TextLabel } = {}
local financeTitle: TextLabel
local financeEmpty: TextLabel
local perBusiness: Frame
local recentTitle: TextLabel
local recentList: Frame
local financeClose: TextButton
local chartTitle: TextLabel
local chartBars: { { r: Frame, e: Frame } } = {}
local chartLegend: TextLabel
local loanLabel: TextLabel
local settingsPanel: Frame
local soundPaint: { [string]: () -> () } = {}
local settingsTitle: TextLabel
local settingsLangTitle: TextLabel
local settingsKeys: TextLabel
local settingsClose: TextButton
local settingsTutorial: TextButton
local settingsButton: TextButton
local langButtons: { [string]: TextButton } = {}
local loanButton: TextButton
local toastHolder: Frame

-- Outros controllers registram a ação do botão "Mapa" aqui.
local mapToggle: (() -> ())? = nil
local supplyToggle: (() -> ())? = nil
local storeToggle: (() -> ())? = nil

local FINANCE_KEYS = { "personal", "businessCash", "revenue", "expenses", "profit" }
local MONEY_PARAMS = { price = true, amount = true, owe = true, inst = true }
local BUTTONS = { "home", "build", "expand", "store", "supply", "map", "finance", "rewards" }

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
		elseif type(v) == "string" and string.sub(v, 1, 1) == "@" then
			-- "@chave": o servidor pede um texto traduzido (ex.: nome de produto).
			out[k] = t(string.sub(v, 2))
		else
			out[k] = v
		end
	end
	return out
end

function HudController.setMapToggle(callback: () -> ())
	mapToggle = callback
end

function HudController.setSupplyToggle(callback: () -> ())
	supplyToggle = callback
end

function HudController.setStoreToggle(callback: () -> ())
	storeToggle = callback
end

local rewardsToggle: (() -> ())? = nil
function HudController.setRewardsToggle(callback: () -> ())
	rewardsToggle = callback
end

-- Centro do saldo em pixels de tela (as notas dos prêmios voam até ele).
function HudController.cashPosition(): UDim2
	local scale = gui:FindFirstChildOfClass("UIScale")
	local k = if scale then scale.Scale else 1
	local pillFrame = cashLabel.Parent :: Frame
	local at = pillFrame.AbsolutePosition + pillFrame.AbsoluteSize / 2
	return UDim2.fromOffset(at.X / k, at.Y / k)
end

-- Abre o centro de distribuição (atalho do painel da loja).
function HudController.openSupply()
	if supplyToggle then
		supplyToggle()
	end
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
	elseif name == "store" then
		if storeToggle then
			storeToggle()
		end
	elseif name == "supply" then
		HudController.openSupply()
	elseif name == "rewards" then
		if rewardsToggle then
			rewardsToggle()
		end
	elseif name == "finance" then
		financePanel.Visible = not financePanel.Visible
		local b = buttons.finance
		b.BackgroundColor3 = if financePanel.Visible
			then Theme.colors.gold
			else Theme.colors.panelLight
	end
end

local ICONS: { [string]: string } = {
	home = "🏠",
	build = "🔨",
	expand = "📐",
	store = "🏪",
	supply = "📦",
	map = "🗺",
	finance = "📊",
	rewards = "🎁",
}

local function pill(parent: Instance, name: string, icon: string, color: Color3): TextLabel
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = Theme.colors.background
	f.BackgroundTransparency = 0.08
	f.Size = UDim2.fromOffset(230, 40)
	Theme.corner(f, 20)
	Theme.stroke(f)
	f.Parent = parent
	local i = Theme.label(f, "Icon", 20, Theme.fonts.bold)
	i.Text = icon
	i.Size = UDim2.fromOffset(36, 40)
	i.Position = UDim2.fromOffset(6, 0)
	i.TextXAlignment = Enum.TextXAlignment.Center
	local v = Theme.label(f, "Value", 20, Theme.fonts.title, color)
	v.Position = UDim2.fromOffset(42, 0)
	v.Size = UDim2.new(1, -52, 1, 0)
	v.TextScaled = true
	v.TextWrapped = false
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize = 20
	limit.Parent = v
	return v
end

local function buildCard()
	-- Saldo e diamantes (canto de cima, à esquerda)
	card = Instance.new("Frame")
	card.Name = "Card"
	card.Position = UDim2.fromOffset(12, 10)
	card.Size = UDim2.fromOffset(230, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundTransparency = 1
	card.Parent = gui
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = card
	cashLabel = pill(card, "Cash", "💵", Theme.colors.positive);
	(cashLabel.Parent :: Frame).LayoutOrder = 1
	diamondLabel = pill(card, "Diamonds", "💎", Color3.fromRGB(120, 200, 255))
	local diamondPill = diamondLabel.Parent :: Frame
	diamondPill.LayoutOrder = 2
	diamondPill.Size = UDim2.fromOffset(170, 36)
	-- Ajustes (idioma e atalhos): botão ao lado dos diamantes.
	settingsButton = Theme.button(diamondPill, "Settings", Theme.colors.panelLight)
	settingsButton.Position = UDim2.fromOffset(176, 0)
	settingsButton.Size = UDim2.fromOffset(52, 36)
	settingsButton.Text = "🔧"
	settingsButton.TextSize = 18
	settingsButton.Activated:Connect(function()
		settingsPanel.Visible = not settingsPanel.Visible
	end)
	-- Identificação da versão no topo, ao centro: no canto ela ficava atrás do
	-- botão de dinheiro de teste e do menu lateral (QA 0k).
	envLabel = Theme.label(gui, "Environment", 14, Theme.fonts.bold, Theme.colors.gold)
	envLabel.AnchorPoint = Vector2.new(0.5, 0)
	envLabel.Position = UDim2.new(0.5, 0, 0, 6)
	envLabel.ZIndex = 20
	-- Fundo escuro próprio: o rótulo fica legível sobre céu, placas e chão claro.
	envLabel.Size = UDim2.fromOffset(0, 22)
	envLabel.AutomaticSize = Enum.AutomaticSize.X
	envLabel.BackgroundColor3 = Theme.colors.background
	envLabel.BackgroundTransparency = 0.1
	envLabel.TextStrokeTransparency = 0.6
	envLabel.TextWrapped = false
	Theme.corner(envLabel, 8)
	local envPad = Instance.new("UIPadding")
	envPad.PaddingLeft = UDim.new(0, 8)
	envPad.PaddingRight = UDim.new(0, 8)
	envPad.Parent = envLabel

	-- Missão atual: embaixo, no centro (livre do joystick e do botão de pular).
	missionLabel = Theme.label(gui, "Mission", 15, Theme.fonts.bold, Theme.colors.text)
	missionLabel.AnchorPoint = Vector2.new(0.5, 1)
	missionLabel.Position = UDim2.new(0.5, 0, 1, -10)
	missionLabel.Size = UDim2.fromOffset(380, 0)
	missionLabel.AutomaticSize = Enum.AutomaticSize.Y
	missionLabel.TextXAlignment = Enum.TextXAlignment.Center
	Theme.stroke(missionLabel)
	missionLabel.BackgroundColor3 = Theme.colors.background
	missionLabel.BackgroundTransparency = 0.1
	missionLabel.Visible = false
	Theme.corner(missionLabel, 8)
	Theme.padding(missionLabel, 6)

	-- Menu principal: trilho de ícones à esquerda, no meio da tela
	local rail = Instance.new("Frame")
	rail.Name = "Menu"
	rail.AnchorPoint = Vector2.new(0, 0.5)
	rail.Position = UDim2.new(0, 12, 0.5, 0)
	rail.Size = UDim2.fromOffset(84, #BUTTONS * 62 + 10)
	rail.BackgroundColor3 = Theme.colors.background
	rail.BackgroundTransparency = 0.08
	Theme.corner(rail, 16)
	Theme.stroke(rail)
	Theme.padding(rail, 5)
	rail.Parent = gui
	menuRail = rail
	local layout = Instance.new("UIGridLayout")
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.CellSize = UDim2.fromOffset(74, 56)
	layout.CellPadding = UDim2.fromOffset(6, 6)
	layout.Parent = rail
	for index, name in BUTTONS do
		local b = Theme.button(rail, name, Theme.colors.panelLight)
		b.LayoutOrder = index
		b.Size = UDim2.fromOffset(74, 56)
		b.Text = ""
		local icon = Theme.label(b, "Icon", 26, Theme.fonts.bold)
		icon.Text = ICONS[name]
		icon.Size = UDim2.new(1, 0, 0, 30)
		icon.Position = UDim2.fromOffset(0, 4)
		icon.TextXAlignment = Enum.TextXAlignment.Center
		local caption = Theme.label(b, "Caption", 12, Theme.fonts.bold)
		caption.Size = UDim2.new(1, -6, 0, 16)
		caption.Position = UDim2.new(0, 3, 1, -20)
		caption.TextXAlignment = Enum.TextXAlignment.Center
		caption.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 12
		limit.Parent = caption
		b.Activated:Connect(function()
			onButton(name)
		end)
		buttons[name] = b
	end
	-- Prêmio esperando: ponto discreto no botão do presente, sem piscar.
	rewardDot = Theme.label(buttons.rewards, "Dot", 12, Theme.fonts.title)
	rewardDot.AnchorPoint = Vector2.new(1, 0)
	rewardDot.Position = UDim2.new(1, -4, 0, 4)
	rewardDot.Size = UDim2.fromOffset(18, 18)
	rewardDot.BackgroundTransparency = 0
	rewardDot.BackgroundColor3 = Theme.colors.negative
	rewardDot.TextXAlignment = Enum.TextXAlignment.Center
	rewardDot.Visible = false
	Theme.corner(rewardDot, 9)

	-- Botões de teste (só fora da produção): um botão 🧪 ao lado do saldo abre
	-- a lista. Fechada por padrão, para não cobrir o menu nem o saldo no celular.
	local dev = Instance.new("Frame")
	dev.Name = "Dev"
	dev.Position = UDim2.fromOffset(252, 10)
	dev.Size = UDim2.fromOffset(200, 0)
	dev.AutomaticSize = Enum.AutomaticSize.Y
	dev.BackgroundTransparency = 1
	dev.Parent = gui
	local devList = Instance.new("UIListLayout")
	devList.SortOrder = Enum.SortOrder.LayoutOrder
	devList.Padding = UDim.new(0, 4)
	devList.Parent = dev

	devToggle = Theme.button(dev, "DevToggle", Theme.colors.actionDark)
	devToggle.LayoutOrder = 0
	devToggle.Size = UDim2.fromOffset(44, 36)
	devToggle.TextSize = 18
	devToggle.Text = "🧪"
	devToggle.Visible = false
	devToggle.Activated:Connect(function()
		devOpen = not devOpen
		renderMode(Mode.get())
	end)

	devCash = Theme.button(dev, "DevAddCash", Theme.colors.actionDark)
	devCash.LayoutOrder = 1
	devCash.Size = UDim2.new(1, 0, 0, 32)
	devCash.TextSize = 13
	devCash.Visible = false
	devCash.Activated:Connect(function()
		Net.fire("DevCommand", "addCash", 1000)
	end)

	devPremium = Theme.button(dev, "DevPremium", Theme.colors.actionDark)
	devPremium.LayoutOrder = 2
	devPremium.Size = UDim2.new(1, 0, 0, 32)
	devPremium.TextSize = 13
	devPremium.Visible = false
	devPremium.Activated:Connect(function()
		Net.fire("DevCommand", "unlockPremium")
	end)

	devDemo = Theme.button(dev, "DevDemo", Theme.colors.actionDark)
	devDemo.LayoutOrder = 3
	devDemo.Size = UDim2.new(1, 0, 0, 32)
	devDemo.TextSize = 13
	devDemo.Visible = false
	devDemo.Activated:Connect(function()
		Net.fire("DevCommand", "buildDemo")
		-- Abastece a loja demo (aporte de teste, pedidos e reposição).
		task.delay(1, function()
			Net.fire("DevCommand", "stockDemo")
		end)
	end)

	-- Modo de teste: monta oficina, cinema, academia e a loja demo num perfil
	-- que não é salvo; tocar de novo volta ao progresso de verdade.
	devSandbox = Theme.button(dev, "DevSandbox", Theme.colors.actionDark)
	devSandbox.LayoutOrder = 7
	devSandbox.Size = UDim2.new(1, 0, 0, 32)
	devSandbox.TextSize = 13
	devSandbox.Visible = false
	devSandbox.Activated:Connect(function()
		local st = ClientState.get()
		Net.fire("DevCommand", if st and st.sandbox then "sandboxExit" else "sandbox")
	end)

	-- Shopping demonstrativo (docs/DEMO_MALL_PLAN.md), num Modo de teste só dele.
	devMall = Theme.button(dev, "DevMall", Theme.colors.actionDark)
	devMall.LayoutOrder = 8
	devMall.Size = UDim2.new(1, 0, 0, 32)
	devMall.TextSize = 13
	devMall.Visible = false
	devMall.Activated:Connect(function()
		Net.fire("DevCommand", "mall")
	end)

	devRush = Theme.button(dev, "DevRush", Theme.colors.actionDark)
	devRush.LayoutOrder = 4
	devRush.Size = UDim2.new(1, 0, 0, 32)
	devRush.TextSize = 13
	devRush.Visible = false
	devRush.Activated:Connect(function()
		Net.fire("DevCommand", "rushDeliveries")
	end)

	devPerf = Theme.button(dev, "DevPerf", Theme.colors.actionDark)
	devPerf.LayoutOrder = 5
	devPerf.Size = UDim2.new(1, 0, 0, 32)
	devPerf.TextSize = 13
	devPerf.Visible = false
	devPerf.Activated:Connect(function()
		PerfController.toggle()
	end)

	devDusk = Theme.button(dev, "DevDusk", Theme.colors.actionDark)
	devDusk.LayoutOrder = 6
	devDusk.Size = UDim2.new(1, 0, 0, 32)
	devDusk.TextSize = 13
	devDusk.Visible = false
	devDusk.Activated:Connect(function()
		Net.fire("DevCommand", "dusk")
	end)

	-- Lotação de teste (12 -> 20 -> 30 -> 40): abre também o medidor de fps.
	devCrowd = Theme.button(dev, "DevCrowd", Theme.colors.panelLight)
	devCrowd.LayoutOrder = 9
	devCrowd.Size = UDim2.new(1, 0, 0, 28)
	devCrowd.TextSize = 12
	devCrowd.Visible = false
	devCrowd.Activated:Connect(function()
		crowdIndex = crowdIndex % #crowdSizes + 1
		Net.fire("DevCommand", "crowd", crowdSizes[crowdIndex])
		devCrowd.Text = t("dev.crowd", { n = crowdSizes[crowdIndex] })
		devCrowdDevice.Text =
			t(if crowdOnDevice then "dev.crowdDevice.on" else "dev.crowdDevice.off")
		if not PerfController.isVisible() then
			PerfController.toggle()
		end
	end)

	-- C2: clientes desenhados no aparelho (níveis de detalhe) ou no servidor.
	devCrowdDevice = Theme.button(dev, "DevCrowdDevice", Theme.colors.panelLight)
	devCrowdDevice.LayoutOrder = 10
	devCrowdDevice.Size = UDim2.new(1, 0, 0, 28)
	devCrowdDevice.TextSize = 12
	devCrowdDevice.Visible = false
	-- QA de tela cb7785a: sem isto o botão ficava sem texto até o 1º clique.
	devCrowdDevice.Text = t(if crowdOnDevice then "dev.crowdDevice.on" else "dev.crowdDevice.off")
	devCrowdDevice.Activated:Connect(function()
		crowdOnDevice = not crowdOnDevice
		Net.fire("DevCommand", "crowdDevice", if crowdOnDevice then 1 else 0)
		devCrowdDevice.Text =
			t(if crowdOnDevice then "dev.crowdDevice.on" else "dev.crowdDevice.off")
	end)

	-- Cenas do Modo de teste: leva o jogador a cada cena já no estado certo.
	-- 1 a 11 = cenas; 12 = todas em sequência.
	for n = 1, 12 do
		local b = Theme.button(dev, `DevScene{n}`, Theme.colors.panelLight)
		b.LayoutOrder = 10 + n
		b.Size = UDim2.new(1, 0, 0, 28)
		b.TextSize = 12
		b.Visible = false
		b.Activated:Connect(function()
			if n == 12 then
				Net.fire("DevCommand", "tour")
			else
				Net.fire("DevCommand", "scene", n)
			end
		end)
		table.insert(devScenes, b)
	end
end

local function buildFinancePanel()
	-- Painel com rolagem e altura limitada à tela (com muitos negócios o
	-- topo e os botões saíam da tela; a roda do mouse rola o painel).
	financePanel = Instance.new("ScrollingFrame")
	financePanel.Name = "FinancePanel"
	financePanel.AnchorPoint = Vector2.new(0.5, 0.5)
	financePanel.Position = UDim2.fromScale(0.5, 0.5)
	financePanel.Size = UDim2.fromScale(0.9, 0.86)
	financePanel.BorderSizePixel = 0
	financePanel.ScrollBarThickness = 6
	financePanel.ScrollingDirection = Enum.ScrollingDirection.Y
	financePanel.CanvasSize = UDim2.new()
	financePanel.AutomaticCanvasSize = Enum.AutomaticSize.Y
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

	-- Gráfico: entradas (verde) e saídas (vermelho) a cada 10 min, 4 h.
	chartTitle = Theme.label(financePanel, "ChartTitle", 15, Theme.fonts.bold, Theme.colors.gold)
	chartTitle.LayoutOrder = 6
	chartTitle.Size = UDim2.new(1, 0, 0, 20)
	local chart = Instance.new("Frame")
	chart.Name = "Chart"
	chart.LayoutOrder = 7
	chart.BackgroundColor3 = Theme.colors.panel
	chart.Size = UDim2.new(1, 0, 0, 90)
	Theme.corner(chart, 8)
	chart.Parent = financePanel
	local count = 24
	for k = 1, count do
		local col = Instance.new("Frame")
		col.Name = `Col{k}`
		col.BackgroundTransparency = 1
		col.Position = UDim2.new((k - 1) / count, 1, 0, 6)
		col.Size = UDim2.new(1 / count, -2, 1, -12)
		col.Parent = chart
		local r = Instance.new("Frame")
		r.Name = "In"
		r.AnchorPoint = Vector2.new(0, 1)
		r.Position = UDim2.fromScale(0, 1)
		r.Size = UDim2.fromScale(0.5, 0)
		r.BackgroundColor3 = Theme.colors.positive
		r.BorderSizePixel = 0
		r.Parent = col
		local e = r:Clone()
		e.Name = "Out"
		e.Position = UDim2.fromScale(0.5, 1)
		e.BackgroundColor3 = Theme.colors.negative
		e.Parent = col
		chartBars[k] = { r = r, e = e }
	end
	chartLegend =
		Theme.label(financePanel, "ChartLegend", 12, Theme.fonts.body, Theme.colors.textMuted)
	chartLegend.LayoutOrder = 8
	chartLegend.Size = UDim2.new(1, 0, 0, 16)

	-- Um relatório por negócio (varejo, cafeteria...), todos no mesmo saldo.
	perBusiness = Instance.new("Frame")
	perBusiness.Name = "PerBusiness"
	perBusiness.LayoutOrder = 9
	perBusiness.BackgroundTransparency = 1
	perBusiness.Size = UDim2.fromScale(1, 0)
	perBusiness.AutomaticSize = Enum.AutomaticSize.Y
	local pbList = Instance.new("UIListLayout")
	pbList.SortOrder = Enum.SortOrder.LayoutOrder
	pbList.Padding = UDim.new(0, 2)
	pbList.Parent = perBusiness
	perBusiness.Parent = financePanel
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

	-- Empréstimo de emergência (Banco Central): pegar o limite ou quitar.
	loanLabel = Theme.label(financePanel, "Loan", 13, Theme.fonts.body, Theme.colors.textMuted)
	loanLabel.LayoutOrder = 14
	loanLabel.Size = UDim2.fromScale(1, 0)
	loanLabel.AutomaticSize = Enum.AutomaticSize.Y
	loanLabel.TextWrapped = true
	loanButton = Theme.button(financePanel, "LoanButton", Theme.colors.actionDark)
	loanButton.LayoutOrder = 15
	loanButton.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	loanButton.TextSize = 14
	loanButton.Activated:Connect(function()
		local state = ClientState.get()
		local loan = state and (state :: any).loan
		if not loan then
			return
		end
		if loan.owe > 0 then
			Net.fire("RepayLoan")
		else
			Net.fire("TakeLoan", loan.limit)
		end
	end)

	financeClose = Theme.button(financePanel, "Close", Theme.colors.panelLight)
	financeClose.LayoutOrder = 20
	financeClose.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	financeClose.Activated:Connect(function()
		financePanel.Visible = false
		buttons.finance.BackgroundColor3 = Theme.colors.panelLight
	end)
end

local function buildSettingsPanel()
	settingsPanel = Instance.new("Frame")
	settingsPanel.Name = "SettingsPanel"
	settingsPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	settingsPanel.Position = UDim2.fromScale(0.5, 0.5)
	settingsPanel.Size = UDim2.fromScale(0.9, 0)
	settingsPanel.AutomaticSize = Enum.AutomaticSize.Y
	settingsPanel.BackgroundColor3 = Theme.colors.background
	settingsPanel.Visible = false
	settingsPanel.ZIndex = 6
	Theme.corner(settingsPanel, 16)
	Theme.stroke(settingsPanel)
	Theme.padding(settingsPanel, 16)
	settingsPanel.Parent = gui
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(420, math.huge)
	limit.Parent = settingsPanel
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = settingsPanel
	settingsTitle = Theme.label(settingsPanel, "Title", 22, Theme.fonts.title, Theme.colors.gold)
	settingsTitle.LayoutOrder = 1
	settingsTitle.Size = UDim2.new(1, 0, 0, 28)
	settingsLangTitle = Theme.label(settingsPanel, "LangTitle", 15, Theme.fonts.bold)
	settingsLangTitle.LayoutOrder = 2
	settingsLangTitle.Size = UDim2.new(1, 0, 0, 20)
	local langRow = Instance.new("Frame")
	langRow.Name = "Languages"
	langRow.LayoutOrder = 3
	langRow.BackgroundTransparency = 1
	langRow.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	langRow.Parent = settingsPanel
	for n, entry in { { "pt-br", "Português" }, { "en", "English" } } do
		local b = Theme.button(langRow, entry[1], Theme.colors.panelLight)
		b.Position = UDim2.new((n - 1) * 0.5, if n > 1 then 4 else 0, 0, 0)
		b.Size = UDim2.new(0.5, -4, 1, 0)
		b.Text = entry[2]
		b.Activated:Connect(function()
			Net.fire("SetLocale", entry[1])
		end)
		langButtons[entry[1]] = b
	end
	local soundRow = Instance.new("Frame")
	soundRow.Name = "Sound"
	soundRow.LayoutOrder = 4
	soundRow.BackgroundTransparency = 1
	soundRow.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	soundRow.Parent = settingsPanel
	for n, groupName in { "Sfx", "Ambient" } do
		local b = Theme.button(soundRow, groupName, Theme.colors.panelLight)
		b.Position = UDim2.new((n - 1) * 0.5, if n > 1 then 4 else 0, 0, 0)
		b.Size = UDim2.new(0.5, -4, 1, 0)
		local function paint()
			local on = SoundController.isEnabled(groupName)
			b.Text =
				t(if on then `settings.sound.{groupName}.on` else `settings.sound.{groupName}.off`)
			b.BackgroundColor3 = if on then Theme.colors.panelLight else Theme.colors.background
		end
		b.Activated:Connect(function()
			SoundController.setEnabled(groupName, not SoundController.isEnabled(groupName))
			paint()
		end)
		soundPaint[groupName] = paint
		paint()
	end
	settingsKeys = Theme.label(settingsPanel, "Keys", 14, Theme.fonts.body, Theme.colors.textMuted)
	settingsKeys.LayoutOrder = 5
	settingsKeys.Size = UDim2.fromScale(1, 0)
	settingsKeys.AutomaticSize = Enum.AutomaticSize.Y
	settingsKeys.TextWrapped = true
	-- Retomar o tutorial pulado (só aparece quando ele está em "done").
	settingsTutorial = Theme.button(settingsPanel, "Tutorial", Theme.colors.panelLight)
	settingsTutorial.LayoutOrder = 6
	settingsTutorial.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	settingsTutorial.Activated:Connect(function()
		Net.fire("TutorialResume")
		settingsPanel.Visible = false
	end)
	settingsClose = Theme.button(settingsPanel, "Close", Theme.colors.panelLight)
	settingsClose.LayoutOrder = 7
	settingsClose.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	settingsClose.Activated:Connect(function()
		settingsPanel.Visible = false
	end)
end

-- Atalhos de teclado (só jogando a pé, sem caixa de texto em foco).
local SHORTCUTS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.H] = "home",
	[Enum.KeyCode.B] = "build",
	[Enum.KeyCode.K] = "expand",
	[Enum.KeyCode.L] = "store",
	[Enum.KeyCode.P] = "supply",
	[Enum.KeyCode.J] = "finance",
}

local function onKey(input: InputObject, processed: boolean)
	if processed or input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	if game:GetService("UserInputService"):GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Enum.KeyCode.F1 then
		settingsPanel.Visible = not settingsPanel.Visible
		return
	end
	local name = SHORTCUTS[input.KeyCode]
	if not name then
		return
	end
	-- No modo construção as letras são do editor; só B sai dele.
	if Mode.get() ~= "play" and name ~= "build" then
		return
	end
	onButton(name)
end

local function buildToasts()
	-- Avisos ficam numa tela própria, acima de qualquer painel (fornecedor,
	-- loja, mapa): antes eles ficavam escondidos atrás do painel aberto.
	local toastGui = Instance.new("ScreenGui")
	toastGui.Name = "EmpireToasts"
	toastGui.ResetOnSpawn = false
	toastGui.DisplayOrder = 50
	toastGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	toastGui.Parent = player:WaitForChild("PlayerGui")
	local toastScale = gui:FindFirstChildOfClass("UIScale")
	if toastScale then
		toastScale:Clone().Parent = toastGui
	end
	toastHolder = Instance.new("Frame")
	toastHolder.Name = "Toasts"
	toastHolder.AnchorPoint = Vector2.new(0.5, 0)
	toastHolder.Position = UDim2.new(0.5, 0, 0, 120)
	toastHolder.Size = UDim2.new(0.9, 0, 0, 200)
	toastHolder.BackgroundTransparency = 1
	toastHolder.Parent = toastGui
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
	-- Textos longos ficam mais tempo, para dar tempo de ler.
	task.delay(3.5 + #text / 25, function()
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

-- O menu se ajusta aos botões visíveis; em tela baixa (celular deitado) usa
-- duas colunas em vez de cobrir o saldo.
local function layoutRail()
	local scale = gui:FindFirstChildOfClass("UIScale")
	local height = workspace.CurrentCamera.ViewportSize.Y / (if scale then scale.Scale else 1)
	local count = 0
	for _, b in buttons do
		if b.Visible then
			count += 1
		end
	end
	local fits = math.max(1, math.floor((height - 2 * 102) / 62))
	local columns = if count > fits then 2 else 1
	local rows = math.ceil(count / columns)
	menuRail.Size = UDim2.fromOffset(columns * 80 + 4, rows * 62 + 4)
end

-- Saldo que corre até o valor novo em vez de pular.
local shownCash: number? = nil
local countToken = 0
local function countCash(target: number)
	countToken += 1
	local token = countToken
	local from = shownCash
	if from == nil or from == target then
		shownCash = target
		cashLabel.Text = Format.money(target, ClientState.locale())
		return
	end
	task.spawn(function()
		local started = os.clock()
		while token == countToken do
			local k = math.min(1, (os.clock() - started) / 0.6)
			local value = math.floor(from + (target - from) * (1 - (1 - k) ^ 2) + 0.5)
			shownCash = value
			cashLabel.Text = Format.money(value, ClientState.locale())
			if k >= 1 then
				return
			end
			task.wait()
		end
	end)
end

local previousCash: number? = nil
local cashEffect: TextLabel? = nil

local function render(state: Types.ClientState)
	local delta = state.personalCash - (previousCash or state.personalCash)
	previousCash = state.personalCash
	if delta ~= 0 then
		if cashEffect then
			cashEffect:Destroy()
		end
		local tint = if delta > 0 then Theme.colors.positive else Theme.colors.negative
		local label = Theme.label(gui, "CashChange", 23, Theme.fonts.bold, tint)
		cashEffect = label
		label.Text = (if delta > 0 then "+" else "−")
			.. Format.money(math.abs(delta), state.locale)
		label.TextStrokeTransparency = 0.3
		label.Size = UDim2.fromOffset(260, 36)
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.36)
		label.ZIndex = 30
		-- Gasto que veio de uma ação no mundo (colocar no Construir): o valor
		-- nasce junto do ponteiro, sobre o item, e não no meio da tela.
		local anchor = player:GetAttribute("CashAnchor")
		local anchorAt = player:GetAttribute("CashAnchorAt")
		local goal = UDim2.fromScale(0.5, 0.22)
		if
			typeof(anchor) == "Vector2"
			and type(anchorAt) == "number"
			and os.clock() - anchorAt < 2
		then
			label.Position = UDim2.fromOffset(anchor.X, anchor.Y - 30)
			goal = UDim2.fromOffset(anchor.X, anchor.Y - 90)
			player:SetAttribute("CashAnchorAt", nil)
		end
		local tween = TweenService:Create(label, TweenInfo.new(1.35), {
			Position = goal,
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		})
		tween:Play()
		game:GetService("Debris"):AddItem(label, 1.5)
	end
	local locale = state.locale
	countCash(state.personalCash)
	local waiting = state.rewards and state.rewards.ready or 0
	rewardDot.Visible = waiting > 0
	rewardDot.Text = tostring(waiting)
	diamondLabel.Text = Format.integer(state.diamonds, locale)
	envLabel.Text = t(
		"hud.environment",
		{ env = string.upper(state.environment), rev = game.PlaceVersion }
	) .. (if state.sandbox then " · " .. t("hud.sandbox") else "")
	envLabel.Visible = state.environment ~= "prod"
	local m = state.mission
	if m then
		missionLabel.Text = t("hud.mission", {
			icon = m.icon,
			name = t(`mission.{m.id}`),
			progress = Format.integer(m.progress, locale),
			target = Format.integer(m.target, locale),
			reward = Format.money(m.reward, locale),
			index = m.index,
			total = m.total,
		})
	end
	for _, name in BUTTONS do
		local caption = buttons[name]:FindFirstChild("Caption") :: TextLabel?
		if caption then
			caption.Text = t(`hud.{name}`)
		end
	end
	local hasLand = state.estate ~= nil
	buttons.home.Visible = hasLand
	buttons.build.Visible = hasLand
	buttons.expand.Visible = hasLand
	layoutRail()
	devCash.Text = t("dev.addCash")
	devPremium.Text = t("dev.unlockPremium")
	devDemo.Text = t("dev.buildDemo")
	devRush.Text = t("dev.rushDeliveries")
	devPerf.Text = t("dev.perf")
	devSandbox.Text = t(if state.sandbox then "dev.sandboxExit" else "dev.sandbox")
	devMall.Text = t("dev.mall")
	devDusk.Text = t("dev.dusk")
	for n, b in devScenes do
		b.Text = t(`dev.scene.{n}`)
	end
	devCrowd.Text = t("dev.crowd", { n = crowdSizes[crowdIndex] })

	settingsTitle.Text = t("settings.title")
	settingsLangTitle.Text = t("settings.language")
	for _, paint in soundPaint do
		paint()
	end
	settingsKeys.Text = t("settings.keys")
	settingsClose.Text = t("common.close")
	settingsTutorial.Text = t("settings.tutorial.resume")
	settingsTutorial.Visible = state.tutorialStep == "done"
	for loc, b in langButtons do
		b.BackgroundColor3 = if state.locale == loc
			then Theme.colors.gold
			else Theme.colors.panelLight
	end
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
	chartTitle.Text = t("finance.chart")
	local series: { { t: number, r: number, e: number } } = state.finance or {}
	local peak = 1
	local totalIn, totalOut = 0, 0
	for _, b in series do
		peak = math.max(peak, b.r, b.e)
		totalIn += b.r
		totalOut += b.e
	end
	for k, bars in chartBars do
		local b = series[k]
		bars.r.Size = UDim2.fromScale(0.5, if b then b.r / peak else 0)
		bars.e.Size = UDim2.fromScale(0.5, if b then b.e / peak else 0)
	end
	local loan = (state :: any).loan
	if loan then
		if loan.owe > 0 then
			loanLabel.Text = t("loan.owe", {
				owe = Format.money(loan.owe, locale),
				inst = Format.money(loan.inst, locale),
			})
			loanButton.Text = t("loan.repay", { amount = Format.money(loan.owe, locale) })
		else
			loanLabel.Text = t("loan.hint")
			loanButton.Text = t("loan.take", { amount = Format.money(loan.limit, locale) })
		end
	end
	chartLegend.Text = t("finance.chartLegend", {
		income = Format.money(totalIn, locale),
		expense = Format.money(totalOut, locale),
	})
	for _, c in perBusiness:GetChildren() do
		if c:IsA("TextLabel") then
			c:Destroy()
		end
	end
	local ids = {}
	for id in state.businesses do
		table.insert(ids, id)
	end
	table.sort(ids)
	if #ids > 1 then
		for n, id in ids do
			local b = state.businesses[id]
			local l = Theme.label(perBusiness, id, 13, Theme.fonts.body, Theme.colors.textMuted)
			l.LayoutOrder = n
			l.Size = UDim2.new(1, 0, 0, 20)
			l.TextWrapped = false
			l.TextTruncate = Enum.TextTruncate.AtEnd
			l.Text = t("finance.businessLine", {
				name = t(`business.{id}`),
				revenue = Format.money(b.revenue, locale),
				profit = Format.money(b.revenue - b.expenses, locale),
			})
		end
	end
	renderRecent(state)
end

local focused = false

function renderMode(mode: Mode.Name)
	-- No Construir a barra do topo usa o mesmo lugar da identificação.
	if envLabel then
		envLabel.Visible = mode == "play"
	end
	-- A lista de jogadores do Roblox some nos modos de edição (não cobre os painéis).
	pcall(function()
		game:GetService("StarterGui")
			:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, mode == "play" and not focused)
	end)
	-- Joystick e pulo do celular somem nos modos de edição (cobriam o catálogo).
	pcall(function()
		game:GetService("GuiService").TouchControlsEnabled = mode == "play"
	end)
	-- Construir tem barra própria (saldo, andar, sair): o HUD sai da frente.
	-- Expandir mantém só o saldo, para ver quanto dá para gastar.
	menuRail.Visible = mode == "play" and not focused
	local current = ClientState.get()
	missionLabel.Visible = mode == "play"
		and not focused
		and current ~= nil
		and current.mission ~= nil
	card.Visible = mode ~= "build" and not focused
	if mode ~= "play" then
		financePanel.Visible = false
	end
	local state = ClientState.get()
	devToggle.Visible = mode == "play" and not focused and state ~= nil and state.devTools
	devCash.Visible = devToggle.Visible and devOpen
	devPremium.Visible = devCash.Visible
	devDemo.Visible = devCash.Visible
	devRush.Visible = devCash.Visible
	devPerf.Visible = devCash.Visible
	devSandbox.Visible = devCash.Visible
	devMall.Visible = devCash.Visible
	devDusk.Visible = devCash.Visible
	for _, b in devScenes do
		b.Visible = devCash.Visible and state ~= nil and state.sandbox == true
	end
	devCrowd.Visible = devCash.Visible and state ~= nil and state.sandbox == true
	devCrowdDevice.Visible = devCrowd.Visible
	for name, b in buttons do
		local on = (name == "finance" and financePanel.Visible)
		b.BackgroundColor3 = if on then Theme.colors.gold else Theme.colors.panelLight
	end
end

-- Painel grande aberto (ex.: mapa): o HUD e a lista de jogadores saem da frente.
local focusListeners: { (boolean) -> () } = {}

-- Outros controllers (ex.: minimapa) saem da frente quando um painel abre.
function HudController.onFocus(listener: (boolean) -> ())
	table.insert(focusListeners, listener)
end

function HudController.setFocus(on: boolean)
	-- Outro painel ainda aberto (ex.: L com o Fornecedor aberto: o Fornecedor
	-- fecha e pede o HUD de volta) mantém o foco: menu lateral só sem painel.
	if not on and Modal.anyOpen() then
		on = true
	end
	focused = on
	renderMode(Mode.get())
	for _, listener in focusListeners do
		task.spawn(listener, on)
	end
end

function HudController.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "EmpireHud"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function rescale()
		local size = workspace.CurrentCamera.ViewportSize
		-- No toque, nunca abaixo de 0,8: botões continuam com 44 px ou mais.
		local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
		scale.Scale =
			math.clamp(math.min(size.X / 1280, size.Y / 760), if touch then 0.8 else 0.6, 1.15)
		if menuRail then
			layoutRail()
		end
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
	buildCard()
	buildFinancePanel()
	buildSettingsPanel()
	Modal.register(financePanel, function()
		if buttons.finance then
			buttons.finance.BackgroundColor3 = Theme.colors.panelLight
		end
	end)
	Modal.register(settingsPanel)
	Modal.setAllClosed(function()
		HudController.setFocus(false)
	end)
	buildToasts()
	gui.Parent = player:WaitForChild("PlayerGui")
end

local SPARKLE = "rbxasset://textures/particles/sparkles_main.dds"

local function saleFx(params: any)
	local debris = game:GetService("Debris")
	local at = if typeof(params.point) == "Vector3" then params.point else nil
	SoundController.play("scan", at)
	task.delay(0.18, function()
		SoundController.play("sale", at)
	end)
	if type(params.extra) == "string" then
		SoundController.play(params.extra, at)
	end
	if typeof(params.point) ~= "Vector3" then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Position = params.point + Vector3.new(0, 5, 0)
	anchor.Parent = workspace
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(175, 42)
	sign.MaxDistance = 65
	sign.Adornee = anchor
	sign.Parent = anchor
	local amount = Theme.label(sign, "Sale", 22, Theme.fonts.bold, Theme.colors.positive)
	amount.Size = UDim2.fromScale(1, 1)
	amount.TextStrokeTransparency = 0.25
	amount.Text = "+" .. Format.money(params.amount, ClientState.locale())
	local info = TweenInfo.new(1.45, Enum.EasingStyle.Quad)
	TweenService:Create(sign, info, { StudsOffsetWorldSpace = Vector3.new(0, 4, 0) }):Play()
	TweenService:Create(amount, info, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	-- Brilho dourado curto no balcão.
	local burst = Instance.new("ParticleEmitter")
	burst.Texture = SPARKLE
	burst.Color = ColorSequence.new(Color3.fromRGB(255, 214, 92))
	burst.LightEmission = 0.6
	burst.Size =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(1, 0) })
	burst.Lifetime = NumberRange.new(0.5, 0.8)
	burst.Speed = NumberRange.new(4, 7)
	burst.SpreadAngle = Vector2.new(60, 60)
	burst.Rate = 0
	burst.Parent = anchor
	burst:Emit(8)
	debris:AddItem(anchor, 1.6)
end

-- Marca no mundo onde um funcionário travou (some em 20 s).
local function markBlocked(point: Vector3)
	local beacon = Instance.new("Part")
	beacon.Name = "BlockedMarker"
	beacon.Anchored = true
	beacon.CanCollide = false
	beacon.CanTouch = false
	beacon.CanQuery = false
	beacon.Material = Enum.Material.Neon
	beacon.Color = Color3.fromRGB(235, 70, 60)
	beacon.Transparency = 0.35
	beacon.Size = Vector3.new(0.6, 10, 0.6)
	beacon.Position = point + Vector3.new(0, 5, 0)
	beacon.Parent = workspace
	local sign = Instance.new("BillboardGui")
	sign.Size = UDim2.fromOffset(44, 44)
	sign.StudsOffsetWorldSpace = Vector3.new(0, 6.5, 0)
	sign.AlwaysOnTop = true
	sign.Adornee = beacon
	sign.Parent = beacon
	local mark = Theme.label(sign, "Mark", 30, Theme.fonts.bold, Color3.fromRGB(255, 255, 255))
	mark.Size = UDim2.fromScale(1, 1)
	mark.BackgroundTransparency = 0
	mark.BackgroundColor3 = Color3.fromRGB(235, 70, 60)
	mark.Text = "!"
	Theme.corner(mark, 22)
	TweenService:Create(
		beacon,
		TweenInfo.new(0.6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Transparency = 0.8 }
	):Play()
	game:GetService("Debris"):AddItem(beacon, 20)
end

-- Entrega na doca: poeira no chão e a porta faz barulho no lugar certo.
local function deliveryFx(point: Vector3)
	SoundController.play("shutter", point)
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanTouch = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(6, 0.2, 6)
	anchor.Position = point + Vector3.new(0, 0.3, 0)
	anchor.Parent = workspace
	local dust = Instance.new("ParticleEmitter")
	dust.Texture = "rbxasset://textures/particles/smoke_main.dds"
	dust.Color = ColorSequence.new(Color3.fromRGB(200, 185, 160))
	dust.Transparency =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	dust.Size =
		NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 3) })
	dust.Lifetime = NumberRange.new(0.8, 1.4)
	dust.Speed = NumberRange.new(2, 4)
	dust.SpreadAngle = Vector2.new(80, 80)
	dust.Rate = 0
	dust.Parent = anchor
	dust:Emit(14)
	game:GetService("Debris"):AddItem(anchor, 2)
end

-- Comemoração ao subir de nível: confete em volta do personagem.
local function celebrate()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Position = Vector3.new(0, 3, 0)
	attachment.Parent = root
	local confetti = Instance.new("ParticleEmitter")
	confetti.Texture = SPARKLE
	confetti.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 214, 92)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(92, 200, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120, 230, 140)),
	})
	confetti.LightEmission = 0.4
	confetti.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5),
		NumberSequenceKeypoint.new(1, 0.1),
	})
	confetti.Lifetime = NumberRange.new(1, 1.6)
	confetti.Speed = NumberRange.new(10, 16)
	confetti.SpreadAngle = Vector2.new(180, 180)
	confetti.Acceleration = Vector3.new(0, -18, 0)
	confetti.Rate = 0
	confetti.Parent = attachment
	confetti:Emit(45)
	game:GetService("Debris"):AddItem(attachment, 2.5)
end

-- Cena de compra única: a câmera acompanha o cliente marcado (atributo
-- Solo) até ele sair, e depois volta para o jogador. Com o cliente atrás de
-- uma gôndola, a câmera do Roblox se aproxima sozinha (nada na frente).
local followToken = 0
-- Cena de compra única: a câmera fica no alto, com o mesmo ângulo que o
-- servidor mandou, e acompanha o cliente marcado Solo até ele sair. Câmera
-- Scriptable: a câmera padrão não volta a seguir o jogador (QA cb7785a).
-- O jogador retoma o controle andando.
local function soloPart(): BasePart?
	for _, d in workspace:GetDescendants() do
		if d:GetAttribute("Solo") == true then
			if d:IsA("BasePart") then
				return d
			elseif d:IsA("Model") then
				local part = d:FindFirstChild("HumanoidRootPart") or d.PrimaryPart
				if part and part:IsA("BasePart") then
					return part
				end
			end
		end
	end
	return nil
end

local function followSolo(from: Vector3, at: Vector3)
	followToken += 1
	local token = followToken
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local RunService = game:GetService("RunService")
	camera.CameraType = Enum.CameraType.Scriptable
	local offset = from - at
	local focus = at
	camera.CFrame = CFrame.lookAt(focus + offset, focus)
	task.spawn(function()
		local started = os.clock()
		local target: BasePart? = nil
		local seen = false
		local lastSeen = os.clock()
		local nextSearch = 0
		while token == followToken and os.clock() - started < 150 do
			local dt = RunService.RenderStepped:Wait()
			local now = os.clock()
			if not target or not target.Parent then
				target = nil
				if now >= nextSearch then
					nextSearch = now + 0.5
					target = soloPart()
				end
			end
			if target then
				seen, lastSeen = true, now
				focus = focus:Lerp(target.Position, math.min(1, dt * 3))
			elseif seen and now - lastSeen > 3 then
				break -- o cliente foi embora
			end
			camera.CFrame = CFrame.lookAt(focus + offset, focus)
			-- O jogador andou: devolve a câmera.
			local character = Players.LocalPlayer.Character
			local own = character and character:FindFirstChildOfClass("Humanoid")
			if own and now - started > 1 and own.MoveDirection.Magnitude > 0.1 then
				break
			end
		end
		if token == followToken then
			camera.CameraType = Enum.CameraType.Custom
			local character = Players.LocalPlayer.Character
			local own = character and character:FindFirstChildOfClass("Humanoid")
			if own then
				camera.CameraSubject = own
			end
		end
	end)
end

function HudController.start()
	Net.remote("StateSync").OnClientEvent:Connect(function(state: Types.ClientState)
		ClientState.set(state)
	end)
	-- Cenas do Modo de teste: o servidor manda de onde olhar (só DEV/TESTE).
	Net.remote("DevCamera").OnClientEvent:Connect(function(from: any, at: any, follow: any)
		local camera = workspace.CurrentCamera
		if camera and typeof(from) == "Vector3" and typeof(at) == "Vector3" then
			camera.CFrame = CFrame.lookAt(from, at)
		end
		if follow == "solo" and typeof(from) == "Vector3" and typeof(at) == "Vector3" then
			followSolo(from, at)
		end
	end)
	Net.remote("Notify").OnClientEvent:Connect(function(key: string, params: { [string]: any }?)
		if key == "fx.sale" and params then
			saleFx(params)
		elseif key == "fx.sound" and params then
			if type(params.key) == "string" and typeof(params.point) == "Vector3" then
				SoundController.play(params.key, params.point)
			end
		elseif type(key) == "string" then
			HudController.toast(t(key, formatParams(params)))
			SoundController.notify(key)
			if key == "notify.shop.levelUp" or key == "notify.mission.done" then
				celebrate()
			end
			if
				key == "notify.supply.delivered"
				and params
				and typeof(params.point) == "Vector3"
			then
				deliveryFx(params.point)
			end
			if
				string.sub(key, 1, 21) == "notify.staff.blocked."
				and params
				and typeof(params.point) == "Vector3"
			then
				markBlocked(params.point)
			end
		end
	end)
	ClientState.subscribe(function(state)
		render(state)
		renderMode(Mode.get())
	end)
	Mode.subscribe(function(mode)
		renderMode(mode)
	end)
	game:GetService("UserInputService").InputBegan:Connect(onKey)
	Net.fire("RequestState")
end

return HudController
