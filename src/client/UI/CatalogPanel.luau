--!strict
--[[
	CatalogPanel: a parte de navegar e escolher do modo Construir.

	Coluna da esquerda: categorias principais. Em cima, uma linha com voltar,
	os modos (tipo, negócio, estilo) e as subcategorias ou divisões. Embaixo,
	os cartões. Só os cartões que aparecem existem (são reaproveitados ao
	rolar) e as miniaturas 3D nascem aos poucos e ficam guardadas até um
	limite, então o catálogo aguenta milhares de peças.

	Um cartão pode ter várias versões: modelos de mesmo preço
	(CatalogTags.FAMILIES) e desenhos prontos (CatalogTags.DESIGNS). As
	setinhas trocam a versão e já deixam a peça escolhida.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Build = require(ReplicatedStorage.Shared.Config.Build)
local Catalog = require(ReplicatedStorage.Shared.Config.Catalog)
local CatalogTags = require(ReplicatedStorage.Shared.Config.CatalogTags)
local CatalogIndex = require(ReplicatedStorage.Shared.Logic.CatalogIndex)
local SearchWords = require(ReplicatedStorage.Shared.Config.SearchWords)
local CatalogFind = require(ReplicatedStorage.Shared.Logic.CatalogFind)
local Strings = require(ReplicatedStorage.Shared.Localization.Strings)
local FolderLogic = require(ReplicatedStorage.Shared.Logic.FolderLogic)
local Icon = require(script.Parent.Icon)
local ItemView = require(script.Parent.ItemView)
local Theme = require(script.Parent.Theme)

local CatalogPanel = {}

CatalogPanel.CARD_W = 124
CatalogPanel.CARD_H = 140
local GAP = 8
local STEP = CatalogPanel.CARD_W + GAP
local THUMBS_MAX = 60 -- miniaturas guardadas
local THUMBS_PER_STEP = 2 -- criadas por quadro
local GOLD = Theme.colors.gold

type Version = { id: string, finish: any? } -- finish = item de Build.FINISHES
type Card = {
	button: TextButton,
	index: number,
	key: string, -- primeira peça do cartão
	thumb: string, -- chave da miniatura mostrada
	parts: { [string]: any },
}
export type Options = {
	touch: boolean,
	text: (key: string, params: { [string]: any }?) -> string,
	price: (id: string) -> (string, boolean), -- texto e se dá para pagar
	favorites: () -> { [string]: any },
	gifts: () -> { [string]: number },
	folders: () -> { FolderLogic.Folder },
	saveFolder: (name: string, old: string?) -> (),
	removeFolder: (name: string) -> (),
	details: (subject: any) -> (), -- abre a ficha (ItemSheet.Subject)
	cash: () -> number,
	favorite: (id: string) -> (),
	-- Escolheu uma versão. `finish`: desenho pronto; `reset`: o cartão tem
	-- desenhos e a versão escolhida é a original (volta à cor de fábrica).
	pick: (id: string, finish: any?, reset: boolean) -> (),
	hover: (id: string?) -> (),
	collapse: (on: boolean) -> (), -- só a linha de cima fica na tela
}

local finishes: { [string]: any } = {}
for _, f in Build.FINISHES do
	finishes[f.id] = f
end

local index = CatalogIndex.new(Catalog.all(), CatalogTags)
local designs: { [string]: { string } } = {}
for _, group in CatalogTags.DESIGNS do
	for id in string.gmatch(group[1], "%S+") do
		designs[id] = string.split(group[2], " ")
	end
end

-- Textos das 580 peças para a busca: montados só na primeira pesquisa.
local finder: any = nil
local lastQuery: string? = nil
local lastFound: { string } = {}
local function search(query: string): { string }
	if query == lastQuery then
		return lastFound
	end
	if not finder then
		finder = CatalogFind.new(
			CatalogIndex.docs(index, function(key, locale)
				return Strings.get(key, locale)
			end),
			SearchWords
		)
	end
	lastQuery, lastFound = query, CatalogFind.find(finder, query)
	return lastFound
end

local function info(id: string)
	local item = Catalog.get(id) :: any
	local tags = index.tags[id]
	return { item = item, at = tags.at, seg = tags.seg, price = item.price }
end

-- Versões de um cartão: cada modelo, seguido dos desenhos dele.
local function versionsOf(ids: { string }): { Version }
	local out: { Version } = {}
	for _, id in ids do
		table.insert(out, { id = id })
		for _, name in designs[id] or {} do
			table.insert(out, { id = id, finish = finishes[name] })
		end
	end
	return out
end

function CatalogPanel.new(parent: Instance, o: Options)
	local t = o.text
	local self = {}

	-- ---------------------------------------------------------- estado
	local mode = "browse" -- "browse" | "favorites" | "recent" | "gifts" | "all"
	local path = "structure.floors"
	local group: { [string]: string } = {} -- categoria -> modo da linha
	local query = ""
	local found: { string } = {} -- resultado inteiro da busca
	local foundGroup: string? = nil -- assunto aberto dentro da busca
	local filter: any = { traits = {}, segments = {} }
	local filterOpen = false
	local recent: { string } = {}
	local folder: string? = nil -- pasta de favoritos aberta
	local newFolder: string? = nil -- abre sozinha quando o servidor salvar
	local removing = false -- "Apagar mesmo?" na tela
	local askName: (old: string?) -> () = function() end
	local scrollAt: { [string]: number } = {}
	local lists: { { string } } = {} -- cartões da lista aberta
	local shown: { [string]: number } = {} -- primeira peça -> versão mostrada
	local selected: string? = nil
	local selectedFinish: any? = nil
	local signature, chipSignature = "", ""
	local filterChanged = false
	local listKey = ""

	-- ---------------------------------------------------------- peças da tela
	local rowH = if o.touch then 40 else 30
	local mainRowH = if o.touch then 42 else 28

	local side = Instance.new("ScrollingFrame")
	side.Name = "Mains"
	side.BackgroundTransparency = 1
	side.BorderSizePixel = 0
	side.ScrollBarThickness = 4
	side.ScrollBarImageColor3 = GOLD
	side.ScrollingDirection = Enum.ScrollingDirection.Y
	side.Parent = parent
	local sideList = Instance.new("UIListLayout")
	sideList.Padding = UDim.new(0, 3)
	sideList.SortOrder = Enum.SortOrder.LayoutOrder
	sideList.Parent = side

	local row = Instance.new("Frame")
	row.Name = "Path"
	row.BackgroundTransparency = 1
	row.Parent = parent
	local back = Theme.button(row, "Back", Theme.colors.panelLight)
	back.Size = UDim2.fromOffset(rowH + 4, rowH)
	back.TextSize = 18
	back.Text = "<"
	local chips = Instance.new("ScrollingFrame")
	chips.Name = "Chips"
	chips.BackgroundTransparency = 1
	chips.BorderSizePixel = 0
	chips.ScrollBarThickness = 0
	chips.ScrollingDirection = Enum.ScrollingDirection.X
	chips.Parent = row
	local chipList = Instance.new("UIListLayout")
	chipList.FillDirection = Enum.FillDirection.Horizontal
	chipList.VerticalAlignment = Enum.VerticalAlignment.Center
	chipList.Padding = UDim.new(0, 5)
	chipList.SortOrder = Enum.SortOrder.LayoutOrder
	chipList.Parent = chips

	local searchBox = Instance.new("TextBox")
	Theme.quickFocus(searchBox)
	searchBox.Name = "Search"
	searchBox.BackgroundColor3 = Theme.colors.panel
	searchBox.TextColor3 = Theme.colors.text
	searchBox.PlaceholderColor3 = Theme.colors.textMuted
	searchBox.Text = ""
	searchBox.ClearTextOnFocus = false
	searchBox.TextSize = 13
	searchBox.Font = Theme.fonts.body
	searchBox.TextXAlignment = Enum.TextXAlignment.Left
	searchBox.TextTruncate = Enum.TextTruncate.AtEnd
	Theme.corner(searchBox, 8)
	local searchPad = Instance.new("UIPadding")
	searchPad.PaddingLeft = UDim.new(0, 10)
	searchPad.PaddingRight = UDim.new(0, 8)
	searchPad.Parent = searchBox
	searchBox.Parent = parent
	local fold = Theme.button(row, "Fold", Theme.colors.panelLight)
	fold.TextSize = 12
	local filterButton = Theme.button(row, "Filter", Theme.colors.panelLight)
	filterButton.TextSize = 12
	local folded = false
	local lastSide, lastRight = 0, 0

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Cards"
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 6
	scroll.ScrollBarImageColor3 = GOLD
	scroll.ScrollingDirection = Enum.ScrollingDirection.X
	scroll.Parent = parent
	local empty = Theme.label(parent, "Empty", 14, Theme.fonts.body, Theme.colors.textMuted)
	empty.Visible = false

	-- Distribui tudo no espaço dado (pixels antes do UIScale).
	function self.layout(sideW: number, rightGap: number)
		lastSide, lastRight = sideW, rightGap
		local left = if folded then 0 else sideW + 8
		rightGap = if folded then 0 else rightGap
		side.Visible = not folded
		scroll.Visible = not folded
		fold.AnchorPoint = Vector2.new(1, 0)
		fold.Position = UDim2.fromScale(1, 0)
		fold.Size = UDim2.fromOffset(78, rowH)
		filterButton.Visible = not folded
		filterButton.AnchorPoint = Vector2.new(1, 0)
		filterButton.Position = UDim2.new(1, -82, 0, 0)
		filterButton.Size = UDim2.fromOffset(84, rowH)
		side.Position = UDim2.fromOffset(0, rowH + 4)
		side.Size = UDim2.new(0, sideW, 1, -(rowH + 4))
		row.Position = UDim2.fromOffset(left, 0)
		row.Size = UDim2.new(1, -(left + rightGap), 0, rowH)
		searchBox.Visible = not folded
		searchBox.Size = UDim2.fromOffset(sideW - 8, rowH)
		chips.Position = UDim2.fromOffset(rowH + 10, 0)
		chips.Size = UDim2.new(1, -(rowH + 180), 1, 0)
		scroll.Position = UDim2.fromOffset(left, rowH + 5)
		scroll.Size = UDim2.new(1, -(left + rightGap), 0, CatalogPanel.CARD_H + 8)
		empty.Position = UDim2.fromOffset(left + 8, rowH + 30)
		empty.Size = UDim2.new(1, -(left + rightGap + 16), 0, 60)
	end

	-- ---------------------------------------------------------- miniaturas
	local thumbs: { [string]: ViewportFrame } = {}
	local thumbAge: { [string]: number } = {}
	local clock = 0
	local waiting: { { card: Card, key: string, version: Version } } = {}
	local pumping = false

	local function thumbKey(v: Version): string
		return if v.finish then `{v.id}/{v.finish.id}` else v.id
	end

	local function evict()
		local count = 0
		local oldest: string? = nil
		for key, view in thumbs do
			count += 1
			if view.Parent == nil and (not oldest or thumbAge[key] < thumbAge[oldest]) then
				oldest = key
			end
		end
		if count > THUMBS_MAX and oldest then
			thumbs[oldest]:Destroy()
			thumbs[oldest] = nil
			thumbAge[oldest] = nil
		end
	end

	local function attach(card: Card, key: string)
		clock += 1
		thumbAge[key] = clock
		thumbs[key].Parent = card.button
	end

	local function detach(card: Card)
		local view = thumbs[card.thumb]
		if view and view.Parent == card.button then
			view.Parent = nil
		end
		card.thumb = ""
	end

	local function pump()
		if pumping then
			return
		end
		pumping = true
		task.spawn(function()
			while #waiting > 0 do
				local made = 0
				while #waiting > 0 and made < THUMBS_PER_STEP do
					local job = table.remove(waiting, 1) :: any
					-- O cartão já mostra outra peça: não gasta com esta.
					if job.card.thumb == job.key then
						local item = Catalog.get(job.version.id)
						if item and not thumbs[job.key] then
							thumbs[job.key] = ItemView.new(
								job.card.button,
								item,
								UDim2.new(1, -10, 0, 80),
								UDim2.fromOffset(5, 5),
								false,
								job.version.finish
							)
							made += 1
						end
						if thumbs[job.key] then
							attach(job.card, job.key)
						end
						evict()
					end
				end
				task.wait()
			end
			pumping = false
		end)
	end

	local function setThumb(card: Card, version: Version)
		local key = thumbKey(version)
		if card.thumb == key then
			return
		end
		detach(card)
		card.thumb = key
		local ready = thumbs[key]
		-- A mesma miniatura não fica em dois cartões ao mesmo tempo.
		if ready and ready.Parent == nil then
			attach(card, key)
		else
			table.insert(waiting, { card = card, key = key, version = version })
			pump()
		end
	end

	-- ---------------------------------------------------------- cartões
	local pool: { Card } = {}

	local function versionOf(ids: { string }): ({ Version }, number)
		local versions = versionsOf(ids)
		local at = shown[ids[1]] or 1
		return versions, math.clamp(at, 1, #versions)
	end

	local function paintCard(card: Card)
		local ids = lists[card.index]
		if not ids then
			card.button.Visible = false
			detach(card)
			return
		end
		local versions, at = versionOf(ids)
		local version = versions[at]
		local item = Catalog.get(version.id) :: any
		card.key = ids[1]
		card.button.Visible = true
		card.button.Position = UDim2.fromOffset(2 + (card.index - 1) * STEP, 2)
		local p = card.parts
		local name = t("item." .. version.id)
		if version.finish then
			name = `{name}: {t("finish." .. version.finish.id)}`
		end
		p.name.Text = name
		local gifts = o.gifts()[version.id] or 0
		local priceText, affordable = o.price(version.id)
		p.price.Text = if gifts > 0 then t("build.gift", { n = gifts }) else priceText
		p.price.TextColor3 = if gifts > 0 or affordable
			then Theme.colors.positive
			else Theme.colors.negative
		p.size.Text = `{item.w}×{item.d}`
		p.star.Text = if o.favorites()[version.id] then "★" else "☆"
		p.prev.Visible = #versions > 1
		p.next.Visible = #versions > 1
		p.count.Visible = #versions > 1
		p.count.Text = `{at}/{#versions}`
		local on = selected == version.id
			and (designs[version.id] == nil or version.finish == selectedFinish)
		card.button.BackgroundColor3 = if on then Theme.colors.panelLight else Theme.colors.panel
		p.stroke.Transparency = if on then 0 else 1
		setThumb(card, version)
	end

	local function currentOf(card: Card): (Version?, boolean)
		local ids = lists[card.index]
		if not ids then
			return nil, false
		end
		local versions, at = versionOf(ids)
		return versions[at], designs[versions[at].id] ~= nil
	end

	local function choose(card: Card)
		local version, hasDesigns = currentOf(card)
		if version then
			o.pick(version.id, version.finish, hasDesigns and version.finish == nil)
		end
	end

	local function turn(card: Card, by: number)
		local ids = lists[card.index]
		if ids then
			local versions, at = versionOf(ids)
			shown[ids[1]] = (at - 1 + by) % #versions + 1
			choose(card)
		end
	end

	local function small(button: Instance, name: string, x: number, text: string): TextButton
		local b = Theme.button(button, name, Theme.colors.background)
		b.BackgroundTransparency = 0.25
		b.AnchorPoint = Vector2.new(x, 0)
		b.Position = UDim2.new(x, if x == 0 then 4 else -4, 0, 34)
		b.Size = if o.touch then UDim2.fromOffset(36, 44) else UDim2.fromOffset(24, 30)
		b.TextSize = 18
		b.Text = text
		b.ZIndex = 4
		return b
	end

	local function newCard(): Card
		local button = Theme.button(scroll, `Card{#pool + 1}`, Theme.colors.panel)
		button.Size = UDim2.fromOffset(CatalogPanel.CARD_W, CatalogPanel.CARD_H)
		local name = Theme.label(button, "Name", 12, Theme.fonts.bold)
		name.Position = UDim2.fromOffset(5, 87)
		name.Size = UDim2.new(1, -10, 0, 30)
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.TextYAlignment = Enum.TextYAlignment.Center
		name.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 12
		limit.MinTextSize = 9
		limit.Parent = name
		local price = Theme.label(button, "Price", 13, Theme.fonts.title, Theme.colors.positive)
		price.Position = UDim2.fromOffset(7, 119)
		price.Size = UDim2.new(1, -44, 0, 16)
		price.TextWrapped = false
		price.TextTruncate = Enum.TextTruncate.AtEnd
		local size = Theme.label(button, "Size", 11, Theme.fonts.body, Theme.colors.textMuted)
		size.AnchorPoint = Vector2.new(1, 0)
		size.Position = UDim2.new(1, -7, 0, 119)
		size.Size = UDim2.fromOffset(34, 16)
		size.TextXAlignment = Enum.TextXAlignment.Right
		local stroke = Instance.new("UIStroke")
		stroke.Color = GOLD
		stroke.Thickness = 2.5
		stroke.Transparency = 1
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = button
		local star = Instance.new("TextButton")
		star.Name = "Star"
		star.AnchorPoint = Vector2.new(1, 0)
		star.Position = UDim2.new(1, if o.touch then 0 else -4, 0, if o.touch then 0 else 4)
		star.Size = if o.touch then UDim2.fromOffset(40, 34) else UDim2.fromOffset(26, 26)
		star.BackgroundTransparency = 1
		star.TextSize = 18
		star.Font = Theme.fonts.bold
		star.TextColor3 = GOLD
		star.ZIndex = 4
		star.Parent = button
		local count = Theme.label(button, "Count", 11, Theme.fonts.bold)
		count.AnchorPoint = Vector2.new(0.5, 0)
		count.Position = UDim2.new(0.5, 0, 0, 7)
		count.Size = UDim2.fromOffset(40, 16)
		count.TextXAlignment = Enum.TextXAlignment.Center
		count.ZIndex = 4
		-- Fundo escuro: letra clara sumia em peça clara (provador, freezer).
		count.BackgroundColor3 = Theme.colors.background
		count.BackgroundTransparency = 0.25
		Theme.corner(count, 6)
		-- "i": abre a ficha da peça.
		local more = Instance.new("TextButton")
		more.Name = "Info"
		more.Text = ""
		more.BackgroundTransparency = 1
		more.Size = star.Size
		more.Position = if o.touch then UDim2.new() else UDim2.fromOffset(4, 4)
		more.ZIndex = 4
		more.Parent = button
		local dot = Theme.label(more, "Dot", 13, Theme.fonts.title)
		dot.AnchorPoint = Vector2.new(0.5, 0.5)
		dot.Position = UDim2.fromScale(0.5, 0.5)
		dot.Size = UDim2.fromOffset(20, 20)
		dot.BackgroundTransparency = 0.25
		dot.BackgroundColor3 = Theme.colors.background
		dot.TextXAlignment = Enum.TextXAlignment.Center
		dot.Text = "i"
		Theme.corner(dot, 10)
		local card: Card = {
			button = button,
			index = 0,
			key = "",
			thumb = "",
			parts = {
				name = name,
				price = price,
				size = size,
				stroke = stroke,
				star = star,
				count = count,
				prev = small(button, "Prev", 0, "<"),
				next = small(button, "Next", 1, ">"),
			},
		}
		card.parts.prev.Activated:Connect(function()
			turn(card, -1)
		end)
		card.parts.next.Activated:Connect(function()
			turn(card, 1)
		end)
		more.Activated:Connect(function()
			local version = currentOf(card)
			if version then
				local tags = index.tags[version.id]
				o.details({
					item = Catalog.get(version.id),
					finish = version.finish,
					at = tags.at,
					seg = tags.seg,
					models = #versionsOf(lists[card.index]),
				})
			end
		end)
		star.Activated:Connect(function()
			local version = currentOf(card)
			if version then
				o.favorite(version.id)
			end
		end)
		button.MouseEnter:Connect(function()
			local version = currentOf(card)
			o.hover(version and version.id)
		end)
		button.MouseLeave:Connect(function()
			o.hover(nil)
		end)
		button.Activated:Connect(function()
			choose(card)
		end)
		return card
	end

	-- Quais cartões cabem na janela agora. `force` repinta os que já estão lá.
	local function render(force: boolean?)
		local canvas = 4 + #lists * STEP
		-- Pixels da tela por pixel do desenho (UIScale), tirado do próprio rolo.
		local ratio = 1
		if #lists > 0 then
			local okRatio, real = pcall(function()
				return scroll.AbsoluteCanvasSize.X
			end)
			if okRatio and type(real) == "number" and scroll.CanvasPosition.X > 0 then
				ratio = math.max(real / canvas, 0.1)
			end
		end
		local first = math.floor(scroll.CanvasPosition.X / ratio / STEP)
		-- Com a interface reduzida cabem mais cartões do que os pixels dizem.
		local fit = math.ceil(scroll.AbsoluteSize.X / (STEP * 0.5)) + 2
		local need = math.min(fit, 24, math.max(#lists, 1))
		while #pool < need do
			table.insert(pool, newCard())
		end
		for n, card in pool do
			-- Cada cartão cuida das posições n, n + #pool, n + 2 * #pool...
			local turns = math.ceil((first - n + 1) / #pool)
			local wanted = n + math.max(turns, 0) * #pool
			if wanted ~= card.index or force then
				card.index = wanted
				paintCard(card)
			end
		end
	end

	-- ---------------------------------------------------------- navegação
	local function groupOf(p: string): string
		local sub = string.match(p, "^%l+%.(%l%l%l)_")
		if sub == "sty" then
			return "style"
		elseif sub == "seg" or sub == "amb" then
			return "segment"
		end
		return "type"
	end

	local function mainOf(p: string): string
		return (string.match(p, "^[^%.]+")) :: string
	end

	local function setFolded(on: boolean)
		if folded ~= on then
			folded = on
			if on then
				self.closeSheets()
			end
			self.layout(lastSide, lastRight)
			o.collapse(on)
		end
	end
	fold.Activated:Connect(function()
		setFolded(not folded)
		self.refresh()
	end)

	local function open(newMode: string, newPath: string?)
		if newMode ~= mode then
			folder = nil
		end
		removing = false
		setFolded(false) -- escolher uma categoria traz os cartões de volta
		scrollAt[listKey] = scroll.CanvasPosition.X
		mode = newMode
		if newPath then
			path = newPath
		end
		if query ~= "" then
			query = ""
			searchBox.Text = ""
		end
		self.refresh()
	end

	local function chip(order: number, text: string, on: boolean, outlined: boolean, act: () -> ())
		local b = Theme.button(chips, `Chip{order}`, if on then GOLD else Theme.colors.panelLight)
		b.LayoutOrder = order
		b.TextSize = 13
		b.Text = text
		b.Size = UDim2.fromOffset(math.ceil((utf8.len(text) or #text) * 7.4) + 20, rowH - 2)
		if outlined then
			Theme.stroke(b, GOLD, 1)
		end
		b.Activated:Connect(act)
		return b.Size.X.Offset + 5
	end

	-- Todos, ações (nova pasta; com uma aberta, renomear e apagar) e as pastas.
	-- As ações vêm antes para não saírem da tela com muitas pastas.
	local function folderChips(): number
		local all = o.folders()
		local width = chip(1, t("cat.folder.all"), folder == nil, false, function()
			folder = nil
			open("favorites")
		end)
		for n, f in all do
			local count = 0
			for _ in f.i do
				count += 1
			end
			width += chip(3 + n, `{f.n} ({count})`, folder == f.n, false, function()
				folder = if folder == f.n then nil else f.n
				open("favorites")
			end)
		end
		if folder then
			width += chip(2, t("cat.folder.rename"), false, true, function()
				askName(folder)
			end)
			local label = if removing then "cat.folder.confirm" else "cat.folder.remove"
			width += chip(3, t(label), false, true, function()
				if removing and folder then
					o.removeFolder(folder)
					folder = nil
					removing = false
				else
					removing = true
				end
				self.refresh()
			end)
		elseif #all < FolderLogic.MAX then
			width += chip(2, t("cat.folder.new"), false, true, function()
				askName(nil)
			end)
		end
		return width
	end

	local sideButtons: { [string]: TextButton } = {}
	local function sideRow(order: number, id: string, act: () -> ())
		local b = Theme.button(side, "Main_" .. id, Theme.colors.panelLight)
		b.LayoutOrder = order
		b.Size = UDim2.new(1, -8, 0, mainRowH)
		local icon = Icon.new(b, id, 18)
		icon.AnchorPoint = Vector2.new(0, 0.5)
		icon.Position = UDim2.new(0, 7, 0.5, 0)
		local label = Theme.label(b, "Label", 12, Theme.fonts.bold)
		label.Position = UDim2.fromOffset(31, 0)
		label.Size = UDim2.new(1, -35, 1, 0)
		label.TextScaled = true
		label.TextWrapped = false
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 12
		limit.Parent = label
		b.Activated:Connect(act)
		sideButtons[id] = b
	end
	sideRow(1, "favorites", function()
		open("favorites")
	end)
	sideRow(2, "recent", function()
		open("recent")
	end)
	sideRow(3, "gifts", function()
		open("gifts")
	end)
	sideRow(4, "all", function()
		open("all")
	end)
	local mains = CatalogIndex.mains(index)
	for n, node in mains do
		sideRow(4 + n, node.path, function()
			open("browse", node.path)
		end)
	end
	side.CanvasSize = UDim2.fromOffset(0, (4 + #mains) * (mainRowH + 3))

	-- A linha mostra o próximo nível; no último, as divisões irmãs.
	local function levelPath(): string
		if #CatalogIndex.children(index, path) > 0 then
			return path
		end
		return CatalogIndex.parent(path) or path
	end

	local function buildChips()
		for _, child in chips:GetChildren() do
			if child:IsA("TextButton") then
				child:Destroy()
			end
		end
		local width = 0
		local filtering = CatalogFind.active(filter) > 0
		if mode == "browse" and query == "" then
			local level = levelPath()
			local main = mainOf(level)
			local nodes = CatalogIndex.children(index, level)
			local wanted = if level == main
				then (if path ~= main then groupOf(path) else group[main] or "type")
				else nil
			local order = 0
			if wanted then
				local has: { [string]: boolean } = {}
				for _, node in nodes do
					has[node.group] = true
				end
				if has.segment then
					for _, g in { "type", "segment", "style" } do
						if has[g] then
							order += 1
							width += chip(order, t("cat.by." .. g), g == wanted, true, function()
								group[main] = g
								open("browse", main)
							end)
						end
					end
				end
			end
			for _, node in nodes do
				if wanted == nil or node.group == wanted then
					order += 1
					local on = node.path == path
					local count = if filtering then "" else ` ({node.count})`
					width += chip(order, t(node.label) .. count, on, false, function()
						open("browse", if on then level else node.path)
					end)
				end
			end
		elseif query ~= "" then
			-- Resultados separados por assunto ("banco": assentos, bancos...).
			local order, total = 1, #CatalogIndex.cards(index, found)
			width = chip(1, `{t("cat.results")} ({total})`, foundGroup == nil, false, function()
				foundGroup = nil
				self.refresh()
			end)
			local groups, byGroup = {}, {}
			for _, id in found do
				local g = CatalogIndex.origin(index, id, "")
				if not byGroup[g] then
					byGroup[g] = {}
					table.insert(groups, g)
				end
				table.insert(byGroup[g], id)
			end
			for _, g in if #groups > 1 then groups else {} do
				order += 1
				local n = #CatalogIndex.cards(index, byGroup[g])
				local label = t("cat." .. (string.gsub(g, "_", ".", 1)))
				width += chip(order, `{label} ({n})`, foundGroup == g, false, function()
					foundGroup = if foundGroup == g then nil else g
					self.refresh()
				end)
			end
		elseif mode == "favorites" then
			width = folderChips()
		else
			local label = "cat." .. mode
			width = chip(1, `{t(label)} ({#lists})`, true, false, function() end)
		end
		chips.CanvasSize = UDim2.fromOffset(width, 0)
		chips.CanvasPosition = Vector2.zero
	end

	back.Activated:Connect(function()
		if query ~= "" or mode ~= "browse" then
			open("browse")
			return
		end
		local level = levelPath()
		local up = if path == level then CatalogIndex.parent(path) else level
		open("browse", up or path)
	end)

	searchBox:GetPropertyChangedSignal("Text"):Connect(function()
		local text = string.sub(searchBox.Text, 1, 40)
		text = if string.match(text, "^%s*$") then "" else text
		if text ~= query then
			if query == "" then
				scrollAt[listKey] = scroll.CanvasPosition.X
			end
			query = text
			foundGroup = nil
			setFolded(false)
			self.refresh()
		end
	end)

	local function rawIds(): { string }
		if query ~= "" then
			found = CatalogFind.filter(search(query), filter, info, o.cash())
			if not foundGroup then
				return found
			end
			local out = {}
			for _, id in found do
				if CatalogIndex.origin(index, id, "") == foundGroup then
					table.insert(out, id)
				end
			end
			return out
		elseif mode == "recent" then
			return recent
		elseif mode == "all" then
			return index.order
		elseif mode == "favorites" or mode == "gifts" then
			local set: { [string]: any } = {}
			if mode == "gifts" then
				set = o.gifts()
			else
				-- "Todos" junta os favoritos soltos e os das pastas.
				if not folder then
					set = table.clone(o.favorites())
				end
				for _, f in o.folders() do
					if not folder or f.n == folder then
						for id in f.i do
							set[id] = true
						end
					end
				end
			end
			local ids = {}
			for _, id in index.order do
				if set[id] then
					table.insert(ids, id)
				end
			end
			return ids
		end
		return CatalogIndex.items(index, path)
	end

	local function idsNow(): { string }
		local ids = rawIds()
		if query ~= "" or CatalogFind.active(filter) == 0 then
			return ids
		end
		return CatalogFind.filter(ids, filter, info, o.cash())
	end

	local lastLocale = ""
	function self.refresh()
		local locale = t("cat.structure")
		local folderKey = ""
		if mode == "favorites" then
			local names = {}
			for _, f in o.folders() do
				table.insert(names, f.n)
			end
			if newFolder and table.find(names, newFolder) then
				folder, newFolder = newFolder, nil
			end
			-- Apagada ou renomeada: volta para "Todos".
			if folder and not table.find(names, folder) then
				folder = nil
			end
			folderKey = `{table.concat(names, "/")}|{removing}`
		end
		local key = if query ~= ""
			then "search:" .. query
			else `{mode}:{if mode == "browse" then path else folder or ""}`
		-- Categoria aberta sem filtro não muda sozinha: não refaz a conta.
		local still = mode == "browse"
			and query == ""
			and key == listKey
			and CatalogFind.active(filter) == 0
			and not filterChanged
		filterChanged = false
		local ids = if still then nil else idsNow()
		if ids then
			local newSignature = key .. "|" .. table.concat(ids, ",")
			if newSignature ~= signature then
				signature = newSignature
				-- Cada família conserva a versão que o jogador escolheu.
				lists = CatalogIndex.cards(index, ids)
				local moved = key ~= listKey
				listKey = key
				scroll.CanvasSize = UDim2.fromOffset(4 + #lists * STEP, 0)
				if moved then
					scroll.CanvasPosition = Vector2.new(scrollAt[key] or 0, 0)
				end
			end
		end
		local chipKey =
			`{signature}|{folderKey}|{group[mainOf(path)]}|{locale}|{foundGroup}|{CatalogFind.active(
				filter
			)}`
		if chipKey ~= chipSignature then
			chipSignature = chipKey
			buildChips()
		end
		back.Visible = query ~= "" or mode ~= "browse" or string.find(path, "%.") ~= nil
		local before = if back.Visible then rowH + 10 else 0
		chips.Position = UDim2.fromOffset(before, 0)
		chips.Size = UDim2.new(1, -(before + (if folded then 84 else 172)), 1, 0)
		for id, b in sideButtons do
			local on = query == "" and (if mode == "browse" then id == mainOf(path) else id == mode)
			b.BackgroundColor3 = if on then GOLD else Theme.colors.panelLight
			local label = b:FindFirstChild("Label") :: TextLabel?
			if label then
				label.TextColor3 = if on then Theme.colors.background else Theme.colors.text
				if locale ~= lastLocale then
					label.Text = t("cat." .. id)
				end
			end
		end
		lastLocale = locale
		searchBox.PlaceholderText = t("build.search")
		fold.Text = t(if folded then "cat.show" else "cat.hide")
		empty.Visible = #lists == 0 and not folded
		local on = CatalogFind.active(filter)
		filterButton.Text = if on > 0 then `{t("cat.filters")} ({on})` else t("cat.filters")
		filterButton.BackgroundColor3 = if on > 0 then GOLD else Theme.colors.panelLight
		empty.Text = t(
			if on > 0
				then "cat.empty.filter"
				elseif query ~= "" then "cat.empty.search"
				elseif mode == "gifts" then "build.noGifts"
				elseif mode == "favorites" and folder then "cat.empty.folder"
				elseif mode == "favorites" then "cat.empty.favorites"
				else "cat.empty.recent"
		)
		render(true)
	end

	-- ---------------------------------------------------------- filtros
	local sheet = Instance.new("Frame")
	sheet.Name = "FilterSheet"
	sheet.BackgroundColor3 = Theme.colors.background
	sheet.BackgroundTransparency = 0.04
	sheet.AnchorPoint = Vector2.new(0, 1)
	sheet.Position = UDim2.fromOffset(190, -16)
	sheet.Size = UDim2.fromOffset(640, 236)
	sheet.Visible = false
	sheet.ZIndex = 6
	Theme.corner(sheet, 14)
	Theme.stroke(sheet)
	Theme.padding(sheet, 10)
	sheet.Parent = parent
	local body = Instance.new("ScrollingFrame")
	body.Name = "Body"
	body.BackgroundTransparency = 1
	body.BorderSizePixel = 0
	body.ScrollBarThickness = 5
	body.ScrollBarImageColor3 = GOLD
	body.ScrollingDirection = Enum.ScrollingDirection.Y
	body.Size = UDim2.fromScale(1, 1)
	body.Parent = sheet

	local buildSheet: () -> ()
	local function changed()
		filterChanged = true
		buildSheet()
		self.refresh()
		-- Nada nesta categoria: procura no catálogo inteiro.
		if #lists == 0 and mode == "browse" and query == "" then
			self.open("all")
		end
	end

	function buildSheet()
		body:ClearAllChildren()
		local h = if o.touch then 38 else 26
		local x, y = 0, 0
		local FULL, NAME = 610, 96
		local function section(key: string)
			if y > 0 or x > 0 then
				y += h + 7
			end
			x = NAME
			local label = Theme.label(body, key, 12, Theme.fonts.bold, Theme.colors.textMuted)
			label.Position = UDim2.fromOffset(0, y)
			label.Size = UDim2.fromOffset(NAME - 6, h)
			label.Text = t("cat.filter." .. key)
		end
		local function option(name: string, text: string, on: boolean, act: () -> ())
			local w = math.ceil((utf8.len(text) or #text) * 7) + 18
			if x + w > FULL then
				x = NAME
				y += h + 4
			end
			local b = Theme.button(body, name, if on then GOLD else Theme.colors.panelLight)
			b.TextSize = 12
			b.Text = text
			b.Position = UDim2.fromOffset(x, y)
			b.Size = UDim2.fromOffset(w, h)
			b.Activated:Connect(function()
				act()
				changed()
			end)
			x += w + 5
		end
		local function limit(field: string)
			local box = Instance.new("TextBox")
			Theme.quickFocus(box)
			box.Name = "Box_" .. field
			box.BackgroundColor3 = Theme.colors.panel
			box.TextColor3 = Theme.colors.text
			box.PlaceholderColor3 = Theme.colors.textMuted
			box.PlaceholderText = t("cat.filter." .. field)
			box.Font = Theme.fonts.body
			box.TextSize = 12
			box.ClearTextOnFocus = false
			box.Text = if filter[field] then tostring(filter[field]) else ""
			box.Position = UDim2.fromOffset(x, y)
			box.Size = UDim2.fromOffset(84, h)
			Theme.corner(box, 8)
			box.Parent = body
			box.FocusLost:Connect(function()
				-- "1.500" e "$1.500" valem 1500.
				local digits = string.sub((string.gsub(box.Text, "%D", "")), 1, 9)
				local value = tonumber(digits)
				if value ~= filter[field] then
					filter[field] = value
					changed()
				end
			end)
			x += 89
		end
		section("done")
		option("ClearFilters", t("cat.filter.clear"), false, function()
			filter = { traits = {}, segments = {} }
		end)
		option("CloseFilters", t("cat.filter.close"), false, function()
			filterOpen = false
			sheet.Visible = false
		end)
		section("price")
		for _, order in { "cheap", "expensive" } do
			option("Order_" .. order, t("cat.filter." .. order), filter.order == order, function()
				filter.order = if filter.order == order then nil else order
			end)
		end
		option("Affordable", t("cat.filter.affordable"), filter.affordable == true, function()
			filter.affordable = not filter.affordable or nil
		end)
		limit("min")
		limit("max")
		section("size")
		for _, size in CatalogFind.SIZES do
			local text = if size == "big"
				then t("cat.filter.big")
				else (string.gsub(size, "x", "×"))
			option("Size_" .. size, text, filter.size == size, function()
				filter.size = if filter.size == size then nil else size
			end)
		end
		section("trait")
		for _, key in CatalogFind.TRAITS do
			option("Trait_" .. key, t("cat.trait." .. key), filter.traits[key] == true, function()
				filter.traits[key] = not filter.traits[key] or nil
			end)
		end
		section("segment")
		for _, seg in CatalogTags.SEGMENT_ORDER do
			local key = seg[1] :: string
			if seg[2] then
				option("Seg_" .. key, t("cat.seg." .. key), filter.segments[key] == true, function()
					filter.segments[key] = not filter.segments[key] or nil
				end)
			end
		end
		body.CanvasSize = UDim2.fromOffset(0, y + h)
	end

	filterButton.Activated:Connect(function()
		filterOpen = not filterOpen
		sheet.Visible = filterOpen
		if filterOpen then
			buildSheet()
		end
	end)

	-- ---------------------------------------------------------- nome da pasta
	local naming = Instance.new("Frame")
	naming.Name = "FolderSheet"
	naming.BackgroundColor3 = Theme.colors.background
	naming.AnchorPoint = Vector2.new(0, 1)
	-- No toque fica bem acima, para o teclado da tela não cobrir.
	naming.Position = UDim2.fromOffset(190, if o.touch then -150 else -16)
	naming.Size = UDim2.fromOffset(470, 64)
	naming.Visible = false
	naming.ZIndex = 7
	Theme.corner(naming, 14)
	Theme.stroke(naming)
	Theme.padding(naming, 10)
	naming.Parent = parent
	local nameBox = Instance.new("TextBox")
	Theme.quickFocus(nameBox)
	nameBox.Name = "FolderName"
	nameBox.BackgroundColor3 = Theme.colors.panel
	nameBox.TextColor3 = Theme.colors.text
	nameBox.PlaceholderColor3 = Theme.colors.textMuted
	nameBox.Font = Theme.fonts.body
	nameBox.TextSize = 14
	nameBox.ClearTextOnFocus = false
	nameBox.Text = ""
	nameBox.Size = UDim2.new(1, -196, 1, 0)
	Theme.corner(nameBox, 8)
	nameBox.Parent = naming
	local saveName = Theme.button(naming, "SaveFolder", Theme.colors.action)
	saveName.Position = UDim2.new(1, -188, 0, 0)
	saveName.Size = UDim2.new(0, 90, 1, 0)
	saveName.TextSize = 13
	local cancelName = Theme.button(naming, "CancelFolder", Theme.colors.panelLight)
	cancelName.Position = UDim2.new(1, -92, 0, 0)
	cancelName.Size = UDim2.new(0, 92, 1, 0)
	cancelName.TextSize = 13
	local renaming: string? = nil
	function askName(old: string?)
		renaming = old
		nameBox.Text = old or ""
		nameBox.PlaceholderText = t("cat.folder.name")
		saveName.Text = t("cat.folder.save")
		cancelName.Text = t("cat.folder.cancel")
		naming.Visible = true
		nameBox:CaptureFocus()
	end
	saveName.Activated:Connect(function()
		naming.Visible = false
		if nameBox.Text ~= "" and nameBox.Text ~= renaming then
			newFolder = FolderLogic.clean(nameBox.Text)
			o.saveFolder(nameBox.Text, renaming)
		end
	end)
	cancelName.Activated:Connect(function()
		naming.Visible = false
	end)

	-- Fecha o que abre por cima (sair do Construir).
	function self.closeSheets()
		filterOpen = false
		sheet.Visible = false
		naming.Visible = false
	end

	-- Peça escolhida no jogo (nil = nenhuma), com o desenho pronto dela.
	function self.select(id: string?, finish: any?)
		selected = id
		selectedFinish = finish
	end

	-- Guarda nas recentes (a mais nova primeiro, sem repetir).
	function self.used(id: string)
		local at = table.find(recent, id)
		if at then
			table.remove(recent, at)
		end
		table.insert(recent, 1, id)
		if #recent > 24 then
			table.remove(recent)
		end
	end

	-- Abre o catálogo onde a peça está (duplicar uma peça do mapa).
	function self.reveal(id: string)
		local tags = index.tags[id]
		if
			tags and not (mode == "browse" and query == "" and CatalogIndex.inPath(index, id, path))
		then
			open("browse", CatalogIndex.parent(tags.at[1]) or tags.at[1])
		end
		local family = index.families[id] or { id }
		for n, version in versionsOf(family) do
			if version.id == id and not version.finish then
				shown[family[1]] = n
			end
		end
	end

	-- Abre um caminho ou lista pelo nome (prévia e atalhos).
	function self.open(where: string)
		if where == "favorites" or where == "recent" or where == "gifts" or where == "all" then
			open(where)
		else
			open("browse", where)
		end
	end

	scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
		render()
	end)
	scroll:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		render()
	end)
	return self
end

return CatalogPanel
