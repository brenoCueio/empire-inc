--!strict
--[[
	DecorAnimController: anima as decorações marcadas com a tag "EmpireSpin"
	(roda-gigante, roda d'água, cata-ventos, carrossel, balanços, cavalinho,
	biruta, xícara). Cada peça guarda no próprio espaço o pivô (SpinPivot),
	o eixo (SpinAxis), o modo (SpinMode: spin, swing ou orbit), a velocidade
	(SpinSpeed, rad/s) e, no balanço, a amplitude (SpinAmp, rad).

	Só visual, em cada cliente: o servidor não gasta nada e a peça volta à
	posição original se o servidor a mover (item movido ou reconstruído).
	Peças longe da câmera não são animadas.
]]

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Quality = require(script.Parent.Parent.Quality)
local SoundController = require(script.Parent.SoundController)

local DecorAnimController = {}

-- Sons em laço das decorações (água, rangido): só os perto da câmera tocam.
local LOOP_TAG = "EmpireLoopSound"
local LOOP_RADIUS = 60
local loopParts: { [BasePart]: Sound | false } = {}

local TAG = "EmpireSpin"
local VIEW_RADIUS = 160

type Anim = {
	part: BasePart,
	rest: CFrame, -- posição original (vinda do servidor)
	pivot: Vector3, -- pivô no mundo
	axis: Vector3, -- eixo no mundo (unitário)
	mode: string,
	speed: number,
	amp: number,
	last: CFrame?, -- último CFrame que este cliente aplicou
}

local anims: { [BasePart]: Anim } = {}

local function setup(part: BasePart): Anim?
	local pivot = part:GetAttribute("SpinPivot")
	local axis = part:GetAttribute("SpinAxis")
	local speed = part:GetAttribute("SpinSpeed")
	if typeof(pivot) ~= "Vector3" or typeof(axis) ~= "Vector3" or type(speed) ~= "number" then
		return nil
	end
	local a = axis :: Vector3
	if a.Magnitude < 1e-3 then
		return nil
	end
	local rest = part.CFrame
	local amp = part:GetAttribute("SpinAmp")
	local mode = part:GetAttribute("SpinMode")
	return {
		part = part,
		rest = rest,
		pivot = rest:PointToWorldSpace(pivot :: Vector3),
		axis = rest:VectorToWorldSpace(a).Unit,
		mode = if type(mode) == "string" then mode else "spin",
		speed = speed :: number,
		amp = if type(amp) == "number" then amp else 0.2,
		last = nil,
	}
end

local function add(inst: Instance)
	-- Só itens construídos (não o fantasma do modo Construir).
	if not inst:IsA("BasePart") or anims[inst] or not inst:FindFirstAncestor("Items") then
		return
	end
	local anim = setup(inst)
	if anim then
		anims[inst] = anim
	end
end

local function apply(anim: Anim, t: number)
	local part = anim.part
	-- O servidor mexeu na peça (item movido): recomeça daquela posição.
	if anim.last and part.CFrame ~= anim.last then
		local fresh = setup(part)
		if not fresh then
			return
		end
		anim.rest, anim.pivot, anim.axis = fresh.rest, fresh.pivot, fresh.axis
	end
	if anim.mode == "slide" then
		-- Degraus da escada rolante: andam um passo (SpinAmp) e recomeçam.
		local shift = (t * anim.speed) % anim.amp
		part.CFrame = anim.rest + anim.axis * shift
		anim.last = part.CFrame
		return
	end
	local angle = if anim.mode == "swing"
		then anim.amp * math.sin(t * anim.speed)
		else (t * anim.speed) % (2 * math.pi)
	local rot = CFrame.fromAxisAngle(anim.axis, angle)
	local cf: CFrame
	if anim.mode == "orbit" then
		local offset = anim.rest.Position - anim.pivot
		cf = anim.rest.Rotation + (anim.pivot + rot:VectorToWorldSpace(offset))
	else
		cf = CFrame.new(anim.pivot) * rot * CFrame.new(-anim.pivot) * anim.rest
	end
	part.CFrame = cf
	anim.last = part.CFrame
end

local function updateLoops(eye: Vector3)
	for part, sound in loopParts do
		if not part.Parent then
			if sound then
				sound:Destroy()
			end
			loopParts[part] = nil
		else
			local near = (part.Position - eye).Magnitude <= LOOP_RADIUS
			if near and not sound then
				local key = part:GetAttribute("LoopSound")
				local made = if type(key) == "string"
					then SoundController.attach(key, part, true)
					else nil
				if made then
					made:Play()
					loopParts[part] = made
				end
			elseif not near and sound then
				sound:Destroy()
				loopParts[part] = false
			end
		end
	end
end

local function addLoop(inst: Instance)
	if inst:IsA("BasePart") and loopParts[inst] == nil and inst:FindFirstAncestor("Items") then
		loopParts[inst] = false
	end
end

function DecorAnimController.start()
	for _, inst in CollectionService:GetTagged(TAG) do
		add(inst)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(add)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(function(inst)
		if inst:IsA("BasePart") then
			anims[inst] = nil
		end
	end)
	for _, inst in CollectionService:GetTagged(LOOP_TAG) do
		addLoop(inst)
	end
	CollectionService:GetInstanceAddedSignal(LOOP_TAG):Connect(addLoop)
	task.spawn(function()
		while true do
			task.wait(1)
			local camera = Workspace.CurrentCamera
			if camera then
				pcall(updateLoops, camera.CFrame.Position)
			end
		end
	end)
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		-- Quadros por segundo das decorações (Ajustes; 0 = paradas).
		local rate = Quality.value("decor")
		if rate <= 0 or acc < 1 / rate then
			return
		end
		acc = 0
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local t = os.clock()
		local view = VIEW_RADIUS * Quality.value("distance")
		for part, anim in anims do
			if not part.Parent then
				anims[part] = nil
			elseif (anim.pivot - eye).Magnitude <= view then
				apply(anim, t)
			end
		end
	end)
end

return DecorAnimController
