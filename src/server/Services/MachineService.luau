--!strict
--[[
	MachineService: liga as máquinas que vendem sozinhas ao mundo. A regra
	está em Logic/MachineLogic e os números em Config/Machines.

	- O ShopService chama tick() no passo da loja e pergunta o que repor; as
	  máquinas vendem com a loja aberta ou fechada, sem caixa.
	- O cliente só compra quando o boneco chega à frente da máquina. O dinheiro
	  entra pelo EconomyService no instante em que o produto sai.
	- MachineAction(pid, ação, n?, produto?): ligar ou desligar, pedir
	  reposição, melhorar, fixar produto e escolher o repositor.
	- Atributos no modelo (o MachineController desenha): VendState, VendFill
	  ("12/12;3/12"), VendLevel, e VendSlot + VendAt + VendDur a cada venda.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Machines = require(ReplicatedStorage.Shared.Config.Machines)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local MachineLogic = require(ReplicatedStorage.Shared.Logic.MachineLogic)
local NavLogic = require(ReplicatedStorage.Shared.Logic.NavLogic)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.ShopLogic)
local SupplyBook = require(ReplicatedStorage.Shared.Logic.SupplyBook)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local ProfileSchema = require(script.Parent.Parent.Core.ProfileSchema)
local CustomerVisuals = require(script.Parent.Parent.World.CustomerVisuals)
local AccessService = require(script.Parent.AccessService)
local BuildService = require(script.Parent.BuildService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)

local MachineService = {}

local ACCOUNT = "personal"
local REACH = 6 -- studs do boneco até a frente da máquina para comprar
local WALK_LIMIT = 60 -- segundos até desistir de chegar
local ACTIONS =
	table.freeze({ toggle = true, restock = true, upgrade = true, product = true, staff = true })

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

local function layoutOf(profile: any): { [string]: any }
	return BuildService.workingLayout(profile)
end

local function today(): number
	return os.time() // 86400
end

function MachineService.isMachine(entry: any): boolean
	return type(entry) == "table" and Machines.LIST[entry.i] ~= nil
end

-- "p12-s2" é um espaço de máquina?
function MachineService.isSlot(layout: { [string]: any }, key: string): boolean
	local pid, k = MachineLogic.split(key)
	return k ~= nil and MachineService.isMachine(layout[pid])
end

-- Ponto em frente à máquina (aceita o pid ou a chave do espaço); gap = studs
-- até a face, negativo para dentro dela.
function MachineService.front(player: Player, profile: any, key: string, gap: number?): Vector3?
	local entry = layoutOf(profile)[(MachineLogic.split(key))]
	local territory = EstateService.territoryOf(player)
	local item = entry and Catalog.get(entry.i)
	local cf = territory and item and BuildService.itemCFrame(territory, entry)
	local spec = item and Machines.LIST[item.id]
	if cf and spec and spec.play and spec.play.back then
		cf *= CFrame.Angles(0, math.pi, 0)
	end
	return if cf and item
		then (cf * CFrame.new(0, 0, item.d * Estate.CELL / 2 + (gap or 1.5))).Position
		else nil
end

-- Reposição para o repositor i de n. shelfFill = quão vazio está o expositor
-- que ele atenderia; a máquina só passa na frente se estiver mais vazia ou se
-- o dono pediu.
function MachineService.restockPlan(
	profile: any,
	busy: { [string]: boolean },
	worker: number,
	workers: number,
	shelfFill: number
): (string?, string?)
	local key, id, fill, asked = MachineLogic.restockPlan(
		profile.shop,
		layoutOf(profile),
		Products,
		Machines,
		busy,
		worker,
		workers,
		AccessService.inoperative(profile)
	)
	if key and (asked or fill < shelfFill) then
		return key, id
	end
	return nil, nil
end

function MachineService.restockApply(
	shop: any,
	layout: { [string]: any },
	key: string,
	productId: string
): boolean
	return MachineLogic.restockApply(shop, layout, Products, Machines, key, productId)
end

-- Abastece com a caixa da mão (o ShopService já conferiu a distância).
function MachineService.fill(player: Player, profile: any, pid: string): boolean
	local hand = profile.shop.hand
	local name = if hand then `@product.{hand.p}` else ""
	local ok, err, units =
		MachineLogic.fillFromHand(profile.shop, layoutOf(profile), pid, Products, Machines)
	if not ok then
		notify(
			player,
			if err == "no_stock" then "notify.carry.empty_hands" else `notify.machine.{err}`,
			{ name = name }
		)
		return false
	end
	notify(player, "notify.shop.stocked", { units = units, name = name })
	StateService.markDirty(player)
	return true
end

-- ----------------------------------------------------------------- mundo

local function modelOf(player: Player, pid: string): Model?
	local _, estate = EstateService.territoryOf(player)
	local items = estate and estate:FindFirstChild("Items")
	return if items then BuildService.modelOf(items, pid) else nil
end

local function put(model: Model, name: string, value: any)
	if model:GetAttribute(name) ~= value then
		model:SetAttribute(name, value)
	end
end

local function serverNow(): number
	local ok, now = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return if ok then now else os.clock()
end

local function syncModels(
	player: Player,
	profile: any,
	layout: { [string]: any },
	off: { [string]: boolean }
)
	for pid, m in profile.shop.machines.list do
		local model, spec = modelOf(player, pid), MachineLogic.specOf(layout, pid, Machines)
		if model and spec then
			local cap = MachineLogic.capacity(spec, m.l, Machines)
			local fill = {}
			for _, slot in m.s do
				table.insert(fill, `{slot.u}/{cap}`)
			end
			put(model, "VendState", MachineLogic.status(m, off[pid], spec))
			put(model, "VendFill", table.concat(fill, ";"))
			put(model, "VendLevel", m.l)
			if not model:HasTag(Machines.TAG) then
				model:AddTag(Machines.TAG)
			end
		end
	end
end

-- O boneco chegou, parou no caminho ou passou do tempo?
local function checkWalkers(player: Player, profile: any, rt: any)
	for _, v in rt.machines.visitors do
		if v.state == "walk" then
			local key = `vend_{v.id}`
			if not CustomerVisuals.has(rt.visuals, key) then
				-- Sem boneco no mundo (servidor de teste): atende direto.
				MachineLogic.arrived(rt.machines, v.id, true)
			else
				local since = os.clock() - (rt.machineSince[v.id] or 0)
				local verdict = NavLogic.holdVerdict(
					CustomerVisuals.isWalking(rt.visuals, key),
					CustomerVisuals.stalledFor(rt.visuals, key),
					since,
					{ stall = NavLogic.HOLD.stall, cap = WALK_LIMIT }
				)
				if verdict ~= "wait" and since > 1 then
					local at = CustomerVisuals.positionOf(rt.visuals, key)
					local goal = MachineService.front(player, profile, v.pid)
					local d = if at and goal then at - goal else nil
					MachineLogic.arrived(
						rt.machines,
						v.id,
						d ~= nil
							and Vector3.new(d.X, 0, d.Z).Magnitude <= REACH
							and math.abs(d.Y) <= 8
					)
				end
			end
		end
	end
end

local function sendHome(rt: any, key: string)
	local points = rt.visuals.points
	if not points or not CustomerVisuals.has(rt.visuals, key) then
		CustomerVisuals.remove(rt.visuals, key)
		return
	end
	CustomerVisuals.walkTo(rt.visuals, key, { points.outside, points.street }, function()
		CustomerVisuals.remove(rt.visuals, key)
	end)
	-- Travou na volta: some depois de um tempo.
	task.delay(60, function()
		if CustomerVisuals.has(rt.visuals, key) then
			CustomerVisuals.remove(rt.visuals, key)
		end
	end)
end

local function sell(player: Player, profile: any, e: MachineLogic.Event)
	local business = if e.p then Products.businessOf(e.p) else Machines.PLAY_BUSINESS
	if not profile.businesses[business] then
		profile.businesses[business] = ProfileSchema.defaultBusiness()
	end
	if e.p then
		-- Lucro sobre o vendido: custo de tabela do que a máquina vendeu.
		local b = profile.businesses[business] :: any
		b.cogs = (b.cogs or 0) + (e.u or 1) * ShopLogic.unitCost(e.p, Products)
	end
	local shop = profile.shop
	EconomyService.transact(player, {
		-- Número da própria venda: duas no mesmo passo repetiam o contador, e a
		-- segunda era recusada como "duplicate" (o dono não recebia).
		id = `vend_{player.UserId}_{e.n}`,
		to = ACCOUNT,
		business = business,
		amount = e.amount :: number,
		reason = "machine.sale",
		category = "revenue",
	})
	-- Vendas recentes no fornecedor.
	if e.p then
		-- Uso pago (entretenimento) não tem produto.
		SupplyBook.noteSold(SupplyBook.of(profile), { [e.p] = e.u or 1 }, os.time())
	end
	local ups = ShopLogic.addXp(shop, (e.u or 0) * Store.XP_PER_UNIT, Store)
	if ups > 0 then
		notify(player, "notify.shop.levelUp", { level = shop.level })
	end
	local front = MachineService.front(player, profile, e.pid)
	notify(player, "fx.sale", { amount = e.amount, point = front })
end

-- Poltrona: a pessoa senta nela enquanto dura a ficha.
local function seat(player: Player, profile: any, rt: any, key: string, pid: string)
	local entry = layoutOf(profile)[pid]
	local play = entry and Machines.LIST[entry.i].play
	local territory = EstateService.territoryOf(player)
	local cf = play and play.seat and territory and BuildService.itemCFrame(territory, entry)
	if cf then
		CustomerVisuals.sitOn(
			rt.visuals,
			key,
			cf * CFrame.new(play.seat[1], 0, play.seat[2]) * CFrame.Angles(0, math.pi, 0)
		)
	end
end

-- rt: o que o ShopService guarda por loja (bonecos, sorteio, divulgação).
function MachineService.tick(player: Player, profile: any, rt: any, dt: number)
	local shop, layout = profile.shop, layoutOf(profile)
	for _, gone in MachineLogic.reconcile(shop, layout, Products, Machines) do
		if gone.refund > 0 then
			EconomyService.transact(player, {
				id = `vendback_{player.UserId}_{gone.pid}_{gone.n}`,
				to = ACCOUNT,
				amount = gone.refund,
				reason = "machine.refund",
				category = "refund",
			})
		end
		StateService.markDirty(player)
	end
	if not shop.machines then
		return
	end
	rt.machines = rt.machines or MachineLogic.newSim()
	rt.machineSince = rt.machineSince or {}
	local off = AccessService.inoperative(profile)
	checkWalkers(player, profile, rt)
	local events = MachineLogic.step(
		rt.machines,
		shop,
		layout,
		dt,
		rt.rng,
		Products,
		Machines,
		today(),
		rt.sim.boost,
		off
	)
	for _, e in events do
		local key = `vend_{e.id}`
		local points = rt.visuals.points
		if e.kind == "arrive" then
			local front = MachineService.front(player, profile, e.pid)
			rt.machineSince[e.id] = os.clock()
			if points and front then
				CustomerVisuals.spawnWorker(rt.visuals, key, "visitor", "", points.street)
				-- Cada um para um pouco ao lado: a espera não empilha bonecos.
				local side = Vector3.new((e.id % 3 - 1) * 0.8, 0, 0)
				CustomerVisuals.walkTo(rt.visuals, key, { points.outside, front + side })
			end
		elseif e.kind == "look" then
			-- Vira para a máquina.
			local middle = MachineService.front(player, profile, e.pid, -2)
			CustomerVisuals.pose(rt.visuals, key, nil, middle)
		elseif e.kind == "pay" then
			-- Aperta o botão do produto e aproxima o cartão.
			CustomerVisuals.gesture(rt.visuals, key, "pick")
		elseif e.kind == "serve" then
			local model = modelOf(player, e.pid)
			local m = MachineLogic.find(shop, e.pid)
			local spec = MachineLogic.specOf(layout, e.pid, Machines)
			if model and m and spec then
				-- Espaço de onde o produto sai (o primeiro com ele).
				for k, slot in m.s do
					if slot.p == e.p and slot.u > 0 then
						put(model, "VendSlot", k)
						break
					end
				end
				put(model, "VendDur", MachineLogic.seconds(spec, m.l, Machines))
				-- Por último: é a mudança que o cliente escuta.
				put(model, "VendAt", serverNow())
			end
		elseif e.kind == "sale" then
			sell(player, profile, e)
			CustomerVisuals.gesture(rt.visuals, key, "pick")
			if e.p then
				CustomerVisuals.basket(rt.visuals, key, `{e.p}:{e.u}`)
				CustomerVisuals.bag(rt.visuals, key, true)
			else
				seat(player, profile, rt, key, e.pid)
			end
		elseif e.kind == "leave" then
			rt.machineSince[e.id] = nil
			CustomerVisuals.stand(rt.visuals, key)
			if e.cause == "slowQueue" then
				CustomerVisuals.say(rt.visuals, key, "exit.slowQueue")
			elseif e.cause == "missing" then
				CustomerVisuals.say(rt.visuals, key, "exit.machineEmpty")
			elseif e.cause == "blocked" then
				CustomerVisuals.say(rt.visuals, key, "exit.machineBlocked")
			end
			sendHome(rt, key)
		end
	end
	syncModels(player, profile, layout, off)
end

-- ----------------------------------------------------------------- painel

local function act(player: Player, pid: string, action: string, n: number?, productId: string?)
	local profile = DataService.getProfile(player)
	local m = profile and MachineLogic.find(profile.shop, pid)
	if not profile or not m then
		return
	end
	local shop, layout = profile.shop, layoutOf(profile)
	local item = layout[pid] and Catalog.get(layout[pid].i)
	if not item then
		return
	end
	local name = `@item.{item.id}`
	if action == "toggle" then
		m.off = if m.off then nil else true
		notify(player, if m.off then "notify.machine.off" else "notify.machine.on", { name = name })
	elseif action == "restock" then
		if m.ask then
			m.ask = nil
			notify(player, "notify.machine.askOff", { name = name })
		elseif (shop.staff.restocker or 0) <= 0 then
			notify(player, "notify.machine.noStaff")
		elseif MachineLogic.ask(shop, layout, pid, Products, Machines) then
			notify(player, "notify.machine.asked", { name = name })
		else
			notify(player, "notify.machine.nothing", { name = name })
		end
	elseif action == "product" and n then
		local ok, err = MachineLogic.setProduct(shop, layout, pid, n, productId, Products, Machines)
		if not ok then
			notify(player, `notify.machine.{err}`, { name = `@product.{productId}` })
			return
		end
	elseif action == "staff" then
		m.by = if n and n > 0 and n <= Store.STAFF.restocker.max then n else nil
	elseif action == "upgrade" then
		local cost = MachineLogic.upgradeCost(m, item.price, Machines)
		if not cost then
			return
		end
		-- Número novo a cada tentativa: a máquina retirada e devolvida com
		-- "desfazer" volta ao nível 1 e precisa poder melhorar de novo.
		shop.machines.seq += 1
		local paid = EconomyService.transact(player, {
			id = `vendup_{player.UserId}_{pid}_{shop.machines.seq}`,
			from = ACCOUNT,
			amount = cost,
			reason = "machine.upgrade",
			category = "spend",
		})
		if not paid then
			notify(player, "notify.noFunds")
			return
		end
		MachineLogic.upgrade(m, cost)
		notify(player, "notify.machine.upgraded", { name = name, level = m.l })
	end
	StateService.markDirty(player)
end

-- Ferramenta de teste: metade da capacidade de cada espaço, com o primeiro
-- produto compatível que ainda não está na máquina.
function MachineService.devFill(profile: any)
	local layout = layoutOf(profile)
	MachineLogic.reconcile(profile.shop, layout, Products, Machines)
	for pid, m in if profile.shop.machines then profile.shop.machines.list else {} do
		local cap = MachineLogic.capacity(MachineLogic.specOf(layout, pid, Machines), m.l, Machines)
		local inside, seen = {}, {}
		for _, slot in m.s do
			if slot.u > 0 then
				inside[slot.p] = true
			end
		end
		for _, slot in m.s do
			if slot.u <= 0 then
				for _, p in Products.LIST :: any do
					local group = p.family or p.id
					if
						not inside[p.id]
						and not seen[group]
						and (slot.f == nil or slot.f == p.id)
						and Machines.accepts(layout[pid].i, p)
					then
						inside[p.id], seen[group] = true, true
						slot.p, slot.u = p.id, cap // 2
						break
					end
				end
			end
		end
	end
end

local function sum(days: { MachineLogic.Day }, from: number): { n: number, r: number, c: number }
	local out = { n = 0, r = 0, c = 0 }
	for _, d in days do
		if d.d >= from then
			out.n += d.n
			out.r += d.r
			out.c += d.c
		end
	end
	return out
end

function MachineService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		local saved = profile and profile.shop.machines
		if not profile or not saved then
			return
		end
		local layout = layoutOf(profile)
		local off = AccessService.inoperative(profile)
		local rates = MachineLogic.demand(profile.shop, layout, Machines, nil, off)
		local pids = {}
		for pid in saved.list do
			if MachineLogic.specOf(layout, pid, Machines) then
				table.insert(pids, pid)
			end
		end
		-- Ordem de compra (p2 antes de p10): o nº de cada uma não muda.
		table.sort(pids, function(a, b)
			if #a ~= #b then
				return #a < #b
			end
			return a < b
		end)
		local count: { [string]: number } = {}
		local out = {}
		for _, pid in pids do
			local m = saved.list[pid]
			local itemId = layout[pid].i
			local spec = Machines.LIST[itemId]
			local item = Catalog.get(itemId) :: any
			count[itemId] = (count[itemId] or 0) + 1
			local slots = {}
			for k, slot in m.s do
				slots[k] = { p = if slot.u > 0 then slot.p else nil, u = slot.u, f = slot.f }
			end
			table.insert(out, {
				pid = pid,
				item = itemId,
				num = count[itemId],
				status = MachineLogic.status(m, off[pid], spec),
				level = m.l,
				cap = MachineLogic.capacity(spec, m.l, Machines),
				seconds = MachineLogic.seconds(spec, m.l, Machines),
				rate = rates[pid] or 0,
				slots = slots,
				price = if spec.play then spec.play.price else nil,
				by = m.by,
				ask = m.ask == true,
				upgrade = MachineLogic.upgradeCost(m, item.price, Machines),
				today = sum(m.h, today()),
				week = sum(m.h, today() - 6),
				total = { n = m.n, r = m.r, c = m.c },
				days = table.clone(m.h),
			})
		end
		state.machines = out
	end)
end

function MachineService.start()
	SecurityService.listen("MachineAction", {
		capacity = 8,
		perSecond = 4,
		validate = function(pid: any, action: any, n: any, productId: any, ...)
			return select("#", ...) == 0
				and Validate.identifier(pid, 32)
				and type(action) == "string"
				and ACTIONS[action] == true
				and (n == nil or Validate.integer(n, 0, 16))
				and (productId == nil or Validate.identifier(productId, 40))
				and (action ~= "product" or n ~= nil)
		end,
	}, act)
end

return MachineService
