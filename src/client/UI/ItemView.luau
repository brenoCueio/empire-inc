--!strict
--[[
	ItemView: miniatura 3D de um item do catálogo (ViewportFrame).
	Usada nos cartões do Construir e nas recompensas. Com `spin`, o item gira
	devagar enquanto a miniatura existir.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Build = require(ReplicatedStorage.Shared.Config.Build)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)
local AssetLibrary = require(ReplicatedStorage.Shared.Build.AssetLibrary)
local ItemModel = require(ReplicatedStorage.Shared.Build.ItemModel)
local Theme = require(script.Parent.Theme)

local ItemView = {}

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

-- Modelos auditados da biblioteca para itens com `asset` no catálogo.
function ItemView.assetModel(key: string): Model?
	local copy = AssetLibrary.get(key)
	if copy and copy:IsA("Model") then
		return copy
	end
	if copy then
		copy:Destroy()
	end
	return nil
end

-- Mostra um modelo pronto (o viewport fica com ele).
function ItemView.show(
	parent: Instance,
	model: Model,
	size: UDim2,
	position: UDim2,
	spin: boolean?
): ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "Thumb"
	viewport.Size = size
	viewport.Position = position
	viewport.BackgroundColor3 = Color3.fromRGB(46, 56, 86)
	viewport.BackgroundTransparency = 0
	viewport.Ambient = Color3.fromRGB(180, 180, 190)
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.LightDirection = Vector3.new(-1, -2, -1)
	Theme.corner(viewport, 8)
	viewport.Parent = parent
	for _, d in model:GetDescendants() do
		if d:IsA("Light") then
			d:Destroy()
		end
	end
	model.Parent = viewport
	-- Caixa alinhada ao mundo (assets com PrimaryPart girada enquadravam errado).
	local ok, center, extents = pcall(ItemModel.worldBounds, RBX, model)
	if not ok then
		center, extents = model:GetBoundingBox()
		center = (center :: CFrame).Position
	end
	-- Pisos são finos: olha mais de cima para aparecerem bem.
	local flat = extents.Y < 1
	local radius = math.max(extents.X, extents.Y, extents.Z) * 0.5
	local camera = Instance.new("Camera")
	camera.FieldOfView = 40
	local dir = if flat then Vector3.new(0.6, 1.4, 0.8).Unit else Vector3.new(1, 0.75, 1.1).Unit
	local dist = radius / math.tan(math.rad(20)) + radius * 0.35
	camera.CFrame = CFrame.lookAt(center + dir * dist, center)
	camera.Parent = viewport
	viewport.CurrentCamera = camera
	if spin then
		local angle = 0
		local connection
		connection = RunService.RenderStepped:Connect(function(dt)
			if not viewport:IsDescendantOf(game) then
				connection:Disconnect()
				return
			end
			angle += dt * 0.9
			local turned = CFrame.Angles(0, angle, 0):VectorToWorldSpace(dir)
			camera.CFrame = CFrame.lookAt(center + turned * dist * 1.1, center)
		end)
	end
	return viewport
end

function ItemView.new(
	parent: Instance,
	item: any,
	size: UDim2,
	position: UDim2,
	spin: boolean?,
	style: { c: number?, m: number? }? -- cor e material (índices de Config/Build)
): ViewportFrame
	local model = ItemModel.build(RBX, item, Estate.CELL, CFrame.new(), {
		color = if style and style.c then Build.PALETTE[style.c] else nil,
		material = if style and style.m then Build.MATERIALS[style.m] else nil,
		floors = 2,
		floorHeight = Estate.FLOOR_HEIGHT,
		assets = ItemView.assetModel,
	})
	return ItemView.show(parent, model, size, position, spin)
end

return ItemView
