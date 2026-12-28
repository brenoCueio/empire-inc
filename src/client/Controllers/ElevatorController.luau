--!strict
--[[
	ElevatorController: elevadores do próprio território.

	Cada parada (Landing) dos elevadores do jogador ganha um ProximityPrompt
	"Usar". Ao usar, abre um seletor com os andares liberados; a escolha vai
	para o servidor (UseElevator), que confere distância, posse e andar.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local EstateLogic = require(ReplicatedStorage.Shared.Logic.EstateLogic)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Territory = require(script.Parent.Parent.Territory)
local Theme = require(script.Parent.Parent.UI.Theme)

local ElevatorController = {}

local player = Players.LocalPlayer
local gui: ScreenGui
local panel: Frame
local title: TextLabel
local grid: Frame
local close: TextButton
local currentPid: string? = nil
local watched: Instance? = nil
local connections: { RBXScriptConnection } = {}

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function openPicker(pid: string)
	local estate = Territory.estateLike()
	if not estate then
		return
	end
	currentPid = pid
	for _, c in grid:GetChildren() do
		if c:IsA("TextButton") then
			c:Destroy()
		end
	end
	for f = 0, Estate.MAX_FLOORS - 1 do
		local allowed = EstateLogic.floorAllowed(estate, f, Estate)
		local b = Theme.button(
			grid,
			`F{f}`,
			if allowed then Theme.colors.action else Theme.colors.panelLight
		)
		b.LayoutOrder = f
		b.Text = tostring(f + 1)
		b.AutoButtonColor = allowed
		b.TextTransparency = if allowed then 0 else 0.6
		b.Activated:Connect(function()
			if allowed and currentPid then
				Net.fire("UseElevator", currentPid, f)
				panel.Visible = false
			end
		end)
	end
	title.Text = t("elevator.title")
	close.Text = t("common.close")
	panel.Visible = true
end

local function addPrompts(model: Instance)
	if model:GetAttribute("ItemId") ~= "elevator" then
		return
	end
	local pid = model:GetAttribute("Pid")
	if type(pid) ~= "string" then
		return
	end
	for _, landing in model:GetDescendants() do
		if
			landing:IsA("BasePart")
			and string.match(landing.Name, "^Landing%d+$")
			and not landing:FindFirstChild("Use")
		then
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "Use"
			prompt.ActionText = t("elevator.prompt")
			prompt.ObjectText = t("elevator.title")
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.MaxActivationDistance = 8
			prompt.RequiresLineOfSight = false
			prompt.Parent = landing
			prompt.Triggered:Connect(function()
				if Mode.get() == "play" then
					openPicker(pid)
				end
			end)
		end
	end
end

local function watch()
	local items = Territory.items()
	if items == watched then
		return
	end
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	watched = items
	if not items then
		return
	end
	for _, model in items:GetChildren() do
		addPrompts(model)
	end
	table.insert(
		connections,
		items.ChildAdded:Connect(function(model)
			task.defer(addPrompts, model)
		end)
	)
end

-- Animação local: a cabine sobe até o andar que o servidor publica no
-- atributo Car, e as portas da parada em Doors abrem. Só visual.
type Anim = { base: CFrame, parts: { [BasePart]: CFrame }, panels: { [number]: TextLabel } }
local anims: { [Model]: Anim } = setmetatable({}, { __mode = "k" }) :: any

local function animFor(model: Model): Anim?
	local existing = anims[model]
	if existing then
		return existing
	end
	local landing = model:FindFirstChild("Landing0")
	if not landing or not landing:IsA("BasePart") then
		return nil
	end
	local anim: Anim = { base = landing.CFrame * CFrame.new(0, -0.2, 0), parts = {}, panels = {} }
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			if
				p.Name == "Cabin"
				or p.Name == "CabinTop"
				or string.match(p.Name, "^Door%d+_%d$")
			then
				anim.parts[p] = p.CFrame
			end
			local level = tonumber(string.match(p.Name, "^Panel(%d+)$"))
			if level and not p:FindFirstChild("Floor") then
				local sg = Instance.new("SurfaceGui")
				sg.Name = "Floor"
				sg.Face = Enum.NormalId.Back
				sg.CanvasSize = Vector2.new(60, 120)
				local label = Instance.new("TextLabel")
				label.BackgroundTransparency = 1
				label.Size = UDim2.fromScale(1, 1)
				label.TextScaled = true
				label.Font = Theme.fonts.title
				label.TextColor3 = Color3.fromRGB(40, 30, 10)
				label.Parent = sg
				sg.Parent = p
				anim.panels[level] = label
			end
		end
	end
	anims[model] = anim
	return anim
end

local function animate(dt: number)
	local items = watched
	if not items then
		return
	end
	local fh = Estate.FLOOR_HEIGHT
	for _, model in items:GetChildren() do
		if not model:IsA("Model") or model:GetAttribute("ItemId") ~= "elevator" then
			continue
		end
		local anim = animFor(model)
		if not anim then
			continue
		end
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
			else
				local lv = p:GetAttribute("Level")
				local side = p:GetAttribute("Side")
				if lv == doors and type(side) == "number" then
					goal = rest * CFrame.new(side * p.Size.X * 0.9, 0, 0)
				end
			end
			p.CFrame = p.CFrame:Lerp(goal, math.min(1, dt * 8))
		end
		local shown = tostring(math.floor(level + 0.5) + 1)
		for _, label in anim.panels do
			label.Text = shown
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
	close.Activated:Connect(function()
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
