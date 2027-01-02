--!strict
--[[
	ElevatorController: elevadores do próprio território.

	Cada parada (Landing) dos elevadores do jogador ganha um ProximityPrompt
	"Usar". Ao usar, abre um seletor com os andares liberados; a escolha vai
	para o servidor (UseElevator), que confere distância, posse e andar.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PromptText = require(ReplicatedStorage.Shared.Logic.PromptText)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Modal = require(script.Parent.Parent.Modal)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Theme = require(script.Parent.Parent.UI.Theme)

local ElevatorController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local title: TextLabel
local grid: Frame
local close: TextButton
local currentPid: string? = nil

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

-- Paradas do elevador: uma por andar liberado do dono (o modelo só tem
-- Landing dos andares que existem).
local function landings(model: Instance): number
	local n = 0
	while model:FindFirstChild(`Landing{n}`) do
		n += 1
	end
	return n
end

local currentTerritory: string? = nil

local function openPicker(territoryId: string, pid: string, model: Instance)
	currentPid = pid
	currentTerritory = territoryId
	for _, c in grid:GetChildren() do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
	for f = 0, math.min(landings(model), Estate.MAX_FLOORS) - 1 do
		local b = Theme.button(grid, `F{f}`, Theme.colors.action)
		b.LayoutOrder = f
		b.Text = tostring(f + 1)
		b.Activated:Connect(function()
			if currentPid and currentTerritory then
				Net.fire("UseElevator", currentTerritory, currentPid, f)
				panel.Visible = false
			end
		end)
	end
	title.Text = t("elevator.title")
	close.Text = t("common.close")
	panel.Visible = true
end

-- Qualquer jogador usa o elevador do território onde está (o dono e quem
-- visita); o servidor confere a distância e entra na fila da cabine do dono.
local followed: { [Instance]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local addPrompts: (string, Instance) -> ()
function addPrompts(territoryId: string, model: Instance)
	if model:GetAttribute("ItemId") ~= "elevator" then
		return
	end
	-- Pelo streaming as paradas chegam depois do modelo, e podem sair e voltar.
	if not followed[model] then
		followed[model] = true
		model.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") then
				task.defer(addPrompts, territoryId, model)
			end
		end)
	end
	local pid = model:GetAttribute("Pid")
	if type(pid) ~= "string" then
		return
	end
	for _, landing in model:GetChildren() do
		if
			landing:IsA("BasePart")
			and string.match(landing.Name, "^Landing%d+$")
			and not landing:FindFirstChild("Use")
		then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "Use"
			PromptText.set(prompt, "elevator.prompt", "elevator.title")
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.MaxActivationDistance = 8
			prompt.RequiresLineOfSight = false
			prompt.Parent = landing
			prompt.Triggered:Connect(function()
				if Mode.get() == "play" then
					openPicker(territoryId, pid, model)
				end
			end)
		end
	end
end

-- Pastas Items de todos os territórios (chegam e saem pelo streaming).
local watchedFolders: { [Instance]: RBXScriptConnection } = {}

local function watch()
	local city = Workspace:FindFirstChild("City")
	local territories = city and city:FindFirstChild("Territories")
	for folder, conn in watchedFolders do
		if not folder.Parent then
			conn:Disconnect()
			watchedFolders[folder] = nil
		end
	end
	if not territories then
		return
	end
	for _, territory in territories:GetChildren() do
		local items = territory:FindFirstChild("Items")
		if items and not watchedFolders[items] then
			local id = territory.Name
			for _, model in items:GetChildren() do
				addPrompts(id, model)
			end
			watchedFolders[items] = items.ChildAdded:Connect(function(model)
				task.defer(addPrompts, id, model)
			end)
		end
	end
end

-- Animação local: a cabine sobe até o andar que o servidor publica no
-- atributo Car, e as portas da parada em Doors abrem. Só visual.
-- Posição de descanso de cada peça medida uma vez, quando o modelo chega
-- (chave forte, limpa quando o modelo sai), para nunca acumular desvio.
type Anim = { parts: { [BasePart]: CFrame }, panels: { TextLabel } }
local anims: { [Instance]: Anim } = {}

local function animFor(model: Model): Anim
	local existing = anims[model]
	if existing then
		return existing
	end
	local anim: Anim = { parts = {}, panels = {} }
	for _, p in model:GetChildren() do
		if p:IsA("BasePart") then
			if
				p.Name == "Cabin"
				or p.Name == "CabinTop"
				or string.match(p.Name, "^Door%d+_%d$")
			then
				anim.parts[p] = p.CFrame
			end
			if string.match(p.Name, "^Panel%d+$") then
				local sg = p:FindFirstChild("Floor")
				if not sg then
					sg = Instance.new("SurfaceGui")
					sg.Name = "Floor"
					(sg :: SurfaceGui).Face = Enum.NormalId.Back;
					(sg :: SurfaceGui).CanvasSize = Vector2.new(60, 120)
					local label = Instance.new("TextLabel")
					label.Name = "Label"
					label.BackgroundTransparency = 1
					label.Size = UDim2.fromScale(1, 1)
					label.TextScaled = true
					label.Font = Theme.fonts.title
					label.TextColor3 = Color3.fromRGB(40, 30, 10)
					label.Parent = sg
					sg.Parent = p
				end
				local label = (sg :: Instance):FindFirstChild("Label")
				if label and label:IsA("TextLabel") then
					table.insert(anim.panels, label)
				end
			end
		end
	end
	anims[model] = anim
	model.Destroying:Connect(function()
		anims[model] = nil
	end)
	model.AncestryChanged:Connect(function(_, parent)
		if parent == nil then
			anims[model] = nil
		end
	end)
	return anim
end

local function animate(dt: number)
	local fh = Estate.FLOOR_HEIGHT
	local k = math.min(1, dt * 8)
	for folder in watchedFolders do
		for _, model in folder:GetChildren() do
			if not model:IsA("Model") or model:GetAttribute("ItemId") ~= "elevator" then
				continue
			end
			local anim = animFor(model)
			local car = model:GetAttribute("Car")
			local doors = model:GetAttribute("Doors")
			local level = if type(car) == "number" then car else 0
			for p, rest in anim.parts do
				if not p.Parent then
					continue
				end
				local goal = rest
				if p.Name == "Cabin" or p.Name == "CabinTop" then
					goal = rest * CFrame.new(0, level * fh, 0)
				elseif p:GetAttribute("Level") == doors then
					goal = rest * CFrame.new(p.Size.X * 0.9, 0, 0)
				end
				p.CFrame = p.CFrame:Lerp(goal, k)
			end
			local shown = tostring(math.floor(level + 0.5) + 1)
			for _, label in anim.panels do
				label.Text = shown
			end
		end
	end
end

local function buildGui(parent: Instance)
	gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "EmpireElevator"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 6
	gui.Parent = parent
	panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(280, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = Theme.colors.background
	panel.Visible = false
	Theme.corner(panel, 14)
	Theme.stroke(panel)
	Theme.padding(panel, 12)
	panel.Parent = gui
	Modal.needsMouse(panel)
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 8)
	list.Parent = panel
	title = Theme.label(panel, "Title", 18, Theme.fonts.title, Theme.colors.gold)
	title.LayoutOrder = 1
	title.Size = UDim2.new(1, 0, 0, 24)
	grid = Instance.new("Frame")
	grid.LayoutOrder = 2
	grid.BackgroundTransparency = 1
	grid.Size = UDim2.fromScale(1, 0)
	grid.AutomaticSize = Enum.AutomaticSize.Y
	grid.Parent = panel
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(46, Theme.TOUCH_MIN)
	layout.CellPadding = UDim2.fromOffset(6, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid
	close = Theme.button(panel, "Close", Theme.colors.panelLight)
	close.LayoutOrder = 3
	close.Size = UDim2.new(1, 0, 0, Theme.TOUCH_MIN)
	Theme.onPress(close, function()
		panel.Visible = false
	end)
end

function ElevatorController.init()
	buildGui(player:WaitForChild("PlayerGui"))
end

function ElevatorController.start()
	ClientState.subscribe(function()
		watch()
	end)
	RunService.Heartbeat:Connect(animate)
	-- O território pode chegar depois pelo streaming: confere de vez em quando.
	task.spawn(function()
		while true do
			task.wait(3)
			watch()
		end
	end)
end

return ElevatorController
