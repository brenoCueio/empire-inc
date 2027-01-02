--!nocheck
--[[
	Teste de integração do SERVIDOR (fumaça), rodando fora do Roblox com Lune.

	Carrega o place gerado pelo Rojo (build/EmpireInc.rbxl), executa o
	Main.server real com TODOS os serviços reais e simula jogadores:
	entrar, receber o território, comprar parcelas e andares, construir,
	pintar, vender, usar elevador, sair, voltar em OUTRO servidor e conferir
	que tudo persistiu (dinheiro, parcelas, andares e construções).

	O que é simulado (mock): Players/Player/personagem, RemoteEvents,
	DataStoreService (memória com ida e volta em JSON), HttpService,
	RunService, MarketplaceService. O mundo (cidade, terrenos, placas) usa
	instâncias reais do @lune/roblox.

	Uso: rojo build default.project.json -o build/EmpireInc.rbxl
	     lune run tests/integration/ServerSmoke
]]

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local task = require("@lune/task")
local MissionList = require("../../src/shared/Config/Missions").LIST

local PLACE_FILE = "build/EmpireInc.rbxl"

-- ---------------------------------------------------------------- Signal

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ _handlers = {} }, Signal)
end

function Signal:Connect(fn)
	local entry = { fn = fn, connected = true }
	table.insert(self._handlers, entry)
	return {
		Connected = true,
		Disconnect = function()
			entry.connected = false
		end,
	}
end

function Signal:Once(fn)
	local conn
	conn = self:Connect(function(...)
		conn.Disconnect()
		fn(...)
	end)
	return conn
end

function Signal:Fire(...)
	for _, entry in table.clone(self._handlers) do
		if entry.connected then
			task.spawn(entry.fn, ...)
		end
	end
end

-- ---------------------------------------------------------------- DataStore em memória

local function newDataStoreService()
	local stores = {}
	local service = { calls = 0 }
	function service:GetDataStore(name)
		local data = stores[name]
		if not data then
			data = {}
			stores[name] = data
		end
		local store = {}
		function store:GetAsync(key)
			service.calls += 1
			local raw = data[key]
			return raw and serde.decode("json", raw) or nil
		end
		function store:UpdateAsync(key, transform)
			service.calls += 1
			if service.latency then
				task.wait(service.latency) -- DataStore lento (servidor real)
			end
			local raw = data[key]
			local old = raw and serde.decode("json", raw) or nil
			local new = transform(old)
			if new == nil then
				return old
			end
			data[key] = serde.encode("json", new)
			return serde.decode("json", data[key])
		end
		return store
	end
	function service:peek(name, key)
		local raw = stores[name] and stores[name][key]
		return raw and serde.decode("json", raw) or nil
	end
	return service
end

-- ---------------------------------------------------------------- RemoteEvent simulado

local function newRemote()
	local remote = {
		ClassName = "RemoteEvent",
		Name = "RemoteEvent",
		Parent = nil,
		OnServerEvent = Signal.new(),
		sent = {}, -- [player] = { {args...}, ... }
	}
	function remote:FireClient(player, ...)
		local list = self.sent[player]
		if not list then
			list = {}
			self.sent[player] = list
		end
		table.insert(list, table.pack(...))
	end
	function remote:FireAllClients(...)
		table.insert(self.sent, table.pack(...))
	end
	function remote:last(player)
		local list = self.sent[player]
		return list and list[#list]
	end
	return remote
end

-- ---------------------------------------------------------------- Personagem e jogador

local function newRoot(position)
	local state = { CFrame = roblox.CFrame.new(position) }
	return setmetatable({ Name = "HumanoidRootPart" }, {
		__index = function(_, key)
			if key == "CFrame" then
				return state.CFrame
			elseif key == "Position" then
				return state.CFrame.Position
			end
			return nil
		end,
		__newindex = function(_, key, value)
			assert(key == "CFrame", `propriedade não simulada: {key}`)
			state.CFrame = value
		end,
	})
end

local function newCharacter(position)
	local root = newRoot(position)
	return {
		Name = "Character",
		root = root,
		FindFirstChild = function(_, name)
			return if name == "HumanoidRootPart" then root else nil
		end,
	}
end

local function newPlayer(players, userId, name, locale)
	local player = {
		UserId = userId,
		Name = name,
		DisplayName = name,
		LocaleId = locale or "pt-br",
		Parent = players,
		Character = nil,
		CharacterAdded = Signal.new(),
		kicked = nil,
	}
	function player:Kick(message)
		self.kicked = message or ""
	end
	function player:spawn(position)
		self.Character = newCharacter(position)
		self.CharacterAdded:Fire(self.Character)
	end
	return setmetatable(player, {
		__tostring = function()
			return name
		end,
	})
end

local function newPlayers()
	local list = {}
	local players = {
		PlayerAdded = Signal.new(),
		PlayerRemoving = Signal.new(),
	}
	function players:GetPlayers()
		return table.clone(list)
	end
	function players:GetPlayerByUserId(userId)
		for _, p in list do
			if p.UserId == userId then
				return p
			end
		end
		return nil
	end
	function players:add(userId, name, locale)
		local p = newPlayer(self, userId, name, locale)
		table.insert(list, p)
		self.PlayerAdded:Fire(p)
		return p
	end
	function players:remove(p)
		local index = table.find(list, p)
		if index then
			table.remove(list, index)
		end
		self.PlayerRemoving:Fire(p)
		p.Parent = nil
	end
	return players
end

-- ---------------------------------------------------------------- Servidor

local guidCounter = 0
local function newGuid()
	guidCounter += 1
	return string.format("00000000-0000-4000-8000-%012d", guidCounter)
end

local function bootServer(dataStores, jobId)
	local place = roblox.deserializePlace(fs.readFile(PLACE_FILE))
	-- O Lune não implementa Terrain:FillCylinder; o relevo tem teste próprio
	-- (CitySpec). Sem Terrain, o WorldService pula essa etapa.
	local terrain = place:GetService("Workspace"):FindFirstChildOfClass("Terrain")
	if terrain then
		terrain.Parent = nil
	end
	local function realService(name)
		return place:FindFirstChildOfClass(name) or place:GetService(name)
	end

	local players = newPlayers()
	local warnings = {}
	local bindToClose = {}
	local services = {
		Players = players,
		DataStoreService = dataStores,
		HttpService = {
			GenerateGUID = function(_, wrap)
				local id = newGuid()
				return if wrap then `\{{id}\}` else id
			end,
		},
		RunService = {
			IsStudio = function()
				return true
			end,
			IsServer = function()
				return true
			end,
		},
		MarketplaceService = {
			ProcessReceipt = nil,
			PromptGamePassPurchaseFinished = Signal.new(),
			UserOwnsGamePassAsync = function()
				return false
			end,
		},
	}
	local game = {
		PlaceId = 0,
		JobId = jobId,
		GetService = function(_, name)
			return services[name] or realService(name)
		end,
		BindToClose = function(_, fn)
			table.insert(bindToClose, fn)
		end,
	}

	local InstanceProxy = {
		new = function(className, parent)
			if className == "RemoteEvent" then
				local remote = newRemote()
				remote.Parent = parent
				return remote
			end
			return roblox.Instance.new(className, parent)
		end,
	}

	local cache = {}
	local env
	local function requireModule(moduleScript)
		local cached = cache[moduleScript]
		if cached ~= nil then
			return cached.value
		end
		assert(moduleScript.ClassName == "ModuleScript", `require de algo que não é ModuleScript`)
		local chunk = luau.load(moduleScript.Source, {
			debugName = moduleScript:GetFullName(),
			environment = env(moduleScript),
		})
		local value = chunk()
		cache[moduleScript] = { value = value }
		return value
	end

	function env(scriptInstance)
		return {
			game = game,
			workspace = realService("Workspace"),
			script = scriptInstance,
			require = requireModule,
			task = task,
			warn = function(...)
				local parts = {}
				for i = 1, select("#", ...) do
					table.insert(parts, tostring((select(i, ...))))
				end
				table.insert(warnings, table.concat(parts, " "))
			end,
			print = function() end,
			Instance = InstanceProxy,
			Vector3 = roblox.Vector3,
			Vector2 = roblox.Vector2,
			CFrame = roblox.CFrame,
			Color3 = roblox.Color3,
			UDim = roblox.UDim,
			UDim2 = roblox.UDim2,
			Enum = roblox.Enum,
			Font = roblox.Font,
			ColorSequence = roblox.ColorSequence,
			ColorSequenceKeypoint = roblox.ColorSequenceKeypoint,
			NumberSequence = roblox.NumberSequence,
			NumberRange = roblox.NumberRange,
			BrickColor = roblox.BrickColor,
			typeof = function(value)
				if type(value) == "table" and value.UserId then
					return "Instance"
				end
				return typeof(value)
			end,
		}
	end

	local sss = realService("ServerScriptService")
	local main = sss.Server.Main
	local chunk = luau.load(main.Source, { debugName = "Main.server", environment = env(main) })
	chunk()

	local net = requireModule(sss.Server.Services.NetService)
	local server = {
		place = place,
		players = players,
		warnings = warnings,
		require = requireModule,
		services = sss.Server.Services,
		workspace = realService("Workspace"),
	}
	function server:service(name)
		return requireModule(self.services[name])
	end
	function server:world(name)
		return requireModule(self.services.ShopService.Parent.Parent.World[name])
	end
	function server:remote(name)
		return net.get(name)
	end
	function server:fire(player, remoteName, ...)
		self:remote(remoteName).OnServerEvent:Fire(player, ...)
	end
	function server:shutdown()
		for _, fn in bindToClose do
			fn()
		end
	end
	return server
end

-- ---------------------------------------------------------------- Asserções

local failures = 0
local passed = 0
local function check(cond, label)
	if cond then
		passed += 1
		print(`  ok   {label}`)
	else
		failures += 1
		print(`  FALHA {label}`)
	end
end

local function waitFor(predicate, timeout, label)
	local waited = 0
	while not predicate() do
		if waited >= timeout then
			check(false, `tempo esgotado esperando: {label}`)
			return false
		end
		waited += task.wait(0.05)
	end
	return true
end

local function notifications(server, player)
	local list = server:remote("Notify").sent[player] or {}
	local keys = {}
	for _, args in list do
		table.insert(keys, args[1])
	end
	return keys
end

-- ---------------------------------------------------------------- Cenário

local function lastNotify(server, player)
	local list = server:remote("Notify").sent[player] or {}
	-- Efeitos (sino do forno, moedas) chegam pelo mesmo remote e não são avisos.
	for i = #list, 1, -1 do
		if string.sub(tostring(list[i][1]), 1, 3) ~= "fx." then
			return list[i]
		end
	end
	return {}
end

local function lastState(server, player)
	local last = server:remote("StateSync"):last(player)
	return last and last[1]
end

local function itemCount(folder)
	return folder and #folder:GetChildren() or 0
end

local dataStores = newDataStoreService()

print("Servidor A: inicialização")
local A = bootServer(dataStores, "job-A")
local city = A.workspace:FindFirstChild("City")
check(city ~= nil, "a Empire City foi construída no Workspace")
check(A.workspace:FindFirstChild("Baseplate") == nil, "a Baseplate padrão foi removida")
local territories = city and city:FindFirstChild("Territories")
check(territories ~= nil and #territories:GetChildren() == 10, "10 territórios criados")
local status = A.place:GetService("ReplicatedStorage"):FindFirstChild("CityStatus")
check(
	status ~= nil and status:GetAttribute("T1") == "",
	"CityStatus replica os donos (vazio no início)"
)

local DataService = A:service("DataService")
local WorldService = A:service("WorldService")
local EstateService = A:service("EstateService")
check(DataService.environment == "dev", "ambiente resolvido como dev")

print("Ana entra e recebe um território")
local p1 = A.players:add(101, "Ana", "pt-br")
p1:spawn(roblox.Vector3.new(0, 5, 0))
waitFor(function()
	return DataService.getProfile(p1) ~= nil and EstateService.territoryId(p1) ~= nil
end, 5, "perfil e território de Ana")
local profile = DataService.getProfile(p1)
local estate = profile and profile.estate
check(profile and profile.schemaVersion == 11, "perfil novo na versão 11")
check(profile and profile.tutorial.step == "welcome", "tutorial começa em welcome")
local tid = EstateService.territoryId(p1)
check(tid == "T1", "Ana ficou com o território T1")
local t1 = territories:FindFirstChild("T1")
check(
	t1:GetAttribute("OwnerUserId") == 101 and t1:GetAttribute("OwnerName") == "Ana",
	"placa: dona é Ana"
)
check(status:GetAttribute("T1") == "Ana", "CityStatus: T1 = Ana")
local center = t1.Parcels:FindFirstChild("P2_0")
check(center:GetAttribute("Owned") == true, "parcela inicial (frente) é dela e fica pavimentada")
check(
	t1.Parcels:FindFirstChild("P2_1"):GetAttribute("Owned") == false,
	"parcela vizinha continua gramado"
)
local entrance = WorldService.entrance("T1")
waitFor(function()
	return (p1.Character.root.Position - entrance.Position).Magnitude < 0.01
end, 2, "Ana no território")
check(
	(p1.Character.root.Position - entrance.Position).Magnitude < 0.01,
	"Ana foi levada ao território"
)

waitFor(function()
	local st = lastState(A, p1)
	return st and st.estate ~= nil
end, 3, "StateSync com território")
local st = lastState(A, p1)
check(st and st.personalCash == 5000, "estado inicial: $5.000")
check(st and st.estate.territoryId == "T1" and #st.estate.parcels == 1, "estado: T1 com 1 parcela")
check(st and st.estate.nextParcelPrice == 7500, "estado: próxima parcela por $7.500")
check(
	st and st.estate.nextFloorNumber == 2 and st.estate.nextFloorPrice == 15000,
	"estado: andar 2 por $15.000"
)

print("Argumentos forjados são ignorados e sinalizados")
A:fire(p1, "BuyParcel", "2", 1)
A:fire(p1, "BuyParcel", 9, 9)
A:fire(p1, "PlaceItem", "wall", 40.5, 40, 0, 0)
A:fire(p1, "PlaceItem", "wall", 40, 40, 0, 0, 99)
A:fire(p1, "RemoveItem", "../p1")
task.wait(0.1)
check(A:service("SecurityService").suspicionOf(p1) >= 5, "5 chamadas inválidas sinalizadas")
check(next(estate.layout) == nil and estate.cashBought == 0, "nada mudou no território")

print("Comprar parcela sem saldo")
task.wait(3.1)
A:fire(p1, "BuyParcel", 2, 1)
task.wait(0.1)
local n = lastNotify(A, p1)
check(
	n[1] == "notify.estate.insufficient_funds" and n[2] and n[2].price == 7500,
	"sem saldo: avisa o preço"
)
check(not estate.parcels["2,1"], "parcela não foi entregue")

print("DevTools: +$100.000 (Studio/dev)")
A:fire(p1, "DevCommand", "addCash", 100000)
task.wait(0.1)
check(profile.personal.cash == 105000, "saldo = $105.000")

print("Parcela na diagonal é bloqueada; vizinha é vendida")
task.wait(1.1)
A:fire(p1, "BuyParcel", 1, 1)
task.wait(0.1)
check(lastNotify(A, p1)[1] == "notify.estate.not_adjacent", "diagonal sem vizinha: recusada")
task.wait(1.1)
A:fire(p1, "BuyParcel", 0, 0)
task.wait(0.1)
check(lastNotify(A, p1)[1] == "notify.estate.premium_only", "anel externo: só por Game Pass")
task.wait(1.1)
A:fire(p1, "BuyParcel", 2, 1)
task.wait(0.1)
check(estate.parcels["2,1"] == true and estate.cashBought == 1, "parcela 2,1 comprada")
check(profile.personal.cash == 97500, "cobrado $7.500")
check(
	t1.Parcels:FindFirstChild("P2_1"):GetAttribute("Owned") == true,
	"parcela 2,1 pavimentada no mundo"
)
task.wait(1.1)
A:fire(p1, "BuyParcel", 2, 1)
task.wait(0.1)
check(
	lastNotify(A, p1)[1] == "notify.estate.owned" and profile.personal.cash == 97500,
	"comprar de novo não cobra"
)

print("Andar 2")
A:fire(p1, "BuyParcel", 1, 0, 7500) -- preço de antes da primeira compra
task.wait(0.1)
check(
	lastNotify(A, p1)[1] == "notify.estate.price_changed"
		and profile.personal.cash == 97500
		and not estate.parcels["1,0"],
	"preço antigo na confirmação: nada é cobrado"
)
A:fire(p1, "BuyFloor", 3)
task.wait(0.1)
check(estate.floors == 1 and profile.personal.cash == 97500, "andar fora de ordem: ignorado")
A:fire(p1, "BuyFloor", 2)
A:fire(p1, "BuyFloor", 2)
task.wait(0.1)
check(
	estate.floors == 2 and profile.personal.cash == 82500,
	"dois toques em Andar 2 compram só o andar 2, por $15.000"
)

print("Tutorial: welcome -> build")
A:fire(p1, "TutorialAck", "build") -- passo errado: ignorado
A:fire(p1, "TutorialAck", "welcome")
task.wait(0.1)
check(profile.tutorial.step == "build", "tutorial em build")

print("Construir")
local items = t1:FindFirstChild("Items")
local C = 40 -- primeira coluna (x) da parcela do meio
local Z = 20 -- primeira fileira (z) da parcela 2,1, comprada acima
A:fire(p1, "PlaceItem", "wall", C, Z, 0, 0)
task.wait(0.1)
check(estate.layout.p1 and estate.layout.p1.i == "wall", "parede salva no layout")
check(profile.personal.cash == 82440, "parede cobrada ($60)")
check(
	itemCount(items) == 1 and items:GetChildren()[1]:GetAttribute("Pid") == "p1",
	"parede aparece no mundo"
)
check(profile.tutorial.step == "brand", "primeira construção leva ao passo da marca")
A:fire(p1, "TutorialResume") -- só vale depois de pular: ignorado
A:fire(p1, "TutorialSkip")
task.wait(0.1)
check(profile.tutorial.step == "done" and profile.tutorial.skipped == true, "pular o tutorial")
A:fire(p1, "TutorialResume")
task.wait(0.1)
check(
	profile.tutorial.step == "brand" and profile.tutorial.skipped == nil,
	"retomar volta ao primeiro passo que falta"
)

A:fire(p1, "PlaceItem", "wall", C, Z, 0, 0)
task.wait(0.1)
check(lastNotify(A, p1)[1] == "notify.build.blocked", "mesmo lugar: bloqueado")
A:fire(p1, "PlaceItem", "wall", 0, 0, 0, 0)
task.wait(0.1)
check(lastNotify(A, p1)[1] == "notify.build.not_owned", "parcela não comprada: recusado")
A:fire(p1, "PlaceItem", "plant", C + 2, Z, 1, 0)
task.wait(0.1)
check(lastNotify(A, p1)[1] == "notify.build.no_support", "andar 2 sem piso: recusado")
A:fire(p1, "PlaceItem", "floor_slab", C + 2, Z, 1, 0)
A:fire(p1, "PlaceItem", "plant", C + 2, Z, 1, 0)
task.wait(0.1)
check(estate.layout.p2 ~= nil and estate.layout.p3 ~= nil, "piso no andar 2 e planta em cima")
A:fire(p1, "PlaceItem", "wall_window", C + 1, Z, 0, 1, 9, 7)
task.wait(0.1)
check(
	estate.layout.p4 and estate.layout.p4.c == 9 and estate.layout.p4.m == 7,
	"cor e material escolhidos são salvos"
)

print("Pintar, vender e apoio")
task.wait(1.1)
A:fire(p1, "PaintItem", "p1", 11, 5)
task.wait(0.1)
check(estate.layout.p1.c == 11 and estate.layout.p1.m == 5, "pintura salva")
A:fire(p1, "PaintAccent", "p1", 3)
task.wait(0.1)
check(
	estate.layout.p1.a == 3 and estate.layout.p1.c == 11,
	"cor de detalhe salva sem mudar a cor principal"
)
A:fire(p1, "PaintAccent", "p1", 999)
task.wait(0.1)
check(estate.layout.p1.a == 3, "cor de detalhe fora da paleta: recusada")
A:fire(p1, "ToggleFavorite", "wall")
A:fire(p1, "ToggleFavorite", "nao_existe")
task.wait(0.1)
check(
	profile.settings.favs
		and profile.settings.favs.wall == true
		and profile.settings.favs.nao_existe == nil,
	"favorito salvo no perfil (só itens do catálogo)"
)
A:fire(p1, "SaveSwatch", 3, 2)
A:fire(p1, "SaveSwatch", 5)
A:fire(p1, "SaveSwatch", 3, 2)
A:fire(p1, "SaveSwatch", 9999)
task.wait(0.1)
local sw = profile.settings.sw or {}
check(
	#sw == 2 and sw[1].c == 3 and sw[1].m == 2 and sw[2].c == 5,
	"cores salvas: sem repetir, mais recente primeiro, fora da paleta recusada"
)
A:fire(p1, "RemoveSwatch", 2)
task.wait(0.1)
check(#(profile.settings.sw or {}) == 1, "cor salva removida")
local cashBefore = profile.personal.cash
A:fire(p1, "RemoveItem", "p2")
task.wait(0.1)
check(
	lastNotify(A, p1)[1] == "notify.build.supports" and estate.layout.p2 ~= nil,
	"piso com planta em cima não sai"
)
A:fire(p1, "RemoveItem", "p3")
task.wait(0.1)
check(
	estate.layout.p3 == nil and profile.personal.cash == cashBefore + 60,
	"desfazer devolve o preço inteiro"
)
A:fire(p1, "RemoveItem", "p3")
task.wait(0.1)
check(profile.personal.cash == cashBefore + 60, "vender duas vezes não paga duas vezes")

print("Mover")
task.wait(1.1)
local cashBeforeMove = profile.personal.cash
A:fire(p1, "MoveItem", "p4", C + 6, Z + 6, 0, 0)
task.wait(0.1)
check(
	estate.layout.p4.x == C + 6 and estate.layout.p4.z == Z + 6 and estate.layout.p4.r == 0,
	"item movido no layout"
)
check(estate.layout.p4.c == 9 and estate.layout.p4.m == 7, "mover mantém cor e material")
check(profile.personal.cash == cashBeforeMove, "mover é grátis")
local movedModel = items:FindFirstChild("p4")
check(
	movedModel ~= nil and movedModel:GetAttribute("X") == C + 6,
	"modelo redesenhado no lugar novo"
)
A:fire(p1, "MoveItem", "p4", C, Z, 0, 0)
task.wait(0.1)
check(
	lastNotify(A, p1)[1] == "notify.build.blocked" and estate.layout.p4.x == C + 6,
	"mover para cima de outro: recusado"
)
A:fire(p1, "MoveItem", "p4", 0, 0, 0, 0)
task.wait(0.1)
check(
	lastNotify(A, p1)[1] == "notify.build.not_owned",
	"mover para parcela não comprada: recusado"
)
A:fire(p1, "MoveItem", "p4", C + 7, Z + 6, 0, 0, "extra")
task.wait(0.1)
check(estate.layout.p4.x == C + 6, "MoveItem com argumento a mais é ignorado")

print("Trocar parede por janela")
task.wait(1.1)
local function pidAt(x: number, z: number, id: string): string?
	for pid, e in estate.layout do
		if e.i == id and e.x == x and e.z == z then
			return pid
		end
	end
	return nil
end
A:fire(p1, "PlaceItem", "wall", C + 3, Z + 12, 0, 0)
A:fire(p1, "PlaceItem", "wall", C + 4, Z + 12, 0, 0)
task.wait(0.1)
local wa, wb = pidAt(C + 3, Z + 12, "wall"), pidAt(C + 4, Z + 12, "wall")
check(wa ~= nil and wb ~= nil, "duas paredes para trocar")
task.wait(1.1)
local cashBeforeSwap = profile.personal.cash
A:fire(p1, "PlaceItem", "wall_window_double", C + 3, Z + 12, 0, 0)
task.wait(0.1)
check(lastNotify(A, p1)[1] == "notify.build.replaced", "parede trocada por janela")
check(
	pidAt(C + 3, Z + 12, "wall_window_double") ~= nil
		and estate.layout[wa :: string] == nil
		and estate.layout[wb :: string] == nil,
	"janela no lugar das paredes"
)
check(profile.personal.cash == cashBeforeSwap - 80, "troca cobra só a diferença ($80)")
check(
	items:FindFirstChild(wa :: string) == nil and items:FindFirstChild(wb :: string) == nil,
	"paredes antigas somem do mundo"
)
task.wait(1.1)
local windowPid = pidAt(C + 3, Z + 12, "wall_window_double") :: string
local cashBeforeUndo = profile.personal.cash
A:fire(p1, "RemoveItem", windowPid)
task.wait(0.1)
check(
	estate.layout[windowPid] == nil
		and estate.layout[wa :: string] ~= nil
		and estate.layout[wb :: string] ~= nil,
	"desfazer a troca recoloca as paredes antigas"
)
check(
	profile.personal.cash == cashBeforeUndo + 80,
	"desfazer a troca devolve só a diferença ($80)"
)
do
	-- Peça mais barata no lugar da cara: a diferença volta e o círculo fecha em zero.
	task.wait(1.1)
	local start = profile.personal.cash
	local earned = profile.personal.lifetimeEarned
	A:fire(p1, "PlaceItem", "wall_glass", C + 3, Z + 14, 0, 0)
	task.wait(0.1)
	check(profile.personal.cash == start - 150, "parede de vidro cobrada")
	A:fire(p1, "PlaceItem", "wall", C + 3, Z + 14, 0, 0)
	task.wait(0.1)
	check(profile.personal.cash == start - 60, "troca por peça mais barata devolve a diferença")
	local cheap = pidAt(C + 3, Z + 14, "wall") :: string
	A:fire(p1, "RemoveItem", cheap)
	task.wait(0.1)
	local glass = pidAt(C + 3, Z + 14, "wall_glass")
	check(
		glass ~= nil and profile.personal.cash == start - 150,
		"desfazer essa troca cobra a diferença de novo"
	)
	estate.layout[glass :: string].t -= 3600 -- uma hora depois
	A:fire(p1, "RemoveItem", glass)
	task.wait(0.1)
	check(profile.personal.cash == start, "retirar depois de uma hora devolve tudo")
	check(profile.personal.lifetimeEarned == earned, "retirar não conta como dinheiro ganho")
end
check(items:FindFirstChild(wa :: string) ~= nil, "paredes antigas voltam ao mundo")
A:fire(p1, "PlaceItem", "wall_window_double", C + 3, Z + 12, 0, 0)
task.wait(0.1)
check(profile.personal.cash == cashBeforeUndo, "refazer a troca cobra a diferença de novo")

print("Mover em grupo")
task.wait(1.1)
A:fire(p1, "PlaceItem", "wall", C + 3, Z + 14, 0, 0)
A:fire(p1, "PlaceItem", "wall", C + 4, Z + 14, 0, 0)
task.wait(0.1)
local g1, g2 = pidAt(C + 3, Z + 14, "wall"), pidAt(C + 4, Z + 14, "wall")
check(g1 ~= nil and g2 ~= nil, "duas paredes para mover juntas")
local cashBeforeGroup = profile.personal.cash
A:fire(p1, "MoveItems", { g1, g2 }, 0, 1)
task.wait(0.1)
check(
	estate.layout[g1 :: string].z == Z + 15 and estate.layout[g2 :: string].z == Z + 15,
	"grupo movido junto"
)
check(profile.personal.cash == cashBeforeGroup, "mover grupo é grátis")
A:fire(p1, "MoveItems", { g1, g2 }, 0, -3)
task.wait(0.1)
check(
	lastNotify(A, p1)[1] == "notify.build.blocked"
		and estate.layout[g1 :: string].z == Z + 15
		and estate.layout[g2 :: string].z == Z + 15,
	"grupo em cima da janela: nada se move"
)
A:fire(p1, "MoveItems", { g1, "p9999" }, 1, 0)
task.wait(0.1)
check(estate.layout[g1 :: string].x == C + 3, "grupo com peça inexistente: recusado")
local countBeforeCopy, cashBeforeCopy = 0, profile.personal.cash
for _ in estate.layout do
	countBeforeCopy += 1
end
A:fire(p1, "CopyItems", { g1, g2 }, 0, 2)
task.wait(0.1)
local countAfterCopy = 0
for _ in estate.layout do
	countAfterCopy += 1
end
check(
	countAfterCopy == countBeforeCopy + 2
		and pidAt(C + 3, Z + 17, "wall") ~= nil
		and profile.personal.cash == cashBeforeCopy - 120,
	"copiar grupo cria 2 paredes ao lado e cobra $120 uma vez"
)
A:fire(p1, "CopyItems", { g1, g2 }, 0, 2)
task.wait(0.1)
check(profile.personal.cash == cashBeforeCopy - 120, "cópia em cima de outra: recusada sem cobrar")
for _, k in { pidAt(C + 3, Z + 17, "wall"), pidAt(C + 4, Z + 17, "wall") } do
	A:fire(p1, "RemoveItem", k)
end
task.wait(0.1)
task.wait(1.1)
local cashBeforeSell = profile.personal.cash
A:fire(p1, "RemoveItem", g1)
task.wait(0.1)
local gotBack = profile.personal.cash - cashBeforeSell
check(estate.layout[g1 :: string] == nil and gotBack > 0, "vender a parede")
A:fire(p1, "RestoreItem", g1)
task.wait(0.1)
check(
	estate.layout[g1 :: string] ~= nil and profile.personal.cash == cashBeforeSell,
	"desfazer a venda devolve a peça pelo mesmo valor (sem perda nem ganho)"
)
A:fire(p1, "RestoreItem", g1)
task.wait(0.1)
check(profile.personal.cash == cashBeforeSell, "desfazer duas vezes não cobra duas vezes")

print("Elevador")
task.wait(1.1)
A:fire(p1, "PlaceItem", "elevator", C + 10, Z + 10, 0, 0)
task.wait(0.1)
local elevatorPid
for pid, e in estate.layout do
	if e.i == "elevator" then
		elevatorPid = pid
	end
end
check(elevatorPid ~= nil, "elevador construído")
local base = A:service("BuildService")
	.itemCFrame(A:service("EstateService").territoryOf(p1), estate.layout[elevatorPid])
p1.Character.root.CFrame = base + roblox.Vector3.new(0, 3, 0)
A:fire(p1, "UseElevator", EstateService.territoryId(p1), elevatorPid, 1)
task.wait(0.1)
check(
	p1.Character.root.Position.Y < base.Position.Y + 5,
	"elevador espera a cabine (não teleporta na hora)"
)
waitFor(function()
	return lastNotify(A, p1)[1] == "elevator.arrived"
end, 10, "aviso de chegada ao andar")
check(
	math.abs(p1.Character.root.Position.Y - (base.Position.Y + 12 + 3.5)) < 0.01,
	"elevador leva ao andar 2"
)
task.wait(1.1)
A:fire(p1, "UseElevator", EstateService.territoryId(p1), elevatorPid, 5)
task.wait(0.1)
check(lastNotify(A, p1)[1] == "notify.build.floor_locked", "andar bloqueado: elevador recusa")
local layoutCount = 0
for _ in estate.layout do
	layoutCount += 1
end
check(itemCount(items) == layoutCount, `mundo e layout com {layoutCount} itens`)

print("Bob entra: outro território, sem acesso ao de Ana")
local p2 = A.players:add(202, "Bob", "en-us")
p2:spawn(roblox.Vector3.new(0, 5, 0))
waitFor(function()
	return EstateService.territoryId(p2) ~= nil
end, 5, "território de Bob")
check(EstateService.territoryId(p2) == "T2", "Bob ficou com T2")
A:fire(p2, "RemoveItem", "p1")
A:fire(p2, "PaintItem", "p1", 1, 1)
A:fire(p2, "MoveItem", "p1", C + 8, Z + 8, 0, 0)
task.wait(0.1)
check(estate.layout.p1.x == C, "Bob não move os itens de Ana")
check(estate.layout.p1 ~= nil and estate.layout.p1.c == 11, "Bob não mexe nos itens de Ana")
A:fire(p2, "UseElevator", EstateService.territoryId(p1), elevatorPid, 1)
task.wait(0.1)
check(p2.Character.root.Position.Y < 50, "Bob longe do elevador de Ana não é levado")
-- Visitante perto do elevador entra na fila da cabine da Ana e sobe.
p2.Character.root.CFrame = base + roblox.Vector3.new(0, 3, 0)
A:fire(p2, "UseElevator", EstateService.territoryId(p1), elevatorPid, 1)
waitFor(function()
	return lastNotify(A, p2)[1] == "elevator.arrived"
end, 12, "visitante usa o elevador da Ana")
check(
	math.abs(p2.Character.root.Position.Y - (base.Position.Y + 12 + 3.5)) < 0.01,
	"visitante chega ao andar 2"
)
check(estate.layout[elevatorPid] ~= nil, "elevador continua sendo da Ana")

print("Supermercado de demonstração (DEV)")
A:fire(p2, "DevCommand", "buildDemo")
waitFor(function()
	return lastNotify(A, p2)[1] == "dev.demoBuilt"
end, 10, "supermercado demo")
local demoNote = lastNotify(A, p2)
local demoEstate = DataService.getProfile(p2).estate
local demoCount = 0
for _ in demoEstate.layout do
	demoCount += 1
end
check(
	demoNote and demoNote[2].skipped == 0 and demoNote[2].placed == demoCount,
	`demo: {demoCount} peças, nenhuma pulada`
)
check(
	demoEstate.parcels["2,1"] == true and demoEstate.floors >= 2,
	"demo libera a parcela de trás e o 2º andar"
)
local t2Items = WorldService.getTerritory("T2"):FindFirstChild("Items")
check(itemCount(t2Items) == demoCount, "todas as peças da demo estão no mundo")

print("Centro de distribuição (V0.3a)")
local bobProfile = DataService.getProfile(p2)
local bobShop = bobProfile.shop
local bobBiz = bobProfile.businesses.minimarket
local Products = require("../../src/shared/Config/Products")
local Store = require("../../src/shared/Config/Store")
local Build = A:service("BuildService")
local ShopService = A:service("ShopService")
local bobTerritory = A:service("EstateService").territoryOf(p2)
local function posOf(pid)
	return Build.itemCFrame(bobTerritory, bobProfile.estate.layout[pid]).Position
end
local function pidOf(itemId)
	local ids = {}
	for pid, e in bobProfile.estate.layout do
		if e.i == itemId then
			table.insert(ids, pid)
		end
	end
	table.sort(ids)
	return ids[1]
end
local function standAt(position)
	p2.Character.root.CFrame = roblox.CFrame.new(position + roblox.Vector3.new(0, 3, 3))
end
check(bobBiz ~= nil and bobBiz.cash == 0, "empresa sem caixa separado (saldo único)")
A:fire(p2, "DevCommand", "addCash", 5000)
waitFor(function()
	return bobProfile.personal.cash >= 5000
end, 3, "saldo de teste")
local cashBeforeOrder = bobProfile.personal.cash
A:fire(p2, "SupplyBuy", "soda_can", 5)
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.supply.ordered"
end, 3, "pedido aceito")
check(
	bobProfile.personal.cash == cashBeforeOrder - 288 and bobBiz.expenses == 288,
	"cobrou 5 caixas + 15% do saldo único; despesa no relatório da empresa"
)
check((bobShop.stock.soda_can or 0) == 0, "mercadoria não aparece no estoque na compra")
A:fire(p2, "SupplyBuy", "soda_can", 1000)
A:fire(p2, "SupplyBuy", "soda_can", 2.5)
A:fire(p2, "SupplyBuy", { "x" }, 1)
task.wait(0.2)
local lots = 0
for _ in bobShop.deliveries do
	lots += 1
end
check(lots == 1, "quantidades forjadas não criam lotes")
A:fire(p2, "SupplyBuy", "pasta", 40)
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.supply.no_space"
end, 3, "depósito cheio recusa")
A:fire(p2, "DevCommand", "rushDeliveries")
waitFor(function()
	return (bobShop.dock.soda_can or 0) == 5
end, 3, "lote chega à área de recebimento da doca")
check(
	next(bobShop.deliveries) == nil and (bobShop.stock.soda_can or 0) == 0,
	"ainda não está no depósito"
)
task.wait(1.2)
check(bobShop.dock.soda_can == 5, "lote entregue uma vez só")
local receiving = ShopService._receiving(p2)
check(#receiving == 1, "porta de doca com área de recebimento")
local pile = 0
for _, c in WorldService.getTerritory("T2"):FindFirstChild("Receiving"):GetChildren() do
	if c.Name == "Box" then
		pile += 1
	end
end
check(pile == 5, "caixas empilhadas na área de recebimento")

print("Caixas físicas: doca -> depósito -> expositor")
standAt(roblox.Vector3.new(0, 0, 0))
A:fire(p2, "TakeBox", "dock", "soda_can")
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.carry.far"
end, 3, "longe da doca não pega")
standAt(receiving[1])
A:fire(p2, "TakeBox", "dock", "soda_can")
waitFor(function()
	return bobShop.hand ~= nil
end, 3, "pegou caixa na doca")
check(bobShop.dock.soda_can == 4 and bobShop.hand.p == "soda_can", "caixa saiu da doca para a mão")
A:fire(p2, "TakeBox", "dock", "soda_can")
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.carry.hands_full"
end, 3, "uma caixa por vez")
local rack = pidOf("pallet_rack")
A:fire(p2, "StoreBox", rack)
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.carry.far"
end, 3, "guardar longe do depósito é recusado")
standAt(posOf(rack))
A:fire(p2, "StoreBox", rack)
waitFor(function()
	return (bobShop.stock.soda_can or 0) == 1
end, 3, "caixa guardada no depósito")
check(bobShop.hand == nil, "mãos livres")
local boxesShown = 0
for _, child in t2Items:GetChildren() do
	boxesShown += child:GetAttribute("Boxes") or 0
