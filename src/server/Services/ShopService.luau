--!strict
--[[
	ShopService: centro de distribuição e depósito do minimercado (V0.3a).
	Ver docs/V0.3_PLAN.md e GDD, "Logística física".

	- SupplyBuy(productId, boxes): pedido com entrega do fornecedor. O servidor
	  valida produto, quantidade, doca, espaço e caixa da LOJA (business:minimarket),
	  cobra pelo EconomyService e registra o lote no perfil.
	- A cada segundo, lotes vencidos chegam à doca e entram no estoque uma única
	  vez (StockLogic.deliverDue).
	- BusinessTransfer("fund" | "withdraw", amount): aporte e retirada entre a
	  carteira pessoal e o caixa da loja.
	- Visual: as caixas aparecem nos porta-paletes e paletes conforme o estoque.

	Loja (V0.3c/d):
	- StockShelf(pid, produto) e RestockAll(): caixas do depósito para os
	  expositores (ShopLogic.stockShelf / restockAll).
	- ShopOpen(aberta): abre se houver porta, caixa e produto exposto.
	- A cada segundo a simulação (ShopLogic.step) gera clientes; cada venda vira
	  "revenue" no caixa da loja pelo EconomyService. Os bonecos que andam pela
	  loja são só visuais (World/CustomerVisuals).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local PromptText = require(ReplicatedStorage.Shared.Logic.PromptText)
local ManagerLogic = require(ReplicatedStorage.Shared.Logic.ManagerLogic)
local StaffLogic = require(ReplicatedStorage.Shared.Logic.StaffLogic)
local DriverLogic = require(ReplicatedStorage.Shared.Logic.DriverLogic)
local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local City = require(ReplicatedStorage.Shared.Config.City)
local DriveThru = require(ReplicatedStorage.Shared.Config.DriveThru)
local Fuel = require(ReplicatedStorage.Shared.Config.Fuel)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local ProfileSchema = require(script.Parent.Parent.Core.ProfileSchema)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local Parking = require(ReplicatedStorage.Shared.Logic.Parking)
local SpotLogic = require(ReplicatedStorage.Shared.Logic.SpotLogic)
local BuildLogic = require(ReplicatedStorage.Shared.Logic.BuildLogic)
local DevFill = require(ReplicatedStorage.Shared.Logic.DevFill)
local RecipeLogic = require(ReplicatedStorage.Shared.Logic.RecipeLogic)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.ShopLogic)
local NavLogic = require(ReplicatedStorage.Shared.Logic.NavLogic)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local BankLogic = require(ReplicatedStorage.Shared.Logic.BankLogic)
local DealerLogic = require(ReplicatedStorage.Shared.Logic.DealerLogic)
local WorkshopLogic = require(ReplicatedStorage.Shared.Logic.WorkshopLogic)
local CinemaLogic = require(ReplicatedStorage.Shared.Logic.CinemaLogic)
local HotelLogic = require(ReplicatedStorage.Shared.Logic.HotelLogic)
local GymLogic = require(ReplicatedStorage.Shared.Logic.GymLogic)
local ContractLogic = require(ReplicatedStorage.Shared.Logic.ContractLogic)
local FleetLogic = require(ReplicatedStorage.Shared.Logic.FleetLogic)
local Vehicles = require(ReplicatedStorage.Shared.Config.Vehicles)
local CampaignLogic = require(ReplicatedStorage.Shared.Logic.CampaignLogic)
local RewardLogic = require(ReplicatedStorage.Shared.Logic.RewardLogic)
local LayoutView = require(ReplicatedStorage.Shared.Logic.LayoutView)
local MallLogic = require(ReplicatedStorage.Shared.Logic.MallLogic)
local UniformLogic = require(ReplicatedStorage.Shared.Logic.UniformLogic)
local StockLogic = require(ReplicatedStorage.Shared.Logic.StockLogic)
local OrderLogic = require(ReplicatedStorage.Shared.Logic.OrderLogic)
local SupplyBook = require(ReplicatedStorage.Shared.Logic.SupplyBook)
local CustomerVisuals = require(script.Parent.Parent.World.CustomerVisuals)
local DriveThruService = require(script.Parent.DriveThruService)
local FuelService = require(script.Parent.FuelService)
local AttendantPost = require(script.Parent.Parent.World.AttendantPost)
local RoadPoints = require(script.Parent.Parent.World.RoadPoints)
local PaidParkingService = require(script.Parent.PaidParkingService)
local AccessService = require(script.Parent.AccessService)
local BuildService = require(script.Parent.BuildService)
local BakeryService = require(script.Parent.BakeryService)
local MachineService = require(script.Parent.MachineService)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)

local ShopService = {}

-- Saldo único: o dinheiro da loja é o do jogador; relatórios por empresa.
local ACCOUNT = "personal"
local bankTick: (Player, any, any, number) -> ()
local mallTick: (Player, any, any, number) -> ()
local dealerTick: (Player, any, any, number) -> ()
local workshopTick: (Player, any, any, number) -> ()
local cinemaTick: (Player, any, any, number) -> ()
local hotelTick: (Player, any, any, number) -> ()
local gymTick: (Player, any, any, number) -> ()
local gymVisuals: (Player, any, any) -> ()
local cinemaVisuals: (Player, any, any, any) -> ()
local tablePoint: (Player, { [string]: any }, string, number) -> Vector3?
local crowdVisuals: (Player, { [string]: any }, any, string, { [string]: string }) -> ()
local contractTick: (Player, any) -> ()

-- Faxina: mesa suja do salão ou quarto de hotel sujo.
local function cleanSpot(rt: any, shop: any, pid: string): boolean
	if ShopLogic.clean(rt.sim, pid) then
		return true
	end
	if rt.gym and GymLogic.sanitize(rt.gym, pid) then
		return true
	end
	return shop.hotel ~= nil and HotelLogic.clean(shop.hotel, pid)
end
local BUSINESS = Products.BUSINESS_ID
local VISUAL_INTERVAL = 2

type Runtime = {
	costAcc: number,
	salaryAcc: number,
	unpaid: boolean,
	timers: { [string]: number },
	jobs: { [string]: any },
	idle: { [string]: number }, -- rodadas sem tarefa por funcionário (ronda)
	fails: { [string]: number }, -- desistências seguidas por funcionário
	skipUntil: { [string]: number }?, -- expositor deixado de lado após desistência
	blockedNotice: number?, -- último aviso de caminho bloqueado
	managerAcc: number?,
	managerLast: string?,
	managerAt: number?,
	sim: ShopLogic.Sim,
	visuals: CustomerVisuals.Context,
	rng: () -> number,
	-- Cena de compra única (Modo de teste): produto que o cliente procura e
	-- quanto o tempo da loja anda (0,4 = mais devagar, para capturas).
	solo: { want: string, pace: number, focus: Vector3?, since: number?, prev: { any }? }?,
	-- Quem entrou, comprou e desistiu (e por quê) desde que a empresa abriu.
	report: NavLogic.Report?,
	reportAt: number?,
	-- Último lugar mandado a cada um da fila (caixa*100 + posição).
	qslot: { [number]: number }?,
}
local runtimes: { [Player]: Runtime } = {}
-- Tempo máximo de uma tarefa de funcionário (ida, coleta e entrega).

-- Rodada 15:40: a espera pelo boneco (prateleira ou balcão) não tem mais
-- prazo fixo de 20 s. Um vigia acompanha o boneco e só encerra quando ele
-- chegou, parou de avançar ou passou do teto (NavLogic.holdVerdict).
local function watchHold(
	visuals: CustomerVisuals.Context,
	key: number,
	pending: () -> boolean,
	release: () -> ()
)
	local started = os.clock()
	task.spawn(function()
		while pending() do
			task.wait(1)
			if not pending() then
				return
			end
			local verdict = NavLogic.holdVerdict(
				CustomerVisuals.isWalking(visuals, key),
				CustomerVisuals.stalledFor(visuals, key),
				os.clock() - started
			)
			if verdict ~= "wait" then
				release()
				return
			end
		end
	end)
end
-- Distância máxima (studs) do cliente ao balcão para a venda acontecer.
local COUNTER_REACH = 5

-- Diagnóstico das desistências "caminho bloqueado" (QA de tela f3213f5): o
-- último caso e a contagem por motivo ficam num atributo do ReplicatedStorage
-- (só fora da produção), e o medidor mostra. Ex.: "caixa p12 (34,3,96)
-- longe=9.8 chegou=false | 3 caixa, 1 prateleira".
local blockCounts: { [string]: number } = {}
-- Relógio de parede do servidor para o medidor. os.clock não serve: no teste
-- da noite ef2467b (9 h de Play) o medidor marcou 61 min.
local SERVER_START = os.time()

local function noteBlock(kind: string, pid: string?, at: Vector3?, far: number?, reached: boolean?)
	if DataService.environment == "production" then
		return
	end
	blockCounts[kind] = (blockCounts[kind] or 0) + 1
	local where = if at then string.format("(%.0f,%.0f,%.0f)", at.X, at.Y, at.Z) else "(?)"
	local totals = {}
	for k, n in blockCounts do
		table.insert(totals, `{n} {k}`)
	end
	table.sort(totals)
	pcall(function()
		ReplicatedStorage:SetAttribute(
			"EmpireLastBlock",
			string.format(
				-- Minuto do servidor: o medidor mostra o último bloqueio até vir
				-- outro, e no teste adf62c0 um caso só pareceu bloqueio contínuo.
				"%s %s %s longe=%s chegou=%s no minuto %d | %s",
				kind,
				pid or "?",
				where,
				if far then string.format("%.1f", far) else "?",
				tostring(reached),
				math.floor((os.time() - SERVER_START) / 60),
				table.concat(totals, ", ")
			)
		)
	end)
end

-- Contagem da rodada 15:40 (entraram, compraram, desistiram e por quê). Fora
-- da produção vai para o atributo EmpireVisits do ReplicatedStorage, que o
-- medidor mostra e a barra de comandos do Studio lê.
local function noteVisit(rt: Runtime, what: string, cause: string?)
	local now = os.time()
	local report = rt.report or NavLogic.newReport(now)
	rt.report = report
	if what == "entered" then
		report.entered += 1
	elseif what == "bought" then
		report.bought += 1
	else
		NavLogic.noteLeft(report, cause)
	end
	if DataService.environment == "production" then
		return
	end
	if rt.reportAt and now - rt.reportAt < 1 then
		return
	end
	rt.reportAt = now
	pcall(function()
		ReplicatedStorage:SetAttribute("EmpireVisits", NavLogic.format(report, now))
		-- Ritmo de cada caixa (s por cliente), tempo escolhendo e o portão da
		-- entrada: mostra se a lotação baixa vem dos caixas ou do portão.
		local sim = rt.sim
		local lanes = {}
		for lane, avg in sim.laneAvg or {} do
			table.insert(lanes, `{lane}={math.floor(avg + 0.5)}s`)
		end
		table.sort(lanes)
		local g = sim.gateNow
		ReplicatedStorage:SetAttribute(
			"EmpireLanes",
			`caixas {table.concat(lanes, " ")} | escolhendo {math.floor((sim.shopAvg or 0) + 0.5)}s | portão {if g
				then math.floor(g.pipeline)
				else 0}/{if g then math.floor(g.gate) else 0} | na loja {#sim.customers}`
		)
	end)
end

function ShopService.visitReport(player: Player): NavLogic.Report?
	local rt = runtimes[player]
	return rt and rt.report
end

function ShopService.resetVisits(player: Player)
	local rt = runtimes[player]
	if rt then
		rt.report = NavLogic.newReport(os.clock())
		rt.reportAt = nil
		pcall(function()
			ReplicatedStorage:SetAttribute("EmpireVisits", nil)
		end)
	end
end

-- A fila anda: cada um vai para o seu lugar na fila do seu caixa (só quem
-- mudou de lugar recebe o caminho de novo).
local function relayQueue(rt: Runtime)
	local slots = ShopLogic.queueSlots(rt.sim)
	local sent = rt.qslot or {}
	rt.qslot = sent
	for id in sent do
		if not slots[id] then
			sent[id] = nil
		end
	end
	for id, slot in slots do
		local key = slot.lane * 100 + slot.behind
		if sent[id] ~= key then
			sent[id] = key
			CustomerVisuals.queueAt(rt.visuals, id, slot.lane, slot.behind)
		end
	end
end

local function findVisitor(rt: Runtime, id: number): any
	for _, c in rt.sim.customers do
		if c.id == id then
			return c
		end
	end
	return nil
end

-- O que o cliente leva na cesta, para o desenho: "produto:unidades;...".
-- Linhas de estação (montadas no pagamento) não entram.
local function basketItems(visitor: any): string
	local parts = {}
	for _, line in (visitor and visitor.basket) or {} do
		if not line.station and line.u > 0 then
			table.insert(parts, `{line.p}:{line.u}`)
		end
	end
	return table.concat(parts, ";")
end

-- Primeiro copo de açaí do pedido (código do desenho) e a estação que o faz.
local function cupOf(visitor: any): (string?, string?)
	for _, line in (visitor and visitor.basket) or {} do
		if line.station and line.menu == "acai" then
			return RecipeLogic.code({ size = line.p, flavor = line.flavor, extras = line.extras }),
				line.station
		end
	end
	return nil, nil
end

-- Hora do servidor para os desenhos (no Lune dos testes não existe).
local function serverNow(): number
	local ok, now = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return if ok then now else os.clock()
end

-- Desenho do caixa (CheckoutController): o que passa na esteira e quando.
-- Só atributos visuais no modelo do caixa; o dinheiro segue no Ledger.
local function checkoutShow(player: Player, rt: any, lane: number, attrs: { [string]: any })
	local points = rt.visuals.points
	local pid = points and points.lanePids and points.lanePids[lane]
	local _, estate = EstateService.territoryOf(player)
	local items = estate and estate:FindFirstChild("Items")
	local model = pid and items and BuildService.modelOf(items, pid)
	if model then
		for k, v in attrs do
			model:SetAttribute(k, v)
		end
	end
end

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

local function productName(id: string): string
	-- O cliente traduz: mandamos a chave com prefixo "@" (ver HudController).
	return `@product.{id}`
end

-- Só as peças que funcionam (sem piso, parede e forro). Não mude a tabela.
local function layoutOf(profile: any): { [string]: any }
	return BuildService.workingLayout(profile)
end

local refreshReceiving: (Player, any) -> () -- definida mais abaixo

-- Caixas visíveis nos porta-paletes e paletes, na ordem dos ids.
local function refreshVisual(player: Player)
	local profile = DataService.getProfile(player)
	local _, model = EstateService.territoryOf(player)
	local items = model and model:FindFirstChild("Items")
	if not profile or not items then
		return
	end
	local storages = {}
	local models: { [string]: Instance } = {}
	local working: { Instance } = {}
	for pid, entry in layoutOf(profile) do
		local child = BuildService.modelOf(items, pid)
		if child then
			table.insert(working, child)
		end
		local capacity = Products.STORAGE[entry.i]
		if child and capacity then
			table.insert(storages, { pid = child.Name, capacity = capacity })
			models[child.Name] = child
		end
	end
	table.sort(storages, function(a, b)
		return a.pid < b.pid
	end)
	-- Expositores: produto e unidades (o cliente mostra uma etiqueta).
	for _, child in working do
		local itemId = child:GetAttribute("ItemId")
		if type(itemId) == "string" and Store.DISPLAYS[itemId] then
			-- Gôndola com seções: Product/Units = seção 1, Product2/Units2 = seção 2.
			local sections = Store.DISPLAYS[itemId].sections or 1
			for k = 1, math.min(sections, 2) do
				local key = if sections > 1 then ShopLogic.sectionPid(child.Name, k) else child.Name
				local shelf = profile.shop.shelves[key]
				local productId = if shelf and shelf.u > 0 then shelf.p else ""
				local units = if shelf then shelf.u else 0
				local suffix = if k == 1 then "" else tostring(k)
				if child:GetAttribute(`Product{suffix}`) ~= productId then
					child:SetAttribute(`Product{suffix}`, productId)
				end
				if child:GetAttribute(`Units{suffix}`) ~= units then
					child:SetAttribute(`Units{suffix}`, units)
				end
				-- Unidades já nas cestas (reservadas): saem da prateleira no desenho.
				local rt = runtimes[player]
				local held = math.min(units, (rt and rt.sim.reserved[key]) or 0)
				if child:GetAttribute(`Held{suffix}`) ~= held then
					child:SetAttribute(`Held{suffix}`, held)
				end
			end
			child:SetAttribute("Display", true)
		elseif type(itemId) == "string" and Store.STATIONS[itemId] then
			-- Estação de receita: a etiqueta mostra o copo que mais rende
			-- (o maior tamanho que ainda sai) e quantos ainda saem.
			local productId, units = "", 0
			for _, s in ShopLogic.servable(profile.shop, child.Name, Store.STATIONS[itemId].menu) do
				if s.n > 0 then
					productId, units = s.id, s.n
				end
			end
			if child:GetAttribute("Product") ~= productId then
				child:SetAttribute("Product", productId)
			end
			if child:GetAttribute("Units") ~= units then
				child:SetAttribute("Units", units)
			end
			child:SetAttribute("Display", true)
		end
	end
	refreshReceiving(player, profile)
	local plans = StockLogic.addresses(storages, profile.shop, Products)
	for _, s in storages do
		local storage = models[s.pid]
		local plan = plans[s.pid]
		local boxes = math.min(s.capacity, plan.boxes)
		-- Endereço e conteúdo (o cliente mostra a etiqueta ao chegar perto):
		-- "produto:caixas:unidades da aberta;..."
		local parts = {}
		for _, slot in plan.slots do
			table.insert(parts, `{slot.p}:{slot.n}:{slot.open or 0}`)
		end
		local contents = table.concat(parts, ";")
		local address = StockLogic.addressCode(plan)
		if storage:GetAttribute("Address") ~= address then
			storage:SetAttribute("Address", address)
		end
		if storage:GetAttribute("Contents") ~= contents then
			storage:SetAttribute("Contents", contents)
		end
		if storage:GetAttribute("Boxes") ~= boxes then
			storage:SetAttribute("Boxes", boxes)
			local fill = boxes / s.capacity
			for _, part in storage:GetDescendants() do
				if part:IsA("BasePart") then
					local n = string.match(part.Name, "^Boxes(%d*)$")
					local wrap = part.Name == "Wrap"
					if n or wrap then
						-- Porta-paletes: nível 1 aparece com qualquer caixa, nível 2 acima da metade.
						local level = tonumber(n) or 1
						local visible = if level <= 1 then boxes > 0 else fill > 0.5
						part.Transparency = if visible then (if wrap then 0.5 else 0) else 1
						part.CanCollide = visible and not wrap
						part.CastShadow = visible
					end
				end
			end
		end
	end
end

-- Evento em andamento por perfil (EventService): movimento e produtos em alta.
local eventOf: { [any]: { pct: number, hot: { string } } } = setmetatable({}, { __mode = "k" }) :: any
function ShopService.setEvent(profile: any, event: { pct: number, hot: { string } }?)
	eventOf[profile] = event
end

-- Chegadas: divulgação + impulso de recompensa + evento, no mesmo teto.
local function demandBoost(profile: any, layout: { [string]: any }, now: number): number
	return math.min(
		CampaignLogic.MAX_BOOST,
		CampaignLogic.boost(profile.shop, layout, now)
			+ RewardLogic.boostPct(profile.rewards) / 100
			+ (if eventOf[profile] then eventOf[profile].pct else 0) / 100
	) * PaidParkingService.demand(profile)
end

local function order(player: Player, productId: string, boxes: number)
	local profile = DataService.getProfile(player)
	if not profile or not EstateService.territoryId(player) then
		return
	end
	local shop = profile.shop
	local cash = profile.personal.cash
	local ok, err, cost = StockLogic.validateOrder(
		shop,
		layoutOf(profile),
		productId,
		boxes,
		ShopLogic.levelOf(profile),
		cash,
		Products
	)
	if not ok then
		notify(player, `notify.supply.{err}`, { amount = cost })
		return
	end
	-- Entrega grátis (recompensa): sai a taxa do fornecedor, fica a mercadoria.
	local free = profile.rewards ~= nil and profile.rewards.free > 0
	if free then
		cost = StockLogic.loadCost(Products.get(productId), boxes)
	end
	local buyer = Products.businessOf(productId)
	if not profile.businesses[buyer] then
		profile.businesses[buyer] = ProfileSchema.defaultBusiness()
	end
	local paid = EconomyService.transact(player, {
		id = `order_{player.UserId}_{shop.lotSeq + 1}`,
		from = ACCOUNT,
		business = buyer,
		amount = cost :: number,
		reason = "supply.order",
		category = "expense",
	})
	if not paid then
		notify(player, "notify.supply.no_funds", { amount = cost })
		return
	end
	if free then
		RewardLogic.takeFreeDelivery(profile.rewards)
		notify(player, "notify.reward.freeDelivery", { n = profile.rewards.free })
	end
	local seconds = StockLogic.deliverySeconds(layoutOf(profile), Products)
	StockLogic.placeOrder(shop, productId, boxes, cost :: number, os.time(), Products, seconds)
	notify(player, "notify.supply.ordered", {
		boxes = boxes,
		name = productName(productId),
		amount = cost,
		-- Prazo exato (docas extras encurtam; arredondar para cima escondia).
		min = if seconds % 60 == 0
			then `{seconds // 60} min`
			else `{seconds // 60} min {math.floor(seconds % 60)} s`,
	})
	StateService.markDirty(player)
end

-- ----------------------------------------------------------------- loja

local function territoryEntry(player: Player): any?
	return EstateService.territoryOf(player)
end

-- Som de trabalho no lugar do item (chapa, liquidificador, chave, sino...).
-- Só o dono ouve; o cliente toca em 3D e respeita o intervalo da chave.
local function soundAt(player: Player, layout: { [string]: any }, pid: string?, key: string)
	local entry = pid and layout[pid]
	local territory = entry and territoryEntry(player)
	local cf = territory and BuildService.itemCFrame(territory, entry)
	if cf then
		notify(player, "fx.sound", { key = key, point = cf.Position + Vector3.new(0, 2, 0) })
	end
end

-- Segmento da venda -> som que acompanha o caixa.
local SEGMENT_SOUND =
	table.freeze({ acai = "blend", icecream = "scoop", snack = "fry", cafe = "espresso" })

