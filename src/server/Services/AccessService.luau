--!strict
--[[
	AccessService: mantém em dia quais objetos de cada empreendimento estão sem
	acesso (Logic/Access) e avisa o dono (remote AccessSync).

	Compara o terreno com o da última conta uma vez por segundo e refaz só os
	andares que mudaram, dividindo o trabalho em fatias de poucos ms. Não
	depende de quem mudou o terreno: construir, desfazer, mover, comprar andar
	e trocar de perfil de teste passam todos por aqui.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Access = require(ReplicatedStorage.Shared.Logic.Access)
local AccessRoute = require(ReplicatedStorage.Shared.Logic.AccessRoute)
local BuildLogic = require(ReplicatedStorage.Shared.Logic.BuildLogic)
local LayoutView = require(ReplicatedStorage.Shared.Logic.LayoutView)
local DataService = require(script.Parent.DataService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)

local AccessService = {}

local INTERVAL = 1 -- segundos entre conferências
local SLICE = 0.003 -- segundos de cálculo por quadro
local SEND_MAX = 80 -- problemas enviados por vez (o painel mostra o total)

local DEPS = { catalog = Catalog, build = BuildLogic, size = Estate.gridCells() }

-- Sem mudança no terreno, a conferência completa é só por garantia.
local IDLE = 15
type Entry = {
	state: Access.State,
	off: { [string]: boolean },
	revision: number?, -- LayoutView.revision já conferida
	at: number?,
}
-- Por perfil, não por jogador: o perfil de teste tem outro terreno.
local entries: { [any]: Entry } = setmetatable({}, { __mode = "k" }) :: any
local lastSent: { [Player]: any } = {}

local function send(player: Player, state: Access.State)
	local list = {}
	for i = 1, math.min(#state.issues, SEND_MAX) do
		table.insert(list, state.issues[i])
	end
	NetService.get("AccessSync"):FireClient(player, list, #state.issues)
end

-- Confere o terreno de um jogador agora. `sliced` divide em vários quadros.
function AccessService.refresh(player: Player, sliced: boolean?)
	local profile = DataService.getProfile(player)
	local layout = profile and profile.estate and profile.estate.layout
	if not profile or not layout then
		return
	end
	local entry = entries[profile]
	if not entry then
		entry = { state = Access.new(), off = {} }
		entries[profile] = entry
	end
	local revision = LayoutView.revision(layout)
	if
		sliced
		and entry.revision == revision
		and os.clock() - (entry.at or 0) < IDLE
		and lastSent[player] == profile
	then
		return
	end
	local since = os.clock()
	local changed = Access.update(entry.state, layout, DEPS, function()
		if sliced and os.clock() - since > SLICE then
			task.wait()
			since = os.clock()
		end
	end)
	-- Mudou enquanto calculava: o número guardado é o de antes, e a próxima
	-- volta confere de novo.
	entry.revision, entry.at = revision, os.clock()
	if changed then
		entry.off = Access.inoperative(entry.state)
	end
	if changed or lastSent[player] ~= profile then
		if DataService.getProfile(player) == profile then
			lastSent[player] = profile
			send(player, entry.state)
		end
	end
end

-- Objetos que não podem ser usados agora: { [pid] = true }.
local NONE: { [string]: boolean } = table.freeze({}) :: any
function AccessService.inoperative(profile: any): { [string]: boolean }
	local entry = entries[profile]
	return if entry then entry.off else NONE
end

function AccessService.issues(profile: any): { Access.Issue }
	local entry = entries[profile]
	return if entry then entry.state.issues else {}
end

-- Plano B do PathfindingService: caminho a pé pela planta, em pontos do mundo
-- na altura do piso. who: "customer" ou "staff" (passa pela porta de doca).
-- Sem caminho devolve nil e o motivo (ver AccessRoute.find).
export type Waypoint = { position: Vector3, f: number, stairs: boolean? }
function AccessService.route(
	player: Player,
	from: Vector3,
	to: Vector3,
	who: string
): ({ Waypoint }?, string?)
	local profile = DataService.getProfile(player)
	local territory = EstateService.territoryOf(player)
	if not profile or not territory then
		return nil, "unloaded"
	end
	if not entries[profile] then
		AccessService.refresh(player)
	end
	local entry = entries[profile]
	if not entry then
		return nil, "unloaded"
	end
	local surface = City.GROUND_Y + 1
	local function cellOf(p: Vector3): AccessRoute.Cell
		local x, z = City.worldToLocal(territory, p.X, p.Z)
		return {
			x = math.floor(x / Estate.CELL),
			z = math.floor(z / Estate.CELL),
			f = math.max(
				-Estate.BASEMENT_FLOORS,
				math.floor((p.Y - surface + 0.5) / Estate.FLOOR_HEIGHT)
			),
		}
	end
	local points, why =
		AccessRoute.find(entry.state, profile.estate.layout, DEPS, cellOf(from), cellOf(to), who)
	if not points then
		return nil, why
	end
	local out: { Waypoint } = {}
	for _, p in points do
		local x, z = City.localToWorld(territory, p.x * Estate.CELL, p.z * Estate.CELL)
		table.insert(out, {
			position = Vector3.new(x, surface + p.level * Estate.FLOOR_HEIGHT, z),
			f = p.f,
			stairs = p.stairs,
		})
	end
	return out, nil
end

function AccessService.start()
	Players.PlayerRemoving:Connect(function(player)
		lastSent[player] = nil
	end)
	while true do
		task.wait(INTERVAL)
		-- Um jogador depois do outro: nunca dois cálculos no mesmo quadro.
		for _, player in Players:GetPlayers() do
			local ok, err = pcall(AccessService.refresh, player, true)
			if not ok then
				warn(`[AccessService] {player.UserId}: {err}`)
			end
		end
	end
end

return AccessService
