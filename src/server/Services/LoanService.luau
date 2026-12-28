--!strict
--[[
	LoanService: empréstimo de emergência do Banco Central (fila 27).

	TakeLoan(valor): credita uma vez (id pelo número do empréstimo) e registra
	a dívida com juros fixos. A cada LoanLogic.PAY_EVERY segundos cobra uma
	parcela (id pelo número da parcela) se o saldo ficar acima da reserva.
	RepayLoan: quita o restante de uma vez, se houver saldo.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local LoanLogic = require(ReplicatedStorage.Shared.Logic.LoanLogic)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local DataService = require(script.Parent.DataService)
local EconomyService = require(script.Parent.EconomyService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)

local LoanService = {}

local ACCOUNT = "personal"
local lastPay: { [Player]: number } = {}

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

local function take(player: Player, amount: number)
	local profile = DataService.getProfile(player)
	if not profile then
		return
	end
	local ok, err = LoanLogic.canTake(profile.loan, amount, profile.personal.lifetimeEarned)
	if not ok then
		notify(player, `notify.loan.{err}`, {
			amount = LoanLogic.limit(profile.loan, profile.personal.lifetimeEarned),
		})
		return
	end
	profile.loan = profile.loan or LoanLogic.new()
	local loan = profile.loan
	local credited = EconomyService.transact(player, {
		id = `loan_{player.UserId}_{loan.s + 1}`,
		to = ACCOUNT,
		amount = amount,
		reason = "bank.loan",
		category = "income",
	})
	if not credited then
		return
	end
	local owe = LoanLogic.commit(loan, amount)
	lastPay[player] = os.clock()
	notify(player, "notify.loan.taken", { amount = amount, owe = owe, inst = loan.inst })
	StateService.markDirty(player)
end

local function pay(player: Player, profile: any, amount: number): boolean
	local loan = profile.loan
	local paid = EconomyService.transact(player, {
		id = `loanpay_{player.UserId}_{loan.s}_{loan.n + 1}`,
		from = ACCOUNT,
		amount = amount,
		reason = "bank.loanPayment",
		category = "spend",
	})
	if paid then
		LoanLogic.paid(loan, amount)
		if loan.owe == 0 then
			notify(player, "notify.loan.done")
		end
		StateService.markDirty(player)
	end
	return paid
end

local function repay(player: Player)
	local profile = DataService.getProfile(player)
	if not profile or not profile.loan or profile.loan.owe <= 0 then
		return
	end
	local owe = profile.loan.owe
	if profile.personal.cash < owe then
		notify(player, "notify.loan.no_funds", { amount = owe })
		return
	end
	pay(player, profile, owe)
end

function LoanService.tick(player: Player)
	local profile = DataService.getProfile(player)
	if not profile or not profile.loan or profile.loan.owe <= 0 then
		return
	end
	local due = LoanLogic.installment(profile.loan, profile.personal.cash)
	if due > 0 then
		pay(player, profile, due)
	end
end

function LoanService._take(player: Player, amount: number)
	take(player, amount)
end
function LoanService._repay(player: Player)
	repay(player)
end

function LoanService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if profile then
			local loan = profile.loan
			state.loan = {
				owe = loan and loan.owe or 0,
				inst = loan and loan.inst or 0,
				limit = LoanLogic.limit(loan, profile.personal.lifetimeEarned),
			}
		end
	end)
end

function LoanService.start()
	SecurityService.listen("TakeLoan", {
		capacity = 2,
		perSecond = 0.2,
		validate = function(amount: any, ...)
			return select("#", ...) == 0 and Validate.integer(amount, LoanLogic.MIN, LoanLogic.MAX)
		end,
	}, take)
	SecurityService.listen("RepayLoan", {
		capacity = 2,
		perSecond = 0.2,
		validate = function(...)
			return select("#", ...) == 0
		end,
	}, repay)
	Players.PlayerRemoving:Connect(function(player: Player)
		lastPay[player] = nil
	end)
	task.spawn(function()
		while true do
			task.wait(5)
			local now = os.clock()
			for _, player in Players:GetPlayers() do
				if now - (lastPay[player] or 0) >= LoanLogic.PAY_EVERY then
					lastPay[player] = now
					pcall(LoanService.tick, player)
				end
			end
		end
	end)
end

return LoanService
