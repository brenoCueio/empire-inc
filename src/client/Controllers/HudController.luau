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

local DemoMall = require(ReplicatedStorage.Shared.Config.DemoMall)
local DemoBrands = require(ReplicatedStorage.Shared.Config.DemoBrands)
local DemoEquip = require(ReplicatedStorage.Shared.Config.DemoEquip)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local Types = require(ReplicatedStorage.Shared.Types)
local ClientState = require(script.Parent.Parent.ClientState)
local Modal = require(script.Parent.Parent.Modal)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Quality = require(script.Parent.Parent.Quality)
local PerfController = require(script.Parent.PerfController)
local SoundController = require(script.Parent.SoundController)
local FinancePanel = require(script.Parent.Parent.UI.FinancePanel)
local Icon = require(script.Parent.Parent.UI.Icon)
local PanelUI = require(script.Parent.Parent.UI.Panel)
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
local foldButton: TextButton
local folded = false
local uiSeen = false -- a escolha salva já foi lida
local focused = false
local buttons: { [string]: TextButton } = {}
local devCash: TextButton
local devPremium: TextButton
local devDemo: TextButton
local devStock: TextButton
local devRush: TextButton
local devPerf: TextButton
local devSandbox: TextButton
local devMall: TextButton
local devEmpty: TextButton
local devFill: TextButton
-- Terreno cheio (medição do limite de itens): cada toque monta o próximo.
local fillSizes = { 3_000, 6_000, Estate.MAX_ITEMS }
local fillIndex = 0
local devDusk: TextButton
local devPlayers: TextButton
local devScenes: { TextButton } = {}
local devSpot: TextButton
local spotIndex = 0
local devBrands: TextButton
local brandIndex = 0
local devEquip: TextButton
local equipIndex = 0
local devCrowd: TextButton
local crowdSizes = { 12, 20, 30, 40, 60, 100, 150, 200 }
local crowdIndex = 1
local devCrowdDevice: TextButton
local crowdOnDevice = false
local devToggle: TextButton
local devFrame: ScrollingFrame
local devOpen = false
local renderMode: (mode: Mode.Name) -> ()
local finance: PanelUI.Panel
local settingsButton: TextButton
local toastHolder: Frame

-- Outros controllers registram a ação do botão "Mapa" aqui.
local mapToggle: (() -> ())? = nil
local supplyToggle: (() -> ())? = nil
local storeToggle: (() -> ())? = nil

local MONEY_PARAMS = { price = true, amount = true, owe = true, inst = true }
local BUTTONS = { "home", "build", "expand", "store", "supply", "map", "finance", "rewards" }

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

-- Texto do botão "Vitrine das marcas": o ponto em que a câmera está.
local function brandText(): string
	return if brandIndex == 0
		then t("dev.brands.first")
		else t("dev.brands", { name = t(`dev.brands.{DemoBrands.SPOTS[brandIndex].key}`) })
end

-- O mesmo na "Vitrine dos equipamentos": o nome da peça.
local function equipText(): string
	return if equipIndex == 0
		then t("dev.equip.first")
		else t("dev.equip", { name = t(`item.{DemoEquip.SPOTS[equipIndex].key}`) })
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

local premiumOpen: ((tab: string) -> ())? = nil
function HudController.setPremiumOpen(callback: (tab: string) -> ())
	premiumOpen = callback
end

function HudController.openPremium(tab: string)
	if premiumOpen then
		premiumOpen(tab)
	end
end

local settingsToggle: (() -> ())? = nil
function HudController.setSettingsToggle(callback: () -> ())
	settingsToggle = callback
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
		finance.toggle()
	end
end

-- Abre a tela de um botão do trilho sem o toque (prévia das telas).
HudController.press = onButton

