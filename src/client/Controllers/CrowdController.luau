--!strict
--[[
	CrowdController: desenha no aparelho os clientes só-dados do servidor
	(C2, docs/CROWD_SCALE_PLAN.md).

	- O servidor publica cada cliente como um Model sem peças, com a marca
	  "EmpireCrowd" e os atributos Crowd (semente da aparência), Speed, Path
	  (pontos do trecho atual, CrowdPath) e PathAt (início, relógio do
	  servidor). Cesta, sacola, gesto e fala vêm nos mesmos atributos dos
	  bonecos do servidor e são copiados para o desenho, então cesta, braços,
	  balões e portas automáticas funcionam igual.
	- Cada aparelho calcula sozinho onde o boneco está (nada de posição
	  contínua pela rede) e escolhe o nível de detalhe:
	    perto  (<= NEAR studs): boneco R15 com animação (molde EmpireCrowdRig);
	    médio  (<= MID studs): boneco simples de 6 peças, balançando;
	    longe ou além do limite: nada.
	  Limites por aparelho (PC 60 completos + 140 simples; celular 20 + 60) e
	  cortados em 25% quando o fps cai (sobem de volta quando melhora).
	- Peças só deste jogador: sem colisão, toque nem raio; ancoradas e
	  movidas em lote (BulkMoveTo) uma vez por quadro.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CrowdPath = require(ReplicatedStorage.Shared.Logic.CrowdPath)
local NpcStyle = require(ReplicatedStorage.Shared.Logic.NpcStyle)
local NpcBody = require(ReplicatedStorage.Shared.Build.NpcBody)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)

local Quality = require(script.Parent.Parent.Quality)

local CrowdController = {}

local TAG = "EmpireCrowd"
local NEAR = 40
local MID = 120
-- Longe (vista aérea, trailer): uma peça só por cliente, até FAR studs do
-- olho. QA de tela cb7785a: de cima o shopping parecia vazio.
local FAR = 650
local BUILD_FAR_PER_PASS = 60
local LOD_EVERY = 0.5
-- Bonecos novos por passada de nível (copiar o R15 custa caro).
local BUILD_NEAR_PER_PASS = 6
local BUILD_MID_PER_PASS = 16
local COPIED = {
	"Basket",
	"Bag",
	"BagCups",
	"Cup",
	"OnBelt",
	"Gesture",
	"GestureAt",
	"Say",
	"SayProduct",
	"SayN",
	"SayAt",
	"Solo",
	"Pose",
	"PoseFace",
}

local touch = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
local CAP_NEAR = if touch then 20 else 60
local CAP_MID = if touch then 60 else 140
local CAP_FAR = if touch then 120 else 260
local scale = 1

type Body = {
	model: Model,
	root: BasePart,
	lift: number,
	full: boolean,
	dot: boolean?,
	walkTrack: AnimationTrack?,
	idleTrack: AnimationTrack?,
	sitTrack: AnimationTrack?,
	-- Gestos com animação do Roblox (tchau, comemorar), carregados na 1ª vez.
	gestures: { [string]: AnimationTrack }?,
	gestureAt: number?,
}

type Ghost = {
	src: Model,
	seed: number,
	points: { CrowdPath.Point },
	speed: number,
	at: number,
	heading: CFrame,
	pos: Vector3,
	moving: boolean,
	body: Body?,
	conns: { RBXScriptConnection },
}

local ghosts: { [Model]: Ghost } = {}
local folder: Folder
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

-- Chão de cada ponto do trecho (o caminho do servidor pode vir na altura do
-- item); um raio por ponto, só quando o trecho muda.
local function grounded(points: { CrowdPath.Point }): { CrowdPath.Point }
	local list = {}
	local character = Players.LocalPlayer.Character
	rayParams.FilterDescendantsInstances = if character then { folder, character } else { folder }
	for _, p in points do
		local hit =
			Workspace:Raycast(Vector3.new(p.x, p.y + 4, p.z), Vector3.new(0, -12, 0), rayParams)
		table.insert(list, { x = p.x, y = if hit then hit.Position.Y else p.y, z = p.z })
	end
	return list
end

local function readPath(g: Ghost)
	g.points = grounded(CrowdPath.decode(g.src:GetAttribute("Path")))
	local speed = g.src:GetAttribute("Speed")
	g.speed = if type(speed) == "number" then speed else 10
	local at = g.src:GetAttribute("PathAt")
	g.at = if type(at) == "number" then at else Workspace:GetServerTimeNow()
end

local function quiet(model: Model)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.Massless = true
		end
	end
end

local function copyAttributes(g: Ghost)
	local body = g.body
	if not body then
		return
	end
	for _, name in COPIED do
		body.model:SetAttribute(name, g.src:GetAttribute(name))
	end
end

local SKIN_PARTS = {
	"Head",
	"LeftUpperArm",
	"LeftLowerArm",
	"LeftHand",
	"RightUpperArm",
	"RightLowerArm",
	"RightHand",
}
local SHIRT_PARTS = { "UpperTorso", "LowerTorso" }
local LEG_PARTS = {
	"LeftUpperLeg",
	"LeftLowerLeg",
	"LeftFoot",
	"RightUpperLeg",
	"RightLowerLeg",
	"RightFoot",
}

local function paint(model: Model, names: { string }, color: Color3)
	for _, name in names do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.Color = color
		end
	end
end

local function track(
	animator: Animator,
	id: number,
	priority: Enum.AnimationPriority
): AnimationTrack?
	if id == 0 then
		return nil
	end
	local ok, result = pcall(function()
		local clip = Instance.new("Animation")
		clip.AnimationId = `rbxassetid://{id}`
		local t = animator:LoadAnimation(clip)
		t.Looped = true
		t.Priority = priority
		return t
	end)
	return if ok then result else nil
end

-- Perto: cópia do molde R15 com cores, cabelo/chapéu/bolsa e animação.
local function buildFull(g: Ghost): Body?
	local template = ReplicatedStorage:FindFirstChild("EmpireCrowdRig")
	if not template or not template:IsA("Model") then
		return nil
	end
	local model = template:Clone()
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	local root = model:FindFirstChild("HumanoidRootPart")
	if not humanoid or not root or not root:IsA("BasePart") then
		model:Destroy()
		return nil
	end
	local style = NpcStyle.pick(g.seed)
	paint(model, SKIN_PARTS, NpcBody.rgb(style.skin))
	paint(model, SHIRT_PARTS, NpcBody.rgb(style.shirt))
	paint(model, LEG_PARTS, NpcBody.rgb(style.pants))
	pcall(function()
		model:ScaleTo(style.height)
	end)
	pcall(NpcBody.dress, model, style)
	quiet(model)
	model.Name = g.src.Name
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	pcall(function()
		humanoid.EvaluateStateMachine = false
	end)
	root.Anchored = true
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local body: Body = {
		model = model,
		root = root,
		lift = humanoid.HipHeight + root.Size.Y / 2,
		full = true,
		walkTrack = track(animator, Sounds.ANIMATIONS.walk, Enum.AnimationPriority.Movement),
		idleTrack = track(animator, Sounds.ANIMATIONS.idle, Enum.AnimationPriority.Idle),
		sitTrack = track(animator, Sounds.ANIMATIONS.sit, Enum.AnimationPriority.Action),
	}
	if body.idleTrack then
		body.idleTrack:Play(0)
	end
	model.PrimaryPart = root
	root.CFrame = g.heading + g.pos + Vector3.new(0, body.lift, 0)
	model.Parent = folder
	root:AddTag("EmpireWalker")
	return body
end

local function block(
	model: Model,
	name: string,
	size: Vector3,
	color: Color3,
	shape: Enum.PartType?
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.CastShadow = false
	p.Parent = model
	return p
end

type Piece = { name: string, size: Vector3, at: Vector3, color: Color3, shape: Enum.PartType? }

-- Médio: 6 peças soldadas a uma raiz invisível (sem Humanoid).
local function buildSimple(g: Ghost): Body
	local style = NpcStyle.pick(g.seed)
	local h = style.height
	local skin, shirt, pants =
		NpcBody.rgb(style.skin), NpcBody.rgb(style.shirt), NpcBody.rgb(style.pants)
	local model = Instance.new("Model")
	model.Name = g.src.Name
	local root = block(model, "HumanoidRootPart", Vector3.new(2, 2, 1) * h, shirt)
	root.Transparency = 1
	root.Anchored = true
	local parts: { Piece } = {
		{
			name = "UpperTorso",
			size = Vector3.new(1.9, 1.6, 1),
			at = Vector3.new(0, 0.5, 0),
			color = shirt,
		},
		{
			name = "Head",
			size = Vector3.new(1.2, 1.2, 1.2),
			at = Vector3.new(0, 1.95, 0),
			color = skin,
			shape = Enum.PartType.Ball,
		},
		{
			name = "LeftLeg",
			size = Vector3.new(0.8, 2, 0.9),
			at = Vector3.new(-0.45, -1.3, 0),
			color = pants,
		},
		{
			name = "RightLeg",
			size = Vector3.new(0.8, 2, 0.9),
			at = Vector3.new(0.45, -1.3, 0),
			color = pants,
		},
		{
			name = "LeftArm",
			size = Vector3.new(0.6, 1.8, 0.7),
			at = Vector3.new(-1.25, 0.35, 0),
			color = shirt,
		},
		{
			name = "RightArm",
			size = Vector3.new(0.6, 1.8, 0.7),
			at = Vector3.new(1.25, 0.35, 0),
			color = shirt,
		},
	}
	local start = g.heading + g.pos + Vector3.new(0, 2.3 * h, 0)
	root.CFrame = start
	for _, spec in parts do
		local p = block(model, spec.name, spec.size * h, spec.color, spec.shape)
		p.CFrame = start * CFrame.new(spec.at * h)
		if spec.name == "Head" then
			-- Rosto padrão do Roblox (conteúdo embutido, sem asset externo).
			local face = Instance.new("Decal")
			face.Name = "face"
			face.Face = Enum.NormalId.Front
			face.Texture = "rbxasset://textures/face.png"
			face.Parent = p
		end
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = root
		weld.Part1 = p
		weld.Parent = p
	end
	quiet(model)
	root.Massless = false
	model.PrimaryPart = root
	model.Parent = folder
	root:AddTag("EmpireWalker")
	return { model = model, root = root, lift = 2.3 * h, full = false }
end

-- Longe: uma peça só, na cor da roupa e na altura da pessoa (de longe a
-- cabeça não aparece). Sem solda, sem Humanoid, sem sombra.
local function buildDot(g: Ghost): Body
	local style = NpcStyle.pick(g.seed)
	local h = style.height
	local model = Instance.new("Model")
	model.Name = g.src.Name
	local root = block(model, "Dot", Vector3.new(1.7, 4.6, 1.1) * h, NpcBody.rgb(style.shirt))
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = g.heading + g.pos + Vector3.new(0, 2.3 * h, 0)
	model.PrimaryPart = root
	model.Parent = folder
	return { model = model, root = root, lift = 2.3 * h, full = false, dot = true }
end

local function dropBody(g: Ghost)
	local body = g.body
	if body then
		g.body = nil
		body.model:Destroy()
	end
end

local function untrack(src: Instance)
	local g = ghosts[src :: Model]
	if g then
		ghosts[src :: Model] = nil
		dropBody(g)
		for _, c in g.conns do
			c:Disconnect()
		end
	end
end

local function trackGhost(src: Instance)
	if not src:IsA("Model") or ghosts[src] then
		return
	end
	local seed = src:GetAttribute("Crowd")
	local g: Ghost = {
		src = src,
		seed = if type(seed) == "number" then seed else 1,
		points = {},
		speed = 10,
		at = 0,
		heading = CFrame.identity,
		pos = Vector3.zero,
		moving = false,
		body = nil,
		conns = {},
	}
	readPath(g)
	local first = g.points[1]
	if first then
		g.pos = Vector3.new(first.x, first.y, first.z)
	end
	ghosts[src] = g
	table.insert(
		g.conns,
		src.AttributeChanged:Connect(function(name)
			if name == "Path" or name == "PathAt" or name == "Speed" then
				readPath(g)
			elseif g.body and table.find(COPIED, name) then
				g.body.model:SetAttribute(name, src:GetAttribute(name))
			end
		end)
	)
	table.insert(
		g.conns,
		src.AncestryChanged:Connect(function()
			if not src:IsDescendantOf(Workspace) then
				untrack(src)
			end
		end)
	)
end

-- Uma vez por quadro: posição de cada cliente e um só BulkMoveTo.
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local function step()
	local now = Workspace:GetServerTimeNow()
	table.clear(moveParts)
	table.clear(moveFrames)
	for _, g in ghosts do
		local x, y, z, dx, dz, moving = CrowdPath.at(g.points, g.speed, now - g.at)
		if #g.points > 0 then
			g.pos = Vector3.new(x, y, z)
		end
		if dx ~= 0 or dz ~= 0 then
			g.heading = CFrame.lookAt(Vector3.zero, Vector3.new(dx, 0, dz))
		end
		g.moving = moving
		local body = g.body
		-- Sentado à mesa: parado, virado para o meio da mesa.
		local sitting = not moving and body ~= nil and body.model:GetAttribute("Pose") == "sit"
		if sitting and body then
			local face = body.model:GetAttribute("PoseFace")
			if typeof(face) == "Vector3" then
				local d = Vector3.new(face.X - g.pos.X, 0, face.Z - g.pos.Z)
				if d.Magnitude > 0.1 then
					g.heading = CFrame.lookAt(Vector3.zero, d)
				end
			end
		end
		if body then
			local lift = body.lift
			if not body.full and moving then
				-- Boneco simples: passo marcado com um leve sobe-e-desce.
				lift += math.abs(math.sin(now * 9 + g.seed)) * 0.18
			end
			table.insert(moveParts, body.root)
			table.insert(moveFrames, g.heading + g.pos + Vector3.new(0, lift, 0))
			if body.full then
				local gesture = body.model:GetAttribute("Gesture")
				local at = body.model:GetAttribute("GestureAt")
				local clipId = type(gesture) == "string" and (Sounds.ANIMATIONS :: any)[gesture]
				if
					clipId
					and clipId ~= 0
					and type(at) == "number"
					and at ~= body.gestureAt
					and now - at < 1
				then
					body.gestureAt = at
					local list = body.gestures or {}
					body.gestures = list
					local clip = list[gesture :: string]
					if not clip then
						local animator = body.model:FindFirstChildWhichIsA("Animator", true)
						clip = if animator
							then track(animator :: Animator, clipId, Enum.AnimationPriority.Action)
							else nil
						if clip then
							clip.Looped = false
							list[gesture :: string] = clip
						end
					end
					if clip then
						clip:Play(0.15)
					end
				end
				local sitTrack = body.sitTrack
				if sitTrack then
					if sitting and not sitTrack.IsPlaying then
						sitTrack:Play(0.25)
					elseif not sitting and sitTrack.IsPlaying then
						sitTrack:Stop(0.25)
					end
				end
				local walkTrack, idleTrack = body.walkTrack, body.idleTrack
				if walkTrack then
					if moving and not walkTrack.IsPlaying then
						walkTrack:Play(0.16)
						walkTrack:AdjustSpeed(math.clamp(g.speed / 12, 0.55, 1.7))
						if idleTrack then
							idleTrack:Stop(0.16)
						end
					elseif not moving and walkTrack.IsPlaying then
						walkTrack:Stop(0.18)
						if idleTrack then
							idleTrack:Play(0.18)
						end
					end
				end
			end
		end
	end
	if #moveParts > 0 then
		Workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

-- Fps medido em janelas de LOD_EVERY: corta o limite quando cai e devolve
-- aos poucos quando melhora (meta: 60 no PC, 30 no celular).
local frameCount = 0
local function adapt(seconds: number)
	local fps = frameCount / math.max(seconds, 1e-3)
	frameCount = 0
	local low = if touch then 26 else 45
	local good = if touch then 32 else 56
	if fps < low then
		scale = math.max(0.25, scale * 0.75)
	elseif fps > good then
		scale = math.min(1, scale + 0.05)
	end
end

type Entry = { g: Ghost, d: number, eye: number }
local function levels()
	local camera = Workspace.CurrentCamera
	if not camera then
		return
	end
	local eye = camera.CFrame.Position
	-- Perto e médio contam do foco da câmera (o jogador, ou o alvo da cena),
	-- não do olho: com a câmera a 15-20 studs do jogador, o raio de 40 dos
	-- completos ficava em ~25 em volta dele (QA de tela: 15 de 183).
	local focus = camera.Focus.Position
	local list: { Entry } = {}
	for _, g in ghosts do
		local fromFocus = (g.pos - focus).Magnitude
		local fromEye = (g.pos - eye).Magnitude
		table.insert(list, { g = g, d = math.min(fromFocus, fromEye), eye = fromEye })
	end
	table.sort(list, function(a: Entry, b: Entry): boolean
		return a.d < b.d
	end)
	-- Menu de gráficos: menos bonecos completos e simples; a silhueta de
	-- longe fica igual, para ninguém sumir da loja.
	local quality = Quality.value("npcs")
	local capNear = math.floor(CAP_NEAR * scale * quality)
	local capMid = math.floor(CAP_MID * scale * quality)
	local capFar = math.floor(CAP_FAR * scale)
	local nearCount, midCount, farCount = 0, 0, 0
	local builtNear, builtMid, builtFar = 0, 0, 0
	for _, e in list do
		local g = e.g
		local want = 0
		if e.d <= NEAR and nearCount < capNear then
			want = 2
			nearCount += 1
		elseif e.d <= MID and midCount < capMid then
			want = 1
			midCount += 1
		elseif e.eye <= FAR and farCount < capFar then
			want = 3
			farCount += 1
		end
		local body0 = g.body
		local have = if not body0 then 0 elseif body0.full then 2 elseif body0.dot then 3 else 1
		if want ~= have then
			if want == 2 and builtNear < BUILD_NEAR_PER_PASS then
				builtNear += 1
				local body = buildFull(g)
				if body then
					dropBody(g)
					g.body = body
					copyAttributes(g)
				elseif have == 0 and builtMid < BUILD_MID_PER_PASS then
					-- Molde ainda não chegou: fica com o simples.
					builtMid += 1
					g.body = buildSimple(g)
					copyAttributes(g)
				end
			elseif want == 1 and builtMid < BUILD_MID_PER_PASS then
				builtMid += 1
				dropBody(g)
				g.body = buildSimple(g)
				copyAttributes(g)
			elseif want == 3 and builtFar < BUILD_FAR_PER_PASS then
				builtFar += 1
				dropBody(g)
				g.body = buildDot(g)
			elseif want == 0 then
				dropBody(g)
			end
		end
	end
end

-- Para o medidor (PerfController): clientes, completos, simples e de longe.
function CrowdController.counts(): (number, number, number, number)
	local total, full, simple, far = 0, 0, 0, 0
	for _, g in ghosts do
		total += 1
		local body = g.body
		if body then
			if body.full then
				full += 1
			elseif body.dot then
				far += 1
			else
				simple += 1
			end
		end
	end
	return total, full, simple, far
end

function CrowdController.init()
	folder = Instance.new("Folder")
	folder.Name = "EmpireCrowdLocal"
	folder.Parent = Workspace
end

function CrowdController.start()
	for _, src in CollectionService:GetTagged(TAG) do
		trackGhost(src)
	end
	CollectionService:GetInstanceAddedSignal(TAG):Connect(trackGhost)
	CollectionService:GetInstanceRemovedSignal(TAG):Connect(untrack)
	RunService.Heartbeat:Connect(function()
		frameCount += 1
		step()
	end)
	local last = os.clock()
	while true do
		task.wait(LOD_EVERY)
		local now = os.clock()
		adapt(now - last)
		last = now
		pcall(levels)
	end
end

return CrowdController
