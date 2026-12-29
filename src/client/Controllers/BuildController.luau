--!strict
--[[
	BuildController: modo Construir (revisão R1, padrão "tycoon de loja").

	Tela:
	- Barra do topo: título do modo, andar, saldo, itens usados e Sair.
	- Trilho de ferramentas à esquerda: Colocar, Mover, Girar, Duplicar,
	  Pintar, Vender (com atalho de teclado em cada botão).
	- Seletor de andar à direita (subir / descer).
	- Painel de baixo: abas de categoria, cartões com miniatura 3D, nome e
	  preço, e o detalhe do item (miniatura grande, descrição, tamanho,
	  preço, cores e material).
	No mundo:
	- Grade nas parcelas compradas, no andar atual.
	- Fantasma do item preso à grade: verde = pode, vermelho = não.
	- Andares acima do atual ficam quase invisíveis para ver o que se faz.
	- Pisos e paredes: segure e arraste para colocar vários.

	O cliente só mostra e pede; o servidor (BuildService) valida e cobra.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Build = require(ReplicatedStorage.Shared.Config.Build)
local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local CatalogSearch = require(ReplicatedStorage.Shared.Logic.CatalogSearch)
local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local Store = require(ReplicatedStorage.Shared.Config.Store)
local BuildLogic = require(ReplicatedStorage.Shared.Logic.BuildLogic)
local SpotLogic = require(ReplicatedStorage.Shared.Logic.SpotLogic)
local Format = require(ReplicatedStorage.Shared.Logic.Format)
local ItemModel = require(ReplicatedStorage.Shared.Build.ItemModel)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local SoundController = require(script.Parent.SoundController)
local Mode = require(script.Parent.Parent.Mode)
local Net = require(script.Parent.Parent.Net)
local Territory = require(script.Parent.Parent.Territory)
local ParkingGuide = require(script.Parent.Parent.UI.ParkingGuide)
local BuildCamera = require(script.Parent.Parent.UI.BuildCamera)
local ItemView = require(script.Parent.Parent.UI.ItemView)
local Icon = require(script.Parent.Parent.UI.Icon)
local Theme = require(script.Parent.Parent.UI.Theme)

local BuildController = {}

local RBX = {
	Instance = Instance,
	Vector3 = Vector3,
	CFrame = CFrame,
	Color3 = Color3,
	Enum = Enum,
	UDim2 = UDim2,
	Vector2 = Vector2,
	Font = Font,
}
local GREEN = Color3.fromRGB(76, 220, 120)
local AMBER = Color3.fromRGB(245, 180, 40)
local RED = Color3.fromRGB(240, 80, 80)
local GOLD = Theme.colors.gold
local BLUE = Color3.fromRGB(90, 170, 255)

local assetModel = ItemView.assetModel
local thumbnail = ItemView.new

-- Presentes guardados deste item (recompensas): a colocação sai de graça.
local function giftsOf(itemId: string): number
	local state = ClientState.get()
	return state and state.rewards and state.rewards.inv[itemId] or 0
end

type Tool = "place" | "move" | "copy" | "paint" | "sell"

-- Ícones (emoji têm fonte própria no Roblox; símbolos soltos viram quadrados).
local TOOL_INFO: { { id: Tool | "rotate", icon: string, key: string, label: string } } = {
	{ id = "place", icon = "build", key = "1", label = "build.place" },
	{ id = "move", icon = "move", key = "M", label = "build.move" },
	{ id = "rotate", icon = "rotate", key = "R", label = "build.rotate" },
	{ id = "copy", icon = "copy", key = "F", label = "build.copy" },
	{ id = "paint", icon = "paint", key = "C", label = "build.paint" },
	{ id = "sell", icon = "sell", key = "X", label = "build.sell" },
}
local CATEGORY_ICON: { [string]: string } = {
	floors = "🟫",
	walls = "🧱",
	circulation = "🚪",
	store = "🛒",
	logistics = "🚚",
	infra = "🚧",
	furniture = "🪑",
	decor = "🌿",
}
local DRAG_SHAPES = {
	floor = true,
	paving = true,
	wall = true,
	halfWall = true,
	wallWindow = true,
	railing = true,
	fence = true,
}

-- Tamanhos do painel (px antes do UIScale).
local PANEL_H = 204
local TABS_W = 150 -- no toque vira TABS_W_TOUCH: categorias em duas colunas
local TABS_W_TOUCH = 240
local DETAIL_W = 268
local CARD_W, CARD_H = 112, 140

-- ------------------------------------------------------------------ estado

local gui: ScreenGui
local uiScale: UIScale
local toolRail: Frame
local panel: Frame
local tabsFrame: Frame
local itemsHolder: Frame
local detail: Frame
local detailThumb: Frame
local detailName: TextLabel
local detailDesc: TextLabel
local detailSize: TextLabel
local detailPrice: TextLabel
local hintLabel: TextLabel
local titleLabel: TextLabel
local cashLabel: TextLabel
local countLabel: TextLabel
local floorLabel: TextLabel
local floorUp: TextButton
local floorDown: TextButton
local exitButton: TextButton
local placeButton: TextButton
local materialButton: TextButton
local finishPanel: Frame? = nil
local finishLocale: string? = nil
local buildFinishPanel: () -> ()
-- Pintar a peça inteira ou só os detalhes (pés, molduras, bases).
local paintChannel: "main" | "accent" = "main"
-- Conta-gotas (fila 14): o próximo toque no pincel lê cor/material do item.
local pickNext = false
local renderSwatches: () -> () = function() end
local lastSwatches = ""
local defaultButton: TextButton
local toolButtons: { [string]: TextButton } = {}
local tabButtons: { [string]: TextButton } = {}
local swatches: { [number]: TextButton } = {}
local categoryLists: { [string]: ScrollingFrame } = {}
local cards: { [string]: TextButton } = {}

local category: Catalog.Category = "floors"
local selected: string? = nil
local detailItem: string? = nil
local rotation = 0
local floor = 0
local tool: Tool = "place"
local styleColor: number? = nil
local styleMaterial: number? = nil

local ghost: Model? = nil
local ghostHighlight: Highlight? = nil
local ghostCell: { x: number, z: number }? = nil
local ghostValid = false
-- Áreas de uso dos equipamentos (onde o cliente/funcionário fica), com seta.
type Zone = { part: BasePart, offset: CFrame, size: Vector3, color: Color3, role: string }
local zones: { Zone } = {}
local zoneHint: TextLabel? = nil
local ghostReason: string? = nil
local replaceText: string? = nil -- aviso âmbar de troca de parede
local lastSignature = ""
local hoverHighlight: Highlight? = nil
local hovered: Model? = nil
local carrying: { pid: string, item: string, model: Model }? = nil
local gridFolder: Folder? = nil
local gridKey = ""
local pointer: Vector2? = nil
local dragging = false
local brushed: { [string]: boolean } = {} -- peças já pintadas/vendidas neste arrasto
local lastPlaced = 0
local connections: { RBXScriptConnection } = {}
local isTouch = false

local function t(key: string, params: { [string]: any }?): string
	return Strings.get(key, ClientState.locale(), params)
end

local function money(n: number): string
	return Format.money(n, ClientState.locale())
end

local function floorY(): number
	return Territory.SURFACE_Y + floor * Estate.FLOOR_HEIGHT
end

local function currentItem(): any?
	if carrying then
		return Catalog.get(carrying.item)
	end
	return selected and Catalog.get(selected)
end

-- ------------------------------------------------------------------ grade

local function clearGrid()
	if gridFolder then
		gridFolder:Destroy()
	end
	gridFolder = nil
	gridKey = ""
end

local function line(
	parent: Instance,
	size: Vector3,
	position: Vector3,
	color: Color3,
	alpha: number
)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Color = color
	p.Transparency = alpha
	p.Size = size
	-- position vem em coordenadas locais do território (X, Z) e altura (Y).
	p.CFrame = Territory.frameAt(position.X, position.Z, position.Y) or CFrame.new(position)
	p.Parent = parent
end

-- Desenha a grade só nas parcelas compradas, na altura do andar atual.
local function drawGrid()
	local spec = Territory.spec()
	local state = ClientState.get()
	local e = state and state.estate
	if not spec or not e then
		clearGrid()
		return
	end
	local key = `{spec.id}|{floor}|{table.concat(e.parcels, ";")}`
	if key == gridKey and gridFolder then
		return
	end
	clearGrid()
	gridKey = key
	local folder = Instance.new("Folder")
	folder.Name = "EmpireGrid"
	local ox, oz = 0, 0 -- grade em coordenadas locais (Territory.frameAt gira)
	local y = floorY() + 0.25
	local size = Estate.PARCEL_CELLS * Estate.CELL
	-- Linhas escuras: aparecem no gramado, no concreto e no porcelanato claro.
	local white = Color3.fromRGB(28, 36, 60)
	for _, parcelKey in e.parcels do
		local px, pz = string.match(parcelKey, "^(%-?%d+),(%-?%d+)$")
		if px and pz then
			local x0 = ox + (tonumber(px) :: number) * size
			local z0 = oz + (tonumber(pz) :: number) * size
			for n = 1, Estate.PARCEL_CELLS - 1 do
				local d = n * Estate.CELL
				line(
					folder,
					Vector3.new(0.12, 0.05, size),
					Vector3.new(x0 + d, y, z0 + size / 2),
					white,
					0.35
				)
				line(
					folder,
					Vector3.new(size, 0.05, 0.12),
					Vector3.new(x0 + size / 2, y, z0 + d),
					white,
					0.35
				)
			end
			-- Borda da parcela, mais forte.
			line(
				folder,
				Vector3.new(0.35, 0.08, size),
				Vector3.new(x0, y, z0 + size / 2),
				GOLD,
				0.25
			)
			line(
				folder,
				Vector3.new(0.35, 0.08, size),
				Vector3.new(x0 + size, y, z0 + size / 2),
				GOLD,
				0.25
			)
			line(
				folder,
				Vector3.new(size, 0.08, 0.35),
				Vector3.new(x0 + size / 2, y, z0),
				GOLD,
				0.25
			)
			line(
				folder,
				Vector3.new(size, 0.08, 0.35),
				Vector3.new(x0 + size / 2, y, z0 + size),
				GOLD,
				0.25
			)
		end
	end
	folder.Parent = Workspace.CurrentCamera
	gridFolder = folder
end

-- Andares acima do atual ficam quase invisíveis (só para este jogador).
local function applyFloorFade(reset: boolean?)
	local items = Territory.items()
	if not items then
		return
	end
	for _, model in items:GetChildren() do
		local f = model:GetAttribute("F")
		local fade = 0
		if not reset and type(f) == "number" and f > floor then
			fade = 0.9
		end
		if carrying and model == carrying.model and not reset then
			fade = 0.75
		end
		for _, p in model:GetDescendants() do
			if p:IsA("BasePart") then
				p.LocalTransparencyModifier = fade
			end
		end
	end
end

-- ------------------------------------------------------------------ fantasma

local function clearZones()
	for _, z in zones do
		z.part:Destroy()
	end
	table.clear(zones)
	ParkingGuide.clear()
	replaceText = nil
	if zoneHint then
		zoneHint.Visible = false
	end
end

-- Faixas de acesso: frente (+Z) de expositor, porta-paletes e caixa; atrás
-- do caixa fica o atendente; a porta de doca recebe caixas por dentro.
-- Hologramas de uso: quem fica onde (cliente, fila, operador, doca, vaga).
-- role escolhe o rótulo e a mensagem quando aquela faixa está bloqueada.
local function accessSpecs(
	item: any
): { { z: number, depth: number, color: Color3, arrow: string, role: string } }
	local D = item.d * Estate.CELL
	if Store.DISPLAYS[item.id] or Store.STATIONS[item.id] then
		return { { z = D / 2 + 2, depth = 4, color = GREEN, arrow = "▲", role = "customer" } }
	elseif Products.STORAGE[item.id] then
		return { { z = D / 2 + 2, depth = 4, color = GREEN, arrow = "▲", role = "staff" } }
	elseif Store.CHECKOUTS[item.id] then
		return {
			{ z = D / 2 + 2.5, depth = 5, color = GREEN, arrow = "▲", role = "queue" },
			{ z = -D / 2 - 1.5, depth = 3, color = BLUE, arrow = "▼", role = "operator" },
		}
	elseif item.special == "elevator" then
		return { { z = D / 2 + 1.8, depth = 3.4, color = BLUE, arrow = "▲", role = "landing" } }
	elseif Products.DOCK_ITEMS[item.id] then
		return {
			{
				z = 4,
				depth = 8,
				color = Color3.fromRGB(245, 196, 40),
				arrow = "▲",
				role = "dock",
			},
		}
	end
	return {}
end

local function makeZones(item: any)
	clearZones()
	local W = item.w * Estate.CELL
	for _, spec in accessSpecs(item) do
		local part = Instance.new("Part")
		part.Name = "AccessZone"
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Material = Enum.Material.Neon
		part.Transparency = 0.6
		part.Size = Vector3.new(W, 0.15, spec.depth)
		part.Color = spec.color
		local surface = Instance.new("SurfaceGui")
		surface.Face = Enum.NormalId.Top
		surface.CanvasSize = Vector2.new(200, 100)
		local arrow = Instance.new("TextLabel")
		arrow.BackgroundTransparency = 1
		arrow.Size = UDim2.fromScale(1, 1)
		arrow.Text = `{spec.arrow} {t("build.zone." .. spec.role)}`
		arrow.TextScaled = true
		arrow.TextColor3 = Color3.new(1, 1, 1)
		arrow.Parent = surface
		surface.Parent = part
		part.Parent = Workspace.CurrentCamera
		table.insert(zones, {
			part = part,
			offset = CFrame.new(0, 0.2, spec.z),
			role = spec.role,
			size = Vector3.new(W - 0.6, 3, spec.depth - 0.6),
			color = spec.color,
		})
	end
end

-- Move as faixas com o fantasma; vermelho se algo ocupa a área.
local function updateZones(cf: CFrame): boolean
	local items = Territory.items()
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = if items then { items } else {}
	local blocked = false
	local blockedRole: string? = nil
	for _, z in zones do
		local at = cf * z.offset
		z.part.CFrame = at
		local hit = #Workspace:GetPartBoundsInBox(at * CFrame.new(0, 2, 0), z.size, params) > 0
		z.part.Color = if hit then RED else z.color
		if hit and not blockedRole then
			blockedRole = z.role
		end
		blocked = blocked or hit
	end
	-- Objeto novo na frente de um elevador existente (neste andar) também
	-- bloqueia o desembarque.
	local item = currentItem()
	if not blocked and ghost and items and item and item.layer == "object" then
		local gcf, gsize = ghost:GetBoundingBox()
		local reach = math.min(gsize.X, gsize.Z) / 2
		for _, m in items:GetChildren() do
			local l0 = m:GetAttribute("ItemId") == "elevator" and m:FindFirstChild("Landing0")
			if l0 and l0:IsA("BasePart") and m ~= ghost then
				local W, D = l0.Size.X + 0.4, l0.Size.Z + 0.4
				local at = l0.CFrame * CFrame.new(0, floor * Estate.FLOOR_HEIGHT + 2.6, D / 2 + 1.8)
				local p = at:PointToObjectSpace(gcf.Position)
				if
					math.abs(p.X) < (W - 1) / 2 + reach
					and math.abs(p.Z) < 1.5 + reach
					and math.abs(p.Y) < 1.5 + gsize.Y / 2
				then
					blocked = true
					blockedRole = "landing"
					break
				end
			end
		end
	end
	if zoneHint then
		if blocked then
			zoneHint.Visible = true
			zoneHint.TextColor3 = RED
			zoneHint.Text = if blockedRole
				then t("build.blockedRole." .. blockedRole)
				else t("build.accessBlocked")
		elseif replaceText then
			zoneHint.Visible = true
			zoneHint.TextColor3 = AMBER
			zoneHint.Text = replaceText
		else
			zoneHint.Visible = false
		end
	end
	return blocked
end

local function clearGhost()
	clearZones()
	if ghost then
		ghost:Destroy()
	end
	ghost, ghostHighlight, ghostCell = nil, nil, nil
	ghostValid = false
	lastSignature = ""
end

local function makeGhost()
	clearGhost()
	local item = currentItem()
	if not item or (tool ~= "place" and not carrying) then
		return
	end
	local color, material = styleColor, styleMaterial
	if carrying then
		local c = carrying.model:GetAttribute("C")
		local m = carrying.model:GetAttribute("M")
		color = if type(c) == "number" then c else nil
		material = if type(m) == "number" then m else nil
	end
	local model = ItemModel.build(RBX, item, Estate.CELL, CFrame.new(0, -500, 0), {
		color = color and Build.PALETTE[color],
		material = material and Build.MATERIALS[material],
		floors = 1,
		floorHeight = Estate.FLOOR_HEIGHT,
		assets = assetModel,
	})
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.CastShadow = false
			p.Transparency = if p.Name == "Root" then 1 else math.max(p.Transparency, 0.4)
		elseif p:IsA("Light") then
			p.Enabled = false
		end
	end
	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.55
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
	highlight.Parent = model
	model.Parent = Workspace.CurrentCamera
	ghost, ghostHighlight = model, highlight
	makeZones(item)
end

-- `position` está no espaço da tela sem a barra do topo (como a GUI). O raio
-- sai do viewport real, que muda quando a janela do jogo é redimensionada
-- (painel do Studio aberto, janela menor): soma a barra e usa o viewport.
local function screenRay(position: Vector2): Ray
	local inset = GuiService:GetGuiInset()
	return Workspace.CurrentCamera:ViewportPointToRay(position.X + inset.X, position.Y + inset.Y)
end

-- Ponto onde o raio cruza o plano do andar atual.
local function planeHit(position: Vector2): Vector3?
	local ray = screenRay(position)
	if math.abs(ray.Direction.Y) < 1e-4 then
		return nil
	end
	local k = (floorY() - ray.Origin.Y) / ray.Direction.Y
	if k <= 0 then
		return nil
	end
	return ray.Origin + ray.Direction * k
end

-- Toda recusa diz o motivo junto do fantasma vermelho (a faixa de acesso
-- bloqueada tem prioridade, porque já explica).
-- Célula da última colocação: o fantasma fica vermelho em cima do item que
-- acabou de nascer, mas "Já tem algo nesse lugar" ali parece erro do clique.
local justPlaced: { x: number, z: number, f: number }? = nil

local function showReason()
	local jp = justPlaced
	local gc = ghostCell
	if jp and gc and (gc.x ~= jp.x or gc.z ~= jp.z or floor ~= jp.f) then
		justPlaced = nil
		jp = nil
	end
	-- "Já tem algo nesse lugar" é o motivo "blocked" (a chave "occupied" não
	-- existe nas recusas de colocação; era por isso que o aviso continuava).
	if jp and (ghostReason == "blocked" or ghostReason == "occupied") then
		if zoneHint and zoneHint.Text == t("notify.build.blocked") then
			zoneHint.Visible = false
		end
		return
	end
	if zoneHint and ghostReason and not zoneHint.Visible then
		zoneHint.Visible = true
		zoneHint.TextColor3 = RED
		zoneHint.Text = t(`notify.build.{ghostReason}`)
	end
end

-- Vaga nova é cara e fica para sempre: o primeiro toque mostra o preço, o
-- segundo na mesma célula compra. `spotPrice` = preço da vaga do fantasma.
local spotPrice = 0
local spotArmed: { x: number, z: number, f: number, price: number, at: number }? = nil
local SPOT_CONFIRM = 6 -- segundos para o segundo toque

local function spotHint(x: number, z: number): string?
	if spotPrice <= 0 then
		return nil
	end
	local state = ClientState.get()
	local estate = state and state.estate
	local params = {
		n = (estate and estate.spots or 0) + 1,
		price = money(spotPrice),
	}
	local a = spotArmed
	if a and a.x == x and a.z == z and a.f == floor and a.price == spotPrice then
		return t("build.parking.confirm", params)
	end
	return t("build.parking.price", params)
end

local function updateGhost()
	local item = currentItem()
	if not ghost or not item or not pointer then
		if ghost then
			ghost:PivotTo(CFrame.new(0, -500, 0))
		end
		ParkingGuide.clear()
		lastSignature = ""
		ghostCell = nil
		return
	end
	local hit = planeHit(pointer)
	if not hit then
		return
	end
	local lx, lz = Territory.toLocal(hit)
	local x, z = BuildLogic.cellAt(item, lx, lz, rotation, Estate.CELL, Estate.gridCells())
	-- Ponteiro fora do território: a grade prende o fantasma na borda, mas
	-- a jogada é recusada com motivo (antes o clique não fazia nada).
	local span = Estate.gridCells() * Estate.CELL
	local outside = lx < 0 or lz < 0 or lx > span or lz > span
	ghostCell = { x = x, z = z }
	local cf = Territory.itemCFrame(item, x, z, floor, rotation)
	if cf then
		ghost:PivotTo(cf)
		updateZones(cf)
		showReason()
	end
	local state = ClientState.get()
	-- Revalida só quando algo mudou: o layout pode ter 1.500 itens.
	local items = Territory.items()
	local signature =
		`{item.id}|{carrying and carrying.pid or ""}|{x}|{z}|{floor}|{rotation}|{state and state.personalCash or 0}|{giftsOf(
			item.id
		)}|{items and #items:GetChildren() or 0}|{outside}`
	if signature == lastSignature then
		return
	end
	lastSignature = signature
	local ctx = Territory.ctx()
	local ok = false
	local replacing = false
	local reason: string? = nil
	replaceText = nil
	if outside then
		reason = "out_of_bounds"
	elseif ctx and state then
		if carrying then
			ok, reason = BuildLogic.validateMove(
				Territory.layout(),
				ctx,
				carrying.pid,
				x,
				z,
				floor,
				rotation
			)
		else
			local err
			ok, err = BuildLogic.validatePlace(
				Territory.layout(),
				ctx,
				item.id,
				x,
				z,
				floor,
				rotation,
				if giftsOf(item.id) > 0 then math.huge else state.personalCash
			)
			reason = err
			if not ok and err == "blocked" and item.layer == "edge" then
				local okReplace, _, pids, cost = BuildLogic.replacePlan(
					Territory.layout(),
					ctx,
					item.id,
					x,
					z,
					floor,
					rotation,
					state.personalCash
				)
				if okReplace and pids then
					ok, replacing, reason = true, true, nil
					local diff = cost or 0
					replaceText = t(
						if diff < 0 then "build.replaceHintBack" else "build.replaceHint",
						{ count = #pids, price = money(math.abs(diff)) }
					)
				end
			end
		end
	end
	spotPrice = 0
	if ctx and not carrying and SpotLogic.isSpot(item.id) then
		spotPrice = BuildLogic.priceFor(Territory.layout(), ctx, item)
	end
	-- Vaga: três blocos de manobra, carro, setas e o caminho até a rua. Sem
	-- rua ligada ela pode ser posta, só não funciona ainda (aviso laranja).
	if ParkingGuide.handles(item.id) then
		local linked = ParkingGuide.update(item, x, z, floor, rotation, carrying and carrying.pid)
		if ok and not linked then
			replaceText = t(
				if item.special == "ramp" then "build.ramp.open" else "build.parking.disconnected"
			)
			replacing = true
		end
		local price = ok and spotHint(x, z)
		if price then
			replaceText = if replaceText then `{price}\n{replaceText}` else price
		end
	end
	ghostValid = ok
	ghostReason = if ok then nil else reason
	if replaceText and zoneHint then
		zoneHint.Visible = true
		zoneHint.TextColor3 = AMBER
		zoneHint.Text = replaceText
	end
	showReason()
	if ghostHighlight then
		local color = if ok
			then (if replacing then AMBER elseif carrying then BLUE else GREEN)
			else RED
		ghostHighlight.FillColor = color
		ghostHighlight.OutlineColor = color
	end
	placeButton.Visible = isTouch and ok
end

-- ------------------------------------------------------------------ desfazer / refazer
-- Cada ação guarda como voltar e como repetir. Tudo passa pelo servidor com
-- as mesmas regras (preço, espaço, posse): desfazer não cria dinheiro.
type Step = { undo: () -> (), redo: () -> () }
local undoStack: { Step } = {}
local redoStack: { Step } = {}
local HISTORY_MAX = 50

local function remember(step: Step)
	table.insert(undoStack, step)
	if #undoStack > HISTORY_MAX then
		table.remove(undoStack, 1)
	end
	table.clear(redoStack)
end

-- Acha o pid de um item colocado (o servidor escolhe o id).
local function pidAt(itemId: string, x: number, z: number, f: number): string?
	for pid, e in Territory.layout() do
		if e.i == itemId and e.x == x and e.z == z and (e.f or 0) == f then
			return pid
		end
	end
	return nil
end

local function rememberPlace(
	itemId: string,
	x: number,
	z: number,
	f: number,
	r: number,
	c: number?,
	m: number?
)
	remember({
		undo = function()
			local pid = pidAt(itemId, x, z, f)
			if pid then
				Net.fire("RemoveItem", pid)
			end
		end,
		redo = function()
			Net.fire("PlaceItem", itemId, x, z, f, r, c, m)
		end,
	})
end

local function undo()
	local step = table.remove(undoStack)
	if step then
		step.undo()
		table.insert(redoStack, step)
	end
end

local function redo()
	local step = table.remove(redoStack)
	if step then
		step.redo()
		table.insert(undoStack, step)
	end
end

local function placeNow()
	local item = currentItem()
	local jp = justPlaced
	local gc = ghostCell
	if item and gc and not ghostValid and jp and gc.x == jp.x and gc.z == jp.z then
		-- Segundo clique na célula que acabou de receber o item: ignora calado.
		return
	end
	if item and ghostCell and not ghostValid then
		-- Clique recusado: mostra o motivo e toca o som de erro.
		if zoneHint then
			zoneHint.Visible = true
			zoneHint.TextColor3 = RED
			zoneHint.Text = t(`notify.build.{ghostReason or "blocked"}`)
		end
		SoundController.play("error")
		return
	end
	if not item or not ghostCell or not ghostValid then
		return
	end
	local now = os.clock()
	if now - lastPlaced < 0.1 then
		return
	end
	lastPlaced = now
	if carrying then
		local pid = carrying.pid
		local model = carrying.model
		local x0, z0, f0, r0 =
			model:GetAttribute("X"),
			model:GetAttribute("Z"),
			model:GetAttribute("F"),
			model:GetAttribute("R")
		local x1, z1, f1, r1 = ghostCell.x, ghostCell.z, floor, rotation
		if type(x0) == "number" and type(z0) == "number" then
			remember({
				undo = function()
					Net.fire("MoveItem", pid, x0, z0, f0 or 0, r0 or 0)
				end,
				redo = function()
					Net.fire("MoveItem", pid, x1, z1, f1, r1)
				end,
			})
		end
		Net.fire("MoveItem", pid, x1, z1, f1, r1)
		carrying = nil
		clearGhost()
		applyFloorFade()
		BuildController.refresh()
		return
	end
	if spotPrice > 0 then
		local a = spotArmed
		if
			not a
			or a.x ~= ghostCell.x
			or a.z ~= ghostCell.z
			or a.f ~= floor
			or a.price ~= spotPrice
			or now - a.at > SPOT_CONFIRM
		then
			spotArmed = { x = ghostCell.x, z = ghostCell.z, f = floor, price = spotPrice, at = now }
			lastSignature = "" -- refaz a dica com o pedido de confirmação
			return
		end
		spotArmed = nil
	end
	Net.fire(
		"PlaceItem",
		item.id,
		ghostCell.x,
		ghostCell.z,
		floor,
		rotation,
		styleColor,
		styleMaterial,
		if spotPrice > 0 then spotPrice else nil
	)
	rememberPlace(item.id, ghostCell.x, ghostCell.z, floor, rotation, styleColor, styleMaterial)
	ghostValid = false -- evita duplo clique na mesma célula antes da resposta
	justPlaced = { x = ghostCell.x, z = ghostCell.z, f = floor }
	-- O "-$" da compra aparece no ponteiro (HudController lê o atributo).
	if pointer then
		Players.LocalPlayer:SetAttribute("CashAnchor", pointer)
		Players.LocalPlayer:SetAttribute("CashAnchorAt", os.clock())
	end
end

-- Arrastar: preenche todas as células entre a anterior e a atual (o mouse
-- rápido pula células entre um quadro e outro). Passo = tamanho do item.
local placedThisDrag: { [string]: boolean } = {}
local function fillDrag(from: { x: number, z: number }, to: { x: number, z: number })
	local item = currentItem()
	local ctx = Territory.ctx()
	local state = ClientState.get()
	if not item or not ctx or not state or SpotLogic.isSpot(item.id) then
		return -- vaga é uma por toque
	end
	local fw, fd = BuildLogic.footprint(item, rotation)
	local dx, dz = to.x - from.x, to.z - from.z
	local steps = math.max(math.abs(dx) // fw, math.abs(dz) // fd, 1)
	local layout = Territory.layout()
	local cash = state.personalCash + giftsOf(item.id) * item.price
	for n = 1, steps do
		local x = from.x + math.floor(dx * n / steps + 0.5)
		local z = from.z + math.floor(dz * n / steps + 0.5)
		-- Encaixa no passo do item, a partir da célula onde o arrasto começou.
		x = from.x + ((x - from.x) // fw) * fw
		z = from.z + ((z - from.z) // fd) * fd
		local key = `{x},{z}`
		if not placedThisDrag[key] and cash >= item.price then
			if BuildLogic.validatePlace(layout, ctx, item.id, x, z, floor, rotation, cash) then
				placedThisDrag[key] = true
				cash -= item.price
				-- Reserva local para não repetir a célula antes da resposta.
				layout[`drag{key}`] = { i = item.id, x = x, z = z, f = floor, r = rotation, t = 0 }
				Net.fire("PlaceItem", item.id, x, z, floor, rotation, styleColor, styleMaterial)
				rememberPlace(item.id, x, z, floor, rotation, styleColor, styleMaterial)
			end
		end
	end
end

-- Piso: arrastar preenche o retângulo entre a célula inicial e a atual.
local dragStart: { x: number, z: number }? = nil
local RECT_MAX = 36 -- peças por arrasto (o servidor aceita até 40 de uma vez)
local function fillRect(from: { x: number, z: number }, to: { x: number, z: number })
	local item = currentItem()
	local ctx = Territory.ctx()
	local state = ClientState.get()
	if not item or not ctx or not state or SpotLogic.isSpot(item.id) then
		return -- vaga é uma por toque
	end
	local fw, fd = BuildLogic.footprint(item, rotation)
	local layout = Territory.layout()
	local cash = state.personalCash + giftsOf(item.id) * item.price
	local x0, x1 = math.min(from.x, to.x), math.max(from.x, to.x)
	local z0, z1 = math.min(from.z, to.z), math.max(from.z, to.z)
	local count = 0
	for x = from.x + ((x0 - from.x) // fw) * fw, x1, fw do
		for z = from.z + ((z0 - from.z) // fd) * fd, z1, fd do
			local key = `{x},{z}`
			count += 1
			if count > RECT_MAX then
				return
			end
			if not placedThisDrag[key] and cash >= item.price then
				if BuildLogic.validatePlace(layout, ctx, item.id, x, z, floor, rotation, cash) then
					placedThisDrag[key] = true
					cash -= item.price
					layout[`drag{key}`] =
						{ i = item.id, x = x, z = z, f = floor, r = rotation, t = 0 }
					Net.fire("PlaceItem", item.id, x, z, floor, rotation, styleColor, styleMaterial)
					rememberPlace(item.id, x, z, floor, rotation, styleColor, styleMaterial)
				end
			end
		end
	end
end

-- ------------------------------------------------------------------ itens já colocados

local function itemUnder(position: Vector2): Model?
	local items = Territory.items()
	if not items then
		return nil
	end
	local ray = screenRay(position)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { items }
	local result = Workspace:Raycast(ray.Origin, ray.Direction * 2000, params)
	local inst: Instance? = result and result.Instance
	while inst and inst.Parent ~= items do
		inst = inst.Parent
	end
	local model = inst :: Model?
	-- Itens de andares escondidos não podem ser escolhidos.
	if model then
		local f = model:GetAttribute("F")
		if type(f) == "number" and f > floor then
			return nil
		end
	end
	return model
end

local function setHovered(model: Model?)
	if hovered == model then
		return
	end
	hovered = model
	if hoverHighlight then
		hoverHighlight:Destroy()
		hoverHighlight = nil
	end
	if model then
		local h = Instance.new("Highlight")
		h.FillTransparency = 0.55
		h.FillColor = if tool == "sell" then RED elseif tool == "move" then BLUE else GOLD
		h.OutlineColor = h.FillColor
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.Parent = model
		hoverHighlight = h
	end
end

-- ------------------------------------------------------------------ seleção em grupo
-- Mover: Shift+clique marca peças, Shift+arrastar marca uma área; as setas
-- (ou os botões no celular) movem o grupo inteiro pelo servidor.
local selection: { [string]: Highlight } = {}
local boxStart: Vector2? = nil
local boxFrame: Frame? = nil
local nudgePad: Frame? = nil
-- Seleção por toque (fila 12): com o botão ligado, tocar/clicar num item
-- marca ou desmarca em vez de pegar. Serve no celular, onde não há Shift.
local multiSelect = false
-- Diagnóstico do QA 0ak (só DEV/TESTE): registra no Output os cliques do
-- Construir, o que está por baixo do ponteiro e as mudanças de estado.
local function devLog(...: any)
	local state = ClientState.get()
	if state and state.devTools then
		print("[Construir]", ...)
	end
end
local multiButton: TextButton? = nil
local function refreshMulti()
	devLog("refreshMulti", "multiSelect=", multiSelect, "tool=", tool)
	local b = multiButton
	if b then
		b.Visible = tool == "move"
		b.BackgroundColor3 = if multiSelect
			then Color3.fromRGB(70, 140, 230)
			else Theme.colors.panelLight
		b.Text = Strings.get(
			if multiSelect then "build.multiOn" else "build.multiOff",
			ClientState.locale()
		)
	end
end

local function highlightPid(pid: string)
	local items = Territory.items()
	local model = items and items:FindFirstChild(pid)
	local old = selection[pid]
	if old and old.Parent == model then
		return
	end
	if old then
		old:Destroy()
	end
	if model then
		local h = Instance.new("Highlight")
		h.Name = "Selected"
		h.FillColor = BLUE
		h.OutlineColor = Color3.new(1, 1, 1)
		h.FillTransparency = 0.6
		h.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		h.Parent = model
		selection[pid] = h
	end
end

local function refreshNudge()
	local any = next(selection) ~= nil
	if nudgePad then
		nudgePad.Visible = any
	end
	BuildCamera.setArrowsPan(not any)
end

local function clearSelection()
	for _, h in selection do
		h:Destroy()
	end
	table.clear(selection)
	refreshNudge()
end

local function selectedCount(): number
	local count = 0
	for _ in selection do
		count += 1
	end
	return count
end

local function toggleSelect(pid: string)
	if selection[pid] then
		selection[pid]:Destroy()
		selection[pid] = nil
	elseif selectedCount() < BuildLogic.GROUP_MAX then
		highlightPid(pid)
	end
	refreshNudge()
end

local function selectBox(a: Vector2, b: Vector2)
	local items = Territory.items()
	local camera = Workspace.CurrentCamera
	if not items or not camera then
		return
	end
	local x0, x1 = math.min(a.X, b.X), math.max(a.X, b.X)
	local y0, y1 = math.min(a.Y, b.Y), math.max(a.Y, b.Y)
	local count = selectedCount()
	for _, model in items:GetChildren() do
		local pid = model:GetAttribute("Pid")
		local f = model:GetAttribute("F")
		local root = model:IsA("Model") and model.PrimaryPart
		if type(pid) == "string" and (f or 0) == floor and root and not selection[pid] then
			local p, onScreen = camera:WorldToScreenPoint(root.Position)
			if onScreen and p.X >= x0 and p.X <= x1 and p.Y >= y0 and p.Y <= y1 then
				if count >= BuildLogic.GROUP_MAX then
					break
				end
				count += 1
				highlightPid(pid)
			end
		end
	end
	refreshNudge()
end

-- Seta na tela → passo na grade, de acordo com para onde a câmera olha.
local function nudge(screenDir: Vector2)
	local pids = {}
	for pid in selection do
		table.insert(pids, pid)
	end
	local camera = Workspace.CurrentCamera
	local o, ax, az =
		Territory.frameAt(0, 0, 0), Territory.frameAt(1, 0, 0), Territory.frameAt(0, 1, 0)
	if #pids == 0 or not camera or not o or not ax or not az then
		return
	end
	local look = Vector3.new(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z)
	local right = Vector3.new(camera.CFrame.RightVector.X, 0, camera.CFrame.RightVector.Z)
	if look.Magnitude < 0.01 then
		look = Vector3.new(camera.CFrame.UpVector.X, 0, camera.CFrame.UpVector.Z)
	end
	local world = right.Unit * screenDir.X + look.Unit * screenDir.Y
	local gx = (ax.Position - o.Position).Unit
	local gz = (az.Position - o.Position).Unit
	local dotX, dotZ = world:Dot(gx), world:Dot(gz)
	local dx, dz = 0, 0
	if math.abs(dotX) >= math.abs(dotZ) then
		dx = if dotX > 0 then 1 else -1
	else
		dz = if dotZ > 0 then 1 else -1
	end
	table.sort(pids)
	remember({
		undo = function()
			Net.fire("MoveItems", pids, -dx, -dz)
		end,
		redo = function()
			Net.fire("MoveItems", pids, dx, dz)
		end,
	})
	Net.fire("MoveItems", pids, dx, dz)
end

-- Copiar a seleção (fila 12): a cópia vai logo ao lado, no sentido +X da
-- grade, com a largura do grupo. O servidor valida, cobra e avisa.
local function copySelection()
	local layout = Territory.layout()
	local pids = {}
	local minX, maxX = math.huge, -math.huge
	for pid in selection do
		local e = layout[pid]
		local item = e and Catalog.get(e.i)
		if e and item then
			table.insert(pids, pid)
			local w = BuildLogic.footprint(item, e.r)
			minX = math.min(minX, e.x)
			maxX = math.max(maxX, e.x + w)
		end
	end
	if #pids == 0 then
		return
	end
	table.sort(pids)
	Net.fire("CopyItems", pids, maxX - minX, 0)
end

local setTool: (Tool) -> ()

local function actOnHovered()
	local model = hovered
	local pid = model and model:GetAttribute("Pid")
	local itemId = model and model:GetAttribute("ItemId")
	if not model or type(pid) ~= "string" or type(itemId) ~= "string" then
		return
	end
	local entry = Territory.layout()[pid]
	if tool == "sell" then
		-- Desfazer a venda devolve a peça pelo mesmo valor recebido (servidor).
		remember({
			undo = function()
				Net.fire("RestoreItem", pid)
			end,
			redo = function()
				Net.fire("RemoveItem", pid)
			end,
		})
		Net.fire("RemoveItem", pid)
	elseif tool == "paint" and pickNext then
		pickNext = false
		devLog(
			"Conta-gotas leu",
			model:GetAttribute("C"),
			model:GetAttribute("M"),
			model:GetAttribute("A")
		)
		local c = model:GetAttribute(if paintChannel == "accent" then "A" else "C")
		local m = model:GetAttribute("M")
		-- Item nunca pintado não tem C: usa a cor da paleta mais próxima da cor
		-- original do item (antes o conta-gotas não pegava nada e "Salvar cor"
		-- não tinha o que salvar).
		local item = Catalog.get(itemId)
		if type(c) ~= "number" and item and item.color then
			local best, bestD = nil, math.huge
			local rgb = if paintChannel == "accent"
				then { item.color[1] * 0.6, item.color[2] * 0.6, item.color[3] * 0.6 }
				else item.color
			for i, p in Build.PALETTE do
				local d = (p[1] - rgb[1]) ^ 2 + (p[2] - rgb[2]) ^ 2 + (p[3] - rgb[3]) ^ 2
				if d < bestD then
					best, bestD = i, d
				end
			end
			c = best
		end
		styleColor = if type(c) == "number" then c else styleColor
		if paintChannel == "main" then
			styleMaterial = if type(m) == "number" then m else styleMaterial
		end
		BuildController.refresh()
	elseif tool == "paint" and paintChannel == "accent" then
		local a0, a1 = entry and entry.a, styleColor
		remember({
			undo = function()
				Net.fire("PaintAccent", pid, a0)
			end,
			redo = function()
				Net.fire("PaintAccent", pid, a1)
			end,
		})
		Net.fire("PaintAccent", pid, a1)
	elseif tool == "paint" then
		if entry then
			local c0, m0, c1, m1 = entry.c, entry.m, styleColor, styleMaterial
			remember({
				undo = function()
					Net.fire("PaintItem", pid, c0, m0)
				end,
				redo = function()
					Net.fire("PaintItem", pid, c1, m1)
				end,
			})
		end
		Net.fire("PaintItem", pid, styleColor, styleMaterial)
	elseif tool == "move" then
		local r = model:GetAttribute("R")
		rotation = if type(r) == "number" then r else 0
		carrying = { pid = pid, item = itemId, model = model }
		setHovered(nil)
		applyFloorFade()
		makeGhost()
		BuildController.refresh()
	elseif tool == "copy" then
		local c, m, r = model:GetAttribute("C"), model:GetAttribute("M"), model:GetAttribute("R")
		styleColor = if type(c) == "number" then c else nil
		styleMaterial = if type(m) == "number" then m else nil
		rotation = if type(r) == "number" then r else 0
		selected = itemId
		detailItem = itemId
		local item = Catalog.get(itemId)
		if item then
			category = item.category
		end
		setTool("place")
	end
end

local function cancelCarry()
	if carrying then
		carrying = nil
		clearGhost()
		applyFloorFade()
		BuildController.refresh()
	end
end

-- ------------------------------------------------------------------ interface: peças

local function frame(parent: Instance, name: string, color: Color3?, alpha: number?): Frame
	local f = Instance.new("Frame")
	f.Name = name
	f.BackgroundColor3 = color or Theme.colors.background
	f.BackgroundTransparency = alpha or 0
	f.BorderSizePixel = 0
	f.Parent = parent
	return f
end

local function list(parent: Instance, horizontal: boolean, padding: number): UIListLayout
	local l = Instance.new("UIListLayout")
	l.FillDirection = if horizontal
		then Enum.FillDirection.Horizontal
		else Enum.FillDirection.Vertical
	l.Padding = UDim.new(0, padding)
	l.SortOrder = Enum.SortOrder.LayoutOrder
	l.Parent = parent
	return l
end

-- Miniatura 3D (ViewportFrame com o mesmo modelo do jogo).
local function iconButton(
	parent: Instance,
	name: string,
	icon: string,
	w: number,
	h: number
): TextButton
	local b = Theme.button(parent, name, Theme.colors.panelLight)
	b.Size = UDim2.fromOffset(w, h)
	b.Text = ""
	if Icon.has(icon) then
		local drawn = Icon.new(b, icon, 28)
		drawn.AnchorPoint = Vector2.new(0.5, 0)
		drawn.Position = UDim2.new(0.5, 0, 0, 8)
	else
		local iconLabel = Theme.label(b, "Icon", 24, Theme.fonts.bold)
		iconLabel.Text = icon
		iconLabel.TextXAlignment = Enum.TextXAlignment.Center
		iconLabel.Size = UDim2.new(1, 0, 0, 30)
		iconLabel.Position = UDim2.fromOffset(0, 6)
	end
	local caption = Theme.label(b, "Caption", 11, Theme.fonts.bold)
	caption.TextXAlignment = Enum.TextXAlignment.Center
	caption.Size = UDim2.new(1, -4, 0, 14)
	caption.Position = UDim2.new(0, 2, 1, -18)
	caption.TextScaled = true
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = 12
	constraint.Parent = caption
	return b
end

-- ------------------------------------------------------------------ interface: atualização

-- Preço mostrado no catálogo. Vaga: o da próxima, ou "Grátis" se há guardada.
local function priceText(item: any): (string, number)
	if not SpotLogic.isSpot(item.id) then
		return money(item.price), item.price
	end
	local state = ClientState.get()
	local estate = state and state.estate
	local owned = estate and estate.spots or 0
	local installed = estate and estate.spotsInstalled or 0
	local price = SpotLogic.nextPrice(installed, owned)
	if price == 0 then
		return t("build.parking.stored", { n = owned - installed }), 0
	end
	return money(price), price
end

local function refreshDetail()
	local id = detailItem or selected
	local item = id and Catalog.get(id)
	for _, child in detailThumb:GetChildren() do
		if child:IsA("ViewportFrame") then
			child:Destroy()
		end
	end
	if not item then
		detailName.Text = t("build.pickItem")
		detailDesc.Text = ""
		detailSize.Text = ""
		detailPrice.Text = ""
		return
	end
	thumbnail(detailThumb, item, UDim2.fromScale(1, 1), UDim2.new())
	detailName.Text = t("item." .. item.id)
	detailDesc.Text = t("desc." .. item.id)
	detailSize.Text = t("build.size", { w = item.w, d = item.d })
	local state = ClientState.get()
	local cash = state and state.personalCash or 0
	local gifts = giftsOf(item.id)
	local priceLabel, price = priceText(item)
	detailPrice.Text = if gifts > 0 then t("build.gift", { n = gifts }) else priceLabel
	detailPrice.TextColor3 = if gifts > 0 or cash >= price
		then Theme.colors.positive
		else Theme.colors.negative
end

local function cardList(cat: string): ScrollingFrame
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = cat
	scroll.Size = UDim2.fromScale(1, 1)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = GOLD
	scroll.ScrollingDirection = Enum.ScrollingDirection.X
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.X
	scroll.CanvasSize = UDim2.new()
	scroll.Visible = false
	scroll.Parent = itemsHolder
	local l = list(scroll, true, 8)
	l.VerticalAlignment = Enum.VerticalAlignment.Center
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 2)
	pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = scroll
	return scroll
end

local function makeCard(scroll: Instance, item: Catalog.Item, index: number, key: string)
	local card = Theme.button(scroll, key, Theme.colors.panel)
	card.LayoutOrder = index
	card.Size = UDim2.fromOffset(CARD_W, CARD_H)
	card.Text = ""
	card.AutoButtonColor = true
	thumbnail(card, item, UDim2.new(1, -10, 0, 82), UDim2.fromOffset(5, 5))
	local name = Theme.label(card, "Name", 12, Theme.fonts.bold)
	name.Position = UDim2.fromOffset(6, 90)
	name.Size = UDim2.new(1, -12, 0, 28)
	name.TextXAlignment = Enum.TextXAlignment.Center
	name.TextYAlignment = Enum.TextYAlignment.Center
	local price = Theme.label(card, "Price", 13, Theme.fonts.title, Theme.colors.positive)
	price.Position = UDim2.fromOffset(6, 118)
	price.Size = UDim2.new(1, -12, 0, 16)
	price.TextXAlignment = Enum.TextXAlignment.Center
	local stroke = Instance.new("UIStroke")
	stroke.Color = GOLD
	stroke.Thickness = 2.5
	stroke.Transparency = 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = card
	card.MouseEnter:Connect(function()
		detailItem = item.id
		refreshDetail()
	end)
	card.MouseLeave:Connect(function()
		if detailItem == item.id then
			detailItem = nil
			refreshDetail()
		end
	end)
	card.Activated:Connect(function()
		selected = item.id
		detailItem = nil
		if tool ~= "place" or carrying then
			carrying = nil
			tool = "place"
			applyFloorFade()
		end
		makeGhost()
		BuildController.refresh()
	end)
	-- Estrela: favoritar (salvo no perfil).
	local star = Instance.new("TextButton")
	star.Name = "Star"
	star.AnchorPoint = Vector2.new(1, 0)
	star.Position = UDim2.new(1, -4, 0, 4)
	star.Size = UDim2.fromOffset(24, 24)
	star.BackgroundTransparency = 1
	star.TextSize = 18
	star.Font = Theme.fonts.bold
	star.TextColor3 = GOLD
	star.Text = "☆"
	star.ZIndex = card.ZIndex + 2
	star.Parent = card
	star.Activated:Connect(function()
		Net.fire("ToggleFavorite", item.id)
	end)
	cards[key] = card
end

local function buildCards(cat: string)
	if categoryLists[cat] then
		return
	end
	local scroll = cardList(cat)
	for index, item in Catalog.byCategory(cat :: Catalog.Category) do
		makeCard(scroll, item, index, item.id)
	end
	categoryLists[cat] = scroll
end

-- Busca no catálogo inteiro, pelo nome em português e em inglês e pelo id.
local searchText = ""
local function buildSearch()
	local old = categoryLists._search
	if old then
		for key, card in cards do
			if string.sub(key, 1, 7) == "search:" then
				card:Destroy()
				cards[key] = nil
			end
		end
		old:Destroy()
		categoryLists._search = nil
	end
	if string.match(searchText, "^%s*$") then
		return
	end
	local scroll = cardList("_search")
	local n = 0
	for _, item in Catalog.all() do
		local hay = `{item.id} {Strings.get("item." .. item.id, "pt-br")} {Strings.get(
			"item." .. item.id,
			"en"
		)}`
		if CatalogSearch.matches(searchText, hay) then
			n += 1
			makeCard(scroll, item, n, "search:" .. item.id)
		end
	end
	categoryLists._search = scroll
end

local showFavorites = false
local favSignature = ""
local function buildFavorites()
	local state = ClientState.get()
	local favs = state and state.favorites or {}
	local ids = {}
	for id in favs do
		table.insert(ids, id)
	end
	table.sort(ids)
	local signature = table.concat(ids, ",")
	if signature == favSignature and categoryLists._fav then
		return
	end
	favSignature = signature
	local old = categoryLists._fav
	if old then
		for key, card in cards do
			if string.sub(key, 1, 4) == "fav:" then
				card:Destroy()
				cards[key] = nil
			end
		end
		old:Destroy()
	end
	local scroll = cardList("_fav")
	for n, id in ids do
		local item = Catalog.get(id)
		if item then
			makeCard(scroll, item, n, "fav:" .. id)
		end
	end
	categoryLists._fav = scroll
end

-- Presentes guardados: a mesma lista de cartões, só com o que foi ganho.
local showGifts = false
local giftSignature = ""
local sideTabs: { fav: TextButton, gift: TextButton }? = nil
local function buildGifts()
	local state = ClientState.get()
	local ids = {}
	for id in state and state.rewards and state.rewards.inv or {} do
		table.insert(ids, id)
	end
	table.sort(ids)
	local signature = table.concat(ids, ",")
	if signature == giftSignature and categoryLists._gift then
		return
	end
	giftSignature = signature
	local old = categoryLists._gift
	if old then
		for key, card in cards do
			if string.sub(key, 1, 5) == "gift:" then
				card:Destroy()
				cards[key] = nil
			end
		end
		old:Destroy()
	end
	local scroll = cardList("_gift")
	for n, id in ids do
		local item = Catalog.get(id)
		if item then
			makeCard(scroll, item, n, "gift:" .. id)
		end
	end
	if #ids == 0 then
		local empty = Theme.label(scroll, "Empty", 14, Theme.fonts.body, Theme.colors.textMuted)
		empty.Size = UDim2.fromOffset(420, 60)
		empty.Text = t("build.noGifts")
	end
	categoryLists._gift = scroll
end

local function refreshCards()
	buildCards(category)
	if showGifts then
		buildGifts()
	end
	if showFavorites then
		buildFavorites()
	end
	local showing = if searchText ~= "" and categoryLists._search
		then "_search"
		elseif showGifts then "_gift"
		elseif showFavorites then "_fav"
		else category
	local state0 = ClientState.get()
	local favs = state0 and state0.favorites or {}
	for cat, scroll in categoryLists do
		scroll.Visible = (cat == showing)
	end
	local state = ClientState.get()
	local cash = state and state.personalCash or 0
	for key, card in cards do
		local id = string.match(key, "^%a+:(.+)$") or key
		local item = Catalog.get(id)
		local star = card:FindFirstChild("Star") :: TextButton?
		if star then
			star.Text = if favs[id] then "★" else "☆"
		end
		local on = selected == id and tool == "place"
		card.BackgroundColor3 = if on then Theme.colors.panelLight else Theme.colors.panel
		local stroke = card:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = if on then 0 else 1
		end
		local name = card:FindFirstChild("Name") :: TextLabel?
		if name then
			name.Text = t("item." .. id)
		end
		local price = card:FindFirstChild("Price") :: TextLabel?
		if price and item then
			local gifts = giftsOf(id)
			local label, value = priceText(item)
			price.Text = if gifts > 0 then t("build.gift", { n = gifts }) else label
			price.TextColor3 = if gifts > 0 or cash >= value
				then Theme.colors.positive
				else Theme.colors.negative
		end
	end
end

local function refreshTools()
	for _, info in TOOL_INFO do
		local button = toolButtons[info.id]
		local on = info.id == tool
		button.BackgroundColor3 = if on then Theme.colors.action else Theme.colors.panelLight
		local caption = button:FindFirstChild("Caption") :: TextLabel?
		if caption then
			caption.Text = t(info.label)
		end
	end
	if sideTabs then
		sideTabs.fav.BackgroundColor3 = if showFavorites then GOLD else Theme.colors.panelLight
		sideTabs.fav.TextColor3 = if showFavorites
			then Theme.colors.background
			else Theme.colors.text
		sideTabs.gift.BackgroundColor3 = if showGifts then GOLD else Theme.colors.panelLight
	end
	for _, cat in Catalog.CATEGORIES do
		local b = tabButtons[cat]
		local on = cat == category and not showFavorites and not showGifts
		b.BackgroundColor3 = if on then GOLD else Theme.colors.panelLight
		b.TextColor3 = if on then Theme.colors.background else Theme.colors.text
		b.Text = `{CATEGORY_ICON[cat] or ""}  {t("build.cat." .. cat)}`
	end
	for index, swatch in swatches do
		local on = index == styleColor
		local stroke = swatch:FindFirstChildOfClass("UIStroke")
		if stroke then
			stroke.Transparency = if on then 0 else 0.7
			stroke.Thickness = if on then 3 else 1
			stroke.Color = if on then Color3.new(1, 1, 1) else GOLD
		end
	end
	defaultButton.Text = t("build.default")
	defaultButton.BackgroundColor3 = if styleColor == nil then GOLD else Theme.colors.panelLight
	defaultButton.TextColor3 = if styleColor == nil
		then Theme.colors.background
		else Theme.colors.text
	local matName = styleMaterial and Build.MATERIALS[styleMaterial]
	local label = if matName then t("material." .. matName) else t("build.default")
	for _, f in Build.FINISHES do
		if f.c == styleColor and f.m == styleMaterial then
			label = t("finish." .. f.id)
		end
	end
	materialButton.Text = `🎨 {t("build.finishes")}: {label}`
end

function BuildController.refresh()
	renderSwatches()
	if not gui then
		return
	end
	local state = ClientState.get()
	local e = state and state.estate
	local top = e and e.topFloor or 0
	titleLabel.Text = t("build.mode")
	floorLabel.Text = t("build.floor", { n = floor + 1 })
	floorUp.AutoButtonColor = floor < top
	floorUp.BackgroundTransparency = if floor < top then 0 else 0.6
	floorDown.BackgroundTransparency = if floor > 0 then 0 else 0.6
	cashLabel.Text = money(state and state.personalCash or 0)
	countLabel.Text = if e then t("build.items", { count = e.itemCount, max = e.maxItems }) else ""
	exitButton.Text = t("build.exit")
	placeButton.Text = t("build.place")
	local searchRow = tabsFrame and tabsFrame:FindFirstChild("SearchRow")
	local searchBox = searchRow and searchRow:FindFirstChild("Search") :: TextBox?
	if searchBox then
		searchBox.PlaceholderText = t("build.search")
	end
	for _, name in { "Undo", "Redo" } do
		local topBar = gui:FindFirstChild("Top")
		local b = topBar and topBar:FindFirstChild(name) :: TextButton?
		if b then
			b.Text = t(if name == "Undo" then "build.undo" else "build.redo")
		end
	end
	hintLabel.Text = if carrying
		then t("build.moveCarry")
		elseif tool == "sell" then t("build.sellMode")
		elseif tool == "paint" then t("build.paintMode")
		elseif tool == "move" then t("build.moveMode")
		elseif tool == "copy" then t("build.copyMode")
		elseif not selected then t("build.pickItem")
		elseif isTouch then t("build.hintTouch")
		else t("build.hintPC")
	refreshTools()
	refreshCards()
	refreshDetail()
	drawGrid()
end

function setTool(newTool: Tool)
	if newTool ~= "move" then
		clearSelection()
		multiSelect = false
	end
	tool = newTool
	refreshMulti()
	carrying = nil
	setHovered(nil)
	applyFloorFade()
	if tool == "place" then
		makeGhost()
	else
		clearGhost()
	end
	BuildController.refresh()
end

local function setFloor(newFloor: number)
	local state = ClientState.get()
	local top = state and state.estate and state.estate.topFloor or 0
	local before = floor
	floor = math.clamp(newFloor, 0, top)
	if floor == before then
		return
	end
	BuildCamera.setFocusHeight(floorY())
	lastSignature = ""
	applyFloorFade()
	BuildController.refresh()
end

local function rotate()
	rotation = (rotation + 1) % 4
	lastSignature = ""
	updateGhost()
end

-- ------------------------------------------------------------------ interface: montagem

local function buildTopBar()
	local top = frame(gui, "Top", Theme.colors.background, 0.08)
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 8)
	top.Size = UDim2.fromOffset(620, 48)
	Theme.corner(top, 14)
	Theme.stroke(top)
	titleLabel = Theme.label(top, "Title", 16, Theme.fonts.title, GOLD)
	titleLabel.Position = UDim2.fromOffset(16, 0)
	titleLabel.Size = UDim2.fromOffset(220, 48)
	titleLabel.TextWrapped = false
	floorLabel = Theme.label(top, "Floor", 15, Theme.fonts.bold)
	floorLabel.Position = UDim2.fromOffset(236, 0)
	floorLabel.Size = UDim2.fromOffset(80, 48)
	floorLabel.TextXAlignment = Enum.TextXAlignment.Center
	local cash = frame(top, "Cash", Theme.colors.panelLight)
	cash.Position = UDim2.fromOffset(322, 8)
	cash.Size = UDim2.fromOffset(150, 32)
	Theme.corner(cash, 16)
	cashLabel = Theme.label(cash, "Value", 15, Theme.fonts.title, Theme.colors.positive)
	cashLabel.Size = UDim2.fromScale(1, 1)
	cashLabel.TextXAlignment = Enum.TextXAlignment.Center
	countLabel = Theme.label(top, "Count", 12, Theme.fonts.bold, Theme.colors.textMuted)
	countLabel.Position = UDim2.fromOffset(478, 0)
	countLabel.Size = UDim2.fromOffset(70, 48)
	countLabel.TextXAlignment = Enum.TextXAlignment.Center
	top.Size = UDim2.fromOffset(880, 48)
	local function historyButton(name: string, icon: string, n: number, action: () -> ())
		local b = Theme.button(top, name, Theme.colors.panelLight)
		b.Position = UDim2.fromOffset(556 + (n - 1) * 62, 6)
		b.Size = UDim2.fromOffset(58, 36)
		b.Text = icon
		b.TextSize = 11
		b.Activated:Connect(function()
			action()
		end)
	end
	historyButton("Undo", t("build.undo"), 1, undo)
	historyButton("Redo", t("build.redo"), 2, redo)
	-- "Selecionar vários" na barra de cima (QA 0ak: no canto de baixo o clique
	-- não chegava ao botão; a barra de cima já recebe Desfazer/Refazer).
	local mb = Theme.button(top, "MultiSelect", Theme.colors.panelLight)
	mb.Position = UDim2.fromOffset(680, 6)
	mb.Size = UDim2.fromOffset(120, 36)
	mb.TextSize = 11
	mb.TextWrapped = true
	mb.Visible = false
	mb.Activated:Connect(function()
		multiSelect = not multiSelect
		devLog("MultiSelect clicado", "multiSelect=", multiSelect)
		refreshMulti()
	end)
	multiButton = mb
	exitButton = Theme.button(top, "Exit", Theme.colors.negative)
	exitButton.AnchorPoint = Vector2.new(1, 0.5)
	exitButton.Position = UDim2.new(1, -6, 0.5, 0)
	exitButton.Size = UDim2.fromOffset(64, 36)
	exitButton.TextSize = 14
	exitButton.Activated:Connect(function()
		Mode.set("play")
	end)
end

local function buildToolRail()
	-- Preso no alto (abaixo da barra do Roblox) e acima do painel do catálogo.
	-- Em telas baixas (celular) vira duas colunas: ver rescale().
	local rail = frame(gui, "Tools", Theme.colors.background, 0.08)
	rail.AnchorPoint = Vector2.new(0, 0)
	rail.Position = UDim2.fromOffset(8, 64)
	rail.Size = UDim2.fromOffset(84, #TOOL_INFO * 70 + 10)
	Theme.corner(rail, 14)
	Theme.stroke(rail)
	Theme.padding(rail, 5)
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.fromOffset(74, 64)
	grid.CellPadding = UDim2.fromOffset(6, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.FillDirection = Enum.FillDirection.Horizontal
	grid.FillDirectionMaxCells = 1
	grid.Parent = rail
	toolRail = rail
	for index, info in TOOL_INFO do
		local b = iconButton(rail, info.id, info.icon, 74, 64)
		b.LayoutOrder = index
		local key = Theme.label(b, "Key", 10, Theme.fonts.bold, Theme.colors.textMuted)
		key.Text = info.key
		key.Position = UDim2.new(1, -16, 0, 2)
		key.Size = UDim2.fromOffset(14, 12)
		key.TextXAlignment = Enum.TextXAlignment.Center
		key.Visible = not isTouch -- sem teclado a letra não diz nada
		toolButtons[info.id] = b
		b.Activated:Connect(function()
			if info.id == "rotate" then
				rotate()
			else
				local id = info.id :: Tool
				setTool(if tool == id and id ~= "place" then "place" else id)
			end
		end)
	end
end

local function buildFloorRail()
	local rail = frame(gui, "Floors", Theme.colors.background, 0.08)
	rail.AnchorPoint = Vector2.new(1, 0.5)
	rail.Position = UDim2.new(1, -8, 0.42, 0)
	rail.Size = UDim2.fromOffset(72, if isTouch then 130 else 164)
	Theme.corner(rail, 14)
	Theme.stroke(rail)
	Theme.padding(rail, 6)
	list(rail, false, 6)
	floorUp = iconButton(rail, "Up", "⬆", 60, 56)
	floorUp.LayoutOrder = 1
	floorUp.Activated:Connect(function()
		setFloor(floor + 1)
	end)
	local label = Theme.label(rail, "FloorN", 12, Theme.fonts.bold, GOLD)
	label.LayoutOrder = 2
	label.Size = UDim2.fromOffset(60, 28)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.Text = "PgUp\nPgDn"
	label.Visible = not isTouch
	floorDown = iconButton(rail, "Down", "⬇", 60, 56)
	floorDown.LayoutOrder = 3
	floorDown.Activated:Connect(function()
		setFloor(floor - 1)
	end)
end

local function buildPanel()
	panel = frame(gui, "Panel", Theme.colors.background, 0.06)
	panel.AnchorPoint = Vector2.new(0.5, 1)
	panel.Position = UDim2.new(0.5, 0, 1, -8)
	panel.Size = UDim2.new(1, -16, 0, PANEL_H)
	Theme.corner(panel, 16)
	Theme.stroke(panel)
	Theme.padding(panel, 8)
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = Vector2.new(1180, PANEL_H)
	limit.Parent = panel

	-- Abas de categoria (coluna da esquerda)
	if isTouch then
		TABS_W = TABS_W_TOUCH
	end
	local rowH = if isTouch then 40 else 24
	tabsFrame = frame(panel, "Tabs", Theme.colors.background, 1)
	tabsFrame.Size = UDim2.new(0, TABS_W, 1, 0)
	list(tabsFrame, false, 3)
	local searchRow = frame(tabsFrame, "SearchRow", Theme.colors.background, 1)
	searchRow.LayoutOrder = 0
	searchRow.Size = UDim2.new(1, 0, 0, rowH)
	local search = Instance.new("TextBox")
	search.Name = "Search"
	search.Size = UDim2.new(1, -(2 * rowH + 8), 1, 0)
	search.BackgroundColor3 = Theme.colors.panel
	search.TextColor3 = Theme.colors.text
	search.PlaceholderColor3 = Theme.colors.textMuted
	search.PlaceholderText = "🔍 " .. t("build.search")
	search.Text = ""
	search.ClearTextOnFocus = false
	search.TextSize = 12
	search.Font = Theme.fonts.body
	search.TextXAlignment = Enum.TextXAlignment.Left
	Theme.corner(search, 6)
	local spad = Instance.new("UIPadding")
	spad.PaddingLeft = UDim.new(0, 6)
	spad.Parent = search
	search.Parent = searchRow
	search:GetPropertyChangedSignal("Text"):Connect(function()
		searchText = string.sub(search.Text, 1, 40)
		buildSearch()
		BuildController.refresh()
	end)
	local cats = frame(tabsFrame, "Categories", Theme.colors.background, 1)
	cats.LayoutOrder = 1
	cats.Size = UDim2.new(1, 0, 1, -(rowH + 3))
	local catGrid = Instance.new("UIGridLayout")
	-- Oito categorias: uma coluna fina no mouse, duas colunas altas no toque.
	catGrid.CellSize = if isTouch then UDim2.new(0.5, -2, 0, 33) else UDim2.new(1, 0, 0, 17)
	catGrid.CellPadding = UDim2.fromOffset(4, 3)
	catGrid.SortOrder = Enum.SortOrder.LayoutOrder
	catGrid.Parent = cats
	for index, cat in Catalog.CATEGORIES do
		local b = Theme.button(cats, cat, Theme.colors.panelLight)
		b.LayoutOrder = index
		b.TextSize = 12
		b.TextXAlignment = Enum.TextXAlignment.Left
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 8)
		pad.Parent = b
		b.Activated:Connect(function()
			category = cat
			showFavorites = false
			showGifts = false
			BuildController.refresh()
		end)
		tabButtons[cat] = b
	end
	-- Favoritos: estrela ao lado da busca (a coluna de abas não tem mais altura).
	local favTab = Theme.button(searchRow, "Favorites", Theme.colors.panelLight)
	favTab.AnchorPoint = Vector2.new(1, 0)
	favTab.Position = UDim2.fromScale(1, 0)
	favTab.Size = UDim2.fromOffset(rowH, rowH)
	favTab.TextSize = 14
	favTab.Text = "★"
	favTab.Activated:Connect(function()
		showFavorites = not showFavorites
		showGifts = false
		BuildController.refresh()
	end)
	local giftTab = Theme.button(searchRow, "Gifts", Theme.colors.panelLight)
	giftTab.AnchorPoint = Vector2.new(1, 0)
	giftTab.Position = UDim2.new(1, -(rowH + 3), 0, 0)
	giftTab.Size = UDim2.fromOffset(rowH, rowH)
	giftTab.TextSize = 14
	giftTab.Text = "🎁"
	giftTab.Activated:Connect(function()
		showGifts = not showGifts
		showFavorites = false
		BuildController.refresh()
	end)
	sideTabs = { fav = favTab, gift = giftTab }

	-- Cartões (meio)
	itemsHolder = frame(panel, "Items", Theme.colors.background, 1)
	itemsHolder.Position = UDim2.fromOffset(TABS_W + 8, 0)
	itemsHolder.Size = UDim2.new(1, -(TABS_W + DETAIL_W + 16), 1, -22)
	hintLabel = Theme.label(panel, "Hint", 12, Theme.fonts.body, Theme.colors.textMuted)
	hintLabel.Position = UDim2.new(0, TABS_W + 8, 1, -18)
	hintLabel.Size = UDim2.new(1, -(TABS_W + DETAIL_W + 16), 0, 18)
	hintLabel.TextWrapped = false
	hintLabel.TextTruncate = Enum.TextTruncate.AtEnd

	-- Detalhe do item (direita)
	detail = frame(panel, "Detail", Theme.colors.panel)
	detail.AnchorPoint = Vector2.new(1, 0)
	detail.Position = UDim2.fromScale(1, 0)
	detail.Size = UDim2.new(0, DETAIL_W, 1, 0)
	Theme.corner(detail, 12)
	Theme.padding(detail, 8)
	detailThumb = frame(detail, "ThumbHolder", Theme.colors.panel, 1)
	detailThumb.Size = UDim2.fromOffset(72, 72)
	detailName = Theme.label(detail, "Name", 15, Theme.fonts.title)
	detailName.Position = UDim2.fromOffset(80, 0)
	detailName.Size = UDim2.new(1, -80, 0, 22)
	detailName.TextScaled = true
	detailName.TextWrapped = true
	local nameLimit = Instance.new("UITextSizeConstraint")
	nameLimit.MaxTextSize = 15
	nameLimit.Parent = detailName
	detailPrice = Theme.label(detail, "Price", 14, Theme.fonts.title, Theme.colors.positive)
	detailPrice.Position = UDim2.fromOffset(80, 22)
	detailPrice.Size = UDim2.new(1, -80, 0, 18)
	detailSize = Theme.label(detail, "Size", 11, Theme.fonts.body, Theme.colors.textMuted)
	detailSize.Position = UDim2.fromOffset(80, 40)
	detailSize.Size = UDim2.new(1, -80, 0, 14)
	detailDesc = Theme.label(detail, "Desc", 12, Theme.fonts.body, Theme.colors.textMuted)
	detailDesc.Position = UDim2.fromOffset(80, 54)
	detailDesc.Size = UDim2.new(1, -80, 0, 34)
	detailDesc.TextYAlignment = Enum.TextYAlignment.Top
	detailDesc.TextScaled = true
	local descLimit = Instance.new("UITextSizeConstraint")
	descLimit.MaxTextSize = 12
	descLimit.Parent = detailDesc

	-- Cores (2 fileiras de 8) e material
	local colors = frame(detail, "Colors", Theme.colors.panel, 1)
	colors.Position = UDim2.fromOffset(0, 88)
	colors.Size = UDim2.new(1, 0, 0, 52)
	local grid = Instance.new("UIGridLayout")
	-- No toque, dez cores maiores; as outras ficam em Acabamentos.
	local quick = if isTouch then 10 else 16
	grid.CellSize = if isTouch then UDim2.fromOffset(46, 24) else UDim2.fromOffset(26, 24)
	grid.CellPadding = UDim2.fromOffset(4, 4)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = colors
	for index, rgb in Build.PALETTE do
		if index > quick then
			break -- as demais cores ficam no painel 🎨 (2 fileiras cabem aqui)
		end
		local s = Instance.new("TextButton")
		s.Name = `Color{index}`
		s.LayoutOrder = index
		s.Text = ""
		s.AutoButtonColor = true
		s.BackgroundColor3 = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		Theme.corner(s, 6)
		Theme.stroke(s, GOLD, 1)
		s.Parent = colors
		s.Activated:Connect(function()
			styleColor = index
			if tool ~= "paint" and tool ~= "place" then
				setTool("paint")
			else
				makeGhost()
				refreshTools()
			end
		end)
		swatches[index] = s
	end
	defaultButton = Theme.button(detail, "Default", Theme.colors.panelLight)
	defaultButton.Position = UDim2.new(0, 0, 1, -28)
	defaultButton.Size = UDim2.fromOffset(72, 28)
	defaultButton.TextSize = 12
	defaultButton.Activated:Connect(function()
		styleColor = nil
		styleMaterial = nil
		makeGhost()
		refreshTools()
	end)
	materialButton = Theme.button(detail, "Material", Theme.colors.panelLight)
	materialButton.Position = UDim2.new(0, 78, 1, -28)
	materialButton.Size = UDim2.new(1, -78, 0, 28)
	materialButton.TextSize = 12
	materialButton.Activated:Connect(function()
		-- Montado ao abrir: aí o idioma do jogador já chegou. Se o idioma
		-- mudou desde a montagem, monta de novo.
		if finishPanel and finishLocale ~= ClientState.locale() then
			finishPanel:Destroy()
			finishPanel = nil
		end
		if not finishPanel then
			buildFinishPanel()
			finishLocale = ClientState.locale()
		end
		local fp = finishPanel :: Frame
		fp.Visible = not fp.Visible
	end)
end

-- Painel de acabamentos: prontos (cor + material com nome), materiais e mais cores.
function buildFinishPanel()
	local fp = frame(gui, "Finishes", Theme.colors.background, 0.04)
	finishPanel = fp
	fp.AnchorPoint = Vector2.new(1, 1)
	fp.Position = UDim2.new(1, -12, 1, -(PANEL_H + 20))
	-- Tela baixa: a altura para abaixo da barra do topo (o Sair fica livre).
	local room = Workspace.CurrentCamera.ViewportSize.Y / uiScale.Scale - PANEL_H - 20 - 64
	fp.Size = UDim2.fromOffset(330, math.clamp(room, 180, 300))
	fp.Visible = false
	Theme.corner(fp, 14)
	Theme.stroke(fp)
	-- No toque tudo fica mais alto; a lista já rola.
	local head = if isTouch then 40 else 24
	local cell = if isTouch then 40 else 28
	local title = Theme.label(fp, "Title", 15, Theme.fonts.title, GOLD)
	title.Position = UDim2.fromOffset(12, 6)
	title.Size = UDim2.new(1, -60, 0, 22)
	title.Text = t("build.finishes")
	local close = Theme.button(fp, "Close", Theme.colors.panelLight)
	close.AnchorPoint = Vector2.new(1, 0)
	close.Position = UDim2.new(1, -6, 0, 6)
	close.Size = if isTouch then UDim2.fromOffset(44, 40) else UDim2.fromOffset(28, 24)
	close.Text = "X"
	close.Activated:Connect(function()
		fp.Visible = false
	end)
	local channel = Theme.button(fp, "Channel", Theme.colors.panelLight)
	channel.Position = UDim2.new(1, if isTouch then -184 else -170, 0, 6)
	channel.Size = UDim2.fromOffset(128, head)
	channel.TextSize = 11
	local function channelText()
		channel.Text = if paintChannel == "accent"
			then t("build.paintAccent")
			else t("build.paintMain")
		channel.BackgroundColor3 = if paintChannel == "accent"
			then GOLD
			else Theme.colors.panelLight
		channel.TextColor3 = if paintChannel == "accent"
			then Theme.colors.background
			else Theme.colors.text
	end
	channelText()
	channel.Activated:Connect(function()
		paintChannel = if paintChannel == "accent" then "main" else "accent"
		channelText()
		if tool ~= "paint" then
			setTool("paint")
		end
	end)
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "List"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.Position = UDim2.fromOffset(8, head + 10)
	scroll.Size = UDim2.new(1, -16, 1, -(head + 18))
	scroll.ScrollBarThickness = 6
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.CanvasSize = UDim2.new()
	scroll.Parent = fp
	list(scroll, false, 6)
	local order = 0
	local function apply(c: number?, m: number?)
		if c ~= nil then
			styleColor = c
		end
		if m ~= nil then
			styleMaterial = m
		end
		if tool ~= "paint" and tool ~= "place" then
			setTool("paint")
		else
			makeGhost()
			refreshTools()
		end
	end
	local function section(key: string)
		order += 1
		local l = Theme.label(scroll, key, 12, Theme.fonts.bold, Theme.colors.textMuted)
		l.LayoutOrder = order
		l.Size = UDim2.new(1, 0, 0, 16)
		l.Text = t(key)
		order += 1
		local g = frame(scroll, key .. "Grid", Theme.colors.background, 1)
		g.LayoutOrder = order
		g.Size = UDim2.fromScale(1, 0)
		g.AutomaticSize = Enum.AutomaticSize.Y
		local grid = Instance.new("UIGridLayout")
		grid.CellPadding = UDim2.fromOffset(4, 4)
		grid.SortOrder = Enum.SortOrder.LayoutOrder
		grid.Parent = g
		return g, grid
	end
	local function chip(
		parent: Instance,
		index: number,
		rgb: { number },
		text: string,
		onPick: () -> ()
	)
		local b = Instance.new("TextButton")
		b.LayoutOrder = index
		b.AutoButtonColor = true
		b.BackgroundColor3 = Theme.colors.panelLight
		b.Text = ""
		Theme.corner(b, 6)
		b.Parent = parent
		local sw = frame(b, "Swatch", Color3.fromRGB(rgb[1], rgb[2], rgb[3]))
		sw.Position = UDim2.fromOffset(4, 4)
		sw.Size = UDim2.new(0, 20, 1, -8)
		Theme.corner(sw, 4)
		local l = Theme.label(b, "Name", 11, Theme.fonts.body, Theme.colors.text)
		l.Position = UDim2.fromOffset(28, 0)
		l.Size = UDim2.new(1, -30, 1, 0)
		l.TextXAlignment = Enum.TextXAlignment.Left
		l.TextTruncate = Enum.TextTruncate.AtEnd
		l.TextWrapped = false
		l.Text = text
		b.Activated:Connect(function()
			onPick()
		end)
	end
	-- Conta-gotas + salvar a cor atual + "Minhas cores" (settings.sw).
	order += 1
	local tools = frame(scroll, "SwatchTools", Theme.colors.background, 1)
	tools.LayoutOrder = order
	tools.Size = UDim2.new(1, 0, 0, cell)
	local pick = Theme.button(tools, "Pick", Theme.colors.panelLight)
	pick.Size = UDim2.new(0.5, -2, 1, 0)
	pick.TextSize = 11
	pick.Text = t("build.eyedropper")
	pick.Activated:Connect(function()
		devLog("Conta-gotas clicado", "tool=", tool)
		pickNext = true
		if tool ~= "paint" then
			setTool("paint")
		end
		pick.BackgroundColor3 = GOLD
		task.delay(0.4, function()
			pick.BackgroundColor3 = Theme.colors.panelLight
		end)
	end)
	local save = Theme.button(tools, "Save", Theme.colors.panelLight)
	save.Position = UDim2.new(0.5, 2, 0, 0)
	save.Size = UDim2.new(0.5, -2, 1, 0)
	save.TextSize = 11
	save.Text = t("build.saveSwatch")
	save.Activated:Connect(function()
		devLog("Salvar cor clicado", "cor=", styleColor, "material=", styleMaterial)
		if styleColor ~= nil then
			Net.fire("SaveSwatch", styleColor, styleMaterial)
		end
	end)
	local mine, mineGrid = section("build.mySwatches")
	lastSwatches = "-" -- painel novo: desenha as cores salvas de novo
	mineGrid.CellSize = UDim2.fromOffset(cell + 6, cell)
	renderSwatches = function()
		local state = ClientState.get()
		local sw = state and state.swatches or {}
		local sig = ""
		for _, v in sw do
			sig ..= v.c .. ":" .. (v.m or 0) .. ","
		end
		if sig == lastSwatches then
			return
		end
		lastSwatches = sig
		devLog("Minhas cores no estado:", #sw)
		for _, ch in mine:GetChildren() do
			if ch:IsA("GuiButton") then
				ch:Destroy()
			end
		end
		for i, v in sw do
			local rgb = Build.PALETTE[v.c]
			if rgb then
				local b = Instance.new("TextButton")
				b.LayoutOrder = i
				b.Text = ""
				b.BackgroundColor3 = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
				Theme.corner(b, 4)
				Theme.stroke(b, GOLD, 1)
				b.Parent = mine
				-- Toque aplica; botão direito/segurar remove.
				b.Activated:Connect(function()
					apply(v.c, v.m)
				end)
				b.MouseButton2Click:Connect(function()
					Net.fire("RemoveSwatch", i)
				end)
				b.TouchLongPress:Connect(function(_, phase)
					if phase == Enum.UserInputState.Begin then
						Net.fire("RemoveSwatch", i)
					end
				end)
			end
		end
	end
	renderSwatches()
	local ready, readyGrid = section("build.finishesReady")
	readyGrid.CellSize = UDim2.new(0.5, -2, 0, cell)
	for i, f in Build.FINISHES do
		chip(ready, i, Build.PALETTE[f.c], t("finish." .. f.id), function()
			apply(f.c, f.m)
		end)
	end
	local mats, matsGrid = section("build.finishesMaterials")
	matsGrid.CellSize = UDim2.new(0.5, -2, 0, cell)
	for i, name in Build.MATERIALS do
		chip(mats, i, { 150, 156, 168 }, t("material." .. name), function()
			apply(nil, i)
		end)
	end
	local cols, colsGrid = section("build.finishesColors")
	colsGrid.CellSize = if isTouch then UDim2.fromOffset(46, 40) else UDim2.fromOffset(26, 24)
	for i, rgb in Build.PALETTE do
		local s = Instance.new("TextButton")
		s.LayoutOrder = i
		s.Text = ""
		s.BackgroundColor3 = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		Theme.corner(s, 6)
		Theme.stroke(s, GOLD, 1)
		s.Parent = cols
		s.Activated:Connect(function()
			apply(i, nil)
		end)
	end
end

-- Escala toda a tela para caber em qualquer resolução (celular a monitor).
local function rescale()
	local size = Workspace.CurrentCamera.ViewportSize
	local k = math.min(size.X / 1280, size.Y / 760)
	local touch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	uiScale.Scale = math.clamp(k, if touch then 0.72 else 0.5, 1.15)
	-- Em telas estreitas o detalhe some e os cartões ganham espaço.
	local narrow = size.X / uiScale.Scale < 980
	detail.Visible = not narrow
	local right = if narrow then 0 else DETAIL_W + 8
	itemsHolder.Size = UDim2.new(1, -(TABS_W + 8 + right), 1, -22)
	hintLabel.Size = UDim2.new(1, -(TABS_W + 8 + right), 0, 18)
	-- Ferramentas: uma coluna se couber entre o topo e o painel; senão, duas
	-- ou três colunas, para nunca ficarem embaixo do catálogo.
	local free = size.Y / uiScale.Scale - 64 - PANEL_H - 24
	local n = #TOOL_INFO
	local cols = 1
	while cols < 3 and math.ceil(n / cols) * 70 + 10 > free do
		cols += 1
	end
	local rows = math.ceil(n / cols)
	local grid = toolRail:FindFirstChildOfClass("UIGridLayout")
	if grid then
		grid.FillDirectionMaxCells = cols
	end
	toolRail.Size = UDim2.fromOffset(cols * 80 + 4, rows * 70 + 10)
end

local function buildGui(parent: Instance)
	isTouch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	gui = Instance.new("ScreenGui")
	gui.Name = "EmpireBuild"
	gui.ResetOnSpawn = false
	gui.Enabled = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = parent
	uiScale = Instance.new("UIScale")
	uiScale.Parent = gui

	buildTopBar()
	buildToolRail()
	buildFloorRail()
	buildPanel()

	-- Retângulo de seleção (Shift+arrastar) e setas do grupo (celular).
	-- Fica numa tela à parte, sem UIScale, porque usa pixels da tela.
	local overlay = Instance.new("ScreenGui")
	overlay.Name = "EmpireBuildSelect"
	overlay.ResetOnSpawn = false
	overlay.IgnoreGuiInset = false
	overlay.Parent = parent
	local box = Instance.new("Frame")
	box.Name = "SelectBox"
	box.BackgroundColor3 = BLUE
	box.BackgroundTransparency = 0.8
	box.BorderSizePixel = 0
	box.Visible = false
	Theme.stroke(box, BLUE, 2)
	box.Parent = overlay
	boxFrame = box
	local pad = frame(gui, "Nudge", Theme.colors.background, 0.1)
	pad.AnchorPoint = Vector2.new(1, 1)
	pad.Position = UDim2.new(1, -96, 1, -(PANEL_H + 20))
	pad.Size = UDim2.fromOffset(132, 132)
	pad.Visible = false
	Theme.corner(pad, 14)
	for _, d in
		{
			{ "↑", 0, 1, 44, 2 },
			{ "↓", 0, -1, 44, 86 },
			{ "←", -1, 0, 2, 44 },
			{ "→", 1, 0, 86, 44 },
		}
	do
		local b = Theme.button(pad, d[1] :: string, Theme.colors.panelLight)
		b.Position = UDim2.fromOffset(d[4] :: number, d[5] :: number)
		b.Size = UDim2.fromOffset(44, 44)
		b.Text = d[1] :: string
		b.TextSize = 22
		local dir = Vector2.new(d[2] :: number, d[3] :: number)
		b.Activated:Connect(function()
			nudge(dir)
		end)
	end
	-- Centro do direcional: copiar o grupo selecionado (tecla V).
	local copyButton = Theme.button(pad, "Copy", Theme.colors.action)
	copyButton.Position = UDim2.fromOffset(44, 44)
	copyButton.Size = UDim2.fromOffset(44, 44)
	copyButton.TextScaled = true
	copyButton.Text = Strings.get("build.copyGroup", ClientState.locale())
	copyButton.Activated:Connect(copySelection)
	nudgePad = pad
	refreshMulti()

	-- Botão grande de confirmar (celular)
	placeButton = Theme.button(gui, "PlaceNow", Theme.colors.action)
	placeButton.AnchorPoint = Vector2.new(0.5, 1)
	placeButton.Position = UDim2.new(0.5, 0, 1, -(PANEL_H + 20))
	placeButton.Size = UDim2.fromOffset(160, 52)
	placeButton.TextSize = 20
	placeButton.Visible = false
	placeButton.Activated:Connect(placeNow)

	-- Aviso de área de acesso bloqueada (faixa vermelha no chão).
	local hint = Theme.label(gui, "AccessHint", 16, Theme.fonts.bold, Theme.colors.negative)
	hint.AnchorPoint = Vector2.new(0.5, 1)
	hint.Position = UDim2.new(0.5, 0, 1, -(PANEL_H + 80))
	-- Altura automática: mensagens longas quebram linha em vez de cortar.
	hint.Size = UDim2.fromOffset(520, 0)
	hint.AutomaticSize = Enum.AutomaticSize.Y
	hint.TextWrapped = true
	Theme.padding(hint, 6)
	hint.BackgroundColor3 = Theme.colors.background
	hint.BackgroundTransparency = 0.2
	hint.TextXAlignment = Enum.TextXAlignment.Center
	hint.Visible = false
	Theme.corner(hint, 8)
	zoneHint = hint

	rescale()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end

-- ------------------------------------------------------------------ entrar / sair

local function enter()
	local spec = Territory.spec()
	if not spec then
		Mode.set("play")
		return
	end
	isTouch = UserInputService.TouchEnabled and not UserInputService.MouseEnabled
	-- Avisos "Repor (E)" etc. não aparecem enquanto se constrói.
	ProximityPromptService.Enabled = false
	local state = ClientState.get()
	local top = state and state.estate and state.estate.topFloor or 0
	floor = math.clamp(floor, 0, top)
	gui.Enabled = true
	rescale()
	local half = City.TERRITORY / 2
	-- Começa olhando para onde o personagem está, se estiver no terreno.
	local character = Players.LocalPlayer.Character
	local at = character and character:GetPivot().Position
	local inside = at and math.abs(at.X - spec.x) <= half and math.abs(at.Z - spec.z) <= half
	local start = if at and inside then at else Vector3.new(spec.x, 0, spec.z)
	BuildCamera.enter(Vector3.new(start.X, floorY(), start.Z), {
		minX = spec.x - half,
		maxX = spec.x + half,
		minZ = spec.z - half,
		maxZ = spec.z + half,
	}, 70, 35)
	tool = "place"
	carrying = nil
	makeGhost()
	applyFloorFade()

	-- Toque curto (celular): dedo que desceu, onde, e quantos estão na tela.
	local TAP_SLOP = 14 -- pixels
	local touches = 0
	local tapInput: InputObject? = nil
	local tapAt = Vector2.zero

	table.insert(
		connections,
		RunService.RenderStepped:Connect(function()
			if not isTouch then
				pointer = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
			end
			if tool == "place" or carrying then
				local before = ghostCell
				updateGhost()
				local item = currentItem()
				if
					dragging
					and not carrying
					and item
					and DRAG_SHAPES[item.shape]
					and ghostCell
					and before
					and (before.x ~= ghostCell.x or before.z ~= ghostCell.z)
				then
					if item.layer == "floor" and dragStart then
						fillRect(dragStart, ghostCell)
					else
						fillDrag(before, ghostCell)
					end
				end
			elseif pointer then
				setHovered(itemUnder(pointer))
				if boxStart and boxFrame then
					local a, b = boxStart :: Vector2, pointer :: Vector2
					boxFrame.Visible = true
					boxFrame.Position = UDim2.fromOffset(math.min(a.X, b.X), math.min(a.Y, b.Y))
					boxFrame.Size = UDim2.fromOffset(math.abs(a.X - b.X), math.abs(a.Y - b.Y))
				end
				-- Pincel: segurar e arrastar pinta ou vende várias peças seguidas.
				if dragging and (tool == "paint" or tool == "sell") and hovered then
					local pid = hovered:GetAttribute("Pid")
					if type(pid) == "string" and not brushed[pid] then
						brushed[pid] = true
						actOnHovered()
					end
				end
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputBegan:Connect(function(input, processed)
			if UserInputService:GetFocusedTextBox() then
				return
			end
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				local cs = ClientState.get()
				if cs and cs.devTools then
					local under = Players.LocalPlayer.PlayerGui:GetGuiObjectsAtPosition(
						input.Position.X,
						input.Position.Y
					)
					local names = {}
					for k = 1, math.min(4, #under) do
						table.insert(names, under[k]:GetFullName())
					end
					devLog(
						"clique",
						"processed=",
						processed,
						"tool=",
						tool,
						table.concat(names, " | ")
					)
				end
				if processed then
					return
				end
				if tool == "place" or carrying then
					dragging = true
					table.clear(placedThisDrag)
					dragStart = if ghostCell then { x = ghostCell.x, z = ghostCell.z } else nil
					if ghostCell then
						placedThisDrag[`{ghostCell.x},{ghostCell.z}`] = true
					end
					placeNow()
				elseif
					tool == "move"
					and (
						multiSelect
						or UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
						or UserInputService:IsKeyDown(Enum.KeyCode.RightShift)
					)
				then
					local pid = hovered and hovered:GetAttribute("Pid")
					if type(pid) == "string" then
						toggleSelect(pid)
					elseif pointer then
						boxStart = pointer
					end
				else
					table.clear(brushed)
					local pid = hovered and hovered:GetAttribute("Pid")
					if type(pid) == "string" then
						brushed[pid] = true
					end
					dragging = tool == "paint" or tool == "sell"
					actOnHovered()
				end
			elseif input.UserInputType == Enum.UserInputType.Touch then
				-- Só o toque curto age (ver InputEnded): arrastar um dedo gira a
				-- câmera e não pode vender, pintar nem mudar o fantasma.
				touches += 1
				tapInput = if processed or touches > 1 then nil else input
				tapAt = Vector2.new(input.Position.X, input.Position.Y)
			elseif
				input.KeyCode == Enum.KeyCode.Z
				and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
			then
				if UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) then
					redo()
				else
					undo()
				end
			elseif
				input.KeyCode == Enum.KeyCode.Y
				and UserInputService:IsKeyDown(Enum.KeyCode.LeftControl)
			then
				redo()
			elseif input.KeyCode == Enum.KeyCode.R then
				rotate()
			elseif input.KeyCode == Enum.KeyCode.One then
				setTool("place")
			elseif input.KeyCode == Enum.KeyCode.M then
				setTool(if tool == "move" then "place" else "move")
			elseif input.KeyCode == Enum.KeyCode.F then
				setTool(if tool == "copy" then "place" else "copy")
			elseif input.KeyCode == Enum.KeyCode.X then
				setTool(if tool == "sell" then "place" else "sell")
			elseif input.KeyCode == Enum.KeyCode.C then
				setTool(if tool == "paint" then "place" else "paint")
			elseif input.KeyCode == Enum.KeyCode.PageUp then
				setFloor(floor + 1)
			elseif input.KeyCode == Enum.KeyCode.PageDown then
				setFloor(floor - 1)
			elseif input.KeyCode == Enum.KeyCode.Escape then
				cancelCarry()
				clearSelection()
			elseif next(selection) and input.KeyCode == Enum.KeyCode.V then
				copySelection()
			elseif next(selection) and input.KeyCode == Enum.KeyCode.Up then
				nudge(Vector2.new(0, 1))
			elseif next(selection) and input.KeyCode == Enum.KeyCode.Down then
				nudge(Vector2.new(0, -1))
			elseif next(selection) and input.KeyCode == Enum.KeyCode.Left then
				nudge(Vector2.new(-1, 0))
			elseif next(selection) and input.KeyCode == Enum.KeyCode.Right then
				nudge(Vector2.new(1, 0))
			end
		end)
	)
	table.insert(
		connections,
		UserInputService.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseButton1 then
				dragging = false
				if boxStart and pointer then
					selectBox(boxStart, pointer)
				end
				boxStart = nil
				if boxFrame then
					boxFrame.Visible = false
				end
			elseif input.UserInputType == Enum.UserInputType.Touch then
				touches = math.max(touches - 1, 0)
				local up = Vector2.new(input.Position.X, input.Position.Y)
				if tapInput ~= input or (up - tapAt).Magnitude >= TAP_SLOP then
					return
				end
				tapInput = nil
				pointer = up
				if tool ~= "place" and not carrying then
					setHovered(itemUnder(up))
					local pid = hovered and hovered:GetAttribute("Pid")
					if tool == "move" and multiSelect then
						if type(pid) == "string" then
							toggleSelect(pid)
						end
					else
						actOnHovered()
					end
				end
			end
		end)
	)
	-- Itens novos (do servidor) também respeitam o andar escondido.
	local items = Territory.items()
	if items then
		table.insert(
			connections,
			items.ChildAdded:Connect(function(child)
				task.defer(applyFloorFade)
				local pid = child:GetAttribute("Pid")
				if type(pid) == "string" and selection[pid] then
					task.defer(highlightPid, pid)
				end
			end)
		)
	end
	BuildController.refresh()
end

local function exit()
	ProximityPromptService.Enabled = true
	clearSelection()
	boxStart = nil
	if finishPanel then
		finishPanel.Visible = false
	end
	for _, c in connections do
		c:Disconnect()
	end
	table.clear(connections)
	carrying = nil
	clearGhost()
	setHovered(nil)
	clearGrid()
	applyFloorFade(true)
	dragging = false
	pointer = nil
	placeButton.Visible = false
	if gui then
		gui.Enabled = false
	end
	if Mode.get() ~= "expand" then
		BuildCamera.exit()
	end
end

-- Abre o Construir olhando para uma peça, no andar dela (Diagnóstico).
function BuildController.focusOn(pid: string)
	local entry = Territory.layout()[pid]
	local item = entry and Catalog.get(entry.i)
	if not entry or not item then
		return
	end
	Mode.set("build")
	setTool("move") -- nada de comprar sem querer no primeiro toque
	setFloor(entry.f or 0)
	local cf = Territory.itemCFrame(item, entry.x, entry.z, entry.f or 0, entry.r)
	if cf then
		BuildCamera.lookAt(cf.Position, 60)
	end
end

function BuildController.init()
	buildGui(Players.LocalPlayer:WaitForChild("PlayerGui"))
end

function BuildController.start()
	Mode.subscribe(function(mode, previous)
		if mode == "build" then
			enter()
		elseif previous == "build" then
			exit()
		end
	end)
	ClientState.subscribe(function()
		if Mode.get() == "build" then
			BuildController.refresh()
		end
	end)
end

return BuildController
