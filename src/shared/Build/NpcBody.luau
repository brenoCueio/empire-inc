--!strict
--[[
	NpcBody: peças de aparência dos bonecos (cabelo, chapéu, bolsa), iguais
	no servidor (CustomerVisuals) e no aparelho (CrowdController, C2).
	A aparência vem de NpcStyle.pick(semente).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local NpcStyle = require(ReplicatedStorage.Shared.Logic.NpcStyle)

local NpcBody = {}

function NpcBody.rgb(c: { number }): Color3
	return Color3.fromRGB(c[1], c[2], c[3])
end

-- Peça presa à cabeça ou ao tronco (cabelo, boné, bolsa): sem colisão nem massa.
function NpcBody.attach(
	model: Model,
	anchorName: string,
	name: string,
	size: Vector3,
	offset: CFrame,
	color: Color3,
	material: Enum.Material?
): Part?
	local anchor = model:FindFirstChild(anchorName)
	if not anchor or not anchor:IsA("BasePart") then
		return nil
	end
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.CFrame = anchor.CFrame * offset
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = anchor
	weld.Part1 = p
	weld.Parent = p
	p.Parent = model
	return p
end

-- Cabelo, chapéu e bolsa conforme o estilo sorteado (NpcStyle).
function NpcBody.dress(model: Model, style: NpcStyle.Style)
	local hair = NpcBody.rgb(style.hairColor)
	if style.hairStyle >= 1 and style.hat == 0 then
		NpcBody.attach(
			model,
			"Head",
			"Hair",
			Vector3.new(1.25, 0.35, 1.25),
			CFrame.new(0, 0.62, 0.05),
			hair
		)
	end
	if style.hairStyle == 2 then
		NpcBody.attach(
			model,
			"Head",
			"HairLong",
			Vector3.new(1.2, 1.1, 0.3),
			CFrame.new(0, 0.1, 0.55),
			hair
		)
	elseif style.hairStyle == 3 and style.hat == 0 then
		NpcBody.attach(
			model,
			"Head",
			"Bun",
			Vector3.new(0.55, 0.55, 0.55),
			CFrame.new(0, 0.75, 0.45),
			hair
		)
	end
	if style.hat == 1 then
		NpcBody.attach(
			model,
			"Head",
			"Cap",
			Vector3.new(1.25, 0.4, 1.25),
			CFrame.new(0, 0.65, 0),
			NpcBody.rgb(style.hatColor)
		)
		NpcBody.attach(
			model,
			"Head",
			"Brim",
			Vector3.new(1, 0.1, 0.6),
			CFrame.new(0, 0.5, -0.8),
			NpcBody.rgb(style.hatColor)
		)
	elseif style.hat == 2 then
		NpcBody.attach(
			model,
			"Head",
			"HatTop",
			Vector3.new(1.1, 0.6, 1.1),
			CFrame.new(0, 0.85, 0),
			NpcBody.rgb(style.hatColor)
		)
		NpcBody.attach(
			model,
			"Head",
			"HatBrim",
			Vector3.new(1.9, 0.08, 1.9),
			CFrame.new(0, 0.58, 0),
			NpcBody.rgb(style.hatColor)
		)
	end
	if style.glasses then
		-- Armação fina na frente do rosto (-Z) com duas lentes.
		local frame = Color3.fromRGB(30, 30, 34)
		NpcBody.attach(
			model,
			"Head",
			"GlassesFrame",
			Vector3.new(1.05, 0.08, 0.06),
			CFrame.new(0, 0.12, -0.62),
			frame
		)
		for _, sx in { -0.24, 0.24 } do
			local lens = NpcBody.attach(
				model,
				"Head",
				"GlassesLens",
				Vector3.new(0.36, 0.26, 0.05),
				CFrame.new(sx, 0.08, -0.62),
				Color3.fromRGB(170, 200, 220),
				Enum.Material.Glass
			)
			if lens then
				lens.Transparency = 0.4
			end
		end
	end
	if style.bag then
		NpcBody.attach(
			model,
			"UpperTorso",
			"Bag",
			Vector3.new(1.2, 1.3, 0.5),
			CFrame.new(0, 0, 0.75),
			NpcBody.rgb(style.pants),
			Enum.Material.Fabric
		)
	end
end

return NpcBody
