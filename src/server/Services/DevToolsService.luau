--!strict
--[[
	DevToolsService: comandos de teste para validar os sistemas no Studio e no
	ambiente de TESTE. Fica totalmente DESLIGADO em produção.

	Quem pode usar:
	- No Studio: qualquer jogador do teste local.
	- No ambiente de teste (PlaceId da TESTE): só UserIds em Shared.Config.Admins.
	- Fora do Studio em lugar desconhecido ("dev"), ninguém.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Admins = require(ReplicatedStorage.Shared.Config.Admins)
local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local DemoStore = require(ReplicatedStorage.Shared.Config.DemoStore)
local DemoMall = require(ReplicatedStorage.Shared.Config.DemoMall)
local DemoBrands = require(ReplicatedStorage.Shared.Config.DemoBrands)
local DemoEquip = require(ReplicatedStorage.Shared.Config.DemoEquip)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local BakeryLogic = require(ReplicatedStorage.Shared.Logic.BakeryLogic)
local RecipeLogic = require(ReplicatedStorage.Shared.Logic.RecipeLogic)
local CornerShop = require(ReplicatedStorage.Shared.Config.CornerShop)
local BuildService = require(script.Parent.BuildService)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local WorldService = require(script.Parent.WorldService)
local FuelService = require(script.Parent.FuelService)
local ShopService = require(script.Parent.ShopService)
local RewardService = require(script.Parent.RewardService)
local VehicleService = require(script.Parent.VehicleService)
local Bakery = require(ReplicatedStorage.Shared.Config.Bakery)
local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Fuel = require(ReplicatedStorage.Shared.Config.Fuel)
local PartCount = require(ReplicatedStorage.Shared.Build.PartCount)
local BuildLogic = require(ReplicatedStorage.Shared.Logic.BuildLogic)
local DemoFill = require(ReplicatedStorage.Shared.Logic.DemoFill)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local TrafficLogic = require(ReplicatedStorage.Shared.Logic.TrafficLogic)

local ProfileSchema = require(script.Parent.Parent.Core.ProfileSchema)

local DevToolsService = {}

local COMMANDS = {
	addCash = true,
	dusk = true,
	saveNow = true,
	printProfile = true,
	unlockPremium = true,
	buildDemo = true,
	rushDeliveries = true,
	stockDemo = true,
	stockPlaced = true,
	sandbox = true,
	sandboxExit = true,
	scene = true,
	crowd = true,
	crowdDevice = true,
	mall = true,
	fill = true,
	tour = true,
	reward = true,
	spot = true,
	brands = true,
	equip = true,
	emptyLot = true,
}
-- Lotação de teste que o painel oferece (medição de fps, roteiro 0bn).
local CROWD_SIZES = {
	[12] = true,
	[20] = true,
	[30] = true,
	[40] = true,
	[60] = true,
	[100] = true,
	[150] = true,
	[200] = true,
}

-- Tamanhos do terreno cheio (docs/qa/v50-limite/ROTEIRO.md).
local FILL_SIZES = { [3_000] = true, [6_000] = true, [Estate.MAX_ITEMS] = true }

local function isAllowed(player: Player): boolean
	return Environment.devToolsAllowedFor(
		DataService.environment,
		RunService:IsStudio(),
		player.UserId,
		Admins
	)
end

-- Modo de teste: perfil novo só em memória (nunca salvo), com o
-- supermercado demo e, nas parcelas vizinhas, oficina, cinema e academia
-- prontos. O progresso de verdade fica intacto e volta ao sair (ou ao
-- entrar de novo no jogo).
local SANDBOX_PARCELS = { "2,0", "2,1", "1,0", "3,0", "1,1", "3,1" }
local PARTS =
	{ "part_oil", "part_oil_filter", "part_brake_pads", "part_tire", "part_battery", "part_wiper" }

local function placeFirst(
	player: Player,
	id: string,
	r: number,
	x0: number,
	x1: number,
	z0: number,
	z1: number
): boolean
	for z = z0, z1 do
		for x = x0, x1 do
			if BuildService.devBuild(player, { { i = id, x = x, z = z, f = 0, r = r } }) == 1 then
				return true
			end
		end
	end
	return false
end

-- Conta longa em pedaços: cede o quadro a cada 6 ms.
local function breathe(): () -> ()
	local since = os.clock()
	return function()
		if os.clock() - since > 0.006 then
			task.wait()
			since = os.clock()
		end
	end
end

local buildMall: (Player, any, number?) -> ()
local buildShowcase: (Player, any, string) -> ()

-- Montagem da demo recusada: o abastecimento que o botão pede em seguida
-- também é ignorado.
local demoBlocked: { [Player]: boolean } = {}

local function enterSandbox(player: Player, variant: string?, fill: number?)
	local real = DataService.getProfile(player)
	if not real or DataService.inSandbox(player) then
		return
	end
	local data = ProfileSchema.default(os.time())
	data.personal.cash = 2_000_000
	data.settings = ProfileSchema.deepCopy(real.settings)
	data.tutorial = { step = "done", skipped = true }
	(data.estate :: any).home = real.estate.home
	data.shop.level = 12
	data.shop.open = true
	-- Teste de tela a1621de: a loja demo começava com Caixa 0/6 e em 7 min
	-- ninguém comprou (fila sem atendimento). Um caixa já contratado.
	data.shop.staff.cashier = 1
	DataService.setSandbox(player, data)
	if not EstateService.reload(player) then
		return -- saiu ou pediu outro terreno enquanto este era limpo
	end
	if variant == "mall" then
		buildMall(player, data, fill)
		return
	elseif variant == "brands" or variant == "equip" then
		buildShowcase(player, data, variant)
		return
	end
	EstateService.devGrant(player, SANDBOX_PARCELS, DemoStore.FLOORS)
	-- "Terreno vazio": o mesmo perfil de teste em memória, sem nenhuma loja,
	-- para testar uma peça sozinha. Nunca toca no perfil real.
	if variant == "empty" then
		NetService.get("Notify"):FireClient(player, "notify.dev.emptyOn")
		return
	end
	BuildService.devBuild(player, DemoStore.entries())
	-- Oficina (parcela 1,0): dois boxes e peças no depósito.
	placeFirst(player, "service_bay", 0, 21, 37, 2, 16)
	placeFirst(player, "service_bay", 0, 21, 37, 2, 16)
	for _, id in PARTS do
		data.shop.stock[id] = (data.shop.stock[id] or 0) + 6
	end
	-- Cena piloto da fila 17 (parcela 3,0): loja de esquina.
	BuildService.devBuild(player, CornerShop.entries())
	-- Cinema (parcela 3,1): sala com carpete, tela centrada no fundo virada
	-- para a plateia e 3 fileiras uma atrás da outra (QA 0ac: antes saíam
	-- numa linha só, com a tela de lado).
	local room = {}
	for x = 66, 73 do
		for z = 28, 38 do
			table.insert(room, { i = "floor_carpet", x = x, z = z, f = 0, r = 0 })
		end
	end
	table.insert(room, { i = "cinema_screen", x = 68, z = 38, f = 0, r = 2 })
	for _, z in { 30, 32, 34 } do
		table.insert(room, { i = "cinema_seats", x = 68, z = z, f = 0, r = 0 })
	end
	-- Sala fechada e escura (QA de tela 0ao: era um carpete ao ar livre):
	-- paredes nos quatro lados, porta no fundo da plateia e teto (laje no
	-- andar de cima).
	for x = 66, 73 do
		table.insert(
			room,
			{ i = if x == 69 then "wall_door" else "wall", x = x, z = 28, f = 0, r = 0 }
		)
		table.insert(room, { i = "wall", x = x, z = 38, f = 0, r = 2 })
	end
	for z = 28, 38 do
		table.insert(room, { i = "wall", x = 66, z = z, f = 0, r = 3 })
		table.insert(room, { i = "wall", x = 73, z = z, f = 0, r = 1 })
	end
	for _, x in { 66, 70 } do
		for _, z in { 28, 32, 36 } do
			table.insert(room, { i = "floor_slab", x = x, z = z, f = 1, r = 0 })
		end
	end
	BuildService.devBuild(player, room)
	-- Hotel e concessionária (parcela 2,1, atrás do supermercado) e estação
	-- de açaí abastecida (QA de tela 0as/0ar: o Modo de teste não montava,
	-- e o recepcionista e o vendedor ficavam parados na calçada).
	placeFirst(player, "hotel_room_single", 0, 41, 58, 28, 37)
	placeFirst(player, "hotel_room_double", 0, 41, 58, 28, 37)
	placeFirst(player, "car_showcase", 0, 41, 58, 28, 37)
	placeFirst(player, "car_showcase", 0, 41, 58, 28, 37)
	placeFirst(player, "acai_station", 0, 43, 52, 8, 24)
	for pid, e in data.estate.layout do
		local st = (Store.STATIONS :: any)[e.i]
		local menu = st and (RecipeLogic.MENUS :: any)[st.menu]
		if menu then
			local stock = {}
			for key in pairs(menu.cost) do
				stock[key] = (Store.STATION_CAP :: any)[key] or 0
			end
			(data.shop :: any).station = (data.shop :: any).station or {}
			(data.shop :: any).station[pid] = stock
		end
	end
	-- Academia (parcela 1,1): armários e um de cada aparelho.
	placeFirst(player, "locker_bank", 0, 21, 37, 22, 36)
	for _, id in { "treadmill", "exercise_bike", "weight_bench" } do
		placeFirst(player, id, 0, 21, 37, 22, 36)
	end
	-- Shopping pequeno (parcela 1,1, atrás da academia): 2 lojas, quiosque,
	-- totem, banheiro e áreas comuns.
	BuildService.devBuild(player, {
		{ i = "mall_store", x = 22, z = 34, f = 0, r = 0 },
		{ i = "mall_store", x = 26, z = 34, f = 0, r = 0 },
		{ i = "mall_kiosk", x = 30, z = 35, f = 0, r = 0 },
		{ i = "directory_totem", x = 33, z = 33, f = 0, r = 0 },
		{ i = "restroom", x = 35, z = 35, f = 0, r = 0 },
		{ i = "bench", x = 22, z = 31, f = 0, r = 0 },
		{ i = "trash_bin", x = 25, z = 31, f = 0, r = 0 },
		{ i = "plant", x = 27, z = 31, f = 0, r = 0 },
	})
	ShopService.devStock(player)
	NetService.get("Notify"):FireClient(player, "notify.dev.sandboxOn")
end

-- Cenas do Modo de teste (QA por print): leva o jogador, de frente para a
-- cena, e deixa a cena no estado certo. 1 semáforo, 2 shopping, 3 doca
-- abrindo, 4 cinema em exibição, 5 picape carregando, 6 geladeiras meio
-- vazia/vazia, 7 cena piloto ao entardecer.
-- 8 compra de um cliente, 9 reposição de perto, 10 escada rolante e átrio,
-- 11 enfeites animados da praça, 12 carro de cliente na rampa, 13 picape e 14
-- caminhão na rampa (sobem sozinhos e avisam o que foi medido).
local SCENE_COUNT = 14
-- Volta por todas as cenas: segundos em cada uma (tempo de um print).
local TOUR_SECONDS = 14
local tourToken: { [Player]: number } = {}

local function look(player: Player, from: Vector3, at: Vector3, camera: Vector3?, follow: string?)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		local part = root :: BasePart
		part.CFrame = CFrame.lookAt(from, Vector3.new(at.X, from.Y, at.Z))
	end
	-- A câmera fica atrás do jogador, olhando para a cena (QA de tela 0ao: no
	-- cinema ela ficava de costas para a tela).
	local flat = Vector3.new(at.X - from.X, 0, at.Z - from.Z)
	local dir = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, 1)
	NetService.get("DevCamera")
		:FireClient(player, camera or (from - dir * 8 + Vector3.new(0, 3, 0)), at, follow)
end

-- Ponto do mundo de uma célula do terreno (célula x,z no andar 0).
local function cellPos(territory: any, itemId: string, x: number, z: number): Vector3?
	local cf = BuildService.itemCFrame(territory, { i = itemId, x = x, z = z, f = 0, r = 0 } :: any)
	return cf and cf.Position
end

local function firstOf(profile: any, territory: any, ids: { [string]: boolean }): (string?, CFrame?)
	local keys = {}
	for pid in profile.estate.layout do
		table.insert(keys, pid)
	end
	table.sort(keys)
	for _, pid in keys do
		local e = profile.estate.layout[pid]
		if ids[e.i] then
			return pid, BuildService.itemCFrame(territory, e)
		end
	end
	return nil, nil
end

-- "Ir ao ponto" do Modo de teste: põe o jogador na frente da primeira peça
-- daquele lugar do shopping, olhando para ela.
local function goSpot(player: Player, n: number)
	local spot = DemoMall.SPOTS[n]
	local profile = DataService.getProfile(player)
	local territory = EstateService.territoryOf(player)
	if not spot or not profile or not territory or not DataService.inSandbox(player) then
		NetService.get("Notify"):FireClient(player, "notify.dev.sceneSandbox")
		return
	end
	local keys = {}
	for pid, e in profile.estate.layout do
		if e.i == spot.id and (e.f or 0) == spot.f then
			table.insert(keys, pid)
		end
	end
	table.sort(keys)
	local cf = keys[1] and BuildService.itemCFrame(territory, profile.estate.layout[keys[1]])
	if not cf then
		NetService.get("Notify"):FireClient(player, "notify.dev.spotMissing")
		return
	end
	local from = (cf * CFrame.new(0, 3, Estate.CELL * 1.5)).Position
	look(player, from, cf.Position + Vector3.new(0, 2, 0))
end

-- Vitrine das marcas (Config/DemoBrands): açaiteria funcionando e um
-- expositor por tipo de embalagem, com a câmera de frente para cada conjunto.
-- Vitrine dos equipamentos (Config/DemoEquip): as 21 peças da leva 3.
local SHOWCASES: { [string]: any } = { brands = DemoBrands, equip = DemoEquip }
local showcaseKind: { [Player]: string } = {}
local showcase: { [Player]: any } = setmetatable({}, { __mode = "k" }) :: any
buildShowcase = function(player: Player, data: any, kind: string)
	local demo = SHOWCASES[kind]
	EstateService.devGrant(player, demo.PARCELS, demo.FLOORS)
	local _, skipped = BuildService.devBuild(player, demo.entries())
	if skipped > 0 then
		warn(`[DevTools] vitrine {kind}: {skipped} itens recusados pelas regras`)
	end
	for pid, e in data.estate.layout do
		local goods = demo.GOODS[`{e.x},{e.z}`]
		local d = Store.DISPLAYS[e.i]
		if goods and d then
			local sections = d.sections or 1
			for k = 1, sections do
				local key = if sections > 1 then `{pid}-s{k}` else pid
				data.shop.shelves[key] = { p = goods[k], u = math.floor(d.units / sections) }
			end
		end
	end
	if kind == "equip" then
		for _, role in DemoEquip.STAFF do
			data.shop.staff[role] = 1
		end
		for _, id in DemoEquip.PARTS do
			data.shop.stock[id] = (data.shop.stock[id] or 0) + 12
		end
	else
		-- Cor 9 = a da marca, com o logotipo (UniformLogic).
		data.shop.staff.cupmaker = 1
		data.shop.uniforms = {
			cupmaker = { p = "apron", c = 9, h = true },
			cashier = { p = "tee", c = 9, h = true },
		}
	end
	ShopService.devFillPlaced(player)
	showcase[player] = data
	showcaseKind[player] = kind
end

-- Carro em toda vaga vazia da vitrine. No jogo é o dono quem compra cada carro;
-- aqui o vendido volta a cada clique, para a peça não aparecer vazia.
local function stockCars(player: Player, data: any)
	for pid, e in data.estate.layout do
		local car = DemoEquip.CARS[e.i]
		if car then
			ShopService.dealerStock(player, pid, car)
		end
	end
end

local function goShowcase(player: Player, kind: string, n: number)
	local data = DataService.getProfile(player)
	local territory = EstateService.territoryOf(player)
	local spot = SHOWCASES[kind].SPOTS[n]
	if not data or not territory or not spot then
		return
	end
	if kind == "equip" and DemoEquip.CARS[spot.key] then
		stockCars(player, data)
	end
	for _, e in data.estate.layout do
		local item = Catalog.get(e.i)
		if e.x == spot.x and e.z == spot.z and item and item.layer ~= "floor" then
			-- Sempre do corredor, mesmo com a peça virada de lado.
			local cf = BuildService.itemCFrame(territory, e)
				* CFrame.Angles(0, e.r * math.pi / 2, 0)
			local x = spot.shift or 0
			-- O jogador fica atrás da câmera, no corredor.
			look(
				player,
				(cf * CFrame.new(x, 3, spot.dist + 2)).Position,
				(cf * CFrame.new(x, spot.at, 0)).Position,
				(cf * CFrame.new(x, spot.up, spot.dist)).Position,
				"hold"
			)
			return
		end
	end
	NetService.get("Notify"):FireClient(player, "notify.dev.sceneMissing")
end

-- Shopping demonstrativo (docs/DEMO_MALL_PLAN.md): só ele no terreno de
-- teste, montado pelas regras do jogador, com todo expositor cheio, equipe
-- completa e o jogador na calçada de frente para a entrada.
-- `fill`: terreno cheio, com essa quantidade de itens (medição no aparelho).
buildMall = function(player: Player, data: any, fill: number?)
	EstateService.devGrant(player, DemoMall.PARCELS, DemoMall.FLOORS)
	local placed, skipped = 0, 0
	if fill then
		EstateService.devUnlockPremium(player)
		local all = {}
		for px = 0, Estate.PARCELS - 1 do
			for pz = 0, Estate.PARCELS - 1 do
				table.insert(all, `{px},{pz}`)
			end
		end
		EstateService.devGrant(player, all, Estate.MAX_FLOORS)
		local started = os.clock()
		placed = BuildService.devFill(
			player,
			DemoFill.entries(
				DemoMall.entries(),
				BuildLogic,
				Catalog.get,
				Estate.gridCells(),
				Estate.MAX_FLOORS,
				fill,
				breathe()
			)
		)
		if DataService.getProfile(player) ~= data then
			return
		end
		local bytes = #HttpService:JSONEncode(data)
		local parts = BuildLogic.partTotal(data.estate.layout, PartCount.ofId)
		print(
			`[Terreno cheio] {placed} itens, {parts} peças 3D, {bytes} bytes para salvar, {math.floor(
				(os.clock() - started) * 10
			) / 10} s para montar`
		)
	else
		placed, skipped = BuildService.devBuild(player, DemoMall.entries())
	end
	if skipped > 0 then
		warn(`[DevTools] shopping: {skipped} itens recusados pelas regras ({placed} postos)`)
	end
	local used: { [string]: number } = {}
	local keys = {}
	for pid in data.estate.layout do
		table.insert(keys, pid)
	end
	table.sort(keys)
	for _, pid in keys do
		local d = Store.DISPLAYS[data.estate.layout[pid].i]
		if d then
			local sections = d.sections or 1
			for k = 1, sections do
				-- Produtos diferentes em cada expositor (variedade traz clientes).
				-- Auditoria V50: com "sem segmento" só, café, moda, joalheria,
				-- eletrônicos e restaurante ficavam vazios (só custo, nenhuma
				-- venda). Primeiro os produtos gerais; sem nenhum para o tipo de
				-- peça, os do segmento dela.
				local pick: string? = nil
				for _, anySegment in { false, true } do
					local options = {}
					for _, p in Products.LIST do
						if
							p.display == d.kind
							and (p.unlockLevel or 1) <= data.shop.level
							and (anySegment or not p.segment)
						then
							table.insert(options, p.id)
						end
					end
					if #options > 0 then
						-- Produtos diferentes em cada peça; dá a volta se faltar.
						pick = options[(used[d.kind] or 0) % #options + 1]
						break
					end
				end
				-- Óleo no primeiro expositor: o frentista vende o que está exposto.
				if d.kind == "shelf" and not used.shelf then
					pick = Fuel.OIL
				end
				if pick then
					used[d.kind] = (used[d.kind] or 0) + 1
					local key = if sections > 1 then `{pid}-s{k}` else pid
					data.shop.shelves[key] = { p = pick, u = math.floor(d.units / sections) }
					-- Eletrônicos: o exposto é só mostruário; o cliente leva o
					-- lacrado do depósito. Teste de tela adf62c0: eletrônicos
					-- sem nenhuma venda (depósito vazio).
					local product = Products.get(pick)
					-- Teste de tela c4b61f1: o movimento caía com o tempo e "faltou
					-- produto" virou o 2º motivo. O depósito começava vazio e os
					-- repositores não tinham o que repor. Três reposições de cada.
					if
						product
						and product.unitsPerBox > 0
						and not product.sealed
						-- O que o padeiro assa não começa com pronto no depósito.
						and not BakeryLogic.recipe(pick, Bakery)
					then
						data.shop.stock[pick] = (data.shop.stock[pick] or 0)
							+ math.ceil(3 * d.units / sections / product.unitsPerBox)
					end
					if product and product.sealed then
						data.shop.stock[pick] = (data.shop.stock[pick] or 0) + 20
						for _, addonId in product.addons or {} do
							data.shop.stock[addonId] = (data.shop.stock[addonId] or 0) + 20
						end
					end
				end
			end
		end
	end
	-- Estacionamento pago: quem compra não paga.
	data.shop.parking = { mode = "buyers" }
	-- Estações de receita (açaí, sorvete) com insumos.
	for pid, e in data.estate.layout do
		local st = (Store.STATIONS :: any)[e.i]
		local menu = st and (RecipeLogic.MENUS :: any)[st.menu]
		if menu then
			local stock = {}
			for key in pairs(menu.cost) do
				stock[key] = (Store.STATION_CAP :: any)[key] or 0
			end
			(data.shop :: any).station = (data.shop :: any).station or {}
			(data.shop :: any).station[pid] = stock
		end
	end
	for role, n in
		pairs({
			cashier = 6,
			restocker = 3,
			stocker = 1,
			cleaner = 1,
			boxoffice = 1,
			drivethru = 1,
			attendant = 1,
			stationmanager = 1,
			baker = 1,
			cupmaker = 3,
		} :: { [string]: number })
	do
		local spec = (Store.STAFF :: any)[role]
		data.shop.staff[role] = math.min(n, spec and spec.max or n)
	end
	FuelService.devFill(data) -- depois da equipe: o gerente muda o começo
	-- Depósito abastecido (QA de tela cb7785a: porta-paletes vazios, sem
	-- reposição para ver).
	-- Ingredientes para o repositor levar aos fornos; o depósito do Modo de teste
	-- se repõe a partir do que existe no começo.
	for key in Bakery.CAP do
		local product = Products.ingredientFor(key)
		if product then
			data.shop.stock[product.id] = (data.shop.stock[product.id] or 0) + 2
		end
	end
	ShopService.devStock(player)
	ShopService.devRefresh(player)
	local territory = EstateService.territoryOf(player)
	if territory then
		local at = cellPos(territory, "floor_sidewalk", 52, 20)
		local from = cellPos(territory, "floor_sidewalk", 52, 4)
		if at and from then
			look(player, from + Vector3.new(0, 4, 0), at + Vector3.new(0, 6, 0))
		end
	end
	NetService.get("Notify"):FireClient(player, "notify.dev.mallOn", { n = placed })
end

local function productFor(display: string): string?
	for _, p in Products.LIST do
		if p.display == display and (p.unlockLevel or 1) <= 1 and not p.segment then
			return p.id
		end
	end
	return nil
end

local function scene(player: Player, n: number)
	if not DataService.inSandbox(player) then
		NetService.get("Notify"):FireClient(player, "notify.dev.sceneSandbox")
		return
	end
	local profile = DataService.getProfile(player)
	local territory = EstateService.territoryOf(player)
	if not profile or not territory then
		return
	end
	VehicleService.devRampEnd(player)
	local up = Vector3.new(0, 4, 0)
	if n == 1 then
		local routes = {}
		for _, road in City.ROADS do
			table.insert(routes, TrafficLogic.route(City.roadPath(road)))
		end
		local c = TrafficLogic.crossings(routes)[1]
		if c then
			local at = Vector3.new(c.x, City.GROUND_Y, c.z)
			look(player, at + Vector3.new(26, 4, 26), at)
		end
	elseif n == 2 then
		-- De frente para as vitrines (a frente dos itens é o +Z do modelo;
		-- QA de tela 0ao: a câmera via só o fundo branco das lojas).
		local _, cf = firstOf(profile, territory, { mall_store = true })
		if cf then
			local at = cf.Position + Vector3.new(0, 3, 0)
			look(player, cf.Position + cf:VectorToWorldSpace(Vector3.new(4, 0, 24)) + up, at)
		else
			-- Shopping demonstrativo (sem lojinhas de rua): fachada vista da
			-- calçada. Antes não fazia nada (QA de tela cb7785a).
			local from = cellPos(territory, "floor_slab", 52, 4)
			local at = cellPos(territory, "floor_slab", 52, 22)
			if from and at then
				look(player, from + Vector3.new(0, 5, 0), at + Vector3.new(0, 9, 0))
			else
				NetService.get("Notify"):FireClient(player, "notify.dev.sceneMissing")
			end
		end
	elseif n == 3 then
		local _, cf = firstOf(profile, territory, Products.DOCK_ITEMS :: any)
		if cf then
			look(player, cf.Position + cf.LookVector * 10 + up, cf.Position)
		end
	elseif n == 4 then
		-- Simula até a sessão começar (no máximo 6 min de jogo).
		for _ = 1, 360 do
			ShopService._simulate(player, 1)
			if ShopService.cinemaShowing(player) then
				break
			end
		end
		local screen = cellPos(territory, "cinema_screen", 68, 38)
		local seats = cellPos(territory, "cinema_seats", 68, 30)
		if screen and seats then
			look(player, seats + up, screen)
		end
	elseif n == 5 then
		local id = productFor("shelf")
		if id then
			local bay = VehicleService.devLoadScene(player, id, 6)
			look(player, bay + Vector3.new(12, 3, 12), bay)
		end
	elseif n == 6 then
		local fridgeP, shelfP = productFor("fridge"), productFor("shelf")
		local shop = profile.shop
		for pid, e in profile.estate.layout do
			if e.i == "fridge_drinks" and fridgeP then
				shop.shelves[pid] = { p = fridgeP, u = 30 }
			elseif e.i == "fridge_dairy" and fridgeP then
				shop.shelves[pid] = nil
			elseif e.i == "shelf_store" and shelfP then
				shop.shelves[`{pid}-s1`] = { p = shelfP, u = 48 }
				shop.shelves[`{pid}-s2`] = { p = shelfP, u = 24 }
			end
		end
		ShopService.devRefresh(player)
		local at = cellPos(territory, "floor_slab", 65, 14)
		if at then
			look(player, at + Vector3.new(0, 4, -12) + up, at)
		end
	elseif n == 8 then
		-- Compra única: geladeira de bebidas cheia e um cliente só, devagar,
		-- que entra pela porta mais perto dela e paga no caixa mais perto.
		-- QA de tela 0bo: o jogador ficava atrás de uma gôndola e o cliente
		-- vinha da outra loja. Agora o jogador fica no corredor das
		-- geladeiras, a câmera vem do alto e acompanha o cliente até o caixa.
		local fridgeP = productFor("fridge")
		local shop = profile.shop
		local target, cf = firstOf(profile, territory, { fridge_drinks = true })
		if fridgeP and target and cf then
			shop.shelves[target] = { p = fridgeP, u = 30 }
			-- Sem operador no caixa o cliente esperava na fila para sempre
			-- (QA de tela f3213f5): a cena contrata um.
			shop.staff.cashier = math.max(shop.staff.cashier or 0, 1)
			ShopService.devRefresh(player)
			ShopService.devSolo(player, fridgeP, target)
			local front = cf:VectorToWorldSpace(Vector3.new(0, 0, 1))
			local side = cf:VectorToWorldSpace(Vector3.new(1, 0, 0))
			local at = cf.Position + Vector3.new(0, 3, 0)
			-- De lado, no fim do corredor, sem tapar a passagem do cliente.
			local stand = cf.Position + front * 10 - side * 14 + up
			local eye = cf.Position + front * 14 - side * 4 + Vector3.new(0, 12, 0)
			look(player, stand, at, eye, "solo")
		end
	elseif n == 7 then
		WorldService.setClock(18.2)
		local at = cellPos(territory, "floor_slab", 67, 8)
		if at then
			look(player, at + Vector3.new(14, 4, -34) + up, at)
		end
	elseif n == 9 then
		-- Reposição de perto: depósito abastecido, repositor contratado e o
		-- expositor mais perto do depósito quase vazio, com produto que o
		-- depósito tem. A câmera fica entre os dois.
		ShopService.devStock(player)
		local shop = profile.shop
		shop.staff.restocker = math.max(shop.staff.restocker or 0, 1)
		local _, rackCf = firstOf(profile, territory, Products.STORAGE :: any)
		local best, bestCf, bestD = nil, nil, math.huge
		if rackCf then
			for pid, e in profile.estate.layout do
				local d = Store.DISPLAYS[e.i]
				if d and d.kind == "shelf" and (e.f or 0) == 0 then
					local cf = BuildService.itemCFrame(territory, e)
					local gap = cf and (cf.Position - rackCf.Position).Magnitude or math.huge
					if gap < bestD then
						best, bestCf, bestD = pid, cf, gap
					end
				end
			end
		end
		if best and bestCf and rackCf then
			local d = Store.DISPLAYS[profile.estate.layout[best].i]
			local key = if d and d.sections then `{best}-s1` else best
			shop.shelves[key] = { p = "pasta", u = 1 }
			ShopService.devRefresh(player)
			local front = bestCf:VectorToWorldSpace(Vector3.new(0, 0, 1))
			local mid = (bestCf.Position + rackCf.Position) / 2
			look(player, bestCf.Position + front * 12 + up, mid + Vector3.new(0, 3, 0))
		else
			NetService.get("Notify"):FireClient(player, "notify.dev.sceneMissing")
			return
		end
	elseif n == 10 then
		-- Escada rolante em movimento e o átrio (shopping demonstrativo).
		local _, cf = firstOf(profile, territory, { escalator = true })
		if cf then
			-- Do lado de baixo da escada (frente +Z do item), dentro do vão do
			-- átrio, para não ficar sob a laje nem atrás de pilar (QA f3213f5).
			local front = cf:VectorToWorldSpace(Vector3.new(0, 0, 1))
			local at = cf.Position + Vector3.new(0, 5, 0)
			look(
				player,
				cf.Position + front * 16 + up,
				at,
				cf.Position + front * 18 + Vector3.new(0, 10, 0)
			)
		else
			NetService.get("Notify"):FireClient(player, "notify.dev.sceneMissing")
			return
		end
	elseif n == 11 then
		-- Enfeites animados da praça (carrossel, cata-ventos, moinho, biruta).
		local _, cf = firstOf(profile, territory, {
			mini_carousel = true,
			pinwheel_garden = true,
			mini_windmill = true,
			windsock_pole = true,
		})
		local _, fountain = firstOf(profile, territory, { fountain = true })
		local at = fountain or cf
		if at then
			look(
				player,
				at.Position + Vector3.new(0, 0, -22) + up,
				at.Position + Vector3.new(0, 3, 6)
			)
		else
			NetService.get("Notify"):FireClient(player, "notify.dev.sceneMissing")
			return
		end
	elseif n >= 12 then
		-- Rampa de carro do estacionamento. A câmera acompanha de lado, por baixo
		-- da laje e depois por cima dela.
		local pid, cf = firstOf(profile, territory, { ramp_straight = true })
		local ramp = pid and Catalog.get(profile.estate.layout[pid].i)
		local eye = cf and cf:VectorToWorldSpace(Vector3.new(22, 3, 5))
		local ok = false
		if cf and ramp and eye then
			local run = ramp.d * Estate.CELL
			local foot = (cf * CFrame.new(0, 3, run / 2)).Position
			if n == 12 then
				local _, drawn = ShopService.devUpperCar(player)
				if drawn then
					look(
						player,
						(cf * CFrame.new(16, 4, run / 2)).Position,
						foot,
						foot + eye,
						"solo"
					)
					ok = true
				end
			else
				local id = if n == 13 then "pickup" else "truck"
				local chassis = VehicleService.devRamp(player, id, cf, run, Estate.FLOOR_HEIGHT)
				if chassis then
					local at = chassis.CFrame.Position
					NetService.get("DevCamera"):FireClient(player, at + eye, at, "solo")
					ok = true
				end
			end
		end
		if not cf then
			print(`[Rampa] cena {n}: não rodou, sem ramp_straight no terreno`)
		end
		if not ok then
			NetService.get("Notify"):FireClient(player, "notify.dev.sceneMissing")
			return
		end
	end
	NetService.get("Notify"):FireClient(player, "notify.dev.scene", { n = n })
end

-- false: o jogador saiu ou pediu outra troca enquanto o terreno era limpo.
local function exitSandbox(player: Player): boolean
	if not DataService.inSandbox(player) then
		return true
	end
	-- A lotação de teste nunca passa para a loja de verdade.
	ShopService.devCrowd(player, Store.MAX_CUSTOMERS)
	ShopService.devCrowdOnDevice(player, Store.CROWD_ON_DEVICE)
	local done = EstateService.reload(player, function()
		DataService.setSandbox(player, nil)
	end)
	if done then
		NetService.get("Notify"):FireClient(player, "notify.dev.sandboxOff")
	end
	return done
end

function DevToolsService.init() end

function DevToolsService.start()
	-- Sem Players no teste do Lune: fica sem limpeza, em silêncio.
	pcall(function()
		game:GetService("Players").PlayerRemoving:Connect(function(player: Player)
			tourToken[player] = nil
			showcase[player] = nil
			showcaseKind[player] = nil
		end)
	end)
	if not Environment.devToolsAllowed(DataService.environment) then
		return -- produção: nem escuta o remote
	end
	-- Ritmo do servidor para o medidor (PerfController, roteiro 0bn/C2):
	-- passos por segundo e p95 do passo nos últimos 5 s, num atributo.
	task.spawn(function()
		-- Sem RunService (testes no Lune): fica sem medidor, em silêncio.
		pcall(function()
			local steps: { number } = {}
			local since = os.clock()
			RunService.Heartbeat:Connect(function(dt)
				table.insert(steps, dt)
				local now = os.clock()
				if now - since >= 5 then
					table.sort(steps)
					local p95 = steps[math.max(1, math.ceil(#steps * 0.95))] or 0
					ReplicatedStorage:SetAttribute(
						"EmpireServerPace",
						string.format("%.0fhz/%.0fms", #steps / (now - since), p95 * 1000)
					)
					local sim, active, drawn = ShopService.crowdStats()
					ReplicatedStorage:SetAttribute(
						"EmpireCrowd",
						string.format("%d/%d/%d", sim, active, drawn)
					)
					table.clear(steps)
					since = now
				end
			end)
		end)
	end)
	SecurityService.listen("DevCommand", {
		capacity = 5,
		perSecond = 2,
		validate = function(command: any, amount: any, ...)
			if select("#", ...) > 0 or not Validate.oneOf(command, COMMANDS) then
				return false
			end
			if command == "addCash" then
				return Validate.integer(amount, 1, 1_000_000_000)
			end
			if command == "crowd" then
				return Validate.integer(amount, 12, 200) and CROWD_SIZES[amount] == true
			end
			if command == "crowdDevice" then
				return amount == 0 or amount == 1
			end
			if command == "reward" then
				return Validate.integer(amount, 1, RewardService.SIMS)
			end
			if command == "fill" then
				return Validate.integer(amount, 1, Estate.MAX_ITEMS) and FILL_SIZES[amount] == true
			end
			if command == "scene" then
				return Validate.integer(amount, 1, SCENE_COUNT)
			end
			if command == "spot" then
				return Validate.integer(amount, 1, #DemoMall.SPOTS)
			end
			if SHOWCASES[command :: string] then
				return Validate.integer(amount, 1, #SHOWCASES[command :: string].SPOTS)
			end
			return amount == nil
		end,
	}, function(player: Player, command: string, amount: number?)
		if not isAllowed(player) then
			warn(`[DevTools] {player.UserId} sem permissão para {command}`)
			return
		end
		if command == "addCash" and amount then
			EconomyService.transact(player, {
				to = "personal",
				amount = amount,
				reason = "devtools.addCash",
				category = "admin",
			})
		elseif command == "unlockPremium" then
			-- Simula os Game Passes de expansão e de andares (só fora da produção).
			EstateService.devUnlockPremium(player)
		elseif command == "buildDemo" then
			-- Teste de tela adf62c0: com o shopping montado, o botão montava a
			-- demo por cima (Diagnóstico de 1 para 96 avisos, 8 caixas sem
			-- acesso). Com a área da demo ocupada, recusa.
			local estate = EstateService.getEstate(player)
			local used: { [string]: boolean } = {}
			for _, e in (estate and estate.layout or {}) :: any do
				if type(e) == "table" and e.x and e.z then
					used[`{e.x},{e.z},{e.f or 0}`] = true
				end
			end
			local clash = 0
			for _, e in DemoStore.entries() do
				if used[`{e.x},{e.z},{e.f or 0}`] then
					clash += 1
				end
			end
			if clash > 0 then
				NetService.get("Notify"):FireClient(player, "notify.dev.demoBlocked", { n = clash })
				demoBlocked[player] = true
				return
			end
			-- Supermercado de demonstração (Config/DemoStore) para validar escala.
			EstateService.devGrant(player, DemoStore.PARCELS, DemoStore.FLOORS)
			BuildService.devBuild(player, DemoStore.entries())
		elseif command == "dusk" then
			-- Cena piloto: loja de esquina ao entardecer (luzes acesas). Só monta
			-- a loja no Modo de teste, para não mexer no terreno real.
			if DataService.inSandbox(player) then
				BuildService.devBuild(player, CornerShop.entries())
			end
			WorldService.setClock(18.2)
		elseif command == "stockDemo" then
			-- O cliente pede logo depois de montar: se a montagem foi recusada
			-- (área ocupada), não abastece nada por cima.
			if demoBlocked[player] then
				demoBlocked[player] = nil
				return
			end
			ShopService.devStock(player)
		elseif command == "stockPlaced" then
			local pieces, units = ShopService.devFillPlaced(player)
			NetService.get("Notify"):FireClient(
				player,
				if pieces > 0 then "notify.dev.stockPlaced" else "notify.dev.stockPlacedNone",
				{ n = pieces, units = units }
			)
		elseif command == "rushDeliveries" then
			ShopService.devRush(player)
		elseif command == "sandbox" then
			enterSandbox(player)
		elseif command == "reward" then
			RewardService.devSim(player, amount :: number)
		elseif command == "scene" then
			scene(player, amount :: number)
		elseif command == "spot" then
			goSpot(player, amount :: number)
		elseif command == "brands" or command == "equip" then
			if
				showcaseKind[player] ~= command
				or showcase[player] == nil
				or showcase[player] ~= DataService.getProfile(player)
			then
				if not exitSandbox(player) then
					return
				end
				enterSandbox(player, command)
			end
			goShowcase(player, command, amount :: number)
		elseif command == "crowd" then
			if DataService.inSandbox(player) then
				ShopService.devCrowd(player, amount :: number)
				NetService.get("Notify"):FireClient(player, "notify.dev.crowd", { n = amount })
			else
				NetService.get("Notify"):FireClient(player, "notify.dev.sceneSandbox")
			end
		elseif command == "tour" then
			-- Todas as cenas em sequência, com tempo para um print em cada
			-- (gasta o mínimo da tela do Breno). Apertar de novo para.
			if not DataService.inSandbox(player) then
				NetService.get("Notify"):FireClient(player, "notify.dev.sceneSandbox")
				return
			end
			local token = (tourToken[player] or 0) + 1
			tourToken[player] = token
			if token % 2 == 0 then
				NetService.get("Notify"):FireClient(player, "notify.dev.tourStop")
				return
			end
			task.spawn(function()
				for n = 1, SCENE_COUNT do
					if tourToken[player] ~= token or not DataService.inSandbox(player) then
						return
					end
					scene(player, n)
					task.wait(TOUR_SECONDS)
				end
				if tourToken[player] == token then
					tourToken[player] = token + 1
					NetService.get("Notify"):FireClient(player, "notify.dev.tourDone")
				end
			end)
		elseif command == "mall" then
			-- Teste de tela adf62c0: montar o shopping sai e volta ao modo de
			-- teste, e a lotação escolhida (100) voltava a 12 sem aviso.
			local crowd = ShopService.devCrowdChoice(player)
			if not exitSandbox(player) then
				return
			end
			enterSandbox(player, "mall")
			if crowd and DataService.inSandbox(player) then
				ShopService.devCrowd(player, crowd)
			end
		elseif command == "emptyLot" then
			if not exitSandbox(player) then
				return
			end
			enterSandbox(player, "empty")
		elseif command == "fill" then
			if not exitSandbox(player) then
				return
			end
			enterSandbox(player, "mall", amount)
		elseif command == "crowdDevice" then
			if DataService.inSandbox(player) then
				ShopService.devCrowdOnDevice(player, amount == 1)
				NetService.get("Notify"):FireClient(
					player,
					if amount == 1 then "notify.dev.crowdDeviceOn" else "notify.dev.crowdDeviceOff"
				)
			else
				NetService.get("Notify"):FireClient(player, "notify.dev.sceneSandbox")
			end
		elseif command == "sandboxExit" then
			exitSandbox(player)
		elseif command == "saveNow" then
			print(`[DevTools] saveNow {player.UserId}: {DataService.saveNow(player.UserId)}`)
		elseif command == "printProfile" then
			local profile = DataService.getProfile(player)
			print(`[DevTools] perfil de {player.UserId}:`, profile)
		end
	end)
end

return DevToolsService
