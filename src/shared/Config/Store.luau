--!strict
--[[
	Store: números da operação da loja (V0.3). Ver docs/V0.3_PLAN.md e GDD,
	"Minimercado" e "NPCs: clientes". Todos os ajustes de balanceamento ficam aqui.
]]

-- No Roblox, pelo script; no Lune (testes), pelo caminho relativo.
local Bakery = if script ~= nil then require(script.Parent.Bakery) else (require :: any)("./Bakery")

local Store = {}

-- Expositores: tipo e unidades que cabem. "shelf" aceita produtos de prateleira;
-- "fridge" aceita refrigerados e congelados (o freezer próprio vem depois).
Store.DISPLAYS = table.freeze({
	shelf = { kind = "shelf", units = 48 },
	-- Gôndola larga: 2 seções de 48, cada uma com o seu produto (fila 16).
	shelf_wide = { kind = "shelf", units = 96, sections = 2 },
	display_table = { kind = "shelf", units = 40 },
	fridge = { kind = "fridge", units = 60 },
	fridge_drinks = { kind = "fridge", units = 60 },
	fridge_dairy = { kind = "fridge", units = 60 },
	shelf_store = { kind = "shelf", units = 96, sections = 2 },
	shelf_grocery = { kind = "shelf", units = 48 },
	coffee_machine = { kind = "barista", units = 40 },
	pastry_case = { kind = "bakery", units = 24 },
	stove = { kind = "kitchen", units = 30 },
	clothes_rack = { kind = "rack", units = 36 },
	shoe_shelf = { kind = "rack", units = 24 },
	jewel_case = { kind = "jewel", units = 20 },
	-- Config/SegmentKits: preço por unidade igual ao dos expositores acima.
	gondola_end = { kind = "shelf", units = 24 },
	produce_stand = { kind = "shelf", units = 48 },
	produce_stand_metal = { kind = "shelf", units = 48 },
	freezer_island = { kind = "fridge", units = 80 },
	freezer_upright = { kind = "fridge", units = 40 },
	bigacai_freezer = { kind = "fridge", units = 40 },
	butcher_counter = { kind = "fridge", units = 40 },
	deli_counter = { kind = "fridge", units = 40 },
	bread_rack = { kind = "bakery", units = 24 },
	oven_industrial = { kind = "kitchen", units = 30 },
	fryer = { kind = "kitchen", units = 15 },
	buffet_counter = { kind = "kitchen", units = 45 },
	coffee_bar_classic = { kind = "barista", units = 40 },
	coffee_bar_modern = { kind = "barista", units = 40 },
	clothes_wall = { kind = "rack", units = 36 },
	clothes_table = { kind = "rack", units = 36 },
	shoe_wall = { kind = "rack", units = 24 },
	jewel_case_marble = { kind = "jewel", units = 20 },
	jewel_case_modern = { kind = "jewel", units = 20 },
	jewel_tower = { kind = "jewel", units = 10 },
	accessory_shelf = { kind = "shelf", units = 48 },
	parts_shelf = { kind = "shelf", units = 48 },
	demo_table_wood = { kind = "demo", units = 1 },
	demo_table_computers = { kind = "demo", units = 1 },
	-- Mesa de demonstração: um aparelho exposto (não é vendido).
	demo_table = { kind = "demo", units = 1 },
} :: { [string]: { kind: string, units: number, sections: number? } })
-- Finanças: de qual negócio é o custo de funcionamento de um expositor vazio
-- (com produto, vale o negócio do produto). O resto é do negócio principal.
Store.KIND_BUSINESS = table.freeze({
	rack = "fashion",
	jewel = "jewelry",
	demo = "electronics",
	barista = "cafe",
	bakery = "cafe",
	kitchen = "restaurant",
} :: { [string]: string })
Store.ACCEPTS = table.freeze({
	shelf = { shelf = true },
	fridge = { fridge = true, freezer = true },
	barista = { barista = true },
	bakery = { bakery = true },
	kitchen = { kitchen = true },
	rack = { rack = true },
	jewel = { jewel = true },
	demo = { demo = true },
	-- Ingredientes só entram em estação de receita (nenhum expositor é desse tipo).
	station = { station = true },
})
-- Estações de receita (açaiteria): o estoque fica em ml/g/un. dentro da
-- estação (shop.station[pid]) e o cliente pede por receita no balcão.
Store.STATIONS = table.freeze({
	acai_station = table.freeze({ menu = "acai" }),
	icecream_freezer = table.freeze({ menu = "icecream" }),
	acai_station_wood = table.freeze({ menu = "acai" }),
	bigacai_station = table.freeze({ menu = "acai" }),
	bigacai_kiosk = table.freeze({ menu = "acai" }),
	icecream_display = table.freeze({ menu = "icecream" }),
	griddle = table.freeze({ menu = "snack" }),
	kitchen_line = table.freeze({ menu = "dish" }),
})
-- Balcões de açaí: onde o atendente monta os copos.
Store.ACAI_STATIONS = table.freeze({
	acai_station = true,
	acai_station_wood = true,
	bigacai_station = true,
	bigacai_kiosk = true,
})
-- Quiosque: o atendente fica dentro (x, z a partir do centro; frente = +z).
Store.STATION_POSTS = table.freeze({ bigacai_kiosk = table.freeze({ 0, -0.6 }) })
-- Atendente no balcão: soma à chance de cada complemento do pedido.
Store.ATTENDANT_EXTRA = 0.25
-- Chance de o cliente aceitar a sugestão do próximo produto mais caro.
Store.ATTENDANT_UPGRADE = 0.65
-- Quanto cabe de cada ingrediente numa estação (ml, g ou copos).
Store.STATION_CAP = table.freeze({
	acai = 8000,
	cream = 3000,
	cup_300 = 100,
	cup_500 = 100,
	cup_700 = 100,
	granola = 2000,
	banana = 2000,
	condensed = 2000,
	pacoca = 2000,
	-- Sorveteria
	icecream = 20000,
	cone = 150,
	icecup = 150,
	syrup = 3000,
	sprinkles = 2000,
	nuts = 2000,
	-- Lanchonete
	bun = 120,
	hotdog_bun = 120,
	patty = 80,
	cheese = 160,
	sausage = 80,
	lettuce = 2000,
	tomato = 3000,
	sauce = 3000,
	bacon = 2000,
	potato = 2000,
	-- Restaurante
	plate = 150,
	rice = 20000,
	beans = 10000,
	beef = 60,
	chicken = 60,
	pasta = 10000,
	sugo = 5000,
	greens = 3000,
	farofa = 2000,
	parmesan = 1000,
	-- Açaiteria completa: copos, sabores e complementos
	cup_150 = 100,
	cup_400 = 100,
	cup_1000 = 100,
	cream_banana = 3000,
	cream_strawberry = 3000,
	cream_passion = 3000,
	cream_cupuacu = 3000,
	cream_milk = 3000,
	cream_choco = 3000,
	cream_pacoca = 3000,
	cream_special = 3000,
	strawberry = 2000,
	milk_powder = 2000,
	peanut = 2000,
	cereal = 2000,
	marshmallow = 2000,
	gummies = 2000,
	choco_balls = 2000,
	hazelnut = 2000,
	syrup_strawberry = 3000,
	syrup_caramel = 3000,
	confetti = 2000,
	rice_flakes = 2000,
	color_cereal = 2000,
})
-- Chance de o cliente pedir um adicional (20 g) no copo.
Store.RECIPE_EXTRA_CHANCE = 0.6
-- Chance de cada complemento a mais, onde o copo aceita vários.
Store.RECIPE_MORE_CHANCE = 0.35
-- Chance de pedir sem um ingrediente removível (sem tomate, sem calda...).
Store.RECIPE_REMOVE_CHANCE = 0.15
-- Salão do restaurante: lugares por mesa. Quem compra prato (dine) come
-- sentado EAT_TIME segundos; depois a mesa fica suja até alguém limpar.
Store.TABLES = table.freeze({ table = 4, bigacai_table = 4 })
-- Açaí só ocupa mesa com a loja até esta fração do limite de clientes.
Store.SIT_MAX_LOAD = 0.6
-- Etiqueta da estação que está montando um copo (CupController).
Store.CUP_TAG = "EmpireCupStation"
Store.EAT_TIME = 20
-- Moda: provadores (um cliente por vez), tempo experimentando e chance de
-- levar cada peça provada (a devolvida volta à arara).
Store.FITTING = table.freeze({ fitting_room = true, fitting_room_modern = true })
Store.FIT_TIME = 15
Store.FIT_KEEP_CHANCE = 0.7
-- Eletrônicos: chance de levar cada acessório junto (película, capa).
Store.ADDON_CHANCE = 0.4
-- Cinema: tela e fileiras de cadeiras (cadeiras por fileira); um grupo
-- chega a cada CINEMA_GROUP_SECONDS durante a venda.
Store.CINEMA_SCREENS = table.freeze({ cinema_screen = true })
Store.CINEMA_ROWS = table.freeze({ cinema_seats = 6 })
Store.CINEMA_GROUP_SECONDS = 8
-- Hotel: quartos (capacidade) e ritmo dos hóspedes.
Store.HOTEL_ROOMS = table.freeze({
	hotel_room_single = 1,
	hotel_room_double = 2,
	hotel_suite = 4,
	hotel_room_single_wood = 1,
	hotel_room_double_modern = 2,
	hotel_suite_royal = 4,
})
Store.HOTEL_GUEST_SECONDS = 25
-- Academia: aparelhos (um aluno por vez) e armários (lotação).
Store.GYM_MACHINES = table.freeze({ treadmill = true, exercise_bike = true, weight_bench = true })
Store.GYM_LOCKERS = table.freeze({ locker_bank = true })
Store.GYM_VISIT_SECONDS = 12
-- Oficina: boxes de serviço e ritmo dos clientes com carro.
Store.WORKSHOP_BAYS = table.freeze({
	service_bay = true,
	service_bay_scissor = true,
	service_bay_wash = true,
})
Store.WORKSHOP_VISIT_SECONDS = 30
Store.WORKSHOP_ACCEPT_CHANCE = 0.85
Store.WORKSHOP_MAX_ORDERS = 6
-- Concessionária: vagas de exposição e ritmo dos compradores fictícios.
Store.DEALER_SPOTS = table.freeze({
	car_showcase = true,
	car_showcase_premium = true,
	car_showcase_lot = true,
})
-- Onde cada função trabalha: sem um desses itens no terreno, contratar é
-- recusado (QA de tela 0as: o funcionário ficava parado na calçada).
-- Finanças: para qual negócio vai o salário de cada função (as outras são
-- do negócio principal: caixa, estoquista, repositor, faxineiro).
Store.STAFF_BUSINESS = table.freeze({
	receptionist = "hotel",
	seller = "dealer",
	boxoffice = "cinema",
	drivethru = "snack",
	attendant = "fuel",
	stationmanager = "fuel",
	mechanic = "workshop",
	baker = "bakery",
	cupmaker = "acai",
} :: { [string]: string })
Store.STAFF_NEEDS = table.freeze({
	receptionist = Store.HOTEL_ROOMS,
	seller = Store.DEALER_SPOTS,
	boxoffice = Store.CINEMA_SCREENS,
	drivethru = { drive_window = true },
	attendant = { gas_pump = true },
	stationmanager = { fuel_tank = true, ethanol_tank = true, diesel_tank = true },
	mechanic = Store.WORKSHOP_BAYS,
	baker = Bakery.OVENS,
	cupmaker = Store.ACAI_STATIONS,
} :: { [string]: { [string]: any } })
Store.DEALER_VISIT_SECONDS = 40
Store.DEALER_LOOK_SECONDS = 10
Store.DEALER_TEST_SECONDS = 25
Store.DEALER_BUY_CHANCE = 0.55
-- Shopping: unidades alugáveis (área em células) e totem de diretório.
Store.MALL_UNITS = table.freeze({
	mall_store = 9,
	mall_kiosk = 4,
	office_room = 9,
	office_booth = 4,
})
-- Salas de escritório: mesmas regras de aluguel, com empresas no lugar de lojas.
Store.OFFICE_UNITS = table.freeze({ office_room = true, office_booth = true })
Store.DIRECTORY = table.freeze({ directory_totem = true })
-- Peças de área comum do shopping (MallLogic.common): item -> tipo.
Store.MALL_COMMON = table.freeze({
	bench = "seat",
	garden_seat = "seat",
	sofa = "seat",
	sofa_three = "seat",
	picnic_table = "seat",
	parasol_table = "seat",
	trash_bin = "bin",
	recycling_bins = "bin",
	plant = "green",
	plant_big = "green",
	planter = "green",
	planter_box = "green",
	palm_tree = "green",
	flower_bed = "green",
	hedge = "green",
	vertical_garden = "green",
	hanging_plant = "green",
	bonsai_table = "green",
	restroom = "restroom",
	directory_totem = "info",
	info_board = "info",
	fountain = "water",
	wall_fountain = "water",
	drinking_fountain = "water",
}) :: { [string]: string }
-- Banco fictício: terminais e guichês; um cliente do banco a cada
-- BANK_VISIT_SECONDS (com a empresa aberta). Valores em $ inteiros.
Store.ATMS = table.freeze({ atm = true })
Store.TELLERS =
	table.freeze({ bank_teller = true, bank_teller_marble = true, bank_teller_modern = true })
