--!strict
--[[
	VehicleService: picape de carga (V0.3b). Ver docs/V0.3_PLAN.md e
	Config/Vehicles.

	- CallVehicle(): a picape aparece na rua em frente ao terreno do jogador
	  (chamar de novo traz ela de volta). Uma por jogador.
	- LoadCargo(produto, caixas): no pátio do centro de distribuição, compra
	  pelo preço de tabela, pago do caixa da LOJA. O servidor confere posição
	  da picape e do jogador, espaço na caçamba e no depósito e o saldo.
	- UnloadCargo(): com a picape perto de uma doca da loja, as caixas vão para
	  o estoque (o que couber).
	- A carga fica no perfil (shop.cargo): sair do jogo não perde mercadoria.

	Física: o chassi é solto (não ancorado) e anda por um LinearVelocity no
	plano horizontal e um AngularVelocity no eixo Y; quem dirige é o cliente
	do dono (dono da rede enquanto está sentado). O servidor só deixa o dono
	sentar no banco do motorista e para a picape quando ele desce.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PromptText = require(ReplicatedStorage.Shared.Logic.PromptText)
local AssetLibrary = require(ReplicatedStorage.Shared.Build.AssetLibrary)
local ItemModel = require(ReplicatedStorage.Shared.Build.ItemModel)
local RBX =
	{ Instance = Instance, Vector3 = Vector3, CFrame = CFrame, Color3 = Color3, Enum = Enum }
local City = require(ReplicatedStorage.Shared.Config.City)
local ProfileSchema = require(script.Parent.Parent.Core.ProfileSchema)
local Infra = require(ReplicatedStorage.Shared.Config.Infra)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local StockLogic = require(ReplicatedStorage.Shared.Logic.StockLogic)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.ShopLogic)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local DriverLogic = require(ReplicatedStorage.Shared.Logic.DriverLogic)
local FleetLogic = require(ReplicatedStorage.Shared.Logic.FleetLogic)
local TiltLogic = require(ReplicatedStorage.Shared.Logic.TiltLogic)
local BuildService = require(script.Parent.BuildService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local ShopService = require(script.Parent.ShopService)
local StateService = require(script.Parent.StateService)

local VehicleService = {}

local ACCOUNT = "personal"
local CRATE = 1.8
local MAX_FORCE = 200_000
local MAX_TORQUE = 10_000_000

type Ride = {
	model: Model,
	chassis: BasePart,
	seat: BasePart,
	driven: boolean,
	nearDC: boolean,
	nearDock: boolean,
	dev: boolean?, -- cena da rampa
}
local rides: { [Player]: Ride } = {}
local lastCall: { [Player]: number } = {}
local folder: Folder

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

local function flat(a: Vector3, b: Vector3): number
	return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function loadingPoint(): Vector3
	return Vector3.new(Vehicles.LOADING.x, City.GROUND_Y, Vehicles.LOADING.z)
end

-- ------------------------------------------------------------ modelo

local function part(
	model: Model,
	name: string,
	size: Vector3,
	cf: CFrame,
	color: Color3,
	material: Enum.Material?,
	class: string?
): BasePart
	local p = Instance.new((class or "Part") :: any) :: BasePart
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.Massless = true
	p.Parent = model
	return p
end

local function weld(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0 = a
	w.Part1 = b
	w.Parent = b
end

-- Veículo ativo da frota (picape se o perfil ainda não tem frota).
local function activeVehicle(profile: any): Vehicles.Vehicle
	return FleetLogic.active(profile and profile.shop.fleet, Vehicles)
end

-- Monta o veículo com a frente em -Z local. `base` = centro no chão.
local function buildPickup(owner: Player, base: CFrame, PICKUP: Vehicles.Vehicle): Ride
	local model = Instance.new("Model")
	model.Name = `Pickup_{owner.UserId}`
	model:SetAttribute("Owner", owner.UserId)
	model:SetAttribute("OwnerName", owner.DisplayName)
	model:SetAttribute("VehicleId", PICKUP.id)
	model:SetAttribute("Capacity", PICKUP.capacity)
	pcall(function()
		model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	end)

	local W, L = PICKUP.size.w, PICKUP.size.l
	local rgb = PICKUP.paint or { 46, 104, 186 }
	local paint = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	local dark = Color3.fromRGB(30, 32, 38)
	local function at(x: number, y: number, z: number): CFrame
		return base * CFrame.new(x, y, z)
	end

	local chassis = part(model, "Chassis", Vector3.new(W, 1, L), at(0, 2.2, 0), dark)
	-- Portas de doca abrem quando o veículo chega perto (DoorController).
	pcall(function()
		chassis:AddTag("EmpireVehicle")
	end)
	chassis.Massless = false
	model.PrimaryPart = chassis

	-- Patins de apoio (esferas invisíveis sem atrito): sobem meio-fio e não
	-- capotam. As rodas visíveis são só enfeite.
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local x, z = c[1] * (W / 2 - 1), c[2] * (L / 2 - 2.5)
		local skid = part(model, "Skid", Vector3.new(2.4, 2.4, 2.4), at(x, 1.2, z), dark)
		local ball = skid :: Part
		ball.Shape = Enum.PartType.Ball
		skid.Transparency = 1
		skid.CanCollide = true
		skid.Massless = false
		pcall(function()
			skid.CustomPhysicalProperties = PhysicalProperties.new(0.7, 0, 0, 100, 1)
		end)
		if PICKUP.size.h > Infra.HEIGHT_BAR then
			pcall(function()
				skid.CollisionGroup = Infra.TRUCK_GROUP
			end)
		end
		weld(chassis, skid)
		local wheel = part(
			model,
			"Wheel",
			Vector3.new(1.2, 2.6, 2.6),
			at(c[1] * (W / 2 - 0.4), 1.3, z),
			Color3.fromRGB(24, 24, 24)
		)
		local cylinder = wheel :: Part
		cylinder.Shape = Enum.PartType.Cylinder
		weld(chassis, wheel)
	end

	local front = -L / 2
	local hood = part(model, "Hood", Vector3.new(W, 1.6, 3.4), at(0, 3.5, front + 1.7), paint)
	weld(chassis, hood)
	local cab = part(model, "Cab", Vector3.new(W, 3.4, 4.2), at(0, 4.4, front + 5.5), paint)
	weld(chassis, cab)
	local glass = part(
		model,
		"Windshield",
		Vector3.new(W - 0.6, 1.8, 0.2),
		at(0, 5.1, front + 3.35),
		Color3.fromRGB(150, 200, 230),
		Enum.Material.Glass
	)
	glass.Transparency = 0.4
	weld(chassis, glass)
	for _, side in { -1, 1 } do
		local light = part(
			model,
			"Headlight",
			Vector3.new(1, 0.6, 0.2),
			at(side * (W / 2 - 1), 3.6, front - 0.05),
			Color3.fromRGB(255, 250, 220),
			Enum.Material.Neon
		)
		weld(chassis, light)
	end

	local seat = part(
		model,
		"DriverSeat",
		Vector3.new(2, 1, 2),
		at(-1.2, 3.2, front + 5.6),
		dark,
		nil,
		"VehicleSeat"
	)
	seat.Transparency = 1
	seat.CanCollide = true
	seat:SetAttribute("Owner", owner.UserId)
	pcall(function()
		(seat :: any).HeadsUpDisplay = false
	end)
	weld(chassis, seat)

	-- Caçamba: piso e laterais.
	local bedZ = front + 7.6 + (L - 7.6) / 2
	local bedL = L - 7.6
	local floor = part(model, "Bed", Vector3.new(W, 0.4, bedL), at(0, 2.9, bedZ), dark)
	weld(chassis, floor)
	for _, side in { -1, 1 } do
		local wall = part(
			model,
			"BedSide",
			Vector3.new(0.4, 1.6, bedL),
			at(side * (W / 2 - 0.2), 3.9, bedZ),
			paint
		)
		weld(chassis, wall)
	end
	local tail = part(model, "Tailgate", Vector3.new(W, 1.6, 0.4), at(0, 3.9, L / 2 - 0.2), paint)
	weld(chassis, tail)

	-- Caixas visíveis (uma peça por caixa da capacidade; aparecem com a carga).
	-- A grade cresce com a caçamba: veículos maiores mostram mais caixas.
	local cols = math.max(1, math.floor((W - 1) / 2))
	local rows = math.max(1, math.floor((bedL - 0.8) / 2.4))
	local n = 0
	local level = 0
	while n < PICKUP.capacity do
		for row = 0, rows - 1 do
			for col = 0, cols - 1 do
				if n >= PICKUP.capacity then
					break
				end
				n += 1
				local crate = part(
					model,
					`Crate{n}`,
					Vector3.new(CRATE, CRATE, CRATE),
					at(
						(col - (cols - 1) / 2) * 2,
						3.1 + CRATE / 2 + level * CRATE,
						bedZ - (rows - 1) * 1.2 + row * 2.4
					),
					Color3.fromRGB(196, 150, 96),
					Enum.Material.Cardboard
				)
				crate.Transparency = 1
				weld(chassis, crate)
			end
		end
		level += 1
	end

	-- Aviso para descarregar (o cliente traduz e mostra só para o dono).
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "EmpireUnload"
	prompt:SetAttribute("Owner", owner.UserId)
	PromptText.set(prompt, "prompt.unload", "prompt.pickup")
	prompt.HoldDuration = 0.5
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = floor

	-- Movimento: velocidade no plano e giro no eixo Y (mantém a picape em pé).
	local attachment = Instance.new("Attachment")
	attachment.Name = "Drive"
	attachment.Parent = chassis
	local linear = Instance.new("LinearVelocity")
	linear.Name = "Move"
	linear.Attachment0 = attachment
	pcall(function()
		linear.RelativeTo = Enum.ActuatorRelativeTo.World
		linear.VelocityConstraintMode = Enum.VelocityConstraintMode.Plane
		linear.PrimaryTangentAxis = Vector3.new(1, 0, 0)
		linear.SecondaryTangentAxis = Vector3.new(0, 0, 1)
		linear.PlaneVelocity = Vector2.zero
		linear.MaxForce = MAX_FORCE
	end)
	linear.Parent = chassis
	local angular = Instance.new("AngularVelocity")
	angular.Name = "Turn"
	angular.Attachment0 = attachment
	pcall(function()
		angular.RelativeTo = Enum.ActuatorRelativeTo.World
		angular.AngularVelocity = Vector3.zero
		angular.MaxTorque = MAX_TORQUE
	end)
	angular.Parent = chassis

	-- Carroceria da Creator Store (auditada, sem scripts) por cima do chassi
	-- físico: só enfeite. Direção, carga, descarga e colisão continuam nas
	-- peças próprias, que ficam invisíveis. Frente do asset é -Z, como aqui.
	local body = AssetLibrary.get(`vehicles.{PICKUP.id}`)
	if body and body:IsA("Model") then
		local ok = pcall(function()
			for _, d in body:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
				end
			end
			ItemModel.fitAsset(RBX, body, at(0, 0, 0), {
				height = PICKUP.size.h,
				maxW = W + 0.4,
				maxD = L + 0.4,
			})
			for _, d in body:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = false
					d.CanCollide = false
					d.CanQuery = false
					d.CanTouch = false
					d.Massless = true
					weld(chassis, d)
				end
			end
		end)
		if ok then
			body.Name = "Body"
			body.Parent = model
			for _, name in
				{ "Hood", "Cab", "Windshield", "Headlight", "Wheel", "BedSide", "Tailgate", "Bed" }
			do
				for _, d in model:GetChildren() do
					if d.Name == name and d:IsA("BasePart") then
						d.Transparency = 1
					end
				end
			end
			model:SetAttribute("AssetBody", true)
		else
			body:Destroy()
		end
	elseif body then
		body:Destroy()
	end

	model.Parent = folder
	return {
		model = model,
		chassis = chassis,
		seat = seat,
		driven = false,
		nearDC = false,
		nearDock = false,
	}
end

local function refreshCrates(player: Player)
	local ride = rides[player]
	local profile = DataService.getProfile(player)
	if not ride or not profile then
		return
	end
	local boxes = StockLogic.cargoCount(profile.shop)
	for n = 1, activeVehicle(profile).capacity do
		local crate = ride.model:FindFirstChild(`Crate{n}`) :: BasePart?
		if crate then
			crate.Transparency = if n <= boxes then 0 else 1
		end
	end
	ride.model:SetAttribute("Cargo", boxes)
end

-- Rua em frente ao terreno, picape alinhada com a rua. QA 0ak: antes nascia
-- no meio da frente do território (400 studs), longe da loja. Agora para na
-- altura da doca do jogador (ou de onde ele está), sem sair da frente do terreno.
local function spawnCFrame(territory: any, near: Vector3?): CFrame
	local d = City.TERRITORY / 2 + territory.driveLength + City.ROAD_WIDTH / 4
	local along = Vector3.new(-territory.faceZ, 0, territory.faceX)
	local offset = 0
	if near then
		local rel = Vector3.new(near.X - territory.x, 0, near.Z - territory.z)
		offset = math.clamp(rel:Dot(along), -City.TERRITORY / 2 + 12, City.TERRITORY / 2 - 12)
	end
	local x = territory.x + territory.faceX * d + along.X * offset
	local z = territory.z + territory.faceZ * d + along.Z * offset
	local pos = Vector3.new(x, City.GROUND_Y + 0.6, z)
	return CFrame.lookAt(pos, pos + along)
end

-- Onde a picape deve parar: na frente da primeira doca; sem doca, na
-- frente do jogador.
local function spawnNear(player: Player, territory: any, profile: any): Vector3?
	for _, entry in profile.estate.layout do
		if Products.DOCK_ITEMS[entry.i] then
			local cf = BuildService.itemCFrame(territory, entry)
			if cf then
				return cf.Position
			end
		end
	end
	local root = rootOf(player)
	return if root then root.Position else nil
end

local function despawn(player: Player)
	local ride = rides[player]
	rides[player] = nil
	if ride then
		ride.model:Destroy()
	end
end

local function call(player: Player)
	local territory = EstateService.territoryOf(player)
	local profile = DataService.getProfile(player)
	if not territory or not profile then
		return
	end
	local now = os.clock()
	if lastCall[player] and now - lastCall[player] < Vehicles.CALL_COOLDOWN then
		notify(player, "notify.vehicle.wait")
		return
	end
	lastCall[player] = now
	despawn(player)
	rides[player] = buildPickup(
		player,
		spawnCFrame(territory, spawnNear(player, territory, profile)),
		activeVehicle(profile)
	)
	refreshCrates(player)
	notify(player, "notify.vehicle.called")
	StateService.markDirty(player)
end

-- Jogador e picape no pátio do centro de distribuição?
local function atDC(player: Player, ride: Ride): boolean
	local point = loadingPoint()
	if flat(ride.chassis.CFrame.Position, point) > Vehicles.LOADING.radius then
		return false
	end
	local root = rootOf(player)
	return root ~= nil
		and flat(root.Position, ride.chassis.CFrame.Position) <= Vehicles.PLAYER_RADIUS
end

-- Onde parar para descarregar: do lado de FORA da primeira doca.
local function dockPoint(player: Player, profile: any): { [string]: number }?
	local territory = EstateService.territoryOf(player)
	if not territory then
		return nil
	end
	local pids = {}
	for pid, entry in profile.estate.layout do
		if (Products.DOCK_ITEMS :: any)[entry.i] then
			table.insert(pids, pid)
		end
	end
	table.sort(pids)
	for _, pid in pids do
		local cf = BuildService.itemCFrame(territory, profile.estate.layout[pid])
		if cf then
			-- Dentro é onde fica o recebimento; fora é o lado oposto.
			local inside = ShopService.receivingPoint(player) or cf.Position
			local away = cf.Position - inside
			local flatAway = Vector3.new(away.X, 0, away.Z)
			local p = cf.Position
			if flatAway.Magnitude > 1 then
				p += flatAway.Unit * 14
			end
			return { x = math.floor(p.X), y = math.floor(p.Y), z = math.floor(p.Z) }
		end
	end
	return nil
end

-- Doca da loja mais perto da picape (dentro do raio), ou nil.
local function nearDock(player: Player, ride: Ride, profile: any): boolean
	local territory = EstateService.territoryOf(player)
	if not territory then
		return false
	end
	for _, entry in profile.estate.layout do
		if (Products.DOCK_ITEMS :: any)[entry.i] then
			local cf = BuildService.itemCFrame(territory, entry)
			if cf and flat(cf.Position, ride.chassis.CFrame.Position) <= Vehicles.UNLOAD_RADIUS then
				return true
			end
		end
	end
	return false
end

local function loadCargo(player: Player, productId: string, boxes: number)
	local profile = DataService.getProfile(player)
	local ride = rides[player]
	if not profile or not ride then
		notify(player, "notify.vehicle.none")
		return
	end
	if not atDC(player, ride) then
		notify(player, "notify.vehicle.notAtDC")
		return
	end
	local shop = profile.shop
	local ok, err, cost = StockLogic.validateLoad(
		shop,
		profile.estate.layout,
		productId,
		boxes,
		ShopLogic.levelOf(profile),
		profile.personal.cash,
		activeVehicle(profile).capacity,
		Products
	)
	if not ok then
		local key = if err == "truck_full" then "notify.vehicle.full" else `notify.supply.{err}`
		notify(player, key, { amount = cost })
		return
	end
	local buyer = Products.businessOf(productId)
	if not profile.businesses[buyer] then
		profile.businesses[buyer] = ProfileSchema.defaultBusiness()
	end
	local paid = EconomyService.transact(player, {
		id = `cargo_{player.UserId}_{shop.cargoSeq + 1}`,
		from = ACCOUNT,
		business = Products.businessOf(productId),
		amount = cost :: number,
		reason = "supply.pickup",
		category = "expense",
	})
	if not paid then
		notify(player, "notify.supply.no_funds", { amount = cost })
		return
	end
	shop.cargoSeq += 1
	local cap = activeVehicle(profile).capacity
	local now = StockLogic.loadCargo(shop, productId, boxes, cap, `cargo_{shop.cargoSeq}`)
	refreshCrates(player)
	if now < boxes then
		notify(player, "notify.vehicle.loadedPartial", {
			boxes = now,
			left = boxes - now,
			name = `@product.{productId}`,
			amount = cost,
		})
	else
		notify(player, "notify.vehicle.loaded", {
			boxes = boxes,
			name = `@product.{productId}`,
			amount = cost,
		})
	end
	StateService.markDirty(player)
end

-- Retira pedidos já pagos (12.2 e carrinho), até encher o veículo. Nunca cobra.
local function collectPickup(player: Player)
	local profile = DataService.getProfile(player)
	local ride = rides[player]
	if not profile or not ride then
		notify(player, "notify.vehicle.none")
		return
	end
	local shop = profile.shop
	if not shop.pickup and not shop.orders then
		return
	end
	if not atDC(player, ride) then
		notify(player, "notify.vehicle.notAtDC")
		return
	end
	local now = StockLogic.collectOrders(shop, activeVehicle(profile).capacity)
	if now == 0 then
		notify(player, "notify.vehicle.full")
		return
	end
	refreshCrates(player)
	local left = StockLogic.pickupLeft(shop) + StockLogic.ordersLeft(shop)
	notify(player, "notify.vehicle.collected", { boxes = now, left = left })
	StateService.markDirty(player)
end

-- Pedido feito com o veículo já no pátio: carrega sem pedir outro toque.
function VehicleService.collectIfThere(player: Player)
	local ride = rides[player]
	if ride and atDC(player, ride) then
		collectPickup(player)
	end
end

local function unloadCargo(player: Player)
	local profile = DataService.getProfile(player)
	local ride = rides[player]
	if not profile or not ride then
		notify(player, "notify.vehicle.none")
		return
	end
	local shop = profile.shop
	if StockLogic.cargoCount(shop) == 0 then
		notify(player, "notify.vehicle.empty")
		return
	end
	if not nearDock(player, ride, profile) then
		notify(player, "notify.vehicle.notAtDock")
		return
	end
	local root = rootOf(player)
	if not root or flat(root.Position, ride.chassis.CFrame.Position) > Vehicles.PLAYER_RADIUS then
		notify(player, "notify.vehicle.notAtDock")
		return
	end
	local moved = StockLogic.unloadCargo(shop, profile.estate.layout, Products)
	if #moved == 0 then
		notify(player, "notify.supply.no_space")
		return
	end
	local total = 0
	for _, m in moved do
		total += m.b
	end
	refreshCrates(player)
	ShopService.refresh(player)
	notify(player, "notify.vehicle.unloaded", {
		boxes = total,
		left = StockLogic.cargoCount(shop),
	})
	StateService.markDirty(player)
end

-- Frota: compra um veículo (pago uma vez, id pelo tamanho da frota salva).
local function buyVehicle(player: Player, id: string)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local shop = profile.shop
	shop.fleet = shop.fleet or FleetLogic.new()
	local ok, err, price = FleetLogic.canBuy(
		shop.fleet,
		id,
		ShopLogic.levelOf(profile),
		profile.personal.cash,
		Vehicles
	)
	if not ok then
		notify(player, `notify.fleet.{err}`, { amount = price })
		return
	end
	local owned = 0
	for _ in shop.fleet.owned do
		owned += 1
	end
	local paid = EconomyService.transact(player, {
		id = `fleet_{player.UserId}_{id}_{owned}`,
		from = ACCOUNT,
		amount = price :: number,
		reason = "vehicle.buy",
		category = "expense",
	})
	if not paid then
		notify(player, "notify.fleet.no_funds", { amount = price })
		return
	end
	FleetLogic.commitBuy(shop.fleet, id)
	notify(player, "notify.fleet.bought", { name = `@vehicle.{id}`, amount = price })
	StateService.markDirty(player)
end

-- Frota: escolhe o veículo a chamar. O que estiver na rua volta e o novo vem.
local function selectVehicle(player: Player, id: string)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local shop = profile.shop
	shop.fleet = shop.fleet or FleetLogic.new()
	-- Veículo com motorista contratado está na rota: dispense o motorista antes.
	if (shop.drivers and shop.drivers[id]) or DriverLogic.onTrip(shop, id) then
		notify(player, "notify.fleet.driving")
		return
	end
	local ok, err = FleetLogic.select(shop.fleet, id, StockLogic.cargoCount(shop), Vehicles)
	if not ok then
		notify(player, `notify.fleet.{err}`)
		return
	end
	if rides[player] then
		lastCall[player] = nil
		call(player)
	end
	StateService.markDirty(player)
end

-- Banco: só o dono dirige. Desceu: a picape para e volta para o servidor.
local function watch(player: Player, ride: Ride)
	local seat = ride.seat :: any
	-- (Occupant não existe fora do Roblox, nos testes com Lune.)
	local okRead, value = pcall(function()
		return seat.Occupant
	end)
	local occupant = if okRead then value else nil
	local driver = occupant and Players:GetPlayerFromCharacter(occupant.Parent)
	if occupant and driver ~= player then
		occupant.Sit = false
		occupant.Jump = true
		return
	end
	if occupant and not ride.driven then
		ride.driven = true
		pcall(function()
			ride.chassis:SetNetworkOwner(player)
		end)
	elseif not occupant and ride.driven then
		ride.driven = false
		local move = ride.chassis:FindFirstChild("Move") :: any
		local turn = ride.chassis:FindFirstChild("Turn") :: any
		if move then
			move.PlaneVelocity = Vector2.zero
		end
		if turn then
			turn.AngularVelocity = Vector3.zero
		end
		pcall(function()
			ride.chassis:SetNetworkOwner(nil)
		end)
	end
end

local function updateNear(player: Player, ride: Ride)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local dc = flat(ride.chassis.CFrame.Position, loadingPoint()) <= Vehicles.LOADING.radius
	local dock = nearDock(player, ride, profile)
	if dc ~= ride.nearDC or dock ~= ride.nearDock then
		ride.nearDC = dc
		ride.nearDock = dock
		StateService.markDirty(player)
	end
end

-- Pátio de carga no centro de distribuição: faixa pintada e aviso.
local function buildLoadingBay()
	local bay = Instance.new("Part")
	bay.Name = "LoadingBay"
	bay.Anchored = true
	bay.CanCollide = false
	bay.CanQuery = false
	bay.Size = Vector3.new(70, 0.2, 30)
	bay.CFrame = CFrame.new(Vehicles.LOADING.x, City.GROUND_Y + 0.75, Vehicles.LOADING.z)
	bay.Color = Color3.fromRGB(240, 196, 40)
	bay.Material = Enum.Material.SmoothPlastic
	bay.Transparency = 0.45
	bay.Parent = folder
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "EmpireLoad"
	PromptText.set(prompt, "prompt.load", "supply.title")
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 40
	prompt.RequiresLineOfSight = false
	prompt.Parent = bay
end

-- Modo de teste (cena "picape carregando"): chama o veículo, leva veículo e
-- jogador ao pátio do centro e carrega caixas pelo caminho normal (cobra).
function VehicleService.devLoadScene(player: Player, productId: string, boxes: number): Vector3
	lastCall[player] = nil
	call(player)
	local loading = Vehicles.LOADING
	local bay = Vector3.new(loading.x, City.GROUND_Y + 2, loading.z)
	VehicleService._place(player, bay)
	local root = rootOf(player)
	if root then
		root.CFrame = CFrame.lookAt(bay + Vector3.new(10, 1, 10), bay)
	end
	loadCargo(player, productId, boxes)
	return bay
end

-- Cena da rampa (Modo de teste): põe o jogador ao volante no pé da rampa, sobe,
-- para, desce de ré e avisa o que mediu. Quem move é o mesmo código da direção
-- (VehicleController), para a cena valer como teste. `ramp` = CFrame da rampa
-- (sobe para -Z), `run` = comprimento e `height` = subida, em studs.
function VehicleService.devRamp(
	player: Player,
	id: string,
	ramp: CFrame,
	run: number,
	height: number
): BasePart?
	local profile = DataService.getProfile(player)
	local spec = Vehicles.get(id)
	if not profile or not spec or not DataService.inSandbox(player) then
		return nil
	end
	local shop = profile.shop
	shop.fleet = shop.fleet or FleetLogic.new()
	FleetLogic.commitBuy(shop.fleet, id)
	shop.fleet.active = id
	lastCall[player] = nil
	call(player)
	local ride = rides[player]
	if not ride then
		return nil
	end
	ride.dev = true
	local chassis, seat = ride.chassis, ride.seat
	-- Atrás da cancela, que ocupa a célula depois da rampa.
	local start = ramp * CFrame.new(0, 2.6, run / 2 + 5 + spec.size.l / 2)
	chassis.CFrame = start
	chassis:SetAttribute("Solo", true)
	task.spawn(function()
		task.wait(0.3)
		pcall(function()
			local character = player.Character :: any
			(seat :: any):Sit(character:FindFirstChildOfClass("Humanoid"))
		end)
		local measured = { rise = 0, back = 0, pitch = 0, roll = 0, rest = 0 }
		local base: number? = nil
		-- Anda até `done` ou até acabar o tempo, medindo a cada décimo.
		local function leg(speed: number, seconds: number, done: (number) -> boolean): boolean
			seat:SetAttribute("DevThrottle", speed)
			local ends = os.clock() + seconds
			while os.clock() < ends do
				task.wait(0.1)
				if rides[player] ~= ride or chassis.Parent == nil then
					return false
				end
				local cf = chassis.CFrame
				local up = cf.Position.Y - (base or cf.Position.Y)
				local pitch = math.deg(math.asin(math.clamp(cf.LookVector.Y, -1, 1)))
				local roll = math.deg(math.asin(math.clamp(cf.RightVector.Y, -1, 1)))
				if base then
					measured.rise = math.max(measured.rise, up)
					measured.pitch = math.max(measured.pitch, math.abs(pitch))
					measured.roll = math.max(measured.roll, math.abs(roll))
				end
				measured.back, measured.rest = up, math.abs(pitch)
				if done(up) then
					break
				end
			end
			return true
		end
		local function never(): boolean
			return false
		end
		-- Assenta no chão e espera a rede passar para quem dirige.
		if not leg(0, 1.5, never) then
			return
		end
		base = chassis.CFrame.Position.Y
		local pace = 16
		local alive = leg(pace / spec.maxSpeed, 10, function(up)
			return up >= height - 0.4
		end) and leg(0, 2, never) and leg(-math.min(1, pace / spec.reverseSpeed), 10, function(up)
			return up <= 0.4
		end) and leg(0, 1.5, never)
		if not alive then
			return
		end
		seat:SetAttribute("DevThrottle", nil)
		chassis:SetAttribute("Solo", nil)
		local verdict = TiltLogic.verdict(measured, height, spec.size.h > Infra.HEIGHT_BAR)
		local function tenth(n: number): string
			return string.format("%.1f", n)
		end
		print(
			`[Rampa] {id}: {verdict} subiu {tenth(measured.rise)} de {height}, `
				.. `voltou a {tenth(measured.back)}, inclinou {tenth(measured.pitch)}, `
				.. `tombou {tenth(measured.roll)}, parou com {tenth(measured.rest)}`
		)
		notify(player, `notify.dev.ramp.{verdict}`, {
			rise = tenth(measured.rise),
			pitch = tenth(measured.pitch),
			roll = tenth(measured.roll),
		})
	end)
	return chassis
end

-- Outra cena começou: tira o veículo da cena da rampa (com o jogador dentro, o
-- teleporte da cena levaria o veículo junto).
function VehicleService.devRampEnd(player: Player)
	local ride = rides[player]
	if ride and ride.dev then
		despawn(player)
	end
end

-- Testes de integração: posiciona a picape sem dirigir.
function VehicleService._place(player: Player, position: Vector3)
	local ride = rides[player]
	if ride then
		ride.chassis.CFrame = CFrame.new(position)
		updateNear(player, ride)
	end
end

function VehicleService._buy(player: Player, id: string)
	buyVehicle(player, id)
end

function VehicleService._select(player: Player, id: string)
	selectVehicle(player, id)
end

function VehicleService._ride(player: Player): Model?
	local ride = rides[player]
	return ride and ride.model
end

-- A barra de altura das rampas só segura caminhão: jogador, picape, van e NPC
-- passam por ela.
local function registerGroups()
	pcall(function()
		local physics = game:GetService("PhysicsService")
		physics:RegisterCollisionGroup(Infra.BAR_GROUP)
		physics:RegisterCollisionGroup(Infra.TRUCK_GROUP)
		physics:CollisionGroupSetCollidable(Infra.BAR_GROUP, "Default", false)
		physics:CollisionGroupSetCollidable(Infra.BAR_GROUP, Infra.BAR_GROUP, false)
		physics:CollisionGroupSetCollidable(Infra.BAR_GROUP, Infra.TRUCK_GROUP, true)
	end)
end

function VehicleService.init()
	registerGroups()
	folder = Instance.new("Folder")
	folder.Name = "Vehicles"
	folder.Parent = Workspace
	buildLoadingBay()

	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if not profile then
			return
		end
		local ride = rides[player]
		local fleet = profile.shop.fleet or FleetLogic.new()
		state.vehicle = {
			spawned = ride ~= nil,
			active = fleet.active,
			owned = table.clone(fleet.owned),
			cargo = table.clone(profile.shop.cargo),
			cargoOpen = table.clone(profile.shop.cargoOpen or {}),
			boxes = StockLogic.cargoCount(profile.shop),
			capacity = activeVehicle(profile).capacity,
			nearDC = ride ~= nil and ride.nearDC,
			nearDock = ride ~= nil and ride.nearDock,
			dock = dockPoint(player, profile),
		}
	end)
end

function VehicleService.start()
	local function noArgs(...)
		return select("#", ...) == 0
	end
	SecurityService.listen(
		"CallVehicle",
		{ capacity = 2, perSecond = 0.5, validate = noArgs },
		call
	)
	SecurityService.listen("LoadCargo", {
		capacity = 6,
		perSecond = 2,
		validate = function(productId: any, boxes: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(productId, 32)
				and Validate.integer(boxes, 1, StockLogic.PICKUP_ORDER_MAX)
		end,
	}, loadCargo)
	SecurityService.listen(
		"CollectPickup",
		{ capacity = 3, perSecond = 1, validate = noArgs },
		collectPickup
	)
	local function vehicleId(id: any, ...)
		return select("#", ...) == 0 and Validate.identifier(id, 16) and Vehicles.get(id) ~= nil
	end
	SecurityService.listen(
		"BuyVehicle",
		{ capacity = 2, perSecond = 0.5, validate = vehicleId },
		buyVehicle
	)
	SecurityService.listen(
		"SelectVehicle",
		{ capacity = 2, perSecond = 0.5, validate = vehicleId },
		selectVehicle
	)
	SecurityService.listen(
		"UnloadCargo",
		{ capacity = 3, perSecond = 1, validate = noArgs },
		unloadCargo
	)

	EstateService.onReleased(function(player: Player)
		despawn(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		despawn(player)
		lastCall[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(0.5)
			for player, ride in rides do
				local ok, err = pcall(function()
					if ride.model.Parent == nil then
						rides[player] = nil
						return
					end
					watch(player, ride)
					updateNear(player, ride)
				end)
				if not ok then
					warn(`[VehicleService] picape de {player.UserId}: {err}`)
				end
			end
		end
	end)
end

return VehicleService
