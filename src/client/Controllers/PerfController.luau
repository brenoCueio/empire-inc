--!strict
--[[
	PerfController: medidor de desempenho do painel de teste (DEV/TESTE).

	Mostra FPS, tempo de quadro mediano e p95 (últimos 600 quadros), memória,
	rede, peças do próprio território, bonecos e peças no Workspace. "Registrar"
	imprime uma linha no console (F9) para copiar no relatório de QA:
	  [Perf] device=... fps=... med=...ms p95=...ms mem=...MB ...
	Metas do prompt mestre: 60 FPS no PC (16,7 ms) e 30 FPS no celular (33,3 ms).
	Contar o Workspace custa caro: só roda a cada 5 s e só com o painel aberto.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Mode = require(script.Parent.Parent.Mode)
local Theme = require(script.Parent.Parent.UI.Theme)
local Quality = require(script.Parent.Parent.Quality)
local Territory = require(script.Parent.Parent.Territory)
local CrowdController = require(script.Parent.CrowdController)

local PerfController = {}

local WINDOW = 600
local frames: { number } = table.create(WINDOW, 0)
local head = 0
local filled = 0
local gui: ScreenGui
local panel: Frame
local label: TextLabel
local visible = false
local covered = false -- painel grande aberto: o medidor sai da frente
local counts = { territory = 0, workspace = 0, npcs = 0, at = 0 }

local function percentile(sorted: { number }, q: number): number
	if #sorted == 0 then
		return 0
	end
	local i = math.clamp(math.ceil(#sorted * q), 1, #sorted)
	return sorted[i]
end

local function countParts(root: Instance?): number
	if not root then
		return 0
	end
	local n = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

local function recount()
	counts.territory = countParts(Territory.model())
	counts.workspace = countParts(Workspace)
	local npcs = 0
	for _, d in Workspace:GetDescendants() do
		if d:IsA("Humanoid") then
			npcs += 1
		end
	end
	counts.npcs = npcs - #Players:GetPlayers()
	counts.at = os.clock()
end

-- Ritmo do servidor (DevToolsService publica só fora da produção).
local function serverPace(): string
	local v = game:GetService("ReplicatedStorage"):GetAttribute("EmpireServerPace")
	return if type(v) == "string" then v else "?"
end

-- Clientes no servidor: simulados / em atividade comercial / bonecos com física.
local function serverCrowd(): (string, string, string)
	local v = game:GetService("ReplicatedStorage"):GetAttribute("EmpireCrowd")
	local a, b, c = string.match(if type(v) == "string" then v else "", "^(%d+)/(%d+)/(%d+)$")
	return a or "?", b or "?", c or "?"
end

-- Última desistência por caminho bloqueado (ShopService, fora da produção).
local function lastBlock(): string
	local v = game:GetService("ReplicatedStorage"):GetAttribute("EmpireLastBlock")
	return if type(v) == "string" then v else "-"
end

-- Custo do servidor (EmpirePerf): volta da loja, rotas, bonecos, modelos.
local function serverCost(): string
	local v = game:GetService("ReplicatedStorage"):GetAttribute("EmpirePerf")
	return if type(v) == "string" then v else "-"
end

-- Ritmo de cada caixa, tempo escolhendo e portão da entrada (EmpireLanes).
local function lanes(): string
	local v = game:GetService("ReplicatedStorage"):GetAttribute("EmpireLanes")
	return if type(v) == "string" then v else "-"
end

-- Entraram, compraram e desistiram (com o motivo), desde que a loja abriu.
local function visits(): string
	local v = game:GetService("ReplicatedStorage"):GetAttribute("EmpireVisits")
	return if type(v) == "string" then v else "-"
end

local function report(): string
	local crowdTotal, crowdFull, crowdSimple, crowdFar = CrowdController.counts()
	local simN, activeN, drawnN = serverCrowd()
	local sample = table.create(filled, 0)
	for i = 1, filled do
		sample[i] = frames[i]
	end
	table.sort(sample)
	local med = percentile(sample, 0.5) * 1000
	local p95 = percentile(sample, 0.95) * 1000
	local avg = 0
	for _, v in sample do
		avg += v
	end
	avg = if filled > 0 then avg / filled else 0
	local fps = if avg > 0 then 1 / avg else 0
	local view = Workspace.CurrentCamera and Workspace.CurrentCamera.ViewportSize or Vector2.zero
	local device = if UserInputService.TouchEnabled then "touch" else "pc"
	return string.format(
		"device=%s gfx=%s view=%dx%d fps=%.0f med=%.1fms p95=%.1fms mem=%.0fMB in=%.0fKB/s out=%.0fKB/s territorio=%d pecas_ws=%d npcs=%d c2=%d/%d/%d srv=%s clientes: simulados=%s comercial=%s desenhados_aqui=%d (servidor=%s c2_completos=%d c2_simples=%d c2_longe=%d) bloqueio=%s visitas: %s filas: %s custo: %s",
		device,
		`{Quality.choice().p}/{Quality.autoLevel()}`,
		view.X,
		view.Y,
		fps,
		med,
		p95,
		Stats:GetTotalMemoryUsageMb(),
		Stats.DataReceiveKbps,
		Stats.DataSendKbps,
		counts.territory,
		counts.workspace,
		counts.npcs,
		crowdTotal,
		crowdFull,
		crowdSimple,
		serverPace(),
		simN,
		activeN,
		counts.npcs + crowdSimple + crowdFar,
		drawnN,
		crowdFull,
		crowdSimple,
		crowdFar,
		lastBlock(),
		visits(),
		lanes(),
		serverCost()
	)
end

function PerfController.isVisible(): boolean
	return visible
end

local function show()
	if gui then
		gui.Enabled = visible and not covered and Mode.get() ~= "build"
		panel.Visible = visible
	end
end

function PerfController.setCovered(on: boolean)
	covered = on
	show()
end

function PerfController.toggle()
	visible = not visible
	show()
	if visible then
		recount()
	end
end

function PerfController.init()
	gui = Instance.new("ScreenGui")
	gui.Enabled = false
	gui.Name = "EmpirePerf"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1 -- acima do Construir (0), embaixo dos painéis (9)
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	panel = Instance.new("Frame")
	-- Embaixo, à esquerda, ao lado do menu: a faixa direita perdia cliques com
	-- o medidor nela (reteste em c4b61f1). No Construir ele sai da tela.
	panel.AnchorPoint = Vector2.new(0, 1)
	panel.Position = UDim2.new(0, 200, 1, -10)
	Mode.subscribe(show)
	panel.Size = UDim2.fromOffset(300, 0)
	panel.AutomaticSize = Enum.AutomaticSize.Y
	panel.BackgroundColor3 = Theme.colors.background
	panel.BackgroundTransparency = 0.15
	panel.Visible = false
	panel.Active = false
	Theme.corner(panel, 10)
	Theme.padding(panel, 8)
	panel.Parent = gui
	local list = Instance.new("UIListLayout")
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Padding = UDim.new(0, 6)
	list.Parent = panel
	label = Theme.label(panel, "Text", 13, Theme.fonts.body)
	label.LayoutOrder = 1
	label.Size = UDim2.fromScale(1, 0)
	label.AutomaticSize = Enum.AutomaticSize.Y
	label.TextWrapped = true
	label.RichText = false
	local log = Theme.button(panel, "Log", Theme.colors.actionDark)
	log.LayoutOrder = 2
	log.Size = UDim2.new(1, 0, 0, 32)
	log.TextSize = 13
	log.Text = "Registrar no console (F9)"
	log.Activated:Connect(function()
		recount()
		print(`[Perf] {report()}`)
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

function PerfController.start()
	local shownAt = 0
	RunService.RenderStepped:Connect(function(dt)
		head = head % WINDOW + 1
		frames[head] = dt
		filled = math.min(filled + 1, WINDOW)
		if not visible then
			return
		end
		local now = os.clock()
		if now - counts.at > 5 then
			recount()
		end
		if now - shownAt > 0.5 then
			shownAt = now
			-- Dois valores por linha: um por linha tomava a altura toda da tela.
			label.Text = (string.gsub(report(), "(%S+ %S+) ", "%1\n"))
		end
	end)
end

return PerfController