-- Onde o cliente do guichê espera sentado (2 lugares por peça).
Store.WAIT_SEATS = table.freeze({ bench = true, garden_seat = true, sofa = true })
Store.BANK_VISIT_SECONDS = 12
Store.BANK_DEPOSIT_MIN = 100
Store.BANK_DEPOSIT_MAX = 1500
Store.BANK_REFILL = 5000
-- Carro-forte: a cada BANK_CIT_SECONDS repõe sozinho os terminais baixos
-- (BankLogic.transportPlan) com dinheiro do cofre, cobrando BANK_CIT_FEE da
-- empresa "bank" antes. Sem saldo para a taxa, não passa.
Store.BANK_CIT_SECONDS = 180
Store.BANK_CIT_FEE = 150
-- Segundos a mais no balcão por item preparado na hora (café).
Store.PREP_PER_UNIT = 2
-- Quem comprou prato para comer aceita esperar mais na fila (x da paciência).
Store.DINE_PATIENCE = 2

-- Escadas que levam clientes e funcionários ao andar de cima (o elevador
-- serve só o jogador). Um expositor num andar sem escada até ele não vende.
-- A escada rolante também leva ao andar de cima (shopping demonstrativo).
Store.STAIRS =
	table.freeze({ stairs = true, stairs_wood = true, stairs_open = true, escalator = true })

