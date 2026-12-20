--!strict
--[[
	AssetLibrary: entrega cópias dos assets registrados em Config/Assets.

	get(key) devolve um clone do modelo (ou nil se não houver arquivo, e o
	chamador usa o modelo procedural). Por segurança, qualquer script que
	tenha escapado da auditoria é removido do clone antes do uso.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Assets = require(script.Parent.Parent.Config.Assets)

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
): boolean
	local copy = AssetLibrary.get(key)
	if not copy or not copy:IsA("Model") then
		if copy then
			copy:Destroy()
		end
		return false
	end
	local model = copy :: Model
	-- pcall: fora do Roblox (testes no Lune) GetBoundingBox/ScaleTo não existem;
	-- aí o chamador usa o modelo procedural.
	local ok = pcall(function()
		local box, size = model:GetBoundingBox()
		if height and size.Y > 0 then
			model:ScaleTo(model:GetScale() * height / size.Y)
			box, size = model:GetBoundingBox()
		end
		local side = math.max(size.X, size.Z)
		if fit and side > fit then
			model:ScaleTo(model:GetScale() * fit / side)
			box, size = model:GetBoundingBox()
		end
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				d.Anchored = true
			end
		end
		-- Base da caixa envolvente no ponto pedido, mantendo o pivô original.
		local pivotFromBox = box:ToObjectSpace(model:GetPivot())
		model:PivotTo(base * CFrame.new(0, size.Y / 2, 0) * pivotFromBox)
	end)
	if not ok then
		model:Destroy()
		return false
	end
	model.Parent = parent
	return true
end

return AssetLibrary
