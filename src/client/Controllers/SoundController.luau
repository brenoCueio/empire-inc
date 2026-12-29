--!strict
--[[
	SoundController: toca os sons do jogo por chave (Config/Sounds).

	- Efeitos 2D (interface, avisos) e 3D (venda no balcão, portas).
	- Cliques de todos os botões da interface, sem mexer em cada painel.
	- Ambientes em laço: cidade, empresa e noite, só quando têm id.
	- Um grupo por canal (Sounds.channel), com volume na tela de Ajustes.
	Um som que não carrega não quebra nada: o jogo segue em silêncio.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local Net = require(script.Parent.Parent.Net)

local SoundController = {}

local PLAZA_RADIUS = 130 -- praça pública, em volta de (0, 0)

local groups: { [string]: SoundGroup } = {}
local volumes: { [string]: number } = {} -- por canal, 0 a 1 (Ajustes)
local lastPlayed: { [string]: number } = {}
local loops: { [string]: Sound } = {}

local function group(name: string): SoundGroup
	local g = groups[name]
	if not g then
		g = Instance.new("SoundGroup")
		g.Name = "Empire" .. name
		g.Volume = volumes[name] or 1
		g.Parent = SoundService
		groups[name] = g
	end
	return g
end

local function make(key: string, parent: Instance): Sound?
	local spec = Sounds.get(key)
	local source = Sounds.source(key)
	if not spec or not source then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = key
	sound.SoundId = source
	sound.Volume = spec.volume
	sound.PlaybackSpeed = spec.speed or 1
	sound.Looped = spec.loop == true
	if spec.offset then
		sound.TimePosition = spec.offset
	end
	sound.SoundGroup = group(Sounds.channel(key))
	sound.Parent = parent
	-- Id escolhido que não carregou (removido ou sem permissão): volta ao embutido.
	if spec.id > 0 and spec.fallback and not spec.loop then
		task.delay(0.5, function()
			if sound.Parent and not sound.IsLoaded then
				sound.SoundId = spec.fallback :: string
				sound:Play()
			end
		end)
	end
	return sound
end

local function allowed(key: string): boolean
	local spec = Sounds.get(key)
	local now = os.clock()
	if spec and spec.gap and now - (lastPlayed[key] or -math.huge) < spec.gap then
		return false
	end
	lastPlayed[key] = now
	return true
end

-- Toca uma vez. Com posição, o som sai do lugar (3D) e some sozinho.
function SoundController.play(key: string, at: Vector3?)
	if not allowed(key) then
		return
	end
	local parent: Instance = SoundService
	local anchor: Part? = nil
	if at then
		local part = Instance.new("Part")
		part.Name = "SoundAnchor"
		part.Anchored = true
		part.CanCollide = false
		part.CanTouch = false
		part.CanQuery = false
		part.Transparency = 1
		part.Size = Vector3.one
		part.Position = at
		part.Parent = Workspace
		anchor = part
		parent = part
	end
	local sound = make(key, parent)
	if not sound then
		if anchor then
			anchor:Destroy()
		end
		return
	end
	if at then
		sound.RollOffMinDistance = 10
		sound.RollOffMaxDistance = 90
	end
	sound:Play()
	-- Contador por chave (QA confere em SoundService sem precisar ouvir).
	local counter = `Played_{key}`
	SoundService:SetAttribute(counter, ((SoundService:GetAttribute(counter) :: number?) or 0) + 1)
	local holder: Instance = anchor or sound
	task.delay(6, function()
		holder:Destroy()
	end)
end

-- Som preso a uma peça (motor, ré): quem chama decide tocar, parar e o
-- tom. Volta nil se a chave não tem áudio.
function SoundController.attach(key: string, parent: Instance, looped: boolean): Sound?
	local sound = make(key, parent)
	if sound then
		sound.Looped = looped
		sound.RollOffMinDistance = 8
		sound.RollOffMaxDistance = 70
	end
	return sound
end

-- Som de um aviso do servidor.
function SoundController.notify(key: string)
	SoundController.play(Sounds.NOTIFY[key] or "notify")
end

function SoundController.setVolume(channel: string, volume: number)
	volumes[channel] = volume
	group(channel).Volume = volume
end

local function setLoop(key: string, wanted: boolean)
	local sound = loops[key]
	if wanted and not sound then
		local made = make(key, SoundService)
		if made then
			loops[key] = made
			made:Play()
		end
	elseif not wanted and sound then
		sound:Destroy()
		loops[key] = nil
	end
end

-- Dentro de uma empresa = perto de um balcão ou expositor (raio curto).
local function insideBusiness(): boolean
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return false
	end
	local params = OverlapParams.new()
	params.MaxParts = 40
	for _, part in Workspace:GetPartBoundsInRadius(root.Position, 18, params) do
		local model = part:FindFirstAncestorWhichIsA("Model")
		if model and model:GetAttribute("ItemId") ~= nil then
			return true
		end
	end
	return false
end

local function nearPlaza(): boolean
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	return root ~= nil and Vector2.new(root.Position.X, root.Position.Z).Magnitude < PLAZA_RADIUS
end

local function updateAmbience()
	local clock = Lighting:GetAttribute("GameClock")
	local hour = if type(clock) == "number" then clock else Lighting.ClockTime
	local night = hour >= 20 or hour < 6
	local inside = insideBusiness()
	setLoop("ambStore", inside)
	setLoop("ambCity", not inside and not night)
	setLoop("ambEvent", not inside and Workspace:GetAttribute("Event") ~= nil and nearPlaza())
	setLoop("ambNight", not inside and night)
end

local function hookButton(inst: Instance)
	if inst:IsA("GuiButton") then
		inst.Activated:Connect(function()
			SoundController.play("click")
		end)
	end
end

function SoundController.start()
	Net.setSoundPlayer(function(key)
		SoundController.play(key)
	end)
	local gui = Players.LocalPlayer:WaitForChild("PlayerGui")
	for _, d in gui:GetDescendants() do
		hookButton(d)
	end
	gui.DescendantAdded:Connect(hookButton)
	task.spawn(function()
		while true do
			pcall(updateAmbience)
			task.wait(2)
		end
	end)
end

return SoundController
