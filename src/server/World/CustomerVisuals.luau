--!strict
--[[
	CustomerVisuals: o lado VISÍVEL dos clientes da loja (V0.3).

	A regra do jogo (quem compra o quê, quando paga) está em ShopLogic e roda
	sem depender destes bonecos. Aqui cada cliente vira um personagem R15 que
	anda até a porta, as prateleiras, a fila do caixa e a saída, usando
	PathfindingService (com MoveTo direto como plano B). Se o boneco travar,
	nada muda na economia: ele só some ao sair.

	Sem as APIs do Roblox (testes no Lune), tudo vira operação vazia.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NpcStyle = require(ReplicatedStorage.Shared.Logic.NpcStyle)
local UniformLogic = require(ReplicatedStorage.Shared.Logic.UniformLogic)
local Sounds = require(ReplicatedStorage.Shared.Config.Sounds)
local NpcBody = require(ReplicatedStorage.Shared.Build.NpcBody)
local CrowdPath = require(ReplicatedStorage.Shared.Logic.CrowdPath)
local RouteJoin = require(ReplicatedStorage.Shared.Logic.RouteJoin)
local NavLogic = require(ReplicatedStorage.Shared.Logic.NavLogic)

local rgb = NpcBody.rgb
local attach = NpcBody.attach
local dress = NpcBody.dress

local CustomerVisuals = {}

-- QA 0ac: bonecos tropeçavam (em carros, caixas, degraus) e ficavam
-- deitados no chão. NPC nunca cai nem vira boneco de pano.
local function steady(humanoid: Humanoid)
	pcall(function()
		humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.PlatformStanding, false)
		-- Lotação maior (roteiro 0bn): estados que um NPC nunca usa saem da
		-- máquina de estados, e o corpo não dispara toque nem entra em raio.
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Swimming, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Flying, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
		humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
	end)
	local body = humanoid.Parent
	if body then
		for _, p in body:GetDescendants() do
			if p:IsA("BasePart") then
				p.CanTouch = false
				p.CanQuery = false
			end
		end
	end
end

local function animate(humanoid: Humanoid)
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local function track(id: number, priority: Enum.AnimationPriority)
		local clip = Instance.new("Animation")
		clip.AnimationId = `rbxassetid://{id}`
		local motion = animator:LoadAnimation(clip)
		motion.Looped = true
		motion.Priority = priority
		return motion
	end
	local idle = track(Sounds.ANIMATIONS.idle, Enum.AnimationPriority.Idle)
	local stride = track(Sounds.ANIMATIONS.walk, Enum.AnimationPriority.Movement)
	idle:Play(0.2)
	-- Sentado à mesa (atributo Pose = "sit", animação de sentar do Roblox).
	local body = humanoid.Parent
	local seat = if Sounds.ANIMATIONS.sit ~= 0
		then track(Sounds.ANIMATIONS.sit, Enum.AnimationPriority.Action)
		else nil
	-- Gestos com animação do Roblox (tchau): toca uma vez quando muda o GestureAt.
	if body then
		local clips: { [string]: AnimationTrack } = {}
		body:GetAttributeChangedSignal("GestureAt"):Connect(function()
			local gesture = body:GetAttribute("Gesture")
			local id = type(gesture) == "string" and (Sounds.ANIMATIONS :: any)[gesture]
			if type(id) == "number" and id ~= 0 then
				local clip = clips[gesture :: string]
				if not clip then
					clip = track(id, Enum.AnimationPriority.Action)
					clip.Looped = false
					clips[gesture :: string] = clip
				end
				clip:Play(0.15)
			end
		end)
	end
	if body and seat then
		body:GetAttributeChangedSignal("Pose"):Connect(function()
			if body:GetAttribute("Pose") == "sit" then
				seat:Play(0.25)
			else
				seat:Stop(0.25)
			end
		end)
	end
	humanoid.Running:Connect(function(speed)
		if speed > 0.6 then
			if not stride.IsPlaying then
				stride:Play(0.16)
			end
			stride:AdjustSpeed(math.clamp(speed / 12, 0.55, 1.7))
		elseif stride.IsPlaying then
			stride:Stop(0.18)
		end
	end)
end

export type Points = {
	street: Vector3,
	outside: Vector3,
	inside: Vector3,
	shelves: { [string]: Vector3 },
	lanes: { Vector3 },
	cashiers: { Vector3 },
	-- Item de cada caixa (mesma ordem de lanes), para o desenho do caixa.
	lanePids: { string }?,
	-- Frente de cada caixa (para onde a fila cresce), mesma ordem de lanes.
	laneDirs: { Vector3 }?,
	-- Frente de cada prateleira (para fora) e lado da porta: espalham os
	-- clientes para não ficarem todos no mesmo ponto.
	faces: { [string]: Vector3 }?,
	doorSide: Vector3?,
}

-- C2: cliente só-dados. O servidor guarda o trecho atual (pontos, início e
-- velocidade) e o aparelho de cada jogador desenha o boneco (CrowdController).
type Ghost = {
	points: { CrowdPath.Point },
	speed: number,
	t0: number,
	moving: boolean,
	pos: Vector3,
}

type Npc = {
	model: Model,
	humanoid: Humanoid?,
	ghost: Ghost?,
	pickPause: number?,
	token: number,
	walking: boolean,
	stood: CFrame?, -- onde estava antes de sentar numa peça (sitOn)
	lastWalk: number,
	lastProgress: number?,
	reached: boolean?,
	-- Rota em células (AccessService.route) quando o PathfindingService
	-- não acha caminho: "customer" ou "staff".
	who: string?,
	reserve: ((from: Vector3, to: Vector3, who: string) -> { Vector3 }?)?,
}

export type Context = {
	folder: Folder,
	npcs: { [any]: Npc },
	points: Points?,
	cars: { [number]: any },
	busy: { [string]: boolean },
	-- Cena de compra única (Modo de teste): cliente mais lento e pausas
	-- maiores em cada prateleira, para cada momento sair numa captura.
	walkSpeed: number?,
	pickPause: number?,
	-- A câmera da cena acompanha o cliente marcado com o atributo Solo.
	solo: boolean?,
	-- C2: clientes novos viram só dados e cada aparelho desenha o boneco.
	ghosts: boolean?,
	-- Rota de reserva pela grade do Diagnóstico (ShopService liga).
	reserve: ((from: Vector3, to: Vector3, who: string) -> { Vector3 }?)?,
}

local PathfindingService: PathfindingService? = nil
pcall(function()
	PathfindingService = game:GetService("PathfindingService")
end)

local SKIN = {
	Color3.fromRGB(255, 220, 177),
	Color3.fromRGB(234, 184, 146),
	Color3.fromRGB(198, 134, 66),
	Color3.fromRGB(141, 85, 36),
	Color3.fromRGB(90, 56, 37),
}
local CLOTHES = {
	Color3.fromRGB(52, 101, 164),
	Color3.fromRGB(204, 62, 62),
	Color3.fromRGB(70, 150, 90),
	Color3.fromRGB(240, 190, 60),
	Color3.fromRGB(120, 80, 160),
	Color3.fromRGB(60, 60, 70),
	Color3.fromRGB(230, 230, 230),
}

-- Uniforme da função (13.6): cor do corpo, peças (UniformLogic.parts) e
-- crachá com símbolo. Refeito por inteiro quando o jogador muda.
local function wearUniform(model: Model, role: string, spec: UniformLogic.Spec)
	for _, d in model:GetChildren() do
		if d:IsA("BasePart") and string.sub(d.Name, 1, 3) == "Uni" then
			d:Destroy()
		end
	end
	local shirt, legs = UniformLogic.body(spec)
	for _, name in { "UpperTorso", "LowerTorso", "LeftUpperArm", "RightUpperArm" } do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.Color = rgb(if name == "LowerTorso" then legs else shirt)
		end
	end
	for _, name in { "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg" } do
		local p = model:FindFirstChild(name)
		if p and p:IsA("BasePart") then
			p.Color = rgb(legs)
		end
	end
	for _, piece in UniformLogic.parts(spec, role) do
		local o = piece.offset
		local offset = CFrame.new(o[1], o[2], o[3])
		if piece.angle then
			offset *= CFrame.Angles(0, 0, math.rad(piece.angle))
		end
		local z = piece.size
		local p = attach(
			model,
			piece.anchor,
			piece.name,
			Vector3.new(z[1], z[2], z[3]),
			offset,
			rgb(piece.color),
			Enum.Material.Fabric
		)
		if p and piece.shape then
			p.Shape = (Enum.PartType :: any)[piece.shape]
		end
		if p and piece.brand then
			-- Ponto de marca: cada aparelho decide qual mostrar (BrandController).
			p:SetAttribute("Brand", piece.brand)
			p:SetAttribute("BrandFace", "Front")
			p:AddTag("EmpireBrand")
		end
	end
end

local supported = (Players :: any).CreateHumanoidModelFromDescription ~= nil
	and PathfindingService ~= nil
	and (Enum :: any).HumanoidRigType ~= nil

-- NPCs não empilham nem bloqueiam a passagem uns dos outros. Ainda colidem
-- com o chão e as paredes. O servidor controla a física.
local NPC_GROUP = "EmpireNPC"
local groupReady = false
local function prepareNpc(model: Model)
	if not groupReady then
		local ok = pcall(function()
			local physics = game:GetService("PhysicsService")
			if not physics:IsCollisionGroupRegistered(NPC_GROUP) then
				physics:RegisterCollisionGroup(NPC_GROUP)
			end
			physics:CollisionGroupSetCollidable(NPC_GROUP, NPC_GROUP, false)
		end)
		groupReady = ok
	end
	-- As portas automáticas (cliente) abrem para quem tem esta marca.
	if model.PrimaryPart then
		model.PrimaryPart:AddTag("EmpireWalker")
	end
	if groupReady then
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				part.CollisionGroup = NPC_GROUP
			end
		end
	end
end

function CustomerVisuals.new(parent: Instance): Context
	local folder = Instance.new("Folder")
	folder.Name = "Customers"
	folder.Parent = parent
	return { folder = folder, npcs = {}, points = nil, cars = {}, busy = {} }
end

function CustomerVisuals.setPoints(ctx: Context, points: Points?)
	ctx.points = points
end

-- Folga do caminho: tenta primeiro a maior (o corpo do R15 passa raspando
-- em vãos de 3 studs), e cai para a menor só se não houver outra rota, para
-- portas simples continuarem valendo. attempt > 1 = replanejamento após travar.
local PATH_RADII = { 2.2, 1.6 }
-- Rodada 15:40: replanejar com folga MAIOR nunca cabia nos corredores de uma
-- célula (4 studs) e todo boneco que travava desistia. Agora diminui.
local REPLAN_RADII = { 1.6, 1.2 }
-- Ponto de uso dentro de um objeto: tenta pontos livres a esta distância.
local ALT_RADII = { 2.5, 4.5 }
-- Caminho sem saída fica guardado alguns segundos (não refaz 20 cálculos
-- para cada cliente que pede o mesmo ponto bloqueado).
local BLOCKED_SECONDS = 8
local blockedCache: { [string]: number } = {}

-- Caminhos repetidos (porta -> prateleira -> caixa) são reaproveitados por
-- alguns segundos: com 30-40 clientes o ComputeAsync era o maior custo.
local PATH_CACHE_SECONDS = 20
local pathCache: { [string]: { points: { Vector3 }, at: number } } = {}
local pathCacheSize = 0

local function cacheKey(from: Vector3, target: Vector3): string
	return string.format(
		"%d,%d,%d>%d,%d,%d",
		math.round(from.X),
		math.round(from.Y / 4),
		math.round(from.Z),
		math.round(target.X),
		math.round(target.Y / 4),
		math.round(target.Z)
	)
end

local computePath: (Vector3, Vector3, number) -> ({ Vector3 }, boolean)

-- Contadores de desempenho (medidor: "custo:"). Teste de tela ef2467b: de 43
-- para 59 clientes o cliente caiu de 44 para 13 fps; separa o que cresce.
local perf = { paths = 0, hits = 0, waits = 0, spawns = 0 }
function CustomerVisuals.perfTake(): { paths: number, hits: number, waits: number, spawns: number }
	local out = table.clone(perf)
	perf.paths, perf.hits, perf.waits, perf.spawns = 0, 0, 0, 0
	return out
end

-- C2 (docs/CROWD_SCALE_PLAN.md): os picos do 0bn vinham de rajadas. Criar
-- bonecos fica em fila (um a cada SPAWN_GAP s) e no máximo PATH_SLOTS rotas
-- são calculadas ao mesmo tempo; o resto espera alguns quadros.
local SPAWN_GAP = 0.12
local PATH_SLOTS = 3
-- Lugares em fila reta na frente de cada caixa (2,6 studs cada).
local QUEUE_DEPTH = 3
local nextSpawnAt = 0
local pathsBusy = 0

local function serverNow(): number
	local ok, t = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return if ok and type(t) == "number" then t else os.clock()
end

-- Onde o cliente está agora (boneco do servidor ou trecho interpolado).
local function where(npc: Npc): Vector3?
	local g = npc.ghost
	if g then
		if g.moving then
			local x, y, z = CrowdPath.at(g.points, g.speed, os.clock() - g.t0)
			return Vector3.new(x, y, z)
		end
		return g.pos
	end
	local root = npc.model.PrimaryPart
	return root and root.Position
end

-- Molde R15 que o aparelho copia para desenhar os clientes de perto (o
-- aparelho não pode criar boneco a partir de HumanoidDescription). Sem
-- scripts: só peças, juntas e o Humanoid.
local rigReady = false
local function ensureRig()
	if rigReady or not supported then
		return
	end
	rigReady = true
	task.spawn(function()
		local ok, rig = pcall(function()
			local desc = Instance.new("HumanoidDescription")
			return (Players :: any):CreateHumanoidModelFromDescription(
				desc,
				Enum.HumanoidRigType.R15
			)
		end)
		if not ok or not rig then
			rigReady = false
			return
		end
		local model = rig :: Model
		for _, d in model:GetDescendants() do
			if d:IsA("LuaSourceContainer") or d:IsA("BodyColors") then
				d:Destroy()
			end
		end
		model.Name = "EmpireCrowdRig"
		model.Parent = ReplicatedStorage
	end)
end

local function spawnSlot()
	perf.spawns += 1
	local now = os.clock()
	local at = math.max(now, nextSpawnAt)
	nextSpawnAt = at + SPAWN_GAP
	if at > now then
		task.wait(at - now)
	end
end

local function planPath(from: Vector3, target: Vector3, attempt: number): ({ Vector3 }, boolean)
	if attempt > 1 then
		return computePath(from, target, attempt)
	end
	local key = cacheKey(from, target)
	local hit = pathCache[key]
	local now = os.clock()
	if hit and now - hit.at < PATH_CACHE_SECONDS then
		perf.hits += 1
		local copy = table.clone(hit.points)
		-- Caminho que terminou num ponto livre ao lado (alvo ocupado) fica como está.
		if (copy[#copy] - target).Magnitude < 2 then
			copy[#copy] = target
		end
		return copy, false
	end
	local points, blocked = computePath(from, target, attempt)
	if not blocked and #points > 1 then
		if pathCacheSize > 400 then
			table.clear(pathCache)
			pathCacheSize = 0
		end
		if not hit then
			pathCacheSize += 1
		end
		pathCache[key] = { points = points, at = now }
	end
	return points, blocked
end

local function tryPath(from: Vector3, target: Vector3, radius: number): ({ Vector3 }?, boolean)
	local points: { Vector3 }? = nil
	local ok = pcall(function()
		local path = (PathfindingService :: PathfindingService):CreatePath({
			AgentRadius = radius,
			AgentHeight = 5,
			AgentCanJump = false,
		})
		perf.paths += 1
		path:ComputeAsync(from, target)
		if path.Status == Enum.PathStatus.Success then
			local list = {}
			for _, w in path:GetWaypoints() do
				table.insert(list, w.Position)
			end
			points = list
		end
	end)
	return points, ok
end

computePath = function(from: Vector3, target: Vector3, attempt: number): ({ Vector3 }, boolean)
	if not PathfindingService then
		return { target }, false
	end
	local key = cacheKey(from, target)
	local until_ = blockedCache[key]
	if until_ and os.clock() < until_ then
		return { target }, true
	end
	local radii = if attempt <= 1
		then PATH_RADII
		else { REPLAN_RADII[math.min(attempt - 1, #REPLAN_RADII)] }
	while pathsBusy >= PATH_SLOTS do
		perf.waits += 1
		task.wait()
	end
	pathsBusy += 1
	for _, radius in radii do
		local points, ok = tryPath(from, target, radius)
		if points then
			pathsBusy -= 1
			return points, false
		end
		if not ok then
			-- Serviço indisponível (servidor de teste): vai reto, sem marcar bloqueio.
			pathsBusy -= 1
			return { target }, false
		end
	end
	-- O ponto pode estar dentro de um objeto (prateleira encostada, fila
	-- caindo numa gôndola): tenta pontos livres em volta, a começar pelo lado
	-- de quem chega, antes de dizer que não há caminho.
	local small = REPLAN_RADII[1]
	for _, alt in NavLogic.around(target.X, target.Z, ALT_RADII, from.X, from.Z) do
		local points = tryPath(from, Vector3.new(alt.x, target.Y, alt.z), small)
		if points then
			pathsBusy -= 1
			return points, false
		end
	end
	pathsBusy -= 1
	if blockedCache[key] == nil then
		-- Limpeza simples: a tabela só guarda bloqueios recentes.
		local n = 0
		for k, t in blockedCache do
			n += 1
			if t < os.clock() then
				blockedCache[k] = nil
			end
		end
		if n > 300 then
			table.clear(blockedCache)
		end
	end
	blockedCache[key] = os.clock() + BLOCKED_SECONDS
	return { target }, true
end

-- Sem caminho pelo PathfindingService: tenta a rota em células do
-- Diagnóstico (mesma grade que diz se o objeto tem acesso).
local function viaReserve(npc: Npc, from: Vector3, target: Vector3): { Vector3 }?
	local reserve = npc.reserve
	if not reserve then
		return nil
	end
	local ok, list = pcall(reserve, from, target, npc.who or "customer")
	if ok and list and #list > 0 then
		return list
	end
	return nil
end

-- C2: o mesmo passeio de walk(), sem física. Para cada alvo calcula o
-- caminho, publica o trecho no modelo-dado (Path, PathAt, Speed) e espera o
-- tempo do trecho. Caminho bloqueado = mesma desistência do boneco.
local function walkGhost(
	npc: Npc,
	g: Ghost,
	targets: { Vector3 },
	onDone: (() -> ())?,
	onEach: ((number) -> ())?
)
	npc.token += 1
	npc.walking = true
	npc.reached = nil
	npc.lastWalk = os.clock()
	npc.lastProgress = os.clock()
	local token = npc.token
	local model = npc.model
	local function alive(): boolean
		return npc.token == token and model.Parent ~= nil
	end
	task.spawn(function()
		for step, target in targets do
			if not alive() then
				return
			end
			if step > 1 and onEach then
				pcall(onEach :: (number) -> (), step - 1)
				task.wait(npc.pickPause or 0.8)
				if not alive() then
					return
				end
			end
			local from = where(npc) or target
			g.pos, g.moving = from, false
			local waypoints, pathless = planPath(from, target, 1)
			if pathless then
				local alt = viaReserve(npc, from, target)
				if alt then
					waypoints, pathless = alt, false
				end
			end
			if not alive() then
				return
			end
			if pathless then
				npc.walking = false
				npc.reached = false
				if onDone then
					onDone()
				end
				return
			end
			local raw: { CrowdPath.Point } = { { x = from.X, y = from.Y, z = from.Z } }
			for _, w in waypoints do
				table.insert(raw, { x = w.X, y = w.Y, z = w.Z })
			end
			-- O aparelho recebe o texto: o servidor usa os mesmos pontos.
			local text = CrowdPath.encode(raw)
			g.points = CrowdPath.decode(text)
			g.t0, g.moving = os.clock(), true
			pcall(function()
				model:SetAttribute("Path", text)
				model:SetAttribute("PathAt", serverNow())
			end)
			local finish = g.t0 + CrowdPath.duration(g.points, g.speed)
			while os.clock() < finish do
				task.wait(math.min(1, finish - os.clock()))
				if not alive() then
					return
				end
				npc.lastProgress = os.clock()
			end
			local last = g.points[#g.points]
			g.pos = if last then Vector3.new(last.x, last.y, last.z) else target
			g.moving = false
		end
		if npc.token == token then
			npc.walking = false
			npc.reached = true
			if onEach then
				pcall(onEach :: (number) -> (), #targets)
			end
			if onDone then
				onDone()
			end
		end
	end)
end

local function walk(npc: Npc, targets: { Vector3 }, onDone: (() -> ())?, onEach: ((number) -> ())?)
	-- Levantou: anda de pé (a pose sentada é só parado, ver CustomerVisuals.pose).
	if npc.model:GetAttribute("Pose") ~= nil then
		npc.model:SetAttribute("Pose", nil)
	end
	if npc.ghost then
		walkGhost(npc, npc.ghost, targets, onDone, onEach)
		return
	end
	local humanoid = npc.humanoid :: Humanoid
	npc.token += 1
	npc.walking = true
	npc.reached = nil
	npc.lastWalk = os.clock()
	npc.lastProgress = os.clock()
	local token = npc.token
	task.spawn(function()
		for step, target in targets do
			if npc.token ~= token or not npc.model.Parent then
				return
			end
			if step > 1 and onEach then
				-- Chegou ao alvo anterior (ex.: prateleira): só visual, nunca
				-- derruba a caminhada.
				pcall(onEach :: (number) -> (), step - 1)
				task.wait(npc.pickPause or 0.8)
				if npc.token ~= token or not npc.model.Parent then
					return
				end
			end
			local root = npc.model.PrimaryPart
			if not root then
				if npc.token == token then
					npc.walking = false
				end
				return
			end
			local waypoints, pathless = planPath(root.Position, target, 1)
			if pathless then
				local alt = viaReserve(npc, root.Position, target)
				if alt then
					waypoints, pathless = alt, false
				end
			end
			local replans = 0
			local index = 0
			while index < #waypoints do
				index += 1
				local point = waypoints[index]
				if npc.token ~= token or not npc.model.Parent then
					return
				end
				-- MoveTo do Roblox desiste sozinho depois de 8 s, e trechos retos
				-- longos (doca -> depósito pela frente) passam disso. Repete o
				-- comando enquanto o boneco estiver se aproximando; só desiste
				-- quando fica 6 s sem avançar (QA do PC: o estoquista parava na
				-- porta e voltava de mãos vazias).
				local reached = false
				local lastGap = (root.Position - point).Magnitude
				while npc.token == token do
					local finished = false
					local conn = humanoid.MoveToFinished:Connect(function(ok)
						finished = true
						reached = ok
					end)
					humanoid:MoveTo(point)
					local started = os.clock()
					while not finished and os.clock() - started < 6 and npc.token == token do
						task.wait(0.1)
					end
					conn:Disconnect()
					local gap = (root.Position - point).Magnitude
					if reached or gap <= 2 or gap > lastGap - 1 then
						break
					end
					lastGap = gap
					npc.lastProgress = os.clock()
				end
				if npc.token ~= token then
					return
				end
				npc.lastProgress = os.clock()
				-- Sem caminho (parede no meio), chegar "perto" não vale: o
				-- boneco parou encostado na parede do outro lado.
				local gap = (root.Position - point).Magnitude
				-- Travou no meio do caminho (passagem que a malha aceita mas o
				-- corpo não, ex.: letreiro perto da quina): recalcula daqui com
				-- folga maior, no máximo duas vezes, antes de desistir.
				if not reached and gap > 5 and not pathless and replans < 3 then
					replans += 1
					-- Recua um passo, meio de lado, antes de recalcular (sai da
					-- quina ou do ombro de outro boneco andando, sem teletransporte).
					local away = root.Position - point
					away = Vector3.new(away.X, 0, away.Z)
					if away.Magnitude > 0.1 then
						local side = Vector3.new(-away.Z, 0, away.X).Unit
						local sign = if npc.token % 2 == 0 then 1 else -1
						local back = root.Position + away.Unit * 2 + side * sign * 1.5
						local done = false
						local conn = humanoid.MoveToFinished:Connect(function()
							done = true
						end)
						humanoid:MoveTo(back)
						local t0 = os.clock()
						while not done and os.clock() - t0 < 1.5 and npc.token == token do
							task.wait(0.1)
						end
						conn:Disconnect()
						if npc.token ~= token then
							return
						end
					end
					local again, none = planPath(root.Position, target, replans + 1)
					if none then
						local alt = viaReserve(npc, root.Position, target)
						if alt then
							again, none = alt, false
						end
					end
					if not none then
						waypoints, index = again, 0
						continue
					end
				end
				if not reached and (gap > 5 or (pathless and gap > 2)) then
					npc.walking = false
					npc.reached = false
					-- Não deixa o funcionário andando eternamente para um ponto bloqueado.
					local box = npc.model:FindFirstChild("CarriedBox")
					if box then
						box:Destroy()
						npc.model:SetAttribute("Carrying", false)
					end
					if not string.match(npc.model.Name, "^staff_") and onDone then
						onDone()
					end
					return
				end
			end
		end
		if npc.token == token then
			npc.walking = false
			npc.reached = true
			if onEach then
				pcall(onEach :: (number) -> (), #targets)
			end
			if onDone then
				onDone()
			end
		end
	end)
end

-- A viagem visual não cria vendas. Uma reserva dura até o carro sair da vaga.
local function release(ctx: Context, id: number)
	local trip = ctx.cars[id]
	if trip then
		ctx.busy[trip.pid] = nil
		ctx.cars[id] = nil
		trip.model:Destroy()
	end
end

CustomerVisuals.releaseCar = release

-- Leva o carro pelos pontos. reverse: quantos trechos do começo vão de ré.
local function follow(trip, points: { Vector3 }, reverse: number)
	local pose = trip.pose
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		local ahead = if i - 1 <= reverse then a - b else b - a
		local target = CFrame.lookAt(b, b + ahead)
		local duration = (b - a).Magnitude / 16
		local start = os.clock()
		repeat
			if not trip.model.Parent then
				return
			end
			local alpha = math.min(1, (os.clock() - start) / duration)
			trip.model:PivotTo(pose:Lerp(target, alpha) * trip.offset)
			task.wait(1 / 30)
		until alpha >= 1
		pose = target
	end
	trip.pose = pose
end

local function drive(trip, back: boolean)
	if not back then
		follow(trip, trip.route, trip.backing or 0)
	elseif trip.out then
		-- Rampa de mão única: a volta é por outro caminho.
		follow(trip, trip.out.points, trip.out.reverse)
	else
		local points = {}
		for i = #trip.route, 1, -1 do
			table.insert(points, trip.route[i])
		end
		follow(trip, points, #points)
	end
end

-- out: saída própria (Parking exit), quando não é a entrada ao contrário.
-- truck: modelo do caminhão do fornecedor, no lugar do carro. Devolve os
-- segundos até a vaga, ou 0 e o motivo de não ter desenhado o carro.
local CAR_MODELS = { "vehicles.carB", "vehicles.carC", "vehicles.carD", "vehicles.carE" }
function CustomerVisuals.arrival(
	ctx: Context,
	id: number,
	pid: string,
	route: { Vector3 },
	out: { points: { Vector3 }, reverse: number }?,
	truck: any?
): (number, string?)
	if not supported then
		return 0, "servidor sem bonecos"
	elseif not ctx.points then
		return 0, "loja sem pontos de parada"
	elseif ctx.busy[pid] then
		return 0, `vaga {pid} ocupada`
	end
	local assets = require(game:GetService("ReplicatedStorage").Shared.Build.AssetLibrary)
	local pose = CFrame.lookAt(route[1], route[2])
	local car = Instance.new("Model")
	car.Name = `CustomerCar{id}`
	if truck then
		local ItemModel = require(game:GetService("ReplicatedStorage").Shared.Build.ItemModel)
		-- A frente dos modelos é +Z; a do trajeto, -Z.
		ItemModel.build({
			Instance = Instance,
			CFrame = CFrame,
			Vector3 = Vector3,
			Color3 = Color3,
			Enum = Enum,
		}, truck, 4, pose * CFrame.Angles(0, math.pi, 0)).Parent =
			car
	else
		-- Um modelo que falhe não tira o carro da rua: tenta os outros.
		local placed, why = false, {}
		for n = 0, #CAR_MODELS - 1 do
			local key = CAR_MODELS[(id + n) % #CAR_MODELS + 1]
			local ok, err = assets.place(key, pose, 4, car, 12)
			if ok then
				placed = true
				break
			end
			table.insert(why, `{key}: {err}`)
		end
		if not placed then
			car:Destroy()
			return 0, table.concat(why, "; ")
		end
	end
	for _, p in car:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
		end
	end
	-- Uma peça marcada basta para a cancela perceber o carro (DoorController).
	local body = car:FindFirstChildWhichIsA("BasePart", true)
	if body then
		body:AddTag("EmpireCustomerCar")
	end
	local trip = {
		model = car,
		pid = pid,
		route = route,
		out = out,
		pose = pose,
		offset = pose:ToObjectSpace(car:GetPivot()),
	}
	ctx.cars[id] = trip
	ctx.busy[pid] = true
	car.Parent = ctx.folder
	local seconds = 0
	for i = 2, #route do
		seconds += (route[i] - route[i - 1]).Magnitude / 16 + 0.06
	end
	return seconds
end

-- Posto: leva o carro até a bomba e de volta. A regra e os tempos são do
-- FuelLogic; sem carro desenhado, nada acontece aqui.
function CustomerVisuals.driveIn(ctx: Context, id: number)
	local trip = ctx.cars[id]
	if trip then
		task.spawn(drive, trip, false)
	end
end

function CustomerVisuals.driveOut(ctx: Context, id: number)
	local trip = ctx.cars[id]
	if trip then
		task.spawn(function()
			drive(trip, true)
			if ctx.cars[id] == trip then
				release(ctx, id)
			end
		end)
	end
end

-- Drive-thru: anda um trecho a partir de onde o carro está. last: some no fim.
-- A regra só pede o trecho seguinte depois do tempo do anterior; se o desenho
-- atrasar, espera o trecho acabar.
function CustomerVisuals.driveAlong(ctx: Context, id: number, points: { Vector3 }, last: boolean?)
	local trip = ctx.cars[id]
	if not trip then
		return
	end
	task.spawn(function()
		while trip.moving do
			task.wait(0.05)
			if ctx.cars[id] ~= trip then
				return
			end
		end
		trip.moving = true
		follow(trip, points, 0)
		trip.moving = false
		if last and ctx.cars[id] == trip then
			release(ctx, id)
		end
	end)
end

-- Saquinho do drive-thru (um por janela, `key`): espera no balcão enquanto o
-- carro chega. nil tira.
function CustomerVisuals.bag(ctx: Context, key: string, at: Vector3?)
	if not supported then
		return
	end
	local old = ctx.folder:FindFirstChild(key)
	if old then
		old:Destroy()
	end
	if not at then
		return
	end
	local model = Instance.new("Model")
	model.Name = key
	local function part(size: Vector3, y: number, color: Color3): BasePart
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.Size = size
		p.Color = color
		p.Material = Enum.Material.SmoothPlastic
		p.CFrame = CFrame.new(at + Vector3.new(0, y, 0))
		p.Parent = model
		return p
	end
	model.PrimaryPart = part(Vector3.new(1.3, 1.6, 1), 0, Color3.fromRGB(214, 168, 108))
	part(Vector3.new(1.34, 0.45, 1.04), 0.1, Color3.fromRGB(200, 50, 40))
	part(Vector3.new(0.7, 0.25, 0.16), 0.9, Color3.fromRGB(150, 108, 62))
	model.Parent = ctx.folder
end

-- Passa o saquinho do balcão para `to`, na janela do carro (por fora da
-- lataria), para um instante ali e some. Teste de tela 3c8d10b: entrando no
-- meio do carro em 1,2 s, ninguém via a entrega.
function CustomerVisuals.handBag(ctx: Context, key: string, from: Vector3, to: Vector3)
	if not supported then
		return
	end
	local bag = ctx.folder:FindFirstChild(key)
	if not bag then
		CustomerVisuals.bag(ctx, key, from)
		bag = ctx.folder:FindFirstChild(key)
	end
	-- Outro nome: a próxima sacola já pode aparecer no balcão.
	local model = bag :: Model
	model.Name = `{key}_out`
	task.spawn(function()
		local since = os.clock()
		local done = 0
		while done < 1 and model.Parent do
			done = math.min(1, (os.clock() - since) / 1.4)
			model:PivotTo(
				CFrame.new(from:Lerp(to, done) + Vector3.new(0, math.sin(done * math.pi) * 0.8, 0))
			)
			task.wait(1 / 30)
		end
		task.wait(0.6)
		model:Destroy()
	end)
end

-- Do posto para a loja: o mesmo carro sai da baia e vai para a vaga, e passa a
-- ser do cliente `to`. Devolve os segundos até a vaga (0 = sem carro).
function CustomerVisuals.moveCar(
	ctx: Context,
	from: number,
	to: number,
	pid: string,
	route: { Vector3 },
	out: { points: { Vector3 }, reverse: number }?
): number
	local old = ctx.cars[from]
	if not old or ctx.busy[pid] or ctx.cars[to] then
		return 0
	end
	local function flipped(points: { Vector3 }): { Vector3 }
		local list = {}
		for i = #points, 1, -1 do
			table.insert(list, points[i])
		end
		return list
	end
	local exit = if old.out then old.out.points else flipped(old.route)
	local path, backing = RouteJoin.join(exit, route)
	ctx.busy[old.pid] = nil
	ctx.cars[from] = nil
	ctx.busy[pid] = true
	old.model.Name = `CustomerCar{to}`
	ctx.cars[to] = {
		model = old.model,
		pid = pid,
		route = path,
		backing = backing,
		out = out or { points = flipped(route), reverse = #route },
		pose = old.pose,
		offset = old.offset,
	}
	local seconds = 0
	for i = 2, #path do
		seconds += (path[i] - path[i - 1]).Magnitude / 16 + 0.06
	end
	return seconds
end

function CustomerVisuals.carAt(ctx: Context, id: number): CFrame?
	local trip = ctx.cars[id]
	return trip and trip.pose
end

-- Mangueira da bomba até o carro (nil tira).
function CustomerVisuals.hose(ctx: Context, key: string, from: Vector3?, to: Vector3?)
	if not supported then
		return
	end
	local old = ctx.folder:FindFirstChild(key)
	if old then
		old:Destroy()
	end
	if not from or not to then
		return
	end
	local anchor = Instance.new("Part")
	anchor.Name = key
	anchor.Anchored = true
	anchor.CanCollide, anchor.CanTouch, anchor.CanQuery = false, false, false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.CFrame = CFrame.new(from)
	-- A curva sai e chega por baixo: eixo X para o chão numa ponta, para cima
	-- na outra.
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.CFrame = CFrame.Angles(0, 0, -math.pi / 2)
	b.CFrame = CFrame.new(to - from) * CFrame.Angles(0, 0, math.pi / 2)
	a.Parent, b.Parent = anchor, anchor
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.CurveSize0, beam.CurveSize1 = 2, 2
	beam.Width0, beam.Width1 = 0.22, 0.22
	beam.FaceCamera = true
	beam.Color = ColorSequence.new(Color3.fromRGB(25, 25, 28))
	beam.Transparency = NumberSequence.new(0)
	beam.LightInfluence = 1
	beam.Segments = 16
	beam.Parent = anchor
	anchor.Parent = ctx.folder
end

-- Cena do Modo de teste: um carro vai até a vaga, espera e volta, sem cliente.
-- onEnd recebe quanto o carro subiu e a que altura da partida ele terminou, ou
-- nil se foi interrompido.
local DEMO_CAR = -1
function CustomerVisuals.demoCar(
	ctx: Context,
	pid: string,
	route: { Vector3 },
	out: { points: { Vector3 }, reverse: number }?,
	onEnd: (number?, number?) -> ()
): (boolean, string?)
	release(ctx, DEMO_CAR)
	local seconds, why = CustomerVisuals.arrival(ctx, DEMO_CAR, pid, route, out)
	if seconds == 0 then
		return false, why or "trajeto vazio"
	end
	local trip = ctx.cars[DEMO_CAR]
	local body = trip.model:FindFirstChildWhichIsA("BasePart", true)
	if body then
		body:SetAttribute("Solo", true) -- a câmera acompanha
	end
	-- Sempre no aparelho, mesmo longe do jogador.
	trip.model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	task.spawn(function()
		local y0 = trip.model:GetPivot().Position.Y
		drive(trip, false)
		local rise = trip.model:GetPivot().Position.Y - y0
		task.wait(4)
		if ctx.cars[DEMO_CAR] == trip then
			drive(trip, true)
			if ctx.cars[DEMO_CAR] == trip then
				local back = trip.model:GetPivot().Position.Y - y0
				release(ctx, DEMO_CAR)
				onEnd(rise, back)
				return
			end
		end
		onEnd(nil, nil)
	end)
	return true, nil
end

-- Rodada 15:40: todos entravam pelo mesmo ponto (amontoado na porta). Cada
-- cliente usa uma das cinco faixas da porta, fixa pelo número.
local function entryPath(points: Points, id: number): { Vector3 }
	local side = points.doorSide
	if not side then
		return { points.outside, points.inside }
	end
	local off = side * NavLogic.lateral(id, 1.8, 5)
	return { points.outside + off, points.inside + off }
end

function CustomerVisuals.spawn(ctx: Context, id: number)
	local points = ctx.points
	if not points or (not supported and not ctx.ghosts) then
		return
	end
	task.spawn(function()
		local trip = ctx.cars[id]
		if trip then
			drive(trip, false)
			if ctx.cars[id] ~= trip then
				return
			end
		end
		if ctx.ghosts then
			-- Sorteio fixo pela semente (sem Random: também roda nos testes do Lune).
			local function pick(k: number, lo: number, hi: number): number
				local v = math.sin(id * 12.9898 + k * 78.233) * 43758.5453
				return lo + (v - math.floor(v)) * (hi - lo)
			end
			local start = points.street + Vector3.new(pick(1, -3, 3), 0, pick(2, -3, 3))
			if trip then
				start = trip.pose.Position - trip.pose.LookVector * 6 + trip.pose.RightVector * 4
				trip.exit = start
			end
			local data = Instance.new("Model")
			data.Name = `Cliente{id}`
			pcall(function()
				data.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
			end)
			local speed = ctx.walkSpeed or pick(3, 9, 12)
			data:SetAttribute("Crowd", id)
			data:SetAttribute("Speed", speed)
			data:SetAttribute(
				"Path",
				CrowdPath.encode({ { x = start.X, y = start.Y, z = start.Z } })
			)
			data:SetAttribute("PathAt", serverNow())
			if ctx.solo then
				data:SetAttribute("Solo", true)
			end
			pcall(function()
				data:AddTag("EmpireCrowd")
			end)
			data.Parent = ctx.folder
			ensureRig()
			local npc: Npc = {
				model = data,
				ghost = { points = {}, speed = speed, t0 = os.clock(), moving = false, pos = start },
				pickPause = ctx.pickPause,
				token = 0,
				walking = false,
				lastWalk = -math.huge,
				lastProgress = nil,
				who = "customer",
				reserve = ctx.reserve,
			}
			ctx.npcs[id] = npc
			walk(npc, entryPath(points, id))
			return
		end
		spawnSlot()
		if not ctx.folder.Parent or ctx.cars[id] ~= trip then
			release(ctx, id)
			return
		end
		local rng = Random.new(id * 7919)
		local style = NpcStyle.pick(id)
		local ok, model = pcall(function()
			local desc = Instance.new("HumanoidDescription")
			local skin = rgb(style.skin)
			desc.HeadColor, desc.LeftArmColor, desc.RightArmColor = skin, skin, skin
			local pants = rgb(style.pants)
			desc.LeftLegColor, desc.RightLegColor = pants, pants
			desc.TorsoColor = rgb(style.shirt)
			desc.HeightScale = style.height
			desc.WidthScale = style.width
			return (Players :: any):CreateHumanoidModelFromDescription(
				desc,
				Enum.HumanoidRigType.R15
			)
		end)
		if not ok or not model or not ctx.folder.Parent or ctx.cars[id] ~= trip then
			release(ctx, id)
			return
		end
		local npcModel = model :: Model
		npcModel.Name = `Cliente{id}`
		if ctx.solo then
			npcModel:SetAttribute("Solo", true)
		end
		pcall(dress, npcModel, style)
		local humanoid = npcModel:FindFirstChildOfClass("Humanoid") :: Humanoid
		steady(humanoid)
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.WalkSpeed = ctx.walkSpeed or rng:NextNumber(9, 12)
		local start = points.street + Vector3.new(rng:NextNumber(-3, 3), 0, rng:NextNumber(-3, 3))
		if trip then
			start = trip.pose.Position - trip.pose.LookVector * 6 + trip.pose.RightVector * 4
			trip.exit = start
		end
		npcModel:PivotTo(CFrame.new(start + Vector3.new(0, 3, 0)))
		prepareNpc(npcModel)
		npcModel.Parent = ctx.folder
		pcall(animate, humanoid)
		local root = npcModel.PrimaryPart
		if root then
			pcall(function()
				root:SetNetworkOwner(nil)
			end)
		end
		local npc: Npc = {
			model = npcModel,
			humanoid = humanoid,
			pickPause = ctx.pickPause,
			token = 0,
			walking = false,
			lastWalk = -math.huge,
			lastProgress = nil :: number?,
			who = "customer",
			reserve = ctx.reserve,
		}
		ctx.npcs[id] = npc
		walk(npc, entryPath(points, id))
	end)
end

-- Leva o cliente pelas prateleiras escolhidas; onDone quando termina (ou
-- desiste de um caminho bloqueado). Devolve false se não há boneco.
function CustomerVisuals.shop(
	ctx: Context,
	id: number,
	shelves: { string },
	onDone: (() -> ())?,
	onPick: ((string) -> ())?
): boolean
	local npc, points = ctx.npcs[id], ctx.points
	if not npc or not points then
		return false
	end
	local targets, pids = {}, {}
	local faces = points.faces
	for _, pid in shelves do
		local p = points.shelves[pid]
		if p then
			-- Cada cliente para numa parte da frente da prateleira (três
			-- posições), não todos no mesmo ponto.
			local face = faces and faces[pid]
			if face then
				p += Vector3.new(-face.Z, 0, face.X) * NavLogic.lateral(id, 1.2, 3)
			end
			table.insert(targets, p)
			table.insert(pids, pid)
		end
	end
	if #targets == 0 then
		return false
	end
	-- Em cada prateleira: estende o braço e põe o produto na cesta.
	walk(npc, targets, onDone, function(step)
		CustomerVisuals.gesture(ctx, id, "pick")
		if onPick and pids[step] then
			onPick(pids[step])
		end
	end)
	return true
end

-- Lugar na fila do caixa `lane` (mesma ordem de points.lanes), `behind` = 1
-- logo atrás de quem paga. O serviço chama de novo quando a fila anda.
function CustomerVisuals.queueAt(ctx: Context, id: number, lane: number, behind: number)
	local npc, points = ctx.npcs[id], ctx.points
	if not npc or not points or #points.lanes == 0 then
		return
	end
	local index = 1 + (lane - 1) % #points.lanes
	local at = points.lanes[index]
	local dirs = points.laneDirs
	local dir = dirs and dirs[index]
	if not dir then
		local away = (points.inside - at)
		dir = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
	end
	local d = dir :: Vector3
	-- Caixa de 3 células: 6 studs para cada lado do meio.
	local row, lateral = NavLogic.queueSlot(behind, QUEUE_DEPTH, 4.4)
	local side = Vector3.new(-d.Z, 0, d.X)
	walk(npc, { at + d * (2.6 * row) + side * lateral })
end

-- Compatível com o formato antigo (posição na fila geral).
function CustomerVisuals.queue(ctx: Context, id: number, position: number)
	local points = ctx.points
	if not points or #points.lanes == 0 then
		return
	end
	local n = #points.lanes
	CustomerVisuals.queueAt(ctx, id, 1 + (position - 1) % n, math.floor((position - 1) / n) + 1)
end

-- Leva o cliente ao balcão; onArrive quando chega (ou desiste de um caminho
-- bloqueado). Devolve false se não há boneco (o pagamento não espera).
function CustomerVisuals.pay(ctx: Context, id: number, lane: number, onArrive: (() -> ())?): boolean
	local npc, points = ctx.npcs[id], ctx.points
	if not npc or not points or #points.lanes == 0 then
		return false
	end
	walk(npc, { points.lanes[1 + (lane - 1) % #points.lanes] }, onArrive)
	return true
end

-- O último trajeto do boneco chegou ao destino? false = caminho bloqueado
-- (parede no meio); nil = sem boneco ou ainda andando.
function CustomerVisuals.reached(ctx: Context, id: number): boolean?
	local npc = ctx.npcs[id]
	return npc and npc.reached
end

-- Distância (studs, no plano) do boneco até o balcão da pista; nil sem boneco.
function CustomerVisuals.distanceToLane(ctx: Context, id: number, lane: number): number?
	local npc, points = ctx.npcs[id], ctx.points
	local at = npc and where(npc)
	if not at or not points or #points.lanes == 0 then
		return nil
	end
	local target = points.lanes[1 + (lane - 1) % #points.lanes]
	local d = at - target
	return Vector3.new(d.X, 0, d.Z).Magnitude
end

function CustomerVisuals.leave(ctx: Context, id: number)
	local npc, points = ctx.npcs[id], ctx.points
	if not npc or not points then
		return
	end
	local trip = ctx.cars[id]
	local goal = if trip then trip.exit else points.street
	local way = { points.inside, points.outside }
	-- Estacionamento pago: passa no totem antes de voltar ao carro.
	local meter = trip and trip.payAt and trip.payAt(points.outside)
	if meter then
		table.insert(way, meter)
	end
	table.insert(way, goal)
	walk(npc, way, function()
		CustomerVisuals.remove(ctx, id)
		if trip and ctx.cars[id] == trip then
			drive(trip, true)
			release(ctx, id)
		end
	end)
end

function CustomerVisuals.remove(ctx: Context, id: any)
	local npc = ctx.npcs[id]
	if npc then
		ctx.npcs[id] = nil
		npc.token += 1
		npc.model:Destroy()
	end
end

-- ------------------------------------------------------------ funcionários

local UNIFORM = {
	cashier = Color3.fromRGB(210, 60, 60),
	stocker = Color3.fromRGB(240, 150, 40),
	restocker = Color3.fromRGB(46, 140, 90),
	cleaner = Color3.fromRGB(60, 120, 200),
	mechanic = Color3.fromRGB(70, 74, 86),
	receptionist = Color3.fromRGB(235, 235, 230),
	seller = Color3.fromRGB(40, 44, 56),
	boxoffice = Color3.fromRGB(230, 110, 150),
	drivethru = Color3.fromRGB(200, 50, 40),
	attendant = Color3.fromRGB(210, 60, 60),
	stationmanager = Color3.fromRGB(210, 60, 60),
	baker = Color3.fromRGB(235, 235, 230),
	cupmaker = Color3.fromRGB(235, 235, 230),
}

-- Funcionário: uniforme da função, nome em cima e anda pela empresa.
function CustomerVisuals.spawnWorker(
	ctx: Context,
	key: string,
	role: string,
	label: string,
	at: Vector3,
	uniform: UniformLogic.Spec?
)
	if not supported or ctx.npcs[key] then
		return
	end
	local ok, model = pcall(function()
		local desc = Instance.new("HumanoidDescription")
		local skin = SKIN[1 + (#key * 7) % #SKIN]
		desc.HeadColor, desc.LeftArmColor, desc.RightArmColor = skin, skin, skin
		desc.TorsoColor = UNIFORM[role] or CLOTHES[1]
		desc.LeftLegColor, desc.RightLegColor =
			Color3.fromRGB(40, 44, 56), Color3.fromRGB(40, 44, 56)
		return (Players :: any):CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model or not ctx.folder.Parent then
		return
	end
	local npcModel = model :: Model
	npcModel.Name = key
	-- Uniforme da função (peça, cor, boné e crachá com símbolo).
	if UniformLogic.SYMBOLS[role] then
		pcall(wearUniform, npcModel, role, uniform or UniformLogic.get(nil, role))
	end
	local humanoid = npcModel:FindFirstChildOfClass("Humanoid") :: Humanoid
	steady(humanoid)
	humanoid.DisplayName = label
	-- Sem rótulo (cliente comum): nada sobre a cabeça. Nome vazio faria o
	-- Roblox mostrar o nome interno do modelo (bank_1...).
	humanoid.DisplayDistanceType = if label == ""
		then Enum.HumanoidDisplayDistanceType.None
		else Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.NameDisplayDistance = 40
	humanoid.WalkSpeed = 12
	npcModel:PivotTo(CFrame.new(at + Vector3.new(0, 3, 0)))
	prepareNpc(npcModel)
	npcModel.Parent = ctx.folder
	pcall(animate, humanoid)
	local root = npcModel.PrimaryPart
	if root then
		pcall(function()
			root:SetNetworkOwner(nil)
		end)
	end
	ctx.npcs[key] = {
		model = npcModel,
		humanoid = humanoid,
		token = 0,
		walking = false,
		lastWalk = -math.huge,
		lastProgress = nil :: number?,
		who = "staff",
		reserve = ctx.reserve,
	}
end

-- Troca o uniforme de um funcionário já em campo.
function CustomerVisuals.setUniform(ctx: Context, key: any, role: string, spec: UniformLogic.Spec)
	local npc = ctx.npcs[key]
	if npc then
		pcall(wearUniform, npc.model, role, spec)
	end
end

function CustomerVisuals.has(ctx: Context, key: any): boolean
	return ctx.npcs[key] ~= nil
end

-- Segundos desde o último avanço do boneco (trecho concluído ou aproximação).
function CustomerVisuals.stalledFor(ctx: Context, key: any): number
	local npc = ctx.npcs[key]
	if not npc then
		return math.huge
	end
	return os.clock() - (npc.lastProgress or npc.lastWalk)
end

-- Onde o boneco está agora (nil se não existe).
function CustomerVisuals.positionOf(ctx: Context, key: any): Vector3?
	local npc = ctx.npcs[key]
	return npc and where(npc)
end

function CustomerVisuals.isWalking(ctx: Context, key: any): boolean
	local npc = ctx.npcs[key]
	return npc ~= nil and npc.walking
end

-- Reposiciona um funcionário ocioso se o equipamento mudou, com pausa entre tentativas.
function CustomerVisuals.ensureAt(ctx: Context, key: any, position: Vector3)
	local npc = ctx.npcs[key]
	local root = npc and npc.model.PrimaryPart
	if not npc or not root or npc.walking or os.clock() - npc.lastWalk < 6 then
		return
	end
	local delta = root.Position - position
	if Vector2.new(delta.X, delta.Z).Magnitude > 3 or math.abs(delta.Y) > 6 then
		walk(npc, { position })
	end
end

function CustomerVisuals.walkTo(ctx: Context, key: any, targets: { Vector3 }, onDone: (() -> ())?)
	local npc = ctx.npcs[key]
	if npc then
		walk(npc, targets, onDone)
	end
end

-- Caixa nas mãos (peça presa na frente do peito) e braços à frente.
function CustomerVisuals.carry(ctx: Context, key: any, on: boolean)
	local npc = ctx.npcs[key]
	local root = npc and npc.model.PrimaryPart
	if not npc or not root then
		return
	end
	local old = npc.model:FindFirstChild("CarriedBox")
	if old then
		old:Destroy()
	end
	npc.model:SetAttribute("Carrying", on)
	if on then
		local box = Instance.new("Part")
		box.Name = "CarriedBox"
		box.Size = Vector3.new(2, 1.6, 1.8)
		box.Color = Color3.fromRGB(196, 150, 96)
		box.Material = Enum.Material.Cardboard
		box.CanCollide = false
		box.Massless = true
		box.CFrame = root.CFrame * CFrame.new(0, 0.2, -1.5)
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = box
		w.Parent = box
		box.Parent = npc.model
	end
end

-- Cesta de compras na mão do cliente (o cliente do jogador desenha a cesta
-- e os produtos, ver BasketController): nil = sem cesta; "" = cesta vazia;
-- "produto:unidades;..." = o que está dentro.
function CustomerVisuals.basket(ctx: Context, key: any, items: string?)
	local npc = ctx.npcs[key]
	if npc and npc.model.Parent then
		npc.model:SetAttribute("Basket", items)
	end
end

-- No caixa: tira os produtos da cesta e põe na esteira (a cesta fica vazia
-- na mão; o conteúdo vai para a sacola quando pagar).
function CustomerVisuals.unload(ctx: Context, key: any)
	local npc = ctx.npcs[key]
	if npc and npc.model.Parent then
		local items = npc.model:GetAttribute("Basket")
		if type(items) == "string" and items ~= "" then
			npc.model:SetAttribute("OnBelt", items)
			npc.model:SetAttribute("Basket", "")
		end
	end
end

-- Copo de açaí na mão (código de RecipeLogic.code); nil = sem copo. O aparelho
-- de quem olha monta as camadas (CupController).
function CustomerVisuals.cup(ctx: Context, key: any, code: string?)
	local npc = ctx.npcs[key]
	if npc and npc.model.Parent then
		npc.model:SetAttribute("Cup", code)
	end
end

-- Pagou: a cesta fica no caixa e o cliente sai com a sacola (o que estava
-- na cesta). Desistiu: larga a cesta e sai de mãos vazias.
-- `cups`: copos além do que vai na mão; seguem tampados na sacola da marca.
function CustomerVisuals.bag(ctx: Context, key: any, paid: boolean, cups: { string }?)
	local npc = ctx.npcs[key]
	if npc and npc.model.Parent then
		local items = npc.model:GetAttribute("OnBelt") or npc.model:GetAttribute("Basket")
		npc.model:SetAttribute("Basket", nil)
		npc.model:SetAttribute("OnBelt", nil)
		local has = type(items) == "string" and items ~= ""
		if not paid then
			CustomerVisuals.cup(ctx, key, nil)
		elseif has or npc.model:GetAttribute("Cup") == nil then
			npc.model:SetAttribute("Bag", if type(items) == "string" then items else "")
		elseif cups and #cups > 1 then
			npc.model:SetAttribute("Bag", "")
			npc.model:SetAttribute("BagCups", table.concat(cups, ";", 2))
		end
	end
end

-- Gesto curto (o cliente anima os braços por ~1 s): "pick" (cliente pega
-- da prateleira), "scan" (caixa passa
-- item), "make" (atendente monta o copo), "serve" (entrega), "stock" (repositor alcança a prateleira), "wipe" (faxineiro limpa).
function CustomerVisuals.gesture(ctx: Context, key: any, name: string)
	local npc = ctx.npcs[key]
	if npc and npc.model.Parent then
		-- Só visual: nunca derruba o passo da loja (pcall).
		pcall(function()
			npc.model:SetAttribute("Gesture", name)
			npc.model:SetAttribute("GestureAt", workspace:GetServerTimeNow())
		end)
	end
end

-- Pose parada: "sit" senta virado para `face` (o meio da mesa); nil levanta.
-- Andar de novo sempre levanta (walk limpa o atributo).
function CustomerVisuals.pose(ctx: Context, key: any, name: string?, face: Vector3?)
	local npc = ctx.npcs[key]
	if not npc or not npc.model.Parent then
		return
	end
	pcall(function()
		npc.model:SetAttribute("PoseFace", face)
		npc.model:SetAttribute("Pose", name)
		local root = npc.model.PrimaryPart
		if face and root and not npc.ghost then
			local flat = Vector3.new(face.X, root.Position.Y, face.Z)
			if (flat - root.Position).Magnitude > 0.1 then
				root.CFrame = CFrame.lookAt(root.Position, flat)
			end
		end
	end)
end

-- Senta na peça (poltrona de massagem), que fica a um passo de quem está em
-- pé na frente dela. cf = chão do assento, olhando para -Z local.
function CustomerVisuals.sitOn(ctx: Context, key: any, cf: CFrame)
	local npc = ctx.npcs[key]
	local root = npc and npc.model.PrimaryPart
	if not npc or not root or npc.ghost then
		return
	end
	npc.stood = root.CFrame
	root.Anchored = true
	root.CFrame = cf * CFrame.new(0, 3.2, 0)
	npc.model:SetAttribute("Pose", "sit")
end

-- Levanta: volta ao lugar de antes de sentar.
function CustomerVisuals.stand(ctx: Context, key: any)
	local npc = ctx.npcs[key]
	local root = npc and npc.model.PrimaryPart
	if npc and root and npc.stood then
		root.CFrame = npc.stood
		root.Anchored = false
		npc.stood = nil
		npc.model:SetAttribute("Pose", nil)
	end
end

-- Fala curta sobre a cabeça (ex.: motivo de sair sem comprar). O texto é
-- traduzido no cliente de quem olha: aqui vão só a chave e o produto.
function CustomerVisuals.say(
	ctx: Context,
	key: any,
	textKey: string,
	productId: string?,
	n: number?
)
	local npc = ctx.npcs[key]
	if npc and npc.model.Parent then
		pcall(function()
			npc.model:SetAttribute("Say", textKey)
			npc.model:SetAttribute("SayProduct", productId or "")
			npc.model:SetAttribute("SayN", n or 0)
			npc.model:SetAttribute("SayAt", workspace:GetServerTimeNow())
		end)
	end
end

function CustomerVisuals.destroy(ctx: Context)
	for id in ctx.cars do
		release(ctx, id)
	end
	for id in ctx.npcs do
		CustomerVisuals.remove(ctx, id)
	end
	ctx.folder:Destroy()
end

return CustomerVisuals