-- Itens que contam como caixa (pista de atendimento) e como porta de entrada.
Store.CHECKOUTS = table.freeze({
	checkout = true,
	counter = true,
	counter_wood = true,
	counter_marble = true,
	counter_glass = true,
	self_checkout = true,
	self_kiosk = true,
})
-- Autoatendimento: pista que funciona sem funcionário. O que pesa contra é o
-- preço de compra, a demora e o que ela não aceita.
--   units  máximo de unidades por cliente; pace x do tempo do caixa;
--   goods  "packed" = só mercadoria de prateleira; "food" = só comida feita
--          na hora; prep = parte do preparo que segura o totem (a cozinha
--          adianta o pedido enquanto o cliente paga).
Store.SELF_CHECKOUTS = table.freeze({
	self_checkout = table.freeze({ units = 6, pace = 1.6, goods = "packed", prep = 1 }),
	self_kiosk = table.freeze({ units = 12, pace = 1.3, goods = "food", prep = 0.5 }),
})
Store.DOORS = table.freeze({
	wall_door = true,
	wall_door_double = true,
	wall_door_triple = true,
	wall_door_brick = true,
	wall_arch = true,
	wall_arch_wide = true,
})

-- Clientes por minuto: base + por produto diferente exposto, vezes a nota.
Store.BASE_ARRIVALS_PER_MIN = 3
Store.ARRIVALS_PER_PRODUCT = 0.6
Store.MAX_ARRIVALS_PER_MIN = 12
Store.MAX_CUSTOMERS = 12 -- ao mesmo tempo dentro de uma loja
-- Diretriz das vagas: clientes = 3 + 5 por vaga operante (teto 200). Fica
-- desligada até a medição de desempenho e os defeitos do QA fecharem; o
-- jogo normal segue com MAX_CUSTOMERS.
Store.SPOT_CAPACITY = false
-- C2 (docs/CROWD_SCALE_PLAN.md): clientes só-dados no servidor, desenhados
-- no aparelho com níveis de detalhe. Desligado no jogo normal até a medição;
-- o Modo de teste liga pelo painel ("Bonecos no aparelho").
Store.CROWD_ON_DEVICE = false
Store.QUEUE_PER_CHECKOUT = 5 -- fila máxima por caixa
-- Teste de 30 min: com tantos compradores a caminho do caixa (fila mais
-- quem ainda escolhe) quanto ENTRY_GATE x fila máxima, ninguém novo entra.
Store.ENTRY_GATE = 1.6
-- Teste de tela (cd96aa0): fila lenta era o maior motivo. Cada caixa aceita
-- na fila só quem ele atende em QUEUE_WAIT_SHARE da paciência, no ritmo
-- medido do balcão (ShopLogic: serviceAvg).
Store.QUEUE_WAIT_SHARE = 0.6
Store.QUEUE_PATIENCE = 60 -- segundos na fila até desistir

