--!strict
--[[
	DoorController: portas de vidro automáticas e portas de doca de enrolar. Cada folha marcada com
	"EmpireAutoDoor" desliza para o lado (atributo Slide) quando um jogador ou
	um NPC ("EmpireWalker") chega perto, e fecha depois que todos passam.
	A lâmina da doca (atributo Lift) sobe enrolando quando alguém ou um
	veículo (tag "EmpireVehicle") chega perto; a luz ao lado fica verde.
	Só visual, em cada cliente: as folhas não colidem, então a porta nunca
	prende ninguém e o servidor não gasta nada com isso.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Quality = require(script.Parent.Parent.Quality)
local SoundController = require(script.Parent.SoundController)

local DoorController = {}

local OPEN_RADIUS = 7
local DOCK_RADIUS = 16
local SIGNAL_OPEN = Color3.fromRGB(60, 210, 90)
local SIGNAL_CLOSED = Color3.fromRGB(220, 50, 40)
local DOCK_TWEEN = TweenInfo.new(1.1, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
local CHECK_EVERY = 0.15
local VIEW_RADIUS = 220 -- portas longe da câmera não são animadas
local TWEEN = TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)

type Leaf = {
	part: BasePart,
	closed: CFrame,
	open: CFrame,
	isOpen: boolean,
	closedSize: Vector3?,
	openSize: Vector3?,
	signal: BasePart?,
}
local leaves: { [BasePart]: Leaf } = {}

local function add(inst: Instance)
	-- Só portas construídas (não o fantasma do modo Construir).
	if not inst:IsA("BasePart") or leaves[inst] or not inst:FindFirstAncestor("Items") then
		return
	end
	local closed = inst.CFrame
	local lift = inst:GetAttribute("Lift")
	if type(lift) == "number" then
		-- Enrola para cima: encolhe até uma tira junto ao rolo.
		local size = inst.Size
		local left = 0.3
		local signal = inst.Parent and inst.Parent:FindFirstChild("Signal")
		leaves[inst] = {
			part = inst,
			closed = closed,
			open = closed * CFrame.new(0, (size.Y - left) / 2, 0),
			isOpen = false,
			closedSize = size,
			openSize = Vector3.new(size.X, left, size.Z),
			signal = if signal and signal:IsA("BasePart") then signal else nil,
		}
		return
	end
	local slide = inst:GetAttribute("Slide")
	if type(slide) ~= "number" then
		return
	end
	leaves[inst] = {
		part = inst,
		closed = closed,
		open = closed * CFrame.new(slide, 0, 0),
		isOpen = false,
	}
end

local function walkers(): { Vector3 }
	local list = {}
	for _, p in Players:GetPlayers() do
		local c = p.Character
		local root = c and c:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			table.insert(list, root.Position)
		end
	end
	for _, r in CollectionService:GetTagged("EmpireWalker") do
		if r:IsA("BasePart") then
			table.insert(list, r.Position)
		end
	end
	return list
end

local function vehicles(): { Vector3 }
	local list = {}
	for _, v in CollectionService:GetTagged("EmpireVehicle") do
		if v:IsA("BasePart") then
			table.insert(list, v.Position)
		end
	end
	return list
end

local function tick()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	local people = walkers()
	local cars = vehicles()
	local chimed: { Vector3 } = {}
	for part, leaf in leaves do
		if not part.Parent then
			leaves[part] = nil
		elseif (leaf.closed.Position - eye).Magnitude < VIEW_RADIUS * Quality.value("distance") then
			local near = false
			local dock = leaf.closedSize ~= nil
			local radius = if dock then DOCK_RADIUS else OPEN_RADIUS
			for _, pos in people do
				if (pos - leaf.closed.Position).Magnitude < radius then
					near = true
					break
				end
			end
			if dock and not near then
				for _, pos in cars do
					if (pos - leaf.closed.Position).Magnitude < radius + 6 then
						near = true
						break
					end
				end
			end
			if near ~= leaf.isOpen then
				leaf.isOpen = near
				-- Um som por porta (as duas folhas de uma porta dupla tocam uma vez).
				local at = leaf.closed.Position
				local heard = false
				for _, p in chimed do
					if (p - at).Magnitude < 8 then
						heard = true
						break
					end
				end
				if not heard then
					table.insert(chimed, at)
					SoundController.play("doorSlide", at)
				end
				if dock then
					TweenService:Create(part, DOCK_TWEEN, {
						CFrame = if near then leaf.open else leaf.closed,
						Size = if near then leaf.openSize else leaf.closedSize,
					}):Play()
					if leaf.signal then
						leaf.signal.Color = if near then SIGNAL_OPEN else SIGNAL_CLOSED
					end
				else
					TweenService
						:Create(part, TWEEN, { CFrame = if near then leaf.open else leaf.closed })
						:Play()
				end
			end
		end
	end
end

function DoorController.start()
	for _, inst in CollectionService:GetTagged("EmpireAutoDoor") do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal("EmpireAutoDoor"):Connect(add)
	CollectionService:GetInstanceRemovedSignal("EmpireAutoDoor"):Connect(function(inst)
		if inst:IsA("BasePart") then
			leaves[inst] = nil
		end
	end)
	while true do
		task.wait(CHECK_EVERY)
		tick()
	end
end

return DoorController
