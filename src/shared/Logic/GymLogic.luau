--!strict
--[[
	GymLogic: academia e espaço de treino (capítulo 8).

	Lotação = armários × ARMARIO_CAP: quem chega com a academia cheia volta
	outro dia (não paga). Quem entra paga diária (ou usa o plano fictício),
	guarda as coisas num armário, reserva um aparelho livre e higienizado,
	treina e, ao sair do aparelho, higieniza (ou deixa para a limpeza). Um
	aparelho tem um usuário por vez. Ao sair, o armário fica livre.

	Estado só do servidor (frequentadores fictícios); o dinheiro passa pelo
	livro-caixa na entrada.
]]

local GymLogic = {}

GymLogic.LOCKER_CAP = 4 -- pessoas por armário (lotação)
GymLogic.DAY_PASS = 15
GymLogic.PLAN_VISIT = 9 -- valor por visita de quem tem plano (já pago)
GymLogic.TRAIN = 30 -- segundos num aparelho
GymLogic.SELF_CLEAN = 0.8 -- chance de o próprio aluno higienizar

export type Member = {
	id: number,
	machine: string?,
	t: number,
	phase: "waiting" | "training",
}
export type Gym = {
	lockers: number,
	machines: { [string]: { user: number?, dirty: boolean } },
	members: { Member },
	seq: number,
}

function GymLogic.new(): Gym
	return { lockers = 0, machines = {}, members = {}, seq = 0 }
end

-- Acompanha a planta (aparelhos e armários). Aparelho removido tira o aluno.
function GymLogic.reconcile(g: Gym, machines: { [string]: boolean }, lockers: number)
	g.lockers = lockers
	for pid in machines do
		if not g.machines[pid] then
			g.machines[pid] = { dirty = false }
		end
	end
	for pid in g.machines do
		if not machines[pid] then
			g.machines[pid] = nil
			for _, m in g.members do
				if m.machine == pid then
					m.machine, m.phase = nil, "waiting"
				end
			end
		end
	end
end

function GymLogic.capacity(g: Gym): number
	return g.lockers * GymLogic.LOCKER_CAP
end

-- Entrada: só se houver lugar. Devolve o id e o valor a cobrar.
function GymLogic.enter(g: Gym, hasPlan: boolean): (number?, number)
	if #g.members >= GymLogic.capacity(g) then
		return nil, 0
	end
	g.seq += 1
	table.insert(g.members, { id = g.seq, t = 0, phase = "waiting" })
	return g.seq, if hasPlan then GymLogic.PLAN_VISIT else GymLogic.DAY_PASS
end

local function freeMachine(g: Gym, off: { [string]: boolean }?): string?
	local ids = {}
	for pid, m in g.machines do
		if m.user == nil and not m.dirty and not (off and off[pid]) then
			table.insert(ids, pid)
		end
	end
	table.sort(ids)
	return ids[1]
end

-- Um passo: quem espera pega aparelho livre e limpo; quem terminou sai
-- (higienizando ou deixando sujo). Devolve quantos saíram e quantos
-- aparelhos ficaram sujos. off: aparelhos sem acesso (quem já treina termina).
function GymLogic.step(
	g: Gym,
	dt: number,
	rng: () -> number,
	off: { [string]: boolean }?
): (number, number)
	local left, dirtied = 0, 0
	for i = #g.members, 1, -1 do
		local m = g.members[i]
		if m.phase == "training" then
			m.t -= dt
			if m.t <= 0 then
				local mach = m.machine and g.machines[m.machine]
				if mach then
					mach.user = nil
					if rng() >= GymLogic.SELF_CLEAN then
						mach.dirty = true
						dirtied += 1
					end
				end
				table.remove(g.members, i)
				left += 1
			end
		end
	end
	for _, m in g.members do
		if m.phase == "waiting" then
			local pid = freeMachine(g, off)
			if not pid then
				break
			end
			g.machines[pid].user = m.id
			m.machine, m.phase, m.t = pid, "training", GymLogic.TRAIN
		end
	end
	return left, dirtied
end

-- Limpeza de um aparelho sujo (funcionário ou dono).
function GymLogic.sanitize(g: Gym, pid: string): boolean
	local m = g.machines[pid]
	if not m or not m.dirty then
		return false
	end
	m.dirty = false
	return true
end

function GymLogic.dirtyMachines(g: Gym): { string }
	local out = {}
	for pid, m in g.machines do
		if m.dirty then
			table.insert(out, pid)
		end
	end
	table.sort(out)
	return out
end

return GymLogic
