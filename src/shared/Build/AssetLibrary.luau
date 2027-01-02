--!strict
--[[
	AssetLibrary: entrega cópias dos assets registrados em Config/Assets.

	get(key) devolve um clone do modelo (ou nil se não houver arquivo, e o
	chamador usa o modelo procedural). Por segurança, qualquer script que
	tenha escapado da auditoria é removido do clone antes do uso.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = require(script.Parent.Parent.Config.Assets)
local ItemModel = require(script.Parent.ItemModel)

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

-- Objetos que não fazem sentido num enfeite parado (carros da Creator Store
-- trazem eventos, sons, prompts e restrições de física).
local STRIP_CLASSES = {
	"RemoteEvent",
	"RemoteFunction",
	"BindableEvent",
	"BindableFunction",
	"ProximityPrompt",
	"Sound",
	"Constraint",
	"Animation",
	"Trail",
	"Beam",
	"Camera",
}

local AssetLibrary = {}

local function stripScripts(root: Instance): number
	local removed = 0
	for _, d in root:GetDescendants() do
		if d:IsA("LuaSourceContainer") then
			d:Destroy()
			removed += 1
		end
	end
	return removed
end

function AssetLibrary.has(key: string): boolean
	local entry = Assets.byKey(key)
	local library = ReplicatedStorage:FindFirstChild("AssetLibrary")
	local folder = entry and library and library:FindFirstChild(entry.category)
	return folder ~= nil and folder:FindFirstChild((entry :: Assets.Entry).name) ~= nil
end

function AssetLibrary.get(key: string): Instance?
	local entry = Assets.byKey(key)
	if not entry then
		return nil
	end
	local library = ReplicatedStorage:FindFirstChild("AssetLibrary")
	local folder = library and library:FindFirstChild(entry.category)
	local original = folder and folder:FindFirstChild(entry.name)
	if not original then
		return nil
	end
	local copy = original:Clone()
	if stripScripts(copy) > 0 then
		warn(`[AssetLibrary] scripts removidos de {key}; reaudite o arquivo`)
	end
	for _, d in copy:GetDescendants() do
		for _, class in STRIP_CLASSES do
			if d:IsA(class) then
				d:Destroy()
				break
			end
		end
		if d:IsA("Seat") or d:IsA("VehicleSeat") then
			local seat: any = d
			seat.Disabled = true
		end
	end
	return copy
end

-- Coloca o asset com a base no ponto e altura aproximada pedida.
-- Devolve true se usou o asset, false para o chamador usar o procedural.
-- fit (opcional): maior lado permitido no chão; o modelo encolhe para caber.
function AssetLibrary.place(
	key: string,
	base: CFrame,
	height: number?,
	parent: Instance,
	fit: number?
): (boolean, string?)
	local copy = AssetLibrary.get(key)
	if not copy or not copy:IsA("Model") then
		if copy then
			copy:Destroy()
		end
		return false, "sem arquivo"
	end
	local model = copy :: Model
	-- pcall: fora do Roblox (testes no Lune) GetBoundingBox/ScaleTo não existem;
	-- aí o chamador usa o modelo procedural.
	local ok, err = pcall(function()
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		-- De pé como foi modelado (caixa alinhada ao mundo, não à PrimaryPart).
		ItemModel.fitAsset(RBX, model, base, { height = height, maxSide = fit })
	end)
	if not ok then
		model:Destroy()
		return false, tostring(err)
	end
	model.Parent = parent
	return true, nil
end

return AssetLibrary
