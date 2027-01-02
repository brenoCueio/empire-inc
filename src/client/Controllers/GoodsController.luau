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
local Packs = require(ReplicatedStorage.Shared.Config.Packs)
local GoodsLayout = require(ReplicatedStorage.Shared.Logic.GoodsLayout)
local GoodsBuild = require(ReplicatedStorage.Shared.Build.GoodsBuild)

-- Alcance pelo menu de gráficos (nunca muito perto: a prateleira ao lado do
-- jogador sempre mostra a mercadoria).
local Quality = require(script.Parent.Parent.Quality)
local PackLabel = require(script.Parent.Parent.UI.PackLabel)

local GoodsController = {}

-- QA de tela 0bo: de longe as geladeiras do fundo pareciam vazias (70 studs
-- era pouco). PC desenha até 150; celular até 90. Some só um pouco mais
-- longe do que aparece, para não piscar na borda.
local UserInputService = game:GetService("UserInputService")
local touchOnly = false
pcall(function()
	touchOnly = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end)
local NEAR = if touchOnly then 90 else 150
local CHECK_EVERY = 0.5
-- Rótulos escritos ao mesmo tempo (cada um é uma peça com texto).
local LABELS = if touchOnly then 14 else 36
-- Tipos de expositor com mercadoria desenhada aqui.
local KINDS = { shelf = true, fridge = true, bakery = true, rack = true }