end
check(boxesShown == 1, "caixa aparece no porta-paletes")
A:fire(p2, "TakeBox", "storage", "soda_can", rack)
waitFor(function()
	return bobShop.hand ~= nil
end, 3, "pegou caixa do depósito")
local fridge = pidOf("fridge")
A:fire(p2, "FillShelf", fridge)
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.carry.far"
end, 3, "repor longe é recusado")
standAt(posOf(fridge))
A:fire(p2, "FillShelf", fridge)
waitFor(function()
	return bobShop.shelves[fridge] ~= nil and bobShop.shelves[fridge].u == 12
end, 3, "12 latas expostas na geladeira")
check(bobShop.hand == nil, "caixa vazia some")

print("Preço tabelado: cliente não altera a tabela")
bobShop.prices.soda_can = 40 -- perfil antigo
A:fire(p2, "SetPrice", "soda_can", -20)
task.wait(0.3)
check(bobShop.prices.soda_can == 40, "pedido de alteração de preço recusado")
waitFor(function()
	local st = lastState(A, p2)
	return st ~= nil
		and st.store ~= nil
		and st.store.prices.soda_can ~= nil
		and st.store.prices.soda_can.price == 6
end, 3, "preço tabelado no cliente apesar do ajuste legado")

do
	print("Máquina de venda: abastecer, vender sem caixa, melhorar e retirar")
	local vend: string? = nil
	A:fire(p2, "DevCommand", "addCash", 5000)
	for x = 40, 59 do
		for z = 1, 3 do
			if not vend then
				A:fire(p2, "PlaceItem", "vending_machine", x, z, 0, 0)
				task.wait(0.1)
				vend = pidOf("vending_machine")
			end
		end
	end
	assert(vend, "sem lugar para a máquina")
	local function machine(): any
		return bobShop.machines and bobShop.machines.list[vend]
	end
	waitFor(function()
		return machine() ~= nil
	end, 3, "a máquina entra no registro")
	bobShop.stock.soda_can = (bobShop.stock.soda_can or 0) + 1
	standAt(posOf(rack))
	A:fire(p2, "TakeBox", "storage", "soda_can", rack)
	waitFor(function()
		return bobShop.hand ~= nil
	end, 3, "caixa para a máquina na mão")
	A:fire(p2, "FillShelf", vend)
	waitFor(function()
		return lastNotify(A, p2)[1] == "notify.carry.far"
	end, 3, "abastecer a máquina de longe é recusado")
	standAt(posOf(vend))
	A:fire(p2, "FillShelf", vend)
	waitFor(function()
		return machine().s[1].u == 12
	end, 3, "12 latas na máquina")
	check(bobShop.hand == nil, "mãos livres depois de abastecer")
	bobShop.open = false
	local seq, units = bobShop.machines.seq, machine().n
	for _ = 1, 200 do
		ShopService._simulate(p2, 1)
	end
	check(machine().n > units, "vende com a loja fechada e sem caixa")
	check(
		machine().r == machine().n * Products.get("soda_can").refPrice,
		"faturamento pelo preço tabelado"
	)
	check(machine().s[1].u + machine().n == 12, "cada unidade vendida saiu do estoque")
	local booked = 0
	for _, e in bobProfile.ledger.log do
		if e.reason == "machine.sale" then
			booked += 1
		end
	end
	check(booked > 0 and bobShop.machines.seq > seq, "venda no livro-caixa")
	A:fire(p2, "MachineAction", vend, "toggle")
	waitFor(function()
		return machine().off == true
	end, 3, "desligar")
	A:fire(p2, "MachineAction", vend, "toggle")
	local before = bobProfile.personal.cash
	A:fire(p2, "MachineAction", vend, "upgrade")
	waitFor(function()
		return machine().l == 2
	end, 3, "nível 2")
	check(machine().paid == 480 and bobProfile.personal.cash <= before, "melhoria cobrada")
	A:fire(p2, "MachineAction", vend, "product", 2, "pasta")
	waitFor(function()
		return lastNotify(A, p2)[1] == "notify.machine.wrong_product"
	end, 3, "produto incompatível recusado")
	A:fire(p2, "MachineAction", vend, "jackpot")
	A:fire(p2, "MachineAction", vend, "product", 2.5, "soda_can")
	A:fire(p2, "MachineAction", "p99999", "upgrade")
	task.wait(0.2)
	check(machine().l == 2 and machine().s[2].f == nil, "ações forjadas não mudam nada")
	local view
	waitFor(function()
		local st = lastState(A, p2)
		view = st and st.machines and st.machines[1]
		return view ~= nil and view.level == 2
	end, 4, "painel recebe a máquina")
	check(view.today.n == machine().n and view.total.r == machine().r, "painel bate com o registro")
	A:fire(p2, "RemoveItem", vend)
	waitFor(function()
		return machine() == nil
	end, 3, "retirada: registro fechado")
	local refunded = 0
	for _, e in bobProfile.ledger.log do
		if e.reason == "machine.refund" then
			refunded += e.amount
		end
	end
	check(refunded == 480, "melhorias devolvidas ao retirar")
	bobShop.partial = nil
	bobShop.stock.soda_can = nil

	print("Uso pago: ficha sem estoque, poltrona com o cliente sentado")
	local chair: string? = nil
	for x = 40, 59 do
		for z = 1, 3 do
			if not chair then
				A:fire(p2, "PlaceItem", "massage_chair", x, z, 0, 0)
				task.wait(0.1)
				chair = pidOf("massage_chair")
			end
		end
	end
	assert(chair, "sem lugar para a poltrona")
	local function paid(): any
		return bobShop.machines and bobShop.machines.list[chair]
	end
	waitFor(function()
		return paid() ~= nil
	end, 3, "a poltrona entra no registro")
	check(#paid().s == 0, "uso pago não tem estoque")
	local xp = bobShop.machines.seq
	for _ = 1, 300 do
		ShopService._simulate(p2, 1)
	end
	check(paid().n > 0 and bobShop.machines.seq - xp == paid().n, "fichas cobradas uma a uma")
	check(paid().r == paid().n * 8 and paid().c == 0, "ficha pelo preço tabelado, sem custo")
	check(bobProfile.businesses.fun ~= nil, "fichas entram em Entretenimento")
	-- Aqui não há bonecos do Roblox: confere sentar e levantar num falso.
	local Visuals = A:world("CustomerVisuals")
	local stood = roblox.CFrame.new(10, 3, 5)
	local pose: string? = nil
	local body = { CFrame = stood, Anchored = false }
	local doll = { PrimaryPart = body }
	function doll:SetAttribute(_, value)
		pose = value
	end
	local ctx: any = { npcs = { c = { model = doll } } }
	Visuals.sitOn(ctx, "c", roblox.CFrame.new(10, 0, 2))
	check(pose == "sit" and body.Anchored and body.CFrame.Z == 2, "cliente senta na poltrona")
	Visuals.stand(ctx, "c")
	check(pose == nil and not body.Anchored and body.CFrame == stood, "e levanta onde estava")
	A:fire(p2, "FillShelf", chair)
	A:fire(p2, "MachineAction", chair, "product", 1, "soda_can")
	A:fire(p2, "MachineAction", chair, "restock")
	task.wait(0.2)
	check(#paid().s == 0, "abastecer ou escolher produto não muda a ficha")
	A:fire(p2, "RemoveItem", chair)
	waitFor(function()
		return paid() == nil
	end, 3, "poltrona retirada")
end

print("Funcionários: estoquista e repositor")
A:fire(p2, "HireStaff", "stocker", 1)
A:fire(p2, "HireStaff", "restocker", 1)
A:fire(p2, "HireStaff", "hacker", 1)
A:fire(p2, "HireStaff", "stocker", 5)
waitFor(function()
	return bobShop.staff.stocker == 1 and bobShop.staff.restocker == 1
end, 3, "contratou estoquista e repositor")
check(next(bobShop.staff, nil) ~= nil and bobShop.staff.hacker == nil, "função forjada recusada")
check(
	bobShop.crew
		and #bobShop.crew.stocker == 1
		and #bobShop.crew.restocker == 1
		and bobShop.crew.restocker[1].k == 2
		and type(bobShop.crew.restocker[1].n) == "string",
	"contratado com nome e habilidade (candidato padrão)"
)
for _ = 1, 80 do
	ShopService._simulate(p2, 1)
end
check((bobShop.dock.soda_can or 0) == 0, "estoquista levou as caixas da doca ao depósito")
local onShelves = 0
for _, sh in bobShop.shelves do
	onShelves += sh.u
end
check(
	onShelves == 60 and (bobShop.stock.soda_can or 0) == 0,
	"repositor encheu as geladeiras (60 latas)"
)
check(bobBiz.expenses > 288, "salários cobrados como despesa da empresa")
local fridgePid = next(bobShop.shelves)
A:fire(p2, "SetDisplayProduct", fridgePid, "soda_can")
task.wait(0.1)
check(bobShop.assign and bobShop.assign[fridgePid] == "soda_can", "produto fixo no expositor salvo")
task.wait(0.5)
A:fire(p2, "SetDisplayProduct", fridgePid, "pasta")
task.wait(0.1)
check(bobShop.assign[fridgePid] == "soda_can", "produto incompatível com geladeira: recusado")
task.wait(0.5)
A:fire(p2, "SetDisplayProduct", fridgePid, "")
task.wait(0.1)
check(bobShop.assign[fridgePid] == nil, "expositor liberado")

print("Empresa: abrir, caixa, clientes e vendas (V0.3)")
A:fire(p2, "ShopOpen", true)
waitFor(function()
	return bobShop.open == true
end, 3, "empresa abre")
standAt(roblox.Vector3.new(0, 0, 0))
for _ = 1, 120 do
	ShopService._simulate(p2, 1)
end
check(bobShop.stats.sales == 0, "sem caixa (nem dono no balcão) ninguém paga")
A:fire(p2, "HireStaff", "cashier", 1)
waitFor(function()
	return bobShop.staff.cashier == 1
end, 3, "contratou caixa")
local revenueBefore = bobBiz.revenue
local expensesBefore = bobBiz.expenses
local cashBeforeSales = bobProfile.personal.cash
local shelvesBefore = 0
for _, sh in bobShop.shelves do
	shelvesBefore += sh.u
end
for _ = 1, 400 do
	ShopService._simulate(p2, 1)
end
local left = 0
for _, sh in bobShop.shelves do
	left += sh.u
end
check(bobShop.stats.sales > 0, `clientes compraram ({bobShop.stats.sales} vendas)`)
check(shelvesBefore - left == bobShop.stats.units, "unidades que saíram = unidades vendidas")
check(bobBiz.revenue - revenueBefore == bobShop.stats.units * 6, "faturamento = unidades × preço")
local spent = bobBiz.expenses - expensesBefore
check(spent > 0, "custos e salários cobrados")
check(
	bobProfile.personal.cash == cashBeforeSales + bobBiz.revenue - revenueBefore - spent,
	"vendas entram e custos saem do saldo único"
)
check(
	bobShop.rating.n > 0 and bobShop.rating.avg >= 1 and bobShop.rating.avg <= 5,
	"clientes avaliam a empresa"
)
waitFor(function()
	local st = lastState(A, p2)
	-- A loja pode ter fechado sozinha ao esgotar as prateleiras (vendeu tudo).
	return st ~= nil
		and st.store ~= nil
		and st.store.open == bobShop.open
		and st.store.staff.cashier == 1
end, 3, "estado da empresa no cliente")
print("Banco fictício: terminal, clientes, tarifa e custódia separada")
local BuildServiceA = A:service("BuildService")
local atmPlaced = 0
for _, spot in { { 56, 30 }, { 57, 33 }, { 41, 30 }, { 55, 36 } } do
	if atmPlaced == 0 then
		atmPlaced =
			BuildServiceA.devBuild(p2, { { i = "atm", x = spot[1], z = spot[2], f = 0, r = 0 } })
	end
end
check(atmPlaced == 1, "caixa eletrônico construído")
local bankCashBefore = bobProfile.personal.cash
for _ = 1, 200 do
	ShopService._simulate(p2, 1)
end
local bank = bobShop.bank
check(bank ~= nil and bank.obligations > 0, "clientes depositaram no banco")
local bankBiz = bobProfile.businesses.bank
check(bankBiz ~= nil and bankBiz.revenue > 0, "tarifas no relatório do Banco")
check(bank ~= nil and bank.vault + (function()
	local n = 0
	for _, a in bank.atms do
		n += a.cash
	end
	return n
end)() == bank.obligations, "custódia fecha com as obrigações")
check(
	bobProfile.personal.cash - bankCashBefore
		<= (bankBiz and bankBiz.revenue or 0) + (bobBiz.revenue - 0),
	"depósitos não viram saldo do dono"
)
print("Shopping: unidade alugada a lojista fictício")
local unitPlaced = 0
for _, spot in { { 54, 34 }, { 44, 30 }, { 48, 32 }, { 50, 34 } } do
	if unitPlaced == 0 then
		unitPlaced = BuildServiceA.devBuild(
			p2,
			{ { i = "mall_kiosk", x = spot[1], z = spot[2], f = 0, r = 0 } }
		)
	end
end
check(unitPlaced == 1, "quiosque construído")
local kioskPid
for pid, e in bobProfile.estate.layout do
	if e.i == "mall_kiosk" then
		kioskPid = pid
	end
end
check(ShopService.leaseUnit(p2, kioskPid), "quiosque alugado")
check(not ShopService.leaseUnit(p2, kioskPid), "unidade ocupada não é alugada de novo")
for _ = 1, 130 do
	ShopService._simulate(p2, 1)
end
local mallBiz = bobProfile.businesses.mall
local contract = bobShop.mall.contracts[kioskPid]
check(mallBiz ~= nil and mallBiz.revenue > 0, "aluguel no relatório do Shopping")
check(
	contract ~= nil and mallBiz.revenue < contract.sales,
	"dono recebe menos que o faturamento do lojista"
)
print("Uniformes: troca validada no servidor e salva no perfil")
A:fire(p2, "SetUniform", "cashier", "apron", 5, false)
check(
	bobShop.uniforms and bobShop.uniforms.cashier and bobShop.uniforms.cashier.p == "apron",
	"uniforme salvo"
)
A:fire(p2, "SetUniform", "cashier", "cape", 5, false)
A:fire(p2, "SetUniform", "boss", "apron", 5, false)
A:fire(p2, "SetUniform", "cashier", "vest", 999, false)
check(
	bobShop.uniforms.cashier.p == "apron" and bobShop.uniforms.cashier.c == 5,
	"uniforme inválido recusado"
)
print("Shopping: áreas comuns têm manutenção e entram no conforto")
local binPlaced = 0
for _, spot in { { 40, 30 }, { 42, 38 }, { 56, 38 }, { 38, 32 }, { 60, 34 } } do
	if binPlaced == 0 then
		binPlaced = BuildServiceA.devBuild(
			p2,
			{ { i = "trash_bin", x = spot[1], z = spot[2], f = 0, r = 0 } }
		)
	end
end
check(binPlaced == 1, "lixeira construída")
local function commonCharges(): number
	local n = 0
	for _, e in bobProfile.ledger.log do
		if e.reason == "mall.common" then
			n += 1
		end
	end
	return n
end
local commonBefore = commonCharges()
for _ = 1, 125 do
	ShopService._simulate(p2, 1)
end
check(commonCharges() > commonBefore, "manutenção das áreas comuns cobrada")
print("Açaiteria: estação, repositor abastece e clientes pedem copos")
local acaiPlaced = 0
for _, spot in { { 46, 36 }, { 52, 30 }, { 43, 34 }, { 58, 31 }, { 40, 36 } } do
	if acaiPlaced == 0 then
		acaiPlaced = BuildServiceA.devBuild(
			p2,
			{ { i = "acai_station", x = spot[1], z = spot[2], f = 0, r = 0 } }
		)
	end
end
check(acaiPlaced == 1, "estação de açaí construída")
local acaiPid
for pid, e in bobProfile.estate.layout do
	if e.i == "acai_station" then
		acaiPid = pid
	end
end
-- Caixas de ingredientes no depósito (como se tivessem chegado pela doca).
for _, id in
	{ "acai_pulp", "acai_cream", "acai_cup_300", "acai_cup_500", "acai_cup_700", "acai_granola" }
do
	bobShop.stock[id] = (bobShop.stock[id] or 0) + 1
end
-- Cardápio do balcão pelo remote: desliga o copo de 700 ml; valor inválido
-- não passa do validador.
A:fire(p2, "SetMenuItem", acaiPid, "acai_700", false)
A:fire(p2, "SetMenuItem", acaiPid, "acai_300", "nao")
waitFor(function()
	return bobShop.menuOff ~= nil and bobShop.menuOff[acaiPid] ~= nil
end, 3, "cardápio do balcão: 700 ml desligado")
check(bobShop.menuOff[acaiPid].acai_300 == nil, "valor inválido não mexe no cardápio")
A:fire(p2, "SetMenuItem", acaiPid, "cream_milk", false)
waitFor(function()
	return (bobShop.menuOff[acaiPid] or {}).cream_milk == true
end, 3, "sabor desligado no cardápio")
A:fire(p2, "HireStaff", "cupmaker", 1)
waitFor(function()
	return (bobShop.staff.cupmaker or 0) == 1
end, 3, "contratou atendente de açaí")
do
	local Post = A:world("AttendantPost")
	local layout = ShopService.servableLayout(bobProfile)
	local at = Post.of(p2, layout, 1)
	local i, front = Post.at(p2, layout, acaiPid)
	check(at ~= nil and i == 1 and front ~= nil, "atendente tem lugar no balcão")
	check(Post.of(p2, layout, 2) == nil, "sem segundo balcão, sem segundo lugar")
	local on = Post.attended(p2, layout, 1, function()
		return at
	end)
	check(on ~= nil and on[acaiPid] == true, "no lugar: balcão atendido")
	local off = Post.attended(p2, layout, 1, function()
		return at + roblox.Vector3.new(40, 0, 0)
	end)
	check(off ~= nil and off[acaiPid] == nil, "a caminho: ainda não conta")
end
local acaiRevenueBefore = bobProfile.businesses.acai and bobProfile.businesses.acai.revenue or 0
-- Primeiro o repositor abastece (a empresa pode estar fechada); depois abre.
for _ = 1, 120 do
	ShopService._simulate(p2, 1)
end
task.wait(1.1) -- limite de taxa do ShopOpen
A:fire(p2, "ShopOpen", true)
waitFor(function()
	return bobShop.open == true
end, 3, "abre com só a estação de açaí abastecida")
for _ = 1, 260 do
	ShopService._simulate(p2, 1)
end
local acaiStock = bobShop.station and bobShop.station[acaiPid]
-- A chave existe desde a primeira reposição (pode ter zerado de tanto vender).
check(acaiStock ~= nil and acaiStock.acai ~= nil, "repositor abasteceu a estação (ml)")
local acaiBiz = bobProfile.businesses.acai
check(
	acaiBiz ~= nil and acaiBiz.revenue > acaiRevenueBefore,
	"copos de açaí vendidos no relatório da Açaiteria"
)
check(
	acaiStock ~= nil
		and (acaiStock.cup_300 or 0) + (acaiStock.cup_500 or 0) + (acaiStock.cup_700 or 0) < 300, -- 100 de cada tamanho cabem
	"cada copo vendido baixou um copo da estação"
)
local acaiItem = t2Items and t2Items:FindFirstChild(acaiPid)
check(
	acaiItem ~= nil and acaiItem:GetAttribute("Display") == true,
	"etiqueta da estação sincronizada"
)
print("Concessionária: vaga, compra para o pátio, reserva, test-drive e venda")
local showPlaced = 0
for _, spot in { { 40, 30 }, { 44, 28 }, { 60, 28 }, { 36, 34 }, { 62, 34 }, { 38, 40 } } do
	if showPlaced == 0 then
		showPlaced = BuildServiceA.devBuild(
			p2,
			{ { i = "car_showcase", x = spot[1], z = spot[2], f = 0, r = 0 } }
		)
	end
end
check(showPlaced == 1, "vaga de exposição construída")
local showPid
for pid, e in bobProfile.estate.layout do
	if e.i == "car_showcase" then
		showPid = pid
	end
end
A:fire(p2, "DevCommand", "addCash", 100000)
waitFor(function()
	return bobProfile.personal.cash >= 100000
end, 3, "saldo para comprar o carro")
local cashBeforeCar = bobProfile.personal.cash
check(ShopService.dealerStock(p2, showPid, "compact"), "compacto comprado para o pátio")
check(
	bobProfile.personal.cash == cashBeforeCar - 18_600,
	"cobrou aquisição + preparação ($18.600)"
)
check(not ShopService.dealerStock(p2, showPid, "sedan"), "vaga ocupada não compra outro")
check(bobProfile.personal.cash == cashBeforeCar - 18_600, "segunda compra não cobrou")
-- Venda depende de sorteio (visita a cada 40 s, orçamento, 55%): com 400 s
-- falhou 1 vez em 2 rodadas ao juntar o PR 55. Até 1.200 s, sai ao vender.
for _ = 1, 1200 do
	ShopService._simulate(p2, 1)
	if bobShop.dealer.sold > 0 then
		break
	end
end
local dealerBiz = bobProfile.businesses.dealer
check(
	bobShop.dealer.sold == 1 and bobShop.dealer.lot[showPid] == nil,
	"carro vendido e vaga liberada"
)
check(
	dealerBiz ~= nil and dealerBiz.revenue >= 23_500 * 0.94 and dealerBiz.revenue <= 23_500,
	"venda no relatório da Concessionária"
)
print("Oficina: box, ordens com peças do depósito e serviço pago uma vez")
local bayPlaced = 0
for z = 26, 58, 2 do
	for x = 22, 76, 2 do
		if bayPlaced == 0 then
			bayPlaced =
				BuildServiceA.devBuild(p2, { { i = "service_bay", x = x, z = z, f = 0, r = 0 } })
		end
	end
end
check(bayPlaced == 1, "box de serviço construído")
for _, id in
	{ "part_oil", "part_oil_filter", "part_brake_pads", "part_tire", "part_battery", "part_wiper" }
do
	bobShop.stock[id] = (bobShop.stock[id] or 0) + 2
end
-- Peças presas às ordens abertas + depósito nunca passam do que entrou.
local function partUnits()
	local n = 0
	for _, id in
		{
			"part_oil",
			"part_oil_filter",
			"part_brake_pads",
			"part_tire",
			"part_battery",
			"part_wiper",
		}
	do
		local per = ({
			part_oil = 6,
			part_oil_filter = 10,
			part_brake_pads = 6,
			part_tire = 4,
			part_battery = 2,
			part_wiper = 10,
		})[id]
		n += (bobShop.stock[id] or 0) * per + ((bobShop.partial or {})[id] or 0)
		-- Na doca e na mão também contam (o estoquista guarda durante o teste).
		n += (bobShop.dock[id] or 0) * per
		if bobShop.hand and bobShop.hand.p == id then
			n += bobShop.hand.u
		end
	end
	-- Peças expostas em prateleira (repor tira do depósito e põe aqui).
	for _, sh in bobShop.shelves do
		if string.sub(sh.p or "", 1, 5) == "part_" then
			n += sh.u or 0
		end
	end
	for _, o in bobShop.workshop and bobShop.workshop.orders or {} do
		for _, k in o.held do
			n += k
		end
	end
	return n
end
-- Peças que ainda estavam na doca entrariam no depósito durante o teste
-- (o estoquista guarda): tira da doca para a conta fechar só com o consumo.
for id in
	{
		part_oil = 1,
		part_oil_filter = 1,
		part_brake_pads = 1,
		part_tire = 1,
		part_battery = 1,
		part_wiper = 1,
	}
do
	bobShop.dock[id] = nil
	-- Lotes de peças a caminho também entrariam no meio da conta.
	for lot, d in bobShop.deliveries do
		if d.p == id then
			bobShop.deliveries[lot] = nil
		end
	end
end
local partsBefore = partUnits()
local wsBefore = bobProfile.businesses.workshop and bobProfile.businesses.workshop.revenue or 0
-- Serviço e chegada são sorteados: simula até concluir (com teto).
for _ = 1, 1500 do
	ShopService._simulate(p2, 1)
	-- A lavagem não usa peças: segue até uma ordem com peças terminar.
	if bobShop.workshop ~= nil and bobShop.workshop.done > 0 and partUnits() < partsBefore then
		break
	end
end
local wsBiz = bobProfile.businesses.workshop
check(bobShop.workshop ~= nil and bobShop.workshop.done > 0, "ordens de serviço concluídas")
check(wsBiz ~= nil and wsBiz.revenue > wsBefore, "serviços pagos no relatório da Oficina")
check(partUnits() < partsBefore, "peças saíram do depósito para os serviços")
-- Mecânico (segmentos parte 2): contrata pela função nova e o box acelera.
task.wait(0.6)
A:fire(p2, "HireStaff", "mechanic", 1)
waitFor(function()
	return (bobShop.staff.mechanic or 0) == 1
end, 3, "contratou mecânico")
check(
	bobShop.crew and bobShop.crew.mechanic and #bobShop.crew.mechanic == 1,
	"mecânico com nome na equipe"
)
print("Cinema: tela, fileiras, ingressos pagos e sessões")
local function placeAnywhere(itemId: string): number
	for z = 22, 62, 2 do
		for x = 20, 78, 2 do
			if BuildServiceA.devBuild(p2, { { i = itemId, x = x, z = z, f = 0, r = 0 } }) == 1 then
				return 1
			end
		end
	end
	return 0
end
check(placeAnywhere("cinema_screen") == 1, "tela de cinema construída")
check(placeAnywhere("cinema_seats") == 1, "fileira de poltronas construída")
print("Padaria: forno, ingredientes, padeiro, vitrine e venda")
check(placeAnywhere("oven_industrial") == 1, "forno industrial construído")
check(placeAnywhere("bread_rack") == 1, "estante de pães construída")
local ovenPid, breadPid
for pid, e in bobProfile.estate.layout do
	if e.i == "oven_industrial" then
		ovenPid = pid
	elseif e.i == "bread_rack" then
		breadPid = pid
	end
end
-- Sem personagem perto, a ação manual é recusada; valor inválido nem chega.
A:fire(p2, "BakeryAction", ovenPid, "queimar", "bake_roll")
A:fire(p2, "BakeryAction", ovenPid, "off", "bake_baguette")
waitFor(function()
	return (bobShop.menuOff[ovenPid] or {}).bake_baguette == true
end, 3, "receita desligada pelo painel")
for _, id in { "bk_flour", "bk_yeast", "bk_butter", "bk_sugar" } do
	bobShop.stock[id] = (bobShop.stock[id] or 0) + 2
end
bobShop.assign = bobShop.assign or {}
bobShop.assign[breadPid] = "bake_roll"
task.wait(0.6)
A:fire(p2, "HireStaff", "baker", 1)
waitFor(function()
	return (bobShop.staff.baker or 0) == 1
end, 3, "contratou padeiro")
local breadBefore = bobProfile.businesses.bakery and bobProfile.businesses.bakery.revenue or 0
-- Primeiro assa com a empresa fechada (sem nada exposto ela não abre).
for _ = 1, 300 do
	ShopService._simulate(p2, 1)
end
A:fire(p2, "ShopOpen", true)
waitFor(function()
	return bobShop.open
end, 3, "empresa aberta para vender pão")
for _ = 1, 400 do
	ShopService._simulate(p2, 1)
end
check(
	bobShop.baked ~= nil and (bobShop.baked.n.bake_roll or 0) >= 24,
	"padeiro assou pão francês"
)
check(
	bobShop.baked ~= nil and bobShop.baked.n.bake_baguette == nil,
	"receita desligada não é assada"
)
local bakery = bobProfile.businesses.bakery
check(bakery ~= nil and bakery.revenue > breadBefore, "pães vendidos no relatório da Padaria")
bobShop.open = false -- como estava antes desta parte
local cineBefore = bobProfile.businesses.cinema and bobProfile.businesses.cinema.revenue or 0
for _ = 1, 150 do
	ShopService._simulate(p2, 1)
end
local cineBiz = bobProfile.businesses.cinema
check(cineBiz ~= nil and cineBiz.revenue > cineBefore, "ingressos no relatório do Cinema")
check(cineBiz ~= nil and cineBiz.revenue % 18 == 0, "receita em múltiplos do ingresso ($18)")
print("Hotel: quarto, reserva, check-in pago uma vez e chave")
-- Suíte (até 4): qualquer grupo sorteado cabe, o teste não depende da sorte.
check(placeAnywhere("hotel_suite") == 1, "suíte construída")
local hotelBefore = bobProfile.businesses.hotel and bobProfile.businesses.hotel.revenue or 0
for _ = 1, 120 do
	ShopService._simulate(p2, 1)
	local h = bobShop.hotel
	local any = false
	for _, r in h and h.rooms or {} do
		any = any or r.status == "occupied"
	end
	if any then
		break
	end
end
local hotelBiz = bobProfile.businesses.hotel
local occupied
for _, r in bobShop.hotel and bobShop.hotel.rooms or {} do
	if r.status == "occupied" then
		occupied = r
	end
end
check(occupied ~= nil and type(occupied.key) == "number", "hóspede no quarto com chave")
check(hotelBiz ~= nil and hotelBiz.revenue > hotelBefore, "diárias no relatório do Hotel")
local hotelRevenue = hotelBiz and hotelBiz.revenue or 0
for _ = 1, 30 do
	ShopService._simulate(p2, 1)
end
check(
	(bobProfile.businesses.hotel and bobProfile.businesses.hotel.revenue or 0) == hotelRevenue,
	"quarto ocupado não é vendido de novo"
)
-- Equipe opcional (hotel, concessionária e cinema já funcionaram sem ela).
for _, role in { "receptionist", "seller", "boxoffice" } do
	task.wait(0.6)
	A:fire(p2, "HireStaff", role, 1)
end
waitFor(function()
	return (bobShop.staff.receptionist or 0) == 1
		and (bobShop.staff.seller or 0) == 1
		and (bobShop.staff.boxoffice or 0) == 1
end, 5, "contratou recepcionista, vendedor e bilheteiro")
for _ = 1, 30 do
	ShopService._simulate(p2, 1)
end
check(
	bobShop.crew.receptionist and #bobShop.crew.receptionist == 1 and bobShop.hotel ~= nil,
	"recepcionista na equipe, hotel segue"
)
-- Sem quarto de hotel, recepcionista não é contratado (ficaria parado na calçada).
do
	local anaProfile = DataService.getProfile(p1)
	local hasRoom = false
	for _, e in anaProfile.estate.layout do
		hasRoom = hasRoom
			or e.i == "hotel_room_single"
			or e.i == "hotel_room_double"
			or e.i == "hotel_suite"
	end
	if not hasRoom then
		local before = anaProfile.shop.staff.receptionist or 0
		task.wait(0.6)
		A:fire(p1, "HireStaff", "receptionist", 1)
		task.wait(0.3)
		check(
			(anaProfile.shop.staff.receptionist or 0) == before,
			"sem hotel, recepcionista é recusado"
		)
	end
end
print("Contrato de fornecimento: pedido por ciclo, acréscimo menor")
local lotsBefore = bobShop.lotSeq
local cashBeforeContract = bobProfile.personal.cash
ShopService._setContract(p2, "pasta", 1, 600)
check(bobShop.contracts and bobShop.contracts.pasta ~= nil, "contrato salvo no perfil")
ShopService._simulate(p2, 1)
check(bobShop.lotSeq == lotsBefore + 1, "primeiro ciclo virou pedido")
local pastaBox = 0
for _, p in require("../../src/shared/Config/Products").LIST do
	if p.id == "pasta" then
		pastaBox = p.boxCost
	end
end
-- Confere pelo lote (o saldo também muda com vendas e salários no mesmo passo).
local contractLot = bobShop.deliveries[`L{bobShop.lotSeq}`]
check(
	contractLot ~= nil and contractLot.cost == (pastaBox * 10500 + 9999) // 10000,
	"cobrou caixa + 5% (avulso seria 15%)"
)
local _ = cashBeforeContract
for _ = 1, 5 do
	ShopService._simulate(p2, 1)
end
check(bobShop.lotSeq == lotsBefore + 1, "um pedido por ciclo")
ShopService._setContract(p2, "pasta", 0, 600)
check(bobShop.contracts.pasta == nil, "contrato cancelado")
print("Contrato com prazo: +2%, multa única ao rescindir")
local lotsTerm = bobShop.lotSeq
local cashTerm = bobProfile.personal.cash
ShopService._setContract(p2, "pasta", 1, 600, 12)
ShopService._simulate(p2, 1)
check(
	bobShop.lotSeq == lotsTerm + 1 and bobShop.contracts.pasta.t == 11,
	"primeira entrega do prazo"
)
local termLot = bobShop.deliveries[`L{bobShop.lotSeq}`]
check(
	termLot ~= nil and termLot.cost == (pastaBox * 10200 + 9999) // 10000,
	"cobrou caixa + 2% no prazo"
)
local _ = cashTerm
local feeTerm = (pastaBox * 11 * 1000 + 9999) // 10000
local cashFee = bobProfile.personal.cash
ShopService._setContract(p2, "pasta", 1, 600)
check(bobShop.contracts.pasta.t == 11, "prazo não muda sem rescindir")
ShopService._setContract(p2, "pasta", 0, 600)
check(bobShop.contracts.pasta == nil, "contrato com prazo rescindido")
check(cashFee - bobProfile.personal.cash == feeTerm, "multa de 10% do que faltava")
ShopService._setContract(p2, "pasta", 0, 600)
check(cashFee - bobProfile.personal.cash == feeTerm, "multa cobrada uma vez")
print("Academia: armários, aparelho e entradas pagas")
check(placeAnywhere("locker_bank") == 1, "armários construídos")
check(placeAnywhere("treadmill") == 1, "esteira construída")
local gymBefore = bobProfile.businesses.gym and bobProfile.businesses.gym.revenue or 0
for _ = 1, 60 do
	ShopService._simulate(p2, 1)
end
local gymBiz = bobProfile.businesses.gym
check(gymBiz ~= nil and gymBiz.revenue > gymBefore, "entradas no relatório da Academia")
A:fire(p2, "ShopOpen", false)
waitFor(function()
	return bobShop.open == false
end, 3, "empresa fecha")
task.wait(1.5) -- limite de taxa do HireStaff
A:fire(p2, "HireStaff", "stocker", -1)
A:fire(p2, "HireStaff", "restocker", -1)
waitFor(function()
	return bobShop.staff.stocker == 0 and bobShop.staff.restocker == 0
end, 3, "dispensou estoquista e repositor")
check(
	#bobShop.crew.stocker == 0 and #bobShop.crew.restocker == 0,
	"equipe nomeada acompanha a demissão"
)
task.wait(1.1)
A:fire(p2, "HireStaff", "cleaner", 1, 3)
A:fire(p2, "HireStaff", "cleaner", 1, 4) -- candidato inexistente: recusado
waitFor(function()
	return bobShop.staff.cleaner == 1
end, 3, "contratou o veterano")
check(
	bobShop.crew.cleaner[1].k == 3 and bobShop.crew.cleaner[1].w > 4, -- tabela do faxineiro: $4
	"veterano ganha mais que a tabela"
)
task.wait(1.1)
A:fire(p2, "HireStaff", "cleaner", -1, 1)
waitFor(function()
	return bobShop.staff.cleaner == 0 and #bobShop.crew.cleaner == 0
end, 3, "demitiu pelo nome (índice)")

print("Objetivos")
-- O laço de 2 s também confere missões: conta só o que esta chamada pagar.
local cashBeforeMissions = bobProfile.personal.cash
local doneBefore = table.clone(bobProfile.missions.done or {})
A:service("MissionService").check(p2)
check(
	bobProfile.missions.index >= 5,
	`objetivos concluídos até a primeira venda (índice {bobProfile.missions.index})`
)
local rewards = 0
for _, m in MissionList do
	if bobProfile.missions.done[m.id] and not doneBefore[m.id] then
		rewards += m.reward
	end
end
check(bobProfile.personal.cash == cashBeforeMissions + rewards, "recompensas pagas na carteira")
A:service("MissionService").check(p2)
check(bobProfile.personal.cash == cashBeforeMissions + rewards, "recompensa não paga duas vezes")
A:fire(p2, "TrackGoal", "level_10")
waitFor(function()
	return bobProfile.missions.track == "level_10"
end, 3, "jogador escolheu um objetivo para acompanhar")
A:fire(p2, "TrackGoal", "")
waitFor(function()
	return bobProfile.missions.track == nil
end, 3, "parou de acompanhar")

print("Picape (V0.3b)")
local Vehicle = A:service("VehicleService")
A:fire(p2, "LoadCargo", "soda_can", 2)
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.vehicle.none"
end, 3, "sem picape: carga recusada")
A:fire(p2, "CallVehicle")
waitFor(function()
	return Vehicle._ride(p2) ~= nil
end, 3, "picape chamada")
check(A.workspace.Vehicles:FindFirstChild("LoadingBay") ~= nil, "pátio de carga no centro")
waitFor(function()
	local st = lastState(A, p2)
	return st and st.vehicle and st.vehicle.spawned == true
end, 3, "estado da picape no cliente")
A:fire(p2, "LoadCargo", "soda_can", 2)
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.vehicle.notAtDC"
end, 3, "longe do centro: carga recusada")
-- Leva picape e jogador ao pátio do centro de distribuição.
local Vehicles = require("../../src/shared/Config/Vehicles")
local bay = roblox.Vector3.new(Vehicles.LOADING.x, 2, Vehicles.LOADING.z)
Vehicle._place(p2, bay)
p2.Character.root.CFrame = roblox.CFrame.new(bay + roblox.Vector3.new(6, 1, 0))
local cashBeforeLoad = bobProfile.personal.cash
local stockBeforeLoad = bobShop.dock.soda_can or 0
A:fire(p2, "LoadCargo", "soda_can", 2)
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.vehicle.loaded"
end, 3, "carga comprada no centro")
check(bobShop.cargo.soda_can == 2 and bobShop.cargoSeq == 1, "2 caixas na caçamba")
check(
	bobProfile.personal.cash == cashBeforeLoad - Products.get("soda_can").boxCost * 2,
	"cobrou o preço de tabela (sem +15%)"
)
check(
	(bobShop.dock.soda_can or 0) == stockBeforeLoad,
	"carga não entra na doca antes de descarregar"
)
check(Vehicle._ride(p2).Crate1.Transparency == 0, "caixa aparece na caçamba")
A:fire(p2, "LoadCargo", "soda_can", 61)
A:fire(p2, "LoadCargo", "soda_can", 1.5)
task.wait(0.3)
check(bobShop.cargo.soda_can == 2, "quantidades forjadas não carregam")
A:fire(p2, "UnloadCargo")
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.vehicle.notAtDock"
end, 3, "longe da doca: descarga recusada")
local dockCf
for _, entry in bobProfile.estate.layout do
	if Products.DOCK_ITEMS[entry.i] then
		dockCf = Build.itemCFrame(bobTerritory, entry)
	end
