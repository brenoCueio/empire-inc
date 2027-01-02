--!strict
--[[
	ParkingGuide: holograma da vaga no modo Construir. Mostra, junto do
	fantasma, os blocos de asfalto da manobra (amarelo = livre, vermelho = falta
	asfalto ou há obstáculo), o carro estacionado, as setas de entrada e saída
	e o caminho até a rua (azul). Só desenha: quem decide é o servidor, com a
	mesma regra (Logic/Parking).

	As peças são criadas uma vez e reposicionadas; acompanham giro e andar.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Infra = require(ReplicatedStorage.Shared.Config.Infra)
local Ramps = require(ReplicatedStorage.Shared.Config.Ramps)
local BuildLogic = require(ReplicatedStorage.Shared.Logic.BuildLogic)
local Parking = require(ReplicatedStorage.Shared.Logic.Parking)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local ClientState = require(script.Parent.Parent.ClientState)
local Territory = require(script.Parent.Parent.Territory)

local ParkingGuide = {}

local YELLOW = Color3.fromRGB(250, 205, 50)
local RED = Color3.fromRGB(240, 80, 80)
local BLUE = Color3.fromRGB(90, 170, 255)
local WHITE = Color3.new(1, 1, 1)
local PREVIEW = "preview"

local folder: Folder? = nil
local pool: { BasePart } = {}
local used = 0

local function take(size: Vector3, cf: CFrame, color: Color3, alpha: number): BasePart
	used += 1
	local p = pool[used]
	if not p then
		p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		pool[used] = p
	end
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Transparency = alpha
	p.Parent = folder
	return p
end

local function hideFrom(n: number)
	for i = n, #pool do
		pool[i].Parent = nil
	end
end

-- Uma placa só com as duas setas, criada junto com o guia.
local label: BasePart? = nil
local function arrows(cf: CFrame, width: number)
	local p = label
	if not p then
		local new = Instance.new("Part")
		new.Anchored = true
		new.CanCollide = false
		new.CanQuery = false
		new.CanTouch = false
		new.CastShadow = false
		new.Transparency = 1
		-- Na face de cima, o alto do texto aponta para o -X da peça.
		new.Size = Vector3.new(4, 0.1, width)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Top
		gui.CanvasSize = Vector2.new(300, 100)
		gui.LightInfluence = 0
		for i, role in { "enter", "exit" } do
			local text = Instance.new("TextLabel")
			text.Name = role
			text.BackgroundTransparency = 1
			text.Size = UDim2.fromScale(0.5, 1)
			text.Position = UDim2.fromScale((i - 1) / 2, 0)
			text.TextColor3 = WHITE
			text.TextStrokeTransparency = 0.4
			text.TextScaled = true
			text.Font = Enum.Font.GothamBold
			text.Parent = gui
		end
		gui.Parent = new
		label, p = new, new
	end
	local gui = (p :: BasePart):FindFirstChildOfClass("SurfaceGui") :: SurfaceGui
	local locale = ClientState.locale()
	local enter = gui:FindFirstChild("enter") :: TextLabel
	local exit = gui:FindFirstChild("exit") :: TextLabel
	enter.Text = `▲ {Strings.get("build.parking.enter", locale)}`
	exit.Text = `▼ {Strings.get("build.parking.exit", locale)}`
	(p :: BasePart).CFrame = cf;
	(p :: BasePart).Parent = folder
end

function ParkingGuide.handles(itemId: string): boolean
	return Infra.stop(itemId) ~= nil or Ramps.ITEMS[itemId] ~= nil
end

function ParkingGuide.clear()
	if used == 0 then
		return
	end
	hideFrom(1)
	used = 0
	if label then
		label.Parent = nil
	end
	if folder then
		folder.Parent = nil
	end
end

-- Redesenha para a posição pedida. Devolve se a vaga ficaria ligada à rua
-- (true também quando ela nem pode ser colocada: o motivo já é outro).
function ParkingGuide.update(
	item: any,
	x: number,
	z: number,
	f: number,
	r: number,
	movingPid: string?
): boolean
	local home = folder
	if not home then
		home = Instance.new("Folder")
		home.Name = "EmpireParkingGuide"
		folder = home
	end
	home.Parent = Workspace.CurrentCamera
	used = 0

	local layout = Territory.layout()
	if movingPid then
		layout[movingPid] = nil
	end
	local cell = Estate.CELL
	local y = Territory.SURFACE_Y + f * Estate.FLOOR_HEIGHT
	local size = Estate.gridCells()
	local function at(cx: number, cz: number, dy: number): CFrame
		return Territory.frameAt((cx + 0.5) * cell, (cz + 0.5) * cell, y + dy) or CFrame.new()
	end

	if Ramps.ITEMS[item.id] then
		-- Rampa: os blocos de asfalto de cada boca, embaixo e em cima.
		local entry = { i = item.id, x = x, z = z, f = f, r = r, t = 0 }
		local ready = true
		for _, c in Parking.rampCells(layout, Catalog, BuildLogic, size, entry) do
			ready = ready and c.ok
			take(
				Vector3.new(cell - 0.3, 0.12, cell - 0.3),
				at(c.x, c.z, 0.34 + (c.f - f) * Estate.FLOOR_HEIGHT),
				if c.ok then YELLOW else RED,
				0.55
			)
		end
		if label then
			label.Parent = nil
		end
		hideFrom(used + 1)
		return ready
	end

	local why = Parking.check(layout, Catalog, BuildLogic, size, item.id, x, z, f, r)
	local free = Parking.freeCells(layout, Catalog, BuildLogic, size, item.id, x, z, f, r)
	for _, c in free do
		take(
			Vector3.new(cell - 0.3, 0.12, cell - 0.3),
			at(c.x, c.z, 0.34),
			if c.ok then YELLOW else RED,
			0.55
		)
	end

	local base = Territory.itemCFrame(item, x, z, f, r)
	if base then
		local spec = Infra.VEHICLES[(Infra.stop(item.id) :: any).vehicle]
		take(
			Vector3.new(spec.w, 3.4, spec.l),
			base * CFrame.new(0, 2, 0),
			if why then RED else BLUE,
			0.75
		)
		local depth = item.d * cell
		-- Alto do texto para o fundo da vaga: a seta de entrada aponta para ela.
		arrows(
			base * CFrame.new(0, 0.5, -depth / 2 - 1.5 * cell) * CFrame.Angles(0, math.pi / 2, 0),
			item.w * cell - 1
		)
	end

	local linked = true
	if not why then
		layout[PREVIEW] = { i = item.id, x = x, z = z, f = f, r = r, t = 0 }
		local state = Parking.survey(layout, Catalog, BuildLogic, size)[PREVIEW]
		linked = state.ok
		local route = state.route
		if route then
			-- Traço no meio da pista, um por célula (menos dentro da vaga).
			for i = 1, #route - 2 do
				local p, q = route[i], route[i + 1]
				-- A altura vem da rota: o traço sobe junto com a rampa.
				local base0 = 0.42 - f * Estate.FLOOR_HEIGHT
				local a = at(p.x, p.z, base0 + (p.y or 0)).Position
				local b = at(q.x, q.z, base0 + (q.y or 0)).Position
				local span = (b - a).Magnitude
				if span > 0.5 then
					take(
						Vector3.new(0.7, 0.1, math.min(2.4, span)),
						CFrame.lookAt((a + b) / 2, b),
						BLUE,
						0.2
					)
				end
			end
		end
	end
	hideFrom(used + 1)
	return linked
end

return ParkingGuide