-- Restaurante: mesa suja mostra louça e um aviso "Limpar mesa" (só o dono
-- limpa). Refeito a cada passo, então volta depois de a mesa ser redesenhada.
local function tableModel(player: Player, pid: string): Model?
	local _, model = EstateService.territoryOf(player)
	local items = model and model:FindFirstChild("Items")
	local m = items and items:FindFirstChild((ShopLogic.splitPid(pid)))
	return if m and m:IsA("Model") then m else nil
end

local function syncDirty(player: Player, rt: any, layout: { [string]: any })
	local dirty = rt.sim.dirty
	if not dirty then
		return
	end
	for pid in dirty do
		if layout[pid] == nil then
			dirty[pid] = nil
			continue
		end
		local m = tableModel(player, pid)
		if m and not m:FindFirstChild("Dishes") then
			local ok, cf, size = pcall(function()
				return m:GetBoundingBox()
			end)
			local dishes = Instance.new("Part")
			dishes.Name = "Dishes"
			dishes.Anchored = true
			dishes.CanCollide = false
			dishes.CanQuery = false
			dishes.Size = Vector3.new(2.4, 0.25, 1.6)
			dishes.Color = Color3.fromRGB(236, 232, 222)
			dishes.Material = Enum.Material.SmoothPlastic
			if ok and cf and size then
				dishes.CFrame = cf * CFrame.new(0, size.Y / 2 + 0.12, 0)
			end
			local prompt = Instance.new("ProximityPrompt")
			prompt.Name = "Clean"
			PromptText.set(prompt, "store.cleanTable", "store.dirtyTable")
			prompt.KeyboardKeyCode = Enum.KeyCode.E
			prompt.HoldDuration = 1
			prompt.MaxActivationDistance = 8
			prompt.RequiresLineOfSight = false
			prompt.Parent = dishes
			-- No Lune (testes) o aviso não tem evento.
			pcall(function()
				prompt.Triggered:Connect(function(who: Player)
					if who ~= player then
						return
					end
					if ShopLogic.clean(rt.sim, pid) then
						dishes:Destroy()
						notify(player, "notify.shop.tableClean")
					end
				end)
			end)
			dishes.Parent = m
		end
	end
	-- Mesa limpa por outro caminho (ou estado novo): tira a louça que sobrou.
	for pid, entry in layout do
		if type(entry) == "table" and Store.TABLES[entry.i] and not dirty[pid] then
			local m = tableModel(player, pid)
			local d = m and m:FindFirstChild("Dishes")
			if d then
				d:Destroy()
			end
		end
	end
end

-- ------------------------------------------------------------ banco

-- Tela do terminal: o que ainda funciona (servidor escreve, todos veem).
local function atmScreen(player: Player, bank: BankLogic.Bank, pid: string, off: boolean?)
	local m = tableModel(player, pid)
	local screen = m and m:FindFirstChild("Screen")
	if not screen or not screen:IsA("BasePart") then
		return
	end
	local st = BankLogic.atmStatus(bank, pid)
	local a = bank.atms[pid]
	local key = if off
		then "sign.noAccess"
		elseif st.withdraw and st.deposit then "bank.atmOk"
		elseif not st.deposit then "bank.atmFull"
		elseif a and a.paper < 1 then "bank.atmNoPaper"
		else "bank.atmNoCash"
	local gui = screen:FindFirstChild("Status") :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "Status"
		-- A frente dos itens é +Z (lado do cliente), que é a face Back da peça.
		g.Face = Enum.NormalId.Back
		g.CanvasSize = Vector2.new(200, 100)
		local l = Instance.new("TextLabel")
		l.Name = "Text"
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.TextScaled = true
		l.TextColor3 = Color3.new(1, 1, 1)
		l.Parent = g
		g.Parent = screen
		gui = g
	end
	local profile = DataService.getProfile(player)
	local loc = profile and profile.settings and profile.settings.locale or player.LocaleId
	local label = (gui :: SurfaceGui):FindFirstChild("Text") :: TextLabel?
	if label then
		label.Text = Strings.get(key, loc)
	end
	-- Aviso "Reabastecer" para o dono (segurar E perto do terminal).
	if m and not screen:FindFirstChild("Refill") then
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "Refill"
		PromptText.set(prompt, "bank.refill", "item.atm")
		prompt.KeyboardKeyCode = Enum.KeyCode.E
		prompt.HoldDuration = 1
		prompt.MaxActivationDistance = 8
		prompt.RequiresLineOfSight = false
		prompt.Parent = screen
		-- No Lune (testes) o aviso não tem evento.
		pcall(function()
			prompt.Triggered:Connect(function(who: Player)
				if who ~= player then
					return
				end
				local p = DataService.getProfile(player)
				local b = p and p.shop.bank
				if not b then
					return
				end
				local moved = BankLogic.refill(b, pid, Store.BANK_REFILL)
				if moved > 0 then
					notify(player, "notify.bank.refilled", { amount = Format.money(moved, loc) })
				elseif b.vault <= 0 then
					notify(player, "notify.bank.vaultEmpty")
				end
				atmScreen(player, b, pid)
				StateService.markDirty(player)
			end)
		end)
	end
end

-- Clientes do banco: depositam ou sacam no terminal (ou no guichê), com ou
-- sem a loja aberta (o banco pode atender depois que o resto fecha). Só a
-- tarifa vira receita (pelo livro-caixa); a custódia fica em shop.bank.
-- Bonecos da fila do guichê (só visual; o dinheiro muda em bankTick).
local function tellerFront(player: Player, index: number): Vector3?
	local profile = DataService.getProfile(player)
	local territory = territoryEntry(player)
	if not profile or not territory then
		return nil
	end
	local layout = layoutOf(profile)
	local pids = {}
	for pid, entry in layout do
		if type(entry) == "table" and Store.TELLERS[entry.i] then
			table.insert(pids, pid)
		end
	end
	table.sort(pids)
	local pid = pids[index] or pids[1]
	local cf = pid and BuildService.itemCFrame(territory, layout[pid])
	return if cf then (cf * CFrame.new(0, 0, Estate.CELL / 2 + 2)).Position else nil
end

