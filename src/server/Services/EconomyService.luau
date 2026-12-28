--!strict
--[[
	EconomyService: ÚNICA porta para mudar dinheiro no jogo.

	Todo valor é decidido no servidor. Nenhum outro serviço altera saldos
	diretamente: todos chamam EconomyService.transact, que usa o Ledger
	(regras, atomicidade, auditoria) e avisa a interface do jogador.
]]

local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Ledger = require(script.Parent.Parent.Core.Ledger)
local FinanceLogic = require(ReplicatedStorage.Shared.Logic.FinanceLogic)
local DataService = require(script.Parent.DataService)
local StateService = require(script.Parent.StateService)

local EconomyService = {}

export type Request = {
	from: string?,
	to: string?,
	amount: number,
	reason: string,
	category: Ledger.Category,
	id: string?, -- opcional: use um id estável quando a operação puder se repetir
	business: string?, -- empresa para os relatórios (receita/despesa)
}

function EconomyService.init() end

function EconomyService.transact(player: Player, request: Request): (boolean, string?)
	local profile = DataService.getProfile(player)
	if not profile then
		return false, "no_profile"
	end
	local ok, err = Ledger.apply(profile, {
		id = request.id or HttpService:GenerateGUID(false),
		from = request.from,
		to = request.to,
		amount = request.amount,
		reason = request.reason,
		category = request.category,
		business = request.business,
	}, os.time())
	if ok then
		-- Histórico do gráfico (só o que entra ou sai do saldo pessoal).
		local income = if request.to == "personal" then request.amount else 0
		local expense = if request.from == "personal" then request.amount else 0
		if income ~= expense then
			profile.finance = profile.finance or { b = {} }
			FinanceLogic.record(profile.finance, os.time(), income, expense)
		end
		StateService.markDirty(player)
	else
		warn(`[Economy] recusado para {player.UserId}: {err} ({request.reason})`)
	end
	return ok, err
end

function EconomyService.balance(player: Player, account: string): number?
	local profile = DataService.getProfile(player)
	return profile and Ledger.balance(profile, account)
end

return EconomyService
