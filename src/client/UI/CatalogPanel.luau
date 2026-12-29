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
	search: (query: string) -> { string },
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
	local mode = "browse" -- "browse" | "favorites" | "recent" | "gifts"
	local path = "structure.floors"
	local group: { [string]: string } = {} -- categoria -> modo da linha
	local query = ""
	local recent: { string } = {}
	local scrollAt: { [string]: number } = {}
	local lists: { { string } } = {} -- cartões da lista aberta
	local shown: { [string]: number } = {} -- primeira peça -> versão mostrada
	local selected: string? = nil
	local selectedFinish: any? = nil
	local signature, chipSignature = "", ""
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
		side.Position = UDim2.fromOffset(0, rowH + 4)
		side.Size = UDim2.new(0, sideW, 1, -(rowH + 4))
		row.Position = UDim2.fromOffset(left, 0)
		row.Size = UDim2.new(1, -(left + rightGap), 0, rowH)
		searchBox.Visible = not folded
		searchBox.Size = UDim2.fromOffset(sideW - 8, rowH)
		chips.Position = UDim2.fromOffset(rowH + 10, 0)
		chips.Size = UDim2.new(1, -(rowH + 92), 1, 0)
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
		star.Position = UDim2.new(1, -4, 0, 4)
		star.Size = if o.touch then UDim2.fromOffset(34, 30) else UDim2.fromOffset(26, 26)
		star.BackgroundTransparency = 1
		star.TextSize = 18
		star.Font = Theme.fonts.bold
		star.TextColor3 = GOLD
		star.ZIndex = 4
		star.Parent = button
		local count = Theme.label(button, "Count", 11, Theme.fonts.bold)
		count.Position = UDim2.fromOffset(9, 7)
		count.Size = UDim2.fromOffset(40, 16)
		count.ZIndex = 4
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
			self.layout(lastSide, lastRight)
			o.collapse(on)
		end
	end
	fold.Activated:Connect(function()
		setFolded(not folded)
		self.refresh()
	end)

	local function open(newMode: string, newPath: string?)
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
	local mains = CatalogIndex.mains(index)
	for n, node in mains do
		sideRow(3 + n, node.path, function()
			open("browse", node.path)
		end)
	end
	side.CanvasSize = UDim2.fromOffset(0, (3 + #mains) * (mainRowH + 3))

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
					width += chip(order, `{t(node.label)} ({node.count})`, on, false, function()
						open("browse", if on then level else node.path)
					end)
				end
			end
		else
			local label = if query ~= "" then "cat.results" else "cat." .. mode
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
			setFolded(false)
			self.refresh()
		end
	end)

	local function idsNow(): { string }
		if query ~= "" then
			return o.search(query)
		elseif mode == "recent" then
			return recent
		elseif mode == "favorites" or mode == "gifts" then
			local set: { [string]: any } = if mode == "favorites" then o.favorites() else o.gifts()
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

	local lastLocale = ""
	function self.refresh()
		local locale = t("cat.structure")
		local key = if query ~= ""
			then "search:" .. query
			else `{mode}:{if mode == "browse" then path else ""}`
		local ids = if mode == "browse" and query == "" and key == listKey then nil else idsNow()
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
		local chipKey = `{signature}|{group[mainOf(path)]}|{locale}`
		if chipKey ~= chipSignature then
			chipSignature = chipKey
			buildChips()
		end
		back.Visible = query ~= "" or mode ~= "browse" or string.find(path, "%.") ~= nil
		local before = if back.Visible then rowH + 10 else 0
		chips.Position = UDim2.fromOffset(before, 0)
		chips.Size = UDim2.new(1, -(before + 82), 1, 0)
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
		empty.Text = t(
			if query ~= ""
				then "cat.empty.search"
				elseif mode == "gifts" then "build.noGifts"
				elseif mode == "favorites" then "cat.empty.favorites"
				else "cat.empty.recent"
		)
		render(true)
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
		if where == "favorites" or where == "recent" or where == "gifts" then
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
