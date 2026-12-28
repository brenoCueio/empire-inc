--!strict
--[[
	DataService: ciclo de vida do perfil de cada jogador no servidor.

	Entrada  -> carrega com trava de sessão (ProfileSession), com novas tentativas
	Jogo     -> o perfil em memória é a única fonte de verdade
	Autosave -> a cada AUTOSAVE_INTERVAL, escalonado por jogador
	Saída    -> salva e solta a trava
	Desligar -> BindToClose salva todos e espera terminar

	Se o perfil não carregar, o jogador é desconectado com uma mensagem:
	nunca joga com um perfil vazio por cima dos dados reais.
]]

local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local GameConfig = require(ReplicatedStorage.Shared.Config.Game)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ProfileSchema = require(script.Parent.Parent.Core.ProfileSchema)
local ProfileSession = require(script.Parent.Parent.Core.ProfileSession)
local RobloxDataStore = require(script.Parent.Parent.Adapters.RobloxDataStore)

local DataService = {}

DataService.environment = "dev" :: Environment.Name

local manager: ProfileSession.Manager
local sessions: { [Player]: ProfileSession.Session } = {}
local releasing: { [number]: boolean } = {}
local loadedCallbacks: { (Player, any) -> () } = {}
local shuttingDown = false

local function keyFor(userId: number): string
	return `user_{userId}`
end

local function kick(player: Player, stringKey: string)
	local locale = Strings.normalizeLocale(player.LocaleId)
	player:Kick(Strings.get(stringKey, locale))
end

local KICK_FOR_STATUS: { [string]: string } = {
	locked = "kick.locked",
	newer_version = "kick.newerVersion",
}

local function loadPlayer(player: Player)
	local userId = player.UserId
	-- Se o jogador saiu e voltou ao MESMO servidor, espera o salvamento anterior.
	local waited = 0
	while releasing[userId] and waited < 30 do
		waited += task.wait(0.5)
	end

	local lastStatus = "error"
	for attempt = 1, GameConfig.LOAD_RETRIES do
		if player.Parent == nil then
			return
		end
		local session, status = manager:load(keyFor(userId))
		if session then
			if player.Parent == nil then
				-- Saiu durante o carregamento: solta a trava na hora.
				manager:save(session, true)
				return
			end
			local profile = session.data
			if profile.settings.locale == nil then
				profile.settings.locale = Strings.normalizeLocale(player.LocaleId)
			end
			sessions[player] = session
			for _, callback in loadedCallbacks do
				task.spawn(callback, player, profile)
			end
			return
		end
		lastStatus = status
		if status ~= "locked" and status ~= "error" then
			break -- corrupto, versão mais nova ou migração com erro: não adianta tentar de novo
		end
		warn(`[DataService] carregar {userId}: {status} (tentativa {attempt})`)
		if attempt < GameConfig.LOAD_RETRIES then
			task.wait(GameConfig.LOAD_RETRY_DELAY)
		end
	end
	warn(`[DataService] perfil de {userId} não carregou: {lastStatus}`)
	kick(player, KICK_FOR_STATUS[lastStatus] or "kick.loadFailed")
end

-- Modo de teste (só DEV/TESTE, DevSandbox): o jogo passa a usar uma cópia
-- montada na hora. O perfil verdadeiro continua em session.data e é o único
-- que vai para o DataStore; a cópia nunca é salva e some ao sair.
local sandboxes: { [Player]: any } = {}

local function release(player: Player)
	sandboxes[player] = nil
	local session = sessions[player]
	if not session then
		return
	end
	sessions[player] = nil
	local userId = player.UserId
	releasing[userId] = true
	local status = manager:save(session, true)
	if status ~= "ok" and status ~= "released" then
		warn(`[DataService] salvar na saída de {userId}: {status}`)
	end
	releasing[userId] = nil
end