-- Tempos (segundos) de cada etapa do cliente.
Store.WALK_IN = 8
Store.SHOP_PER_WANT = 3
Store.PAY_BASE = 3
Store.PAY_PER_UNIT = 0.4
Store.WALK_OUT = 6

-- Quanto cada cliente leva de um produto desejado.
Store.MIN_UNITS = 1
Store.MAX_UNITS = 3
Store.MAX_WANTS = 3
Store.WANT_UNSTOCKED_CHANCE = 0.15 -- procura algo que a loja não expõe
Store.IMPULSE_CHANCE = 0.5 -- sem achar o que queria, leva outra coisa exposta
-- Perfis de visitante (13.5), por peso: quem vem com lista, quem só olha
-- (compra só por impulso; nunca há compra garantida), retirada rápida (um
-- item, metade da paciência na fila) e cliente habitual (paciência 1,5×).
Store.VISITORS = table.freeze({
	{ kind = "list", weight = 5 },
	{ kind = "browse", weight = 1 },
	{ kind = "quick", weight = 1 },
	{ kind = "regular", weight = 1 },
})

-- Nota: média móvel das últimas RATING_WINDOW avaliações (1 a 5 estrelas).
Store.RATING_WINDOW = 50
Store.SLOW_QUEUE_SECONDS = 25 -- espera acima disso tira 1 estrela

