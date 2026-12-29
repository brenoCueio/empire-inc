--!strict
--[[
	GoodsController: desenha a mercadoria dos expositores, unidade por
	unidade (diretriz de realismo, R1).

	- O servidor diz só o produto e a quantidade (atributos Product/Units e,
	  na gôndola de 2 seções, Product2/Units2). Estoque e vendas não passam
	  por aqui.
	- As prateleiras do móvel (peças horizontais largas, do modelo próprio ou
	  do asset da Creator Store) viram níveis; GoodsLayout espalha uma posição
	  por unidade até a capacidade do expositor.
	- 50 unidades = 50 peças; quando a quantidade cai, a última posição some
	  (com um encolher rápido quando o jogador está olhando de perto).
	- Só expositores a até NEAR studs da câmera têm mercadoria; longe, as
	  peças são apagadas. Peças sem colisão, sem toque, sem raio e sem sombra.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Store = require(ReplicatedStorage.Shared.Config.Store)
local Products = require(ReplicatedStorage.Shared.Config.Products)
local GoodsLayout = require(ReplicatedStorage.Shared.Logic.GoodsLayout)
local GoodsBuild = require(ReplicatedStorage.Shared.Build.GoodsBuild)

local GoodsController = {}

-- QA de tela 0bo: de longe as geladeiras do fundo pareciam vazias (70 studs
-- era pouco). PC desenha até 150; celular até 90. Some só um pouco mais
-- longe do que aparece, para não piscar na borda.
local UserInputService = game:GetService("UserInputService")
local NEAR = if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
	then 90
	else 150
local FAR = NEAR + 15
local CHECK_EVERY = 0.5
-- Tipos de expositor com mercadoria desenhada aqui.
local KINDS = { shelf = true, fridge = true, bakery = true }

type Section = { product: string?, parts: { BasePart }, token: number? }
type Display = {
	model: Model,
	spec: { kind: string, units: number, sections: number? },
	levels: { GoodsLayout.Level }?,
	slots: { GoodsLayout.Slot }?,
	folder: Folder?,
	sections: { Section },
	conns: { RBXScriptConnection },
}

local displays: { [Model]: Display } = {}

local RBX = {
	Instance = Instance,
	Vector3 = Vector3,
	CFrame = CFrame,
	Color3 = Color3,
	Enum = Enum,
}

local function clearSection(sec: Section)
	for _, p in sec.parts do
		p:Destroy()
	end
	table.clear(sec.parts)
	sec.product = nil
end

local function attr(model: Model, name: string): any
	return model:GetAttribute(name)
end

-- Ajusta o que aparece: refaz a seção se o produto mudou; senão só liga e
-- desliga posições (a última que sumiu encolhe e some).
local function refresh(disp: Display, animate: boolean)
	local folder = disp.folder
	local slots = disp.slots
	local root = disp.model.PrimaryPart
	if not folder or not slots or not root then
		return
	end
	local sections = disp.spec.sections or 1
	for s = 1, sections do
		local sec = disp.sections[s]
		local productId = attr(disp.model, if s == 1 then "Product" else "Product2")
		local units = attr(disp.model, if s == 1 then "Units" else "Units2")
		-- O que já está nas cestas dos clientes saiu da prateleira.
		local held = attr(disp.model, if s == 1 then "Held" else "Held2")
		if type(units) == "number" and type(held) == "number" then
			units = math.max(0, units - held)
		end
		local pid = if type(productId) == "string" and productId ~= "" then productId else nil
		local product = pid and Products.get(pid)
		if sec.product ~= pid then
			clearSection(sec)
			sec.product = pid
			if product then
				for _, slot in slots do
					if slot.section == s then
						local unit = GoodsBuild.unit(RBX, product, slot, root.CFrame)
						unit.Parent = folder
						table.insert(sec.parts, unit)
					end
				end
			end
			animate = false
		end
		local capacity = math.ceil(disp.spec.units / sections)
		local show =
			GoodsLayout.visible(if type(units) == "number" then units else 0, capacity, #sec.parts)
		-- Reposição de perto: as unidades novas entram uma a uma, como se o
		-- repositor pusesse cada uma (diretriz R1: "uma unidade por gesto").
		sec.token = (sec.token or 0) + 1
		local token = sec.token
		local added = 0
		for i, p in sec.parts do
			local want = i <= show
			local now = p.Parent == folder
			if want and not now then
				if animate then
					added += 1
					task.delay(math.min(added * 0.12, 6), function()
						if sec.token == token and disp.folder == folder then
							p.Parent = folder
						end
					end)
				else
					p.Parent = folder
				end
			elseif not want and now then
				if animate then
					local size = p.Size
					local tween = TweenService:Create(p, TweenInfo.new(0.25), { Size = size * 0.2 })
					tween.Completed:Once(function()
						p.Size = size
						if not (i <= show) then
							p.Parent = nil
						end
					end)
					tween:Play()
				else
					p.Parent = nil
				end
			end
		end
	end
	-- Asset da Creator Store com produtos próprios: some quando os nossos aparecem.
	disp.model:SetAttribute("OwnGoods", true)
end

local function build(disp: Display)
	if disp.folder then
		return
	end
	if not disp.levels then
		local levels = GoodsBuild.levels(RBX, disp.model)
		if #levels == 0 then
			return -- móvel ainda chegando (streaming): tenta no próximo ciclo
		end
		disp.levels = levels
	end
	disp.slots = disp.slots
		or GoodsLayout.slots(disp.levels :: any, disp.spec.units, disp.spec.sections or 1)
	local folder = Instance.new("Folder")
	folder.Name = "Goods"
	folder.Parent = disp.model
	disp.folder = folder
	for s = 1, disp.spec.sections or 1 do
		disp.sections[s] = { product = nil, parts = {} }
	end
	refresh(disp, false)
end

local function unbuild(disp: Display)
	if disp.folder then
		disp.folder:Destroy()
		disp.folder = nil
	end
	for _, sec in disp.sections do
		table.clear(sec.parts)
	end
	table.clear(disp.sections)
	disp.model:SetAttribute("OwnGoods", nil)
end

local function track(model: Instance)
	if not model:IsA("Model") or displays[model] then
		return
	end
	local itemId = model:GetAttribute("ItemId")
	local spec = type(itemId) == "string" and Store.DISPLAYS[itemId]
	if not spec or not KINDS[spec.kind] then
		return
	end
	local disp: Display = { model = model, spec = spec, sections = {}, conns = {} }
	displays[model] = disp
	for _, name in { "Units", "Units2", "Held", "Held2", "Product", "Product2" } do
		table.insert(
			disp.conns,
			model:GetAttributeChangedSignal(name):Connect(function()
				if disp.folder then
					refresh(disp, true)
				end
			end)
		)
	end
	-- Peça do móvel chegou depois (streaming): refaz níveis e mercadoria.
	table.insert(
		disp.conns,
		model.DescendantAdded:Connect(function(d)
			if d:IsA("BasePart") and not d:FindFirstAncestor("Goods") and d.Parent ~= nil then
				if disp.levels then
					disp.levels, disp.slots = nil, nil
					if disp.folder then
						unbuild(disp)
					end
				end
			end
		end)
	)
	table.insert(
		disp.conns,
		model.AncestryChanged:Connect(function()
			if not model:IsDescendantOf(Workspace) then
				unbuild(disp)
				for _, c in disp.conns do
					c:Disconnect()
				end
				displays[model] = nil
			end
		end)
	)
end

function GoodsController.start()
	for _, d in Workspace:GetDescendants() do
		if d:IsA("Model") and d:GetAttribute("ItemId") ~= nil then
			track(d)
		end
	end
	Workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			-- O atributo chega junto; o modelo pode chegar antes das peças.
			task.defer(track, d)
		end
	end)
	while true do
		task.wait(CHECK_EVERY)
		local camera = Workspace.CurrentCamera
		if camera then
			local eye = camera.CFrame.Position
			for model, disp in displays do
				local root = model.PrimaryPart
				if root then
					local gap = (root.Position - eye).Magnitude
					if gap <= NEAR and not disp.folder then
						pcall(build, disp)
					elseif gap > FAR and disp.folder then
						unbuild(disp)
					end
				end
			end
		end
	end
end

return GoodsController
