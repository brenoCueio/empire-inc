--!strict
--[[
	BuildService: construção em grade dentro do território do jogador.

	- PlaceItem(itemId, x, z, andar, rotação, cor?, material?)
	- RemoveItem(pid)              vende (ou desfaz, se for logo depois)
	- PaintItem(pid, cor?, material?) muda cor/material (grátis)
	- MoveItem(pid, x, z, andar, giro) muda o item de lugar (grátis)
	- MoveItems({pid}, dx, dz) move um grupo junto (tudo ou nada, grátis)
	- CopyItems({pid}, dx, dz) copia um grupo deslocado (tudo ou nada, paga
	  o preço de tabela de cada cópia numa única cobrança)
	- UseElevator(pid, andar)      leva o dono até o andar escolhido

	O servidor revalida tudo com BuildLogic: posse da parcela, andar liberado,
	colisão, apoio, limite de itens e saldo. O dinheiro passa pelo
	EconomyService. O layout fica no perfil (profile.estate.layout) e é
	desenhado com ItemModel na pasta Items do território.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Build = require(ReplicatedStorage.Shared.Config.Build)
local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local ParkingSpots = require(ReplicatedStorage.Shared.Config.ParkingSpots)
local Rewards = require(ReplicatedStorage.Shared.Config.Rewards)
local BuildLogic = require(ReplicatedStorage.Shared.Logic.BuildLogic)
local ElevatorLogic = require(ReplicatedStorage.Shared.Logic.ElevatorLogic)
local EstateLogic = require(ReplicatedStorage.Shared.Logic.EstateLogic)
local RewardLogic = require(ReplicatedStorage.Shared.Logic.RewardLogic)
local Parking = require(ReplicatedStorage.Shared.Logic.Parking)
local SpotLogic = require(ReplicatedStorage.Shared.Logic.SpotLogic)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local AssetLibrary = require(ReplicatedStorage.Shared.Build.AssetLibrary)
local ItemModel = require(ReplicatedStorage.Shared.Build.ItemModel)
local LayoutView = require(ReplicatedStorage.Shared.Logic.LayoutView)
local PartCount = require(ReplicatedStorage.Shared.Build.PartCount)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)
local TutorialService = require(script.Parent.TutorialService)
local WorldService = require(script.Parent.WorldService)

local Products = require(ReplicatedStorage.Shared.Config.Products)
local Store = require(ReplicatedStorage.Shared.Config.Store)

local BuildService = {}

local RBX = {
	Instance = Instance,
	Vector3 = Vector3,
	CFrame = CFrame,
	Color3 = Color3,
	Enum = Enum,
	UDim2 = UDim2,
	Vector2 = Vector2,
	Font = Font,
}
local SURFACE_Y = City.GROUND_Y + 1 -- topo das parcelas
local ELEVATOR_REACH = 16

-- Modelos auditados da biblioteca para itens com `asset` no catálogo.
local function assetModel(key: string): Model?
	local copy = AssetLibrary.get(key)
	if copy and copy:IsA("Model") then
		return copy
	end
	if copy then
		copy:Destroy()
	end
	return nil
end

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

-- Modelo de cada peça, por território. FindFirstChild percorre a pasta
-- toda, o que pesa com milhares de peças.
local modelsOf: { [string]: { [string]: Model } } = {}

local function keyOf(folder: Instance): string
	return if folder.Parent then folder.Parent.Name else ""
end

function BuildService.modelOf(folder: Instance, pid: string): Model?
	local mine = modelsOf[keyOf(folder)]
	local model = mine and mine[pid]
	return if model and model.Parent == folder then model else nil
end

local function unrender(folder: Instance, pid: string)
	local model = BuildService.modelOf(folder, pid)
	if model then
		model:Destroy()
	end
	local mine = modelsOf[keyOf(folder)]
	if mine then
		mine[pid] = nil
	end
end

function BuildService.ctxFor(estate: any): BuildLogic.Ctx
	return {
		getItem = Catalog.get :: any,
		gridN = Estate.gridCells(),
		maxFloors = Estate.MAX_FLOORS,
		basements = Estate.BASEMENT_FLOORS,
		maxItems = Estate.MAX_ITEMS,
		maxParts = Estate.MAX_PARTS,
		partsOf = PartCount.ofId,
		ownsCell = function(x, z)
			return EstateLogic.ownsCell(estate, x, z, Estate)
		end,
		floorAllowed = function(f)
			return EstateLogic.floorAllowed(estate, f, Estate)
		end,
		sellRefund = Build.SELL_REFUND,
		undoWindow = Build.UNDO_WINDOW,
		paletteSize = #Build.PALETTE,
		materialCount = #Build.MATERIALS,
		placeRule = function(layout, itemId, x, z, f, r)
			local why =
				Parking.check(layout, Catalog, BuildLogic, Estate.gridCells(), itemId, x, z, f, r)
			return why and `parking_{why}` :: any
		end,
		priceOf = function(layout, itemId)
			return SpotLogic.priceOf(layout, estate.spots or 0, itemId)
		end,
	}
end

-- CFrame do centro do item no mundo (chão do andar), já girado.
function BuildService.itemCFrame(territory: any, entry: BuildLogic.Entry): CFrame?
	local item = Catalog.get(entry.i)
	if not item then
		return nil
	end
	local lx, lz = BuildLogic.localCenter(item, entry.x, entry.z, entry.r, Estate.CELL)
	local wx, wz = City.localToWorld(territory, lx, lz)
	local y = SURFACE_Y + (entry.f or 0) * Estate.FLOOR_HEIGHT
	return CFrame.new(wx, y, wz) * CFrame.Angles(0, City.yaw(territory) - entry.r * math.pi / 2, 0)
end

local function render(folder: Instance, territory: any, estate: any, pid: string)
	unrender(folder, pid)
	local entry = estate.layout[pid]
	local item = entry and Catalog.get(entry.i)
	local base = entry and BuildService.itemCFrame(territory, entry)
	if not entry or not item or not base then
		return
	end
	local color = entry.c and Build.PALETTE[entry.c]
	local material = entry.m and Build.MATERIALS[entry.m]
	local accent = entry.a and Build.PALETTE[entry.a]
	-- Piso de andar alto fica logo abaixo do nível do andar. Com ele em cima do
	-- nível, o fundo das peças do andar coincidia com o fundo da laje e, de
	-- baixo, aparecia como furo preto no forro (quadros MH e MI, adf62c0).
	if item.shape == "floor" and (entry.f or 0) > 0 then
		base = base * CFrame.new(0, -(item.h or 0), 0)
	end
	local model = ItemModel.build(RBX, item, Estate.CELL, base, {
		color = color,
		material = material,
		accent = accent,
		floors = EstateLogic.topFloor(estate, Estate) + 1,
		floorHeight = Estate.FLOOR_HEIGHT,
		assets = assetModel,
	})
	model.Name = pid
	WorldService.applyNight(model)
	model:SetAttribute("Pid", pid)
	model:SetAttribute("ItemId", entry.i)
	model:SetAttribute("X", entry.x)
	model:SetAttribute("Z", entry.z)
	model:SetAttribute("F", entry.f or 0)
	-- Estilo salvo (o cliente usa para desfazer pintura e vender).
	model:SetAttribute("C", entry.c)
	model:SetAttribute("M", entry.m)
	model:SetAttribute("A", entry.a)
	model:SetAttribute("O", entry.o)
	-- Não custou dinheiro (presente ou peça de teste): sem crédito na troca.
	model:SetAttribute("Free", if entry.g or entry.t == 0 then true else nil)
	model:SetAttribute("R", entry.r)
	model:SetAttribute("C", entry.c)
	model:SetAttribute("M", entry.m)
	model.Parent = folder
	local key = keyOf(folder)
	modelsOf[key] = modelsOf[key] or {}
	modelsOf[key][pid] = model
end

-- Segundos de montagem por quadro. Por tempo, e não por quantidade: um caixa
-- custa muito mais que um piso.
local RENDER_SLICE = 0.006

-- Montagem em andamento por território. Montar leva vários quadros: se o dono
-- troca de terreno no meio (Modo de teste) ou sai, a montagem antiga para, senão
-- peças de um terreno apareceriam no outro.
local building: { [string]: number } = {}

-- Tira as peças da pasta em pedaços. Só as que estavam lá no começo: as que
-- entrarem durante a limpeza ficam. Para se outra montagem ou limpeza começar.
local function clearItems(folder: Instance, id: string, mine: number): boolean
	local since = os.clock()
	for _, child in folder:GetChildren() do
		if building[id] ~= mine then
			return false
		end
		child:Destroy()
		if os.clock() - since > RENDER_SLICE then
			task.wait()
			since = os.clock()
		end
	end
	return building[id] == mine
end

local function renderAll(player: Player, estate: any, model: Model)
	local territory = EstateService.territoryOf(player)
	local folder = model:FindFirstChild("Items")
	if not territory or not folder then
		return
	end
	modelsOf[territory.id] = nil
	local mine = (building[territory.id] or 0) + 1
	building[territory.id] = mine
	local pids = {}
	for pid in estate.layout do
		table.insert(pids, pid)
	end
	-- De baixo para cima: quem entra primeiro acha o térreo pronto.
	table.sort(pids, function(a, b)
		local fa, fb = estate.layout[a].f or 0, estate.layout[b].f or 0
		if fa ~= fb then
			return fa < fb
		end
		return a < b
	end)
	-- Normalmente já está vazia (EstateService espera a limpeza).
	if not clearItems(folder, territory.id, mine) then
		return
	end
	local since = os.clock()
	for _, pid in pids do
		if building[territory.id] ~= mine or EstateService.territoryId(player) ~= territory.id then
			return -- saiu no meio do caminho
		end
		render(folder, territory, estate, pid)
		if os.clock() - since > RENDER_SLICE then
			task.wait() -- espalha construções grandes por vários quadros
			since = os.clock()
		end
	end
end

local function context(player: Player): (any?, any?, Instance?)
	local profile = DataService.getProfile(player)
	local territory, model = EstateService.territoryOf(player)
	local folder = model and model:FindFirstChild("Items")
	if not profile or not territory or not folder then
		return nil, nil, nil
	end
	return profile, territory, folder
end

local function place(
	player: Player,
	itemId: string,
	x: number,
	z: number,
	f: number,
	r: number,
	c: number?,
	m: number?,
	quoted: number?
)
	local profile, territory, folder = context(player)
	if not profile then
		return
	end
	local estate = profile.estate
	local ctx = BuildService.ctxFor(estate)
	if not BuildLogic.validStyle(c, m, ctx) then
		return
	end
	-- Presente guardado (recompensas): a primeira colocação não custa nada.
	local gift = not SpotLogic.isSpot(itemId) and RewardLogic.invCount(profile.rewards, itemId) > 0
	local budget = if gift then math.huge else profile.personal.cash
	local ok, err = BuildLogic.validatePlace(estate.layout, ctx, itemId, x, z, f, r, budget)
	local replaced: { string }? = nil
	local price = 0
	if not ok and err == "blocked" then
		-- Janela/porta sobre parede existente: troca, cobrando a diferença.
		local okReplace, errReplace, pids, cost =
			BuildLogic.replacePlan(estate.layout, ctx, itemId, x, z, f, r, profile.personal.cash)
		if okReplace then
			ok, err, replaced, price = true, nil, pids, cost :: number
		elseif errReplace ~= "blocked" then
			err = errReplace
		end
	end
	if not ok then
		notify(player, `notify.build.{err}`)
		return
	end
	local item = Catalog.get(itemId) :: Catalog.Item
	if replaced then
		gift = false -- troca de parede cobra só a diferença, nunca usa presente
	elseif not gift then
		price = BuildLogic.priceFor(estate.layout, ctx, item)
	end
	-- Vaga nova: o jogador precisa ter confirmado exatamente este preço. O
	-- direito fica para sempre e vale para qualquer vaga colocada depois.
	local unlocking = SpotLogic.isSpot(itemId) and price > 0
	if unlocking and quoted ~= price then
		notify(player, "notify.build.parking_price")
		return
	end
	local pidPreview = `p{estate.seq + 1}`
	if price > 0 then
		local paid = EconomyService.transact(player, {
			id = `build_{player.UserId}_{pidPreview}_{estate.seq}`,
			from = "personal",
			amount = price,
			reason = if unlocking
				then "build.spot"
				elseif replaced then "build.replace"
				else "build.buy",
			category = "spend",
		})
		if not paid then
			notify(player, "notify.noFunds")
			return
		end
	elseif price < 0 then
		-- Troca por peça mais barata: a diferença volta.
		EconomyService.transact(player, {
			id = `build_{player.UserId}_{pidPreview}_{estate.seq}`,
			to = "personal",
			amount = -price,
			reason = "build.replace",
			category = "refund",
		})
	end
	if unlocking then
		estate.spots = math.max(estate.spots, SpotLogic.installed(estate.layout)) + 1
		notify(player, "notify.build.parking_bought", { n = estate.spots })
	end
	local restorable: { { pid: string, e: any } } = {}
	if replaced then
		-- Mantém a cor/material da parede antiga quando o jogador não escolheu.
		local first = estate.layout[replaced[1]]
		if c == nil and first then
			c = first.c
		end
		if m == nil and first then
			m = first.m
		end
		for _, old in replaced do
			table.insert(restorable, { pid = old, e = table.clone(estate.layout[old]) })
			if estate.layout[old].g and profile.rewards then
				-- Presente trocado volta para a lista de presentes.
				RewardLogic.invAdd(profile.rewards, estate.layout[old].i, 1, Rewards, true)
			end
			estate.layout[old] = nil
			LayoutView.touch(estate.layout)
			unrender(folder :: Instance, old)
		end
		notify(
			player,
			if price < 0 then "notify.build.replacedBack" else "notify.build.replaced",
			{ count = #replaced, price = math.abs(price) }
		)
	end
	local pid = BuildLogic.place(estate, itemId, x, z, f, r, os.time(), c, m)
	LayoutView.touch(estate.layout)
	if replaced then
		-- Desfazer a troca (retirar logo depois) devolve só a diferença paga e
		-- recoloca as paredes antigas; depois da janela volta o preço da peça,
		-- que já foi pago entre a parede antiga e a diferença. Ver remove().
		estate.layout[pid].rp = restorable
		estate.layout[pid].rc = price
	end
	if gift and RewardLogic.invTake(profile.rewards, itemId) then
		estate.layout[pid].g = true -- vender devolve ao inventário, sem dinheiro
	end
	render(folder :: Instance, territory, estate, pid)
	StateService.markDirty(player)
	TutorialService.complete(player, "build")
end

local recentlySold: { [Player]: { [string]: { e: any, refund: number, at: number } } } = {}
local RESTORE_WINDOW = 120 -- segundos para desfazer uma venda

local function remove(player: Player, pid: string)
	local profile, territory, folder = context(player)
	if not profile then
		return
	end
	local estate = profile.estate
	local entry = estate.layout[pid]
	local item = entry and Catalog.get(entry.i)
	if not entry or not item then
		return
	end
	local ctx = BuildService.ctxFor(estate)
	if BuildLogic.supports(estate.layout, ctx, pid) then
		notify(player, "notify.build.supports")
		return
	end
	-- Desfazer uma troca (dentro da janela): devolve a diferença paga e põe
	-- as peças antigas de volta, com a mesma cor e o mesmo id.
	if type(entry.rp) == "table" and os.time() - entry.t <= ctx.undoWindow then
		local others = table.clone(estate.layout)
		others[pid] = nil
		for _, old in entry.rp do
			local e = old.e
			if
				type(old.pid) ~= "string"
				or not BuildLogic.isValidEntry(e)
				or others[old.pid] ~= nil
				or not BuildLogic.validatePlace(
					others,
					ctx,
					e.i,
					e.x,
					e.z,
					e.f or 0,
					e.r,
					math.huge
				)
			then
				notify(player, "notify.build.blocked")
				return
			end
			others[old.pid] = e
		end
		local back = if type(entry.rc) == "number" then entry.rc else 0
		-- Presentes que voltaram para a lista precisam ainda estar lá.
		local gifts: { [string]: number } = {}
		for _, old in entry.rp do
			if old.e.g then
				gifts[old.e.i] = (gifts[old.e.i] or 0) + 1
			end
		end
		for id, n in gifts do
			if RewardLogic.invCount(profile.rewards, id) < n then
				notify(player, "notify.build.blocked")
				return
			end
		end
		if back < 0 then
			-- A troca tinha devolvido dinheiro: desfazer cobra de novo.
			local paid = EconomyService.transact(player, {
				id = `unreplace_{player.UserId}_{pid}`,
				from = "personal",
				amount = -back,
				reason = "build.replace",
				category = "spend",
			})
			if not paid then
				notify(player, "notify.noFunds")
				return
			end
		end
		for id, n in gifts do
			for _ = 1, n do
				RewardLogic.invTake(profile.rewards, id)
			end
		end
		estate.layout[pid] = nil
		LayoutView.touch(estate.layout)
		if back > 0 then
			EconomyService.transact(player, {
				id = `unreplace_{player.UserId}_{pid}`,
				to = "personal",
				amount = back,
				reason = "build.sell",
				category = "refund",
			})
		end
		unrender(folder :: Instance, pid)
		for _, old in entry.rp do
			estate.layout[old.pid] = old.e
			LayoutView.touch(estate.layout)
			render(folder :: Instance, territory, estate, old.pid)
		end
		StateService.markDirty(player)
		return
	end
	local refund = BuildLogic.refundFor(entry, item, ctx)
	if refund == 0 and entry.t == 0 then
		notify(player, "notify.build.freePiece")
	end
	if SpotLogic.isSpot(entry.i) then
		-- Vaga não se vende: sai do terreno e fica guardada.
		refund = 0
		notify(player, "notify.build.parking_stored")
	end
	if entry.g and profile.rewards then
		-- Presente: volta para o inventário; nunca vira dinheiro.
		refund = 0
		RewardLogic.invAdd(profile.rewards, entry.i, 1, Rewards, true)
		notify(player, "notify.reward.returned", { name = `@item.{entry.i}` })
	end
	estate.layout[pid] = nil
	LayoutView.touch(estate.layout)
	-- Guarda a venda por alguns instantes para o "desfazer" (RestoreItem)
	-- devolver a peça pelo mesmo valor recebido, sem perda nem ganho.
	local sold = recentlySold[player] or {}
	for oldPid, info in sold do
		if os.clock() - info.at > RESTORE_WINDOW then
			sold[oldPid] = nil
		end
	end
	sold[pid] = { e = entry, refund = refund, at = os.clock() }
	recentlySold[player] = sold
	if refund > 0 then
		EconomyService.transact(player, {
			id = `sell_{player.UserId}_{pid}_{math.floor(os.clock() * 1000)}`,
			to = "personal",
			amount = refund,
			reason = "build.sell",
			category = "refund",
		})
	end
	unrender(folder :: Instance, pid)
	StateService.markDirty(player)
end

-- Desfazer uma venda: a peça volta no mesmo lugar, com o mesmo id e estilo,
-- pagando de volta exatamente o que a venda rendeu.
local function restore(player: Player, pid: string)
	local profile, territory, folder = context(player)
	local sold = recentlySold[player] and recentlySold[player][pid]
	if not profile or not sold or os.clock() - sold.at > RESTORE_WINDOW then
		return
	end
	local estate = profile.estate
	local e = sold.e
	local ctx = BuildService.ctxFor(estate)
	if estate.layout[pid] ~= nil then
		return
	end
	-- A vaga guardada pode já ter ido para outro lugar: desfazer não cria outra.
	if (SpotLogic.priceOf(estate.layout, estate.spots, e.i) or 0) > 0 then
		notify(player, "notify.build.parking_used")
		return
	end
	if e.o then
		ctx.placeRule = nil -- vaga antiga volta com o asfalto próprio
	end
	local ok, err =
		BuildLogic.validatePlace(estate.layout, ctx, e.i, e.x, e.z, e.f or 0, e.r, math.huge)
	if not ok then
		notify(player, `notify.build.{err}`)
		return
	end
	if sold.refund > 0 then
		local paid = EconomyService.transact(player, {
			id = `restore_{player.UserId}_{pid}_{math.floor(sold.at * 1000)}`,
			from = "personal",
			amount = sold.refund,
			reason = "build.buy",
			category = "spend",
		})
		if not paid then
			notify(player, "notify.noFunds")
			return
		end
	end
	if e.g and not RewardLogic.invTake(profile.rewards, e.i) then
		return -- o presente já foi colocado em outro lugar
	end
	recentlySold[player][pid] = nil
	estate.layout[pid] = e
	LayoutView.touch(estate.layout)
	render(folder :: Instance, territory, estate, pid)
	StateService.markDirty(player)
end

local function paint(player: Player, pid: string, c: number?, m: number?)
	local profile, territory, folder = context(player)
	if not profile then
		return
	end
	local estate = profile.estate
	local entry = estate.layout[pid]
	if not entry or not BuildLogic.validStyle(c, m, BuildService.ctxFor(estate)) then
		return
	end
	entry.c, entry.m = c, m
	render(folder :: Instance, territory, estate, pid)
	StateService.markDirty(player)
end

-- Cor só dos detalhes (pés, molduras, bases). nil volta ao tom automático.
local function paintAccent(player: Player, pid: string, a: number?)
	local profile, territory, folder = context(player)
	if not profile then
		return
	end
	local estate = profile.estate
	local entry = estate.layout[pid]
	if not entry then
		return
	end
	entry.a = a
	render(folder :: Instance, territory, estate, pid)
	StateService.markDirty(player)
end

local function move(player: Player, pid: string, x: number, z: number, f: number, r: number)
	local profile, territory, folder = context(player)
	if not profile then
		return
	end
	local estate = profile.estate
	local ok, err =
		BuildLogic.validateMove(estate.layout, BuildService.ctxFor(estate), pid, x, z, f, r)
	if not ok then
		notify(player, `notify.build.{err}`)
		return
	end
	BuildLogic.move(estate, pid, x, z, f, r)
	LayoutView.touch(estate.layout)
	render(folder :: Instance, territory, estate, pid)
	StateService.markDirty(player)
end

local function moveGroup(player: Player, pids: { string }, dx: number, dz: number)
	local profile, territory, folder = context(player)
	if not profile then
		return
	end
	local estate = profile.estate
	local ok, err =
		BuildLogic.validateMoveGroup(estate.layout, BuildService.ctxFor(estate), pids, dx, dz)
	if not ok then
		notify(player, `notify.build.{err}`)
		return
	end
	for _, pid in pids do
		local e = estate.layout[pid]
		BuildLogic.move(estate, pid, e.x + dx, e.z + dz, e.f or 0, e.r)
	end
	LayoutView.touch(estate.layout)
	for _, pid in pids do
		render(folder :: Instance, territory, estate, pid)
	end
	StateService.markDirty(player)
end

local function copyGroup(player: Player, pids: { string }, dx: number, dz: number)
	local profile, territory, folder = context(player)
	if not profile then
		return
	end
	local estate = profile.estate
	local ctx = BuildService.ctxFor(estate)
	local ok, err, total =
		BuildLogic.validateCopyGroup(estate.layout, ctx, pids, dx, dz, profile.personal.cash)
	if not ok then
		notify(player, `notify.build.{err}`)
		return
	end
	if total > 0 then
		local paid = EconomyService.transact(player, {
			id = `buildcopy_{player.UserId}_{estate.seq}`,
			from = "personal",
			amount = total,
			reason = "build.buy",
			category = "spend",
		})
		if not paid then
			notify(player, "notify.noFunds")
			return
		end
	end
	local now = os.time()
	local copies = 0
	for _, pid in BuildLogic.copyOrder(estate.layout, ctx, pids) do
		local e = estate.layout[pid]
		local newPid =
			BuildLogic.place(estate, e.i, e.x + dx, e.z + dz, e.f or 0, e.r, now, e.c, e.m)
		estate.layout[newPid].a = e.a
		LayoutView.touch(estate.layout)
		render(folder :: Instance, territory, estate, newPid)
		copies += 1
	end
	notify(player, "notify.build.copied", { count = copies, price = total })
	StateService.markDirty(player)
end

-- Favorito do catálogo (liga/desliga). Até 40 itens, só ids do catálogo.
local FAVORITES_MAX = 40
local function toggleFavorite(player: Player, itemId: string)
	local profile = DataService.getProfile(player)
	if not profile or not Catalog.get(itemId) then
		return
	end
	local favs = profile.settings.favs or {}
	if favs[itemId] then
		favs[itemId] = nil
	else
		local n = 0
		for _ in favs do
			n += 1
		end
		if n >= FAVORITES_MAX then
			return
		end
		favs[itemId] = true
	end
	profile.settings.favs = favs
	StateService.markDirty(player)
end

-- Cores salvas do pincel (fila 14): até 8, a mais recente primeiro, sem
-- repetir. Só índices válidos da paleta/materiais.
local SWATCHES_MAX = 8
local function saveSwatch(player: Player, c: number, m: number?)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local sw = profile.settings.sw or {}
	for i = #sw, 1, -1 do
		if sw[i].c == c and sw[i].m == m then
			table.remove(sw, i)
		end
	end
	table.insert(sw, 1, { c = c, m = m })
	while #sw > SWATCHES_MAX do
		table.remove(sw)
	end
	profile.settings.sw = sw
	StateService.markDirty(player)
	notify(player, "notify.build.swatchSaved", { n = #sw })
end

local function removeSwatch(player: Player, index: number)
	local profile = DataService.getProfile(player)
	local sw = profile and profile.settings.sw
	if profile and sw and sw[index] then
		table.remove(sw, index)
		StateService.markDirty(player)
	end
end

-- Elevadores: uma cabine com fila por elevador (ElevatorLogic). O pedido só
-- entra se o desembarque do andar de destino estiver livre e com piso.
local cars: { [Player]: { [string]: ElevatorLogic.Car } } = {}

local function elevatorExitClear(folder: Instance, base: CFrame, item: any, floor: number): boolean
	local W, D = item.w * Estate.CELL, item.d * Estate.CELL
	local y = floor * Estate.FLOOR_HEIGHT
	local ok, clear = pcall(function()
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { folder }
		local at = base * CFrame.new(0, y + 2.8, D / 2 + 1.8)
		for _, hit in Workspace:GetPartBoundsInBox(at, Vector3.new(W - 1, 3, 3), params) do
			if hit.CanCollide then
				return false
			end
		end
		if floor > 0 then
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Include
			rp.FilterDescendantsInstances = { folder }
			local from = (base * CFrame.new(0, y + 1.5, D / 2 + 1.8)).Position
			if not Workspace:Raycast(from, Vector3.new(0, -3, 0), rp) then
				return false
			end
		end
		return true
	end)
	return not ok or clear == true
end

local function elevatorRoot(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

-- Andar em que a pessoa está perto do elevador (nil se longe da coluna).
local function elevatorFloorOf(base: CFrame, root: BasePart): number?
	local p = root.Position
	local flat = Vector3.new(p.X - base.Position.X, 0, p.Z - base.Position.Z)
	if flat.Magnitude > ELEVATOR_REACH then
		return nil
	end
	local f = math.floor((p.Y - base.Position.Y) / Estate.FLOOR_HEIGHT + 0.5)
	return math.clamp(f, -Estate.BASEMENT_FLOORS, Estate.MAX_FLOORS - 1)
end

-- Quem chama pode ser o dono ou um visitante: o elevador é do dono do
-- território `territoryId`, e a cabine (com fila) também.
local function useElevator(player: Player, territoryId: string, pid: string, floor: number)
	local ownerId = EstateService.ownerOf(territoryId)
	local owner = ownerId and game:GetService("Players"):GetPlayerByUserId(ownerId)
	if not owner then
		return
	end
	local profile, territory, folder = context(owner)
	if not profile or not folder then
		return
	end
	local estate = profile.estate
	local entry = estate.layout[pid]
	local item = entry and Catalog.get(entry.i)
	if not entry or not item or item.special ~= "elevator" then
		return
	end
	if not EstateLogic.floorAllowed(estate, floor, Estate) then
		notify(player, "notify.build.floor_locked")
		return
	end
	local base = BuildService.itemCFrame(territory, entry) :: CFrame
	local root = elevatorRoot(player)
	local from = root and elevatorFloorOf(base, root)
	if not from then
		return
	end
	if not elevatorExitClear(folder, base, item, floor) then
		notify(player, "elevator.blocked", { floor = floor + 1 })
		return
	end
	cars[owner] = cars[owner] or {}
	local mine = cars[owner] :: { [string]: ElevatorLogic.Car }
	local car = mine[pid]
	if not car then
		car = ElevatorLogic.new(0)
		mine[pid] = car
	end
	-- Trocar de destino: sai da fila antiga e entra de novo no fim.
	ElevatorLogic.cancel(car, player)
	local ok, why = ElevatorLogic.request(car, player, from, floor, os.clock())
	if not ok then
		if why ~= "same_floor" then
			notify(player, "elevator." .. tostring(why))
		end
		return
	end
	local pos = ElevatorLogic.position(car, player) or 1
	if pos > 1 then
		notify(player, "elevator.waiting", { n = pos - 1 })
	end
end

local function elevatorTick()
	local now = os.clock()
	for player, mine in cars do
		local profile, territory, folder = context(player)
		if not profile or not folder then
			continue
		end
		for pid, car in mine do
			local entry = profile.estate.layout[pid]
			local model = BuildService.modelOf(folder, pid)
			if not entry or not model then
				mine[pid] = nil
				continue
			end
			local base = BuildService.itemCFrame(territory, entry) :: CFrame
			for _, e in ElevatorLogic.step(car, now) do
				if e.kind == "timeout" then
					notify(e.who, "elevator.timeout")
				elseif e.kind == "board" then
					for _, who in e.who do
						local root = elevatorRoot(who)
						if not root or elevatorFloorOf(base, root) ~= e.floor then
							ElevatorLogic.cancel(car, who)
							notify(who, "elevator.missed")
						end
					end
				elseif e.kind == "arrive" then
					for _, who in e.who do
						local root = elevatorRoot(who)
						-- Recuperação: quem saiu de perto não é teleportado.
						if root and elevatorFloorOf(base, root) then
							root.CFrame = base
								* CFrame.new(0, (e.floor :: number) * Estate.FLOOR_HEIGHT + 3.5, 0)
							notify(who, "elevator.arrived", { floor = (e.floor :: number) + 1 })
						end
					end
				end
			end
			local level = ElevatorLogic.level(car, now)
			-- Quem está na cabine viaja com ela (sobe e desce junto).
			if car.phase == "ride" then
				for _, who in car.riders do
					local root = elevatorRoot(who)
					if root then
						local at = (base * CFrame.new(0, level * Estate.FLOOR_HEIGHT + 3.5, 0)).Position
						root.CFrame = CFrame.new(at) * root.CFrame.Rotation
						pcall(function()
							root.AssemblyLinearVelocity = Vector3.zero
						end)
					end
				end
			end
			model:SetAttribute("Car", math.floor(level * 100 + 0.5) / 100)
			local doors = -1
			if car.phase ~= "idle" and car.untilT - now < ElevatorLogic.DOORS then
				doors = car.target
			end
			model:SetAttribute("Doors", doors)
		end
	end
end

-- Monta uma planta pronta sem cobrar (ferramenta de teste, nunca em produção).
-- Cada peça passa pela mesma validação de colocar; as inválidas são puladas.
-- Peças que a loja, as máquinas e a equipe consultam: tudo menos piso, parede
-- e forro (portas e docas ficam). A mesma lista é reaproveitada até o terreno
-- mudar, então as contas de cada segundo não percorrem o terreno inteiro.
local function works(itemId: string): boolean
	local item = Catalog.get(itemId)
	return item == nil
		or item.layer == "object"
		or item.special ~= nil
		or Store.DOORS[itemId] == true
		or (Products.DOCK_ITEMS :: any)[itemId] ~= nil
end

local EMPTY: { [string]: any } = table.freeze({}) :: any
function BuildService.workingLayout(profile: any): { [string]: any }
	local layout = profile.estate and profile.estate.layout
	return if layout then LayoutView.of(layout, works, os.clock()) else EMPTY
end

function BuildService.devBuild(player: Player, entries: { any }): (number, number)
	local profile, territory, folder = context(player)
	if not profile then
		return 0, 0
	end
	local estate = profile.estate
	local placed, skipped = 0, 0
	for _, e in entries do
		local ctx = BuildService.ctxFor(estate)
		if BuildLogic.validatePlace(estate.layout, ctx, e.i, e.x, e.z, e.f, e.r, math.huge) then
			local pid = BuildLogic.place(estate, e.i, e.x, e.z, e.f, e.r, 0)
			render(folder :: Instance, territory, estate, pid)
			placed += 1
		else
			skipped += 1
		end
	end
	LayoutView.touch(estate.layout)
	-- Ferramenta de teste: as vagas da cena já vêm desbloqueadas.
	estate.spots = math.max(estate.spots, SpotLogic.installed(estate.layout))
	StateService.markDirty(player)
	notify(player, "dev.demoBuilt", { placed = placed, skipped = skipped })
	return placed, skipped
end

-- Ferramenta de teste: põe muitas peças já conferidas (DemoFill), espalhadas
-- por vários quadros. Devolve quantas entraram.
function BuildService.devFill(player: Player, entries: { any }): number
	local profile, territory, folder = context(player)
	if not profile then
		return 0
	end
	local estate = profile.estate
	local placed = 0
	local since = os.clock()
	for _, e in entries do
		if DataService.getProfile(player) ~= profile then
			break -- saiu do Modo de teste no meio
		end
		local pid = BuildLogic.place(estate, e.i, e.x, e.z, e.f, e.r, 0)
		render(folder :: Instance, territory, estate, pid)
		placed += 1
		if os.clock() - since > RENDER_SLICE then
			LayoutView.touch(estate.layout)
			task.wait()
			since = os.clock()
		end
	end
	LayoutView.touch(estate.layout)
	estate.spots = math.max(estate.spots, SpotLogic.installed(estate.layout))
	StateService.markDirty(player)
	return placed
end

function BuildService.init()
	EstateService.onMaterialized(renderAll)
	EstateService.onChanged(function(player, estate, model)
		-- Andar novo: os elevadores crescem até ele.
		local territory = EstateService.territoryOf(player)
		local folder = model:FindFirstChild("Items")
		if not territory or not folder then
			return
		end
		for pid, entry in estate.layout do
			local item = Catalog.get(entry.i)
			if item and item.special == "elevator" then
				render(folder, territory, estate, pid)
			end
		end
	end)
	EstateService.setCleaner(function(model)
		local id = model.Name
		modelsOf[id] = nil
		local mine = (building[id] or 0) + 1
		building[id] = mine
		local folder = model:FindFirstChild("Items")
		if folder then
			clearItems(folder, id, mine)
		end
	end)
end

local function isPid(v: any): boolean
	return Validate.string(v, 12, "^p%d+$")
end

local function isStyle(v: any, max: number): boolean
	return v == nil or Validate.integer(v, 1, max)
end

function BuildService.start()
	game:GetService("Players").PlayerRemoving:Connect(function(p)
		recentlySold[p] = nil
		cars[p] = nil
		for _, mine in cars do
			for _, car in mine do
				ElevatorLogic.cancel(car, p)
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.1)
			local ok, err = pcall(elevatorTick)
			if not ok then
				warn("[Elevador]", err)
			end
		end
	end)
	local grid = Estate.gridCells()
	SecurityService.listen("PlaceItem", {
		-- Arrastar uma fileira de pisos/paredes manda várias peças de uma vez.
		capacity = 40,
		perSecond = 20,
		validate = function(
			itemId: any,
			x: any,
			z: any,
			f: any,
			r: any,
			c: any,
			m: any,
			quoted: any,
			...
		)
			return select("#", ...) == 0
				and (quoted == nil or Validate.integer(quoted, 1, ParkingSpots.MAX_PRICE))
				and Validate.identifier(itemId, 32)
				and Validate.integer(x, 0, grid - 1)
				and Validate.integer(z, 0, grid - 1)
				and Validate.integer(f, -Estate.BASEMENT_FLOORS, Estate.MAX_FLOORS - 1)
				and Validate.integer(r, 0, 3)
				and isStyle(c, #Build.PALETTE)
				and isStyle(m, #Build.MATERIALS)
		end,
	}, place)

	SecurityService.listen("RemoveItem", {
		capacity = 12,
		perSecond = 6,
		validate = function(pid: any, ...)
			return select("#", ...) == 0 and isPid(pid)
		end,
	}, remove)

	SecurityService.listen("PaintItem", {
		capacity = 12,
		perSecond = 6,
		validate = function(pid: any, c: any, m: any, ...)
			return select("#", ...) == 0
				and isPid(pid)
				and isStyle(c, #Build.PALETTE)
				and isStyle(m, #Build.MATERIALS)
		end,
	}, paint)

	SecurityService.listen("RestoreItem", {
		capacity = 12,
		perSecond = 6,
		validate = function(pid: any, ...)
			return select("#", ...) == 0 and isPid(pid)
		end,
	}, restore)

	SecurityService.listen("PaintAccent", {
		capacity = 12,
		perSecond = 6,
		validate = function(pid: any, a: any, ...)
			return select("#", ...) == 0 and isPid(pid) and isStyle(a, #Build.PALETTE)
		end,
	}, paintAccent)

	SecurityService.listen("MoveItem", {
		capacity = 12,
		perSecond = 6,
		validate = function(pid: any, x: any, z: any, f: any, r: any, ...)
			return select("#", ...) == 0
				and isPid(pid)
				and Validate.integer(x, 0, grid - 1)
				and Validate.integer(z, 0, grid - 1)
				and Validate.integer(f, -Estate.BASEMENT_FLOORS, Estate.MAX_FLOORS - 1)
				and Validate.integer(r, 0, 3)
		end,
	}, move)

	SecurityService.listen("MoveItems", {
		capacity = 8,
		perSecond = 4,
		validate = function(pids: any, dx: any, dz: any, ...)
			if select("#", ...) ~= 0 or type(pids) ~= "table" then
				return false
			end
			local n = 0
			for k, v in pids do
				n += 1
				if type(k) ~= "number" or not isPid(v) then
					return false
				end
			end
			return n >= 1
				and n <= BuildLogic.GROUP_MAX
				and n == #pids
				and Validate.integer(dx, -grid, grid)
				and Validate.integer(dz, -grid, grid)
		end,
	}, moveGroup)

	SecurityService.listen("CopyItems", {
		capacity = 4,
		perSecond = 1,
		validate = function(pids: any, dx: any, dz: any, ...)
			if select("#", ...) ~= 0 or type(pids) ~= "table" then
				return false
			end
			local n = 0
			for k, v in pids do
				n += 1
				if type(k) ~= "number" or not isPid(v) then
					return false
				end
			end
			return n >= 1
				and n <= BuildLogic.GROUP_MAX
				and n == #pids
				and Validate.integer(dx, -grid, grid)
				and Validate.integer(dz, -grid, grid)
		end,
	}, copyGroup)

	SecurityService.listen("SaveSwatch", {
		capacity = 4,
		perSecond = 2,
		validate = function(c: any, m: any, ...)
			return select("#", ...) == 0
				and Validate.integer(c, 1, #Build.PALETTE)
				and isStyle(m, #Build.MATERIALS)
		end,
	}, saveSwatch)

	SecurityService.listen("RemoveSwatch", {
		capacity = 4,
		perSecond = 2,
		validate = function(index: any, ...)
			return select("#", ...) == 0 and Validate.integer(index, 1, SWATCHES_MAX)
		end,
	}, removeSwatch)

	SecurityService.listen("ToggleFavorite", {
		capacity = 6,
		perSecond = 3,
		validate = function(itemId: any, ...)
			return select("#", ...) == 0 and Validate.identifier(itemId, 40)
		end,
	}, toggleFavorite)

	SecurityService.listen("UseElevator", {
		capacity = 3,
		perSecond = 1,
		validate = function(territoryId: any, pid: any, floor: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(territoryId, 8)
				and isPid(pid)
				and Validate.integer(floor, -Estate.BASEMENT_FLOORS, Estate.MAX_FLOORS - 1)
		end,
	}, useElevator)
end

return BuildService
