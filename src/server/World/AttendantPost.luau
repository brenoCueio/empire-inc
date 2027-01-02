--!strict
--[[
	AttendantPost: onde o atendente da açaiteria fica (diretriz de 2027-01-02).

	O atendente i cuida do balcão i, na ordem dos itens. Lugar: dentro do
	quiosque (Store.STATION_POSTS) ou atrás do balcão; se não dá para chegar
	ali (balcão encostado na parede), ao lado; em último caso, na frente. A
	escolha é refeita quando o terreno muda e, por garantia, a cada REFRESH.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local LayoutView = require(ReplicatedStorage.Shared.Logic.LayoutView)
local ShopLogic = require(ReplicatedStorage.Shared.Logic.ShopLogic)
local AccessService = require(script.Parent.Parent.Services.AccessService)
local BuildService = require(script.Parent.Parent.Services.BuildService)
local DataService = require(script.Parent.Parent.Services.DataService)
local EstateService = require(script.Parent.Parent.Services.EstateService)

local AttendantPost = {}

-- Distância (studs) do lugar em que o atendente já conta como presente.
local REACH = 8
-- O mapa de acesso se atualiza um pouco depois do terreno.
local REFRESH = 15

type Post = { pid: string, at: Vector3, front: Vector3 }
type Entry = { at: number, revision: number, posts: { Post } }
-- Por perfil: o Modo de teste troca o terreno do mesmo jogador.
local cache: { [any]: Entry } = setmetatable({}, { __mode = "k" }) :: any

local function choose(player: Player, entry: any): (Vector3?, Vector3?)
	local territory = EstateService.territoryOf(player)
	local item = Catalog.get(entry.i)
	local cf = territory and item and BuildService.itemCFrame(territory, entry)
	if not cf or not item then
		return nil, nil
	end
	local W, D = item.w * Estate.CELL / 2 + 1.5, item.d * Estate.CELL / 2 + 1.5
	local function point(x: number, z: number): Vector3
		return (cf * CFrame.new(x, 0, z)).Position
	end
	local front = point(0, D)
	local function reachable(p: Vector3): boolean
		return (AccessService.route(player, front, p, "staff")) ~= nil
	end
	local inside = (Store.STATION_POSTS :: any)[entry.i]
	if inside then
		-- A entrada do quiosque é pela lateral +x (direita de quem olha a frente).
		return if reachable(point(W, 0)) then point(inside[1], inside[2]) else front, front
	end
	for _, p in { point(0, -D), point(W, 0), point(-W, 0) } do
		if reachable(p) then
			return p, front
		end
	end
	return front, front
end

local function posts(player: Player, layout: { [string]: any }): { Post }
	local profile = DataService.getProfile(player)
	local owned = profile and profile.estate and profile.estate.layout
	if not profile or not owned then
		return {}
	end
	local revision = LayoutView.revision(owned)
	local known = cache[profile]
	if known and known.revision == revision and os.clock() - known.at < REFRESH then
		return known.posts
	end
	local out: { Post } = {}
	for _, pid in ShopLogic.sortedPids(layout) do
		local entry = layout[pid]
		if type(entry) == "table" and (Store.ACAI_STATIONS :: any)[entry.i] then
			if #out >= Store.STAFF.cupmaker.max then
				break
			end
			local at, front = choose(player, entry)
			if at and front then
				table.insert(out, { pid = pid, at = at, front = front })
			end
		end
	end
	cache[profile] = { at = os.clock(), revision = revision, posts = out }
	return out
end

-- Lugar do atendente i (nil = não há balcão para ele).
function AttendantPost.of(player: Player, layout: { [string]: any }, i: number): Vector3?
	local post = posts(player, layout)[i]
	return post and post.at
end

-- Atendente que cuida do balcão `pid` e para onde ele olha.
function AttendantPost.at(
	player: Player,
	layout: { [string]: any },
	pid: string
): (number?, Vector3?)
	for i, post in posts(player, layout) do
		if post.pid == pid then
			return i, post.front
		end
	end
	return nil, nil
end

-- Balcões com atendente no lugar. `where(i)` = posição do boneco; sem boneco
-- (o Roblox não criou), o atendente pago conta como presente.
function AttendantPost.attended(
	player: Player,
	layout: { [string]: any },
	count: number,
	where: (number) -> Vector3?
): { [string]: boolean }?
	if count <= 0 then
		return nil
	end
	local out = {}
	for i, post in posts(player, layout) do
		if i > count then
			break
		end
		local p = where(i)
		if not p or (p - post.at).Magnitude <= REACH then
			out[post.pid] = true
		end
	end
	return out
end

return AttendantPost
