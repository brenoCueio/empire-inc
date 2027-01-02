--!strict
--[[
	PartCount: quantas peças 3D cada item do catálogo usa. É o que pesa de
	verdade na memória e no desenho: um piso usa 2, um caixa usa 33.

	Conta montando o modelo uma vez (ItemModel) e guarda o resultado, então um
	item novo no catálogo já entra com o peso certo, sem tabela à mão.
	`rbx` são os tipos do Roblox (os do jogo ou os do Lune, nos testes).
]]

local ItemModel = if script ~= nil
	then require(script.Parent.ItemModel)
	else (require :: any)("./ItemModel")

local Catalog = if script ~= nil
	then require(script.Parent.Parent.Config.Catalog)
	else (require :: any)("../Config/Catalog")
local Estate = if script ~= nil
	then require(script.Parent.Parent.Config.Estate)
	else (require :: any)("../Config/Estate")

local PartCount = {}

local cache: { [string]: number } = {}

function PartCount.of(rbx: any, item: any): number
	local known = cache[item.id]
	if known then
		return known
	end
	-- O elevador cresce com os andares: conta como no prédio mais alto.
	local model = ItemModel.build(
		rbx,
		item,
		Estate.CELL,
		rbx.CFrame.new(0, 0, 0),
		{ floors = Estate.MAX_FLOORS, floorHeight = Estate.FLOOR_HEIGHT }
	)
	local n = 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			n += 1
		end
	end
	model:Destroy()
	cache[item.id] = n
	return n
end

-- Dentro do jogo: pelo id do catálogo (0 se não existe mais).
function PartCount.ofId(itemId: string): number
	local known = cache[itemId]
	if known then
		return known
	end
	local item = Catalog.get(itemId)
	if not item then
		return 0
	end
	return PartCount.of({
		Instance = Instance,
		Vector3 = Vector3,
		CFrame = CFrame,
		Color3 = Color3,
		Enum = Enum,
		UDim2 = UDim2,
		Vector2 = Vector2,
		Font = Font,
	}, item)
end

return PartCount
