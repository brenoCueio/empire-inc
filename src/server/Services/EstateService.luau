--!strict
--[[
	EstateService: o território exclusivo de cada jogador (parcelas e andares).
	Ver GDD, "Território e expansão por parcelas".

	- Ao carregar o perfil, o jogador recebe um território livre deste
	  servidor (de preferência o mesmo número da última vez). Tudo o que ele
	  comprou e construiu fica no perfil e reaparece em qualquer servidor.
	- BuyParcel / BuyFloor: compras com $ validadas aqui (posse, vizinhança,
	  ordem dos andares, saldo). Parcelas e andares premium vêm de Game Passes.
	- Só o dono constrói no território: o BuildService pergunta a este serviço.
	- Ao sair, o território volta a ficar livre (e vazio) neste servidor.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Passes = require(ReplicatedStorage.Shared.Config.Passes)
local PartCount = require(ReplicatedStorage.Shared.Build.PartCount)
local EstateLogic = require(ReplicatedStorage.Shared.Logic.EstateLogic)
local SpotLogic = require(ReplicatedStorage.Shared.Logic.SpotLogic)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local MonetizationService = require(script.Parent.MonetizationService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)
local StatsService = require(script.Parent.StatsService)
local WorldService = require(script.Parent.WorldService)

local EstateService = {}

type Callback = (Player, any, Model) -> ()

local assigned: { [Player]: string } = {} -- jogador -> id do território
local occupiedBy: { [string]: number } = {} -- id do território -> UserId
local materializedCallbacks: { Callback } = {}
local releasedCallbacks: { (Player, Model) -> () } = {}
local changedCallbacks: { Callback } = {}

-- Tirar milhares de peças de uma vez estoura o tempo de execução do servidor
-- (visto com 6.000 itens). A limpeza leva vários quadros, e enquanto ela dura
-- o território não recebe peças de outro terreno.
local cleaner: ((Model) -> ())? = nil
local cleaning: { [string]: boolean } = {}
local reloads: { [Player]: number } = {} -- a troca de terreno mais nova vale

local OWNED_COLOR = Color3.fromRGB(226, 222, 210)
local WILD_COLOR = Color3.fromRGB(104, 160, 86)

-- Pasta replicada com o dono de cada território (atributo = id, valor =
-- nome). O mapa do cliente lê daqui, mesmo com o território fora do streaming.
local status: Folder

local function setStatus(id: string, ownerName: string)
	if status then
		status:SetAttribute(id, ownerName)
	end
end

-- Com StreamingEnabled, o território do dono fica sempre carregado para ele.
local function setPersistent(model: Model, player: Player, on: boolean)
	pcall(function()
		model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
		if on then
			model:AddPersistentPlayer(player)
		else
			model:RemovePersistentPlayer(player)
		end
	end)
end

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

function EstateService.onMaterialized(callback: Callback)
	table.insert(materializedCallbacks, callback)
end

function EstateService.onReleased(callback: (Player, Model) -> ())
	table.insert(releasedCallbacks, callback)
end

-- Quem tira as peças do território que ficou livre. Pode levar vários quadros.
function EstateService.setCleaner(callback: (Model) -> ())
	cleaner = callback
end

-- Ainda há peças do terreno anterior saindo deste território?
function EstateService.isCleaning(territoryId: string): boolean
	return cleaning[territoryId] == true
end

-- Chamado depois de comprar parcela/andar ou receber um Game Pass.
function EstateService.onChanged(callback: Callback)
	table.insert(changedCallbacks, callback)
end

function EstateService.getEstate(player: Player): any?
	local profile = DataService.getProfile(player)
	return profile and profile.estate
end

function EstateService.territoryId(player: Player): string?
	return assigned[player]
end

function EstateService.territoryOf(player: Player): (any?, Model?)
	local id = assigned[player]
	if not id then
		return nil, nil
	end
	return City.territoryById(id), WorldService.getTerritory(id)
end

-- Dono do território com este id neste servidor (para elevador e visitas).
function EstateService.ownerOf(territoryId: string): number?
	return occupiedBy[territoryId]
end

local function paintParcels(model: Model, estate: any?)
	local parcels = model:FindFirstChild("Parcels")
	local nature = model:FindFirstChild("Nature")
	if not parcels then
		return
	end
	for _, tile in parcels:GetChildren() do
		local px, pz = tile:GetAttribute("Px"), tile:GetAttribute("Pz")
		local owned = estate ~= nil and EstateLogic.owns(estate, px, pz)
		tile:SetAttribute("Owned", owned)
		local part = tile :: BasePart
		part.Color = if owned then OWNED_COLOR else WILD_COLOR
		part.Material = if owned then Enum.Material.Pavement else Enum.Material.Grass
		local group = nature and nature:FindFirstChild(`N{px}_{pz}`)
		if group then
			for _, p in group:GetChildren() do
				if p:IsA("BasePart") then
					p.Transparency = if owned then 1 else 0
					p.CanCollide = not owned
					p.CastShadow = not owned
				end
			end
		end
	end
end

local function fireChanged(player: Player)
	local estate = EstateService.getEstate(player)
	local _, model = EstateService.territoryOf(player)
	if estate and model then
		paintParcels(model, estate)
		for _, callback in changedCallbacks do
			task.spawn(callback, player, estate, model)
		end
	end
	StateService.markDirty(player)
end

-- Entrega parcelas/andares premium de Game Passes que o jogador tem.
local function grantPasses(player: Player, estate: any): boolean
	local changed = false
	for key in Estate.PREMIUM_PARCEL_PASSES do
		local pass = Passes[key]
		if
			pass
			and pass.id ~= 0
			and not estate.passes[key]
			and MonetizationService.hasPass(player, pass.id)
		then
			EstateLogic.grantPremiumParcels(estate, key, Estate)
			changed = true
		end
	end
	local sky = Passes[Estate.PREMIUM_FLOOR_PASS]
	if
		sky
		and sky.id ~= 0
		and not estate.premiumFloors
		and MonetizationService.hasPass(player, sky.id)
	then
		EstateLogic.grantPremiumFloors(estate)
		changed = true
	end
	return changed
end

-- Game Pass simulado pela loja premium: só no Modo de teste.
function EstateService.simulatePass(player: Player, key: string): boolean
	local estate = EstateService.getEstate(player)
	if not estate or not DataService.inSandbox(player) then
		return false
	end
	if key == Estate.PREMIUM_FLOOR_PASS then
		EstateLogic.grantPremiumFloors(estate)
	elseif Estate.PREMIUM_PARCEL_PASSES[key] then
		EstateLogic.grantPremiumParcels(estate, key, Estate)
	else
		return false
	end
	fireChanged(player)
	return true
end

-- Libera tudo o que é premium (ferramenta de teste, nunca em produção).
function EstateService.devUnlockPremium(player: Player)
	local estate = EstateService.getEstate(player)
	if not estate then
		return
	end
	for key in Estate.PREMIUM_PARCEL_PASSES do
		EstateLogic.grantPremiumParcels(estate, key, Estate)
	end
	EstateLogic.grantPremiumFloors(estate)
	fireChanged(player)
end

-- Libera parcelas e andares sem cobrar (ferramenta de teste, nunca em produção).
function EstateService.devGrant(player: Player, parcels: { string }, floors: number)
	local estate = EstateService.getEstate(player)
	if not estate then
		return
	end
	for _, key in parcels do
		estate.parcels[key] = true
	end
	estate.floors = math.max(estate.floors, math.min(floors, Estate.PREMIUM_FLOOR_FROM - 1))
	fireChanged(player)
end

local function pickTerritory(preferred: string?, userId: number): string?
	local function free(id: string): boolean
		return occupiedBy[id] == nil or occupiedBy[id] == userId
	end
	if preferred and City.territoryById(preferred) and free(preferred) then
		return preferred
	end
	local busy: string? = nil
	for _, t in City.territories() do
		if free(t.id) then
			if not cleaning[t.id] then
				return t.id
			end
			busy = busy or t.id
		end
	end
	return busy -- só sobrou um que ainda está sendo limpo: espera por ele
end

function EstateService.teleportHome(player: Player)
	local id = assigned[player]
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local target = id and WorldService.entrance(id)
	if root and target then
		(root :: BasePart).CFrame = target
	end
end

local function onProfileLoaded(player: Player, profile: any)
	local estate = profile.estate
	grantPasses(player, estate)
	local id = pickTerritory(estate.home, player.UserId)
	if not id then
		notify(player, "notify.noTerritory")
		return
	end
	occupiedBy[id] = player.UserId
	if cleaning[id] then
		while cleaning[id] do
			task.wait()
		end
		-- Saiu do jogo ou trocou de terreno enquanto esperava.
		if occupiedBy[id] ~= player.UserId or DataService.getProfile(player) ~= profile then
			return
		end
	end
	assigned[player] = id
	estate.home = id
	setStatus(id, player.DisplayName)
	local model = WorldService.getTerritory(id)
	if model then
		model:SetAttribute("OwnerUserId", player.UserId)
		model:SetAttribute("OwnerName", player.DisplayName)
		setPersistent(model, player, true)
		paintParcels(model, estate)
		for _, callback in materializedCallbacks do
			task.spawn(callback, player, estate, model)
		end
	end
	StateService.markDirty(player)
	if player.Character then
		EstateService.teleportHome(player)
	end
	player.CharacterAdded:Once(function()
		task.wait(0.2)
		EstateService.teleportHome(player)
	end)
end

local function clean(id: string, model: Model)
	local run = cleaner
	if not run then
		return
	end
	cleaning[id] = true
	task.spawn(function()
		local ok, err = pcall(run, model)
		cleaning[id] = nil
		if not ok then
			warn(`[EstateService] limpeza do território {id}: {err}`)
		end
	end)
end

-- `keep`: o território continua reservado para o jogador (troca de terreno).
local function release(player: Player, keep: boolean?)
	local id = assigned[player]
	assigned[player] = nil
	if not keep then
		-- Também solta o reservado por quem saiu antes de o terreno ser montado.
		for held, userId in table.clone(occupiedBy) do
			if userId == player.UserId then
				occupiedBy[held] = nil
				setStatus(held, "")
			end
		end
	end
	if not id then
		return
	end
	local model = WorldService.getTerritory(id)
	if model then
		model:SetAttribute("OwnerUserId", 0)
		model:SetAttribute("OwnerName", "")
		setPersistent(model, player, false)
		paintParcels(model, nil)
		for _, callback in releasedCallbacks do
			callback(player, model)
		end
		clean(id, model)
	end
end

-- Refaz o território a partir do perfil em uso (modo de teste liga/desliga):
-- solta como na saída, espera as peças antigas saírem e materializa de novo, no
-- mesmo lugar. `swap` troca o perfil em uso só depois da limpeza: o perfil real
-- nunca fica valendo sem o terreno dele. Devolve false se o jogador saiu ou se
-- outra troca começou no meio; quem chamou para por ali.
function EstateService.reload(player: Player, swap: (() -> ())?): boolean
	local turn = (reloads[player] or 0) + 1
	reloads[player] = turn
	local before = DataService.getProfile(player)
	local home = before and before.estate.home
	release(player, true)
	while home and cleaning[home] do
		task.wait()
		if reloads[player] ~= turn then
			return false
		end
	end
	if swap then
		swap()
	end
	local profile = DataService.getProfile(player)
	if not profile then
		return false
	end
	onProfileLoaded(player, profile)
	return reloads[player] == turn
end

-- Contagem do dia para o painel administrativo (o Modo de teste não entra).
local function countExpansion(player: Player, name: string)
	if not DataService.inSandbox(player) then
		StatsService.add(name, 1)
	end
end

-- `seen`: preço que o jogador viu na confirmação. O preço sobe a cada compra;
-- se mudou nesse meio tempo, nada é cobrado e a tela mostra o valor novo.
local function buyParcel(player: Player, px: number, pz: number, seen: number?)
	local profile = DataService.getProfile(player)
	if not profile or not assigned[player] then
		return
	end
	local estate = profile.estate
	local ok, err, price =
		EstateLogic.validateBuyParcel(estate, px, pz, profile.personal.cash, Estate)
	if not ok then
		notify(player, `notify.estate.{err}`, { price = price })
		return
	end
	if seen and seen ~= price then
		notify(player, "notify.estate.price_changed", { price = price })
		return
	end
	local paid = EconomyService.transact(player, {
		id = `parcel_{player.UserId}_{px}_{pz}_{estate.cashBought + 1}`,
		from = "personal",
		amount = price :: number,
		reason = "estate.parcel",
		category = "spend",
	})
	if not paid then
		notify(player, "notify.noFunds")
		return
	end
	EstateLogic.buyParcel(estate, px, pz)
	countExpansion(player, "parcels")
	notify(player, "notify.parcelBought")
	fireChanged(player)
end

-- `wanted`: andar que o jogador confirmou. Um segundo toque atrasado pede o
-- andar que ele acabou de comprar e não compra o de cima.
local function buyFloor(player: Player, wanted: number)
	local profile = DataService.getProfile(player)
	if not profile or not assigned[player] then
		return
	end
	local estate = profile.estate
	if wanted <= estate.floors then
		return
	end
	local ok, err, price, number =
		EstateLogic.validateBuyFloor(estate, profile.personal.cash, Estate)
	if not ok then
		notify(player, `notify.estate.{err}`, { price = price, floor = number })
		return
	end
	if wanted ~= number then
		return
	end
	local paid = EconomyService.transact(player, {
		id = `floor_{player.UserId}_{number}`,
		from = "personal",
		amount = price :: number,
		reason = "estate.floor",
		category = "spend",
	})
	if not paid then
		notify(player, "notify.noFunds")
		return
	end
	EstateLogic.buyFloor(estate)
	countExpansion(player, "floors")
	notify(player, "notify.floorBought", { floor = number })
	fireChanged(player)
end

function EstateService.init()
	status = Instance.new("Folder")
	status.Name = "CityStatus"
	for _, t in City.territories() do
		status:SetAttribute(t.id, "")
	end
	status.Parent = ReplicatedStorage
	Players.PlayerRemoving:Connect(function(player: Player)
		reloads[player] = nil
		release(player)
	end)
	StateService.addProvider(function(player, state)
		local profile = DataService.getProfile(player)
		local estate = profile and profile.estate
		local id = assigned[player]
		if not estate or not id then
			return
		end
		local parcels = {}
		for key in estate.parcels do
			table.insert(parcels, key)
		end
		table.sort(parcels)
		local count = 0
		local parts = 0
		for _, e in estate.layout do
			count += 1
			parts += PartCount.ofId(e.i)
		end
		local _, _, floorPrice, floorNumber =
			EstateLogic.validateBuyFloor(estate, math.huge, Estate)
		local passes = {}
		for key in estate.passes do
			table.insert(passes, key)
		end
		table.sort(passes)
		state.estate = {
			territoryId = id,
			parcels = parcels,
			floors = estate.floors,
			premiumFloors = estate.premiumFloors,
			topFloor = EstateLogic.topFloor(estate, Estate),
			nextParcelPrice = EstateLogic.nextParcelPrice(estate, Estate),
			nextFloorNumber = floorNumber,
			nextFloorPrice = floorPrice,
			itemCount = count,
			maxItems = Estate.MAX_ITEMS,
			partCount = parts,
			maxParts = Estate.MAX_PARTS,
			passes = passes,
			spots = estate.spots,
			spotsInstalled = SpotLogic.installed(estate.layout),
		}
	end)
	MonetizationService.onPassPurchased(function(player: Player)
		local estate = EstateService.getEstate(player)
		if estate and grantPasses(player, estate) then
			fireChanged(player)
		end
	end)
end

function EstateService.start()
	DataService.onProfileLoaded(onProfileLoaded)

	SecurityService.listen("BuyParcel", {
		capacity = 3,
		perSecond = 1,
		validate = function(px: any, pz: any, seen: any, ...)
			return select("#", ...) == 0
				and (seen == nil or Validate.integer(seen, 0, 1e12))
				and Validate.integer(px, 0, Estate.PARCELS - 1)
				and Validate.integer(pz, 0, Estate.PARCELS - 1)
		end,
	}, buyParcel)

	SecurityService.listen("BuyFloor", {
		capacity = 2,
		perSecond = 0.5,
		validate = function(number: any, ...)
			return select("#", ...) == 0 and Validate.integer(number, 2, Estate.MAX_FLOORS)
		end,
	}, buyFloor)

	SecurityService.listen("GoHome", {
		capacity = 2,
		perSecond = 0.5,
		validate = function(...)
			return select("#", ...) == 0
		end,
	}, EstateService.teleportHome)
end

return EstateService