type Section = { product: string?, parts: { BasePart }, token: number? }
type Display = {
	model: Model,
	itemId: string,
	-- Atributos do servidor na última montagem ("Product|Units|Held|..."):
	-- se mudarem sem o sinal chegar, a volta de conferência refaz.
	sig: string?,
	-- Peça do móvel chegou (streaming): refaz níveis na próxima volta.
	stale: boolean?,
	spec: { kind: string, units: number, sections: number? },
	levels: { GoodsLayout.Level }?,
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

local SIG_KEYS = { "Product", "Units", "Held", "Product2", "Units2", "Held2" }
local function signature(model: Model): string
	local out = table.create(#SIG_KEYS)
	for i, k in SIG_KEYS do
		out[i] = tostring(model:GetAttribute(k))
	end
	return table.concat(out, "|")
end

-- Estado visível no modelo para o QA (nada falha em silêncio):
-- ok, waitParts (móvel sem peças ainda), error (mensagem em GoodsError).
local function setState(model: Model, state: string?, err: string?)
	if model:GetAttribute("GoodsState") ~= state then
		model:SetAttribute("GoodsState", state)
	end
	if model:GetAttribute("GoodsError") ~= err then
		model:SetAttribute("GoodsError", err)
	end
end

-- Ajusta o que aparece: refaz a seção se o produto mudou; senão só liga e
-- desliga posições (a última que sumiu encolhe e some).
local function refresh(disp: Display, animate: boolean)
	local folder = disp.folder
	local levels = disp.levels
	local root = disp.model.PrimaryPart
	if not folder or not levels or not root then
		return
	end
	disp.sig = signature(disp.model)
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
				for _, slot in GoodsBuild.slots(levels, disp.itemId, disp.spec, product) do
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

-- Peças de enfeite do expositor de moda: dão lugar ao estoque de verdade e
-- voltam quando a mercadoria é apagada de longe.
local function samples(disp: Display, show: boolean)
	if not Packs.RACKS[disp.itemId] then
		return
	end
	for _, d in disp.model:GetDescendants() do
		if d:IsA("BasePart") and Packs.isSample(disp.itemId, d.Name) then
			d.Transparency = if show then 0 else 1
		end
	end
end

local function build(disp: Display)
	if disp.folder then
		return
	end
	if not disp.levels then
		local levels = GoodsBuild.levels(RBX, disp.model)
		if #levels == 0 then
			setState(disp.model, "waitParts", nil)
			return -- móvel ainda chegando (streaming): tenta no próximo ciclo
		end
		disp.levels = levels
	end
	samples(disp, false)
	local folder = Instance.new("Folder")
	folder.Name = "Goods"
	folder.Parent = disp.model
	disp.folder = folder
	for s = 1, disp.spec.sections or 1 do
		disp.sections[s] = { product = nil, parts = {} }
	end
	refresh(disp, false)
	setState(disp.model, "ok", nil)
end

local function unbuild(disp: Display)
	samples(disp, true)
	if disp.folder then
		disp.folder:Destroy()
		disp.folder = nil
	end
	for _, sec in disp.sections do
		table.clear(sec.parts)
	end
	table.clear(disp.sections)
	disp.sig = nil
	disp.model:SetAttribute("OwnGoods", nil)
	setState(disp.model, nil, nil)
end

-- live = liga os sinais (no jogo). Sem sinais (teste no Lune), a volta de
-- conferência em step() faz o mesmo trabalho pelos atributos.
local function track(model: Instance, live: boolean?)
	if not model:IsA("Model") or displays[model] then
		return
	end
	local itemId = model:GetAttribute("ItemId")
	local spec = type(itemId) == "string" and Store.DISPLAYS[itemId]
	if not spec or not KINDS[spec.kind] then
		return
	end
	local disp: Display = { model = model, itemId = itemId, spec = spec, sections = {}, conns = {} }
	displays[model] = disp
	if live == false then
		return
	end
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
				-- Só marca: a volta de conferência refaz uma vez, não a cada peça.
				disp.stale = true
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

-- Procura expositores ainda não acompanhados (um modelo que chegou sem o
-- sinal, ou que voltou do streaming).
function GoodsController.scan(live: boolean?)
	for _, d in Workspace:GetDescendants() do
		if d:IsA("Model") and not displays[d] and d:GetAttribute("ItemId") ~= nil then
			track(d, live)
		end
	end
end

-- Uma volta de conferência a partir do olho da câmera. Conserta sozinha:
-- pasta Goods que sumiu (streaming tira as peças do modelo e a pasta vai
-- junto), atributos que mudaram sem sinal e móvel que ganhou peças.
function GoodsController.step(eye: Vector3)
	local near = math.max(45, NEAR * Quality.value("products"))
	for model, disp in displays do
		local root = model.PrimaryPart
		local lost = disp.folder
		if lost and lost.Parent ~= model then
			disp.folder = nil
			lost:Destroy()
			unbuild(disp)
		end
		if disp.stale then
			disp.stale = nil
			disp.levels = nil
			if disp.folder then
				unbuild(disp)
			end
		end
		if root then
			local gap = (root.CFrame.Position - eye).Magnitude
			if gap <= near and not disp.folder then
				local ok, err = pcall(build, disp)
				if not ok then
					setState(model, "error", tostring(err))
					if disp.folder then
						unbuild(disp)
					end
				end
			elseif gap > near + 15 and disp.folder then
				unbuild(disp)
			elseif disp.folder and disp.sig ~= signature(model) then
				local ok, err = pcall(refresh, disp, false)
				if not ok then
					setState(model, "error", tostring(err))
				end
			end
		end
	end
end

-- Rótulo da marca nas unidades da frente, só nos expositores ao lado do olho.
local labels: { [BasePart]: BasePart } = {}
function GoodsController.labels(eye: Vector3): number
	local units: { PackLabel.Unit } = {}
	for model, disp in displays do
		local root = model.PrimaryPart
		local folder = disp.folder
		if root and folder and (root.CFrame.Position - eye).Magnitude <= PackLabel.SEEN then
			for s, sec in disp.sections do
				local product = sec.product and Products.get(sec.product)
				if not product then
					continue
				end
				for _, unit in sec.parts do
					if unit.Parent == folder then
						local at = root.CFrame:PointToObjectSpace(unit.CFrame.Position)
						table.insert(units, {
							unit = unit,
							product = product,
							key = `{model:GetAttribute("Pid") or tostring(model)}|{s}`,
							x = at.X,
							y = at.Y,
							z = at.Z,
							d = (unit.CFrame.Position - eye).Magnitude,
						})
					end
				end
			end
		end
	end
	local keep: { [BasePart]: boolean } = {}
	local n = 0
	for _, u in PackLabel.choose(units, LABELS) do
		local now = labels[u.unit]
		if not now or now.Parent ~= u.unit then
			now = PackLabel.plate(u.unit, u.product) :: BasePart
			labels[u.unit] = now
		end
		if now then
			keep[u.unit] = true
			n += 1
		end
	end
	for unit, plate in labels do
		if not keep[unit] then
			plate:Destroy()
			labels[unit] = nil
		end
	end
	return n
end

-- Para o teste: o modelo tem mercadoria desenhada? (peças à mostra)
function GoodsController.shown(model: Model): number
	local disp = displays[model]
	local folder = disp and disp.folder
	if not folder or folder.Parent ~= model then
		return 0
	end
	local n = 0
	for _, c in folder:GetChildren() do
		if c:IsA("BasePart") then
			n += 1
		end
	end
	return n
end

function GoodsController.start()
	GoodsController.scan(true)
	Workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Model") then
			-- O atributo chega junto; o modelo pode chegar antes das peças.
			task.defer(track, d, true)
		end
	end)
	local pass = 0
	while true do
		task.wait(CHECK_EVERY)
		pass += 1
		if pass % 10 == 0 then
			GoodsController.scan(true)
		end
		local camera = Workspace.CurrentCamera
		if camera then
			GoodsController.step(camera.CFrame.Position)
			pcall(GoodsController.labels, camera.CFrame.Position)
		end
	end
end

return GoodsController
