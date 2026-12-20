--!nocheck
--[[
	Teste de integração do SERVIDOR (fumaça), rodando fora do Roblox com Lune.

	Carrega o place gerado pelo Rojo (build/EmpireInc.rbxl), executa o
	Main.server real com TODOS os serviços reais e simula jogadores:
	entrar, carregar perfil, reivindicar terreno, ganhar dinheiro (DevTools),
	sair, voltar em OUTRO servidor e conferir que tudo persistiu.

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

local dataStores = newDataStoreService()

print("Servidor A: inicialização")
local A = bootServer(dataStores, "job-A")
local city = A.workspace:FindFirstChild("City")
check(city ~= nil, "a cidade foi construída no Workspace")
check(A.workspace:FindFirstChild("Baseplate") == nil, "a Baseplate padrão foi removida")
local lots = city and city:FindFirstChild("Lots")
check(lots ~= nil and #lots:GetChildren() == 32, "32 terrenos criados")

local PlotService = A:service("PlotService")
local DataService = A:service("DataService")
local WorldService = A:service("WorldService")
check(DataService.environment == "dev", "ambiente resolvido como dev")

print("Jogador 1 entra")
local p1 = A.players:add(101, "Ana", "pt-br")
p1:spawn(roblox.Vector3.new(0, 5, 0))
waitFor(function()
	return DataService.getProfile(p1) ~= nil
end, 5, "perfil de Ana")
local profile = DataService.getProfile(p1)
check(profile ~= nil and profile.schemaVersion == 2, "perfil novo criado na versão 2")
check(profile and profile.tutorial.step == "claimLot", "tutorial começa em claimLot")

waitFor(function()
	return A:remote("StateSync"):last(p1) ~= nil
end, 3, "StateSync de Ana")
local state = A:remote("StateSync"):last(p1)
state = state and state[1]
check(state and state.personalCash == 5000, "estado inicial: E$ 5.000")
check(state and state.tutorialStep == "claimLot", "estado: tutorialStep = claimLot")
check(state and state.homeSlotId == nil, "estado: sem terreno")

print("Reivindicar de longe deve falhar")
A:fire(p1, "ClaimPlot", "A1")
task.wait(0.1)
check(table.find(notifications(A, p1), "notify.tooFar") ~= nil, "longe demais é recusado")
check(next(profile.deeds) == nil, "nenhuma escritura criada")

print("Argumentos inválidos são ignorados")
A:fire(p1, "ClaimPlot", { "A1" })
A:fire(p1, "ClaimPlot", "A1", "extra")
task.wait(0.1)
check(A:service("SecurityService").suspicionOf(p1) >= 2, "argumentos inválidos são sinalizados")

print("Reivindicar perto deve funcionar")
local slotId = "A1"
local entrance = WorldService.lotEntrance(slotId)
p1.Character.root.CFrame = entrance
task.wait(2.5) -- deixa o limitador recarregar
A:fire(p1, "ClaimPlot", slotId)
waitFor(function()
	return next(profile.deeds) ~= nil
end, 2, "escritura criada")
local lot = lots:FindFirstChild(slotId)
check(lot:GetAttribute("OwnerUserId") == 101, "placa: dono é Ana")
check(lot:GetAttribute("OwnerName") == "Ana", "placa: nome de Ana")
check(PlotService.homeSlot(p1) == slotId, "terreno de casa = A1")
check(profile.tutorial.step == "welcome", "tutorial avançou para welcome")
check(profile.personal.cash == 5000, "primeiro terreno é grátis")
check(table.find(notifications(A, p1), "notify.plotClaimed") ~= nil, "aviso de terreno conquistado")

print("Segundo terreno deve ser recusado (limite 1)")
task.wait(1.1)
local before = #notifications(A, p1)
p1.Character.root.CFrame = WorldService.lotEntrance("A2")
A:fire(p1, "ClaimPlot", "A2")
task.wait(0.1)
local keys = notifications(A, p1)
check(#keys > before and keys[#keys] == "notify.maxDeeds", "limite de terrenos respeitado")

print("Tutorial: confirmação do passo welcome")
A:fire(p1, "TutorialAck", "claimLot") -- passo errado: ignorado
A:fire(p1, "TutorialAck", "welcome")
task.wait(0.1)
check(profile.tutorial.step == "done", "tutorial concluído")

print("DevTools: +E$ 1.000 (Studio/dev)")
A:fire(p1, "DevCommand", "addCash", 1000)
A:fire(p1, "DevCommand", "addCash", -50) -- inválido
A:fire(p1, "DevCommand", "addCash", 1.5) -- inválido
task.wait(0.1)
check(profile.personal.cash == 6000, "saldo = E$ 6.000")

print("Voltar para casa")
p1.Character.root.CFrame = roblox.CFrame.new(0, 5, 0)
task.wait(2.1)
A:fire(p1, "GoHome")
task.wait(0.1)
check((p1.Character.root.Position - entrance.Position).Magnitude < 0.01, "GoHome teleporta para A1")

waitFor(function()
	local last = A:remote("StateSync"):last(p1)
	return last and last[1].personalCash == 6000 and last[1].homeSlotId == slotId
end, 3, "StateSync com saldo e terreno")
local synced = A:remote("StateSync"):last(p1)[1]
check(synced.tutorialStep == "done" and synced.deedCount == 1, "StateSync: tutorial e escrituras")

print("Jogador 2 não pode pegar o terreno de Ana")
local p2 = A.players:add(202, "Bob", "en-us")
p2:spawn(roblox.Vector3.new(0, 5, 0))
waitFor(function()
	return DataService.getProfile(p2) ~= nil
end, 5, "perfil de Bob")
p2.Character.root.CFrame = entrance
A:fire(p2, "ClaimPlot", slotId)
task.wait(0.1)
local bobKeys = notifications(A, p2)
check(bobKeys[#bobKeys] == "notify.plotTaken", "terreno ocupado é recusado")
check(lot:GetAttribute("OwnerUserId") == 101, "dono continua Ana")

print("Ana sai: salvamento e liberação do terreno")
A.players:remove(p1)
waitFor(function()
	local saved = dataStores:peek("dev_Profiles_v1", "user_101")
	return saved ~= nil and saved.meta.lock == nil
end, 5, "perfil salvo e trava liberada")
local saved = dataStores:peek("dev_Profiles_v1", "user_101")
check(saved and saved.data and saved.data.personal.cash == 6000, "saldo salvo = E$ 6.000")
check(lot:GetAttribute("OwnerUserId") == 0, "terreno A1 liberado no servidor A")

print("Servidor B: Ana volta em outro servidor")
local B = bootServer(dataStores, "job-B")
local pB = B.players:add(101, "Ana", "pt-br")
pB:spawn(roblox.Vector3.new(0, 5, 0))
local DataB = B:service("DataService")
waitFor(function()
	return DataB.getProfile(pB) ~= nil
end, 5, "perfil de Ana no servidor B")
local profileB = DataB.getProfile(pB)
check(profileB and profileB.personal.cash == 6000, "saldo persistiu (E$ 6.000)")
check(profileB and profileB.tutorial.step == "done", "tutorial persistiu")
local deedCount = 0
for _ in (profileB and profileB.deeds or {}) do
	deedCount += 1
end
check(deedCount == 1, "escritura persistiu")
local homeB = B:service("PlotService").homeSlot(pB)
check(homeB ~= nil, "escritura materializada num terreno do servidor B")
local lotB = homeB and B.workspace.City.Lots:FindFirstChild(homeB)
check(lotB and lotB:GetAttribute("OwnerUserId") == 101, "placa no servidor B mostra Ana")
task.wait(0.4)
local homeEntrance = homeB and B:service("WorldService").lotEntrance(homeB)
check(
	homeEntrance and (pB.Character.root.Position - homeEntrance.Position).Magnitude < 0.01,
	"ao entrar, Ana é levada ao seu terreno"
)

print("Desligamento do servidor B salva todos")
B:shutdown()
local savedB = dataStores:peek("dev_Profiles_v1", "user_101")
check(savedB and savedB.meta.lock == nil, "trava liberada no desligamento")

print("Bob sai do servidor A")
A.players:remove(p2)
waitFor(function()
	local s = dataStores:peek("dev_Profiles_v1", "user_202")
	return s ~= nil and s.meta.lock == nil
end, 5, "perfil de Bob salvo")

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
