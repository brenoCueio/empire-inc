--!strict
--[[
	BrandService: marca da empresa (fila 25).

	O dono escolhe nome e cor (SetBrand). O nome passa pelo filtro de texto do
	Roblox (TextService) ANTES de ser salvo ou mostrado: se o filtro censurar
	ou falhar, nada muda. O nome filtrado aparece na placa do terreno (atributo
	Brand do modelo) e nos letreiros e totens da marca que o dono construir.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local BrandLogic = require(ReplicatedStorage.Shared.Logic.BrandLogic)
local Validate = require(ReplicatedStorage.Shared.Logic.Validate)
local BuildService = require(script.Parent.BuildService)
local DataService = require(script.Parent.DataService)
local EstateService = require(script.Parent.EstateService)
local NetService = require(script.Parent.NetService)
local SecurityService = require(script.Parent.SecurityService)
local StateService = require(script.Parent.StateService)

local BrandService = {}

-- Itens de construção que mostram a marca (peça "Sign" no modelo).
BrandService.SIGN_ITEMS =
	table.freeze({ brand_fascia = true, brand_pylon = true, billboard = true, selfie_frame = true })

local busy: { [Player]: boolean } = {}

local function notify(player: Player, key: string, params: { [string]: any }?)
	NetService.get("Notify"):FireClient(player, key, params)
end

-- Filtro do Roblox para texto que outros jogadores verão. Devolve nil se
-- falhar (o nome não é salvo). Os testes trocam por uma função própria.
function BrandService._filter(text: string, userId: number): string?
	local ok, result = pcall(function()
		local TextService = game:GetService("TextService")
		local filtered =
			TextService:FilterStringAsync(text, userId, Enum.TextFilterContext.PublicChat)
		return filtered:GetNonChatStringForBroadcastAsync()
	end)
	if ok and type(result) == "string" then
		return result
	end
	return nil
end

-- Texto e cor num letreiro (cria a SurfaceGui uma vez).
local function paintSign(part: Instance?, text: string, rgb: { number })
	if not part or not part:IsA("BasePart") then
		return
	end
	local gui = part:FindFirstChild("Brand") :: SurfaceGui?
	if not gui then
		local g = Instance.new("SurfaceGui")
		g.Name = "Brand"
		-- A frente dos itens é +Z (lado do cliente), que é a face Back da peça.
		g.Face = Enum.NormalId.Back
		g.CanvasSize = Vector2.new(600, 120)
		-- QA 0ae (3ª vez): a placa ficava escura à noite. O painel agora emite
		-- luz própria: a SurfaceGui ignora a iluminação do mundo e tem fundo de
		-- painel iluminado; não depende dos refletores.
		g.LightInfluence = 0
		g.Brightness = 1.6
		local back = Instance.new("Frame")
		back.Name = "Backlight"
		back.Size = UDim2.fromScale(1, 1)
		back.BorderSizePixel = 0
		back.BackgroundColor3 = Color3.fromRGB(22, 26, 40)
		back.Parent = g
		local l = Instance.new("TextLabel")
		l.Name = "Label"
		l.BackgroundTransparency = 1
		l.Size = UDim2.fromScale(0.94, 0.8)
		l.Position = UDim2.fromScale(0.03, 0.1)
		l.TextScaled = true
		l.Font = Enum.Font.GothamBlack
		l.ZIndex = 2
		l.Parent = g
		g.Parent = part
		gui = g
	end
	local label = (gui :: SurfaceGui):FindFirstChild("Label") :: TextLabel?
	if label then
		if label.Text ~= text then
			label.Text = text
		end
		label.TextColor3 = Color3.fromRGB(rgb[1], rgb[2], rgb[3])
	end
end

-- Atualiza placa do terreno e letreiros (chamado ao mudar a marca, ao
-- receber o terreno e de tempos em tempos para itens recém-construídos).
function BrandService.refresh(player: Player)
	local profile = DataService.getProfile(player)
	local _, model = EstateService.territoryOf(player)
	if not profile or not model then
		return
	end
	local brand = profile.brand
	local name = if brand then brand.n else player.DisplayName
	local rgb = BrandLogic.color(brand and brand.c)
	model:SetAttribute("Brand", if brand then brand.n else nil)
	model:SetAttribute("BrandColor", Color3.fromRGB(rgb[1], rgb[2], rgb[3]))
	local items = model:FindFirstChild("Items")
	if not items then
		return
	end
	for pid, entry in profile.estate.layout do
		if type(entry) == "table" and BrandService.SIGN_ITEMS[entry.i] then
			local m = BuildService.modelOf(items, pid)
			if m then
				paintSign(m:FindFirstChild("Sign"), name, rgb)
			end
		end
	end
end

local function setBrand(player: Player, raw: string, colorIndex: number)
	local profile = DataService.getProfile(player)
	if not profile or busy[player] then
		return
	end
	local name, err = BrandLogic.clean(raw)
	if not name then
		notify(player, `notify.brand.{err}`)
		return
	end
	busy[player] = true
	local filtered = BrandService._filter(name, player.UserId)
	busy[player] = nil
	if DataService.getProfile(player) ~= profile then
		return -- saiu enquanto o filtro respondia
	end
	if filtered == nil then
		notify(player, "notify.brand.filterFail")
		return
	end
	if filtered ~= name then
		notify(player, "notify.brand.filtered")
		return
	end
	profile.brand = { n = name, c = colorIndex }
	BrandService.refresh(player)
	notify(player, "notify.brand.saved", { name = name })
	StateService.markDirty(player)
end

function BrandService._set(player: Player, raw: string, colorIndex: number)
	setBrand(player, raw, colorIndex)
end

function BrandService.init()
	StateService.addProvider(function(player: Player, state: any)
		local profile = DataService.getProfile(player)
		if profile then
			state.brand = if profile.brand then table.clone(profile.brand) else nil
		end
	end)
end

function BrandService.start()
	SecurityService.listen("SetBrand", {
		capacity = 2,
		perSecond = 0.2,
		validate = function(raw: any, colorIndex: any, ...)
			return select("#", ...) == 0
				and Validate.string(raw, 120)
				and Validate.integer(colorIndex, 1, #BrandLogic.COLORS)
		end,
	}, setBrand)
	EstateService.onMaterialized(function(player: Player)
		BrandService.refresh(player)
	end)
	EstateService.onReleased(function(_player: Player, model: Model)
		model:SetAttribute("Brand", nil)
	end)
	Players.PlayerRemoving:Connect(function(player: Player)
		busy[player] = nil
	end)
	-- Letreiros recém-construídos recebem o nome em até 3 s.
	task.spawn(function()
		while true do
			task.wait(3)
			for _, player in Players:GetPlayers() do
				pcall(BrandService.refresh, player)
			end
		end
	end)
end

return BrandService
