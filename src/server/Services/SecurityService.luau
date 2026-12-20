--!strict
--[[
	SecurityService: porta de entrada de TODO remote vindo do cliente.

	Para cada remote: limite de taxa por jogador, validação dos argumentos,
	perfil carregado e erro isolado (um handler com erro não derruba o servidor).
	Chamadas recusadas contam "pontos de suspeita" registrados no log.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RateLimiter = require(ReplicatedStorage.Shared.Logic.RateLimiter)
local Remotes = require(ReplicatedStorage.Shared.Net.Remotes)
local NetService = require(script.Parent.NetService)
local DataService = require(script.Parent.DataService)

local SecurityService = {}

export type Spec = {
	capacity: number, -- rajada máxima
	perSecond: number, -- chamadas sustentadas por segundo
	validate: (...any) -> boolean,
	requireProfile: boolean?,
}

local SUSPICION_WARN_EVERY = 25

local suspicion: { [Player]: number } = {}
local limiters: { RateLimiter.Limiter } = {}

local function flag(player: Player, remoteName: string, why: string)
	local count = (suspicion[player] or 0) + 1
	suspicion[player] = count
	if count % SUSPICION_WARN_EVERY == 1 then
		warn(`[Security] {player.Name} ({player.UserId}) {remoteName}: {why} (pontos: {count})`)
	end
end

function SecurityService.init()
	Players.PlayerRemoving:Connect(function(player)
		suspicion[player] = nil
		for _, limiter in limiters do
			limiter:forget(player)
		end
	end)
end

function SecurityService.suspicionOf(player: Player): number
	return suspicion[player] or 0
end

function SecurityService.listen(remoteName: string, spec: Spec, handler: (Player, ...any) -> ())
	assert(Remotes[remoteName] == "toServer", `{remoteName} não é um remote cliente -> servidor`)
	local limiter = RateLimiter.new(spec.capacity, spec.perSecond)
	table.insert(limiters, limiter)
	NetService.get(remoteName).OnServerEvent:Connect(function(player: Player, ...: any)
		if not limiter:allow(player, os.clock()) then
			flag(player, remoteName, "limite de taxa")
			return
		end
		if not spec.validate(...) then
			flag(player, remoteName, "argumentos inválidos")
			return
		end
		if spec.requireProfile ~= false and DataService.getProfile(player) == nil then
			return
		end
		local ok, err = pcall(handler, player, ...)
		if not ok then
			warn(`[Security] erro no handler de {remoteName}: {err}`)
		end
	end)
end

return SecurityService
