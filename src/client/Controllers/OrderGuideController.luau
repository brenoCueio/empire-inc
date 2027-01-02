--!strict
--[[
	OrderGuideController: orientação da retirada no fornecedor (V50).

	Cartão "Pedido nº 00452" com UM passo por vez: chamar o veículo, entrar,
	dirigir até o centro, carregar, voltar e descarregar. Cada passo marca a
	rota pelas ruas, destaca no mundo onde parar e mostra a tecla certa. O
	passo sai da situação do servidor (PickupGuide), e tudo some sozinho
	quando o pedido termina. Só orienta: carregar e cobrar é do servidor.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local OrderLogic = require(ReplicatedStorage.Shared.Logic.OrderLogic)
local PickupGuide = require(ReplicatedStorage.Shared.Logic.PickupGuide)
local StockLogic = require(ReplicatedStorage.Shared.Logic.StockLogic)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Panel = require(script.Parent.Parent.UI.Panel)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)
local MapController = require(script.Parent.MapController)

local OrderGuideController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local card: Frame
local title: TextLabel
local count: TextLabel
local body: TextLabel
local distance: TextLabel
local act: TextButton

local active = false
local covered = false -- painel aberto por cima
local step: PickupGuide.Step? = nil
local stepStarted = false
local orderCode = ""
local markedAt: Vector3? = nil
local highlight: Highlight? = nil
local zone: Part? = nil
local zoneLabel: TextLabel? = nil
local locateUntil = 0

local ACTIONS: { [string]: string } = {
	call = "CallVehicle",
	load = "CollectPickup",
	unload = "UnloadCargo",
}

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function myVehicle(): Model?
	for _, chassis in CollectionService:GetTagged("EmpireVehicle") do
		local model = chassis.Parent
		if model and model:IsA("Model") and model:GetAttribute("Owner") == player.UserId then
			return model
		end
	end
	return nil
end

local function seated(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local seat = humanoid and humanoid.SeatPart
	return seat ~= nil and seat:GetAttribute("Owner") == player.UserId
end

-- Retrato do momento para o PickupGuide; nil enquanto o estado não chega.
local function now(): PickupGuide.Now?
	local state = ClientState.get() :: any
	if not state or not state.shop or not state.vehicle then
		return nil
	end
	local vehicle = state.vehicle
	return {
		waiting = StockLogic.ordersLeft(state.shop) + StockLogic.pickupLeft(state.shop),
		cargo = vehicle.boxes or 0,
		capacity = vehicle.capacity or 1,
		spawned = vehicle.spawned == true,
		seated = seated(),
		nearDC = vehicle.nearDC == true,
		nearDock = vehicle.nearDock == true,
	}
end

local function clearWorld()
	if highlight then
		highlight:Destroy()
		highlight = nil
	end
	if zone then
		zone.Transparency = 1
		local board = zone:FindFirstChildOfClass("BillboardGui")
		if board then
			board.Enabled = false
		end
	end
end

-- Círculo no chão com placa: onde parar para carregar ou descarregar.
local function showZone(at: Vector3, radius: number, text: string)
	local part = zone
	if not part then
		part = Instance.new("Part")
		part.Name = "EmpireGuideZone"
		part.Shape = Enum.PartType.Cylinder
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Color = Theme.colors.gold
		part.Parent = Workspace.CurrentCamera
		local board = Instance.new("BillboardGui")
		board.Size = UDim2.fromOffset(230, 44)
		board.StudsOffsetWorldSpace = Vector3.new(0, 16, 0)
		board.AlwaysOnTop = true
		board.MaxDistance = 600
		board.Parent = part
		local label = Theme.label(board, "Text", 16, Theme.fonts.bold)
		label.Size = UDim2.fromScale(1, 1)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.BackgroundTransparency = 0.1
		label.BackgroundColor3 = Theme.colors.background
		Theme.corner(label, 10)
		zone = part
		zoneLabel = label
	end
	part.Size = Vector3.new(0.3, radius * 2, radius * 2)
	part.CFrame = CFrame.new(at.X, at.Y, at.Z) * CFrame.Angles(0, 0, math.rad(90))
	part.Transparency = 0.7
	local board = part:FindFirstChildOfClass("BillboardGui")
	if board then
		board.Enabled = true
	end
	if zoneLabel then
		zoneLabel.Text = text
	end
end

local function glow(model: Model)
	local h = highlight or Instance.new("Highlight")
	h.Name = "EmpireGuideVehicle"
	h.Adornee = model
	h.FillColor = Theme.colors.gold
	h.FillTransparency = 0.75
	h.OutlineColor = Theme.colors.gold
	h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	h.Parent = gui
	highlight = h
end

local function dockOf(): Vector3?
	local state = ClientState.get() :: any
	local dock = state and state.vehicle and state.vehicle.dock
	return if dock then Vector3.new(dock.x, dock.y, dock.z) else nil
end

local function destinationOf(target: string): (string?, Vector3?)
	if target == "vehicle" then
		local model = myVehicle()
		return t("guide.at.vehicle"), if model then model:GetPivot().Position else nil
	elseif target == "supplier" then
		local p = Vehicles.LOADING
		return t("place.distribution"), Vector3.new(p.x, City.GROUND_Y, p.z)
	elseif target == "dock" then
		return t("guide.at.dock"), dockOf()
	end
	return nil, nil
end

-- Entrada no passo: rota, destaque e placa. Só na troca, para não brigar com
-- um destino que o jogador marque por conta própria.
local function enter(current: PickupGuide.Step)
	clearWorld()
	local target = PickupGuide.target(current)
	local name, at = destinationOf(target)
	if name and at then
		MapController.setDestination(name, at, true)
	else
		MapController.clearGuided()
	end
	markedAt = at
	if target == "vehicle" then
		local model = myVehicle()
		if model then
			glow(model)
		end
	elseif target == "supplier" then
		local p = Vehicles.LOADING
		showZone(Vector3.new(p.x, City.GROUND_Y + 0.5, p.z), p.radius * 0.5, t("guide.zone.load"))
	elseif target == "dock" and at then
		showZone(Vector3.new(at.X, at.Y + 0.3, at.Z), 9, t("guide.zone.dock"))
	end
end

local function code(): string
	local state = ClientState.get() :: any
	local first = state and state.shop and state.shop.orders and state.shop.orders[1]
	if first then
		orderCode = OrderLogic.code(first.o)
	end
	return orderCode
end

local function hide()
	active = false
	step = nil
	markedAt = nil
	card.Visible = false
	clearWorld()
	MapController.clearGuided()
end

local function render()
	if not active then
		return
	end
	local state = now()
	if not state then
		return
	end
	local current = PickupGuide.step(state)
	if not current then
		-- Recém-pedido: o estado novo pode chegar um instante depois.
		if stepStarted then
			HudController.toast(t("guide.done", { n = orderCode }))
			hide()
			orderCode = ""
		end
		return
	end
	stepStarted = true
	local _, at = destinationOf(PickupGuide.target(current))
	if
		current ~= step
		or (at ~= nil and (markedAt == nil or (at - markedAt :: Vector3).Magnitude > 25))
	then
		step = current
		enter(current)
	end
	card.Visible = not covered and Mode.get() == "play"
	local number = code()
	title.Text = if number ~= "" then t("guide.title", { n = number }) else t("guide.cargo")
	count.Text = t("guide.step", {
		n = table.find(PickupGuide.STEPS, current) or 1,
		total = #PickupGuide.STEPS,
	})
	local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	body.Text = t(`guide.{current}`, {
		waiting = state.waiting,
		cargo = state.cargo,
		capacity = state.capacity,
		key = t(if touch then "guide.key.touch" else "guide.key.e"),
	})
	local left = MapController.meters()
	distance.Visible = left ~= nil and current ~= "load" and current ~= "unload"
	distance.Text = t("guide.distance", { n = left or 0 })
	act.Visible = ACTIONS[current] ~= nil
	local keyboard = UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled
	act.Text = if ACTIONS[current]
		then t(`guide.act.{current}`) .. (if keyboard then " (N)" else "")
		else ""
end

-- Começa (ou retoma) a orientação.
function OrderGuideController.begin()
	active = true
	step = nil
	stepStarted = false
	local state = now()
	if state and PickupGuide.step(state) == nil then
		-- Nada pago para buscar: só espera o estado do pedido recém-feito.
		task.delay(4, function()
			if active and not stepStarted then
				hide()
			end
		end)
	end
	render()
end

-- Mostra onde está o veículo por alguns segundos, mesmo sem pedido.
function OrderGuideController.locateVehicle()
	local model = myVehicle()
	local name, at = destinationOf("vehicle")
	if not model or not name or not at then
		HudController.toast(t("notify.vehicle.none"))
		return
	end
	if not active then
		MapController.setDestination(name, at)
	end
	glow(model)
	locateUntil = os.clock() + 20
end

-- Botão do cartão ou tecla N: chamar o veículo, carregar, descarregar.
local function doStep()
	local remote = step and ACTIONS[step]
	if remote and card.Visible then
		Net.fire(remote)
	end
end

function OrderGuideController.init()
	gui = Instance.new("ScreenGui")
	gui.Name = "EmpireOrderGuide"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.Parent = player:WaitForChild("PlayerGui")
	Panel.autoScale(gui)
	card = Instance.new("Frame")
	card.Name = "Guide"
	-- No computador o lado direito perde cliques (testes c4b61f1 e 322d5b1:
	-- "Chamar veículo" não respondia): o cartão fica à esquerda, ao lado do menu.
	-- No celular continua à direita, onde não cobre o menu nem o direcional.
	if UserInputService.MouseEnabled then
		card.Position = UDim2.fromOffset(134, 100)
	else
		card.AnchorPoint = Vector2.new(1, 0.5)
		card.Position = UDim2.new(1, -12, 0.5, -40)
	end
	card.Size = UDim2.fromOffset(270, 0)
	card.AutomaticSize = Enum.AutomaticSize.Y
	card.BackgroundColor3 = Theme.colors.background
	card.BackgroundTransparency = 0.08
	card.Visible = false
	Theme.corner(card, 12)
	Theme.stroke(card)
	Theme.padding(card, 10)
	card.Parent = gui
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 4)
	list.Parent = card
	local head = Instance.new("Frame")
	head.Name = "Head"
	head.BackgroundTransparency = 1
	head.Size = UDim2.new(1, 0, 0, 40)
	head.LayoutOrder = 1
	head.Parent = card
	title = Theme.label(head, "Title", 17, Theme.fonts.title, Theme.colors.gold)
	title.Size = UDim2.new(1, -46, 0, 22)
	count = Theme.label(head, "Count", 12, Theme.fonts.body, Theme.colors.textMuted)
	count.Position = UDim2.fromOffset(0, 22)
	count.Size = UDim2.new(1, -46, 0, 16)
	local close = Theme.button(head, "CloseGuide", Theme.colors.panelLight)
	close.Text = "X"
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.fromScale(1, 0)
	close.Size = UDim2.fromOffset(40, 40)
	Theme.onPress(close, hide)
	body = Theme.label(card, "Body", 15, Theme.fonts.body)
	body.LayoutOrder = 2
	body.Size = UDim2.fromScale(1, 0)
	body.AutomaticSize = Enum.AutomaticSize.Y
	body.TextWrapped = true
	distance = Theme.label(card, "Distance", 15, Theme.fonts.bold, Theme.colors.gold)
	distance.LayoutOrder = 3
	distance.Size = UDim2.new(1, 0, 0, 20)
	act = Theme.button(card, "Act")
	act.LayoutOrder = 4
	act.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	Theme.onPress(act, doStep)
end

function OrderGuideController.start()
	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.N then
			doStep()
		end
	end)
	ClientState.subscribe(render)
	Mode.subscribe(function()
		card.Visible = active and stepStarted and not covered and Mode.get() == "play"
	end)
	HudController.onFocus(function(on)
		covered = on
		card.Visible = active and stepStarted and not covered and Mode.get() == "play"
	end)
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.3 then
			return
		end
		elapsed = 0
		if locateUntil > 0 and os.clock() > locateUntil then
			locateUntil = 0
			if step ~= "board" then
				if highlight then
					highlight:Destroy()
					highlight = nil
				end
			end
		end
		render()
	end)
end

return OrderGuideController