local function pill(parent: Instance, name: string, icon: string, color: Color3): TextLabel
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = Theme.colors.background
	f.BackgroundTransparency = 0.08
	f.Size = UDim2.fromOffset(230, 40)
	Theme.corner(f, 20)
	Theme.stroke(f)
	f.Parent = parent
	local i = Icon.new(f, icon, 22)
	i.AnchorPoint = Vector2.new(0, 0.5)
	i.Position = UDim2.new(0, 13, 0.5, 0)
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
	cashLabel = pill(card, "Cash", "cash", Theme.colors.positive);
	(cashLabel.Parent :: Frame).LayoutOrder = 1
	diamondLabel = pill(card, "Diamonds", "diamond", Color3.fromRGB(120, 200, 255))
	local diamondPill = diamondLabel.Parent :: Frame
	diamondPill.LayoutOrder = 2
	diamondPill.Size = UDim2.fromOffset(170, 36)
	-- "+" ao lado de cada saldo: abre a loja premium na aba certa.
	for _, entry in { { cashLabel, "cash", 40 }, { diamondLabel, "diamonds", 36 } } do
		local label = entry[1] :: TextLabel
		label.Size = UDim2.new(1, -52 - 38, 1, 0)
		local plus = Theme.button(label.Parent :: Instance, "Plus", Theme.colors.action)
		plus.AnchorPoint = Vector2.new(1, 0.5)
		plus.Position = UDim2.new(1, -4, 0.5, 0)
		plus.Size = UDim2.fromOffset(38, (entry[3] :: number) - 8)
		plus.TextSize = 20
		plus.Text = "+"
		plus.Activated:Connect(function()
			if premiumOpen then
				premiumOpen(entry[2] :: string)
			end
		end)
	end
	-- Ajustes (idioma e atalhos): botão ao lado dos diamantes.
	settingsButton = Theme.button(diamondPill, "Settings", Theme.colors.panelLight)
	settingsButton.Position = UDim2.fromOffset(176, 0)
	settingsButton.Size = UDim2.fromOffset(52, 36)
	local gear = Icon.new(settingsButton, "settings", 22)
	gear.AnchorPoint = Vector2.new(0.5, 0.5)
	gear.Position = UDim2.fromScale(0.5, 0.5)
	settingsButton.Activated:Connect(function()
		if settingsToggle then
			settingsToggle()
		end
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

	-- Objetivo que o jogador escolheu acompanhar: embaixo, no centro (livre do
	-- joystick e do botão de pular). Sem escolha, nada aparece.
	missionLabel = Theme.label(gui, "Goal", 14, Theme.fonts.bold, Theme.colors.text)
	missionLabel.AnchorPoint = Vector2.new(0.5, 1)
	missionLabel.Position = UDim2.new(0.5, 0, 1, -10)
	missionLabel.Size = UDim2.fromOffset(320, Theme.TOUCH_MIN)
	missionLabel.TextXAlignment = Enum.TextXAlignment.Center
	Theme.stroke(missionLabel)
	missionLabel.BackgroundColor3 = Theme.colors.background
	missionLabel.BackgroundTransparency = 0.1
	missionLabel.Visible = false
	Theme.corner(missionLabel, 8)
	local unpin = Theme.button(missionLabel, "Unpin", Theme.colors.panelLight)
	unpin.Position = UDim2.new(1, 6, 0, 0)
	unpin.Size = UDim2.fromOffset(Theme.TOUCH_MIN, Theme.TOUCH_MIN)
	unpin.Text = "X"
	Theme.onPress(unpin, function()
		missionLabel.Visible = false
		Net.fire("TrackGoal", "")
	end)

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
		local icon = Icon.new(b, name, 28)
		icon.AnchorPoint = Vector2.new(0.5, 0)
		icon.Position = UDim2.new(0.5, 0, 0, 6)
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
	-- Recolher o menu: sobra só este botão na borda. A escolha fica salva.
	foldButton = Theme.button(gui, "Fold", Theme.colors.background)
	foldButton.AnchorPoint = Vector2.new(0, 0.5)
	foldButton.Size = UDim2.fromOffset(30, 56)
	Theme.stroke(foldButton)
	foldButton.Activated:Connect(function()
		local state = ClientState.get()
		local ui = state and state.ui
		folded = not folded
		Net.fire("SetUi", ui and ui.map or 1, folded)
		renderMode(Mode.get())
	end)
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
	-- Lista com rolagem: com as cenas novas ela passava da borda de baixo
	-- (QA de tela f3213f5). Aberta, ocupa a altura da tela; fechada, só o 🧪.
	local dev = Instance.new("ScrollingFrame")
	dev.Name = "Dev"
	dev.Position = UDim2.fromOffset(252, 10)
	dev.Size = UDim2.fromOffset(212, 40)
	dev.CanvasSize = UDim2.new()
	dev.AutomaticCanvasSize = Enum.AutomaticSize.Y
	dev.ScrollingDirection = Enum.ScrollingDirection.Y
	dev.ScrollBarThickness = 6
	dev.BorderSizePixel = 0
	dev.BackgroundTransparency = 1
	dev.Parent = gui
	devFrame = dev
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

	-- Abastece o que já está colocado, sem montar nada (testar móvel novo).
	devStock = Theme.button(dev, "DevStock", Theme.colors.actionDark)
	devStock.LayoutOrder = 3
	devStock.Size = UDim2.new(1, 0, 0, 32)
	devStock.TextSize = 13
	devStock.Visible = false
	Theme.onPress(devStock, function()
		Net.fire("DevCommand", "stockPlaced")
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

	-- Terreno vazio no Modo de teste: uma peça sozinha, sem lojas demo.
	devEmpty = Theme.button(dev, "DevEmpty", Theme.colors.actionDark)
	devEmpty.LayoutOrder = 8
	devEmpty.Size = UDim2.new(1, 0, 0, 32)
	devEmpty.TextSize = 13
	devEmpty.Visible = false
	devEmpty.Activated:Connect(function()
		Net.fire("DevCommand", "emptyLot")
	end)

	devFill = Theme.button(dev, "DevFill", Theme.colors.panelLight)
	devFill.LayoutOrder = 8
	devFill.Size = UDim2.new(1, 0, 0, 28)
	devFill.TextSize = 12
	devFill.Visible = false
	devFill.Activated:Connect(function()
		fillIndex = fillIndex % #fillSizes + 1
		Net.fire("DevCommand", "fill", fillSizes[fillIndex])
		devFill.Text = t("dev.fill", { n = fillSizes[fillIndex % #fillSizes + 1] })
		if not PerfController.isVisible() then
			PerfController.toggle()
		end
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
	Theme.onPress(devPerf, function()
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

	devPlayers = Theme.button(dev, "DevPlayers", Theme.colors.actionDark)
	devPlayers.LayoutOrder = 6
	devPlayers.Size = UDim2.new(1, 0, 0, 32)
	devPlayers.TextSize = 13
	devPlayers.Visible = false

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
	-- 1 a 14 = cenas; 15 = todas em sequência.
	for n = 1, 15 do
		local b = Theme.button(dev, `DevScene{n}`, Theme.colors.panelLight)
		b.LayoutOrder = 10 + n
		b.Size = UDim2.new(1, 0, 0, 28)
		b.TextSize = 12
		b.Visible = false
		b.Activated:Connect(function()
			if n == 15 then
				Net.fire("DevCommand", "tour")
			else
				Net.fire("DevCommand", "scene", n)
			end
		end)
		table.insert(devScenes, b)
	end

	-- Ir ao ponto: cada clique leva ao próximo lugar do shopping de teste.
	devSpot = Theme.button(dev, "DevSpot", Theme.colors.panelLight)
	devSpot.LayoutOrder = 26
	devSpot.Size = UDim2.new(1, 0, 0, 28)
	devSpot.TextSize = 12
	devSpot.Visible = false
	devSpot.Activated:Connect(function()
		spotIndex = spotIndex % #DemoMall.SPOTS + 1
		Net.fire("DevCommand", "spot", spotIndex)
		devSpot.Text = t("dev.spot", { name = t(`dev.spot.{DemoMall.SPOTS[spotIndex].key}`) })
	end)

	-- Vitrine das marcas: o primeiro clique monta; cada clique leva a câmera ao
	-- próximo conjunto. Andar devolve a câmera.
	devBrands = Theme.button(dev, "DevBrands", Theme.colors.actionDark)
	devBrands.LayoutOrder = 8
	devBrands.Size = UDim2.new(1, 0, 0, 32)
	devBrands.TextSize = 13
	devBrands.Visible = false
	devBrands.Activated:Connect(function()
		brandIndex = brandIndex % #DemoBrands.SPOTS + 1
		Net.fire("DevCommand", "brands", brandIndex)
		devBrands.Text = brandText()
	end)

	-- Vitrine dos equipamentos: as peças da leva 3, do mesmo jeito.
	devEquip = Theme.button(dev, "DevEquip", Theme.colors.actionDark)
	devEquip.LayoutOrder = 8
	devEquip.Size = UDim2.new(1, 0, 0, 32)
	devEquip.TextSize = 13
	devEquip.Visible = false
	devEquip.Activated:Connect(function()
		equipIndex = equipIndex % #DemoEquip.SPOTS + 1
		Net.fire("DevCommand", "equip", equipIndex)
		devEquip.Text = equipText()
	end)
end

-- Lista de jogadores do Roblox. Suspeita de engolir cliques na faixa direita
-- depois de desligada: o painel Dev a prende ligada ou desligada para o teste.
local LIST_MODES = { "auto", "on", "off" }
local listMode = 1
local listWanted = true
local function playerList(on: boolean)
	listWanted = on
	local mode = LIST_MODES[listMode]
	local show = if mode == "auto" then on else mode == "on"
	pcall(function()
		game:GetService("StarterGui"):SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, show)
	end)
end
local function cyclePlayerList()
	listMode = listMode % #LIST_MODES + 1
	playerList(listWanted)
	devPlayers.Text = t(`dev.players.{LIST_MODES[listMode]}`)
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

-- Esconder toda a interface, para olhar a empresa, tirar fotos e gravar. Volta
-- pela tecla F2, por qualquer atalho ou pelo botão apagado de baixo.
local hidden: { [ScreenGui]: boolean }? = nil
local showGui: ScreenGui? = nil
function HudController.setHidden(on: boolean)
	if on == (hidden ~= nil) then
		return
	end
	local playerGui = player:WaitForChild("PlayerGui")
	if on then
		local was = {}
		for _, g in playerGui:GetChildren() do
			if g:IsA("ScreenGui") and string.sub(g.Name, 1, 6) == "Empire" and g.Enabled then
				was[g] = true
				g.Enabled = false
			end
		end
		hidden = was
		local back = Instance.new("ScreenGui")
		back.Name = "ShowInterface"
		back.ResetOnSpawn = false
		back.DisplayOrder = 60
		local b = Theme.button(back, "Show", Theme.colors.background)
		b.AnchorPoint = Vector2.new(0.5, 1)
		b.Position = UDim2.new(0.5, 0, 1, -12)
		b.Size = UDim2.fromOffset(190, Theme.TOUCH_MIN)
		b.TextSize = 13
		b.Text = t("hud.show")
		Theme.onPress(b, function()
			HudController.setHidden(false)
		end)
		back.Parent = playerGui
		showGui = back
		-- Some da imagem depois de ser lido, mas continua valendo o toque ali.
		task.delay(3, function()
			if showGui == back then
				b.BackgroundTransparency = 1
				b.TextTransparency = 1
			end
		end)
	else
		for g in hidden or {} do
			g.Enabled = true
		end
		hidden = nil
		if showGui then
			showGui:Destroy()
			showGui = nil
		end
	end
	game:GetService("ProximityPromptService").Enabled = not on
	playerList(not on and not focused)
end

local function onKey(input: InputObject, processed: boolean)
	if processed or input.UserInputType ~= Enum.UserInputType.Keyboard then
		return
	end
	if game:GetService("UserInputService"):GetFocusedTextBox() then
		return
	end
	if input.KeyCode == Enum.KeyCode.F2 then
		if Mode.get() == "play" then
			HudController.setHidden(hidden == nil)
		end
		return
	end
	if input.KeyCode == Enum.KeyCode.F1 or SHORTCUTS[input.KeyCode] then
		HudController.setHidden(false)
	end
	if input.KeyCode == Enum.KeyCode.F1 then
		if settingsToggle then
			settingsToggle()
		end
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
	-- Aviso não segura clique: o que está embaixo recebe, e o aviso tocado sai
	-- da frente na hora (ele cobria os filtros do Fornecedor).
	UserInputService.InputBegan:Connect(function(input)
		if
			input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch
		then
			return
		end
		local at = input.Position
		for _, c in toastHolder:GetChildren() do
			if c:IsA("TextLabel") then
				local p, s = c.AbsolutePosition, c.AbsoluteSize
				if at.X >= p.X and at.X <= p.X + s.X and at.Y >= p.Y and at.Y <= p.Y + s.Y then
					c:Destroy()
					return
				end
			end
		end
	end)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(480, 200)
	limit.Parent = toastHolder
	local list = Instance.new("UIListLayout")
	list.VerticalAlignment = Enum.VerticalAlignment.Top
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Padding = UDim.new(0, 6)
	list.Parent = toastHolder
end

function HudController.toast(text: string, onTap: (() -> ())?)
	local toast: any = Instance.new(if onTap then "TextButton" else "TextLabel")
	if onTap then
		toast.Activated:Connect(onTap)
	else
		toast.Active = false
		toast.Interactable = false
	end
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
		if c:IsA("TextLabel") or c:IsA("TextButton") then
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

-- Faltou dinheiro: diz quanto falta e oferece a loja, no máximo uma vez a
-- cada 2 minutos e só quando dá para comprar.
local OFFER_GAP = 120
local lastOffer = -OFFER_GAP
local function offerStore(key: string, params: { [string]: any }?)
	local state = ClientState.get()
	local price = params and (params.amount or params.price)
	if
		not state
		or not state.premium
		or state.premium.mode == "off"
		or type(price) ~= "number"
		or price <= state.personalCash
		or not (string.find(key, "no_funds", 1, true) or string.find(
			key,
			"insufficient_funds",
			1,
			true
		))
		or os.clock() - lastOffer < OFFER_GAP
	then
		return
	end
	lastOffer = os.clock()
	local missing = Format.money(price - state.personalCash, ClientState.locale())
	HudController.toast(t("premium.missing", { missing = missing }), function()
		if premiumOpen then
			premiumOpen("cash")
		end
	end)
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
	foldButton.Position = UDim2.new(0, if folded then 6 else columns * 80 + 20, 0.5, 0)
	foldButton.Text = if folded then ">" else "<"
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
	if state.ui and not uiSeen then
		uiSeen = true
		folded = state.ui.fold
	end
	countCash(state.personalCash)
	local waiting = (state.rewards and state.rewards.ready or 0)
		+ (state.event and state.event.ready or 0)
		+ (state.campaigns or 0)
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
	devStock.Text = t("dev.stockPlaced")
	devRush.Text = t("dev.rushDeliveries")
	devPerf.Text = t("dev.perf")
	devSandbox.Text = t(if state.sandbox then "dev.sandboxExit" else "dev.sandbox")
	devMall.Text = t("dev.mall")
	devBrands.Text = brandText()
	devEquip.Text = equipText()
	devEmpty.Text = t("dev.emptyLot")
	devFill.Text = t("dev.fill", { n = fillSizes[fillIndex % #fillSizes + 1] })
	devDusk.Text = t("dev.dusk")
	devPlayers.Text = t(`dev.players.{LIST_MODES[listMode]}`)
	for n, b in devScenes do
		b.Text = t(`dev.scene.{n}`)
	end
	devCrowd.Text = t("dev.crowd", { n = crowdSizes[crowdIndex] })
	devSpot.Text = if spotIndex == 0
		then t("dev.spot.first")
		else t("dev.spot", { name = t(`dev.spot.{DemoMall.SPOTS[spotIndex].key}`) })
end

function renderMode(mode: Mode.Name)
	-- No Construir a barra do topo usa o mesmo lugar da identificação.
	if envLabel then
		envLabel.Visible = mode == "play"
	end
	-- A lista de jogadores do Roblox some nos modos de edição (não cobre os painéis).
	playerList(mode == "play" and not focused)
	-- Joystick e pulo do celular somem nos modos de edição (cobriam o catálogo).
	pcall(function()
		game:GetService("GuiService").TouchControlsEnabled = mode == "play"
	end)
	-- Construir tem barra própria (saldo, andar, sair): o HUD sai da frente.
	-- Expandir mantém só o saldo, para ver quanto dá para gastar.
	foldButton.Visible = mode == "play" and not focused
	menuRail.Visible = foldButton.Visible and not folded
	layoutRail()
	local current = ClientState.get()
	missionLabel.Visible = mode == "play"
		and not focused
		and current ~= nil
		and current.mission ~= nil
	card.Visible = mode ~= "build" and not focused
	if mode ~= "play" then
		finance.frame.Visible = false
	end
	local state = ClientState.get()
	devToggle.Visible = mode == "play" and not focused and state ~= nil and state.devTools
	devCash.Visible = devToggle.Visible and devOpen
	devFrame.Size = if devCash.Visible then UDim2.new(0, 212, 1, -20) else UDim2.fromOffset(212, 40)
	devPremium.Visible = devCash.Visible
	devDemo.Visible = devCash.Visible
	devStock.Visible = devCash.Visible
	devRush.Visible = devCash.Visible
	devPerf.Visible = devCash.Visible
	devSandbox.Visible = devCash.Visible
	devMall.Visible = devCash.Visible
	devBrands.Visible = devCash.Visible
	devEquip.Visible = devCash.Visible
	devEmpty.Visible = devCash.Visible
	devFill.Visible = devCash.Visible
	devDusk.Visible = devCash.Visible
	devPlayers.Visible = devCash.Visible
	for _, b in devScenes do
		b.Visible = devCash.Visible and state ~= nil and state.sandbox == true
	end
	devCrowd.Visible = devCash.Visible and state ~= nil and state.sandbox == true
	devCrowdDevice.Visible = devCrowd.Visible
	devSpot.Visible = devCrowd.Visible
	for name, b in buttons do
		local on = (name == "finance" and finance.isOpen())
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
	PerfController.setCovered(on)
	renderMode(Mode.get())
	for _, listener in focusListeners do
		task.spawn(listener, on)
	end
	-- Com painel aberto, os avisos ficam no cabeçalho dele, entre o título e o X:
	-- no meio eles cobriam os filtros do fornecedor.
	if toastHolder then
		toastHolder.Position = UDim2.new(0.5, 0, 0, if focused then 16 else 120)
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
	Theme.onPress(devPlayers, cyclePlayerList)
	finance = FinancePanel.init(function()
		HudController.setFocus(true)
	end, function()
		if buttons.finance then
			buttons.finance.BackgroundColor3 = Theme.colors.panelLight
		end
	end)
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
	burst:Emit(Quality.particles(8))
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
	dust:Emit(Quality.particles(14))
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
	confetti:Emit(Quality.particles(45))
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

local function freeCamera()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Custom
	local character = Players.LocalPlayer.Character
	local own = character and character:FindFirstChildOfClass("Humanoid")
	if own then
		camera.CameraSubject = own
	end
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
		local seen, missed = false, false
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
				if not seen then
					-- Para o teste de tela: a peça da cena chegou a este aparelho?
					print(`[Cena] acompanhando {target.Name} em {target.Position}`)
				end
				seen, lastSeen = true, now
				focus = focus:Lerp(target.Position, math.min(1, dt * 3))
			elseif not seen and not missed and now - started > 5 then
				missed = true
				print("[Cena] nada para acompanhar chegou a este aparelho em 5 s")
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
			freeCamera()
		end
	end)
end

-- Some, só neste aparelho, com quem está entre a câmera e a peça mostrada, e
-- com o próprio jogador (teste de tela 3c8d10b: o boneco tampava a peça).
-- Quem está encostado na peça continua aparecendo.
local function clearView(from: Vector3, at: Vector3, cleared: { [BasePart]: boolean })
	local line = Vector3.new(at.X - from.X, 0, at.Z - from.Z)
	local length = line.Magnitude
	local own = Players.LocalPlayer.Character
	local now: { [BasePart]: boolean } = {}
	for _, d in workspace:GetDescendants() do
		if d.Name == "HumanoidRootPart" and d:IsA("BasePart") and d.Parent then
			local offset = Vector3.new(d.Position.X - from.X, 0, d.Position.Z - from.Z)
			local along = if length > 0 then offset:Dot(line) / length else 0
			local side = math.sqrt(math.max(0, offset.Magnitude ^ 2 - along ^ 2))
			local covers = along > -2 and along < length * 0.6 and side < 4
			if d.Parent == own or covers then
				for _, p in d.Parent:GetDescendants() do
					if p:IsA("BasePart") then
						now[p] = true
						p.LocalTransparencyModifier = 1
					end
				end
			end
		end
	end
	for p in cleared do
		if not now[p] then
			p.LocalTransparencyModifier = 0
		end
	end
	table.clear(cleared)
	for p in now do
		cleared[p] = true
	end
end

-- Câmera parada num ponto do Modo de teste até o jogador andar ou sair dele.
local function holdCamera(from: Vector3, at: Vector3)
	followToken += 1
	local token = followToken
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.lookAt(from, at)
	task.spawn(function()
		local started = os.clock()
		local cleared: { [BasePart]: boolean } = {}
		local nextClear = 0
		while token == followToken do
			if os.clock() >= nextClear then
				nextClear = os.clock() + 0.5
				clearView(from, at, cleared)
			end
			task.wait(0.1)
			local character = Players.LocalPlayer.Character
			local own = character and character:FindFirstChildOfClass("Humanoid")
			local state = ClientState.get()
			local late = os.clock() - started > 1
			if
				late
				and ((own and own.MoveDirection.Magnitude > 0.1) or (state and not state.sandbox))
			then
				break
			end
		end
		for p in cleared do
			p.LocalTransparencyModifier = 0
		end
		if token == followToken then
			freeCamera()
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
		if follow == "hold" and typeof(from) == "Vector3" and typeof(at) == "Vector3" then
			holdCamera(from, at)
			return
		end
		if camera and typeof(from) == "Vector3" and typeof(at) == "Vector3" then
			if camera.CameraType == Enum.CameraType.Scriptable then
				followToken += 1 -- outra cena solta a câmera que estava presa
				freeCamera()
			end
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
			offerStore(key, params)
			if key == "notify.shop.levelUp" then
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
