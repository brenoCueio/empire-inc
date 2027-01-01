--!strict
--[[
	ItemSheet: ficha de uma peça do Construir.

	Modelo 3D grande que gira com o dedo ou o mouse, preço, descrição, o que
	a peça faz de verdade (Logic/ItemFacts), negócios em que serve e as
	pastas de favoritos. Nasce ao abrir e é destruída ao fechar.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CatalogIndex = require(ReplicatedStorage.Shared.Logic.CatalogIndex)
local ItemFacts = require(ReplicatedStorage.Shared.Logic.ItemFacts)
local ItemView = require(script.Parent.ItemView)
local Theme = require(script.Parent.Theme)

local ItemSheet = {}

local GOLD = Theme.colors.gold

export type Options = {
	touch: boolean,
	scale: () -> number, -- UIScale da tela
	text: (key: string, params: { [string]: any }?) -> string,
	price: (id: string) -> (string, boolean),
	favorites: () -> { [string]: any },
	folders: () -> { { n: string, i: { [string]: boolean } } },
	favorite: (id: string) -> (),
	folder: (name: string, id: string) -> (),
	use: (id: string, finish: any?) -> (),
}
export type Subject = {
	item: any,
	finish: any?,
	at: { string },
	seg: { string },
	models: number, -- versões no mesmo cartão
}

function ItemSheet.new(gui: Instance, o: Options)
	local t = o.text
	local self = {}
	local sheet: Frame? = nil
	local subject: Subject? = nil
	local shown = "" -- assinatura da parte que muda (favorito e pastas)
	local drawMarks: () -> () = function() end

	function self.close()
		if sheet then
			sheet:Destroy()
		end
		sheet, subject, shown = nil, nil, ""
	end

	local function marksKey(id: string): string
		local parts = { tostring(o.favorites()[id] ~= nil) }
		for _, f in o.folders() do
			table.insert(parts, `{f.n}={f.i[id] == true}`)
		end
		local price, affordable = o.price(id)
		return `{table.concat(parts, "|")}|{price}|{affordable}`
	end

	-- Chamado a cada estado novo: só redesenha o que mudou.
	function self.refresh()
		if subject and marksKey(subject.item.id) ~= shown then
			drawMarks()
		end
	end

	function self.open(s: Subject)
		self.close()
		subject = s
		local item = s.item
		local id = item.id
		local room = Workspace.CurrentCamera.ViewportSize / o.scale()
		local W, H = math.min(700, room.X - 24), math.min(430, room.Y - 70)
		local side = math.min(260, H - 24)
		local bh = if o.touch then 44 else 32

		local f = Instance.new("Frame")
		sheet = f
		f.Name = "ItemSheet"
		f.Active = true
		f.BackgroundColor3 = Theme.colors.background
		f.AnchorPoint = Vector2.new(0.5, 0.5)
		f.Position = UDim2.new(0.5, 0, 0.5, 24)
		f.Size = UDim2.fromOffset(W, H)
		f.ZIndex = 20
		Theme.corner(f, 16)
		Theme.stroke(f)
		Theme.padding(f, 12)
		f.Parent = gui

		local view = ItemView.new(
			f,
			item,
			UDim2.new(0, side, 1, -(bh + 30)),
			UDim2.new(),
			true,
			s.finish,
			true
		)
		view.Name = "Turn"
		local tip = Theme.label(f, "Tip", 12, Theme.fonts.body, Theme.colors.textMuted)
		tip.AnchorPoint = Vector2.new(0, 1)
		tip.Position = UDim2.new(0, 0, 1, -(bh + 8))
		tip.Size = UDim2.fromOffset(side, 18)
		tip.TextXAlignment = Enum.TextXAlignment.Center
		tip.Text = t("cat.sheet.turn")

		local left = side + 14
		local name = Theme.label(f, "Name", 20, Theme.fonts.title)
		name.Position = UDim2.fromOffset(left, 0)
		name.Size = UDim2.new(1, -(left + 100), 0, 28)
		name.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 20
		limit.Parent = name
		name.Text = if s.finish
			then `{t("item." .. id)}: {t("finish." .. s.finish.id)}`
			else t("item." .. id)
		local close = Theme.button(f, "CloseSheet", Theme.colors.panelLight)
		close.AnchorPoint = Vector2.new(1, 0)
		close.Position = UDim2.fromScale(1, 0)
		close.Size = UDim2.fromOffset(84, bh)
		close.TextSize = 13
		close.Text = t("cat.sheet.close")
		Theme.onPress(close, self.close)
		local price = Theme.label(f, "Price", 17, Theme.fonts.title, Theme.colors.positive)
		price.Position = UDim2.fromOffset(left, 28)
		price.Size = UDim2.new(1, -(left + 100), 0, 20)

		local body = Instance.new("ScrollingFrame")
		body.Name = "Facts"
		body.BackgroundTransparency = 1
		body.BorderSizePixel = 0
		body.ScrollBarThickness = 5
		body.ScrollBarImageColor3 = GOLD
		body.ScrollingDirection = Enum.ScrollingDirection.Y
		body.AutomaticCanvasSize = Enum.AutomaticSize.Y
		body.CanvasSize = UDim2.new()
		body.Position = UDim2.fromOffset(left, 54)
		body.Size = UDim2.new(1, -left, 1, -(54 + bh + 8))
		body.Parent = f
		local list = Instance.new("UIListLayout")
		list.Padding = UDim.new(0, 5)
		list.SortOrder = Enum.SortOrder.LayoutOrder
		list.Parent = body
		local order = 0
		local function line(text: string, color: Color3?, bold: boolean?)
			order += 1
			local l = Theme.label(
				body,
				`Line{order}`,
				13,
				if bold then Theme.fonts.bold else Theme.fonts.body,
				color
			)
			l.LayoutOrder = order
			l.Size = UDim2.new(1, -10, 0, 0)
			l.AutomaticSize = Enum.AutomaticSize.Y
			l.TextWrapped = true
			l.Text = text
		end
		line(t("desc." .. id), Theme.colors.textMuted)
		for _, fact in ItemFacts.of(item, s.at, s.seg, s.models) do
			line("• " .. t(fact.key, fact.params))
		end
		if #s.seg > 0 then
			local names = {}
			for _, key in s.seg do
				table.insert(names, t("cat.seg." .. key))
			end
			line(t("cat.sheet.for", { list = table.concat(names, ", ") }), Theme.colors.textMuted)
		end
		local main = string.match(s.at[1], "^[^%.]+") :: string
		local where = t("cat." .. main)
		if s.at[1] ~= main then
			where = `{where}, {CatalogIndex.placeName(s.at[1], t)}`
		end
		line(t("cat.sheet.where", { list = where }), Theme.colors.textMuted)

		-- Pastas: um botão por pasta, aceso quando a peça está nela.
		order += 1
		local folders = Instance.new("Frame")
		folders.Name = "Folders"
		folders.BackgroundTransparency = 1
		folders.LayoutOrder = order
		folders.Parent = body

		local use = Theme.button(f, "UseItem", Theme.colors.action)
		use.AnchorPoint = Vector2.new(0, 1)
		use.Position = UDim2.new(0, left, 1, 0)
		use.Size = UDim2.new(1, -(left + 138), 0, bh)
		use.TextSize = 15
		use.Text = t("cat.sheet.use")
		use.Activated:Connect(function()
			self.close()
			o.use(id, s.finish)
		end)
		local star = Theme.button(f, "FavoriteItem", Theme.colors.panelLight)
		star.AnchorPoint = Vector2.new(1, 1)
		star.Position = UDim2.fromScale(1, 1)
		star.Size = UDim2.fromOffset(130, bh)
		star.TextSize = 13
		star.Activated:Connect(function()
			o.favorite(id)
		end)

		function drawMarks()
			shown = marksKey(id)
			local text, affordable = o.price(id)
			price.Text = text
			price.TextColor3 = if affordable then Theme.colors.positive else Theme.colors.negative
			local on = o.favorites()[id] ~= nil
			star.Text = `{if on then "★" else "☆"} {t("cat.sheet.favorite")}`
			star.BackgroundColor3 = if on then GOLD else Theme.colors.panelLight
			folders:ClearAllChildren()
			local all = o.folders()
			local head = Theme.label(folders, "Head", 13, Theme.fonts.bold)
			head.Size = UDim2.new(1, 0, 0, 18)
			head.Text = t(if #all == 0 then "cat.folder.none" else "cat.folder.put")
			local full = W - 24 - left - 12
			local x, y = 0, 22
			for n, folder in all do
				local w = math.min(math.ceil((utf8.len(folder.n) or #folder.n) * 7.6) + 22, full)
				if x + w > full then
					x = 0
					y += bh + 5
				end
				local inside = folder.i[id] == true
				local b = Theme.button(
					folders,
					`Folder_{n}`,
					if inside then GOLD else Theme.colors.panelLight
				)
				b.Position = UDim2.fromOffset(x, y)
				b.Size = UDim2.fromOffset(w, bh)
				b.TextSize = 12
				b.TextTruncate = Enum.TextTruncate.AtEnd
				b.Text = folder.n
				b.Activated:Connect(function()
					o.folder(folder.n, id)
				end)
				x += w + 5
			end
			folders.Size = UDim2.new(1, -10, 0, if #all == 0 then 22 else y + bh)
		end
		drawMarks()
	end

	return self
end

return ItemSheet
