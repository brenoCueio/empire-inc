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

local CustomerVisuals = {}

export type Points = {
	street: Vector3,
	outside: Vector3,
	inside: Vector3,
	shelves: { [string]: Vector3 },
	lanes: { Vector3 },
	cashiers: { Vector3 },
}

type Npc = {
	model: Model,
	humanoid: Humanoid,
	token: number,
	walking: boolean,
	lastWalk: number,
}

export type Context = {
	folder: Folder,
	npcs: { [any]: Npc },
	points: Points?,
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
	return { folder = folder, npcs = {}, points = nil }
end

function CustomerVisuals.setPoints(ctx: Context, points: Points?)
	ctx.points = points
end

local function pick<T>(list: { T }, rng: Random): T
	return list[rng:NextInteger(1, #list)]
end

local function walk(npc: Npc, targets: { Vector3 }, onDone: (() -> ())?)
	npc.token += 1
	npc.walking = true
	npc.lastWalk = os.clock()
	local token = npc.token
	task.spawn(function()
		for _, target in targets do
			if npc.token ~= token or not npc.model.Parent then
				return
			end
			local root = npc.model.PrimaryPart
			if not root then
				if npc.token == token then
					npc.walking = false
				end
				return
			end
			local waypoints: { Vector3 } = { target }
			if PathfindingService then
				local ok = pcall(function()
					local path = (PathfindingService :: PathfindingService):CreatePath({
						AgentRadius = 1.6,
						AgentHeight = 5,
						AgentCanJump = false,
					})
					path:ComputeAsync(root.Position, target)
					if path.Status == Enum.PathStatus.Success then
						waypoints = {}
						for _, w in path:GetWaypoints() do
							table.insert(waypoints, w.Position)
						end
					end
				end)
				if not ok then
					waypoints = { target }
				end
			end
			for _, point in waypoints do
				if npc.token ~= token or not npc.model.Parent then
					return
				end
				local finished = false
				local reached = false
				local conn = npc.humanoid.MoveToFinished:Connect(function(ok)
					finished = true
					reached = ok
				end)
				npc.humanoid:MoveTo(point)
				local started = os.clock()
				while not finished and os.clock() - started < 6 and npc.token == token do
					task.wait(0.1)
				end
				conn:Disconnect()
				if npc.token ~= token then
					return
				end
				if not reached and (root.Position - point).Magnitude > 5 then
					npc.walking = false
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
			if onDone then
				onDone()
			end
		end
	end)
end

function CustomerVisuals.spawn(ctx: Context, id: number)
	local points = ctx.points
	if not supported or not points then
		return
	end
	task.spawn(function()
		local rng = Random.new(id * 7919)
		local ok, model = pcall(function()
			local desc = Instance.new("HumanoidDescription")
			local skin = pick(SKIN, rng)
			desc.HeadColor, desc.LeftArmColor, desc.RightArmColor = skin, skin, skin
			local pants = pick(CLOTHES, rng)
			desc.LeftLegColor, desc.RightLegColor = pants, pants
			desc.TorsoColor = pick(CLOTHES, rng)
			return (Players :: any):CreateHumanoidModelFromDescription(
				desc,
				Enum.HumanoidRigType.R15
			)
		end)
		if not ok or not model or not ctx.folder.Parent then
			return
		end
		local npcModel = model :: Model
		npcModel.Name = `Cliente{id}`
		local humanoid = npcModel:FindFirstChildOfClass("Humanoid") :: Humanoid
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.WalkSpeed = rng:NextNumber(9, 12)
		npcModel:PivotTo(
			CFrame.new(points.street + Vector3.new(rng:NextNumber(-3, 3), 3, rng:NextNumber(-3, 3)))
		)
		prepareNpc(npcModel)
		npcModel.Parent = ctx.folder
		local root = npcModel.PrimaryPart
		if root then
			pcall(function()
				root:SetNetworkOwner(nil)
			end)
		end
		local npc = {
			model = npcModel,
			humanoid = humanoid,
			token = 0,
			walking = false,
			lastWalk = -math.huge,
		}
		ctx.npcs[id] = npc
		walk(npc, { points.outside, points.inside })
	end)
end

function CustomerVisuals.shop(ctx: Context, id: number, shelves: { string })
	local npc, points = ctx.npcs[id], ctx.points
	if not npc or not points then
		return
	end
	local targets = {}
	for _, pid in shelves do
		local p = points.shelves[pid]
		if p then
			table.insert(targets, p)
		end
	end
	if #targets > 0 then
		walk(npc, targets)
	end
end

function CustomerVisuals.queue(ctx: Context, id: number, position: number)
	local npc, points = ctx.npcs[id], ctx.points
	if not npc or not points or #points.lanes == 0 then
		return
	end
	local lane = points.lanes[1 + (position - 1) % #points.lanes]
	local behind = math.floor((position - 1) / #points.lanes) + 1
	local away = (points.inside - lane)
	local dir = if away.Magnitude > 0.1 then away.Unit else Vector3.new(0, 0, 1)
	walk(npc, { lane + dir * (2.6 * behind) })
end

function CustomerVisuals.pay(ctx: Context, id: number, lane: number)
	local npc, points = ctx.npcs[id], ctx.points
	if not npc or not points or #points.lanes == 0 then
		return
	end
	walk(npc, { points.lanes[1 + (lane - 1) % #points.lanes] })
end

function CustomerVisuals.leave(ctx: Context, id: number)
	local npc, points = ctx.npcs[id], ctx.points
	if not npc or not points then
		return
	end
	walk(npc, { points.inside, points.outside, points.street }, function()
		CustomerVisuals.remove(ctx, id)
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
}

-- Funcionário: uniforme da função, nome em cima e anda pela empresa.
function CustomerVisuals.spawnWorker(
	ctx: Context,
	key: string,
	role: string,
	label: string,
	at: Vector3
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
	local humanoid = npcModel:FindFirstChildOfClass("Humanoid") :: Humanoid
	humanoid.DisplayName = label
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.Viewer
	humanoid.NameDisplayDistance = 40
	humanoid.WalkSpeed = 12
	npcModel:PivotTo(CFrame.new(at + Vector3.new(0, 3, 0)))
	prepareNpc(npcModel)
	npcModel.Parent = ctx.folder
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
	}
end

function CustomerVisuals.has(ctx: Context, key: any): boolean
	return ctx.npcs[key] ~= nil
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

function CustomerVisuals.destroy(ctx: Context)
	for id in ctx.npcs do
		CustomerVisuals.remove(ctx, id)
	end
	ctx.folder:Destroy()
end

return CustomerVisuals