local function bankQueueVisitor(
	player: Player,
	rt: any,
	ticket: BankLogic.Ticket,
	seats: { Vector3 }
)
	local points = rt.visuals.points
	if not points then
		return
	end
	rt.bankKeys = rt.bankKeys or {}
	local key = `bankq_{ticket.n}_{rt.bankQueue.seq}`
	rt.bankKeys[ticket] = key
	CustomerVisuals.spawnWorker(rt.visuals, key, "visitor", "", points.street)
	local target: Vector3? = nil
	if ticket.seated then
		target = seats[#rt.bankQueue.waiting] or seats[1]
	end
	if not target then
		local front = tellerFront(player, 1)
		-- Em pé: atrás do guichê, numa fila que cresce para trás.
		target = if front
			then front + (points.outside - front).Unit * (2 + #rt.bankQueue.waiting * 2)
			else nil
	end
	if target then
		CustomerVisuals.walkTo(rt.visuals, key, { points.outside, target })
	end
	CustomerVisuals.say(rt.visuals, key, "bank.ticketSay", nil, ticket.n)
end

local function bankQueueCall(player: Player, rt: any, ticket: BankLogic.Ticket, teller: number)
	local key = rt.bankKeys and rt.bankKeys[ticket]
	local front = tellerFront(player, teller)
	if key and front then
		CustomerVisuals.walkTo(rt.visuals, key, { front })
		CustomerVisuals.say(rt.visuals, key, "bank.ticketCalled", nil, ticket.n)
	end
end

local function bankQueueLeave(_player: Player, rt: any, ticket: BankLogic.Ticket)
	local key = rt.bankKeys and rt.bankKeys[ticket]
	if not key then
		return
	end
	rt.bankKeys[ticket] = nil
	local points = rt.visuals.points
	if points and CustomerVisuals.has(rt.visuals, key) then
		CustomerVisuals.walkTo(rt.visuals, key, { points.outside, points.street }, function()
			CustomerVisuals.remove(rt.visuals, key)
		end)
		task.delay(60, function()
			if CustomerVisuals.has(rt.visuals, key) then
				CustomerVisuals.remove(rt.visuals, key)
			end
		end)
	end
end

bankTick = function(player: Player, profile: any, rt: any, dt: number)
	local shop = profile.shop
	local layout = layoutOf(profile)
	-- Sem acesso: não atende cliente novo (dinheiro e papel ficam no terminal).
	local off = AccessService.inoperative(profile)
	local atms: { [string]: boolean } = {}
	local tellers, openTellers = 0, 0
	for pid, entry in layout do
		if type(entry) == "table" then
			if Store.ATMS[entry.i] then
				atms[pid] = true
			elseif Store.TELLERS[entry.i] then
				tellers += 1
				openTellers += if off[pid] then 0 else 1
			end
		end
	end
	if next(atms) == nil and tellers == 0 and shop.bank == nil then
		return
	end
	shop.bank = shop.bank or BankLogic.new()
	local bank = shop.bank :: BankLogic.Bank
	BankLogic.reconcile(bank, atms)
	local function bankFee(fee: number)
		if fee <= 0 then
			return
		end
		if not profile.businesses.bank then
			profile.businesses.bank = ProfileSchema.defaultBusiness()
		end
		bank.seq += 1
		EconomyService.transact(player, {
			id = `bankfee_{player.UserId}_{bank.seq}`,
			to = ACCOUNT,
			business = "bank",
			amount = fee,
			reason = "bank.fee",
			category = "revenue",
		})
	end
	-- Lugares de espera: bancos/sofás da planta (2 lugares por peça).
	local seats: { Vector3 } = {}
	local territoryForSeats = territoryEntry(player)
	if territoryForSeats then
		local seatPids = {}
		for pid, entry in layout do
			if type(entry) == "table" and Store.WAIT_SEATS[entry.i] then
				table.insert(seatPids, pid)
			end
		end
		table.sort(seatPids)
		for _, pid in seatPids do
			local cf = BuildService.itemCFrame(territoryForSeats, layout[pid])
			if cf then
				for k = -1, 1, 2 do
					table.insert(
						seats,
						(cf * CFrame.new(k * Estate.CELL / 4, 0, Estate.CELL / 2 + 1)).Position
					)
				end
			end
		end
	end
	-- Senhas do guichê: chama, atende (o dinheiro só muda aqui) e desiste.
	local q = rt.bankQueue :: BankLogic.Queue?
	if q then
		BankLogic.seat(q, #seats)
		local step = BankLogic.queueStep(q, tellers, dt, openTellers)
		for _, c in step.called do
			bankQueueCall(player, rt, c.ticket, c.teller)
		end
		for _, tk in step.done do
			local fee = 0
			if tk.deposit then
				fee = if BankLogic.deposit(bank, tk.amount, nil) then BankLogic.FEE_DEPOSIT else 0
			else
				local id = BankLogic.beginWithdraw(bank, math.min(tk.amount, bank.obligations), nil)
				if id then
					BankLogic.commit(bank, id)
					fee = BankLogic.FEE_WITHDRAW
				end
			end
			bankFee(fee)
			bankQueueLeave(player, rt, tk)
			StateService.markDirty(player)
		end
		for _, tk in step.left do
			local exits = rt.sim.exits or {}
			exits.slowQueue = (exits.slowQueue or 0) + 1
			rt.sim.exits = exits
			bankQueueLeave(player, rt, tk)
		end
	end
	rt.bankAcc = (rt.bankAcc or 0) + dt
	-- O banco tem horário próprio: atende mesmo com a loja fechada.
	local ids = {}
	for pid in atms do
		if not off[pid] then
			table.insert(ids, pid)
		end
	end
	-- Sem nenhum terminal ou guichê que se alcance, ninguém é atendido.
	if rt.bankAcc >= Store.BANK_VISIT_SECONDS and (#ids > 0 or openTellers > 0) then
		rt.bankAcc = 0
		table.sort(ids)
		local useAtm = #ids > 0 and (openTellers == 0 or rt.rng() < 0.6)
		local atm = if useAtm then ids[1 + math.floor(rt.rng() * #ids) % #ids] else nil
		local deposit = bank.obligations < Store.BANK_DEPOSIT_MIN or rt.rng() < 0.55
		local amount = Store.BANK_DEPOSIT_MIN
			+ math.floor(rt.rng() * (Store.BANK_DEPOSIT_MAX - Store.BANK_DEPOSIT_MIN) / 10) * 10
		if not useAtm and openTellers > 0 then
			-- Guichê: tira senha e espera (sentado, se houver banco livre).
			rt.bankQueue = rt.bankQueue or BankLogic.newQueue()
			local ticket = BankLogic.takeTicket(rt.bankQueue, deposit, amount, #seats)
			if ticket then
				bankQueueVisitor(player, rt, ticket, seats)
			end
		else
			local fee = 0
			if deposit then
				local ok = BankLogic.deposit(bank, amount, atm)
				if not ok and atm then
					ok = BankLogic.deposit(bank, amount, nil) and openTellers > 0
				end
				fee = if ok then BankLogic.FEE_DEPOSIT else 0
			else
				amount = math.min(amount, bank.obligations)
				local id = BankLogic.beginWithdraw(bank, amount, atm)
				if not id and atm and openTellers > 0 then
					id = BankLogic.beginWithdraw(bank, amount, nil)
				end
				if id then
					BankLogic.commit(bank, id)
					fee = BankLogic.FEE_WITHDRAW
				end
			end
			-- Boneco do cliente do banco vai até o terminal e volta para a rua.
			local points = rt.visuals.points
			local territory = territoryEntry(player)
			local entry = atm and layout[atm]
			local cf = territory and entry and BuildService.itemCFrame(territory, entry)
			if fee > 0 and points and cf then
				rt.bankVisitor = (rt.bankVisitor or 0) + 1
				local key = `bank_{rt.bankVisitor}`
				local front = (cf * CFrame.new(0, 0, Estate.CELL / 2 + 2)).Position
				CustomerVisuals.spawnWorker(rt.visuals, key, "visitor", "", points.street)
				CustomerVisuals.walkTo(
					rt.visuals,
					key,
					-- O caminho escolhe a rota: terminal na fachada não passa pela loja.
					{ points.outside, front },
					function()
						task.delay(4, function()
							CustomerVisuals.walkTo(
								rt.visuals,
								key,
								{ points.outside, points.street },
								function()
									CustomerVisuals.remove(rt.visuals, key)
								end
							)
						end)
					end
				)
				-- Se travar no caminho, some depois de um tempo.
				task.delay(90, function()
					if CustomerVisuals.has(rt.visuals, key) then
						CustomerVisuals.remove(rt.visuals, key)
					end
				end)
			end
			bankFee(fee)
		end
		StateService.markDirty(player)
	end
	-- Transporte de valores: cobra a taxa (id único) e só então repõe.
	rt.citAcc = (rt.citAcc or 0) + dt
	if rt.citAcc >= Store.BANK_CIT_SECONDS then
		rt.citAcc = 0
		local plan = BankLogic.transportPlan(bank, off)
		if #plan > 0 then
			bank.seq += 1
			local paid = EconomyService.transact(player, {
				id = `bankcit_{player.UserId}_{bank.seq}`,
				from = ACCOUNT,
				business = "bank",
				amount = Store.BANK_CIT_FEE,
				reason = "bank.cit",
				category = "expense",
			})
			if paid then
				local loc = (profile.settings and profile.settings.locale) or player.LocaleId
				local moved = 0
				for _, step in plan do
					moved += BankLogic.refill(bank, step.atm, step.amount)
				end
				notify(player, "notify.bank.cit", {
					n = #plan,
					amount = Format.money(moved, loc),
					fee = Format.money(Store.BANK_CIT_FEE, loc),
				})
				StateService.markDirty(player)
			end
		end
	end
	for pid in atms do
		atmScreen(player, bank, pid, off[pid])
	end
end

-- ------------------------------------------------------------ shopping

local function localeOf(player: Player): string
	local profile = DataService.getProfile(player)
	return profile and profile.settings and profile.settings.locale or player.LocaleId
end

-- Texto numa peça (letreiro, totem). Cria a SurfaceGui uma vez.
local function signText(part: Instance?, text: string, lines: number?)
	if not part or not part:IsA("BasePart") then
		return
	end
	local gui = part:FindFirstChild("Text") :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "Text"
		-- A frente dos itens é +Z (lado do cliente), que é a face Back da peça.
		g.Face = Enum.NormalId.Back
		g.CanvasSize = Vector2.new(400, 100 * (lines or 1))
		local l = Instance.new("TextLabel")
		l.Name = "Label"
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(1, 1)
		l.TextScaled = true
		l.TextWrapped = true
		l.Font = Enum.Font.GothamBold
		-- Contraste com a cor da peça: texto claro em tela escura.
		local c = (part :: BasePart).Color
		local luminance = 0.299 * c.R + 0.587 * c.G + 0.114 * c.B
		l.TextColor3 = if luminance < 0.5
			then Color3.fromRGB(245, 245, 250)
			else Color3.fromRGB(30, 30, 36)
		l.Parent = g
		g.Parent = part
		gui = g
	end
	local label = (gui :: SurfaceGui):FindFirstChild("Label") :: TextLabel?
	if label and label.Text ~= text then
		label.Text = text
	end
end

local function unitPrompt(player: Player, pid: string, m: Model, occupied: boolean)
	local anchor = m:FindFirstChild("Counter") or m.PrimaryPart
	if not anchor then
		return
	end
	local want = if occupied then "EndLease" else "Lease"
	local other = anchor:FindFirstChild(if occupied then "Lease" else "EndLease")
	if other then
		other:Destroy()
	end
	if anchor:FindFirstChild(want) then
		return
	end
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = want
	PromptText.set(
		prompt,
		if occupied then "mall.end" else "mall.rent",
		`item.{m:GetAttribute("ItemId")}`
	)
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.HoldDuration = if occupied then 2 else 1
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor
	-- No Lune (testes) o aviso não tem evento.
	pcall(function()
		prompt.Triggered:Connect(function(who: Player)
			if who ~= player then
				return
			end
			local profile = DataService.getProfile(player)
			local mall = profile and profile.shop.mall
			if not mall then
				return
			end
			if occupied then
				local c = mall.contracts[pid]
				if c and MallLogic.close(mall, pid) then
					notify(player, "notify.mall.ended", { name = c.name })
				end
			else
				ShopService.leaseUnit(player, pid)
			end
			StateService.markDirty(player)
		end)
	end)
end

-- Aluga a unidade para a primeira proposta disponível (servidor decide).
function ShopService.leaseUnit(player: Player, pid: string): boolean
	local profile = DataService.getProfile(player)
	if not profile then
		return false
	end
	local entry = layoutOf(profile)[pid]
	local area = entry and Store.MALL_UNITS[entry.i]
	if not area then
		return false
	end
	profile.shop.mall = profile.shop.mall or MallLogic.new()
	local mall = profile.shop.mall
	local rt = runtimes[player]
	local offer = MallLogic.offers(
		mall,
		pid,
		area,
		rt and (rt :: any).mallComfort,
		Store.OFFICE_UNITS[entry.i]
	)[1]
	if not offer then
		notify(player, "notify.mall.noOffer")
		return false
	end
	local ok = MallLogic.sign(mall, pid, offer, os.time())
	if ok then
		notify(player, "notify.mall.signed", {
			name = offer.name,
			rent = Format.money(offer.rent, localeOf(player)),
			share = offer.shareBp / 100,
			minutes = offer.minutes,
		})
		StateService.markDirty(player)
	end
	return ok
end

-- Visitantes do shopping: passeiam por até duas lojas alugadas (param 3 s
-- na frente de cada) e vão embora. Só visual; o aluguel não depende deles.
local MALL_VISIT_SECONDS = 12
local MALL_MAX_VISITORS = 6
local function mallVisitors(
	player: Player,
	layout: any,
	rt: any,
	mall: any,
	units: { [string]: boolean },
	dt: number
)
	local points = rt.visuals and rt.visuals.points
	if not points then
		return
	end
	local rented = {}
	for pid in units do
		if mall.contracts[pid] then
			table.insert(rented, pid)
		end
	end
	table.sort(rented)
	rt.mallVisitAcc = (rt.mallVisitAcc or 0) + dt
	rt.mallWalking = rt.mallWalking or 0
	if
		#rented == 0
		or rt.mallVisitAcc < MALL_VISIT_SECONDS
		or rt.mallWalking >= MALL_MAX_VISITORS
	then
		return
	end
	rt.mallVisitAcc = 0
	local stops: { Vector3 } = {}
	local first = 1 + math.floor(rt.rng() * #rented)
	for k = 0, math.min(1, #rented - 1) do
		local spot = (tablePoint :: any)(player, layout, rented[(first + k - 1) % #rented + 1], 1)
		if spot then
			table.insert(stops, spot)
		end
	end
	if #stops == 0 then
		return
	end
	rt.mallSeq = (rt.mallSeq or 0) + 1
	local key = `mall_{rt.mallSeq}`
	rt.mallWalking += 1
	local gone = false
	local function leave()
		if gone then
			return
		end
		gone = true
		rt.mallWalking = math.max(0, rt.mallWalking - 1)
		if CustomerVisuals.has(rt.visuals, key) then
			CustomerVisuals.walkTo(rt.visuals, key, { points.outside, points.street }, function()
				CustomerVisuals.remove(rt.visuals, key)
			end)
		end
	end
	CustomerVisuals.spawnWorker(rt.visuals, key, "visitor", "", points.street)
	local function visit(i: number)
		if i > #stops then
			leave()
			return
		end
		CustomerVisuals.walkTo(rt.visuals, key, { stops[i] }, function()
			task.delay(3, function()
				visit(i + 1)
			end)
		end)
	end
	CustomerVisuals.walkTo(rt.visuals, key, { points.outside }, function()
		visit(1)
	end)
	-- Travou no caminho: some depois de um tempo e libera a vaga.
	task.delay(120, function()
		if not gone then
			gone = true
			rt.mallWalking = math.max(0, rt.mallWalking - 1)
		end
		if CustomerVisuals.has(rt.visuals, key) then
			CustomerVisuals.remove(rt.visuals, key)
		end
	end)
end

mallTick = function(player: Player, profile: any, rt: any, dt: number)
	local shop = profile.shop
	local layout = layoutOf(profile)
	local units: { [string]: boolean } = {}
	local totems = {}
	local counts: { [string]: number } = {}
	local unitCount = 0
	for pid, entry in layout do
		if type(entry) == "table" then
			if Store.MALL_UNITS[entry.i] then
				units[pid] = true
				unitCount += 1
			elseif Store.DIRECTORY[entry.i] then
				table.insert(totems, pid)
			end
			local kind = Store.MALL_COMMON[entry.i]
			if kind then
				counts[kind] = (counts[kind] or 0) + 1
			end
		end
	end
	if next(units) == nil and #totems == 0 and shop.mall == nil then
		return
	end
	shop.mall = shop.mall or MallLogic.new()
	local mall = shop.mall
	local traffic = math.clamp(#rt.sim.customers / Store.MAX_CUSTOMERS, 0, 1)
	-- Áreas comuns só contam com pelo menos uma unidade de shopping.
	local common = MallLogic.common(counts, unitCount)
	rt.mallComfort = if unitCount > 0 then common.comfort else nil
	local pay, _, ended = MallLogic.tick(
		mall,
		units,
		traffic,
		dt,
		os.time(),
		common.comfort,
		AccessService.inoperative(profile)
	)
	if pay > 0 then
		if not profile.businesses.mall then
			profile.businesses.mall = ProfileSchema.defaultBusiness()
		end
		rt.mallPay = (rt.mallPay or 0) + pay
	end
	-- Paga o acumulado a cada minuto (menos transações no livro).
	rt.mallAcc = (rt.mallAcc or 0) + dt
	if rt.mallAcc >= 60 and (rt.mallPay or 0) > 0 then
		rt.mallAcc = 0
		mall.seq += 1
		EconomyService.transact(player, {
			id = `mallrent_{player.UserId}_{mall.seq}`,
			to = ACCOUNT,
			business = "mall",
			amount = rt.mallPay,
			reason = "mall.rent",
			category = "revenue",
		})
		rt.mallPay = 0
		StateService.markDirty(player)
	end
	if #ended > 0 then
		StateService.markDirty(player)
	end
	-- Custo comum: manutenção das peças, cobrada a cada minuto (só com
	-- shopping de verdade, para não cobrar banco de praça de uma loja de rua).
	local loc = localeOf(player)
	if unitCount > 0 then
		rt.mallCommonAcc = (rt.mallCommonAcc or 0) + common.upkeep * dt / 60
		rt.mallCommonClock = (rt.mallCommonClock or 0) + dt
		if rt.mallCommonClock >= 60 then
			rt.mallCommonClock = 0
			local whole = math.floor(rt.mallCommonAcc)
			if whole > 0 then
				rt.mallCommonAcc -= whole
				mall.seq += 1
				EconomyService.transact(player, {
					id = `mallcommon_{player.UserId}_{mall.seq}`,
					from = ACCOUNT,
					business = "mall",
					amount = whole,
					reason = "mall.common",
					category = "expense",
				})
				StateService.markDirty(player)
			end
		end
		-- Aviso do que falta, no máximo a cada 10 min.
		local now = os.clock()
		if #common.missing > 0 and unitCount >= 2 and now - (rt.mallMissingAt or -1e9) >= 600 then
			rt.mallMissingAt = now
			local names = {}
			for _, kind in common.missing do
				table.insert(names, Strings.get(`mall.kind.{kind}`, loc))
			end
			notify(player, "notify.mall.missing", { list = table.concat(names, ", ") })
		end
	end
	mallVisitors(player, layout, rt, mall, units, dt)
	-- Letreiros, avisos e totens (refeitos se o modelo for redesenhado).
	for pid in units do
		local m = tableModel(player, pid)
		if m then
			local c = mall.contracts[pid]
			signText(
				m:FindFirstChild("Sign"),
				if c then c.name else Strings.get("mall.forRent", loc)
			)
			unitPrompt(player, pid, m, c ~= nil)
		end
	end
	if #totems > 0 then
		local lines = { Strings.get("mall.directory", loc) }
		for _, d in MallLogic.directory(mall) do
			table.insert(lines, d.name)
		end
		if #lines == 1 then
			table.insert(lines, Strings.get("mall.empty", loc))
		end
		if unitCount > 0 then
			table.insert(
				lines,
				Strings.get("mall.comfort", loc, { n = math.floor(common.comfort * 100 + 0.5) })
			)
			if #common.missing > 0 then
				local names = {}
				for _, kind in common.missing do
					table.insert(names, Strings.get(`mall.kind.{kind}`, loc))
				end
				table.insert(
					lines,
					Strings.get("mall.missingShort", loc, { list = table.concat(names, ", ") })
				)
			end
		end
		local text = table.concat(lines, "\n")
		for _, pid in totems do
			local m = tableModel(player, pid)
			signText(m and m:FindFirstChild("Screen"), text, 6)
		end
	end
end

-- Mostra ou esconde as peças Car* de um modelo (vaga, box).
local function showCar(m: Model, visible: boolean)
	for _, part in m:GetChildren() do
		if part:IsA("BasePart") and string.sub(part.Name, 1, 3) == "Car" then
			local base = part:GetAttribute("BaseTransparency") :: number?
			if base == nil then
				base = part.Transparency
				part:SetAttribute("BaseTransparency", base)
			end
			local tr = if visible then base :: number else 1
			if part.Transparency ~= tr then
				part.Transparency = tr
			end
			if part.CanCollide ~= visible then
				part.CanCollide = visible
			end
		end
	end
end

-- Quantos da função estão trabalhando (salário atrasado: ninguém).
local function working(shop: any, rt: any, role: string): number
	return if rt.unpaid then 0 else (shop.staff[role] or 0)
end

-- ------------------------------------------------------------ concessionária

-- Põe um veículo no pátio: cobra aquisição + preparação da empresa e só
-- então ocupa a vaga (vaga ocupada ou saldo curto: nada muda).
function ShopService.dealerStock(player: Player, pid: string, modelId: string): boolean
	local profile = DataService.getProfile(player)
	if not profile then
		return false
	end
	local entry = layoutOf(profile)[pid]
	if not (entry and Store.DEALER_SPOTS[entry.i]) then
		return false
	end
	profile.shop.dealer = profile.shop.dealer or DealerLogic.new()
	local dealer = profile.shop.dealer
	local cost = DealerLogic.stockCost(modelId)
	if not cost or dealer.lot[pid] then
		return false
	end
	if not profile.businesses.dealer then
		profile.businesses.dealer = ProfileSchema.defaultBusiness()
	end
	local paid = EconomyService.transact(player, {
		from = ACCOUNT,
		business = "dealer",
		amount = cost,
		reason = "dealer.buy",
		category = "expense",
	})
	if not paid then
		notify(player, "notify.supply.no_funds", { amount = cost })
		return false
	end
	DealerLogic.stock(dealer, pid, modelId, os.time())
	notify(player, "notify.dealer.stocked", {
		name = Strings.get(`dealer.model.{modelId}`, localeOf(player)),
		amount = Format.money(cost, localeOf(player)),
	})
	StateService.markDirty(player)
	return true
end

-- Avisos da vaga: vazia (escolher modelo e comprar) ou com carro (nada).
local function dealerPrompts(player: Player, rt: any, pid: string, m: Model, empty: boolean)
	local anchor = m:FindFirstChild("Base") or m.PrimaryPart
	if not anchor then
		return
	end
	for _, name in { "DealerBuy", "DealerNext" } do
		local p = anchor:FindFirstChild(name)
		if p and not empty then
			p:Destroy()
		end
	end
	if not empty or anchor:FindFirstChild("DealerBuy") then
		return
	end
	rt.dealerPick = rt.dealerPick or {}
	local function pick(): string
		return rt.dealerPick[pid] or DealerLogic.MODELS[1].id
	end
	local function label(prompt: ProximityPrompt)
		local id = pick()
		PromptText.set(prompt, "dealer.buy", "item.car_showcase", {
			name = `@dealer.model.{id}`,
			amount = `${DealerLogic.stockCost(id) or 0}`,
		})
	end
	local buy = Instance.new("ProximityPrompt")
	buy.Name = "DealerBuy"
	buy.KeyboardKeyCode = Enum.KeyCode.E
	buy.HoldDuration = 1
	buy.MaxActivationDistance = 12
	buy.RequiresLineOfSight = false
	label(buy)
	buy.Parent = anchor
	local nextModel = Instance.new("ProximityPrompt")
	nextModel.Name = "DealerNext"
	PromptText.set(nextModel, "dealer.next", "item.car_showcase")
	nextModel.KeyboardKeyCode = Enum.KeyCode.R
	nextModel.MaxActivationDistance = 12
	nextModel.RequiresLineOfSight = false
	nextModel.UIOffset = Vector2.new(0, 60)
	nextModel.Parent = anchor
	pcall(function()
		buy.Triggered:Connect(function(who: Player)
			if who == player then
				ShopService.dealerStock(player, pid, pick())
			end
		end)
		nextModel.Triggered:Connect(function(who: Player)
			if who ~= player then
				return
			end
			local i = 1
			for n, mdl in DealerLogic.MODELS do
				if mdl.id == pick() then
					i = n
				end
			end
			rt.dealerPick[pid] = DealerLogic.MODELS[i % #DealerLogic.MODELS + 1].id
			label(buy)
		end)
	end)
end

-- Compradores fictícios: chegam a cada DEALER_VISIT_SECONDS, comparam,
-- reservam, testam e compram ou desistem. A venda é paga uma vez (id fixo
-- pelo número da venda salvo no perfil).
dealerTick = function(player: Player, profile: any, rt: any, dt: number)
	local shop = profile.shop
	local layout = layoutOf(profile)
	-- Sem acesso: ninguém novo escolhe o carro; quem já testa termina.
	local off = AccessService.inoperative(profile)
	local spots: { string } = {}
	for _, pid in ShopLogic.sortedPids(layout) do
		local entry = layout[pid]
		if type(entry) == "table" and Store.DEALER_SPOTS[entry.i] then
			table.insert(spots, pid)
		end
	end
	if #spots == 0 and shop.dealer == nil then
		return
	end
	shop.dealer = shop.dealer or DealerLogic.new()
	local dealer = shop.dealer
	local now = os.time()
	-- Vaga vendida no modo construção: o carro volta como crédito de custo.
	for pid, car in dealer.lot do
		local entry = layout[pid]
		if not (type(entry) == "table" and Store.DEALER_SPOTS[entry.i]) then
			dealer.lot[pid] = nil
			local cost = DealerLogic.stockCost(car.m) or 0
			if cost > 0 then
				EconomyService.transact(player, {
					to = ACCOUNT,
					business = "dealer",
					amount = cost,
					reason = "dealer.refund",
					category = "revenue",
				})
			end
			StateService.markDirty(player)
		end
	end
	if #DealerLogic.expire(dealer, now) > 0 then
		StateService.markDirty(player)
	end
	rt.dealerBuyers = rt.dealerBuyers or {}
	rt.dealerAcc = (rt.dealerAcc or 0) + dt
	if rt.dealerAcc >= Store.DEALER_VISIT_SECONDS then
		rt.dealerAcc = 0
		local budget = 20_000 + math.floor(rt.rng() * 50) * 1_000
		local seats = 2 + math.floor(rt.rng() * 6)
		local cargo = math.floor(rt.rng() * 4)
		local pid = DealerLogic.choose(dealer, budget, seats, cargo, off)
		rt.dealerSeq = (rt.dealerSeq or 0) + 1
		if pid and DealerLogic.reserve(dealer, pid, rt.dealerSeq, now) then
			rt.dealerBuyers[rt.dealerSeq] =
				{ pid = pid, phase = "look", t = Store.DEALER_LOOK_SECONDS }
			StateService.markDirty(player)
		end
	end
	for id, b in rt.dealerBuyers do
		b.t -= dt
		local car = dealer.lot[b.pid]
		if not car or car.by ~= id then
			rt.dealerBuyers[id] = nil -- expirou ou a vaga sumiu
		elseif b.t <= 0 and b.phase == "look" then
			DealerLogic.startTest(dealer, b.pid, id, now)
			b.phase, b.t = "test", Store.DEALER_TEST_SECONDS
		elseif b.t <= 0 then
			rt.dealerBuyers[id] = nil
			local chance = StaffLogic.buyChance(
				Store.DEALER_BUY_CHANCE,
				working(shop, rt, "seller"),
				Store.SELLER_BONUS
			)
			if rt.rng() < chance then
				local sale = DealerLogic.sell(dealer, b.pid, id, now)
				if sale then
					if not profile.businesses.dealer then
						profile.businesses.dealer = ProfileSchema.defaultBusiness()
					end
					EconomyService.transact(player, {
						id = `dealer_{player.UserId}_{sale.seq}`,
						to = ACCOUNT,
						business = "dealer",
						amount = sale.price,
						reason = "dealer.sale",
						category = "revenue",
					})
					notify(player, "notify.dealer.sold", {
						name = Strings.get(`dealer.model.{sale.model}`, localeOf(player)),
						amount = Format.money(sale.price, localeOf(player)),
						margin = Format.money(sale.margin, localeOf(player)),
					})
				end
			else
				DealerLogic.cancel(dealer, b.pid, id)
			end
			StateService.markDirty(player)
		end
	end
	-- Interessados visíveis: um boneco ao lado do carro enquanto olha e testa.
	local lookers: { [string]: string } = {}
	for id, b in rt.dealerBuyers do
		lookers[`dealer_{id}`] = b.pid
	end
	crowdVisuals(player, layoutOf(profile), rt, "dealerNpcs", lookers)
	-- Placa e carro de cada vaga (o modelo mostra o carro só se houver).
	local loc = localeOf(player)
	for _, pid in spots do
		local m = tableModel(player, pid)
		if m then
			local car = dealer.lot[pid]
			local text = if off[pid] and (not car or car.status == "lot")
				then Strings.get("sign.noAccess", loc)
				elseif not car then Strings.get("dealer.empty", loc)
				elseif
					car.status == "lot"
				then `{Strings.get(`dealer.model.{car.m}`, loc)}\n{Format.money(
					(DealerLogic.model(car.m) :: any).price,
					loc
				)}`
				else Strings.get(`dealer.{car.status}`, loc)
			signText(m:FindFirstChild("Sign"), text, 2)
			showCar(m, car ~= nil)
			dealerPrompts(player, rt, pid, m, car == nil)
		end
	end
end

-- ------------------------------------------------------------ oficina

-- Clientes com carro chegam a cada WORKSHOP_VISIT_SECONDS, recebem o
-- orçamento tabelado e aceitam ou não. Ordens aceitas separam as peças do
-- depósito e esperam um box. Cada serviço concluído é pago uma vez (id pelo
-- número da conclusão salvo no perfil).
workshopTick = function(player: Player, profile: any, rt: any, dt: number)
	local shop = profile.shop
	local layout = layoutOf(profile)
	local bays: { string } = {}
	for _, pid in ShopLogic.sortedPids(layout) do
		local entry = layout[pid]
		if type(entry) == "table" and Store.WORKSHOP_BAYS[entry.i] then
			table.insert(bays, pid)
		end
	end
	-- Sem acesso: o box termina o carro que está nele e não chama outro.
	local off = AccessService.inoperative(profile)
	local openBays = 0
	for _, pid in bays do
		openBays += if off[pid] then 0 else 1
	end
	if #bays == 0 and shop.workshop == nil then
		return
	end
	shop.workshop = shop.workshop or WorkshopLogic.new()
	local w = shop.workshop
	local count = 0
	for _ in w.orders do
		count += 1
	end
	rt.workshopAcc = (rt.workshopAcc or 0) + dt
	if openBays > 0 and rt.workshopAcc >= Store.WORKSHOP_VISIT_SECONDS then
		rt.workshopAcc = 0
		if count < Store.WORKSHOP_MAX_ORDERS and rt.rng() < Store.WORKSHOP_ACCEPT_CHANCE then
			local svc = WorkshopLogic.SERVICES[1 + math.floor(rt.rng() * #WorkshopLogic.SERVICES)]
			WorkshopLogic.accept(w, shop, svc.id, Products)
			StateService.markDirty(player)
		end
	end
	-- Mecânicos (segmentos parte 2): um por box, na ordem dos boxes.
	local speed: { [string]: number } = {}
	local mechanics = if rt.unpaid then 0 else (shop.staff.mechanic or 0)
	for k, bay in bays do
		if k <= mechanics then
			speed[bay] = Store.MECHANIC_SPEED
		end
	end
	local done = WorkshopLogic.step(w, shop, bays, dt, Products, speed, off)
	local loc = localeOf(player)
	for _, d in done do
		if not profile.businesses.workshop then
			profile.businesses.workshop = ProfileSchema.defaultBusiness()
		end
		EconomyService.transact(player, {
			id = `ws_{player.UserId}_{d.seq}`,
			to = ACCOUNT,
			business = "workshop",
			amount = d.price,
			reason = "workshop.service",
			category = "revenue",
		})
		soundAt(player, layout, d.bay, "wrench")
		notify(player, "notify.workshop.done", {
			name = Strings.get(`workshop.{d.service}`, loc),
			amount = Format.money(d.price, loc),
		})
	end
	if #done > 0 then
		StateService.markDirty(player)
	end
	local waiting = 0
	for _, o in w.orders do
		if o.status == "waiting" then
			waiting += 1
		end
	end
	-- Quais peças faltam (QA bloco 6: o número sozinho não dizia o que comprar).
	local missing = {}
	local needed = WorkshopLogic.neededParts(w)
	local ids = {}
	for id in needed do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		if #missing >= 3 then
			table.insert(missing, "…")
			break
		end
		table.insert(missing, `{Strings.get(`product.{id}`, loc)} ×{needed[id]}`)
	end
	local partsText = table.concat(missing, ", ")
	for _, pid in bays do
		local m = tableModel(player, pid)
		if m then
			local o = WorkshopLogic.bayOrder(w, pid)
			local text = if o
				then Strings.get(`workshop.{o.s}`, loc)
				elseif off[pid] then Strings.get("sign.noAccess", loc)
				else Strings.get("workshop.free", loc)
			if waiting > 0 then
				text ..= "\n" .. Strings.get(
					"workshop.waiting",
					loc,
					{ n = waiting, parts = partsText }
				)
			end
			signText(m:FindFirstChild("Sign"), text, 2)
			showCar(m, o ~= nil)
		end
	end
end

-- ------------------------------------------------------------ cinema

-- Sala = tela + fileiras de cadeiras na planta. Grupos fictícios chegam
-- durante a venda, reservam lado a lado, pagam (ou deixam expirar) e às
-- vezes cancelam antes do início (reembolso do que pagaram). As sessões
-- vivem no servidor; o dinheiro passa pelo livro-caixa na hora.
cinemaTick = function(player: Player, profile: any, rt: any, dt: number)
	local layout = layoutOf(profile)
	local rows: { [string]: number } = {}
	local screens: { string } = {}
	for _, pid in ShopLogic.sortedPids(layout) do
		local entry = layout[pid]
		if type(entry) == "table" then
			if Store.CINEMA_ROWS[entry.i] then
				rows[pid] = Store.CINEMA_ROWS[entry.i]
			elseif Store.CINEMA_SCREENS[entry.i] then
				table.insert(screens, pid)
			end
		end
	end
	if #screens == 0 or next(rows) == nil then
		rt.cinema = nil
		if rt.cineNpcs then
			cinemaVisuals(player, layout, rt, nil)
		end
		return
	end
	-- Fileira sem acesso não vende; ingresso vendido continua valendo.
	local off = AccessService.inoperative(profile)
	local openRow: string? = nil
	for pid in rows do
		if not off[pid] then
			openRow = pid
			break
		end
	end
	rt.cinema = rt.cinema or CinemaLogic.new(rows)
	local c = rt.cinema
	c.rows = rows
	-- Relógio da sala avança com a simulação (mesmo ritmo dos clientes).
	rt.cinemaClock = (rt.cinemaClock or 0) + dt
	local now = rt.cinemaClock
	local s = CinemaLogic.current(c, now)
	CinemaLogic.tick(c, now)
	-- Espectadores ficam na sessão em exibição, não na que está vendendo.
	cinemaVisuals(player, layout, rt, CinemaLogic.showing(c))
	local function pay(amount: number, reason: string, category: string)
		if not profile.businesses.cinema then
			profile.businesses.cinema = ProfileSchema.defaultBusiness()
		end
		EconomyService.transact(player, {
			to = if category == "revenue" then ACCOUNT else nil,
			from = if category == "revenue" then nil else ACCOUNT,
			business = "cinema",
			amount = amount,
			reason = reason,
			category = category,
		})
		StateService.markDirty(player)
	end
	rt.cinemaAcc = (rt.cinemaAcc or 0) + dt
	rt.cinemaGroups = rt.cinemaGroups or {}
	local clerks = working(profile.shop, rt, "boxoffice")
	local groupEvery = Store.CINEMA_GROUP_SECONDS / StaffLogic.rate(clerks, Store.BOXOFFICE_RATE)
	if s.state == "selling" and rt.cinemaAcc >= groupEvery then
		rt.cinemaAcc = 0
		local size = 1 + math.floor(rt.rng() * 4)
		local ticket = CinemaLogic.reserve(c, s.id, size, now, off)
		if ticket then
			table.insert(rt.cinemaGroups, { id = ticket.id, t = 3, paid = false })
			soundAt(player, layout, openRow, "popcorn")
		end
	end
	for i = #rt.cinemaGroups, 1, -1 do
		local g = rt.cinemaGroups[i]
		g.t -= dt
		if g.t <= 0 then
			if not g.paid then
				-- Nove em cada dez pagam; os outros deixam a reserva vencer.
				-- Com bilheteiro quase todos pagam (BOXOFFICE_PAY).
				local payChance = if clerks > 0 then Store.BOXOFFICE_PAY else 0.9
				local amount = if rt.rng() < payChance then CinemaLogic.pay(c, g.id, now) else nil
				if amount then
					pay(amount, "cinema.ticket", "revenue")
					g.paid, g.t = true, 5
				else
					table.remove(rt.cinemaGroups, i)
				end
			else
				local refund = if rt.rng() < 0.05 then CinemaLogic.cancel(c, g.id, now) else nil
				if refund and refund > 0 then
					pay(refund, "cinema.refund", "expense")
				end
				table.remove(rt.cinemaGroups, i)
			end
		end
	end
	-- Painel da tela: sessão, horário e lugares livres.
	local loc = localeOf(player)
	local total = 0
	for pid, n in rows do
		total += if off[pid] then 0 else n
	end
	local text
	if not openRow then
		text = Strings.get("sign.noAccess", loc)
	elseif s.state == "selling" then
		text = Strings.get("cinema.selling", loc, {
			n = s.id,
			secs = math.max(0, math.ceil(s.start - now)),
			free = CinemaLogic.free(c, s, off),
			total = total,
		})
	else
		text = Strings.get(`cinema.{s.state}`, loc, { n = s.id })
	end
	for _, last in c.sessions do
		if last.state == "showing" then
			text = Strings.get("cinema.showing", loc, { n = last.id })
		elseif last.state == "cleaning" then
			text = Strings.get("cinema.cleaning", loc, { n = last.id })
		end
	end
	for _, pid in screens do
		local m = tableModel(player, pid)
		signText(m and m:FindFirstChild("Sign"), text, 2)
	end
end

-- ------------------------------------------------------------ hotel

-- Hóspedes fictícios chegam a cada HOTEL_GUEST_SECONDS, reservam o menor
-- quarto livre e limpo que cabe o grupo e fazem check-in (diárias pagas na
-- entrada, uma vez). Na saída a chave perde a validade e o quarto fica sujo
-- até o faxineiro ou o dono arrumar ("Arrumar quarto").
hotelTick = function(player: Player, profile: any, rt: any, dt: number)
	local shop = profile.shop
	local layout = layoutOf(profile)
	local rooms: { [string]: number } = {}
	for pid, entry in layout do
		if type(entry) == "table" and Store.HOTEL_ROOMS[entry.i] then
			rooms[pid] = Store.HOTEL_ROOMS[entry.i]
		end
	end
	if next(rooms) == nil and shop.hotel == nil then
		return
	end
	shop.hotel = shop.hotel or HotelLogic.new()
	local h = shop.hotel
	local now = os.time()
	if #HotelLogic.reconcile(h, rooms) > 0 then
		StateService.markDirty(player)
	end
	if #HotelLogic.tick(h, now) > 0 then
		StateService.markDirty(player)
	end
	-- Quarto sem acesso não recebe hóspede novo; quem está hospedado fica.
	local off = AccessService.inoperative(profile)
	rt.hotelAcc = (rt.hotelAcc or 0) + dt
	local guestEvery = Store.HOTEL_GUEST_SECONDS
		/ StaffLogic.rate(working(shop, rt, "receptionist"), Store.RECEPTION_RATE)
	if next(rooms) ~= nil and rt.hotelAcc >= guestEvery then
		rt.hotelAcc = 0
		local guests = ({ 1, 1, 2, 2, 4 })[1 + math.floor(rt.rng() * 5)]
		local pid, guest = HotelLogic.reserve(h, guests, now, off)
		if pid and guest then
			local nights = 1 + math.floor(rt.rng() * 3)
			local _, price = HotelLogic.checkIn(h, pid, guest, nights, now)
			if price and price > 0 then
				soundAt(player, layout, pid, "bell")
				if not profile.businesses.hotel then
					profile.businesses.hotel = ProfileSchema.defaultBusiness()
				end
				EconomyService.transact(player, {
					id = `hotel_{player.UserId}_{h.keySeq}`,
					to = ACCOUNT,
					business = "hotel",
					amount = price,
					reason = "hotel.stay",
					category = "revenue",
				})
			end
			StateService.markDirty(player)
		end
	end
	-- Hóspedes visíveis: um boneco por quarto ocupado, junto da cama.
	local guests: { [string]: string } = {}
	for pid, r in h.rooms do
		if r.status == "occupied" and rooms[pid] then
			guests[`hotel_{pid}`] = pid
		end
	end
	crowdVisuals(player, layout, rt, "hotelNpcs", guests)
	-- Placa de cada quarto e aviso "Arrumar quarto" quando está sujo.
	local loc = localeOf(player)
	for pid, r in h.rooms do
		local m = tableModel(player, pid)
		if m then
			local key = if off[pid] and r.status == "free"
				then "sign.noAccess"
				else `hotel.{r.status}`
			signText(m:FindFirstChild("Sign"), Strings.get(key, loc))
			local anchor = m:FindFirstChild("Bed") or m.PrimaryPart
			local prompt = anchor and anchor:FindFirstChild("CleanRoom")
			if r.status == "dirty" and anchor and not prompt then
				local p = Instance.new("ProximityPrompt")
				p.Name = "CleanRoom"
				PromptText.set(p, "hotel.cleanAction", `item.{m:GetAttribute("ItemId")}`)
				p.KeyboardKeyCode = Enum.KeyCode.E
				p.HoldDuration = 1.5
				p.MaxActivationDistance = 9
				p.RequiresLineOfSight = false
				p.Parent = anchor
				pcall(function()
					p.Triggered:Connect(function(who: Player)
						local prof = DataService.getProfile(player)
						if who == player and prof and prof.shop.hotel then
							if HotelLogic.clean(prof.shop.hotel, pid) then
								StateService.markDirty(player)
							end
						end
					end)
				end)
			elseif r.status ~= "dirty" and prompt then
				prompt:Destroy()
			end
		end
	end
end

-- ------------------------------------------------------------ contratos

-- Configuração dos pedidos de contrato: mesmo validador do pedido avulso,
-- com acréscimo menor.
local CONTRACT_CFG = setmetatable(
	{ DELIVERY_MARKUP_BP = ContractLogic.MARKUP_BP },
	{ __index = Products }
)
local TERM_CFG = setmetatable(
	{ DELIVERY_MARKUP_BP = ContractLogic.TERM_MARKUP_BP },
	{ __index = Products }
)

-- Ciclos vencidos viram pedidos normais (cobrados e entregues pela doca).
-- Sem saldo ou espaço: pula o ciclo sem cobrar; 3 falhas suspendem.
contractTick = function(player: Player, profile: any)
	local shop = profile.shop
	if not shop.contracts then
		return
	end
	local now = os.time()
	for _, productId in ContractLogic.due(shop, now) do
		local c = shop.contracts[productId]
		local ok, err, cost = StockLogic.validateOrder(
			shop,
			layoutOf(profile),
			productId,
			c.b,
			ShopLogic.levelOf(profile),
			profile.personal.cash,
			if c.t ~= nil then TERM_CFG else CONTRACT_CFG
		)
		local placed = false
		if ok then
			local buyer = Products.businessOf(productId)
			if not profile.businesses[buyer] then
				profile.businesses[buyer] = ProfileSchema.defaultBusiness()
			end
			placed = EconomyService.transact(player, {
				id = `contract_{player.UserId}_{shop.lotSeq + 1}`,
				from = ACCOUNT,
				business = buyer,
				amount = cost :: number,
				reason = "supply.contract",
				category = "expense",
			})
			if placed then
				StockLogic.placeOrder(
					shop,
					productId,
					c.b,
					cost :: number,
					now,
					Products,
					StockLogic.deliverySeconds(layoutOf(profile), Products)
				)
				notify(player, "notify.contract.ordered", {
					boxes = c.b,
					name = productName(productId),
					amount = cost,
				})
			end
		end
		if not placed then
			notify(player, "notify.contract.skipped", {
				name = productName(productId),
				reason = Strings.get(`notify.supply.{err or "no_funds"}`, localeOf(player), {
					amount = cost,
				}),
			})
		end
		local result = ContractLogic.advance(shop, productId, placed, now)
		if result == "paused" then
			notify(player, "notify.contract.paused", { name = productName(productId) })
		elseif result == "finished" then
			notify(player, "notify.contract.finished", { name = productName(productId) })
		end
		StateService.markDirty(player)
	end
end

-- Motoristas (fila 23): cada motorista ligado e sem viagem sai de novo.
-- Compra pelo preço de tabela (sem acréscimo de entrega), com o mesmo
-- validador do pedido (nível, espaço no depósito e saldo). Sem espaço ou
-- saldo, não sai e não cobra; avisa uma vez a cada 5 min por motorista.
local DRIVER_CFG = setmetatable({ DELIVERY_MARKUP_BP = 0 }, { __index = Products })
local driverWarned: { [Player]: { [string]: number } } = {}
local function driverTick(player: Player, profile: any)
	local shop = profile.shop
	if not shop.drivers then
		return
	end
	local now = os.time()
	for _, vehicleId in DriverLogic.ready(shop) do
		local drv = shop.drivers[vehicleId]
		local ok, err, cost = StockLogic.validateOrder(
			shop,
			layoutOf(profile),
			drv.p,
			drv.b,
			ShopLogic.levelOf(profile),
			profile.personal.cash,
			DRIVER_CFG
		)
		local placed = false
		if ok then
			local buyer = Products.businessOf(drv.p)
			if not profile.businesses[buyer] then
				profile.businesses[buyer] = ProfileSchema.defaultBusiness()
			end
			placed = EconomyService.transact(player, {
				id = `driver_{player.UserId}_{shop.lotSeq + 1}`,
				from = ACCOUNT,
				business = buyer,
				amount = cost :: number,
				reason = "supply.driver",
				category = "expense",
			})
			if placed then
				local vehicle = Vehicles.get(vehicleId) :: any
				local lot = StockLogic.placeOrder(
					shop,
					drv.p,
					drv.b,
					cost :: number,
					now,
					Products,
					DriverLogic.tripSeconds(vehicle, Vehicles.DRIVER)
				)
				shop.deliveries[lot].d = vehicleId
				StateService.markDirty(player)
			end
		end
		if not placed then
			local warned = driverWarned[player] or {}
			driverWarned[player] = warned
			if now - (warned[vehicleId] or -math.huge) >= 300 then
				warned[vehicleId] = now
				notify(player, "notify.driver.waiting", {
					vehicle = `@vehicle.{vehicleId}`,
					reason = Strings.get(`notify.supply.{err or "no_funds"}`, localeOf(player), {
						amount = cost,
					}),
				})
			end
		end
	end
end

-- Liga/desliga um motorista para buscar este produto: usa o maior veículo
-- da frota que não está ativo nem com motorista, com a caçamba cheia.
local function setDriver(player: Player, productId: string, on: boolean)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local shop = profile.shop
	if not on then
		for id, drv in shop.drivers or {} do
			if drv.p == productId then
				shop.drivers[id] = nil
				notify(player, "notify.driver.fired", { vehicle = `@vehicle.{id}` })
			end
		end
		StateService.markDirty(player)
		return
	end
	local fleet = shop.fleet or FleetLogic.new()
	local best: any = nil
	for _, v in Vehicles.FLEET do
		if
			fleet.owned[v.id]
			and fleet.active ~= v.id
			and not (shop.drivers and shop.drivers[v.id])
			and not DriverLogic.onTrip(shop, v.id)
			and (best == nil or v.capacity > best.capacity)
		then
			best = v
		end
	end
	if not best then
		notify(player, "notify.driver.noVehicle")
		return
	end
	local ok, err = DriverLogic.validate(
		shop,
		best.id,
		productId,
		best.capacity,
		ShopLogic.levelOf(profile),
		Vehicles,
		Products
	)
	if not ok then
		notify(player, `notify.driver.{err}`)
		return
	end
	shop.drivers = shop.drivers or {}
	shop.drivers[best.id] = { p = productId, b = best.capacity, on = true }
	notify(player, "notify.driver.hired", {
		vehicle = `@vehicle.{best.id}`,
		boxes = best.capacity,
		name = productName(productId),
		salary = Vehicles.DRIVER.salary,
		seconds = DriverLogic.tripSeconds(best, Vehicles.DRIVER),
	})
	StateService.markDirty(player)
end

-- Divulgação: campanha paga por tempo (id pelo número da campanha).
local function startCampaign(player: Player, id: string)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local shop = profile.shop
	local now = os.time()
	local ok, err, cost =
		CampaignLogic.canStart(shop, id, ShopLogic.levelOf(profile), profile.personal.cash, now)
	if not ok then
		notify(player, `notify.campaign.{err}`, { amount = cost })
		return
	end
	local paid = EconomyService.transact(player, {
		id = `campaign_{player.UserId}_{(shop.campaignSeq or 0) + 1}`,
		from = ACCOUNT,
		amount = cost :: number,
		reason = "marketing.campaign",
		category = "expense",
	})
	if not paid then
		notify(player, "notify.campaign.no_funds", { amount = cost })
		return
	end
	CampaignLogic.commit(shop, id, now)
	local c = CampaignLogic.get(id) :: any
	notify(player, "notify.campaign.started", {
		name = `@campaign.{id}`,
		min = c.seconds // 60,
		pct = math.floor(c.boost * 100 + 0.5),
	})
	StateService.markDirty(player)
end
ShopService._startCampaign = startCampaign

local function setContract(
	player: Player,
	productId: string,
	boxes: number,
	every: number,
	term: number?
)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local shop = profile.shop
	if boxes == 0 then
		local c = shop.contracts and shop.contracts[productId]
		local product = Products.get(productId)
		local fee = if c and product then ContractLogic.fee(c, product) else 0
		if fee > 0 then
			-- Multa de rescisão: id pela assinatura, cobrada uma vez só.
			local buyer = Products.businessOf(productId)
			if not profile.businesses[buyer] then
				profile.businesses[buyer] = ProfileSchema.defaultBusiness()
			end
			local paid = EconomyService.transact(player, {
				id = `contract_fee_{player.UserId}_{c.s}`,
				from = ACCOUNT,
				business = buyer,
				amount = fee,
				reason = "supply.contractFee",
				category = "expense",
			})
			if not paid then
				notify(player, "notify.contract.fee_funds", { amount = fee })
				return
			end
		end
		if ContractLogic.cancel(shop, productId) then
			notify(
				player,
				if fee > 0 then "notify.contract.cancelledFee" else "notify.contract.cancelled",
				{ name = productName(productId), amount = fee }
			)
		end
	else
		local ok, err = ContractLogic.set(shop, productId, boxes, every, os.time(), Products, term)
		notify(
			player,
			if not ok
				then `notify.contract.{err}`
				elseif term == ContractLogic.TERM then "notify.contract.setTerm"
				else "notify.contract.set",
			{ name = productName(productId), boxes = boxes, min = every // 60, n = term }
		)
	end
	StateService.markDirty(player)
end
ShopService._setContract = setContract

-- ------------------------------------------------------------ academia

-- Alunos fictícios chegam a cada GYM_VISIT_SECONDS; entram se houver vaga
-- nos armários (pagam diária ou a visita do plano), treinam num aparelho
-- livre e higienizado e saem. Aparelho deixado sujo espera a limpeza
-- (faxineiro ou "Higienizar" segurando E).
gymTick = function(player: Player, profile: any, rt: any, dt: number)
	local layout = layoutOf(profile)
	local machines: { [string]: boolean } = {}
	local lockers = 0
	for pid, entry in layout do
		if type(entry) == "table" then
			if Store.GYM_MACHINES[entry.i] then
				machines[pid] = true
			elseif Store.GYM_LOCKERS[entry.i] then
				lockers += 1
			end
		end
	end
	if next(machines) == nil and lockers == 0 then
		rt.gym = nil
		if rt.gymNpcs then
			gymVisuals(player, layout, rt)
		end
		return
	end
	rt.gym = rt.gym or GymLogic.new()
	local g = rt.gym
	GymLogic.reconcile(g, machines, lockers)
	-- Sem acesso: ninguém começa nesse aparelho; sem nenhum, ninguém entra.
	local off = AccessService.inoperative(profile)
	local openMachine: string? = nil
	for pid in machines do
		if not off[pid] then
			openMachine = pid
			break
		end
	end
	rt.gymAcc = (rt.gymAcc or 0) + dt
	if openMachine and rt.gymAcc >= Store.GYM_VISIT_SECONDS then
		rt.gymAcc = 0
		local id, price = GymLogic.enter(g, rt.rng() < 0.4)
		if id and price > 0 then
			soundAt(player, layout, openMachine, "gym")
			if not profile.businesses.gym then
				profile.businesses.gym = ProfileSchema.defaultBusiness()
			end
			EconomyService.transact(player, {
				to = ACCOUNT,
				business = "gym",
				amount = price,
				reason = "gym.visit",
				category = "revenue",
			})
			StateService.markDirty(player)
		end
	end
	GymLogic.step(g, dt, rt.rng, off)
	gymVisuals(player, layout, rt)
	for pid, mach in g.machines do
		local m = tableModel(player, pid)
		local anchor = m and (m:FindFirstChild("Base") or m.PrimaryPart)
		local prompt = anchor and anchor:FindFirstChild("Sanitize")
		if anchor and mach.dirty and not prompt then
			local p = Instance.new("ProximityPrompt")
			p.Name = "Sanitize"
			PromptText.set(p, "gym.sanitize", `item.{(m :: Model):GetAttribute("ItemId")}`)
			p.KeyboardKeyCode = Enum.KeyCode.E
			p.HoldDuration = 1
			p.MaxActivationDistance = 8
			p.RequiresLineOfSight = false
			p.Parent = anchor
			pcall(function()
				p.Triggered:Connect(function(who: Player)
					if who == player and rt.gym then
						GymLogic.sanitize(rt.gym, pid)
					end
				end)
			end)
		elseif prompt and not mach.dirty then
			prompt:Destroy()
		end
	end
end

-- Lugar ao lado de uma mesa do salão (o boneco para ali para comer).
tablePoint = function(player: Player, layout: { [string]: any }, pid: string, n: number): Vector3?
	local territory = territoryEntry(player)
	local entry = layout[pid]
	local item = entry and Catalog.get(entry.i)
	local cf = territory and entry and BuildService.itemCFrame(territory, entry)
	if not cf or not item then
		return nil
	end
	local W, D = item.w * Estate.CELL, item.d * Estate.CELL
	local sides = {
		CFrame.new(0, 0, D / 2 + 1.5),
		CFrame.new(0, 0, -D / 2 - 1.5),
		CFrame.new(W / 2 + 1.5, 0, 0),
		CFrame.new(-W / 2 - 1.5, 0, 0),
	}
	return (cf * sides[1 + (n - 1) % #sides]).Position
end

-- Público visível dos segmentos (parte 2): cada chave de `wanted` vira um
-- boneco que vem da rua até o item `pid` e vai embora quando a chave some.
-- Só visual; dinheiro e regras ficam na lógica de cada segmento.
crowdVisuals = function(
	player: Player,
	layout: { [string]: any },
	rt: any,
	bucket: string,
	wanted: { [string]: string }
)
	local points = rt.visuals and rt.visuals.points
	rt[bucket] = rt[bucket] or {}
	local shown = rt[bucket]
	if points then
		for key, pid in wanted do
			if not shown[key] then
				local spot = tablePoint(player, layout, pid, 1)
				if spot then
					shown[key] = true
					CustomerVisuals.spawnWorker(rt.visuals, key, "visitor", "", points.street)
					-- O caminho escolhe a rota: aparelho no pátio não passa pela loja.
					CustomerVisuals.walkTo(rt.visuals, key, { points.outside, spot })
				end
			end
		end
	end
	for key in shown do
		if not wanted[key] then
			shown[key] = nil
			if points and CustomerVisuals.has(rt.visuals, key) then
				CustomerVisuals.walkTo(
					rt.visuals,
					key,
					{ points.inside, points.outside, points.street },
					function()
						CustomerVisuals.remove(rt.visuals, key)
					end
				)
			else
				CustomerVisuals.remove(rt.visuals, key)
			end
		end
	end
end

-- Alunos da academia treinando aparecem nos aparelhos.
gymVisuals = function(player: Player, layout: { [string]: any }, rt: any)
	local wanted: { [string]: string } = {}
	for _, m in rt.gym and rt.gym.members or {} do
		if m.phase == "training" and m.machine then
			wanted[`gym_{m.id}`] = m.machine
		end
	end
	crowdVisuals(player, layout, rt, "gymNpcs", wanted)
end

-- Espectadores do cinema: quem entrou na sessão em exibição senta na fileira
-- (até 12 bonecos por sala, para não pesar).
cinemaVisuals = function(player: Player, layout: { [string]: any }, rt: any, session: any)
	local wanted: { [string]: string } = {}
	local c = rt.cinema
	if c and session and session.state == "showing" then
		local n = 0
		for id, tk in c.tickets do
			if
				tk.session == session.id
				and (tk.status == "paid" or tk.status == "used")
				and layout[tk.row]
				and n < 12
			then
				n += 1
				wanted[`cine_{id}`] = tk.row
			end
		end
	end
	crowdVisuals(player, layout, rt, "cineNpcs", wanted)
end

-- Pontos por onde os clientes andam (porta, prateleiras, caixas).
-- Layout que os clientes podem usar: tira caixas com o lado de atendimento
-- todo fechado por parede (QA do PC: cliente pagava do lado de fora de um
-- caixa cercado). Sem caixa fechado, devolve a mesma tabela.
local function isDoor(itemId: string): boolean
	return Store.DOORS[itemId] == true
end

function ShopService.servableLayout(profile: any): { [string]: any }
	local layout = layoutOf(profile)
	local ctx: any = nil
	local walled: { string }? = nil
	for pid, entry in layout do
		if type(entry) == "table" and Store.CHECKOUTS[entry.i] then
			-- As paredes em volta só aparecem no layout completo.
			ctx = ctx or BuildService.ctxFor(profile.estate)
			if BuildLogic.frontBlocked(profile.estate.layout, ctx, pid, isDoor) then
				walled = walled or {}
				table.insert(walled :: { string }, pid)
			end
		end
	end
	-- Objetos sem caminho até a rua (cercados, sem frente, andar sem escada)
	-- não atendem; voltam sozinhos quando o acesso é refeito.
	for pid in AccessService.inoperative(profile) do
		if layout[pid] then
			walled = walled or {}
			table.insert(walled :: { string }, pid)
		end
	end
	if not walled then
		return layout
	end
	local out = table.clone(layout)
	for _, pid in walled do
		out[pid] = nil
	end
	return out
end

-- focus (cena de compra única): entra pela porta mais perto da prateleira
-- da cena e paga no caixa mais perto dela, mesmo com outros prédios no terreno.
local function computePoints(player: Player, profile: any, focus: Vector3?): CustomerVisuals.Points?
	local territory = territoryEntry(player)
	if not territory then
		return nil
	end
	local layout = ShopService.servableLayout(profile)
	local function cframe(pid: string): (CFrame?, number)
		local base, k = ShopLogic.splitPid(pid)
		local entry = layout[pid] or layout[base]
		local item = entry and Catalog.get(entry.i)
		local cf = entry and BuildService.itemCFrame(territory, entry)
		-- Seção de gôndola: o cliente para na frente da sua parte.
		local d = entry and Store.DISPLAYS[entry.i]
		if cf and item and k and d and d.sections and d.sections > 1 then
			cf = cf
				* CFrame.new((k - (d.sections + 1) / 2) * item.w * Estate.CELL / d.sections, 0, 0)
		end
		return cf, if item then item.d * Estate.CELL else Estate.CELL
	end
	local shelves: { [string]: Vector3 } = {}
	local faces: { [string]: Vector3 } = {}
	local sum, count = Vector3.zero, 0
	for _, d in ShopLogic.displays(layout, Store) do
		local cf, depth = cframe(d.pid)
		if cf then
			local p = (cf * CFrame.new(0, 0, depth / 2 + 2)).Position
			shelves[d.pid] = p
			local look = cf:VectorToWorldSpace(Vector3.new(0, 0, 1))
			local flat = Vector3.new(look.X, 0, look.Z)
			if flat.Magnitude > 0.1 then
				faces[d.pid] = flat.Unit
			end
			sum += p
			count += 1
		end
	end
	local lanes = {}
	local cashiers = {}
	local pids = {}
	for pid, entry in layout do
		if type(entry) == "table" and Store.CHECKOUTS[entry.i] then
			table.insert(pids, pid)
		end
	end
	table.sort(pids)
	if focus then
		local dist: { [string]: number } = {}
		for _, pid in pids do
			local cf = cframe(pid)
			dist[pid] = if cf then (cf.Position - focus).Magnitude else math.huge
		end
		table.sort(pids, function(a, b)
			return dist[a] < dist[b]
		end)
	end
	-- Mesma ordem da simulação: autoatendimento primeiro.
	local selfLanes
	pids, selfLanes = ShopLogic.orderLanes(pids, layout, Store)
	local lanePids = {}
	local laneDirs = {}
	for n, pid in pids do
		local cf, depth = cframe(pid)
		if cf then
			table.insert(lanePids, pid)
			table.insert(lanes, (cf * CFrame.new(0, 0, depth / 2 + 2)).Position)
			if n > selfLanes then
				table.insert(cashiers, (cf * CFrame.new(0, 0, -depth / 2 - 1.5)).Position)
			end
			-- Fila sai pela frente do caixa (para dentro da loja), não na
			-- direção da porta: no shopping ela atravessava os outros caixas
			-- e a parede até a entrada (QA de tela cb7785a).
			local look = cf:VectorToWorldSpace(Vector3.new(0, 0, 1))
			table.insert(laneDirs, Vector3.new(look.X, 0, look.Z).Unit)
		end
	end
	local doors = {}
	for pid, entry in layout do
		if type(entry) == "table" and Store.DOORS[entry.i] and (entry.f or 0) == 0 then
			table.insert(doors, pid)
		end
	end
	table.sort(doors)
	-- Sem foco: a entrada é a porta mais perto da rua (no shopping há arcos
	-- internos entre as lojas, que também contam como porta).
	local ex, ez = City.entrance(territory)
	local anchor = focus or Vector3.new(ex, City.GROUND_Y, ez)
	do
		local dist: { [string]: number } = {}
		for _, pid in doors do
			local cf = cframe(pid)
			dist[pid] = if cf then (cf.Position - anchor).Magnitude else math.huge
		end
		table.sort(doors, function(a, b)
			if dist[a] ~= dist[b] then
				return dist[a] < dist[b]
			end
			return a < b
		end)
	end
	-- Funcionários precisam de pontos de trabalho mesmo antes de abrir a empresa.
	local front = Vector3.new(territory.faceX, 0, territory.faceZ)
	local street = Vector3.new(ex, City.GROUND_Y, ez)
	local center = focus or (if count > 0 then sum / count else street - front * 12)
	local cf: CFrame? = nil
	local depth = 0
	if #doors > 0 then
		cf, depth = cframe(doors[1])
	end
	if not cf then
		return {
			street = street,
			outside = street,
			inside = street - front * 8,
			shelves = shelves,
			lanes = lanes,
			cashiers = cashiers,
			lanePids = lanePids,
			selfLanes = selfLanes,
			laneDirs = laneDirs,
			faces = faces,
		}
	end
	local a = (cf * CFrame.new(0, 0, -depth / 2 + 3)).Position
	local b = (cf * CFrame.new(0, 0, -depth / 2 - 3)).Position
	local inside, outside = a, b
	if (b - center).Magnitude < (a - center).Magnitude then
		inside, outside = b, a
	end
	local out = outside - inside
	street = outside + (if out.Magnitude > 0 then out.Unit else Vector3.zero) * 10
	local right = cf:VectorToWorldSpace(Vector3.new(1, 0, 0))
	local doorSide = Vector3.new(right.X, 0, right.Z)
	return {
		faces = faces,
		doorSide = if doorSide.Magnitude > 0.1 then doorSide.Unit else nil,
		street = street,
		outside = outside,
		inside = inside,
		shelves = shelves,
		lanes = lanes,
		cashiers = cashiers,
		lanePids = lanePids,
		selfLanes = selfLanes,
		laneDirs = laneDirs,
	}
end

-- Gerador aleatório da simulação (Random do Roblox; math.random no Lune).
local function newRng(): () -> number
	local ok, r = pcall(function()
		return Random.new()
	end)
	if ok and r then
		return function()
			return r:NextNumber()
		end
	end
	return math.random
end

-- Lotação do Modo de teste escolhida por jogador (ShopService.devCrowd).
local crowdChoice: { [Player]: number } = {}

local function runtimeOf(player: Player): Runtime?
	local rt = runtimes[player]
	if rt then
		return rt
	end
	local _, model = EstateService.territoryOf(player)
	if not model then
		return nil
	end
	rt = {
		costAcc = 0,
		salaryAcc = 0,
		unpaid = false,
		timers = {},
		jobs = {},
		idle = {},
		fails = {},
		sim = ShopLogic.newSim(),
		visuals = CustomerVisuals.new(model),
		rng = newRng(),
	}
	rt.visuals.ghosts = Store.CROWD_ON_DEVICE
	local chosen = crowdChoice[player]
	if chosen and DataService.inSandbox(player) then
		rt.sim.crowdCap = chosen
		rt.sim.crowdBoost = chosen / Store.MAX_CUSTOMERS * 6
	end
	-- Rodada 15:40: sem caminho pelo PathfindingService, o NPC segue a rota
	-- em células do Diagnóstico (contorna paredes e móveis; usa escadas).
	rt.visuals.reserve = function(from: Vector3, to: Vector3, who: string): { Vector3 }?
		local route = AccessService.route(player, from, to, who)
		if not route then
			return nil
		end
		local list = {}
		for _, w in route do
			table.insert(list, w.position)
		end
		-- Último trecho até o ponto exato (a rota termina no centro da célula).
		table.insert(list, to)
		return list
	end
	runtimes[player] = rt
	return rt
end

local function dropRuntime(player: Player)
	local rt = runtimes[player]
	driverWarned[player] = nil
	if rt then
		runtimes[player] = nil
		ShopLogic.closeAll(rt.sim)
		CustomerVisuals.destroy(rt.visuals)
	end
end

local function restockAll(player: Player)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local units = ShopLogic.restockAll(profile.shop, layoutOf(profile), Products, Store)
	notify(
		player,
		if units > 0 then "notify.shop.restocked" else "notify.shop.nothingToRestock",
		{ units = units }
	)
	refreshVisual(player)
	StateService.markDirty(player)
end

-- ----------------------------------------------------------------- caixas físicas

local function rootOf(player: Player): BasePart?
	local character = player.Character
	return character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
end

local function near(player: Player, position: Vector3): boolean
	local root = rootOf(player)
	if not root then
		return false
	end
	local d = root.Position - position
	return Vector3.new(d.X, 0, d.Z).Magnitude <= Products.REACH and math.abs(d.Y) <= 10
end

local function itemPosition(player: Player, profile: any, pid: string): Vector3?
	local territory = territoryEntry(player)
	local base, k = ShopLogic.splitPid(pid)
	local layout = layoutOf(profile)
	local entry = layout[pid] or layout[base]
	local cf = territory and entry and BuildService.itemCFrame(territory, entry)
	if not cf then
		return nil
	end
	-- Seção de gôndola: centro da sua parte, ao longo da largura.
	local d = Store.DISPLAYS[entry.i]
	local item = Catalog.get(entry.i)
	if k and d and d.sections and d.sections > 1 and item then
		local width = item.w * Estate.CELL
		return (cf * CFrame.new((k - (d.sections + 1) / 2) * width / d.sections, 0, 0)).Position
	end
	return cf.Position
end

-- Área de recebimento de cada doca: por dentro da porta (lado do depósito).
local function receivingPoints(player: Player, profile: any): { Vector3 }
	local territory = territoryEntry(player)
	if not territory then
		return {}
	end
	local layout = layoutOf(profile)
	local storage: Vector3? = nil
	for pid, entry in layout do
		if type(entry) == "table" and Products.STORAGE[entry.i] then
			storage = itemPosition(player, profile, pid)
			break
		end
	end
	local centerX, centerZ = territory.x, territory.z
	local out = {}
	local pids = {}
	for pid, entry in layout do
		if type(entry) == "table" and Products.DOCK_ITEMS[entry.i] then
			table.insert(pids, pid)
		end
	end
	table.sort(pids)
	for _, pid in pids do
		local entry = layout[pid]
		local cf = BuildService.itemCFrame(territory, entry)
		if cf then
			if entry.i == "loading_dock" then
				table.insert(out, cf.Position)
			else
				local wall = (cf * CFrame.new(0, 0, -Estate.CELL / 2)).Position
				local a = wall + cf.LookVector * 7
				local b = wall - cf.LookVector * 7
				local target = storage or Vector3.new(centerX, wall.Y, centerZ)
				table.insert(out, if (a - target).Magnitude <= (b - target).Magnitude then a else b)
			end
		end
	end
	return out
end

local function nearDock(player: Player, profile: any): boolean
	for _, point in receivingPoints(player, profile) do
		if near(player, point) then
			return true
		end
	end
	return false
end

-- Caixa nas mãos do jogador (visível para todos) e atributos para o cliente.
local function refreshCarry(player: Player)
	local profile = DataService.getProfile(player)
	local character = player.Character
	if not profile or typeof(character) ~= "Instance" then
		return
	end
	local hand = profile.shop.hand
	local root = (character :: Model):FindFirstChild("HumanoidRootPart") :: BasePart?
	local old = (character :: Model):FindFirstChild("CarriedBox")
	if old then
		old:Destroy()
	end
	character:SetAttribute("Carrying", hand ~= nil)
	character:SetAttribute("CarryProduct", if hand then hand.p else nil)
	character:SetAttribute("CarryUnits", if hand then hand.u else nil)
	if hand and root then
		local box = Instance.new("Part")
		box.Name = "CarriedBox"
		box.Size = Vector3.new(2, 1.6, 1.8)
		box.Color = Color3.fromRGB(196, 150, 96)
		box.Material = Enum.Material.Cardboard
		box.CanCollide = false
		box.CanQuery = false
		box.Massless = true
		box.CFrame = root.CFrame * CFrame.new(0, 0.2, -1.5)
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = box
		w.Parent = box
		box.Parent = character
	end
end

-- Caixas empilhadas na área de recebimento + aviso "Pegar caixa".
function refreshReceiving(player: Player, profile: any)
	local _, model = EstateService.territoryOf(player)
	if not model then
		return
	end
	local folder = model:FindFirstChild("Receiving")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Receiving"
		folder.Parent = model
	end
	local points = receivingPoints(player, profile)
	local boxes = StockLogic.dockBoxes(profile.shop)
	local signature = `{#points}:{boxes}`
	if folder:GetAttribute("Signature") == signature then
		return
	end
	folder:SetAttribute("Signature", signature)
	folder:ClearAllChildren()
	for n, point in points do
		local zone = Instance.new("Part")
		zone.Name = "Zone"
		zone.Anchored = true
		zone.CanCollide = false
		zone.Size = Vector3.new(10, 0.1, 8)
		zone.CFrame = CFrame.new(point + Vector3.new(0, 0.6, 0))
		zone.Color = Color3.fromRGB(245, 196, 40)
		zone.Material = Enum.Material.SmoothPlastic
		zone.Transparency = 0.55
		zone.Parent = folder
		local prompt = Instance.new("ProximityPrompt")
		prompt.Name = "EmpireDock"
		prompt:SetAttribute("Owner", player.UserId)
		PromptText.set(prompt, "store.takeBox", "store.receiving")
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 10
		prompt.RequiresLineOfSight = false
		prompt.Parent = zone
		if n == 1 then
			for i = 1, math.min(boxes, 36) do
				local k = i - 1
				local box = Instance.new("Part")
				box.Name = "Box"
				box.Anchored = true
				box.CanCollide = false
				box.Size = Vector3.new(2, 1.8, 2)
				box.Color = Color3.fromRGB(196, 150, 96)
				box.Material = Enum.Material.Cardboard
				box.CFrame = CFrame.new(
					point
						+ Vector3.new(
							-3 + (k % 4) * 2.1,
							1.55 + (k // 12) * 1.85,
							-2 + ((k // 4) % 3) * 2.1
						)
				)
				box.Parent = folder
			end
		end
	end
end

local function takeBox(player: Player, source: string, productId: string, pid: string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	if source == "dock" then
		if not nearDock(player, profile) then
			notify(player, "notify.carry.far")
			return
		end
	else
		local entry = pid and layoutOf(profile)[pid]
		local pos = entry
			and Products.STORAGE[entry.i]
			and itemPosition(player, profile, pid :: string)
		if not pos or not near(player, pos) then
			notify(player, "notify.carry.far")
			return
		end
	end
	local ok, err = StockLogic.take(profile.shop, source, productId, Products)
	if not ok then
		notify(player, `notify.carry.{err}`)
		return
	end
	notify(player, "notify.carry.took", { name = productName(productId) })
	refreshCarry(player)
	refreshVisual(player)
	StateService.markDirty(player)
end

local function storeBox(player: Player, pid: string)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local entry = layoutOf(profile)[pid]
	local pos = entry and Products.STORAGE[entry.i] and itemPosition(player, profile, pid)
	if not pos or not near(player, pos) then
		notify(player, "notify.carry.far")
		return
	end
	local ok, err = StockLogic.store(profile.shop, layoutOf(profile), Products, Products)
	if not ok and err == "no_space" and profile.shop.hand then
		-- 12.5: depósito cheio. A caixa fechada vai para a área de recebimento
		-- da doca (reservada no terreno e já contada na capacidade, então não
		-- cria espaço novo); as mãos ficam livres e, com estoquista, ele guarda
		-- assim que abrir espaço. Nada se perde nem duplica.
		StockLogic.drop(profile.shop, Products)
		local staff = profile.shop.staff or {}
		notify(
			player,
			if (staff.stocker or 0) > 0 then "notify.carry.stagedStaff" else "notify.carry.staged"
		)
		refreshCarry(player)
		refreshVisual(player)
		StateService.markDirty(player)
		return
	end
	if not ok then
		notify(player, `notify.carry.{err}`)
		return
	end
	notify(player, "notify.carry.stored")
	refreshCarry(player)
	refreshVisual(player)
	StateService.markDirty(player)
end

-- Fixa o produto de um expositor (ou libera, com ""). Não precisa estar perto:
-- é uma decisão de gestão, feita pelo painel da empresa.
local function setDisplayProduct(player: Player, pid: string, productId: string)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local id: string? = if productId == "" then nil else productId
	local ok, err = ShopLogic.assign(profile.shop, layoutOf(profile), pid, id, Products, Store)
	if not ok then
		notify(player, `notify.shop.{err}`, { name = productName(productId) })
		return
	end
	if id then
		notify(player, "notify.shop.assigned", { name = productName(id) })
	else
		notify(player, "notify.shop.unassigned")
	end
	StateService.markDirty(player)
end

-- Cardápio da estação (personalização no balcão): liga/desliga um tamanho
-- ou adicional. Decisão de gestão, pelo painel da empresa.
local function setMenuItem(player: Player, pid: string, id: string, on: boolean)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local ok, err = ShopLogic.setMenu(profile.shop, layoutOf(profile), pid, id, on, Store)
	if not ok then
		notify(player, `notify.menu.{err}`)
		return
	end
	refreshVisual(player)
	StateService.markDirty(player)
end

local function fillShelf(player: Player, pid: string)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local layout = layoutOf(profile)
	local entry = layout[pid]
	-- Máquina de venda: mesmo gesto, regra própria (MachineLogic).
	if MachineService.isMachine(entry) then
		local pos = itemPosition(player, profile, pid)
		if not pos or not near(player, pos) then
			notify(player, "notify.carry.far")
		elseif MachineService.fill(player, profile, pid) then
			refreshCarry(player)
			refreshVisual(player)
		end
		return
	end
	-- Forno: ingrediente vai para a padaria; o resto segue a regra do expositor
	-- (o forno industrial também recebe kits de pratos).
	if BakeryService.takesHand(profile, entry) then
		local pos = itemPosition(player, profile, pid)
		if not pos or not near(player, pos) then
			notify(player, "notify.carry.far")
		elseif BakeryService.fill(player, profile, pid) then
			refreshCarry(player)
		end
		return
	end
	-- Gôndola com seções: o aviso é da peça; vai para a seção do mesmo
	-- produto da mão, senão para a primeira vazia que aceite.
	local d = entry and Store.DISPLAYS[entry.i]
	if d and d.sections and d.sections > 1 then
		local held = profile.shop.hand and profile.shop.hand.p
		local chosen: string? = nil
		for k = 1, d.sections do
			local key = ShopLogic.sectionPid(pid, k)
			local s = profile.shop.shelves[key]
			if s and s.p == held and s.u > 0 then
				chosen = key
				break
			end
		end
		if not chosen then
			for k = 1, d.sections do
				local key = ShopLogic.sectionPid(pid, k)
				local s = profile.shop.shelves[key]
				local fixed = ShopLogic.assigned(profile.shop, key)
				if (not s or s.u <= 0) and (fixed == nil or fixed == held) then
					chosen = key
					break
				end
			end
		end
		pid = chosen or ShopLogic.sectionPid(pid, 1)
	end
	local pos = ShopLogic.entryOf(layout, pid)
		and (ShopLogic.displayOf(layout, pid, Store) or Store.STATIONS[entry and entry.i or ""])
		and itemPosition(player, profile, pid)
	if not pos or not near(player, pos) then
		notify(player, "notify.carry.far")
		return
	end
	local productId = profile.shop.hand and profile.shop.hand.p or ""
	local ok, err, units =
		ShopLogic.fillFromHand(profile.shop, layoutOf(profile), pid, Products, Store)
	if not ok then
		notify(
			player,
			if err == "no_stock" then "notify.carry.empty_hands" else `notify.shop.{err}`,
			{
				name = productName(productId),
			}
		)
		return
	end
	notify(player, "notify.shop.stocked", { units = units, name = productName(productId) })
	refreshCarry(player)
	refreshVisual(player)
	StateService.markDirty(player)
end

-- Forno: assar, tirar a fornada com as mãos ou ligar a receita do padeiro.
local function bakeryAction(player: Player, pid: string, action: string, id: string)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	if action == "start" or action == "take" then
		local pos = itemPosition(player, profile, pid)
		if not pos or not near(player, pos) then
			notify(player, "notify.bakery.far")
			return
		end
	end
	if BakeryService.act(player, profile, pid, action, id) and action == "take" then
		refreshCarry(player)
	end
end

local function dropBox(player: Player)
	local profile = DataService.getProfile(player)
	if not profile or not profile.shop.hand then
		return
	end
	StockLogic.drop(profile.shop, Products)
	refreshCarry(player)
	refreshVisual(player)
	StateService.markDirty(player)
end

-- ----------------------------------------------------------------- funcionários

-- Contratar (delta 1, index = candidato 1..3) ou demitir (delta -1, index =
-- membro da equipe; sem index, o último). Quem sai deixa a tarefa reservada
-- para o colega que assume o posto (as tarefas são por posto, não por pessoa).
-- Uniforme da função (13.6): peça, cor e boné. Vale para a equipe já em
-- campo e para quem for contratado depois.
local function setUniform(player: Player, role: string, piece: string, color: number, cap: boolean)
	local profile = DataService.getProfile(player)
	if not profile or not UniformLogic.validate(role, piece, color, cap) then
		return
	end
	local shop = profile.shop
	shop.uniforms = shop.uniforms or {}
	local spec = { p = piece, c = color, h = cap }
	shop.uniforms[role] = spec
	local rt = runtimes[player]
	if rt and rt.visuals then
		for i = 1, Store.STAFF[role].max do
			CustomerVisuals.setUniform(rt.visuals, `staff_{role}_{i}`, role, spec)
		end
	end
	notify(player, "notify.staff.uniform", { role = `@staff.{role}` })
	StateService.markDirty(player)
end
ShopService.setUniform = setUniform

local function hire(player: Player, role: string, delta: number, index: number?)
	local profile = DataService.getProfile(player)
	local spec = Store.STAFF[role]
	if not profile or not spec then
		return
	end
	local shop = profile.shop
	StaffLogic.reconcile(shop, Store.STAFF_ROLES, Store.STAFF)
	local staff = shop.staff
	local list = shop.crew[role]
	local n = (staff[role] or 0) + delta
	if n < 0 then
		return
	end
	if n > spec.max then
		notify(player, "notify.staff.max", { max = spec.max })
		return
	end
	if delta > 0 and not StaffLogic.hasWorkplace(role, layoutOf(profile), Store.STAFF_NEEDS) then
		notify(player, "notify.staff.needsPlace", {
			name = `@staff.{role}`,
			place = `@staff.place.{role}`,
		})
		return
	end
	local member: StaffLogic.Member
	if delta > 0 then
		member = StaffLogic.candidates(
			role,
			spec.salary,
			shop.staffSeq or 0,
			StaffLogic.names(shop.crew)
		)[index or 2]
		shop.staffSeq = (shop.staffSeq or 0) + 1
		table.insert(list, member)
	else
		local at = index or #list
		if not list[at] then
			return
		end
		member = table.remove(list, at) :: StaffLogic.Member
	end
	staff[role] = n
	notify(player, if delta > 0 then "notify.staff.hiredNamed" else "notify.staff.firedNamed", {
		person = member.n,
		name = `@staff.{role}`,
		amount = member.w,
	})
	StateService.markDirty(player)
end

-- Uma despesa dividida por negócio (Finanças). Confere o saldo antes: ou paga
-- tudo, ou nada (um salário pela metade não existe).
local function payParts(
	player: Player,
	profile: any,
	parts: { [string]: number },
	reason: string
): boolean
	local total = 0
	for _, amount in parts do
		total += math.max(0, amount)
	end
	local have = EconomyService.balance(player, ACCOUNT)
	if not have or have < total then
		return false
	end
	local ids = {}
	for id in parts do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local amount = parts[id]
		if amount > 0 then
			if not profile.businesses[id] then
				profile.businesses[id] = ProfileSchema.defaultBusiness()
			end
			if
				not EconomyService.transact(player, {
					from = ACCOUNT,
					business = id,
					amount = amount,
					reason = reason,
					category = "expense",
				})
			then
				return false
			end
		end
	end
	return true
end

local function salaryPerMinute(shop: any): number
	StaffLogic.reconcile(shop, Store.STAFF_ROLES, Store.STAFF)
	return StaffLogic.salaryPerMinute(shop) + DriverLogic.count(shop) * Vehicles.DRIVER.salary
end

-- Quantos caixas têm alguém atendendo: funcionários + o dono parado perto.
local function staffedLanes(player: Player, profile: any): number
	local rt = runtimes[player]
	local n = if rt and rt.unpaid then 0 else profile.shop.staff.cashier or 0
	for pid, entry in layoutOf(profile) do
		if
			type(entry) == "table"
			and Store.CHECKOUTS[entry.i]
			and not Store.SELF_CHECKOUTS[entry.i]
		then
			local pos = itemPosition(player, profile, pid)
			local root = rootOf(player)
			if pos and root and (root.Position - pos).Magnitude <= Store.CASHIER_REACH then
				n += 1
				break
			end
		end
	end
	return n
end

local function staffLabel(role: string, n: number): string
	local names = {
		cashier = "Caixa",
		stocker = "Estoquista",
		restocker = "Repositor",
		cleaner = "Faxineiro",
		mechanic = "Mecânico",
		receptionist = "Recepcionista",
		seller = "Vendedor",
		boxoffice = "Bilheteiro",
		drivethru = "Atendente",
		attendant = "Frentista",
		stationmanager = "Gerente",
		baker = "Padeiro",
		cupmaker = "Atendente",
	}
	return `{names[role] or role} {n}`
end

-- Modo de teste (perfil em memória): o depósito se repõe sozinho, pago a
-- preço de tabela como "supply.order". Teste da noite ef2467b: em horas de
-- Play o depósito esvaziou e 2.283 clientes desistiram por falta de produto.
-- A meta de cada produto é o que havia no depósito na primeira olhada.
local SANDBOX_RESTOCK_EVERY = 60
local function sandboxRestock(player: Player, profile: any, rt: any, dt: number)
	if not DataService.inSandbox(player) or DataService.environment == "production" then
		return
	end
	rt.sandboxAcc = (rt.sandboxAcc or SANDBOX_RESTOCK_EVERY) + dt
	if rt.sandboxAcc < SANDBOX_RESTOCK_EVERY then
		return
	end
	rt.sandboxAcc = 0
	local shop = profile.shop
	local target = rt.sandboxTarget
	if not target then
		target = {}
		for id, boxes in shop.stock do
			if type(boxes) == "number" and boxes > 0 then
				target[id] = boxes
			end
		end
		rt.sandboxTarget = target
		return
	end
	local ids = {}
	for id in target do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local have = shop.stock[id] or 0
		local product = Products.get(id)
		if product and have * 2 < target[id] then
			local boxes = target[id] - have
			local parts = { [Products.businessOf(id)] = boxes * product.boxCost }
			if payParts(player, profile, parts, "supply.order") then
				shop.stock[id] = have + boxes
				StateService.markDirty(player)
			end
		end
	end
end

-- Medidor: tarefas de funcionário concluídas e desistidas por função, na
-- janela de 10 s (partida longa e9eab85: faltou produto só na tela).
-- Expositor onde um funcionário desistiu fica de lado por este tempo.
local STAFF_SKIP_SECONDS = 45
local staffDone: { [string]: number } = {}
local staffFailed: { [string]: number } = {}

-- Faz o trabalho dos funcionários (regra) e mexe os bonecos (visual).
-- Gerente: a cada 45 s olha a empresa e avisa o gargalo mais urgente em
-- linguagem simples. O mesmo aviso só se repete depois de 5 min.
local MANAGER_EVERY = 45
local MANAGER_REPEAT = 300
local function managerTick(player: Player, profile: any, rt: Runtime, dt: number)
	rt.managerAcc = (rt.managerAcc or 0) + dt
	if rt.managerAcc < MANAGER_EVERY or not profile.shop.open then
		return
	end
	rt.managerAcc = 0
	local findings = ManagerLogic.analyze(
		profile.shop,
		ShopService.servableLayout(profile),
		Products,
		Store,
		rt.sim,
		staffedLanes(player, profile)
	)
	-- As saídas contam por janela: zera a cada olhada do gerente.
	rt.sim.exits = nil
	local top = findings[1]
	if not top then
		rt.managerLast = nil
		return
	end
	local now = os.clock()
	if top.key == rt.managerLast and now - (rt.managerAt or -math.huge) < MANAGER_REPEAT then
		return
	end
	rt.managerLast, rt.managerAt = top.key, now
	notify(player, top.key, top.params)
end

-- Desistências seguidas até avisar "caminho bloqueado" e intervalo entre avisos.
local STAFF_BLOCKED_AFTER = 3
local STAFF_BLOCKED_COOLDOWN = 120

-- O repositor chegou: expositor, estação, forno ou máquina de venda.
local function restockOne(shop: any, layout: any, pid: string, productId: string): boolean
	if MachineService.isSlot(layout, pid) then
		return MachineService.restockApply(shop, layout, pid, productId)
	end
	if BakeryService.takesProduct(layout[pid], productId) then
		return BakeryService.restockApply(shop, layout, pid, productId)
	end
	return ShopLogic.restockApply(shop, layout, Products, Store, pid, productId)
end

-- Uma viagem do repositor leva um carrinho: até Store.RESTOCK_CART_BOXES
-- caixas do mesmo produto, até encher o expositor. Partida longa e9eab85: com
-- uma caixa por viagem, andando de verdade, os três repositores não davam
-- conta e as gôndolas zeraram com o depósito cheio.
local function restockApply(shop: any, layout: any, pid: string, productId: string): boolean
	if MachineService.isSlot(layout, pid) or BakeryService.takesProduct(layout[pid], productId) then
		return restockOne(shop, layout, pid, productId)
	end
	local ok = false
	for _ = 1, Store.RESTOCK_CART_BOXES do
		if not restockOne(shop, layout, pid, productId) then
			break
		end
		ok = true
	end
	return ok
end

local function workStaff(player: Player, profile: any, rt: Runtime, dt: number)
	local shop = profile.shop
	StaffLogic.reconcile(shop, Store.STAFF_ROLES, Store.STAFF)
	local layout = layoutOf(profile)
	local territory = territoryEntry(player)
	if not territory then
		return
	end
	local receiving = receivingPoints(player, profile)
	local points = rt.visuals.points
	local side = Vector3.new(-territory.faceZ, 0, territory.faceX)
	local storageSpots: { Vector3 } = {}
	local storageIds = {}
	for pid, entry in layout do
		if type(entry) == "table" and Products.STORAGE[entry.i] then
			table.insert(storageIds, pid)
		end
	end
	table.sort(storageIds)
	for _, pid in storageIds do
		local entry = layout[pid]
		local item = Catalog.get(entry.i)
		local cf = BuildService.itemCFrame(territory, entry)
		if item and cf then
			table.insert(
				storageSpots,
				(cf * CFrame.new(0, 0, item.d * Estate.CELL / 2 + 3)).Position
			)
		end
	end
	local storagePos: Vector3? = storageSpots[1]
	-- Depósito mais perto de onde a caixa vai, de preferência no mesmo andar.
	-- Todos buscavam no primeiro: no 3º piso do shopping cada viagem passava
	-- pelo térreo e três repositores não davam conta dos expositores.
	local function storageNear(to: Vector3?): Vector3?
		return if to then StaffLogic.nearest(storageSpots, to) else storagePos
	end
	-- O ponto de recebimento pode estar dentro da pilha de caixas. A equipe
	-- usa a área de circulação ao lado, não o centro da doca.
	local dockAccess = if receiving[1] then receiving[1] + side * 7 else nil
	-- Mecânico i fica ao lado do box i (na ordem dos boxes); recepcionista,
	-- vendedor e bilheteiro ao lado do quarto, carro ou tela de número i (ou
	-- do primeiro, se houver menos).
	local function spotAt(kinds: any, i: number): Vector3?
		local first, k = nil, 0
		for _, pid in ShopLogic.sortedPids(layout) do
			local entry = layout[pid]
			if type(entry) == "table" and kinds[entry.i] then
				k += 1
				first = first or pid
				if k == i then
					return tablePoint(player, layout, pid, 1)
				end
			end
		end
		return if first then tablePoint(player, layout, first, 1) else nil
	end
	local function mechanicSpot(i: number): Vector3?
		local k = 0
		for _, pid in ShopLogic.sortedPids(layout) do
			local entry = layout[pid]
			if type(entry) == "table" and (Store.WORKSHOP_BAYS :: any)[entry.i] then
				k += 1
				if k == i then
					return tablePoint(player, layout, pid, 1)
				end
			end
		end
		return nil
	end
	local changed = false
	rt.sim.attended = AttendantPost.attended(
		player,
		layout,
		working(shop, rt, "cupmaker"),
		function(i: number): Vector3?
			return CustomerVisuals.positionOf(rt.visuals, `staff_cupmaker_{i}`)
		end
	)
	for roleIndex, role in Store.STAFF_ROLES do
		local spec = Store.STAFF[role]
		local count = if rt.unpaid then 0 else shop.staff[role] or 0
		for i = 1, spec.max do
			local key = `staff_{role}_{i}`
			if i > count then
				if CustomerVisuals.has(rt.visuals, key) then
					CustomerVisuals.remove(rt.visuals, key)
				end
				rt.timers[key] = nil
				rt.jobs[key] = nil
				rt.idle[key] = nil
				rt.fails[key] = nil
			else
				-- Nasce na calçada, em posição distinta para cada função e índice.
				local wx, wz = City.staffSpawn(territory, roleIndex, i)
				local waiting = Vector3.new(wx, City.GROUND_Y, wz)
				local home = if role == "cashier"
					then points and points.cashiers[i]
					elseif role == "stocker" then dockAccess
					elseif role == "mechanic" then mechanicSpot(i)
					elseif role == "receptionist" then spotAt(Store.HOTEL_ROOMS, i)
					elseif role == "seller" then spotAt(Store.DEALER_SPOTS, i)
					elseif role == "boxoffice" then spotAt(Store.CINEMA_SCREENS, i)
					elseif role == "drivethru" then DriveThruService.post(player, layout)
					elseif role == "attendant" then FuelService.post(player, layout, rt)
					elseif role == Fuel.MANAGER then FuelService.managerPost(player, layout)
					elseif role == "baker" then spotAt(Store.STAFF_NEEDS.baker, i)
					elseif role == "cupmaker" then AttendantPost.of(player, layout, i)
					else storagePos
				if not CustomerVisuals.has(rt.visuals, key) then
					local member = shop.crew[role] and shop.crew[role][i]
					CustomerVisuals.spawnWorker(
						rt.visuals,
						key,
						role,
						if member then member.n else staffLabel(role, i),
						waiting,
						UniformLogic.get(shop.uniforms, role)
					)
				end
				if not spec.seconds then
					CustomerVisuals.ensureAt(rt.visuals, key, home or waiting)
				end
				local job = rt.jobs[key]
				if job then
					-- A mercadoria só muda de lugar quando o funcionário chega.
					if job.phase == "arrived" then
						rt.jobs[key] = nil
						CustomerVisuals.carry(rt.visuals, key, false)
						CustomerVisuals.gesture(
							rt.visuals,
							key,
							if job.role == "cleaner" then "wipe" else "stock"
						)
						if job.role == "restocker" then
							-- Repõe unidade por unidade: o braço vai e volta algumas
							-- vezes enquanto as unidades aparecem (GoodsController).
							for k = 1, 4 do
								task.delay(k * 1.1, function()
									CustomerVisuals.gesture(rt.visuals, key, "stock")
								end)
							end
						end
						local ok = if job.role == "cleaner"
							then cleanSpot(rt, shop, job.pid :: string)
							elseif job.role == "stocker" then StockLogic.stockerApply(
								shop,
								layout,
								Products,
								job.product
							)
							elseif job.role == "baker" then BakeryService.bakerApply(
								player,
								profile,
								job
							)
							else restockApply(shop, layout, job.pid :: string, job.product)
						rt.fails[key] = nil
						if ok then
							staffDone[job.role] = (staffDone[job.role] or 0) + 1
							changed = true
							if job.role == "restocker" and rt.sim.demand then
								rt.sim.demand[job.product] = nil
							end
						end
					elseif
						ShopLogic.staffGiveUp(
							CustomerVisuals.stalledFor(rt.visuals, key),
							os.clock() - job.started,
							CustomerVisuals.isWalking(rt.visuals, key)
						)
					then
						-- Caminho bloqueado ou demorado: desiste sem mover nada.
						-- Três seguidas: avisa o dono e marca o ponto onde travou.
						staffFailed[role] = (staffFailed[role] or 0) + 1
						rt.fails[key] = (rt.fails[key] or 0) + 1
						if
							rt.fails[key] >= STAFF_BLOCKED_AFTER
							and os.clock() - (rt.blockedNotice or -math.huge)
								> STAFF_BLOCKED_COOLDOWN
						then
							rt.blockedNotice = os.clock()
							rt.fails[key] = 0
							notify(player, `notify.staff.blocked.{role}`, {
								point = CustomerVisuals.positionOf(rt.visuals, key),
							})
						end
						-- Não volta ao mesmo expositor logo em seguida: se o caminho
						-- até ele está travado, a equipe seguia presa nele.
						if job.pid then
							rt.skipUntil = rt.skipUntil or {}
							rt.skipUntil[job.pid] = os.clock() + STAFF_SKIP_SECONDS
						end
						rt.jobs[key] = nil
						CustomerVisuals.carry(rt.visuals, key, false)
						CustomerVisuals.ensureAt(rt.visuals, key, home or waiting)
					end
				elseif spec.seconds and not CustomerVisuals.isWalking(rt.visuals, key) then
					rt.timers[key] = (rt.timers[key] or 0) + dt
					if rt.timers[key] >= StaffLogic.taskSeconds(shop, role, i, spec.seconds) then
						rt.timers[key] = 0
						local visible = CustomerVisuals.has(rt.visuals, key)
						local from: Vector3?, to: Vector3?, plan: any = nil, nil, nil
						if role == "stocker" then
							local carrying: { [string]: number } = {}
							for _, other in rt.jobs do
								if other.role == "stocker" and other.product then
									carrying[other.product] = (carrying[other.product] or 0) + 1
								end
							end
							local id = StockLogic.stockerPlan(
								shop,
								layout,
								Products,
								WorkshopLogic.neededParts(shop.workshop),
								carrying
							)
							if id then
								plan = { role = role, product = id }
								from, to = dockAccess, storagePos
							end
						elseif role == "cleaner" then
							-- Faxineiro: vai até a mesa suja de menor pid que ninguém pegou.
							local taken = {}
							for _, other in rt.jobs do
								if other.role == "cleaner" and other.pid then
									taken[other.pid] = true
								end
							end
							local dirty = {}
							for pid in rt.sim.dirty or {} do
								if not taken[pid] then
									table.insert(dirty, pid)
								end
							end
							-- Aparelhos da academia para higienizar.
							if rt.gym then
								for _, pid in GymLogic.dirtyMachines(rt.gym) do
									if not taken[pid] then
										table.insert(dirty, pid)
									end
								end
							end
							-- Quartos de hotel para arrumar também.
							if shop.hotel then
								for _, pid in HotelLogic.dirtyRooms(shop.hotel) do
									if not taken[pid] then
										table.insert(dirty, pid)
									end
								end
							end
							table.sort(dirty)
							local pid = dirty[1]
							local spot = pid and tablePoint(player, layout, pid, 2)
							if pid and spot then
								plan = { role = role, pid = pid, product = "" }
								from, to = spot, spot
							end
						elseif role == "restocker" then
							local busy: { [string]: boolean } = {}
							for _, other in rt.jobs do
								if other.role == "restocker" and other.pid then
									busy[other.pid] = true
								end
							end
							for spid, untilAt in rt.skipUntil or {} do
								if os.clock() < untilAt then
									busy[spid] = true
								else
									rt.skipUntil[spid] = nil
								end
							end
							local pid, id, fill = ShopLogic.restockPlan(
								shop,
								layout,
								Products,
								Store,
								busy,
								rt.sim.demand,
								WorkshopLogic.reservedParts(shop.workshop)
							)
							-- Máquina: pedido do dono na frente; senão, o mais vazio.
							local vend, mid =
								MachineService.restockPlan(profile, busy, i, count, fill)
							if vend and mid then
								plan = { role = role, product = mid, pid = vend }
								to = MachineService.front(player, profile, vend)
								from = storageNear(to)
							elseif pid and id then
								plan = { role = role, product = id, pid = pid }
								to = points and points.shelves[pid]
								from = storageNear(to)
							end
							-- Forno mais vazio que o expositor: ingrediente primeiro.
							if not vend then
								local oven, needed = BakeryService.restockPlan(profile, busy, fill)
								if oven and needed then
									plan = { role = role, product = needed, pid = oven }
									to = tablePoint(player, layout, oven, 1)
									from = storageNear(to)
								end
							end
						elseif role == "baker" then
							local busy: { [string]: boolean } = {}
							for _, other in rt.jobs do
								if other.role == "baker" and other.pid then
									busy[other.pid] = true
								end
							end
							plan = BakeryService.bakerPlan(profile, busy)
							if plan then
								plan.role = role
								from = tablePoint(player, layout, plan.pid, 1)
								to = if plan.kind == "start"
									then from
									elseif plan.to then points and points.shelves[plan.to]
									else storageNear(from)
							end
						end
						if not plan then
							-- Sem tarefa: a cada três rodadas confere um expositor
							-- (anda até ele) em vez de ficar parado no posto.
							rt.idle[key] = (rt.idle[key] or 0) + 1
							local round = rt.idle[key]
							local check: Vector3? = nil
							if role ~= "stocker" and round % 3 == 0 and points then
								local pids = {}
								for spid in points.shelves do
									table.insert(pids, spid)
								end
								table.sort(pids)
								if #pids > 0 then
									check = points.shelves[pids[1 + (round // 3 + i) % #pids]]
								end
							end
							if check then
								CustomerVisuals.walkTo(rt.visuals, key, { check })
							else
								CustomerVisuals.ensureAt(rt.visuals, key, home or waiting)
							end
						elseif visible and from and to then
							plan.phase = "toSource"
							plan.started = os.clock()
							rt.jobs[key] = plan
							local target = to :: Vector3
							CustomerVisuals.walkTo(rt.visuals, key, { from :: Vector3 }, function()
								if rt.jobs[key] ~= plan then
									return
								end
								plan.phase = "toTarget"
								CustomerVisuals.carry(
									rt.visuals,
									key,
									plan.role ~= "cleaner" and plan.kind ~= "start"
								)
								CustomerVisuals.walkTo(rt.visuals, key, { target }, function()
									if rt.jobs[key] == plan then
										plan.phase = "arrived"
									end
								end)
							end)
						else
							-- Sem boneco no mundo (servidor de teste): aplica direto.
							local ok = if role == "cleaner"
								then cleanSpot(rt, shop, plan.pid)
								elseif role == "stocker" then StockLogic.stockerApply(
									shop,
									layout,
									Products,
									plan.product
								)
								elseif role == "baker" then BakeryService.bakerApply(
									player,
									profile,
									plan
								)
								else restockApply(shop, layout, plan.pid, plan.product)
							if ok then
								-- Conta também aqui (teste c9cbdf1: "repor/10s" em 0 com as
								-- gôndolas sendo repostas por este caminho).
								staffDone[role] = (staffDone[role] or 0) + 1
								changed = true
							end
						end
					end
				end
			end
		end
	end
	if changed then
		StateService.markDirty(player)
		-- Etiquetas dos expositores e da estação mostram o que o funcionário pôs.
		refreshVisual(player)
	end
	-- Salários: a cada minuto no jogo, cada função para o seu negócio
	-- (Finanças: antes tudo caía no Varejo).
	local salary = salaryPerMinute(shop)
	if salary > 0 then
		rt.salaryAcc += dt
		if rt.salaryAcc >= 60 then
			rt.salaryAcc -= 60
			local parts = StaffLogic.salaryByBusiness(shop, Store.STAFF_BUSINESS, BUSINESS)
			parts[BUSINESS] = (parts[BUSINESS] or 0) + (salary - StaffLogic.salaryPerMinute(shop))
			local paid = payParts(player, profile, parts, "shop.salaries")
			if paid and rt.unpaid then
				rt.unpaid = false
			elseif not paid and not rt.unpaid then
				rt.unpaid = true
				notify(player, "notify.staff.unpaid", { amount = salary })
			end
		end
	end
end

local function setOpen(player: Player, open: boolean)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local shop = profile.shop
	if open then
		local ok, req = ShopLogic.requirements(shop, layoutOf(profile), Store)
		if not ok then
			local missing = if not req.door
				then "door"
				elseif not req.checkout then "checkout"
				else "stocked"
			notify(player, `notify.shop.need.{missing}`)
			return
		end
	end
	shop.open = open
	notify(player, if open then "notify.shop.opened" else "notify.shop.closed")
	StateService.markDirty(player)
end

local function setPrice(player: Player, productId: string, pct: number)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	if ShopLogic.setPrice(profile.shop, productId, pct, Products, Store) then
		StateService.markDirty(player)
	end
end

-- Vaga livre para um cliente. Depende do asfalto e das paredes: só o layout
-- completo serve. As ruas ficam prontas até a planta mudar.
local function freeSpot(territory: any, profile: any, rt: any): any
	local plan = profile.estate.layout
	local revision = LayoutView.revision(plan)
	if not rt.roads or rt.roads.plan ~= plan or rt.roads.revision ~= revision then
		rt.roads = { plan = plan, revision = revision, shared = {} }
	end
	return ShopService.carTrip(territory, plan, rt.visuals.busy, nil, rt.roads.shared)
end

-- O carro do cliente ficou com uma vaga: conta a permanência e o totem.
local function parked(player: Player, profile: any, rt: any, id: number)
	PaidParkingService.arrived(profile, id)
	local car = rt.visuals.cars[id]
	if car then
		car.payAt = function(from: Vector3): Vector3?
			return PaidParkingService.payPoint(player, id, from)
		end
	end
end

-- Conveniência: o motorista que acabou no posto estaciona e entra na loja.
-- false = sem vaga ou sem lugar; ele vai embora como sempre.
local function fromStation(player: Player, profile: any, rt: any, car: number): boolean
	local territory = EstateService.territoryOf(player)
	if not territory or rt.solo then
		return false
	end
	local trip = freeSpot(territory, profile, rt)
	local id = trip
		and ShopLogic.guest(
			rt.sim,
			profile.shop,
			ShopService.servableLayout(profile),
			Products,
			rt.rng,
			Store
		)
	if not id then
		return false
	end
	profile.shop.stats.customers += 1
	noteVisit(rt, "entered")
	local seconds = CustomerVisuals.moveCar(rt.visuals, car, id, trip.pid, trip.route, trip.out)
	local visitor = findVisitor(rt, id)
	if visitor then
		visitor.t += seconds
	end
	parked(player, profile, rt, id)
	CustomerVisuals.spawn(rt.visuals, id)
	return true
end

local function simulate(player: Player, dt: number)
	local profile = DataService.getProfile(player)
	if not profile or not EstateService.territoryId(player) then
		return
	end
	local shop = profile.shop
	local layout = layoutOf(profile)
	ShopLogic.reconcile(shop, layout, Products, Store)
	if shop.open and not ShopLogic.requirements(shop, layout, Store) then
		shop.open = false
		notify(player, "notify.shop.autoClosed")
		StateService.markDirty(player)
	end
	local rt = runtimeOf(player)
	if not rt then
		return
	end
	-- Hortifrúti estraga (mesmo com a loja fechada).
	for _, s in ShopLogic.spoil(shop, os.time(), Products, Store) do
		notify(player, "notify.shop.spoiled", { units = s.lost, name = productName(s.p) })
		BakeryService.noteLost(shop, s.p, s.lost)
		StateService.markDirty(player)
	end
	-- Custos de funcionamento: a cada minuto aberto.
	if shop.open then
		rt.costAcc += dt
		if rt.costAcc >= 60 then
			rt.costAcc -= 60
			local cost = ShopLogic.openCostPerMinute(layout, Store)
			local paid = payParts(
				player,
				profile,
				ShopLogic.openCostByBusiness(layout, Store, shop, Products),
				"shop.upkeep"
			)
			if not paid then
				shop.open = false
				notify(player, "notify.shop.noCashClosed", { amount = cost })
				StateService.markDirty(player)
			end
		end
	end
	sandboxRestock(player, profile, rt, dt)
	workStaff(player, profile, rt, dt)
	managerTick(player, profile, rt, dt)
	bankTick(player, profile, rt, dt)
	mallTick(player, profile, rt, dt)
	dealerTick(player, profile, rt, dt)
	workshopTick(player, profile, rt, dt)
	cinemaTick(player, profile, rt, dt)
	hotelTick(player, profile, rt, dt)
	gymTick(player, profile, rt, dt)
	MachineService.tick(player, profile, rt, dt)
	FuelService.tick(
		player,
		profile,
		rt,
		dt,
		ShopService.carTrip,
		working(shop, rt, "attendant") > 0,
		function(car: number): boolean
			return fromStation(player, profile, rt, car)
		end,
		function(): (number?, number?)
			return ShopLogic.takeUnit(rt.sim, shop, layout, Fuel.OIL, Products, Store)
		end,
		working(shop, rt, Fuel.MANAGER) > 0
	)
	BakeryService.tick(player, profile, dt)
	DriveThruService.tick(player, profile, rt, dt, working(shop, rt, DriveThru.ROLE))
	contractTick(player, profile)
	driverTick(player, profile)
	local now = os.time()
	if shop.campaigns then
		for id, ends in shop.campaigns do
			if ends <= now then
				notify(player, "notify.campaign.ended", { name = `@campaign.{id}` })
			end
		end
		CampaignLogic.prune(shop, now)
	end
	rt.sim.boost = demandBoost(profile, layout, now)
	rt.sim.hot = eventOf[profile] and eventOf[profile].hot
	if not shop.open and #rt.sim.customers == 0 then
		return
	end
	local events = ShopLogic.step(
		rt.sim,
		shop,
		ShopService.servableLayout(profile),
		dt * (if rt.solo then rt.solo.pace else 1),
		rt.rng,
		Products,
		Store,
		staffedLanes(player, profile)
	)
	local changed = false
	syncDirty(player, rt, layout)
	for _, e in events do
		if e.kind == "arrive" then
			shop.stats.customers += 1
			noteVisit(rt, "entered")
			if rt.solo then
				-- Cena de compra única: procura o produto da cena e compra.
				local visitor = findVisitor(rt, e.id)
				if visitor then
					visitor.wants, visitor.kind, visitor.patience = { rt.solo.want }, "regular", 3
				end
			end
			local territory = territoryEntry(player)
			-- A cena de compra única começa na calçada (sem carro), perto da porta.
			local trip = if territory and not rt.solo then freeSpot(territory, profile, rt) else nil
			if trip then
				local delayTime =
					CustomerVisuals.arrival(rt.visuals, e.id, trip.pid, trip.route, trip.out)
				for _, visitor in rt.sim.customers do
					if visitor.id == e.id then
						visitor.t += delayTime
					end
				end
				parked(player, profile, rt, e.id)
			end
			CustomerVisuals.spawn(rt.visuals, e.id)
		elseif e.kind == "shop" then
			-- O tempo de escolha só corre depois que o boneco chega às prateleiras.
			local visitor = findVisitor(rt, e.id)
			local tag = {}
			local shopperId = e.id
			local function release()
				if visitor and visitor.holdTag == tag then
					visitor.hold, visitor.holdTag = nil, nil
					-- Prateleira do outro lado de uma parede: não pega nada.
					if CustomerVisuals.reached(rt.visuals, shopperId) == false then
						noteBlock(
							"prateleira",
							e.shelves and e.shelves[1],
							CustomerVisuals.positionOf(rt.visuals, shopperId),
							nil,
							false
						)
						local ev = ShopLogic.giveUp(rt.sim, shopperId, Store, "blockedShelf")
						if ev then
							noteVisit(rt, "left", ev.cause)
							shop.stats.lost += 1
							ShopLogic.addRating(shop, 1, Store)
							CustomerVisuals.bag(rt.visuals, shopperId, false)
							CustomerVisuals.leave(rt.visuals, shopperId)
							StateService.markDirty(player)
						end
					end
				end
			end
			if visitor then
				visitor.hold, visitor.holdTag = true, tag
			end
			-- Pega a cesta na entrada e põe um produto de cada prateleira
			-- (só desenho; o que vale é o cesto da simulação, ao entrar na fila).
			-- Quem só pediu açaí não pega cesta: sai do balcão com o copo.
			local cup, cupStation = cupOf(visitor)
			if not cup or basketItems(visitor) ~= "" then
				CustomerVisuals.basket(rt.visuals, e.id, "")
			end
			local picked = {}
			local function onPick(pid: string)
				local _, estate = EstateService.territoryOf(player)
				local items = estate and estate:FindFirstChild("Items")
				local item = items and BuildService.modelOf(items, pid)
				if item and cup and pid == cupStation then
					-- O copo é montado no balcão, camada por camada.
					item:SetAttribute("Making", cup)
					local madeAt = serverNow()
					item:SetAttribute("MakingAt", madeAt)
					item:AddTag(Store.CUP_TAG)
					local i, front = AttendantPost.at(player, layout, pid)
					if i and rt.sim.attended and rt.sim.attended[pid] then
						-- O atendente vira para o cliente, monta e entrega.
						local key = `staff_cupmaker_{i}`
						CustomerVisuals.pose(rt.visuals, key, nil, front)
						for k = 0, 3 do
							task.delay(k * 1.1, function()
								CustomerVisuals.gesture(
									rt.visuals,
									key,
									if k < 3 then "make" else "serve"
								)
								-- O copo pronto sai do tampo para a mão dele.
								if k == 3 and item:GetAttribute("MakingAt") == madeAt then
									item:SetAttribute("Making", nil)
									CustomerVisuals.cup(rt.visuals, key, cup)
									task.delay(1.1, CustomerVisuals.cup, rt.visuals, key, nil)
								end
							end)
						end
					end
				end
				local product = item and item:GetAttribute("Product")
				if type(product) == "string" and product ~= "" then
					table.insert(picked, `{product}:1`)
					CustomerVisuals.basket(rt.visuals, shopperId, table.concat(picked, ";"))
				end
			end
			if CustomerVisuals.shop(rt.visuals, e.id, e.shelves or {}, release, onPick) then
				watchHold(rt.visuals, shopperId, function()
					return visitor ~= nil and visitor.holdTag == tag
				end, release)
			else
				release()
			end
		elseif e.kind == "fit" and e.cabin then
			-- Vai até o provador (o tempo provando é da simulação).
			CustomerVisuals.shop(rt.visuals, e.id, { e.cabin }, function() end)
		elseif e.kind == "queue" then
			-- Agora a cesta mostra exatamente o que foi reservado.
			local visitor = findVisitor(rt, e.id)
			if visitor then
				local cup = cupOf(visitor)
				local items = basketItems(visitor)
				if not cup or items ~= "" then
					CustomerVisuals.basket(rt.visuals, e.id, items)
				end
				CustomerVisuals.cup(rt.visuals, e.id, cup)
			end
			changed = true
		elseif e.kind == "pay" then
			local lane = 1
			for l, id in rt.sim.lanes do
				if id == e.id then
					lane = l
				end
			end
			-- O dinheiro só entra quando o cliente chega ao balcão. Se o boneco
			-- não chegou (caminho bloqueado ou tempo esgotado), ele desiste:
			-- nada de venda à distância.
			local visitor = findVisitor(rt, e.id)
			local tag = {}
			local customerId = e.id
			local function release()
				if not visitor or visitor.holdTag ~= tag then
					return
				end
				local far = CustomerVisuals.distanceToLane(rt.visuals, customerId, lane)
				local reached = CustomerVisuals.reached(rt.visuals, customerId)
				local blocked = reached == false
				if (far and far > COUNTER_REACH) or blocked then
					local pts = rt.visuals.points
					noteBlock(
						"caixa",
						pts
							and pts.lanePids
							and pts.lanePids[1 + (lane - 1) % math.max(1, #pts.lanePids)],
						CustomerVisuals.positionOf(rt.visuals, customerId),
						far,
						not blocked
					)
					local ev = ShopLogic.giveUp(
						rt.sim,
						customerId,
						Store,
						NavLogic.checkoutCause(
							reached,
							CustomerVisuals.isWalking(rt.visuals, customerId)
						)
					)
					if ev then
						noteVisit(rt, "left", ev.cause)
						shop.stats.lost += 1
						ShopLogic.addRating(shop, 1, Store)
						CustomerVisuals.bag(rt.visuals, customerId, false)
						CustomerVisuals.leave(rt.visuals, customerId)
						StateService.markDirty(player)
					end
					return
				end
				visitor.hold, visitor.holdTag = nil, nil
				-- Chegou ao caixa: os produtos vão para a esteira e passam no
				-- leitor durante o tempo de atendimento (visitor.t).
				checkoutShow(player, rt, lane, {
					Scan = basketItems(visitor),
					ScanAt = serverNow(),
					ScanDur = math.max(1, (visitor.t or 3) / (if rt.solo then rt.solo.pace else 1)),
					Paid = 0,
				})
				CustomerVisuals.unload(rt.visuals, customerId)
				CustomerVisuals.gesture(rt.visuals, customerId, "pick")
			end
			if visitor then
				visitor.hold, visitor.holdTag = true, tag
			end
			if CustomerVisuals.pay(rt.visuals, e.id, lane, release) then
				watchHold(rt.visuals, customerId, function()
					return visitor ~= nil and visitor.holdTag == tag
				end, release)
			else
				release()
			end
		elseif e.kind == "sale" then
			PaidParkingService.sold(profile, e.id)
			local amount = e.amount or 0
			if amount > 0 then
				-- Um só pagamento, dividido por negócio no relatório (varejo,
				-- cafeteria...). O dinheiro vai todo para o mesmo saldo.
				local bySegment: { [string]: number } = {}
				local counted = 0
				-- O que saiu do forno da casa é receita da padaria.
				local own = BakeryService.ownSales(shop, e.byProduct, e.sold)
				for productId, value in e.byProduct or {} do
					local businessId = Products.businessOf(productId)
					local baked = own[productId] or 0
					if baked > 0 then
						bySegment.bakery = (bySegment.bakery or 0) + baked
					end
					if value > baked then
						bySegment[businessId] = (bySegment[businessId] or 0) + value - baked
					end
					counted += value
				end
				if counted ~= amount then
					bySegment = { [BUSINESS] = amount }
				end
				local saleId = `sale_{player.UserId}_{shop.stats.sales + 1}`
				local sold = true
				local ids = {}
				for businessId in bySegment do
					table.insert(ids, businessId)
				end
				table.sort(ids)
				for n, businessId in ids do
					if not profile.businesses[businessId] then
						profile.businesses[businessId] = ProfileSchema.defaultBusiness()
					end
					local ok = EconomyService.transact(player, {
						id = if n == 1 then saleId else `{saleId}_{businessId}`,
						to = ACCOUNT,
						business = businessId,
						amount = bySegment[businessId],
						reason = "shop.sale",
						category = "revenue",
					})
					sold = sold and ok
				end
				if sold then
					shop.stats.sales += 1
					noteVisit(rt, "bought")
					local ownCosts = BakeryService.soldCosts(shop, e.costs, e.sold)
					local function addCogs(businessId: string, value: number)
						local b = profile.businesses[businessId] :: any
						if b and value > 0 then
							b.cogs = (b.cogs or 0) + value
						end
					end
					for productId, value in e.costs or {} do
						local baked = ownCosts[productId] or 0
						addCogs("bakery", baked)
						addCogs(Products.businessOf(productId), value - baked)
					end
					local points = rt.visuals.points
					local extra = nil
					for businessId in bySegment do
						extra = extra or SEGMENT_SOUND[businessId]
					end
					notify(player, "fx.sale", {
						amount = amount,
						point = points and points.lanes[e.lane or 1],
						extra = extra,
					})
					-- Funcionário do caixa passa o item (gesto curto).
					-- No autoatendimento quem passa é o próprio cliente.
					local cashier = (e.lane or 1) - (points and points.selfLanes or 0)
					CustomerVisuals.gesture(
						rt.visuals,
						if cashier > 0 then `staff_cashier_{cashier}` else e.id,
						if cashier > 0 then "scan" else "pick"
					)
					checkoutShow(player, rt, e.lane or 1, {
						Paid = amount,
						PaidAt = serverNow(),
					})
					shop.stats.units += e.units or 0
					if e.sold and next(e.sold) then
						SupplyBook.noteSold(SupplyBook.of(profile), e.sold, os.time())
					end
					local ups = ShopLogic.addXp(
						shop,
						Store.XP_PER_SALE + (e.units or 0) * Store.XP_PER_UNIT,
						Store
					)
					if ups > 0 then
						notify(player, "notify.shop.levelUp", { level = shop.level })
					end
				end
			end
			ShopLogic.addRating(shop, e.stars or 5, Store)
			-- Saiu satisfeito: acena para o caixa (animação do Roblox, só visual).
			if (e.stars or 5) >= 5 then
				CustomerVisuals.gesture(rt.visuals, e.id, "wave")
			end
			-- O copo que saiu de verdade (pode ter trocado por falta de estoque).
			CustomerVisuals.cup(rt.visuals, e.id, e.cups and e.cups[1])
			CustomerVisuals.bag(rt.visuals, e.id, true, e.cups)
			CustomerVisuals.leave(rt.visuals, e.id)
			changed = true
		elseif e.kind == "dine" and e.table then
			-- Come no salão: vai até a mesa (o tempo de refeição corre no ShopLogic).
			local seated = rt.sim.seated and rt.sim.seated[e.table] or 1
			local point = tablePoint(player, layout, e.table, seated)
			if point then
				-- Chegou: senta virado para a mesa (animação de sentar do Roblox).
				local territory = territoryEntry(player)
				local entry = layout[e.table]
				local center = territory and entry and BuildService.itemCFrame(territory, entry)
				local id = e.id
				CustomerVisuals.walkTo(rt.visuals, id, { point }, function()
					CustomerVisuals.pose(rt.visuals, id, "sit", center and center.Position)
				end)
			end
		elseif e.kind == "dirty" then
			CustomerVisuals.leave(rt.visuals, e.id)
			changed = true
		elseif e.kind == "abandon" then
			shop.stats.lost += 1
			noteVisit(rt, "left", e.cause)
			ShopLogic.addRating(shop, e.stars or 1, Store)
			if e.cause then
				CustomerVisuals.say(rt.visuals, e.id, `exit.{e.cause}`, e.product)
			end
			CustomerVisuals.bag(rt.visuals, e.id, false)
			CustomerVisuals.leave(rt.visuals, e.id)
			changed = true
		elseif e.kind == "leave" and rt.visuals.cars[e.id] then
			task.delay(25, function()
				CustomerVisuals.remove(rt.visuals, e.id)
				CustomerVisuals.releaseCar(rt.visuals, e.id)
			end)
		elseif e.kind == "leave" then
			CustomerVisuals.remove(rt.visuals, e.id)
			local solo = rt.solo
			if solo and solo.since and e.id > solo.since then
				-- Fim da cena de compra única: a multidão de antes volta.
				local prev = solo.prev or {}
				rt.solo = nil
				rt.sim.crowdCap, rt.sim.crowdBoost = prev[1], prev[2]
				rt.visuals.walkSpeed, rt.visuals.pickPause, rt.visuals.solo = nil, nil, nil
				CustomerVisuals.setPoints(rt.visuals, computePoints(player, profile))
			end
		end
	end
	PaidParkingService.step(player, profile, rt.sim.customers, dt)
	-- Fila por caixa: quem mudou de lugar anda para o novo (teste de 30 min).
	relayQueue(rt)
	if changed then
		StateService.markDirty(player)
		refreshVisual(player)
	end
end

-- Entrega os lotes vencidos de um jogador. Devolve quantos chegaram.
function ShopService.deliver(player: Player): number
	local profile = DataService.getProfile(player)
	if not profile then
		return 0
	end
	local delivered = StockLogic.deliverDue(profile.shop, os.time(), Products)
	-- Pedido com vários produtos: um aviso só, com o número dele.
	local orders: { [number]: number } = {}
	for _, d in delivered do
		if d.o then
			orders[d.o] = (orders[d.o] or 0) + d.b
			continue
		end
		notify(player, "notify.supply.delivered", {
			boxes = d.b,
			name = productName(d.p),
			point = receivingPoints(player, profile)[1],
		})
	end
	for number, boxes in orders do
		notify(player, "notify.order.arrived", {
			n = OrderLogic.code(number),
			boxes = boxes,
			point = receivingPoints(player, profile)[1],
		})
	end
	if #delivered > 0 then
		StateService.markDirty(player)
		refreshVisual(player)
	end
	return #delivered
end

-- Ferramenta de teste: abastece a loja demo para jogar na hora. Usa o mesmo
-- caminho do jogo (aporte de teste no caixa da loja, pedidos validados,
-- entrega e reposição); só pula a espera dos 5 minutos.
-- Modo de teste: redesenha etiquetas/atributos dos expositores agora.
function ShopService.devRefresh(player: Player)
	refreshVisual(player)
	StateService.markDirty(player)
end

-- Modo de teste: há uma sessão de cinema em exibição?
function ShopService.cinemaShowing(player: Player): boolean
	local rt = runtimes[player]
	local c = rt and (rt :: any).cinema
	return c ~= nil and CinemaLogic.showing(c) ~= nil
end

-- Testes e modo de teste: tudo que está a caminho chega agora.
function ShopService.devRush(player: Player)
	local profile = DataService.getProfile(player)
	if profile then
		StockLogic.rushAll(profile.shop, os.time())
		ShopService.deliver(player)
	end
end

function ShopService.devStock(player: Player)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	EconomyService.transact(player, {
		to = ACCOUNT,
		amount = 5_000,
		reason = "devtools.stock",
		category = "admin",
	})
	for _, id in { "soda_can", "water_bottle", "juice_box", "pasta", "cookies", "rice_bag" } do
		order(player, id, 4)
	end
	-- Hortifrúti e congelados: a banca e os freezers também recebem no teste.
	for _, id in { "bananas", "frozen_pizza" } do
		order(player, id, 2)
	end
	StockLogic.rushAll(profile.shop, os.time())
	ShopService.deliver(player)
	-- Metade vai ao depósito e às prateleiras; o resto fica na doca para
	-- carregar na mão ou com o estoquista.
	local layout = layoutOf(profile)
	for _ = 1, 12 do
		StockLogic.stockerMove(profile.shop, layout, Products)
	end
	restockAll(player)
	MachineService.devFill(profile)
	BakeryService.devFill(profile)
	FuelService.devFill(profile)
	StateService.markDirty(player)
end

-- Painel Dev: enche os expositores e estações já colocados, sem montar nada.
function ShopService.devFillPlaced(player: Player): (number, number)
	local profile = DataService.getProfile(player)
	if not profile then
		return 0, 0
	end
	local shop, layout = profile.shop, layoutOf(profile)
	local pieces, units = DevFill.shelves(shop, layout, ShopLogic.levelOf(profile), Products, Store)
	for _, st in ShopLogic.stations(layout, Store) do
		local stock = {}
		for key in RecipeLogic.MENUS[st.menu].cost do
			stock[key] = (Store.STATION_CAP :: any)[key] or 0
		end
		shop.station = shop.station or {}
		shop.station[st.pid] = stock
		pieces += 1
	end
	MachineService.devFill(profile)
	BakeryService.devFill(profile)
	FuelService.devFill(profile)
	refreshVisual(player)
	StateService.markDirty(player)
	return pieces, units
end

-- Atualiza o visual do depósito e dos expositores (ex.: depois da picape descarregar).
function ShopService.refresh(player: Player)
	refreshVisual(player)
end

-- Área de recebimento da primeira doca (orientação de onde descarregar).
function ShopService.receivingPoint(player: Player): Vector3?
	local profile = DataService.getProfile(player)
	return if profile then receivingPoints(player, profile)[1] else nil
end

-- Testes de integração: pontos da área de recebimento.
function ShopService._receiving(player: Player): { Vector3 }
	local profile = DataService.getProfile(player)
	return if profile then receivingPoints(player, profile) else {}
end

-- Testes de integração: avança a simulação da loja sem esperar o relógio.
-- Para o teste de fumaça: a simulação de clientes do jogador.
function ShopService._sim(player: Player): any
	local rt = runtimeOf(player)
	return if rt then rt.sim else { customers = {} }
end

function ShopService._visuals(player: Player): any
	local rt = runtimeOf(player)
	return rt and rt.visuals
end

function ShopService._points(player: Player): any
	local rt = runtimeOf(player)
	local profile = DataService.getProfile(player)
	if rt and profile and not rt.solo then
		return computePoints(player, profile)
	end
	return rt and rt.visuals.points
end

function ShopService._simulate(player: Player, dt: number)
	simulate(player, dt)
end

-- Para o teste de fumaça: faxina de uma peça, como o dono faria.
function ShopService._cleanPlace(player: Player, pid: string)
	local rt, profile = runtimeOf(player), DataService.getProfile(player)
	if rt and profile then
		cleanSpot(rt, profile.shop, pid)
	end
end

-- Ferramenta de teste (DevToolsService): todos os pedidos chegam agora.
-- Modo de teste: quantos clientes ao mesmo tempo (12, 20, 30 ou 40) para
-- medir o fps no PC. Só vale no perfil de teste em memória; a loja de
-- verdade continua com Store.MAX_CUSTOMERS.
-- Lotação escolhida no Modo de teste (nil = a do jogo normal).
function ShopService.devCrowdChoice(player: Player): number?
	return crowdChoice[player]
end

function ShopService.devCrowd(player: Player, n: number)
	-- Teste de tela adf62c0: "simulados=12" fixo com 100 escolhidos. Montar o
	-- shopping recarrega o terreno, a loja ganha uma simulação nova e a
	-- escolha se perdia. Fica guardada e volta em cada simulação nova.
	crowdChoice[player] = if n == Store.MAX_CUSTOMERS then nil else n
	local rt = runtimeOf(player)
	if not rt then
		return
	end
	rt.solo = nil
	rt.visuals.walkSpeed, rt.visuals.pickPause, rt.visuals.solo = nil, nil, nil
	if n == Store.MAX_CUSTOMERS then
		rt.sim.crowdCap, rt.sim.crowdBoost = nil, nil
	else
		rt.sim.crowdCap = n
		-- População = chegadas × tempo na loja. Com ×3 a demo parava em ~100
		-- (e o 0bn em 156–168 bonecos); ×6 chega ao teto (docs/CROWD_SCALE_PLAN.md).
		rt.sim.crowdBoost = n / Store.MAX_CUSTOMERS * 6
	end
end

-- Modo de teste: cena de compra única. Os outros clientes vão embora, um
-- só entra procurando `productId`, anda devagar e pausa em cada etapa
-- (pega, cesta, fila, esteira, sacola). Só visual e só no perfil de teste.
-- Modo de teste: clientes novos só-dados (desenhados no aparelho) ou bonecos
-- do servidor. Os que já estão na loja terminam a visita como estão.
function ShopService.devCrowdOnDevice(player: Player, on: boolean)
	local rt = runtimeOf(player)
	if rt then
		rt.visuals.ghosts = on
	end
end

-- Trajeto de um carro de cliente até uma vaga livre, da rua à vaga e de volta.
function ShopService.carTrip(
	territory: any,
	layout: any,
	busy: { [string]: boolean },
	only: string?, -- só esta vaga ou baia (pid)
	shared: any? -- Parking.find: vários carros no mesmo passo
): {
	pid: string,
	route: { Vector3 },
	out: { points: { Vector3 }, reverse: number }?,
}?
	local spot = Parking.find(layout, Catalog, BuildLogic, Estate.gridCells(), busy, only, shared)
	if not spot then
		return nil
	end
	local street = RoadPoints.street(territory)
	local route = RoadPoints.of(territory, spot.route)
	table.insert(route, 1, street)
	local out = nil
	if spot.exit then
		local points = RoadPoints.of(territory, spot.exit)
		table.insert(points, street)
		out = { points = points, reverse = Parking.backing(spot.exit) }
	end
	return { pid = spot.pid, route = route, out = out }
end

-- Cena do Modo de teste: um carro de cliente sobe até uma vaga de cima, espera
-- e desce. Devolve o trajeto e se o carro foi desenhado. Toda saída escreve uma
-- linha "[Rampa] car" no log, com o resultado ou o motivo de não ter rodado.
function ShopService.devUpperCar(player: Player): ({ Vector3 }?, boolean)
	local function fail(why: string)
		print(`[Rampa] car: não rodou, {why}`)
	end
	local rt = runtimeOf(player)
	local profile = DataService.getProfile(player)
	local territory = territoryEntry(player)
	if not rt or not profile or not territory then
		fail("empresa ou terreno ainda não carregou")
		return nil, false
	end
	local layout = profile.estate.layout
	local busy = table.clone(rt.visuals.busy)
	local upper, taken = 0, 0
	for pid, e in layout do
		if (e.f or 0) == 0 then
			busy[pid] = true
		elseif SpotLogic.isSpot(e.i) then
			upper += 1
			if busy[pid] then
				taken += 1
			end
		end
	end
	local trip = ShopService.carTrip(territory, layout, busy)
	if not trip then
		fail(`nenhuma vaga de cima livre com rua ({upper} vagas, {taken} ocupadas)`)
		return nil, false
	end
	local low, high = math.huge, -math.huge
	for _, p in trip.route do
		low, high = math.min(low, p.Y), math.max(high, p.Y)
	end
	local height = high - low
	local drawn, why = CustomerVisuals.demoCar(
		rt.visuals,
		trip.pid,
		trip.route,
		trip.out,
		function(rise: number?, back: number?)
			if not rise or not back then
				print("[Rampa] car: interrompido, outra cena ou o fim da loja tirou o carro")
				return
			end
			local ok = math.abs(rise - height) < 1 and math.abs(back) < 1
			print(
				string.format(
					"[Rampa] car: %s subiu %.1f de %.1f, voltou a %.1f",
					if ok then "ok" else "FALHOU",
					rise,
					height,
					back
				)
			)
		end
	)
	if drawn then
		print(
			`[Rampa] car: saiu da rua para a vaga {trip.pid} ({taken} de {upper} ocupadas em cima)`
		)
	else
		fail(`carro não desenhado ({why})`)
	end
	return trip.route, drawn
end

function ShopService.devSolo(player: Player, productId: string, focusPid: string?)
	local rt = runtimeOf(player)
	if not rt then
		return
	end
	local focus: Vector3? = nil
	local profile = DataService.getProfile(player)
	local territory = territoryEntry(player)
	local entry = profile and focusPid and profile.estate.layout[focusPid]
	if entry and territory then
		local cf = BuildService.itemCFrame(territory, entry)
		focus = cf and cf.Position
	end
	for _, c in rt.sim.customers do
		local ev = ShopLogic.giveUp(rt.sim, c.id, Store)
		if not ev then
			c.wants = {}
		end
		CustomerVisuals.bag(rt.visuals, c.id, false)
		CustomerVisuals.leave(rt.visuals, c.id)
	end
	-- Teste de 30 min: a cena desligava a multidão para sempre (96 -> 2).
	-- Guarda a lotação e volta a ela quando o cliente da cena vai embora.
	local prev = if rt.solo and rt.solo.prev
		then rt.solo.prev
		else { rt.sim.crowdCap, rt.sim.crowdBoost }
	rt.solo = { want = productId, pace = 0.45, focus = focus, since = rt.sim.seq, prev = prev }
	rt.sim.crowdCap, rt.sim.crowdBoost = 1, 20
	rt.visuals.walkSpeed, rt.visuals.pickPause, rt.visuals.solo = 6, 2.5, true
	if profile then
		CustomerVisuals.setPoints(rt.visuals, computePoints(player, profile, focus))
	end
end

function ShopService.devRush(player: Player)
	local profile = DataService.getProfile(player)
	if profile then
		StockLogic.rushAll(profile.shop, os.time())
		ShopService.deliver(player)
	end
end

-- Medidor da multidão (pedido do Breno, 2026-12-29): quantos clientes a
-- simulação tem, quantos estão em atividade comercial (escolhendo, na fila,
-- pagando, provando) e quantos o servidor desenha como boneco com física.
local COMMERCIAL = { shopping = true, queue = true, paying = true, fitWait = true, fitting = true }
function ShopService.crowdStats(): (number, number, number)
	local sim, active, drawn = 0, 0, 0
	for _, rt in runtimes do
		for _, c in rt.sim.customers do
			sim += 1
			if COMMERCIAL[c.state] then
				active += 1
			end
		end
		for _, npc in (rt.visuals :: any).npcs or {} do
			if npc.humanoid then
				drawn += 1
			end
		end
	end
	return sim, active, drawn
end

function ShopService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if not profile then
			return
		end
		local shop = profile.shop
		local capacity, dock = StockLogic.capacity(layoutOf(profile), Products)
		local pendingBoxes = StockLogic.pending(shop)
		local now = os.time()
		local pending = {}
		for lot, d in shop.deliveries do
			table.insert(pending, {
				lot = lot,
				p = d.p,
				b = d.b,
				eta = math.max(0, d.due - now),
				u = d.u,
				o = d.o,
				s = d.s,
				d = d.d,
			})
		end
		table.sort(pending, function(a, b)
			return a.eta < b.eta
		end)
		local layout = layoutOf(profile)
		local ready, req = ShopLogic.requirements(shop, layout, Store)
		local rt = runtimes[player]
		local shelves = {}
		for _, d in ShopLogic.displays(layout, Store) do
			local s = shop.shelves[d.pid]
			table.insert(shelves, {
				pid = d.pid,
				i = ShopLogic.entryOf(layout, d.pid).i, -- item do catálogo
				kind = d.kind,
				capacity = d.units,
				p = if s and s.u > 0 then s.p else nil,
				u = if s then s.u else 0,
				assign = ShopLogic.assigned(shop, d.pid),
			})
		end
		-- Estações de receita com o cardápio (o que o jogador desligou).
		local stations = {}
		for _, st in ShopLogic.stations(layout, Store) do
			local off = {}
			for id in (shop.menuOff and shop.menuOff[st.pid]) or {} do
				table.insert(off, id)
			end
			table.sort(off)
			table.insert(stations, {
				pid = st.pid,
				menu = st.menu,
				off = off,
				stock = (shop.station and shop.station[st.pid]) or {},
			})
		end
		-- Preços só do que o negócio tem (com centenas de SKUs, mandar todos
		-- pesaria a sincronização): estoque, prateleiras e caixa aberta.
		local prices = {}
		local function price(id: any)
			local p = type(id) == "string" and Products.get(id)
			if p and not prices[id] then
				prices[id] =
					{ pct = ShopLogic.pricePct(shop, id), price = ShopLogic.unitPrice(shop, p) }
			end
		end
		for id in shop.stock do
			price(id)
		end
		for _, sh in shop.shelves or {} do
			price(sh.p)
		end
		for id in shop.prices or {} do
			price(id) -- ajuste antigo de preço: o cliente vê o preço tabelado
		end
		if type(shop.partial) == "table" then
			for id in shop.partial do
				price(id)
			end
		end
		state.store = {
			open = shop.open,
			level = shop.level,
			xp = shop.xp,
			xpNext = ShopLogic.xpForLevel(shop.level),
			prices = prices,
			ready = ready,
			req = req,
			rating = shop.rating.avg,
			ratings = shop.rating.n,
			stats = table.clone(shop.stats),
			customers = if rt then #rt.sim.customers else 0,
			queue = if rt then #rt.sim.queue else 0,
			arrivals = ShopLogic.arrivalsPerMinute(shop, Store)
				* demandBoost(profile, layout, os.time()),
			checkouts = ShopLogic.checkouts(layout, Store),
			upkeep = ShopLogic.openCostPerMinute(layout, Store),
			salary = salaryPerMinute(shop),
			staff = table.clone(shop.staff),
			stations = stations,
			crew = shop.crew,
			uniforms = (function()
				local out = {}
				for role in Store.STAFF do
					out[role] = UniformLogic.get(shop.uniforms, role)
				end
				return out
			end)(),
			candidates = (function()
				local out = {}
				for role, spec in Store.STAFF do
					out[role] = StaffLogic.candidates(
						role,
						spec.salary,
						shop.staffSeq or 0,
						StaffLogic.names(shop.crew)
					)
				end
				return out
			end)(),
			unpaid = rt ~= nil and rt.unpaid,
			shelves = shelves,
		}
		state.shop = {
			stock = table.clone(shop.stock),
			dock = table.clone(shop.dock),
			partial = table.clone(shop.partial or {}),
			hand = if shop.hand then table.clone(shop.hand) else nil,
			stored = StockLogic.stored(shop),
			pendingBoxes = pendingBoxes + StockLogic.cargoCount(shop),
			-- Espaço livre de verdade: já desconta tudo que foi pago.
			free = math.max(0, capacity - StockLogic.reserved(shop) - pendingBoxes),
			dockOpen = table.clone(shop.dockOpen or {}),
			orders = shop.orders,
			deliverySeconds = StockLogic.deliverySeconds(layout, Products),
			capacity = capacity,
			hasDock = dock,
			pending = pending,
			pickup = if shop.pickup
				then {
					p = shop.pickup.p,
					n = shop.pickup.n,
					got = shop.pickup.got,
					state = StockLogic.pickupState(shop),
				}
				else nil,
			level = ShopLogic.levelOf(profile),
			contracts = table.clone(shop.contracts or {}),
			drivers = table.clone(shop.drivers or {}),
			campaigns = table.clone(shop.campaigns or {}),
			boost = demandBoost(profile, layout, os.time()),
		}
	end)
end

function ShopService.start()
	SecurityService.listen("StartCampaign", {
		capacity = 2,
		perSecond = 0.5,
		validate = function(id: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(id, 16)
				and CampaignLogic.get(id) ~= nil
		end,
	}, startCampaign)
	SecurityService.listen("SetContract", {
		capacity = 4,
		perSecond = 1,
		validate = function(productId: any, boxes: any, every: any, term: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(productId, 32)
				and Validate.integer(boxes, 0, Products.MAX_ORDER_BOXES)
				and Validate.integer(every, 60, 7200)
				and (term == nil or Validate.integer(term, 0, 100))
		end,
	}, setContract)
	SecurityService.listen("SetDriver", {
		capacity = 4,
		perSecond = 1,
		validate = function(productId: any, on: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(productId, 32)
				and Validate.boolean(on)
		end,
	}, setDriver)
	SecurityService.listen("SupplyBuy", {
		capacity = 6,
		perSecond = 2,
		validate = function(productId: any, boxes: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(productId, 32)
				and Validate.integer(boxes, 1, Products.MAX_ORDER_BOXES)
		end,
	}, order)

	SecurityService.listen("SetPrice", {
		capacity = 12,
		perSecond = 6,
		validate = function(productId: any, pct: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(productId, 32)
				and ShopLogic.validPrice(pct, Store)
		end,
	}, setPrice)

	SecurityService.listen("TakeBox", {
		capacity = 6,
		perSecond = 3,
		validate = function(source: any, productId: any, pid: any, ...)
			return select("#", ...) == 0
				and (source == "dock" or source == "storage")
				and Validate.identifier(productId, 32)
				and (pid == nil or Validate.identifier(pid, 32))
		end,
	}, takeBox)
	SecurityService.listen("StoreBox", {
		capacity = 6,
		perSecond = 3,
		validate = function(pid: any, ...)
			return select("#", ...) == 0 and Validate.identifier(pid, 32)
		end,
	}, storeBox)
	SecurityService.listen("FillShelf", {
		capacity = 6,
		perSecond = 3,
		validate = function(pid: any, ...)
			return select("#", ...) == 0 and Validate.identifier(pid, 32)
		end,
	}, fillShelf)
	SecurityService.listen("SetMenuItem", {
		capacity = 8,
		perSecond = 4,
		validate = function(pid: any, id: any, on: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(pid, 32)
				and Validate.identifier(id, 24)
				and type(on) == "boolean"
		end,
	}, setMenuItem)
	SecurityService.listen("BakeryAction", {
		capacity = 8,
		perSecond = 4,
		validate = function(pid: any, action: any, id: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(pid, 32)
				and type(action) == "string"
				and BakeryService.ACTIONS[action] == true
				and Validate.identifier(id, 40)
		end,
	}, bakeryAction)
	SecurityService.listen("SetDisplayProduct", {
		capacity = 6,
		perSecond = 3,
		validate = function(pid: any, productId: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(pid, 32)
				and type(productId) == "string"
				and (productId == "" or Validate.identifier(productId, 40))
		end,
	}, setDisplayProduct)
	SecurityService.listen("DropBox", {
		capacity = 3,
		perSecond = 1,
		validate = function(...)
			return select("#", ...) == 0
		end,
	}, dropBox)
	SecurityService.listen("HireStaff", {
		capacity = 6,
		perSecond = 2,
		validate = function(role: any, delta: any, index: any, ...)
			return select("#", ...) == 0
				and type(role) == "string"
				and Store.STAFF[role] ~= nil
				and (delta == 1 or delta == -1)
				and (index == nil or Validate.integer(index, 1, if delta == 1 then 3 else 8))
		end,
	}, hire)

	SecurityService.listen("SetUniform", {
		capacity = 6,
		perSecond = 3,
		validate = function(role: any, piece: any, color: any, cap: any, ...)
			return select("#", ...) == 0
				and type(role) == "string"
				and Store.STAFF[role] ~= nil
				and UniformLogic.validate(role, piece, color, cap)
		end,
	}, setUniform)

	SecurityService.listen("ShopOpen", {
		capacity = 4,
		perSecond = 1,
		validate = function(open: any, ...)
			return select("#", ...) == 0 and Validate.boolean(open)
		end,
	}, setOpen)

	EstateService.onReleased(function(player: Player)
		dropRuntime(player)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		crowdChoice[player] = nil
		dropRuntime(player)
	end)

	-- Ao entrar, entregas que venceram enquanto o jogador estava fora chegam.
	EstateService.onMaterialized(function(player: Player)
		ShopService.deliver(player)
		refreshVisual(player)
		refreshCarry(player)
		pcall(function()
			player.CharacterAdded:Connect(function()
				task.wait(0.5)
				refreshCarry(player)
			end)
		end)
	end)

	-- Laço da loja. O tempo de simulação é o tempo REAL decorrido (o Studio e
	-- servidores lentos podem demorar mais de 1 s por volta); assim custos por
	-- minuto e chegada de clientes não ficam para trás.
	task.spawn(function()
		local sinceVisual = 0
		local last = os.clock()
		local slowWarned = false
		local perfAcc, perfSpent, perfLoops = 0, 0, 0
		while true do
			task.wait(1)
			local now = os.clock()
			local dt = math.clamp(now - last, 0, 5)
			last = now
			sinceVisual += dt
			local visual = sinceVisual >= VISUAL_INTERVAL
			if visual then
				sinceVisual = 0
			end
			for _, player in Players:GetPlayers() do
				local ok, err = pcall(function()
					ShopService.deliver(player)
					simulate(player, dt)
					if visual then
						refreshVisual(player)
						local rt = runtimes[player]
						local profile = DataService.getProfile(player)
						if rt and profile then
							CustomerVisuals.setPoints(
								rt.visuals,
								computePoints(player, profile, rt.solo and rt.solo.focus)
							)
							-- Clientes por vaga operante (3 / +5 por vaga / 200), atrás
							-- da chave Store.SPOT_CAPACITY até a medição fechar.
							if Store.SPOT_CAPACITY then
								local plan = profile.estate.layout
								local survey =
									Parking.survey(plan, Catalog, BuildLogic, Estate.gridCells())
								local operating = 0
								for pid, st in survey do
									if st.ok and SpotLogic.isSpot(plan[pid].i) then
										operating += 1
									end
								end
								rt.sim.spotCap = SpotLogic.capacity(operating)
							else
								rt.sim.spotCap = nil
							end
						end
					end
				end)
				if not ok then
					warn(`[ShopService] loja de {player.UserId}: {err}`)
				end
			end
			local spent = os.clock() - now
			-- Medidor ("custo:"): a cada 10 s, tempo médio da volta da loja,
			-- rotas calculadas, reaproveitadas, esperas e bonecos criados, e
			-- quantos modelos de cliente/funcionário existem no servidor.
			perfSpent += spent
			perfLoops += 1
			perfAcc += dt
			if perfAcc >= 10 and DataService.environment ~= "production" then
				local c = CustomerVisuals.perfTake()
				local models, openShops = 0, 0
				local emptyShelves, shelves, emptyDepot = 0, 0, 0
				for who in runtimes do
					local pr = DataService.getProfile(who)
					if pr and pr.shop and pr.shop.open then
						openShops += 1
					end
					for _, sh in pr and pr.shop and pr.shop.shelves or {} do
						shelves += 1
						if sh.u <= 0 then
							emptyShelves += 1
						end
					end
					for _, boxes in pr and pr.shop and pr.shop.stock or {} do
						if boxes <= 0 then
							emptyDepot += 1
						end
					end
				end
				for _, rt in runtimes do
					local folder = rt.visuals and (rt.visuals :: any).folder
					if folder then
						models += #folder:GetChildren()
					end
				end
				pcall(function()
					ReplicatedStorage:SetAttribute(
						"EmpirePerf",
						string.format(
							"servidor=%dmin lojas_abertas=%d vazias=%d/%d deposito_zero=%d repor/10s=%d desistiu=%d estocar=%d/%d volta=%dms rotas/10s=%d reaproveitadas=%d esperas=%d bonecos_novos=%d modelos=%d",
							math.floor((os.time() - SERVER_START) / 60),
							openShops,
							emptyShelves,
							shelves,
							emptyDepot,
							staffDone.restocker or 0,
							staffFailed.restocker or 0,
							staffDone.stocker or 0,
							staffFailed.stocker or 0,
							math.floor(perfSpent / math.max(1, perfLoops) * 1000),
							c.paths,
							c.hits,
							c.waits,
							c.spawns,
							models
						)
					)
				end)
				perfAcc, perfSpent, perfLoops = 0, 0, 0
				table.clear(staffDone)
				table.clear(staffFailed)
			end
			if spent > 0.5 and not slowWarned then
				slowWarned = true
				warn(`[ShopService] volta da loja demorou {math.floor(spent * 1000)} ms`)
			end
		end
	end)
end

return ShopService