end
check(dockCf ~= nil, "loja demo tem doca")
Vehicle._place(p2, dockCf.Position + roblox.Vector3.new(0, 2, 10))
p2.Character.root.CFrame = roblox.CFrame.new(dockCf.Position + roblox.Vector3.new(4, 3, 10))
A:fire(p2, "UnloadCargo")
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.vehicle.unloaded"
end, 3, "descarga na doca")
check(
	(bobShop.dock.soda_can or 0) == stockBeforeLoad + 2,
	"caixas vão para a área de recebimento"
)
check(next(bobShop.cargo) == nil, "caçamba vazia")
A:fire(p2, "UnloadCargo")
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.vehicle.empty"
end, 3, "descarregar de novo não duplica")
check((bobShop.dock.soda_can or 0) == stockBeforeLoad + 2, "doca não duplicou")

print("Pedido de retirada maior que a caçamba (12.2)")
bobShop.dock.soda_can = stockBeforeLoad
Vehicle._place(p2, bay)
p2.Character.root.CFrame = roblox.CFrame.new(bay + roblox.Vector3.new(6, 1, 0))
local cashBeforeOrder = bobProfile.personal.cash
A:fire(p2, "LoadCargo", "soda_can", 14)
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.vehicle.loadedPartial"
end, 3, "pedido de 14 caixas: carrega o que cabe")
check(
	bobShop.cargo.soda_can == 12 and bobShop.pickup and bobShop.pickup.n - bobShop.pickup.got == 2,
	"12 na caçamba e 2 guardadas no pedido"
)
check(
	bobProfile.personal.cash == cashBeforeOrder - Products.get("soda_can").boxCost * 14,
	"pedido inteiro cobrado uma vez"
)
waitFor(function()
	local st = lastState(A, p2)
	return st and st.shop and st.shop.pickup and st.shop.pickup.state == "partial"
end, 3, "estado do pedido no cliente")
Vehicle._place(p2, dockCf.Position + roblox.Vector3.new(0, 2, 10))
p2.Character.root.CFrame = roblox.CFrame.new(dockCf.Position + roblox.Vector3.new(4, 3, 10))
-- Espera o limite de descargas (3 seguidas acima) recarregar.
task.wait(2.2)
A:fire(p2, "UnloadCargo")
waitFor(function()
	return next(bobShop.cargo) == nil
end, 3, "primeira viagem descarregada")
Vehicle._place(p2, bay)
p2.Character.root.CFrame = roblox.CFrame.new(bay + roblox.Vector3.new(6, 1, 0))
local cashBeforeCollect = bobProfile.personal.cash
A:fire(p2, "CollectPickup")
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.vehicle.collected"
end, 3, "restante retirado")
check(
	bobShop.cargo.soda_can == 2 and bobShop.pickup == nil,
	"2 caixas restantes na caçamba e pedido encerrado"
)
check(bobProfile.personal.cash == cashBeforeCollect, "retirada do restante não cobra de novo")
A:fire(p2, "CollectPickup")
task.wait(0.3)
check(bobShop.cargo.soda_can == 2, "retirar de novo não duplica")
bobShop.cargo = {}
bobShop.dock.soda_can = stockBeforeLoad + 2