local function autosaveLoop()
	-- Cada perfil conta o intervalo a partir do próprio carregamento (mais uma
	-- folga pelo UserId), então os jogadores não salvam todos no mesmo segundo.
	local saving: { [ProfileSession.Session]: boolean } = {}
	while not shuttingDown do
		task.wait(1)
		local now = os.time()
		for player, session in sessions do
			local due = GameConfig.AUTOSAVE_INTERVAL + (player.UserId % 10)
			if not saving[session] and now - session.lastSavedAt >= due then
				saving[session] = true
				task.spawn(function()
					local status = manager:save(session, false)
					saving[session] = nil
					if status == "lost_lock" then
						sessions[player] = nil
						kick(player, "kick.lostLock")
					elseif status ~= "ok" then
						warn(`[DataService] autosave de {player.UserId}: {status}`)
					end
				end)
			end
		end
	end
end

function DataService.init()
	local env = Environment.resolve(game.PlaceId, RunService:IsStudio())
	DataService.environment = env
	local jobId = if game.JobId ~= ""
		then game.JobId
		else `studio-{HttpService:GenerateGUID(false)}`
	manager = ProfileSession.new({
		store = RobloxDataStore.new(Environment.storeName(env, "Profiles_v1")) :: any,
		backupStore = RobloxDataStore.new(Environment.storeName(env, "ProfileBackups_v1")) :: any,
		schema = ProfileSchema :: any,
		jobId = jobId,
		now = os.time,
		-- No Studio só existe um servidor usando os dados "dev_". Parar o Play
		-- às vezes encerra antes de a trava ser solta; sem timeout, o próximo
		-- Play assume a trava em vez de expulsar o jogador por minutos.
		lockTimeout = if RunService:IsStudio() then 0 else nil,
	})
	print(`[DataService] ambiente: {env}`)
end

function DataService.start()
	Players.PlayerAdded:Connect(loadPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(loadPlayer, player)
	end
	Players.PlayerRemoving:Connect(release)

	game:BindToClose(function()
		shuttingDown = true
		local pending = 0
		for player in sessions do
			pending += 1
			task.spawn(function()
				release(player)
				pending -= 1
			end)
		end
		-- Espera também os saves de saída já em andamento: PlayerRemoving
		-- costuma rodar antes daqui e tira o jogador de `sessions` antes de
		-- salvar; sem isso o servidor fechava no meio do save (perda do que
		-- veio depois do último autosave). No Studio, prazo menor.
		local limit = if RunService:IsStudio() then 10 else 25
		local start = os.clock()
		while (pending > 0 or next(releasing) ~= nil) and os.clock() - start < limit do
			task.wait(0.1)
		end
	end)

	task.spawn(autosaveLoop)
end

-- Perfil em memória do jogador, ou nil se ainda não carregou.
function DataService.getProfile(player: Player): any?
	local session = sessions[player]
	if not session then
		return nil
	end
	return sandboxes[player] or session.data
end

-- Liga (data) ou desliga (nil) o modo de teste. Só o DevSandbox chama, e só
-- fora da produção.
function DataService.setSandbox(player: Player, data: any?)
	if data ~= nil and not Environment.devToolsAllowed(DataService.environment) then
		return
	end
	if sessions[player] then
		sandboxes[player] = data
	end
end

function DataService.inSandbox(player: Player): boolean
	return sandboxes[player] ~= nil
end

function DataService.getProfileByUserId(userId: number): any?
	local player = Players:GetPlayerByUserId(userId)
	return player and DataService.getProfile(player)
end

-- Salva agora (usado pelas compras com Robux). true se gravou.
function DataService.saveNow(userId: number): boolean
	local player = Players:GetPlayerByUserId(userId)
	local session = player and sessions[player]
	if not session then
		return false
	end
	local status = manager:save(session, false)
	if status == "lost_lock" and player then
		sessions[player] = nil
		kick(player, "kick.lostLock")
	end
	return status == "ok"
end

-- Chama callback(player, profile) quando um perfil termina de carregar.
function DataService.onProfileLoaded(callback: (Player, any) -> ())
	table.insert(loadedCallbacks, callback)
	for player, session in sessions do
		task.spawn(callback, player, session.data)
	end
end

return DataService
