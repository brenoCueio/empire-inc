--!strict
--[[
	ItemModel: desenha um item do catálogo com peças simples (visual próprio do
	Empire Tycoon Inc., sem assets de terceiros).

	build(rbx, item, cell, base, opts?) cria um Model:
	- base: CFrame do centro do item no chão do terreno, já girado.
	- r = 0 olha para -Z: paredes ficam na borda de trás da célula.
	- PrimaryPart "Root": peça invisível do tamanho da área ocupada.
	- opts.floors / opts.floorHeight: altura do poço do elevador.
	- opts.accent ({r,g,b}): cor só das peças de detalhe (pés, molduras, bases).
	- opts.color ({r,g,b}) / opts.material (nome): personalização do jogador,
	  aplicada às peças principais do item.
	- opts.assets (key -> Model?): quando o item tem `asset` no catálogo e a
	  biblioteca tem o arquivo, usa o modelo auditado (encaixado na área do
	  item); senão, o desenho procedural abaixo.

	O mesmo código serve ao servidor (itens reais) e ao cliente (pré-
	visualização). `rbx` traz Instance, Vector3, CFrame, Color3 e Enum, para
	rodar também nos testes com Lune.
]]

-- No Roblox, pelo script; no Lune (testes), pelo caminho relativo.
local Dims = if script ~= nil
	then require(script.Parent.Parent.Config.Dimensions)
	else (require :: any)("../Config/Dimensions")

local Infra = if script ~= nil
	then require(script.Parent.Parent.Config.Infra)
	else (require :: any)("../Config/Infra")
local Ramps = if script ~= nil
	then require(script.Parent.Parent.Config.Ramps)
	else (require :: any)("../Config/Ramps")
local RampPath = if script ~= nil
	then require(script.Parent.Parent.Logic.RampPath)
	else (require :: any)("../Logic/RampPath")

local Fuel = if script ~= nil
	then require(script.Parent.Parent.Config.Fuel)
	else (require :: any)("../Config/Fuel")
local DecorKits = if script ~= nil
	then require(script.Parent.Parent.Config.DecorKits)
	else (require :: any)("../Config/DecorKits")
local SegmentKits = if script ~= nil
	then require(script.Parent.Parent.Config.SegmentKits)
	else (require :: any)("../Config/SegmentKits")
local BrandKits = if script ~= nil
	then require(script.Parent.Parent.Config.BrandKits)
	else (require :: any)("../Config/BrandKits")
local VendingKits = if script ~= nil
	then require(script.Parent.Parent.Config.VendingKits)
	else (require :: any)("../Config/VendingKits")

local ItemModel = {}

type Rbx = {
	Instance: any,
	Vector3: any,
	CFrame: any,
	Color3: any,
	Enum: any,
	-- Opcionais (painéis com texto); quem não passa fica sem o texto padrão.
	UDim2: any?,
	Vector2: any?,
	Font: any?,
}

local function shade(color: { number }, k: number): { number }
	return {
		math.clamp(math.floor(color[1] * k), 0, 255),
		math.clamp(math.floor(color[2] * k), 0, 255),
		math.clamp(math.floor(color[3] * k), 0, 255),
	}
end

-- Caixa alinhada ao MUNDO das peças visíveis de um modelo (não usa a rotação
-- da PrimaryPart/WorldPivot, que em muitos assets da Creator Store está
-- deitada). Devolve centro e tamanho.
function ItemModel.worldBounds(rbx: Rbx, model: any): (any, any)
	local minV = { math.huge, math.huge, math.huge }
	local maxV = { -math.huge, -math.huge, -math.huge }
	local any = false
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			any = true
			local cf, s = d.CFrame, d.Size
			local r, u, l = cf.RightVector, cf.UpVector, cf.LookVector
			local p = cf.Position
			local ex = math.abs(r.X) * s.X / 2 + math.abs(u.X) * s.Y / 2 + math.abs(l.X) * s.Z / 2
			local ey = math.abs(r.Y) * s.X / 2 + math.abs(u.Y) * s.Y / 2 + math.abs(l.Y) * s.Z / 2
			local ez = math.abs(r.Z) * s.X / 2 + math.abs(u.Z) * s.Y / 2 + math.abs(l.Z) * s.Z / 2
			minV[1], maxV[1] = math.min(minV[1], p.X - ex), math.max(maxV[1], p.X + ex)
			minV[2], maxV[2] = math.min(minV[2], p.Y - ey), math.max(maxV[2], p.Y + ey)
			minV[3], maxV[3] = math.min(minV[3], p.Z - ez), math.max(maxV[3], p.Z + ez)
		end
	end
	if not any then
		error("modelo sem peças visíveis")
	end
	local center =
		rbx.Vector3.new((minV[1] + maxV[1]) / 2, (minV[2] + maxV[2]) / 2, (minV[3] + maxV[3]) / 2)
	local size = rbx.Vector3.new(maxV[1] - minV[1], maxV[2] - minV[2], maxV[3] - minV[3])
	return center, size
end

-- Encaixa um asset de pé, como foi modelado (eixo Y do mundo), com a base no
-- `base` e o giro do `base`. Escala pela altura e limita pela pegada.
-- spec: height?, maxW?, maxD?, longSideX? (lado comprido no eixo X local).
function ItemModel.fitAsset(rbx: Rbx, model: any, base: any, spec: { [string]: any })
	-- Aplica uma transformação ao modelo inteiro. No Lune (testes e quadros)
	-- não há PivotTo/GetPivot: move peça por peça.
	local function apply(transform: any)
		local moved = pcall(function()
			model:PivotTo(transform * model:GetPivot())
		end)
		if not moved then
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					d.CFrame = transform * d.CFrame
				end
			end
		end
	end
	local center, size = ItemModel.worldBounds(rbx, model)
	-- Modelo salvo torto (QA 0bp: geladeira de leite vinha a 45°): endireita
	-- pelo giro da maior peça, no múltiplo de 90° mais próximo.
	local biggest, volume = nil, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency < 1 then
			local v = d.Size.X * d.Size.Y * d.Size.Z
			if v > volume then
				biggest, volume = d, v
			end
		end
	end
	if biggest then
		local rv = biggest.CFrame.RightVector
		if math.abs(rv.Y) < 0.2 then
			local yaw = math.atan2(-rv.Z, rv.X)
			local quarter = math.pi / 2
			local off = yaw - math.floor(yaw / quarter + 0.5) * quarter
			if math.abs(off) > math.rad(3) then
				local pivot = rbx.CFrame.new(center)
				apply(pivot * rbx.CFrame.Angles(0, -off, 0) * pivot:Inverse())
				center, size = ItemModel.worldBounds(rbx, model)
			end
		end
	end
	-- Gira 90° em Y (em volta do centro) se o lado comprido não bate.
	if
		spec.longSideX ~= nil
		and (size.X >= size.Z) ~= spec.longSideX
		and math.abs(size.X - size.Z) > 0.5
	then
		local pivot = rbx.CFrame.new(center)
		apply(pivot * rbx.CFrame.Angles(0, math.pi / 2, 0) * pivot:Inverse())
		center, size = ItemModel.worldBounds(rbx, model)
	end
	local k = 1
	if spec.height and size.Y > 0 then
		k = spec.height / size.Y
	end
	if spec.maxW and size.X * k > spec.maxW then
		k = spec.maxW / size.X
	end
	if spec.maxD and size.Z * k > spec.maxD then
		k = spec.maxD / size.Z
	end
	if spec.maxSide and math.max(size.X, size.Z) * k > spec.maxSide then
		k = spec.maxSide / math.max(size.X, size.Z)
	end
	if math.abs(k - 1) > 1e-3 then
		local scaled = pcall(function()
			model:ScaleTo(model:GetScale() * k)
		end)
		if not scaled then
			-- Fora do Roblox (Lune: testes e quadros de QA) não há ScaleTo:
			-- escala peça por peça em volta do centro (mesmo resultado para
			-- peças e malhas; sem juntas, pois os assets vêm sem soldas).
			for _, d in model:GetDescendants() do
				if d:IsA("BasePart") then
					local cf = d.CFrame
					local pos = center + (cf.Position - center) * k
					d.Size = d.Size * k
					d.CFrame = rbx.CFrame.new(pos) * (cf - cf.Position)
				end
			end
		end
		center, size = ItemModel.worldBounds(rbx, model)
	end
	-- Porta de vidro (geladeira) sempre para a frente (+Z): se o maior vidro
	-- ficou atrás, meia-volta (o lado comprido continua o mesmo).
	local glass, glassArea = nil, 0
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Transparency >= 0.3 and d.Transparency < 0.95 then
			local s = d.Size
			local area = math.max(s.X * s.Y, s.Y * s.Z, s.X * s.Z)
			if area > glassArea then
				glass, glassArea = d, area
			end
		end
	end
	if glass and glassArea > size.Y * 0.5 then
		local rel = glass.CFrame.Position - center
		if rel.Z < -size.Z * 0.25 and math.abs(rel.Z) > math.abs(rel.X) then
			local pivot = rbx.CFrame.new(center)
			apply(pivot * rbx.CFrame.Angles(0, math.pi, 0) * pivot:Inverse())
			center, size = ItemModel.worldBounds(rbx, model)
		end
	end
	-- Ponto de apoio: meio da base da caixa, sem giro (de pé como no mundo).
	local foot = rbx.CFrame.new(center.X, center.Y - size.Y / 2, center.Z)
	apply(base * foot:Inverse())
end

-- Itens com som em laço (chaves de Config/Sounds).
ItemModel.LOOP_SOUND = table.freeze({
	fountain = "water",
	wall_fountain = "water",
	pond = "water",
	volcano_fountain = "water",
	water_wheel = "water",
	ferris_wheel = "creak",
	swing_set = "creak",
	tire_swing = "creak",
	rocking_horse = "creak",
	mini_windmill = "creak",
} :: { [string]: string })

function ItemModel.build(
	rbx: Rbx,
	item: any,
	cell: number,
	base: any,
	opts: { [string]: any }?
): any
	local W, D = item.w * cell, item.d * cell
	local mainMaterial = (opts and opts.material) or item.material
	local h = item.h
	local model = rbx.Instance.new("Model")
	model.Name = item.id

	-- Canal de detalhe: peças desenhadas com a cor `dark` (pés, molduras,
	-- bases) podem ganhar outra cor sem mudar o corpo (opts.accent).
	local accentKey: any = nil
	local function part(
		name: string,
		sx: number,
		sy: number,
		sz: number,
		ox: number,
		oy: number,
		oz: number,
		color: { number },
		material: string?,
		extra: { [string]: any }?
	): any
		local p = rbx.Instance.new("Part")
		p.Name = name
		p.Anchored = true
		p.Size = rbx.Vector3.new(sx, sy, sz)
		p.CFrame = base * rbx.CFrame.new(ox, oy, oz)
		local rgb = if accentKey ~= nil
				and color == accentKey
				and opts
				and opts.accent
			then opts.accent
			else color
		p.Color = rbx.Color3.fromRGB(rgb[1], rgb[2], rgb[3])
		p.Material = (rbx.Enum.Material :: any)[material or mainMaterial]
		p.TopSurface = rbx.Enum.SurfaceType.Smooth
		p.BottomSurface = rbx.Enum.SurfaceType.Smooth
		-- Acabamento escolhido pelo jogador: vidro fica translúcido, inox reflete.
		if material == nil and opts and opts.material == "Glass" then
			p.Transparency = 0.45
		elseif material == nil and opts and opts.material == "Foil" then
			p.Reflectance = 0.25
		end
		if extra then
			for k, v in extra do
				(p :: any)[k] = v
			end
		end
		p.Parent = model
		return p
	end

	-- Ponto de aplicação de marca: quem desenha é o aparelho (BrandController).
	local function brandSpot(p: any, brand: string, mark: string?, both: boolean?)
		p:SetAttribute("Brand", brand)
		p:SetAttribute("BrandMark", mark or "logo")
		if both then
			p:SetAttribute("BrandBoth", true)
		end
		p:AddTag("EmpireBrand")
	end

	local root = part("Root", W, 0.2, D, 0, 0.1, 0, item.color, "SmoothPlastic", {
		Transparency = 1,
		CanCollide = false,
		CanQuery = true,
	})
	model.PrimaryPart = root

	local c = (opts and opts.color) or item.color
	local dark = shade(c, 0.6)
	accentKey = dark

	-- Animação no cliente (DecorAnimController): a peça guarda, no próprio
	-- espaço, o pivô e o eixo do giro. Modos: "spin" (gira sem parar),
	-- "swing" (vai e volta, amplitude em radianos) e "orbit" (anda em
	-- círculo sem girar, como as cabines da roda-gigante). Só visual.
	local V3 = rbx.Vector3.new
	local function animatePart(
		p: any,
		pivot: any,
		axis: any,
		mode: string,
		speed: number,
		amp: number?
	)
		local pw = base:PointToWorldSpace(pivot)
		local aw = base:VectorToWorldSpace(axis)
		p:SetAttribute("SpinPivot", p.CFrame:PointToObjectSpace(pw))
		p:SetAttribute("SpinAxis", p.CFrame:VectorToObjectSpace(aw))
		p:SetAttribute("SpinMode", mode)
		p:SetAttribute("SpinSpeed", speed)
		if amp then
			p:SetAttribute("SpinAmp", amp)
		end
		p:AddTag("EmpireSpin")
	end
	local function animate(
		pattern: string,
		pivot: any,
		axis: any,
		mode: string,
		speed: number,
		amp: number?
	)
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") and d ~= model.PrimaryPart and string.match(d.Name, pattern) then
				animatePart(d, pivot, axis, mode, speed, amp)
			end
		end
	end

	-- Modelo da biblioteca de assets (Creator Store auditado), se houver.
	local getAsset: any = opts and opts.assets
	local asset: any = if item.asset and getAsset then getAsset(item.asset) else nil
	if asset then
		local ok = pcall(function()
			-- Altura manda (padrão dimensional); a pegada só limita se sobrar.
			ItemModel.fitAsset(rbx, asset, base * rbx.CFrame.new(0, 0.2, 0), {
				height = h,
				maxW = W * 1.02,
				maxD = D * 1.02,
				longSideX = W >= D,
			})
			local biggest, volume = nil, 0
			for _, d in asset:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					local v = d.Size.X * d.Size.Y * d.Size.Z
					if v > volume and d.Transparency < 1 then
						biggest, volume = d, v
					end
				end
			end
			-- Cor e material do jogador vão para a peça principal do asset.
			if biggest and opts and opts.color then
				biggest.Color = rbx.Color3.fromRGB(c[1], c[2], c[3])
			end
			if biggest and opts and opts.material then
				biggest.Material = (rbx.Enum.Material :: any)[opts.material]
			end
			-- Etiquetas de preço do asset ("$0.99") no formato do jogo ("$0,99").
			for _, d in asset:GetDescendants() do
				if d:IsA("TextLabel") or d:IsA("TextButton") or d:IsA("TextBox") then
					local text = (d :: any).Text
					if type(text) == "string" and string.find(text, "%$") then
						(d :: any).Text = (string.gsub(text, "(%d)%.(%d%d)", "%1,%2"))
					end
				end
			end
			asset.Name = "Asset"
			asset.Parent = model
		end)
		if ok then
			return model
		end
		asset:Destroy()
	end
	local shape = item.shape
	local back = -D / 2 + 0.4

	-- Paredes ficam EM CIMA da borda da célula (centro da espessura na linha da
	-- grade) e passam meia espessura de cada ponta: cantos fecham sem fresta.
	local T = Dims.WALL_THICKNESS
	local edgeZ = -D / 2
	local L = W + T
	if shape == "floor" then
		part("Floor", W, h, D, 0, h / 2, 0, c)
	elseif shape == "ramp" then
		-- Rampa de veículos: lajes seguindo o traçado de RampPath, com
		-- mureta nas bordas, faixa amarela e setas no sentido da pista.
		local ramp = Ramps.ITEMS[item.id]
		local yellow, white, concrete = { 240, 190, 50 }, { 235, 235, 235 }, { 176, 178, 182 }
		local wide = #ramp.lanes > 1
		local flat = { CanCollide = false }
		local function point(s: any): any
			return rbx.Vector3.new((s.x - item.w / 2) * cell, s.h * h, (s.z - item.d / 2) * cell)
		end
		for k, lane in ramp.lanes do
			local across = lane.width * cell
			local all = RampPath.samples(lane)
			-- Trecho reto de inclinação constante vira uma laje só.
			local samples = { all[1] }
			for n = 2, #all - 1 do
				local p, q, o = all[n - 1], all[n], all[n + 1]
				local same = p.dx * q.dx + p.dz * q.dz > 0.9999
					and q.dx * o.dx + q.dz * o.dz > 0.9999
					and math.abs((o.h - q.h) - (q.h - p.h)) < 1e-4
				-- Curva: um ponto sim, um não (30° por laje), para pesar menos.
				local bend = p.dx * o.dx + p.dz * o.dz < 0.9
				if not same and not (bend and n % 2 == 0) then
					table.insert(samples, q)
				end
			end
			table.insert(samples, all[#all])
			for n = 2, #samples do
				local a, b = samples[n - 1], samples[n]
				local from, to = point(a), point(b)
				local run = (to - from).Magnitude
				-- Curva: a borda de fora é mais comprida que o eixo.
				local turn = math.acos(math.clamp(a.dx * b.dx + a.dz * b.dz, -1, 1))
				local extra = across * math.tan(turn / 2)
				local mid = base * rbx.CFrame.lookAt((from + to) / 2, to)
				local slab = part(`Slab{k}_{n}`, across, Ramps.SLAB, run + extra + 0.05, 0, 0, 0, c)
				slab.CFrame = mid * rbx.CFrame.new(0, -Ramps.SLAB / 2, 0)
				for _, side in { -1, 1 } do
					-- Entre as duas pistas da rampa larga não há mureta.
					local reach = run + side * extra
					local inner = wide and side == (if k == 1 then -1 else 1)
					if not inner and reach > 0.3 then
						local curb = part(`Curb{side}_{k}_{n}`, 0.5, 2.6, reach, 0, 0, 0, concrete)
						curb.CFrame = mid * rbx.CFrame.new(side * (across / 2 - 0.25), 1.3, 0)
					end
				end
				if lane.dir == "both" or (wide and k == 1) then
					local line = part(`Line{n}`, 0.3, 0.04, run * 0.7, 0, 0, 0, yellow, nil, flat)
					line.CFrame = mid * rbx.CFrame.new(if wide then -across / 2 else 0, 0.03, 0)
				end
			end
			local count = #all
			if lane.dir ~= "both" then
				-- Setas (duas hastes em V) apontando para onde se anda.
				local flip = if lane.dir == "up" then 0 else math.pi
				for i = 1, 3 do
					local n = math.floor(count * i / 4)
					local from, to = point(all[n]), point(all[n + 1])
					for _, side in { -1, 1 } do
						local arm =
							part(`Arrow{side}_{k}_{i}`, 0.5, 0.04, 2.6, 0, 0, 0, white, nil, flat)
						arm.CFrame = base
							* rbx.CFrame.lookAt((from + to) / 2, to)
							* rbx.CFrame.Angles(0, flip, 0)
							* rbx.CFrame.new(side * 0.8, 0.04, 0)
							* rbx.CFrame.Angles(0, side * math.rad(40), 0)
					end
				end
			end
			-- Boca de rampa de carro: barra de altura e bloqueio do caminhão.
			if not ramp.truck then
				for e, s in { all[2], all[#all - 1] } do
					local to = point(s)
					local mouth = base * rbx.CFrame.lookAt(to, to + rbx.Vector3.new(s.dx, 0, s.dz))
					local bar = Infra.HEIGHT_BAR
					for _, side in { -1, 1 } do
						if not (wide and side == (if k == 1 then -1 else 1)) then
							local post =
								part(`BarPost{side}_{k}_{e}`, 0.4, bar + 0.4, 0.4, 0, 0, 0, yellow)
							post.CFrame = mouth
								* rbx.CFrame.new(side * (across / 2 - 0.2), (bar + 0.4) / 2, 0)
						end
						local stripe =
							part(`BarStripe{side}_{k}_{e}`, 1.2, 0.64, 0.44, 0, 0, 0, dark)
						stripe.CFrame = mouth * rbx.CFrame.new(side * across / 4, bar + 0.3, 0)
						stripe.CanCollide = false
					end
					local beam = part(`Bar{k}_{e}`, across, 0.6, 0.4, 0, 0, 0, yellow, nil, flat)
					beam.CFrame = mouth * rbx.CFrame.new(0, bar + 0.3, 0)
					beam:AddTag("EmpireHeightBar")
					local stop = part(`BarStop{k}_{e}`, across, 5, 0.6, 0, 0, 0, yellow, nil, {
						Transparency = 1,
						CanQuery = false,
						CanTouch = false,
						CastShadow = false,
						CollisionGroup = Infra.BAR_GROUP,
					})
					stop.CFrame = mouth * rbx.CFrame.new(0, 2.5, 0)
				end
			end
			-- Apoios embaixo da laje (na espiral, só a coluna do centro).
			if not ramp.core then
				for i, at in { 0.4, 0.68, 0.95 } do
					local p = point(all[math.floor((count - 1) * at) + 1])
					local top = p.Y - Ramps.SLAB - 0.3
					part(`Pillar{k}_{i}`, 1.6, top, 1.6, p.X, top / 2, p.Z, concrete)
				end
			end
		end
		if ramp.core then
			local ox = (ramp.core[1] - item.w / 2) * cell
			local oz = (ramp.core[2] - item.d / 2) * cell
			part("Core", 3, h, 3, ox, h / 2, oz, concrete)
		end
	elseif shape == "paving" then
		-- Pavimento: detalhes rentes ao chão, em proporção ao tamanho.
		part("Floor", W, h, D, 0, h / 2, 0, c)
		local function mark(name: string, sx: number, sz: number, ox: number, oz: number, rgb: any)
			return part(name, sx, 0.02, sz, ox, h + 0.005, oz, rgb, nil, { CanCollide = false })
		end
		local kind = item.surface
		if kind == "new" then
			mark("Seam", 0.12, D, 0, 0, shade(c, 0.8))
		elseif kind == "worn" then
			mark("Patch1", W * 0.34, D * 0.22, -W * 0.2, D * 0.18, shade(c, 0.78))
			mark("Patch2", W * 0.2, D * 0.3, W * 0.26, -D * 0.2, shade(c, 1.12))
		elseif kind == "cracked" then
			for n, k in { { -0.2, 0.1, 0.5 }, { 0.08, -0.12, -0.6 }, { 0.25, 0.22, 0.2 } } do
				local crack = mark(`Crack{n}`, W * 0.36, 0.12, 0, 0, shade(c, 0.45))
				crack.CFrame = base
					* rbx.CFrame.new(W * k[1], h + 0.005, D * k[2])
					* rbx.CFrame.Angles(0, k[3], 0)
			end
		elseif kind == "concrete" or kind == "garage" or kind == "industrial" then
			local tone = shade(c, if kind == "industrial" then 0.55 else 0.8)
			mark("JointX", W, 0.12, 0, -D / 2 + 0.06, tone)
			mark("JointZ", 0.12, D, -W / 2 + 0.06, 0, tone)
			if item.w >= 6 then
				mark("JointM", 0.12, D, 0, 0, tone)
			end
		end
	elseif shape == "wall" or shape == "halfWall" then
		part("Wall", L, h, T, 0, h / 2, edgeZ, c)
	elseif shape == "wallWindow" then
		local sill = item.sill or Dims.WINDOW_SILL
		local top = math.min(item.top or Dims.WINDOW_TOP, h - 0.3)
		part("Low", L, sill, T, 0, sill / 2, edgeZ, c)
		part("High", L, h - top, T, 0, top + (h - top) / 2, edgeZ, c)
		-- Pilares maciços nas pontas: no canto com outra parede não sobra vidro
		-- (antes aparecia uma fresta clara).
		part("PostL", T, top - sill, T, -L / 2 + T / 2, sill + (top - sill) / 2, edgeZ, c)
		part("PostR", T, top - sill, T, L / 2 - T / 2, sill + (top - sill) / 2, edgeZ, c)
		part("Frame", L, 0.3, T + 0.2, 0, sill + 0.15, edgeZ, dark)
		part(
			"Glass",
			L - 2 * T,
			top - sill - 0.3,
			0.2,
			0,
			sill + 0.3 + (top - sill - 0.3) / 2,
			edgeZ,
			{ 170, 214, 240 },
			"Glass",
			{
				Transparency = 0.55,
			}
		)
	elseif shape == "wallDoor" then
		local opening = math.min(W - 1, Dims.DOOR_WIDTH * math.max(1, math.floor(W / Dims.CELL)))
		local side = (L - opening) / 2
		local dh = Dims.DOOR_HEIGHT
		part("Left", side, h, T, -L / 2 + side / 2, h / 2, edgeZ, c)
		part("Right", side, h, T, L / 2 - side / 2, h / 2, edgeZ, c)
		part("Top", opening, h - dh, T, 0, dh + (h - dh) / 2, edgeZ, c)
		part("Frame", opening, 0.3, T + 0.2, 0, dh + 0.15, edgeZ, dark)
		-- Folhas de vidro automáticas (o cliente anima ao chegar alguém). Não
		-- colidem: a porta nunca prende cliente nem funcionário.
		for _, sx in if item.leaves == false then {} else { -1, 1 } do
			local leaf = part(
				if sx < 0 then "LeafL" else "LeafR",
				opening / 2 - 0.05,
				dh - 0.2,
				0.15,
				sx * opening / 4,
				(dh - 0.2) / 2,
				edgeZ,
				{ 190, 224, 240 },
				"Glass",
				{ Transparency = 0.55, CanCollide = false, CanQuery = false, CanTouch = false }
			)
			leaf:SetAttribute("Slide", sx * (opening / 2 - 0.1))
			pcall(function()
				leaf:AddTag("EmpireAutoDoor")
			end)
		end
	elseif shape == "parapet" then
		-- Mureta de concreto com tubo de aço em cima e faixa refletiva.
		local wall = h - 0.9
		part("Wall", L, wall, 0.5, 0, wall / 2, edgeZ, c)
		part("Band", L, 0.35, 0.56, 0, wall * 0.62, edgeZ, { 236, 190, 40 }, "SmoothPlastic")
		for n = 0, 2 do
			local x = (n - 1) * (L / 2 - 0.6)
			part(`Post{n}`, 0.2, 0.8, 0.2, x, wall + 0.4, edgeZ, { 196, 200, 204 }, "Metal")
		end
		part("Rail", L, 0.22, 0.3, 0, h - 0.11, edgeZ, { 196, 200, 204 }, "Metal")
	elseif shape == "railing" or shape == "fence" then
		-- Guarda-corpo/cerca na borda: pilaretes nas pontas e travessas.
		local post = if shape == "fence" then 0.35 else 0.25
		part("PostL", post, h, post, -L / 2 + post / 2, h / 2, edgeZ, c)
		part("PostR", post, h, post, L / 2 - post / 2, h / 2, edgeZ, c)
		if shape == "railing" then
			part("Rail", L, 0.25, 0.3, 0, h - 0.12, edgeZ, c)
			if item.glass then
				part(
					"Panel",
					L - 0.6,
					h - 0.9,
					0.1,
					0,
					(h - 0.9) / 2 + 0.3,
					edgeZ,
					{ 190, 224, 240 },
					"Glass",
					{
						Transparency = 0.5,
					}
				)
			else
				part("Mid", L, 0.15, 0.15, 0, h / 2, edgeZ, c)
			end
		else
			local slats = math.max(3, math.floor(L / 0.9))
			for n = 1, slats do
				local x = -L / 2 + (n - 0.5) * L / slats
				part(`Slat{n}`, 0.18, h - 0.3, 0.12, x, (h - 0.3) / 2, edgeZ, c)
			end
			part("Top", L, 0.2, 0.2, 0, h - 0.6, edgeZ, c)
			part("Bottom", L, 0.2, 0.2, 0, 0.6, edgeZ, c)
		end
	elseif shape == "column" then
		local s = if item.thin then 1.1 else 1.8
		part("Shaft", s, h, s, 0, h / 2, 0, c)
		part("Cap", s + 0.4, 0.3, s + 0.4, 0, h - 0.15, 0, dark)
		part("Base", s + 0.4, 0.3, s + 0.4, 0, 0.15, 0, dark)
	elseif shape == "columnRound" then
		local shaft = part("Shaft", h, 1.8, 1.8, 0, h / 2, 0, c, nil, {
			Shape = rbx.Enum.PartType.Cylinder,
		})
		shaft.CFrame = base * rbx.CFrame.new(0, h / 2, 0) * rbx.CFrame.Angles(0, 0, math.rad(90))
		part("Cap", 2.4, 0.4, 2.4, 0, h - 0.2, 0, dark)
		part("Base", 2.4, 0.4, 2.4, 0, 0.2, 0, dark)
	elseif shape == "coffeeMachine" then
		-- Bancada com máquina de espresso, moedor e xícaras.
		part("Counter", W - 0.2, 3.4, D * 0.8, 0, 1.7, 0, { 168, 118, 72 }, "WoodPlanks")
		part("Top", W, 0.2, D, 0, 3.5, 0, { 40, 40, 44 }, "Granite")
		part("Machine", 2.2, 1.6, 1.4, -W / 4, 4.4, -0.2, c)
		part("Steel", 2, 0.3, 1.2, -W / 4, 5.35, -0.2, { 226, 228, 230 }, "Foil")
		part("Grinder", 0.7, 1.4, 0.7, W / 4, 4.3, -0.2, dark)
		for n = 0, 2 do
			part(
				`Cup{n}`,
				0.4,
				0.4,
				0.4,
				W / 4 - 0.6 + n * 0.5,
				3.8,
				0.5,
				{ 246, 244, 238 },
				"SmoothPlastic"
			)
		end
	elseif shape == "acaiStation" then
		-- Balcão de açaí: cubas refrigeradas (açaí, creme), potes de
		-- complementos, pilha de copos e um letreiro roxo.
		part("Counter", W - 0.2, 3.4, D * 0.8, 0, 1.7, 0, c)
		part("Top", W, 0.2, D, 0, 3.5, 0, { 236, 236, 240 }, "Marble")
		part("TubAcai", 1.4, 0.35, 0.9, -W / 4, 3.72, 0, { 64, 18, 70 }, "SmoothPlastic")
		part("TubCream", 1.4, 0.35, 0.9, W / 4 - 0.5, 3.72, 0, { 248, 244, 232 }, "SmoothPlastic")
		for n = 0, 3 do
			part(
				`Topping{n}`,
				0.45,
				0.3,
				0.45,
				-W / 2 + 0.5 + n * 0.55,
				3.75,
				D / 2 - 0.35,
				({ { 196, 150, 82 }, { 246, 220, 96 }, { 240, 232, 214 }, { 176, 120, 70 } })[n + 1],
				"SmoothPlastic"
			)
		end
		part("Cups", 0.5, 1.1, 0.5, W / 2 - 0.4, 4.15, -0.2, { 246, 244, 238 }, "SmoothPlastic")
		part("Sign", W - 0.4, 0.7, 0.15, 0, 4.9, -D / 2 + 0.1, { 120, 40, 150 }, "Neon")
		-- A açaiteria é a casa da marca: adesivo na frente do balcão.
		brandSpot(
			part("FrontLogo", 2.2, 2.2, 0.08, 0, 1.8, D * 0.4 + 0.05, { 255, 255, 255 }),
			"bigacai"
		)
	elseif shape == "clothesRack" then
		-- Arara: duas colunas, barra e cabides com peças coloridas.
		part("Base", W - 0.4, 0.2, D * 0.6, 0, 0.1, 0, dark)
		part("PostL", 0.2, 4.6, 0.2, -W / 2 + 0.4, 2.4, 0, c)
		part("PostR", 0.2, 4.6, 0.2, W / 2 - 0.4, 2.4, 0, c)
		part("Bar", W - 0.6, 0.15, 0.15, 0, 4.6, 0, c)
		local tones =
			{ { 60, 90, 160 }, { 200, 60, 60 }, { 240, 240, 236 }, { 40, 40, 44 }, { 90, 150, 90 } }
		for n = 0, 4 do
			part(
				`Cloth{n}`,
				0.25,
				2,
				1.6,
				-W / 2 + 1.2 + n * ((W - 2.4) / 4),
				3.5,
				0,
				tones[n + 1],
				"Fabric"
			)
		end
	elseif shape == "shoeShelf" then
		-- Estante de calçados: três prateleiras com pares.
		part("Back", W, h - 0.4, 0.2, 0, (h - 0.4) / 2, -D / 2 + 0.1, c)
		local shoeTones = { { 240, 240, 240 }, { 30, 30, 34 }, { 200, 80, 60 } }
		for n = 0, 2 do
			part(`Shelf{n}`, W - 0.2, 0.15, D * 0.7, 0, 1 + n * 1.4, 0, c)
			for k = 0, 2 do
				part(
					`Shoe{n}_{k}`,
					0.9,
					0.4,
					0.5,
					-W / 2 + 1.2 + k * ((W - 2.4) / 2),
					1.3 + n * 1.4,
					0.1,
					shoeTones[k + 1],
					"SmoothPlastic"
				)
			end
		end
	elseif shape == "fittingRoom" then
		-- Provador: três paredes, cortina na frente (meio aberta) e espelho.
		part("Back", W, h, 0.2, 0, h / 2, -D / 2 + 0.1, c)
		part("SideL", 0.2, h, D, -W / 2 + 0.1, h / 2, 0, c)
		part("SideR", 0.2, h, D, W / 2 - 0.1, h / 2, 0, c)
		part(
			"Curtain",
			W * 0.45,
			h - 1,
			0.1,
			-W / 4,
			(h - 1) / 2 + 0.5,
			D / 2 - 0.1,
			{ 120, 40, 60 },
			"Fabric"
		)
		part("Mirror", W * 0.5, 3, 0.05, 0, 3.5, -D / 2 + 0.25, { 210, 225, 235 }, "Glass", {
			Reflectance = 0.4,
		})
	elseif shape == "jewelCase" then
		-- Vitrine iluminada: base escura, tampo de vidro, bandeja de veludo
		-- com peças douradas e faixa de luz.
		part("Body", W - 0.2, 3, D * 0.85, 0, 1.5, 0, c)
		part("Velvet", W - 0.6, 0.1, D * 0.6, 0, 3.05, 0, { 120, 20, 40 }, "Fabric")
		for n = 0, 3 do
			part(
				`Piece{n}`,
				0.3,
				0.15,
				0.3,
				-W / 2 + 0.9 + n * ((W - 1.8) / 3),
				3.15,
				0,
				{ 230, 190, 80 },
				"Foil"
			)
		end
		part(
			"Glass",
			W - 0.2,
			0.6,
			D * 0.85,
			0,
			3.4,
			0,
			{ 220, 235, 245 },
			"Glass",
			{ Transparency = 0.6 }
		)
		part("Lamp", W - 0.4, 0.05, 0.2, 0, 3.68, 0, { 255, 244, 214 }, "Neon")
	elseif shape == "demoTable" then
		-- Mesa de demonstração: tampo claro, suportes com aparelhos presos
		-- por cabo e um painel de ficha técnica.
		part("Top", W - 0.2, 0.2, D * 0.9, 0, 3, 0, c)
		part("Leg", W * 0.6, 2.9, D * 0.5, 0, 1.45, 0, { 60, 62, 70 }, "Metal")
		for n = 0, 2 do
			local x = -W / 2 + 1 + n * ((W - 2) / 2)
			part(`Stand{n}`, 0.4, 0.3, 0.3, x, 3.25, 0, { 40, 40, 44 }, "SmoothPlastic")
			part(`Device{n}`, 0.55, 0.9, 0.08, x, 3.75, 0, { 20, 20, 24 }, "Glass")
		end
		part("Sign", W * 0.5, 0.6, 0.1, 0, 4.6, -D / 2 + 0.2, { 30, 120, 220 }, "Neon")
	elseif shape == "cinemaScreen" then
		-- Tela branca com moldura preta, caixas de som e painel de sessões.
		part("Frame", W, h - 1, 0.3, 0, (h - 1) / 2 + 1, -D / 2 + 0.15, c)
		part(
			"Screen",
			W - 1,
			h - 3,
			0.1,
			0,
			(h - 3) / 2 + 2,
			-D / 2 + 0.35,
			{ 244, 244, 246 },
			"SmoothPlastic"
		)
		part("SpeakerL", 0.8, 2, 0.6, -W / 2 + 0.4, 1, 0, { 30, 30, 34 }, "SmoothPlastic")
		part("SpeakerR", 0.8, 2, 0.6, W / 2 - 0.4, 1, 0, { 30, 30, 34 }, "SmoothPlastic")
		part("Sign", W * 0.4, 1, 0.1, 0, 0.9, D / 2 - 0.2, { 250, 220, 120 }, "Neon")
	elseif shape == "cinemaSeats" then
		-- Fileira de 6 poltronas numeradas com degrau.
		part("Step", W, 0.4, D, 0, 0.2, 0, { 40, 40, 46 }, "Carpet")
		local seatW = W / 6
		for n = 0, 5 do
			local x = -W / 2 + seatW * (n + 0.5)
			part(`Seat{n + 1}`, seatW - 0.3, 0.6, D * 0.6, x, 1.4, 0.2, c)
			part(`Back{n + 1}`, seatW - 0.3, 2, 0.3, x, 2.3, -D / 2 + 0.3, c)
		end
	elseif shape == "hotelRoom" then
		-- Quarto: tapete, cama(s) com travesseiros, criado-mudo com
		-- abajur e placa de status na cabeceira (o servidor escreve).
		part("Rug", W - 0.4, 0.1, D - 0.4, 0, 0.05, 0, { 200, 190, 170 }, "Carpet")
		local beds = math.max(1, math.floor(W / 4))
		local bedW = (W - 1) / beds
		for n = 0, beds - 1 do
			local x = -W / 2 + 0.5 + bedW * (n + 0.5)
			part(
				if n == 0 then "Bed" else `Bed{n}`,
				bedW - 0.6,
				1.2,
				D * 0.6,
				x,
				0.7,
				-D / 2 + D * 0.3 + 0.4,
				{ 245, 245, 240 },
				"Fabric"
			)
			part(
				`Blanket{n}`,
				bedW - 0.5,
				0.2,
				D * 0.35,
				x,
				1.35,
				-D / 2 + D * 0.45 + 0.4,
				c,
				"Fabric"
			)
			part(
				`Pillow{n}`,
				bedW - 1.2,
				0.35,
				0.8,
				x,
				1.45,
				-D / 2 + 0.9,
				{ 255, 255, 255 },
				"Fabric"
			)
		end
		part("Headboard", W - 0.6, 2.6, 0.3, 0, 1.3, -D / 2 + 0.25, { 110, 80, 60 }, "WoodPlanks")
		part(
			"Nightstand",
			0.9,
			1,
			0.9,
			W / 2 - 0.6,
			0.5,
			-D / 2 + 0.7,
			{ 110, 80, 60 },
			"WoodPlanks"
		)
		part("Lamp", 0.4, 0.6, 0.4, W / 2 - 0.6, 1.3, -D / 2 + 0.7, { 255, 236, 190 }, "Neon")
		part("Sign", 1.8, 0.7, 0.1, 0, 2.9, -D / 2 + 0.45, { 250, 250, 250 }, "SmoothPlastic")
	elseif shape == "treadmill" then
		part("Base", W - 0.6, 0.5, D - 0.6, 0, 0.25, 0.3, c)
		part("Belt", W - 1, 0.1, D - 1.4, 0, 0.55, 0.4, { 20, 20, 22 }, "Fabric")
		part("RailL", 0.2, 3, 0.2, -W / 2 + 0.4, 1.8, -D / 2 + 0.6, { 160, 160, 166 }, "Metal")
		part("RailR", 0.2, 3, 0.2, W / 2 - 0.4, 1.8, -D / 2 + 0.6, { 160, 160, 166 }, "Metal")
		part("Console", W - 0.6, 0.8, 0.4, 0, 3.4, -D / 2 + 0.6, { 30, 30, 34 }, "SmoothPlastic")
		part("Screen", W - 1.4, 0.5, 0.05, 0, 3.45, -D / 2 + 0.82, { 80, 200, 255 }, "Neon")
	elseif shape == "exerciseBike" then
		part("Base", W - 1, 0.3, D - 1, 0, 0.15, 0, { 40, 40, 46 }, "Metal")
		part("Frame", 0.4, 2.4, 0.4, 0, 1.4, 0.6, c)
		part("Seat", 1, 0.3, 1.2, 0, 2.7, 1, { 30, 30, 34 }, "SmoothPlastic")
		part("Wheel", 0.4, 1.6, 1.6, 0, 1, -1.2, { 120, 120, 128 }, "Metal")
		part("Bars", 1.6, 0.2, 0.2, 0, 3.4, -1, { 160, 160, 166 }, "Metal")
	elseif shape == "weightBench" then
		part("Base", W - 1.4, 1.4, D - 1, 0, 0.7, 0.3, c)
		part("Pad", W - 1.2, 0.3, D - 1.2, 0, 1.55, 0.3, { 30, 30, 34 }, "Fabric")
		part("PostL", 0.2, 3, 0.2, -W / 2 + 0.6, 1.5, -D / 2 + 0.5, { 160, 160, 166 }, "Metal")
		part("PostR", 0.2, 3, 0.2, W / 2 - 0.6, 1.5, -D / 2 + 0.5, { 160, 160, 166 }, "Metal")
		part("Bar", W + 0.4, 0.15, 0.15, 0, 2.8, -D / 2 + 0.5, { 200, 200, 206 }, "Metal")
		part("PlateL", 0.3, 1.2, 1.2, -W / 2 - 0.1, 2.8, -D / 2 + 0.5, { 20, 20, 22 }, "Metal")
		part("PlateR", 0.3, 1.2, 1.2, W / 2 + 0.1, 2.8, -D / 2 + 0.5, { 20, 20, 22 }, "Metal")
	elseif shape == "lockerBank" then
		part("Body", W - 0.2, h - 0.2, D * 0.8, 0, (h - 0.2) / 2, 0, c)
		for n = 0, 3 do
			part(
				`Door{n}`,
				(W - 0.6) / 4 - 0.1,
				h - 0.8,
				0.05,
				-W / 2 + 0.3 + (n + 0.5) * ((W - 0.6) / 4),
				h / 2,
				D * 0.4 + 0.03,
				shade(c, 0.85),
				"Metal"
			)
		end
	elseif shape == "serviceBay" then
		-- Box de serviço: piso com faixas, elevador de duas colunas, carro
		-- no elevador (o servidor esconde as peças Car* sem ordem no box),
		-- bancada com ferramentas e painel de ordens.
		part("Base", W, 0.2, D, 0, 0.1, 0, { 70, 72, 78 }, "Concrete")
		part("PostL", 0.5, h - 0.6, 0.5, -W / 2 + 0.4, h / 2, 0, c)
		part("PostR", 0.5, h - 0.6, 0.5, W / 2 - 0.4, h / 2, 0, c)
		part("ArmL", 0.3, 0.3, D - 2, -W / 2 + 1.2, 1.2, 0, c)
		part("ArmR", 0.3, 0.3, D - 2, W / 2 - 1.2, 1.2, 0, c)
		part("CarBody", W - 2, 1.4, D - 2.6, 0, 2.2, 0, { 180, 40, 40 }, "SmoothPlastic")
		part("CarCabin", W - 2.4, 1.1, D * 0.35, 0, 3.45, 0.2, { 170, 200, 230 }, "Glass", {
			Transparency = 0.3,
		})
		part("Bench", 1.2, 1.8, 0.8, W / 2 - 0.8, 0.9, -D / 2 + 0.5, { 60, 60, 66 }, "Metal")
		part(
			"Sign",
			2.4,
			1.2,
			0.12,
			-W / 2 + 1.6,
			4.8,
			D / 2 - 0.3,
			{ 250, 250, 250 },
			"SmoothPlastic"
		)
	elseif shape == "carShowcase" then
		-- Vaga de exposição: piso claro, carro estilizado (o servidor esconde
		-- as peças Car* quando a vaga está vazia) e placa com preço.
		part("Base", W, 0.2, D, 0, 0.1, 0, { 226, 228, 232 }, "SmoothPlastic")
		part("CarBody", W - 1.6, 1.6, D - 2.4, 0, 1.4, 0.4, c, "SmoothPlastic")
		part("CarCabin", W - 2, 1.3, D * 0.4, 0, 2.85, 0.2, { 170, 200, 230 }, "Glass", {
			Transparency = 0.3,
		})
		for n, off in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			part(
				`CarWheel{n}`,
				0.6,
				1.2,
				1.2,
				off[1] * (W / 2 - 0.9),
				0.8,
				0.4 + off[2] * (D / 2 - 2),
				{ 30, 30, 34 },
				"SmoothPlastic"
			)
		end
		part("Post", 0.2, 3.2, 0.2, W / 2 - 0.4, 1.7, D / 2 - 0.4, { 60, 60, 66 }, "Metal")
		part(
			"Sign",
			2.4,
			1.2,
			0.12,
			W / 2 - 0.4,
			3.8,
			D / 2 - 0.3,
			{ 250, 250, 250 },
			"SmoothPlastic"
		)
	elseif shape == "iceFreezer" then
		-- Freezer de cubas com tampa de vidro, cubas coloridas e casquinhas.
		part("Body", W - 0.2, 3.2, D * 0.85, 0, 1.6, 0, c)
		part("Glass", W - 0.4, 0.15, D * 0.7, 0, 3.4, 0, { 200, 230, 255 }, "Glass", {
			Transparency = 0.5,
		})
		local flavors = { { 250, 236, 200 }, { 120, 72, 44 }, { 244, 160, 186 }, { 160, 214, 140 } }
		for n = 0, 3 do
			part(
				`Tub{n}`,
				0.8,
				0.2,
				D * 0.55,
				-W / 2 + 0.6 + n * 0.95,
				3.25,
				0,
				flavors[n + 1],
				"SmoothPlastic"
			)
		end
		part("Cones", 0.4, 1, 0.4, W / 2 - 0.3, 3.7, -0.25, { 214, 160, 92 }, "SmoothPlastic")
	elseif shape == "griddle" then
		-- Bancada de inox com chapa, coifa e potes de molho.
		part("Counter", W - 0.2, 3.4, D * 0.8, 0, 1.7, 0, c)
		part("Plate", W * 0.6, 0.15, D * 0.6, -W / 6, 3.5, 0, { 40, 40, 44 }, "Metal")
		part("Back", W, 2, 0.15, 0, 4.5, -D / 2 + 0.08, { 160, 164, 170 }, "Metal")
		part("Hood", W, 0.4, D * 0.6, 0, 5.4, -0.15, { 160, 164, 170 }, "Metal")
		for n = 0, 2 do
			part(
				`Sauce{n}`,
				0.3,
				0.5,
				0.3,
				W / 2 - 0.3,
				3.7,
				-0.35 + n * 0.35,
				({ { 200, 40, 30 }, { 240, 200, 40 }, { 245, 240, 230 } })[n + 1],
				"SmoothPlastic"
			)
		end
	elseif shape == "mallStore" then
		-- Loja de shopping: laterais e fundo, vitrine de vidro na frente com
		-- vão de entrada, balcão e letreiro (o servidor escreve o nome).
		part("Back", W, h, 0.4, 0, h / 2, -D / 2 + 0.2, c)
		part("SideL", 0.4, h, D, -W / 2 + 0.2, h / 2, 0, c)
		part("SideR", 0.4, h, D, W / 2 - 0.2, h / 2, 0, c)
		part(
			"GlassL",
			W * 0.3,
			h - 2,
			0.15,
			-W * 0.33,
			(h - 2) / 2,
			D / 2 - 0.2,
			{ 200, 226, 240 },
			"Glass",
			{
				Transparency = 0.6,
			}
		)
		part(
			"GlassR",
			W * 0.3,
			h - 2,
			0.15,
			W * 0.33,
			(h - 2) / 2,
			D / 2 - 0.2,
			{ 200, 226, 240 },
			"Glass",
			{
				Transparency = 0.6,
			}
		)
		part("Fascia", W, 2, 0.4, 0, h - 1, D / 2 - 0.2, dark)
		part("Sign", W * 0.8, 1.2, 0.1, 0, h - 1, D / 2 + 0.05, { 255, 240, 200 }, "Neon")
		part("Counter", W * 0.5, 3.4, 1.2, 0, 1.7, -D / 2 + 1.6, { 120, 92, 70 }, "Wood")
		-- Teto e piso de vitrine (QA de tela 0ao: vista de cima era só
		-- paredes brancas): forro claro com luminárias e uma faixa de cor.
		part("Ceiling", W, 0.3, D, 0, h + 0.15, 0, { 236, 232, 224 }, "SmoothPlastic")
		part("Trim", W + 0.1, 0.4, D + 0.1, 0, h + 0.5, 0, dark, "Metal")
		for _, sx in { -1, 1 } do
			local lamp = part(
				"CeilingLamp",
				W * 0.3,
				0.1,
				0.8,
				sx * W * 0.22,
				h - 0.06,
				0,
				{ 255, 245, 220 },
				"Neon"
			)
			local light = rbx.Instance.new("SurfaceLight")
			light.Face = rbx.Enum.NormalId.Bottom
			light.Range = 12
			light.Brightness = 1.2
			light.Enabled = false
			light:SetAttribute("Night", true)
			light.Parent = lamp
		end
		part("Shelf", W * 0.8, 3, 0.6, 0, 2.5, -D / 2 + 0.5, shade(c, 0.85), "Wood")
	elseif shape == "mallKiosk" then
		-- Quiosque: balcão em volta, coluna e cobertura com letreiro.
		part("Counter", W - 0.4, 3.4, D - 0.4, 0, 1.7, 0, c)
		part("Top", W, 0.2, D, 0, 3.5, 0, { 236, 232, 224 }, "Marble")
		part("Post", 0.4, h - 3.6, 0.4, 0, 3.6 + (h - 3.6) / 2, 0, dark, "Metal")
		part("Roof", W, 0.3, D, 0, h, 0, dark, "Metal")
		part("Sign", W * 0.8, 0.9, 0.1, 0, h - 0.8, D / 2 - 0.1, { 255, 240, 200 }, "Neon")
	elseif shape == "brandFascia" then
		-- Letreiro da marca: o servidor escreve o nome na peça "Sign".
		for _, s in { -1, 1 } do
			part("Post", 0.3, h - 2, 0.3, s * (W / 2 - 0.5), (h - 2) / 2, 0, dark, "Metal")
		end
		part("Board", W, 2.4, 0.5, 0, h - 1.2, 0, c)
		part("Sign", W - 0.4, 2, 0.1, 0, h - 1.2, 0.3, { 16, 18, 26 }, "SmoothPlastic")
		part("Glow", W - 0.2, 0.15, 0.3, 0, h - 2.5, 0.2, { 255, 240, 210 }, "Neon")
	elseif shape == "billboard" then
		for _, s in { -1, 1 } do
			part("Leg", 0.6, h - 6, 0.6, s * (W / 4), (h - 6) / 2, 0, dark, "Metal")
		end
		part("Frame", W, 6, 0.6, 0, h - 3, 0, c, "Metal")
		local sign =
			part("Sign", W - 0.6, 5.4, 0.1, 0, h - 3, 0.35, { 16, 18, 26 }, "SmoothPlastic")
		-- Painel com luz própria já no modelo: fundo azulado iluminado e um
		-- texto padrão. No jogo o BrandService troca o texto pelo nome e a cor
		-- da marca (mesma estrutura "Brand"/"Label").
		local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
		if UDim2 and Vector2 then
			local gui = rbx.Instance.new("SurfaceGui")
			gui.Name = "Brand"
			gui.Face = rbx.Enum.NormalId.Back
			gui.CanvasSize = Vector2.new(600, 120)
			gui.LightInfluence = 0
			gui.Brightness = 1.6
			local backlight = rbx.Instance.new("Frame")
			backlight.Name = "Backlight"
			backlight.Size = UDim2.fromScale(1, 1)
			backlight.BorderSizePixel = 0
			backlight.BackgroundColor3 = rbx.Color3.fromRGB(22, 26, 40)
			backlight.Parent = gui
			local label = rbx.Instance.new("TextLabel")
			label.Name = "Label"
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(0.94, 0.8)
			label.Position = UDim2.fromScale(0.03, 0.1)
			label.TextScaled = true
			if rbx.Font then
				label.FontFace = rbx.Font.fromEnum(rbx.Enum.Font.GothamBlack)
			else
				label.Font = rbx.Enum.Font.GothamBlack
			end
			label.Text = "Empire Tycoon Inc."
			label.TextColor3 = rbx.Color3.fromRGB(255, 200, 70)
			label.ZIndex = 2
			label.Parent = gui
			gui.Parent = sign
		end
		part("Walkway", W, 0.2, 1, 0, h - 6.1, 0.6, dark, "Metal")
		-- Refletores em braços à frente do painel, virados para ele (-Z): de
		-- noite a luz bate na face do outdoor (antes apontava para baixo).
		for _, sx in { -1, 1 } do
			local x = sx * (W / 3)
			part("LampArm", 0.2, 0.2, 2.2, x, h + 0.1, 1.4, dark, "Metal")
			local lampHead = part("Spot", 0.7, 0.5, 0.9, 0, 0, 0, { 255, 240, 210 }, "Neon")
			lampHead.CFrame = base * rbx.CFrame.new(x, h + 0.2, 2.5) * rbx.CFrame.Angles(-0.6, 0, 0)
			local light = rbx.Instance.new("SpotLight")
			light.Face = rbx.Enum.NormalId.Front
			light.Angle = 75
			light.Range = 20
			light.Brightness = 6
			light.Color = rbx.Color3.fromRGB(255, 240, 210)
			light.Enabled = false
			light:SetAttribute("Night", true)
			lampHead:SetAttribute("NightGlow", true)
			light.Parent = lampHead
		end
		-- Faixa de luz embaixo do painel (acende à noite).
		local strip =
			part("LightStrip", W - 1, 0.15, 0.15, 0, h - 5.85, 0.45, { 255, 245, 220 }, "Neon")
		strip:SetAttribute("NightGlow", true)
	elseif shape == "brandPylon" then
		part("Base", W, 0.4, D, 0, 0.2, 0, dark, "Concrete")
		part("Pole", 0.6, h - 3, 0.6, 0, (h - 3) / 2 + 0.4, 0, dark, "Metal")
		part("Board", W * 3, 2.6, 0.5, 0, h - 1.3, 0, c)
		part("Sign", W * 3 - 0.3, 2.2, 0.1, 0, h - 1.3, 0.3, { 16, 18, 26 }, "SmoothPlastic")
	elseif shape == "totem" then
		-- Totem "Você está aqui": coluna com painel (o servidor lista as lojas).
		part("Base", W - 1.4, 0.4, D - 1.6, 0, 0.2, 0, dark, "Metal")
		part("Body", W - 1.8, h - 0.4, 0.6, 0, h / 2 + 0.2, 0, c, "Metal")
		part("Screen", W - 2.2, h - 2.6, 0.1, 0, h / 2 + 0.6, 0.32, { 24, 30, 44 }, "Neon")
	elseif shape == "atm" then
		-- Caixa eletrônico: gabinete, tela (o servidor escreve o estado),
		-- teclado e boca de notas.
		part("Cabinet", W - 0.6, 5.6, D * 0.7, 0, 2.8, -D * 0.1, c, "Metal")
		part("Screen", W - 1.4, 1.2, 0.1, 0, 4.4, D * 0.26, { 20, 40, 60 }, "Neon")
		part("Keypad", W - 1.8, 0.2, 0.6, 0, 3.2, D * 0.3, dark, "Metal")
		part("Slot", W - 2, 0.15, 0.1, 0, 3.7, D * 0.26, { 20, 20, 22 }, "Metal")
		part("Sign", W - 0.6, 0.6, D * 0.7, 0, 5.9, -D * 0.1, { 40, 140, 90 }, "Neon")
	elseif shape == "tellerCounter" then
		-- Guichê: balcão de madeira, vidro de proteção e plaqueta.
		part("Counter", W - 0.2, 3.6, D * 0.8, 0, 1.8, 0, c)
		part("Top", W, 0.2, D, 0, 3.7, 0, { 230, 226, 218 }, "Marble")
		part("Glass", W - 0.4, 2.4, 0.12, 0, 5, 0, { 200, 226, 240 }, "Glass", {
			Transparency = 0.6,
		})
		part("Plate", 1.2, 0.4, 0.1, 0, 6.4, 0, { 255, 214, 120 }, "Neon")
	elseif shape == "stove" then
		-- Fogão industrial com chapa, quatro bocas, panela e coifa.
		part("Body", W - 0.2, 3.2, D * 0.85, 0, 1.6, 0, c, "Metal")
		part("Top", W - 0.1, 0.2, D * 0.9, 0, 3.3, 0, { 40, 40, 44 }, "Metal")
		for n, p in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
			part(
				`Burner{n}`,
				0.9,
				0.12,
				0.9,
				p[1] * W / 4,
				3.46,
				p[2] * D / 5,
				{ 24, 24, 26 },
				"Metal"
			)
		end
		part("Pot", 1, 0.9, 1, -W / 4, 3.95, -D / 5, { 226, 228, 230 }, "Foil")
		part("Hood", W, 0.8, D * 0.7, 0, 7.6, -D * 0.1, { 196, 200, 206 }, "Metal", {
			CanCollide = false,
		})
		part("Knobs", W - 0.8, 0.3, 0.1, 0, 2.6, D * 0.43, dark)
	elseif shape == "pastryCase" then
		-- Vitrine de salgados: base de madeira, vidro curvo, luz quente.
		part("Base", W - 0.2, 2.6, D * 0.8, 0, 1.3, 0, c)
		part("Shelf", W - 0.5, 0.15, D * 0.7, 0, 3, 0, { 226, 228, 230 }, "Metal")
		part("Glass", W - 0.3, 1.4, 0.12, 0, 3.4, D / 2 - 0.3, { 190, 224, 240 }, "Glass", {
			Transparency = 0.5,
		})
		part("Lid", W - 0.3, 0.12, D * 0.7, 0, 4.15, 0, { 190, 224, 240 }, "Glass", {
			Transparency = 0.5,
		})
		part("Glow", W - 0.8, 0.1, D * 0.5, 0, 4.05, 0, { 255, 220, 160 }, "Neon")
	elseif shape == "dockDoor" then
		-- Porta de enrolar de aço: vão largo, enrolada no alto (passagem livre),
		-- batentes amarelo/preto e lâmina de aço com ripas.
		local opening = L - 2.4
		local side = (L - opening) / 2
		local dh = 10
		part("Left", side, h, T, -L / 2 + side / 2, h / 2, edgeZ, c)
		part("Right", side, h, T, L / 2 - side / 2, h / 2, edgeZ, c)
		part("Top", opening, h - dh, T, 0, dh + (h - dh) / 2, edgeZ, c)
		part("Roll", opening, 1.4, 1.4, 0, dh - 0.8, edgeZ + T, { 96, 102, 112 }, "Metal")
		for n = 0, 2 do
			part(
				`Slat{n}`,
				opening,
				0.35,
				0.2,
				0,
				dh - 1.7 - n * 0.4,
				edgeZ + T * 0.6,
				{ 160, 168, 178 },
				"Metal"
			)
		end
		for _, sx in { -1, 1 } do
			part(
				`Guard{sx}`,
				0.5,
				dh,
				T + 0.3,
				sx * (opening / 2 + 0.25),
				dh / 2,
				edgeZ,
				{ 245, 196, 40 },
				"SmoothPlastic"
			)
		end
		part("Sill", opening, 0.12, 2, 0, 0.06, edgeZ + 1, { 245, 196, 40 }, "SmoothPlastic")
		-- Lâmina que desce e sobe (DoorController, atributo Lift): sem colisão,
		-- então nunca prende caixa, NPC nem veículo; luz vermelha/verde ao lado.
		local curtainH = dh - 1.5
		local curtain = part(
			"Curtain",
			opening - 0.1,
			curtainH,
			0.12,
			0,
			curtainH / 2,
			edgeZ + T * 0.3,
			{ 150, 158, 168 },
			"DiamondPlate",
			{ CanCollide = false, CanQuery = false, CanTouch = false }
		)
		curtain:SetAttribute("Lift", curtainH)
		pcall(function()
			curtain:AddTag("EmpireAutoDoor")
		end)
		part(
			"Signal",
			0.5,
			0.5,
			0.3,
			opening / 2 + 0.9,
			dh + 0.6,
			edgeZ + T / 2 + 0.2,
			{ 220, 50, 40 },
			"Neon"
		)
	elseif shape == "counter" then
		part("Body", W - 0.2, h - 0.3, D * 0.8, 0, (h - 0.3) / 2, 0, c)
		part("Top", W, 0.3, D, 0, h - 0.15, 0, { 214, 168, 52 }, "SmoothPlastic")
		part("Register", 1.4, 1, 1, W / 4, h + 0.5, 0, { 30, 30, 36 }, "SmoothPlastic")
	elseif shape == "checkoutLane" then
		-- Caixa de supermercado (realismo R1): o cliente fica na frente (+Z),
		-- o operador atrás (-Z). Esteira à direita (+X) leva os produtos até o
		-- leitor no meio; à esquerda, o ensacador com a sacola. Monitor virado
		-- para o cliente mostra o total (CheckoutController preenche).
		local top = 3.1
		local steel = { 175, 180, 188 }
		local rubber = { 34, 34, 38 }
		-- Ensacador à esquerda (x < e1): poço mais baixo, sem tampo.
		local e0, e1 = -W / 2 + 0.3, -1.7
		local ec = (e0 + e1) / 2
		local low = top - 0.5
		local rightW = W / 2 - 0.1 - e1
		part("Body", rightW, top - 0.2, D - 0.6, e1 + rightW / 2, (top - 0.2) / 2, -0.1, c)
		part("BodyLow", e1 - e0 + 0.2, low, D - 0.6, ec - 0.1, low / 2, -0.1, c)
		part("Kick", W - 0.4, 0.3, D - 0.7, 0, 0.15, -0.05, dark)
		part(
			"Stripe",
			W - 0.2,
			0.25,
			0.06,
			0,
			low - 0.5,
			D / 2 - 0.33,
			{ 214, 168, 52 },
			"SmoothPlastic"
		)
		part("Top", W / 2 - e1, 0.2, D - 0.4, (W / 2 + e1) / 2, top - 0.1, -0.1, steel, "Metal")
		-- Esteira: borracha preta entre dois trilhos, faixas que andam para o leitor.
		local b0, b1 = 0.9, W / 2 - 0.35
		local bl, bc = b1 - b0, (b0 + b1) / 2
		part("Belt", bl, 0.1, 1.7, bc, top + 0.05, 0.25, rubber, "Rubber")
		for _, z in { -0.7, 1.2 } do
			part("BeltRail", bl, 0.22, 0.12, bc, top + 0.1, z, steel, "Metal")
		end
		part("Roller", 1.7, 0.25, 0.25, b0 + 0.1, top + 0.02, 0.25, steel, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
			CFrame = base
				* rbx.CFrame.new(b0 + 0.1, top + 0.02, 0.25)
				* rbx.CFrame.Angles(0, math.pi / 2, 0),
		})
		local gap = bl / 5
		for k = 1, 5 do
			local x = b1 - (k - 0.5) * gap
			local stripe =
				part("BeltStripe", 0.12, 0.02, 1.6, x, top + 0.11, 0.25, { 62, 62, 68 }, "Rubber")
			animatePart(stripe, V3(x, top + 0.11, 0.25), V3(-1, 0, 0), "slide", 0.6, gap)
		end
		part(
			"Divider",
			1.4,
			0.25,
			0.2,
			b1 - 0.9,
			top + 0.22,
			0.95,
			{ 230, 200, 40 },
			"SmoothPlastic"
		)
		-- Leitor: vidro no tampo com a linha vermelha e a torre do scanner.
		part("ScanGlass", 1.0, 0.04, 1.0, 0.15, top + 0.02, 0.2, { 40, 50, 60 }, "Glass", {
			Transparency = 0.2,
		})
		part("ScanLine", 0.9, 0.05, 0.06, 0.15, top + 0.04, 0.2, { 255, 40, 40 }, "Neon")
		part("ScanTower", 1.0, 0.8, 0.25, 0.15, top + 0.4, -0.45, { 40, 42, 48 }, "SmoothPlastic")
		part("ScanWindow", 0.8, 0.5, 0.04, 0.15, top + 0.45, -0.31, { 255, 60, 50 }, "Neon", {
			Transparency = 0.35,
		})
		-- Maquininha de cartão na frente, ao alcance do cliente.
		part("CardStand", 0.15, 0.5, 0.15, 1.0, top + 0.25, 1.35, dark, "Metal")
		part(
			"CardTerminal",
			0.45,
			0.12,
			0.7,
			1.0,
			top + 0.55,
			1.35,
			{ 30, 30, 34 },
			"SmoothPlastic"
		)
		part("CardScreen", 0.32, 0.02, 0.3, 1.0, top + 0.62, 1.2, { 120, 200, 255 }, "Neon")
		-- Monitor do total num poste, tela para o cliente.
		part("MonitorPole", 0.15, 1.3, 0.15, -0.9, top + 0.65, -0.6, dark, "Metal")
		local screen =
			part("Monitor", 1.4, 0.9, 0.15, -0.9, top + 1.6, -0.5, { 22, 22, 26 }, "SmoothPlastic")
		local display = part(
			"Display",
			1.25,
			0.75,
			0.02,
			-0.9,
			top + 1.6,
			-0.415,
			{ 10, 40, 30 },
			"SmoothPlastic"
		)
		local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
		if UDim2 and Vector2 then
			local gui = rbx.Instance.new("SurfaceGui")
			gui.Name = "Total"
			gui.Face = rbx.Enum.NormalId.Back
			gui.CanvasSize = Vector2.new(250, 150)
			gui.LightInfluence = 0
			local label = rbx.Instance.new("TextLabel")
			label.Name = "Text"
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(0.92, 0.8)
			label.Position = UDim2.fromScale(0.04, 0.1)
			label.TextScaled = true
			label.TextColor3 = rbx.Color3.fromRGB(120, 255, 170)
			if rbx.Font then
				label.FontFace = rbx.Font.fromEnum(rbx.Enum.Font.Code)
			end
			label.Text = "$0,00"
			label.Parent = gui
			gui.Parent = display
		end
		screen:SetAttribute("Checkout", true)
		-- Ensacador: poço mais baixo com o suporte de sacola.
		part("BagWell", e1 - e0 + 0.3, 0.12, D - 0.4, ec - 0.05, low + 0.06, -0.1, steel, "Metal")
		for _, x in { e0 + 0.15, e1 - 0.15 } do
			part("BagPost", 0.1, 1.6, 0.1, x, low + 0.8, -0.9, steel, "Metal")
		end
		part("BagBar", e1 - e0 - 0.2, 0.08, 0.08, ec, low + 1.55, -0.9, steel, "Metal")
		local bag = part("Bag", 1.1, 1.0, 0.7, ec, low + 0.62, -0.2, { 196, 160, 112 }, "Cardboard")
		bag:SetAttribute("BagSpot", true)
		-- Luz do caixa (número aceso no alto).
		part("LanePole", 0.15, 2.4, 0.15, W / 2 - 0.3, top + 1.2, -0.7, dark, "Metal")
		local lamp =
			part("LaneLight", 0.6, 0.6, 0.6, W / 2 - 0.3, top + 2.6, -0.7, { 80, 220, 120 }, "Neon")
		lamp:SetAttribute("NightGlow", true)
	elseif shape == "shelf" then
		part("Back", W, h, 0.3, 0, h / 2, back - 0.25, dark)
		part("SideL", 0.3, h, D - 0.4, -W / 2 + 0.15, h / 2, 0, dark)
		part("SideR", 0.3, h, D - 0.4, W / 2 - 0.15, h / 2, 0, dark)
		for n, y in { 0.6, 2.4, 4.2, 5.8 } do
			part(`Board{n}`, W - 0.6, 0.2, D - 0.6, 0, y, 0.1, c)
		end
	elseif shape == "fridge" then
		-- Geladeira vertical aberta por dentro (realismo R1): gabinete, quatro
		-- prateleiras aramadas onde a mercadoria assenta, porta de vidro clara,
		-- puxador e luz no teto interno.
		local inner = { 235, 238, 242 }
		part("Back", W - 0.4, h, 0.3, 0, h / 2, -D / 2 + 0.35, c)
		part("SideL", 0.3, h, D - 0.4, -W / 2 + 0.35, h / 2, 0, c)
		part("SideR", 0.3, h, D - 0.4, W / 2 - 0.35, h / 2, 0, c)
		part("Top", W - 0.4, 0.4, D - 0.4, 0, h - 0.2, 0, c)
		part("Kick", W - 0.4, 0.6, D - 0.4, 0, 0.3, 0, dark)
		part("Liner", W - 1, h - 1.2, 0.05, 0, h / 2, -D / 2 + 0.52, inner, "SmoothPlastic")
		for n, y in { 0.75, 2.15, 3.55, 4.95 } do
			part(`Board{n}`, W - 1, 0.12, D - 1.2, 0, y, -0.05, { 190, 195, 200 }, "Metal")
		end
		part(
			"Door",
			W - 0.8,
			h - 1,
			0.1,
			0,
			h / 2 + 0.1,
			D / 2 - 0.15,
			{ 190, 225, 245 },
			"Glass",
			{
				Transparency = 0.65,
			}
		)
		part("Handle", 0.15, 2.2, 0.15, W / 2 - 0.7, h / 2, D / 2 - 0.02, { 60, 60, 65 }, "Metal")
		part("Glow", W - 1, 0.2, D - 1.2, 0, h - 0.55, -0.05, { 200, 240, 255 }, "Neon")
	elseif shape == "table" then
		part("Top", W - 0.4, 0.3, D - 0.4, 0, h, 0, c)
		local lx, lz = W / 2 - 0.6, D / 2 - 0.6
		for n, p in { { -lx, -lz }, { lx, -lz }, { -lx, lz }, { lx, lz } } do
			part(`Leg{n}`, 0.4, h, 0.4, p[1], h / 2, p[2], dark)
		end
	elseif shape == "chair" then
		part("Seat", 2.2, 0.3, 2.2, 0, 2, 0, c)
		part("Back", 2.2, 2.2, 0.3, 0, 3.1, -1, c)
		part("Base", 0.4, 2, 0.4, 0, 1, 0, dark)
	elseif shape == "plant" then
		part("Pot", 1.8, 1.6, 1.8, 0, 0.8, 0, { 150, 90, 60 }, "SmoothPlastic")
		part("Leaves", 3.2, 3.2, 3.2, 0, 3.2, 0, c, nil, {
			Shape = rbx.Enum.PartType.Ball,
		})
	elseif shape == "lamp" then
		part("Pole", 0.4, h, 0.4, 0, h / 2, 0, { 50, 54, 64 }, "Metal")
		local head = part("Head", 1.8, 0.6, 1.8, 0, h, 0, c)
		local light = rbx.Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 1.5
		light.Color = rbx.Color3.fromRGB(c[1], c[2], c[3])
		light:SetAttribute("Night", true)
		light.Parent = head
		head:SetAttribute("NightGlow", true)
	elseif shape == "stringLights" then
		-- Varal de luzes entre dois postes (acende ao entardecer).
		for _, s in { -1, 1 } do
			part("Post", 0.3, h, 0.3, s * (W / 2 - 0.3), h / 2, 0, dark, "Metal")
		end
		part("Wire", W - 0.6, 0.08, 0.08, 0, h - 0.6, 0, { 30, 30, 30 }, "SmoothPlastic")
		local bulbs = math.max(3, math.floor(W * 1.5))
		for k = 1, bulbs do
			local x = -W / 2 + 0.3 + (W - 0.6) * k / (bulbs + 1)
			local sag = math.sin(math.pi * k / (bulbs + 1)) * 0.5
			local bulb = part("Bulb", 0.35, 0.45, 0.35, x, h - 0.9 - sag, 0, c, "Neon")
			bulb:SetAttribute("NightGlow", true)
			if k % 3 == 2 then
				local light = rbx.Instance.new("PointLight")
				light.Range = 8
				light.Brightness = 0.8
				light.Color = rbx.Color3.fromRGB(c[1], c[2], c[3])
				light:SetAttribute("Night", true)
				light.Parent = bulb
			end
		end
	elseif shape == "groundSpot" then
		-- Refletor de chão: ilumina a fachada de baixo para cima.
		part("Base", W - 0.4, 0.3, D - 0.4, 0, 0.15, 0, dark, "Metal")
		local lens = part("Lens", 0.8, 0.5, 0.8, 0, 0.55, 0, c, "Neon")
		lens:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("SpotLight")
		light.Face = rbx.Enum.NormalId.Top
		light.Angle = 50
		light.Range = 18
		light.Brightness = 2.5
		light.Color = rbx.Color3.fromRGB(c[1], c[2], c[3])
		light:SetAttribute("Night", true)
		light.Parent = lens
	elseif shape == "flowerBed" then
		part("Edge", W, 0.6, D, 0, 0.3, 0, { 150, 140, 130 }, "Concrete")
		part("Soil", W - 0.4, 0.2, D - 0.4, 0, 0.65, 0, { 92, 64, 44 }, "Ground")
		local colors = { c, { 250, 220, 80 }, { 240, 240, 250 }, { 220, 90, 160 } }
		for k = 0, math.floor(W * 2) - 1 do
			local x = -W / 2 + 0.5 + k * 0.5
			local flower = part(
				"Flower",
				0.4,
				0.4,
				0.4,
				x,
				1 + (k % 2) * 0.2,
				(k % 3 - 1) * 0.25,
				colors[k % 4 + 1],
				"SmoothPlastic",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
			flower.CanCollide = false
		end
	elseif shape == "hedge" then
		part("Hedge", W - 0.1, h, D - 0.3, 0, h / 2, 0, c, "Grass")
	elseif shape == "palm" then
		for k = 0, 4 do
			part(
				"Trunk",
				0.9 - k * 0.08,
				h / 5,
				0.9 - k * 0.08,
				k * 0.12,
				h / 10 + k * h / 5,
				0,
				{ 140, 110, 80 },
				"Wood"
			)
		end
		for k = 0, 5 do
			local a = k * math.pi / 3
			local frond = part(
				"Frond",
				0.4,
				0.2,
				3.6,
				math.cos(a) * 1.6 + 0.6,
				h + 0.1,
				math.sin(a) * 1.6,
				c,
				"Grass"
			)
			frond.CFrame = base
				* rbx.CFrame.new(math.cos(a) * 1.6 + 0.6, h + 0.1, math.sin(a) * 1.6)
				* rbx.CFrame.Angles(0, -a + math.pi / 2, 0)
				* rbx.CFrame.Angles(math.rad(-20), 0, 0)
			frond.CanCollide = false
		end
	elseif shape == "fountain" then
		part("Basin", W - 0.2, 1.2, D - 0.2, 0, 0.6, 0, c, "Marble")
		local water = part("Water", W - 1, 0.2, D - 1, 0, 1.15, 0, { 90, 176, 232 }, "Glass")
		water.Transparency = 0.25
		part("Column", 0.8, 2.6, 0.8, 0, 1.6, 0, c, "Marble")
		part("Bowl", 2.2, 0.4, 2.2, 0, 3, 0, c, "Marble")
		local jet = part("Jet", 0.3, 1.2, 0.3, 0, 3.8, 0, { 200, 230, 255 }, "Glass")
		jet.Transparency = 0.4
		jet.CanCollide = false
		-- Bloco invisível na altura de uma pessoa: as rotas dos clientes
		-- contornam o chafariz em vez de subir a borda de 1,2 (QA de tela
		-- cb7785a: boneco andando por cima da água).
		local guard = part("NavGuard", W - 0.2, 5, D - 0.2, 0, 2.5, 0, c, "SmoothPlastic")
		guard.Transparency = 1
		guard.CastShadow = false
	elseif shape == "neonSign" then
		-- Placa de neon "ABERTO" (o texto vem do idioma do cliente pela SignController).
		part("Back", W, h - 0.6, 0.2, 0, (h - 0.6) / 2 + 0.6, -0.2, { 20, 20, 26 }, "SmoothPlastic")
		local tube = part("Tube", W - 0.4, h - 1, 0.1, 0, (h - 0.6) / 2 + 0.6, -0.05, c, "Neon")
		tube.Transparency = 0.6
		tube:SetAttribute("NightGlow", true)
		part("Stand", 0.3, 0.6, 0.6, 0, 0.3, -0.2, dark, "Metal")
	elseif shape == "bench" then
		part("Seat", W - 0.4, 0.4, 1.8, 0, 1.6, 0, c)
		part("LegL", 0.5, 1.4, 1.4, -W / 2 + 0.8, 0.7, 0, dark)
		part("LegR", 0.5, 1.4, 1.4, W / 2 - 0.8, 0.7, 0, dark)
	elseif shape == "planter" then
		part("Box", W - 0.2, 1.6, D - 0.4, 0, 0.8, 0, c)
		part("Green", W - 0.8, 0.9, D - 1, 0, 2, 0, { 70, 150, 80 }, "Grass")
	elseif shape == "stairs" then
		-- Sobe em direção a -Z (r = 0) e chega exatamente no andar de cima.
		-- Degraus visuais + rampa invisível: o personagem sobe andando, sem pular.
		local steps = math.max(1, math.floor(h / Dims.STEP_RISE + 0.5))
		local rise, run = h / steps, D / steps
		for n = 1, steps do
			part(`Step{n}`, W - 0.4, rise * n, run, 0, rise * n / 2, D / 2 - (n - 0.5) * run, c)
		end
		local slope = math.sqrt(D * D + h * h)
		local ramp = part("Ramp", W - 0.4, 0.4, slope, 0, h / 2, 0, c, nil, {
			Transparency = 1,
			CanQuery = false,
		})
		ramp.CFrame = base * rbx.CFrame.new(0, h / 2, 0) * rbx.CFrame.Angles(math.atan2(h, D), 0, 0)
		if item.rails ~= false then
			for _, sx in { -1, 1 } do
				local rail = part(
					`Rail{sx}`,
					0.25,
					0.25,
					slope,
					sx * (W / 2 - 0.3),
					h / 2 + Dims.RAIL_HEIGHT,
					0,
					dark,
					"Metal",
					{ CanCollide = false }
				)
				rail.CFrame = base
					* rbx.CFrame.new(sx * (W / 2 - 0.3), h / 2 + Dims.RAIL_HEIGHT, 0)
					* rbx.CFrame.Angles(math.atan2(h, D), 0, 0)
				for k = 0, 3 do
					local zz = D / 2 - (k + 0.5) * D / 4
					local yy = h * ((k + 0.5) / 4)
					part(
						`Post{sx}_{k}`,
						0.2,
						Dims.RAIL_HEIGHT,
						0.2,
						sx * (W / 2 - 0.3),
						yy + Dims.RAIL_HEIGHT / 2,
						zz,
						dark,
						"Metal",
						{ CanCollide = false }
					)
				end
			end
		end
	elseif shape == "dock" then
		-- Plataforma na altura da carroceria, com para-choques e faixas.
		part("Platform", W, h, D, 0, h / 2, 0, c, "Concrete")
		part(
			"Leveler",
			W * 0.5,
			0.2,
			1.6,
			0,
			h + 0.1,
			-D / 2 + 0.8,
			{ 120, 124, 132 },
			"DiamondPlate"
		)
		for _, sx in { -1, 1 } do
			part(
				`Bumper{sx}`,
				1,
				1.4,
				0.6,
				sx * (W / 2 - 1.2),
				h - 0.9,
				-D / 2 - 0.3,
				{ 30, 30, 34 },
				"Rubber"
			)
			part(
				`Stripe{sx}`,
				0.6,
				0.05,
				D - 0.4,
				sx * (W / 2 - 0.4),
				h + 0.03,
				0,
				{ 255, 196, 61 },
				"SmoothPlastic"
			)
		end
		part("Light", 0.6, 0.6, 0.3, W / 2 - 0.5, h + 0.4, -D / 2 + 0.2, { 255, 140, 60 }, "Neon")
	elseif shape == "parking" then
		-- Vagas antigas, sem piso embaixo, mostram este asfalto; nas novas ele
		-- some dentro do pavimento (um pouco mais baixo, sem disputar a face).
		part("Asphalt", W, h - 0.03, D, 0, (h - 0.03) / 2, 0, c, "Asphalt")
		for _, sx in { -1, 1 } do
			part(
				`Line{sx}`,
				0.4,
				0.05,
				D - 0.6,
				sx * (W / 2 - 0.3),
				h + 0.03,
				0,
				{ 245, 245, 245 },
				"SmoothPlastic"
			)
		end
		part(
			"Entry",
			W - 1,
			0.05,
			0.45,
			0,
			h + 0.03,
			-D / 2 + 0.4,
			{ 60, 190, 255 },
			"SmoothPlastic"
		)
		part("Stop", W - 1.6, 0.5, 0.6, 0, h + 0.25, D / 2 - 1, { 255, 196, 61 }, "Concrete")
	elseif shape == "rack" then
		-- Porta-paletes: colunas, longarinas e paletes com caixas.
		local levels = { 0.3, h / 2, h - 0.4 }
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(
					`Col{sx}{sz}`,
					0.3,
					h,
					0.3,
					sx * (W / 2 - 0.2),
					h / 2,
					sz * (D / 2 - 0.2),
					{ 40, 80, 170 },
					"Metal"
				)
			end
		end
		for n, y in levels do
			part(`Beam{n}`, W - 0.2, 0.3, 0.2, 0, y, -D / 2 + 0.2, { 240, 140, 60 }, "Metal")
			part(`BeamB{n}`, W - 0.2, 0.3, 0.2, 0, y, D / 2 - 0.2, { 240, 140, 60 }, "Metal")
			if n < #levels then
				part(
					`Boxes{n}`,
					W - 1,
					1.8,
					D - 0.8,
					0,
					y + 1.05,
					0,
					{ 196, 150, 100 },
					"Cardboard"
				)
			end
		end
	elseif shape == "pallet" then
		part("Pallet", W - 0.4, 0.5, D - 0.4, 0, 0.25, 0, { 168, 118, 72 }, "WoodPlanks")
		part("Boxes", W - 0.8, h - 0.5, D - 0.8, 0, 0.5 + (h - 0.5) / 2, 0, c, "Cardboard")
		part(
			"Wrap",
			W - 0.7,
			0.1,
			D - 0.7,
			0,
			h + 0.05,
			0,
			{ 220, 230, 240 },
			"Glass",
			{ Transparency = 0.5 }
		)
	elseif shape == "elevator" then
		local floors = (opts and opts.floors) or 1
		local fh = (opts and opts.floorHeight) or h
		local total = floors * fh
		for n, p in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
			part(
				`Pillar{n}`,
				0.6,
				total,
				0.6,
				p[1] * (W / 2 - 0.3),
				total / 2,
				p[2] * (D / 2 - 0.3),
				c
			)
		end
		part(
			"GlassBack",
			W - 1.2,
			total,
			0.2,
			0,
			total / 2,
			-D / 2 + 0.3,
			{ 170, 214, 240 },
			"Glass",
			{
				Transparency = 0.6,
			}
		)
		for level = 0, floors - 1 do
			part(`Landing{level}`, W - 0.4, 0.4, D - 0.4, 0, level * fh + 0.2, 0, dark)
			-- Portas de correr de cada parada (só visuais: abrem quando a
			-- cabine chega; o servidor decide quem embarca).
			-- Uma folha por parada (limite de peças com 10 andares).
			local leaf = part(
				`Door{level}_1`,
				W - 1.2,
				7,
				0.15,
				0,
				level * fh + 3.9,
				D / 2 - 0.35,
				{ 200, 206, 214 },
				"Metal",
				{ CanCollide = false }
			)
			leaf:SetAttribute("Level", level)
			leaf:SetAttribute("Side", 1)
			-- Painel com o andar da cabine e os botões (o aviso "Usar").
			part(
				`Panel{level}`,
				0.6,
				1.2,
				0.2,
				W / 2 - 0.3,
				level * fh + 4,
				D / 2 + 0.05,
				{ 255, 214, 120 },
				"Neon",
				{ CanCollide = false }
			)
		end
		-- Cabine: o piso e o teto andam entre as paradas (no cliente).
		part("Cabin", W - 1.4, 0.3, D - 1.4, 0, 0.5, 0, { 220, 224, 230 }, "Metal", {
			CanCollide = false,
			CanQuery = false,
		})
		part("CabinTop", W - 1.4, 0.3, D - 1.4, 0, 8, 0, { 220, 224, 230 }, "Metal", {
			CanCollide = false,
			CanQuery = false,
		})
	elseif shape == "trashBin" then
		part("Bin", W - 1.6, h - 0.4, D - 1.6, 0, (h - 0.4) / 2, 0, c, "Metal")
		part("Lid", W - 1.4, 0.4, D - 1.4, 0, h - 0.2, 0, dark, "Metal")
	elseif shape == "recyclingBins" then
		local cols = { { 40, 110, 200 }, { 220, 60, 50 }, { 240, 200, 40 } }
		for n = 1, 3 do
			local x = (n - 2) * W / 3
			part(
				`Bin{n}`,
				W / 3 - 0.4,
				h - 0.4,
				D - 1.2,
				x,
				(h - 0.4) / 2,
				0,
				cols[n],
				"SmoothPlastic"
			)
			part(`Lid{n}`, W / 3 - 0.2, 0.3, D - 1, x, h - 0.15, 0, dark)
		end
	elseif shape == "bikeRack" then
		part("Base", W - 0.4, 0.2, 0.6, 0, 0.1, 0, dark, "Metal")
		for n = 1, 4 do
			local x = -W / 2 + n * W / 5
			part(`Hoop{n}`, 0.2, h, 2.4, x, h / 2, 0, c, "Metal")
		end
	elseif shape == "bollard" then
		part("Post", 1, h, 1, 0, h / 2, 0, c, "Metal")
		part("Band", 1.05, 0.3, 1.05, 0, h - 0.8, 0, { 250, 210, 60 }, "Neon")
	elseif shape == "parasolTable" then
		part("Top", W - 2, 0.2, D - 2, 0, 2.8, 0, { 240, 240, 236 }, "SmoothPlastic")
		part("Leg", 0.4, 2.8, 0.4, 0, 1.4, 0, dark, "Metal")
		part("Pole", 0.2, h - 2.8, 0.2, 0, 2.8 + (h - 2.8) / 2, 0, dark, "Metal")
		part("Canopy", W - 0.4, 0.4, D - 0.4, 0, h, 0, c, "Fabric")
		for _, s in { -1, 1 } do
			part(`Chair{s}`, 1.6, 1.8, 1.6, s * (W / 2 - 1), 0.9, 0, shade(c, 0.8))
		end
	elseif shape == "sofa" then
		part("Base", W - 0.4, 1.6, D - 0.6, 0, 0.8, 0.1, c, "Fabric")
		part("Back", W - 0.4, 2, 0.8, 0, 2.4, -D / 2 + 0.7, c, "Fabric")
		for _, s in { -1, 1 } do
			part(`Arm{s}`, 0.8, 2.4, D - 0.6, s * (W / 2 - 0.6), 1.2, 0.1, dark, "Fabric")
		end
	elseif shape == "coffeeTable" then
		part("Top", W - 0.6, 0.3, D - 0.8, 0, 1.6, 0, c, "WoodPlanks")
		for _, s in { { -1, -1 }, { -1, 1 }, { 1, -1 }, { 1, 1 } } do
			part("Leg", 0.3, 1.5, 0.3, s[1] * (W / 2 - 0.6), 0.75, s[2] * (D / 2 - 0.7), dark)
		end
	elseif shape == "bookshelf" then
		part("Back", W - 0.2, h, 0.3, 0, h / 2, -D / 2 + 0.3, c, "WoodPlanks")
		for _, s in { -1, 1 } do
			part(`Side{s}`, 0.3, h, D - 0.6, s * (W / 2 - 0.25), h / 2, 0, c, "WoodPlanks")
		end
		local books = { { 180, 60, 50 }, { 50, 90, 160 }, { 220, 180, 60 }, { 60, 130, 80 } }
		for n = 0, 3 do
			local y = 0.2 + n * (h - 0.4) / 4
			part(`Shelf{n}`, W - 0.6, 0.2, D - 0.6, 0, y, 0, c, "WoodPlanks")
			part(
				`Books{n}`,
				W - 1.2,
				(h - 0.4) / 4 - 0.6,
				D - 1.2,
				0,
				y + (h - 0.4) / 8,
				0,
				books[n + 1]
			)
		end
	elseif shape == "aquarium" then
		part("Stand", W - 0.4, 2.4, D - 0.6, 0, 1.2, 0, c, "WoodPlanks")
		part("Water", W - 0.8, h - 3, D - 1, 0, 2.4 + (h - 2.4) / 2, 0, { 60, 160, 220 }, "Glass", {
			Transparency = 0.45,
		})
		part("Lid", W - 0.6, 0.2, D - 0.8, 0, h, 0, dark)
		for n = 1, 3 do
			part(
				`Fish{n}`,
				0.5,
				0.3,
				0.2,
				-W / 4 + n * 0.8,
				2.4 + n * 0.7,
				0,
				{ 255, 140, 40 },
				"Neon"
			)
		end
	elseif shape == "cactus" then
		part("Pot", 1.4, 1.2, 1.4, 0, 0.6, 0, { 190, 110, 70 }, "Slate")
		part("Stem", 0.8, h - 1.2, 0.8, 0, 1.2 + (h - 1.2) / 2, 0, c, "Grass")
		part("ArmL", 0.5, 1.2, 0.5, -0.6, h * 0.6, 0, c, "Grass")
		part("ArmR", 0.5, 1, 0.5, 0.6, h * 0.5, 0, c, "Grass")
	elseif shape == "coatRack" then
		part("Base", 1.6, 0.2, 1.6, 0, 0.1, 0, dark, "Metal")
		part("Pole", 0.3, h, 0.3, 0, h / 2, 0, c, "WoodPlanks")
		for _, s in { -1, 1 } do
			part(`Hook{s}`, 1.2, 0.2, 0.2, s * 0.5, h - 0.4, 0, dark, "Metal")
		end
	elseif shape == "easel" then
		part("LegL", 0.2, h, 0.2, -0.6, h / 2, 0.2, c, "WoodPlanks")
		part("LegR", 0.2, h, 0.2, 0.6, h / 2, 0.2, c, "WoodPlanks")
		part("Board", 2.2, 2.6, 0.1, 0, h - 1.8, 0.35, { 245, 242, 230 }, "SmoothPlastic")
		part("Art", 1.8, 2, 0.05, 0, h - 1.8, 0.42, { 90, 150, 200 }, "SmoothPlastic")
	elseif shape == "waterCooler" then
		part("Body", W - 2, h - 1.6, D - 2, 0, (h - 1.6) / 2, 0, c, "SmoothPlastic")
		part(
			"Bottle",
			1.2,
			1.6,
			1.2,
			0,
			h - 0.8,
			0,
			{ 140, 200, 240 },
			"Glass",
			{ Transparency = 0.3 }
		)
	elseif shape == "rug" then
		part("Rug", W - 0.4, 0.1, D - 0.4, 0, 0.25, 0, c, "Fabric")
		part("Border", W - 0.8, 0.12, D - 0.8, 0, 0.27, 0, dark, "Fabric")
	elseif shape == "awning" then
		for _, s in { -1, 1 } do
			part(`Post{s}`, 0.3, h, 0.3, s * (W / 2 - 0.3), h / 2, D / 2 - 0.4, dark, "Metal")
		end
		for n = 0, 5 do
			local col = if n % 2 == 0 then c else { 245, 245, 240 }
			part(`Stripe{n}`, W / 6, 0.2, D, -W / 2 + W / 12 + n * W / 6, h, 0, col, "Fabric")
		end
	elseif shape == "cartCorral" then
		for _, s in { -1, 1 } do
			part(`Rail{s}`, W - 0.4, 0.2, 0.2, 0, 3, s * (D / 2 - 0.3), c, "Metal")
			part(`RailLow{s}`, W - 0.4, 0.2, 0.2, 0, 1.4, s * (D / 2 - 0.3), c, "Metal")
		end
		part("End", 0.2, 3, D - 0.4, -W / 2 + 0.3, 1.5, 0, c, "Metal")
		part("Sign", 2, 1, 0.1, -W / 2 + 0.3, 3.8, 0, { 30, 110, 200 }, "SmoothPlastic")
	elseif shape == "newsStand" then
		part("Box", W - 1.2, 3.2, D - 1.6, 0, 1.6, 0, c, "Metal")
		part("Window", W - 1.6, 1.2, 0.1, 0, 2.4, D / 2 - 0.75, { 200, 220, 235 }, "Glass", {
			Transparency = 0.4,
		})
		part("Papers", W - 1.8, 0.8, 0.6, 0, 2.2, D / 2 - 1.1, { 235, 232, 220 })
	elseif shape == "phoneBooth" then
		part("Base", W - 0.6, 0.3, D - 0.6, 0, 0.15, 0, dark, "Metal")
		part("Back", W - 0.6, h - 0.6, 0.2, 0, h / 2, -D / 2 + 0.4, c, "Metal")
		for _, s in { -1, 1 } do
			part(
				`Side{s}`,
				0.2,
				h - 0.6,
				D - 0.8,
				s * (W / 2 - 0.4),
				h / 2,
				0,
				{ 200, 220, 235 },
				"Glass",
				{
					Transparency = 0.5,
				}
			)
		end
		part("Roof", W - 0.4, 0.4, D - 0.4, 0, h - 0.2, 0, c, "Metal")
		part("Phone", 1, 1.4, 0.4, 0, h * 0.55, -D / 2 + 0.7, { 30, 30, 34 }, "Metal")
	elseif shape == "picnicTable" then
		part("Top", W - 1, 0.3, 2.6, 0, 2.6, 0, c, "WoodPlanks")
		for _, s in { -1, 1 } do
			part(`Bench{s}`, W - 1, 0.3, 1.2, 0, 1.6, s * 2.4, c, "WoodPlanks")
			part(`Leg{s}`, 0.4, 2.6, 5.4, s * (W / 2 - 1.2), 1.3, 0, dark, "WoodPlanks")
		end
	elseif shape == "flagPole" then
		part("Base", 2, 0.4, 2, 0, 0.2, 0, dark, "Concrete")
		part("Pole", 0.3, h, 0.3, 0, h / 2, 0, { 200, 204, 210 }, "Metal")
		part("Flag", 0.05, 2.4, 3.6, 0, h - 1.6, 1.9, c, "Fabric")
	elseif shape == "mailbox" then
		part("Post", 0.4, 3, 0.4, 0, 1.5, 0, dark, "Metal")
		part("Box", 1.4, 1.2, 2, 0, 3.6, 0, c, "Metal")
	elseif shape == "hydrant" then
		part(
			"Body",
			1,
			h - 0.6,
			1,
			0,
			(h - 0.6) / 2,
			0,
			c,
			"Metal",
			{ Shape = rbx.Enum.PartType.Cylinder }
		)
		part("Cap", 1.2, 0.6, 1.2, 0, h - 0.3, 0, c, "Metal")
		part("Nozzle", 1.6, 0.4, 0.4, 0, h * 0.5, 0, dark, "Metal")
	elseif shape == "pottedTree" then
		part("Pot", W - 1.4, 1.8, D - 1.4, 0, 0.9, 0, { 120, 120, 128 }, "Concrete")
		part("Trunk", 0.6, h - 4, 0.6, 0, 1.8 + (h - 4) / 2, 0, { 110, 80, 50 }, "Wood")
		part(
			"Crown",
			W - 0.6,
			3.4,
			D - 0.6,
			0,
			h - 1.7,
			0,
			c,
			"Grass",
			{ Shape = rbx.Enum.PartType.Ball }
		)
	elseif shape == "floorClock" then
		part("Case", W - 2, h, D - 2.4, 0, h / 2, 0, c, "WoodPlanks")
		part("Face", 1.4, 1.4, 0.1, 0, h - 1.4, D / 2 - 1.15, { 245, 240, 225 }, "SmoothPlastic")
		part("Pendulum", 0.3, 2, 0.1, 0, h / 2 - 0.6, D / 2 - 1.15, { 210, 170, 70 }, "Metal")
	elseif shape == "piano" then
		part("Body", W - 0.4, 4, D - 1, 0, 2.4, -0.3, c, "SmoothPlastic")
		part("Keys", W - 0.8, 0.3, 1.2, 0, 2.6, D / 2 - 0.9, { 245, 245, 240 }, "SmoothPlastic")
		part("Bench", 3, 1.6, 1.2, 0, 0.8, D / 2 + 0.6, dark, "WoodPlanks")
	elseif shape == "tvStand" then
		part("Cabinet", W - 0.4, 1.8, D - 1.2, 0, 0.9, 0, c, "WoodPlanks")
		part("Screen", W - 1.2, 2.6, 0.2, 0, 3.3, 0, { 20, 22, 28 }, "SmoothPlastic")
		part("Glow", W - 1.6, 2.2, 0.05, 0, 3.3, 0.13, { 70, 120, 200 }, "Neon")
	elseif shape == "barStool" then
		part(
			"Seat",
			1.6,
			0.4,
			1.6,
			0,
			h - 0.2,
			0,
			c,
			"Fabric",
			{ Shape = rbx.Enum.PartType.Cylinder }
		)
		part("Leg", 0.3, h - 0.4, 0.3, 0, (h - 0.4) / 2, 0, dark, "Metal")
		part("Foot", 1.4, 0.2, 1.4, 0, 0.1, 0, dark, "Metal")
	elseif shape == "pedestal" then
		part("Column", W - 1.6, h - 0.4, D - 1.6, 0, (h - 0.4) / 2, 0, c, "Marble")
		part("Top", W - 1.2, 0.4, D - 1.2, 0, h - 0.2, 0, c, "Marble")
		part("Piece", 0.8, 1, 0.8, 0, h + 0.5, 0, { 210, 170, 70 }, "Metal")
	elseif shape == "slide" then
		part("Ladder", 1.6, h, 0.4, 0, h / 2, -D / 2 + 0.6, dark, "Metal")
		part("Deck", 2, 0.3, 1.6, 0, h, -D / 2 + 1.4, c)
		local len = math.sqrt((D - 2.4) ^ 2 + h * h)
		local ang = math.atan2(h, D - 2.4)
		local mid = rbx.CFrame.new(0, h / 2, 0.6) * rbx.CFrame.Angles(-ang, 0, 0)
		local chute = part("Chute", 1.6, 0.2, len, 0, 0, 0, c)
		chute.CFrame = base * mid
	elseif shape == "floorLamp" then
		part("Base", 1.4, 0.2, 1.4, 0, 0.1, 0, dark, "Metal")
		part("Pole", 0.25, h - 1.4, 0.25, 0, (h - 1.4) / 2, 0, dark, "Metal")
		local lampShade = part("Shade", 1.6, 1.2, 1.6, 0, h - 0.8, 0, c, "Fabric")
		local glow = rbx.Instance.new("PointLight")
		glow.Range = 12
		glow.Brightness = 1.2
		glow.Color = rbx.Color3.fromRGB(255, 220, 170)
		glow:SetAttribute("Night", true)
		glow.Parent = lampShade
		lampShade:SetAttribute("NightGlow", true)
	elseif shape == "ottoman" then
		part("Cushion", W - 1.2, 1.4, D - 1.2, 0, 1, 0, c, "Fabric")
		part("Base", W - 1.4, 0.3, D - 1.4, 0, 0.15, 0, dark, "WoodPlanks")
		part("Button", 0.3, 0.1, 0.3, 0, 1.75, 0, dark, "Fabric")
	elseif shape == "sideTable" then
		part(
			"Top",
			2.2,
			0.2,
			2.2,
			0,
			h - 0.1,
			0,
			c,
			nil,
			{ Shape = rbx.Enum.PartType.Cylinder, Size = rbx.Vector3.new(0.2, 2.2, 2.2) }
		).CFrame = base
			* rbx.CFrame.new(0, h - 0.1, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Leg", 0.3, h - 0.2, 0.3, 0, (h - 0.2) / 2, 0, dark, "Metal")
		part("Foot", 1.4, 0.15, 1.4, 0, 0.08, 0, dark, "Metal")
		part("Vase", 0.5, 0.8, 0.5, 0.3, h + 0.4, 0, { 70, 130, 160 }, "Glass")
		part(
			"Flower",
			0.6,
			0.6,
			0.6,
			0.3,
			h + 1,
			0,
			{ 230, 120, 160 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
	elseif shape == "roomDivider" then
		local panel = (W - 0.8) / 3
		for k = -1, 1 do
			local turn = if k == 0 then 0 else k * 0.35
			local frame = part("Panel", panel - 0.1, h - 0.6, 0.2, 0, 0, 0, c, "Fabric")
			frame.CFrame = base
				* rbx.CFrame.new(k * panel * 0.95, (h - 0.6) / 2 + 0.5, math.abs(k) * 0.3)
				* rbx.CFrame.Angles(0, turn, 0)
			local rim = part("Frame", panel, 0.2, 0.3, 0, 0, 0, dark, "WoodPlanks")
			rim.CFrame = frame.CFrame * rbx.CFrame.new(0, (h - 0.6) / 2, 0)
		end
	elseif shape == "umbrellaStand" then
		part("Bin", 1.4, h - 0.6, 1.4, 0, (h - 0.6) / 2, 0, c, "Metal")
		for k, rgb in { { 200, 40, 50 }, { 40, 90, 180 }, { 30, 30, 34 } } do
			local u = part(
				"Umbrella",
				0.4,
				3,
				0.4,
				(k - 2) * 0.35,
				h - 0.2,
				(k % 2) * 0.2 - 0.1,
				rgb,
				"Fabric"
			)
			u.CFrame = u.CFrame * rbx.CFrame.Angles(0.12 * (k - 2), 0, 0.1 * (k - 2))
			part(
				"Handle",
				0.15,
				0.6,
				0.15,
				(k - 2) * 0.35,
				h + 1.5,
				(k % 2) * 0.2 - 0.1,
				dark,
				"WoodPlanks"
			)
		end
	elseif shape == "magazineRack" then
		-- Expositor em degraus: a prateleira de baixo fica mais na frente (+Z),
		-- a de cima mais atrás, para o cliente ver todas as capas.
		part("Back", W - 1, h - 0.2, 0.2, 0, (h - 0.2) / 2, -0.9, c, "Metal")
		for _, x in { -1, 1 } do
			part("Side", 0.15, h - 0.2, 2, x * (W - 1) / 2, (h - 0.2) / 2, 0, c, "Metal")
		end
		for k = 1, 3 do
			local y = k * (h - 0.6) / 3
			local z = 0.75 - (k - 1) * 0.55
			part("Lip", W - 1.1, 0.12, 0.7, 0, y - 0.45, z - 0.1, c, "Metal")
			for m, rgb in { { 220, 80, 60 }, { 60, 150, 210 }, { 240, 200, 70 } } do
				local mag = part("Magazine", 0.8, 1.1, 0.08, 0, 0, 0, rgb, "SmoothPlastic")
				mag.CFrame = base
					* rbx.CFrame.new((m - 2) * 0.95, y + 0.1, z)
					* rbx.CFrame.Angles(-0.25, 0, 0)
			end
		end
	elseif shape == "arcadeCabinet" then
		part("Cabinet", W - 1, h - 0.4, D - 1.4, 0, (h - 0.4) / 2, -0.3, c, "SmoothPlastic")
		part("Screen", W - 1.8, 1.8, 0.1, 0, h - 2, D / 2 - 0.95, { 40, 200, 230 }, "Neon")
		part("Panel", W - 1.2, 0.3, 1, 0, 2.8, D / 2 - 0.6, dark, "SmoothPlastic")
		part("Stick", 0.15, 0.5, 0.15, -0.6, 3.2, D / 2 - 0.5, { 220, 40, 40 }, "SmoothPlastic")
		part("Marquee", W - 1, 0.6, 0.1, 0, h - 0.6, D / 2 - 0.95, { 250, 200, 60 }, "Neon")
	elseif shape == "drinkingFountain" then
		-- Bebedouro de coluna (QA 0k: a versão de parede parecia um caixote no
		-- chão): base, coluna, cuba redonda com bico e botão na frente (+Z).
		part("Base", 1.8, 0.2, 1.8, 0, 0.1, 0, dark, "Metal")
		part("Column", 0.9, h - 1.1, 0.9, 0, (h - 1.1) / 2 + 0.2, 0, c, "Metal")
		local bowl = part("Bowl", 0.5, 2.2, 2.2, 0, h - 0.65, 0.2, c, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
		})
		bowl.CFrame = base
			* rbx.CFrame.new(0, h - 0.65, 0.2)
			* rbx.CFrame.Angles(0, 0, math.rad(90))
		local water = part("Water", 0.05, 1.6, 1.6, 0, h - 0.38, 0.2, { 120, 190, 230 }, "Glass", {
			Shape = rbx.Enum.PartType.Cylinder,
			Transparency = 0.3,
		})
		water.CFrame = base
			* rbx.CFrame.new(0, h - 0.38, 0.2)
			* rbx.CFrame.Angles(0, 0, math.rad(90))
		part("Spout", 0.2, 0.5, 0.2, 0, h - 0.15, -0.3, dark, "Metal")
		part("Button", 0.5, 0.5, 0.15, 0, h - 0.9, 1.3, { 40, 120, 220 }, "SmoothPlastic")
	elseif shape == "mannequin" then
		part("Stand", 1.4, 0.2, 1.4, 0, 0.1, 0, dark, "Metal")
		part("Pole", 0.2, 1.6, 0.2, 0, 1, 0, dark, "Metal")
		part("Legs", 1.1, 1.8, 0.6, 0, 2.6, 0, { 50, 60, 90 }, "Fabric")
		part("Torso", 1.5, 1.8, 0.8, 0, 4.4, 0, { 200, 60, 70 }, "Fabric")
		part(
			"Head",
			0.8,
			0.8,
			0.8,
			0,
			5.7,
			0,
			c,
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
	elseif shape == "basketStack" then
		for k = 0, 4 do
			part("Basket", 2.2, 0.35, 1.5, 0, 0.3 + k * 0.35, 0, c, "SmoothPlastic")
		end
		part("Handle", 2, 0.1, 0.1, 0, 2.2, 0, dark, "Metal")
	elseif shape == "crateStack" then
		part("CrateA", 2.6, 1.8, 2.6, -1.6, 0.9, 0, c, "WoodPlanks")
		part("CrateB", 2.6, 1.8, 2.6, 1.6, 0.9, 0, c, "WoodPlanks")
		local top = part("CrateC", 2.6, 1.8, 2.6, 0, 2.7, 0, c, "WoodPlanks")
		top.CFrame = top.CFrame * rbx.CFrame.Angles(0, 0.2, 0)
		part("Apples", 2.2, 0.3, 2.2, 1.6, 1.85, 0, { 200, 40, 40 }, "SmoothPlastic")
	elseif shape == "barrel" then
		part(
			"Body",
			h - 0.2,
			2.4,
			2.4,
			0,
			(h - 0.2) / 2,
			0,
			c,
			"WoodPlanks",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(0, (h - 0.2) / 2, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		for _, y in { 0.6, h - 0.8 } do
			part(
				"Hoop",
				0.15,
				2.5,
				2.5,
				0,
				y,
				0,
				dark,
				"Metal",
				{ Shape = rbx.Enum.PartType.Cylinder }
			).CFrame = base
				* rbx.CFrame.new(0, y, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
	elseif shape == "birdBath" then
		part("Base", 1.6, 0.3, 1.6, 0, 0.15, 0, c, "Concrete")
		part("Column", 0.6, h - 0.8, 0.6, 0, (h - 0.8) / 2 + 0.3, 0, c, "Concrete")
		part("Bowl", 2.6, 0.4, 2.6, 0, h - 0.3, 0, c, "Concrete")
		part(
			"Water",
			2.2,
			0.1,
			2.2,
			0,
			h - 0.05,
			0,
			{ 90, 160, 210 },
			"Glass",
			{ Transparency = 0.3 }
		)
	elseif shape == "sunLounger" then
		part("Frame", W - 1.4, 0.3, D - 1, 0, 0.9, 0.4, dark, "Metal")
		part("Mat", W - 1.6, 0.25, D - 3, 0, 1.15, 1.2, c, "Fabric")
		local rest = part("Back", W - 1.6, 0.25, 2.6, 0, 0, 0, c, "Fabric")
		rest.CFrame = base * rbx.CFrame.new(0, 1.8, -D / 2 + 1.6) * rbx.CFrame.Angles(0.7, 0, 0)
		for _, z in { -D / 2 + 1, D / 2 - 0.8 } do
			part("Leg", W - 1.4, 0.8, 0.2, 0, 0.4, z, dark, "Metal")
		end
	elseif shape == "swingSet" then
		for _, s in { -1, 1 } do
			local legA = part("Leg", 0.3, h, 0.3, 0, 0, 0, c, "Metal")
			legA.CFrame = base
				* rbx.CFrame.new(s * (W / 2 - 0.4), h / 2, -0.8)
				* rbx.CFrame.Angles(-0.2, 0, 0)
			local legB = part("Leg", 0.3, h, 0.3, 0, 0, 0, c, "Metal")
			legB.CFrame = base
				* rbx.CFrame.new(s * (W / 2 - 0.4), h / 2, 0.8)
				* rbx.CFrame.Angles(0.2, 0, 0)
		end
		part("Beam", W - 0.6, 0.3, 0.3, 0, h - 0.1, 0, c, "Metal")
		for k, x in { -1.6, 1.6 } do
			local pivot, speed = V3(x, h - 0.1, 0), 1.5 + k * 0.25
			for _, p in
				{
					part("Rope", 0.08, h - 2.4, 0.08, x - 0.5, h / 2 + 0.9, 0, dark, "Fabric"),
					part("Rope", 0.08, h - 2.4, 0.08, x + 0.5, h / 2 + 0.9, 0, dark, "Fabric"),
					part("Seat", 1.4, 0.2, 0.7, x, 1.7, 0, { 240, 190, 60 }, "SmoothPlastic"),
				}
			do
				animatePart(p, pivot, V3(1, 0, 0), "swing", speed, 0.18)
			end
		end
	elseif shape == "sandbox" then
		for _, s in { -1, 1 } do
			part("Side", W - 0.4, 0.9, 0.4, 0, 0.45, s * (D / 2 - 0.4), c, "WoodPlanks")
			part("Side", 0.4, 0.9, D - 0.4, s * (W / 2 - 0.4), 0.45, 0, c, "WoodPlanks")
		end
		part("Sand", W - 1.2, 0.6, D - 1.2, 0, 0.3, 0, { 230, 210, 150 }, "Sand")
		part("Bucket", 0.7, 0.7, 0.7, 1.2, 0.95, 0.8, { 230, 60, 60 }, "SmoothPlastic")
		part("Spade", 0.3, 0.1, 1.2, -1, 0.65, -0.6, { 60, 140, 220 }, "SmoothPlastic")
	elseif shape == "firePit" then
		part("Ring", W - 1, 1, D - 1, 0, 0.5, 0, c, "Slate")
		part("Coals", W - 1.8, 0.2, D - 1.8, 0, 1, 0, { 50, 30, 25 }, "Slate")
		local flame = part(
			"Flame",
			1,
			1,
			1,
			0,
			1.4,
			0,
			{ 255, 140, 40 },
			"Neon",
			{ Transparency = 1 }
		)
		-- Acesa só ao entardecer/noite (QA 0k: ficava acesa de dia).
		local fire = rbx.Instance.new("Fire")
		fire.Size = 3
		fire.Heat = 6
		fire.Enabled = false
		fire:SetAttribute("Night", true)
		fire.Parent = flame
		local light = rbx.Instance.new("PointLight")
		light.Range = 14
		light.Brightness = 1.4
		light.Color = rbx.Color3.fromRGB(255, 160, 80)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = flame
	elseif shape == "stoneLantern" then
		part("Base", 1.8, 0.5, 1.8, 0, 0.25, 0, c, "Slate")
		part("Post", 0.8, 2, 0.8, 0, 1.5, 0, c, "Slate")
		local box = part("Light", 1.4, 1.1, 1.4, 0, 3.05, 0, { 255, 220, 150 }, "Neon")
		box:SetAttribute("NightGlow", true)
		local glow = rbx.Instance.new("PointLight")
		glow.Range = 10
		glow.Brightness = 1
		glow.Color = rbx.Color3.fromRGB(255, 210, 150)
		glow:SetAttribute("Night", true)
		glow.Parent = box
		part("Roof", 2.2, 0.5, 2.2, 0, 3.85, 0, c, "Slate")
		part("Cap", 0.6, 0.5, 0.6, 0, 4.35, 0, c, "Slate")
	elseif shape == "globeStand" then
		part("Base", 1.4, 0.3, 1.4, 0, 0.15, 0, { 110, 75, 45 }, "WoodPlanks")
		part("Stem", 0.25, 1.6, 0.25, 0, 1.1, 0, { 110, 75, 45 }, "WoodPlanks")
		local globe = part("Globe", 2, 2, 2, 0, 2.9, 0, c, nil, { Shape = rbx.Enum.PartType.Ball })
		globe.CFrame = globe.CFrame * rbx.CFrame.Angles(0, 0, 0.4)
		part("Land", 1.1, 0.9, 0.6, 0.35, 3.1, 0.7, { 80, 160, 80 }, "SmoothPlastic")
		part("Meridian", 0.15, 2.4, 0.15, 0, 2.9, -1.05, { 200, 170, 80 }, "Metal")
	elseif shape == "telescope" then
		for k = 0, 2 do
			local a = k * 2 * math.pi / 3
			local leg = part("Leg", 0.15, 3.4, 0.15, 0, 0, 0, dark, "Metal")
			leg.CFrame = base
				* rbx.CFrame.new(math.cos(a) * 0.6, 1.6, math.sin(a) * 0.6)
				* rbx.CFrame.Angles(math.sin(a) * 0.3, 0, -math.cos(a) * 0.3)
		end
		local tube = part("Tube", 0.6, 0.6, 3.2, 0, 0, 0, c, "Metal")
		tube.CFrame = base * rbx.CFrame.new(0, 3.6, 0.4) * rbx.CFrame.Angles(0.35, 0, 0)
		local lens = part("Lens", 0.75, 0.75, 0.3, 0, 0, 0, dark, "Metal")
		lens.CFrame = tube.CFrame * rbx.CFrame.new(0, 0, 1.6)
	elseif shape == "drumKit" then
		local kick =
			part("Kick", 1.4, 2.2, 2.2, 0, 1.1, 0, c, nil, { Shape = rbx.Enum.PartType.Cylinder })
		kick.CFrame = base * rbx.CFrame.new(0, 1.1, 0) * rbx.CFrame.Angles(0, math.pi / 2, 0)
		for _, x in { -1.6, 1.6 } do
			local drum =
				part("Tom", 0.7, 1.3, 1.3, 0, 0, 0, c, nil, { Shape = rbx.Enum.PartType.Cylinder })
			drum.CFrame = base * rbx.CFrame.new(x, 2.4, 0.4) * rbx.CFrame.Angles(0, 0, math.pi / 2)
			part("Stand", 0.15, 3.2, 0.15, x * 1.5, 1.6, -0.4, dark, "Metal")
			local cymbal = part(
				"Cymbal",
				0.08,
				1.8,
				1.8,
				0,
				0,
				0,
				{ 210, 180, 80 },
				"Metal",
				{ Shape = rbx.Enum.PartType.Cylinder }
			)
			cymbal.CFrame = base
				* rbx.CFrame.new(x * 1.5, 3.3, -0.4)
				* rbx.CFrame.Angles(0, 0, math.pi / 2 - 0.15)
		end
		part("Stool", 1.2, 1.4, 1.2, 0, 0.7, -1.4, dark, "Fabric")
	elseif shape == "guitarStand" then
		part("Base", 1.4, 0.2, 1, 0, 0.1, 0, dark, "Metal")
		local body = part("Body", 1.5, 1.9, 0.4, 0, 1.3, 0.1, c, "WoodPlanks")
		body.CFrame = body.CFrame * rbx.CFrame.Angles(-0.12, 0, 0)
		part(
			"Hole",
			0.5,
			0.5,
			0.05,
			0,
			1.5,
			0.35,
			{ 30, 20, 15 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		local neck = part("Neck", 0.3, 1.8, 0.2, 0, 3.1, -0.1, { 60, 40, 25 }, "WoodPlanks")
		neck.CFrame = neck.CFrame * rbx.CFrame.Angles(-0.12, 0, 0)
		part("Rest", 0.2, 3.4, 0.2, 0, 1.8, -0.5, dark, "Metal")
	elseif shape == "jukebox" then
		part("Body", W - 1, h - 1.6, D - 1.6, 0, (h - 1.6) / 2, -0.2, c, "SmoothPlastic")
		local arch = part(
			"Arch",
			h - 4.4,
			W - 1,
			D - 1.6,
			0,
			0,
			0,
			c,
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Cylinder }
		)
		arch.Size = rbx.Vector3.new(D - 1.6, W - 1, W - 1)
		arch.CFrame = base * rbx.CFrame.new(0, h - 1.6, -0.2) * rbx.CFrame.Angles(0, math.pi / 2, 0)
		part("Glass", W - 1.6, 1.4, 0.1, 0, h - 2.6, D / 2 - 0.95, { 255, 210, 120 }, "Neon")
		part("Grille", W - 1.6, 1.2, 0.1, 0, 1.2, D / 2 - 0.95, dark, "Metal")
		for _, x in { -1, 1 } do
			part(
				"Tube",
				0.2,
				h - 2.4,
				0.15,
				x * (W / 2 - 0.6),
				(h - 2.4) / 2 + 0.4,
				D / 2 - 0.95,
				{ 80, 200, 255 },
				"Neon"
			)
		end
	elseif shape == "hotDogCart" then
		part("Cart", W - 1, 2.4, D - 1.4, 0, 1.6, 0, c, "Metal")
		part("Grill", W - 2, 0.2, D - 1.8, 0, 2.9, 0, dark, "Metal")
		for k = -2, 2 do
			part("Sausage", 0.25, 0.25, 1, k * 0.45, 3.1, 0, { 180, 80, 50 }, "SmoothPlastic")
		end
		part("Pole", 0.15, h - 2.8, 0.15, 0, 2.8 + (h - 2.8) / 2, 0, dark, "Metal")
		part(
			"Parasol",
			5,
			0.3,
			5,
			0,
			h - 0.15,
			0,
			{ 220, 60, 60 },
			"Fabric",
			{ Shape = rbx.Enum.PartType.Cylinder, Size = rbx.Vector3.new(0.3, 5, 5) }
		).CFrame = base
			* rbx.CFrame.new(0, h - 0.15, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		for _, x in { -1, 1 } do
			part(
				"Wheel",
				0.3,
				1.2,
				1.2,
				x * (W / 2 - 0.4),
				0.6,
				0,
				dark,
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Cylinder }
			)
		end
	elseif shape == "balloonBunch" then
		part("Weight", 0.8, 0.5, 0.8, 0, 0.25, 0, dark, "Metal")
		for k, rgb in
			{
				{ 240, 80, 120 },
				{ 80, 170, 240 },
				{ 250, 210, 60 },
				{ 120, 220, 120 },
				{ 200, 120, 240 },
			}
		do
			local a = k * 1.25
			local top =
				rbx.Vector3.new(math.cos(a) * 0.9, h - 1.2 - (k % 2) * 0.7, math.sin(a) * 0.9)
			local mid = top / 2 + rbx.Vector3.new(0, 0.25, 0)
			local cord = part(
				"String",
				0.05,
				top.Magnitude,
				0.05,
				0,
				0,
				0,
				{ 240, 240, 240 },
				"SmoothPlastic"
			)
			cord.CFrame = base * rbx.CFrame.lookAt(mid, top) * rbx.CFrame.Angles(math.pi / 2, 0, 0)
			part(
				"Balloon",
				1.2,
				1.4,
				1.2,
				top.X,
				top.Y + 0.5,
				top.Z,
				rgb,
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
	elseif shape == "giftPile" then
		for k, spec in
			{
				{ -0.8, 1.6, 1.4, c },
				{ 0.9, 1.2, 1.1, { 60, 120, 200 } },
				{ 0, 1, 0.9, { 240, 200, 60 } },
			}
		do
			local y = if k == 3 then 1.6 + spec[3] / 2 else spec[3] / 2
			part("Box", spec[2], spec[3], spec[2], spec[1], y, 0, spec[4], "SmoothPlastic")
			part(
				"Ribbon",
				spec[2] + 0.04,
				spec[3] + 0.04,
				0.2,
				spec[1],
				y,
				0,
				{ 250, 250, 250 },
				"Fabric"
			)
		end
	elseif shape == "trafficCone" then
		part("Base", 1.4, 0.15, 1.4, 0, 0.08, 0, c, "SmoothPlastic")
		for k = 0, 3 do
			local size = 1.1 - k * 0.22
			local rgb = if k == 2 then { 245, 245, 245 } else c
			part(
				"Ring",
				size,
				0.45,
				size,
				0,
				0.38 + k * 0.45,
				0,
				rgb,
				if k == 2 then "Neon" else "SmoothPlastic"
			)
		end
	elseif shape == "roadBarrier" then
		for _, x in { -1, 1 } do
			local legA = part("Leg", 0.25, h, 0.25, 0, 0, 0, dark, "Metal")
			legA.CFrame = base
				* rbx.CFrame.new(x * (W / 2 - 0.6), h / 2, 0)
				* rbx.CFrame.Angles(0.25, 0, 0)
			local legB = part("Leg", 0.25, h, 0.25, 0, 0, 0, dark, "Metal")
			legB.CFrame = base
				* rbx.CFrame.new(x * (W / 2 - 0.6), h / 2, 0)
				* rbx.CFrame.Angles(-0.25, 0, 0)
		end
		for k = 0, 5 do
			part(
				"Stripe",
				(W - 0.6) / 6,
				0.9,
				0.12,
				-W / 2 + 0.3 + (k + 0.5) * (W - 0.6) / 6,
				h - 0.6,
				0.35,
				if k % 2 == 0 then { 230, 50, 40 } else c,
				"SmoothPlastic"
			)
		end
		local lamp =
			part("Lamp", 0.4, 0.4, 0.4, W / 2 - 0.6, h + 0.2, 0.35, { 255, 170, 40 }, "Neon")
		lamp:SetAttribute("NightGlow", true)
	elseif shape == "tireStack" then
		for k = 0, 3 do
			local tire = part(
				"Tire",
				0.7,
				2.6,
				2.6,
				0,
				0,
				0,
				c,
				"Fabric",
				{ Shape = rbx.Enum.PartType.Cylinder }
			)
			tire.CFrame = base
				* rbx.CFrame.new((k % 2) * 0.15, 0.35 + k * 0.7, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
			local hub = part(
				"Rim",
				0.72,
				1.2,
				1.2,
				0,
				0,
				0,
				{ 150, 150, 155 },
				"Metal",
				{ Shape = rbx.Enum.PartType.Cylinder }
			)
			hub.CFrame = tire.CFrame
		end
	elseif shape == "toolCart" then
		part("Body", W - 1, h - 1.2, D - 1.6, 0, (h - 1.2) / 2 + 0.6, 0, c, "Metal")
		for k = 1, 4 do
			part(
				"Drawer",
				W - 1.3,
				0.05,
				0.05,
				0,
				0.6 + k * (h - 1.2) / 5,
				D / 2 - 0.78,
				dark,
				"Metal"
			)
		end
		part("Wrench", 0.2, 0.1, 1.4, -0.4, h - 0.55, 0, { 190, 190, 195 }, "Metal")
		part("Hammer", 0.2, 0.2, 1.2, 0.4, h - 0.5, 0, { 120, 80, 50 }, "WoodPlanks")
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				part(
					"Caster",
					0.4,
					0.5,
					0.4,
					x * (W / 2 - 0.7),
					0.25,
					z * (D / 2 - 1),
					dark,
					"SmoothPlastic"
				)
			end
		end
	elseif shape == "stepLadder" then
		for _, z in { -1, 1 } do
			for _, x in { -1, 1 } do
				local rail = part("Rail", 0.2, h, 0.2, 0, 0, 0, c, "Metal")
				rail.CFrame = base
					* rbx.CFrame.new(x * 0.8, h / 2, z * 0.5)
					* rbx.CFrame.Angles(z * 0.17, 0, 0)
			end
		end
		for k = 1, 4 do
			part("Step", 1.8, 0.15, 0.6, 0, k * (h / 5), 0.5 - k * 0.1, c, "Metal")
		end
		part("Top", 1.9, 0.2, 0.8, 0, h, 0, dark, "SmoothPlastic")
	elseif shape == "wheelbarrow" then
		local tub = part("Tub", W - 1.2, 1.2, 2.6, 0, 1.5, 0.6, c, "Metal")
		tub.CFrame = tub.CFrame * rbx.CFrame.Angles(0.08, 0, 0)
		part("Soil", W - 1.5, 0.2, 2.3, 0, 2, 0.6, { 90, 60, 40 }, "Ground")
		local wheel = part(
			"Wheel",
			0.4,
			1.2,
			1.2,
			0,
			0.6,
			D / 2 - 0.9,
			dark,
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Cylinder }
		)
		wheel.CFrame = base * rbx.CFrame.new(0, 0.6, D / 2 - 0.9)
		for _, x in { -1, 1 } do
			part("Handle", 0.2, 0.2, 3.4, x * 1, 1.4, -D / 2 + 2, dark, "Metal")
			part("Foot", 0.2, 1, 0.2, x * 1, 0.5, -0.6, dark, "Metal")
		end
	elseif shape == "dogHouse" then
		part("Box", W - 0.8, 2.4, D - 0.8, 0, 1.2, 0, c, "WoodPlanks")
		part("Door", 1.2, 1.6, 0.1, 0, 0.8, D / 2 - 0.38, { 30, 20, 15 }, "SmoothPlastic")
		for _, s in { -1, 1 } do
			local roof = part(
				"Roof",
				(W - 0.4) / 2 + 0.6,
				0.25,
				D - 0.2,
				0,
				0,
				0,
				{ 170, 60, 50 },
				"WoodPlanks"
			)
			roof.CFrame = base
				* rbx.CFrame.new(s * (W - 0.4) / 4.4, 2.9, 0)
				* rbx.CFrame.Angles(0, 0, -s * 0.6)
		end
		part("Bowl", 0.8, 0.3, 0.8, 1, 0.15, D / 2 + 0.6, { 60, 120, 200 }, "SmoothPlastic")
	elseif shape == "birdhousePost" then
		part("Post", 0.4, h - 1.6, 0.4, 0, (h - 1.6) / 2, 0, { 110, 80, 55 }, "WoodPlanks")
		part("House", 1.3, 1.4, 1.3, 0, h - 1, 0, c, "WoodPlanks")
		part(
			"Hole",
			0.4,
			0.4,
			0.05,
			0,
			h - 0.9,
			0.66,
			{ 20, 15, 10 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		for _, s in { -1, 1 } do
			local roof = part("Roof", 1.1, 0.15, 1.6, 0, 0, 0, { 170, 60, 50 }, "WoodPlanks")
			roof.CFrame = base
				* rbx.CFrame.new(s * 0.4, h - 0.05, 0)
				* rbx.CFrame.Angles(0, 0, -s * 0.7)
		end
	elseif shape == "bustStatue" then
		part("Pedestal", 1.6, 3, 1.6, 0, 1.5, 0, c, "Marble")
		part("Cap", 2, 0.3, 2, 0, 3.15, 0, c, "Marble")
		part("Shoulders", 1.8, 0.9, 1, 0, 3.75, 0, c, "Marble")
		part("Neck", 0.5, 0.5, 0.5, 0, 4.4, 0, c, "Marble")
		part("Head", 1, 1.2, 1, 0, 5.15, 0, c, "Marble", { Shape = rbx.Enum.PartType.Ball })
	elseif shape == "plantStand" then
		for k = 1, 3 do
			local y = k * 1.3
			local z = 0.6 - k * 0.45
			part("Shelf", W - 1, 0.15, 0.9, 0, y, z, c, "WoodPlanks")
			for _, x in { -0.8, 0.8 } do
				part("Pot", 0.6, 0.6, 0.6, x, y + 0.38, z, { 170, 95, 60 }, "SmoothPlastic")
				part(
					"Leaves",
					0.9,
					0.9,
					0.9,
					x,
					y + 0.95,
					z,
					{ 70, 150, 70 },
					"Grass",
					{ Shape = rbx.Enum.PartType.Ball }
				)
			end
		end
		for _, x in { -1, 1 } do
			local side = part("Side", 0.15, h - 1, 0.15, 0, 0, 0, c, "WoodPlanks")
			side.CFrame = base
				* rbx.CFrame.new(x * (W / 2 - 0.5), (h - 1) / 2, 0)
				* rbx.CFrame.Angles(0.3, 0, 0)
		end
	elseif shape == "neonArrow" then
		part("Post", 0.3, h - 2, 0.3, 0, (h - 2) / 2, -0.4, dark, "Metal")
		part("Base", 1.4, 0.2, 1.4, 0, 0.1, -0.4, dark, "Metal")
		local shaft = part("Shaft", 2.4, 0.5, 0.3, -0.3, h - 1.2, 0, c, "Neon")
		shaft:SetAttribute("NightGlow", true)
		for _, s in { -1, 1 } do
			local head = part("Head", 1.2, 0.45, 0.3, 0, 0, 0, c, "Neon")
			head:SetAttribute("NightGlow", true)
			head.CFrame = base
				* rbx.CFrame.new(0.95, h - 1.2 + s * 0.35, 0)
				* rbx.CFrame.Angles(0, 0, s * 0.7)
		end
		local glow = rbx.Instance.new("PointLight")
		glow.Range = 10
		glow.Brightness = 1
		glow.Color = rbx.Color3.fromRGB(c[1], c[2], c[3])
		glow.Enabled = false
		glow:SetAttribute("Night", true)
		glow.Parent = shaft
	elseif shape == "chalkboardSign" then
		for _, s in { -1, 1 } do
			local board = part("Board", 2.2, h - 0.2, 0.15, 0, 0, 0, c, "SmoothPlastic")
			board.CFrame = base
				* rbx.CFrame.new(0, (h - 0.2) / 2, s * 0.45)
				* rbx.CFrame.Angles(s * 0.22, 0, 0)
			local frame = part("Frame", 2.4, 0.15, 0.2, 0, 0, 0, { 140, 95, 60 }, "WoodPlanks")
			frame.CFrame = board.CFrame * rbx.CFrame.new(0, (h - 0.2) / 2, 0)
			local chalk =
				part("Chalk", 1.6, 0.08, 0.02, 0, 0, 0, { 245, 245, 240 }, "SmoothPlastic")
			chalk.CFrame = board.CFrame * rbx.CFrame.new(0, 0.4, s * 0.09)
		end
	elseif shape == "infoBoard" then
		for _, x in { -1, 1 } do
			part("Leg", 0.3, h, 0.3, x * (W / 2 - 0.6), h / 2, 0, c, "WoodPlanks")
		end
		part("Cork", W - 1.4, 3, 0.2, 0, h - 2, 0, { 190, 150, 100 }, "Fabric")
		part("Roof", W - 0.6, 0.3, 1, 0, h + 0.1, 0, c, "WoodPlanks")
		for k, rgb in { { 245, 245, 240 }, { 250, 220, 90 }, { 140, 200, 240 }, { 245, 160, 160 } } do
			part(
				"Poster",
				1,
				1.2,
				0.05,
				-W / 2 + 1.4 + (k - 1) * ((W - 2.8) / 3),
				h - 2 + (k % 2) * 0.5 - 0.2,
				0.13,
				rgb,
				"SmoothPlastic"
			)
		end
	elseif shape == "cashSafe" then
		part("Body", W - 1, h - 0.4, D - 1, 0, (h - 0.4) / 2 + 0.2, 0, c, "Metal")
		part(
			"Door",
			W - 1.4,
			h - 0.8,
			0.1,
			0,
			(h - 0.4) / 2 + 0.2,
			D / 2 - 0.45,
			shade(c, 1.15),
			"Metal"
		)
		local dial = part(
			"Dial",
			0.15,
			0.7,
			0.7,
			0,
			0,
			0,
			{ 200, 200, 205 },
			"Metal",
			{ Shape = rbx.Enum.PartType.Cylinder }
		)
		dial.CFrame = base
			* rbx.CFrame.new(0, h / 2 + 0.3, D / 2 - 0.35)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		part("Handle", 0.15, 0.8, 0.15, 0.7, h / 2 - 0.4, D / 2 - 0.35, { 200, 200, 205 }, "Metal")
	elseif shape == "coinRide" then
		part("Base", W - 0.6, 0.8, D - 0.8, 0, 0.4, 0, { 60, 60, 70 }, "SmoothPlastic")
		part("Car", W - 1, 1.4, D - 2.4, 0, 1.5, 0.2, c, "SmoothPlastic")
		part("Hood", W - 1.2, 0.8, 1.6, 0, 1.8, D / 2 - 1.6, c, "SmoothPlastic")
		part("Seat", W - 1.6, 0.6, 1.2, 0, 2.4, -0.6, { 30, 30, 34 }, "Fabric")
		part(
			"Wheel",
			0.2,
			0.9,
			0.9,
			0,
			3,
			0.6,
			dark,
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(0, 3, 0.6)
			* rbx.CFrame.Angles(0, math.pi / 2, 0.6)
		part("CoinBox", 0.8, 1.6, 0.8, W / 2 - 0.6, 1.6, -D / 2 + 0.8, { 250, 200, 60 }, "Metal")
	elseif shape == "photoBooth" then
		part("Booth", W - 0.6, h - 0.4, D - 2.6, 0, (h - 0.4) / 2, -1, c, "SmoothPlastic")
		part("Roof", W - 0.4, 0.4, D - 1, 0, h - 0.2, -0.2, c, "SmoothPlastic")
		part(
			"Curtain",
			W - 1,
			h - 1.4,
			0.15,
			0,
			(h - 1.4) / 2 + 0.6,
			D / 2 - 1.5,
			{ 170, 30, 40 },
			"Fabric"
		)
		part("Sign", W - 1, 0.8, 0.1, 0, h - 0.9, D / 2 - 1.35, { 255, 220, 120 }, "Neon")
		part("Slot", 0.6, 1, 0.1, W / 2 - 0.4, 3, -1, dark, "Metal")
	elseif shape == "selfKiosk" then
		part("Base", 1.8, 0.3, 1.4, 0, 0.15, 0, dark, "Metal")
		part("Column", 1.2, h - 2.8, 0.6, 0, (h - 2.8) / 2 + 0.3, -0.2, c, "SmoothPlastic")
		local head = part("Head", 1.8, 2.6, 0.6, 0, h - 1.3, 0, c, "SmoothPlastic")
		head.CFrame = head.CFrame * rbx.CFrame.Angles(-0.2, 0, 0)
		local screen = part("Screen", 1.5, 2, 0.05, 0, 0, 0, { 70, 160, 230 }, "Neon")
		screen.CFrame = head.CFrame * rbx.CFrame.new(0, 0.1, 0.32)
	elseif shape == "phoneCharger" then
		part("Cabinet", W - 1.2, h - 0.4, D - 1.6, 0, (h - 0.4) / 2 + 0.2, 0, c, "SmoothPlastic")
		for row = 0, 2 do
			for col = -1, 1 do
				part(
					"Door",
					0.8,
					0.8,
					0.08,
					col * 0.9,
					1.4 + row * 1,
					D / 2 - 0.78,
					{ 220, 240, 235 },
					"Glass",
					{ Transparency = 0.3 }
				)
			end
		end
		part("Logo", W - 1.6, 0.4, 0.05, 0, h - 0.6, D / 2 - 0.78, { 255, 255, 255 }, "Neon")
	elseif shape == "evCharger" then
		part("Base", 1.4, 0.3, 1, 0, 0.15, 0, dark, "Concrete")
		part("Body", 1.2, h - 0.6, 0.7, 0, (h - 0.6) / 2 + 0.3, 0, c, "SmoothPlastic")
		part("Screen", 0.8, 0.8, 0.05, 0, h - 1.4, 0.37, { 60, 220, 140 }, "Neon")
		part("Holster", 0.4, 0.6, 0.3, 0.4, h / 2, 0.45, dark, "SmoothPlastic")
		part("Cable", 0.15, h / 2, 0.15, 0.5, h / 4 + 0.3, 0.6, { 30, 30, 30 }, "SmoothPlastic")
	elseif shape == "parkedBike" then
		for _, z in { -1.6, 1.6 } do
			part(
				"Wheel",
				0.15,
				2.4,
				2.4,
				0,
				1.2,
				z,
				{ 30, 30, 32 },
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Cylinder }
			)
		end
		local tube = part("Frame", 0.2, 0.2, 3.4, 0, 2.2, 0, c, "Metal")
		tube.CFrame = tube.CFrame * rbx.CFrame.Angles(0.15, 0, 0)
		part("Down", 0.2, 1.5, 0.2, 0, 1.6, -0.4, c, "Metal")
		part("Seat", 0.5, 0.2, 0.9, 0, 3, -0.7, dark, "Fabric")
		part("Bars", 1.6, 0.15, 0.15, 0, 3.1, 1.4, dark, "Metal")
		part("Stand", 0.1, 1.1, 0.1, 0.4, 0.55, -0.2, dark, "Metal")
	elseif shape == "scooter" then
		part("Deck", 0.8, 0.2, 2.6, 0, 0.45, 0, c, "Metal")
		for _, z in { -1.3, 1.3 } do
			part(
				"Wheel",
				0.2,
				0.8,
				0.8,
				0,
				0.4,
				z,
				dark,
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Cylinder }
			)
		end
		part("Stem", 0.2, h - 0.6, 0.2, 0, (h - 0.6) / 2 + 0.5, 1.3, c, "Metal")
		part("Bars", 1.6, 0.15, 0.15, 0, h - 0.1, 1.3, dark, "Metal")
		local light = part("Light", 0.3, 0.3, 0.1, 0, h - 0.6, 1.42, { 255, 250, 220 }, "Neon")
		light:SetAttribute("NightGlow", true)
	elseif shape == "parkedMotorcycle" then
		for _, z in { -2.2, 2.2 } do
			part(
				"Wheel",
				0.5,
				2.2,
				2.2,
				0,
				1.1,
				z,
				{ 25, 25, 28 },
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Cylinder }
			)
		end
		part("Body", 1, 1.4, 3, 0, 2.2, 0, c, "SmoothPlastic")
		part("Seat", 0.9, 0.3, 1.8, 0, 3.05, -0.6, dark, "Fabric")
		part("Box", 1.8, 1.6, 1.6, 0, 3.6, -2, { 240, 240, 240 }, "SmoothPlastic")
		part("Bars", 2, 0.15, 0.15, 0, 3.6, 1.7, dark, "Metal")
		local lamp = part("Lamp", 0.5, 0.5, 0.2, 0, 3, 2, { 255, 250, 220 }, "Neon")
		lamp:SetAttribute("NightGlow", true)
	elseif shape == "busShelter" then
		for _, x in { -1, 1 } do
			part("Post", 0.3, h, 0.3, x * (W / 2 - 0.5), h / 2, -D / 2 + 0.6, c, "Metal")
			part("Post", 0.3, h, 0.3, x * (W / 2 - 0.5), h / 2, D / 2 - 0.6, c, "Metal")
			part(
				"SideGlass",
				0.1,
				h - 2,
				D - 1.4,
				x * (W / 2 - 0.5),
				h / 2 + 0.6,
				0,
				{ 200, 225, 240 },
				"Glass",
				{ Transparency = 0.6 }
			)
		end
		part(
			"BackGlass",
			W - 1.2,
			h - 2,
			0.1,
			0,
			h / 2 + 0.6,
			-D / 2 + 0.6,
			{ 200, 225, 240 },
			"Glass",
			{ Transparency = 0.6 }
		)
		part("Roof", W, 0.3, D + 0.4, 0, h + 0.15, 0, c, "Metal")
		part("Bench", W - 3, 0.3, 1, 0, 1.6, -D / 2 + 1.3, { 150, 110, 70 }, "WoodPlanks")
		local map =
			part("Map", 2, 2.6, 0.12, W / 2 - 2, 4, -D / 2 + 0.72, { 240, 245, 250 }, "Neon")
		map:SetAttribute("NightGlow", true)
	elseif shape == "bulkBins" then
		part("Rack", W - 0.6, h - 0.4, 1.2, 0, (h - 0.4) / 2, -D / 2 + 1, c, "Metal")
		for k = -1, 1 do
			local x = k * (W - 1.6) / 3
			part(
				"Bin",
				1.8,
				3,
				1.4,
				x,
				h - 2.2,
				-D / 2 + 1.9,
				{ 220, 235, 240 },
				"Glass",
				{ Transparency = 0.4 }
			)
			part(
				"Grain",
				1.6,
				1.8,
				1.2,
				x,
				h - 2.7,
				-D / 2 + 1.9,
				({ { 210, 170, 90 }, { 120, 70, 40 }, { 240, 230, 200 } })[k + 2],
				"Sand"
			)
			part("Lever", 0.2, 0.6, 0.5, x, h - 4, -D / 2 + 2.6, dark, "Metal")
		end
	elseif shape == "fruitStand" then
		local tray = part("Tray", W - 0.8, 0.3, D - 0.6, 0, 2.6, 0.2, c, "WoodPlanks")
		tray.CFrame = tray.CFrame * rbx.CFrame.Angles(0.25, 0, 0)
		for k, rgb in { { 220, 40, 40 }, { 250, 170, 40 }, { 250, 230, 70 }, { 110, 190, 60 } } do
			local pile = part("Fruit", (W - 1.4) / 4, 0.6, D - 1.4, 0, 0, 0, rgb, "SmoothPlastic")
			pile.CFrame = tray.CFrame
				* rbx.CFrame.new(-W / 2 + 0.7 + (k - 0.5) * (W - 1.4) / 4, 0.45, 0)
		end
		for _, x in { -1, 1 } do
			part("Leg", 0.3, 2.4, 0.3, x * (W / 2 - 0.6), 1.2, D / 2 - 0.5, c, "WoodPlanks")
			part("Post", 0.25, h, 0.25, x * (W / 2 - 0.6), h / 2, -D / 2 + 0.5, c, "WoodPlanks")
		end
		local awning = part("Awning", W, 0.15, D + 0.4, 0, h, 0.2, { 40, 150, 90 }, "Fabric")
		awning.CFrame = awning.CFrame * rbx.CFrame.Angles(-0.2, 0, 0)
	elseif shape == "trophyCase" then
		part("Cabinet", W - 0.8, h - 0.2, D - 1.6, 0, (h - 0.2) / 2, -0.2, c, "WoodPlanks")
		part(
			"Glass",
			W - 1.2,
			h - 1.6,
			0.1,
			0,
			h / 2 + 0.3,
			D / 2 - 0.95,
			{ 220, 235, 245 },
			"Glass",
			{ Transparency = 0.6 }
		)
		for k = 1, 3 do
			part(
				"Shelf",
				W - 1.2,
				0.1,
				D - 2,
				0,
				k * (h - 1) / 3.6 + 0.6,
				-0.2,
				shade(c, 1.2),
				"WoodPlanks"
			)
			part(
				"Cup",
				0.6,
				0.8,
				0.6,
				-0.5 + (k % 2),
				k * (h - 1) / 3.6 + 1.05,
				0,
				{ 220, 180, 60 },
				"Metal"
			)
			part(
				"CupB",
				0.4,
				0.5,
				0.4,
				0.6 - (k % 2),
				k * (h - 1) / 3.6 + 0.9,
				0,
				{ 190, 190, 200 },
				"Metal"
			)
		end
	elseif shape == "securityGate" then
		for _, x in { -1.1, 1.1 } do
			part("Base", 0.9, 0.4, 0.9, x, 0.2, 0, dark, "SmoothPlastic")
			part(
				"Panel",
				0.3,
				h - 0.6,
				1,
				x,
				(h - 0.6) / 2 + 0.4,
				0,
				c,
				"SmoothPlastic",
				{ Transparency = 0.2 }
			)
			local led = part("Led", 0.32, 0.3, 0.3, x, h - 0.4, 0, { 80, 200, 255 }, "Neon")
			led:SetAttribute("NightGlow", true)
		end
	elseif shape == "queueStanchion" then
		for _, x in { -1, 1 } do
			part("Foot", 1, 0.2, 1, x * (W / 2 - 0.6), 0.1, 0, dark, "Metal")
			part("Post", 0.25, h - 0.2, 0.25, x * (W / 2 - 0.6), (h - 0.2) / 2, 0, c, "Metal")
			part("Cap", 0.35, 0.2, 0.35, x * (W / 2 - 0.6), h, 0, c, "Metal")
		end
		part("Belt", W - 1.4, 0.35, 0.05, 0, h - 0.4, 0, { 180, 30, 40 }, "Fabric")
	elseif shape == "wetFloorSign" then
		for _, s in { -1, 1 } do
			local panel = part("Panel", 1.4, h - 0.1, 0.1, 0, 0, 0, c, "SmoothPlastic")
			panel.CFrame = base
				* rbx.CFrame.new(0, (h - 0.1) / 2, s * 0.3)
				* rbx.CFrame.Angles(s * 0.25, 0, 0)
			local mark = part("Mark", 0.5, 0.5, 0.02, 0, 0, 0, { 30, 30, 30 }, "SmoothPlastic")
			mark.CFrame = panel.CFrame
				* rbx.CFrame.new(0, 0.1, s * 0.06)
				* rbx.CFrame.Angles(0, 0, math.pi / 4)
		end
	elseif shape == "cardboardDisplay" then
		part("Base", W - 1.2, 1, D - 1.4, 0, 0.5, 0, c, "Cardboard")
		for k = 1, 3 do
			part("Tier", W - 1.2 - k * 0.2, 0.15, D - 1.6, 0, 0.6 + k * 1, 0.1, c, "Cardboard")
			for m = -1, 1 do
				part(
					"Pack",
					0.6,
					0.8,
					0.4,
					m * 0.75,
					1.1 + k * 1,
					0.3,
					({ { 220, 60, 50 }, { 250, 200, 60 }, { 70, 140, 220 } })[m + 2],
					"SmoothPlastic"
				)
			end
		end
		part("Header", W - 1, 1, 0.1, 0, h - 0.5, -D / 2 + 0.75, { 240, 60, 60 }, "Cardboard")
	elseif shape == "iceChest" then
		part("Body", W - 1, 1.4, D - 1.6, 0, 0.7, 0, c, "SmoothPlastic")
		part("Rim", W - 0.9, 0.2, D - 1.5, 0, 1.45, 0, { 245, 245, 245 }, "SmoothPlastic")
		part("Ice", W - 1.3, 0.2, D - 1.9, 0, 1.4, 0, { 220, 240, 250 }, "Ice")
		for k = -1, 1 do
			part(
				"Can",
				0.35,
				0.6,
				0.35,
				k * 0.6,
				1.6,
				(k % 2) * 0.3,
				({ { 220, 40, 40 }, { 60, 160, 70 }, { 60, 110, 210 } })[k + 2],
				"Metal"
			)
		end
		local lid = part("Lid", W - 0.9, 0.25, D - 1.5, 0, 0, 0, c, "SmoothPlastic")
		lid.CFrame = base
			* rbx.CFrame.new(0, 2.1, -D / 2 + 0.6)
			* rbx.CFrame.Angles(-1.2, 0, 0)
			* rbx.CFrame.new(0, 0, (D - 1.5) / 2)
	elseif shape == "beanBag" then
		-- Pufe: base larga e baixa, assento afundado e encosto em rolo atrás.
		part("Bag", 1, W - 1, D - 1, 0, 0.5, 0, c, "Fabric", { Shape = rbx.Enum.PartType.Cylinder }).CFrame = base
			* rbx.CFrame.new(0, 0.5, 0)
			* rbx.CFrame.Angles(0, 0, math.rad(90))
		part("Seat", 0.4, W - 1.6, D - 1.6, 0, 1.15, 0.2, shade(c, 0.9), "Fabric", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 1.15, 0.2)
			* rbx.CFrame.Angles(0, 0, math.rad(90))
		local roll = part(
			"Back",
			W - 1.4,
			1.4,
			1.4,
			0,
			0,
			0,
			c,
			"Fabric",
			{ Shape = rbx.Enum.PartType.Cylinder }
		)
		roll.CFrame = base * rbx.CFrame.new(0, 1.5, -(D / 2 - 1.3)) * rbx.CFrame.Angles(0.5, 0, 0)
		part("Seam", 0.06, 0.2, W - 1.2, 0, 1.4, 0.2, shade(c, 0.7), "Fabric")
	elseif shape == "rockingChair" then
		for _, x in { -1, 1 } do
			local rocker = part("Rocker", 0.2, 0.2, 3.2, x * 0.9, 0.3, 0, dark, "WoodPlanks")
			rocker.CFrame = rocker.CFrame * rbx.CFrame.Angles(0.08, 0, 0)
			part("Leg", 0.2, 1.4, 0.2, x * 0.9, 1, 0.8, c, "WoodPlanks")
			part("Leg", 0.2, 1.4, 0.2, x * 0.9, 1, -0.8, c, "WoodPlanks")
			part("Arm", 0.2, 0.15, 1.8, x * 0.9, 2.4, 0.1, c, "WoodPlanks")
		end
		part("Seat", 2, 0.2, 1.8, 0, 1.7, 0, c, "WoodPlanks")
		local backrest = part("BackRest", 2, 2.2, 0.2, 0, 0, 0, c, "WoodPlanks")
		backrest.CFrame = base * rbx.CFrame.new(0, 2.8, -0.95) * rbx.CFrame.Angles(-0.15, 0, 0)
	elseif shape == "officeChair" then
		for k = 0, 4 do
			local a = k * 2 * math.pi / 5
			part(
				"Spoke",
				0.2,
				0.15,
				1.1,
				math.sin(a) * 0.55,
				0.35,
				math.cos(a) * 0.55,
				dark,
				"Metal"
			).CFrame = base
				* rbx.CFrame.new(math.sin(a) * 0.55, 0.35, math.cos(a) * 0.55)
				* rbx.CFrame.Angles(0, a, 0)
			part(
				"Caster",
				0.25,
				0.25,
				0.25,
				math.sin(a) * 1.05,
				0.13,
				math.cos(a) * 1.05,
				dark,
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
		part("Gas", 0.3, 1.2, 0.3, 0, 1, 0, dark, "Metal")
		part("Seat", 2, 0.4, 2, 0, 1.8, 0, c, "Fabric")
		part("Back", 1.9, 2, 0.3, 0, 3, -0.9, c, "Fabric")
		for _, x in { -1, 1 } do
			part("Arm", 0.2, 0.15, 1.2, x * 1, 2.5, 0, dark, "SmoothPlastic")
		end
	elseif shape == "filingCabinet" then
		part("Body", W - 1.4, h - 0.2, D - 1.2, 0, (h - 0.2) / 2, 0, c, "Metal")
		for k = 0, 3 do
			local y = 0.3 + (k + 0.5) * (h - 0.6) / 4
			part(
				"Drawer",
				W - 1.6,
				(h - 0.6) / 4 - 0.12,
				0.08,
				0,
				y,
				D / 2 - 0.58,
				shade(c, 1.1),
				"Metal"
			)
			part("Pull", 0.8, 0.12, 0.12, 0, y + 0.2, D / 2 - 0.5, { 60, 60, 66 }, "Metal")
		end
	elseif shape == "printerStation" then
		part("Stand", W - 1, 2, D - 1.2, 0, 1, 0, dark, "SmoothPlastic")
		part("Printer", W - 1, 1.4, D - 1.4, 0, 2.7, 0, c, "SmoothPlastic")
		part("Scanner", W - 1.2, 0.2, D - 1.6, 0, 3.5, 0, shade(c, 0.9), "SmoothPlastic")
		part("Paper", 1.6, 0.1, 1, 0, 2.3, D / 2 - 0.5, { 255, 255, 255 }, "SmoothPlastic")
		part("Panel", 0.8, 0.1, 0.5, W / 2 - 0.9, 3.45, D / 2 - 0.8, { 60, 160, 230 }, "Neon")
	elseif shape == "whiteboard" then
		for _, x in { -1, 1 } do
			part("Leg", 0.2, h - 0.5, 0.2, x * (W / 2 - 0.5), (h - 0.5) / 2 + 0.3, 0, dark, "Metal")
			part("Foot", 0.2, 0.2, 1.6, x * (W / 2 - 0.5), 0.3, 0, dark, "Metal")
		end
		part("Board", W - 1.2, 3, 0.15, 0, h - 2, 0, c, "SmoothPlastic")
		part("Frame", W - 1, 0.15, 0.25, 0, h - 0.45, 0, { 180, 180, 185 }, "Metal")
		part("Tray", W - 1.4, 0.15, 0.4, 0, h - 3.55, 0.2, { 180, 180, 185 }, "Metal")
		for k, rgb in { { 30, 80, 200 }, { 200, 40, 40 }, { 30, 140, 60 } } do
			part(
				"Note",
				1.4,
				0.1,
				0.02,
				-1 + (k - 1) * 0.3,
				h - 1.2 - k * 0.5,
				0.09,
				rgb,
				"SmoothPlastic"
			)
		end
	elseif shape == "projectorScreen" then
		for k = 0, 2 do
			local a = k * 2 * math.pi / 3
			local leg = part("Leg", 0.12, 2.4, 0.12, 0, 0, 0, dark, "Metal")
			leg.CFrame = base
				* rbx.CFrame.new(math.cos(a) * 0.5, 1.1, math.sin(a) * 0.5)
				* rbx.CFrame.Angles(math.sin(a) * 0.35, 0, -math.cos(a) * 0.35)
		end
		part("Mast", 0.2, h - 1.8, 0.2, 0, (h - 1.8) / 2 + 1.8, 0, dark, "Metal")
		part("Case", W - 0.6, 0.4, 0.4, 0, 2.2, 0.3, dark, "Metal")
		part("Screen", W - 0.8, h - 3, 0.1, 0, (h - 3) / 2 + 2.4, 0.3, c, "SmoothPlastic")
		part("Border", W - 0.8, 0.15, 0.12, 0, h - 0.68, 0.3, { 30, 30, 32 }, "SmoothPlastic")
		part("Bar", W - 0.6, 0.2, 0.2, 0, h - 0.5, 0.3, dark, "Metal")
	elseif shape == "podium" then
		part("Base", 2.4, 0.3, 2, 0, 0.15, 0, dark, "WoodPlanks")
		part("Body", 2, h - 0.8, 1.6, 0, (h - 0.8) / 2 + 0.3, 0, c, "WoodPlanks")
		local top = part("Top", 2.4, 0.2, 1.8, 0, h - 0.3, 0, dark, "WoodPlanks")
		top.CFrame = top.CFrame * rbx.CFrame.Angles(0.2, 0, 0)
		part("Mic", 0.12, 1, 0.12, 0.6, h + 0.3, -0.3, { 30, 30, 34 }, "Metal")
		part("Emblem", 0.8, 0.8, 0.05, 0, h - 1.6, 0.82, { 210, 175, 70 }, "Metal")
	elseif shape == "micStand" then
		part(
			"Base",
			1,
			0.15,
			1,
			0,
			0.08,
			0,
			c,
			"Metal",
			{ Shape = rbx.Enum.PartType.Cylinder, Size = rbx.Vector3.new(0.15, 1, 1) }
		).CFrame = base
			* rbx.CFrame.new(0, 0.08, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Pole", 0.12, h - 0.8, 0.12, 0, (h - 0.8) / 2, 0, c, "Metal")
		local boom = part("Boom", 0.1, 0.1, 1.2, 0, h - 0.7, 0.4, c, "Metal")
		boom.CFrame = boom.CFrame * rbx.CFrame.Angles(0.3, 0, 0)
		part("Mic", 0.3, 0.3, 0.5, 0, h - 0.5, 0.95, { 160, 160, 170 }, "Metal")
	elseif shape == "speakerTower" then
		part("Cabinet", W - 1.4, h - 0.2, D - 1.6, 0, (h - 0.2) / 2, 0, c, "SmoothPlastic")
		for k, size in { 1.8, 1.8, 0.8 } do
			local cone = part(
				"Driver",
				0.1,
				size,
				size,
				0,
				0,
				0,
				{ 60, 60, 66 },
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Cylinder }
			)
			cone.CFrame = base
				* rbx.CFrame.new(0, k * 1.6 - 0.2, D / 2 - 0.78)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		local led = part("Led", 0.2, 0.2, 0.05, 0, h - 0.5, D / 2 - 0.78, { 80, 200, 255 }, "Neon")
		led:SetAttribute("NightGlow", true)
	elseif shape == "djBooth" then
		part("Desk", W - 0.8, 3, D - 1.6, 0, 1.5, 0, c, "SmoothPlastic")
		local front =
			part("Front", W - 0.8, 2.4, 0.1, 0, 1.4, D / 2 - 0.78, { 160, 60, 220 }, "Neon")
		front:SetAttribute("NightGlow", true)
		for _, x in { -1, 1 } do
			part("Deck", 1.4, 0.2, 1.4, x * 1.6, 3.1, 0, dark, "SmoothPlastic")
			part(
				"Disc",
				0.05,
				1.1,
				1.1,
				x * 1.6,
				3.25,
				0,
				{ 20, 20, 20 },
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Cylinder }
			).CFrame = base
				* rbx.CFrame.new(x * 1.6, 3.25, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		part("Mixer", 1, 0.25, 1.2, 0, 3.12, 0, { 50, 50, 56 }, "SmoothPlastic")
		part("Laptop", 1, 0.7, 0.1, 0, 3.6, -0.4, { 200, 200, 205 }, "Metal")
	elseif shape == "discoBall" then
		part("Base", 1.2, 0.2, 1.2, 0, 0.1, 0, { 30, 30, 34 }, "Metal")
		part("Pole", 0.15, h - 2, 0.15, 0, (h - 2) / 2, 0, { 30, 30, 34 }, "Metal")
		part("Arm", 0.12, 0.12, 1.2, 0, h - 2, 0.5, { 30, 30, 34 }, "Metal")
		part(
			"Ball",
			1.8,
			1.8,
			1.8,
			0,
			h - 1.1,
			1,
			c,
			"Foil",
			{ Shape = rbx.Enum.PartType.Ball, Reflectance = 0.6 }
		)
		local spot = rbx.Instance.new("PointLight")
		spot.Range = 12
		spot.Brightness = 0.8
		spot.Color = rbx.Color3.fromRGB(200, 120, 255)
		spot:SetAttribute("Night", true)
		spot.Parent = model:FindFirstChild("Ball")
	elseif shape == "mirrorStand" then
		part("Frame", 2.4, h - 0.4, 0.3, 0, (h - 0.4) / 2 + 0.3, 0, c, "Metal")
		part(
			"Mirror",
			2,
			h - 0.8,
			0.05,
			0,
			(h - 0.4) / 2 + 0.3,
			0.17,
			{ 220, 230, 235 },
			"Glass",
			{ Reflectance = 0.5 }
		)
		local leg = part("Leg", 0.2, h - 1, 0.2, 0, 0, 0, c, "Metal")
		leg.CFrame = base * rbx.CFrame.new(0, (h - 1) / 2, -0.8) * rbx.CFrame.Angles(-0.25, 0, 0)
	elseif shape == "massageChair" then
		-- Concha lateral escura (cor de detalhe) com estofado claro; a pessoa senta
		-- olhando para +Z, encosto reclinado atrás e apoio das pernas na frente.
		part("Plinth", W - 0.8, 0.5, D - 2, 0, 0.25, 0, dark, "SmoothPlastic")
		for _, x in { -1, 1 } do
			local sx = x * (W / 2 - 0.65)
			part("Shell", 0.7, 2, 4.2, sx, 1.5, 0.3, dark, "SmoothPlastic")
			local roll = part("ShellTop", 0.7, 0.7, 4.2, sx, 2.5, 0.3, dark, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			})
			roll.CFrame = base
				* rbx.CFrame.new(sx, 2.5, 0.3)
				* rbx.CFrame.Angles(0, math.rad(90), 0)
			part("ArmPad", 0.5, 0.25, 3.4, sx, 2.9, 0.5, c, "Fabric")
			part("Stripe", 0.05, 0.25, 3.8, x * (W / 2 - 0.29), 1.6, 0.3, { 200, 170, 90 }, "Metal")
		end
		local inner = W - 2.7
		part("Seat", inner, 0.6, 2.8, 0, 1.3, 0.6, c, "Fabric")
		part("SeatPad", inner - 0.2, 0.25, 2.4, 0, 1.7, 0.6, shade(c, 1.08), "Fabric")
		local recline = base * rbx.CFrame.new(0, 3.4, -1.6) * rbx.CFrame.Angles(-0.4, 0, 0)
		local shell = part("BackShell", W - 1.4, 4.6, 0.8, 0, 0, 0, dark, "SmoothPlastic")
		shell.CFrame = recline
		local cushion = part("BackPad", inner, 3.6, 0.45, 0, 0, 0, c, "Fabric")
		cushion.CFrame = recline * rbx.CFrame.new(0, -0.2, 0.6)
		for k = 0, 2 do
			local roller =
				part("Roller", inner - 0.3, 0.12, 0.12, 0, 0, 0, shade(c, 0.85), "Fabric")
			roller.CFrame = recline * rbx.CFrame.new(0, -1.2 + k * 1.1, 0.85)
		end
		local head = part("Headrest", inner - 0.2, 0.9, 0.6, 0, 0, 0, shade(c, 1.08), "Fabric")
		head.CFrame = recline * rbx.CFrame.new(0, 2.05, 0.6)
		local hood = part("Hood", W - 1.4, 0.4, 1.4, 0, 0, 0, dark, "SmoothPlastic")
		hood.CFrame = recline * rbx.CFrame.new(0, 2.45, 0.45)
		local legs = base * rbx.CFrame.new(0, 0.95, D / 2 - 1.55) * rbx.CFrame.Angles(0.75, 0, 0)
		local legShell = part("LegShell", inner + 0.2, 0.5, 2.2, 0, 0, 0, dark, "SmoothPlastic")
		legShell.CFrame = legs
		local legPad = part("LegPad", inner - 0.1, 0.25, 1.9, 0, 0, 0, c, "Fabric")
		legPad.CFrame = legs * rbx.CFrame.new(0, 0.35, 0)
		part("Remote", 0.4, 0.2, 0.7, W / 2 - 0.65, 3.05, 1.6, { 30, 30, 34 }, "SmoothPlastic")
		local screen = part("Screen", 0.3, 0.05, 0.4, 0, 0, 0, { 80, 200, 255 }, "Neon")
		screen.CFrame = base * rbx.CFrame.new(W / 2 - 0.65, 3.16, 1.6)
		screen:SetAttribute("NightGlow", true)
	elseif shape == "sanitizerStand" then
		part("Base", 1.2, 0.2, 1.2, 0, 0.1, 0, dark, "Metal")
		part("Pole", 0.25, h - 1.4, 0.25, 0, (h - 1.4) / 2, 0, c, "Metal")
		part("Dispenser", 0.8, 1.2, 0.6, 0, h - 0.8, 0.1, c, "SmoothPlastic")
		part("Window", 0.4, 0.5, 0.05, 0, h - 0.7, 0.42, { 120, 200, 240 }, "Glass")
		part("Tray", 0.6, 0.1, 0.4, 0, h - 1.5, 0.3, dark, "SmoothPlastic")
	elseif shape == "firstAidStation" then
		part("Cabinet", W - 1.4, 2.6, 0.9, 0, h - 1.5, -D / 2 + 0.8, c, "SmoothPlastic")
		part("CrossV", 0.4, 1.4, 0.05, 0, h - 1.4, -D / 2 + 1.27, { 40, 170, 80 }, "SmoothPlastic")
		part("CrossH", 1.4, 0.4, 0.05, 0, h - 1.4, -D / 2 + 1.27, { 40, 170, 80 }, "SmoothPlastic")
		part("Post", 0.3, h - 2.8, 0.3, 0, (h - 2.8) / 2, -D / 2 + 0.8, dark, "Metal")
		part("Base", 1.4, 0.2, 1.2, 0, 0.1, -D / 2 + 0.9, dark, "Metal")
	elseif shape == "fireExtinguisher" then
		part("Stand", 1, 0.2, 1, 0, 0.1, 0, dark, "Metal")
		part("Tank", 0.7, 1.8, 0.7, 0, 1.1, 0, c, "SmoothPlastic")
		part("Valve", 0.3, 0.4, 0.3, 0, 2.2, 0, { 30, 30, 30 }, "Metal")
		part("Hose", 0.12, 1.2, 0.12, 0.35, 1.6, 0.2, { 30, 30, 30 }, "SmoothPlastic")
		part("Sign", 0.9, 0.6, 0.05, 0, 2.8, -0.4, { 200, 30, 30 }, "SmoothPlastic")
	elseif shape == "shoeBench" then
		part("Cushion", W - 1, 0.5, D - 1.8, 0, 1.55, 0, c, "Fabric")
		part("Frame", W - 0.9, 0.2, D - 1.7, 0, 1.2, 0, dark, "WoodPlanks")
		for _, x in { -1, 1 } do
			part("Leg", 0.3, 1.1, D - 1.8, x * (W / 2 - 0.6), 0.55, 0, dark, "WoodPlanks")
		end
		part(
			"Mirror",
			1.4,
			1,
			0.1,
			W / 2 - 1.2,
			0.5,
			D / 2 - 0.85,
			{ 220, 230, 235 },
			"Glass",
			{ Reflectance = 0.5 }
		)
	elseif shape == "suitcaseStack" then
		part("Large", 2.4, 1, 1.6, 0, 0.5, 0, c, "SmoothPlastic")
		part("Medium", 2, 0.8, 1.4, 0.1, 1.4, 0, { 170, 60, 50 }, "SmoothPlastic")
		part("Small", 1.4, 0.7, 1, -0.1, 2.15, 0, { 200, 170, 110 }, "Fabric")
		part("Handle", 0.6, 0.3, 0.1, -0.1, 2.65, 0, dark, "Metal")
		part("Tag", 0.3, 0.4, 0.05, 1.21, 0.6, 0, { 250, 220, 80 }, "SmoothPlastic")
	elseif shape == "bonsaiTable" then
		part("Table", 2.6, 0.3, 2, 0, 1.4, 0, c, "WoodPlanks")
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				part("Leg", 0.25, 1.25, 0.25, x * 1.1, 0.63, z * 0.8, c, "WoodPlanks")
			end
		end
		part("Pot", 1.6, 0.4, 1, 0, 1.75, 0, { 70, 90, 120 }, "SmoothPlastic")
		local trunk = part("Trunk", 0.3, 1.1, 0.3, 0, 2.4, 0, { 100, 70, 45 }, "WoodPlanks")
		trunk.CFrame = trunk.CFrame * rbx.CFrame.Angles(0, 0, 0.35)
		part(
			"Crown",
			1.8,
			0.7,
			1.2,
			0.3,
			3,
			0,
			{ 60, 130, 60 },
			"Grass",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part(
			"CrownB",
			1,
			0.5,
			0.8,
			-0.5,
			2.7,
			0.2,
			{ 70, 145, 70 },
			"Grass",
			{ Shape = rbx.Enum.PartType.Ball }
		)
	elseif shape == "pergola" then
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				part(
					"Post",
					0.5,
					h,
					0.5,
					x * (W / 2 - 0.5),
					h / 2,
					z * (D / 2 - 0.5),
					c,
					"WoodPlanks"
				)
			end
			part("Beam", 0.4, 0.6, D, x * (W / 2 - 0.5), h - 0.3, 0, c, "WoodPlanks")
		end
		for k = 0, 5 do
			part(
				"Slat",
				W + 0.4,
				0.3,
				0.3,
				0,
				h + 0.15,
				-D / 2 + 0.5 + k * (D - 1) / 5,
				c,
				"WoodPlanks"
			)
		end
		for k = 0, 3 do
			part(
				"Vine",
				1.4,
				1,
				1.4,
				-W / 2 + 1 + k * (W - 2) / 3,
				h + 0.3,
				(k % 2 - 0.5) * 2,
				{ 70, 150, 70 },
				"Grass",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
	elseif shape == "gazebo" then
		-- Hexágono: deque redondo, 6 colunas, vigas no alto e telhado em
		-- degraus (discos cada vez menores) que formam um cone limpo.
		local r = math.min(W, D) / 2 - 1
		local roofColor = { 120, 60, 50 }
		local deck = part("Deck", 0.6, W - 0.6, D - 0.6, 0, 0.3, 0, c, "WoodPlanks", {
			Shape = rbx.Enum.PartType.Cylinder,
		})
		deck.CFrame = base * rbx.CFrame.new(0, 0.3, 0) * rbx.CFrame.Angles(0, 0, math.rad(90))
		part("Step", 3, 0.3, 1, 0, 0.15, D / 2 - 0.4, c, "WoodPlanks")
		local postH = h - 3.6
		local side = r
		local apothem = r * math.cos(math.pi / 6)
		for k = 0, 5 do
			local a = k * math.pi / 3
			part(
				"Post",
				0.45,
				postH,
				0.45,
				math.cos(a) * r,
				0.6 + postH / 2,
				math.sin(a) * r,
				c,
				"WoodPlanks"
			)
			local a2 = a + math.pi / 6
			local mid = rbx.CFrame.new(math.cos(a2) * apothem, 0, math.sin(a2) * apothem)
				* rbx.CFrame.Angles(0, -a2 + math.pi / 2, 0)
			local beam = part("Beam", side + 0.4, 0.4, 0.35, 0, 0, 0, c, "WoodPlanks")
			beam.CFrame = base * rbx.CFrame.new(0, 0.6 + postH - 0.2, 0) * mid
			if k ~= 1 then
				-- k = 1 deixa a abertura na frente (+Z).
				local rail = part("Rail", side - 0.5, 0.25, 0.25, 0, 0, 0, c, "WoodPlanks")
				rail.CFrame = base * rbx.CFrame.new(0, 2.4, 0) * mid
			end
		end
		local tiers = 6
		local roofBase = 0.6 + postH
		for k = 0, tiers - 1 do
			local d = (2 * r + 2.2) * (1 - k / tiers) + 0.6
			local tier = part("Roof", 0.42, d, d, 0, 0, 0, roofColor, "WoodPlanks", {
				Shape = rbx.Enum.PartType.Cylinder,
			})
			tier.CFrame = base
				* rbx.CFrame.new(0, roofBase + 0.21 + k * 0.42, 0)
				* rbx.CFrame.Angles(0, 0, math.rad(90))
		end
		part("Finial", 0.4, 1, 0.4, 0, roofBase + tiers * 0.42 + 0.5, 0, c, "WoodPlanks")
		part("Bench", 3.6, 0.3, 1, 0, 1.9, -apothem + 0.9, c, "WoodPlanks")
		part("BenchLeg", 3.2, 1.3, 0.3, 0, 1.25, -apothem + 0.9, c, "WoodPlanks")
	elseif shape == "gardenArch" then
		for _, x in { -1, 1 } do
			part("Side", 0.3, h - 2, 1, x * (W / 2 - 0.5), (h - 2) / 2, 0, c, "Metal")
			part(
				"Flowers",
				0.9,
				h - 2.4,
				1.4,
				x * (W / 2 - 0.5),
				(h - 2) / 2 + 0.4,
				0,
				{ 80, 150, 70 },
				"Grass"
			)
		end
		for k = 0, 6 do
			local a = k * math.pi / 6
			local seg = part("Arch", 0.3, 0.3, 1, 0, 0, 0, c, "Metal")
			seg.CFrame = base
				* rbx.CFrame.new(math.cos(a) * (W / 2 - 0.5), h - 2 + math.sin(a) * 1.8, 0)
				* rbx.CFrame.Angles(0, 0, a)
			part(
				"Bloom",
				0.8,
				0.8,
				0.8,
				math.cos(a) * (W / 2 - 0.5),
				h - 1.8 + math.sin(a) * 1.8,
				0,
				({ { 240, 120, 170 }, { 250, 220, 80 }, { 240, 240, 240 } })[k % 3 + 1],
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
	elseif shape == "steppingStones" then
		for k = 0, 3 do
			part(
				"Stone",
				1.8 - (k % 2) * 0.3,
				0.2,
				1.4,
				((k % 2) - 0.5) * 0.8,
				0.1,
				-D / 2 + 1 + k * (D - 2) / 3,
				c,
				"Slate",
				{ Shape = rbx.Enum.PartType.Cylinder, Size = rbx.Vector3.new(0.2, 1.6, 1.6) }
			).CFrame = base
				* rbx.CFrame.new(((k % 2) - 0.5) * 0.8, 0.1, -D / 2 + 1 + k * (D - 2) / 3)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
	elseif shape == "gardenGnome" then
		-- Gnomo de jardim em escala visível (cerca de 3,5 studs), olhando para +Z.
		part("Base", 1.6, 0.3, 1.6, 0, 0.15, 0, { 110, 110, 105 }, "Slate")
		part("Boots", 1.3, 0.4, 1, 0, 0.5, 0.1, { 60, 40, 30 }, "SmoothPlastic")
		part("Pants", 1.2, 0.5, 0.9, 0, 0.95, 0, { 70, 60, 50 }, "SmoothPlastic")
		part("Body", 1.4, 1.2, 1.1, 0, 1.75, 0, { 60, 100, 190 }, "SmoothPlastic")
		part("Belt", 1.45, 0.2, 1.15, 0, 1.3, 0, { 40, 30, 25 }, "SmoothPlastic")
		part("Buckle", 0.3, 0.2, 0.05, 0, 1.3, 0.6, { 230, 190, 60 }, "Metal")
		part("Beard", 1, 0.9, 0.4, 0, 2.2, 0.5, { 245, 245, 245 }, "SmoothPlastic")
		part("Face", 0.9, 0.9, 0.9, 0, 2.75, 0.1, { 240, 200, 170 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
		part("Nose", 0.3, 0.3, 0.3, 0, 2.7, 0.55, { 230, 150, 130 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
		part("Hat", 1.1, 0.6, 1.1, 0, 3.3, 0, c, "SmoothPlastic")
		part("HatMid", 0.7, 0.5, 0.7, 0, 3.8, -0.1, c, "SmoothPlastic")
		part("Tip", 0.35, 0.4, 0.35, 0, 4.2, -0.2, c, "SmoothPlastic")
	elseif shape == "wishingWell" then
		for k = 0, 7 do
			local a = k * math.pi / 4
			local stone = part("Wall", 1.9, 2.2, 0.8, 0, 0, 0, c, "Cobblestone")
			stone.CFrame = base
				* rbx.CFrame.new(math.cos(a) * 2.6, 1.1, math.sin(a) * 2.6)
				* rbx.CFrame.Angles(0, -a + math.pi / 2, 0)
		end
		part("Water", 4.2, 0.1, 4.2, 0, 1.6, 0, { 40, 90, 140 }, "Glass")
		for _, x in { -1, 1 } do
			part(
				"Post",
				0.4,
				h - 2.2,
				0.4,
				x * 2.6,
				2.2 + (h - 2.2) / 2 - 1.1,
				0,
				{ 120, 80, 50 },
				"WoodPlanks"
			)
		end
		part("Crank", 5.4, 0.3, 0.3, 0, h - 2.2, 0, { 120, 80, 50 }, "WoodPlanks")
		part("Bucket", 0.7, 0.7, 0.7, 0, h - 3.2, 0, { 120, 80, 50 }, "WoodPlanks")
		for _, s in { -1, 1 } do
			local roof = part("Roof", 3.6, 0.25, W + 0.6, 0, 0, 0, { 150, 60, 45 }, "WoodPlanks")
			roof.CFrame = base
				* rbx.CFrame.new(0, h - 0.7, s * 1.4)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
				* rbx.CFrame.Angles(0, 0, s * 0.65)
		end
	elseif shape == "miniWindmill" then
		part("Tower", 2.4, h - 2.2, 2.4, 0, (h - 2.2) / 2, 0, c, "WoodPlanks")
		part("Cap", 2.8, 1.2, 2.8, 0, h - 1.6, 0, { 150, 60, 45 }, "WoodPlanks")
		part("Hub", 0.5, 0.5, 0.5, 0, h - 1.6, 1.6, dark, "Metal")
		for k = 0, 3 do
			local a = k * math.pi / 2 + 0.3
			local sail = part("Sail", 0.7, 3, 0.1, 0, 0, 0, { 245, 240, 230 }, "Fabric")
			sail.CFrame = base
				* rbx.CFrame.new(0, h - 1.6, 1.75)
				* rbx.CFrame.Angles(0, 0, a)
				* rbx.CFrame.new(0, 1.6, 0)
		end
		part("Door", 0.9, 1.4, 0.05, 0, 0.7, 1.22, { 120, 80, 50 }, "WoodPlanks")
		animate("^Sail$", V3(0, h - 1.6, 1.75), V3(0, 0, 1), "spin", 0.7)
	elseif shape == "hayBales" then
		part("BaleA", 3, 1.4, 1.8, -1.6, 0.7, 0, c, "Grass")
		part("BaleB", 3, 1.4, 1.8, 1.6, 0.7, 0, c, "Grass")
		part("BaleC", 3, 1.4, 1.8, 0, 2.1, 0, c, "Grass")
		for _, x in { -1.6, 1.6 } do
			part("Twine", 0.1, 1.42, 1.82, x - 0.6, 0.7, 0, { 150, 110, 60 }, "Fabric")
			part("Twine", 0.1, 1.42, 1.82, x + 0.6, 0.7, 0, { 150, 110, 60 }, "Fabric")
		end
	elseif shape == "logPile" then
		for row = 0, 2 do
			for k = 0, 3 - row do
				local log = part(
					"Log",
					W - 1,
					0.7,
					0.7,
					0,
					0,
					0,
					c,
					"Wood",
					{ Shape = rbx.Enum.PartType.Cylinder }
				)
				log.CFrame = base * rbx.CFrame.new(0, 0.35 + row * 0.6, (k - (3 - row) / 2) * 0.72)
			end
		end
	elseif shape == "picnicBlanket" then
		for i = 0, 3 do
			for j = 0, 3 do
				local rgb = if (i + j) % 2 == 0 then c else { 245, 245, 240 }
				part(
					"Check",
					(W - 1.4) / 4,
					0.05,
					(D - 1.4) / 4,
					-W / 2 + 0.7 + (i + 0.5) * (W - 1.4) / 4,
					0.03,
					-D / 2 + 0.7 + (j + 0.5) * (D - 1.4) / 4,
					rgb,
					"Fabric"
				)
			end
		end
		part("Basket", 1.4, 0.8, 1, 1.2, 0.45, -1, { 170, 120, 70 }, "WoodPlanks")
		part("Bottle", 0.3, 0.9, 0.3, -1.4, 0.5, 1.4, { 60, 130, 70 }, "Glass")
		part(
			"Plate",
			0.9,
			0.05,
			0.9,
			-0.6,
			0.08,
			0.4,
			{ 250, 250, 250 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Cylinder, Size = rbx.Vector3.new(0.05, 0.9, 0.9) }
		).CFrame = base
			* rbx.CFrame.new(-0.6, 0.08, 0.4)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
	elseif shape == "bbqGrill" then
		part("Bowl", 2.4, 1.2, 2.4, 0, 2.4, 0, c, "Metal", { Shape = rbx.Enum.PartType.Ball })
		part("Grate", 2.2, 0.1, 2.2, 0, 2.7, 0, { 120, 120, 125 }, "Metal")
		for k = -1, 1 do
			part("Skewer", 0.2, 0.2, 1.6, k * 0.6, 2.85, 0, { 170, 80, 50 }, "SmoothPlastic")
		end
		local lid =
			part("Lid", 2.4, 1, 2.4, 0, 0, 0, c, "Metal", { Shape = rbx.Enum.PartType.Ball })
		lid.CFrame = base * rbx.CFrame.new(0, 3.2, -1.2) * rbx.CFrame.Angles(-1.3, 0, 0)
		for k = 0, 2 do
			local a = k * 2 * math.pi / 3
			part("Leg", 0.15, 2, 0.15, math.cos(a) * 0.8, 1, math.sin(a) * 0.8, dark, "Metal")
		end
		-- Brasa: escura de dia, acesa (neon) à noite; sem fumaça permanente.
		local coals = part("Coals", 1.7, 0.1, 1.7, 0, 2.77, 0, { 200, 70, 30 }, "Neon")
		coals:SetAttribute("NightGlow", true)
		local ember = rbx.Instance.new("PointLight")
		ember.Range = 8
		ember.Brightness = 1.5
		ember.Color = rbx.Color3.fromRGB(255, 120, 40)
		ember:SetAttribute("Night", true)
		ember.Parent = coals
	elseif shape == "hammockStand" then
		local wood = { 140, 100, 60 }
		part("Base", W - 1, 0.3, 0.8, 0, 0.15, 0, wood, "WoodPlanks")
		for _, x in { -1, 1 } do
			part("Foot", 0.6, 0.3, 2.4, x * (W / 2 - 0.8), 0.15, 0, wood, "WoodPlanks")
			local arm = part("Arm", 0.35, h, 0.35, 0, 0, 0, wood, "WoodPlanks")
			arm.CFrame = base
				* rbx.CFrame.new(x * (W / 2 - 1.4), h / 2, 0)
				* rbx.CFrame.Angles(0, 0, x * 0.35)
		end
		-- Lona em 5 faixas com caimento, bordas mais altas, travesseiro e cordas.
		local span = W - 4.4
		for k = 0, 4 do
			local x = (k - 2) * span / 5
			local sag = (1 - (x / (span / 2 + 0.4)) ^ 2) * 1.1
			part(
				"Net",
				span / 5 + 0.15,
				0.35,
				2,
				x,
				h - 1.4 - sag,
				0,
				if k % 2 == 0 then c else shade(c, 0.85),
				"Fabric"
			)
			for _, z in { -1, 1 } do
				part(
					"Edge",
					span / 5 + 0.15,
					0.3,
					0.2,
					x,
					h - 1.15 - sag,
					z * 1,
					shade(c, 0.7),
					"Fabric"
				)
			end
		end
		part("Pillow", 1, 0.45, 1.5, -span / 2 + 0.8, h - 1.75, 0, { 240, 235, 220 }, "Fabric")
		for _, x in { -1, 1 } do
			local rope = part("Rope", 1.6, 0.1, 0.1, 0, 0, 0, { 220, 210, 180 }, "Fabric")
			rope.CFrame = base
				* rbx.CFrame.new(x * (span / 2 + 0.75), h - 1.1, 0)
				* rbx.CFrame.Angles(0, 0, x * -0.3)
		end
	elseif shape == "campTent" then
		for _, s in { -1, 1 } do
			local side = part("Side", W - 0.6, 0.2, D * 0.62, 0, 0, 0, c, "Fabric")
			side.CFrame = base
				* rbx.CFrame.new(s * (W / 4 - 0.1), h / 2 - 0.2, 0)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
				* rbx.CFrame.Angles(s * 1.05, 0, 0)
		end
		part("Back", W - 1.4, h - 1.2, 0.1, 0, (h - 1.2) / 2, -D / 2 + 0.4, shade(c, 0.8), "Fabric")
		part("Door", 1.4, 2.4, 0.1, 0, 1.2, D / 2 - 0.5, { 30, 40, 30 }, "Fabric")
		part("Ridge", 0.2, 0.2, D - 0.4, 0, h - 0.4, 0, dark, "Metal")
	elseif shape == "pond" then
		part(
			"Water",
			W - 1.4,
			0.2,
			D - 1.4,
			0,
			0.1,
			0,
			c,
			"Glass",
			{ Transparency = 0.25, Reflectance = 0.2 }
		)
		for k = 0, 9 do
			local a = k * 2 * math.pi / 10
			part(
				"Stone",
				1.2,
				0.6,
				1,
				math.cos(a) * (W / 2 - 0.6),
				0.3,
				math.sin(a) * (D / 2 - 0.6),
				{ 150, 150, 145 },
				"Slate"
			)
		end
		for k = 0, 2 do
			part(
				"Lily",
				0.05,
				1,
				1,
				-1 + k,
				0.22,
				0.5 - k * 0.5,
				{ 70, 150, 70 },
				"Grass",
				{ Shape = rbx.Enum.PartType.Cylinder }
			).CFrame = base
				* rbx.CFrame.new(-1 + k, 0.22, 0.5 - k * 0.5)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		part(
			"Flower",
			0.4,
			0.3,
			0.4,
			0,
			0.35,
			0,
			{ 245, 170, 200 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
	elseif shape == "lanternPost" then
		part("Base", 1.4, 0.8, 1.4, 0, 0.4, 0, c, "Metal")
		part("Pole", 0.35, h - 1.6, 0.35, 0, (h - 1.6) / 2 + 0.8, 0, c, "Metal")
		part("Cross", 3.2, 0.2, 0.25, 0, h - 1.6, 0, c, "Metal")
		for _, x in { -1, 1 } do
			local lantern =
				part("Lantern", 0.8, 1.2, 0.8, x * 1.4, h - 2.4, 0, { 255, 225, 160 }, "Neon")
			lantern:SetAttribute("NightGlow", true)
			part("Top", 1, 0.3, 1, x * 1.4, h - 1.7, 0, c, "Metal")
			local light = rbx.Instance.new("PointLight")
			light.Range = 14
			light.Brightness = 1.2
			light.Color = rbx.Color3.fromRGB(255, 215, 150)
			light:SetAttribute("Night", true)
			light.Parent = lantern
		end
		part("Finial", 0.3, 0.8, 0.3, 0, h - 0.8, 0, c, "Metal")
	elseif shape == "verticalGarden" then
		part("Panel", W - 0.6, h - 0.2, 0.4, 0, (h - 0.2) / 2, -D / 2 + 0.8, c, "WoodPlanks")
		for row = 0, 4 do
			for col = 0, 3 do
				local rgb = (
					{ { 60, 140, 60 }, { 90, 170, 80 }, { 50, 120, 70 }, { 120, 180, 90 } }
				)[(row + col) % 4 + 1]
				part(
					"Plant",
					1.6,
					1.1,
					0.8,
					-W / 2 + 1.3 + col * (W - 2.6) / 3,
					0.9 + row * (h - 1.6) / 4,
					-D / 2 + 1.3,
					rgb,
					"Grass",
					{ Shape = rbx.Enum.PartType.Ball }
				)
			end
		end
	elseif shape == "zenGarden" then
		part("Frame", W - 0.6, 0.5, D - 0.6, 0, 0.25, 0, { 90, 70, 50 }, "WoodPlanks")
		part("Sand", W - 1.2, 0.5, D - 1.2, 0, 0.3, 0, c, "Sand")
		for k = 0, 5 do
			part(
				"Rake",
				W - 1.4,
				0.04,
				0.1,
				0,
				0.56,
				-D / 2 + 1 + k * (D - 2) / 5,
				shade(c, 0.85),
				"Sand"
			)
		end
		part(
			"RockA",
			1.6,
			1.1,
			1.3,
			-1.4,
			0.8,
			-1,
			{ 110, 110, 105 },
			"Slate",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part(
			"RockB",
			1,
			0.7,
			0.9,
			1.6,
			0.6,
			1.2,
			{ 130, 130, 125 },
			"Slate",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part(
			"Moss",
			1.1,
			0.3,
			0.9,
			-1.4,
			1.3,
			-1,
			{ 80, 130, 60 },
			"Grass",
			{ Shape = rbx.Enum.PartType.Ball }
		)
	elseif shape == "sundial" then
		part("Base", 1.6, 0.4, 1.6, 0, 0.2, 0, c, "Concrete")
		part("Column", 0.8, h - 1.2, 0.8, 0, (h - 1.2) / 2 + 0.4, 0, c, "Concrete")
		part(
			"Dial",
			0.2,
			2,
			2,
			0,
			h - 0.6,
			0,
			{ 190, 160, 80 },
			"Metal",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(0, h - 0.6, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		local gnomon = part("Gnomon", 0.1, 0.8, 1, 0, h - 0.2, 0, { 160, 130, 60 }, "Metal")
		gnomon.CFrame = gnomon.CFrame * rbx.CFrame.Angles(0.5, 0, 0)
	elseif shape == "weatherVane" then
		part("Base", 1, 0.4, 1, 0, 0.2, 0, c, "Metal")
		part("Pole", 0.2, h - 1, 0.2, 0, (h - 1) / 2, 0, c, "Metal")
		part("ArmNS", 0.12, 0.12, 2.4, 0, h - 2, 0, c, "Metal")
		part("ArmEW", 2.4, 0.12, 0.12, 0, h - 2, 0, c, "Metal")
		for _, d in { { 0, 1.3 }, { 0, -1.3 }, { 1.3, 0 }, { -1.3, 0 } } do
			part("Letter", 0.3, 0.4, 0.05, d[1], h - 1.7, d[2], c, "Metal")
		end
		part("Rooster", 1.4, 0.9, 0.1, 0, h - 0.6, 0, c, "Metal")
		part("Arrow", 0.1, 0.1, 2, 0, h - 1.1, 0, c, "Metal")
	elseif shape == "flowerCart" then
		part("Bed", W - 1, 1, D - 1.4, 0, 1.6, 0, c, "WoodPlanks")
		for k = 0, 5 do
			local rgb = ({
				{ 240, 80, 120 },
				{ 250, 210, 60 },
				{ 200, 120, 240 },
				{ 245, 245, 245 },
				{ 250, 140, 60 },
				{ 230, 50, 60 },
			})[k + 1]
			part(
				"Bunch",
				1.1,
				1,
				1.1,
				-W / 2 + 1.2 + (k % 3) * (W - 2.4) / 2,
				2.5,
				(k // 3 - 0.5) * 1.2,
				rgb,
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
		for _, x in { -1, 1 } do
			part(
				"Wheel",
				0.3,
				1.6,
				1.6,
				x * (W / 2 - 0.4),
				0.8,
				0,
				dark,
				"WoodPlanks",
				{ Shape = rbx.Enum.PartType.Cylinder }
			)
		end
		part("Handle", 0.2, 0.2, 2.2, W / 2 - 1.2, 1.9, -D / 2 - 0.2, dark, "WoodPlanks")
		part("Leg", 0.25, 1.1, 0.25, -W / 2 + 1.2, 0.55, -D / 2 + 0.9, dark, "WoodPlanks")
	elseif shape == "chessTable" then
		local stone = c
		part("Pedestal", 0.9, 2.2, 0.9, 0, 1.1, 0, shade(stone, 0.85), "Concrete")
		part("Top", 2.6, 0.3, 2.6, 0, 2.35, 0, stone, "Concrete")
		-- Tabuleiro 4×4 em casas claras e escuras (versão simplificada).
		for i = 0, 3 do
			for j = 0, 3 do
				local light = (i + j) % 2 == 0
				part(
					"Square",
					0.45,
					0.04,
					0.45,
					-0.675 + i * 0.45,
					2.52,
					-0.675 + j * 0.45,
					if light then { 235, 230, 215 } else { 50, 45, 40 },
					"SmoothPlastic"
				)
			end
		end
		for _, x in { -1, 1 } do
			part("Stool", 0.9, 1.4, 0.9, x * (W / 2 - 0.4), 0.7, 0, stone, "Concrete", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(x * (W / 2 - 0.4), 0.7, 0)
				* rbx.CFrame.Angles(0, 0, math.rad(90))
		end
	elseif shape == "abstractSculpture" then
		part("Plinth", 2.2, 1.4, 2.2, 0, 0.7, 0, { 170, 165, 155 }, "Slate")
		part("Cap", 2.4, 0.2, 2.4, 0, 1.5, 0, { 150, 145, 135 }, "Slate")
		for k = 0, 2 do
			local d = 3.4 - k * 0.8
			local ring = part(
				"Ring",
				0.25,
				d,
				d,
				0,
				0,
				0,
				c,
				"Metal",
				{ Shape = rbx.Enum.PartType.Cylinder }
			)
			ring.CFrame = base
				* rbx.CFrame.new(0, 1.6 + d / 2 + k * 0.3, 0)
				* rbx.CFrame.Angles(0, k * 1.0, 0)
			local hole = part(
				"Hole",
				0.27,
				d - 0.6,
				d - 0.6,
				0,
				0,
				0,
				{ 30, 30, 32 },
				"SmoothPlastic",
				{
					Shape = rbx.Enum.PartType.Cylinder,
					Transparency = 1,
				}
			)
			hole.CFrame = ring.CFrame
		end
		part("Rod", 0.2, h - 1.6, 0.2, 0, 1.6 + (h - 1.6) / 2, 0, shade(c, 0.7), "Metal")
	elseif shape == "stoneVase" then
		part("Foot", 1.4, 0.4, 1.4, 0, 0.2, 0, shade(c, 0.85), "Slate")
		part("Body", 2, 1.8, 2, 0, 1.3, 0, c, "Slate", { Shape = rbx.Enum.PartType.Cylinder }).CFrame = base
			* rbx.CFrame.new(0, 1.3, 0)
			* rbx.CFrame.Angles(0, 0, math.rad(90))
		part(
			"Neck",
			0.5,
			1.4,
			1.4,
			0,
			0,
			0,
			shade(c, 0.9),
			"Slate",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(0, 2.45, 0)
			* rbx.CFrame.Angles(0, 0, math.rad(90))
		part(
			"Leaves",
			2.2,
			1.6,
			2.2,
			0,
			3.2,
			0,
			{ 70, 130, 60 },
			"Grass",
			{ Shape = rbx.Enum.PartType.Ball }
		)
	elseif shape == "wallShelf" then
		-- Encostada no fundo; objetos virados para +Z.
		local z = -D / 2 + 0.7
		-- QA 0ae: fica de pé sozinha sobre dois postes com pé (sem parede atrás).
		for _, sx in { -1, 1 } do
			local x = sx * (W / 2 - 0.5)
			part("Post", 0.3, 5.2, 0.3, x, 2.6, z, { 40, 40, 44 }, "Metal")
			part("Foot", 0.4, 0.2, 1.4, x, 0.1, z, { 40, 40, 44 }, "Metal")
		end
		for k, y in { 2.6, 4.4 } do
			part("Board", W - 0.6, 0.2, 1.2, 0, y, z, c, "WoodPlanks")
			if k == 1 then
				for b = 0, 5 do
					part(
						"Book",
						0.3,
						1 + (b % 3) * 0.15,
						0.9,
						-W / 2 + 1 + b * 0.35,
						y + 0.6,
						z,
						({
							{ 180, 60, 60 },
							{ 60, 110, 170 },
							{ 220, 180, 70 },
							{ 70, 140, 90 },
						})[b % 4 + 1],
						"SmoothPlastic"
					)
				end
				part(
					"Vase",
					0.6,
					0.9,
					0.6,
					W / 2 - 1.4,
					y + 0.55,
					z,
					{ 235, 235, 230 },
					"SmoothPlastic"
				)
			else
				part(
					"Frame",
					1,
					1.2,
					0.12,
					-W / 2 + 1.6,
					y + 0.7,
					z - 0.2,
					{ 40, 40, 44 },
					"SmoothPlastic"
				)
				part(
					"Photo",
					0.8,
					1,
					0.05,
					-W / 2 + 1.6,
					y + 0.7,
					z - 0.12,
					{ 150, 190, 220 },
					"SmoothPlastic"
				)
				part("Plant", 0.8, 0.8, 0.8, W / 2 - 1.4, y + 0.5, z, { 70, 140, 70 }, "Grass", {
					Shape = rbx.Enum.PartType.Ball,
				})
			end
		end
	elseif shape == "treeBench" then
		part("Trunk", 1.4, h - 3, 1.4, 0, (h - 3) / 2, 0, { 110, 80, 55 }, "Wood")
		part(
			"Canopy",
			W - 0.5,
			4.5,
			D - 0.5,
			0,
			h - 2,
			0,
			{ 70, 135, 65 },
			"Grass",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part("Canopy2", W - 2.5, 3, D - 2.5, 1, h - 0.6, -0.5, { 85, 150, 70 }, "Grass", {
			Shape = rbx.Enum.PartType.Ball,
		})
		-- Banco octogonal: 8 tábuas em volta do tronco.
		local r = 2.2
		for k = 0, 7 do
			local a = k * math.pi / 4
			local seat = part("Seat", 1.9, 0.25, 1.1, 0, 0, 0, c, "WoodPlanks")
			seat.CFrame = base
				* rbx.CFrame.new(math.cos(a) * r, 1.6, math.sin(a) * r)
				* rbx.CFrame.Angles(0, -a + math.pi / 2, 0)
			if k % 2 == 0 then
				part(
					"Leg",
					0.3,
					1.5,
					0.3,
					math.cos(a) * r,
					0.75,
					math.sin(a) * r,
					shade(c, 0.7),
					"WoodPlanks"
				)
			end
		end
	elseif shape == "doubleLamp" then
		local metal = { 35, 38, 44 }
		part("Base", 1.4, 0.6, 1.4, 0, 0.3, 0, metal, "Metal")
		part("Pole", 0.4, h - 1.6, 0.4, 0, (h - 1.6) / 2 + 0.6, 0, metal, "Metal")
		part("Arm", 3.6, 0.2, 0.25, 0, h - 1.4, 0, metal, "Metal")
		part("Finial", 0.4, 0.8, 0.4, 0, h - 0.6, 0, metal, "Metal")
		for _, x in { -1, 1 } do
			part("Hook", 0.15, 0.6, 0.15, x * 1.6, h - 1.75, 0, metal, "Metal")
			local glass = part("Lantern", 0.9, 1.3, 0.9, x * 1.6, h - 2.7, 0, c, "Neon")
			glass:SetAttribute("NightGlow", true)
			part("LanternCap", 1.1, 0.25, 1.1, x * 1.6, h - 1.95, 0, metal, "Metal")
			local light = rbx.Instance.new("PointLight")
			light.Range = 14
			light.Brightness = 1.3
			light.Color = rbx.Color3.fromRGB(255, 220, 160)
			light:SetAttribute("Night", true)
			light.Parent = glass
		end
	elseif shape == "signPost" then
		part("Base", 1, 0.3, 1, 0, 0.15, 0, { 60, 60, 64 }, "Concrete")
		part("Pole", 0.3, h - 0.3, 0.3, 0, (h - 0.3) / 2 + 0.3, 0, { 50, 50, 55 }, "Metal")
		for k, spec in
			{ { 1, 0.15, { 40, 90, 160 } }, { -1, -0.5, c }, { 1, 0.9, { 180, 70, 50 } } }
		do
			local y = h - 1 - (k - 1) * 1.1
			local dir, yaw = spec[1], spec[2]
			local board = part("Arrow", 2.6, 0.7, 0.12, 0, 0, 0, spec[3], "SmoothPlastic")
			board.CFrame = base
				* rbx.CFrame.new(0, y, 0)
				* rbx.CFrame.Angles(0, yaw, 0)
				* rbx.CFrame.new(dir * 1.3, 0, 0)
			local tip = part("ArrowTip", 0.6, 0.5, 0.12, 0, 0, 0, spec[3], "SmoothPlastic")
			tip.CFrame = base
				* rbx.CFrame.new(0, y, 0)
				* rbx.CFrame.Angles(0, yaw, 0)
				* rbx.CFrame.new(dir * 2.75, 0, 0)
				* rbx.CFrame.Angles(0, 0, math.rad(45))
		end
	elseif shape == "trashSorter" then
		local colors = { { 50, 110, 200 }, { 210, 60, 50 }, { 240, 200, 50 }, { 60, 150, 70 } }
		local bw = (W - 0.8) / 4
		part("Plinth", W - 0.4, 0.3, D - 1.6, 0, 0.15, 0, c, "Concrete")
		for k, rgb in colors do
			local x = -W / 2 + 0.4 + bw * (k - 0.5)
			part("Bin", bw - 0.15, 2.6, D - 2, x, 1.6, 0, rgb, "SmoothPlastic")
			part("Lid", bw - 0.05, 0.25, D - 1.9, x, 3.0, 0, shade(rgb, 0.75), "SmoothPlastic")
			part(
				"Slot",
				bw - 0.6,
				0.12,
				0.08,
				x,
				2.6,
				(D - 2) / 2 + 0.04,
				{ 30, 30, 34 },
				"SmoothPlastic"
			)
		end
	elseif shape == "streetClock" then
		-- Relógio de rua: poste de ferro, caixa com dois mostradores (frente e
		-- verso) e coroa; mostrador acende à noite.
		part("Base", 1.4, 0.6, 1.4, 0, 0.3, 0, dark, "Metal")
		part("Pole", 0.5, h - 2.6, 0.5, 0, 0.6 + (h - 2.6) / 2, 0, c, "Metal")
		part("Case", 2.2, 2.2, 0.9, 0, h - 1.3, 0, c, "Metal")
		for _, sz in { -1, 1 } do
			local face = part(
				"Face",
				1.8,
				1.8,
				0.08,
				0,
				h - 1.3,
				sz * 0.48,
				{ 245, 240, 225 },
				"SmoothPlastic"
			)
			face:SetAttribute("NightGlow", true)
			part("HandH", 0.12, 0.6, 0.06, 0.12, h - 1.1, sz * 0.54, { 30, 30, 34 }, "Metal")
			part("HandM", 0.7, 0.1, 0.06, -0.3, h - 1.3, sz * 0.54, { 30, 30, 34 }, "Metal")
		end
		part("Crown", 0.6, 0.4, 0.6, 0, h - 0.0, 0, dark, "Metal")
	elseif shape == "lightBollard" then
		-- Balizador luminoso de calçada: corpo baixo com anel de luz.
		part("Body", 1.2, h - 0.8, 1.2, 0, (h - 0.8) / 2, 0, c, "Metal")
		local ring = part("Glow", 1.25, 0.5, 1.25, 0, h - 0.55, 0, { 255, 236, 200 }, "Neon")
		ring:SetAttribute("NightGlow", true)
		part("Cap", 1.4, 0.3, 1.4, 0, h - 0.15, 0, dark, "Metal")
		local light = rbx.Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 1.5
		light.Color = rbx.Color3.fromRGB(255, 236, 200)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = ring
	elseif shape == "planterBench" then
		-- Banco de madeira entre duas floreiras de concreto.
		for _, sx in { -1, 1 } do
			local x = sx * (W / 2 - 1)
			part("Planter", 1.8, 1.8, D - 1.2, x, 0.9, 0, { 170, 168, 160 }, "Concrete")
			part("Soil", 1.5, 0.1, D - 1.5, x, 1.82, 0, { 70, 50, 35 }, "Ground")
			part("Shrub", 1.4, 1.2, D - 1.8, x, 2.4, 0, { 70, 130, 70 }, "Grass")
		end
		part("Seat", W - 4, 0.3, D - 1.8, 0, 1.6, 0, c, "WoodPlanks")
		for _, sx in { -1, 1 } do
			part("Leg", 0.3, 1.45, D - 2.2, sx * (W / 2 - 2.4), 0.72, 0, dark, "Metal")
		end
	elseif shape == "menuLightbox" then
		-- Painel luminoso de cardápio em pé: moldura, tela clara com linhas e pés.
		for _, sx in { -1, 1 } do
			part("Leg", 0.3, h - 3.6, 0.3, sx * 1.1, (h - 3.6) / 2, 0, dark, "Metal")
		end
		part("Frame", 3, 3.6, 0.5, 0, h - 1.8, 0, dark, "Metal")
		local screen =
			part("Screen", 2.6, 3.2, 0.08, 0, h - 1.8, 0.27, { 250, 246, 232 }, "SmoothPlastic")
		screen:SetAttribute("NightGlow", true)
		for k = 0, 4 do
			part(
				`Line{k}`,
				2 - (k % 2) * 0.5,
				0.12,
				0.04,
				-0.1,
				h - 0.6 - k * 0.55,
				0.33,
				{ 60, 50, 40 },
				"SmoothPlastic"
			)
		end
	elseif shape == "tieredPlanter" then
		-- Floreira em três degraus: em cada degrau uma faixa de folhagem e
		-- tufos de flores (bolinhas de tamanhos e alturas alternados) em vez
		-- de uma faixa chapada (quadros da D3).
		local flowers = { { 220, 70, 90 }, { 250, 200, 60 }, { 150, 90, 200 } }
		local leaf = { 70, 120, 60 }
		for k = 1, 3 do
			local y = (k - 1) * 1.1
			local depth = (D - 0.8) * (1 - (k - 1) * 0.3)
			local z = -D / 2 + 0.4 + depth / 2
			local rowZ = -D / 2 + 0.4 + depth - 0.5
			part(`Step{k}`, W - 0.6, 1.1, depth, 0, y + 0.55, z, c, "WoodPlanks")
			part(`Leaves{k}`, W - 1, 0.35, 0.8, 0, y + 1.27, rowZ, leaf, "Grass")
			local n = math.max(3, math.floor((W - 1.4) / 0.9))
			local step = (W - 1.6) / (n - 1)
			for i = 1, n do
				local size = if i % 2 == 0 then 0.55 else 0.75
				local lift = if i % 3 == 0 then 0.25 else 0
				part(
					`Bloom{k}_{i}`,
					size,
					size,
					size,
					-(W - 1.6) / 2 + (i - 1) * step,
					y + 1.45 + size / 2 + lift,
					rowZ + (if i % 2 == 0 then 0.15 else -0.15),
					flowers[k],
					"SmoothPlastic",
					{ Shape = rbx.Enum.PartType.Ball }
				)
			end
		end
	elseif shape == "parcelLockers" then
		-- Armário de encomendas: blocos de portas com teclado e tela.
		part("Body", W - 0.4, h - 0.3, D - 1.6, 0, (h - 0.3) / 2 + 0.3, -0.4, c, "Metal")
		part("Plinth", W - 0.2, 0.3, D - 1.4, 0, 0.15, -0.4, dark, "Metal")
		local fz = -0.4 + (D - 1.6) / 2 + 0.05
		local cols, rows = 4, 4
		local cw, rh = (W - 1) / cols, (h - 1) / rows
		for cx = 1, cols do
			for ry = 1, rows do
				if not (cx == 2 and ry == 2) then
					part(
						"Door",
						cw - 0.12,
						rh - 0.12,
						0.06,
						-W / 2 + 0.5 + cw * (cx - 0.5),
						0.6 + rh * (ry - 0.5),
						fz,
						shade(c, 0.85),
						"Metal"
					)
				end
			end
		end
		local screen = part(
			"Screen",
			cw - 0.3,
			rh - 0.5,
			0.06,
			-W / 2 + 0.5 + cw * 1.5,
			0.6 + rh * 1.6,
			fz,
			{ 30, 90, 140 },
			"Neon"
		)
		screen:SetAttribute("NightGlow", true)
		part(
			"Keypad",
			cw - 0.6,
			0.5,
			0.06,
			-W / 2 + 0.5 + cw * 1.5,
			0.6 + rh * 1.15,
			fz,
			{ 40, 40, 44 },
			"Metal"
		)
	elseif shape == "hangingSign" then
		-- Placa pendurada num braço de ferro, com lâmpada que acende à noite.
		part("Pole", 0.4, h, 0.4, -W / 2 + 0.6, h / 2, 0, dark, "Metal")
		part("Arm", W - 1, 0.25, 0.25, 0.1, h - 0.4, 0, dark, "Metal")
		for _, sx in { -1, 1 } do
			part("Chain", 0.08, 0.6, 0.08, sx * 1, h - 0.8, 0, { 60, 60, 64 }, "Metal")
		end
		part("Board", 2.6, 1.6, 0.25, 0, h - 1.9, 0, c, "WoodPlanks")
		part("Trim", 2.8, 0.15, 0.3, 0, h - 1.05, 0, dark, "Metal")
		local lamp =
			part("Lamp", 0.4, 0.3, 0.4, W / 2 - 0.9, h - 0.6, 0.2, { 255, 230, 180 }, "Neon")
		lamp:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("SpotLight")
		light.Face = rbx.Enum.NormalId.Bottom
		light.Angle = 70
		light.Range = 10
		light.Brightness = 2
		light.Color = rbx.Color3.fromRGB(255, 230, 180)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = lamp
	elseif shape == "patioHeater" then
		-- Aquecedor de área externa: base, coluna, cúpula refletora e brasa.
		part("Base", 1.8, 0.4, 1.8, 0, 0.2, 0, dark, "Metal")
		part("Tank", 1.2, 2.2, 1.2, 0, 1.5, 0, c, "Metal")
		part("Column", 0.4, h - 4.4, 0.4, 0, 2.6 + (h - 4.4) / 2, 0, c, "Metal")
		local ember = part("Ember", 0.9, 0.9, 0.9, 0, h - 1.6, 0, { 255, 120, 40 }, "Neon")
		ember:SetAttribute("NightGlow", true)
		part("Hood", 3, 0.3, 3, 0, h - 0.9, 0, c, "Metal")
		part("Top", 0.6, 0.5, 0.6, 0, h - 0.5, 0, dark, "Metal")
		local light = rbx.Instance.new("PointLight")
		light.Range = 9
		light.Brightness = 1.2
		light.Color = rbx.Color3.fromRGB(255, 150, 70)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = ember
	elseif shape == "bikeShareDock" then
		-- Estação de bicicletas compartilhadas: totem com tela, trilho de travas
		-- e três bicicletas (quadro, rodas e guidão) encaixadas.
		part("Rail", W - 0.6, 0.3, 0.6, 0, 0.15, -D / 2 + 0.6, dark, "Metal")
		part("Kiosk", 1, h - 0.4, 0.8, -W / 2 + 0.8, (h - 0.4) / 2 + 0.3, -D / 2 + 0.6, c, "Metal")
		local screen = part(
			"Screen",
			0.8,
			1,
			0.05,
			-W / 2 + 0.8,
			h - 1.2,
			-D / 2 + 1.03,
			{ 60, 170, 220 },
			"Neon"
		)
		screen:SetAttribute("NightGlow", true)
		for k = 1, 3 do
			local x = -W / 2 + 2.2 + (k - 1) * 1.9
			part(`Lock{k}`, 0.3, 1.2, 0.3, x, 0.9, -D / 2 + 0.6, c, "Metal")
			for _, wz in { -1, 1 } do
				part(
					`Wheel{k}`,
					0.15,
					1.3,
					1.3,
					x,
					0.75,
					-D / 2 + 1.4 + wz * 0.9,
					{ 25, 25, 28 },
					"Rubber",
					{
						Shape = rbx.Enum.PartType.Cylinder,
					}
				)
			end
			part(`Frame{k}`, 0.15, 0.15, 1.8, x, 1.3, -D / 2 + 1.4, c, "Metal")
			part(`Seat{k}`, 0.3, 0.12, 0.5, x, 1.75, -D / 2 + 0.85, { 30, 30, 34 }, "Fabric")
			part(`Bars{k}`, 0.9, 0.12, 0.12, x, 1.9, -D / 2 + 2.25, dark, "Metal")
		end
	elseif shape == "ledTotem" then
		-- Totem de LED: base de concreto, coluna fina e tela dupla que acende.
		part("Base", 1.6, 0.4, 1.4, 0, 0.2, 0, { 150, 150, 150 }, "Concrete")
		part("Body", 1.4, h - 0.4, 0.7, 0, (h - 0.4) / 2 + 0.4, 0, c, "Metal")
		for _, sz in { 1 } do
			local screen = part(
				"Screen",
				1.15,
				h - 2.2,
				0.05,
				0,
				(h - 2.2) / 2 + 1.2,
				sz * 0.37,
				{ 255, 120, 60 },
				"Neon"
			)
			screen:SetAttribute("NightGlow", true)
		end
		part("Cap", 1.5, 0.2, 0.8, 0, h + 0.1, 0, dark, "Metal")
	elseif shape == "bistroSet" then
		-- Conjunto bistrô (QA 0ap: ficava pequeno): mesa redonda na altura de
		-- mesa (Dimensions), duas cadeiras de ferro em escala de avatar e
		-- ombrelone listrado por cima, que dá presença ao conjunto.
		local TABLE_Y = 2.8
		part("Foot", 1.6, 0.12, 1.6, 0, 0.06, 0, c, "Metal")
		part("Stem", 0.25, TABLE_Y - 0.2, 0.25, 0, (TABLE_Y - 0.2) / 2 + 0.1, 0, c, "Metal")
		part("Top", 0.15, 2.6, 2.6, 0, TABLE_Y, 0, { 235, 232, 225 }, "Marble", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, TABLE_Y, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		for _, sx in { -1, 1 } do
			local x = sx * 2.4
			part("ChairSeat", 1.6, 0.15, 1.6, x, 1.7, 0, c, "Metal")
			for _, lz in { -0.65, 0.65 } do
				part("ChairLeg", 0.12, 1.65, 0.12, x - sx * 0.65, 0.83, lz, c, "Metal")
				part("ChairLeg", 0.12, 1.65, 0.12, x + sx * 0.65, 0.83, lz, c, "Metal")
			end
			part("ChairBack", 0.12, 1.8, 1.6, x + sx * 0.75, 2.6, 0, c, "Metal")
			part("Cushion", 1.3, 0.2, 1.3, x, 1.87, 0, { 190, 60, 60 }, "Fabric")
		end
		-- Ombrelone: haste pela mesa e lona em 8 gomos alternados.
		part("Pole", 0.18, h - 0.6, 0.18, 0, (h - 0.6) / 2 + 0.1, 0, { 235, 232, 225 }, "Metal")
		for k = 1, 8 do
			local a = (k - 0.5) * math.pi / 4
			local col = if k % 2 == 0 then { 245, 245, 240 } else { 40, 110, 90 }
			part(`Canopy{k}`, 2.5, 0.12, 1.9, 0, h - 0.9, 0, col, "Fabric").CFrame = base
				* rbx.CFrame.new(0, h - 0.6, 0)
				* rbx.CFrame.Angles(0, a, 0)
				* rbx.CFrame.new(1.25, -0.45, 0)
				* rbx.CFrame.Angles(0, 0, -0.35)
		end
		part("Finial", 0.35, 0.35, 0.35, 0, h - 0.4, 0, { 235, 232, 225 }, "Metal", {
			Shape = rbx.Enum.PartType.Ball,
		})
	elseif shape == "marketStall" then
		-- Barraca de feira: bancada com caixotes de frutas e toldo listrado.
		part("Counter", W - 0.4, 2.6, D - 1.2, 0, 1.3, -0.2, c, "Wood")
		local fruit = { { 230, 60, 50 }, { 250, 170, 40 }, { 120, 180, 60 } }
		for k = 1, 3 do
			local x = -W / 2 + 1.4 + (k - 1) * ((W - 2.8) / 2)
			part(`Crate{k}`, 1.8, 0.6, 1.6, x, 2.9, 0.1, { 190, 150, 100 }, "WoodPlanks")
			for i = 1, 4 do
				part(
					`Fruit{k}_{i}`,
					0.55,
					0.55,
					0.55,
					x + ((i - 1) % 2 - 0.5) * 0.7,
					3.35,
					0.1 + (math.floor((i - 1) / 2) - 0.5) * 0.6,
					fruit[k],
					"SmoothPlastic",
					{ Shape = rbx.Enum.PartType.Ball }
				)
			end
		end
		for _, sx in { -1, 1 } do
			part(
				"Post",
				0.3,
				h - 0.4,
				0.3,
				sx * (W / 2 - 0.3),
				(h - 0.4) / 2,
				-D / 2 + 0.4,
				dark,
				"Wood"
			)
		end
		local stripes = 6
		for k = 1, stripes do
			local col = if k % 2 == 0 then { 245, 245, 240 } else { 200, 60, 60 }
			part(
				`Awning{k}`,
				W / stripes,
				0.15,
				D + 0.4,
				-W / 2 + (k - 0.5) * (W / stripes),
				h - 0.4,
				0.2,
				col,
				"Fabric"
			).CFrame = base
				* rbx.CFrame.new(-W / 2 + (k - 0.5) * (W / stripes), h - 0.6, 0.2)
				* rbx.CFrame.Angles(-0.18, 0, 0)
		end
	elseif shape == "petFountain" then
		-- Bebedouro de calçada: coluna com bica no alto e tigela baixa com água.
		part("Base", 1.6, 0.3, 1.8, 0, 0.15, 0, { 150, 150, 150 }, "Concrete")
		part("Column", 0.8, 3, 0.8, 0, 1.8, -0.4, c, "Metal")
		part("Basin", 1.4, 0.3, 1, 0, 3.1, -0.1, c, "Metal")
		part("Spout", 0.15, 0.3, 0.15, 0, 3.4, -0.1, dark, "Metal")
		part("Bowl", 1.2, 0.35, 0.9, 0, 0.45, 0.4, c, "Metal")
		part("Water", 1, 0.05, 0.7, 0, 0.6, 0.4, { 90, 160, 220 }, "Glass", { Transparency = 0.3 })
	elseif shape == "treeGrate" then
		-- Árvore de calçada: grade de ferro no chão, tronco e copa em três
		-- camadas de bolas (forma orgânica, não um bloco).
		part("Grate", W - 0.2, 0.1, D - 0.2, 0, 0.05, 0, { 50, 50, 54 }, "DiamondPlate")
		part("Trunk", 0.7, h * 0.55, 0.7, 0, h * 0.275, 0, { 100, 75, 50 }, "Wood")
		local crown = {
			{ 0, h * 0.62, 0, 3.2 },
			{ -0.9, h * 0.72, 0.4, 2.6 },
			{ 0.9, h * 0.74, -0.3, 2.6 },
			{ 0, h * 0.86, 0, 2.2 },
		}
		for k, b in crown do
			part(`Crown{k}`, b[4], b[4], b[4], b[1], b[2], b[3], c, "Grass", {
				Shape = rbx.Enum.PartType.Ball,
			})
		end
	elseif shape == "parkingMeter" then
		-- Parquímetro: coluna, cabeça com visor (acende à noite), fenda de
		-- moedas e faixa de cor na frente.
		part("Base", 0.9, 0.2, 0.9, 0, 0.1, 0, dark, "Metal")
		part("Pole", 0.3, h - 1.6, 0.3, 0, 0.2 + (h - 1.6) / 2, 0, c, "Metal")
		part("Head", 1, 1.3, 0.7, 0, h - 0.75, 0, c, "Metal")
		local screen = part("Display", 0.7, 0.4, 0.05, 0, h - 0.5, 0.37, { 120, 220, 160 }, "Neon")
		screen:SetAttribute("NightGlow", true)
		part("Slot", 0.3, 0.06, 0.05, 0, h - 1, 0.37, { 20, 20, 22 }, "Metal")
		part("Band", 1.02, 0.15, 0.72, 0, h - 1.25, 0, { 240, 190, 40 }, "SmoothPlastic")
		part("Dome", 1, 0.2, 0.7, 0, h - 0.0, 0, dark, "Metal")
	elseif shape == "parkingKiosk" then
		-- Totem de pagamento do estacionamento: gabinete com "P", tela acesa,
		-- teclado, leitor de cartão, saída do tíquete e cobertura.
		part("Base", 2.6, 0.3, 2, 0, 0.15, 0, dark, "Metal")
		part("Cabinet", 2.2, h - 1.3, 1.4, 0, 0.3 + (h - 1.3) / 2, 0, { 236, 238, 242 }, "Metal")
		part("Band", 2.24, 0.9, 1.44, 0, h - 1.5, 0, c, "SmoothPlastic")
		part("Roof", 2.8, 0.25, 2.4, 0, h - 0.8, 0.2, dark, "Metal")
		part("SignPole", 0.3, 0.5, 0.3, 0, h - 0.5, 0, dark, "Metal")
		part("SignLeg", 0.24, 0.9, 0.16, -0.3, h + 0.1, 0.13, { 255, 255, 255 }, "SmoothPlastic")
		part("SignTop", 0.6, 0.18, 0.16, 0, h + 0.46, 0.13, { 255, 255, 255 }, "SmoothPlastic")
		part("SignMid", 0.6, 0.18, 0.16, 0, h + 0.08, 0.13, { 255, 255, 255 }, "SmoothPlastic")
		part("SignSide", 0.22, 0.5, 0.16, 0.34, h + 0.27, 0.13, { 255, 255, 255 }, "SmoothPlastic")
		part("SignPanel", 1.5, 1.4, 0.2, 0, h + 0.15, 0, c, "SmoothPlastic")
		local screen = part("Display", 1.4, 0.9, 0.06, 0, h - 2.5, 0.72, { 120, 210, 255 }, "Neon")
		screen:SetAttribute("NightGlow", true)
		part("Keys", 0.6, 0.5, 0.08, -0.5, h - 3.3, 0.72, dark, "Metal")
		part("Card", 0.5, 0.14, 0.1, 0.45, h - 3.15, 0.73, { 40, 200, 110 }, "SmoothPlastic")
		part("Ticket", 0.7, 0.16, 0.1, 0.4, h - 3.55, 0.73, { 20, 20, 22 }, "Metal")
	elseif shape == "buntingFlags" then
		-- Bandeirinhas (QA 0ap: quase não apareciam): postes com bola no topo e
		-- duas fileiras em curva de bandeirinhas grandes em losango (pontas
		-- para baixo), visíveis de longe e de lado.
		for _, sx in { -1, 1 } do
			part("Post", 0.4, h, 0.4, sx * (W / 2 - 0.3), h / 2, 0, c, "Wood")
			part(
				"Cap",
				0.6,
				0.6,
				0.6,
				sx * (W / 2 - 0.3),
				h + 0.2,
				0,
				{ 250, 200, 50 },
				"SmoothPlastic",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
		end
		local colors = {
			{ 230, 60, 60 },
			{ 250, 200, 50 },
			{ 60, 150, 220 },
			{ 70, 180, 90 },
			{ 240, 120, 180 },
			{ 250, 140, 40 },
		}
		local span = W - 0.6
		for row = 1, 2 do
			local y = h - 0.5 - (row - 1) * 2.6
			local n = 8
			for i = 1, n do
				local u = (i - 0.5) / n
				local x = -span / 2 + u * span
				local sag = math.sin(u * math.pi) * 0.9
				-- Cordão em segmentos que acompanham a curva.
				local u0, u1 = (i - 1) / n, i / n
				local y0 = y - math.sin(u0 * math.pi) * 0.9
				local y1 = y - math.sin(u1 * math.pi) * 0.9
				local len = math.sqrt((span / n) ^ 2 + (y1 - y0) ^ 2)
				part(`Cord{row}_{i}`, len, 0.08, 0.08, 0, 0, 0, { 245, 245, 240 }, "SmoothPlastic").CFrame = base
					* rbx.CFrame.new(x, (y0 + y1) / 2, 0)
					* rbx.CFrame.Angles(0, 0, math.atan2(y1 - y0, span / n))
				-- Losango de 0,8: a ponta de cima no cordão.
				part(
					`Flag{row}_{i}`,
					0.8,
					0.8,
					0.08,
					0,
					0,
					0,
					colors[(i + row * 2) % #colors + 1],
					"Fabric"
				).CFrame = base
					* rbx.CFrame.new(x, y - sag - 0.57, 0)
					* rbx.CFrame.Angles(0, 0, math.pi / 4)
			end
		end
	elseif shape == "foodTruck" then
		-- Food truck: baú com janela de atendimento na frente (+Z), toldo,
		-- cardápio que acende, cabine à direita, quatro rodas e faróis.
		local boxW = W - 3.6
		local bx = -W / 2 + 0.2 + boxW / 2
		part("Chassis", W - 0.4, 0.5, D - 2.4, 0, 1.25, 0, { 40, 40, 44 }, "Metal")
		part("Body", boxW, 5.4, D - 2.2, bx, 4.2, 0, c, "Metal")
		part("RoofTrim", boxW + 0.2, 0.3, D - 2, bx, 7.05, 0, { 245, 245, 240 }, "Metal")
		part("Cab", 3.2, 3.6, D - 2.4, W / 2 - 1.8, 3.3, 0, c, "Metal")
		part("Windshield", 0.1, 1.6, D - 3, W / 2 - 0.15, 4.1, 0, { 120, 160, 190 }, "Glass", {
			Transparency = 0.3,
		})
		part(
			"SideGlass",
			2.2,
			1.4,
			0.1,
			W / 2 - 1.8,
			4.1,
			(D - 2.4) / 2 + 0.03,
			{ 120, 160, 190 },
			"Glass",
			{
				Transparency = 0.3,
			}
		)
		part("Bumper", 0.4, 0.5, D - 2.2, W / 2 - 0.2, 1.6, 0, { 200, 200, 205 }, "Metal")
		for _, lz in { -1, 1 } do
			local lamp = part(
				"Headlight",
				0.1,
				0.4,
				0.6,
				W / 2 - 0.15,
				2.3,
				lz * (D / 2 - 1.8),
				{ 255, 245, 210 },
				"Neon"
			)
			lamp:SetAttribute("NightGlow", true)
		end
		for _, wx in { -W / 2 + 2, W / 2 - 2 } do
			for _, wz in { -1, 1 } do
				part("Wheel", 0.6, 1.8, 1.8, 0, 0, 0, { 25, 25, 28 }, "Rubber", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = base
					* rbx.CFrame.new(wx, 0.9, wz * ((D - 2.4) / 2))
					* rbx.CFrame.Angles(0, math.pi / 2, 0)
			end
		end
		-- Janela de atendimento (vão escuro), balcão e toldo inclinado.
		local fz = (D - 2.2) / 2
		part("Hatch", boxW - 2, 2.2, 0.06, bx, 4.6, fz + 0.03, { 30, 30, 34 }, "SmoothPlastic")
		part("Ledge", boxW - 1.6, 0.15, 0.7, bx, 3.4, fz + 0.35, { 235, 232, 225 }, "Metal")
		part("Awning", boxW - 1, 0.12, 1.6, bx, 6.2, fz + 0.7, { 245, 245, 240 }, "Fabric").CFrame = base
			* rbx.CFrame.new(bx, 6.1, fz + 0.75)
			* rbx.CFrame.Angles(0.35, 0, 0)
		-- QA 0at: cardápio pouco aceso à noite. Placa maior e clara, faixa de
		-- LED sob o toldo e letreiro no teto, todos acendem ao entardecer.
		local menu = part(
			"MenuBoard",
			2.4,
			1.7,
			0.08,
			bx - boxW / 2 + 1.6,
			2.6,
			fz + 0.12,
			{ 255, 236, 180 },
			"Neon"
		)
		menu:SetAttribute("NightGlow", true)
		local strip =
			part("Glow", boxW - 1.4, 0.15, 0.15, bx, 5.85, fz + 0.2, { 255, 230, 170 }, "Neon")
		strip:SetAttribute("NightGlow", true)
		local roofSign = part("RoofSign", 4, 1, 0.3, bx, 7.7, fz - 0.6, { 255, 200, 90 }, "Neon")
		roofSign:SetAttribute("NightGlow", true)
		part("RoofSignPost", 0.2, 0.5, 0.2, bx, 7.2, fz - 0.6, { 40, 40, 44 }, "Metal")
		local stripLight = rbx.Instance.new("SurfaceLight")
		stripLight.Face = rbx.Enum.NormalId.Bottom
		stripLight.Angle = 80
		stripLight.Range = 8
		stripLight.Brightness = 2
		stripLight.Color = rbx.Color3.fromRGB(255, 230, 170)
		stripLight.Enabled = false
		stripLight:SetAttribute("Night", true)
		stripLight.Parent = strip
		part("Stripe", boxW, 0.4, D - 2.15, bx, 2.1, 0, { 245, 245, 240 }, "SmoothPlastic")
		local light = rbx.Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 1.2
		light.Color = rbx.Color3.fromRGB(255, 220, 160)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = menu
		-- Banquetas para quem come na calçada.
		for _, sx in { -1, 1 } do
			part("Stool", 0.9, 0.2, 0.9, bx + sx * 2, 2, D / 2 - 0.6, c, "Metal")
			part("StoolLeg", 0.2, 1.9, 0.2, bx + sx * 2, 0.95, D / 2 - 0.6, { 40, 40, 44 }, "Metal")
		end
	elseif shape == "shadeSail" then
		-- Toldo tensionado: postes altos atrás e baixos na frente, lona
		-- inclinada (escoa a chuva para a frente) com bainha.
		local hx, hz = W / 2 - 0.4, D / 2 - 0.4
		local high, low = h - 0.2, h - 2.6
		for k, cn in { { -hx, -hz, high }, { hx, -hz, high }, { hx, hz, low }, { -hx, hz, low } } do
			part(`Post{k}`, 0.35, cn[3], 0.35, cn[1], cn[3] / 2, cn[2], dark, "Metal")
			part(`Foot{k}`, 0.9, 0.2, 0.9, cn[1], 0.1, cn[2], { 150, 150, 150 }, "Concrete")
		end
		local run = 2 * hz
		local slope = math.atan2(high - low, run)
		local len = math.sqrt(run * run + (high - low) ^ 2)
		local sail = base
			* rbx.CFrame.new(0, (high + low) / 2 - 0.3, 0)
			* rbx.CFrame.Angles(slope, 0, 0)
		part("Sail", 2 * hx - 0.6, 0.1, len - 0.6, 0, 0, 0, c, "Fabric").CFrame = sail
		for _, e in { 1, -1 } do
			part("Hem", 2 * hx - 0.6, 0.14, 0.2, 0, 0, 0, shade(c, 0.8), "Fabric").CFrame = sail
				* rbx.CFrame.new(0, 0, e * (len - 0.6) / 2)
		end
	elseif shape == "selfieFrame" then
		-- Moldura gigante para fotos: base, quatro barras, letreiro da marca no
		-- alto (o servidor troca pelo nome da empresa) e lâmpadas em volta.
		part("Base", W, 0.3, D - 1, 0, 0.15, 0, { 150, 150, 150 }, "Concrete")
		part("Mark", 2.4, 0.05, 1.2, 0, 0.32, D / 2 - 0.4, { 250, 200, 50 }, "SmoothPlastic")
		local fw, fh = W - 0.8, h - 2.6
		part("Left", 0.5, fh, 0.5, -fw / 2, 0.3 + fh / 2, 0, c, "Metal")
		part("Right", 0.5, fh, 0.5, fw / 2, 0.3 + fh / 2, 0, c, "Metal")
		part("Bottom", fw, 0.5, 0.5, 0, 0.55, 0, c, "Metal")
		part("TopBar", fw + 0.5, 0.5, 0.5, 0, 0.3 + fh, 0, c, "Metal")
		local sign =
			part("Sign", fw, 2, 0.3, 0, 0.3 + fh + 1.25, 0, { 22, 26, 40 }, "SmoothPlastic")
		local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
		if UDim2 and Vector2 then
			local gui = rbx.Instance.new("SurfaceGui")
			gui.Name = "Brand"
			gui.Face = rbx.Enum.NormalId.Back
			gui.CanvasSize = Vector2.new(600, 160)
			gui.LightInfluence = 0
			gui.Brightness = 1.4
			local backlight = rbx.Instance.new("Frame")
			backlight.Name = "Backlight"
			backlight.Size = UDim2.fromScale(1, 1)
			backlight.BorderSizePixel = 0
			backlight.BackgroundColor3 = rbx.Color3.fromRGB(22, 26, 40)
			backlight.Parent = gui
			local label = rbx.Instance.new("TextLabel")
			label.Name = "Label"
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(0.94, 0.8)
			label.Position = UDim2.fromScale(0.03, 0.1)
			label.TextScaled = true
			if rbx.Font then
				label.FontFace = rbx.Font.fromEnum(rbx.Enum.Font.GothamBlack)
			else
				label.Font = rbx.Enum.Font.GothamBlack
			end
			label.Text = "Empire Tycoon Inc."
			label.TextColor3 = rbx.Color3.fromRGB(255, 200, 70)
			label.ZIndex = 2
			label.Parent = gui
			gui.Parent = sign
		end
		-- Lâmpadas na frente das barras laterais e de cima.
		local bulbs = {}
		for k = 1, 5 do
			local y = 1.2 + (k - 1) * (fh - 1.4) / 4
			table.insert(bulbs, { -fw / 2, y })
			table.insert(bulbs, { fw / 2, y })
		end
		for k = 1, 4 do
			table.insert(bulbs, { -fw / 2 + k * fw / 5, 0.3 + fh })
		end
		-- QA 0at: lâmpadas de 0,3 sumiam à noite. Agora 0,6, mais à frente,
		-- e uma luz no alto que banha a moldura.
		for k, b in bulbs do
			local bulb = part(
				`Bulb{k}`,
				0.6,
				0.6,
				0.6,
				b[1],
				b[2],
				0.45,
				{ 255, 225, 150 },
				"Neon",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
			bulb:SetAttribute("NightGlow", true)
			if k == #bulbs then
				local wash = rbx.Instance.new("PointLight")
				wash.Range = 12
				wash.Brightness = 1.5
				wash.Color = rbx.Color3.fromRGB(255, 225, 150)
				wash.Enabled = false
				wash:SetAttribute("Night", true)
				wash.Parent = bulb
			end
		end
	elseif shape == "outdoorGym" then
		-- Academia ao ar livre: piso emborrachado, barra fixa alta, barras
		-- paralelas e placa de exercícios.
		part("Mat", W - 0.2, 0.15, D - 0.2, 0, 0.08, 0, { 60, 110, 80 }, "Rubber")
		local px = { -W / 2 + 0.5, -W / 2 + 3.2 }
		for _, x in px do
			for _, z in { -D / 2 + 0.6, D / 2 - 0.6 } do
				part("Post", 0.3, h, 0.3, x, h / 2, z, c, "Metal")
			end
			part("Bar", 0.15, 0.15, D - 1.2, x, h - 0.4, 0, { 200, 200, 205 }, "Metal")
		end
		part("TopRail", 2.7, 0.15, 0.15, -W / 2 + 1.85, h - 0.1, -D / 2 + 0.6, c, "Metal")
		part("TopRail", 2.7, 0.15, 0.15, -W / 2 + 1.85, h - 0.1, D / 2 - 0.6, c, "Metal")
		-- Barras paralelas na altura da cintura.
		local bx = W / 2 - 1.8
		for _, z in { -0.6, 0.6 } do
			part("Parallel", 2.6, 0.15, 0.15, bx, 3.2, z, { 200, 200, 205 }, "Metal")
			for _, sx in { -1, 1 } do
				part("ParallelPost", 0.2, 3.2, 0.2, bx + sx * 1.1, 1.6, z, c, "Metal")
			end
		end
		part("InfoPost", 0.2, 3.4, 0.2, W / 2 - 0.4, 1.7, -D / 2 + 0.5, dark, "Metal")
		part(
			"InfoBoard",
			1.2,
			1.4,
			0.08,
			W / 2 - 0.4,
			3.6,
			-D / 2 + 0.58,
			{ 245, 245, 240 },
			"SmoothPlastic"
		)
		part("InfoStripe", 1.2, 0.3, 0.1, W / 2 - 0.4, 4.15, -D / 2 + 0.6, c, "SmoothPlastic")
	elseif shape == "lampBanner" then
		-- Poste com flâmulas: coluna, luminária de braço e dois estandartes na
		-- cor do item (a cor do item vira a cor dos estandartes).
		part("Base", 1.2, 0.6, 1.2, 0, 0.3, 0, dark, "Metal")
		part("Pole", 0.35, h - 0.6, 0.35, 0, 0.6 + (h - 0.6) / 2, 0, dark, "Metal")
		part("Arm", 1.8, 0.2, 0.2, 0.8, h - 0.4, 0, dark, "Metal")
		local lamp = part("Lamp", 0.9, 0.5, 0.9, 1.5, h - 0.75, 0, { 255, 235, 190 }, "Neon")
		lamp:SetAttribute("NightGlow", true)
		part("Shade", 1.2, 0.3, 1.2, 1.5, h - 0.4, 0, dark, "Metal")
		local light = rbx.Instance.new("SpotLight")
		light.Face = rbx.Enum.NormalId.Bottom
		light.Angle = 80
		light.Range = 16
		light.Brightness = 2
		light.Color = rbx.Color3.fromRGB(255, 235, 190)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = lamp
		for k, y in { h - 2.6, h - 6.4 } do
			part(`BannerArm{k}`, 1.6, 0.12, 0.12, -0.8, y + 1.65, 0, dark, "Metal")
			part(`Banner{k}`, 1.4, 3.2, 0.08, -0.85, y, 0, c, "Fabric")
			part(`BannerStripe{k}`, 1.4, 0.4, 0.1, -0.85, y - 1, 0, { 245, 245, 240 }, "Fabric")
		end
	elseif shape == "coffeeCart" then
		-- Carrinho de café: corpo de madeira, rodas, máquina de espresso,
		-- pilha de copos, guarda-sol e lousa com preços.
		part("Body", W - 1.6, 2.6, D - 1.4, -0.4, 1.9, 0, c, "WoodPlanks")
		part("Top", W - 1.4, 0.2, D - 1.2, -0.4, 3.3, 0, { 235, 232, 225 }, "Marble")
		for _, wz in { -1, 1 } do
			part("Wheel", 0.3, 1.4, 1.4, 0, 0, 0, { 30, 30, 34 }, "Rubber", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(-W / 2 + 1.4, 0.7, wz * ((D - 1.4) / 2 + 0.2))
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		part("Handle", 0.15, 0.15, D - 1.6, W / 2 - 0.4, 3, 0, dark, "Metal")
		part("HandleArm", 1.2, 0.12, 0.12, W / 2 - 0.9, 3, -(D - 1.6) / 2, dark, "Metal")
		part("HandleArm", 1.2, 0.12, 0.12, W / 2 - 0.9, 3, (D - 1.6) / 2, dark, "Metal")
		part("Machine", 1.6, 1.2, 1, -1, 4, -0.4, { 200, 200, 205 }, "Metal")
		part("Group", 0.3, 0.3, 0.3, -1, 3.75, 0.2, { 40, 40, 44 }, "Metal")
		for k = 1, 3 do
			part(
				`Cups{k}`,
				0.9,
				0.35,
				0.35,
				0.6 + (k - 1) * 0.45,
				3.85,
				0.4,
				{ 245, 245, 240 },
				"SmoothPlastic",
				{
					Shape = rbx.Enum.PartType.Cylinder,
				}
			).CFrame = base
				* rbx.CFrame.new(0.6 + (k - 1) * 0.45, 3.85, 0.4)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		part("Chalkboard", 1.6, 1.2, 0.06, -0.4, 1.9, (D - 1.4) / 2 + 0.03, { 30, 40, 36 }, "Slate")
		part(
			"ChalkFrame",
			1.8,
			0.12,
			0.08,
			-0.4,
			2.55,
			(D - 1.4) / 2 + 0.04,
			{ 150, 105, 65 },
			"Wood"
		)
		-- Guarda-sol (QA 0at: parecia solto no ar): haste grossa presa na
		-- lateral do tampo, lona em 8 gomos logo acima do carrinho.
		local ux, uz = -W / 2 + 1.2, -0.3
		local top = h - 1.2
		part("UmbrellaClamp", 0.5, 0.5, 0.5, ux, 3.3, uz, dark, "Metal")
		part(
			"UmbrellaPole",
			0.25,
			top - 3.3,
			0.25,
			ux,
			3.3 + (top - 3.3) / 2,
			uz,
			{ 235, 232, 225 },
			"Metal"
		)
		for k = 1, 8 do
			local a = (k - 0.5) * math.pi / 4
			local col = if k % 2 == 0 then { 245, 245, 240 } else { 200, 60, 50 }
			part(`Umbrella{k}`, 2.2, 0.12, 1.7, 0, 0, 0, col, "Fabric").CFrame = base
				* rbx.CFrame.new(ux, top + 0.3, uz)
				* rbx.CFrame.Angles(0, a, 0)
				* rbx.CFrame.new(1.1, -0.4, 0)
				* rbx.CFrame.Angles(0, 0, -0.35)
		end
		part("UmbrellaTip", 0.3, 0.3, 0.3, ux, top + 0.45, uz, { 235, 232, 225 }, "Metal", {
			Shape = rbx.Enum.PartType.Ball,
		})
	elseif shape == "seesaw" then
		-- Gangorra de parquinho: piso de borracha, apoio central, prancha
		-- inclinada, dois assentos com alças.
		part("Mat", W - 0.2, 0.12, D - 0.4, 0, 0.06, 0, { 200, 90, 60 }, "Rubber")
		part("Pivot", 0.8, 1.4, 1.2, 0, 0.82, 0, dark, "Metal")
		local tilt = 0.18
		local plank = base * rbx.CFrame.new(0, 1.55, 0) * rbx.CFrame.Angles(0, 0, tilt)
		part("Plank", W - 0.8, 0.25, 1, 0, 0, 0, c, "Wood").CFrame = plank
		for _, sx in { -1, 1 } do
			local tip = (W - 0.8) / 2 - 0.8
			part("Seat", 1.1, 0.2, 1.1, 0, 0, 0, { 250, 200, 50 }, "SmoothPlastic").CFrame = plank
				* rbx.CFrame.new(sx * tip, 0.22, 0)
			part("HandlePost", 0.15, 1, 0.15, 0, 0, 0, dark, "Metal").CFrame = plank
				* rbx.CFrame.new(sx * (tip - 0.8), 0.6, 0)
			part("HandleBar", 0.15, 0.15, 0.9, 0, 0, 0, dark, "Metal").CFrame = plank
				* rbx.CFrame.new(sx * (tip - 0.8), 1.1, 0)
			part("Bumper", 0.6, 0.4, 0.6, sx * (W / 2 - 1.2), 0.2, 0, { 30, 30, 34 }, "Rubber")
		end
	elseif shape == "bikeRepair" then
		-- Estação de conserto de bicicleta: coluna com dois ganchos para
		-- pendurar o quadro, ferramentas presas por cabo e bomba de ar ao lado.
		part("Plate", W - 0.4, 0.15, D - 0.4, 0, 0.08, 0, { 150, 150, 150 }, "Concrete")
		part("Column", 0.6, h - 1, 0.6, -0.6, (h - 1) / 2 + 0.15, -0.6, c, "Metal")
		for _, sz in { -1, 1 } do
			part("Hanger", 0.15, 0.15, 1.2, -0.6 + sz * 0.25, h - 1.1, 0, dark, "Metal")
			part("Hook", 0.15, 0.5, 0.15, -0.6 + sz * 0.25, h - 1.35, 0.55, dark, "Metal")
		end
		local tools = { { 200, 60, 50 }, { 60, 120, 200 }, { 250, 200, 50 } }
		for k, col in tools do
			part(`Tool{k}`, 0.15, 0.8, 0.08, -0.85 + (k - 1) * 0.25, h - 2.6, -0.26, col, "Metal")
			part(
				`Cable{k}`,
				0.04,
				0.5,
				0.04,
				-0.85 + (k - 1) * 0.25,
				h - 2,
				-0.26,
				{ 30, 30, 34 },
				"Metal"
			)
		end
		part("Pump", 0.5, 2.4, 0.5, 0.9, 1.35, 0.4, c, "Metal")
		part("Gauge", 0.5, 0.5, 0.06, 0.9, 2.2, 0.68, { 245, 245, 240 }, "SmoothPlastic")
		part("Hose", 0.12, 1.6, 0.12, 1.2, 1.1, 0.4, { 30, 30, 34 }, "Rubber")
		part("Plaque", 0.5, 0.7, 0.06, -0.6, 2.2, -0.27, { 245, 245, 240 }, "SmoothPlastic")
	elseif shape == "waterJets" then
		-- Fonte seca de piso: grelha de pedra com 9 bicos; os jatos são colunas
		-- de água translúcidas de alturas diferentes e os bicos acendem à noite.
		part("Plaza", W - 0.2, 0.12, D - 0.2, 0, 0.06, 0, { 170, 170, 175 }, "Slate")
		part("Drain", W - 1.4, 0.05, D - 1.4, 0, 0.13, 0, { 120, 125, 130 }, "DiamondPlate")
		local heights = { 2.2, 3.4, 2.6, 3.8, h - 0.4, 3.2, 2.4, 3.6, 2.8 }
		for k = 1, 9 do
			local gx, gz = (k - 1) % 3 - 1, math.floor((k - 1) / 3) - 1
			local x, z = gx * (W / 4), gz * (D / 4)
			local nozzle = part(`Nozzle{k}`, 0.5, 0.08, 0.5, x, 0.17, z, { 90, 170, 240 }, "Neon")
			nozzle:SetAttribute("NightGlow", true)
			local jh = heights[k]
			part(`Jet{k}`, 0.35, jh, 0.35, x, 0.2 + jh / 2, z, { 170, 215, 245 }, "Glass", {
				Transparency = 0.45,
				CanCollide = false,
			})
			part(`Splash{k}`, 0.8, 0.3, 0.8, x, 0.25 + jh, z, { 200, 230, 250 }, "Glass", {
				Transparency = 0.5,
				CanCollide = false,
				Shape = rbx.Enum.PartType.Ball,
			})
		end
		local glow = rbx.Instance.new("PointLight")
		glow.Range = 12
		glow.Brightness = 1.2
		glow.Color = rbx.Color3.fromRGB(110, 180, 255)
		glow.Enabled = false
		glow:SetAttribute("Night", true)
		local core = part("Core", 0.6, 0.06, 0.6, 0, 0.14, 0, { 90, 170, 240 }, "Neon")
		core:SetAttribute("NightGlow", true)
		glow.Parent = core
	elseif shape == "swingBench" then
		-- Banco-balanço: pórtico de madeira em A, banco pendurado por
		-- correntes, almofadas e telhadinho.
		for _, sx in { -1, 1 } do
			local x = sx * (W / 2 - 0.4)
			for _, sz in { -1, 1 } do
				part("Leg", 0.35, h - 0.4, 0.35, 0, 0, 0, c, "Wood").CFrame = base
					* rbx.CFrame.new(x, (h - 0.4) / 2, sz * 0.9)
					* rbx.CFrame.Angles(sz * 0.22, 0, 0)
			end
		end
		part("Beam", W - 0.4, 0.4, 0.4, 0, h - 0.4, 0, c, "Wood")
		for _, sz in { -1, 1 } do
			part("Roof", W, 0.15, 1.4, 0, 0, 0, dark, "WoodPlanks").CFrame = base
				* rbx.CFrame.new(0, h + 0.05, sz * 0.6)
				* rbx.CFrame.Angles(-sz * 0.35, 0, 0)
		end
		local sw = W - 2.4
		for _, sx in { -1, 1 } do
			part(
				"Chain",
				0.08,
				h - 2.6,
				0.08,
				sx * (sw / 2 - 0.2),
				h - 0.4 - (h - 2.6) / 2,
				0.2,
				{ 90, 90, 95 },
				"Metal"
			)
		end
		part("Seat", sw, 0.25, 1.4, 0, 2, 0.1, { 245, 240, 230 }, "WoodPlanks")
		part("Back", sw, 1.4, 0.2, 0, 2.8, -0.55, { 245, 240, 230 }, "WoodPlanks")
		for k = 1, 2 do
			part(
				`Cushion{k}`,
				sw / 2 - 0.3,
				0.3,
				1.1,
				(k - 1.5) * (sw / 2),
				2.25,
				0.15,
				{ 70, 130, 170 },
				"Fabric"
			)
		end
		for _, sx in { -1, 1 } do
			part(
				"Armrest",
				0.2,
				0.7,
				1.4,
				sx * (sw / 2),
				2.45,
				0.1,
				{ 245, 240, 230 },
				"WoodPlanks"
			)
		end
	elseif shape == "miniCarousel" then
		-- Carrossel infantil: plataforma redonda, mastro listrado, teto em
		-- gomos com lâmpadas na borda e quatro cavalinhos em varas.
		local R = math.min(W, D) / 2 - 0.3
		part("Platform", 0.5, 2 * R, 2 * R, 0, 0.35, 0, { 235, 225, 205 }, "WoodPlanks", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 0.35, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Mast", 0.8, h - 1, 0.8, 0, (h - 1) / 2 + 0.6, 0, { 245, 245, 240 }, "SmoothPlastic")
		part("MastBand", 0.9, 0.5, 0.9, 0, h * 0.45, 0, c, "SmoothPlastic")
		for k = 1, 8 do
			local a = (k - 0.5) * math.pi / 4
			local col = if k % 2 == 0 then { 245, 245, 240 } else c
			part(`Roof{k}`, R + 0.3, 0.15, R * 0.8, 0, 0, 0, col, "Fabric").CFrame = base
				* rbx.CFrame.new(0, h - 0.3, 0)
				* rbx.CFrame.Angles(0, a, 0)
				* rbx.CFrame.new((R + 0.3) / 2, -0.35, 0)
				* rbx.CFrame.Angles(0, 0, -0.3)
			local bx, bz = math.cos(a) * (R + 0.1), -math.sin(a) * (R + 0.1)
			local bulb = part(
				`Bulb{k}`,
				0.45,
				0.45,
				0.45,
				bx,
				h - 1.05,
				bz,
				{ 255, 225, 150 },
				"Neon",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
			bulb:SetAttribute("NightGlow", true)
		end
		local horse = { { 245, 245, 240 }, { 220, 170, 90 }, { 120, 80, 50 }, { 245, 245, 240 } }
		for k = 1, 4 do
			local a = (k - 1) * math.pi / 2 + math.pi / 4
			local r = R * 0.62
			local x, z = math.cos(a) * r, -math.sin(a) * r
			local cf = base * rbx.CFrame.new(x, 0, z) * rbx.CFrame.Angles(0, a, 0)
			part(`Rod{k}`, 0.12, h - 1.3, 0.12, 0, 0, 0, { 220, 180, 60 }, "Metal").CFrame = cf
				* rbx.CFrame.new(0, 0.6 + (h - 1.3) / 2, 0)
			part(`Horse{k}`, 0.5, 0.8, 1.6, 0, 0, 0, horse[k], "SmoothPlastic").CFrame = cf
				* rbx.CFrame.new(0, 2 + (k % 2) * 0.4, 0)
			part(`Head{k}`, 0.45, 0.9, 0.5, 0, 0, 0, horse[k], "SmoothPlastic").CFrame = cf
				* rbx.CFrame.new(0, 2.6 + (k % 2) * 0.4, -0.85)
				* rbx.CFrame.Angles(0.35, 0, 0)
		end
		local light = rbx.Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 1.2
		light.Color = rbx.Color3.fromRGB(255, 225, 150)
		light.Enabled = false
		light:SetAttribute("Night", true)
		local crown = part("Crown", 0.6, 0.6, 0.6, 0, h - 0.05, 0, { 255, 225, 150 }, "Neon", {
			Shape = rbx.Enum.PartType.Ball,
		})
		crown:SetAttribute("NightGlow", true)
		light.Parent = crown
		animate(".", V3(0, 0, 0), V3(0, 1, 0), "spin", 0.45)
	elseif shape == "videoWall" then
		-- Telão de LED: dois pilares, moldura, tela larga que acende à noite
		-- (de dia mostra uma imagem azulada) e caixas de som.
		for _, sx in { -1, 1 } do
			part("Pillar", 0.8, h, 0.8, sx * (W / 2 - 0.5), h / 2, -0.4, dark, "Metal")
			part(
				"Speaker",
				0.8,
				1.4,
				0.7,
				sx * (W / 2 - 0.5),
				h - 6.4,
				0.35,
				{ 30, 30, 34 },
				"Metal"
			)
		end
		local sw, sh = W - 2, 5
		part("Frame", sw + 0.4, sh + 0.4, 0.4, 0, h - 2.8, -0.4, { 30, 30, 34 }, "Metal")
		local screen = part("Screen", sw, sh, 0.06, 0, h - 2.8, -0.17, { 70, 140, 230 }, "Neon")
		screen:SetAttribute("NightGlow", true)
		local stripe = part("Glow", sw, 0.6, 0.07, 0, h - 4.4, -0.16, { 255, 200, 70 }, "Neon")
		stripe:SetAttribute("NightGlow", true)
		part("Base", W, 0.4, 1.6, 0, 0.2, -0.2, { 150, 150, 150 }, "Concrete")
		local light = rbx.Instance.new("SurfaceLight")
		light.Face = rbx.Enum.NormalId.Back
		light.Angle = 70
		light.Range = 14
		light.Brightness = 1.5
		light.Color = rbx.Color3.fromRGB(120, 170, 255)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = screen
	elseif shape == "palletSofa" then
		-- Sofá de paletes: duas camadas de palete (tábuas e taquinhos),
		-- encosto de palete em pé, almofadas e mesinha de caixote.
		for layer = 0, 1 do
			local y = 0.3 + layer * 0.55
			part(`Deck{layer}`, W - 2.2, 0.15, D - 0.6, -0.8, y + 0.2, 0, c, "WoodPlanks")
			for _, bx in { -W / 2 + 0.6, -0.8, W / 2 - 2.2 } do
				part(`Block{layer}`, 0.5, 0.35, D - 0.6, bx, y, 0, dark, "Wood")
			end
		end
		part("BackPallet", W - 2.2, 2, 0.25, -0.8, 2.1, -D / 2 + 0.5, c, "WoodPlanks")
		part("BackSlat", W - 2.2, 0.3, 0.3, -0.8, 1.7, -D / 2 + 0.55, dark, "Wood")
		part("Cushion", W - 2.6, 0.45, D - 1.4, -0.8, 1.45, 0.2, { 235, 225, 200 }, "Fabric")
		for k = 1, 3 do
			part(
				`Pillow{k}`,
				1.3,
				1.1,
				0.35,
				-0.8 + (k - 2) * 1.6,
				2.15,
				-D / 2 + 0.85,
				({ { 200, 90, 60 }, { 60, 130, 120 }, { 230, 180, 60 } })[k],
				"Fabric"
			)
		end
		part("Crate", 1.4, 1.2, 1.4, W / 2 - 0.9, 0.6, 0.3, c, "WoodPlanks")
		part("CrateTop", 1.5, 0.1, 1.5, W / 2 - 0.9, 1.25, 0.3, dark, "Wood")
		part("Mug", 0.3, 0.35, 0.3, W / 2 - 0.9, 1.47, 0.3, { 245, 245, 240 }, "SmoothPlastic")
	elseif shape == "pingPong" then
		-- Mesa de pingue-pongue de concreto (de praça): tampo azul com linhas,
		-- rede no meio, dois pés e raquetes sobre a mesa.
		local tw, td, ty = W - 1.4, D - 1.2, 2.5
		part("Top", tw, 0.25, td, 0, ty, 0, c, "Concrete")
		part(
			"EdgeLine",
			tw,
			0.03,
			0.12,
			0,
			ty + 0.14,
			td / 2 - 0.06,
			{ 245, 245, 240 },
			"SmoothPlastic"
		)
		part(
			"EdgeLine",
			tw,
			0.03,
			0.12,
			0,
			ty + 0.14,
			-td / 2 + 0.06,
			{ 245, 245, 240 },
			"SmoothPlastic"
		)
		part("CenterLine", tw, 0.03, 0.08, 0, ty + 0.14, 0, { 245, 245, 240 }, "SmoothPlastic")
		for _, sx in { -1, 1 } do
			part(
				"EndLine",
				0.12,
				0.03,
				td,
				sx * (tw / 2 - 0.06),
				ty + 0.14,
				0,
				{ 245, 245, 240 },
				"SmoothPlastic"
			)
			part(
				"Foot",
				1,
				ty - 0.1,
				td - 1,
				sx * (tw / 2 - 1.4),
				(ty - 0.1) / 2,
				0,
				{ 160, 160, 165 },
				"Concrete"
			)
		end
		part(
			"Net",
			0.06,
			0.6,
			td + 0.2,
			0,
			ty + 0.42,
			0,
			{ 30, 30, 34 },
			"Fabric",
			{ Transparency = 0.15 }
		)
		part("NetTape", 0.08, 0.08, td + 0.2, 0, ty + 0.72, 0, { 245, 245, 240 }, "Fabric")
		for _, sx in { -1, 1 } do
			part("NetPost", 0.12, 0.8, 0.12, 0, ty + 0.4, sx * (td / 2 + 0.1), dark, "Metal")
		end
		part("Paddle", 0.6, 0.06, 0.6, -tw / 4, ty + 0.16, 0.6, { 200, 50, 50 }, "Rubber")
		part(
			"PaddleHandle",
			0.4,
			0.08,
			0.15,
			-tw / 4 + 0.5,
			ty + 0.16,
			0.6,
			{ 150, 105, 65 },
			"Wood"
		)
		part("Ball", 0.2, 0.2, 0.2, tw / 4, ty + 0.23, -0.4, { 250, 160, 40 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
	elseif shape == "basketballHoop" then
		-- Cesta de basquete: base com contrapeso, poste curvo (dois trechos),
		-- tabela com quadrado, aro laranja, rede e bola no chão.
		part("Base", 2, 0.8, 2.4, 0, 0.4, -D / 2 + 1.4, { 40, 40, 44 }, "Metal")
		part("Pole", 0.4, h - 2.6, 0.4, 0, 0.8 + (h - 2.6) / 2, -D / 2 + 1.4, c, "Metal")
		part("Arm", 0.35, 0.35, 1.8, 0, h - 1.9, -D / 2 + 2.2, c, "Metal")
		local bz = -D / 2 + 3
		part("Board", 3.6, 2.4, 0.15, 0, h - 1.5, bz, { 245, 245, 240 }, "SmoothPlastic")
		part("BoardFrame", 3.8, 0.12, 0.17, 0, h - 0.3, bz, { 200, 60, 50 }, "Metal")
		part("Square", 1.2, 0.08, 0.17, 0, h - 1.4, bz + 0.01, { 200, 60, 50 }, "SmoothPlastic")
		part("Square", 1.2, 0.08, 0.17, 0, h - 2.1, bz + 0.01, { 200, 60, 50 }, "SmoothPlastic")
		for _, sx in { -1, 1 } do
			part(
				"Square",
				0.08,
				0.7,
				0.17,
				sx * 0.6,
				h - 1.75,
				bz + 0.01,
				{ 200, 60, 50 },
				"SmoothPlastic"
			)
		end
		local ry, rz = h - 2.35, bz + 0.85
		for k = 1, 6 do
			local a = (k - 1) * math.pi / 3
			part(`Rim{k}`, 0.75, 0.08, 0.08, 0, 0, 0, { 240, 110, 30 }, "Metal").CFrame = base
				* rbx.CFrame.new(0, ry, rz)
				* rbx.CFrame.Angles(0, a, 0)
				* rbx.CFrame.new(0, 0, 0.65)
		end
		part("Bracket", 0.3, 0.08, 0.6, 0, ry, bz + 0.3, { 240, 110, 30 }, "Metal")
		part("Net", 1, 0.9, 1, 0, ry - 0.5, rz, { 245, 245, 240 }, "Fabric", { Transparency = 0.4 })
		part("Ball", 0.9, 0.9, 0.9, 1.2, 0.45, D / 2 - 0.8, { 230, 110, 40 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
		part("Court", W - 0.2, 0.05, D - 0.2, 0, 0.03, 0, { 80, 120, 170 }, "Concrete")
		part(
			"CourtLine",
			W - 1.2,
			0.03,
			0.15,
			0,
			0.07,
			D / 2 - 1.2,
			{ 245, 245, 240 },
			"SmoothPlastic"
		)
	elseif shape == "trampoline" then
		-- Cama elástica redonda com pés, borda acolchoada, rede de proteção em
		-- postes e escadinha na frente.
		local R = math.min(W, D) / 2 - 1
		local y = 2.2
		part("Mat", 0.1, 2 * R - 0.6, 2 * R - 0.6, 0, y, 0, { 30, 30, 34 }, "Fabric", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, y, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		for k = 1, 8 do
			local a = (k - 0.5) * math.pi / 4
			local x, z = math.cos(a) * (R - 0.15), -math.sin(a) * (R - 0.15)
			local seg = 2 * R * math.sin(math.pi / 8) + 0.1
			part(`Pad{k}`, 0.6, 0.25, seg, 0, 0, 0, c, "Fabric").CFrame = base
				* rbx.CFrame.new(x, y + 0.05, z)
				* rbx.CFrame.Angles(0, a, 0)
			if k % 2 == 1 then
				part(`Leg{k}`, 0.2, y, 0.2, x, y / 2, z, dark, "Metal")
			end
			part(`NetPole{k}`, 0.15, 3.6, 0.15, x * 1.02, y + 1.8, z * 1.02, dark, "Metal")
		end
		for k = 1, 8 do
			local a = (k - 0.5) * math.pi / 4 + math.pi / 8
			local x, z = math.cos(a) * (R - 0.1), -math.sin(a) * (R - 0.1)
			local seg = 2 * R * math.sin(math.pi / 8)
			if k ~= 6 then -- abertura na frente (+Z), onde fica a escadinha
				part(
					`Net{k}`,
					0.05,
					3.2,
					seg,
					0,
					0,
					0,
					{ 40, 40, 44 },
					"Fabric",
					{ Transparency = 0.6 }
				).CFrame = base
					* rbx.CFrame.new(x, y + 1.8, z)
					* rbx.CFrame.Angles(0, a, 0)
			end
		end
		-- Escadinha de dois degraus encostada na abertura da rede.
		for k, sy in { 1.45, 0.75 } do
			part(`Step{k}`, 1.2, 0.12, 0.4, 0, sy, R + 0.15 + k * 0.3, dark, "Metal")
		end
		for _, sx in { -1, 1 } do
			part("LadderRail", 0.12, 2.2, 0.12, 0, 0, 0, dark, "Metal").CFrame = base
				* rbx.CFrame.new(sx * 0.6, 1.05, R + 0.6)
				* rbx.CFrame.Angles(-0.3, 0, 0)
		end
	elseif shape == "hopscotch" then
		-- Amarelinha pintada no chão: casas numeradas de 1 a 10 ao longo da
		-- frente (+Z para -Z), com o "céu" em meia-lua no fim e uma pedrinha.
		local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
		local function number(tile: any, n: number)
			if not (UDim2 and Vector2) then
				return
			end
			local gui = rbx.Instance.new("SurfaceGui")
			gui.Name = "Number"
			gui.Face = rbx.Enum.NormalId.Top
			gui.CanvasSize = Vector2.new(100, 100)
			local label = rbx.Instance.new("TextLabel")
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(1, 1)
			label.TextScaled = true
			label.Text = tostring(n)
			label.TextColor3 = rbx.Color3.fromRGB(245, 245, 240)
			label.Parent = gui
			gui.Parent = tile
		end
		local s = 1.5
		local rows = { { 1 }, { 2 }, { 3 }, { 4, 5 }, { 6 }, { 7, 8 }, { 9 } }
		local z = D / 2 - 0.4 - s / 2
		for r, row in rows do
			for k, n in row do
				local x = if #row == 1 then 0 else (k - 1.5) * (s + 0.1)
				local col = if n % 2 == 0 then c else shade(c, 0.75)
				-- QA 0av: na face Top o "alto" do texto aponta para -X da peça.
				-- Girar o ladrilho -90° em Y põe o número de pé para quem olha
				-- da frente (+Z).
				local tile = part(`Tile{n}`, s, 0.05, s, x, 0.03, z, col, "SmoothPlastic")
				tile.CFrame = base
					* rbx.CFrame.new(x, 0.03, z)
					* rbx.CFrame.Angles(0, -math.pi / 2, 0)
				number(tile, n)
			end
			z -= s + 0.1
			local _ = r
		end
		local sky =
			part("Sky", 0.05, 2 * s + 0.1, 2 * s + 0.1, 0, 0, 0, shade(c, 0.9), "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			})
		sky.CFrame = base
			* rbx.CFrame.new(0, 0.03, z + s / 2 - 0.4)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		local skyLabel = part(
			"SkyLabel",
			s,
			0.02,
			s,
			0,
			0.07,
			z + s / 2 - 0.4,
			{ 255, 255, 255 },
			"SmoothPlastic",
			{
				Transparency = 1,
				CanCollide = false,
			}
		)
		skyLabel.CFrame = base
			* rbx.CFrame.new(0, 0.07, z + s / 2 - 0.4)
			* rbx.CFrame.Angles(0, -math.pi / 2, 0)
		number(skyLabel, 10)
		part("Pebble", 0.35, 0.2, 0.3, 0.3, 0.12, D / 2 - 0.4 - s * 2.5, { 130, 125, 120 }, "Slate")
	elseif shape == "flowerClock" then
		-- Relógio floral: canteiro redondo de grama com borda de pedra, doze
		-- tufos de flores como horas, ponteiros grandes e pino central.
		local r = math.min(W, D) / 2 - 0.3
		part("Rim", 0.5, 2 * r, 2 * r, 0, 0, 0, { 170, 165, 155 }, "Slate", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 0.25, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Lawn", 0.5, 2 * r - 0.6, 2 * r - 0.6, 0, 0, 0, { 80, 140, 70 }, "Grass", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 0.3, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		local petals = { { 230, 60, 60 }, { 250, 200, 50 }, { 240, 120, 180 }, { 245, 245, 240 } }
		for k = 1, 12 do
			local a = k * math.pi / 6
			local x, z = math.sin(a) * (r - 0.9), math.cos(a) * (r - 0.9)
			local big = k % 3 == 0
			local sz = if big then 0.9 else 0.6
			part(
				`Hour{k}`,
				sz,
				sz * 0.7,
				sz,
				x,
				0.55 + sz * 0.3,
				z,
				petals[k % #petals + 1],
				"Grass",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
		end
		-- Ponteiros marcando 10h10, apoiados um pouco acima da grama.
		for _, hand in
			{
				{ len = r - 1.4, a = math.rad(300), w = 0.35, y = 0.62 },
				{ len = r - 0.9, a = math.rad(60), w = 0.25, y = 0.7 },
			}
		do
			part("Hand", hand.w, 0.1, hand.len, 0, 0, 0, { 40, 40, 44 }, "Metal").CFrame = base
				* rbx.CFrame.new(0, hand.y, 0)
				* rbx.CFrame.Angles(0, -hand.a, 0)
				* rbx.CFrame.new(0, 0, hand.len / 2)
		end
		part(
			"Pin",
			0.4,
			0.4,
			0.4,
			0,
			0.78,
			0,
			{ 220, 180, 60 },
			"Metal",
			{ Shape = rbx.Enum.PartType.Ball }
		)
	elseif shape == "climbingDome" then
		-- Domo de escalada infantil: duas voltas de barras na horizontal e
		-- oito arcos do chão ao topo, sobre piso de borracha.
		local r = math.min(W, D) / 2 - 0.5
		part("Mat", W - 0.2, 0.12, D - 0.2, 0, 0.06, 0, { 200, 90, 60 }, "Rubber")
		local function at(theta: number, phi: number): any
			-- theta: ângulo em volta; phi: altura (0 = chão, pi/2 = topo).
			local rr = r * math.cos(phi)
			return rbx.Vector3.new(
				math.cos(theta) * rr,
				0.12 + math.sin(phi) * r * 0.9,
				-math.sin(theta) * rr
			)
		end
		local n = 0
		local function bar(a: any, b: any, col: { number })
			n += 1
			local mid = (a + b) / 2
			local len = (b - a).Magnitude
			local p = part(`Bar{n}`, 0.18, 0.18, len + 0.1, 0, 0, 0, col, "Metal")
			p.CFrame = base * rbx.CFrame.lookAt(mid, b)
		end
		for k = 0, 7 do
			local t0, t1 = k * math.pi / 4, (k + 1) * math.pi / 4
			bar(at(t0, 0), at(t0, 0.7), c)
			bar(at(t0, 0.7), at(t0, 1.35), c)
			bar(at(t0, 0.45), at(t1, 0.45), { 250, 200, 50 })
			bar(at(t0, 1.0), at(t1, 1.0), { 250, 200, 50 })
		end
		part("Top", 0.6, 0.3, 0.6, 0, 0.12 + r * 0.9 * math.sin(1.35) + 0.1, 0, c, "Metal")
	elseif shape == "giantChess" then
		-- Xadrez gigante de praça: tabuleiro 8×8 pintado (SurfaceGui, sem
		-- peças extras), moldura e algumas peças grandes em jogo.
		local bw = math.min(W, D) - 1
		local board = part("Board", bw, 0.15, bw, 0, 0.08, 0, { 235, 225, 200 }, "SmoothPlastic")
		part("Border", bw + 0.6, 0.1, bw + 0.6, 0, 0.05, 0, { 120, 85, 55 }, "Wood")
		local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
		if UDim2 and Vector2 then
			local gui = rbx.Instance.new("SurfaceGui")
			gui.Name = "Squares"
			gui.Face = rbx.Enum.NormalId.Top
			gui.CanvasSize = Vector2.new(400, 400)
			for i = 0, 7 do
				for j = 0, 7 do
					if (i + j) % 2 == 1 then
						local sq = rbx.Instance.new("Frame")
						sq.BorderSizePixel = 0
						sq.BackgroundColor3 = rbx.Color3.fromRGB(60, 50, 45)
						sq.Size = UDim2.fromScale(1 / 8, 1 / 8)
						sq.Position = UDim2.fromScale(i / 8, j / 8)
						sq.Parent = gui
					end
				end
			end
			gui.Parent = board
		end
		local cellS = bw / 8
		local function pos(i: number, j: number): (number, number)
			return -bw / 2 + (i - 0.5) * cellS, -bw / 2 + (j - 0.5) * cellS
		end
		local white, black = { 245, 240, 230 }, { 40, 38, 40 }
		-- Peão: base, corpo, cabeça.
		local function pawn(i: number, j: number, col: { number })
			local x, z = pos(i, j)
			part("PawnBase", 0.9, 0.25, 0.9, x, 0.28, z, col, "SmoothPlastic")
			part("PawnBody", 0.5, 0.9, 0.5, x, 0.85, z, col, "SmoothPlastic")
			part(
				"PawnHead",
				0.6,
				0.6,
				0.6,
				x,
				1.5,
				z,
				col,
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
		local function rook(i: number, j: number, col: { number })
			local x, z = pos(i, j)
			part("RookBase", 1, 0.3, 1, x, 0.3, z, col, "SmoothPlastic")
			part("RookBody", 0.7, 1.4, 0.7, x, 1.15, z, col, "SmoothPlastic")
			part("RookTop", 0.95, 0.4, 0.95, x, 2.05, z, col, "SmoothPlastic")
		end
		local function king(i: number, j: number, col: { number })
			local x, z = pos(i, j)
			part("KingBase", 1.1, 0.3, 1.1, x, 0.3, z, col, "SmoothPlastic")
			part("KingBody", 0.7, 2, 0.7, x, 1.45, z, col, "SmoothPlastic")
			part("KingCrown", 0.9, 0.3, 0.9, x, 2.6, z, col, "SmoothPlastic")
			part("KingCross", 0.15, 0.6, 0.15, x, 3.05, z, col, "SmoothPlastic")
			part("KingCross", 0.45, 0.15, 0.15, x, 3.1, z, col, "SmoothPlastic")
		end
		pawn(4, 5, white)
		pawn(5, 4, black)
		pawn(3, 6, white)
		rook(1, 8, white)
		rook(8, 1, black)
		king(5, 8, white)
		king(4, 1, black)
	elseif shape == "solarTree" then
		-- Árvore solar: tronco, três galhos com painéis inclinados, anel de LED
		-- que acende à noite e pedestal com tomadas para carregar celular.
		part("Base", 1.6, 0.4, 1.6, 0, 0.2, 0, { 150, 150, 150 }, "Concrete")
		part("Trunk", 0.6, h - 2, 0.6, 0, 0.4 + (h - 2) / 2, 0, c, "Metal")
		for k = 1, 3 do
			local a = (k - 1) * 2 * math.pi / 3 + math.pi / 2
			local y = h - 3.2 + k * 0.6
			local arm = base * rbx.CFrame.new(0, y, 0) * rbx.CFrame.Angles(0, a, 0)
			part(`Branch{k}`, 2.4, 0.25, 0.25, 0, 0, 0, c, "Metal").CFrame = arm
				* rbx.CFrame.new(1.2, 0.35, 0)
				* rbx.CFrame.Angles(0, 0, 0.3)
			part(`Panel{k}`, 2.6, 0.12, 1.8, 0, 0, 0, { 30, 50, 90 }, "Glass").CFrame = arm
				* rbx.CFrame.new(2.4, 0.85, 0)
				* rbx.CFrame.Angles(0, 0, 0.25)
			part(`PanelFrame{k}`, 2.7, 0.08, 1.9, 0, 0, 0, { 200, 200, 205 }, "Metal").CFrame = arm
				* rbx.CFrame.new(2.4, 0.77, 0)
				* rbx.CFrame.Angles(0, 0, 0.25)
			local led = part(`Led{k}`, 1.6, 0.1, 0.2, 0, 0, 0, { 200, 240, 255 }, "Neon")
			led.CFrame = arm * rbx.CFrame.new(2.4, 0.68, 0) * rbx.CFrame.Angles(0, 0, 0.25)
			led:SetAttribute("NightGlow", true)
			if k == 1 then
				local light = rbx.Instance.new("SpotLight")
				light.Face = rbx.Enum.NormalId.Bottom
				light.Angle = 90
				light.Range = 14
				light.Brightness = 1.5
				light.Color = rbx.Color3.fromRGB(200, 240, 255)
				light.Enabled = false
				light:SetAttribute("Night", true)
				light.Parent = led
			end
		end
		part("Pedestal", 1, 2.8, 0.7, 0, 1.8, 1.1, c, "Metal")
		for _, sx in { -1, 1 } do
			part("Button", 0.3, 0.2, 0.05, sx * 0.22, 2.6, 1.47, { 30, 30, 34 }, "SmoothPlastic")
		end
		local badge = part("Screen", 0.7, 0.5, 0.05, 0, 2.15, 1.47, { 90, 220, 140 }, "Neon")
		badge:SetAttribute("NightGlow", true)
	elseif shape == "letterSign" then
		-- Letreiro de letras gigantes para fotos: blocos com uma letra cada
		-- (EMPIRE), base com faixa de LED e luz que lava as letras à noite.
		local word = "EMPIRE"
		local n = #word
		local lw = (W - 1) / n
		part("Plinth", W - 0.2, 0.5, D - 1.4, 0, 0.25, -0.2, { 60, 62, 70 }, "Concrete")
		local strip = part(
			"Glow",
			W - 0.4,
			0.15,
			0.1,
			0,
			0.35,
			(D - 1.4) / 2 - 0.14,
			{ 255, 210, 120 },
			"Neon"
		)
		strip:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("SurfaceLight")
		light.Face = rbx.Enum.NormalId.Top
		light.Angle = 70
		light.Range = 10
		light.Brightness = 1.6
		light.Color = rbx.Color3.fromRGB(255, 210, 140)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = strip
		local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
		local palette = { c, { 245, 245, 240 }, c, { 245, 245, 240 }, c, { 245, 245, 240 } }
		for k = 1, n do
			local x = -W / 2 + 0.5 + (k - 0.5) * lw
			local hk = h - 1 - (k % 2) * 0.4
			local block = part(
				`Letter{k}`,
				lw - 0.15,
				hk,
				1.4,
				x,
				0.5 + hk / 2,
				-0.2,
				palette[k],
				"SmoothPlastic"
			)
			if UDim2 and Vector2 then
				local gui = rbx.Instance.new("SurfaceGui")
				gui.Name = "Glyph"
				gui.Face = rbx.Enum.NormalId.Back
				gui.CanvasSize = Vector2.new(100, 160)
				local label = rbx.Instance.new("TextLabel")
				label.BackgroundTransparency = 1
				label.Size = UDim2.fromScale(1, 1)
				label.TextScaled = true
				if rbx.Font then
					label.FontFace = rbx.Font.fromEnum(rbx.Enum.Font.GothamBlack)
				else
					label.Font = rbx.Enum.Font.GothamBlack
				end
				label.Text = string.sub(word, k, k)
				local dark2 = if k % 2 == 1 then { 245, 245, 240 } else c
				label.TextColor3 = rbx.Color3.fromRGB(dark2[1], dark2[2], dark2[3])
				label.Parent = gui
				gui.Parent = block
			end
		end
	elseif shape == "skateRamp" then
		-- Rampa de skate (quarter pipe): curva em quatro pranchas, borda de
		-- metal (coping), plataforma atrás com guarda-corpo e laterais.
		local depthR = D - 1.6
		local rh = h - 1.6
		local steps = 4
		for k = 1, steps do
			local a0, a1 = (k - 1) / steps * math.pi / 2, k / steps * math.pi / 2
			-- Curva: centro no alto da frente; vai do chão (frente) até a vertical (fundo).
			local function pt(a: number): (number, number)
				return D / 2 - 0.4 - math.sin(a) * depthR, rh - math.cos(a) * rh
			end
			local z0, y0 = pt(a0)
			local z1, y1 = pt(a1)
			local len = math.sqrt((z1 - z0) ^ 2 + (y1 - y0) ^ 2)
			part(`Ramp{k}`, W - 0.6, 0.2, len + 0.05, 0, 0, 0, c, "WoodPlanks").CFrame = base
				* rbx.CFrame.lookAt(
					rbx.Vector3.new(0, (y0 + y1) / 2, (z0 + z1) / 2),
					rbx.Vector3.new(0, y1, z1)
				)
		end
		local backZ = D / 2 - 0.4 - depthR
		part("Coping", W - 0.6, 0.25, 0.25, 0, 0, 0, { 200, 200, 205 }, "Metal").CFrame = base
			* rbx.CFrame.new(0, rh, backZ)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Deck", W - 0.6, 0.2, 1.2, 0, rh - 0.1, backZ - 0.6, c, "WoodPlanks")
		for _, sx in { -1, 1 } do
			part(
				"Side",
				0.15,
				rh,
				depthR + 1.2,
				sx * (W / 2 - 0.3),
				rh / 2,
				D / 2 - 0.4 - (depthR + 1.2) / 2,
				dark,
				"Metal"
			)
			part(
				"RailPost",
				0.15,
				2.4,
				0.15,
				sx * (W / 2 - 0.4),
				rh + 1.2,
				backZ - 1.1,
				{ 200, 200, 205 },
				"Metal"
			)
		end
		part("Rail", W - 0.8, 0.15, 0.15, 0, rh + 2.4, backZ - 1.1, { 200, 200, 205 }, "Metal")
		part("Board", 0.8, 0.12, 2.4, 1, 0.25, D / 2 - 0.2, { 220, 80, 60 }, "Wood")
		for _, wz in { -0.8, 0.8 } do
			part("Truck", 0.9, 0.15, 0.25, 1, 0.12, D / 2 - 0.2 + wz, { 30, 30, 34 }, "Metal")
		end
	elseif shape == "dumpster" then
		-- Caçamba de lixo de rua: corpo com laterais reforçadas, duas tampas
		-- (uma meio aberta), rodízios, alças e faixa refletiva.
		local bh = h - 1.6
		part("Body", W - 0.8, bh, D - 1, 0, 0.6 + bh / 2, 0, c, "Metal")
		for _, sx in { -1, 1 } do
			part("Rib", 0.2, bh, D - 0.8, sx * (W / 2 - 0.5), 0.6 + bh / 2, 0, dark, "Metal")
			part("Pocket", 0.5, 0.6, D - 1.6, sx * (W / 2 - 0.2), 0.6 + bh * 0.7, 0, dark, "Metal")
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(
					"Caster",
					0.4,
					0.6,
					0.4,
					sx * (W / 2 - 1),
					0.3,
					sz * (D / 2 - 0.8),
					{ 30, 30, 34 },
					"Rubber"
				)
			end
		end
		local lw = (W - 0.8) / 2
		part("Lid", lw - 0.05, 0.15, D - 0.8, -lw / 2, 0.68 + bh, 0, { 40, 40, 44 }, "Plastic")
		part("Lid", lw - 0.05, 0.15, D - 0.8, 0, 0, 0, { 40, 40, 44 }, "Plastic").CFrame = base
			* rbx.CFrame.new(lw / 2, 0.6 + bh, -(D - 0.8) / 2)
			* rbx.CFrame.Angles(-0.6, 0, 0)
			* rbx.CFrame.new(0, 0.08, (D - 0.8) / 2)
		part(
			"Stripe",
			W - 0.8,
			0.35,
			0.05,
			0,
			0.6 + bh * 0.25,
			(D - 1) / 2 + 0.03,
			{ 250, 200, 50 },
			"SmoothPlastic"
		)
		part("Handle", 1.2, 0.15, 0.15, -lw / 2, 0.6 + bh - 0.3, (D - 1) / 2 + 0.12, dark, "Metal")
		part("Handle", 1.2, 0.15, 0.15, lw / 2, 0.6 + bh - 0.3, (D - 1) / 2 + 0.12, dark, "Metal")
		part(
			"Bag",
			1.1,
			0.9,
			1,
			-1.6,
			0.45,
			D / 2 - 0.4,
			{ 30, 30, 34 },
			"Plastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
	elseif shape == "acUnit" then
		-- Condensadora de ar-condicionado: gabinete com grade lateral, hélice
		-- atrás da grade frontal, base de borracha e tubos de cobre.
		part("Pad", W - 0.4, 0.3, D - 0.8, 0, 0.15, 0, { 150, 150, 150 }, "Concrete")
		part("Cabinet", W - 0.8, h - 0.6, D - 1.4, 0, 0.3 + (h - 0.6) / 2, 0, c, "Metal")
		local fz = (D - 1.4) / 2
		part(
			"Grille",
			W - 1.4,
			h - 1.2,
			0.06,
			0,
			0.3 + (h - 0.6) / 2,
			fz + 0.03,
			shade(c, 0.7),
			"DiamondPlate"
		)
		part(
			"Fan",
			0.1,
			h - 1.6,
			h - 1.6,
			0,
			0.3 + (h - 0.6) / 2,
			fz - 0.15,
			{ 40, 40, 44 },
			"Metal",
			{
				Shape = rbx.Enum.PartType.Cylinder,
			}
		).CFrame = base
			* rbx.CFrame.new(0, 0.3 + (h - 0.6) / 2, fz - 0.15)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		for k = 1, 3 do
			part(`Blade{k}`, 0.3, h - 1.8, 0.05, 0, 0, 0, { 90, 90, 96 }, "Metal").CFrame = base
				* rbx.CFrame.new(0, 0.3 + (h - 0.6) / 2, fz - 0.1)
				* rbx.CFrame.Angles(0, 0, k * math.pi / 3)
		end
		part("Lid", W - 0.7, 0.15, D - 1.3, 0, h - 0.2, 0, shade(c, 0.85), "Metal")
		for k = 1, 2 do
			part(
				`Pipe{k}`,
				0.2,
				0.2,
				1.4,
				W / 2 - 0.8 - (k - 1) * 0.35,
				1,
				-fz - 0.6,
				{ 190, 110, 60 },
				"Metal"
			)
		end
		part(
			"Badge",
			0.8,
			0.3,
			0.05,
			-W / 2 + 1,
			h - 0.6,
			fz + 0.04,
			{ 60, 140, 220 },
			"SmoothPlastic"
		)
	elseif shape == "drinksKiosk" then
		-- Quiosque de bebidas (de praça/praia): base de madeira, balcão com
		-- janela na frente, telhado de duas águas, cardápio e cocos.
		local kw, kd = W - 1.2, D - 1.6
		part("Floor", kw + 0.4, 0.3, kd + 0.4, 0, 0.15, 0, { 150, 110, 70 }, "WoodPlanks")
		part("Back", kw, h - 3, 0.3, 0, 0.3 + (h - 3) / 2, -kd / 2 + 0.15, c, "WoodPlanks")
		for _, sx in { -1, 1 } do
			part(
				"Side",
				0.3,
				h - 3,
				kd,
				sx * (kw / 2 - 0.15),
				0.3 + (h - 3) / 2,
				0,
				c,
				"WoodPlanks"
			)
		end
		part("Counter", kw, 3, 0.4, 0, 1.8, kd / 2 - 0.2, c, "WoodPlanks")
		part("CounterTop", kw + 0.2, 0.2, 1, 0, 3.4, kd / 2 - 0.1, { 235, 232, 225 }, "Marble")
		for _, sz in { -1, 1 } do
			part("Roof", kw + 1, 0.2, kd / 2 + 1.1, 0, 0, 0, { 200, 150, 70 }, "Fabric").CFrame = base
				* rbx.CFrame.new(0, h - 1.2, sz * (kd / 4 + 0.3))
				* rbx.CFrame.Angles(sz * 0.45, 0, 0)
		end
		part("Ridge", kw + 1.1, 0.3, 0.3, 0, h - 0.45, 0, shade(c, 0.6), "Wood")
		-- Testeira na frente, no alto da abertura; o cardápio fica pendurado nela.
		part("Header", kw, 0.5, 0.3, 0, h - 2.85, kd / 2 - 0.15, c, "WoodPlanks")
		local menu = part(
			"MenuBoard",
			1.8,
			1,
			0.08,
			-kw / 2 + 1.3,
			h - 3.7,
			kd / 2 - 0.2,
			{ 255, 236, 180 },
			"Neon"
		)
		menu:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 1.1
		light.Color = rbx.Color3.fromRGB(255, 225, 160)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = menu
		for k = 1, 3 do
			part(
				`Coconut{k}`,
				0.6,
				0.6,
				0.6,
				-1 + (k - 1) * 0.8,
				3.8,
				kd / 2,
				{ 110, 160, 60 },
				"SmoothPlastic",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
		end
		part("Straw", 0.08, 0.6, 0.08, -1, 4.3, kd / 2, { 230, 60, 60 }, "SmoothPlastic")
		for _, sx in { -1, 1 } do
			part("Stool", 0.9, 0.2, 0.9, sx * 1.6, 2.3, D / 2 - 0.3, shade(c, 0.6), "Wood")
			part("StoolLeg", 0.2, 2.2, 0.2, sx * 1.6, 1.1, D / 2 - 0.3, { 40, 40, 44 }, "Metal")
		end
	elseif shape == "bikeShelter" then
		-- Bicicletário coberto: dois pórticos com cobertura curva de policarbonato,
		-- cinco arcos de estacionar e duas bicicletas.
		for _, sx in { -1, 1 } do
			local x = sx * (W / 2 - 0.4)
			part("Post", 0.3, h - 0.6, 0.3, x, (h - 0.6) / 2, -D / 2 + 0.6, dark, "Metal")
			part("Beam", 0.25, 0.25, D - 0.8, x, h - 0.7, 0, dark, "Metal")
		end
		for k = 1, 4 do
			local a0 = (k - 2.5) * 0.18
			part(
				`Roof{k}`,
				W - 0.4,
				0.1,
				(D - 0.4) / 4 + 0.1,
				0,
				0,
				0,
				{ 170, 210, 230 },
				"Glass",
				{
					Transparency = 0.35,
				}
			).CFrame = base
				* rbx.CFrame.new(0, h - 0.5 - math.abs(k - 2.5) * 0.15, (k - 2.5) * ((D - 0.4) / 4))
				* rbx.CFrame.Angles(a0, 0, 0)
		end
		for k = 1, 5 do
			local x = -W / 2 + 1.2 + (k - 1) * ((W - 2.4) / 4)
			part(`Hoop{k}`, 0.15, 0.15, 1.6, x, 2.2, 0.2, { 200, 200, 205 }, "Metal")
			for _, lz in { -0.8, 0.8 } do
				part(`HoopLeg{k}`, 0.15, 2.2, 0.15, x, 1.1, 0.2 + lz, { 200, 200, 205 }, "Metal")
			end
		end
		for k = 1, 2 do
			local x = -W / 2 + 1.2 + (k * 2 - 1) * ((W - 2.4) / 8) + 0.6
			for _, wz in { -1, 1 } do
				part(
					`Wheel{k}`,
					0.15,
					1.3,
					1.3,
					x,
					0.75,
					0.2 + wz * 0.9,
					{ 25, 25, 28 },
					"Rubber",
					{
						Shape = rbx.Enum.PartType.Cylinder,
					}
				)
			end
			part(
				`Frame{k}`,
				0.15,
				0.15,
				1.8,
				x,
				1.3,
				0.2,
				({ { 200, 60, 50 }, { 60, 140, 200 } })[k],
				"Metal"
			)
			part(`Seat{k}`, 0.3, 0.12, 0.5, x, 1.75, -0.35, { 30, 30, 34 }, "Fabric")
		end
	elseif shape == "monkeyBars" then
		-- Escada horizontal de parquinho: duas escadas nas pontas, trilhos no
		-- alto e barras transversais, piso de borracha.
		part("Mat", W - 0.2, 0.12, D - 0.4, 0, 0.06, 0, { 60, 110, 80 }, "Rubber")
		local top = h - 0.4
		for _, sx in { -1, 1 } do
			for _, sz in { -0.8, 0.8 } do
				part("Post", 0.25, top, 0.25, sx * (W / 2 - 0.5), top / 2, sz, c, "Metal")
			end
			for k = 1, 4 do
				part(
					"Step",
					0.15,
					0.15,
					1.6,
					sx * (W / 2 - 0.5),
					k * (top / 5),
					0,
					{ 250, 200, 50 },
					"Metal"
				)
			end
		end
		for _, sz in { -0.8, 0.8 } do
			part("Rail", W - 1, 0.2, 0.2, 0, top, sz, c, "Metal")
		end
		local n = 7
		for k = 1, n do
			local x = -W / 2 + 0.5 + k * ((W - 1) / (n + 1))
			part(`Rung{k}`, 0.15, 0.15, 1.6, x, top, 0, { 250, 200, 50 }, "Metal")
		end
	elseif shape == "muralWall" then
		-- Muro com mural: parede de blocos com capa, mural colorido pintado na
		-- frente (formas geométricas em SurfaceGui) e luminárias em cima.
		local wallH = h - 0.6
		local wall = part("Wall", W - 0.2, wallH, 0.8, 0, wallH / 2, 0, { 225, 220, 210 }, "Brick")
		part("Coping", W, 0.3, 1, 0, wallH + 0.15, 0, shade(c, 0.6), "Concrete")
		local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
		if UDim2 and Vector2 then
			local gui = rbx.Instance.new("SurfaceGui")
			gui.Name = "Mural"
			gui.Face = rbx.Enum.NormalId.Back
			gui.CanvasSize = Vector2.new(600, 240)
			local shapes = {
				{ 0, 0, 1, 1, { 40, 60, 110 } },
				{ 0, 0.55, 1, 0.45, { 30, 140, 130 } },
				{ 0.06, 0.12, 0.22, 0.5, { 250, 200, 50 } },
				{ 0.3, 0.25, 0.14, 0.6, { 230, 80, 70 } },
				{ 0.48, 0.08, 0.2, 0.42, { 240, 140, 180 } },
				{ 0.72, 0.3, 0.2, 0.55, { 250, 150, 50 } },
				{ 0.62, 0.62, 0.3, 0.12, { 245, 245, 240 } },
				{ 0.1, 0.72, 0.35, 0.1, { 245, 245, 240 } },
			}
			for k, sh in shapes do
				local f = rbx.Instance.new("Frame")
				f.Name = `Shape{k}`
				f.BorderSizePixel = 0
				f.Position = UDim2.fromScale(sh[1], sh[2])
				f.Size = UDim2.fromScale(sh[3], sh[4])
				f.BackgroundColor3 = rbx.Color3.fromRGB(sh[5][1], sh[5][2], sh[5][3])
				f.Rotation = if k > 2 then (k % 3 - 1) * 12 else 0
				f.Parent = gui
			end
			local sun = rbx.Instance.new("Frame")
			sun.Name = "Sun"
			sun.BorderSizePixel = 0
			sun.Position = UDim2.fromScale(0.82, 0.06)
			sun.Size = UDim2.fromScale(0.1, 0.25)
			sun.BackgroundColor3 = rbx.Color3.fromRGB(255, 220, 90)
			local corner = rbx.Instance.new("UICorner")
			corner.CornerRadius = UDim2.fromScale(0.5, 0).X
			corner.Parent = sun
			sun.Parent = gui
			gui.Parent = wall
		end
		for _, sx in { -1, 1 } do
			part(
				"LampArm",
				0.15,
				0.15,
				1.2,
				sx * (W / 4),
				wallH + 0.1,
				0.6,
				{ 40, 40, 44 },
				"Metal"
			)
			local lamp = part(
				"Lamp",
				0.7,
				0.3,
				0.5,
				sx * (W / 4),
				wallH - 0.1,
				1.1,
				{ 255, 235, 190 },
				"Neon"
			)
			lamp:SetAttribute("NightGlow", true)
			local light = rbx.Instance.new("SpotLight")
			light.Face = rbx.Enum.NormalId.Bottom
			light.Angle = 80
			light.Range = 12
			light.Brightness = 1.6
			light.Color = rbx.Color3.fromRGB(255, 235, 190)
			light.Enabled = false
			light:SetAttribute("Night", true)
			light.Parent = lamp
		end
	elseif shape == "ticketBooth" then
		-- Bilheteria de cinema: cabine com vidro na frente, guichê com
		-- passa-ingresso, marquise iluminada com lâmpadas e cordões de fila.
		local bw, bd = W - 2, D - 2.4
		part("Base", bw + 0.4, 0.4, bd + 0.4, 0, 0.2, -0.4, shade(c, 0.6), "Marble")
		part(
			"Back",
			bw,
			h - 2.4,
			0.3,
			0,
			0.4 + (h - 2.4) / 2,
			-0.4 - bd / 2 + 0.15,
			c,
			"SmoothPlastic"
		)
		for _, sx in { -1, 1 } do
			part(
				"Side",
				0.3,
				h - 2.4,
				bd,
				sx * (bw / 2 - 0.15),
				0.4 + (h - 2.4) / 2,
				-0.4,
				c,
				"SmoothPlastic"
			)
		end
		local fz = -0.4 + bd / 2
		part("Lower", bw, 2.6, 0.3, 0, 1.7, fz - 0.15, c, "SmoothPlastic")
		part(
			"Glass",
			bw - 0.6,
			h - 5.2,
			0.1,
			0,
			3 + (h - 5.2) / 2,
			fz - 0.15,
			{ 170, 210, 230 },
			"Glass",
			{
				Transparency = 0.45,
			}
		)
		part("Slot", 1.2, 0.1, 0.6, 0, 3, fz + 0.1, { 200, 200, 205 }, "Metal")
		local marquee =
			part("Marquee", bw + 1, 1.2, 1.4, 0, h - 1.3, -0.1, { 180, 30, 40 }, "SmoothPlastic")
		local _ = marquee
		local sign = part("Glow", bw, 0.7, 0.08, 0, h - 1.3, 0.65, { 255, 220, 120 }, "Neon")
		sign:SetAttribute("NightGlow", true)
		for k = 1, 7 do
			local bulb = part(
				`Bulb{k}`,
				0.35,
				0.35,
				0.35,
				-bw / 2 + (k - 1) * (bw / 6),
				h - 0.6,
				0.65,
				{ 255, 235, 180 },
				"Neon",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
			bulb:SetAttribute("NightGlow", true)
		end
		local light = rbx.Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 1.3
		light.Color = rbx.Color3.fromRGB(255, 220, 140)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = sign
		-- Fila: dois postes com cordão vermelho na frente do guichê.
		for _, sx in { -1, 1 } do
			part("QueuePost", 0.3, 2.4, 0.3, sx * 1.6, 1.2, D / 2 - 0.4, { 220, 180, 60 }, "Metal")
		end
		part("Rope", 3.2, 0.15, 0.15, 0, 2.1, D / 2 - 0.4, { 180, 30, 40 }, "Fabric")
	elseif shape == "luggageCart" then
		-- Carrinho de bagagem de hotel: plataforma com carpete, arco dourado
		-- com barra de cabides, rodízios e malas empilhadas.
		local gold = { 220, 180, 70 }
		part("Platform", W - 0.6, 0.3, D - 0.8, 0, 0.8, 0, gold, "Metal")
		part("Carpet", W - 0.8, 0.06, D - 1, 0, 0.98, 0, c, "Fabric")
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(
					"Caster",
					0.4,
					0.6,
					0.4,
					sx * (W / 2 - 0.7),
					0.3,
					sz * (D / 2 - 0.8),
					{ 30, 30, 34 },
					"Rubber"
				)
			end
		end
		for _, sz in { -1, 1 } do
			part(
				"Upright",
				0.2,
				h - 1.2,
				0.2,
				0,
				0.95 + (h - 1.2) / 2,
				sz * (D / 2 - 0.5),
				gold,
				"Metal"
			)
		end
		part("TopBar", 0.2, 0.2, D - 0.8, 0, h - 0.2, 0, gold, "Metal")
		part("Hanger", 0.6, 0.06, 0.06, 0, h - 0.6, 0.4, { 40, 40, 44 }, "Metal")
		part("Coat", 0.5, 1.6, 1.2, 0, h - 1.5, 0.4, { 50, 60, 90 }, "Fabric")
		local bags = {
			{ 1.6, 1.1, 1, -0.7, -0.8, { 120, 40, 40 } },
			{ 1.3, 1.6, 0.9, 0.8, -0.6, { 40, 60, 90 } },
			{ 1.2, 0.8, 0.8, -0.6, 0.9, { 200, 170, 120 } },
		}
		for k, b in bags do
			part(`Bag{k}`, b[1], b[2], b[3], b[4], 1 + b[2] / 2, b[5], b[6], "Leather")
			part(`BagHandle{k}`, 0.5, 0.15, 0.12, b[4], 1.1 + b[2], b[5], { 30, 30, 34 }, "Leather")
		end
		part("TopBag", 1.1, 0.7, 0.8, -0.7, 2.45, -0.8, { 230, 110, 40 }, "Leather")
	elseif shape == "carLift" then
		-- Elevador automotivo de dois postes: colunas com braços, base, caixa
		-- de comando e um carro erguido (carroceria simples, rodas soltas).
		part("Slab", W - 0.2, 0.1, D - 0.2, 0, 0.05, 0, { 150, 150, 155 }, "Concrete")
		local lift = 3.2
		for _, sx in { -1, 1 } do
			local x = sx * (W / 2 - 0.6)
			part("Column", 0.8, h - 0.2, 0.8, x, (h - 0.2) / 2 + 0.1, 0, c, "Metal")
			part("ColumnBase", 1.4, 0.2, 1.4, x, 0.2, 0, shade(c, 0.6), "Metal")
			for _, sz in { -1, 1 } do
				part(
					"LiftArm",
					2.4,
					0.2,
					0.3,
					x - sx * 1.3,
					lift - 0.2,
					sz * 1.2,
					{ 200, 200, 205 },
					"Metal"
				)
			end
		end
		part("TopBeam", W - 1.2, 0.4, 0.5, 0, h - 0.2, 0, c, "Metal")
		part("Control", 0.6, 1, 0.4, W / 2 - 0.6, 3.2, 0.6, { 40, 40, 44 }, "Metal")
		part("Button", 0.2, 0.2, 0.05, W / 2 - 0.6, 3.3, 0.82, { 220, 50, 50 }, "SmoothPlastic")
		-- Carro erguido: carroceria, cabine de vidro e rodas.
		local cw = W - 4
		part("CarBody", cw, 1.2, 3.4, 0, lift + 0.6, 0, { 60, 110, 180 }, "SmoothPlastic")
		part(
			"CarCabin",
			cw * 0.55,
			1,
			3,
			-0.3,
			lift + 1.7,
			0,
			{ 150, 190, 220 },
			"Glass",
			{ Transparency = 0.3 }
		)
		for _, wx in { -cw / 2 + 1, cw / 2 - 1 } do
			for _, wz in { -1, 1 } do
				part("Wheel", 0.5, 1.4, 1.4, 0, 0, 0, { 25, 25, 28 }, "Rubber", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = base
					* rbx.CFrame.new(wx, lift + 0.3, wz * 1.75)
					* rbx.CFrame.Angles(0, math.pi / 2, 0)
			end
		end
		part("Drain", 1.2, 0.04, 0.6, 0, 0.12, 0, { 40, 40, 44 }, "DiamondPlate")
	elseif shape == "guardBooth" then
		-- Guarita de segurança: cabine com vidro nos quatro lados, porta,
		-- balcão interno, beiral com faixa e luz que acende à noite.
		local bw, bd = W - 1.4, D - 1.4
		local wallH = h - 1.2
		part("Base", bw + 0.4, 0.4, bd + 0.4, 0, 0.2, 0, { 120, 120, 125 }, "Concrete")
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(
					"Corner",
					0.35,
					wallH,
					0.35,
					sx * (bw / 2 - 0.18),
					0.4 + wallH / 2,
					sz * (bd / 2 - 0.18),
					c,
					"Metal"
				)
			end
		end
		part("Skirt", bw, 2.6, bd, 0, 1.7, 0, c, "Metal")
		part(
			"Glass",
			bw - 0.3,
			wallH - 3.2,
			bd - 0.3,
			0,
			3 + (wallH - 3.2) / 2,
			0,
			{ 170, 210, 230 },
			"Glass",
			{
				Transparency = 0.4,
			}
		)
		part(
			"Door",
			1.4,
			wallH - 0.4,
			0.1,
			bw / 2 - 1,
			0.4 + (wallH - 0.4) / 2,
			bd / 2 + 0.03,
			shade(c, 0.8),
			"Metal"
		)
		part(
			"DoorGlass",
			1,
			2.2,
			0.06,
			bw / 2 - 1,
			4.2,
			bd / 2 + 0.09,
			{ 170, 210, 230 },
			"Glass",
			{ Transparency = 0.3 }
		)
		part("Desk", bw - 0.6, 0.15, 0.8, 0, 3, -bd / 2 + 0.6, { 235, 232, 225 }, "Marble")
		part("Monitor", 0.9, 0.6, 0.1, -0.5, 3.4, -bd / 2 + 0.5, { 40, 40, 44 }, "SmoothPlastic")
		part("Roof", bw + 1.4, 0.3, bd + 1.4, 0, h - 0.65, 0, shade(c, 0.6), "Metal")
		local band = part(
			"Glow",
			bw + 1.4,
			0.35,
			0.06,
			0,
			h - 0.65,
			(bd + 1.4) / 2 + 0.03,
			{ 60, 140, 230 },
			"Neon"
		)
		band:SetAttribute("NightGlow", true)
		local lamp = part("Lamp", 0.6, 0.3, 0.6, 0, h - 0.35, 0, { 255, 200, 70 }, "Neon")
		lamp:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 1.3
		light.Color = rbx.Color3.fromRGB(230, 240, 255)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = band
	elseif shape == "vaultDoor" then
		-- Porta de cofre de banco em exposição: moldura de aço, porta redonda
		-- entreaberta com volante de 5 raios, pinos de trava e base.
		local r = math.min(W, h) / 2 - 0.6
		local cy = r + 0.6
		part("Plinth", W - 0.2, 0.4, D - 1, 0, 0.2, -0.3, { 60, 62, 70 }, "Concrete")
		part("FrameBack", W - 0.4, 2 * r + 0.8, 0.8, 0, cy + 0.2, -0.6, shade(c, 0.7), "Metal")
		part("Ring", 0.6, 2 * r + 0.4, 2 * r + 0.4, 0, 0, 0, { 120, 125, 130 }, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, cy + 0.2, -0.3)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		-- Porta aberta ~35° na dobradiça da direita.
		local hinge = base * rbx.CFrame.new(r + 0.2, cy + 0.2, 0) * rbx.CFrame.Angles(0, 0.6, 0)
		local door = hinge * rbx.CFrame.new(-r - 0.2, 0, 0.45)
		part("Door", 0.9, 2 * r, 2 * r, 0, 0, 0, c, "Metal", { Shape = rbx.Enum.PartType.Cylinder }).CFrame = door
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		part(
			"Hub",
			0.4,
			0.9,
			0.9,
			0,
			0,
			0,
			{ 220, 180, 70 },
			"Metal",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = door
			* rbx.CFrame.new(0, 0, 0.6)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		for k = 1, 5 do
			part(`Spoke{k}`, 0.18, 1.6, 0.18, 0, 0, 0, { 220, 180, 70 }, "Metal").CFrame = door
				* rbx.CFrame.new(0, 0, 0.75)
				* rbx.CFrame.Angles(0, 0, k * 2 * math.pi / 5)
				* rbx.CFrame.new(0, 0.8, 0)
		end
		for k = 1, 6 do
			local a = (k - 0.5) * math.pi / 3
			part(`Bolt{k}`, 0.5, 0.35, 0.35, 0, 0, 0, { 200, 200, 205 }, "Metal").CFrame = door
				* rbx.CFrame.Angles(0, 0, a)
				* rbx.CFrame.new(r + 0.1, 0, 0)
		end
		part("Hinge", 0.5, 2 * r * 0.6, 0.5, r + 0.2, cy + 0.2, 0, { 90, 90, 96 }, "Metal")
	elseif shape == "lionStatue" then
		-- Leão sentado sobre pedestal (QA 0ax: o deitado parecia um bloco):
		-- ancas redondas, peito alto inclinado, patas dianteiras retas, juba
		-- volumosa em bolas em volta do rosto, focinho, orelhas e cauda.
		local base0 = 1.8
		part(
			"Pedestal",
			W - 1.6,
			base0 - 0.3,
			D - 1.6,
			0,
			(base0 - 0.3) / 2,
			0,
			{ 170, 165, 155 },
			"Slate"
		)
		part("Cap", W - 1.2, 0.3, D - 1.2, 0, base0 - 0.15, 0, { 190, 185, 175 }, "Slate")
		part("Plinth", W - 1, 0.25, D - 1, 0, 0.12, 0, { 150, 145, 135 }, "Slate")
		local st = c
		local y = base0
		local k = 1.35 -- escala do leão
		local function at(x: number, yy: number, z: number): any
			return base * rbx.CFrame.new(x * k, y + yy * k, z * k)
		end
		local function ball(
			name: string,
			size: number,
			x: number,
			yy: number,
			z: number,
			col: { number }?
		)
			part(name, size * k, size * k, size * k, 0, 0, 0, col or st, "Marble", {
				Shape = rbx.Enum.PartType.Ball,
			}).CFrame =
				at(x, yy, z)
		end
		local function block(
			name: string,
			sx: number,
			sy: number,
			sz: number,
			cf: any,
			col: { number }?
		)
			part(name, sx * k, sy * k, sz * k, 0, 0, 0, col or st, "Marble").CFrame = cf
		end
		for _, sx in { -1, 1 } do
			ball("Haunch", 1.7, sx * 0.7, 0.85, -0.9)
			block("HindPaw", 0.6, 0.35, 1, at(sx * 1.05, 0.18, -0.2))
		end
		block("Torso", 1.6, 2.4, 1.4, at(0, 1.6, -0.35) * rbx.CFrame.Angles(-0.35, 0, 0))
		ball("Chest", 1.7, 0, 2.2, 0.35)
		for _, sx in { -1, 1 } do
			block("Leg", 0.5, 2.1, 0.55, at(sx * 0.45, 1.05, 0.75))
			block("Paw", 0.65, 0.35, 0.85, at(sx * 0.45, 0.18, 0.95))
		end
		-- Juba: bola grande atrás e coroa de bolas em volta do rosto.
		local mane = shade(st, 0.88)
		ball("Mane", 2.3, 0, 3.25, 0.35, mane)
		for m = 1, 8 do
			local a = (m - 1) * math.pi / 4
			ball(`ManeTuft{m}`, 1.1, math.cos(a) * 1.05, 3.3 + math.sin(a) * 1.05, 0.75, mane)
		end
		ball("Head", 1.35, 0, 3.3, 1.05)
		block("Muzzle", 0.85, 0.55, 0.6, at(0, 3.0, 1.75))
		block("Nose", 0.35, 0.22, 0.2, at(0, 3.22, 2.05), shade(st, 0.55))
		block("Brow", 0.95, 0.2, 0.3, at(0, 3.6, 1.62), shade(st, 0.95))
		for _, sx in { -1, 1 } do
			ball("Ear", 0.4, sx * 0.55, 4.0, 0.95)
			ball("Eye", 0.16, sx * 0.3, 3.42, 1.7, shade(st, 0.45))
		end
		-- Cauda descendo pela lateral do pedestal, com tufo na ponta.
		block("Tail", 0.25, 0.25, 1.5, at(1.15, 0.25, -1.25) * rbx.CFrame.Angles(0, 0.5, 0))
		ball("TailTuft", 0.45, 1.45, 0.25, -0.55, mane)
	elseif shape == "redCarpet" then
		-- Tapete vermelho de entrada: tapete com barra dourada, postes de
		-- latão nas laterais com cordões vermelhos e dois vasos de topiaria.
		part("Carpet", W - 1.6, 0.08, D - 0.4, 0, 0.04, 0, c, "Fabric")
		for _, sx in { -1, 1 } do
			part(
				"Trim",
				0.2,
				0.09,
				D - 0.4,
				sx * ((W - 1.6) / 2 - 0.2),
				0.05,
				0,
				{ 220, 180, 70 },
				"Fabric"
			)
		end
		local n = 4
		for _, sx in { -1, 1 } do
			local x = sx * (W / 2 - 0.4)
			for k = 1, n do
				local z = -D / 2 + 0.8 + (k - 1) * ((D - 1.6) / (n - 1))
				part("PostBase", 0.6, 0.15, 0.6, x, 0.08, z, { 220, 180, 70 }, "Metal")
				part("Post", 0.2, 2.6, 0.2, x, 1.4, z, { 220, 180, 70 }, "Metal")
				part(
					"Knob",
					0.35,
					0.35,
					0.35,
					x,
					2.75,
					z,
					{ 220, 180, 70 },
					"Metal",
					{ Shape = rbx.Enum.PartType.Ball }
				)
				if k < n then
					local step = (D - 1.6) / (n - 1)
					part(
						"Rope",
						0.15,
						0.15,
						step - 0.2,
						x,
						2.3,
						z + step / 2,
						{ 170, 20, 40 },
						"Fabric"
					)
				end
			end
		end
		for _, sx in { -1, 1 } do
			part(
				"Planter",
				1,
				1,
				1,
				sx * ((W - 1.6) / 2 - 0.9),
				0.5,
				D / 2 - 0.7,
				{ 40, 40, 44 },
				"Metal"
			)
			part(
				"Topiary",
				1.2,
				1.2,
				1.2,
				sx * ((W - 1.6) / 2 - 0.9),
				1.7,
				D / 2 - 0.7,
				{ 60, 120, 60 },
				"Grass",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
		end
	elseif shape == "valetStand" then
		-- Púlpito de manobrista: púlpito com caixa de chaves, guarda-chuva
		-- grande, placa "Valet" e cone ao lado.
		part("Podium", 1.6, 3.6, 1.2, 0, 1.8, -0.3, c, "WoodPlanks")
		part("Top", 1.9, 0.15, 1.5, 0, 3.7, -0.3, { 40, 40, 44 }, "Metal").CFrame = base
			* rbx.CFrame.new(0, 3.7, -0.3)
			* rbx.CFrame.Angles(0.2, 0, 0)
		part("KeyBox", 1.2, 0.9, 0.15, 0, 2.6, 0.38, { 40, 40, 44 }, "Metal")
		for k = 1, 6 do
			part(
				`Key{k}`,
				0.08,
				0.25,
				0.08,
				-0.45 + ((k - 1) % 3) * 0.45,
				2.75 - math.floor((k - 1) / 3) * 0.4,
				0.5,
				{ 220, 180, 70 },
				"Metal"
			)
		end
		part("Plate", 1.2, 0.35, 0.06, 0, 3.3, 0.33, { 220, 180, 70 }, "Metal")
		part("UmbrellaPole", 0.15, h - 1, 0.15, -0.95, (h - 1) / 2, -0.5, { 40, 40, 44 }, "Metal")
		for k = 1, 8 do
			local a = (k - 0.5) * math.pi / 4
			local col = if k % 2 == 0 then { 245, 245, 240 } else { 30, 30, 34 }
			part(`Umbrella{k}`, 1.6, 0.1, 1.3, 0, 0, 0, col, "Fabric").CFrame = base
				* rbx.CFrame.new(-0.95, h - 0.7, -0.5)
				* rbx.CFrame.Angles(0, a, 0)
				* rbx.CFrame.new(0.8, -0.3, 0)
				* rbx.CFrame.Angles(0, 0, -0.35)
		end
		part("Cone", 0.7, 1, 0.7, 1.2, 0.5, 1.1, { 240, 110, 30 }, "SmoothPlastic")
		part("ConeBand", 0.72, 0.2, 0.72, 1.2, 0.65, 1.1, { 245, 245, 240 }, "SmoothPlastic")
	elseif shape == "waterTank" then
		-- Caixa d'água em torre: quatro pernas com travas em X, tanque
		-- redondo com teto cônico em gomos e escada.
		local legH = h - 6
		local lx = W / 2 - 0.8
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part("Leg", 0.4, legH, 0.4, sx * lx, legH / 2, sz * lx, dark, "Metal")
			end
		end
		for _, side in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
			local len = math.sqrt((2 * lx) ^ 2 + legH ^ 2)
			local mid = rbx.Vector3.new(side[1] * lx, legH / 2, side[2] * lx)
			for _, sgn in { -1, 1 } do
				local a = mid + rbx.Vector3.new(side[2] * lx * sgn, -legH / 2, side[1] * lx * sgn)
				local b = mid + rbx.Vector3.new(-side[2] * lx * sgn, legH / 2, -side[1] * lx * sgn)
				local p = part("Brace", 0.15, 0.15, len, 0, 0, 0, dark, "Metal")
				p.CFrame = base * rbx.CFrame.lookAt((a + b) / 2, b)
			end
		end
		part("Deck", W - 0.6, 0.3, D - 0.6, 0, legH + 0.15, 0, dark, "Metal")
		local tr = math.min(W, D) / 2 - 0.6
		part(
			"Tank",
			4.4,
			2 * tr,
			2 * tr,
			0,
			0,
			0,
			c,
			"Wood",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(0, legH + 2.5, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		for k = 1, 3 do
			part(`Hoop{k}`, 0.12, 2 * tr + 0.1, 2 * tr + 0.1, 0, 0, 0, dark, "Metal", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(0, legH + 1.1 + (k - 1) * 1.4, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		for k = 1, 8 do
			local a = (k - 0.5) * math.pi / 4
			part(`Roof{k}`, tr + 0.3, 0.15, tr * 0.85, 0, 0, 0, shade(c, 0.6), "WoodPlanks").CFrame = base
				* rbx.CFrame.new(0, h - 0.4, 0)
				* rbx.CFrame.Angles(0, a, 0)
				* rbx.CFrame.new((tr + 0.3) / 2, -0.45, 0)
				* rbx.CFrame.Angles(0, 0, -0.5)
		end
		for _, sx in { -0.35, 0.35 } do
			part(
				"LadderRail",
				0.12,
				legH + 4.4,
				0.12,
				sx,
				(legH + 4.4) / 2,
				lx + 0.3,
				{ 90, 90, 96 },
				"Metal"
			)
		end
		for k = 1, 6 do
			part(
				`Rung{k}`,
				0.7,
				0.1,
				0.1,
				0,
				k * (legH + 4.4) / 7,
				lx + 0.3,
				{ 90, 90, 96 },
				"Metal"
			)
		end
	elseif shape == "outdoorShower" then
		-- Ducha de área externa: estrado de madeira com ralo, coluna de inox,
		-- chuveiro em arco, torneira e toalha num gancho.
		part("Deck", W - 0.6, 0.3, D - 0.6, 0, 0.15, 0, { 160, 120, 80 }, "WoodPlanks")
		for k = 1, 4 do
			part(
				`Gap{k}`,
				W - 0.6,
				0.32,
				0.06,
				0,
				0.16,
				-D / 2 + 0.3 + k * ((D - 0.6) / 5),
				{ 90, 70, 50 },
				"Wood"
			)
		end
		part("Drain", 0.6, 0.05, 0.6, 0, 0.33, 0, { 200, 200, 205 }, "DiamondPlate")
		part("Column", 0.3, h - 0.3, 0.3, 0, 0.3 + (h - 0.3) / 2, -D / 2 + 0.6, c, "Metal")
		part("Arm", 0.2, 0.2, 1.4, 0, h - 0.1, -D / 2 + 1.2, c, "Metal")
		part(
			"Head",
			0.12,
			0.9,
			0.9,
			0,
			h - 0.25,
			-D / 2 + 1.9,
			c,
			"Metal",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(0, h - 0.25, -D / 2 + 1.9)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part(
			"Valve",
			0.3,
			0.3,
			0.3,
			0,
			3.2,
			-D / 2 + 0.85,
			{ 200, 50, 50 },
			"Metal",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part("Hook", 0.1, 0.1, 0.4, 0.3, 4.6, -D / 2 + 0.85, c, "Metal")
		part("Towel", 0.08, 1.6, 0.8, 0.38, 3.9, -D / 2 + 1.05, { 240, 120, 60 }, "Fabric")
		local water = part(
			"Water",
			0.7,
			h - 1.4,
			0.7,
			0,
			0.3 + (h - 1.4) / 2 + 0.3,
			-D / 2 + 1.9,
			{ 170, 215, 245 },
			"Glass",
			{
				Transparency = 0.7,
				CanCollide = false,
			}
		)
		local _ = water
	elseif shape == "electricBox" then
		-- Caixa de energia de rua (transformador em pedestal): gabinete com
		-- portas, aletas de ventilação, placa de perigo e grafite colorido.
		part("Pad", W - 0.4, 0.3, D - 0.8, 0, 0.15, 0, { 150, 150, 150 }, "Concrete")
		part("Cabinet", W - 0.8, h - 0.6, D - 1.4, 0, 0.3 + (h - 0.6) / 2, 0, c, "Metal")
		local fz = (D - 1.4) / 2
		part(
			"DoorSeam",
			0.06,
			h - 1,
			0.04,
			0,
			0.3 + (h - 0.6) / 2,
			fz + 0.02,
			shade(c, 0.6),
			"Metal"
		)
		for k = 1, 4 do
			part(
				`Vent{k}`,
				W - 1.6,
				0.08,
				0.06,
				0,
				h - 0.8 - k * 0.25,
				fz + 0.03,
				shade(c, 0.6),
				"Metal"
			)
		end
		part("Warning", 0.7, 0.6, 0.05, 0.6, 2.4, fz + 0.04, { 250, 200, 40 }, "SmoothPlastic")
		part("Bolt", 0.12, 0.3, 0.05, 0.6, 2.4, fz + 0.07, { 30, 30, 34 }, "SmoothPlastic")
		part("Handle", 0.1, 0.5, 0.1, -0.15, 1.8, fz + 0.06, { 40, 40, 44 }, "Metal")
		part("Handle", 0.1, 0.5, 0.1, 0.15, 1.8, fz + 0.06, { 40, 40, 44 }, "Metal")
		-- Grafite nas laterais (faixas coloridas inclinadas).
		local graffiti = { { 230, 60, 120 }, { 60, 200, 220 }, { 250, 200, 50 } }
		for k, col in graffiti do
			for _, sx in { -1, 1 } do
				part(`Paint{k}`, 0.04, 0.4, D - 1.8, 0, 0, 0, col, "SmoothPlastic").CFrame = base
					* rbx.CFrame.new(sx * ((W - 0.8) / 2 + 0.02), 1 + k * 0.6, 0)
					* rbx.CFrame.Angles(0.3 * (k - 2), 0, 0)
			end
		end
		part("Roof", W - 0.6, 0.15, D - 1.2, 0, h - 0.2, 0, shade(c, 0.8), "Metal")
	elseif shape == "christmasTree" then
		-- Árvore de Natal: cinco camadas de copa em cone (gomos), enfeites em
		-- bolas coloridas, estrela que acende e luzinhas à noite, base com presentes.
		part("Stand", 1.4, 0.6, 1.4, 0, 0.3, 0, { 150, 40, 40 }, "Fabric")
		part("Trunk", 0.6, 1.4, 0.6, 0, 1.1, 0, { 100, 75, 50 }, "Wood")
		local tiers = 5
		local topY = h - 1.2
		for t = 1, tiers do
			local r = (math.min(W, D) / 2 - 0.4) * (1 - (t - 1) / (tiers + 0.6))
			local y = 1.6 + (t - 1) * ((topY - 1.6) / tiers)
			part(
				`Tier{t}`,
				0.9,
				2 * r,
				2 * r,
				0,
				0,
				0,
				c,
				"Grass",
				{ Shape = rbx.Enum.PartType.Cylinder }
			).CFrame = base
				* rbx.CFrame.new(0, y + 0.45, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
			part(
				`TierTop{t}`,
				0.7,
				2 * r * 0.75,
				2 * r * 0.75,
				0,
				0,
				0,
				shade(c, 1.1),
				"Grass",
				{ Shape = rbx.Enum.PartType.Cylinder }
			).CFrame = base
				* rbx.CFrame.new(0, y + 1.05, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
			local cols = { { 220, 40, 40 }, { 250, 200, 50 }, { 60, 120, 220 } }
			for b = 1, 3 do
				local a = b * 2 * math.pi / 3 + t * 0.7
				local bulb = part(
					`Ornament{t}_{b}`,
					0.4,
					0.4,
					0.4,
					math.cos(a) * (r - 0.1),
					y + 0.3,
					-math.sin(a) * (r - 0.1),
					cols[(b + t) % 3 + 1],
					"Neon",
					{
						Shape = rbx.Enum.PartType.Ball,
					}
				)
				bulb:SetAttribute("NightGlow", true)
			end
		end
		local star = part("Star", 0.8, 0.8, 0.25, 0, topY + 0.6, 0, { 255, 215, 80 }, "Neon")
		star.CFrame = base * rbx.CFrame.new(0, topY + 0.6, 0) * rbx.CFrame.Angles(0, 0, math.pi / 4)
		star:SetAttribute("NightGlow", true)
		local star2 = part("Star", 0.8, 0.8, 0.25, 0, topY + 0.6, 0, { 255, 215, 80 }, "Neon")
		star2:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 1.4
		light.Color = rbx.Color3.fromRGB(255, 215, 140)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = star
		local gifts = {
			{ 1, 0.8, 1, -1.3, 1.2, { 200, 40, 50 } },
			{ 0.8, 0.6, 0.8, 1.2, 1.3, { 50, 110, 200 } },
			{ 0.7, 1, 0.7, 0.2, 1.8, { 240, 200, 60 } },
		}
		for g, gift in gifts do
			part(
				`Gift{g}`,
				gift[1],
				gift[2],
				gift[3],
				gift[4],
				gift[2] / 2,
				gift[5],
				gift[6],
				"SmoothPlastic"
			)
			part(
				`Ribbon{g}`,
				gift[1] + 0.02,
				gift[2] + 0.02,
				0.15,
				gift[4],
				gift[2] / 2,
				gift[5],
				{ 245, 245, 240 },
				"Fabric"
			)
		end
	elseif shape == "snowman" then
		-- Boneco de neve: três bolas, olhos e botões de carvão, nariz de
		-- cenoura, cachecol, cartola e braços de galho.
		local snow = { 245, 248, 252 }
		part("Snow", W - 0.6, 0.2, D - 0.6, 0, 0.1, 0, snow, "Snow")
		local balls = { { 2.8, 1.5 }, { 2.1, 3.7 }, { 1.5, 5.3 } }
		for b, bl in balls do
			part(
				`Ball{b}`,
				bl[1],
				bl[1],
				bl[1],
				0,
				bl[2],
				0,
				snow,
				"Snow",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
		for _, sx in { -1, 1 } do
			part(
				"Eye",
				0.18,
				0.18,
				0.18,
				sx * 0.25,
				5.5,
				0.68,
				{ 25, 25, 28 },
				"Slate",
				{ Shape = rbx.Enum.PartType.Ball }
			)
			part("Arm", 0.12, 0.12, 1.8, 0, 0, 0, { 100, 70, 45 }, "Wood").CFrame = base
				* rbx.CFrame.new(sx * 1.6, 4.1, 0)
				* rbx.CFrame.Angles(0, math.pi / 2, sx * 0.5)
		end
		for k = 1, 3 do
			part(
				`Button{k}`,
				0.2,
				0.2,
				0.2,
				0,
				3.1 + k * 0.4,
				1.02 - math.abs(k - 2) * 0.05,
				{ 25, 25, 28 },
				"Slate",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
		part("Nose", 0.15, 0.15, 0.7, 0, 5.3, 0.95, { 240, 120, 30 }, "SmoothPlastic")
		part("Scarf", 1.6, 0.3, 1.6, 0, 4.6, 0, { 200, 40, 50 }, "Fabric")
		part("ScarfTail", 0.4, 1, 0.12, 0.4, 4.1, 0.8, { 200, 40, 50 }, "Fabric")
		part("HatBrim", 1.4, 0.1, 1.4, 0, 6.05, 0, { 25, 25, 28 }, "Fabric")
		part("Hat", 0.95, 1, 0.95, 0, 6.6, 0, { 25, 25, 28 }, "Fabric")
		part("HatBand", 0.97, 0.2, 0.97, 0, 6.25, 0, { 200, 40, 50 }, "Fabric")
	elseif shape == "pizzaOven" then
		-- Forno a lenha externo: base de tijolos, cúpula, boca em arco com
		-- brasa que brilha, chaminé, lenha empilhada e pá de pizza.
		part("Base", W - 0.8, 3, D - 1.2, 0, 1.5, -0.2, { 170, 90, 60 }, "Brick")
		part("Slab", W - 0.4, 0.3, D - 0.8, 0, 3.15, -0.2, { 200, 195, 185 }, "Concrete")
		part("Dome", 4.6, 4.6, 4.6, 0, 3.3, -0.5, c, "Brick", { Shape = rbx.Enum.PartType.Ball })
		local mz = -0.5 + 2.5
		part("Arch", 1.8, 1.4, 0.4, 0, 4, mz - 0.1, shade(c, 0.8), "Brick")
		local ember = part("Mouth", 1.3, 0.9, 0.05, 0, 3.8, mz + 0.12, { 255, 120, 40 }, "Neon")
		ember:SetAttribute("NightGlow", true)
		local glow = rbx.Instance.new("PointLight")
		glow.Range = 8
		glow.Brightness = 1.3
		glow.Color = rbx.Color3.fromRGB(255, 140, 60)
		glow.Enabled = false
		glow:SetAttribute("Night", true)
		glow.Parent = ember
		part("Chimney", 0.6, 2.2, 0.6, 0, 5.4, mz - 0.7, { 60, 60, 64 }, "Metal")
		part("ChimneyCap", 0.9, 0.15, 0.9, 0, 6.55, mz - 0.7, { 60, 60, 64 }, "Metal")
		part("WoodNook", W - 2, 1.4, 0.2, 0, 1.2, (D - 1.2) / 2 - 0.3, { 60, 40, 30 }, "Wood")
		-- Lenha empilhada na frente da base: duas toras embaixo e uma em cima.
		local fz = -0.2 + (D - 1.2) / 2
		for k, lg in { { 0.2, fz + 0.25 }, { 0.2, fz + 0.62 }, { 0.52, fz + 0.43 } } do
			part(`Log{k}`, W - 2.4, 0.36, 0.36, 0, 0, 0, { 120, 85, 55 }, "Wood", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(0, lg[1], lg[2])
		end
		part("Peel", 0.3, 0.05, 3, 0, 0, 0, { 150, 110, 70 }, "Wood").CFrame = base
			* rbx.CFrame.new(W / 2 - 0.5, 2.2, (D - 1.2) / 2)
			* rbx.CFrame.Angles(1.2, 0, 0)
		part("PeelHead", 1, 0.05, 1, 0, 0, 0, { 200, 200, 205 }, "Metal").CFrame = base
			* rbx.CFrame.new(W / 2 - 0.5, 3.6, (D - 1.2) / 2 + 0.55)
			* rbx.CFrame.Angles(1.2, 0, 0)
	elseif shape == "barrelTable" then
		-- Mesa de barril (bar ao ar livre): barril em pé com tampo redondo,
		-- dois banquinhos de barril menor, copos e um balde de gelo.
		part("Barrel", 2.4, 2, 2, 0, 1.2, 0, c, "Wood", { Shape = rbx.Enum.PartType.Cylinder }).CFrame = base
			* rbx.CFrame.new(0, 1.2, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		for k = 1, 2 do
			part(
				`Hoop{k}`,
				0.12,
				2.08,
				2.08,
				0,
				0,
				0,
				{ 60, 60, 64 },
				"Metal",
				{ Shape = rbx.Enum.PartType.Cylinder }
			).CFrame = base
				* rbx.CFrame.new(0, 0.5 + (k - 1) * 1.4, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		part(
			"Top",
			0.15,
			3,
			3,
			0,
			0,
			0,
			shade(c, 1.1),
			"WoodPlanks",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(0, 2.5, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		for _, sx in { -1, 1 } do
			part("Stool", 1.7, 1.1, 1.1, 0, 0, 0, c, "Wood", { Shape = rbx.Enum.PartType.Cylinder }).CFrame = base
				* rbx.CFrame.new(sx * 2.3, 0.85, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
			part(
				"StoolHoop",
				0.1,
				1.16,
				1.16,
				0,
				0,
				0,
				{ 60, 60, 64 },
				"Metal",
				{ Shape = rbx.Enum.PartType.Cylinder }
			).CFrame = base
				* rbx.CFrame.new(sx * 2.3, 1.4, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
			part(
				"Glass",
				0.25,
				0.5,
				0.25,
				sx * 0.6,
				2.83,
				0.3,
				{ 240, 190, 80 },
				"Glass",
				{ Transparency = 0.3 }
			)
		end
		part("Bucket", 0.6, 0.6, 0.6, 0, 2.88, -0.5, { 200, 200, 205 }, "Metal")
		part("Ice", 0.5, 0.1, 0.5, 0, 3.2, -0.5, { 230, 245, 255 }, "Ice")
	elseif shape == "smallPool" then
		-- Piscina pequena: borda de pedra, água translúcida azul, escada de
		-- inox, boia e duas espreguiçadeiras; à noite a água acende por baixo.
		local pw, pd = W - 2.4, D - 5
		part("Deck", W - 0.2, 0.3, D - 0.2, 0, 0.15, 0, { 225, 220, 205 }, "Slate")
		local liner = part("Liner", pw, 0.05, pd, 0, 0.32, -1, { 70, 170, 210 }, "SmoothPlastic")
		-- QA 0ay: luz fraca. O fundo inteiro acende (Neon) à noite e uma luz
		-- de superfície forte ilumina a água e a borda.
		liner:SetAttribute("NightGlow", true)
		local under = rbx.Instance.new("SurfaceLight")
		under.Face = rbx.Enum.NormalId.Top
		under.Angle = 90
		under.Range = 12
		under.Brightness = 3
		under.Color = rbx.Color3.fromRGB(120, 210, 255)
		under.Enabled = false
		under:SetAttribute("Night", true)
		under.Parent = liner
		for _, sx in { -1, 1 } do
			part(
				"Coping",
				0.5,
				0.45,
				pd + 1,
				sx * (pw / 2 + 0.25),
				0.4,
				-1,
				{ 245, 240, 230 },
				"Marble"
			)
		end
		for _, sz in { -1, 1 } do
			part(
				"Coping",
				pw,
				0.45,
				0.5,
				0,
				0.4,
				-1 + sz * (pd / 2 + 0.25),
				{ 245, 240, 230 },
				"Marble"
			)
		end
		local water = part("Water", pw, 0.25, pd, 0, 0.5, -1, { 90, 190, 230 }, "Glass", {
			Transparency = 0.35,
			CanCollide = false,
		})
		local _ = water
		local lamp = part("PoolLight", 0.6, 0.06, 0.6, 0, 0.36, -1, { 140, 220, 255 }, "Neon")
		lamp:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 2.5
		light.Color = rbx.Color3.fromRGB(120, 210, 255)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = lamp
		for _, sx in { -0.35, 0.35 } do
			part(
				"LadderRail",
				0.12,
				1.4,
				0.12,
				pw / 2 - 1 + sx,
				1,
				-1 + pd / 2 + 0.1,
				{ 220, 220, 225 },
				"Metal"
			)
		end
		part(
			"LadderBar",
			0.82,
			0.12,
			0.12,
			pw / 2 - 1,
			1.7,
			-1 + pd / 2 + 0.1,
			{ 220, 220, 225 },
			"Metal"
		)
		part(
			"Ring",
			0.25,
			1.3,
			1.3,
			0,
			0,
			0,
			{ 240, 90, 60 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(-pw / 4, 0.68, -0.8)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		for _, sx in { -1, 1 } do
			local x = sx * (W / 4)
			part("Lounger", 1.4, 0.3, 2.6, x, 0.45, D / 2 - 1.5, { 245, 245, 240 }, "SmoothPlastic")
			part("LoungerBack", 1.4, 0.3, 1.2, 0, 0, 0, { 245, 245, 240 }, "SmoothPlastic").CFrame = base
				* rbx.CFrame.new(x, 0.85, D / 2 - 0.5)
				* rbx.CFrame.Angles(-0.7, 0, 0)
			part(
				"Towel",
				1.1,
				0.05,
				1.6,
				x,
				0.63,
				D / 2 - 1.7,
				if sx < 0 then { 60, 140, 220 } else { 240, 200, 60 },
				"Fabric"
			)
		end
	elseif shape == "cactusGarden" then
		-- Jardim de cactos: canteiro de areia com borda de pedras, cactos de
		-- coluna com braços, cacto bola, agave e pedras.
		part("Bed", W - 0.4, 0.4, D - 0.4, 0, 0.2, 0, { 225, 200, 150 }, "Sand")
		for k = 1, 8 do
			local a = (k - 0.5) * math.pi / 4
			part(
				`Rock{k}`,
				0.9,
				0.5,
				0.9,
				math.cos(a) * (W / 2 - 0.6),
				0.45,
				-math.sin(a) * (D / 2 - 0.6),
				{ 150, 140, 125 },
				"Slate",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
		end
		local green = c
		local function column(x: number, z: number, hh: number)
			part("Column", 0.8, hh, 0.8, x, 0.4 + hh / 2, z, green, "Grass")
			part(
				"ColumnTop",
				0.8,
				0.8,
				0.8,
				x,
				0.4 + hh,
				z,
				green,
				"Grass",
				{ Shape = rbx.Enum.PartType.Ball }
			)
			for _, sx in { -1, 1 } do
				local ay = 0.4 + hh * (if sx > 0 then 0.45 else 0.6)
				part("ArmOut", 0.8, 0.55, 0.55, x + sx * 0.6, ay, z, green, "Grass")
				part("ArmUp", 0.55, 1.4, 0.55, x + sx * 0.9, ay + 0.6, z, green, "Grass")
				part(
					"ArmTip",
					0.55,
					0.55,
					0.55,
					x + sx * 0.9,
					ay + 1.3,
					z,
					green,
					"Grass",
					{ Shape = rbx.Enum.PartType.Ball }
				)
			end
		end
		column(-1, -0.8, h - 1.4)
		column(1.6, 0.6, h - 2.8)
		part(
			"Barrel",
			1.3,
			1.1,
			1.3,
			-1.6,
			0.9,
			1.6,
			shade(green, 1.1),
			"Grass",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part(
			"Bloom",
			0.4,
			0.3,
			0.4,
			-1.6,
			1.5,
			1.6,
			{ 240, 90, 140 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		for k = 1, 5 do
			part(`Agave{k}`, 0.3, 1.3, 0.12, 0, 0, 0, { 110, 150, 120 }, "Grass").CFrame = base
				* rbx.CFrame.new(1.8, 0.9, -1.6)
				* rbx.CFrame.Angles(0, k * 2 * math.pi / 5, 0)
				* rbx.CFrame.Angles(0.5, 0, 0)
		end
	elseif shape == "photoCutout" then
		-- Painel de fotos recortado: placa ilustrada com dois buracos para o
		-- rosto (personagens genéricos de chef e cliente), pés e degrau.
		local pw, ph = W - 0.8, h - 1
		local board = part("Board", pw, ph, 0.2, 0, 0.5 + ph / 2, 0, c, "Wood")
		local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
		if UDim2 and Vector2 then
			local gui = rbx.Instance.new("SurfaceGui")
			gui.Name = "Art"
			gui.Face = rbx.Enum.NormalId.Back
			gui.CanvasSize = Vector2.new(400, 300)
			local blocks = {
				{ 0, 0, 1, 1, { 120, 200, 230 } },
				{ 0, 0.78, 1, 0.22, { 90, 170, 90 } },
				{ 0.08, 0.45, 0.34, 0.45, { 245, 245, 240 } },
				{ 0.13, 0.12, 0.24, 0.12, { 245, 245, 240 } },
				{ 0.58, 0.45, 0.34, 0.45, { 220, 70, 70 } },
				{ 0.6, 0.85, 0.3, 0.1, { 40, 40, 44 } },
				{ 0.4, 0.62, 0.2, 0.06, { 250, 200, 50 } },
			}
			for b, bl in blocks do
				local f = rbx.Instance.new("Frame")
				f.Name = `Paint{b}`
				f.BorderSizePixel = 0
				f.Position = UDim2.fromScale(bl[1], bl[2])
				f.Size = UDim2.fromScale(bl[3], bl[4])
				f.BackgroundColor3 = rbx.Color3.fromRGB(bl[5][1], bl[5][2], bl[5][3])
				f.Parent = gui
			end
			for _, cx in { 0.25, 0.75 } do
				local hole = rbx.Instance.new("Frame")
				hole.Name = "Face"
				hole.BorderSizePixel = 0
				hole.AnchorPoint = Vector2.new(0.5, 0.5)
				hole.Position = UDim2.fromScale(cx, 0.3)
				hole.Size = UDim2.fromScale(1.3 / pw, 1.3 / ph)
				hole.BackgroundColor3 = rbx.Color3.fromRGB(20, 20, 24)
				hole.ZIndex = 3
				local round = rbx.Instance.new("UICorner")
				round.CornerRadius = UDim2.fromScale(0.5, 0).X
				round.Parent = hole
				hole.Parent = gui
			end
			gui.Parent = board
		end
		-- Buracos do rosto (QA 0ay: sumiam atrás da pintura): aro claro e
		-- disco escuro bem à frente da face pintada, e o mesmo círculo escuro
		-- desenhado na própria pintura.
		for _, sx in { -1, 1 } do
			local x = sx * pw / 4
			local y = 0.5 + ph * 0.7
			part("HoleRim", 0.1, 1.7, 1.7, 0, 0, 0, { 245, 240, 230 }, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(x, y, 0.16)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
			part("Hole", 0.12, 1.3, 1.3, 0, 0, 0, { 20, 20, 24 }, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(x, y, 0.24)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		for _, sx in { -1, 1 } do
			part("Foot", 0.3, 0.3, 2, sx * (pw / 2 - 0.4), 0.15, -0.6, shade(c, 0.6), "Wood")
			part("Brace", 0.2, 2.4, 0.2, 0, 0, 0, shade(c, 0.6), "Wood").CFrame = base
				* rbx.CFrame.new(sx * (pw / 2 - 0.4), 1.2, -0.9)
				* rbx.CFrame.Angles(-0.45, 0, 0)
		end
		part("Step", pw - 1, 0.4, 1, 0, 0.2, -1.1, { 150, 150, 150 }, "Concrete")
	elseif shape == "iceCreamBike" then
		-- Triciclo de sorvete: caixa térmica branca na frente com tampas,
		-- duas rodas dianteiras, uma traseira, banco, guidão, guarda-sol e cone.
		local boxY = 1.9
		part("Cooler", W - 1.6, 1.8, D - 1.6, -0.8, boxY, 0, { 245, 245, 240 }, "SmoothPlastic")
		part("Band", W - 1.58, 0.4, D - 1.58, -0.8, boxY - 0.5, 0, c, "SmoothPlastic")
		for _, sz in { -1, 1 } do
			part(
				"Lid",
				(W - 1.6) / 2 - 0.1,
				0.12,
				D - 1.7,
				-0.8 + sz * ((W - 1.6) / 4),
				boxY + 0.96,
				0,
				{ 220, 220, 225 },
				"Metal"
			)
		end
		for _, sz in { -1, 1 } do
			part(
				"Wheel",
				0.25,
				1.6,
				1.6,
				0,
				0,
				0,
				{ 25, 25, 28 },
				"Rubber",
				{ Shape = rbx.Enum.PartType.Cylinder }
			).CFrame = base
				* rbx.CFrame.new(-0.8, 0.8, sz * ((D - 1.6) / 2 + 0.2))
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		part(
			"RearWheel",
			0.2,
			1.6,
			1.6,
			0,
			0,
			0,
			{ 25, 25, 28 },
			"Rubber",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(W / 2 - 0.8, 0.8, 0)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		part("Frame", 2.2, 0.15, 0.15, W / 2 - 1.8, 1.2, 0, dark, "Metal")
		part("SeatPost", 0.15, 1.4, 0.15, W / 2 - 1.2, 1.9, 0, dark, "Metal")
		part("Seat", 0.9, 0.2, 0.6, W / 2 - 1.2, 2.65, 0, { 30, 30, 34 }, "Fabric")
		part("Handlebar", 0.15, 0.15, 1.6, W / 2 - 2.3, 3.2, 0, dark, "Metal")
		part("Stem", 0.15, 0.6, 0.15, W / 2 - 2.3, 2.9, 0, dark, "Metal")
		part(
			"UmbrellaPole",
			0.15,
			h - 2.8,
			0.15,
			-0.8,
			boxY + 0.9 + (h - 2.8) / 2,
			-0.6,
			{ 245, 245, 240 },
			"Metal"
		)
		for k = 1, 8 do
			local a = (k - 0.5) * math.pi / 4
			local col = if k % 2 == 0 then { 245, 245, 240 } else { 240, 120, 170 }
			part(`Umbrella{k}`, 1.7, 0.1, 1.4, 0, 0, 0, col, "Fabric").CFrame = base
				* rbx.CFrame.new(-0.8, h - 0.3, -0.6)
				* rbx.CFrame.Angles(0, a, 0)
				* rbx.CFrame.new(0.85, -0.3, 0)
				* rbx.CFrame.Angles(0, 0, -0.35)
		end
		part("Cone", 0.4, 0.9, 0.4, -0.2, boxY + 1.4, D / 2 - 1, { 220, 170, 100 }, "SmoothPlastic")
		part(
			"Scoop",
			0.55,
			0.55,
			0.55,
			-0.2,
			boxY + 2,
			D / 2 - 1,
			{ 250, 180, 200 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part(
			"Sign",
			W - 1.8,
			0.8,
			0.06,
			-0.8,
			boxY,
			(D - 1.6) / 2 + 0.03,
			{ 240, 120, 170 },
			"SmoothPlastic"
		)
	elseif shape == "fruitTree" then
		-- Laranjeira em vaso grande: vaso de terracota, tronco, copa em bolas
		-- e laranjas espalhadas na copa e no chão.
		part("Pot", 2.6, 2, 2.6, 0, 1, 0, { 190, 110, 70 }, "Slate")
		part("PotRim", 2.9, 0.3, 2.9, 0, 2.05, 0, { 170, 95, 60 }, "Slate")
		part("Soil", 2.4, 0.1, 2.4, 0, 2.02, 0, { 80, 55, 40 }, "Ground")
		part("Trunk", 0.45, h * 0.45, 0.45, 0, 2 + h * 0.225, 0, { 110, 80, 55 }, "Wood")
		local crown = {
			{ 0, h * 0.62, 0, 3 },
			{ -1, h * 0.7, 0.5, 2.3 },
			{ 1, h * 0.72, -0.4, 2.3 },
			{ 0.2, h * 0.86, 0.1, 2.1 },
			{ 0.3, h * 0.66, 1.1, 1.8 },
		}
		for k, b in ipairs(crown) do
			part(
				`Crown{k}`,
				b[4],
				b[4],
				b[4],
				b[1],
				b[2],
				b[3],
				c,
				"Grass",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
		local fruits = {
			{ -1.4, 0.72, 1.3 },
			{ 1.4, 0.68, 0.6 },
			{ 0.2, 0.9, 1.2 },
			{ -0.6, 0.58, 1.55 },
			{ 1.2, 0.84, -1.1 },
			{ -1.5, 0.8, -0.5 },
			{ 0.8, 0.6, 1.6 },
		}
		for k, f in ipairs(fruits) do
			part(
				`Fruit{k}`,
				0.4,
				0.4,
				0.4,
				f[1],
				h * f[2],
				f[3],
				{ 250, 150, 30 },
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
		part(
			"Fallen",
			0.4,
			0.4,
			0.4,
			1.6,
			0.2,
			1.5,
			{ 250, 150, 30 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
	elseif shape == "gardenShed" then
		-- Casinha de ferramentas (QA 0az: cores claras e contrastadas, porta
		-- creme com travessas escuras, telhado terracota): paredes de tábuas, telhado de duas águas,
		-- porta dupla na frente com dobradiças, janelinha, ferramentas encostadas.
		local sw, sd = W - 1.4, D - 1.6
		local wallH = h - 2.4
		part("Floor", sw + 0.2, 0.3, sd + 0.2, 0, 0.15, -0.2, { 120, 85, 55 }, "WoodPlanks")
		part("Walls", sw, wallH, sd, 0, 0.3 + wallH / 2, -0.2, c, "WoodPlanks")
		local fz = -0.2 + sd / 2
		for _, sx in { -1, 1 } do
			part(
				"Door",
				1.3,
				wallH - 0.8,
				0.1,
				sx * 0.67,
				0.3 + (wallH - 0.8) / 2,
				fz + 0.05,
				{ 245, 240, 225 },
				"WoodPlanks"
			)
			part("DoorZ", 0.15, wallH - 1, 0.06, 0, 0, 0, { 90, 70, 55 }, "Wood").CFrame = base
				* rbx.CFrame.new(sx * 0.67, 0.3 + (wallH - 0.8) / 2, fz + 0.12)
				* rbx.CFrame.Angles(0, 0, sx * 0.35)
			part("Hinge", 0.3, 0.15, 0.08, sx * 1.25, 1.2, fz + 0.12, { 40, 40, 44 }, "Metal")
			part(
				"Hinge",
				0.3,
				0.15,
				0.08,
				sx * 1.25,
				wallH - 0.8,
				fz + 0.12,
				{ 40, 40, 44 },
				"Metal"
			)
		end
		part("Window", 1.2, 0.9, 0.06, 0, 0, 0, { 170, 210, 230 }, "Glass", { Transparency = 0.3 }).CFrame = base
			* rbx.CFrame.new(sw / 2 + 0.03, 0.3 + wallH * 0.65, -0.2)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		for _, sz in { -1, 1 } do
			part("Roof", sw + 0.8, 0.2, sd / 2 + 0.9, 0, 0, 0, { 170, 70, 55 }, "WoodPlanks").CFrame = base
				* rbx.CFrame.new(0, 0.3 + wallH + 0.7, -0.2 + sz * (sd / 4 + 0.25))
				* rbx.CFrame.Angles(sz * 0.5, 0, 0)
		end
		-- Oitões: duas cunhas (WedgePart) fecham o triângulo sob o telhado.
		for _, sz in { -1, 1 } do
			local wdg = rbx.Instance.new("WedgePart")
			wdg.Name = "Gable"
			wdg.Anchored = true
			wdg.Size = rbx.Vector3.new(sw, 1.5, sd / 2)
			wdg.Color = rbx.Color3.fromRGB(c[1], c[2], c[3])
			wdg.Material = rbx.Enum.Material.WoodPlanks
			wdg.TopSurface = rbx.Enum.SurfaceType.Smooth
			wdg.BottomSurface = rbx.Enum.SurfaceType.Smooth
			-- Alto no centro (z = -0,2), zerando na frente/fundo.
			wdg.CFrame = base
				* rbx.CFrame.new(0, 0.3 + wallH + 0.75, -0.2 + sz * sd / 4)
				* rbx.CFrame.Angles(0, if sz > 0 then math.pi else 0, 0)
			wdg.Parent = model
		end
		part("Rake", 0.1, 3.2, 0.1, 0, 0, 0, { 120, 85, 55 }, "Wood").CFrame = base
			* rbx.CFrame.new(-sw / 2 - 0.3, 1.8, fz - 0.3)
			* rbx.CFrame.Angles(0, 0, 0.2)
		part("RakeHead", 0.9, 0.12, 0.2, -sw / 2 - 0.6, 0.35, fz - 0.3, { 90, 90, 96 }, "Metal")
		part("Can", 0.7, 0.8, 0.7, sw / 2 + 0.3, 0.4, fz + 0.4, { 60, 140, 90 }, "Metal")
	elseif shape == "greenhouse" then
		-- Estufa pequena: estrutura branca, paredes e telhado de vidro, mesas
		-- de vasos dos dois lados e plantas.
		local gw, gd = W - 0.8, D - 0.8
		local wallH = h - 2.2
		part("Base", gw, 0.4, gd, 0, 0.2, 0, { 160, 160, 160 }, "Concrete")
		part(
			"Glass",
			gw - 0.1,
			wallH,
			gd - 0.1,
			0,
			0.4 + wallH / 2,
			0,
			{ 200, 230, 235 },
			"Glass",
			{
				Transparency = 0.6,
				CanCollide = false,
			}
		)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(
					"Corner",
					0.2,
					wallH,
					0.2,
					sx * (gw / 2 - 0.1),
					0.4 + wallH / 2,
					sz * (gd / 2 - 0.1),
					{ 245, 245, 240 },
					"Metal"
				)
			end
		end
		for _, sz in { -1, 1 } do
			part(
				"RoofGlass",
				gw,
				0.1,
				gd / 2 + 0.3,
				0,
				0,
				0,
				{ 200, 230, 235 },
				"Glass",
				{ Transparency = 0.55 }
			).CFrame = base
				* rbx.CFrame.new(0, 0.4 + wallH + 0.8, sz * (gd / 4))
				* rbx.CFrame.Angles(sz * 0.6, 0, 0)
		end
		part("Ridge", gw + 0.1, 0.2, 0.2, 0, 0.4 + wallH + 1.3, 0, { 245, 245, 240 }, "Metal")
		part("DoorFrame", 1.6, wallH, 0.15, 0, 0.4 + wallH / 2, gd / 2, { 245, 245, 240 }, "Metal")
		part(
			"DoorGap",
			1.2,
			wallH - 0.3,
			0.17,
			0,
			0.4 + (wallH - 0.3) / 2,
			gd / 2,
			{ 200, 230, 235 },
			"Glass",
			{ Transparency = 0.5 }
		)
		for _, sx in { -1, 1 } do
			local x = sx * (gw / 2 - 0.9)
			part("Bench", 1.2, 0.15, gd - 1.2, x, 2.4, -0.2, { 150, 110, 70 }, "WoodPlanks")
			part("BenchLeg", 0.15, 2.3, 0.15, x, 1.25, -gd / 2 + 1, { 150, 110, 70 }, "Wood")
			part("BenchLeg", 0.15, 2.3, 0.15, x, 1.25, gd / 2 - 1.4, { 150, 110, 70 }, "Wood")
			for k = 1, 3 do
				local z = -gd / 2 + 1.2 + (k - 1) * ((gd - 2.8) / 2)
				part("Pot", 0.6, 0.5, 0.6, x, 2.72, z, { 190, 110, 70 }, "Slate")
				part(
					"Plant",
					0.8,
					0.8,
					0.8,
					x,
					3.3,
					z,
					if k == 2 then { 220, 80, 120 } else c,
					"Grass",
					{ Shape = rbx.Enum.PartType.Ball }
				)
			end
		end
	elseif shape == "littleLibrary" then
		-- Minibiblioteca de rua: casinha de madeira num poste, porta de vidro,
		-- duas prateleiras de livros coloridos e telhadinho.
		part("Post", 0.4, 3, 0.4, 0, 1.5, 0, { 110, 80, 55 }, "Wood")
		part("Box", 2.4, 2.4, 1.6, 0, 4.2, 0, c, "WoodPlanks")
		part("Inside", 2.1, 2.1, 0.1, 0, 4.2, 0.6, { 60, 45, 35 }, "Wood")
		part("Shelf", 2.1, 0.1, 1.2, 0, 4.1, 0.1, shade(c, 0.7), "Wood")
		local colors = {
			{ 200, 60, 50 },
			{ 60, 120, 200 },
			{ 240, 190, 60 },
			{ 60, 150, 90 },
			{ 150, 80, 160 },
		}
		for row = 0, 1 do
			for k = 1, 5 do
				local hgt = 0.65 + ((k + row) % 3) * 0.1
				part(
					`Book{row}_{k}`,
					0.28,
					hgt,
					0.9,
					-0.8 + (k - 1) * 0.38,
					3.2 + row * 1 + hgt / 2 - 0.05,
					0.25,
					colors[(k + row * 2) % 5 + 1],
					"SmoothPlastic"
				)
			end
		end
		part(
			"Door",
			2.2,
			2.2,
			0.08,
			0,
			4.2,
			0.82,
			{ 190, 225, 240 },
			"Glass",
			{ Transparency = 0.5 }
		)
		part("DoorFrame", 2.3, 0.15, 0.1, 0, 5.3, 0.85, shade(c, 0.6), "Wood")
		part("DoorFrame", 2.3, 0.15, 0.1, 0, 3.1, 0.85, shade(c, 0.6), "Wood")
		part(
			"Knob",
			0.15,
			0.15,
			0.15,
			0.9,
			4.2,
			0.92,
			{ 220, 180, 70 },
			"Metal",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		for _, sx in { -1, 1 } do
			part("Roof", 1.6, 0.15, 2.2, 0, 0, 0, { 180, 60, 50 }, "WoodPlanks").CFrame = base
				* rbx.CFrame.new(sx * 0.65, 5.75, 0)
				* rbx.CFrame.Angles(0, 0, -sx * 0.6)
		end
	elseif shape == "neonWings" then
		-- Asas de neon para fotos: painel escuro de parede com duas asas
		-- desenhadas em penas de neon e um X no chão marcando o lugar.
		part(
			"Panel",
			W - 0.4,
			h - 0.4,
			0.3,
			0,
			(h - 0.4) / 2 + 0.2,
			-D / 2 + 0.6,
			{ 30, 32, 40 },
			"SmoothPlastic"
		)
		part("Foot", W, 0.4, 1.2, 0, 0.2, -D / 2 + 0.6, { 60, 60, 66 }, "Concrete")
		local cy = h * 0.58
		local pz = -D / 2 + 0.6 + 0.2
		for _, sx in { -1, 1 } do
			-- Seis penas por asa, abrindo do alto até abaixo da horizontal.
			for k = 1, 6 do
				local len = 3.4 - math.abs(k - 2.5) * 0.35
				local a = 0.2 + (k - 1) * 0.4
				local feather = part(
					`Feather{k}`,
					len,
					0.32,
					0.1,
					0,
					0,
					0,
					if k % 2 == 0 then { 255, 120, 200 } else { 120, 220, 255 },
					"Neon"
				)
				feather.CFrame = base
					* rbx.CFrame.new(sx * 0.7, cy, pz)
					* rbx.CFrame.Angles(
						0,
						0,
						sx * (math.pi / 2 - a) - (if sx > 0 then 0 else math.pi)
					)
					* rbx.CFrame.new(len / 2, 0, 0)
				feather:SetAttribute("NightGlow", true)
			end
		end
		local light = rbx.Instance.new("SurfaceLight")
		light.Face = rbx.Enum.NormalId.Back
		light.Angle = 80
		light.Range = 10
		light.Brightness = 1.5
		light.Color = rbx.Color3.fromRGB(200, 170, 255)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = part("LightBar", W - 1, 0.2, 0.2, 0, h - 0.4, pz, { 60, 60, 66 }, "Metal")
		for _, a in { math.pi / 4, -math.pi / 4 } do
			part("Mark", 1.4, 0.04, 0.25, 0, 0, 0, { 250, 200, 50 }, "SmoothPlastic").CFrame = base
				* rbx.CFrame.new(0, 0.42, -D / 2 + 2.2)
				* rbx.CFrame.Angles(0, a, 0)
		end
	elseif shape == "iceRink" then
		-- Pista de patinação: placa de gelo com borda baixa (muretas), placa
		-- de entrada, banco para trocar os patins e postes de luz.
		part("Ice", W - 1.2, 0.2, D - 1.2, 0, 0.1, 0, { 220, 240, 255 }, "Ice")
		local iw, id = W - 1.2, D - 1.2
		for _, sx in { -1, 1 } do
			part(
				"Board",
				0.3,
				1.1,
				id + 0.3,
				sx * (iw / 2 + 0.15),
				0.55,
				0,
				{ 245, 245, 240 },
				"SmoothPlastic"
			)
			part("Cap", 0.4, 0.15, id + 0.4, sx * (iw / 2 + 0.15), 1.15, 0, c, "SmoothPlastic")
		end
		part(
			"Board",
			iw + 0.6,
			1.1,
			0.3,
			0,
			0.55,
			-(id / 2 + 0.15),
			{ 245, 245, 240 },
			"SmoothPlastic"
		)
		part("Cap", iw + 0.6, 0.15, 0.4, 0, 1.15, -(id / 2 + 0.15), c, "SmoothPlastic")
		for _, sx in { -1, 1 } do
			part(
				"Board",
				iw / 2 - 1,
				1.1,
				0.3,
				sx * (iw / 4 + 0.5 + 0.15),
				0.55,
				id / 2 + 0.15,
				{ 245, 245, 240 },
				"SmoothPlastic"
			)
			part(
				"Cap",
				iw / 2 - 1,
				0.15,
				0.4,
				sx * (iw / 4 + 0.5 + 0.15),
				1.15,
				id / 2 + 0.15,
				c,
				"SmoothPlastic"
			)
		end
		part("Line", iw, 0.02, 0.25, 0, 0.21, 0, { 220, 60, 60 }, "SmoothPlastic")
		part(
			"Circle",
			0.02,
			3,
			3,
			0,
			0,
			0,
			{ 60, 110, 220 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(0, 0.21, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Bench", 3, 0.3, 0.9, -W / 2 + 2.2, 1.2, D / 2 - 0.4, { 150, 110, 70 }, "WoodPlanks")
		for _, sx in { -1, 1 } do
			part(
				"BenchLeg",
				0.2,
				1.1,
				0.7,
				-W / 2 + 2.2 + sx * 1.2,
				0.55,
				D / 2 - 0.4,
				{ 40, 40, 44 },
				"Metal"
			)
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local x, z = sx * (W / 2 - 0.3), sz * (D / 2 - 0.3)
				part("LampPost", 0.25, h - 0.5, 0.25, x, (h - 0.5) / 2, z, { 40, 40, 44 }, "Metal")
				local bulb = part(
					"Lamp",
					0.6,
					0.6,
					0.6,
					x,
					h - 0.3,
					z,
					{ 255, 240, 200 },
					"Neon",
					{ Shape = rbx.Enum.PartType.Ball }
				)
				bulb:SetAttribute("NightGlow", true)
				if sx > 0 and sz > 0 then
					local light = rbx.Instance.new("PointLight")
					light.Range = 18
					light.Brightness = 1.5
					light.Color = rbx.Color3.fromRGB(230, 240, 255)
					light.Enabled = false
					light:SetAttribute("Night", true)
					light.Parent = bulb
				end
			end
		end
	elseif shape == "utilityPole" then
		-- Poste de fiação: poste de madeira alto, cruzeta com isoladores,
		-- transformador cilíndrico, degraus de ferro e luminária de rua.
		part("Pole", 0.6, h, 0.6, 0, h / 2, 0, c, "Wood")
		part("Crossarm", 4.4, 0.35, 0.35, 0, h - 1, 0, shade(c, 0.85), "Wood")
		for k = 1, 4 do
			local x = -1.8 + (k - 1) * 1.2
			part(`Insulator{k}`, 0.25, 0.45, 0.25, x, h - 0.6, 0, { 170, 200, 190 }, "Glass")
		end
		part(
			"Transformer",
			1.2,
			1.8,
			1.2,
			0,
			0,
			0,
			{ 140, 145, 150 },
			"Metal",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(0, h - 3.6, -0.9)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Bracket", 0.3, 0.3, 0.6, 0, h - 3.6, -0.5, { 90, 90, 96 }, "Metal")
		for k = 1, 6 do
			part(
				`Step{k}`,
				0.08,
				0.08,
				0.8,
				if k % 2 == 0 then 0.35 else -0.35,
				3 + k * 1.1,
				0,
				{ 90, 90, 96 },
				"Metal"
			)
		end
		part("LampArm", 0.15, 0.15, 2.2, 0, h - 5, 1.2, { 90, 90, 96 }, "Metal")
		local lamp = part("Lamp", 0.8, 0.3, 1, 0, h - 5.2, 2.3, { 255, 225, 170 }, "Neon")
		lamp:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("SpotLight")
		light.Face = rbx.Enum.NormalId.Bottom
		light.Angle = 80
		light.Range = 20
		light.Brightness = 2
		light.Color = rbx.Color3.fromRGB(255, 225, 170)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = lamp
		part("Tag", 0.5, 0.7, 0.05, 0, 2.4, 0.32, { 250, 200, 50 }, "SmoothPlastic")
	elseif shape == "foosball" then
		-- Pebolim: gabinete de madeira com campo verde, pés, oito varetas com
		-- bonequinhos dos dois times, manoplas e placar.
		local tw, td, ty = W - 2.6, D - 1.6, 2.8
		part("Cabinet", tw, 0.9, td, 0, ty, 0, c, "Wood")
		part("Field", tw - 0.3, 0.05, td - 0.3, 0, ty + 0.46, 0, { 60, 150, 70 }, "SmoothPlastic")
		part("Midline", tw - 0.3, 0.06, 0.06, 0, ty + 0.47, 0, { 245, 245, 240 }, "SmoothPlastic")
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(
					"Leg",
					0.3,
					ty - 0.45,
					0.3,
					sx * (tw / 2 - 0.3),
					(ty - 0.45) / 2,
					sz * (td / 2 - 0.3),
					shade(c, 0.6),
					"Wood"
				)
			end
		end
		local rods = 8
		for k = 1, rods do
			local x = -tw / 2 + (k - 0.5) * (tw / rods)
			part(`Rod{k}`, 0.08, 0.08, td + 1.6, x, ty + 0.85, 0, { 200, 200, 205 }, "Metal")
			local team = if k % 2 == 0 then { 220, 50, 50 } else { 40, 90, 200 }
			local side = if k % 2 == 0 then 1 else -1
			part(
				`Handle{k}`,
				0.25,
				0.25,
				0.6,
				x,
				ty + 0.85,
				side * (td / 2 + 0.9),
				{ 30, 30, 34 },
				"Rubber"
			)
			part(`Player{k}`, 0.2, 0.7, 0.25, x, ty + 0.6, 0, team, "SmoothPlastic")
		end
		part("ScoreBar", 0.12, 0.12, td - 0.4, -tw / 2 + 0.1, ty + 1.2, 0, { 90, 90, 96 }, "Metal")
		part(
			"Ball",
			0.22,
			0.22,
			0.22,
			0.3,
			ty + 0.6,
			0.4,
			{ 245, 245, 240 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
	elseif shape == "playhouse" then
		-- Casinha de brinquedo: casinha elevada sobre pilares, telhado de duas
		-- águas com oitões em cunha, janela redonda, escada e escorregador.
		local hw, hd = W - 3, D - 2.4
		local floorY = 2.4
		local wallH = 2.8
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(
					"Pillar",
					0.35,
					floorY,
					0.35,
					-1 + sx * (hw / 2 - 0.2),
					floorY / 2,
					sz * (hd / 2 - 0.2),
					{ 245, 245, 240 },
					"Wood"
				)
			end
		end
		part("Floor", hw + 0.4, 0.25, hd + 0.4, -1, floorY, 0, { 150, 110, 70 }, "WoodPlanks")
		part("Walls", hw, wallH, hd, -1, floorY + wallH / 2 + 0.1, 0, c, "WoodPlanks")
		part(
			"Doorway",
			1.3,
			2,
			0.08,
			-1,
			floorY + 1.1,
			hd / 2 + 0.03,
			{ 40, 35, 30 },
			"SmoothPlastic"
		)
		part(
			"Window",
			0.08,
			1,
			1,
			0,
			0,
			0,
			{ 170, 210, 230 },
			"Glass",
			{ Shape = rbx.Enum.PartType.Cylinder, Transparency = 0.2 }
		).CFrame = base
			* rbx.CFrame.new(-1 - hw / 2 - 0.04, floorY + 1.6, 0)
		local roofY = floorY + wallH + 0.1
		for _, sz in { -1, 1 } do
			part("Roof", hw + 0.6, 0.2, hd / 2 + 0.7, 0, 0, 0, { 220, 60, 60 }, "WoodPlanks").CFrame = base
				* rbx.CFrame.new(-1, roofY + 0.75, sz * (hd / 4 + 0.15))
				* rbx.CFrame.Angles(sz * 0.62, 0, 0)
			local wdg = rbx.Instance.new("WedgePart")
			wdg.Name = "Gable"
			wdg.Anchored = true
			wdg.Size = rbx.Vector3.new(hw, 1.4, hd / 2)
			wdg.Color = rbx.Color3.fromRGB(c[1], c[2], c[3])
			wdg.Material = rbx.Enum.Material.WoodPlanks
			wdg.CFrame = base
				* rbx.CFrame.new(-1, roofY + 0.7, sz * hd / 4)
				* rbx.CFrame.Angles(0, if sz > 0 then math.pi else 0, 0)
			wdg.Parent = model
		end
		-- Escada na frente e escorregador saindo pela lateral direita.
		for k = 1, 4 do
			part(
				`Step{k}`,
				1.2,
				0.15,
				0.4,
				-1,
				k * (floorY / 5),
				hd / 2 + 0.4 + (5 - k) * 0.35,
				{ 250, 200, 50 },
				"Wood"
			)
		end
		for _, sx in { -1, 1 } do
			part("Rail", 0.12, 3.2, 0.12, 0, 0, 0, { 245, 245, 240 }, "Wood").CFrame = base
				* rbx.CFrame.new(-1 + sx * 0.65, floorY / 2 + 0.5, hd / 2 + 1)
				* rbx.CFrame.Angles(-0.55, 0, 0)
		end
		local slideLen = math.sqrt(3.4 ^ 2 + floorY ^ 2)
		part("Slide", slideLen, 0.15, 1.2, 0, 0, 0, { 60, 150, 220 }, "SmoothPlastic").CFrame = base
			* rbx.CFrame.new(-1 + hw / 2 + 1.7, floorY / 2 + 0.1, 0)
			* rbx.CFrame.Angles(0, 0, -math.atan2(floorY, 3.4))
		for _, sz in { -1, 1 } do
			part("SlideSide", slideLen, 0.4, 0.1, 0, 0, 0, { 60, 150, 220 }, "SmoothPlastic").CFrame = base
				* rbx.CFrame.new(-1 + hw / 2 + 1.7, floorY / 2 + 0.3, sz * 0.6)
				* rbx.CFrame.Angles(0, 0, -math.atan2(floorY, 3.4))
		end
	elseif shape == "foodTent" then
		-- Tenda de feira gastronômica: quatro mastros, teto em pirâmide de
		-- lona branca, saia colorida, mesa com toalha e placa.
		local tw = math.min(W, D) - 0.8
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part(
					"Mast",
					0.2,
					h - 2.6,
					0.2,
					sx * (tw / 2 - 0.1),
					(h - 2.6) / 2,
					sz * (tw / 2 - 0.1),
					{ 200, 200, 205 },
					"Metal"
				)
			end
		end
		local eave = h - 2.6
		for k = 0, 3 do
			local a = k * math.pi / 2
			-- QA 0ba: as 4 placas inteiras se cruzavam e sombreavam umas às
			-- outras (teto quase preto). Cada face agora é um triângulo de
			-- duas cunhas finas, que fecham a pirâmide sem sobrepor.
			local span = tw + 0.3
			local rise = 2.4
			local u = rbx.Vector3.new(0, rise, -span / 2)
			local slant = u.Magnitude
			u = u.Unit
			for _, s in { -1, 1 } do
				local zDir = rbx.Vector3.new(-s, 0, 0)
				local xDir = u:Cross(zDir)
				local pos = rbx.Vector3.new(s * span / 4, eave, span / 2) + u * (slant / 2)
				local roof = rbx.Instance.new("WedgePart")
				roof.Name = `Canopy{k}`
				roof.Anchored = true
				roof.Size = rbx.Vector3.new(0.15, slant, span / 2)
				roof.Color = rbx.Color3.fromRGB(250, 250, 247)
				roof.Material = rbx.Enum.Material.SmoothPlastic
				roof.CFrame = base
					* rbx.CFrame.Angles(0, a, 0)
					* rbx.CFrame.fromMatrix(pos, xDir, u, zDir)
				roof.Parent = model
			end
			part(`Valance{k}`, tw + 0.2, 0.6, 0.06, 0, 0, 0, c, "Fabric").CFrame = base
				* rbx.CFrame.new(0, eave, 0)
				* rbx.CFrame.Angles(0, a, 0)
				* rbx.CFrame.new(0, -0.25, tw / 2 + 0.1)
		end
		part("Peak", 0.4, 0.6, 0.4, 0, eave + 2.5, 0, { 200, 200, 205 }, "Metal")
		part("Table", tw - 1.4, 0.15, 1.6, 0, 2.6, tw / 2 - 1.3, { 235, 232, 225 }, "WoodPlanks")
		part("Cloth", tw - 1.3, 1.6, 0.06, 0, 1.85, tw / 2 - 0.47, c, "Fabric")
		for _, sx in { -1, 1 } do
			part(
				"TableLeg",
				0.15,
				2.5,
				1.4,
				sx * (tw / 2 - 1),
				1.25,
				tw / 2 - 1.3,
				{ 90, 90, 96 },
				"Metal"
			)
		end
		for k = 1, 3 do
			part(
				`Tray{k}`,
				1,
				0.15,
				0.8,
				-tw / 4 + (k - 1) * (tw / 4),
				2.75,
				tw / 2 - 1.3,
				({ { 230, 150, 60 }, { 200, 80, 60 }, { 120, 170, 70 } })[k],
				"SmoothPlastic"
			)
		end
		local sign =
			part("Sign", 2.6, 0.8, 0.08, 0, eave - 0.2, tw / 2 + 0.2, { 255, 230, 160 }, "Neon")
		sign:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 1.2
		light.Color = rbx.Color3.fromRGB(255, 225, 160)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = sign
	elseif shape == "heartSculpture" then
		-- Coração para fotos (QA 0ba: pequeno, de longe virava um bloco). Agora
		-- é maior, alto num poste, com contorno branco atrás que desenha a
		-- silhueta, cadeados e luzes que acendem à noite.
		part("Base", W - 0.6, 0.6, D - 1.2, 0, 0.3, 0, { 150, 150, 150 }, "Concrete")
		local k = 1.6
		local cy = h - 3.4
		local tipY = cy - 0.5 * k - 1.7 * k
		local layers = { { 1.14, -0.3, { 250, 245, 245 }, 0.35 }, { 1, 0, c, 0.55 } }
		for li, ly in layers do
			local sc, dz, col, th = ly[1], ly[2], ly[3], ly[4]
			part(
				if li == 1 then "RimDiamond" else "Diamond",
				2.4 * k * sc,
				2.4 * k * sc,
				th,
				0,
				0,
				0,
				col,
				"SmoothPlastic"
			).CFrame = base
				* rbx.CFrame.new(0, cy - 0.5 * k, dz)
				* rbx.CFrame.Angles(0, 0, math.pi / 4)
			for _, sx in { -1, 1 } do
				part(
					if li == 1 then "RimLobe" else "Lobe",
					th,
					2.4 * k * sc,
					2.4 * k * sc,
					0,
					0,
					0,
					col,
					"SmoothPlastic",
					{ Shape = rbx.Enum.PartType.Cylinder }
				).CFrame = base
					* rbx.CFrame.new(sx * 0.85 * k, cy + 0.55 * k, dz)
					* rbx.CFrame.Angles(0, math.pi / 2, 0)
			end
		end
		part(
			"Stem",
			0.5,
			tipY - 0.6 + 0.4,
			0.5,
			0,
			0.6 + (tipY - 0.6 + 0.4) / 2,
			-0.3,
			{ 90, 90, 96 },
			"Metal"
		)
		local lockColors =
			{ { 220, 180, 70 }, { 200, 200, 205 }, { 220, 60, 60 }, { 60, 140, 220 } }
		for n = 1, 6 do
			part(
				`Lock{n}`,
				0.45,
				0.5,
				0.15,
				(-1.25 + (n - 1) * 0.5) * k * 0.8,
				cy + 0.2 * k - 0.3 + (n % 2) * 0.45,
				0.35,
				lockColors[(n - 1) % 4 + 1],
				"Metal"
			)
		end
		for n = 1, 10 do
			local a = (n - 1) * math.pi / 5
			local bulb = part(
				`Bulb{n}`,
				0.6,
				0.6,
				0.6,
				math.cos(a) * 1.6 * k,
				cy + 0.2 * k + math.sin(a) * 1.2 * k,
				0.35,
				{ 255, 200, 220 },
				"Neon",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
			bulb:SetAttribute("NightGlow", true)
		end
		local light = rbx.Instance.new("PointLight")
		light.Range = 14
		light.Brightness = 1.6
		light.Color = rbx.Color3.fromRGB(255, 170, 200)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = part(
			"LightCore",
			0.2,
			0.2,
			0.2,
			0,
			cy,
			0.8,
			{ 255, 200, 220 },
			"Neon",
			{ Transparency = 1 }
		)
	elseif shape == "giantCone" then
		-- Casquinha gigante (placa de sorveteria): poste, casquinha em cone de
		-- anéis com textura, três bolas de sorvete, calda e cereja.
		part("Base", W - 0.6, 0.5, D - 0.6, 0, 0.25, 0, { 150, 150, 150 }, "Concrete")
		part("Pole", 0.4, 3.6, 0.4, 0, 2.3, 0, { 200, 200, 205 }, "Metal")
		local coneTop = h - 4.2
		local rings = 6
		for k = 1, rings do
			local t = k / rings
			local r = 0.25 + t * 1.25
			local y = 4 + (coneTop - 4) * (k - 0.5) / rings
			part(
				`Cone{k}`,
				(coneTop - 4) / rings + 0.05,
				2 * r,
				2 * r,
				0,
				0,
				0,
				if k % 2 == 0 then { 215, 160, 90 } else { 200, 145, 80 },
				"Wood",
				{
					Shape = rbx.Enum.PartType.Cylinder,
				}
			).CFrame = base
				* rbx.CFrame.new(0, y, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		local scoops = {
			{ 0, coneTop + 0.9, 0, 3, { 250, 200, 210 } },
			{ -0.5, coneTop + 2.2, 0.2, 2.5, { 240, 230, 200 } },
			{ 0.4, coneTop + 3.2, -0.1, 2.2, { 130, 80, 50 } },
		}
		for k, sc in scoops do
			part(
				`Scoop{k}`,
				sc[4],
				sc[4],
				sc[4],
				sc[1],
				sc[2],
				sc[3],
				sc[5],
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
		part(
			"Drip",
			2,
			0.4,
			2,
			0,
			coneTop + 0.3,
			0,
			{ 250, 200, 210 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(0, coneTop + 0.25, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part(
			"Cherry",
			0.6,
			0.6,
			0.6,
			0.4,
			coneTop + 4.4,
			-0.1,
			{ 210, 30, 40 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part("CherryStem", 0.06, 0.5, 0.06, 0.45, coneTop + 4.9, -0.1, { 60, 110, 50 }, "Grass")
		-- Granulado (QA 0ba: não acendia, porque não existia): bolinhas
		-- coloridas na bola de baixo, grandes o bastante para brilhar à
		-- noite, mais uma luz que ilumina o sorvete.
		local sprinkleColors =
			{ { 255, 80, 120 }, { 80, 200, 255 }, { 255, 220, 60 }, { 140, 255, 120 } }
		for k = 1, 8 do
			local a = (k - 1) * math.pi / 4 + 0.3
			local yy = coneTop + 0.9 + (if k % 2 == 0 then 0.55 else 0.1)
			local rr = if k % 2 == 0 then 1.3 else 1.48
			local sp = part(
				`Sprinkle{k}`,
				0.6,
				0.25,
				0.25,
				math.cos(a) * rr,
				yy,
				math.sin(a) * rr,
				sprinkleColors[(k - 1) % 4 + 1],
				"SmoothPlastic"
			)
			sp.CFrame = sp.CFrame * rbx.CFrame.Angles(0, a + 0.8, 0.4)
			sp:SetAttribute("NightGlow", true)
		end
		local glow = rbx.Instance.new("PointLight")
		glow.Range = 14
		glow.Brightness = 2
		glow.Color = rbx.Color3.fromRGB(255, 210, 230)
		glow.Enabled = false
		glow:SetAttribute("Night", true)
		glow.Parent = part(
			"GlowCore",
			0.2,
			0.2,
			0.2,
			0,
			coneTop + 1.2,
			1.8,
			{ 255, 210, 230 },
			"SmoothPlastic",
			{
				Transparency = 1,
			}
		)
		for k = 1, 5 do
			local a = k * 2 * math.pi / 5
			local sp = part(
				`Sprinkle{k}`,
				0.08,
				0.3,
				0.08,
				math.cos(a) * 0.9,
				coneTop + 2.6 + (k % 2) * 0.4,
				-math.sin(a) * 0.9 + 0.2,
				({ { 240, 80, 120 }, { 80, 180, 240 }, { 250, 210, 60 } })[k % 3 + 1],
				"Neon"
			)
			sp:SetAttribute("NightGlow", true)
		end
	elseif shape == "cornCart" then
		-- Carrinho de milho verde: carrinho de inox com panela fumegante,
		-- espigas expostas, guarda-sol amarelo e rodas de bicicleta.
		part("Body", W - 1.8, 2, D - 1.6, -0.3, 1.9, 0, c, "Metal")
		part("Top", W - 1.6, 0.15, D - 1.4, -0.3, 2.95, 0, { 220, 220, 225 }, "Metal")
		part(
			"Pot",
			1.4,
			1,
			1.4,
			-1.6,
			3.5,
			0,
			{ 200, 200, 205 },
			"Metal",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(-1.6, 3.5, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part(
			"Lid",
			0.1,
			1.5,
			1.5,
			0,
			0,
			0,
			{ 220, 220, 225 },
			"Metal",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(-1.6, 4.05, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part(
			"Steam",
			0.6,
			1.2,
			0.6,
			-1.6,
			4.9,
			0,
			{ 240, 240, 245 },
			"Glass",
			{ Transparency = 0.6, CanCollide = false, Shape = rbx.Enum.PartType.Ball }
		)
		for k = 1, 4 do
			local x = 0 + (k - 1) * 0.45
			part(`Cob{k}`, 0.35, 0.35, 1.1, x, 3.2, 0.2, { 250, 210, 70 }, "SmoothPlastic")
			part(`Husk{k}`, 0.3, 0.1, 0.5, x, 3.25, -0.55, { 140, 180, 80 }, "Grass")
		end
		for _, sz in { -1, 1 } do
			part(
				"Wheel",
				0.2,
				1.8,
				1.8,
				0,
				0,
				0,
				{ 25, 25, 28 },
				"Rubber",
				{ Shape = rbx.Enum.PartType.Cylinder }
			).CFrame = base
				* rbx.CFrame.new(W / 2 - 2, 0.9, sz * ((D - 1.6) / 2 + 0.15))
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		part("Leg", 0.2, 0.9, 0.2, -W / 2 + 1.1, 0.45, 0, { 90, 90, 96 }, "Metal")
		part("Handle", 0.15, 0.15, D - 1.4, W / 2 - 0.6, 2.8, 0, { 40, 40, 44 }, "Metal")
		part(
			"Sign",
			W - 2,
			0.6,
			0.06,
			-0.3,
			2,
			(D - 1.6) / 2 + 0.03,
			{ 250, 200, 50 },
			"SmoothPlastic"
		)
		part(
			"UmbrellaPole",
			0.15,
			h - 3,
			0.15,
			-0.3,
			3 + (h - 3) / 2,
			-0.8,
			{ 245, 245, 240 },
			"Metal"
		)
		for k = 1, 8 do
			local a = (k - 0.5) * math.pi / 4
			local col = if k % 2 == 0 then { 250, 210, 60 } else { 60, 150, 80 }
			part(`Umbrella{k}`, 1.8, 0.1, 1.5, 0, 0, 0, col, "Fabric").CFrame = base
				* rbx.CFrame.new(-0.3, h - 0.2, -0.8)
				* rbx.CFrame.Angles(0, a, 0)
				* rbx.CFrame.new(0.9, -0.3, 0)
				* rbx.CFrame.Angles(0, 0, -0.35)
		end
	elseif shape == "gardenBridge" then
		-- Ponte de jardim em arco: tabuleiro curvo em segmentos, guarda-corpo
		-- de madeira com balaústres e um riacho de pedrinhas embaixo.
		part(
			"Stream",
			W - 0.4,
			0.08,
			D - 1.6,
			0,
			0.04,
			0,
			{ 90, 160, 210 },
			"Glass",
			{ Transparency = 0.2 }
		)
		for k = 1, 6 do
			part(
				`Pebble{k}`,
				0.5,
				0.25,
				0.5,
				-W / 2 + 0.8 + k * 1.4,
				0.1,
				(k % 2 - 0.5) * (D - 2.2),
				{ 160, 155, 145 },
				"Slate",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
		local segs = 6
		local span = W - 0.6
		local rise = 1.6
		local function arc(u: number): number
			return 0.3 + rise * math.sin(u * math.pi)
		end
		for k = 1, segs do
			local u0, u1 = (k - 1) / segs, k / segs
			local x0, x1 = -span / 2 + u0 * span, -span / 2 + u1 * span
			local y0, y1 = arc(u0), arc(u1)
			local len = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
			local cf = base
				* rbx.CFrame.new((x0 + x1) / 2, (y0 + y1) / 2, 0)
				* rbx.CFrame.Angles(0, 0, math.atan2(y1 - y0, x1 - x0))
			part(`Deck{k}`, len + 0.05, 0.25, D - 1.4, 0, 0, 0, c, "WoodPlanks").CFrame = cf
			for _, sz in { -1, 1 } do
				part(`Rail{k}`, len + 0.05, 0.15, 0.15, 0, 0, 0, shade(c, 0.7), "Wood").CFrame = cf
					* rbx.CFrame.new(0, 1.6, sz * ((D - 1.4) / 2 - 0.1))
				part(`Baluster{k}`, 0.15, 1.6, 0.15, 0, 0, 0, shade(c, 0.7), "Wood").CFrame = cf
					* rbx.CFrame.new(-len / 2, 0.8, sz * ((D - 1.4) / 2 - 0.1))
			end
		end
	elseif shape == "parklet" then
		-- Parklet: deck de madeira numa vaga, floreiras nas pontas, banco
		-- comprido com encosto, mesinhas e barreira de proteção para a rua.
		part("Deck", W - 0.2, 0.4, D - 0.4, 0, 0.2, 0, c, "WoodPlanks")
		for _, sx in { -1, 1 } do
			part("Planter", 1.4, 1.6, D - 0.8, sx * (W / 2 - 0.9), 1.2, 0, { 60, 62, 70 }, "Metal")
			for k = -1, 1 do
				part(
					"Shrub",
					1.4,
					1.4,
					1.4,
					sx * (W / 2 - 0.9),
					2.2 + (k % 2) * 0.2,
					k * ((D - 1.8) / 3),
					{ 70, 140, 70 },
					"Grass",
					{
						Shape = rbx.Enum.PartType.Ball,
					}
				)
			end
		end
		part("Bench", W - 3.6, 0.3, 1.2, 0, 1.8, -D / 2 + 0.9, shade(c, 0.8), "WoodPlanks")
		part("BenchBack", W - 3.6, 1.4, 0.2, 0, 2.6, -D / 2 + 0.35, shade(c, 0.8), "WoodPlanks")
		for k = -1, 1 do
			part(
				"BenchLeg",
				0.2,
				1.4,
				1,
				k * ((W - 4.4) / 2),
				1.1,
				-D / 2 + 0.9,
				{ 40, 40, 44 },
				"Metal"
			)
		end
		for _, sx in { -1, 1 } do
			local x = sx * 2
			part("TableTop", 1.6, 0.12, 1.6, x, 2.6, 0.8, { 235, 232, 225 }, "Marble")
			part("TableLeg", 0.2, 2.1, 0.2, x, 1.45, 0.8, { 40, 40, 44 }, "Metal")
			part("Stool", 0.9, 0.15, 0.9, x, 1.7, 2.2, { 200, 80, 60 }, "SmoothPlastic")
			part("StoolLeg", 0.15, 1.3, 0.15, x, 1.05, 2.2, { 40, 40, 44 }, "Metal")
		end
		part("Barrier", W - 3, 1.2, 0.2, 0, 1, D / 2 - 0.3, { 250, 200, 50 }, "Metal")
		part(
			"Reflector",
			W - 3,
			0.25,
			0.22,
			0,
			1.3,
			D / 2 - 0.3,
			{ 245, 245, 240 },
			"SmoothPlastic"
		)
	elseif shape == "dogAgility" then
		-- Circuito canino: rampa em A, argola, slalom de postes e um túnel,
		-- sobre grama, com placa de regras.
		part("Turf", W - 0.2, 0.1, D - 0.2, 0, 0.05, 0, { 90, 160, 80 }, "Grass")
		for _, sx in { -1, 1 } do
			part("ARamp", 3.2, 0.2, 1.6, 0, 0, 0, c, "WoodPlanks").CFrame = base
				* rbx.CFrame.new(-W / 2 + 2.4 + sx * 1.1, 1.1, -D / 2 + 1.4)
				* rbx.CFrame.Angles(0, 0, -sx * 0.75)
		end
		part("HoopPost", 0.15, 3, 0.15, 0.6, 1.5, -D / 2 + 1.4, { 245, 245, 240 }, "Metal")
		part("HoopPost", 0.15, 3, 0.15, 2.6, 1.5, -D / 2 + 1.4, { 245, 245, 240 }, "Metal")
		part(
			"Hoop",
			0.15,
			1.6,
			1.6,
			0,
			0,
			0,
			{ 240, 120, 40 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(1.6, 1.8, -D / 2 + 1.4)
		part("HoopBar", 2, 0.12, 0.12, 1.6, 2.65, -D / 2 + 1.4, { 245, 245, 240 }, "Metal")
		for k = 1, 6 do
			part(
				`Weave{k}`,
				0.12,
				1.6,
				0.12,
				-W / 2 + 1.2 + (k - 1) * 1.1,
				0.8,
				D / 2 - 1.2,
				if k % 2 == 0 then { 245, 245, 240 } else { 220, 60, 60 },
				"SmoothPlastic"
			)
		end
		part(
			"Tunnel",
			3,
			1.6,
			1.6,
			0,
			0,
			0,
			{ 60, 130, 220 },
			"Fabric",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(W / 2 - 2, 0.85, D / 2 - 1.3)
		part(
			"TunnelEnd",
			0.1,
			1.3,
			1.3,
			0,
			0,
			0,
			{ 30, 30, 34 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Cylinder }
		).CFrame = base
			* rbx.CFrame.new(W / 2 - 0.47, 0.85, D / 2 - 1.3)
		part("SignPost", 0.15, 2.4, 0.15, W / 2 - 0.5, 1.2, -D / 2 + 0.5, { 90, 90, 96 }, "Metal")
		part(
			"Sign",
			1.2,
			0.8,
			0.06,
			W / 2 - 0.5,
			2.5,
			-D / 2 + 0.56,
			{ 245, 245, 240 },
			"SmoothPlastic"
		)
		part(
			"Bowl",
			0.6,
			0.2,
			0.6,
			W / 2 - 1.2,
			0.2,
			-D / 2 + 0.9,
			{ 60, 140, 220 },
			"SmoothPlastic"
		)
	elseif shape == "miniLighthouse" then
		-- Farol decorativo: torre listrada em anéis, galeria, sala da lanterna
		-- de vidro com lâmpada que acende à noite e telhado escalonado.
		part("Base", W - 0.4, 0.6, D - 0.4, 0, 0.3, 0, { 120, 120, 125 }, "Slate")
		local function vcyl(
			name: string,
			hh: number,
			dia: number,
			y: number,
			col: { number },
			mat: string,
			extra: any?
		)
			part(name, hh, dia, dia, 0, 0, 0, col, mat, extra).CFrame = base
				* rbx.CFrame.new(0, y, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		for k = 1, 4 do
			local r = 1.5 - k * 0.15
			vcyl(
				`Tower{k}`,
				1.8,
				2 * r,
				0.6 + (k - 0.5) * 1.8,
				if k % 2 == 1 then c else { 245, 245, 240 },
				"SmoothPlastic"
			)
		end
		vcyl("Gallery", 0.25, 2.8, 7.92, { 40, 40, 45 }, "Metal")
		for k = 0, 5 do
			local a = k * math.pi / 3
			part(
				`RailPost{k}`,
				0.1,
				0.6,
				0.1,
				math.cos(a) * 1.3,
				8.35,
				math.sin(a) * 1.3,
				{ 40, 40, 45 },
				"Metal"
			)
		end
		vcyl("Lantern", 1.5, 1.6, 8.8, { 200, 230, 255 }, "Glass", { Transparency = 0.45 })
		local lamp = part("Lamp", 0.9, 0.9, 0.9, 0, 8.8, 0, { 255, 240, 170 }, "Neon", {
			Shape = rbx.Enum.PartType.Ball,
		})
		lamp:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 18
		light.Brightness = 2
		light.Color = rbx.Color3.fromRGB(255, 235, 170)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = lamp
		vcyl("Roof1", 0.35, 1.9, 9.7, c, "SmoothPlastic")
		vcyl("Roof2", 0.35, 1.3, 10.05, c, "SmoothPlastic")
		vcyl("Roof3", 0.35, 0.7, 10.4, c, "SmoothPlastic")
		part(
			"Tip",
			0.35,
			0.35,
			0.35,
			0,
			10.75,
			0,
			{ 40, 40, 45 },
			"Metal",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part("Door", 0.8, 1.3, 0.12, 0, 1.25, 1.33, { 70, 50, 40 }, "WoodPlanks")
		part("Window", 0.4, 0.6, 0.1, 0, 4.6, 1.03, { 30, 40, 60 }, "Glass")
		part("Window2", 0.4, 0.6, 0.1, 0, 6.4, 0.88, { 30, 40, 60 }, "Glass")
	elseif shape == "balloonDisplay" then
		-- Balão de ar quente de exposição: cesto de vime, cordas, balão com
		-- faixas e queimador que acende à noite.
		part("Pad", W - 1, 0.3, D - 1, 0, 0.15, 0, { 170, 170, 165 }, "Concrete")
		part("Basket", 2.4, 1.8, 2.4, 0, 1.2, 0, { 165, 120, 75 }, "WoodPlanks")
		part("BasketRim", 2.6, 0.25, 2.6, 0, 2.2, 0, { 110, 75, 45 }, "WoodPlanks")
		local by, br = 9.6, 3
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local a = rbx.Vector3.new(sx * 1.15, 2.3, sz * 1.15)
				local b = rbx.Vector3.new(sx * 1.55, by - 2, sz * 1.55)
				local p =
					part("Rope", 0.12, 0.12, (b - a).Magnitude, 0, 0, 0, { 90, 70, 50 }, "Fabric")
				p.CFrame = base * rbx.CFrame.lookAt((a + b) / 2, b)
			end
		end
		part("Balloon", 2 * br, 2 * br, 2 * br, 0, by, 0, c, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
		local function band(name: string, dy: number, col: { number })
			local dia = 2 * math.sqrt(br * br - dy * dy) + 0.12
			part(name, 0.6, dia, dia, 0, 0, 0, col, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(0, by + dy, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		band("BandMid", 0, { 250, 205, 60 })
		band("BandTop", 1.8, { 250, 250, 245 })
		band("BandLow", -1.7, { 250, 250, 245 })
		part("Mouth", 0.6, 1.6, 1.6, 0, 0, 0, { 60, 50, 45 }, "Fabric", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, by - br + 0.1, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		local burner = part("Burner", 0.7, 0.7, 0.7, 0, 2.9, 0, { 255, 150, 50 }, "Neon")
		burner:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 14
		light.Brightness = 2
		light.Color = rbx.Color3.fromRGB(255, 160, 70)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = burner
	elseif shape == "ferrisWheel" then
		-- Roda-gigante decorativa: cavaletes em A, aro de 12 segmentos, raios,
		-- 6 cabines coloridas na frente e lâmpadas que acendem à noite.
		part("Base", W - 0.6, 0.5, D - 0.6, 0, 0.25, 0, { 160, 160, 160 }, "Concrete")
		local hy, R = 7, 4.8
		for _, sz in { -1, 1 } do
			for _, sx in { -1, 1 } do
				local a = rbx.Vector3.new(sx * 3.6, 0.5, sz * 1.3)
				local b = rbx.Vector3.new(0, hy, sz * 0.9)
				local p =
					part("Leg", 0.35, 0.35, (b - a).Magnitude, 0, 0, 0, { 235, 235, 240 }, "Metal")
				p.CFrame = base * rbx.CFrame.lookAt((a + b) / 2, b)
			end
		end
		part("Axle", 2.4, 0.6, 0.6, 0, 0, 0, { 70, 70, 75 }, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, hy, 0)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		local seg = 2 * R * math.sin(math.pi / 12) + 0.1
		for i = 0, 11 do
			local th = (i + 0.5) * math.pi / 6
			part(`Rim{i}`, seg, 0.3, 0.5, 0, 0, 0, c, "Metal").CFrame = base
				* rbx.CFrame.new(0, hy, 0)
				* rbx.CFrame.Angles(0, 0, th)
				* rbx.CFrame.new(R * math.cos(math.pi / 12), 0, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		for i = 0, 5 do
			part(`Spoke{i}`, 2 * R, 0.18, 0.18, 0, 0, 0, { 235, 235, 240 }, "Metal").CFrame = base
				* rbx.CFrame.new(0, hy, 0)
				* rbx.CFrame.Angles(0, 0, i * math.pi / 6)
		end
		local cabColors = {
			{ 240, 80, 80 },
			{ 250, 200, 60 },
			{ 90, 200, 120 },
			{ 80, 160, 240 },
			{ 200, 110, 230 },
			{ 250, 140, 60 },
		}
		for i = 0, 5 do
			local th = i * math.pi / 3 + math.pi / 6
			local ax, ay = R * math.cos(th), hy + R * math.sin(th)
			part(`Cabin{i}`, 1.2, 1, 0.9, ax, ay - 0.45, 0.75, cabColors[i + 1], "SmoothPlastic")
		end
		for i = 0, 5 do
			local th = i * math.pi / 3
			local bulb = part(
				`Bulb{i}`,
				0.6,
				0.6,
				0.6,
				R * math.cos(th),
				hy + R * math.sin(th),
				0.3,
				{ 255, 230, 150 },
				"Neon",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
			bulb:SetAttribute("NightGlow", true)
		end
		local light = rbx.Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 1.6
		light.Color = rbx.Color3.fromRGB(255, 225, 160)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = part("Hub", 1.2, 1.2, 0.8, 0, hy, 0, c, "Metal")
		for _, pat in { "^Rim", "^Spoke", "^Bulb", "^Hub$" } do
			animate(pat, V3(0, hy, 0), V3(0, 0, 1), "spin", 0.25)
		end
		animate("^Cabin", V3(0, hy, 0), V3(0, 0, 1), "orbit", 0.25)
	elseif shape == "beachCabana" then
		-- Cabana de praia: deck, paredes brancas com listras, telhado de duas
		-- águas com oitões em cunha, cortinas presas e espreguiçadeira dentro.
		part("Deck", W - 0.4, 0.4, D - 0.4, 0, 0.2, 0, { 190, 150, 100 }, "WoodPlanks")
		local white = { 248, 248, 244 }
		local wz = D / 2 - 0.8
		local wx = W / 2 - 0.6
		part("BackWall", W - 1.2, 6, 0.25, 0, 3.4, -wz, white, "WoodPlanks")
		for k = 0, 3 do
			part(`BackStripe{k}`, 0.7, 6, 0.35, -2.4 + k * 1.6, 3.4, -wz, c, "WoodPlanks")
		end
		for _, sx in { -1, 1 } do
			part("Side", 0.25, 6, 2 * wz, sx * wx, 3.4, 0, white, "WoodPlanks")
			for _, z in { -1.2, 1.2 } do
				part("SideStripe", 0.35, 6, 0.8, sx * wx, 3.4, z, c, "WoodPlanks")
			end
		end
		local ridgeY, eaveY = 8.2, 6.3
		local run = D / 2 - 0.2
		local ang = math.atan2(ridgeY - eaveY, run)
		local len = math.sqrt(run * run + (ridgeY - eaveY) ^ 2) + 0.2
		for _, sz in { -1, 1 } do
			part("Roof", W, 0.25, len, 0, 0, 0, white, "SmoothPlastic").CFrame = base
				* rbx.CFrame.new(0, (ridgeY + eaveY) / 2 + 0.1, sz * run / 2)
				* rbx.CFrame.Angles(sz * ang, 0, 0)
		end
		part("RidgeCap", W + 0.1, 0.35, 0.6, 0, ridgeY + 0.2, 0, c, "SmoothPlastic")
		local gh = ridgeY - 6.4 - 0.1
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local wdg = rbx.Instance.new("WedgePart")
				wdg.Name = "Gable"
				wdg.Anchored = true
				wdg.Size = rbx.Vector3.new(0.25, gh, wz)
				wdg.Color = rbx.Color3.fromRGB(c[1], c[2], c[3])
				wdg.Material = rbx.Enum.Material.WoodPlanks
				wdg.CFrame = base
					* rbx.CFrame.new(sx * wx, 6.4 + gh / 2, sz * wz / 2)
					* rbx.CFrame.Angles(0, if sz > 0 then math.pi else 0, 0)
				wdg.Parent = model
			end
		end
		for _, sx in { -1, 1 } do
			part("Curtain", 1, 5.6, 0.3, sx * (wx - 0.7), 3.3, wz - 0.2, c, "Fabric")
			part("Tie", 1.1, 0.25, 0.4, sx * (wx - 0.7), 3, wz - 0.2, { 250, 220, 120 }, "Fabric")
		end
		part("LoungerSeat", 1.4, 0.4, 2.6, -1.2, 0.9, -0.6, { 250, 250, 245 }, "Fabric")
		part("LoungerBack", 1.4, 0.3, 1.4, 0, 0, 0, { 250, 250, 245 }, "Fabric").CFrame = base
			* rbx.CFrame.new(-1.2, 1.5, -2.1)
			* rbx.CFrame.Angles(0.9, 0, 0)
		part("Towel", 1.2, 0.06, 2, -1.2, 1.13, -0.4, c, "Fabric")
		part("BeachBall", 1, 1, 1, 1.6, 0.9, 1.6, { 250, 90, 80 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
	elseif shape == "flowerWall" then
		-- Parede de flores para fotos: painel verde com flores, placa com a
		-- marca no alto (acende à noite) e marca no chão de onde posar.
		part("Planter", W - 0.4, 1.2, 1.4, 0, 0.6, -0.8, { 80, 60, 45 }, "WoodPlanks")
		for _, sx in { -1, 1 } do
			part("Post", 0.4, 8, 0.6, sx * (W / 2 - 0.4), 4, -1, { 110, 80, 55 }, "WoodPlanks")
		end
		part("Panel", W - 1.2, 6.4, 0.4, 0, 4.4, -1, { 60, 120, 60 }, "Grass")
		local flowerColors = {
			{ 250, 150, 190 },
			{ 250, 250, 245 },
			{ 250, 210, 70 },
			{ 180, 120, 230 },
			{ 235, 60, 80 },
		}
		local n = 0
		for row = 0, 3 do
			for col = 0, 5 do
				n += 1
				local x = (col - 2.5) * 1.05 + (if row % 2 == 1 then 0.3 else -0.2)
				part(
					`Flower{n}`,
					1,
					1,
					1,
					x,
					2.1 + row * 1.5,
					-0.7,
					flowerColors[(n - 1) % 5 + 1],
					"SmoothPlastic",
					{
						Shape = rbx.Enum.PartType.Ball,
					}
				)
			end
		end
		local sign = part("Sign", 5.8, 1.4, 0.25, 0, 8.3, -0.95, { 250, 250, 245 }, "SmoothPlastic")
		local UDim2 = rbx.UDim2
		if UDim2 then
			local gui = rbx.Instance.new("SurfaceGui")
			gui.Name = "Brand"
			gui.Face = rbx.Enum.NormalId.Back
			gui.LightInfluence = 0
			-- QA 0bg: a tela padrão (800×600) achatava o texto num terço da
			-- placa; tela com a proporção da placa (5,8 × 1,4).
			if rbx.Vector2 then
				gui.CanvasSize = rbx.Vector2.new(290, 70)
			end
			local label = rbx.Instance.new("TextLabel")
			label.Name = "Label"
			label.BackgroundTransparency = 1
			label.Size = UDim2.fromScale(0.96, 0.9)
			label.Position = UDim2.fromScale(0.02, 0.05)
			label.TextScaled = true
			if rbx.Font then
				label.FontFace = rbx.Font.fromEnum(rbx.Enum.Font.GothamBlack)
			else
				label.Font = rbx.Enum.Font.GothamBlack
			end
			label.Text = "#EMPIRE"
			label.TextColor3 = rbx.Color3.fromRGB(220, 60, 110)
			label.Parent = gui
			gui.Parent = sign
		end
		local glow = rbx.Instance.new("SurfaceLight")
		glow.Face = rbx.Enum.NormalId.Back
		glow.Range = 10
		glow.Brightness = 2
		glow.Enabled = false
		glow:SetAttribute("Night", true)
		glow.Parent = sign
		part("Spot", 0.05, 2, 2, 0, 0, 0, { 250, 250, 245 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 0.03, 0.9)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
	elseif shape == "coinBinoculars" then
		-- Binóculo de mirante (QA 0bb: pequeno de longe; agora maior): base,
		-- coluna, corpo com visor e lentes viradas para a frente, oculares
		-- atrás e degrau para crianças.
		part("BaseDisc", 0.3, 3, 3, 0, 0, 0, { 150, 150, 150 }, "Concrete", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 0.15, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Column", 3.4, 0.7, 0.7, 0, 0, 0, c, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 2, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Yoke", 1.3, 0.4, 0.7, 0, 3.8, 0, { 60, 60, 65 }, "Metal")
		part("Body", 1.9, 1.3, 1.6, 0, 4.65, 0, c, "Metal")
		part("Visor", 2.1, 0.2, 1.9, 0, 5.4, 0.1, { 60, 60, 65 }, "Metal")
		for _, sx in { -1, 1 } do
			part("Lens", 0.5, 0.85, 0.85, 0, 0, 0, { 40, 60, 90 }, "Glass", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(sx * 0.48, 4.65, 1.02)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
			part("Eyepiece", 0.6, 0.55, 0.55, 0, 0, 0, { 30, 30, 32 }, "Rubber", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(sx * 0.48, 4.75, -1.05)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		part("CoinBox", 0.6, 0.8, 0.5, 1.25, 4.4, -0.1, { 200, 170, 60 }, "Metal")
		part("Step", 1.8, 0.4, 0.8, 0, 0.5, -1.45, { 120, 120, 125 }, "DiamondPlate")
	elseif shape == "hedgeMaze" then
		-- Minilabirinto de cerca viva: chão de pedrisco, muros de arbusto,
		-- arco na entrada e bola dourada no centro que acende à noite.
		part("Ground", W - 0.4, 0.2, D - 0.4, 0, 0.1, 0, { 205, 195, 165 }, "Pebble")
		local hx, hz = W / 2 - 0.6, D / 2 - 0.6
		local green = { 60, 130, 60 }
		local walls = {
			{ -hx, hz, -1.1, hz },
			{ 1.1, hz, hx, hz },
			{ -hx, -hz, hx - 2.2, -hz },
			{ -hx, -hz, -hx, hz },
			{ hx, -hz, hx, hz },
			{ -hx + 2.2, 1.2, hx - 2.2, 1.2 },
			{ -hx + 2.2, 1.2, -hx + 2.2, -1.4 },
			{ -1.2, -1.4, hx, -1.4 },
		}
		for i, w in walls do
			local x1, z1, x2, z2 = w[1], w[2], w[3], w[4]
			part(
				`Hedge{i}`,
				math.abs(x2 - x1) + 0.9,
				2.6,
				math.abs(z2 - z1) + 0.9,
				(x1 + x2) / 2,
				1.5,
				(z1 + z2) / 2,
				green,
				"Grass"
			)
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part("Topiary", 1.3, 1.3, 1.3, sx * hx, 3.3, sz * hz, { 70, 145, 70 }, "Grass", {
					Shape = rbx.Enum.PartType.Ball,
				})
			end
			part("ArchPost", 0.35, 3.4, 0.35, sx * 1.25, 1.9, hz, { 250, 250, 245 }, "WoodPlanks")
		end
		part("ArchBeam", 3, 0.3, 0.45, 0, 3.7, hz, { 250, 250, 245 }, "WoodPlanks")
		part("Pedestal", 0.8, 1, 0.8, 1.6, 0.7, -0.1, { 230, 225, 215 }, "Marble")
		local goal = part("Goal", 0.8, 0.8, 0.8, 1.6, 1.6, -0.1, { 255, 205, 70 }, "Neon", {
			Shape = rbx.Enum.PartType.Ball,
		})
		goal:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 1.5
		light.Color = rbx.Color3.fromRGB(255, 210, 120)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = goal
	elseif shape == "scarecrow" then
		-- Espantalho: poste com travessa, camisa xadrez, calça jeans, cabeça de
		-- saco com rosto costurado, chapéu de palha e um corvo no braço.
		part("Mound", 2.4, 0.3, 2.4, 0, 0.15, 0, { 120, 90, 60 }, "Ground")
		part("Post", 0.3, 6.2, 0.3, 0, 3.3, -0.45, { 120, 90, 60 }, "Wood")
		part("CrossBar", 3.6, 0.25, 0.25, 0, 5, -0.45, { 120, 90, 60 }, "Wood")
		part("Shirt", 1.5, 1.8, 0.7, 0, 4.6, 0, c, "Fabric")
		part("Patch", 0.45, 0.45, 0.06, -0.35, 4.3, 0.37, { 240, 200, 80 }, "Fabric")
		for _, sx in { -1, 1 } do
			part("Sleeve", 1.1, 0.55, 0.55, sx * 1.25, 5, -0.2, shade(c, 0.8), "Fabric")
			part("Straw", 0.5, 0.5, 0.5, sx * 1.95, 5, -0.2, { 225, 195, 110 }, "Grass", {
				Shape = rbx.Enum.PartType.Ball,
			})
			part("Leg", 0.55, 1.3, 0.55, sx * 0.35, 2.5, 0, { 70, 90, 140 }, "Fabric")
			part("Foot", 0.45, 0.45, 0.45, sx * 0.35, 1.7, 0, { 225, 195, 110 }, "Grass", {
				Shape = rbx.Enum.PartType.Ball,
			})
			part("Eye", 0.2, 0.2, 0.08, sx * 0.25, 6.35, 0.56, { 25, 25, 25 }, "SmoothPlastic")
		end
		part("Pants", 1.3, 0.8, 0.65, 0, 3.4, 0, { 70, 90, 140 }, "Fabric")
		part("Head", 1.2, 1.2, 1.2, 0, 6.2, 0, { 215, 185, 135 }, "Fabric", {
			Shape = rbx.Enum.PartType.Ball,
		})
		part("Mouth", 0.55, 0.08, 0.08, 0, 5.95, 0.55, { 25, 25, 25 }, "SmoothPlastic")
		part("Brim", 0.12, 2, 2, 0, 0, 0, { 210, 175, 95 }, "Fabric", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 6.75, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Crown", 0.8, 1.05, 1.05, 0, 0, 0, { 210, 175, 95 }, "Fabric", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 7.2, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("HatBand", 0.2, 1.1, 1.1, 0, 0, 0, c, "Fabric", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 6.92, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Crow", 0.55, 0.55, 0.55, 1.5, 5.45, -0.3, { 30, 30, 35 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
		part("Beak", 0.15, 0.15, 0.3, 1.5, 5.45, -0.0, { 240, 160, 40 }, "SmoothPlastic")
	elseif shape == "sailboatDisplay" then
		-- Veleiro de exposição: berço de madeira, casco com faixa e escotilhas,
		-- proa em ponta, mastro, vela triangular (cunha fina) e bandeirola.
		local wood = { 130, 95, 65 }
		part("Plank", W - 0.6, 0.3, D - 1.2, 0, 0.15, 0, wood, "WoodPlanks")
		for _, sx in { -1, 1 } do
			part("Cradle", 0.4, 1, 2.2, sx * 1.6, 0.8, 0, wood, "WoodPlanks")
		end
		part("Hull", 5, 1.2, 1.8, -0.4, 1.9, 0, c, "WoodPlanks")
		part("Bow", 1.27, 1.2, 1.27, 0, 0, 0, c, "WoodPlanks").CFrame = base
			* rbx.CFrame.new(2.1, 1.9, 0)
			* rbx.CFrame.Angles(0, math.pi / 4, 0)
		part("Stripe", 5.05, 0.25, 1.85, -0.4, 1.55, 0, { 220, 50, 50 }, "SmoothPlastic")
		part("Deck", 5, 0.12, 1.6, -0.4, 2.55, 0, { 235, 225, 200 }, "WoodPlanks")
		for k = 0, 2 do
			part(`Porthole{k}`, 0.1, 0.35, 0.35, 0, 0, 0, { 40, 50, 70 }, "Glass", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(-2 + k * 1.2, 2.05, 0.92)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		part("Mast", 6.8, 0.25, 0.25, 0, 0, 0, { 235, 230, 220 }, "Wood", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(-0.6, 2.5 + 3.4, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Boom", 3, 0.18, 0.18, 1, 3, 0, { 235, 230, 220 }, "Wood")
		local sail = rbx.Instance.new("WedgePart")
		sail.Name = "Sail"
		sail.Anchored = true
		sail.Size = rbx.Vector3.new(0.1, 5.8, 3)
		sail.Color = rbx.Color3.fromRGB(250, 250, 245)
		sail.Material = rbx.Enum.Material.Fabric
		sail.CFrame = base
			* rbx.CFrame.new(-0.45 + 1.5, 3.1 + 2.9, 0)
			* rbx.CFrame.Angles(0, -math.pi / 2, 0)
		sail.Parent = model
		part("Pennant", 0.8, 0.4, 0.06, -0.2, 9.1, 0, { 220, 50, 50 }, "Fabric")
	elseif shape == "beachBar" then
		-- Quiosque de praia: deck, balcão de bambu, quatro postes, teto de palha
		-- em degraus, prateleira com garrafas, banquetas e lanterna acesa.
		part("Deck", W - 0.4, 0.4, D - 0.4, 0, 0.2, 0, { 190, 150, 100 }, "WoodPlanks")
		local bamboo = { 200, 175, 110 }
		local straw = { 215, 185, 110 }
		part("Counter", W - 1.6, 3.4, 1, 0, 2.1, 1.8, bamboo, "WoodPlanks")
		part("CounterTop", W - 1.2, 0.25, 1.5, 0, 3.92, 1.9, { 120, 85, 55 }, "WoodPlanks")
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part("Post", 6.2, 0.45, 0.45, 0, 0, 0, bamboo, "Wood", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = base
					* rbx.CFrame.new(sx * (W / 2 - 0.7), 3.5, sz * (D / 2 - 0.7))
					* rbx.CFrame.Angles(0, 0, math.pi / 2)
			end
		end
		part("Thatch1", W + 0.4, 0.5, D + 0.4, 0, 6.85, 0, straw, "Grass")
		part("Thatch2", W - 1.4, 0.5, D - 1.4, 0, 7.35, 0, shade(straw, 0.92), "Grass")
		part("Thatch3", W - 3.6, 0.5, D - 3.6, 0, 7.85, 0, straw, "Grass")
		part("Shelf", W - 2, 0.2, 0.8, 0, 3.4, -(D / 2 - 1.2), { 120, 85, 55 }, "WoodPlanks")
		local bottleColors = {
			{ 60, 140, 70 },
			{ 150, 90, 40 },
			{ 70, 120, 200 },
			{ 200, 60, 60 },
			{ 240, 200, 80 },
		}
		for k = 1, 5 do
			part(`Bottle{k}`, 1, 0.4, 0.4, 0, 0, 0, bottleColors[k], "Glass", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(-2 + (k - 1), 4, -(D / 2 - 1.2))
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		for k = -1, 1 do
			part("StoolLeg", 0.25, 2, 0.25, k * 2, 1.4, 3.1, { 90, 90, 96 }, "Metal")
			part("StoolSeat", 0.3, 1, 1, 0, 0, 0, c, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(k * 2, 2.5, 3.1)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		local lantern = part("Lantern", 0.7, 0.9, 0.7, 0, 5.9, 0.6, { 255, 210, 120 }, "Neon")
		lantern:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 14
		light.Brightness = 1.8
		light.Color = rbx.Color3.fromRGB(255, 200, 120)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = lantern
	elseif shape == "giantDice" then
		-- Dados gigantes: um grande inclinado e um menor ao lado, com pintas
		-- nas faces da frente e de cima.
		local pip = { 30, 30, 35 }
		local function die(
			name: string,
			s: number,
			pos: any,
			yaw: number,
			front: { { number } },
			top: { { number } }
		)
			local cf = base * rbx.CFrame.new(pos) * rbx.CFrame.Angles(0, yaw, 0)
			part(name, s, s, s, 0, 0, 0, c, "SmoothPlastic").CFrame = cf
			for i, q in front do
				part(`{name}Pip{i}`, 0.06, s * 0.18, s * 0.18, 0, 0, 0, pip, "SmoothPlastic", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = cf
					* rbx.CFrame.new(q[1] * s * 0.27, q[2] * s * 0.27, s / 2 + 0.02)
					* rbx.CFrame.Angles(0, math.pi / 2, 0)
			end
			for i, q in top do
				part(`{name}TopPip{i}`, 0.06, s * 0.18, s * 0.18, 0, 0, 0, pip, "SmoothPlastic", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = cf
					* rbx.CFrame.new(q[1] * s * 0.27, s / 2 + 0.02, q[2] * s * 0.27)
					* rbx.CFrame.Angles(0, 0, math.pi / 2)
			end
		end
		die(
			"BigDie",
			2.2,
			rbx.Vector3.new(-0.4, 1.1, -0.4),
			0.2,
			{ { -1, 1 }, { 1, 1 }, { 0, 0 }, { -1, -1 }, { 1, -1 } },
			{ { -1, -1 }, { 1, 1 } }
		)
		die(
			"SmallDie",
			1.5,
			rbx.Vector3.new(1, 0.75, 1),
			-0.5,
			{ { -1, 1 }, { 0, 0 }, { 1, -1 } },
			{ { 0, 0 } }
		)
	elseif shape == "pumpkinPatch" then
		-- Canteiro de abóboras: terra, fardo de palha, abóboras de vários
		-- tamanhos com cabinho e folhas, e uma lanterna de abóbora que acende.
		part("Soil", W - 0.4, 0.3, D - 0.4, 0, 0.15, 0, { 100, 70, 45 }, "Ground")
		part("Bale", 2.4, 1.2, 1.2, -2.2, 0.9, -0.9, { 225, 195, 110 }, "Grass")
		local pumpkins = {
			{ 1.2, 0.4, 1.6, { 240, 130, 30 } },
			{ -1.2, 0.6, 1.2, { 230, 115, 25 } },
			{ -2.6, 0.9, 1, { 245, 150, 50 } },
			{ 0, -0.9, 1.3, { 235, 125, 35 } },
			{ 2.8, -0.8, 0.9, { 245, 160, 60 } },
		}
		for k, pk in pumpkins do
			local d = pk[3]
			part(`Pumpkin{k}`, d, d, d, pk[1], 0.3 + d / 2, pk[2], pk[4], "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Ball,
			})
			part(`Stem{k}`, 0.18, 0.3, 0.18, pk[1], 0.3 + d + 0.1, pk[2], { 90, 110, 50 }, "Wood")
			part(`Leaf{k}`, 0.08, 0.9, 0.9, 0, 0, 0, { 70, 140, 60 }, "Grass", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(pk[1] + d * 0.45, 0.34, pk[2] - d * 0.3)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		local face = { 255, 200, 70 }
		local fz = 1.21
		for _, sx in { -1, 1 } do
			local eye = part("Eye", 0.32, 0.32, 0.08, 1.2 + sx * 0.32, 1.3, fz - 0.06, face, "Neon")
			eye:SetAttribute("NightGlow", true)
		end
		local mouth = part("Mouth", 0.7, 0.18, 0.08, 1.2, 0.85, fz - 0.04, face, "Neon")
		mouth:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 1.5
		light.Color = rbx.Color3.fromRGB(255, 170, 60)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = mouth
	elseif shape == "bambooScreen" then
		-- Biombo de bambu: floreira comprida, varas de alturas variadas,
		-- amarrações e folhagens na frente.
		part("Planter", W - 0.4, 0.8, 1.2, 0, 0.4, -0.6, { 70, 60, 55 }, "Slate")
		local n = 14
		for k = 1, n do
			local x = -(W / 2 - 0.6) + (k - 1) * (W - 1.2) / (n - 1)
			local hh = 5.6 + ((k * 7) % 5) * 0.25
			part(
				`Pole{k}`,
				hh,
				0.38,
				0.38,
				0,
				0,
				0,
				if k % 3 == 0 then { 160, 180, 90 } else c,
				"Wood",
				{
					Shape = rbx.Enum.PartType.Cylinder,
				}
			).CFrame = base
				* rbx.CFrame.new(x, 0.8 + hh / 2, -0.6)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		for _, y in { 2.4, 4.8 } do
			part("Tie", W - 0.8, 0.2, 0.5, 0, y, -0.6, { 110, 80, 55 }, "Fabric")
		end
		for k = -1, 1 do
			part("Fern", 1.3, 1, 1.3, k * 2.4, 0.8, 0.5, { 60, 140, 70 }, "Grass", {
				Shape = rbx.Enum.PartType.Ball,
			})
		end
	elseif shape == "ticTacToe" then
		-- Jogo da velha gigante: moldura, três eixos e nove cubos com X e O.
		part("Base", W - 0.6, 0.3, D - 1.6, 0, 0.15, 0, { 120, 120, 125 }, "Concrete")
		for _, sx in { -1, 1 } do
			part("Post", 0.45, 5.2, 0.45, sx * 2.7, 2.9, 0, { 110, 80, 55 }, "WoodPlanks")
		end
		part("Beam", 5.85, 0.45, 0.45, 0, 5.3, 0, { 110, 80, 55 }, "WoodPlanks")
		local marks = { { "X", "O", "X" }, { "O", "X", "" }, { "O", "", "X" } }
		for row = 1, 3 do
			local y = 4.3 - (row - 1) * 1.55
			part(`Axle{row}`, 5.4, 0.15, 0.15, 0, y, 0, { 90, 90, 96 }, "Metal")
			for col = 1, 3 do
				local cube = part(
					`Cube{row}{col}`,
					1.4,
					1.4,
					1.4,
					(col - 2) * 1.6,
					y,
					0,
					if (row + col) % 2 == 0 then c else { 245, 245, 240 },
					"SmoothPlastic"
				)
				local mark = marks[row][col]
				-- QA 0bc: texto num cubo de 1,4 stud não se lia; X e O agora são
				-- peças coloridas na face da frente.
				local x, y0 = (col - 2) * 1.6, y
				if mark == "X" then
					for _, rot in { math.pi / 4, -math.pi / 4 } do
						part("MarkX", 1.3, 0.28, 0.1, 0, 0, 0, { 220, 50, 60 }, "SmoothPlastic").CFrame = base
							* rbx.CFrame.new(x, y0, 0.74)
							* rbx.CFrame.Angles(0, 0, rot)
					end
				elseif mark == "O" then
					part("MarkO", 0.08, 1.15, 1.15, 0, 0, 0, { 40, 90, 200 }, "SmoothPlastic", {
						Shape = rbx.Enum.PartType.Cylinder,
					}).CFrame = base
						* rbx.CFrame.new(x, y0, 0.73)
						* rbx.CFrame.Angles(0, math.pi / 2, 0)
					part(
						"MarkOHole",
						0.08,
						0.62,
						0.62,
						0,
						0,
						0,
						if (row + col) % 2 == 0 then c else { 245, 245, 240 },
						"SmoothPlastic",
						{
							Shape = rbx.Enum.PartType.Cylinder,
						}
					).CFrame = base
						* rbx.CFrame.new(x, y0, 0.77)
						* rbx.CFrame.Angles(0, math.pi / 2, 0)
				end
				local _ = cube
			end
		end
	elseif shape == "observatoryDome" then
		-- Miniobservatório: torre redonda branca, cúpula prateada com fenda,
		-- luneta saindo pela fenda, porta e luz na entrada.
		part("Plinth", W - 0.4, 0.4, D - 0.4, 0, 0.2, 0, { 160, 160, 160 }, "Concrete")
		part("Tower", 3.4, 6.6, 6.6, 0, 0, 0, { 245, 245, 240 }, "Concrete", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 2.1, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		local cy = 3.8
		part("Dome", 6.4, 6.4, 6.4, 0, cy, 0, { 200, 205, 215 }, "Metal", {
			Shape = rbx.Enum.PartType.Ball,
		})
		for k, phi in { 0.35, 0.8, 1.25 } do
			part(`Slit{k}`, 1, 1.5, 0.25, 0, 0, 0, { 30, 35, 45 }, "SmoothPlastic").CFrame = base
				* rbx.CFrame.new(0, cy, 0)
				* rbx.CFrame.Angles(-phi, 0, 0)
				* rbx.CFrame.new(0, 0, 3.12)
		end
		part("Telescope", 1.8, 0.6, 0.6, 0, 0, 0, { 60, 60, 70 }, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, cy, 0)
			* rbx.CFrame.Angles(-0.8, 0, 0)
			* rbx.CFrame.new(0, 0, 3.4)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		part("Door", 1.3, 2.3, 0.2, 0, 1.55, 3.27, c, "WoodPlanks")
		part("Step", 2, 0.3, 0.6, 0, 0.55, 3.5, { 160, 160, 160 }, "Concrete")
		local lamp = part("DoorLamp", 0.6, 0.6, 0.3, 0, 3.1, 3.33, { 255, 230, 160 }, "Neon")
		lamp:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 1.5
		light.Color = rbx.Color3.fromRGB(255, 225, 160)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = lamp
	elseif shape == "anchorDisplay" then
		-- Âncora de exposição: pedestal de pedra com placa, haste, cepo,
		-- arganéu e braços em arco com unhas nas pontas.
		part("Plinth", W - 1.4, 0.6, D - 1.4, 0, 0.3, 0, { 140, 140, 145 }, "Slate")
		part("Plaque", 1.2, 0.35, 0.06, 0, 0.32, D / 2 - 0.68, { 200, 160, 70 }, "Metal")
		part("Mount", 0.6, 0.35, 0.6, 0, 0.75, 0, { 60, 65, 75 }, "Metal")
		part("Shank", 0.45, 4.8, 0.45, 0, 3.2, 0, c, "Metal")
		part("Stock", 2.6, 0.35, 0.35, 0, 5.1, 0, c, "Metal")
		local acy, ar = 2.45, 1.6
		for k = 0, 5 do
			local th = math.rad(186 + k * 28)
			local mid = th + math.rad(14)
			part(`Arm{k}`, 2 * ar * math.sin(math.rad(14)) + 0.08, 0.4, 0.4, 0, 0, 0, c, "Metal").CFrame = base
				* rbx.CFrame.new(0, acy, 0)
				* rbx.CFrame.Angles(0, 0, mid)
				* rbx.CFrame.new(ar * math.cos(math.rad(14)), 0, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		for _, sx in { -1, 1 } do
			part("Fluke", 0.75, 0.75, 0.42, 0, 0, 0, c, "Metal").CFrame = base
				* rbx.CFrame.new(
					sx * ar * math.cos(math.rad(6)),
					acy - ar * math.sin(math.rad(6)) + 0.2,
					0
				)
				* rbx.CFrame.Angles(0, 0, math.pi / 4)
		end
		for k = 0, 5 do
			local th = k * math.pi / 3 + math.pi / 6
			part(`Ring{k}`, 0.5, 0.16, 0.16, 0, 0, 0, c, "Metal").CFrame = base
				* rbx.CFrame.new(0, 6.05, 0)
				* rbx.CFrame.Angles(0, 0, th)
				* rbx.CFrame.new(0.42, 0, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
	elseif shape == "lemonadeStand" then
		-- Barraca de limonada: balcão de madeira com limão pintado na frente,
		-- toldo listrado inclinado, jarra, copos e tigela de limões.
		local white = { 248, 248, 244 }
		part("Stand", 5, 2.6, 1.8, 0, 1.3, 0.3, white, "WoodPlanks")
		part("CounterTop", 5.4, 0.2, 2.2, 0, 2.7, 0.3, { 150, 110, 70 }, "WoodPlanks")
		part("FrontBand", 5.05, 0.5, 0.06, 0, 2.2, 1.22, c, "SmoothPlastic")
		part("Lemon", 0.08, 1.4, 1.4, 0, 0, 0, { 250, 220, 50 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 1.15, 1.23)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		for _, sx in { -1, 1 } do
			part("Leaf", 0.5, 0.25, 0.06, sx * 0.55, 1.95, 1.25, { 80, 160, 70 }, "SmoothPlastic").CFrame = base
				* rbx.CFrame.new(sx * 0.55, 1.95, 1.25)
				* rbx.CFrame.Angles(0, 0, sx * 0.5)
			part("Post", 0.25, 3.6, 0.25, sx * 2.5, 4.6, -0.45, { 150, 110, 70 }, "WoodPlanks")
		end
		for k = 0, 4 do
			part(`Awning{k}`, 1.1, 0.12, 2.6, 0, 0, 0, if k % 2 == 0 then c else white, "Fabric").CFrame = base
				* rbx.CFrame.new(-2.2 + k * 1.1, 6.15, 0.35)
				* rbx.CFrame.Angles(0.3, 0, 0)
		end
		part("Jug", 1.1, 0.8, 0.8, 0, 0, 0, { 250, 235, 120 }, "Glass", {
			Shape = rbx.Enum.PartType.Cylinder,
			Transparency = 0.25,
		}).CFrame = base
			* rbx.CFrame.new(-1.3, 3.35, 0.3)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		for k = 0, 2 do
			part(`Cup{k}`, 0.45, 0.35, 0.35, 0, 0, 0, { 250, 250, 245 }, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(0.2 + k * 0.5, 3.03, 0.7)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		part("Bowl", 0.3, 1, 1, 0, 0, 0, { 120, 170, 220 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(1.8, 2.95, 0.1)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		for k = 0, 2 do
			part(
				`LemonBall{k}`,
				0.42,
				0.42,
				0.42,
				1.6 + (k % 2) * 0.35,
				3.2 + (if k == 2 then 0.25 else 0),
				0.1,
				{
					250,
					220,
					50,
				},
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
	elseif shape == "waterWheel" then
		-- Roda d'água: leito de pedra com canal de água, dois cavaletes, eixo,
		-- aro de 12 segmentos, raios e pás de madeira.
		part("Bed", W - 0.4, 0.3, D - 0.4, 0, 0.15, 0, { 130, 130, 125 }, "Slate")
		part("Water", W - 1, 0.2, 1.6, 0, 0.4, 0, { 70, 140, 200 }, "Glass", { Transparency = 0.3 })
		local hy, R = 3.7, 3.1
		for _, sz in { -1, 1 } do
			part(
				"Trestle",
				0.45,
				hy,
				0.45,
				0,
				hy / 2 + 0.3,
				sz * 1.05,
				{ 90, 65, 45 },
				"WoodPlanks"
			)
		end
		part("Axle", 2.6, 0.45, 0.45, 0, 0, 0, { 60, 60, 65 }, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, hy, 0)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		local seg = 2 * R * math.sin(math.pi / 12) + 0.1
		for i = 0, 11 do
			part(`Rim{i}`, seg, 0.3, 1, 0, 0, 0, c, "WoodPlanks").CFrame = base
				* rbx.CFrame.new(0, hy, 0)
				* rbx.CFrame.Angles(0, 0, (i + 0.5) * math.pi / 6)
				* rbx.CFrame.new(R * math.cos(math.pi / 12), 0, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		for i = 0, 3 do
			part(`Spoke{i}`, 2 * R, 0.22, 0.22, 0, 0, 0, shade(c, 0.85), "WoodPlanks").CFrame = base
				* rbx.CFrame.new(0, hy, 0)
				* rbx.CFrame.Angles(0, 0, i * math.pi / 4)
		end
		for i = 0, 7 do
			part(`Paddle{i}`, 0.9, 0.12, 1.1, 0, 0, 0, shade(c, 1.1), "WoodPlanks").CFrame = base
				* rbx.CFrame.new(0, hy, 0)
				* rbx.CFrame.Angles(0, 0, i * math.pi / 4 + math.pi / 8)
				* rbx.CFrame.new(R + 0.35, 0, 0)
		end
		part("Hub", 0.9, 0.9, 1.2, 0, hy, 0, { 60, 60, 65 }, "Metal")
		for _, pat in { "^Rim", "^Spoke", "^Paddle", "^Hub$" } do
			animate(pat, V3(0, hy, 0), V3(0, 0, 1), "spin", -0.6)
		end
	elseif shape == "strengthTester" then
		-- Teste de força de parque: alvo na base, torre com régua, trilho e
		-- disco, lâmpadas do verde ao vermelho, sino no alto e marreta.
		part("Pad", W - 0.6, 0.4, D - 0.6, 0, 0.2, 0, { 120, 120, 125 }, "Concrete")
		part("Target", 0.4, 1.3, 1.3, 0, 0, 0, c, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 0.6, 0.6)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Tower", 1, 10, 0.4, 0, 5.4, -0.7, { 248, 248, 244 }, "WoodPlanks")
		part("Rail", 0.15, 9.4, 0.15, 0, 5.6, -0.42, { 60, 60, 65 }, "Metal")
		part("Puck", 0.3, 0.5, 0.5, 0, 0, 0, { 250, 200, 50 }, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 4.6, -0.3)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		local scale = {
			{ 80, 200, 90 },
			{ 160, 220, 70 },
			{ 250, 220, 60 },
			{ 250, 160, 50 },
			{ 240, 90, 50 },
			{ 230, 40, 50 },
		}
		for k = 1, 6 do
			local bulb = part(
				`Bulb{k}`,
				0.6,
				0.6,
				0.6,
				if k % 2 == 0 then 0.8 else -0.8,
				1.6 + k * 1.35,
				-0.7,
				scale[k],
				"Neon",
				{ Shape = rbx.Enum.PartType.Ball }
			)
			bulb:SetAttribute("NightGlow", true)
		end
		part("BellArm", 0.25, 0.6, 0.25, 0, 10.6, -0.7, { 60, 60, 65 }, "Metal")
		-- QA 0bd: o sino de metal ficava marrom-escuro e apagado à noite;
		-- agora é dourado claro, maior, e brilha (NightGlow) com a luz.
		local bell = part(
			"Bell",
			1.3,
			1.3,
			1.3,
			0,
			11.35,
			-0.6,
			{ 255, 215, 80 },
			"SmoothPlastic",
			{
				Shape = rbx.Enum.PartType.Ball,
			}
		)
		bell:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 1.5
		light.Color = rbx.Color3.fromRGB(255, 220, 150)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = bell
		part("MalletHandle", 0.2, 2.6, 0.2, 0, 0, 0, { 150, 110, 70 }, "Wood").CFrame = base
			* rbx.CFrame.new(1.1, 1.6, 0.9)
			* rbx.CFrame.Angles(0, 0, 0.35)
		part("MalletHead", 0.8, 0.5, 0.5, 0, 0, 0, { 110, 75, 50 }, "Wood").CFrame = base
			* rbx.CFrame.new(1.1, 1.6, 0.9)
			* rbx.CFrame.Angles(0, 0, 0.35)
			* rbx.CFrame.new(0, 1.3, 0)
	elseif shape == "entranceArch" then
		-- Arco de entrada iluminado: pilares com capitel, arco de segmentos,
		-- lâmpadas na frente, faixa colorida e floreiras nos pés.
		local hx, py, R = 4.5, 5, 4.5
		for _, sx in { -1, 1 } do
			part("Pillar", 1, py, 1, sx * hx, py / 2, 0, { 245, 240, 230 }, "Concrete")
			part("Cap", 1.3, 0.3, 1.3, sx * hx, py + 0.15, 0, { 210, 180, 90 }, "Metal")
			part("Planter", 1.4, 0.8, 1.4, sx * (hx + 1.3), 0.4, 0, { 90, 70, 55 }, "WoodPlanks")
			part("Bush", 1.4, 1.4, 1.4, sx * (hx + 1.3), 1.3, 0, { 70, 145, 70 }, "Grass", {
				Shape = rbx.Enum.PartType.Ball,
			})
		end
		local seg = 2 * R * math.sin(math.pi / 20) + 0.12
		for i = 0, 9 do
			part(`Arc{i}`, seg, 0.7, 0.8, 0, 0, 0, c, "SmoothPlastic").CFrame = base
				* rbx.CFrame.new(0, py + 0.3, 0)
				* rbx.CFrame.Angles(0, 0, (i + 0.5) * math.pi / 10)
				* rbx.CFrame.new(R * math.cos(math.pi / 20), 0, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		for i = 1, 9 do
			local th = i * math.pi / 10
			local bulb = part(
				`Bulb{i}`,
				0.6,
				0.6,
				0.6,
				R * math.cos(th),
				py + 0.3 + R * math.sin(th),
				0.5,
				{ 255, 235, 170 },
				"Neon",
				{ Shape = rbx.Enum.PartType.Ball }
			)
			bulb:SetAttribute("NightGlow", true)
		end
		local banner = part("Banner", 4.6, 1, 0.2, 0, py + 2.4, 0, { 250, 245, 235 }, "Fabric")
		part("BannerTrim", 4.8, 0.2, 0.25, 0, py + 1.9, 0, c, "Fabric")
		for _, sx in { -1, 1 } do
			part("Hanger", 0.1, 1.2, 0.1, sx * 1.8, py + 3.45, 0, { 90, 90, 96 }, "Metal")
		end
		local light = rbx.Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 1.5
		light.Color = rbx.Color3.fromRGB(255, 230, 170)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = banner
	elseif shape == "treeHouse" then
		-- Casa na árvore: tronco, plataforma, casinha com porta e janela,
		-- telhado de duas águas, escada na frente e copa em quatro bolas.
		part("Trunk", 11.5, 1.6, 1.6, 0, 0, 0, { 110, 80, 55 }, "Wood", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 5.75, -0.6)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Platform", 5.6, 0.3, 5.6, 0, 5.15, 0, { 150, 110, 70 }, "WoodPlanks")
		for _, sx in { -1, 1 } do
			part("Brace", 0.3, 3.4, 0.3, 0, 0, 0, { 110, 80, 55 }, "Wood").CFrame = base
				* rbx.CFrame.new(sx * 1.2, 3.7, -0.6)
				* rbx.CFrame.Angles(0, 0, -sx * 0.6)
		end
		part("Hut", 4, 3, 3.6, 0, 6.8, -0.4, c, "WoodPlanks")
		part("Door", 1, 1.9, 0.1, -0.8, 6.25, 1.42, { 80, 55, 40 }, "WoodPlanks")
		part("Window", 1, 0.9, 0.1, 1, 7, 1.42, { 150, 200, 230 }, "Glass")
		local run, rise = 2.2, 1.3
		local ang = math.atan2(rise, run)
		local len = math.sqrt(run * run + rise * rise) + 0.3
		for _, sz in { -1, 1 } do
			part("Roof", 4.6, 0.25, len, 0, 0, 0, { 170, 70, 55 }, "WoodPlanks").CFrame = base
				* rbx.CFrame.new(0, 8.3 + rise / 2 + 0.1, -0.4 + sz * run / 2)
				* rbx.CFrame.Angles(sz * ang, 0, 0)
		end
		for _, sx in { -1, 1 } do
			part("LadderRail", 0.2, 5.3, 0.2, sx * 0.6, 2.65, 3.1, { 150, 110, 70 }, "Wood")
		end
		for k = 1, 5 do
			part(`Rung{k}`, 1.2, 0.15, 0.15, 0, k * 0.9, 3.1, { 150, 110, 70 }, "Wood")
		end
		local leaves =
			{ { -1.6, 11.6, -1.2 }, { 1.7, 11.4, -0.9 }, { 0, 12.4, -1.8 }, { 0.2, 11.2, 0.9 } }
		for k, lf in leaves do
			part(
				`Leaves{k}`,
				3.8,
				3.8,
				3.8,
				lf[1],
				lf[2],
				lf[3],
				if k % 2 == 0 then { 70, 140, 65 } else { 85, 160, 75 },
				"Grass",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
		end
	elseif shape == "mushroomCluster" then
		-- Cogumelos gigantes: três tamanhos, chapéu em disco com cúpula e
		-- pintas brancas que acendem à noite, sobre um tapete de grama.
		part("Lawn", W - 0.6, 0.2, D - 0.6, 0, 0.1, 0, { 90, 150, 70 }, "Grass")
		local mush =
			{ { -1.8, -0.2, 3.4, 3.2, 3 }, { 1.4, -0.5, 2.3, 2.4, 2 }, { 2.9, 0.9, 1.2, 1.6, 1 } }
		local n = 0
		for k, m in mush do
			local x, z, sh, cap, spots = m[1], m[2], m[3], m[4], m[5]
			part(
				`Stem{k}`,
				sh,
				cap * 0.32,
				cap * 0.32,
				0,
				0,
				0,
				{ 245, 240, 225 },
				"SmoothPlastic",
				{
					Shape = rbx.Enum.PartType.Cylinder,
				}
			).CFrame = base
				* rbx.CFrame.new(x, 0.2 + sh / 2, z)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
			local cy = 0.2 + sh + 0.1
			part(`CapRim{k}`, 0.5, cap, cap, 0, 0, 0, c, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(x, cy, z)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
			part(
				`CapDome{k}`,
				cap * 0.8,
				cap * 0.8,
				cap * 0.8,
				x,
				cy - 0.05,
				z,
				c,
				"SmoothPlastic",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
			for s = 1, spots do
				n += 1
				local a = s * 2.1 + k
				local r = cap * 0.22
				local spot = part(
					`Spot{n}`,
					0.6,
					0.6,
					0.6,
					x + math.cos(a) * r,
					cy + cap * 0.27,
					z + math.sin(a) * r,
					{ 250, 250, 245 },
					"SmoothPlastic",
					{ Shape = rbx.Enum.PartType.Ball }
				)
				spot:SetAttribute("NightGlow", true)
			end
		end
		local light = rbx.Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 1.4
		light.Color = rbx.Color3.fromRGB(200, 220, 255)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = part(
			"GlowCore",
			0.2,
			0.2,
			0.2,
			0,
			2,
			1,
			{ 250, 250, 245 },
			"SmoothPlastic",
			{ Transparency = 1 }
		)
	elseif shape == "pinwheelGarden" then
		-- Cata-ventos: floreira com flores e três cata-ventos de alturas
		-- diferentes, pás coloridas viradas para a frente.
		part("Planter", W - 1, 0.8, D - 1.6, 0, 0.4, 0, { 120, 85, 55 }, "WoodPlanks")
		part("Soil", W - 1.3, 0.1, D - 1.9, 0, 0.82, 0, { 90, 65, 45 }, "Ground")
		local wheels = {
			{ -0.9, 3.6, { 240, 80, 80 }, { 250, 210, 60 } },
			{ 0.2, 5, c, { 250, 250, 245 } },
			{ 1.1, 3, { 120, 200, 90 }, { 200, 110, 230 } },
		}
		for k, wv in wheels do
			local x, hy = wv[1], wv[2]
			part(
				`Stick{k}`,
				0.12,
				hy - 0.8,
				0.12,
				x,
				0.8 + (hy - 0.8) / 2,
				0,
				{ 230, 230, 230 },
				"Metal"
			)
			for b = 0, 3 do
				part(
					`Blade{k}_{b}`,
					0.8,
					0.38,
					0.05,
					0,
					0,
					0,
					if b % 2 == 0 then wv[3] else wv[4],
					"SmoothPlastic"
				).CFrame = base
					* rbx.CFrame.new(x, hy, 0.12)
					* rbx.CFrame.Angles(0, 0, b * math.pi / 2 + 0.3)
					* rbx.CFrame.new(0.42, 0, 0)
					* rbx.CFrame.Angles(0.45, 0, 0)
			end
			part(`Hub{k}`, 0.25, 0.25, 0.25, x, hy, 0.18, { 250, 250, 245 }, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Ball,
			})
		end
		for k = -1, 1, 2 do
			part("Flower", 0.6, 0.6, 0.6, k * 1.1, 1.1, 0.5, { 250, 150, 190 }, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Ball,
			})
		end
		for k, wv in wheels do
			animate(`^Blade{k}_`, V3(wv[1], wv[2], 0.12), V3(0, 0, 1), "spin", 2.5 + k * 0.6)
			animate(`^Hub{k}$`, V3(wv[1], wv[2], 0.12), V3(0, 0, 1), "spin", 2.5 + k * 0.6)
		end
	elseif shape == "giantTeacup" then
		-- Xícara gigante: pires, xícara com bolinhas, borda branca, chá por
		-- cima e alça em três peças.
		part("Saucer", 0.4, D - 0.6, D - 0.6, 0, 0, 0, { 248, 248, 244 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 0.2, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Cup", 3, 5, 5, 0, 0, 0, c, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 1.9, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Rim", 0.3, 5.2, 5.2, 0, 0, 0, { 248, 248, 244 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 3.35, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Tea", 0.05, 4.6, 4.6, 0, 0, 0, { 150, 90, 50 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 3.52, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("HandleTop", 1.1, 0.4, 0.5, 3, 2.8, 0, c, "SmoothPlastic")
		part("HandleLow", 1.1, 0.4, 0.5, 3, 1.2, 0, c, "SmoothPlastic")
		part("HandleSide", 0.4, 2, 0.5, 3.4, 2, 0, c, "SmoothPlastic")
		for k = 0, 5 do
			local a = k * math.pi / 3 + math.pi / 6
			part(
				`Dot{k}`,
				0.7,
				0.7,
				0.7,
				math.cos(a) * 2.45,
				1.9,
				math.sin(a) * 2.45,
				{ 248, 248, 244 },
				"SmoothPlastic",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
		end
		for _, pat in { "^Cup$", "^Rim$", "^Tea$", "^Handle", "^Dot" } do
			animate(pat, V3(0, 0, 0), V3(0, 1, 0), "spin", 0.35)
		end
	elseif shape == "clockTowerMini" then
		-- Torre do relógio: fuste de tijolo com frisos, cabeça branca com
		-- mostradores na frente e atrás (acendem à noite) e telhado escalonado.
		part("Plinth", W - 0.6, 0.6, D - 0.6, 0, 0.3, 0, { 150, 150, 150 }, "Concrete")
		part("Shaft", 2.4, 9, 2.4, 0, 5.1, 0, c, "Brick")
		for _, y in { 3, 6.3 } do
			part("Band", 2.7, 0.3, 2.7, 0, y, 0, { 245, 240, 230 }, "Concrete")
		end
		for _, y in { 4.6, 7.8 } do
			part("Slit", 0.5, 1.2, 0.1, 0, y, 1.22, { 40, 40, 50 }, "Glass")
		end
		part("Head", 2.8, 2.6, 2.8, 0, 10.9, 0, { 245, 240, 230 }, "Concrete")
		for _, sz in { -1, 1 } do
			local face = part(
				"ClockFace",
				0.1,
				2.2,
				2.2,
				0,
				0,
				0,
				{ 255, 250, 225 },
				"SmoothPlastic",
				{
					Shape = rbx.Enum.PartType.Cylinder,
				}
			)
			face.CFrame = base
				* rbx.CFrame.new(0, 10.9, sz * 1.42)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
			face:SetAttribute("NightGlow", true)
			part("HourHand", 0.16, 0.7, 0.06, 0, 0, 0, { 30, 30, 35 }, "Metal").CFrame = base
				* rbx.CFrame.new(0, 10.9, sz * 1.5)
				* rbx.CFrame.Angles(0, 0, -0.9)
				* rbx.CFrame.new(0, 0.3, 0)
			part("MinuteHand", 0.12, 0.95, 0.06, 0, 0, 0, { 30, 30, 35 }, "Metal").CFrame = base
				* rbx.CFrame.new(0, 10.9, sz * 1.5)
				* rbx.CFrame.Angles(0, 0, 0.2)
				* rbx.CFrame.new(0, 0.42, 0)
		end
		local light = rbx.Instance.new("PointLight")
		light.Range = 14
		light.Brightness = 1.5
		light.Color = rbx.Color3.fromRGB(255, 240, 200)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = part(
			"LightCore",
			0.2,
			0.2,
			0.2,
			0,
			10.9,
			1.8,
			{ 255, 250, 225 },
			"SmoothPlastic",
			{
				Transparency = 1,
			}
		)
		for k, sz in { 3.1, 2.3, 1.5 } do
			part(`Roof{k}`, sz, 0.4, sz, 0, 12.4 + (k - 1) * 0.4, 0, { 60, 80, 110 }, "Slate")
		end
		part("Spire", 0.25, 0.6, 0.25, 0, 13.7, 0, { 200, 170, 70 }, "Metal")
	elseif shape == "fishingPier" then
		-- Píer de pesca: margem de areia, água, deque sobre estacas, guarda-
		-- corpo de um lado, vara com linha, balde e poste de luz na ponta.
		part("Shore", 3, 0.4, D - 0.4, -(W / 2 - 1.7), 0.2, 0, { 225, 200, 140 }, "Sand")
		part(
			"Water",
			W - 3.4,
			0.2,
			D - 0.4,
			1.5,
			0.1,
			0,
			{ 60, 130, 190 },
			"Glass",
			{ Transparency = 0.25 }
		)
		local deckLen = W - 2.4
		part("Deck", deckLen, 0.3, 2.2, -0.6 + 0.6, 1.4, 0, { 160, 120, 80 }, "WoodPlanks")
		for _, x in { -4.2, -1, 2.2, 4.4 } do
			for _, sz in { -1, 1 } do
				part("Pile", 0.35, 1.4, 0.35, x, 0.6, sz * 0.95, { 110, 80, 55 }, "Wood")
			end
		end
		for _, x in { -2, 1.4, 4.6 } do
			part("RailPost", 0.2, 1.3, 0.2, x, 2.2, -1, { 110, 80, 55 }, "Wood")
		end
		part("Rail", 6.8, 0.2, 0.2, 1.3, 2.85, -1, { 110, 80, 55 }, "Wood")
		part("Rod", 0.1, 0.1, 2, 0, 0, 0, { 60, 60, 65 }, "Metal").CFrame = base
			* rbx.CFrame.new(3.6, 2.3, 1)
			* rbx.CFrame.Angles(-0.6, 0, 0)
		part("Line", 0.04, 2.66, 0.04, 3.6, 1.53, 1.82, { 230, 230, 230 }, "SmoothPlastic")
		part("Bucket", 0.6, 0.6, 0.6, 0, 0, 0, { 70, 130, 200 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(3.4, 1.85, 0.5)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("LampPost", 0.25, 3.4, 0.25, 4.4, 3.25, -0.8, { 40, 40, 45 }, "Metal")
		local lamp = part("Lamp", 0.6, 0.7, 0.6, 4.4, 5.1, -0.8, { 255, 230, 160 }, "Neon")
		lamp:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 14
		light.Brightness = 1.6
		light.Color = rbx.Color3.fromRGB(255, 225, 160)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = lamp
	elseif shape == "giantPencil" then
		-- Lápis gigante em pé sobre a borracha: corpo sextavado (três caixas
		-- giradas), ponteira de metal, ponta de madeira em degraus e grafite.
		part("Base", 0.3, 3, 3, 0, 0, 0, { 150, 150, 150 }, "Concrete", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 0.15, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		local function vcyl(
			name: string,
			hh: number,
			dia: number,
			y: number,
			col: { number },
			mat: string
		)
			part(name, hh, dia, dia, 0, 0, 0, col, mat, { Shape = rbx.Enum.PartType.Cylinder }).CFrame = base
				* rbx.CFrame.new(0, y, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		vcyl("Eraser", 0.8, 1.5, 0.7, { 240, 140, 160 }, "SmoothPlastic")
		vcyl("Ferrule", 0.6, 1.6, 1.4, { 200, 200, 205 }, "Metal")
		local bodyH = 5.5
		for k = 0, 2 do
			part(`Body{k}`, 0.8, bodyH, 1.39, 0, 0, 0, c, "SmoothPlastic").CFrame = base
				* rbx.CFrame.new(0, 1.7 + bodyH / 2, 0)
				* rbx.CFrame.Angles(0, k * math.pi / 3, 0)
		end
		local tipY = 1.7 + bodyH
		vcyl("Wood1", 0.6, 1.35, tipY + 0.3, { 230, 195, 140 }, "Wood")
		vcyl("Wood2", 0.6, 0.95, tipY + 0.9, { 230, 195, 140 }, "Wood")
		vcyl("Wood3", 0.5, 0.55, tipY + 1.45, { 230, 195, 140 }, "Wood")
		part("Graphite", 0.4, 0.4, 0.4, 0, tipY + 1.8, 0, { 50, 50, 55 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
	elseif shape == "flamingoPair" then
		-- Par de flamingos de jardim de perfil: corpo, cauda, pescoço em S,
		-- cabeça, bico escuro e pernas finas (um deles numa perna só).
		part("Tuft", W - 1, 0.2, D - 1.4, 0, 0.1, 0, { 90, 150, 70 }, "Grass")
		local pink = { 245, 130, 160 }
		local function bar(name: string, a: any, b: any, th: number, col: { number })
			local p =
				part(name, th, th, (b - a).Magnitude + th * 0.5, 0, 0, 0, col, "SmoothPlastic")
			p.CFrame = base * rbx.CFrame.lookAt((a + b) / 2, b)
		end
		local V = rbx.Vector3.new
		for k, f in { { -0.8, -0.3, 1 }, { 0.8, 0.4, -1 } } do
			local bx, bz, dir = f[1], f[2], f[3]
			local by = 2.5
			part(
				`Body{k}`,
				1.1,
				1.1,
				1.1,
				bx,
				by,
				bz,
				pink,
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Ball }
			)
			part(
				`Tail{k}`,
				0.6,
				0.3,
				0.5,
				bx - dir * 0.65,
				by + 0.15,
				bz,
				shade(pink, 0.85),
				"SmoothPlastic"
			)
			local p1 = V(bx + dir * 0.4, by + 0.35, bz)
			local p2 = V(bx + dir * 0.25, by + 1.1, bz)
			local p3 = V(bx + dir * 0.5, by + 1.7, bz)
			bar(`Neck{k}a`, p1, p2, 0.22, pink)
			bar(`Neck{k}b`, p2, p3, 0.22, pink)
			part(
				`Head{k}`,
				0.45,
				0.45,
				0.45,
				p3.X + dir * 0.1,
				p3.Y + 0.15,
				bz,
				pink,
				"SmoothPlastic",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
			bar(
				`Beak{k}`,
				V(p3.X + dir * 0.3, p3.Y + 0.15, bz),
				V(p3.X + dir * 0.6, p3.Y - 0.05, bz),
				0.14,
				{ 40, 40, 40 }
			)
			bar(`Leg{k}a`, V(bx, 0.2, bz + 0.1), V(bx, by - 0.4, bz + 0.1), 0.08, { 230, 110, 130 })
			if k == 1 then
				bar(
					`Leg{k}b`,
					V(bx, 0.2, bz - 0.15),
					V(bx, by - 0.4, bz - 0.15),
					0.08,
					{ 230, 110, 130 }
				)
			else
				bar(
					`Leg{k}b`,
					V(bx, by - 0.4, bz - 0.15),
					V(bx - dir * 0.3, by - 1, bz - 0.15),
					0.08,
					{ 230, 110, 130 }
				)
			end
		end
	elseif shape == "lifeguardTower" then
		-- Torre de salva-vidas: quatro pernas com travas em X, plataforma,
		-- cabine com janela, telhado, bandeira, escada na frente e boia.
		local white = { 248, 248, 244 }
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part("Leg", 0.35, 4.5, 0.35, sx * 2.2, 2.25, sz * 2.2, white, "WoodPlanks")
			end
		end
		for _, rot in { 0.95, -0.95 } do
			part("Brace", 0.2, 5.6, 0.2, 0, 0, 0, white, "WoodPlanks").CFrame = base
				* rbx.CFrame.new(0, 2.3, -2.2)
				* rbx.CFrame.Angles(0, 0, rot)
		end
		part("Platform", 5.6, 0.3, 5.6, 0, 4.65, 0, { 170, 130, 90 }, "WoodPlanks")
		part("Cabin", 4, 2.6, 3.4, 0, 6.1, -0.6, c, "WoodPlanks")
		part("Window", 3.4, 0.9, 0.1, 0, 6.6, 1.12, { 60, 90, 120 }, "Glass")
		part("Roof", 5, 0.3, 4.4, 0, 7.55, -0.5, white, "WoodPlanks")
		part("FlagPole", 0.12, 2.2, 0.12, 2.1, 8.8, -2.1, { 200, 200, 205 }, "Metal")
		part("Flag", 1.1, 0.7, 0.05, 2.7, 9.5, -2.1, { 230, 60, 50 }, "Fabric")
		part("FlagStripe", 1.1, 0.2, 0.06, 2.7, 9.5, -2.1, { 250, 220, 60 }, "Fabric")
		for _, sx in { -1, 1 } do
			part("LadderRail", 0.2, 4.8, 0.2, sx * 0.6, 2.4, 3.1, white, "WoodPlanks")
			part("SideRail", 0.15, 0.15, 5.4, sx * 2.7, 5.7, 0, white, "WoodPlanks")
		end
		for k = 1, 5 do
			part(`Rung{k}`, 1.2, 0.15, 0.15, 0, k * 0.8, 3.1, white, "WoodPlanks")
		end
		part("Buoy", 0.25, 1.4, 1.4, 0, 0, 0, { 240, 110, 40 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(-2.06, 6, -0.6)
			* rbx.CFrame.Angles(0, 0, 0)
		part("BuoyHole", 0.27, 0.7, 0.7, 0, 0, 0, c, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(-2.08, 6, -0.6)
	elseif shape == "sandCastle" then
		-- Castelo de areia: monte, torre central, quatro torres redondas com
		-- coroa, muralhas, portão, bandeirinhas, balde, pá e conchas.
		local sand = { 225, 200, 140 }
		part("Mound", W - 1, 0.4, D - 1, 0, 0.2, 0, shade(sand, 0.95), "Sand")
		part("Keep", 2.6, 2.4, 2.6, 0, 1.6, -0.3, sand, "Sand")
		local hx = 2.1
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part("Tower", 2.6, 1.3, 1.3, 0, 0, 0, sand, "Sand", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = base
					* rbx.CFrame.new(sx * hx, 1.7, sz * hx)
					* rbx.CFrame.Angles(0, 0, math.pi / 2)
				part("Crown", 0.35, 1.6, 1.6, 0, 0, 0, shade(sand, 1.06), "Sand", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = base
					* rbx.CFrame.new(sx * hx, 3.15, sz * hx)
					* rbx.CFrame.Angles(0, 0, math.pi / 2)
			end
			part("WallSide", 0.6, 1.4, 2 * hx, sx * hx, 1.1, 0, sand, "Sand")
			part("FlagPole", 0.08, 1, 0.08, sx * hx, 3.8, hx, { 230, 230, 230 }, "Wood")
			part(
				"Flag",
				0.6,
				0.4,
				0.05,
				sx * hx + 0.3,
				4.1,
				hx,
				if sx < 0 then { 230, 60, 60 } else { 60, 120, 220 },
				"Fabric"
			)
		end
		part("WallBack", 2 * hx, 1.4, 0.6, 0, 1.1, -hx, sand, "Sand")
		part("WallFrontL", hx - 0.6, 1.4, 0.6, -(hx / 2 + 0.3), 1.1, hx, sand, "Sand")
		part("WallFrontR", hx - 0.6, 1.4, 0.6, hx / 2 + 0.3, 1.1, hx, sand, "Sand")
		part("Gate", 1.2, 1, 0.3, 0, 0.9, hx + 0.1, { 120, 95, 60 }, "Wood")
		part("Bucket", 0.9, 0.9, 0.9, 0, 0, 0, c, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(-2.6, 0.85, 3.1)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("ShovelHandle", 0.12, 0.12, 1.3, 2.3, 0.5, 3.1, { 250, 210, 60 }, "SmoothPlastic")
		part("ShovelBlade", 0.6, 0.08, 0.6, 2.3, 0.45, 2.3, { 250, 210, 60 }, "SmoothPlastic")
		for k, sx in { -0.9, 1.1 } do
			part(`Shell{k}`, 0.4, 0.4, 0.4, sx, 0.5, 3.2, { 250, 220, 220 }, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Ball,
			})
		end
	elseif shape == "giantGuitar" then
		-- Violão gigante em pé no suporte: corpo de dois discos, boca, cavalete,
		-- braço com trastes, cordas, mão com tarraxas, base e escora atrás.
		part("Base", W - 3, 0.3, D - 1, 0, 0.15, 0, { 60, 60, 65 }, "Metal")
		for _, sx in { -1, 1 } do
			part("Cradle", 0.3, 0.9, 1.2, sx * 1.1, 0.75, 0, { 60, 60, 65 }, "Metal")
		end
		part("Brace", 0.3, 4.4, 0.3, 0, 0, 0, { 60, 60, 65 }, "Metal").CFrame = base
			* rbx.CFrame.new(0, 2.6, -1)
			* rbx.CFrame.Angles(-0.25, 0, 0)
		local function disc(
			name: string,
			dia: number,
			th: number,
			y: number,
			z: number,
			col: { number }
		)
			part(name, th, dia, dia, 0, 0, 0, col, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(0, y, z)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		disc("BodyLow", 3.2, 0.8, 2.8, 0, c)
		disc("BodyHigh", 2.6, 0.8, 4.6, 0, c)
		disc("SoundHole", 0.9, 0.1, 4.2, 0.42, { 30, 25, 20 })
		part("Bridge", 1.1, 0.2, 0.12, 0, 2.6, 0.44, { 60, 40, 30 }, "Wood")
		part("Neck", 0.6, 3.8, 0.3, 0, 7.6, 0, { 110, 75, 50 }, "Wood")
		for k = 1, 3 do
			part(`Fret{k}`, 0.62, 0.06, 0.06, 0, 6.2 + k * 0.9, 0.17, { 200, 200, 205 }, "Metal")
		end
		part("Headstock", 0.9, 1.2, 0.3, 0, 10.1, 0, { 60, 40, 30 }, "Wood")
		for k = 0, 3 do
			local sx = if k % 2 == 0 then -1 else 1
			part(
				`Peg{k}`,
				0.3,
				0.2,
				0.2,
				sx * 0.6,
				9.75 + math.floor(k / 2) * 0.6,
				0,
				{ 200, 200, 205 },
				"Metal"
			)
		end
		for k = 0, 3 do
			local x = -0.21 + k * 0.14
			part(`String{k}`, 0.04, 7.3, 0.04, x, 2.6 + 7.3 / 2, 0.46, { 230, 230, 220 }, "Metal")
		end
	elseif shape == "campingTrailer" then
		-- Trailer de camping retrô: corpo branco com pontas arredondadas e faixa
		-- colorida, janelas, porta, rodas, toldo com postes, luz na porta e
		-- duas cadeiras de praia na frente.
		local white = { 248, 248, 244 }
		local bz = -1.2
		part("Body", 8, 3.4, 3.6, 0, 2.6, bz, white, "SmoothPlastic")
		for _, sx in { -1, 1 } do
			part("Cap", 3.6, 3.4, 3.4, 0, 0, 0, white, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(sx * 4, 2.6, bz)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		part("Stripe", 8.05, 0.5, 3.65, 0, 2.2, bz, c, "SmoothPlastic")
		for _, x in { -3, -1.2 } do
			part("Window", 1.3, 0.9, 0.1, x, 3.3, bz + 1.82, { 60, 90, 120 }, "Glass")
		end
		part("Door", 1.1, 2.4, 0.1, 1.5, 2.15, bz + 1.82, shade(c, 0.85), "SmoothPlastic")
		for _, sz in { -1, 1 } do
			part("Wheel", 0.5, 1.4, 1.4, 0, 0, 0, { 30, 30, 32 }, "Rubber", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(0, 0.7, bz + sz * 1.85)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		part("Awning", 3.6, 0.12, 2.2, 0, 0, 0, c, "Fabric").CFrame = base
			* rbx.CFrame.new(1.5, 3.95, bz + 2.9)
			* rbx.CFrame.Angles(0.2, 0, 0)
		for _, x in { -0.2, 3.2 } do
			part("AwningPole", 0.12, 3.6, 0.12, x, 1.8, bz + 3.9, { 200, 200, 205 }, "Metal")
		end
		local lamp =
			part("DoorLamp", 0.6, 0.6, 0.3, 2.45, 3.7, bz + 1.95, { 255, 225, 150 }, "Neon")
		lamp:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 1.5
		light.Color = rbx.Color3.fromRGB(255, 220, 150)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = lamp
		for k, x in { -3.4, -1.6 } do
			part(
				`ChairSeat{k}`,
				1.1,
				0.15,
				1,
				x,
				0.9,
				2.6,
				if k == 1 then { 60, 160, 200 } else { 250, 200, 60 },
				"Fabric"
			)
			part(
				`ChairBack{k}`,
				1.1,
				1.1,
				0.12,
				0,
				0,
				0,
				if k == 1 then { 60, 160, 200 } else { 250, 200, 60 },
				"Fabric"
			).CFrame = base
				* rbx.CFrame.new(x, 1.45, 2.05)
				* rbx.CFrame.Angles(-0.3, 0, 0)
			for _, lx in { -0.45, 0.45 } do
				part(`ChairLeg{k}`, 0.1, 0.85, 0.1, x + lx, 0.42, 2.6, { 200, 200, 205 }, "Metal")
			end
		end
	elseif shape == "beeHives" then
		-- Colmeias: duas caixas de três andares em suportes, com telhado e
		-- entrada, flores na frente e um girassol alto.
		part("Lawn", W - 0.6, 0.2, D - 0.6, 0, 0.1, 0, { 90, 150, 70 }, "Grass")
		for k, hx in { -2, 1 } do
			part(`Stand{k}`, 1.6, 0.6, 1.4, hx, 0.5, -0.4, { 110, 80, 55 }, "WoodPlanks")
			for b = 0, 2 do
				part(
					`Box{k}_{b}`,
					1.8,
					0.7,
					1.6,
					hx,
					1.15 + b * 0.72,
					-0.4,
					if b % 2 == 0 then c else { 248, 248, 240 },
					"WoodPlanks"
				)
			end
			part(`Lid{k}`, 2.1, 0.2, 1.9, hx, 3.32, -0.4, { 130, 130, 135 }, "Metal")
			part(`Entry{k}`, 0.8, 0.14, 0.06, hx, 0.95, 0.42, { 40, 30, 20 }, "SmoothPlastic")
		end
		local fc = {
			{ 250, 150, 190 },
			{ 180, 120, 230 },
			{ 250, 250, 245 },
			{ 240, 90, 90 },
			{ 250, 210, 70 },
		}
		for k = 1, 5 do
			local x = -3.2 + (k - 1) * 1.3
			part(`FlowerStem{k}`, 0.08, 0.8, 0.08, x, 0.6, 1.3, { 70, 140, 60 }, "Grass")
			part(
				`Flower{k}`,
				0.6,
				0.6,
				0.6,
				x,
				1.1,
				1.3,
				fc[k],
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
		part("SunStem", 0.15, 2.6, 0.15, 3.1, 1.5, -0.6, { 70, 140, 60 }, "Grass")
		part("SunPetals", 0.12, 1.3, 1.3, 0, 0, 0, { 250, 200, 40 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(3.1, 2.9, -0.5)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		part("SunCenter", 0.16, 0.6, 0.6, 0, 0, 0, { 110, 70, 40 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(3.1, 2.9, -0.45)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
	elseif shape == "giantBowling" then
		-- Boliche gigante: tablado de madeira, três pinos com faixa vermelha
		-- e a bola com furos na frente.
		part("Lane", W - 0.4, 0.1, D - 0.4, 0, 0.05, 0, { 220, 185, 130 }, "WoodPlanks")
		for k, pp in { { -0.8, -0.5 }, { 0.8, -0.5 }, { 0, -1.3 } } do
			local x, z = pp[1], pp[2]
			part(`PinBase{k}`, 1, 1, 1, x, 0.6, z, { 248, 248, 244 }, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Ball,
			})
			part(`PinNeck{k}`, 0.9, 0.5, 0.5, 0, 0, 0, { 248, 248, 244 }, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(x, 1.4, z)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
			part(`PinStripe{k}`, 0.18, 0.54, 0.54, 0, 0, 0, { 220, 40, 50 }, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(x, 1.5, z)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
			part(`PinHead{k}`, 0.7, 0.7, 0.7, x, 2, z, { 248, 248, 244 }, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Ball,
			})
		end
		part(
			"Ball",
			1.2,
			1.2,
			1.2,
			0.5,
			0.7,
			1.1,
			c,
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		for k, hp in { { -0.15, 0.3 }, { 0.15, 0.3 }, { 0, 0 } } do
			part(
				`Hole{k}`,
				0.16,
				0.16,
				0.08,
				0.5 + hp[1],
				0.8 + hp[2],
				1.68,
				{ 20, 20, 25 },
				"SmoothPlastic"
			)
		end
	elseif shape == "tireSwing" then
		-- Balanço de pneu: árvore com galho comprido, copa, corda e pneu
		-- em anel de oito gomos.
		part("Grass", W - 0.6, 0.2, D - 0.6, 0, 0.1, 0, { 90, 150, 70 }, "Grass")
		part("Trunk", 7, 1.4, 1.4, 0, 0, 0, { 110, 80, 55 }, "Wood", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(-2.8, 3.6, -0.6)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Branch", 4.6, 0.6, 0.6, -0.6, 6.7, -0.6, { 110, 80, 55 }, "Wood")
		for k, lf in { { -2.8, 7.9, -0.6, 3.4 }, { -1, 7.6, -0.4, 2.6 }, { -3.6, 7, 0.2, 2.2 } } do
			part(`Leaves{k}`, lf[4], lf[4], lf[4], lf[1], lf[2], lf[3], { 80, 155, 70 }, "Grass", {
				Shape = rbx.Enum.PartType.Ball,
			})
		end
		local tx, ty, tz = 1, 2.1, -0.6
		part(
			"Rope",
			0.12,
			6.4 - (ty + 0.75),
			0.12,
			tx,
			(6.4 + ty + 0.75) / 2,
			tz,
			{ 200, 180, 130 },
			"Fabric"
		)
		local r = 0.75
		local seg = 2 * r * math.sin(math.pi / 8) + 0.12
		for i = 0, 7 do
			part(`Tire{i}`, seg, 0.45, 0.6, 0, 0, 0, c, "Rubber").CFrame = base
				* rbx.CFrame.new(tx, ty, tz)
				* rbx.CFrame.Angles(0, 0, (i + 0.5) * math.pi / 4)
				* rbx.CFrame.new(r * math.cos(math.pi / 8), 0, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		animate("^Rope$", V3(tx, 6.4, tz), V3(1, 0, 0), "swing", 1.6, 0.22)
		animate("^Tire", V3(tx, 6.4, tz), V3(1, 0, 0), "swing", 1.6, 0.22)
	elseif shape == "rowboatPlanter" then
		local existing = {}
		for _, d in model:GetChildren() do
			existing[d] = true
		end
		-- Barco floreira (QA 0bf: pequeno, parecia caixa). Agora ocupa o
		-- comprimento todo: costados abertos para fora com faixa branca,
		-- proa em ponta com roda de proa alta, popa reta, flores altas e
		-- hera caindo pelos lados, sobre calços.
		for _, x in { -1.6, 1.6 } do
			part("Chock", 0.7, 0.6, 1.8, x, 0.3, 0, { 110, 80, 55 }, "WoodPlanks")
		end
		part("Bottom", 5.4, 0.4, 1.4, -0.2, 0.8, 0, c, "WoodPlanks")
		for _, sz in { -1, 1 } do
			part("Side", 5.6, 1.2, 0.2, 0, 0, 0, c, "WoodPlanks").CFrame = base
				* rbx.CFrame.new(-0.2, 1.5, sz * 0.95)
				* rbx.CFrame.Angles(sz * 0.25, 0, 0)
			part("SideStripe", 5.62, 0.25, 0.22, 0, 0, 0, { 248, 248, 240 }, "WoodPlanks").CFrame = base
				* rbx.CFrame.new(-0.2, 1.85, sz * 1.04)
				* rbx.CFrame.Angles(sz * 0.25, 0, 0)
		end
		-- Proa em ponta (QA 0bj: ponta reta): duas cunhas deitadas, largas
		-- junto dos costados e zerando na roda de proa.
		for _, sz in { -1, 1 } do
			local wdg = rbx.Instance.new("WedgePart")
			wdg.Name = "Bow"
			wdg.Anchored = true
			wdg.Size = rbx.Vector3.new(1.2, 1.05, 1.15)
			wdg.Color = rbx.Color3.fromRGB(c[1], c[2], c[3])
			wdg.Material = rbx.Enum.Material.WoodPlanks
			wdg.TopSurface = rbx.Enum.SurfaceType.Smooth
			wdg.BottomSurface = rbx.Enum.SurfaceType.Smooth
			wdg.CFrame = base
				* rbx.CFrame.fromMatrix(
					rbx.Vector3.new(3.175, 1.5, sz * 0.525),
					rbx.Vector3.new(0, -sz, 0),
					rbx.Vector3.new(0, 0, sz),
					rbx.Vector3.new(-1, 0, 0)
				)
			wdg.Parent = model
			-- Faixa branca seguindo a proa.
			part("BowStripe", 1.25, 0.25, 0.12, 0, 0, 0, { 248, 248, 240 }, "WoodPlanks").CFrame = base
				* rbx.CFrame.new(3.15, 1.85, sz * 0.55)
				* rbx.CFrame.Angles(0, sz * math.atan2(1.05, 1.15), 0)
		end
		part("BowDeck", 0.9, 0.15, 0.9, 0, 0, 0, c, "WoodPlanks").CFrame = base
			* rbx.CFrame.new(2.95, 2.05, 0)
			* rbx.CFrame.Angles(0, math.pi / 4, 0)
		part("Stem", 0.3, 1.9, 0.3, 3.75, 2, 0, { 248, 248, 240 }, "WoodPlanks")
		part("Transom", 0.25, 1.2, 2.3, -3.05, 1.5, 0, c, "WoodPlanks")
		part("Soil", 5.4, 0.12, 1.8, -0.2, 1.9, 0, { 80, 60, 40 }, "Ground")
		local fc = {
			{ 250, 150, 190 },
			{ 250, 210, 70 },
			{ 180, 120, 230 },
			{ 240, 90, 90 },
			{ 250, 250, 245 },
		}
		for k = 1, 10 do
			local x = -2.6 + ((k - 1) % 5) * 1.15
			local z = if k <= 5 then -0.45 else 0.45
			part(
				`Flower{k}`,
				0.75,
				0.75,
				0.75,
				x + (if k > 5 then 0.5 else 0),
				2.3,
				z,
				fc[(k - 1) % 5 + 1],
				"SmoothPlastic",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
		end
		for k, x in { -1.8, -0.3, 1.2 } do
			part(`TallStem{k}`, 0.1, 1.2, 0.1, x, 2.6, 0, { 70, 140, 60 }, "Grass")
			part(
				`Bloom{k}`,
				0.8,
				0.8,
				0.8,
				x,
				3.3,
				0,
				fc[k + 1],
				"SmoothPlastic",
				{ Shape = rbx.Enum.PartType.Ball }
			)
		end
		for k, sz in { -1, 1 } do
			part(`Ivy{k}`, 1.6, 1.1, 0.3, -1 + k * 1.2, 1.7, sz * 1.25, { 70, 145, 70 }, "Grass")
		end
		part("Oar", 3.4, 0.12, 0.25, 0, 0, 0, { 200, 170, 120 }, "Wood").CFrame = base
			* rbx.CFrame.new(-0.4, 0.75, 1.65)
			* rbx.CFrame.Angles(0, 0, 0.3)
		-- QA 0bg: ainda pequeno de longe. Desenhado em 2×1 e ampliado 1,45×
		-- em volta da base, ocupando 3×1.
		local k = 1.45
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") and not existing[d] then
				local rel = base:Inverse() * d.CFrame
				d.Size = d.Size * k
				d.CFrame = base * (rbx.CFrame.new(rel.Position * k) * (rel - rel.Position))
			end
		end
	elseif shape == "volcanoFountain" then
		-- Fonte vulcão: bacia redonda com água, cone de pedra em degraus,
		-- cratera e rios de lava que acendem à noite.
		local function vcyl(
			name: string,
			hh: number,
			dia: number,
			y: number,
			col: { number },
			mat: string,
			extra: any?
		)
			part(name, hh, dia, dia, 0, 0, 0, col, mat, extra).CFrame = base
				* rbx.CFrame.new(0, y, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		vcyl(
			"Basin",
			0.5,
			D - 0.6,
			0.25,
			{ 150, 150, 150 },
			"Concrete",
			{ Shape = rbx.Enum.PartType.Cylinder }
		)
		vcyl(
			"Water",
			0.1,
			D - 1.2,
			0.55,
			{ 70, 140, 200 },
			"Glass",
			{ Shape = rbx.Enum.PartType.Cylinder, Transparency = 0.25 }
		)
		local tiers = { { 5, 1.2 }, { 4, 1.2 }, { 3, 1.2 }, { 2, 1 } }
		local y = 0.5
		for k, t in tiers do
			vcyl(
				`Rock{k}`,
				t[2],
				t[1],
				y + t[2] / 2,
				if k % 2 == 0 then { 90, 75, 70 } else { 110, 90, 80 },
				"Slate",
				{
					Shape = rbx.Enum.PartType.Cylinder,
				}
			)
			y += t[2]
		end
		local crater = part(
			"Crater",
			0.25,
			1.5,
			1.5,
			0,
			0,
			0,
			c,
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Cylinder }
		)
		crater.CFrame = base * rbx.CFrame.new(0, y + 0.05, 0) * rbx.CFrame.Angles(0, 0, math.pi / 2)
		crater:SetAttribute("NightGlow", true)
		-- QA 0bf: as faixas inclinadas saíam espetadas. A lava agora desce
		-- em degraus: uma faixa colada na lateral de cada anel e uma poça
		-- plana no patamar de cima dele.
		local rads, tops, bots = {}, {}, {}
		local yy = 0.5
		for k, t in tiers do
			rads[k] = t[1] / 2
			bots[k] = yy
			yy += t[2]
			tops[k] = yy
		end
		local n = 0
		for s = 0, 2 do
			local rot = base * rbx.CFrame.Angles(0, s * 2 * math.pi / 3, 0)
			for k = 1, #tiers do
				n += 1
				local hh = tops[k] - bots[k]
				local side = part(`Lava{n}`, 0.6, hh, 0.15, 0, 0, 0, c, "SmoothPlastic")
				side.CFrame = rot * rbx.CFrame.new(0, bots[k] + hh / 2, rads[k] + 0.08)
				side:SetAttribute("NightGlow", true)
				local inner = if k < #tiers then rads[k + 1] else 0.7
				local flat = part(
					`LavaTop{n}`,
					0.6,
					0.08,
					rads[k] - inner + 0.1,
					0,
					0,
					0,
					c,
					"SmoothPlastic"
				)
				flat.CFrame = rot * rbx.CFrame.new(0, tops[k] + 0.04, (rads[k] + inner) / 2)
				flat:SetAttribute("NightGlow", true)
			end
		end
		local light = rbx.Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 2
		light.Color = rbx.Color3.fromRGB(255, 120, 40)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = crater
	elseif shape == "obelisk" then
		-- Obelisco: base, pedestal com placa, fuste afinando em quatro blocos
		-- e ponta dourada, com luz de chão à noite.
		part("Base", W - 0.8, 0.5, D - 0.8, 0, 0.25, 0, { 150, 150, 150 }, "Concrete")
		part("Pedestal", 2.4, 1, 2.4, 0, 1, 0, shade(c, 0.9), "Marble")
		part("Plaque", 1.2, 0.5, 0.06, 0, 1, 1.23, { 200, 160, 70 }, "Metal")
		for k = 0, 3 do
			local wdt = 1.6 - k * 0.18
			part(`Shaft{k}`, wdt, 2, wdt, 0, 2.5 + k * 2, 0, c, "Marble")
		end
		part("Tip1", 0.8, 0.4, 0.8, 0, 9.7, 0, { 230, 190, 70 }, "Metal")
		part("Tip2", 0.5, 0.4, 0.5, 0, 10.1, 0, { 230, 190, 70 }, "Metal")
		part("Tip3", 0.25, 0.3, 0.25, 0, 10.45, 0, { 230, 190, 70 }, "Metal")
		for _, sx in { -1, 1 } do
			local spot = part(
				"GroundLight",
				0.6,
				0.3,
				0.6,
				sx * 1.4,
				0.65,
				1.4,
				{ 255, 240, 200 },
				"SmoothPlastic"
			)
			spot:SetAttribute("NightGlow", true)
		end
		local light = rbx.Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 1.5
		light.Color = rbx.Color3.fromRGB(255, 235, 200)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = part(
			"LightCore",
			0.2,
			0.2,
			0.2,
			0,
			2,
			1.6,
			{ 255, 240, 200 },
			"SmoothPlastic",
			{ Transparency = 1 }
		)
	elseif shape == "driveMenu" then
		-- Totem de pedidos do drive-thru: painel de cardápio aceso com três
		-- colunas, interfone na altura do motorista e cobertura.
		local white = { 245, 246, 250 }
		part("Base", W - 0.6, 0.4, D - 0.8, 0, 0.2, 0, { 110, 114, 124 }, "Concrete")
		for _, sx in { -1, 1 } do
			part("Post", 0.35, h - 0.6, 0.5, sx * (W / 2 - 0.9), h / 2, -0.2, dark, "Metal")
		end
		part("Frame", W - 1.2, 4, 0.5, 0, h - 2.9, 0, dark, "Metal")
		local board = part("Board", W - 1.6, 3.6, 0.06, 0, h - 2.9, 0.28, { 255, 244, 214 }, "Neon")
		board:SetAttribute("NightGlow", true)
		for col = -1, 1 do
			local x = col * 2
			part("Photo", 1.5, 1.1, 0.06, x, h - 1.85, 0.33, c, "SmoothPlastic")
			part("Bun", 0.9, 0.3, 0.06, x, h - 1.65, 0.37, { 224, 160, 80 }, "SmoothPlastic")
			part("Meat", 1, 0.16, 0.06, x, h - 1.9, 0.37, { 110, 60, 40 }, "SmoothPlastic")
			part("Bread", 0.9, 0.2, 0.06, x, h - 2.1, 0.37, { 224, 160, 80 }, "SmoothPlastic")
			for row = 0, 3 do
				part(
					"Line",
					1.4,
					0.12,
					0.05,
					x,
					h - 2.85 - row * 0.42,
					0.33,
					{ 90, 70, 60 },
					"SmoothPlastic"
				)
			end
		end
		part("Roof", W - 0.4, 0.3, 2.6, 0, h - 0.35, 0.5, c, "Metal")
		part("Speaker", 1.4, 1.5, 0.7, 0, 2.5, 0.2, { 40, 42, 50 }, "Metal")
		for row = 0, 2 do
			part("Grill", 0.9, 0.08, 0.06, 0, 2.95 - row * 0.2, 0.57, white, "Metal")
		end
		part("Call", 0.3, 0.3, 0.1, 0, 2.15, 0.58, { 76, 201, 122 }, "Neon")
		part("Leg", 0.5, 1.5, 0.5, 0, 1.05, 0.1, { 40, 42, 50 }, "Metal")
	elseif shape == "driveWindow" then
		-- Janela do drive-thru: parede com vidro aberto, balcão para o carro,
		-- toldo listrado e placa. O símbolo diz a etapa: moeda ou saquinho.
		local white = { 245, 246, 250 }
		local wall = { 232, 226, 214 }
		part("Foot", W - 0.1, 2.9, 1.6, 0, 1.45, -0.4, wall, "Brick")
		part("Head", W - 0.1, h - 6.6, 1.6, 0, (h + 6.6) / 2, -0.4, wall, "Brick")
		for _, sx in { -1, 1 } do
			part("Side", 1.4, 3.7, 1.6, sx * (W / 2 - 0.75), 4.75, -0.4, wall, "Brick")
		end
		part("Glass", 2.5, 3.5, 0.12, -1.25, 4.75, -0.3, { 170, 210, 230 }, "Glass", {
			Transparency = 0.5,
		})
		part("Rail", W - 2.6, 0.16, 0.3, 0, 6.5, -0.2, dark, "Metal")
		part("Counter", W - 1.8, 0.25, 1.9, 0, 3, 0.6, { 70, 74, 84 }, "Metal")
		for k = 0, 6 do
			part(
				"Awning",
				(W - 0.2) / 7,
				0.16,
				2.2,
				-W / 2 + 0.1 + (k + 0.5) * (W - 0.2) / 7,
				0,
				0,
				if k % 2 == 0 then c else white,
				"Fabric"
			).CFrame = base
				* rbx.CFrame.new(-W / 2 + 0.1 + (k + 0.5) * (W - 0.2) / 7, 6.7, 1.2)
				* rbx.CFrame.Angles(0.3, 0, 0)
		end
		part("Sign", 2.6, 1.3, 0.2, 0, h - 0.85, 0.5, c, "SmoothPlastic")
		if item.id == "drive_pay" then
			part("Coin", 0.12, 0.95, 0.95, 0, 0, 0, { 255, 205, 70 }, "Metal", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(0, h - 0.85, 0.64)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
			part("CardReader", 0.5, 0.7, 0.3, 1.4, 3.45, 1.2, { 40, 42, 50 }, "SmoothPlastic")
			part("Screen", 0.36, 0.26, 0.05, 1.4, 3.6, 1.37, { 120, 210, 255 }, "Neon")
		else
			part("Bag", 0.7, 0.8, 0.1, 0, h - 0.95, 0.64, { 196, 150, 96 }, "SmoothPlastic")
			part("Handle", 0.4, 0.12, 0.1, 0, h - 0.45, 0.64, { 196, 150, 96 }, "SmoothPlastic")
			part("Tray", 1.4, 0.1, 1, 1.2, 3.18, 0.7, { 200, 60, 50 }, "SmoothPlastic")
			part("Cup", 0.45, 0.8, 0.45, 1.5, 3.6, 0.7, white, "SmoothPlastic")
			part("Pack", 0.6, 0.7, 0.4, 0.9, 3.55, 0.7, { 196, 150, 96 }, "Cardboard")
		end
	elseif shape == "fuelBay" then
		-- Baia de abastecimento: piso de concreto claro, faixas amarelas nas
		-- laterais, entrada marcada e seta até a bomba.
		part("Slab", W - 0.1, h, D - 0.1, 0, h / 2, 0, c, "Concrete")
		for _, sx in { -1, 1 } do
			part(
				`Line{sx}`,
				0.4,
				0.05,
				D - 0.6,
				sx * (W / 2 - 0.35),
				h + 0.02,
				0,
				{ 250, 205, 50 },
				"SmoothPlastic"
			)
		end
		part(
			"Entry",
			W - 1.2,
			0.05,
			0.5,
			0,
			h + 0.02,
			-D / 2 + 0.5,
			{ 250, 205, 50 },
			"SmoothPlastic"
		)
		part("Shaft", 0.6, 0.05, 5, 0, h + 0.02, -3, { 250, 250, 250 }, "SmoothPlastic")
		for _, sx in { -1, 1 } do
			part("Head", 0.6, 0.05, 2.4, 0, 0, 0, { 250, 250, 250 }, "SmoothPlastic").CFrame = base
				* rbx.CFrame.new(sx * 0.75, h + 0.02, -0.9)
				* rbx.CFrame.Angles(0, -sx * math.pi / 4, 0)
		end
		part("Stop", W - 3, 0.5, 0.6, 0, h + 0.25, D / 2 - 1, { 250, 205, 50 }, "Concrete")
	elseif shape == "washBay" then
		-- Lavagem automática: piso molhado com ralo, arco azul com três escovas
		-- (o FuelController gira "Brush*" e liga o jato) e luz de espera.
		local blue = { 40, 120, 210 }
		part("Slab", W - 0.1, h, D - 0.1, 0, h / 2, 0, c, "Concrete")
		part("Wet", W - 2, 0.05, D - 4, 0, h + 0.02, 0.5, { 120, 130, 145 }, "SmoothPlastic")
		part("Drain", W - 4, 0.06, 0.6, 0, h + 0.05, 1, { 60, 64, 72 }, "DiamondPlate")
		for _, sx in { -1, 1 } do
			part(
				"Curb",
				0.5,
				0.5,
				D - 1,
				sx * (W / 2 - 0.3),
				h + 0.25,
				0,
				{ 250, 205, 50 },
				"Concrete"
			)
			for _, z in { -3, 5 } do
				part("Post", 0.8, 9, 0.8, sx * (W / 2 - 0.5), 4.7, z, blue, "Metal")
			end
			part("Side", 0.3, 2, 7.4, sx * (W / 2 - 0.5), 8.2, 1, { 245, 246, 250 }, "Metal")
			part("Axle", 0.3, 7.6, 0.3, sx * 4.3, 5, 1, { 120, 124, 134 }, "Metal")
			part(`BrushV{sx}`, 1.9, 6, 1.9, sx * 4.3, 3.6, 1, { 60, 160, 235 }, "Fabric")
			part(`BrushW{sx}`, 1.5, 6.02, 1.5, sx * 4.3, 3.6, 1, { 235, 70, 80 }, "Fabric").CFrame = base
				* rbx.CFrame.new(sx * 4.3, 3.6, 1)
				* rbx.CFrame.Angles(0, math.pi / 4, 0)
		end
		part("Roof", W - 0.4, 0.5, 9, 0, 9.3, 1, blue, "Metal")
		part("BrushH", 6, 1.5, 1.5, 0, 7.6, -1.6, { 60, 160, 235 }, "Fabric")
		part("Jet", 6.4, 0.3, 0.3, 0, 8.7, 3, { 200, 206, 214 }, "Metal")
		part("Sign", 6, 1.5, 0.3, 0, 10.2, -3.2, { 245, 246, 250 }, "SmoothPlastic")
		for k = -1, 1 do
			part("Drop", 0.7, 0.7, 0.2, 0, 0, 0, { 60, 160, 235 }, "Neon").CFrame = base
				* rbx.CFrame.new(k * 1.6, 10.2, -3.4)
				* rbx.CFrame.Angles(0, 0, math.pi / 4)
		end
		part("Stop", W - 5, 0.5, 0.6, 0, h + 0.25, D / 2 - 1, { 250, 205, 50 }, "Concrete")
	elseif shape == "airPump" then
		-- Calibrador: coluna com visor, mostrador de pressão e mangueira enrolada.
		local cyl = { Shape = rbx.Enum.PartType.Cylinder }
		part("Base", 2, 0.3, 1.8, 0, 0.15, 0, { 150, 150, 150 }, "Concrete")
		part("Body", 1.4, h - 1.2, 1, 0, (h - 1.2) / 2 + 0.3, 0, c, "Metal")
		part("Cap", 1.6, 0.3, 1.2, 0, h - 0.75, 0, { 245, 246, 250 }, "Metal")
		part("Screen", 1, 0.5, 0.06, 0, h - 1.5, 0.52, { 120, 230, 160 }, "Neon")
		for _, reel in { { 1.5, 0.3, { 30, 30, 32 } }, { 0.7, 0.4, { 250, 205, 50 } } } do
			part("Reel", reel[2], reel[1], reel[1], 0, 0, 0, reel[3], "Rubber", cyl).CFrame = base
				* rbx.CFrame.new(0, 2.3, 0.6)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		part("Hose", 0.15, 1.6, 0.15, 0.8, 1.4, 0.55, { 30, 30, 32 }, "Rubber")
		part("Nozzle", 0.2, 0.5, 0.2, 0.8, 2.4, 0.55, { 200, 206, 214 }, "Metal")
	elseif shape == "carVacuum" then
		-- Aspirador: tambor com domo, braço alto e mangueira com bocal.
		local cyl = { Shape = rbx.Enum.PartType.Cylinder }
		local up = rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Base", 2.4, 0.3, 2.2, 0, 0.15, 0, { 150, 150, 150 }, "Concrete")
		part("Drum", 2.6, 1.7, 1.7, 0, 0, 0, c, "Metal", cyl).CFrame = base
			* rbx.CFrame.new(0, 1.6, 0)
			* up
		part("Band", 0.3, 1.8, 1.8, 0, 0, 0, { 245, 246, 250 }, "Metal", cyl).CFrame = base
			* rbx.CFrame.new(0, 2.3, 0)
			* up
		part("Dome", 0.6, 1.5, 1.5, 0, 0, 0, { 60, 64, 74 }, "Metal", cyl).CFrame = base
			* rbx.CFrame.new(0, 3.2, 0)
			* up
		part("Coin", 0.9, 1.1, 0.3, 0, 1.6, 0.85, { 32, 36, 48 }, "Metal")
		part("Screen", 0.6, 0.4, 0.06, 0, 1.8, 1.02, { 120, 230, 160 }, "Neon")
		part("Mast", 0.22, h - 3.4, 0.22, 0, (h + 3.4) / 2, 0, { 200, 206, 214 }, "Metal")
		part("Arm", 1.2, 0.22, 0.22, 0.5, h - 0.1, 0, { 200, 206, 214 }, "Metal")
		part("Hose", 0.26, h - 2.4, 0.26, 1.05, (h + 2.2) / 2, 0, { 30, 30, 32 }, "Rubber")
		part("Nozzle", 0.4, 0.9, 0.5, 1.05, 1.9, 0, { 240, 205, 60 }, "SmoothPlastic")
	elseif shape == "convenienceSign" then
		-- Placa de conveniência: poste com caixa de luz dos dois lados, copo de
		-- café e sacola em relevo (sem texto, vale em qualquer idioma).
		part("Base", 1.8, 0.5, 1.8, 0, 0.25, 0, { 110, 114, 124 }, "Concrete")
		part("Pole", 0.5, h - 4, 0.5, 0, (h - 4) / 2 + 0.3, 0, { 205, 208, 214 }, "Metal")
		part("Box", 3.8, 3.6, 0.7, 0, h - 1.9, 0, c, "SmoothPlastic")
		part("Light", 3.4, 3.2, 0.78, 0, h - 1.9, 0, { 250, 250, 245 }, "Neon")
		for _, s in { -1, 1 } do
			local z = s * 0.44
			part("Cup", 0.9, 1.2, 0.14, -0.8, h - 2.2, z, { 120, 72, 40 }, "SmoothPlastic")
			part("CupLid", 1.1, 0.22, 0.16, -0.8, h - 1.5, z, { 60, 40, 28 }, "SmoothPlastic")
			part("CupBand", 0.92, 0.4, 0.16, -0.8, h - 2.25, z, { 250, 205, 50 }, "SmoothPlastic")
			part("Bag", 1.1, 1.3, 0.14, 0.8, h - 2.15, z, c, "SmoothPlastic")
			part("HandleL", 0.12, 0.6, 0.14, 0.5, h - 1.2, z, c, "SmoothPlastic")
			part("HandleR", 0.12, 0.6, 0.14, 1.1, h - 1.2, z, c, "SmoothPlastic")
			part("HandleT", 0.72, 0.12, 0.14, 0.8, h - 0.9, z, c, "SmoothPlastic")
		end
		part("Stripe", 3.8, 0.25, 0.8, 0, h - 3.6, 0, { 250, 205, 50 }, "SmoothPlastic")
	elseif shape == "fuelCanopy" then
		-- Cobertura do posto: laje clara com testeira colorida, pilares nos
		-- cantos e luminárias embaixo, que acendem à noite.
		local top = ((opts and opts.floorHeight) or 12) - 0.9
		local function air(...): any
			local p = part(...)
			p.CanCollide = false
			return p
		end
		air("Roof", W - 0.2, 0.5, D - 0.2, 0, top, 0, { 245, 246, 250 }, "Metal")
		for _, s in { -1, 1 } do
			air("FasciaZ", W, 1.1, 0.3, 0, top + 0.1, s * (D / 2 - 0.15), c, "SmoothPlastic")
			air("FasciaX", 0.3, 1.1, D, s * (W / 2 - 0.15), top + 0.1, 0, c, "SmoothPlastic")
			air("StripeZ", W, 0.2, 0.34, 0, top - 0.3, s * (D / 2 - 0.15), { 250, 205, 50 }, "Neon")
			air(
				"Pillar",
				0.7,
				top,
				0.7,
				s * (W / 2 - 0.5),
				top / 2,
				D / 2 - 0.6,
				{ 205, 208, 214 },
				"Metal"
			)
			air(
				"Foot",
				1.1,
				0.8,
				1.1,
				s * (W / 2 - 0.6),
				0.4,
				D / 2 - 0.6,
				{ 250, 205, 50 },
				"Concrete"
			)
			for _, z in { -5, 3 } do
				local lamp = air(
					"Lamp",
					3,
					0.15,
					1.4,
					s * W / 4,
					top - 0.32,
					z,
					{ 255, 250, 235 },
					"SmoothPlastic"
				)
				lamp:SetAttribute("NightGlow", true)
				local light = rbx.Instance.new("SurfaceLight")
				light.Face = rbx.Enum.NormalId.Bottom
				light.Range = 16
				light.Angle = 110
				light.Brightness = 1
				light.Shadows = false
				light.Enabled = false
				light:SetAttribute("Night", true)
				light.Parent = lamp
			end
		end
	elseif shape == "priceTotem" then
		-- Totem de preços: três linhas (gota, raio e carro) com o valor de
		-- Config/Fuel, acesas à noite.
		part("Base", W - 0.6, 0.5, D - 1, 0, 0.25, 0, { 110, 114, 124 }, "Concrete")
		part("Body", W - 0.9, h - 0.5, 0.9, 0, h / 2 + 0.25, 0, { 32, 36, 48 }, "Metal")
		part("Top", W - 0.5, 1.6, 1.1, 0, h - 0.8, 0, c, "SmoothPlastic")
		part("TopBand", W - 0.5, 0.25, 1.14, 0, h - 1.8, 0, { 250, 205, 50 }, "SmoothPlastic")
		local rows = {
			{ `{"$"}{Fuel.PRICE}/L`, { 255, 150, 40 } },
			{ `{"$"}{Fuel.SERVICES.ev.price}/kWh`, { 76, 201, 122 } },
			{ `{"$"}{Fuel.SERVICES.wash.price}`, { 60, 160, 235 } },
		}
		for n, row in rows do
			local y = h - 1.3 - n * 2.3
			local board = part("Row", W - 1.2, 1.9, 1, 0, y, 0, { 16, 18, 26 }, "SmoothPlastic")
			part("Mark", 0.45, 0.45, 1.06, -1.05, 0, 0, row[2], "Neon").CFrame = base
				* rbx.CFrame.new(-1.05, y, 0)
				* rbx.CFrame.Angles(0, 0, if n == 1 then math.pi / 4 else 0)
			local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
			if UDim2 and Vector2 then
				for _, face in { "Back", "Front" } do
					local gui = rbx.Instance.new("SurfaceGui")
					gui.Name = "Price"
					gui.Face = rbx.Enum.NormalId[face]
					gui.CanvasSize = Vector2.new(280, 190)
					gui.LightInfluence = 0
					local label = rbx.Instance.new("TextLabel")
					label.BackgroundTransparency = 1
					label.Size = UDim2.fromScale(0.72, 0.7)
					label.Position = UDim2.fromScale(if face == "Back" then 0.26 else 0.02, 0.15)
					label.TextScaled = true
					label.Font = rbx.Enum.Font.GothamBold
					label.TextColor3 = rbx.Color3.fromRGB(255, 255, 255)
					label.Text = row[1]
					label.Parent = gui
					gui.Parent = board
				end
			end
		end
	elseif shape == "fuelTank" then
		-- Tanque de combustível: cilindro branco deitado sobre berços, dentro
		-- de uma bacia de contenção, com faixa, tampa, respiro e medidor. A
		-- cor da faixa diz o combustível.
		local stripe = if item.id == "ethanol_tank"
			then { 60, 170, 90 }
			elseif item.id == "diesel_tank" then { 50, 90, 180 }
			else { 210, 40, 40 }
		part("Basin", W - 0.2, 0.4, D - 0.2, 0, 0.2, 0, { 150, 150, 155 }, "Concrete")
		for _, sz in { -1, 1 } do
			part(
				"Wall",
				W - 0.2,
				0.5,
				0.3,
				0,
				0.6,
				sz * (D / 2 - 0.25),
				{ 250, 205, 50 },
				"Concrete"
			)
		end
		for _, sx in { -1, 1 } do
			part(
				"Side",
				0.3,
				0.5,
				D - 0.2,
				sx * (W / 2 - 0.25),
				0.6,
				0,
				{ 250, 205, 50 },
				"Concrete"
			)
			part("Cradle", 0.8, 1.2, 3.6, sx * 3, 1, 0, { 90, 94, 104 }, "Metal")
		end
		local cyl = { Shape = rbx.Enum.PartType.Cylinder }
		local y = 3.6
		part("Tank", W - 2, 4.6, 4.6, 0, y, 0, c, "Metal", cyl)
		for _, sx in { -1, 1 } do
			part("Cap", 0.5, 4, 4, sx * (W / 2 - 0.9), y, 0, { 205, 208, 214 }, "Metal", cyl)
			part("Ring", 0.3, 4.72, 4.72, sx * 2.6, y, 0, { 120, 124, 134 }, "Metal", cyl)
		end
		part("Stripe", 2.4, 4.66, 4.66, 0, y, 0, stripe, "SmoothPlastic", cyl)
		part("Hatch", 1.2, 0.4, 1.2, -1.9, y + 2.4, 0, { 90, 94, 104 }, "Metal")
		part("Vent", 0.25, 1.6, 0.25, 3.6, y + 2.9, 0, { 90, 94, 104 }, "Metal")
		part("VentHat", 0.6, 0.2, 0.6, 3.6, y + 3.7, 0, { 60, 60, 65 }, "Metal")
		part("GaugePole", 0.2, 1.6, 0.2, -4, 1.6, D / 2 - 0.9, { 90, 94, 104 }, "Metal")
		part("Gauge", 1, 1, 0.3, -4, 2.7, D / 2 - 0.9, { 250, 250, 245 }, "SmoothPlastic")
		part("GaugeFill", 0.3, 0.6, 0.06, -4, 2.6, D / 2 - 0.72, { 76, 201, 122 }, "Neon")
		part("Pipe", 0.3, 0.3, 2, 1.6, 1.2, D / 2 - 1.4, { 120, 124, 134 }, "Metal")
	elseif shape == "tankerTruck" then
		-- Caminhão-tanque do fornecedor (só visual, sem entrada no catálogo).
		local cyl = { Shape = rbx.Enum.PartType.Cylinder }
		local function wheel(x: number, z: number)
			part("Wheel", 0.9, 2.6, 2.6, x, 1.3, z, { 28, 28, 30 }, "Rubber", cyl)
			part("Hub", 1, 1.2, 1.2, x, 1.3, z, { 170, 174, 182 }, "Metal", cyl)
		end
		for _, sx in { -1, 1 } do
			for _, z in { D / 2 - 3.2, -D / 2 + 3, -D / 2 + 6 } do
				wheel(sx * 2.9, z)
			end
			part("Lamp", 1, 0.6, 0.2, sx * 2.1, 2.4, D / 2 + 0.05, { 255, 244, 214 }, "Neon")
			part("Tail", 0.7, 0.5, 0.2, sx * 2.4, 2.2, -D / 2, { 220, 40, 40 }, "Neon")
			part("Mirror", 0.2, 1, 0.5, sx * 3.5, 5, D / 2 - 1.2, { 40, 42, 50 }, "SmoothPlastic")
		end
		part("Chassis", 4.4, 0.7, D - 1, 0, 2, 0, { 50, 52, 60 }, "Metal")
		part("Cab", 6.2, 4.8, 5, 0, 4.1, D / 2 - 2.5, c, "SmoothPlastic")
		part("Bumper", 6.4, 0.8, 0.5, 0, 1.6, D / 2, { 60, 62, 70 }, "Metal")
		part("Windshield", 5.4, 1.9, 0.12, 0, 5.2, D / 2 + 0.03, { 60, 84, 110 }, "Glass")
		part("Windows", 6.26, 1.5, 2.2, 0, 5.2, D / 2 - 1.9, { 60, 84, 110 }, "Glass")
		-- O tanque deita no comprimento do caminhão.
		local function along(name: string, len: number, dia: number, z: number, col: { number })
			part(name, len, dia, dia, 0, 0, 0, col, "Metal", cyl).CFrame = base
				* rbx.CFrame.new(0, 5, z)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		local mid = -2.9
		along("Tank", D - 7.4, 5.4, mid, { 236, 238, 242 })
		along("Stripe", 2.4, 5.46, mid, c)
		for _, z in { -5.6, 5.6 } do
			along("Ring", 0.3, 5.5, mid + z, { 130, 134, 144 })
		end
		part("Walkway", 1.4, 0.2, D - 9, 0, 7.75, mid, { 90, 94, 104 }, "Metal")
		for _, z in { -4, 0, 4 } do
			part("Hatch", 1.2, 0.35, 1.2, 0, 8, mid + z, { 60, 62, 70 }, "Metal")
		end
	elseif shape == "gasPump" then
		-- Bomba de gasolina retrô: base, corpo colorido, mostrador branco,
		-- coldre com bico, mangueira e globo no topo que acende à noite.
		part("Base", 2.4, 0.3, 1.8, 0, 0.15, 0, { 150, 150, 150 }, "Concrete")
		part("Body", 1.6, 3.6, 1, 0, 2.1, 0, c, "Metal")
		part("Dial", 1.2, 0.8, 0.06, 0, 3.2, 0.53, { 250, 250, 245 }, "SmoothPlastic")
		part("DialHand", 0.06, 0.5, 0.04, 0, 0, 0, { 30, 30, 35 }, "Metal").CFrame = base
			* rbx.CFrame.new(0, 3.2, 0.57)
			* rbx.CFrame.Angles(0, 0, 0.6)
		part("Trim", 1.7, 0.2, 1.1, 0, 3.95, 0, { 230, 230, 235 }, "Metal")
		part("Holster", 0.3, 0.6, 0.4, 0.95, 2.4, 0, { 60, 60, 65 }, "Metal")
		part("Nozzle", 0.2, 0.2, 0.6, 1.0, 2.75, 0.3, { 60, 60, 65 }, "Metal")
		part("HoseA", 0.15, 1.2, 0.15, 0.95, 1.5, 0.15, { 30, 30, 32 }, "Rubber")
		part("HoseB", 0.15, 0.15, 0.6, 0.95, 0.95, -0.1, { 30, 30, 32 }, "Rubber")
		local globe = part("Globe", 1.1, 1.1, 1.1, 0, 4.6, 0, { 250, 250, 245 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
		globe:SetAttribute("NightGlow", true)
		part("GlobeBand", 0.3, 1.14, 1.14, 0, 0, 0, c, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 4.6, 0)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		local light = rbx.Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 1.4
		light.Color = rbx.Color3.fromRGB(255, 240, 220)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = globe
	elseif shape == "igloo" then
		-- Iglu: neve no chão, cúpula em anéis de gelo, túnel de entrada na
		-- frente com luz azulada e um pinguim ao lado.
		local function vcyl(
			name: string,
			hh: number,
			dia: number,
			y: number,
			z: number,
			col: { number }
		)
			part(name, hh, dia, dia, 0, 0, 0, col, "Ice", { Shape = rbx.Enum.PartType.Cylinder }).CFrame = base
				* rbx.CFrame.new(0, y, z)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		vcyl("Snow", 0.2, D - 0.4, 0.1, 0, { 245, 248, 255 })
		local tiers = { { 6, 1 }, { 5.4, 0.9 }, { 4.4, 0.8 }, { 3, 0.7 }, { 1.4, 0.4 } }
		local y = 0.2
		for k, t in tiers do
			vcyl(
				`Dome{k}`,
				t[2],
				t[1],
				y + t[2] / 2,
				-0.6,
				if k % 2 == 0 then { 220, 235, 250 } else c
			)
			y += t[2]
		end
		part("Tunnel", 1.8, 2.2, 2.2, 0, 0, 0, c, "Ice", { Shape = rbx.Enum.PartType.Cylinder }).CFrame = base
			* rbx.CFrame.new(0, 1.3, 2.7)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		part("Door", 0.08, 1.4, 1.4, 0, 0, 0, { 40, 50, 70 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 1.15, 3.62)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		local lamp = part(
			"IceLamp",
			0.6,
			0.6,
			0.6,
			1.4,
			0.5,
			3.1,
			{ 160, 210, 255 },
			"SmoothPlastic",
			{
				Shape = rbx.Enum.PartType.Ball,
			}
		)
		lamp:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 1.4
		light.Color = rbx.Color3.fromRGB(160, 210, 255)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = lamp
		part("PenguinBody", 0.9, 0.9, 0.9, -2.4, 0.65, 2.6, { 30, 30, 40 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
		part("PenguinBelly", 0.6, 0.6, 0.6, -2.4, 0.6, 2.85, { 248, 248, 244 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
		part("PenguinHead", 0.55, 0.55, 0.55, -2.4, 1.3, 2.6, { 30, 30, 40 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
		part("PenguinBeak", 0.15, 0.12, 0.3, -2.4, 1.28, 2.95, { 250, 160, 40 }, "SmoothPlastic")
	elseif shape == "lollipopTrees" then
		-- Pirulitos gigantes: três pirulitos de alturas diferentes num
		-- canteiro, com anéis coloridos virados para a frente.
		part("Bed", W - 0.6, 0.5, D - 1.2, 0, 0.25, 0, { 250, 220, 235 }, "SmoothPlastic")
		local pops = {
			{ -1, 3.6, 1.8, c, { 250, 210, 60 } },
			{ 0.4, 5, 2.2, { 80, 170, 240 }, { 250, 250, 245 } },
			{ 1.2, 4.2, 1.6, { 120, 210, 90 }, { 240, 90, 150 } },
		}
		for k, pp in pops do
			local x, hh, dia = pp[1], pp[2], pp[3]
			part(
				`Stick{k}`,
				0.2,
				hh - 0.5,
				0.2,
				x,
				0.5 + (hh - 0.5) / 2,
				-0.2 + k * 0.15,
				{ 250, 250, 245 },
				"SmoothPlastic"
			)
			for r, ring in
				{ { dia, pp[4] }, { dia * 0.66, { 250, 250, 245 } }, { dia * 0.36, pp[5] } }
			do
				part(
					`Candy{k}_{r}`,
					0.4 + r * 0.03,
					ring[1],
					ring[1],
					0,
					0,
					0,
					ring[2],
					"SmoothPlastic",
					{
						Shape = rbx.Enum.PartType.Cylinder,
					}
				).CFrame = base
					* rbx.CFrame.new(x, hh + dia * 0.35, -0.2 + k * 0.15)
					* rbx.CFrame.Angles(0, math.pi / 2, 0)
			end
		end
	elseif shape == "windsockPole" then
		-- Biruta: poste com farol vermelho no alto e biruta listrada de
		-- quatro gomos, levemente caída.
		part("Base", 1.4, 0.4, 1.4, -(W / 2 - 1.2), 0.2, 0, { 150, 150, 150 }, "Concrete")
		local px = -(W / 2 - 1.2)
		part("Pole", 0.3, 8, 0.3, px, 4.4, 0, { 200, 200, 205 }, "Metal")
		local beacon = part("Beacon", 0.6, 0.6, 0.6, px, 8.7, 0, { 255, 60, 50 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Ball,
		})
		beacon:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 1.4
		light.Color = rbx.Color3.fromRGB(255, 80, 60)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = beacon
		local sock = base * rbx.CFrame.new(px + 0.2, 7.6, 0) * rbx.CFrame.Angles(0, 0, -0.12)
		part("Hoop", 0.15, 1.3, 1.3, 0, 0, 0, { 60, 60, 65 }, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame =
			sock
		for k = 0, 3 do
			local dia = 1.2 - k * 0.15
			part(
				`Sock{k}`,
				0.9,
				dia,
				dia,
				0,
				0,
				0,
				if k % 2 == 0 then c else { 250, 250, 245 },
				"Fabric",
				{
					Shape = rbx.Enum.PartType.Cylinder,
				}
			).CFrame = sock
				* rbx.CFrame.new(0.5 + k * 0.9, 0, 0)
		end
		animate("^Hoop$", V3(px, 7.6, 0), V3(0, 1, 0), "swing", 0.6, 0.35)
		animate("^Sock", V3(px, 7.6, 0), V3(0, 1, 0), "swing", 0.6, 0.35)
	elseif shape == "giantChair" then
		-- Cadeira gigante para fotos: quatro pernas, assento com almofada e
		-- encosto de dois montantes e três ripas.
		local wood = { 170, 125, 80 }
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part("Leg", 0.6, 3.75, 0.6, sx * 2.1, 1.875, sz * 2.1, wood, "WoodPlanks")
			end
			part("BackPost", 0.6, 6, 0.6, sx * 2.1, 7, -2.1, wood, "WoodPlanks")
		end
		part("Seat", 5, 0.5, 5, 0, 4, 0, wood, "WoodPlanks")
		part("Cushion", 4.4, 0.4, 4.4, 0, 4.45, 0.1, c, "Fabric")
		for k, y in { 6.2, 7.7, 9.2 } do
			part(`Slat{k}`, 3.8, 0.7, 0.3, 0, y, -2.1, wood, "WoodPlanks")
		end
	elseif shape == "rockingHorse" then
		-- Cavalinho de balanço gigante, de perfil: balanços em arco, pernas,
		-- corpo, pescoço, cabeça com orelhas, crina, rabo, sela e pegador.
		local body = { 240, 235, 225 }
		local maneCol = { 70, 50, 40 }
		local wood = { 150, 105, 65 }
		local rr, cy = 6.2, 6.5
		local half = 0.157
		for _, sz in { -0.6, 0.6 } do
			for i = -1, 1 do
				part(
					"Rocker",
					2 * rr * math.sin(half) + 0.1,
					0.25,
					0.3,
					0,
					0,
					0,
					wood,
					"WoodPlanks"
				).CFrame = base
					* rbx.CFrame.new(0, cy, sz)
					* rbx.CFrame.Angles(0, 0, -math.pi / 2 + i * 2 * half)
					* rbx.CFrame.new(rr * math.cos(half), 0, 0)
					* rbx.CFrame.Angles(0, 0, math.pi / 2)
			end
			for _, lx in { -1.1, 1.1 } do
				part("HorseLeg", 0.3, 1.8, 0.3, lx, 1.3, sz * 0.75, body, "SmoothPlastic")
			end
		end
		part("Body", 3, 1.3, 1.2, 0, 2.8, 0, body, "SmoothPlastic")
		part("Saddle", 1.2, 0.2, 1.3, -0.1, 3.55, 0, c, "Fabric")
		part("Neck", 0.8, 1.7, 0.8, 0, 0, 0, body, "SmoothPlastic").CFrame = base
			* rbx.CFrame.new(1.55, 3.95, 0)
			* rbx.CFrame.Angles(0, 0, -0.45)
		part("Mane", 0.25, 1.7, 0.3, 0, 0, 0, maneCol, "Fabric").CFrame = base
			* rbx.CFrame.new(1.2, 4.1, 0)
			* rbx.CFrame.Angles(0, 0, -0.45)
		part("Head", 1.4, 0.75, 0.75, 0, 0, 0, body, "SmoothPlastic").CFrame = base
			* rbx.CFrame.new(2.25, 4.7, 0)
			* rbx.CFrame.Angles(0, 0, -0.3)
		for _, sz in { -0.2, 0.2 } do
			part("Ear", 0.2, 0.4, 0.15, 1.85, 5.2, sz, body, "SmoothPlastic")
			part("Eye", 0.15, 0.15, 0.05, 2.3, 4.85, sz * 1.95, { 20, 20, 25 }, "SmoothPlastic")
		end
		part("Handle", 0.15, 0.15, 1.4, 1.9, 4.75, 0, maneCol, "Metal")
		part("Tail", 0.3, 1.2, 0.3, 0, 0, 0, maneCol, "Fabric").CFrame = base
			* rbx.CFrame.new(-1.75, 2.9, 0)
			* rbx.CFrame.Angles(0, 0, 0.6)
		animate(".", V3(0, cy, 0), V3(0, 0, 1), "swing", 1.4, 0.07)
	elseif shape == "lanternTree" then
		-- Árvore das lanternas: tronco, copa, dois galhos em cruz e seis
		-- lanternas penduradas que acendem à noite.
		part("Grass", 0.2, D - 0.6, D - 0.6, 0, 0, 0, { 90, 150, 70 }, "Grass", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 0.1, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("Trunk", 6.6, 1.2, 1.2, 0, 0, 0, { 110, 80, 55 }, "Wood", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 3.4, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("ArmX", 6, 0.35, 0.35, 0, 5.8, 0, { 110, 80, 55 }, "Wood")
		part("ArmZ", 0.35, 0.35, 5.6, 0, 5.6, 0, { 110, 80, 55 }, "Wood")
		for k, lf in { { 0, 8.2, 0, 4.2 }, { -1.6, 7.4, 0.6, 3.2 }, { 1.5, 7.5, -0.6, 3.2 } } do
			part(`Leaves{k}`, lf[4], lf[4], lf[4], lf[1], lf[2], lf[3], { 80, 155, 70 }, "Grass", {
				Shape = rbx.Enum.PartType.Ball,
			})
		end
		local spots = {
			{ -2.7, 5.8, 0 },
			{ -1.6, 5.8, 0 },
			{ 1.6, 5.8, 0 },
			{ 2.7, 5.8, 0 },
			{ 0, 5.6, 2.5 },
			{ 0, 5.6, -2.5 },
		}
		local cols = {
			{ 255, 180, 80 },
			{ 255, 120, 90 },
			{ 255, 210, 110 },
			{ 255, 150, 70 },
			{ 255, 200, 120 },
			{ 255, 130, 100 },
		}
		for k, sp in spots do
			part(`String{k}`, 0.06, 0.6, 0.06, sp[1], sp[2] - 0.45, sp[3], { 60, 60, 60 }, "Metal")
			local lant = part(
				`Lantern{k}`,
				0.6,
				0.8,
				0.6,
				sp[1],
				sp[2] - 1.15,
				sp[3],
				cols[k],
				"SmoothPlastic"
			)
			lant:SetAttribute("NightGlow", true)
		end
		local light = rbx.Instance.new("PointLight")
		light.Range = 16
		light.Brightness = 1.6
		light.Color = rbx.Color3.fromRGB(255, 190, 110)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = part(
			"LightCore",
			0.2,
			0.2,
			0.2,
			0,
			4.4,
			1,
			{ 255, 200, 120 },
			"SmoothPlastic",
			{
				Transparency = 1,
			}
		)
	elseif shape == "cannonDisplay" then
		-- Canhão de exposição: laje de pedra, carreta com rodas, cano
		-- inclinado com boca e cascavel, e pirâmide de balas.
		part("Slab", W - 1, 0.25, D - 0.8, 0, 0.125, 0, { 150, 150, 150 }, "Concrete")
		local wood = { 120, 85, 55 }
		for _, sz in { -0.55, 0.55 } do
			part("Cheek", 2.4, 1.1, 0.25, 0.2, 1.15, sz, wood, "WoodPlanks")
		end
		part("Axle", 0.3, 0.3, 2, 0.5, 0.85, 0, { 60, 60, 65 }, "Metal")
		for _, sz in { -0.95, 0.95 } do
			part("Wheel", 0.25, 1.5, 1.5, 0, 0, 0, wood, "WoodPlanks", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(0.5, 1, sz)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
			part("Hub", 0.3, 0.4, 0.4, 0, 0, 0, { 60, 60, 65 }, "Metal", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(0.5, 1, sz * 1.08)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
		end
		part("Trail", 1.6, 0.4, 0.6, -1.6, 0.6, 0, wood, "WoodPlanks")
		local barrel = base * rbx.CFrame.new(0.5, 1.85, 0) * rbx.CFrame.Angles(0, 0, 0.15)
		part("Barrel", 3.6, 0.8, 0.8, 0, 0, 0, c, "Metal", { Shape = rbx.Enum.PartType.Cylinder }).CFrame =
			barrel
		part("Muzzle", 0.3, 1, 1, 0, 0, 0, c, "Metal", { Shape = rbx.Enum.PartType.Cylinder }).CFrame = barrel
			* rbx.CFrame.new(1.75, 0, 0)
		part("Breech", 0.4, 1, 1, 0, 0, 0, c, "Metal", { Shape = rbx.Enum.PartType.Cylinder }).CFrame = barrel
			* rbx.CFrame.new(-1.6, 0, 0)
		part("Cascabel", 0.45, 0.45, 0.45, 0, 0, 0, c, "Metal", { Shape = rbx.Enum.PartType.Ball }).CFrame = barrel
			* rbx.CFrame.new(-2, 0, 0)
		local balls =
			{ { -2.9, 0.6, 0.9 }, { -2.2, 0.6, 0.9 }, { -2.55, 0.6, 1.5 }, { -2.55, 1.15, 1.1 } }
		for k, b in balls do
			part(`Ball{k}`, 0.7, 0.7, 0.7, b[1], b[2], b[3] - 0.4, { 40, 40, 45 }, "Metal", {
				Shape = rbx.Enum.PartType.Ball,
			})
		end
	elseif shape == "miniLocomotive" then
		-- Locomotiva decorativa: trilhos e dormentes, chassi, caldeira com
		-- frente escura, chaminé, domo dourado, cabine com janelas, seis
		-- rodas vermelhas, limpa-trilhos e farol aceso à noite.
		for _, sz in { -0.7, 0.7 } do
			part("Rail", W - 1, 0.15, 0.15, 0, 0.35, sz, { 120, 120, 125 }, "Metal")
		end
		for k = -2, 2 do
			part(`Sleeper{k}`, 0.4, 0.2, 2.2, k * 2.4, 0.18, 0, { 100, 75, 50 }, "WoodPlanks")
		end
		part("Frame", 8, 0.4, 1.8, 0.4, 1.4, 0, { 40, 40, 45 }, "Metal")
		part("Boiler", 4.6, 1.8, 1.8, 0, 0, 0, c, "Metal", { Shape = rbx.Enum.PartType.Cylinder }).CFrame = base
			* rbx.CFrame.new(1.6, 2.5, 0)
		part("Smokebox", 0.6, 1.85, 1.85, 0, 0, 0, { 40, 40, 45 }, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(4.1, 2.5, 0)
		part("Chimney", 1.2, 0.6, 0.6, 0, 0, 0, { 40, 40, 45 }, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(3.5, 3.9, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("ChimneyCap", 0.3, 0.9, 0.9, 0, 0, 0, { 40, 40, 45 }, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(3.5, 4.6, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part(
			"Dome",
			0.9,
			0.9,
			0.9,
			1.9,
			3.4,
			0,
			{ 220, 180, 70 },
			"Metal",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part("Cab", 2.4, 2.6, 2, -2, 2.9, 0, shade(c, 0.8), "Metal")
		part("CabRoof", 2.8, 0.25, 2.3, -2, 4.3, 0, { 40, 40, 45 }, "Metal")
		for _, sz in { -1, 1 } do
			part("CabWindow", 1, 0.8, 0.06, -2, 3.5, sz * 1.02, { 60, 90, 120 }, "Glass")
			for k, x in { -2, 0.2, 2.2 } do
				part(`Wheel{k}`, 0.25, 1.2, 1.2, 0, 0, 0, { 200, 40, 40 }, "Metal", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = base
					* rbx.CFrame.new(x, 1, sz * 0.95)
					* rbx.CFrame.Angles(0, math.pi / 2, 0)
			end
		end
		part("Cowcatcher", 0.8, 0.7, 1.8, 0, 0, 0, { 200, 40, 40 }, "Metal").CFrame = base
			* rbx.CFrame.new(4.65, 0.9, 0)
			* rbx.CFrame.Angles(0, 0, 0.5)
		local lamp =
			part("HeadLamp", 0.3, 0.6, 0.6, 4.5, 2.8, 0, { 255, 240, 180 }, "SmoothPlastic")
		lamp:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("SpotLight")
		light.Face = rbx.Enum.NormalId.Right
		light.Range = 16
		light.Brightness = 2
		light.Color = rbx.Color3.fromRGB(255, 240, 180)
		light.Enabled = false
		light:SetAttribute("Night", true)
		light.Parent = lamp
	elseif shape == "hayWagon" then
		-- Carroça de feno: caixa de madeira com laterais, quatro rodas com
		-- cubo, lança na frente, três fardos e um forcado encostado.
		local wood = { 150, 105, 65 }
		part("Bed", 7, 0.3, 3.6, -0.6, 1.9, -0.4, c, "WoodPlanks")
		for _, sz in { -1, 1 } do
			part("SideBoard", 7, 0.7, 0.2, -0.6, 2.4, -0.4 + sz * 1.8, c, "WoodPlanks")
		end
		for _, sx in { -1, 1 } do
			part("EndBoard", 0.2, 0.7, 3.6, -0.6 + sx * 3.5, 2.4, -0.4, c, "WoodPlanks")
			for _, sz in { -1, 1 } do
				part("Wheel", 0.3, 2, 2, 0, 0, 0, wood, "WoodPlanks", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = base
					* rbx.CFrame.new(-0.6 + sx * 2.5, 1, -0.4 + sz * 2.05)
					* rbx.CFrame.Angles(0, math.pi / 2, 0)
				part("Hub", 0.4, 0.5, 0.5, 0, 0, 0, { 60, 60, 65 }, "Metal", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = base
					* rbx.CFrame.new(-0.6 + sx * 2.5, 1, -0.4 + sz * 2.15)
					* rbx.CFrame.Angles(0, math.pi / 2, 0)
			end
		end
		part("Tongue", 2.6, 0.25, 0.25, 4.2, 1.2, -0.4, wood, "WoodPlanks")
		local hay = { 225, 195, 110 }
		part("Bale1", 2.6, 1.1, 1.4, -2, 2.6, -0.4, hay, "Grass")
		part("Bale2", 2.6, 1.1, 1.4, 0.8, 2.6, -0.4, shade(hay, 0.95), "Grass")
		part("Bale3", 2.6, 1.1, 1.4, -0.6, 3.7, -0.4, hay, "Grass")
		part("ForkHandle", 0.12, 3.2, 0.12, 0, 0, 0, wood, "Wood").CFrame = base
			* rbx.CFrame.new(-3.6, 1.7, 2.6)
			* rbx.CFrame.Angles(0, 0, -0.25)
		part("ForkHead", 0.7, 0.6, 0.1, 0, 0, 0, { 120, 120, 125 }, "Metal").CFrame = base
			* rbx.CFrame.new(-3.6, 1.7, 2.6)
			* rbx.CFrame.Angles(0, 0, -0.25)
			* rbx.CFrame.new(0, 1.8, 0)
	elseif shape == "restroom" then
		-- Banheiros acessíveis do shopping: duas portas na frente (+Z) com placas.
		local t = 0.4
		part("Floor", W - 0.2, 0.2, D - 0.2, 0, 0.1, 0, { 200, 205, 210 }, "Slate")
		part("BackWall", W - 0.2, h, t, 0, h / 2, -D / 2 + 0.3, c)
		for _, x in { -1, 1 } do
			part("SideWall", t, h, D - 0.6, x * (W / 2 - 0.3), h / 2, 0, c)
		end
		part("Divider", t, h, D - 1, 0, h / 2, -0.2, c)
		part("Roof", W, 0.4, D, 0, h + 0.2, 0, dark)
		local fz = D / 2 - 0.3
		part("Lintel", W - 0.2, h - 7.5, t, 0, 7.5 + (h - 7.5) / 2, fz, c)
		for _, x in { -1, 1 } do
			local cx = x * W / 4
			part("Jamb", 0.6, 7.5, t, x * (W / 2 - 0.6), 3.75, fz, c)
			part("Jamb", 0.6, 7.5, t, x * 0.5, 3.75, fz, c)
			part("Door", W / 2 - 2.2, 7, 0.2, cx, 3.6, fz, { 80, 110, 150 }, "SmoothPlastic")
			part("Knob", 0.2, 0.2, 0.2, cx + x * -0.8, 3.6, fz + 0.2, { 200, 200, 205 }, "Metal")
			part("Sign", 1.4, 1.4, 0.08, cx, 8.6, fz + 0.24, { 40, 90, 170 }, "SmoothPlastic")
			-- Figura simples (cabeça e corpo) em branco na placa.
			part("Icon", 0.3, 0.3, 0.05, cx, 9, fz + 0.3, { 250, 250, 250 }, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Ball,
			})
			part(
				"Icon",
				if x < 0 then 0.35 else 0.7,
				0.7,
				0.05,
				cx,
				8.4,
				fz + 0.3,
				{ 250, 250, 250 },
				"SmoothPlastic"
			)
		end
		part("Accessible", 1, 1, 0.08, 0, 8.6, fz + 0.24, { 30, 110, 200 }, "SmoothPlastic")
		part(
			"AccessibleIcon",
			0.5,
			0.5,
			0.05,
			0,
			8.6,
			fz + 0.3,
			{ 250, 250, 250 },
			"SmoothPlastic",
			{
				Shape = rbx.Enum.PartType.Cylinder,
			}
		).CFrame = base
			* rbx.CFrame.new(0, 8.6, fz + 0.3)
			* rbx.CFrame.Angles(0, math.rad(90), 0)
	elseif shape == "newspaperStand" then
		-- Caixa de jornais: vitrine e moedeiro voltados para +Z.
		local bw, bd = W - 1, D - 1.6
		local fz = bd / 2
		for _, x in { -1, 1 } do
			part("Leg", 0.25, 1.2, 0.25, x * (bw / 2 - 0.3), 0.6, 0, dark, "Metal")
		end
		part("Box", bw, 2.8, bd, 0, 2.6, 0, c, "Metal")
		part("Lid", bw + 0.15, 0.2, bd + 0.15, 0, 4.1, 0, dark, "Metal")
		part("Frame", bw - 0.3, 1.5, 0.08, 0, 2.95, fz + 0.04, dark, "Metal")
		part(
			"Magazine",
			bw - 0.8,
			1.1,
			0.05,
			-0.15,
			2.95,
			fz + 0.06,
			{ 245, 242, 230 },
			"SmoothPlastic"
		)
		part(
			"Headline",
			bw - 1.2,
			0.18,
			0.04,
			-0.15,
			3.3,
			fz + 0.09,
			{ 30, 30, 30 },
			"SmoothPlastic"
		)
		part("Photo", 0.6, 0.5, 0.04, -0.45, 2.8, fz + 0.09, { 120, 150, 180 }, "SmoothPlastic")
		part(
			"Window",
			bw - 0.5,
			1.3,
			0.05,
			0,
			2.95,
			fz + 0.12,
			{ 210, 230, 240 },
			"Glass",
			{ Transparency = 0.7 }
		)
		part("Slot", 0.3, 0.5, 0.08, bw / 2 - 0.3, 3, fz + 0.06, { 200, 200, 205 }, "Metal")
		part("Handle", 0.8, 0.12, 0.12, 0, 2.05, fz + 0.12, { 200, 200, 205 }, "Metal")
	elseif shape == "planterBox" then
		part("Box", W - 0.6, 1.6, D - 1.4, 0, 0.8, 0, c, "WoodPlanks")
		part("Rim", W - 0.3, 0.2, D - 1.1, 0, 1.7, 0, shade(c, 0.8), "WoodPlanks")
		part("Soil", W - 1, 0.1, D - 1.8, 0, 1.62, 0, { 80, 55, 35 }, "Ground")
		local n = math.max(2, math.floor(W / 2.6))
		for k = 1, n do
			local x = -W / 2 + 0.3 + k * (W - 0.6) / (n + 1)
			part(
				"Shrub",
				1.8,
				1.6,
				1.6,
				x,
				2.3,
				0,
				{ 70, 130, 60 },
				"Grass",
				{ Shape = rbx.Enum.PartType.Ball }
			)
			for m, rgb in { { 235, 90, 120 }, { 250, 210, 70 } } do
				part(
					"Flower",
					0.35,
					0.35,
					0.35,
					x + (m - 1.5) * 1.1,
					1.9,
					D / 2 - 1,
					rgb,
					"SmoothPlastic",
					{
						Shape = rbx.Enum.PartType.Ball,
					}
				)
			end
		end
	elseif shape == "wallLamp" then
		-- Arandela encostada no fundo; a cúpula fica para fora (+Z).
		local y = h - 2
		part("Plate", 0.8, 1.2, 0.15, 0, y, -D / 2 + 0.12, c, "Metal")
		part("Pilaster", 0.4, y - 0.6, 0.15, 0, (y - 0.6) / 2, -D / 2 + 0.12, c, "Metal")
		part("Arm", 0.15, 0.15, 1, 0, y + 0.2, -D / 2 + 0.7, c, "Metal")
		local shadePart =
			part("Shade", 0.9, 0.9, 0.9, 0, y - 0.15, -D / 2 + 1.3, { 255, 225, 160 }, "Neon")
		shadePart:SetAttribute("NightGlow", true)
		part("Cap", 1, 0.2, 1, 0, y + 0.35, -D / 2 + 1.3, c, "Metal")
		local light = rbx.Instance.new("PointLight")
		light.Range = 14
		light.Brightness = 1.2
		light.Color = rbx.Color3.fromRGB(255, 220, 160)
		light:SetAttribute("Night", true)
		light.Parent = shadePart
	elseif shape == "wallFountain" then
		-- Painel de pedra no fundo, bica jorrando para a bacia na frente (+Z).
		part("Panel", W - 0.6, h - 0.4, 0.8, 0, (h - 0.4) / 2, -D / 2 + 0.5, c, "Slate")
		part("Cornice", W - 0.2, 0.4, 1.1, 0, h - 0.4, -D / 2 + 0.6, shade(c, 0.85), "Slate")
		part("Medallion", 1.6, 1.6, 0.2, 0, h - 2.2, -D / 2 + 0.95, shade(c, 0.85), "Slate", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, h - 2.2, -D / 2 + 0.95)
			* rbx.CFrame.Angles(0, math.rad(90), 0)
		part("Spout", 0.3, 0.3, 0.7, 0, h - 3.4, -D / 2 + 1.2, { 180, 150, 90 }, "Metal")
		part(
			"Stream",
			0.25,
			h - 4.9,
			0.25,
			0,
			(h - 3.4 + 1.3) / 2,
			-D / 2 + 1.5,
			{ 140, 190, 230 },
			"Glass",
			{
				Transparency = 0.4,
			}
		)
		part("Basin", W - 1, 1.2, 1.6, 0, 0.6, -D / 2 + 1.9, shade(c, 0.9), "Slate")
		part(
			"Water",
			W - 1.4,
			0.1,
			1.2,
			0,
			1.15,
			-D / 2 + 1.9,
			{ 120, 180, 220 },
			"Glass",
			{ Transparency = 0.3 }
		)
	elseif shape == "hangingPlant" then
		part("Base", 1.6, 0.2, 1.6, 0, 0.1, 0, c, "Metal")
		part("Pole", 0.2, h - 0.4, 0.2, 0, (h - 0.4) / 2, 0, c, "Metal")
		part("Hook", 0.15, 0.15, 1.4, 0, h - 0.5, 0.7, c, "Metal")
		part("Chain", 0.06, 1.2, 0.06, 0, h - 1.1, 1.4, c, "Metal")
		part("Pot", 1.1, 0.8, 1.1, 0, h - 2.1, 1.4, { 190, 110, 70 }, "Slate")
		part(
			"Leaves",
			1.6,
			0.9,
			1.6,
			0,
			h - 1.6,
			1.4,
			{ 70, 140, 70 },
			"Grass",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		for k = 0, 3 do
			local a = k * math.pi / 2 + 0.4
			part(
				"Vine",
				0.25,
				1.4 + (k % 2) * 0.6,
				0.25,
				math.cos(a) * 0.6,
				h - 2.8 - (k % 2) * 0.3,
				1.4 + math.sin(a) * 0.6,
				{
					60,
					125,
					60,
				},
				"Grass"
			)
		end
	elseif shape == "candyJars" then
		part("Top", W - 1, 0.2, D - 1.6, 0, 2.6, 0, c, "WoodPlanks")
		for _, x in { -1, 1 } do
			for _, z in { -1, 1 } do
				part(
					"Leg",
					0.2,
					2.5,
					0.2,
					x * (W / 2 - 0.8),
					1.25,
					z * (D / 2 - 1),
					shade(c, 0.8),
					"WoodPlanks"
				)
			end
		end
		for m, rgb in { { 235, 80, 120 }, { 250, 200, 60 }, { 90, 190, 230 } } do
			local x = (m - 2) * 0.95
			local jar = part(
				"Jar",
				1.2,
				0.8,
				0.8,
				x,
				3.3,
				0.1 * (m % 2),
				{ 230, 240, 245 },
				"Glass",
				{
					Shape = rbx.Enum.PartType.Cylinder,
					Transparency = 0.55,
				}
			)
			jar.CFrame = base
				* rbx.CFrame.new(x, 3.3, 0.1 * (m % 2))
				* rbx.CFrame.Angles(0, 0, math.rad(90))
			local candy = part("Candy", 0.7, 0.62, 0.62, 0, 0, 0, rgb, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Cylinder,
			})
			candy.CFrame = base
				* rbx.CFrame.new(x, 3.1, 0.1 * (m % 2))
				* rbx.CFrame.Angles(0, 0, math.rad(90))
			part("JarLid", 0.7, 0.15, 0.7, x, 3.78, 0.1 * (m % 2), { 200, 200, 205 }, "Metal")
		end
	elseif shape == "menuBoard" then
		for _, x in { -1, 1 } do
			part(
				"Leg",
				0.25,
				h - 0.2,
				0.25,
				x * (W / 2 - 0.7),
				(h - 0.2) / 2,
				-0.1,
				shade(c, 1.6),
				"WoodPlanks"
			)
		end
		part("Board", W - 1, 3.4, 0.15, 0, h - 2.2, 0, c, "SmoothPlastic")
		part("Header", W - 1, 0.6, 0.18, 0, h - 0.8, 0.02, { 200, 70, 50 }, "SmoothPlastic")
		for k = 0, 4 do
			local y = h - 1.5 - k * 0.55
			part("Line", W - 2.2, 0.12, 0.04, -0.3, y, 0.09, { 240, 240, 230 }, "SmoothPlastic")
			part("Price", 0.5, 0.12, 0.04, W / 2 - 1, y, 0.09, { 250, 210, 80 }, "SmoothPlastic")
		end
	elseif shape == "rocketRider" then
		local existing = {}
		for _, d in model:GetChildren() do
			existing[d] = true
		end
		part("Base", 0.3, 2.6, 2.6, 0, 0.15, 0, { 70, 70, 80 }, "Concrete", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 0.15, 0)
			* rbx.CFrame.Angles(0, 0, math.rad(90))
		for k = 0, 2 do
			part("Coil", 0.18, 0.7, 0.7, 0, 0, 0, { 200, 200, 205 }, "Metal", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(0, 0.45 + k * 0.25, 0)
				* rbx.CFrame.Angles(0, 0, math.rad(90))
		end
		-- Corpo deitado ao longo de Z, bico para a frente (+Z).
		local body = part(
			"Body",
			2.6,
			1.2,
			1.2,
			0,
			0,
			0,
			c,
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Cylinder }
		)
		body.CFrame = base * rbx.CFrame.new(0, 1.8, 0) * rbx.CFrame.Angles(0, math.rad(90), 0)
		part(
			"Nose",
			1.2,
			1.2,
			1.2,
			0,
			1.8,
			1.3,
			{ 245, 245, 245 },
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part("Window", 0.5, 0.5, 0.1, 0, 2.05, 0.95, { 120, 200, 240 }, "Glass")
		for _, x in { -1, 1 } do
			part("Fin", 0.12, 0.8, 0.8, x * 0.75, 1.6, -1, { 250, 200, 60 }, "SmoothPlastic")
			part("Grip", 0.4, 0.12, 0.12, x * 0.35, 2.55, 0.6, { 30, 30, 30 }, "SmoothPlastic")
		end
		part("Seat", 0.8, 0.2, 1, 0, 2.45, -0.3, { 40, 40, 45 }, "Fabric")
		part("Flame", 0.6, 0.6, 0.4, 0, 1.8, -1.5, { 255, 140, 40 }, "SmoothPlastic")
		-- Desenhado pequeno; escala 1,6× em volta da base (QA D1: ficou pequeno).
		local k = 1.6
		for _, d in model:GetChildren() do
			if d:IsA("BasePart") and not existing[d] then
				local rel = base:Inverse() * d.CFrame
				d.Size = d.Size * k
				d.CFrame = base * (rbx.CFrame.new(rel.Position * k) * (rel - rel.Position))
			end
		end
	elseif shape == "treasureChest" then
		-- Baú do tesouro aberto: corpo com cintas de metal, tampa erguida
		-- para trás, ouro e pedras à mostra, moedas no chão e brilho à noite.
		local gold = { 255, 200, 60 }
		local metal = { 70, 70, 75 }
		part("Sand", 3.8, 0.2, 3.8, 0, 0.1, 0, { 230, 210, 150 }, "Sand")
		part("Body", 3, 1.4, 2, 0, 0.9, 0, c, "WoodPlanks")
		part("Rim", 3.1, 0.2, 2.1, 0, 1.55, 0, metal, "Metal")
		for _, sx in { -1, 1 } do
			part("Strap", 0.25, 1.45, 2.06, sx * 1.05, 0.9, 0, metal, "Metal")
			part("Handle", 0.08, 0.4, 0.6, sx * 1.56, 1.1, 0, metal, "Metal")
		end
		part("Lock", 0.45, 0.55, 0.1, 0, 1.25, 1.03, gold, "Metal")
		-- Tampa presa na dobradiça de trás, aberta ~110°.
		part("Lid", 3, 0.35, 2, 0, 0, 0, c, "WoodPlanks").CFrame = base
			* rbx.CFrame.new(0, 1.65, -1)
			* rbx.CFrame.Angles(-1.9, 0, 0)
			* rbx.CFrame.new(0, 0.18, 1)
		for _, sx in { -1, 1 } do
			part("LidStrap", 0.25, 0.38, 2.02, 0, 0, 0, metal, "Metal").CFrame = base
				* rbx.CFrame.new(sx * 1.05, 1.65, -1)
				* rbx.CFrame.Angles(-1.9, 0, 0)
				* rbx.CFrame.new(0, 0.18, 1)
		end
		local pile =
			part("Gold", 2.7, 0.4, 1.7, 0, 1.7, 0, gold, "SmoothPlastic", { Reflectance = 0.2 })
		pile:SetAttribute("NightGlow", true)
		for k, gp in { { -0.7, 0.3 }, { 0.2, -0.3 }, { 0.8, 0.35 }, { -0.2, 0.1 } } do
			part(`Heap{k}`, 0.7, 0.7, 0.7, gp[1], 1.95, gp[2], gold, "SmoothPlastic", {
				Shape = rbx.Enum.PartType.Ball,
				Reflectance = 0.2,
			})
		end
		local gems = { { 230, 50, 70 }, { 60, 200, 120 }, { 70, 130, 240 } }
		for k, gp in { { -0.3, -0.4 }, { 0.6, 0 }, { -1, -0.1 } } do
			part(`Gem{k}`, 0.4, 0.4, 0.4, gp[1], 2.1, gp[2], gems[k], "Glass", {
				Shape = rbx.Enum.PartType.Ball,
				Transparency = 0.15,
			})
		end
		for k, cp in { { 1.5, 1.4 }, { 1.1, 1.6 }, { -1.4, 1.3 }, { 0.3, 1.55 }, { -0.6, 1.7 } } do
			part(`Coin{k}`, 0.1, 0.55, 0.55, 0, 0, 0, gold, "Metal", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(cp[1], 0.25, cp[2])
				* rbx.CFrame.Angles(0, k, math.pi / 2)
		end
		local glow = rbx.Instance.new("PointLight")
		glow.Range = 9
		glow.Brightness = 0.9
		glow.Color = rbx.Color3.fromRGB(255, 200, 90)
		glow:SetAttribute("Night", true)
		glow.Parent = pile
	elseif shape == "hotAirBalloon" then
		-- Balão de ar quente de exposição: cesto de vime, quatro cordas até a
		-- saia, queimador, envelope redondo com faixas e topo, preso por estacas.
		local wicker = { 170, 125, 75 }
		local white = { 250, 248, 240 }
		part("Pad", 7, 0.2, 7, 0, 0.1, 0, { 90, 150, 70 }, "Grass")
		part("Basket", 2.2, 1.6, 2.2, 0, 1, 0, wicker, "WoodPlanks")
		part("BasketRim", 2.4, 0.25, 2.4, 0, 1.9, 0, shade(wicker, 0.7), "Fabric")
		local R, ey = 3.4, 9.6
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				local from = rbx.Vector3.new(sx * 1.05, 2, sz * 1.05)
				local to = rbx.Vector3.new(sx * 1.2, 6.4, sz * 1.2)
				local mid = (from + to) / 2
				part("Rope", 0.08, (to - from).Magnitude, 0.08, 0, 0, 0, { 120, 90, 60 }, "Fabric").CFrame = base
					* rbx.CFrame.lookAt(mid, to)
					* rbx.CFrame.Angles(math.pi / 2, 0, 0)
			end
		end
		part("Burner", 0.6, 0.8, 0.6, 0, 0, 0, { 60, 60, 65 }, "Metal", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 3.2, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		local flame =
			part("BurnerGlow", 0.6, 0.6, 0.6, 0, 3.8, 0, { 255, 150, 50 }, "SmoothPlastic")
		flame:SetAttribute("NightGlow", true)
		part("Skirt", 1.6, 2.8, 2.8, 0, 0, 0, shade(c, 0.8), "Fabric", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 6.8, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part(
			"Envelope",
			2 * R,
			2 * R,
			2 * R,
			0,
			ey,
			0,
			c,
			"Fabric",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		for k, dy in { -1.6, 0, 1.6 } do
			local dia = 2 * math.sqrt(R * R - dy * dy) + 0.08
			part(`Band{k}`, 0.55, dia, dia, 0, 0, 0, white, "Fabric", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(0, ey + dy, 0)
				* rbx.CFrame.Angles(0, 0, math.pi / 2)
		end
		part("Crown", 0.5, 1.6, 1.6, 0, 0, 0, white, "Fabric", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, ey + R - 0.05, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		for _, sx in { -1, 1 } do
			part("Stake", 0.25, 0.8, 0.25, sx * 3, 0.5, 2.6, { 110, 80, 55 }, "Wood")
			local from = rbx.Vector3.new(sx * 3, 0.8, 2.6)
			local to = rbx.Vector3.new(sx * 1.1, 1.8, 1.1)
			local mid = (from + to) / 2
			part("Tether", 0.06, (to - from).Magnitude, 0.06, 0, 0, 0, { 200, 190, 160 }, "Fabric").CFrame = base
				* rbx.CFrame.lookAt(mid, to)
				* rbx.CFrame.Angles(math.pi / 2, 0, 0)
		end
		local light = rbx.Instance.new("PointLight")
		light.Range = 12
		light.Brightness = 1
		light.Color = rbx.Color3.fromRGB(255, 170, 90)
		light:SetAttribute("Night", true)
		light.Parent = flame
	elseif shape == "robotStatue" then
		-- Robô retrô: pedestal, pernas com pés, corpo com painel de botões,
		-- braços com garra, cabeça com olhos e antena que brilham à noite.
		local steel = { 190, 195, 205 }
		local darkSteel = { 90, 95, 105 }
		part("Plinth", 3.4, 0.5, 3.4, 0, 0.25, 0, { 150, 150, 155 }, "Concrete")
		for _, sx in { -1, 1 } do
			part("Foot", 0.9, 0.4, 1.3, sx * 0.55, 0.7, 0.15, darkSteel, "Metal")
			part("Leg", 0.6, 1.6, 0.6, sx * 0.55, 1.7, 0, steel, "Metal")
			part("Knee", 0.75, 0.3, 0.75, sx * 0.55, 1.7, 0, darkSteel, "Metal")
		end
		part("Hips", 1.8, 0.5, 1, 0, 2.7, 0, darkSteel, "Metal")
		part("Body", 2.2, 2.2, 1.4, 0, 4, 0, c, "Metal")
		-- QA 0bm: botões e olhos sumiam à noite; maiores e com facho no chão.
		part("Panel", 1.9, 0.9, 0.08, 0, 4.3, 0.72, { 40, 45, 55 }, "SmoothPlastic")
		for k, col in { { 240, 70, 60 }, { 250, 210, 60 }, { 70, 220, 120 } } do
			local btn = part(
				`Button{k}`,
				0.55,
				0.55,
				0.1,
				-0.65 + 0.65 * (k - 1),
				4.25,
				0.78,
				col,
				"SmoothPlastic"
			)
			btn:SetAttribute("NightGlow", true)
		end
		part("Grille", 1.2, 0.25, 0.08, 0, 3.75, 0.77, steel, "Metal")
		for _, sx in { -1, 1 } do
			part("Shoulder", 0.6, 0.6, 0.6, sx * 1.4, 4.8, 0, darkSteel, "Metal", {
				Shape = rbx.Enum.PartType.Ball,
			})
			part("Arm", 0.45, 1.8, 0.45, 0, 0, 0, steel, "Metal").CFrame = base
				* rbx.CFrame.new(sx * 1.55, 3.95, 0.15)
				* rbx.CFrame.Angles(0.25, 0, sx * 0.12)
			part("Claw", 0.5, 0.5, 0.25, 0, 0, 0, darkSteel, "Metal").CFrame = base
				* rbx.CFrame.new(sx * 1.67, 2.95, 0.4)
				* rbx.CFrame.Angles(0.25, 0, sx * 0.12)
		end
		part("Neck", 0.5, 0.4, 0.5, 0, 5.3, 0, darkSteel, "Metal")
		part("Head", 1.6, 1.2, 1.2, 0, 6.05, 0, steel, "Metal")
		for _, sx in { -1, 1 } do
			local eye = part(
				"Eye",
				0.65,
				0.65,
				0.12,
				sx * 0.4,
				6.15,
				0.64,
				{ 90, 220, 255 },
				"SmoothPlastic"
			)
			eye:SetAttribute("NightGlow", true)
			part("Ear", 0.2, 0.5, 0.5, sx * 0.9, 6.05, 0, darkSteel, "Metal", {
				Shape = rbx.Enum.PartType.Cylinder,
			})
		end
		part("Mouth", 0.9, 0.12, 0.08, 0, 5.75, 0.62, darkSteel, "Metal")
		part("Antenna", 0.1, 0.7, 0.1, 0, 7, 0, darkSteel, "Metal")
		local tip = part(
			"AntennaTip",
			0.6,
			0.6,
			0.6,
			0,
			7.45,
			0,
			{ 255, 70, 60 },
			"SmoothPlastic",
			{
				Shape = rbx.Enum.PartType.Ball,
			}
		)
		tip:SetAttribute("NightGlow", true)
		local light = rbx.Instance.new("PointLight")
		light.Range = 8
		light.Brightness = 0.7
		light.Color = rbx.Color3.fromRGB(110, 210, 255)
		light:SetAttribute("Night", true)
		light.Parent = tip
		local chest = rbx.Instance.new("SpotLight")
		chest.Face = rbx.Enum.NormalId.Back
		chest.Range = 10
		chest.Angle = 100
		chest.Brightness = 1.4
		chest.Color = rbx.Color3.fromRGB(120, 210, 255)
		chest:SetAttribute("Night", true)
		chest.Parent = model:FindFirstChild("Panel")
	elseif shape == "penguinFamily" then
		-- Família de pinguins num bloco de gelo: pai, mãe e filhote, cada um
		-- com corpo, barriga branca, cabeça, bico, olhos, pés e nadadeiras.
		part("Ice", W - 0.6, 0.5, D - 0.6, 0, 0.25, 0, { 220, 240, 250 }, "Ice")
		part("Snow", 2.2, 0.3, 1.4, 2.4, 0.6, -0.6, { 250, 252, 255 }, "Snow")
		local black, white, orange = { 30, 32, 40 }, { 248, 248, 250 }, { 250, 150, 40 }
		for k, pg in { { -2.2, 1, 0.1 }, { 0.2, 0.85, -0.15 }, { 2, 0.55, 0.35 } } do
			local x, s, rz = pg[1], pg[2], pg[3]
			local function at(dx: number, dy: number, dz: number)
				return base
					* rbx.CFrame.Angles(0, rz, 0)
					* rbx.CFrame.new(x + dx * s, 0.5 + dy * s, dz * s)
			end
			local function ballAt(
				name: string,
				d: number,
				dx: number,
				dy: number,
				dz: number,
				col: { number }
			)
				part(name, d * s, d * s, d * s, 0, 0, 0, col, "SmoothPlastic", {
					Shape = rbx.Enum.PartType.Ball,
				}).CFrame =
					at(dx, dy, dz)
			end
			ballAt(`Body{k}`, 2, 0, 1.25, 0, black)
			ballAt(`Belly{k}`, 1.6, 0, 1.2, 0.35, white)
			ballAt(`Head{k}`, 1.4, 0, 2.7, 0, black)
			ballAt(`Face{k}`, 1, 0, 2.65, 0.3, white)
			part(`Beak{k}`, 0.3 * s, 0.25 * s, 0.5 * s, 0, 0, 0, orange, "SmoothPlastic").CFrame =
				at(0, 2.6, 0.85)
			for _, sx in { -1, 1 } do
				part(`Eye{k}`, 0.15 * s, 0.2 * s, 0.05 * s, 0, 0, 0, black, "SmoothPlastic").CFrame =
					at(sx * 0.25, 2.85, 0.78)
				part(`Foot{k}`, 0.45 * s, 0.15 * s, 0.6 * s, 0, 0, 0, orange, "SmoothPlastic").CFrame =
					at(sx * 0.4, 0.1, 0.5)
				part(`Flipper{k}`, 0.15 * s, 1.2 * s, 0.6 * s, 0, 0, 0, black, "SmoothPlastic").CFrame = at(
					sx * 1,
					1.3,
					0
				) * rbx.CFrame.Angles(0, 0, sx * 0.35)
			end
		end
	elseif shape == "fireTruckRide" then
		-- Caminhão de bombeiros de brinquedo: chassi, cabine com vidros,
		-- escada no teto, carretel de mangueira, rodas com calota, faróis e
		-- giroflex que brilham à noite.
		local red = c
		local chrome = { 210, 210, 215 }
		part("Chassis", 6.6, 0.5, 2.6, 0, 1.1, 0, { 50, 50, 55 }, "Metal")
		part("BodyBox", 4.2, 1.8, 2.6, -1.1, 2.25, 0, red, "SmoothPlastic")
		part("Cab", 2.2, 2.2, 2.6, 2.1, 2.45, 0, red, "SmoothPlastic")
		part("Windshield", 0.1, 1, 2.2, 3.22, 2.95, 0, { 150, 200, 230 }, "Glass")
		for _, sz in { -1, 1 } do
			part("SideWindow", 1.2, 0.9, 0.1, 2.3, 2.95, sz * 1.31, { 150, 200, 230 }, "Glass")
			part("Stripe", 6.4, 0.25, 0.08, 0, 1.75, sz * 1.33, { 250, 250, 245 }, "SmoothPlastic")
			part("Locker", 1, 1.1, 0.06, -2, 2.25, sz * 1.32, shade(red, 0.75), "SmoothPlastic")
			part("Locker", 1, 1.1, 0.06, -0.8, 2.25, sz * 1.32, shade(red, 0.75), "SmoothPlastic")
			part("LadderRail", 4.6, 0.15, 0.15, -1, 3.45, sz * 0.6, chrome, "Metal")
		end
		for k = 0, 5 do
			part("Rung", 0.12, 0.12, 1.2, -3.1 + k * 0.84, 3.45, 0, chrome, "Metal")
		end
		part("Reel", 0.9, 1, 1, 0, 0, 0, { 240, 210, 70 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(-2.6, 2.25, 1.35)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
		part("Bumper", 0.3, 0.4, 2.7, 3.3, 1.2, 0, chrome, "Metal")
		for _, sz in { -0.85, 0.85 } do
			local head =
				part("Headlight", 0.1, 0.6, 0.6, 3.25, 1.9, sz, { 255, 245, 200 }, "SmoothPlastic")
			head:SetAttribute("NightGlow", true)
		end
		for k, sz in { -0.6, 0.6 } do
			local beacon = part(
				`Beacon{k}`,
				0.6,
				0.4,
				0.6,
				2.3,
				3.75,
				sz,
				if k == 1 then { 255, 60, 50 } else { 60, 120, 255 },
				"SmoothPlastic"
			)
			beacon:SetAttribute("NightGlow", true)
		end
		for _, wx in { -2.2, 2.1 } do
			for _, sz in { -1, 1 } do
				part("Wheel", 0.6, 1.5, 1.5, 0, 0, 0, { 30, 30, 32 }, "Rubber", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = base
					* rbx.CFrame.new(wx, 0.75, sz * 1.25)
					* rbx.CFrame.Angles(0, math.pi / 2, 0)
				part("Hubcap", 0.1, 0.7, 0.7, 0, 0, 0, chrome, "Metal", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = base
					* rbx.CFrame.new(wx, 0.75, sz * 1.57)
					* rbx.CFrame.Angles(0, math.pi / 2, 0)
			end
		end
		local light = rbx.Instance.new("PointLight")
		light.Range = 10
		light.Brightness = 0.8
		light.Color = rbx.Color3.fromRGB(255, 80, 70)
		light:SetAttribute("Night", true)
		light.Parent = model:FindFirstChild("Beacon1")
	elseif shape == "tractorDisplay" then
		-- Trator antigo: rodas traseiras grandes com garras, dianteiras
		-- pequenas, capô com grade, cabine aberta com teto em quatro colunas,
		-- banco, volante, escapamento e paralamas.
		local tire = { 35, 35, 38 }
		local rim = { 240, 200, 60 }
		part("Frame", 5.6, 0.6, 1.4, 0.2, 1.4, 0, shade(c, 0.7), "Metal")
		part("Hood", 3, 1.4, 1.6, 1.4, 2.3, 0, c, "SmoothPlastic")
		part("Grille", 0.1, 1.2, 1.4, 2.95, 2.2, 0, { 60, 60, 65 }, "Metal")
		for _, sz in { -0.45, 0.45 } do
			local lamp = part(
				"Headlamp",
				0.15,
				0.6,
				0.6,
				2.98,
				2.75,
				sz,
				{ 255, 245, 200 },
				"SmoothPlastic",
				{
					Shape = rbx.Enum.PartType.Ball,
				}
			)
			lamp:SetAttribute("NightGlow", true)
		end
		part("Exhaust", 0.25, 1.8, 0.25, 2, 3.9, 0.45, { 60, 60, 65 }, "Metal")
		part("ExhaustCap", 0.4, 0.15, 0.4, 2, 4.85, 0.45, { 60, 60, 65 }, "Metal")
		part("Floor", 2.2, 0.2, 2.6, -1.2, 1.8, 0, shade(c, 0.7), "Metal")
		part("Seat", 1, 0.3, 1, -1.6, 2.6, 0, { 40, 40, 45 }, "Fabric")
		part("SeatBack", 0.2, 1, 1, -2.05, 3.1, 0, { 40, 40, 45 }, "Fabric")
		part("SeatPost", 0.25, 0.7, 0.25, -1.6, 2.15, 0, { 60, 60, 65 }, "Metal")
		part("Column", 0.15, 1.1, 0.15, 0, 0, 0, { 60, 60, 65 }, "Metal").CFrame = base
			* rbx.CFrame.new(-0.4, 3, 0)
			* rbx.CFrame.Angles(0, 0, 0.5)
		part("SteeringWheel", 0.1, 0.9, 0.9, 0, 0, 0, { 40, 40, 45 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(-0.7, 3.5, 0)
			* rbx.CFrame.Angles(0, 0, 0.5 + math.pi / 2)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part("Post", 0.15, 2.6, 0.15, -1.2 + sx * 1, 3.2, sz * 1.2, { 60, 60, 65 }, "Metal")
			end
		end
		part("Roof", 2.6, 0.15, 2.8, -1.2, 4.55, 0, c, "SmoothPlastic")
		for _, sz in { -1, 1 } do
			part("RearTire", 0.9, 3.4, 3.4, 0, 0, 0, tire, "Rubber", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(-1.4, 1.7, sz * 1.65)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
			part("RearRim", 0.1, 1.8, 1.8, 0, 0, 0, rim, "Metal", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(-1.4, 1.7, sz * 2.12)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
			part("Fender", 2.4, 0.15, 1.1, -1.4, 3.5, sz * 1.65, c, "SmoothPlastic")
			part("FrontTire", 0.6, 1.6, 1.6, 0, 0, 0, tire, "Rubber", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(2.2, 0.8, sz * 0.95)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
			part("FrontRim", 0.1, 0.8, 0.8, 0, 0, 0, rim, "Metal", {
				Shape = rbx.Enum.PartType.Cylinder,
			}).CFrame = base
				* rbx.CFrame.new(2.2, 0.8, sz * 1.27)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
			for k = 0, 3 do
				local a = k * math.pi / 2 + math.pi / 4
				part("Lug", 0.95, 0.35, 0.5, 0, 0, 0, tire, "Rubber").CFrame = base
					* rbx.CFrame.new(-1.4, 1.7, sz * 1.65)
					* rbx.CFrame.Angles(0, 0, a)
					* rbx.CFrame.new(1.72, 0, 0)
					* rbx.CFrame.Angles(0, math.pi / 2, 0)
			end
		end
	elseif shape == "swanBoat" then
		-- Pedalinho de cisne sobre lâmina d'água: casco branco, asas nas
		-- laterais, pescoço curvo em segmentos, cabeça com bico e olhos,
		-- banco com encosto e boia listrada.
		local white = { 250, 250, 248 }
		part(
			"Water",
			W - 0.4,
			0.3,
			D - 0.4,
			0,
			0.15,
			0,
			{ 80, 160, 210 },
			"Glass",
			{ Transparency = 0.25 }
		)
		part("Hull", 4.4, 1.2, 2.6, -0.2, 0.9, 0, white, "SmoothPlastic")
		part("HullFront", 1.8, 1.2, 1.8, 0, 0, 0, white, "SmoothPlastic").CFrame = base
			* rbx.CFrame.new(1.9, 0.9, 0)
			* rbx.CFrame.Angles(0, math.pi / 4, 0)
		part("Tail", 0.9, 1.4, 1.6, 0, 0, 0, white, "SmoothPlastic").CFrame = base
			* rbx.CFrame.new(-2.5, 1.6, 0)
			* rbx.CFrame.Angles(0, 0, -0.5)
		for _, sz in { -1, 1 } do
			part("Wing", 3, 1.1, 0.4, 0, 0, 0, shade(white, 0.95), "SmoothPlastic").CFrame = base
				* rbx.CFrame.new(-0.6, 1.9, sz * 1.25)
				* rbx.CFrame.Angles(sz * -0.25, 0, 0.12)
			part("Feather", 1.2, 0.6, 0.35, 0, 0, 0, shade(white, 0.9), "SmoothPlastic").CFrame = base
				* rbx.CFrame.new(-1.9, 2.4, sz * 1.25)
				* rbx.CFrame.Angles(sz * -0.25, 0, 0.45)
		end
		part("Seat", 1.4, 0.3, 1.8, -0.5, 1.6, 0, c, "SmoothPlastic")
		part("SeatBack", 0.3, 1, 1.8, -1.2, 2.1, 0, c, "SmoothPlastic")
		-- Pescoço em S: segmentos inclinados que sobem da proa.
		local pts = {
			rbx.Vector3.new(2.2, 1.4, 0),
			rbx.Vector3.new(2.6, 2.4, 0),
			rbx.Vector3.new(2.5, 3.4, 0),
			rbx.Vector3.new(2.1, 4.2, 0),
			rbx.Vector3.new(2.3, 4.9, 0),
		}
		for k = 1, #pts - 1 do
			local a, b = pts[k], pts[k + 1]
			local mid = (a + b) / 2
			part(`Neck{k}`, 0.7, (b - a).Magnitude + 0.35, 0.7, 0, 0, 0, white, "SmoothPlastic").CFrame = base
				* rbx.CFrame.lookAt(mid, b)
				* rbx.CFrame.Angles(math.pi / 2, 0, 0)
		end
		part(
			"Head",
			1,
			1,
			1,
			2.45,
			5.1,
			0,
			white,
			"SmoothPlastic",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part("Beak", 0.8, 0.3, 0.35, 3.1, 5, 0, { 250, 140, 40 }, "SmoothPlastic")
		part("BeakTip", 0.25, 0.3, 0.35, 3.6, 4.95, 0, { 30, 30, 32 }, "SmoothPlastic")
		for _, sz in { -1, 1 } do
			part("Eye", 0.2, 0.2, 0.05, 2.7, 5.25, sz * 0.48, { 30, 30, 32 }, "SmoothPlastic")
		end
		part("Ring", 0.35, 1.3, 1.3, 0, 0, 0, { 240, 90, 70 }, "SmoothPlastic", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(-2.2, 1.1, 1.45)
			* rbx.CFrame.Angles(0, math.pi / 2, 0)
	elseif shape == "giantHourglass" then
		-- Ampulheta gigante: tampos de madeira, quatro colunas torneadas,
		-- bulbos de vidro com gargalo, areia embaixo em monte e caindo em fio.
		local wood = { 130, 90, 55 }
		local sand = { 235, 200, 130 }
		for k, y in { 0.3, 6.6 } do
			part(`Cap{k}`, 3, 0.5, 3, 0, y, 0, wood, "WoodPlanks")
			part(
				`CapTrim{k}`,
				3.2,
				0.15,
				3.2,
				0,
				y + (if k == 1 then 0.3 else -0.3),
				0,
				shade(wood, 0.7),
				"WoodPlanks"
			)
		end
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				part("Post", 0.3, 6, 0.3, sx * 1.2, 3.45, sz * 1.2, wood, "Wood")
				for _, y in { 1.6, 3.45, 5.3 } do
					part("Bead", 0.5, 0.5, 0.5, sx * 1.2, y, sz * 1.2, shade(wood, 0.8), "Wood", {
						Shape = rbx.Enum.PartType.Ball,
					})
				end
			end
		end
		local glass = { 220, 235, 245 }
		part("BulbLow", 2.2, 2.2, 2.2, 0, 2.15, 0, glass, "Glass", {
			Shape = rbx.Enum.PartType.Ball,
			Transparency = 0.6,
		})
		part("BulbHigh", 2.2, 2.2, 2.2, 0, 4.75, 0, glass, "Glass", {
			Shape = rbx.Enum.PartType.Ball,
			Transparency = 0.6,
		})
		part("Throat", 0.8, 0.5, 0.5, 0, 0, 0, glass, "Glass", {
			Shape = rbx.Enum.PartType.Cylinder,
			Transparency = 0.5,
		}).CFrame = base
			* rbx.CFrame.new(0, 3.45, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part("SandLow", 0.7, 1.7, 1.7, 0, 0, 0, sand, "Sand", {
			Shape = rbx.Enum.PartType.Cylinder,
		}).CFrame = base
			* rbx.CFrame.new(0, 1.5, 0)
			* rbx.CFrame.Angles(0, 0, math.pi / 2)
		part(
			"SandMound",
			1.1,
			1.1,
			1.1,
			0,
			1.95,
			0,
			sand,
			"Sand",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part(
			"SandHigh",
			1.2,
			1.2,
			1.2,
			0,
			4.35,
			0,
			sand,
			"Sand",
			{ Shape = rbx.Enum.PartType.Ball }
		)
		part("SandStream", 0.1, 1.6, 0.1, 0, 3, 0, sand, "Sand")
	elseif shape == "escalator" then
		-- Escada rolante: sobe para -Z (r = 0) como a escada comum e chega
		-- no andar de cima. Base em cunha de metal, degraus de chapa xadrez que
		-- andam no cliente (modo "slide"), patamares com pente amarelo, painéis
		-- de vidro com corrimão de borracha e rampa invisível para andar.
		local landing = 2
		local run = D - 2 * landing
		local slope = math.sqrt(run * run + h * h)
		local tilt = math.atan2(h, run)
		local tread = W - 3.2
		-- Quadro ME (duas vezes): a cunha maciça do chão até o andar de cima
		-- tomava o átrio. Agora é só a viga inclinada debaixo dos degraus, de
		-- aço claro escovado, com um pilar fino no terço de cima; o vão de baixo
		-- fica aberto, como numa escada rolante de shopping.
		local clad = shade(c, 1.25)
		local trussDepth = 1.6
		local body = part("Truss", W - 1.4, trussDepth, slope + 0.6, 0, 0, 0, clad, "Metal", {
			Reflectance = 0.12,
		})
		body.CFrame = base
			* rbx.CFrame.new(0, h / 2 - 0.35 - trussDepth / 2, 0)
			* rbx.CFrame.Angles(tilt, 0, 0)
		local pz = -run / 4
		local under = h / 2
			- pz * (h / run)
			- 0.35
			- trussDepth / 2
			- trussDepth / (2 * math.cos(tilt))
			+ 0.1
		if under > 1 then
			part("Pillar", 1.2, under, 1.2, 0, under / 2, pz, clad, "Metal", { Reflectance = 0.12 })
		end
		for _, sx in { -1, 1 } do
			part(`Trim{sx}`, 0.08, 0.18, slope - 0.4, 0, 0, 0, { 170, 215, 255 }, "Neon", {
				CanCollide = false,
			}).CFrame = base
				* rbx.CFrame.new(sx * ((W - 1.4) / 2 + 0.04), h / 2 - 0.6, 0)
				* rbx.CFrame.Angles(tilt, 0, 0)
		end
		local ramp = part("Ramp", tread, 0.4, slope, 0, 0, 0, c, nil, {
			Transparency = 1,
			CanQuery = false,
		})
		ramp.CFrame = base * rbx.CFrame.new(0, h / 2 + 0.5, 0) * rbx.CFrame.Angles(tilt, 0, 0)
		local plate = { 120, 124, 132 }
		part(
			"LandingLow",
			W - 1.4,
			0.3,
			landing,
			0,
			0.15,
			D / 2 - landing / 2,
			plate,
			"DiamondPlate"
		)
		part(
			"LandingHigh",
			W - 1.4,
			0.3,
			landing,
			0,
			h - 0.15,
			-D / 2 + landing / 2,
			plate,
			"DiamondPlate"
		)
		part(
			"CombLow",
			tread,
			0.32,
			0.4,
			0,
			0.16,
			D / 2 - landing - 0.1,
			{ 250, 200, 40 },
			"SmoothPlastic"
		)
		part(
			"CombHigh",
			tread,
			0.32,
			0.4,
			0,
			h - 0.14,
			-D / 2 + landing + 0.1,
			{ 250, 200, 40 },
			"SmoothPlastic"
		)
		-- Degraus: um a cada passo da subida; andam um passo e recomeçam.
		local steps = 10
		local rise, depth = h / steps, run / steps
		local along = V3(0, rise, -depth)
		local stepLen = along.Magnitude
		for n = 1, steps do
			local zc = run / 2 - (n - 0.5) * depth
			local p = part(
				`Step{n}`,
				tread,
				0.5,
				depth,
				0,
				rise * n - 0.25,
				zc,
				{ 70, 72, 78 },
				"DiamondPlate",
				{
					CanCollide = false,
				}
			)
			animatePart(p, V3(0, rise * n - 0.25, zc), along.Unit, "slide", 0.9, stepLen)
		end
		for _, sx in { -1, 1 } do
			local x = sx * (tread / 2 + 0.45)
			part(`Skirt{sx}`, 0.5, 0.8, slope, 0, 0, 0, { 40, 42, 48 }, "Metal").CFrame = base
				* rbx.CFrame.new(x, h / 2 + 0.3, 0)
				* rbx.CFrame.Angles(tilt, 0, 0)
			part(`Glass{sx}`, 0.15, 2.6, slope + 2, 0, 0, 0, { 200, 225, 235 }, "Glass", {
				Transparency = 0.55,
			}).CFrame = base
				* rbx.CFrame.new(x, h / 2 + 2, 0)
				* rbx.CFrame.Angles(tilt, 0, 0)
			part(`Handrail{sx}`, 0.35, 0.3, slope + 2.4, 0, 0, 0, { 25, 25, 28 }, "Rubber").CFrame = base
				* rbx.CFrame.new(x, h / 2 + 3.4, 0)
				* rbx.CFrame.Angles(tilt, 0, 0)
			for _, sz in { -1, 1 } do
				part(`Newel{sx}`, 0.4, 1.6, 1.6, 0, 0, 0, { 25, 25, 28 }, "Rubber", {
					Shape = rbx.Enum.PartType.Cylinder,
				}).CFrame = base
					* rbx.CFrame.new(
						x,
						h / 2 + 3.4 - sz * (slope / 2 + 1.1) * math.sin(tilt),
						sz * (slope / 2 + 1.1) * math.cos(tilt)
					)
			end
		end
	elseif shape == "storeSign" then
		-- Placa de loja: caixa iluminada com o nome do segmento no idioma de
		-- quem olha (TextKey). Fica no alto, encostada na parede de trás da
		-- célula, com dois braços de apoio e filete de luz embaixo.
		local zb = -D / 2 + 0.45
		local yb = h - 1.4
		for _, sx in { -1, 1 } do
			part(
				"Bracket",
				0.25,
				0.25,
				0.6,
				sx * (W / 2 - 1.2),
				yb + 1,
				-D / 2 + 0.3,
				{ 40, 40, 45 },
				"Metal"
			)
		end
		part("Box", W - 0.4, 2.4, 0.6, 0, yb, zb, c, "SmoothPlastic")
		part("Trim", W - 0.2, 0.15, 0.7, 0, yb + 1.25, zb, { 235, 235, 240 }, "Metal")
		local face =
			part("Sign", W - 0.9, 1.9, 0.1, 0, yb, zb + 0.32, shade(c, 0.35), "SmoothPlastic")
		face:SetAttribute("TextKey", `sign.{item.sign or "market"}`)
		local strip = part(
			"Strip",
			W - 0.8,
			0.6,
			0.2,
			0,
			yb - 1.4,
			zb + 0.15,
			{ 255, 245, 220 },
			"SmoothPlastic"
		)
		strip:SetAttribute("NightGlow", true)
		local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
		if UDim2 and Vector2 then
			local gui = rbx.Instance.new("SurfaceGui")
			gui.Name = "Front"
			gui.Face = rbx.Enum.NormalId.Back
			gui.CanvasSize = Vector2.new(math.floor(100 * (W - 0.9) / 1.9), 100)
			gui.LightInfluence = 0
			gui.Brightness = 1.4
			local label = rbx.Instance.new("TextLabel")
			label.Name = "Text"
			label.BackgroundTransparency = 1
			-- QA 0bo: palavra curta (MODA) ficava só no meio; letra até a borda.
			label.Size = UDim2.fromScale(0.96, 1)
			label.Position = UDim2.fromScale(0.02, 0)
			label.TextScaled = true
			label.TextColor3 = rbx.Color3.fromRGB(255, 255, 255)
			if rbx.Font then
				label.FontFace = rbx.Font.fromEnum(rbx.Enum.Font.GothamBlack)
			end
			label.Text = ""
			label.Parent = gui
			gui.Parent = face
		end
		local glow = rbx.Instance.new("SurfaceLight")
		glow.Face = rbx.Enum.NormalId.Bottom
		glow.Range = 10
		glow.Angle = 120
		glow.Brightness = 1.2
		glow.Color = rbx.Color3.fromRGB(255, 240, 215)
		glow:SetAttribute("Night", true)
		glow.Parent = strip
	elseif shape == "crosswalk" then
		-- Faixa de pedestre: listras no sentido de quem atravessa (eixo Z).
		local n = math.floor(W / 1.7)
		for k = 0, n - 1 do
			local x = (k - (n - 1) / 2) * (W / n)
			part(`Stripe{k}`, 0.95, 0.05, D - 0.4, x, h + 0.03, 0, c, "SmoothPlastic", {
				CanCollide = false,
			})
		end
	elseif shape == "roadArrow" then
		-- Seta pintada: haste e ponta. A de curva dobra para +X.
		local flat = { CanCollide = false }
		local y = h + 0.03
		local function tip(x: number, z: number, turn: number)
			for _, side in { -1, 1 } do
				local arm = part(`Tip{side}`, 0.4, 0.05, 1.7, 0, 0, 0, c, "SmoothPlastic", flat)
				arm.CFrame = base
					* rbx.CFrame.new(x, y, z)
					* rbx.CFrame.Angles(0, turn, 0)
					* rbx.CFrame.new(side * 0.55, 0, 0.55)
					* rbx.CFrame.Angles(0, side * math.pi / 4, 0)
			end
		end
		if item.id == "road_arrow_turn" then
			part("Stem", 0.4, 0.05, 4, -0.8, y, 1, c, "SmoothPlastic", flat)
			part("Side", 2, 0.05, 0.4, 0.4, y, -0.8, c, "SmoothPlastic", flat)
			tip(1.6, -0.8, -math.pi / 2)
		else
			part("Stem", 0.4, 0.05, 5.6, 0, y, 0.2, c, "SmoothPlastic", flat)
			tip(0, -2.8, 0)
		end
	elseif shape == "speedBump" then
		-- Lombada baixa em gomos amarelos e pretos.
		local n = W / 2
		for k = 0, n - 1 do
			local x = (k - (n - 1) / 2) * 2
			local tint = if k % 2 == 0 then c else { 40, 40, 44 }
			part(`Base{k}`, 2, 0.22, 1.8, x, 0.3, 0, tint, "SmoothPlastic", { CanCollide = false })
			part(`Top{k}`, 2, 0.16, 1, x, 0.48, 0, tint, "SmoothPlastic", { CanCollide = false })
		end
	elseif shape == "parkingGate" then
		-- Cancela: totem numa ponta e braço listrado que gira para cima
		-- (atributos Hinge e Swing, no DoorController). O braço não colide.
		local hx, hy = -L / 2 + 0.7, 3.3
		part("Base", 1.2, 0.25, 1.2, hx, 0.13, edgeZ, { 60, 62, 68 }, "Concrete")
		part("Cabinet", 0.9, h - 1, 0.9, hx, (h - 1) / 2, edgeZ, { 236, 190, 40 }, "Metal")
		part("Cap", 1, 0.15, 1, hx, h - 0.93, edgeZ, dark, "Metal")
		local lamp = part("Signal", 0.4, 0.4, 0.4, hx, h - 0.65, edgeZ, { 220, 50, 40 }, "Neon")
		lamp.CanCollide = false
		local from, to = hx + 0.5, L / 2 - 0.9
		local n = 5
		local step = (to - from) / n
		for k = 0, n - 1 do
			local x = from + (k + 0.5) * step
			local tint = if k % 2 == 0 then { 220, 50, 40 } else c
			local bar = part(`Arm{k}`, step, 0.35, 0.2, x, hy, edgeZ + 0.6, tint, "SmoothPlastic", {
				CanCollide = false,
			})
			bar:SetAttribute("Hinge", V3(hx - x, 0, 0))
			bar:SetAttribute("Swing", 82)
			bar:AddTag("EmpireAutoDoor")
		end
		part("Rest", 0.35, hy - 0.2, 0.35, L / 2 - 0.6, (hy - 0.2) / 2, edgeZ + 0.6, dark, "Metal")
	elseif shape == "convexMirror" then
		-- Espelho convexo de garagem: poste, aro laranja e lente clara.
		part("Pole", 0.25, h - 0.6, 0.25, 0, (h - 0.6) / 2, -0.4, { 150, 154, 160 }, "Metal")
		part("Foot", 1, 0.15, 1, 0, 0.28, -0.4, dark, "Metal")
		local function disc(
			name: string,
			size: number,
			depth: number,
			z: number,
			tint: any,
			mat: string
		)
			local p = part(name, depth, size, size, 0, 0, 0, tint, mat, {
				Shape = rbx.Enum.PartType.Cylinder,
				CanCollide = false,
			})
			p.CFrame = base
				* rbx.CFrame.new(0, h - 1.5, z)
				* rbx.CFrame.Angles(0.18, 0, 0)
				* rbx.CFrame.Angles(0, math.pi / 2, 0)
			return p
		end
		disc("Rim", 2.8, 0.25, -0.1, c, "SmoothPlastic")
		disc("Lens", 2.4, 0.2, 0.05, { 200, 216, 226 }, "Glass").Reflectance = 0.35
		disc("Bulge", 1.5, 0.2, 0.13, { 214, 228, 236 }, "Glass").Reflectance = 0.4
	elseif shape == "roadSign" then
		-- Placa de estacionamento (P) ou de saída, legível dos dois lados.
		part("Pole", 0.25, h - 2, 0.25, 0, (h - 2) / 2, 0, { 150, 154, 160 }, "Metal")
		part("Foot", 1, 0.15, 1, 0, 0.28, 0, dark, "Metal")
		local wide = if item.sign then 3.6 else 2.4
		local tall = if item.sign then 1.4 else 2.4
		part(
			"Frame",
			wide + 0.2,
			tall + 0.2,
			0.16,
			0,
			h - 1.3,
			0,
			{ 245, 245, 245 },
			"SmoothPlastic"
		)
		local face = part("Sign", wide, tall, 0.24, 0, h - 1.3, 0, c, "SmoothPlastic")
		if item.sign then
			face:SetAttribute("TextKey", `sign.{item.sign}`)
		end
		local UDim2, Vector2 = rbx.UDim2, rbx.Vector2
		if UDim2 and Vector2 then
			for _, side in { "Front", "Back" } do
				local gui = rbx.Instance.new("SurfaceGui")
				gui.Name = side
				gui.Face = rbx.Enum.NormalId[side]
				gui.CanvasSize = Vector2.new(math.floor(100 * wide / tall), 100)
				gui.LightInfluence = 0.3
				local label = rbx.Instance.new("TextLabel")
				label.Name = "Text"
				label.BackgroundTransparency = 1
				label.Size = UDim2.fromScale(0.9, 0.9)
				label.Position = UDim2.fromScale(0.05, 0.05)
				label.TextScaled = true
				label.TextColor3 = rbx.Color3.fromRGB(255, 255, 255)
				if rbx.Font then
					label.FontFace = rbx.Font.fromEnum(rbx.Enum.Font.GothamBlack)
				end
				label.Text = if item.sign then "" else "P"
				label.Parent = gui
				gui.Parent = face
			end
		end
	elseif shape == "ceilingGrid" then
		-- Forro modular com luminárias embutidas (camada "teto"): placas
		-- claras em grade de 4 studs escondem a laje de cima e as bases das
		-- paredes do andar de cima; duas calhas de luz sempre acesas.
		local y = ((opts and opts.floorHeight) or 12) - 0.45
		part(
			"Panel",
			W - 0.05,
			0.12,
			D - 0.05,
			0,
			y + 0.06,
			0,
			c,
			"SmoothPlastic",
			{ CanCollide = false }
		)
		local grid = { 170, 172, 176 }
		for k = 1, item.w - 1 do
			part("RailX", 0.12, 0.08, D - 0.05, -W / 2 + k * cell, y - 0.04, 0, grid, "Metal", {
				CanCollide = false,
			})
		end
		for k = 1, item.d - 1 do
			part("RailZ", W - 0.05, 0.08, 0.12, 0, y - 0.04, -D / 2 + k * cell, grid, "Metal", {
				CanCollide = false,
			})
		end
		for _, sx in { -1, 1 } do
			local tube = part(
				"Tube",
				1.1,
				0.1,
				D - 3,
				sx * W / 4,
				y - 0.06,
				0,
				{ 255, 250, 240 },
				"Neon",
				{
					CanCollide = false,
				}
			)
			local light = rbx.Instance.new("SurfaceLight")
			light.Face = rbx.Enum.NormalId.Bottom
			light.Range = 18
			light.Angle = 120
			light.Brightness = 1
			light.Shadows = false
			light.Color = rbx.Color3.fromRGB(255, 246, 230)
			light.Parent = tube
		end
	elseif shape == "garageLight" then
		-- Calha de garagem com dois tubos, presa embaixo da laje. Sempre acesa.
		local y = ((opts and opts.floorHeight) or 12) - 0.5
		part("Tray", 1.4, 0.2, D - 1.6, 0, y + 0.25, 0, c, "Metal", { CanCollide = false })
		for _, sx in { -1, 1 } do
			part(`Tube{sx}`, 0.22, 0.22, D - 2, sx * 0.35, y, 0, { 240, 248, 255 }, "Neon", {
				CanCollide = false,
			})
		end
		local lens = part("Lens", 1.2, 0.05, D - 1.8, 0, y - 0.15, 0, { 235, 244, 250 }, "Glass", {
			CanCollide = false,
			Transparency = 0.6,
		})
		local light = rbx.Instance.new("SurfaceLight")
		light.Face = rbx.Enum.NormalId.Bottom
		light.Range = 20
		light.Angle = 120
		light.Brightness = 1.1
		light.Shadows = false
		light.Color = rbx.Color3.fromRGB(232, 242, 255)
		light.Parent = lens
	elseif shape == "kit" then
		-- Peças de Config/DecorKits e SegmentKits: caixa, bola ou cilindro em
		-- pé, com giro, cor, material, brilho e luz noturna opcionais.
		local kit: any = DecorKits.get(item.id)
			or SegmentKits.get(item.id)
			or VendingKits.get(item.id)
			or BrandKits.get(item.id)
		for _, pc in if kit then kit.pieces else {} do
			local sx, sy, sz = pc.s[1], pc.s[2], pc.s[3]
			local extra: { [string]: any } = {}
			if pc.k == "ball" then
				extra.Shape = rbx.Enum.PartType.Ball
			elseif pc.k == "cyl" then
				extra.Shape = rbx.Enum.PartType.Cylinder
			end
			if pc.t then
				extra.Transparency = pc.t
			end
			if pc.Reflectance then
				extra.Reflectance = pc.Reflectance
			end
			-- Cilindro do Roblox deita no eixo X: troca os lados e gira 90°.
			local p = if pc.k == "cyl"
				then part(pc.n, sy, sx, sz, 0, 0, 0, pc.c or c, pc.m, extra)
				else part(pc.n, sx, sy, sz, 0, 0, 0, pc.c or c, pc.m, extra)
			local cf = base * rbx.CFrame.new(pc.p[1], pc.p[2], pc.p[3])
			if pc.r then
				cf *= rbx.CFrame.Angles(pc.r[1], pc.r[2], pc.r[3])
			end
			if pc.k == "cyl" then
				cf *= rbx.CFrame.Angles(0, 0, math.pi / 2)
			end
			p.CFrame = cf
			if pc.brand then
				brandSpot(p, pc.brand, pc.mark, pc.both)
			end
			if pc.glow then
				p:SetAttribute("NightGlow", true)
			end
			if pc.light then
				local light = rbx.Instance.new("PointLight")
				light.Range = pc.light
				light.Brightness = 0.9
				light.Color = rbx.Color3.fromRGB(255, 236, 200)
				light:SetAttribute("Night", true)
				light.Parent = p
			end
		end
	elseif shape == "ceilingLight" then
		-- Luminária de embutir (camada "teto": não ocupa o chão). Fica colada
		-- no teto do andar: aro de metal, difusor que brilha à noite e luz
		-- para baixo. W x D define quadrada (1x1) ou linear (1x3).
		local fh = (opts and opts.floorHeight) or 12
		local y = fh - 0.25
		part("Rim", W - 0.8, 0.12, D - 0.8, 0, y + 0.08, 0, c, "Metal", { CanCollide = false })
		local diffuser = part(
			"Diffuser",
			W - 1.2,
			0.12,
			D - 1.2,
			0,
			y,
			0,
			{ 250, 250, 245 },
			"SmoothPlastic",
			{
				CanCollide = false,
			}
		)
		-- Rodada 15:40 (quadros MC/MD/ME): interior sob laje ficava escuro de
		-- dia. Luminária de teto fica sempre acesa, como a da garagem.
		diffuser.Material = rbx.Enum.Material.Neon
		local light = rbx.Instance.new("SurfaceLight")
		light.Face = rbx.Enum.NormalId.Bottom
		light.Range = 16
		light.Angle = 110
		light.Brightness = 1.1
		light.Shadows = false
		light.Color = rbx.Color3.fromRGB(255, 244, 225)
		light.Parent = diffuser
	else
		part("Block", W - 0.2, h, D - 0.2, 0, h / 2, 0, c)
	end
	-- Som em laço no lugar do item (água, rangido): o DecorAnimController
	-- liga só perto da câmera. A chave fica na raiz.
	local loop = ItemModel.LOOP_SOUND[item.id]
	if loop and root.Parent == model then
		root:SetAttribute("LoopSound", loop)
		root:AddTag("EmpireLoopSound")
	end
	-- Todo item nasce "de dia": luz da noite apagada e brilho noturno fosco.
	-- O WorldService acende ao anoitecer (e logo ao construir, se já for noite).
	for _, d in model:GetDescendants() do
		if d:GetAttribute("Night") == true and (d:IsA("Light") or d:IsA("Fire")) then
			(d :: any).Enabled = false
		elseif d:GetAttribute("NightGlow") == true and d:IsA("BasePart") then
			d.Material = rbx.Enum.Material.SmoothPlastic
		end
	end
	return model
end

return ItemModel