print("Frota: comprar van, trocar de veículo, compra única")
local levelBefore = bobShop.level
bobShop.level = 1
A:fire(p2, "BuyVehicle", "van")
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.fleet.locked"
end, 3, "van bloqueada no nível 1")
A:fire(p2, "BuyVehicle", { "van" })
-- Espera o limite de chamadas (2 por vez, 1 a cada 2 s) recarregar.
task.wait(4.2)
bobShop.level = math.max(levelBefore, 5)
A:fire(p2, "DevCommand", "addCash", 100000)
task.wait(0.3)
local cashBeforeVan = bobProfile.personal.cash
A:fire(p2, "BuyVehicle", "van")
waitFor(function()
	return bobShop.fleet ~= nil and bobShop.fleet.owned.van == true
end, 3, "van comprada")
Vehicle._buy(p2, "van")
check(bobProfile.personal.cash == cashBeforeVan - Vehicles.VAN.price, "van cobrada uma vez")
check(bobShop.fleet.active == "pickup", "comprar não troca sozinho")
A:fire(p2, "SelectVehicle", "van")
waitFor(function()
	local ride = Vehicle._ride(p2)
	return bobShop.fleet.active == "van" and ride ~= nil and ride:GetAttribute("VehicleId") == "van"
end, 7, "van na rua no lugar da picape")
check(Vehicle._ride(p2):FindFirstChild("Crate24") ~= nil, "van mostra 24 caixas")
waitFor(function()
	local st = lastState(A, p2)
	return st and st.vehicle and st.vehicle.capacity == 24 and st.vehicle.active == "van"
end, 3, "capacidade da van no cliente")
A:fire(p2, "SelectVehicle", "truck")
waitFor(function()
	return lastNotify(A, p2)[1] == "notify.fleet.not_owned"
end, 3, "caminhão sem comprar não troca")
bobShop.cargo.soda_can = 20
Vehicle._select(p2, "pickup")
check(bobShop.fleet.active == "van", "carga maior que a picape impede a troca")
bobShop.cargo = {}
print("Motorista da frota: picape livre busca sozinha")
task.wait(1.1)
local lotsBefore = 0
for _ in bobShop.deliveries do
	lotsBefore += 1
end
A:fire(p2, "SetDriver", "soda_can", true)
waitFor(function()
	return bobShop.drivers ~= nil and bobShop.drivers.pickup ~= nil
end, 3, "motorista na picape (a van está em uso)")
check(bobShop.drivers.pickup.b == 12, "motorista leva a caçamba cheia")
ShopService._simulate(p2, 1)
local trip = nil
for _, d in bobShop.deliveries do
	if d.d == "pickup" then
		trip = d
	end
end
local sodaBox = Products.get("soda_can").boxCost
check(
	trip ~= nil and trip.b == 12 and trip.cost == sodaBox * 12,
	"viagem do motorista cobrada pelo preço de tabela"
)
-- Conta pelo livro-caixa (o saldo também muda com salários e missões no mesmo passo).
local function driverCharges(): number
	local n = 0
	for _, e in bobProfile.ledger.log do
		if e.reason == "supply.driver" and e.amount == sodaBox * 12 then
			n += 1
		end
	end
	return n
end
check(driverCharges() == 1, "cobrada uma vez")
ShopService._simulate(p2, 1)
check(driverCharges() == 1, "sem segunda cobrança com a viagem em andamento")
local trips = 0
for _, d in bobShop.deliveries do
	if d.d == "pickup" then
		trips += 1
	end
end
check(trips == 1, "uma viagem por vez")
Vehicle._select(p2, "pickup")
check(bobShop.fleet.active == "van", "veículo com motorista não troca")
task.wait(1.1)
A:fire(p2, "SetDriver", "soda_can", false)
waitFor(function()
	return bobShop.drivers.pickup == nil
end, 3, "motorista dispensado")

print("Carrinho do fornecedor: compra por unidade (V50)")
do
	local function supplyPaid(): number
		local n = 0
		for _, e in bobProfile.ledger.log do
			if e.reason == "supply.order" and e.from == "personal" then
				n += e.amount
			end
		end
		return n
	end
	local function clean()
		bobShop.deliveries, bobShop.orders, bobShop.drivers = {}, nil, nil
		bobShop.dock, bobShop.dockOpen = {}, nil
		bobShop.cargo, bobShop.cargoOpen = {}, nil
		bobShop.stock, bobShop.partial, bobShop.hand = {}, nil, nil
	end
	local soda, pasta = Products.get("soda_can"), Products.get("pasta")
	clean()
	bobShop.staff.stocker = 0
	bobShop.crew.stocker = nil
	A:fire(p2, "DevCommand", "addCash", 5000)
	A:fire(p2, "ShopOpen", false)
	task.wait(1.1)
	local before = supplyPaid()
	for _, bad in { {}, "x", { { p = "soda_can", u = -3 } }, { { p = "soda_can", u = 0.5 } } } do
		A:fire(p2, "PlaceOrder", "delivery", bad)
	end
	A:fire(p2, "PlaceOrder", "gratis", { { p = "soda_can", u = 5 } })
	task.wait(1.2)
	check(supplyPaid() == before and next(bobShop.deliveries) == nil, "pedidos forjados recusados")

	-- Entrega de 17 + 5 unidades, com preço do cliente ignorado.
	A:fire(
		p2,
		"PlaceOrder",
		"delivery",
		{ { p = "soda_can", u = 17, price = 0 }, { p = "pasta", u = 5 } }
	)
	waitFor(function()
		return lastNotify(A, p2)[1] == "notify.order.delivery"
	end, 3, "pedido de entrega aceito")
	local function up(product: any, units: number): number
		return math.ceil(product.boxCost * units * 1.15 / product.unitsPerBox - 1e-9)
	end
	check(
		supplyPaid() - before == up(soda, 17) + up(pasta, 5),
		"cobrou só as unidades pedidas, com a taxa de entrega"
	)
	local answer = A:remote("OrderPlaced"):last(p2)
	check(answer ~= nil and answer[1] == true, "cliente avisado para limpar o carrinho")
	ShopService.devRush(p2)
	check(
		bobShop.dock.soda_can == 1 and bobShop.dockOpen.soda_can == 5,
		"17 un. = 1 caixa cheia + 1 com 5"
	)
	check(bobShop.dockOpen.pasta == 5, "5 un. de macarrão numa caixa incompleta")

	-- Retirada: carrega sozinho se o veículo já está no pátio.
	clean()
	Vehicle._place(p2, bay)
	p2.Character.root.CFrame = roblox.CFrame.new(bay + roblox.Vector3.new(6, 1, 0))
	before = supplyPaid()
	task.wait(1.5) -- limite de pedidos recarrega
	A:fire(p2, "PlaceOrder", "pickup", { { p = "soda_can", u = 310 } })
	waitFor(function()
		return bobShop.cargo.soda_can == 24
	end, 3, "pedido de 310 un. (26 caixas): van cheia na primeira viagem")
	check(
		supplyPaid() - before == math.ceil(soda.boxCost * 310 / soda.unitsPerBox - 1e-9),
		"retirada paga o preço de tabela"
	)
	waitFor(function()
		local st = lastState(A, p2)
		return st and st.shop and st.shop.orders and st.vehicle.boxes == 24 and st.vehicle.dock
	end, 3, "pedido e ponto da doca no cliente")
	Vehicle._place(p2, dockCf.Position + roblox.Vector3.new(0, 2, 10))
	p2.Character.root.CFrame = roblox.CFrame.new(dockCf.Position + roblox.Vector3.new(4, 3, 10))
	A:fire(p2, "UnloadCargo")
	waitFor(function()
		return next(bobShop.cargo) == nil
	end, 3, "primeira viagem na doca")
	Vehicle._place(p2, bay)
	p2.Character.root.CFrame = roblox.CFrame.new(bay + roblox.Vector3.new(6, 1, 0))
	local paid = supplyPaid()
	A:fire(p2, "CollectPickup")
	waitFor(function()
		return bobShop.orders == nil
	end, 3, "segunda viagem encerra o pedido")
	check(bobShop.cargo.soda_can == 1 and bobShop.cargoOpen.soda_can == 10, "1 cheia + 1 com 10")
	check(supplyPaid() == paid, "segunda viagem não cobra")
	bobShop.cargo, bobShop.cargoOpen = {}, nil

	task.wait(1.5)
	-- Motorista avulso: preço de tabela + salário; o veículo fica ocupado.
	A:fire(p2, "PlaceOrder", "driver", { { p = "soda_can", u = 30 } })
	waitFor(function()
		return lastNotify(A, p2)[1] == "notify.order.driver"
	end, 3, "motorista saiu para buscar")
	local lot = bobShop.deliveries[`L{bobShop.lotSeq}`]
	check(lot and lot.d == "pickup" and lot.u == 30 and lot.b == 3, "viagem na picape livre")
	task.wait(1.5)
	A:fire(p2, "PlaceOrder", "driver", { { p = "soda_can", u = 30 } })
	waitFor(function()
		return lastNotify(A, p2)[1] == "notify.supply.no_vehicle"
	end, 3, "sem outro veículo livre, motorista recusado")
	Vehicle._select(p2, "pickup")
	check(bobShop.fleet.active == "van", "veículo em viagem não pode ser chamado")

	A:service("BrandService")._filter = function(text: string): string?
		return text
	end
	A:fire(p2, "SupplyFavorite", "soda_can", true)
	A:fire(p2, "SupplyFavorite", "nao_existe", true)
	A:fire(p2, "SaveSupplyList", "Semana", { { p = "soda_can", u = 17 } })
	A:fire(p2, "SaveSupplyView", { sort = "cheap", f = { "low" } })
	waitFor(function()
		local sent = A:remote("SupplySync"):last(p2)
		return sent and sent[1].fav.soda_can and sent[1].lists[1] and sent[1].lists[1].n == "Semana"
	end, 3, "favorito e lista salvos")
	check(bobProfile.supply.fav.nao_existe == nil, "produto inexistente não vira favorito")
	check(bobProfile.supply.view.sort == "cheap", "filtros salvos")
	A:fire(p2, "SaveSupplyCart", { { p = "soda_can", u = 5 }, { p = "nao_existe", u = 2 } })
	task.wait(0.1)
	check(
		#bobProfile.supply.cart == 1 and bobProfile.supply.cart[1].u == 5,
		"carrinho guardado, sem produto inexistente"
	)
	A:fire(p2, "SaveSupplyCart", { { p = "soda_can", u = -5 } })
	A:fire(p2, "SaveSupplyCart", {})
	task.wait(0.1)
	check(bobProfile.supply.cart == nil, "carrinho esvaziado também é guardado")
	check(
		(require("../../src/server/Core/ProfileSchema").validate(bobProfile)),
		"perfil com pedidos novos continua válido"
	)
	clean()
end
bobShop.level = levelBefore

print("Marca: nome filtrado, letreiro e placa do terreno")
local Brand = A:service("BrandService")
Brand._filter = function(text: string, _userId: number): string?
	if string.find(string.lower(text), "palavrao") then
		return (string.gsub(text, ".", "#"))
	end
	return text
end
check(placeAnywhere("brand_fascia") == 1, "letreiro da marca construído")
A:fire(p2, "SetBrand", "  Mercado   Bob  ", 3)
waitFor(function()
	return bobProfile.brand ~= nil and bobProfile.brand.n == "Mercado Bob"
end, 3, "marca salva já limpa")
check(bobProfile.brand.c == 3, "cor da marca salva")
A:fire(p2, "SaveFolder", "  Minha   loja ")
waitFor(function()
	return bobProfile.settings.folders ~= nil
end, 3, "pasta de favoritos criada")
check(bobProfile.settings.folders[1].n == "Minha loja", "nome da pasta salvo limpo")
A:fire(p2, "SaveFolder", "palavrao")
A:fire(p2, "ToggleFolderItem", "Minha loja", "wall")
A:fire(p2, "ToggleFolderItem", "Minha loja", "nao_existe")
task.wait(0.1)
check(
	#bobProfile.settings.folders == 1
		and bobProfile.settings.folders[1].i.wall == true
		and bobProfile.settings.folders[1].i.nao_existe == nil,
	"pasta: nome filtrado e peça inexistente recusados"
)
local _, bobModel = EstateService.territoryOf(p2)
check(bobModel:GetAttribute("Brand") == "Mercado Bob", "placa do terreno com a marca")
local fasciaFound = false
for _, m in bobModel.Items:GetChildren() do
	local sign = m:FindFirstChild("Sign")
	local gui = sign and sign:FindFirstChild("Brand")
	if gui and gui.Label.Text == "Mercado Bob" then
		fasciaFound = true
	end
end
check(fasciaFound, "letreiro mostra o nome")
task.wait(5.2)
Brand._set(p2, "Loja palavrao", 2)
check(lastNotify(A, p2)[1] == "notify.brand.filtered", "nome censurado é recusado")
check(bobProfile.brand.n == "Mercado Bob", "marca não muda com nome censurado")
Brand._set(p2, "ab", 2)
check(lastNotify(A, p2)[1] == "notify.brand.length", "nome curto recusado")
Brand._filter = function(): string?
	return nil
end
Brand._set(p2, "Outra Loja", 2)
check(lastNotify(A, p2)[1] == "notify.brand.filterFail", "filtro fora do ar não salva")
check(bobProfile.brand.n == "Mercado Bob", "marca intacta sem filtro")
A:fire(p2, "SetBrand", "Loja", 99)
task.wait(0.3)
check(bobProfile.brand.c == 3, "cor forjada recusada")

