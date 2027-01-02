--!strict
--[[
	StateService: envia ao cliente só o que a interface precisa (ClientState),
	agrupando mudanças a cada STATE_SYNC_INTERVAL para economizar rede.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Admins = require(ReplicatedStorage.Shared.Config.Admins)
local Environment = require(ReplicatedStorage.Shared.Config.Environment)
local GameConfig = require(ReplicatedStorage.Shared.Config.Game)
local Types = require(ReplicatedStorage.Shared.Types)
local FinanceLogic = require(ReplicatedStorage.Shared.Logic.FinanceLogic)
local GraphicsLogic = require(ReplicatedStorage.Shared.Logic.GraphicsLogic)
local NetService = require(script.Parent.NetService)
local DataService = require(script.Parent.DataService)
local SecurityService = require(script.Parent.SecurityService)

local StateService = {}

local dirty: { [Player]: boolean } = {}
-- Outros serviços acrescentam campos ao estado sem que este módulo dependa
-- deles (evita dependência circular). Ex.: PlotService informa homeSlotId.
local providers: { (Player, any) -> () } = {}

local function build(player: Player): Types.ClientState?
	local profile = DataService.getProfile(player)
	if not profile then
		return nil
	end
	local businesses = {}
	local totals = { businessCash = 0, revenue = 0, expenses = 0, profit = 0 }
	for id, b in profile.businesses do
		local any = b :: any
		businesses[id] = {
			cash = b.cash,
			revenue = b.revenue,
			expenses = b.expenses,
			-- Lucro sobre o vendido: custo de tabela do que vendeu e o que
			-- gastou comprando mercadoria (Finanças mostra os dois números).
			cogs = math.floor(any.cogs or 0),
			bought = any.bought or 0,
		}
		totals.businessCash += b.cash
		totals.revenue += b.revenue
		totals.expenses += b.expenses
	end
	totals.profit = totals.revenue - totals.expenses
	-- Últimas movimentações do patrimônio pessoal (mais recentes primeiro).
	local recent = {}
	local log = profile.ledger.log
	for i = #log, math.max(1, #log - 7), -1 do
		local e = log[i]
		local sign = if e.to == "personal" then 1 elseif e.from == "personal" then -1 else 0
		if sign ~= 0 then
			table.insert(recent, { amount = e.amount * sign, reason = e.reason, at = e.at })
		end
	end
	local state: Types.ClientState = {
		environment = DataService.environment,
		locale = profile.settings.locale or GameConfig.DEFAULT_LOCALE,
		favorites = profile.settings.favs or {},
		swatches = profile.settings.sw or {},
		graphics = profile.settings.gfx,
		ui = profile.settings.ui,
		personalCash = profile.personal.cash,
		diamonds = profile.personal.diamonds,
		devTools = Environment.devToolsAllowedFor(
			DataService.environment,
			RunService:IsStudio(),
			player.UserId,
			Admins
		),
		sandbox = DataService.inSandbox(player),
		businesses = businesses,
		tutorialStep = profile.tutorial.step,
		totals = totals,
		recent = recent,
		finance = FinanceLogic.series(profile.finance, os.time()),
	}
	for _, provider in providers do
		provider(player, state)
	end
	return state
end

function StateService.addProvider(provider: (Player, any) -> ())
	table.insert(providers, provider)
end

-- Ranking da lista de jogadores (leaderstats): patrimônio pessoal em $.
local function updateLeaderstats(player: Player, state: Types.ClientState)
	pcall(function()
		local stats = player:FindFirstChild("leaderstats")
		if not stats then
			stats = Instance.new("Folder")
			stats.Name = "leaderstats"
			local cash = Instance.new("IntValue")
			cash.Name = "$"
			cash.Parent = stats
			stats.Parent = player
		end
		local cash = (stats :: Instance):FindFirstChild("$") :: IntValue?
		if cash then
			cash.Value = math.floor(state.personalCash)
		end
	end)
end

local function push(player: Player)
	local state = build(player)
	if state then
		NetService.get("StateSync"):FireClient(player, state)
		updateLeaderstats(player, state)
	end
end

function StateService.init()
	Players.PlayerRemoving:Connect(function(player)
		dirty[player] = nil
	end)
end

function StateService.start()
	DataService.onProfileLoaded(function(player)
		push(player)
	end)
	SecurityService.listen("RequestState", {
		capacity = 3,
		perSecond = 0.5,
		validate = function(...)
			return select("#", ...) == 0
		end,
	}, function(player)
		push(player)
	end)
	-- Gráficos e volumes: só guarda a escolha; nada do jogo a consulta.
	SecurityService.listen("SetGraphics", {
		capacity = 4,
		perSecond = 0.5,
		validate = function(choice: any, ...)
			return select("#", ...) == 0 and GraphicsLogic.isValid(choice)
		end,
	}, function(player: Player, choice: any)
		local profile = DataService.getProfile(player)
		if profile then
			profile.settings.gfx = GraphicsLogic.clean(choice)
		end
	end)
	-- Minimapa e menu recolhido: chave opcional do perfil, só para a tela.
	SecurityService.listen("SetUi", {
		capacity = 4,
		perSecond = 1,
		validate = function(map: any, fold: any, ...)
			return select("#", ...) == 0
				and (map == 0 or map == 1 or map == 2)
				and type(fold) == "boolean"
		end,
	}, function(player: Player, map: number, fold: boolean)
		local profile = DataService.getProfile(player)
		if profile then
			profile.settings.ui = { map = map, fold = fold }
			StateService.markDirty(player)
		end
	end)
	-- Idioma escolhido pelo jogador (placas, avisos e painéis).
	SecurityService.listen("SetLocale", {
		capacity = 2,
		perSecond = 0.5,
		validate = function(locale: any, ...)
			return select("#", ...) == 0 and (locale == "pt-br" or locale == "en")
		end,
	}, function(player: Player, locale: string)
		local profile = DataService.getProfile(player)
		if profile then
			profile.settings.locale = locale
			push(player)
		end
	end)
	task.spawn(function()
		while true do
			task.wait(GameConfig.STATE_SYNC_INTERVAL)
			for player in dirty do
				dirty[player] = nil
				push(player)
			end
		end
	end)
end

function StateService.markDirty(player: Player)
	dirty[player] = true
end

return StateService