-- Custos de funcionamento (ralo contínuo, GDD "Torneiras e ralos"): cobrados
-- do caixa da loja a cada minuto com a loja ABERTA. Sem caixa, a loja fecha.
Store.OPEN_COST_BASE_PER_MIN = 4 -- IPTU e energia
Store.OPEN_COST_PER_DISPLAY_PER_MIN = 1 -- manutenção por expositor

-- Hortifrúti: perde 10% das unidades expostas a cada perishMinutes.
Store.PERISH_FRACTION = 0.1

-- XP da loja por venda e por nível (GDD: 100 * n^1,6).
Store.XP_PER_SALE = 5
Store.XP_PER_UNIT = 1
Store.MAX_LEVEL = 50
Store.ARRIVALS_PER_LEVEL = 0.05 -- +5% de clientes por nível acima do 1

-- Preço por produto: ajuste em % sobre o preço de referência (GDD, Minimercado).
Store.PRICE_MIN_PCT = -20
Store.PRICE_MAX_PCT = 40
Store.PRICE_STEP_PCT = 5
-- Acima do preço de referência, cada 1% tira 1,4% da chance de compra (até 30%).
Store.PRICE_SENSITIVITY = 1.4
Store.MIN_BUY_CHANCE = 0.3
-- Desconto traz mais gente: cada 1% de desconto médio = +1% de chegadas.
Store.DISCOUNT_ARRIVAL_BONUS = 1
-- Preço acima disso (%) tira 1 estrela.
Store.EXPENSIVE_PCT = 25