print("Divulgação: campanha paga uma vez e aumenta chegadas")
local CampaignLogic = require("../../src/shared/Logic/CampaignLogic")
local cashCampaign = bobProfile.personal.cash
local seqCampaign = bobShop.campaignSeq or 0
ShopService._startCampaign(p2, "flyers")
check(bobShop.campaigns and bobShop.campaigns.flyers ~= nil, "panfletos no ar")
check(bobProfile.personal.cash == cashCampaign - 300, "campanha cobrada")
ShopService._startCampaign(p2, "flyers")
check(lastNotify(A, p2)[1] == "notify.campaign.active", "não cobra de novo com a campanha no ar")
check(bobProfile.personal.cash == cashCampaign - 300, "cobrada uma vez só")
check(bobShop.campaignSeq == seqCampaign + 1, "número da campanha avançou")
-- Desbloqueio pelo nível da empresa (o mesmo do HUD), não um campo parado.
local levelRadio = bobShop.level
bobShop.level = 1
ShopService._startCampaign(p2, "radio")
check(bobShop.campaigns.radio == nil, "rádio bloqueado com a empresa no nível 1")
bobShop.level = 3
ShopService._startCampaign(p2, "radio")
check(bobShop.campaigns.radio ~= nil, "rádio liberado com a empresa no nível 3")
bobShop.level = levelRadio
local lastBucket = bobProfile.finance and bobProfile.finance.b[#bobProfile.finance.b]
check(lastBucket ~= nil and lastBucket.e >= 300, "gráfico de finanças registrou a saída")
waitFor(function()
	local st = lastState(A, p2)
	return st and st.finance and #st.finance == 24
end, 3, "série do gráfico no cliente")
local boostNow = CampaignLogic.boost(bobShop, bobProfile.estate.layout, os.time())
check(boostNow >= 1.2, "chegadas aumentadas")
A:fire(p2, "StartCampaign", "free_money")
task.wait(0.3)
check(bobShop.campaigns.free_money == nil, "campanha inventada recusada")
bobShop.campaigns.flyers = os.time() - 1
ShopService._simulate(p2, 1)
check(bobShop.campaigns.flyers == nil, "campanha vencida sai")

print("Iluminação: luzes construídas acendem ao entardecer")
WorldService.setClock(12)
check(placeAnywhere("string_lights") == 1, "varal de luzes construído")
local function bulbLights(): (number, number)
	local on, total = 0, 0
	for _, d in bobModel.Items:GetDescendants() do
		if d:GetAttribute("Night") == true then
			total += 1
			if d.Enabled then
				on += 1
			end
		end
	end
	return on, total
end
local onDay, totalLights = bulbLights()
check(totalLights > 0 and onDay == 0, "de dia as luzes ficam apagadas")
WorldService.setClock(18.2)
local onDusk = bulbLights()
check(onDusk == totalLights, "ao entardecer todas acendem")
WorldService.setClock(12)

print("Empréstimo de emergência: crédito único e parcelas com reserva")
local Loan = A:service("LoanService")
local cashLoan = bobProfile.personal.cash
Loan._take(p2, 2_050)
check(bobProfile.loan == nil or bobProfile.loan.owe == 0, "valor quebrado recusado")
Loan._take(p2, 2_000)
check(bobProfile.loan and bobProfile.loan.owe == 2_200, "dívida com 10% de juros")
check(bobProfile.personal.cash == cashLoan + 2_000, "empréstimo creditado")
Loan._take(p2, 2_000)
check(lastNotify(A, p2)[1] == "notify.loan.active", "segundo empréstimo recusado")
check(bobProfile.personal.cash == cashLoan + 2_000, "creditado uma vez só")
Loan.tick(p2)
check(bobProfile.loan.owe == 2_200 - 110 and bobProfile.loan.n == 1, "parcela automática")
Loan._repay(p2)
check(bobProfile.loan.owe == 0, "quitado de uma vez")
check(bobProfile.personal.cash == cashLoan + 2_000 - 2_200, "pagou exatamente a dívida")
Loan.tick(p2)
check(bobProfile.personal.cash == cashLoan - 200, "sem dívida, nada é cobrado")

print("Ajustes: idioma escolhido pelo jogador")
local localeBefore = bobProfile.settings.locale
A:fire(p2, "SetLocale", "en")
waitFor(function()
	return bobProfile.settings.locale == "en"
end, 3, "idioma trocado para inglês")
A:fire(p2, "SetLocale", "fr")
task.wait(0.3)
check(bobProfile.settings.locale == "en", "idioma sem suporte recusado")
bobProfile.settings.locale = localeBefore

print("Ajustes: gráficos e volumes só guardam a escolha")
A:fire(p2, "SetUi", 2, true)
waitFor(function()
	local ui = bobProfile.settings.ui
	return ui ~= nil and ui.map == 2 and ui.fold == true
end, 3, "minimapa e menu recolhido guardados")
A:fire(p2, "SetGraphics", { p = "low", o = { shadows = 2 }, v = { master = 5 } })
waitFor(function()
	return bobProfile.settings.gfx ~= nil and bobProfile.settings.gfx.p == "low"
end, 3, "nível gráfico guardado no perfil")
A:fire(p2, "SetGraphics", { p = "low", o = { cash = 9 }, v = {} })
A:fire(p2, "SetGraphics", { p = "low", o = { shadows = 99 }, v = {} })
task.wait(0.3)
check(
	bobProfile.settings.gfx.o.cash == nil and bobProfile.settings.gfx.o.shadows == 2,
	"opção desconhecida ou fora da faixa recusada"
)

print("Caixa cercado por paredes não vende (cliente não paga através da parede)")
do
	local BuildLogicT = require("../../src/shared/Logic/BuildLogic")
	local CatalogT = require("../../src/shared/Config/Catalog")
	local layoutB = bobProfile.estate.layout
	local tills = {}
	for pid, e in layoutB do
		if type(e) == "table" and (e.i == "checkout" or e.i == "counter") then
			table.insert(tills, pid)
		end
	end
	check(#tills > 0, "Bob tem caixa")
	local front = { [0] = 2, [1] = 3, [2] = 0, [3] = 1 }
	local stepFront = { [0] = { 0, 1 }, [1] = { -1, 0 }, [2] = { 0, -1 }, [3] = { 1, 0 } }
	local before = bobProfile.estate.seq
	local entries = {}
	for _, pid in tills do
		local e = layoutB[pid]
		local item = CatalogT.get(e.i)
		local inside = {}
		local cells = BuildLogicT.cells(item, e.x, e.z, e.r)
		for _, c in cells do
			inside[`{c[1]},{c[2]}`] = true
		end
		local st = stepFront[e.r % 4]
		for _, c in cells do
			if not inside[`{c[1] + st[1]},{c[2] + st[2]}`] then
				table.insert(
					entries,
					{ i = "wall", x = c[1], z = c[2], f = e.f or 0, r = front[e.r % 4] }
				)
			end
		end
	end
	local built = BuildServiceA.devBuild(p2, entries)
	check(built == #entries, `paredes na frente de todos os caixas ({built}/{#entries})`)
	local servable = ShopService.servableLayout(bobProfile)
	local open = 0
	for _, pid in tills do
		if servable[pid] then
			open += 1
		end
	end
	check(open == 0, "caixas cercados saem do layout dos clientes")
	local salesWalled = bobShop.stats.sales
	local wasOpen = bobShop.open
	bobShop.open = true
	for _ = 1, 90 do
		ShopService._simulate(p2, 1)
	end
	check(bobShop.stats.sales == salesWalled, "nenhuma venda com todos os caixas cercados")
	-- Tira as paredes de teste: os caixas voltam a atender.
	local newPids = {}
	for pid, e in layoutB do
		if type(e) == "table" and e.i == "wall" and tonumber(string.sub(pid, 2)) > before then
			table.insert(newPids, pid)
		end
	end
	for _, pid in newPids do
		layoutB[pid] = nil
	end
	check(
		ShopService.servableLayout(bobProfile)[tills[1]] ~= nil,
		"sem parede o caixa volta a atender"
	)
	bobShop.open = wasOpen
end

print("Multijogador: um jogador não mexe no terreno nem na empresa do outro")
local anaPids = {}
for pid in profile.estate.layout do
	table.insert(anaPids, pid)
end
check(#anaPids > 0, "Ana tem itens construídos")
local anaCount = #anaPids
local bobLogCross = #bobProfile.ledger.log
for k = 1, math.min(3, #anaPids) do
	A:fire(p2, "RemoveItem", anaPids[k])
	A:fire(p2, "PaintItem", anaPids[k], 1)
end
task.wait(0.5)
local anaAfter = 0
for _ in profile.estate.layout do
	anaAfter += 1
end
check(anaAfter == anaCount, "itens da Ana intactos")
local soldCross = false
for i = bobLogCross + 1, #bobProfile.ledger.log do
	if bobProfile.ledger.log[i].reason == "build.sell" then
		soldCross = true
	end
end
check(not soldCross, "Bob não ganhou nada vendendo item alheio")

print("Ana sai: salvamento e liberação do território")
local finalCash = profile.personal.cash
A.players:remove(p1)
waitFor(function()
	local saved = dataStores:peek("dev_Profiles_v1", "user_101")
	return saved ~= nil and saved.meta.lock == nil
end, 5, "perfil salvo e trava liberada")
local saved = dataStores:peek("dev_Profiles_v1", "user_101")
check(saved and saved.data.personal.cash == finalCash, "saldo salvo")
check(
	t1:GetAttribute("OwnerUserId") == 0 and status:GetAttribute("T1") == "",
	"T1 liberado no servidor A"
)
waitFor(function()
	return t1:FindFirstChild("Leaving") == nil
end, 5, "peças de Ana saem do mundo")
check(itemCount(t1:FindFirstChild("Items")) == 0, "construções de Ana somem do servidor A")
check(
	t1.Parcels:FindFirstChild("P2_1"):GetAttribute("Owned") == false,
	"parcelas voltam a ser gramado"
)

print("Servidor B: Ana volta em outro servidor")
local B = bootServer(dataStores, "job-B")
local pB = B.players:add(101, "Ana", "pt-br")
pB:spawn(roblox.Vector3.new(0, 5, 0))
local DataB = B:service("DataService")
local EstateB = B:service("EstateService")
waitFor(function()
	return DataB.getProfile(pB) ~= nil and EstateB.territoryId(pB) ~= nil
end, 5, "perfil e território de Ana no servidor B")
local profileB = DataB.getProfile(pB)
check(profileB and profileB.personal.cash == finalCash, "saldo persistiu")
check(
	profileB and profileB.estate.parcels["2,1"] and profileB.estate.floors == 2,
	"parcelas e andares persistiram"
)
check(EstateB.territoryId(pB) == "T1", "volta para o mesmo território (T1)")
local t1B = B.workspace.City.Territories.T1
local countB = 0
for _ in profileB.estate.layout do
	countB += 1
end
task.wait(0.3)
check(
	countB == layoutCount and itemCount(t1B.Items) == countB,
	"construções reaparecem no servidor B"
)
check(t1B.Parcels.P2_1:GetAttribute("Owned") == true, "parcela comprada pavimentada no servidor B")
local entranceB = B:service("WorldService").entrance("T1")
check(
	(pB.Character.root.Position - entranceB.Position).Magnitude < 0.01,
	"ao entrar, Ana é levada ao território"
)

print("Premium (teste): libera as 25 parcelas e os andares 8 a 10")
B:fire(pB, "DevCommand", "unlockPremium")
task.wait(0.2)
local parcelsB = 0
for _ in profileB.estate.parcels do
	parcelsB += 1
end
check(parcelsB == 15, "parcelas: inicial + 1 comprada + 13 premium = 15")
check(profileB.estate.premiumFloors == true, "andares 8 a 10 liberados")
local stB = lastState(B, pB)
waitFor(function()
	stB = lastState(B, pB)
	return stB and stB.estate and #stB.estate.passes == 3
end, 3, "estado com os 3 passes")
check(stB and #stB.estate.passes == 3, "estado mostra os 3 passes")

print("Desligamento do servidor B salva todos")
B:shutdown()
local savedB = dataStores:peek("dev_Profiles_v1", "user_101")
check(savedB and savedB.meta.lock == nil, "trava liberada no desligamento")
check(savedB and savedB.data.estate.premiumFloors == true, "premium salvo")

print("Modo de teste: negócios prontos sem tocar no progresso salvo")
do
	local real = DataService.getProfile(p2)
	local realCash = real.personal.cash
	local realItems = 0
	for _ in real.estate.layout do
		realItems += 1
	end
	A:fire(p2, "DevCommand", "sandbox")
	waitFor(function()
		return A:service("DataService").inSandbox(p2)
	end, 5, "modo de teste ligado")
	local sb = DataService.getProfile(p2)
	check(sb ~= real, "perfil do modo de teste é outro")
	check((sb.shop.staff.cashier or 0) == 1, "modo de teste já começa com um caixa contratado")
	local have = {}
	for _, e in sb.estate.layout do
		have[e.i] = (have[e.i] or 0) + 1
	end
	check((have.service_bay or 0) >= 1, "oficina montada")
	check((have.cinema_screen or 0) == 1 and (have.cinema_seats or 0) >= 1, "cinema montado")
	check((have.locker_bank or 0) == 1 and (have.treadmill or 0) == 1, "academia montada")
	check(
		(have.hotel_room_single or 0) >= 1 and (have.hotel_room_double or 0) >= 1,
		"hotel montado no modo de teste"
	)
	check((have.car_showcase or 0) >= 1, "concessionária montada no modo de teste")
	check((have.acai_station or 0) >= 1, "estação de açaí montada no modo de teste")
	local stocked = false
	for pid, e in sb.estate.layout do
		if e.i == "acai_station" then
			local st = sb.shop.station and sb.shop.station[pid]
			stocked = st ~= nil and (st.acai or 0) > 0 and (st.cup_500 or 0) > 0
		end
	end
	check(stocked, "estação de açaí abastecida")
	local roof, walls = 0, 0
	for _, e in sb.estate.layout do
		if e.i == "floor_slab" and e.f == 1 and e.x >= 66 and e.z >= 28 then
			roof += 1
		elseif
			(e.i == "wall" or e.i == "wall_door")
			and e.x >= 66
			and e.x <= 73
			and e.z >= 28
			and e.z <= 38
		then
			walls += 1
		end
	end
	check(roof == 6 and walls >= 38, `cinema fechado: teto {roof}, paredes {walls}`)
	check(
		(have.awning or 0) == 2 and (have.pastry_case or 0) == 1 and (have.lantern_post or 0) == 2,
		"loja de esquina montada (cena piloto)"
	)
	for _ = 1, 150 do
		ShopService._simulate(p2, 1)
	end
	local cine = sb.businesses.cinema
	local gym = sb.businesses.gym
	check(cine ~= nil and cine.revenue > 0, "cinema vende no modo de teste")
	check(gym ~= nil and gym.revenue > 0, "academia vende no modo de teste")
	-- Cerca com vidro todo objeto de hotel, academia, cinema, oficina,
	-- concessionária e banco: param de receber gente e voltam sem o vidro.
	do
		local AccessService = A:service("AccessService")
		local shared = A.place:GetService("ReplicatedStorage").Shared
		local Catalog = A.require(shared.Config.Catalog)
		local BuildLogic = A.require(shared.Logic.BuildLogic)
		local Store = A.require(shared.Config.Store)
		local groups = {
			Store.HOTEL_ROOMS,
			Store.GYM_MACHINES,
			Store.CINEMA_ROWS,
			Store.WORKSHOP_BAYS,
			Store.DEALER_SPOTS,
			Store.ATMS,
			Store.TELLERS,
		}
		local layout = sb.estate.layout
		local fenced, added, total = {}, {}, 0
		AccessService.refresh(p2)
		for pid, e in table.clone(layout) do
			local mine = false
			for _, set in groups do
				mine = mine or set[e.i] ~= nil
			end
			if mine then
				total += 1
				check(
					not AccessService.inoperative(sb)[pid],
					`acesso: {e.i} do modo de teste funciona`
				)
				fenced[pid] = true
				local inside = {}
				local cells = BuildLogic.cells(Catalog.get(e.i), e.x, e.z, e.r)
				for _, c in cells do
					inside[`{c[1]}_{c[2]}`] = true
				end
				for _, c in cells do
					for r, d in { [0] = { 0, -1 }, { 1, 0 }, { 0, 1 }, { -1, 0 } } do
						if not inside[`{c[1] + d[1]}_{c[2] + d[2]}`] then
							local id = `p9{#added + 10000}`
							layout[id] =
								{ i = "wall_glass", x = c[1], z = c[2], f = e.f or 0, r = r, t = 0 }
							table.insert(added, id)
						end
					end
				end
			end
		end
		AccessService.refresh(p2)
		local stopped = 0
		for pid in fenced do
			stopped += if AccessService.inoperative(sb)[pid] then 1 else 0
		end
		check(total > 0 and stopped == total, `acesso: {stopped} de {total} objetos cercados param`)
		-- Deixa terminar quem já estava lá dentro.
		for _ = 1, 150 do
			ShopService._simulate(p2, 1)
		end
		local names = { "hotel", "gym", "cinema", "workshop", "dealer", "bank" }
		local function revenue(): { [string]: number }
			local out = {}
			for _, n in names do
				out[n] = sb.businesses[n] and sb.businesses[n].revenue or 0
			end
			return out
		end
		local lot = 0
		for _ in sb.shop.dealer and sb.shop.dealer.lot or {} do
			lot += 1
		end
		-- Peças da oficina também vendem na prateleira, pelo caixa da loja (que
		-- o modo de teste já contrata): fora desta conta, só os serviços.
		local keepCashier = sb.shop.staff.cashier
		sb.shop.staff.cashier = 0
		for _ = 1, 30 do
			ShopService._simulate(p2, 1)
		end
		local closed = revenue()
		for _ = 1, 150 do
			ShopService._simulate(p2, 1)
		end
		local after = revenue()
		sb.shop.staff.cashier = keepCashier
		for _, n in names do
			check(
				after[n] == closed[n],
				`acesso: {n} não fatura cercado ({closed[n]} -> {after[n]})`
			)
		end
		local lotAfter = 0
		for _ in sb.shop.dealer and sb.shop.dealer.lot or {} do
			lotAfter += 1
		end
		check(lotAfter == lot, "acesso: carros do pátio não somem")
		for _, id in added do
			layout[id] = nil
		end
		AccessService.refresh(p2)
		-- Uma sessão inteira do cinema (venda, filme e limpeza) cabe no prazo.
		for _ = 1, 600 do
			-- Sem faxineiro os aparelhos ficam sujos e a academia enche.
			for pid in fenced do
				ShopService._cleanPlace(p2, pid)
			end
			ShopService._simulate(p2, 1)
			local now = revenue()
			if now.gym > after.gym and now.cinema > after.cinema then
				break
			end
		end
		check(
			revenue().gym > after.gym and revenue().cinema > after.cinema,
			"acesso: sem o vidro academia e cinema voltam a faturar"
		)
	end
	-- Cenas do Modo de teste: levam o jogador e preparam o estado.
	local function rootPos(): Vector3?
		local r = p2.Character and p2.Character:FindFirstChild("HumanoidRootPart")
		return if r then (r :: any).CFrame.Position else nil
	end
	local before = rootPos()
	A:fire(p2, "DevCommand", "scene", 6)
	task.wait(0.3)
	local half, empty = false, true
	for pid, e in sb.estate.layout do
		if e.i == "fridge_drinks" then
			half = sb.shop.shelves[pid] ~= nil and sb.shop.shelves[pid].u == 30
		elseif e.i == "fridge_dairy" then
			empty = sb.shop.shelves[pid] == nil
		end
	end
	check(half and empty, "cena das geladeiras: meia e vazia")
	local after = rootPos()
	check(before == nil or (after ~= nil and (after - before).Magnitude > 1), "cena leva o jogador")
	A:fire(p2, "DevCommand", "scene", 4)
	task.wait(0.5)
	check(ShopService.cinemaShowing(p2), "cena do cinema: sessão em exibição")
	-- Cena de compra única: um cliente só, que procura a bebida da geladeira.
	-- Quem já estava pagando termina de pagar (não dá para desistir no caixa);
	-- a cena conta só os clientes que chegam depois dela.
	local soloSeq = ShopService._sim(p2).seq
	A:fire(p2, "DevCommand", "scene", 8)
	task.wait(0.3)
	-- QA de tela 0bo: entra pela porta da loja da geladeira e paga no caixa
	-- dela (antes vinha da porta do supermercado, a 37+ studs).
	local soloPts = ShopService._points(p2)
	local fridgeAt: any = nil
	for pid, e in sb.estate.layout do
		if e.i == "fridge_drinks" and soloPts and soloPts.shelves[pid] then
			fridgeAt = soloPts.shelves[pid]
		end
	end
	check(
		soloPts ~= nil
			and fridgeAt ~= nil
			and (soloPts.inside - fridgeAt).Magnitude < 45
			and #soloPts.lanes > 0
			and (soloPts.lanes[1] - fridgeAt).Magnitude < 45,
		"cena de compra única: porta e caixa da loja da geladeira"
	)
	local soloMax = 0
	local soloSales0 = sb.shop.stats.sales
	local soloStates: { [string]: number } = {}
	local soloCap = ShopService._sim(p2).crowdCap
	local soloBack = false
	for _ = 1, 120 do
		ShopService._simulate(p2, 1)
		-- Teste de 30 min: quando o cliente da cena sai, a multidão de antes
		-- volta (antes ficava em 1 para sempre).
		if ShopService._sim(p2).crowdCap ~= 1 then
			soloBack = true
			break
		end
		local alive = 0
		for _, c in ShopService._sim(p2).customers do
			if c.state ~= "walkOut" and c.id > soloSeq then
				alive += 1
			end
		end
		soloMax = math.max(soloMax, alive)
	end
	check(soloMax == 1, `cena de compra única: um cliente por vez ({soloMax})`)
	check(
		soloCap == 1 and soloBack,
		"cena de compra única: a multidão volta quando o cliente sai"
	)
	for _, c in ShopService._sim(p2).customers do
		soloStates[c.state] = (soloStates[c.state] or 0) + 1
	end
	local stateText = {}
	for k, v in soloStates do
		table.insert(stateText, `{k}={v}`)
	end
	check(
		sb.shop.stats.sales > soloSales0,
		`cena de compra única: o cliente paga no caixa ({sb.shop.stats.sales - soloSales0} vendas; {table.concat(
			stateText,
			" "
		)}; caixas {sb.shop.staff.cashier or 0})`
	)
	-- QA de tela cb7785a: a placa dizia 30 latas e a geladeira estava vazia
	-- no jogo. Agora pelo caminho do jogo: o GoodsController do cliente sobre
	-- o modelo que o servidor montou, com perda da pasta (streaming) e
	-- atributo que muda sem sinal.
	do
		local Goods = A.require(
			A.place:GetService("StarterPlayer").StarterPlayerScripts.Client.Controllers.GoodsController
		)
		local fridgePid = nil
		for pid, e in sb.estate.layout do
			if e.i == "fridge_drinks" and sb.shop.shelves[pid] and sb.shop.shelves[pid].u > 0 then
				fridgePid = pid
			end
		end
		local fm = nil
		for _, d in A.workspace:GetDescendants() do
			if
				d:IsA("Model")
				and d.Name == fridgePid
				and d:GetAttribute("ItemId") == "fridge_drinks"
			then
				fm = d
			end
		end
		local hasAsset = fm ~= nil and fm:FindFirstChild("Asset") ~= nil
		Goods.scan(false)
		local eye = fm
			and fm.PrimaryPart
			and fm.PrimaryPart.CFrame.Position + roblox.Vector3.new(0, 3, 14)
		local want = 0
		if fm then
			want = (fm:GetAttribute("Units") or 0) - (fm:GetAttribute("Held") or 0)
		end
		if eye then
			Goods.step(eye)
		end
		local n1 = if fm then Goods.shown(fm) else 0
		if fm and eye then
			local wrote = Goods.labels(eye)
			local again = Goods.labels(eye)
			check(wrote > 0 and wrote <= 36 and again == wrote, `rótulos dentro do teto ({wrote})`)
			check(Goods.shown(fm) == n1, "rótulo não conta como mercadoria")
			Goods.labels(eye + roblox.Vector3.new(500, 0, 0))
			local left = 0
			for _, d in fm:GetDescendants() do
				left += if d.Name == "PackLabel" then 1 else 0
			end
			check(left == 0, "rótulos somem de longe")
		end
		check(
			fm ~= nil and fm:FindFirstChild("Goods") ~= nil and n1 > 0 and n1 <= 60 and want > 0,
			`cena 8: geladeira com mercadoria no cliente ({n1} peças para {want}; modelo importado: {hasAsset}; estado {fm and fm:GetAttribute(
				"GoodsState"
			)} {fm and fm:GetAttribute("GoodsError")})`
		)
		-- Streaming tirou a pasta: a próxima volta monta de novo.
		if fm and eye then
			local folder = fm:FindFirstChild("Goods")
			if folder then
				folder.Parent = nil
			end
			Goods.step(eye)
		end
		local n2 = if fm then Goods.shown(fm) else 0
		check(n2 == n1 and n2 > 0, `cena 8: mercadoria volta depois do streaming ({n2})`)
		-- Estoque mudou sem o sinal chegar: a volta de conferência acerta.
		if fm and eye then
			fm:SetAttribute("Units", 5)
			fm:SetAttribute("Held", 0)
			Goods.step(eye)
		end
		local n3 = if fm then Goods.shown(fm) else -1
		if fm and eye then
			fm:SetAttribute("Units", 0)
			Goods.step(eye)
		end
		local n4 = if fm then Goods.shown(fm) else -1
		check(n3 == 5 and n4 == 0, `cena 8: geladeira acompanha o estoque (5 -> {n3}, 0 -> {n4})`)
		-- Moda: a arara mostra o estoque no lugar das roupas de enfeite.
		do
			local shared = A.place:GetService("ReplicatedStorage").Shared
			local item = A.require(shared.Config.Catalog).get("clothes_rack")
			local rack = A.require(shared.Build.ItemModel).build({
				Instance = roblox.Instance,
				Vector3 = roblox.Vector3,
				CFrame = roblox.CFrame,
				Color3 = roblox.Color3,
				Enum = roblox.Enum,
			}, item, 4, roblox.CFrame.new(0, 500, 0), { floors = 1, floorHeight = 12 })
			rack:SetAttribute("ItemId", "clothes_rack")
			rack:SetAttribute("Product", "fashion_tshirt_m")
			rack:SetAttribute("Units", 12)
			rack.Parent = A.workspace
			local function samples(): number
				local n = 0
				for _, d in rack:GetChildren() do
					if string.find(d.Name, "^Cloth%d") and d.Transparency < 1 then
						n += 1
					end
				end
				return n
			end
			local before = samples()
			Goods.scan(false)
			Goods.step(roblox.Vector3.new(0, 503, 10))
			local hung, left = Goods.shown(rack), samples()
			rack:SetAttribute("Product", "fashion_sneakers_40")
			rack:SetAttribute("Units", 5)
			Goods.step(roblox.Vector3.new(0, 503, 10))
			local boxes = Goods.shown(rack)
			local wrote = Goods.labels(roblox.Vector3.new(0, 503, 10))
			Goods.step(roblox.Vector3.new(1e6, 0, 1e6))
			check(
				before == 5
					and hung == 12
					and left == 0
					and boxes == 5
					and wrote > 0
					and samples() == 5,
				`arara mostra o estoque ({hung} camisetas, {boxes} caixas, {wrote} rótulos, enfeite {before}/{left}/{samples()}; {rack:GetAttribute(
					"GoodsError"
				)})`
			)
			rack.Parent = nil
		end
		-- Longe: apaga tudo (e não deixa peças para o resto do teste).
		Goods.step(roblox.Vector3.new(1e6, 0, 1e6))
		check(fm == nil or fm:FindFirstChild("Goods") == nil, "cena 8: mercadoria some de longe")
		ShopService.devRefresh(p2)
	end
	A:fire(p2, "DevCommand", "crowd", 12)
	task.wait(0.1)
	-- C2: clientes só-dados (desenhados no aparelho). Mesma venda, reserva e
	-- desistência; no servidor só um Model sem peças por cliente.
	A:fire(p2, "DevCommand", "crowdDevice", 1)
	task.wait(0.1)
	local vis = ShopService._visuals(p2)
	vis.walkSpeed, vis.pickPause = 120, 0.05
	local sb2 = DataService.getProfile(p2)
	for pid, e in sb2.estate.layout do
		local d = Store.DISPLAYS[e.i]
		if d and not d.sections then
			for _, p in Products.LIST do
				if p.display == d.kind and (p.unlockLevel or 1) <= 1 and not p.segment then
					sb2.shop.shelves[pid] = { p = p.id, u = 40 }
					break
				end
			end
		end
	end
	sb2.shop.staff.cashier = 2
	ShopService.devRefresh(p2)
	local sales0 = sb2.shop.stats.sales
	local ghostSeen, partsSeen, pathSeen = 0, 0, false
	for _ = 1, 160 do
		ShopService._simulate(p2, 1)
		task.wait(0.03)
		for _, m in vis.folder:GetChildren() do
			if m:IsA("Model") and m:GetAttribute("Crowd") ~= nil then
				ghostSeen += 1
				for _, d in m:GetDescendants() do
					if d:IsA("BasePart") then
						partsSeen += 1
					end
				end
				if type(m:GetAttribute("Path")) == "string" and #m:GetAttribute("Path") > 12 then
					pathSeen = true
				end
			end
		end
	end
	check(
		ghostSeen > 0 and partsSeen == 0,
		`C2: clientes só-dados, sem peças ({ghostSeen}/{partsSeen})`
	)
	check(pathSeen, "C2: trecho publicado para o aparelho")
	check(
		sb2.shop.stats.sales > sales0,
		`C2: venda com clientes só-dados ({sb2.shop.stats.sales - sales0})`
	)
	local reservedOk = true
	for key, n in ShopService._sim(p2).reserved or {} do
		local units = sb2.shop.shelves[key] and sb2.shop.shelves[key].u or 0
		if n > units then
			reservedOk = false
		end
	end
	check(reservedOk, "C2: reserva nunca passa do estoque")
	A:fire(p2, "DevCommand", "crowdDevice", 0)
	task.wait(0.1)
	-- Shopping demonstrativo, parte 1: montado pelas regras do jogador, sem
	-- nenhum item recusado, com expositores cheios e vendas no térreo.
	-- Teste de tela adf62c0: a lotação escolhida antes de montar o shopping
	-- se perdia (12 fixos com 100 escolhidos).
	-- Terreno vazio (pedido do PC): perfil de teste sem nenhuma peça; o real
	-- continua igual.
	do
		local realCash = real.personal.cash
		local realItems = 0
		for _ in real.estate.layout do
			realItems += 1
		end
		A:fire(p2, "DevCommand", "emptyLot")
		task.wait(0.2)
		local lot = DataService.getProfile(p2)
		local n = 0
		for _ in lot.estate.layout do
			n += 1
		end
		local after = 0
		for _ in real.estate.layout do
			after += 1
		end
		check(
			DataService.inSandbox(p2) and lot ~= real and n == 0,
			`terreno vazio: modo de teste sem peças ({n})`
		)
		check(
			real.personal.cash == realCash and after == realItems,
			"terreno vazio: perfil real intacto"
		)
	end
	A:fire(p2, "DevCommand", "crowd", 100)
	task.wait(0.1)
	A:fire(p2, "DevCommand", "mall")
	task.wait(0.3)
	check(
		ShopService._sim(p2).crowdCap == 100,
		`lotação do teste continua depois de montar o shopping ({ShopService._sim(p2).crowdCap})`
	)
	local mall = DataService.getProfile(p2)
	local mallItems, mallSpots = 0, 0
	for _, e in mall.estate.layout do
		mallItems += 1
		if e.i == "parking_spot" then
			mallSpots += 1
		end
	end
	local DemoMall = require("../../src/shared/Config/DemoMall")
	check(
		DataService.inSandbox(p2) and mallItems == #DemoMall.entries() and mallSpots == 40,
		`shopping: {mallItems}/{#DemoMall.entries()} itens, {mallSpots} vagas`
	)
	-- Botão "Comprar e abastecer empresa demo" com o shopping montado: recusa.
	local before = #(A:remote("Notify").sent[p2] or {})
	A:fire(p2, "DevCommand", "buildDemo")
	task.wait(0.2)
	-- Um aviso de missão pode chegar junto: procura entre os novos.
	local blocked = false
	for i, n in A:remote("Notify").sent[p2] or {} do
		if i > before and n[1] == "notify.dev.demoBlocked" then
			blocked = true
		end
	end
	local afterDemo = 0
	for _ in DataService.getProfile(p2).estate.layout do
		afterDemo += 1
	end
	check(
		afterDemo == mallItems and blocked,
		`demo não monta por cima do shopping ({afterDemo}/{mallItems})`
	)
	local stocked = 0
	for _ in mall.shop.shelves do
		stocked += 1
	end
	check(stocked >= 20, `shopping: {stocked} expositores abastecidos`)
	-- Partida longa e9eab85: uma caixa por viagem não dava conta. O repositor
	-- leva um carrinho e enche o expositor de uma vez.
	do
		local Products = require("../../src/shared/Config/Products")
		local key: string? = nil
		local keys = {}
		for k in mall.shop.shelves do
			table.insert(keys, k)
		end
		table.sort(keys)
		for _, k in keys do
			local sh = mall.shop.shelves[k]
			local product = Products.get(sh.p)
			if
				product
				and not product.sealed
				and sh.u >= 3 * product.unitsPerBox
				and (mall.shop.stock[sh.p] or 0) >= 3
			then
				key = k
				break
			end
		end
		check(key ~= nil, "carrinho: gôndola com espaço para 3 caixas")
		local sh = mall.shop.shelves[key :: string]
		local per = Products.get(sh.p).unitsPerBox
		sh.u = 0
		local best = 0
		for _ = 1, 20 do
			ShopService._simulate(p2, 1)
			best = math.max(best, mall.shop.shelves[key :: string].u)
		end
		check(
			best >= 2 * per,
			`carrinho: uma viagem põe mais de uma caixa ({best}, caixa de {per})`
		)
	end
	-- Item 9 (salvamento): o shopping depois de minutos de operação tem tudo o
	-- que entrou desde a última validação (padaria, açaí, posto, drive-thru,
	-- estacionamento pago, máquinas, banco, carrinho do fornecedor). Se um
	-- jogador tivesse isso no perfil real, ele precisa passar na validação e
	-- caber no DataStore: tabela é lista 1..n ou só chaves de texto, sem NaN,
	-- infinito, Vector3 ou Instance.
	do
		for _ = 1, 240 do
			ShopService._simulate(p2, 1)
		end
		local ProfileSchema = require("../../src/server/Core/ProfileSchema")
		local function storable(v: any, path: string): string?
			local kind = type(v)
			if kind == "number" then
				return if v ~= v or v == math.huge or v == -math.huge then `{path}: {v}` else nil
			elseif kind == "string" or kind == "boolean" then
				return nil
			elseif kind ~= "table" then
				return `{path}: {typeof(v)}`
			end
			local n, strings, others = #v, 0, 0
			for k in v do
				if type(k) == "string" then
					strings += 1
				elseif not (type(k) == "number" and k % 1 == 0 and k >= 1 and k <= n) then
					others += 1
				end
			end
			if others > 0 or (strings > 0 and n > 0) then
				return `{path}: mistura lista e chaves`
			end
			for k, child in v do
				local bad = storable(child, `{path}.{tostring(k)}`)
				if bad then
					return bad
				end
			end
			return nil
		end
		local mp = DataService.getProfile(p2)
		local shopKeys = {}
		for k in mp.shop do
			table.insert(shopKeys, k)
		end
		table.sort(shopKeys)
		print("    chaves da loja no shopping:", table.concat(shopKeys, " "))
		local ok, why = ProfileSchema.validate(mp)
		check(ok, `salvamento: perfil do shopping passa na validação ({why or "ok"})`)
		local bad = storable(mp, "perfil")
		check(bad == nil, `salvamento: perfil do shopping cabe no DataStore ({bad or "ok"})`)
		local serde = require("@lune/serde")
		local back = serde.decode("json", serde.encode("json", mp))
		local ok2, why2 = ProfileSchema.validate(back)
		check(ok2, `salvamento: perfil do shopping volta do JSON válido ({why2 or "ok"})`)
	end
	-- "Ir ao ponto" (teste a1621de): leva às mesas do restaurante, no 3º piso.
	do
		local root = p2.Character:FindFirstChild("HumanoidRootPart")
		local y0 = root.Position.Y
		A:fire(p2, "DevCommand", "spot", 8)
		task.wait(0.1)
		local Estate = require("../../src/shared/Config/Estate")
		check(
			root.Position.Y - y0 >= 2 * Estate.FLOOR_HEIGHT - 4,
			`ir ao ponto: mesas do restaurante no 3º piso (subiu {math.floor(root.Position.Y - y0)})`
		)
	end
	-- Teste da noite ef2467b: o depósito esvaziou e o movimento parou. No modo
	-- de teste ele se repõe sozinho, pago a preço de tabela.
	do
		local pick: string? = nil
		for id, boxes in mall.shop.stock do
			if boxes > 1 and (pick == nil or id < pick) then
				pick = id
			end
		end
		local want = mall.shop.stock[pick :: string]
		for _ = 1, 61 do
			ShopService._simulate(p2, 1)
		end
		want = math.max(want, mall.shop.stock[pick :: string])
		mall.shop.stock[pick :: string] = 0
		-- O saldo também sobe com as vendas: a cobrança se confere no extrato.
		local old, paid = {}, false
		for _, e in mall.ledger.log do
			old[e] = true
		end
		for _ = 1, 122 do
			ShopService._simulate(p2, 1)
			for _, e in mall.ledger.log do
				paid = paid or (not old[e] and e.reason == "supply.order")
			end
		end
		check(
			mall.shop.stock[pick :: string] >= math.floor(want / 2) and paid,
			`modo de teste: depósito se repõe e paga ({pick} {mall.shop.stock[pick :: string]}/{want})`
		)
	end
	-- Shopping de teste: as fornadas ficavam presas no forno (sem vitrine e com o
	-- depósito cheio) e nenhuma saía. Agora o padeiro repõe a vitrine.
	do
		local function baked(): number
			local n = 0
			for _, u in mall.shop.baked and mall.shop.baked.n or {} do
				n += u
			end
			return n
		end
		local before = baked()
		for _ = 1, 600 do
			ShopService._simulate(p2, 1)
		end
		check(baked() > before, `shopping: fornadas saem do forno ({before} para {baked()})`)
		-- Pão de queijo assado aqui entrava em Finanças como cafeteria, e a
		-- padaria aparecia só com despesa.
		local books = mall.businesses.bakery :: any
		check(
			books and books.revenue > 0 and (books.cogs or 0) > 0,
			"shopping: a venda das fornadas entra na padaria"
		)
	end
	-- Botão "Abastecer móveis colocados": enche a peça vazia e não monta nada.
	do
		local target: string? = nil
		for key in mall.shop.shelves do
			if not string.find(key, "-s", 1, true) then
				target = key
				break
			end
		end
		mall.shop.shelves[target :: string] = nil
		A:fire(p2, "DevCommand", "stockPlaced")
		task.wait(0.2)
		local items = 0
		for _ in mall.estate.layout do
			items += 1
		end
		local s = mall.shop.shelves[target :: string]
		check(
			s ~= nil
				and s.u > 0
				and items == mallItems
				-- Outro aviso (missão) pode chegar logo depois: procura entre os últimos.
				and table.find(notifications(A, p2), "notify.dev.stockPlaced") ~= nil,
			`móveis colocados abastecidos sem montar nada ({items}/{mallItems})`
		)
	end
	-- Auditoria V50: café, moda, joalheria e restaurante também abastecidos
	-- (antes só os produtos sem segmento entravam e essas peças ficavam vazias).
	do
		local kinds: { [string]: boolean } = {}
		for key, shelf in mall.shop.shelves do
			local entry = mall.estate.layout[(string.gsub(key, "%-s%d+$", ""))]
			local d = entry and Store.DISPLAYS[entry.i]
			if d and shelf.u > 0 then
				kinds[d.kind] = true
			end
		end
		check(
			kinds.rack and kinds.jewel and kinds.kitchen and kinds.barista,
			"shopping: moda, joalheria, cozinha e café abastecidos"
		)
		-- Fogão de pratos do restaurante com ingredientes (receitas).
		local line = 0
		for pid, e in mall.estate.layout do
			local st = mall.shop.station and mall.shop.station[pid]
			if e.i == "kitchen_line" and st and (st.plate or 0) > 0 and (st.rice or 0) > 0 then
				line += 1
			end
		end
		check(line == 1, `shopping: fogão de pratos abastecido ({line})`)
		-- Lacrados de eletrônicos no depósito (o exposto é mostruário).
		local sealed = 0
		for id, n in mall.shop.stock do
			local p = Products.get(id)
			if p and p.sealed and n > 0 then
				sealed += 1
			end
		end
		check(sealed > 0, `shopping: lacrados de eletrônicos no depósito ({sealed})`)
		-- Depósito com reposição para o que está exposto.
		local backed, shown = 0, 0
		for _, shelf in mall.shop.shelves do
			shown += 1
			if (mall.shop.stock[shelf.p] or 0) > 0 then
				backed += 1
			end
		end
		check(backed >= shown * 0.9, `shopping: depósito com reposição ({backed}/{shown})`)
	end
	local mallPts = ShopService._points(p2)
	local doorAt: any = nil
	for _, e in mall.estate.layout do
		if e.i == "wall_door_triple" then
			local cf = A:service("BuildService").itemCFrame(EstateService.territoryOf(p2), e)
			doorAt = cf and cf.Position
		end
	end
	local mid = mallPts and (mallPts.inside + mallPts.outside) / 2
	check(
		mallPts ~= nil and #mallPts.lanes == 6 and doorAt ~= nil and (mid - doorAt).Magnitude < 6,
		"shopping: entrada pela porta do átrio e 6 caixas (4 no supermercado, 2 no restaurante)"
	)
	local mallSales0 = mall.shop.stats.sales
	for _ = 1, 240 do
		ShopService._simulate(p2, 1)
	end
	check(
		mall.shop.stats.sales > mallSales0,
		`shopping: vendas no térreo ({mall.shop.stats.sales - mallSales0})`
	)
	-- Vaga pelo caminho do jogo: o servidor recusa grama e falta de manobra,
	-- aceita no asfalto, e o holograma do cliente mostra o mesmo.
	do
		local function pidOf(id, x, z)
			for pid, e in mall.estate.layout do
				if e.i == id and e.x == x and e.z == z then
					return pid
				end
			end
			return nil
		end
		local function act(...)
			A:fire(p2, ...)
			task.wait(0.05)
		end
		local function refusal()
			local last = A:remote("Notify"):last(p2)
			return last and last[1]
		end
		mall.personal.cash += 100000
		act("RemoveItem", pidOf("parking_spot", 32, 3))
		act("RemoveItem", pidOf("asphalt_dark_lot", 32, 3))
		act("PlaceItem", "parking_spot", 32, 3, 0, 0)
		check(
			not pidOf("parking_spot", 32, 3) and refusal() == "notify.build.parking_ground",
			"vaga na grama recusada, com o motivo"
		)
		act("PlaceItem", "asphalt_dark_lot", 32, 3, 0, 0)
		act("RemoveItem", pidOf("road_3", 32, 0))
		act("PlaceItem", "parking_spot", 32, 3, 0, 0)
		check(
			not pidOf("parking_spot", 32, 3) and refusal() == "notify.build.parking_maneuver",
			"vaga sem os 3 blocos de manobra recusada, com o motivo"
		)
		act("PlaceItem", "road_3", 32, 0, 0, 0)
		act("PlaceItem", "parking_spot", 32, 3, 0, 0)
		check(pidOf("parking_spot", 32, 3) ~= nil, "com asfalto e manobra a vaga entra")
		-- Compra: a vaga recolocada foi de graça; a 39ª exige o preço certo.
		-- A loja segue vendendo durante o teste: o saldo pode subir sozinho,
		-- então a construção é conferida pelo livro-caixa.
		local estate = mall.estate
		local function booked(reason)
			local n = 0
			for _, entry in mall.ledger.log do
				if entry.reason == reason then
					n += 1
				end
			end
			return n
		end
		check(estate.spots == 40, "guardar e recolocar não mexe nos desbloqueios")
		act("RemoveItem", pidOf("parking_spot", 32, 3))
		act("RemoveItem", pidOf("parking_spot", 35, 3))
		estate.spots = 38 -- como se só as 38 do terreno tivessem sido compradas
		local price39 = A.require(A.place:GetService("ReplicatedStorage").Shared.Logic.SpotLogic)
			.price(39)
		mall.personal.cash = price39 + 500
		act("PlaceItem", "parking_spot", 32, 3, 0, 0)
		check(
			estate.spots == 38
				and mall.personal.cash >= price39 + 500
				and refusal() == "notify.build.parking_price",
			"vaga nova sem preço confirmado não é cobrada"
		)
		act("PlaceItem", "parking_spot", 32, 3, 0, 0, nil, nil, price39)
		local bought = pidOf("parking_spot", 32, 3)
		check(
			bought ~= nil
				and estate.spots == 39
				and booked("build.spot") == 1
				and mall.personal.cash < price39,
			`39ª vaga comprada pela curva (sobrou {mall.personal.cash})`
		)
		act("CopyItems", { bought }, 3, 0)
		check(estate.spots == 39 and booked("build.spot") == 1, "copiar não compra vaga")
		local sales = booked("build.sell")
		act("RemoveItem", bought)
		check(
			not pidOf("parking_spot", 32, 3)
				and estate.spots == 39
				and booked("build.sell") <= sales,
			"guardar não devolve dinheiro nem tira o direito"
		)
		act("PlaceItem", "parking_spot", 35, 3, 0, 0)
		act("RestoreItem", bought)
		check(
			pidOf("parking_spot", 35, 3) ~= nil and not pidOf("parking_spot", 32, 3),
			"desfazer não duplica a vaga que já foi usada em outro lugar"
		)
		act("RemoveItem", pidOf("parking_spot", 35, 3))
		act("RestoreItem", bought)
		check(
			pidOf("parking_spot", 32, 3) == bought and booked("build.spot") == 1,
			"desfazer traz a vaga guardada de volta"
		)
		estate.spots = 40
		act("PlaceItem", "parking_spot", 35, 3, 0, 0)
		local clientRoot = A.place:GetService("StarterPlayer").StarterPlayerScripts.Client
		A.require(clientRoot.ClientState).set({
			locale = "pt-br",
			personalCash = 1000,
			estate = {
				territoryId = EstateService.territoryId(p2),
				parcels = { "1,0", "2,0", "3,0", "1,1", "2,1", "3,1" },
				floors = 4,
				premiumFloors = false,
			},
		})
		-- O Lune não tem estes sinais; aqui o cliente lê o terreno uma vez só.
		for _, name in { "ChildAdded", "ChildRemoved" } do
			roblox.implementProperty("Folder", name, function()
				return Signal.new()
			end)
		end
		local Guide = A.require(clientRoot.UI.ParkingGuide)
		local spot = A.require(A.place:GetService("ReplicatedStorage").Shared.Config.Catalog)
			.get("parking_spot")
		local camera = roblox.Instance.new("Folder")
		camera.Parent = A.workspace
		local realCamera = A.workspace.CurrentCamera
		A.workspace.CurrentCamera = camera
		local moving = nil
		for pid, e in mall.estate.layout do
			if e.i == "parking_spot" and e.x == 32 and e.z == 8 then
				moving = pid
			end
		end
		local linked = Guide.update(spot, 32, 8, 0, 2, moving)
		local shown = camera:FindFirstChild("EmpireParkingGuide")
		local n = if shown then #shown:GetChildren() else 0
		check(linked and n > 20, `holograma da vaga: ligada à rua, {n} marcas`)
		Guide.clear()
		check(camera:FindFirstChild("EmpireParkingGuide") == nil, "holograma da vaga some ao sair")
		A.workspace.CurrentCamera = realCamera
		camera:Destroy()
	end
	-- Objeto sem acesso para de atender e volta sozinho quando o caminho abre.
	do
		local AccessService = A:service("AccessService")
		local shelfPid, shelfEntry = nil, nil
		for pid, e in mall.estate.layout do
			if e.i == "shelf_wide" and (e.f or 0) == 0 and (not shelfPid or pid < shelfPid) then
				shelfPid, shelfEntry = pid, e
			end
		end
		AccessService.refresh(p2)
		check(
			shelfPid ~= nil and not AccessService.inoperative(mall)[shelfPid],
			"acesso: prateleira do shopping funciona"
		)
		-- Vidro na frente inteira da prateleira.
		local added = {}
		local item = A.require(A.place:GetService("ReplicatedStorage").Shared.Config.Catalog)
			.get(shelfEntry.i)
		local cells = A.require(A.place:GetService("ReplicatedStorage").Shared.Logic.BuildLogic)
			.cells(item, shelfEntry.x, shelfEntry.z, shelfEntry.r)
		for n, c in cells do
			local pid = `p90000{n}`
			mall.estate.layout[pid] =
				{ i = "wall_glass", x = c[1], z = c[2], f = 0, r = (shelfEntry.r + 2) % 4, t = 0 }
			table.insert(added, pid)
		end
		AccessService.refresh(p2)
		local sent = A:remote("AccessSync"):last(p2)
		local told = false
		for _, issue in sent and sent[1] or {} do
			told = told or (issue.pid == shelfPid and issue.reason == "blocked")
		end
		check(
			AccessService.inoperative(mall)[shelfPid]
				and ShopService.servableLayout(mall)[shelfPid] == nil
				and mall.estate.layout[shelfPid] ~= nil
				and told,
			"acesso: prateleira cercada para de atender e o dono é avisado"
		)
		for _ = 1, 20 do
			ShopService._simulate(p2, 1) -- clientes no meio da compra não quebram a loja
		end
		for _, pid in added do
			mall.estate.layout[pid] = nil
		end
		AccessService.refresh(p2)
		check(
			ShopService.servableLayout(mall)[shelfPid] ~= nil,
			"acesso: sem o vidro ela volta a atender sozinha"
		)
		-- Rota de reserva: da calçada até a frente de um caixa, em pontos do mundo.
		local pts = ShopService._points(p2)
		local route, why = AccessService.route(p2, pts.street, pts.lanes[1], "customer")
		local last = route and route[#route].position
		check(
			last ~= nil
				and math.abs(last.X - pts.lanes[1].X) + math.abs(last.Z - pts.lanes[1].Z) < 5,
			`rota de reserva: da rua ao caixa do shopping ({route and #route or why} pontos)`
		)
	end
	-- QA de tela cb7785a: fila cresce pela frente de cada caixa (antes ia na
	-- direção da porta, atravessando os outros caixas e a parede do átrio).
	local dirsOk = mallPts ~= nil and mallPts.laneDirs ~= nil and #mallPts.laneDirs == 6
	if dirsOk then
		for i, d in mallPts.laneDirs do
			local toDoor = mallPts.inside - mallPts.lanes[i]
			-- Só os do térreo: os do restaurante (3º piso) nem olham para a porta.
			if math.abs(toDoor.Y) > 4 then
				continue
			end
			-- Para dentro da loja: perpendicular ao caminho até a porta, não ao longo dele.
			if math.abs(d:Dot(toDoor.Unit)) > 0.7 then
				dirsOk = false
			end
		end
	end
	check(dirsOk, "shopping: fila de cada caixa sai pela frente do caixa")
	-- Rodada 15:40 (NPCs travados): nenhum ponto onde o NPC para (porta,
	-- frente das prateleiras com as três posições, balcão e os seis lugares
	-- de cada fila) pode cair dentro de uma peça sólida de outro objeto.
	do
		local NavLogicT = require("../../src/shared/Logic/NavLogic")
		local _, mallModel = EstateService.territoryOf(p2)
		local folder = mallModel and mallModel:FindFirstChild("Items")
		local solids = {}
		for _, d in if folder then folder:GetDescendants() else {} do
			if d:IsA("BasePart") and d.CanCollide and d.Size.Y >= 1 then
				table.insert(solids, d)
			end
		end
		local function inside(pt: any): string?
			for _, part in solids do
				local rel = part.CFrame:PointToObjectSpace(pt)
				local h = part.Size / 2
				if
					math.abs(rel.X) < h.X - 0.3
					and math.abs(rel.Z) < h.Z - 0.3
					and rel.Y > -h.Y - 3
					and rel.Y < h.Y + 1
				then
					local model = part:FindFirstAncestorOfClass("Model")
					return `{model and model.Name or "?"}.{part.Name}`
				end
			end
			return nil
		end
		local bad = {}
		local function probe(label: string, pt: any)
			local hit = inside(pt + roblox.Vector3.new(0, 1, 0))
			if hit then
				table.insert(bad, `{label}->{hit}`)
			end
		end
		if mallPts then
			for pid, pt in mallPts.shelves do
				local face = mallPts.faces and mallPts.faces[pid]
				for k = 0, 2 do
					local off = if face
						then roblox.Vector3.new(-face.Z, 0, face.X) * NavLogicT.lateral(k, 1.2, 3)
						else roblox.Vector3.new(0, 0, 0)
					probe(`prateleira {pid}`, pt + off)
				end
			end
			for i, lane in mallPts.lanes do
				probe(`balcão {i}`, lane)
				local d = mallPts.laneDirs and mallPts.laneDirs[i]
				if d then
					for row = 1, 6 do
						probe(`fila {i}.{row}`, lane + d * (2.6 * row))
					end
				end
			end
			probe("entrada", mallPts.inside)
			probe("fora", mallPts.outside)
		end
		print(
			`    pontos de parada dentro de objetos: {#bad} {table.concat(
				bad,
				"; ",
				1,
				math.min(#bad, 12)
			)}`
		)
		-- Controle: atrás do balcão do caixa tem que contar como ocupado.
		local probeOk = false
		if mallPts and #mallPts.lanes > 0 then
			-- Um caixa do supermercado (o mais baixo; os do restaurante são balcões).
			local k = 1
			for i, lane in mallPts.lanes do
				if lane.Y < mallPts.lanes[k].Y - 1 then
					k = i
				end
			end
			local d = if mallPts.laneDirs then mallPts.laneDirs[k] else roblox.Vector3.new(0, 0, 1)
			probeOk = inside(mallPts.lanes[k] - d * 3 + roblox.Vector3.new(0, 1, 0)) ~= nil
		end
		check(probeOk, `shopping: a sonda dos pontos de parada enxerga as peças ({#solids})`)
		check(#bad == 0, `shopping: nenhum ponto de parada dos NPCs dentro de objeto ({#bad})`)
	end
	-- Cenas novas e a sequência de todas.
	local function rootAt()
		return p2.Character and p2.Character.root and p2.Character.root.CFrame.Position
	end
	A:fire(p2, "DevCommand", "scene", 9)
	task.wait(0.2)
	local lowShelf = false
	for _, sh in mall.shop.shelves do
		-- O repositor pode já ter começado a encher (no CI ele é rápido).
		if sh.p == "pasta" and sh.u >= 1 then
			lowShelf = true
		end
	end
	local StockLogicT = require("../../src/shared/Logic/StockLogic")
	local storedNow = StockLogicT.stored(mall.shop)
	check(
		lowShelf and (mall.shop.staff.restocker or 0) >= 1 and storedNow > 0,
		`cena 9: expositor quase vazio, repositor e depósito com {storedNow} caixas`
	)
	local before10 = rootAt()
	A:fire(p2, "DevCommand", "scene", 10)
	task.wait(0.2)
	local after10 = rootAt()
	A:fire(p2, "DevCommand", "scene", 11)
	task.wait(0.2)
	local after11 = rootAt()
	check(
		before10 ~= nil
			and after10 ~= nil
			and after11 ~= nil
			and (after10 - before10).Magnitude > 1
			and (after11 - after10).Magnitude > 1,
		"cenas 10 e 11: escada rolante e enfeites animados do shopping"
	)
	-- Posto: baias ligadas à rua, carro abastece e paga, compra do fornecedor.
	do
		local Station = A:service("FuelService")
		local FuelLogicT = require("../../src/shared/Logic/FuelLogic")
		local function books(): (number, number)
			local b = mall.businesses.fuel
			return if b then b.revenue else 0, if b then b.expenses else 0
		end
		local rt = {
			visuals = { busy = {}, cars = {}, npcs = {} },
			sim = {},
			rng = function()
				return 0.5
			end,
		}
		-- Sem bonecos no teste: o desenho não faz nada e a regra anda sozinha.
		local function run(seconds: number, attended: boolean?)
			for _ = 1, seconds do
				Station.tick(p2, mall, rt, 1, function()
					return nil
				end, attended)
			end
		end
		-- Conta zerada, mas contagem à frente da loja viva: o número da venda é
		-- a contagem, e o livro-caixa recusa número repetido.
		check(
			mall.shop.fuel.l >= 300 and mall.shop.fuel.l <= 1000,
			`posto: gasolina do shopping de teste ({mall.shop.fuel.l} L)`
		)
		local N = 1000
		-- O gerente da loja viva compraria no meio das contas; volta no fim.
		mall.shop.staff.stationmanager = 0
		mall.shop.fuel = FuelLogicT.new()
		mall.shop.fuel.l = 100
		mall.shop.fuel.n = N
		mall.shop.fuel.s = {
			ev = { n = N, r = 0 },
			air = { n = N, r = 0 },
			wash = { n = N, r = 0 },
			vacuum = { n = N, r = 0 },
		}
		mall.shop.fuel.t = {
			ethanol = { l = 0, n = N, r = 0, c = 0 },
			diesel = { l = 0, n = N, r = 0, c = 0 },
		}
		local sold0, spent0 = books()
		run(240, true)
		local sold = books() - sold0
		local services = mall.shop.fuel.s
		local extra = services.ev.r + services.wash.r + services.vacuum.r
		check(
			services.ev.n > N and services.wash.n > N and services.vacuum.n > N,
			`posto: recarga, lavagem e aspirador venderam {extra} sem combustível`
		)
		check((mall.shop.staff.attendant or 0) == 1, "posto: shopping tem frentista")
		check(
			Station.post(p2, mall.estate.layout, rt) ~= nil,
			"posto: frentista tem lugar ao lado da bomba"
		)
		check(
			mall.shop.fuel.n > N and sold == mall.shop.fuel.r + extra,
			`posto: {mall.shop.fuel.n - N} carros pagaram {sold}`
		)
		check(
			mall.shop.fuel.l >= 0 and mall.shop.fuel.l < 10,
			`posto: para de vender com o tanque vazio ({mall.shop.fuel.l} L)`
		)
		A:fire(p2, "BuyFuel", 123)
		A:fire(p2, "BuyFuel", 500)
		task.wait(0.2)
		local _, spent = books()
		check(
			#mall.shop.fuel.due == 1 and spent - spent0 == 2700,
			`posto: pedido pago na hora ({spent - spent0})`
		)
		A:fire(p2, "BuyFuel", 1000)
		task.wait(0.2)
		check(#mall.shop.fuel.due == 1, "posto: recusa o que não cabe no tanque")
		-- Sem carro no meio; a loja de verdade também atende este posto, então
		-- compara só antes e depois deste passo.
		rt.fuel = nil
		local tank = mall.shop.fuel.l
		mall.shop.fuel.due[1].at = 0
		run(1)
		check(mall.shop.fuel.l == tank + 500, "posto: caminhão descarregou no tanque")
		-- Diesel: pedido, entrega e venda próprios.
		task.wait(3) -- limite de pedidos por segundo
		local _, before = books()
		A:fire(p2, "BuyFuel", 250, "querosene")
		-- Com a máquina ocupada, o limite de pedidos demora mais a liberar.
		for _ = 1, 20 do
			A:fire(p2, "BuyFuel", 250, "diesel")
			task.wait(0.2)
			if #mall.shop.fuel.due > 0 then
				break
			end
			task.wait(1)
		end
		local _, after = books()
		local due = mall.shop.fuel.due
		check(
			#due == 1 and due[1].k == "diesel" and math.abs(after - before - 1550) <= 12, -- salário da loja viva pode cair no meio
			`posto: diesel pedido, tipo inventado recusado ({after - before})`
		)
		due[1].at = 0
		rt.fuel = nil
		mall.shop.fuel.l = 0
		run(600, true)
		local diesel = mall.shop.fuel.t.diesel
		check(
			diesel.n > N and diesel.r == (250 - diesel.l) * 7,
			`posto: {diesel.n - N} carros a diesel pagaram {diesel.r}`
		)
	end
	-- Drive-thru: caminho de verdade no shopping, comida da estação, venda no
	-- livro-caixa do negócio da comida, e fecha sem atendente ou sem caminho.
	do
		local Drive = A:service("DriveThruService")
		local BuildLayout =
			A.require(A.place:GetService("ReplicatedStorage").Shared.Logic.LayoutView)
		local rt: any = {
			visuals = { busy = {}, cars = {}, npcs = {} },
			sim = {},
			rng = math.random,
		}
		-- Sem ceder a vez, para a loja viva não vender no meio da conta.
		local function run(seconds: number, workers: number)
			for _ = 1, seconds do
				Drive.tick(p2, mall, rt, 1, workers)
			end
		end
		local function revenue(): number
			local total = 0
			for _, b in mall.businesses do
				total += b.revenue
			end
			return total
		end
		check((mall.shop.staff.drivethru or 0) == 1, "drive-thru: shopping tem atendente")
		check(
			Drive.post(p2, mall.estate.layout, 1) ~= nil,
			"drive-thru: atendente tem lugar na janela"
		)
		mall.shop.open = true
		mall.shop.drive = nil
		run(60, 0)
		check(
			mall.shop.drive == nil and rt.driveTrouble == "staff",
			`drive-thru: sem atendente não recebe carros ({rt.driveTrouble})`
		)
		local before, cash = revenue(), mall.personal.cash
		run(300, 1)
		local drive = mall.shop.drive
		check(
			drive ~= nil
				and drive.n >= 3
				and revenue() - before == drive.r
				and mall.personal.cash - cash == drive.r,
			`drive-thru: {drive and drive.n} carros pagaram {drive and drive.r} ({rt.driveTrouble})`
		)
		-- Obra longe da pista não mexe com quem está na fila.
		local queued = rt.drive
		BuildLayout.touch(mall.estate.layout)
		run(1, 1)
		check(rt.drive == queued, "drive-thru: obra em outro lugar não desfaz a fila")
		-- Tira o primeiro trecho da descida: entra, mas não sai.
		local roadPid
		for pid, e in mall.estate.layout do
			if e.i == "road_3" and e.x == 80 and e.z == 6 then
				roadPid = pid
			end
		end
		local road = mall.estate.layout[roadPid]
		mall.estate.layout[roadPid] = nil
		BuildLayout.touch(mall.estate.layout)
		local sold = mall.shop.drive.n
		run(120, 1)
		check(
			rt.driveTrouble == "exit" and mall.shop.drive.n == sold,
			`drive-thru: sem volta à rua não funciona ({rt.driveTrouble})`
		)
		mall.estate.layout[roadPid] = road
		BuildLayout.touch(mall.estate.layout)
		A:fire(p2, "DriveThruOpen", "x")
		task.wait(0.2)
		check(not mall.shop.drive.off, "drive-thru: recusa pedido malformado")
		A:fire(p2, "DriveThruOpen")
		task.wait(0.2)
		check(mall.shop.drive.off == true, "drive-thru: dono fecha pelo painel")
		A:fire(p2, "DriveThruOpen")
		task.wait(0.2)
		check(mall.shop.drive.off == nil, "drive-thru: dono reabre pelo painel")
	end
	-- Estacionamento pago: acesso ao totem, cobrança pelo livro-caixa e recusa
	-- quando falta a cancela.
	do
		local Paid = A:service("PaidParkingService")
		local off = A:service("AccessService").inoperative(mall)
		local kioskPid, gatePid
		for pid, e in mall.estate.layout do
			if e.i == "parking_kiosk" then
				kioskPid = pid
			elseif e.i == "parking_gate" then
				gatePid = pid
			end
		end
		check(
			kioskPid ~= nil and not off[kioskPid],
			"estacionamento: dá para chegar ao totem a pé"
		)
		check(mall.shop.parking.mode == "buyers", "estacionamento: shopping começa cobrando")
		A:fire(p2, "SetParkingMode", "gold")
		A:fire(p2, "SetParkingMode", "all")
		task.wait(0.2)
		check(mall.shop.parking.mode == "all", "estacionamento: escolha do dono vale")
		local function earned(): number
			local b = mall.businesses.parking
			return if b then b.revenue else 0
		end
		-- Gerente e óleo: a loja viva compra combustível e vende o do expositor.
		do
			local oilShelf
			for pid, shelf in mall.shop.shelves do
				local entry = mall.estate.layout[string.match(pid, "^(.-)%-s%d+$") or pid]
				if not oilShelf and entry and string.find(entry.i, "^shelf") and shelf.p then
					oilShelf = shelf
				end
			end
			check(oilShelf ~= nil, "posto: shopping tem expositor para o óleo")
			if oilShelf then
				oilShelf.p, oilShelf.u = "part_oil", 40
			end
			mall.shop.staff.stationmanager = 1
			mall.shop.fuel.l, mall.shop.fuel.due = 100, {}
			local s = mall.shop.fuel.s
			s.oil = { n = 1000, r = 0 }
			local managed = false
			for _ = 1, 3000 do
				ShopService._simulate(p2, 0.5)
				managed = managed or #mall.shop.fuel.due > 0
				if s.oil.n > 1000 and managed then
					break
				end
				if mall.shop.fuel.l < 50 then
					mall.shop.fuel.l = 500
				end
			end
			check(managed, "posto: gerente compra combustível sozinho")
			check(
				s.oil.n > 1000 and s.oil.r == (s.oil.n - 1000) * 65,
				`posto: frentista vendeu {s.oil.n - 1000} óleo do expositor`
			)
		end
		-- Conveniência: motorista do posto vira cliente da loja viva.
		A:service("FuelService").devFill(mall)
		mall.shop.fuel.v = nil
		local seen = mall.shop.stats.customers
		-- Uns 6 entram a cada 10 minutos (metade do tempo a fila não aceita mais
		-- gente). O tanque fica cheio: a entrega do fornecedor usa o relógio real.
		for _ = 1, 4800 do
			mall.shop.fuel.l = 1000
			ShopService._simulate(p2, 0.5)
			if (mall.shop.fuel.v or 0) >= 2 then
				break
			end
		end
		check(
			(mall.shop.fuel.v or 0) >= 2 and mall.shop.stats.customers > seen,
			`conveniência: {mall.shop.fuel.v or 0} motoristas do posto entraram na loja`
		)
		-- Movimento de verdade: o cliente da loja chega de carro, estaciona e
		-- paga na saída. Chamar o serviço direto não pegou a vaga procurada num
		-- layout sem o asfalto (c03cb50).
		local quiet = earned()
		for _ = 1, 400 do
			ShopService._simulate(p2, 0.5)
			if earned() > quiet then
				break
			end
		end
		check(earned() > quiet, "estacionamento: cliente da loja chega de carro e paga")
		-- Perfil à parte do movimento da loja: números grandes de cliente.
		-- Antes, fecha a conta dos carros da loja viva: com 45 dentro, o totem
		-- não atende mais ninguém.
		Paid.step(p2, mall, {}, 0)
		local before = earned()
		Paid.arrived(mall, 900001)
		Paid.step(p2, mall, { { id = 900001 } }, 90)
		local at = Paid.payPoint(p2, 900001, roblox.Vector3.new(0, 0, 0))
		check(at ~= nil, "estacionamento: quem paga passa no totem")
		Paid.step(p2, mall, {}, 11)
		check(earned() - before >= 8, `estacionamento: permanência cobrada ({earned() - before})`)
		local gate = mall.estate.layout[gatePid]
		mall.estate.layout[gatePid] = nil
		mall.shop.parking = nil
		task.wait(1.1)
		A:fire(p2, "SetParkingMode", "all")
		task.wait(0.2)
		check(mall.shop.parking == nil, "estacionamento: sem cancela não cobra")
		mall.estate.layout[gatePid] = gate
	end
	-- Cenas da rampa: o trajeto do carro sobe um andar; picape e caminhão ficam
	-- no pé da rampa, de frente para ela, e saem quando começa outra cena.
	local upRoute, upDrawn = ShopService.devUpperCar(p2)
	check(not upDrawn, "cena 12: sem carro desenhado a cena diz que não rodou")
	local lowY, highY = math.huge, -math.huge
	for _, p in upRoute or {} do
		lowY, highY = math.min(lowY, p.Y), math.max(highY, p.Y)
	end
	check(highY - lowY > 11, `cena 12: carro de cliente sobe até o 2º piso ({highY - lowY})`)
	local VehicleServiceT = A:service("VehicleService")
	local rampPid: string? = nil
	for pid, e in mall.estate.layout do
		if e.i == "ramp_straight" then
			rampPid = pid
		end
	end
	local rampCf =
		A:service("BuildService")
			.itemCFrame(A:service("EstateService").territoryOf(p2), mall.estate.layout[rampPid :: string])
	for n, id in { [13] = "pickup", [14] = "truck" } do
		A:fire(p2, "DevCommand", "scene", n)
		task.wait(0.6)
		local ride = VehicleServiceT._ride(p2)
		local chassis = ride and ride:FindFirstChild("Chassis")
		local at = chassis and rampCf:PointToObjectSpace(chassis.CFrame.Position)
		check(
			ride ~= nil
				and ride:GetAttribute("VehicleId") == id
				and math.abs(at.X) < 0.1
				and at.Z > 20
				and chassis.CFrame.LookVector:Dot(rampCf.LookVector) > 0.99,
			`cena {n}: {id} no pé da rampa, de frente para ela`
		)
	end
	A:fire(p2, "DevCommand", "scene", 11)
	task.wait(0.3)
	check(VehicleServiceT._ride(p2) == nil, "outra cena tira o veículo da rampa")
	A:fire(p2, "DevCommand", "tour")
	task.wait(0.3)
	A:fire(p2, "DevCommand", "tour")
	task.wait(0.1)
	A:fire(p2, "DevCommand", "scene", 99)
	task.wait(0.1)
	-- Salvar no meio grava o perfil verdadeiro, nunca a cópia.
	A:service("DataService").saveNow(p2.UserId)
	local stored = dataStores:peek("dev_Profiles_v1", "user_202")
	check(
		stored ~= nil and stored.data.personal.cash == realCash,
		"DataStore guarda o saldo verdadeiro"
	)
	local storedItems = 0
	for _ in stored.data.estate.layout do
		storedItems += 1
	end
	check(storedItems == realItems, "DataStore guarda a planta verdadeira")
	print("Loja premium: compra simulada só no Modo de teste")
	do
		local Premium = A:service("PremiumService")
		local grants = A:remote("PremiumGranted")
		local sb = DataService.getProfile(p2) -- as cenas trocaram o perfil de teste
		local cash = sb.personal.cash
		check(Premium.buy(p2, "cash_50k") == nil, "pacote simulado aceito")
		check(sb.personal.cash == cash + 50000, "entrega exatamente o valor anunciado")
		check(
			#sb.store.hist == 1 and sb.store.hist[1].s == true and sb.store.hist[1].r == 290,
			"histórico marca a compra como simulada"
		)
		check(next(sb.receipts.pending) == nil, "recibo confirmado, nada pendente")
		check(#(grants.sent[p2] or {}) == 1, "cliente avisado uma vez")
		sb.estate.passes.expansionI = nil
		sb.estate.parcels["0,0"] = nil
		check(Premium.buy(p2, "expansionI") == nil, "expansão simulada aceita")
		check(sb.estate.parcels["0,0"] == true, "parcelas premium liberadas")
		check(Premium.buy(p2, "expansionI") == "owned", "passe não é vendido duas vezes")
		check(Premium.buy(p2, "vip") == "soon", "oferta em preparação não vende")
		check(Premium.buy(p2, "diamonds") == "off", "oferta desconhecida recusada")
		check(real.store == nil and real.personal.cash == realCash, "perfil de verdade intacto")
	end
	-- Vitrine das marcas: monta tudo, abastece e põe a câmera em cada conjunto.
	do
		local DemoBrands = require("../../src/shared/Config/DemoBrands")
		local cams = A:remote("DevCamera").sent
		local seen, lastAt = 0, nil
		for n, spot in DemoBrands.SPOTS do
			local had = #(cams[p2] or {})
			A:fire(p2, "DevCommand", "brands", n)
			task.wait(0.6)
			local list = cams[p2] or {}
			local last = list[#list]
			if #list == had + 1 and last[3] == "hold" and last[2] ~= lastAt then
				seen += 1
				lastAt = last[2]
			else
				print(`  ponto sem câmera: {spot.key}`)
			end
		end
		local data = DataService.getProfile(p2)
		local items, full = 0, 0
		for pid, e in data.estate.layout do
			items += 1
			local goods = DemoBrands.GOODS[`{e.x},{e.z}`]
			if goods and Store.DISPLAYS[e.i] then
				for k, id in goods do
					local shelf = data.shop.shelves[if #goods > 1 then `{pid}-s{k}` else pid]
					full += if shelf and shelf.p == id and shelf.u > 0 then 1 else 0
				end
			end
		end
		check(
			seen == #DemoBrands.SPOTS and items == #DemoBrands.entries() and full == 15,
			`vitrine das marcas: {seen} pontos, {items} itens, {full} produtos`
		)
		local sales = data.shop.stats.sales
		for _ = 1, 400 do
			ShopService._simulate(p2, 1)
			task.wait(0.01)
			if data.shop.stats.sales > sales + 3 then
				break
			end
		end
		check(
			data.shop.stats.sales > sales,
			`vitrine aberta e vendendo ({data.shop.stats.sales - sales})`
		)
	end
	-- Vitrine dos equipamentos: troca a das marcas e deixa tudo funcionando.
	do
		local DemoEquip = require("../../src/shared/Config/DemoEquip")
		local AccessService = A:service("AccessService")
		local cams = A:remote("DevCamera").sent
		local seen, lastAt = 0, nil
		for n, spot in DemoEquip.SPOTS do
			local had = #(cams[p2] or {})
			A:fire(p2, "DevCommand", "equip", n)
			task.wait(0.6)
			local list = cams[p2] or {}
			local last = list[#list]
			if #list == had + 1 and last[3] == "hold" and last[2] ~= lastAt then
				seen += 1
				lastAt = last[2]
			else
				print(`  equipamento sem câmera: {spot.key}`)
			end
		end
		local data = DataService.getProfile(p2)
		local items, cars, off = 0, 0, {}
		for pid, e in data.estate.layout do
			items += 1
			cars += if data.shop.dealer and data.shop.dealer.lot[pid] then 1 else 0
			if AccessService.inoperative(data)[pid] then
				table.insert(off, e.i)
			end
		end
		check(
			seen == #DemoEquip.SPOTS and items == #DemoEquip.entries() and cars == 2 and #off == 0,
			`vitrine dos equipamentos: {seen} pontos, {items} itens, {cars} carros, sem acesso: {table.concat(
				off,
				" "
			)}`
		)
		for _ = 1, 240 do
			ShopService._simulate(p2, 1)
		end
		local earned = {}
		for _, id in { "workshop", "hotel" } do
			local b = data.businesses[id]
			earned[id] = b ~= nil
		end
		check(earned.workshop and earned.hotel, "oficina e hotel da vitrine atendendo")
		-- Carro vendido: a vaga fica vazia, e voltar ao ponto põe outro.
		table.clear(data.shop.dealer.lot)
		A:fire(p2, "DevCommand", "equip", 1)
		task.wait(0.6)
		local again = 0
		for _ in data.shop.dealer.lot do
			again += 1
		end
		check(again == 2, `vitrine repõe o carro vendido ({again})`)
	end
	-- Terreno cheio (limite de itens): monta aos poucos, a loja continua girando
	-- e sair devolve o progresso de verdade.
	task.wait(3)
	A:fire(p2, "DevCommand", "fill", 2500)
	A:fire(p2, "DevCommand", "fill", 3000)
	local function fillCount(): number
		local n = 0
		for _ in DataService.getProfile(p2).estate.layout do
			n += 1
		end
		return n
	end
	waitFor(function()
		return fillCount() == 3000
	end, 150, "terreno cheio de teste com 3.000 itens")
	do
		local Build = A:service("BuildService")
		local filled = DataService.getProfile(p2)
		local _, model = A:service("EstateService").territoryOf(p2)
		local items = model:FindFirstChild("Items")
		local missing = 0
		for pid in filled.estate.layout do
			missing += if Build.modelOf(items, pid) then 0 else 1
		end
		check(
			#items:GetChildren() == 3000,
			`terreno cheio: nenhuma peça do terreno anterior sobrou ({#items:GetChildren()})`
		)
		check(missing == 0, `terreno cheio: toda peça tem modelo ({missing} sem)`)
		local pid = next(Build.workingLayout(filled))
		check(pid ~= nil, "terreno cheio: a loja enxerga as peças que funcionam")
		task.wait(2)
	end
	-- Studio, c9cbdf1: tirar 6.000 itens de uma vez estourou o tempo do servidor
	-- e deixou o perfil real sem terreno. Agora sai em pedaços.
	local Sweeper = A.require(A.place:GetService("ServerScriptService").Server.Core.Sweeper)
	local sawCleaning, sawHalf = false, false
	local DataA, EstateA = A:service("DataService"), A:service("EstateService")
	local homeId = EstateA.territoryId(p2)
	A:fire(p2, "DevCommand", "sandboxExit")
	waitFor(function()
		sawCleaning = sawCleaning or Sweeper.busy(homeId)
		sawHalf = sawHalf or (not DataA.inSandbox(p2) and EstateA.territoryId(p2) == nil)
		return not DataA.inSandbox(p2)
	end, 30, "modo de teste desligado")
	check(sawCleaning, "terreno cheio sai em vários quadros")
	check(not sawHalf, "o perfil real nunca fica valendo sem o terreno")
	check(EstateA.territoryId(p2) == homeId, "volta para o mesmo território")
	check(
		DataService.getProfile(p2) == real and real.personal.cash == realCash,
		"progresso volta igual"
	)
	local _, homeModel = EstateA.territoryOf(p2)
	waitFor(function()
		return #homeModel:FindFirstChild("Items"):GetChildren() == realItems
	end, 10, "terreno real remontado, sem peça de teste")
end
print("Terreno grande de verdade: sair e voltar na hora")
do
	local EstateA, Build = A:service("EstateService"), A:service("BuildService")
	local shared = A.place:GetService("ReplicatedStorage").Shared
	local Sweeper = A.require(A.place:GetService("ServerScriptService").Server.Core.Sweeper)
	local BIG = 2000
	local big = A.players:add(909, "Gil", "pt-br")
	waitFor(function()
		return EstateA.territoryId(big) ~= nil
	end, 5, "Gil com território")
	local id = EstateA.territoryId(big)
	local entries = A.require(shared.Logic.DemoFill).entries(
		A.require(shared.Config.DemoMall).entries(),
		A.require(shared.Logic.BuildLogic),
		A.require(shared.Config.Catalog).get,
		A.require(shared.Config.Estate).gridCells(),
		A.require(shared.Config.Estate).MAX_FLOORS,
		BIG
	)
	check(Build.devFill(big, entries) == BIG, "Gil tem 2.000 itens no perfil real")
	A:fire(big, "SaveSupplyCart", { { p = "soda_can", u = 5 }, { p = "water_bottle", u = 7 } })
	task.wait(0.1)
	local function count(layout: any): number
		local n = 0
		for _ in layout do
			n += 1
		end
		return n
	end
	local function models(who: any): number
		local _, model = EstateA.territoryOf(who)
		return if model then #model:FindFirstChild("Items"):GetChildren() else 0
	end
	local _, old = EstateA.territoryOf(big)
	A.players:remove(big)
	check(Sweeper.busy(id), "ao sair, o terreno grande é limpo aos poucos")
	check(EstateA.ownerOf(id) == nil, "o território fica sem dono na hora")
	local back = A.players:add(909, "Gil", "pt-br")
	waitFor(function()
		return EstateA.territoryId(back) ~= nil
	end, 5, "Gil volta com a limpeza em andamento")
	check(
		EstateA.territoryId(back) ~= id and Sweeper.busy(id),
		"Gil recebe outro território livre, sem esperar a limpeza"
	)
	local saved = DataService.getProfile(back)
	check(saved ~= nil and count(saved.estate.layout) == BIG, "nenhum item se perde ao sair")
	-- Teste de tela aa9d6de (0sv): o carrinho voltava vazio. Ele chega ao
	-- aparelho sem que o aparelho precise pedir.
	local book = A:remote("SupplySync"):last(back)
	local cart = book and book[1].cart or {}
	check(
		#cart == 2 and cart[1].p == "soda_can" and cart[1].u == 5 and cart[2].u == 7,
		"carrinho do Fornecedor volta igual ao sair e entrar"
	)
	waitFor(function()
		return models(back) == BIG
	end, 60, "terreno grande remontado inteiro")
	waitFor(function()
		return not Sweeper.busy(id)
	end, 30, "limpeza termina")
	check(old:FindFirstChild("Leaving") == nil, "nada do terreno antigo fica para trás")

	-- Servidor cheio: sai o dono do terreno grande e entra alguém novo, que só
	-- tem o território em limpeza. Espera só o que está na parcela dele.
	local crowd = {}
	local userId = 920
	while true do
		local free = 0
		for n = 1, 10 do
			free += if EstateA.ownerOf(`T{n}`) == nil then 1 else 0
		end
		if free == 0 then
			break
		end
		userId += 1
		local guest = A.players:add(userId, `V{userId}`, "pt-br")
		table.insert(crowd, guest)
		waitFor(function()
			return EstateA.territoryId(guest) ~= nil
		end, 5, "visitante com território")
	end
	-- Peças lentas de tirar (2 ms cada, como no Studio): quem espera só depende
	-- das que estão no caminho.
	do
		local gone = { way = 0, other = 0 }
		local pieces = {}
		for n = 1, 300 do
			local kind = if n <= 30 then "way" else "other"
			table.insert(pieces, {
				kind = kind,
				Destroy = function()
					local t0 = os.clock()
					while os.clock() - t0 < 0.002 do
					end
					gone[kind] += 1
				end,
			})
		end
		Sweeper.sweep("prova", {
			GetChildren = function()
				return pieces
			end,
			Destroy = function() end,
		})
		Sweeper.clear("prova", function(piece)
			return piece.kind == "way"
		end)
		check(
			gone.way == 30 and gone.other < 100 and Sweeper.busy("prova"),
			`quem espera entra antes de a limpeza toda terminar ({gone.other} de 270 fora do caminho)`
		)
		Sweeper.clear("prova")
		check(gone.other == 270 and not Sweeper.busy("prova"), "a limpeza vai até o fim")
	end
	local last = EstateA.territoryId(back)
	A.players:remove(back)
	local new = A.players:add(950, "Nina", "pt-br")
	local began = os.clock()
	waitFor(function()
		return EstateA.territoryId(new) ~= nil
	end, 30, "Nina com território no servidor cheio")
	print(string.format("    Nina esperou %.2f s", os.clock() - began))
	check(EstateA.territoryId(new) == last, "Nina fica com o território que vagou")
	check(models(new) == 0, "peças antigas não contam como peças da Nina")
	-- Sai durante a limpeza: o território não fica preso a ela.
	A.players:remove(new)
	check(EstateA.ownerOf(last) == nil, "território solto de novo")
	waitFor(function()
		return not Sweeper.busy(last)
	end, 30, "segunda limpeza termina")
	for _, guest in crowd do
		A.players:remove(guest)
	end
end
do
	local cash = DataService.getProfile(p2).personal.cash
	A:fire(p2, "PremiumBuy", "cash_5k")
	A:fire(p2, "PremiumBuy", 5000)
	task.wait(0.1)
	check(
		DataService.getProfile(p2).personal.cash == cash,
		"fora do Modo de teste a loja não entrega nada"
	)
end
print("Recompensas: resgate único, presente grátis, pendência e datas simuladas")
do
	local RewardService = A:service("RewardService")
	local Rewards = A.require(A.place:GetService("ReplicatedStorage").Shared.Config.Rewards)
	local prof = DataService.getProfile(p2)
	RewardService.tick(p2, 1)
	local r = prof.rewards
	check(r ~= nil and r.streak.count >= 1, "primeiro acesso cria calendário e sequência")
	local before = #(A:remote("RewardGranted").sent[p2] or {})
	for _ = 1, 3 do
		A:fire(p2, "ClaimReward", "daily")
	end
	A:fire(p2, "ClaimReward", "streak")
	A:fire(p2, "ClaimReward", "diamonds")
	task.wait(0.1)
	check(
		#A:remote("RewardGranted").sent[p2] == before + 2,
		"3 pedidos do calendário e 1 da sequência: 2 entregas"
	)
	check(prof.personal.diamonds == 0, "nenhum diamante")
	local view = A:remote("RewardsSync"):last(p2)[1]
	check(view.daily == false and view.streak.ready == false, "painel mostra tudo resgatado")
	local today = view.days[view.date.d]
	check(today.s == "claimed", "dia de hoje marcado")

	-- Presente no Construir: não cobra, e vender devolve ao inventário.
	r.inv = { plant = 1 }
	-- Pelo livro-caixa: a loja segue vendendo, o saldo sobe sozinho.
	local seen = {}
	for _, entry in prof.ledger.log do
		seen[entry] = true
	end
	local function booked(): number
		local n = 0
		for _, entry in prof.ledger.log do
			if not seen[entry] and string.sub(entry.reason or "", 1, 6) == "build." then
				n += 1
			end
		end
		return n
	end
	local seq = prof.estate.seq
	local pid = nil
	for z = 1, 14 do
		for x = 32, 47 do
			A:remote("PlaceItem").OnServerEvent:Fire(p2, "plant", x, z, 0, 0)
			if prof.estate.seq > seq then
				pid = `p{prof.estate.seq}`
				break
			end
			if x % 8 == 0 then
				task.wait(0.4)
			end
		end
		if pid then
			break
		end
	end
	check(pid ~= nil and prof.estate.layout[pid].g == true, "presente colocado")
	check(booked() == 0 and r.inv.plant == nil, "presente não custa nada")
	if pid then
		A:fire(p2, "RemoveItem", pid)
		check(booked() == 0 and r.inv.plant == 1, "vender presente não dá dinheiro")
		A:fire(p2, "RestoreItem", pid)
		check(
			prof.estate.layout[pid] ~= nil and r.inv.plant == nil and booked() == 0,
			"desfazer recoloca o presente"
		)
		A:fire(p2, "RemoveItem", pid)
	end

	-- Pendência: inventário cheio guarda o prêmio e entrega depois.
	r.inv = { lamp = Rewards.INVENTORY_MAX }
	r.pend = { { kind = "item", id = "plant", n = 1 } }
	check(
		RewardService.deliverPending(p2) == 0 and #r.pend == 1,
		"inventário cheio: fica reservado"
	)
	r.inv = {}
	check(
		RewardService.deliverPending(p2) == 1 and #r.pend == 0 and r.inv.plant == 1,
		"abriu espaço: prêmio entregue"
	)
	r.inv = {}

	-- Datas simuladas: recusadas no perfil verdadeiro, livres no de teste.
	local realLast = r.last
	RewardService.devSim(p2, 1)
	check(
		RewardService.today(p2) == realLast and r.last == realLast,
		"perfil verdadeiro nunca vê data simulada"
	)
	local copy = A.require(A.place:GetService("ServerScriptService").Server.Core.ProfileSchema)
		.default(os.time())
	DataService.setSandbox(p2, copy)
	RewardService.devSim(p2, 5)
	local leap = RewardService.view(p2)
	check(leap.date.m == 2 and leap.date.d == 29 and #leap.days == 29, "ano bissexto: 29 dias")
	check(leap.days[29].g.big == true, "último dia do mês é grande prêmio")
	RewardService.devSim(p2, 7)
	check(RewardService.view(p2).streak.count == 7, "sétimo dia, já no mês seguinte")
	check(#(RewardService.claim(p2, "streak") or {}) == 2, "sétimo dia entrega o prêmio duplo")
	RewardService.devSim(p2, 6)
	check(RewardService.view(p2).streak.count == 1, "faltou: sequência volta ao dia 1")
	DataService.setSandbox(p2, nil)
	RewardService.tick(p2, 1)
	check(
		DataService.getProfile(p2).rewards == r and RewardService.today(p2) == realLast,
		"sair do Modo de teste volta à data real"
	)
end
print("Eventos e códigos oficiais")
do
	local RewardService = A:service("RewardService")
	local EventService = A:service("EventService")
	local Live = A:service("LiveOpsService")
	local prof = DataService.getProfile(p2)
	local shared = A.place:GetService("ReplicatedStorage").Shared
	local Calendar = A.require(shared.Logic.CalendarLogic)
	local function date(delta)
		return Calendar.key(Calendar.toDate(RewardService.today(p2) + delta))
	end
	check(Live.isLoaded(), "documento ao vivo carregado")
	local function setEvent(on)
		check(
			Live.update(function(doc)
				-- Tira os eventos anuais do caminho: o teste vale em qualquer dia.
				doc.events = if on
					then { x = { id = "christmas", from = date(0), to = date(2) } }
					else {}
				for _, w in
					A.require(shared.Logic.EventLogic)
						.windows(A.require(shared.Config.Events), nil, RewardService.today(p2))
				do
					if w.start <= RewardService.today(p2) then
						doc.off[w.key] = true
					end
				end
			end),
			"documento ao vivo gravado"
		)
		EventService.refreshWorld()
	end
	setEvent(true)
	local city = A.workspace:FindFirstChild("City")
	local decor = city:FindFirstChild("Event")
	check(
		decor ~= nil
			and decor:FindFirstChild("ArchSign") ~= nil
			and decor:FindFirstChild("Prop1") ~= nil,
		"praça enfeitada"
	)
	EventService.tick(p2)
	check(lastState(A, p2) ~= nil, "estado enviado")
	local gems = prof.personal.diamonds
	local before = #(A:remote("RewardGranted").sent[p2] or {})
	A:fire(p2, "ClaimEvent", "gift")
	A:fire(p2, "ClaimEvent", "gift")
	A:fire(p2, "ClaimEvent", "m1")
	A:fire(p2, "ClaimEvent", 5)
	task.wait(0.1)
	check(#A:remote("RewardGranted").sent[p2] == before + 1, "presente do evento: uma vez só")
	check(prof.rewards.inv.snowman == 1, "presente do evento no inventário")
	prof.shop.stats.customers += 40
	task.wait(1.1)
	A:fire(p2, "ClaimEvent", "m1")
	A:fire(p2, "ClaimEvent", "m1")
	task.wait(0.1)
	check(#A:remote("RewardGranted").sent[p2] == before + 2, "missão cumprida paga uma vez")
	check(prof.personal.diamonds == gems, "evento nunca paga diamantes")
	setEvent(false)
	check(city:FindFirstChild("Event") == nil, "fim do evento: praça volta ao normal")
	check(EventService.claim(p2, "m2") == "ended", "evento encerrado não paga")

	local Promo = A:service("PromoService")
	Live.update(function(doc)
		local function code(over)
			local c = {
				r = { { kind = "cash", amount = 5000 }, { kind = "gems", n = 25 } },
				from = date(0),
				to = date(1),
				max = 0,
				per = 1,
				on = true,
				by = "Teste",
				t = 1,
			}
			for k, v in over do
				c[k] = v
			end
			return c
		end
		doc.codes = {
			CIDADE = code({}),
			VELHO = code({ from = date(-9), to = date(-1) }),
			FUTURO = code({ from = date(1) }),
			UNICO = code({ max = 1, per = 5, r = { { kind = "delivery", n = 1 } } }),
			PARADO = code({ on = false }),
		}
	end)
	local cash = prof.personal.cash
	check(Promo.redeem(p2, " cidade ") == nil, "código oficial aceito")
	check(prof.personal.cash == cash + 5000, "código paga o valor exato")
	check(
		prof.personal.diamonds == gems + 25
			and prof.gems.hist[1].s == "code"
			and prof.gems.hist[1].by == "CIDADE",
		"diamantes com origem e código no histórico"
	)
	check(Promo.redeem(p2, "CIDADE") == "used", "limite por jogador")
	check(Promo.redeem(p2, "VELHO") == "expired", "código vencido")
	check(Promo.redeem(p2, "FUTURO") == "invalid", "código que ainda não começou")
	check(Promo.redeem(p2, "PARADO") == "invalid", "código desligado")
	check(Promo.redeem(p2, "'; --") == "invalid", "texto estranho recusado")
	check(Promo.redeem(p2, "UNICO") == nil, "última vaga do código")
	check(Promo.redeem(p2, "UNICO") == "soldOut", "total de resgates respeitado")
	check(prof.personal.diamonds == gems + 25, "nada além do previsto")

	print("Painel administrativo")
	local Admin = A:service("AdminService")
	check(Admin.run(p2, "codeAdd", {
		code = "painel1",
		from = date(0),
		to = date(3),
		max = 2,
		per = 1,
		rewards = { { kind = "gems", n = 10 } },
	}) == nil, "painel cria código")
	check(Promo.redeem(p2, "PAINEL1") == nil, "código do painel funciona na hora")
	check(prof.gems.hist[2].by == "PAINEL1", "histórico guarda o código usado")
	check(
		Admin.run(p2, "calendarSet", { date = date(1), reward = { kind = "gems", n = 5 } })
			== "reward",
		"calendário recusa diamantes"
	)
	check(
		Admin.run(
			p2,
			"calendarSet",
			{ date = date(1), reward = { kind = "item", id = "jukebox", n = 1 }, big = true }
		) == nil,
		"painel programa o calendário"
	)
	local tomorrow = Calendar.toDate(RewardService.today(p2) + 1)
	local days = RewardService.view(p2).days
	check(
		tomorrow.d == 1 or days[tomorrow.d].g.id == "jukebox",
		"calendário do jogador mostra o prêmio programado"
	)
	check(Admin.run(p2, "campaignAdd", {
		message = "thanks",
		from = date(0),
		to = date(1),
		rewards = { { kind = "cash", n = 1234 } },
	}) == nil, "painel cria campanha")
	local campaign = RewardService.view(p2).campaigns[1]
	cash = prof.personal.cash
	check(Promo.claimCampaign(p2, campaign.id) == nil, "campanha resgatada")
	check(Promo.claimCampaign(p2, campaign.id) == "used", "campanha paga uma vez")
	check(prof.personal.cash == cash + 1234, "campanha paga o valor exato")

	local Mail = A:service("MailService")
	local letter = { message = "sorry", rewards = { { kind = "gems", n = 7 } } }
	letter.userId = p2.UserId
	local had = prof.personal.diamonds
	check(Admin.run(p2, "send", letter) == nil, "envio aceito")
	waitFor(function()
		local mail = dataStores:peek("dev_LiveOps_v1", "mail_202")
		return prof.personal.diamonds == had + 7 and mail ~= nil and #mail == 0
	end, 5, "envio entregue e correio vazio")
	-- Servidor caiu depois de salvar e antes de limpar o correio: não repete.
	prof.rewards.used["#repetido"] = { n = 1, t = 1 }
	Mail.send(202, { id = "repetido", r = letter.rewards, m = "sorry", by = "1", t = 1 })
	task.wait(0.2)
	Mail.check(p2)
	check(prof.personal.diamonds == had + 7, "envio já entregue não se repete")
	letter.userId = 987654
	check(Admin.run(p2, "send", letter) == nil, "envio a quem está fora do jogo")
	check(#dataStores:peek("dev_LiveOps_v1", "mail_987654") == 1, "fica no correio dele")
	local logged = dataStores:peek("dev_LiveOps_v1", "log")
	check(#logged >= 5 and logged[1].by == p2.UserId, "cada ação registrada com autor")
	A:fire(p2, "AdminRequest", "stats")
	task.wait(0.2)
	local sync = A:remote("AdminSync"):last(p2)
	local n = sync and sync[1].stats[#sync[1].stats].n or {}
	check((n.code or 0) >= 3 and (n.gems or 0) >= 42, "números do dia somados")
	A:fire(p2, "AdminAction", "send", "x", "send")
	A:fire(p2, "AdminRequest", "outra")
end
print("Bob sai e o servidor A desliga logo depois (DataStore lento)")
local profileBob = DataService.getProfile(p2)
do
	-- Finanças, lucro sobre o vendido: o vendido tem custo de tabela e a
	-- mercadoria comprada fica à parte.
	local cogs, bought = 0, 0
	for _, b in profileBob.businesses do
		cogs += (b :: any).cogs or 0
		bought += (b :: any).bought or 0
	end
	check(
		cogs > 0 and bought > 0,
		`custo do vendido {math.floor(cogs)} e mercadoria comprada {bought}`
	)
end
profileBob.personal.cash += 7
local marker = profileBob.personal.cash
dataStores.latency = 0.6
A.players:remove(p2)
A:shutdown()
dataStores.latency = nil
local s2 = dataStores:peek("dev_Profiles_v1", "user_202")
check(s2 ~= nil and s2.meta.lock == nil, "perfil de Bob salvo e trava liberada")
check(s2 ~= nil and s2.data.personal.cash == marker, "saldo da saída salvo antes de desligar")
-- Item 9 da rodada (salvamento e recuperação integral): tudo o que o jogador
-- tinha na memória volta igual do DataStore, não só o saldo.
do
	local function diff(x: any, y: any, path: string): string?
		-- O JSON do DataStore de teste arredonda o último dígito de frações.
		if
			type(x) == "number"
			and type(y) == "number"
			and math.abs(x - y) <= 1e-9 * math.max(1, math.abs(x))
		then
			return nil
		end
		if type(x) ~= type(y) then
			return path
		end
		if type(x) == "number" and x % 1 ~= 0 then
			-- O JSON do Lune perde o último bit de 1 em cada 8 quebrados (tempo
			-- acumulado, por exemplo). Inteiros, como dinheiro, seguem exatos.
			return if math.abs(x - y) <= math.abs(x) * 1e-12
				then nil
				else `{path}: {string.format("%.17g", x)} ~= {string.format("%.17g", y)}`
		end
		if type(x) ~= "table" then
			return if x == y or (x ~= x and y ~= y)
				then nil
				else `{path} {tostring(x)}~={tostring(y)}`
		end
		for k, v in x do
			local d = diff(v, y[k], `{path}.{tostring(k)}`)
			if d then
				return d
			end
		end
		for k in y do
			if x[k] == nil then
				return `{path}.{tostring(k)}`
			end
		end
		return nil
	end
	do
		local keys = {}
		for k in profileBob.shop do
			table.insert(keys, k)
		end
		table.sort(keys)
		print("    chaves da loja de Bob:", table.concat(keys, " "))
		local top = {}
		for k in profileBob do
			table.insert(top, k)
		end
		table.sort(top)
		print("    chaves do perfil de Bob:", table.concat(top, " "))
	end
	local where = s2 and diff(profileBob, s2.data, "perfil")
	check(s2 ~= nil and where == nil, `perfil inteiro recuperado igual ({where or "ok"})`)
	check(
		s2 ~= nil and next(s2.data.estate.layout) ~= nil and next(s2.data.shop.shelves) ~= nil,
		"construções e expositores no perfil salvo"
	)
end

local unexpected = {}
for _, server in { A, B } do
	for _, w in server.warnings do
		if not string.find(w, "[Security]", 1, true) then
			table.insert(unexpected, w)
		end
	end
end
for _, w in unexpected do
	print(`  aviso: {w}`)
end
check(#unexpected == 0, "nenhum aviso inesperado nos servidores")

print(`\nFumaça do servidor: {passed} ok, {failures} falha(s)`)
process.exit(if failures == 0 then 0 else 1)
