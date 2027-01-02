--!strict
--[[
	Sweeper: tira do mundo as peças de um terreno que foi solto, em fatias por
	quadro. Tirar tudo de uma vez estoura o tempo do servidor (6.000 itens no
	Studio, c9cbdf1).

	As peças antigas ficam numa pasta à parte, então o terreno novo já pode ser
	montado na dele. Quem precisa do lugar espera só as peças que estão no
	caminho, e a limpeza acelera enquanto houver alguém esperando.
]]

local Sweeper = {}

-- Segundos de limpeza por quadro.
local SLOW = 0.006 -- ninguém espera: não pesa para quem está jogando
local FAST = 0.025 -- alguém espera o lugar
local REPORT_FROM = 500 -- a partir de quantas peças a limpeza vai para o log

type Job = {
	list: { Instance }, -- tira do fim para o começo
	folders: { Instance },
	waiting: number,
	total: number,
	frames: number,
	spent: number, -- segundos gastos tirando peças
	started: number,
}

local jobs: { [string]: Job } = {}

local function run(id: string, job: Job)
	while #job.list > 0 do
		local since = os.clock()
		local budget = if job.waiting > 0 then FAST else SLOW
		while #job.list > 0 and os.clock() - since < budget do
			local piece = table.remove(job.list) :: Instance
			piece:Destroy()
		end
		job.frames += 1
		job.spent += os.clock() - since
		if #job.list > 0 then
			task.wait()
		end
	end
	for _, folder in job.folders do
		folder:Destroy()
	end
	jobs[id] = nil
	if job.total >= REPORT_FROM then
		print(
			string.format(
				"[Limpeza] %s: %d peças em %.1f s, %.1f s de servidor, %d quadros",
				id,
				job.total,
				os.clock() - job.started,
				job.spent,
				job.frames
			)
		)
	end
end

-- Ainda há peças do terreno anterior neste território?
function Sweeper.busy(id: string): boolean
	return jobs[id] ~= nil
end

-- Começa a tirar tudo o que está na pasta (e a própria pasta). Não espera.
function Sweeper.sweep(id: string, folder: Instance)
	local pieces = folder:GetChildren()
	local job = jobs[id]
	if job then
		-- Outra saída durante a limpeza: entra na mesma fila.
		for _, piece in pieces do
			table.insert(job.list, piece)
		end
		table.insert(job.folders, folder)
		job.total += #pieces
		return
	end
	local new: Job = {
		list = pieces,
		folders = { folder },
		waiting = 0,
		total = #pieces,
		frames = 0,
		spent = 0,
		started = os.clock(),
	}
	jobs[id] = new
	task.spawn(run, id, new)
end

-- Espera sair o que está no caminho (sem `inTheWay`, tudo), que passa na frente.
function Sweeper.clear(id: string, inTheWay: ((Instance) -> boolean)?)
	local job = jobs[id]
	if not job then
		return
	end
	local rest: { Instance } = {}
	if inTheWay then
		local first: { Instance } = {}
		for _, piece in job.list do
			table.insert(if inTheWay(piece) then first else rest, piece)
		end
		local keep = #rest
		for _, piece in first do
			table.insert(rest, piece)
		end
		job.list = rest
		job.waiting += 1
		while jobs[id] == job and #job.list > keep do
			task.wait()
		end
	else
		job.waiting += 1
		while jobs[id] == job do
			task.wait()
		end
	end
	job.waiting -= 1
end

return Sweeper
