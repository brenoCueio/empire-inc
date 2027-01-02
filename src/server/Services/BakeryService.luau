--!strict
--[[
	BakeryService: liga os fornos da padaria ao mundo. A regra está em
	Logic/BakeryLogic e os números em Config/Bakery.

	- O ShopService chama tick() no passo da loja, pergunta o que o repositor e o
	  padeiro devem fazer e aplica quando o boneco chega.
	- O tempo da fornada só corre com o dono no servidor, como o resto da loja.
	- Nenhum dinheiro passa por aqui: o ingrediente já foi pago na compra e o pão
	  é vendido na vitrine, no caixa.
	- Atributo no modelo: OvenState = "idle", "bake:<receita>" ou
	  "ready:<receita>" (o OvenController desenha).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Bakery = require(ReplicatedStorage.Shared.Config.Bakery)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local BakeryLogic = require(ReplicatedStorage.Shared.Logic.BakeryLogic)
local AccessService = require(script.Parent.AccessService)
local BuildService = require(script.Parent.BuildService)
local DataService = require(script.Parent.DataService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local StateService = require(script.Parent.StateService)

local BakeryService = {}

BakeryService.ACTIONS = table.freeze({ start = true, take = true, on = true, off = true })

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

local function layoutOf(profile: any): { [string]: any }
	return BuildService.workingLayout(profile)
end

local function serverNow(): number
	local ok, now = pcall(function()
		return workspace:GetServerTimeNow()
	end)
	return if ok then now else os.clock()
end

local function modelOf(player: Player, pid: string): Model?
	local _, estate = EstateService.territoryOf(player)
	local items = estate and estate:FindFirstChild("Items")
	return if items then BuildService.modelOf(items, pid) else nil
end

local function syncModels(player: Player, shop: any, layout: { [string]: any })
	for _, pid in BakeryLogic.ovens(layout, Bakery) do
		local model = modelOf(player, pid)
		local state = "idle"
		for _, job in BakeryLogic.get(shop, pid).j do
			if job.t <= 0 then
				state = `ready:{job.r}`
				break
			elseif state == "idle" then
				state = `bake:{job.r}`
			end
		end
		if model and model:GetAttribute("OvenState") ~= state then
			model:SetAttribute("OvenState", state)
		end
	end
end

-- Este item, com este produto, é assunto do forno?
function BakeryService.takesProduct(entry: any, productId: string): boolean
	local spec = type(entry) == "table" and Bakery.OVENS[entry.i]
	local product = Products.get(productId)
	return spec ~= nil
		and spec ~= false
		and product ~= nil
		and product.ingredient ~= nil
		and BakeryLogic.uses(spec, product.ingredient.key, Bakery)
end

-- O que está na mão vai para o forno? O forno a lenha só recebe ingrediente;
-- no industrial, o que não é ingrediente segue como kit de pratos.
function BakeryService.takesHand(profile: any, entry: any): boolean
	if type(entry) ~= "table" or not Bakery.OVENS[entry.i] then
		return false
	end
	local hand = profile.shop.hand
	return Store.DISPLAYS[entry.i] == nil
		or (hand ~= nil and BakeryService.takesProduct(entry, hand.p))
end

-- Abastece com a caixa da mão (o ShopService já conferiu a distância).
function BakeryService.fill(player: Player, profile: any, pid: string): boolean
	local hand = profile.shop.hand
	if not hand then
		notify(player, "notify.carry.empty_hands")
		return false
	end
	local name = `@product.{hand.p}`
	local ok, err, units =
		BakeryLogic.fillFromHand(profile.shop, layoutOf(profile), pid, Products, Bakery)
	if not ok then
		notify(player, `notify.bakery.{err}`, { name = name })
		return false
	end
	notify(player, "notify.shop.stocked", { units = units, name = name })
	StateService.markDirty(player)
	return true
end

-- Ação do painel. Devolve se deu certo.
function BakeryService.act(
	player: Player,
	profile: any,
	pid: string,
	action: string,
	id: string
): boolean
	local shop, layout = profile.shop, layoutOf(profile)
	local name = `@product.{id}`
	local ok: boolean, err: string? = false, nil
	if action == "start" then
		ok, err = BakeryLogic.start(shop, layout, pid, id, Bakery)
	elseif action == "take" then
		ok, err = BakeryLogic.take(shop, layout, pid, id, Products, Bakery)
	else
		ok, err = BakeryLogic.setRecipe(shop, layout, pid, id, action == "on", Bakery)
	end
	if not ok then
		notify(player, `notify.bakery.{err}`, { name = name })
		return false
	end
	if action == "start" or action == "take" then
		notify(player, `notify.bakery.{action}`, { name = name })
		syncModels(player, shop, layout)
	end
	StateService.markDirty(player)
	return true
end

-- Ingrediente para o repositor, se o forno está mais vazio que o expositor.
function BakeryService.restockPlan(
	profile: any,
	busy: { [string]: boolean },
	shelfFill: number
): (string?, string?)
	local pid, id, fill = BakeryLogic.restockPlan(
		profile.shop,
		layoutOf(profile),
		Products,
		Bakery,
		busy,
		AccessService.inoperative(profile)
	)
	if pid and fill < shelfFill then
		return pid, id
	end
	return nil, nil
end

function BakeryService.restockApply(
	shop: any,
	layout: { [string]: any },
	pid: string,
	productId: string
): boolean
	return BakeryLogic.restockApply(shop, layout, Products, Bakery, pid, productId)
end

function BakeryService.bakerPlan(profile: any, busy: { [string]: boolean }): any?
	return BakeryLogic.bakerPlan(
		profile.shop,
		layoutOf(profile),
		Products,
		Store,
		Bakery,
		busy,
		AccessService.inoperative(profile)
	)
end

function BakeryService.bakerApply(player: Player, profile: any, plan: any): boolean
	local layout = layoutOf(profile)
	local ok = BakeryLogic.bakerApply(profile.shop, layout, plan, Products, Store, Bakery)
	if ok then
		syncModels(player, profile.shop, layout)
	end
	return ok
end

-- Custo do que saiu do forno, para o lucro sobre o vendido em Finanças.
-- Devolve a parte que é das fornadas da casa.
function BakeryService.soldCosts(shop: any, costs: any, sold: any): { [string]: number }
	if costs and sold then
		return BakeryLogic.soldCosts(shop, costs, sold, Products, Bakery)
	end
	return {}
end

-- Receita das fornadas da casa nesta venda (chamar antes de soldCosts).
function BakeryService.ownSales(shop: any, values: any, sold: any): { [string]: number }
	if values and sold then
		return BakeryLogic.ownSales(shop, values, sold, Bakery)
	end
	return {}
end

function BakeryService.noteLost(shop: any, productId: string, units: number)
	BakeryLogic.noteLost(shop, productId, units, Bakery)
end

function BakeryService.tick(player: Player, profile: any, dt: number)
	local shop, layout = profile.shop, layoutOf(profile)
	BakeryLogic.reconcile(shop, layout, Products, Bakery)
	for _, done in BakeryLogic.step(shop, layout, dt, Bakery) do
		local territory = EstateService.territoryOf(player)
		local cf = territory and BuildService.itemCFrame(territory, layout[done.pid])
		if cf then
			notify(player, "fx.sound", { key = "bell", point = cf.Position })
		end
		-- Sem padeiro, alguém precisa tirar: avisa.
		if (shop.staff.baker or 0) <= 0 then
			notify(player, "notify.bakery.ready", { name = `@product.{done.r}` })
		end
		StateService.markDirty(player)
	end
	syncModels(player, shop, layout)
end

-- Ferramenta de teste: fornos com metade de cada ingrediente.
function BakeryService.devFill(profile: any)
	local layout = layoutOf(profile)
	for _, pid in BakeryLogic.ovens(layout, Bakery) do
		for key, cap in Bakery.CAP do
			local product = Products.ingredientFor(key)
			if product and product.ingredient then
				local have = BakeryLogic.get(profile.shop, pid).s[key] or 0
				local units = (cap // 2 - have) // product.ingredient.per
				if units > 0 then
					BakeryLogic.add(profile.shop, layout, pid, product, units, Bakery)
				end
			end
		end
	end
end

function BakeryService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if not profile then
			return
		end
		local shop, layout = profile.shop, layoutOf(profile)
		local count: { [string]: number } = {}
		local out = {}
		local have: { [string]: number }? = nil
		local homes = BakeryLogic.homes(shop, layout, Products, Store, Bakery)
		for _, pid in BakeryLogic.ovens(layout, Bakery) do
			local itemId = layout[pid].i
			local spec = Bakery.OVENS[itemId]
			local oven = BakeryLogic.get(shop, pid)
			count[itemId] = (count[itemId] or 0) + 1
			if not have then
				have = {}
				for _, r in Bakery.RECIPES do
					(have :: any)[r.id] = BakeryLogic.onHand(shop, r.id, Products)
				end
			end
			local off = {}
			for id in (shop.menuOff and shop.menuOff[pid]) or {} do
				table.insert(off, id)
			end
			table.sort(off)
			local jobs = {}
			for i, job in oven.j do
				local recipe = BakeryLogic.recipe(job.r, Bakery)
				jobs[i] = {
					r = job.r,
					ends = math.floor((serverNow() + job.t) * 10) / 10,
					seconds = if recipe then recipe.seconds / spec.speed else 1,
					ready = job.t <= 0,
				}
			end
			table.insert(out, {
				pid = pid,
				item = itemId,
				num = count[itemId],
				stock = table.clone(oven.s),
				off = off,
				jobs = jobs,
				have = have,
				homes = homes,
			})
		end
		if #out > 0 then
			state.ovens = out
			state.baked = shop.baked
		end
	end)
end

return BakeryService
