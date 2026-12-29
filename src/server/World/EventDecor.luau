--!strict
--[[
	EventDecor: enfeites do evento na praça pública. Poucas peças, sem
	colisão nos fios, tudo dentro de City/Event para sair de uma vez.
	Nunca toca em terreno de jogador (EventSpec confere as posições).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ItemModel = require(ReplicatedStorage.Shared.Build.ItemModel)
local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local Events = require(ReplicatedStorage.Shared.Config.Events)

local EventDecor = {}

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
local TOP = City.GROUND_Y + 0.8 -- altura do gramado da praça

local function rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

local function part(
	parent: Instance,
	name: string,
	size: Vector3,
	at: CFrame,
	color: Color3,
	solid: boolean
): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = solid
	p.CanQuery = solid
	p.CanTouch = false
	p.CastShadow = false
	p.Size = size
	p.CFrame = at
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

-- Pórtico com o nome do evento nas duas faces (texto localizado no cliente).
local function arch(root: Instance, event: Events.Event, z: number)
	local D = Events.DECOR
	local main, second = rgb(event.accent), rgb(event.accent2)
	for _, side in { -1, 1 } do
		local x = side * D.archWidth / 2
		part(
			root,
			"ArchPost",
			Vector3.new(1.6, D.archHeight, 1.6),
			CFrame.new(x, TOP + D.archHeight / 2, z),
			second,
			true
		)
	end
	local beam = part(
		root,
		"ArchSign",
		Vector3.new(D.archWidth + 3, 4.5, 1.8),
		CFrame.new(0, TOP + D.archHeight + 1, z),
		main,
		true
	)
	for _, face in { Enum.NormalId.Front, Enum.NormalId.Back } do
		local gui = Instance.new("SurfaceGui")
		gui.Name = if face == Enum.NormalId.Front then "Gui" else "GuiBack"
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 24
		gui.Parent = beam
		local label = Instance.new("TextLabel")
		label.Name = "Text"
		label.Size = UDim2.fromScale(0.94, 0.8)
		label.Position = UDim2.fromScale(0.03, 0.1)
		label.BackgroundTransparency = 1
		label.TextScaled = true
		label.Font = Enum.Font.GothamBlack
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Text = ""
		label.Parent = gui
	end
	beam:SetAttribute("TextKey", `event.{event.id}.name`)
end

-- Postes em roda da fonte com varal de luzes nas duas cores do evento.
local function lights(root: Instance, event: Events.Event)
	local D = Events.DECOR
	local colors = { rgb(event.accent), rgb(event.accent2) }
	local tops: { Vector3 } = {}
	for n = 1, D.posts do
		local a = (n - 0.5) / D.posts * 2 * math.pi
		local x, z = math.cos(a) * D.postRadius, math.sin(a) * D.postRadius
		part(
			root,
			"Post",
			Vector3.new(0.7, D.postHeight, 0.7),
			CFrame.new(x, TOP + D.postHeight / 2, z),
			Color3.fromRGB(60, 62, 72),
			true
		)
		tops[n] = Vector3.new(x, TOP + D.postHeight, z)
	end
	for n, from in tops do
		local to = tops[n % #tops + 1]
		for i = 1, D.bulbs do
			local k = i / (D.bulbs + 1)
			local at = from:Lerp(to, k) - Vector3.new(0, 8 * k * (1 - k), 0)
			local bulb = part(
				root,
				"Bulb",
				Vector3.new(0.9, 0.9, 0.9),
				CFrame.new(at),
				colors[i % 2 + 1],
				false
			)
			bulb.Shape = Enum.PartType.Ball
			bulb.Material = Enum.Material.Neon
		end
	end
end

function EventDecor.show(event: Events.Event?)
	local city = Workspace:FindFirstChild("City")
	if not city then
		return
	end
	local old = city:FindFirstChild("Event")
	if old then
		old:Destroy()
	end
	if not event then
		return
	end
	local root = Instance.new("Folder")
	root.Name = "Event"
	lights(root, event)
	arch(root, event, Events.DECOR.archZ)
	arch(root, event, -Events.DECOR.archZ)
	for n, at in Events.DECOR.props do
		local item = Catalog.get(event.props[(n - 1) % #event.props + 1])
		if item then
			local base = CFrame.new(at[1], TOP, at[2])
				* CFrame.Angles(0, math.atan2(at[1], at[2]), 0) -- frente para fora
			local model = ItemModel.build(RBX, item, Estate.CELL, base, {})
			model.Name = `Prop{n}`
			model.Parent = root
		end
	end
	root.Parent = city
end

return EventDecor
