--!strict
--[[
	MapController: minimapa, mapa completo e destino.

	- Minimapa no canto inferior esquerdo: cidade inteira em escala, com
	  você (seta dourada), seu território e o destino marcado.
	- Mapa completo (botão "Mapa" ou tecla M): ruas com nomes, terrenos com
	  número e dono, prédios da cidade, montanhas e morros.
	- Tocar num terreno ou prédio marca o destino: aparece um feixe dourado
	  do personagem até lá, um alfinete no mundo e a distância em metros.
	O desenho vem do mesmo City.luau que o servidor usa para construir a
	cidade, então o mapa nunca fica desatualizado. Os donos vêm da pasta
	ReplicatedStorage.CityStatus (funciona com StreamingEnabled).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local City = require(ReplicatedStorage.Shared.Config.City)
local RoadRoute = require(ReplicatedStorage.Shared.Logic.RoadRoute)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Modal = require(script.Parent.Parent.Modal)
local Mode = require(script.Parent.Parent.Mode)
local HelpButton = require(script.Parent.Parent.UI.HelpButton)
local Theme = require(script.Parent.Parent.UI.Theme)
local HudController = require(script.Parent.HudController)

local MapController = {}

local player = Players.LocalPlayer

local METERS_PER_STUD = 0.28 -- convenção do Roblox (1 stud ≈ 28 cm)
local ARRIVE_DISTANCE = 30
local COLORS = {
	ground = Color3.fromRGB(96, 148, 84),
	road = Color3.fromRGB(58, 62, 72),
	plaza = Color3.fromRGB(214, 206, 186),
	free = Color3.fromRGB(150, 205, 120),
	taken = Color3.fromRGB(96, 140, 220),
	mine = Color3.fromRGB(255, 196, 61),
	landmark = Color3.fromRGB(240, 240, 245),
	mountain = Color3.fromRGB(128, 112, 96),
	hill = Color3.fromRGB(110, 165, 90),
	destination = Color3.fromRGB(240, 98, 98),
}

-- `guided`: rota pelas ruas até o fim, retirada por quem a criou (o guia da
-- retirada); não some sozinha ao chegar perto.
type Target = { name: string, x: number, z: number, guided: boolean? }
type MapView = {
	frame: Frame,
	scale: number,
	territoryFrames: { [string]: Frame },
	territoryLabels: { [string]: TextLabel },
	landmarkLabels: { [string]: TextLabel },
	neighborhoodLabels: { [string]: TextLabel },
	me: Frame,
	dest: Frame,
	route: Folder,
	marks: { [string]: TextLabel },
}

local gui: ScreenGui
local mini: MapView
local full: MapView
local fullPanel: Frame
local fullTitle: TextLabel
local fullHint: TextLabel
local clearButton: TextButton
local closeButton: TextButton
local destLabel: TextLabel
local miniHolder: Frame
-- Lista de destinos ao lado do mapa: no celular os prédios do desenho são
-- pequenos demais para o dedo.
type Row = { tag: string, button: TextButton, name: TextLabel, far: TextLabel }
local rows: { Row } = {}
local LIST_W = 276
local status: Instance? = nil

local destination: Target? = nil
-- Rota pelas ruas: recalculada quando o jogador sai do caminho.
local network: RoadRoute.Network? = nil
local route: { RoadRoute.Point }? = nil
local routeAt = 0
local ROUTE_AHEAD = 90 -- studs à frente para onde a seta aponta
local ROUTE_OFF = 90 -- desvio que pede caminho novo
local ROUTE_MIN = 250 -- perto assim a linha reta basta
local destPart: Part
local destTo: Attachment
local remaining: number? = nil -- studs que faltam, pela rua
local destBeam: Beam
local beamFrom: Attachment
local pin: BillboardGui
local pinLabel: TextLabel

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function myTerritory(): string?
	local state = ClientState.get()
	return state and state.estate and state.estate.territoryId
end

-- ------------------------------------------------------------------ desenho

-- Converte coordenada do mundo para posição no quadro do mapa (escala 0..1).
local function toMap(x: number, z: number): UDim2
	local half = City.MAP_SIZE / 2
	return UDim2.fromScale((x + half) / City.MAP_SIZE, (z + half) / City.MAP_SIZE)
end

local function box(
	parent: Instance,
	name: string,
	x: number,
	z: number,
	w: number,
	d: number,
	color: Color3,
	round: boolean?
): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = toMap(x, z)
	f.Size = UDim2.fromScale(w / City.MAP_SIZE, d / City.MAP_SIZE)
	f.BackgroundColor3 = color
	f.BorderSizePixel = 0
	if round then
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0.5, 0)
		c.Parent = f
	end
	f.Parent = parent
	return f
end

local function segment(
	parent: Instance,
	a: { number },
	b: { number },
	width: number,
	color: Color3?
)
	local dx, dz = b[1] - a[1], b[2] - a[2]
	local length = math.sqrt(dx * dx + dz * dz)
	if length < 0.01 then
		return
	end
	local f = Instance.new("Frame")
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Position = toMap((a[1] + b[1]) / 2, (a[2] + b[2]) / 2)
	-- Largura em escala do quadro (quadro é quadrado, então X e Y batem).
	f.Size = UDim2.fromScale((length + width * 0.6) / City.MAP_SIZE, width / City.MAP_SIZE)
	f.Rotation = math.deg(math.atan2(dz, dx))
	f.BackgroundColor3 = color or COLORS.road
	f.BorderSizePixel = 0
	-- Rota por cima da praça e das ruas, abaixo dos nomes.
	f.ZIndex = if color then 2 else 1
	f.Parent = parent
end

local function drawCity(frame: Frame, detailed: boolean): MapView
	frame.BackgroundColor3 = COLORS.ground
	frame.ClipsDescendants = true
	local terrain = Instance.new("Folder")
	terrain.Name = "Relief"
	terrain.Parent = frame
	for _, m in City.MOUNTAINS do
		box(terrain, "Mountain", m.x, m.z, m.size, m.size, COLORS.mountain, true)
	end
	for _, h in City.HILLS do
		box(terrain, "Hill", h.x, h.z, h.size, h.size, COLORS.hill, true)
	end

	local roads = Instance.new("Folder")
	roads.Name = "Roads"
	roads.Parent = frame
	local step = if detailed then 2 else 4
	local width = City.ROAD_WIDTH * (if detailed then 1.6 else 2.6)
	for _, road in City.ROADS do
		local path = City.roadPath(road)
		local i = 1
		while i < #path do
			local j = math.min(i + step, #path)
			segment(roads, path[i], path[j], width)
			i = j
		end
		if detailed then
			-- Nome da rua no meio do trecho.
			-- Escolhe o ponto do trecho mais longe dos prédios públicos, para o
			-- nome da rua não cair em cima do nome deles.
			local mid = path[math.max(1, math.floor(#path / 2))]
			local bestGap = -1
			-- Nomes são largos: distância na horizontal vale metade (QA bloco 7:
			-- "Escola" encostava em "Rua das Montanhas").
			for _, frac in { 0.5, 0.4, 0.6, 0.3, 0.7, 0.2, 0.8, 0.15, 0.85 } do
				local pt = path[math.clamp(math.floor(#path * frac), 1, #path)]
				local gap = math.huge
				for _, l in City.LANDMARKS do
					local dx = math.max(0, math.abs(pt[1] - l.x) - l.w / 2) * 0.5
					local dz = math.max(0, math.abs(pt[2] - l.z) - l.d / 2)
					gap = math.min(gap, math.max(dx, dz))
				end
				if gap > bestGap + 20 then
					mid, bestGap = pt, gap
				end
			end
			local label = Instance.new("TextLabel")
			label.Name = "RoadName"
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Position = toMap(mid[1], mid[2])
			label.Size = UDim2.fromOffset(160, 16)
			label.BackgroundTransparency = 1
			label.Font = Theme.fonts.bold
			label.TextSize = 12
			label.TextColor3 = Color3.new(1, 1, 1)
			label.TextStrokeTransparency = 0.4
			label.Text = road.name
			label.ZIndex = 3
			label.Parent = roads
		end
	end

	local routeFolder = Instance.new("Folder")
	routeFolder.Name = "Route"
	routeFolder.Parent = frame
	box(frame, "Plaza", 0, 0, City.PLAZA_SIZE, City.PLAZA_SIZE, COLORS.plaza, true)

	local view: MapView = {
		frame = frame,
		scale = 0,
		territoryFrames = {},
		territoryLabels = {},
		landmarkLabels = {},
		neighborhoodLabels = {},
		me = nil :: any,
		dest = nil :: any,
		route = routeFolder,
		marks = {},
	}

	-- Nomes dos bairros (só no mapa grande), discretos, por baixo do resto.
	if detailed then
		for _, n in City.NEIGHBORHOODS do
			-- Procura perto do centro do bairro um lugar sem terreno nem prédio
			-- público por baixo, para o nome não ser cortado por eles.
			local W, H = 900, 150
			local function clear(x: number, z: number): boolean
				local half = City.TERRITORY / 2 + 20
				for _, terr in City.territories() do
					if
						math.abs(x - terr.x) < W / 2 + half
						and math.abs(z - terr.z) < H / 2 + half
					then
						return false
					end
				end
				for _, l in City.LANDMARKS do
					if
						math.abs(x - l.x) < W / 2 + l.w / 2
						and math.abs(z - l.z) < H / 2 + l.d / 2
					then
						return false
					end
				end
				return math.abs(x) + W / 2 < City.MAP_SIZE / 2
					and math.abs(z) + H / 2 < City.MAP_SIZE / 2
			end
			local nx, nz = n.x, n.z
			if not clear(nx, nz) then
				local best = math.huge
				for dz = -600, 600, 50 do
					for dx = -600, 600, 50 do
						local d = dx * dx + dz * dz
						if d < best and clear(n.x + dx, n.z + dz) then
							best, nx, nz = d, n.x + dx, n.z + dz
						end
					end
				end
			end
			local f = box(frame, `N_{n.id}`, nx, nz, W, H, COLORS.landmark)
			f.BackgroundTransparency = 1
			f.ZIndex = 1
			local label = Instance.new("TextLabel")
			label.Name = "Label"
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Font = Theme.fonts.bold
			label.TextScaled = true
			label.TextColor3 = Color3.new(1, 1, 1)
			label.TextTransparency = 0.25
			label.TextStrokeTransparency = 0.6
			label.ZIndex = 1
			label.Text = n.name
			label.Parent = f
			view.neighborhoodLabels[n.id] = label
		end
	end

	for _, l in City.LANDMARKS do
		local f = box(frame, `L_{l.id}`, l.x, l.z, l.w, l.d, COLORS.landmark)
		f.ZIndex = 3 -- acima dos terrenos (2), para o nome não ficar por baixo
		f:SetAttribute("Target", `landmark:{l.id}`)
		if detailed then
			local label = Instance.new("TextLabel")
			label.Name = "Label"
			-- Perto da borda do mapa o nome encosta no lado de dentro, quebra em
			-- duas linhas e não é cortado.
			-- Tarja do tamanho do texto, centrada no próprio prédio (antes era
			-- larga e fixa, embaixo dele, e cobria terrenos e ruas vizinhos).
			local u = (l.x + City.MAP_SIZE / 2) / City.MAP_SIZE
			local ax = if u < 0.2 then 0 elseif u > 0.8 then 1 else 0.5
			label.AnchorPoint = Vector2.new(ax, 0.5)
			label.Position = UDim2.fromScale(ax, 0.5)
			label.Size = UDim2.new()
			label.TextWrapped = false
			local pad = Instance.new("UIPadding")
			pad.PaddingLeft = UDim.new(0, 3)
			pad.PaddingRight = UDim.new(0, 3)
			pad.Parent = label
			label.TextXAlignment = if ax == 0
				then Enum.TextXAlignment.Left
				elseif ax == 1 then Enum.TextXAlignment.Right
				else Enum.TextXAlignment.Center
			label.TextYAlignment = Enum.TextYAlignment.Top
			label.BackgroundTransparency = 1
			label.Font = Theme.fonts.bold
			label.TextSize = 10
			label.TextColor3 = Color3.new(1, 1, 1)
			label.TextStrokeTransparency = 0.3
			-- Fundo escuro e acima dos terrenos: o nome não some atrás deles.
			label.BackgroundColor3 = Color3.fromRGB(20, 24, 34)
			label.BackgroundTransparency = 0.35
			label.AutomaticSize = Enum.AutomaticSize.XY
			label.ZIndex = 7
			label.Parent = f
			view.landmarkLabels[l.id] = label
		end
	end

	for _, terr in City.territories() do
		local f =
			box(frame, `T_{terr.id}`, terr.x, terr.z, City.TERRITORY, City.TERRITORY, COLORS.free)
		f.ZIndex = 2
		f.BackgroundTransparency = 0.15
		f:SetAttribute("Target", `territory:{terr.id}`)
		local label = Instance.new("TextLabel")
		label.Name = "Label"
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Font = Theme.fonts.title
		label.TextScaled = true
		label.TextColor3 = Theme.colors.background
		label.ZIndex = 3
		label.Text = tostring(terr.number)
		label.Parent = f
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0.08, 0)
		pad.PaddingRight = UDim.new(0.08, 0)
		pad.PaddingTop = UDim.new(0.08, 0)
		pad.PaddingBottom = UDim.new(0.08, 0)
		pad.Parent = label
		view.territoryFrames[terr.id] = f
		view.territoryLabels[terr.id] = label
	end

	local dest = Instance.new("Frame")
	dest.Name = "Destination"
	dest.AnchorPoint = Vector2.new(0.5, 0.5)
	dest.Size = UDim2.fromOffset(12, 12)
	dest.BackgroundColor3 = COLORS.destination
	dest.Visible = false
	dest.ZIndex = 6
	Theme.corner(dest, 6)
	dest.Parent = frame
	view.dest = dest

	local me = Instance.new("TextLabel")
	me.Name = "Me"
	me.AnchorPoint = Vector2.new(0.5, 0.5)
	me.Size = UDim2.fromOffset(18, 18)
	me.BackgroundTransparency = 1
	me.Font = Theme.fonts.title
	me.TextSize = 18
	me.TextColor3 = Theme.colors.gold
	me.TextStrokeTransparency = 0
	me.Text = "▲"
	me.ZIndex = 7
	me.Parent = frame
	view.me = me :: any
	return view
end

-- ------------------------------------------------------------------ destino

local function targetFor(tag: string): Target?
	local kind, id = string.match(tag, "^(%a+):(.+)$")
	if kind == "territory" and id then
		local terr = City.territoryById(id)
		if terr then
			local ex, ez = City.entrance(terr)
			return { name = t("territory.title", { number = terr.number }), x = ex, z = ez }
		end
	elseif kind == "landmark" and id then
		for _, l in City.LANDMARKS do
			if l.id == id then
				return {
					name = `{t(`place.{l.kind}`)} · {City.landmarkAddress(l)}`,
					x = l.x + l.faceX * (l.w / 2 + 12),
					z = l.z + l.faceZ * (l.d / 2 + 12),
				}
			end
		end
	end
	return nil
end

-- Traçado pelas ruas de um ponto ao outro (também usado pelo caminhão).
function MapController.path(from: RoadRoute.Point, to: RoadRoute.Point): { RoadRoute.Point }
	local net = network
	if not net then
		local paths = {}
		for _, road in City.ROADS do
			table.insert(paths, City.roadPath(road))
		end
		net = RoadRoute.network(paths, City.PLAZA_SIZE / 2)
		network = net
	end
	return RoadRoute.find(net :: RoadRoute.Network, from, to)
end

local function drawRoute(points: { RoadRoute.Point }?)
	route = points
	for _, view in { mini, full } do
		view.route:ClearAllChildren()
		if points then
			local width = City.ROAD_WIDTH * (if view == mini then 2.2 else 1.1)
			for i = 1, #points - 1 do
				segment(view.route, points[i], points[i + 1], width, Theme.colors.gold)
			end
		end
	end
end

-- Mantém a rota em dia. Devolve quanto falta e para onde a seta aponta.
local function followRoute(target: Target, x: number, z: number): (number, number, number)
	local straight = Vector2.new(target.x - x, target.z - z).Magnitude
	if straight < ROUTE_MIN then
		if route then
			drawRoute(nil)
		end
		return straight, target.x, target.z
	end
	local now = os.clock()
	local points = route
	if points then
		local left, off, ahead = RoadRoute.progress(points, { x, z }, ROUTE_AHEAD)
		if off < ROUTE_OFF or now - routeAt < 3 then
			return left, ahead[1], ahead[2]
		end
	end
	routeAt = now
	local fresh = MapController.path({ x, z }, { target.x, target.z })
	drawRoute(fresh)
	local left, _, ahead = RoadRoute.progress(fresh, { x, z }, ROUTE_AHEAD)
	return left, ahead[1], ahead[2]
end

local function setDestination(target: Target?)
	destination = target
	remaining = nil
	drawRoute(nil)
	if target then
		destPart.Position = Vector3.new(target.x, City.GROUND_Y + 3, target.z)
		pinLabel.Text = target.name
	end
	destBeam.Enabled = target ~= nil
	pin.Enabled = target ~= nil
	mini.dest.Visible = target ~= nil
	full.dest.Visible = target ~= nil
	destLabel.Visible = target ~= nil
	clearButton.Visible = target ~= nil
	if target then
		mini.dest.Position = toMap(target.x, target.z)
		full.dest.Position = toMap(target.x, target.z)
	end
end

function MapController.setDestination(name: string, position: Vector3, guided: boolean?)
	setDestination({ name = name, x = position.X, z = position.Z, guided = guided })
end

-- Tira só a rota do guia; destino escolhido pelo jogador continua.
function MapController.clearGuided()
	if destination and destination.guided then
		setDestination(nil)
	end
end

-- Metros que faltam até o destino marcado (pela rua, quando há rota).
function MapController.meters(): number?
	return if destination and remaining then math.floor(remaining * METERS_PER_STUD) else nil
end

-- Marca móvel nos dois mapas (caminhão de entrega). Sem posição = some.
function MapController.setMark(id: string, icon: string, x: number?, z: number?)
	if not mini then
		return
	end
	for _, view in { mini, full } do
		local mark = view.marks[id]
		if not x or not z then
			if mark then
				mark:Destroy()
				view.marks[id] = nil
			end
			continue
		end
		if not mark then
			mark = Instance.new("TextLabel")
			mark.Name = `Mark_{id}`
			mark.AnchorPoint = Vector2.new(0.5, 0.5)
			mark.Size = UDim2.fromOffset(20, 20)
			mark.BackgroundColor3 = Theme.colors.background
			mark.TextSize = 14
			mark.ZIndex = 6
			mark.Text = icon
			Theme.corner(mark, 10)
			mark.Parent = view.frame
			view.marks[id] = mark
		end
		mark.Position = toMap(x, z)
	end
end

-- ------------------------------------------------------------------ interface

local function buildGui(parent: Instance)
	gui = Instance.new("ScreenGui")
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Name = "EmpireMap"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 3
	gui.Parent = parent

	-- Minimapa
	local miniFrame = Instance.new("Frame")
	miniFrame.Name = "Minimap"
	-- Canto de baixo à direita (a esquerda tem o menu, o topo direito a lista do Roblox).
	miniFrame.AnchorPoint = Vector2.new(1, 1)
	miniFrame.Position = UDim2.new(1, -12, 1, -12)
	-- No celular/tablet o canto de baixo é do botão de pular: vai para cima.
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		miniFrame.AnchorPoint = Vector2.new(1, 0)
		miniFrame.Position = UDim2.new(1, -12, 0, 12)
		miniFrame.Size = UDim2.fromOffset(130, 130)
	end
	miniFrame.Size = UDim2.fromOffset(170, 170)
	Theme.corner(miniFrame, 12)
	Theme.stroke(miniFrame)
	miniFrame.Parent = gui
	miniHolder = miniFrame
	mini = drawCity(miniFrame, false)
	local miniButton = Instance.new("TextButton")
	miniButton.Name = "Open"
	miniButton.Size = UDim2.fromScale(1, 1)
	miniButton.BackgroundTransparency = 1
	miniButton.Text = ""
	miniButton.ZIndex = 10
	miniButton.Parent = miniFrame

	destLabel = Instance.new("TextLabel")
	destLabel.Name = "Distance"
	destLabel.AnchorPoint = Vector2.new(1, 1)
	destLabel.Position = UDim2.new(1, -12, 1, -190)
	if UserInputService.TouchEnabled and not UserInputService.MouseEnabled then
		destLabel.AnchorPoint = Vector2.new(1, 0)
		destLabel.Position = UDim2.new(1, -12, 0, 150)
		destLabel.Size = UDim2.fromOffset(130, 24)
	end
	destLabel.Size = UDim2.fromOffset(170, 26)
	destLabel.BackgroundColor3 = Theme.colors.background
	destLabel.BackgroundTransparency = 0.1
	destLabel.Font = Theme.fonts.bold
	destLabel.TextScaled = true
	destLabel.TextColor3 = Theme.colors.text
	destLabel.Visible = false
	Theme.corner(destLabel, 8)
	Theme.padding(destLabel, 4)
	destLabel.Parent = gui

	-- Mapa completo
	fullPanel = Instance.new("Frame")
	fullPanel.Name = "FullMap"
	fullPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	fullPanel.Position = UDim2.fromScale(0.5, 0.5)
	fullPanel.Size = UDim2.fromScale(0.94, 0.94)
	fullPanel.BackgroundColor3 = Theme.colors.background
	fullPanel.Visible = false
	-- Mapa aberto: o HUD e a lista de jogadores saem da frente.
	fullPanel:GetPropertyChangedSignal("Visible"):Connect(function()
		HudController.setFocus(fullPanel.Visible)
	end)
	Theme.corner(fullPanel, 16)
	Theme.stroke(fullPanel)
	Theme.padding(fullPanel, 10)
	fullPanel.Parent = gui

	fullTitle = Theme.label(fullPanel, "Title", 20, Theme.fonts.title, Theme.colors.gold)
	fullTitle.Size = UDim2.new(1, -120, 0, 24)
	fullHint = Theme.label(fullPanel, "Hint", 13, Theme.fonts.body, Theme.colors.textMuted)
	fullHint.Position = UDim2.fromOffset(0, 26)
	fullHint.Size = UDim2.new(1, -120, 0, 18)

	closeButton = Theme.button(fullPanel, "Close", Theme.colors.panelLight)
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.fromScale(1, 0)
	closeButton.Size = UDim2.fromOffset(110, Theme.TOUCH_MIN)
	Theme.onPress(closeButton, function()
		fullPanel.Visible = false
	end)

	local help = HelpButton.new(fullPanel, "map")
	help.AnchorPoint = Vector2.new(1, 0)
	help.Position = UDim2.new(1, -274, 0, 0)

	local area = Instance.new("Frame")
	area.Name = "Area"
	area.BackgroundTransparency = 1
	area.Position = UDim2.fromOffset(0, 50)
	area.Size = UDim2.new(1, 0, 1, -50)
	area.Parent = fullPanel
	local mapFrame = Instance.new("Frame")
	mapFrame.Name = "Map"
	mapFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	mapFrame.Position = UDim2.fromScale(0.5, 0.5)
	mapFrame.Size = UDim2.fromScale(1, 1)
	Theme.corner(mapFrame, 10)
	mapFrame.Parent = area
	local aspect = Instance.new("UIAspectRatioConstraint")
	aspect.AspectRatio = 1
	aspect.Parent = mapFrame
	full = drawCity(mapFrame, true)

	local list = Instance.new("ScrollingFrame")
	list.Name = "Places"
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 5
	list.ScrollBarImageColor3 = Theme.colors.gold
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.Size = UDim2.new(0, LIST_W, 1, 0)
	list.Parent = area
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 4)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	local rowH = if UserInputService.TouchEnabled then 44 else 34
	local function addRow(tag: string)
		local b =
			Theme.button(list, "Place_" .. string.gsub(tag, ":", "_"), Theme.colors.panelLight)
		b.Size = UDim2.new(1, -8, 0, rowH)
		b.LayoutOrder = #rows + 1
		local name = Theme.label(b, "Name", 13, Theme.fonts.bold)
		name.Position = UDim2.fromOffset(10, 0)
		name.Size = UDim2.new(1, -76, 1, 0)
		name.TextWrapped = false
		name.TextTruncate = Enum.TextTruncate.AtEnd
		local far = Theme.label(b, "Far", 12, Theme.fonts.body, Theme.colors.textMuted)
		far.AnchorPoint = Vector2.new(1, 0)
		far.Position = UDim2.new(1, -8, 0, 0)
		far.Size = UDim2.new(0, 56, 1, 0)
		far.TextXAlignment = Enum.TextXAlignment.Right
		b.Activated:Connect(function()
			setDestination(targetFor(tag))
			fullPanel.Visible = false
		end)
		table.insert(rows, { tag = tag, button = b, name = name, far = far })
	end
	for _, l in City.LANDMARKS do
		addRow("landmark:" .. l.id)
	end
	for _, terr in City.territories() do
		addRow("territory:" .. terr.id)
	end
	list.CanvasSize = UDim2.fromOffset(0, #rows * (rowH + 4))
	-- Tela em pé: o mapa usa a largura toda e a lista sai.
	local function fitList()
		local size = gui.AbsoluteSize
		local side = size.X >= size.Y + 120
		list.Visible = side
		local left = if side then LIST_W + 10 else 0
		mapFrame.Position = UDim2.new(0.5, left / 2, 0.5, 0)
		mapFrame.Size = UDim2.new(1, -left, 1, 0)
		-- O painel tem só a largura do mapa e da lista: sobra escura aos lados
		-- levava o "Fechar" para o canto da tela, onde o clique não chegava.
		local width = size.Y * 0.94 - 70 + left + 20
		fullPanel.Size = UDim2.new(0, math.max(math.min(size.X * 0.94, width), 320), 0.94, 0)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitList)
	fitList()

	-- Toques nos terrenos/prédios do mapa completo marcam destino.
	for _, f in mapFrame:GetChildren() do
		local tag = f:GetAttribute("Target")
		if f:IsA("Frame") and type(tag) == "string" then
			local hit = Instance.new("TextButton")
			hit.Name = "Hit"
			hit.Size = UDim2.fromScale(1, 1)
			hit.BackgroundTransparency = 1
			hit.Text = ""
			hit.ZIndex = 8
			hit.Parent = f
			hit.Activated:Connect(function()
				setDestination(targetFor(tag))
				fullPanel.Visible = false
			end)
		end
	end

	clearButton = Theme.button(fullPanel, "Clear", Theme.colors.negative)
	clearButton.AnchorPoint = Vector2.new(1, 0)
	clearButton.Position = UDim2.new(1, -118, 0, 0)
	clearButton.Size = UDim2.fromOffset(150, Theme.TOUCH_MIN)
	clearButton.Visible = false
	clearButton.Activated:Connect(function()
		setDestination(nil)
	end)

	miniButton.Activated:Connect(function()
		MapController.toggle()
	end)
end

local function buildWorldMarker()
	destPart = Instance.new("Part")
	destPart.Name = "EmpireDestination"
	destPart.Anchored = true
	destPart.CanCollide = false
	destPart.CanQuery = false
	destPart.CanTouch = false
	destPart.Transparency = 1
	destPart.Size = Vector3.one
	destPart.Parent = Workspace.CurrentCamera
	local to = Instance.new("Attachment")
	to.Parent = destPart
	destTo = to
	beamFrom = Instance.new("Attachment")
	destBeam = Instance.new("Beam")
	destBeam.Attachment0 = beamFrom
	destBeam.Attachment1 = to
	destBeam.Color = ColorSequence.new(Theme.colors.gold)
	destBeam.Width0 = 1.2
	destBeam.Width1 = 1.2
	destBeam.FaceCamera = true
	destBeam.LightEmission = 0.6
	destBeam.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	destBeam.TextureSpeed = 1.5
	destBeam.TextureLength = 3
	destBeam.Enabled = false
	destBeam.Parent = destPart

	pin = Instance.new("BillboardGui")
	pin.Size = UDim2.fromOffset(180, 54)
	pin.StudsOffset = Vector3.new(0, 10, 0)
	pin.AlwaysOnTop = true
	pin.Enabled = false
	pin.Parent = destPart
	pinLabel = Instance.new("TextLabel")
	pinLabel.Size = UDim2.new(1, 0, 0, 30)
	pinLabel.BackgroundColor3 = COLORS.destination
	pinLabel.Font = Theme.fonts.bold
	pinLabel.TextScaled = true
	pinLabel.TextColor3 = Color3.new(1, 1, 1)
	pinLabel.Parent = pin
	Theme.corner(pinLabel, 8)
	Theme.padding(pinLabel, 4)
	local arrow = Instance.new("TextLabel")
	arrow.Position = UDim2.fromOffset(0, 30)
	arrow.Size = UDim2.new(1, 0, 0, 24)
	arrow.BackgroundTransparency = 1
	arrow.Font = Theme.fonts.title
	arrow.TextScaled = true
	arrow.TextColor3 = COLORS.destination
	arrow.Text = "▼"
	arrow.Parent = pin
end

local function attachToCharacter(character: Model)
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if root then
		beamFrom.Parent = root
	end
end

-- Nomes, donos e distâncias da lista. O próprio terreno vem primeiro.
local function refreshRows()
	local mine = myTerritory()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	for n, row in rows do
		local kind, id = string.match(row.tag, "^(%a+):(.+)$")
		local target = targetFor(row.tag)
		local own = kind == "territory" and id == mine
		-- Só o nome: o endereço aparece depois de marcar.
		local text = if target then string.split(target.name, " · ")[1] else ""
		if own then
			text = t("map.mine")
		elseif kind == "territory" then
			local owner = status and status:GetAttribute(id :: string)
			local taken = type(owner) == "string" and owner ~= ""
			text ..= " · " .. (if taken then owner :: string else t("map.free"))
		end
		row.name.Text = text
		row.name.TextColor3 = if own then Theme.colors.gold else Theme.colors.text
		row.button.LayoutOrder = if own then 0 else n
		row.far.Text = ""
		if target and root then
			local dist = Vector2.new(target.x - root.Position.X, target.z - root.Position.Z)
			row.far.Text = `{math.floor(dist.Magnitude * METERS_PER_STUD)} m`
		end
	end
end

function MapController.toggle()
	fullPanel.Visible = not fullPanel.Visible
	if fullPanel.Visible then
		refreshRows()
	end
end

-- Donos e textos que mudam (idioma, territórios ocupados).
local function refreshLabels()
	local mine = myTerritory()
	for _, terr in City.territories() do
		local owner = status and status:GetAttribute(terr.id)
		local taken = type(owner) == "string" and owner ~= ""
		local color = if terr.id == mine
			then COLORS.mine
			elseif taken then COLORS.taken
			else COLORS.free
		for _, view in { mini, full } do
			view.territoryFrames[terr.id].BackgroundColor3 = color
		end
		local label = full.territoryLabels[terr.id]
		if terr.id == mine then
			label.Text = `{terr.number}\n{t("map.you")}`
		elseif taken then
			label.Text = `{terr.number}\n{owner}`
		else
			label.Text = `{terr.number}\n{t("map.free")}`
		end
	end
	for _, l in City.LANDMARKS do
		local label = full.landmarkLabels[l.id]
		if label then
			-- Nome curto no mapa (os longos cobriam terrenos e outros nomes).
			label.Text = t(`map.short.{l.kind}`)
		end
	end
	for _, n in City.NEIGHBORHOODS do
		local label = full.neighborhoodLabels[n.id]
		if label then
			label.Text = t("map.neighborhood", { name = n.name })
		end
	end
	fullTitle.Text = t("map.title")
	fullHint.Text = t("map.hint")
	clearButton.Text = t("map.clear")
	closeButton.Text = t("common.close")
	if fullPanel.Visible then
		refreshRows()
	end
end

-- Minimapa como o jogador escolheu em Ajustes: desligado, normal ou grande.
local focused = false
local MINI_SIZE = { 0, 1, 1.45 }
local function showMini()
	local state = ClientState.get()
	local k = MINI_SIZE[(state and state.ui and state.ui.map or 1) + 1] or 1
	miniHolder.Visible = Mode.get() == "play" and not focused and k > 0
	local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	local side = math.floor((if touch then 130 else 170) * math.max(k, 1))
	miniHolder.Size = UDim2.fromOffset(side, side)
	destLabel.Size = UDim2.fromOffset(side, if touch then 24 else 26)
	local away = if k > 0 then side + 20 else 12
	destLabel.Position = UDim2.new(1, -12, if touch then 0 else 1, if touch then away else -away)
end

function MapController.init()
	buildGui(player:WaitForChild("PlayerGui"))
	Modal.register(fullPanel)
	buildWorldMarker()
end

function MapController.start()
	-- Nos modos de edição o minimapa e o mapa grande saem da frente.
	Mode.subscribe(function(mode)
		showMini()
		if mode ~= "play" then
			fullPanel.Visible = false
		end
	end)
	HudController.setMapToggle(MapController.toggle)
	-- Painel da loja/fornecedor aberto: o minimapa sai da frente.
	HudController.onFocus(function(on)
		focused = on
		showMini()
	end)
	status = ReplicatedStorage:WaitForChild("CityStatus", 30)
	if status then
		status.AttributeChanged:Connect(refreshLabels)
	end
	ClientState.subscribe(function()
		showMini()
		refreshLabels()
	end)
	refreshLabels()

	if player.Character then
		task.spawn(attachToCharacter, player.Character)
	end
	player.CharacterAdded:Connect(attachToCharacter)

	UserInputService.InputBegan:Connect(function(input, processed)
		if not processed and input.KeyCode == Enum.KeyCode.M and Mode.get() == "play" then
			MapController.toggle()
		end
	end)

	-- Posição do jogador e distância até o destino (poucas vezes por segundo).
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.15 then
			return
		end
		elapsed = 0
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if not root then
			return
		end
		local p = root.Position
		local look = root.CFrame.LookVector
		local rotation = math.deg(math.atan2(look.X, -look.Z))
		for _, view in { mini, full } do
			view.me.Position = toMap(p.X, p.Z)
			view.me.Rotation = rotation
		end
		local target = destination
		if target then
			local dist, aimX, aimZ = followRoute(target, p.X, p.Z)
			remaining = dist
			if dist < ARRIVE_DISTANCE and not target.guided then
				setDestination(nil)
			else
				-- O feixe segue a rua: aponta para o próximo trecho.
				destTo.WorldPosition = Vector3.new(aimX, City.GROUND_Y + 3, aimZ)
				destLabel.Text = t(
					"map.destination",
					{ name = target.name, dist = math.floor(dist * METERS_PER_STUD) }
				)
			end
		end
	end)
end

return MapController
