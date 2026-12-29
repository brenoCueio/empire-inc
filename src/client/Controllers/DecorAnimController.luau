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

local DecorAnimController = {}

local TAG = "EmpireSpin"
local VIEW_RADIUS = 160
local STEP = 1 / 30 -- 30 quadros por segundo bastam e poupam o celular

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
	local acc = 0
	RunService.Heartbeat:Connect(function(dt: number)
		acc += dt
		if acc < STEP then
			return
		end
		acc = 0
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local t = os.clock()
		for part, anim in anims do
			if not part.Parent then
				anims[part] = nil
			elseif (anim.pivot - eye).Magnitude <= VIEW_RADIUS then
				apply(anim, t)
			end
		end
	end)
end

return DecorAnimController
