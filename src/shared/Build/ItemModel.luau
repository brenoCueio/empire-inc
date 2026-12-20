--!strict
--[[
	ItemModel: desenha um item do catálogo com peças simples (visual próprio do
	Empire Inc., sem assets de terceiros).

	build(rbx, item, cell, base, opts?) cria um Model:
	- base: CFrame do centro do item no chão do terreno, já girado.
	- r = 0 olha para -Z: paredes ficam na borda de trás da célula.
	- PrimaryPart "Root": peça invisível do tamanho da área ocupada.
	- opts.floors / opts.floorHeight: altura do poço do elevador.
	- opts.color ({r,g,b}) / opts.material (nome): personalização do jogador,
	  aplicada às peças principais do item.
	- opts.assets (key -> Model?): quando o item tem `asset` no catálogo e a
	  biblioteca tem o arquivo, usa o modelo auditado (encaixado na área do
	  item); senão, o desenho procedural abaixo.

	O mesmo código serve ao servidor (itens reais) e ao cliente (pré-
	visualização). `rbx` traz Instance, Vector3, CFrame, Color3 e Enum, para
	rodar também nos testes com Lune.
]]

local ItemModel = {}

type Rbx = {
	Instance: any,
	Vector3: any,
	CFrame: any,
	Color3: any,
	Enum: any,
}

local function shade(color: { number }, k: number): { number }
	return {
		math.clamp(math.floor(color[1] * k), 0, 255),
		math.clamp(math.floor(color[2] * k), 0, 255),
		math.clamp(math.floor(color[3] * k), 0, 255),
	}
end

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
		p.Color = rbx.Color3.fromRGB(color[1], color[2], color[3])
		p.Material = (rbx.Enum.Material :: any)[material or mainMaterial]
		p.TopSurface = rbx.Enum.SurfaceType.Smooth
		p.BottomSurface = rbx.Enum.SurfaceType.Smooth
		if extra then
			for k, v in extra do
				(p :: any)[k] = v
			end
		end
		p.Parent = model
		return p
	end

	local root = part("Root", W, 0.2, D, 0, 0.1, 0, item.color, "SmoothPlastic", {
		Transparency = 1,
		CanCollide = false,
		CanQuery = true,
	})
	model.PrimaryPart = root

	local c = (opts and opts.color) or item.color
	local dark = shade(c, 0.6)

	-- Modelo da biblioteca de assets (Creator Store auditado), se houver.
	local getAsset = opts and opts.assets
	local asset = if item.asset and getAsset then getAsset(item.asset) else nil
	if asset then
		local ok = pcall(function()
			local _, size = asset:GetBoundingBox()
			-- Lado comprido do asset acompanha o lado comprido do item.
			if (size.X < size.Z) ~= (W < D) and math.abs(size.X - size.Z) > 0.5 then
				asset:PivotTo(asset:GetPivot() * rbx.CFrame.Angles(0, math.pi / 2, 0))
			end
			local box, fit = asset:GetBoundingBox()
			local k = math.min(W * 0.96 / fit.X, D * 0.96 / fit.Z, h / fit.Y)
			asset:ScaleTo(asset:GetScale() * k)
			box, fit = asset:GetBoundingBox()
			local pivotFromBox = box:ToObjectSpace(asset:GetPivot())
			asset:PivotTo(base * rbx.CFrame.new(0, fit.Y / 2 + 0.2, 0) * pivotFromBox)
			local biggest, volume = nil, 0
			for _, d in asset:GetDescendants() do
				if d:IsA("BasePart") then
					d.Anchored = true
					local v = d.Size.X * d.Size.Y * d.Size.Z
					if v > volume then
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

	if shape == "floor" then
		part("Floor", W, h, D, 0, h / 2, 0, c)
	elseif shape == "wall" or shape == "halfWall" then
		part("Wall", W, h, 0.8, 0, h / 2, back, c)
	elseif shape == "wallWindow" then
		part("Low", W, 3, 0.8, 0, 1.5, back, c)
		part("High", W, 2, 0.8, 0, h - 1, back, c)
		part("Glass", W, h - 5, 0.3, 0, 3 + (h - 5) / 2, back, { 170, 214, 240 }, "Glass", {
			Transparency = 0.5,
		})
	elseif shape == "wallDoor" then
		local side = 0.7
		local opening = 7
		part("Left", side, h, 0.8, -W / 2 + side / 2, h / 2, back, c)
		part("Right", side, h, 0.8, W / 2 - side / 2, h / 2, back, c)
		part("Top", W - 2 * side, h - opening, 0.8, 0, opening + (h - opening) / 2, back, c)
	elseif shape == "counter" then
		part("Body", W - 0.2, h - 0.3, D * 0.8, 0, (h - 0.3) / 2, 0, c)
		part("Top", W, 0.3, D, 0, h - 0.15, 0, { 214, 168, 52 }, "SmoothPlastic")
		part("Register", 1.4, 1, 1, W / 4, h + 0.5, 0, { 30, 30, 36 }, "SmoothPlastic")
	elseif shape == "shelf" then
		part("Back", W, h, 0.3, 0, h / 2, back - 0.25, dark)
		part("SideL", 0.3, h, D - 0.4, -W / 2 + 0.15, h / 2, 0, dark)
		part("SideR", 0.3, h, D - 0.4, W / 2 - 0.15, h / 2, 0, dark)
		for n, y in { 0.6, 2.4, 4.2, 5.8 } do
			part(`Board{n}`, W - 0.6, 0.2, D - 0.6, 0, y, 0.1, c)
		end
	elseif shape == "fridge" then
		part("Body", W - 0.4, h, D - 0.4, 0, h / 2, 0, c)
		part("Door", W - 0.8, h - 1, 0.1, 0, h / 2, D / 2 - 0.15, { 170, 214, 240 }, "Glass", {
			Transparency = 0.3,
		})
		part("Glow", W - 1, 0.2, D - 1, 0, h - 0.6, 0, { 200, 240, 255 }, "Neon")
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
		light.Parent = head
	elseif shape == "bench" then
		part("Seat", W - 0.4, 0.4, 1.8, 0, 1.6, 0, c)
		part("LegL", 0.5, 1.4, 1.4, -W / 2 + 0.8, 0.7, 0, dark)
		part("LegR", 0.5, 1.4, 1.4, W / 2 - 0.8, 0.7, 0, dark)
	elseif shape == "planter" then
		part("Box", W - 0.2, 1.6, D - 0.4, 0, 0.8, 0, c)
		part("Green", W - 0.8, 0.9, D - 1, 0, 2, 0, { 70, 150, 80 }, "Grass")
	elseif shape == "stairs" then
		-- Sobe em direção a -Z (r = 0): degraus de 1 stud.
		local steps = math.floor(h)
		local depth = D / steps
		for n = 1, steps do
			part(`Step{n}`, W - 0.2, n, depth, 0, n / 2, D / 2 - (n - 0.5) * depth, c)
		end
		part(
			"RailL",
			0.2,
			3,
			D,
			-W / 2 + 0.1,
			h / 2 + 1.5,
			0,
			dark,
			"Metal",
			{ CanCollide = false }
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
		end
		part("Panel", 0.6, 1.2, 0.2, W / 2 - 0.8, 4, D / 2 - 0.2, { 255, 214, 120 }, "Neon")
	else
		part("Block", W - 0.2, h, D - 0.2, 0, h / 2, 0, c)
	end
	return model
end

return ItemModel