-- Funcionários (NPCs visíveis). Salário por minuto, sai do saldo enquanto o
-- dono está no jogo. seconds = tempo de uma viagem (uma caixa).
-- Caixa: cada um atende um caixa. Sem funcionário, o caixa só atende com o
-- dono parado perto dele (CASHIER_REACH).
-- Caixas que o repositor leva por viagem (carrinho), até encher o expositor.
Store.RESTOCK_CART_BOXES = 4
Store.STAFF = table.freeze({
	cashier = table.freeze({ salary = 6, max = 6, icon = "💵" }),
	stocker = table.freeze({ salary = 5, max = 3, seconds = 7, icon = "📦" }),
	restocker = table.freeze({ salary = 5, max = 3, seconds = 9, icon = "🛒" }),
	cleaner = table.freeze({ salary = 4, max = 3, seconds = 5, icon = "🧹" }),
	-- Oficina (segmentos parte 2): fica no box e acelera o serviço.
	mechanic = table.freeze({ salary = 7, max = 3, icon = "🔧" }),
	-- Hotel, concessionária e cinema funcionam sem equipe; a equipe melhora
	-- o atendimento (mais hóspedes, mais vendas fechadas, fila mais rápida).
	receptionist = table.freeze({ salary = 6, max = 2, icon = "🔑" }),
	seller = table.freeze({ salary = 8, max = 2, icon = "🚗" }),
	boxoffice = table.freeze({ salary = 5, max = 2, icon = "🎬" }),
	-- Drive-thru: sem ninguém na janela ele não abre (Config/DriveThru).
	drivethru = table.freeze({ salary = 6, max = 1, icon = "🍔" }),
	-- Frentista: o posto funciona sem ele, com menos carros (docs/FUEL.md).
	attendant = table.freeze({ salary = 4, max = 1, icon = "⛽" }),
	-- Gerente do posto: compra o combustível sozinho (docs/FUEL.md).
	stationmanager = table.freeze({ salary = 2, max = 1, icon = "📋" }),
	-- Padaria: põe a fornada no forno e leva a pronta para a vitrine.
	baker = table.freeze({ salary = 7, max = 3, seconds = 6, icon = "🍞" }),
	-- Açaiteria: fica atrás do balcão i e monta os copos. O balcão funciona sem
	-- ele (o copo se monta sozinho); com ele saem mais complementos.
	cupmaker = table.freeze({ salary = 5, max = 3, icon = "🥤" }),
})
Store.STAFF_ROLES = table.freeze({
	"cashier",
	"stocker",
	"restocker",
	"cleaner",
	"mechanic",
	"receptionist",
	"seller",
	"boxoffice",
	"drivethru",
	"attendant",
	"baker",
	"cupmaker",
	"stationmanager",
})
-- Diretriz 2027-01-01 ("tudo por categorias"): funções agrupadas no painel
-- da equipe. Toda função de STAFF_ROLES está em exatamente uma categoria.
Store.STAFF_CATEGORIES = table.freeze({
	table.freeze({
		id = "service",
		icon = "💵",
		roles = table.freeze({
			"cashier",
			"drivethru",
			"attendant",
			"boxoffice",
			"receptionist",
			"seller",
		}),
	}),
	table.freeze({
		id = "stock",
		icon = "📦",
		roles = table.freeze({ "stocker", "restocker", "stationmanager" }),
	}),
	table.freeze({
		id = "production",
		icon = "🍞",
		roles = table.freeze({ "baker", "cupmaker" }),
	}),
	table.freeze({ id = "upkeep", icon = "🔧", roles = table.freeze({ "cleaner", "mechanic" }) }),
})
-- Box com mecânico anda MECHANIC_SPEED vezes mais rápido.
Store.MECHANIC_SPEED = 1.5
-- Cada recepcionista: hóspedes chegam 25% mais vezes.
Store.RECEPTION_RATE = 0.25
-- Cada vendedor: +15 pontos na chance de fechar a venda (teto 95%).
Store.SELLER_BONUS = 0.15
-- Cada bilheteiro: grupos chegam 25% mais vezes; com bilheteria, quase
-- ninguém desiste de pagar a reserva.
Store.BOXOFFICE_RATE = 0.25
Store.BOXOFFICE_PAY = 0.97
Store.CASHIER_REACH = 10

return table.freeze(Store)
