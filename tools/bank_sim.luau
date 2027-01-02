--[[
	Simula o banco do shopping (2 terminais e guichês abertos) por 2 horas:
	um cliente a cada Store.BANK_VISIT_SECONDS, 60% no terminal, 55% depósitos,
	valores de $100 a $1.500, e o carro-forte a cada Store.BANK_CIT_SECONDS.
	Compara a regra atual com duas propostas de ajuste. Valores por hora.
	Uso: lune run tools/bank_sim
]]
local BankLogic = require("../src/shared/Logic/BankLogic")
local Store = require("../src/shared/Config/Store")

local HOURS = 2
local SEEDS = 5

local function rngFrom(seed: number): () -> number
	local s = seed
	return function()
		s = (s * 1103515245 + 12345) % 2147483648
		return s / 2147483648
	end
end

-- rule: "atual" | "minimo" (só viaja se mover >= $2.000 ou faltar papel)
--       | "proporcional" (taxa = 2% do que move, entre $20 e $150)
local function run(rule: string, seed: number)
	local rng = rngFrom(seed)
	local bank = BankLogic.new()
	BankLogic.reconcile(bank, { a1 = true, a2 = true })
	local fees, cit, trips, moved, failed = 0, 0, 0, 0, 0
	local ids = { "a1", "a2" }
	local seconds = HOURS * 3600
	for t = Store.BANK_VISIT_SECONDS, seconds, Store.BANK_VISIT_SECONDS do
		local useAtm = rng() < 0.6
		local atm = if useAtm then ids[1 + math.floor(rng() * 2) % 2] else nil
		local deposit = bank.obligations < Store.BANK_DEPOSIT_MIN or rng() < 0.55
		local amount = Store.BANK_DEPOSIT_MIN
			+ math.floor(rng() * (Store.BANK_DEPOSIT_MAX - Store.BANK_DEPOSIT_MIN) / 10) * 10
		if deposit then
			local ok = BankLogic.deposit(bank, amount, atm)
			if not ok and atm then
				ok = BankLogic.deposit(bank, amount, nil)
			end
			fees += if ok then BankLogic.FEE_DEPOSIT else 0
		else
			amount = math.min(amount, bank.obligations)
			local id = BankLogic.beginWithdraw(bank, amount, atm)
			if not id and atm then
				id = BankLogic.beginWithdraw(bank, amount, nil)
			end
			if id then
				BankLogic.commit(bank, id)
				fees += BankLogic.FEE_WITHDRAW
			else
				failed += 1
			end
		end
		if t % Store.BANK_CIT_SECONDS < Store.BANK_VISIT_SECONDS then
			local plan = BankLogic.transportPlan(bank, nil)
			local total, paper = 0, false
			for _, step in plan do
				total += step.amount
				paper = paper or bank.atms[step.atm].paper < BankLogic.CIT_LOW_PAPER
			end
			local go = #plan > 0
			local fee = Store.BANK_CIT_FEE
			if rule == "minimo" then
				go = go and (total >= 2000 or paper)
			elseif rule == "proporcional" then
				fee = math.clamp(math.floor(total * 0.02), 20, Store.BANK_CIT_FEE)
			end
			if go then
				trips += 1
				cit += fee
				for _, step in plan do
					moved += BankLogic.refill(bank, step.atm, step.amount)
					bank.atms[step.atm].paper = BankLogic.ATM_PAPER_MAX
				end
			end
		end
	end
	return {
		fees = fees / HOURS,
		cit = cit / HOURS,
		trips = trips / HOURS,
		moved = moved / HOURS,
		failed = failed / HOURS,
	}
end

for _, rule in { "atual", "minimo", "proporcional" } do
	local sum = { fees = 0, cit = 0, trips = 0, moved = 0, failed = 0 }
	for seed = 1, SEEDS do
		local r = run(rule, seed * 97)
		for k, v in r do
			sum[k] += v / SEEDS
		end
	end
	print(
		string.format(
			"%-13s taxas/h=$%4.0f  carro-forte/h=$%5.0f (%4.1f viagens, move $%6.0f)  resultado/h=$%5.0f  saques recusados/h=%.1f",
			rule,
			sum.fees,
			sum.cit,
			sum.trips,
			sum.moved,
			sum.fees - sum.cit,
			sum.failed
		)
	)
end
