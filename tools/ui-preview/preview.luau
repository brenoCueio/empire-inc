--[[
	Prévia da interface sem Roblox: monta as telas reais do cliente com
	objetos de mentira e escreve HTML (shot.js tira as imagens).
	Serve para achar texto cortado e sobreposição; NÃO substitui ver no Roblox
	(fontes, 3D e emojis são aproximados).
	Uso: lune run tools/ui-preview/preview <cena> <saida.html> [LxA] [touch] [en] [buttons]
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local stdio = require("@lune/stdio")
local roblox = require("@lune/roblox")
local task = require("@lune/task")

local sceneName, out = process.args[1], process.args[2]
local W, H = string.match(process.args[3] or "1280x720", "(%d+)x(%d+)")
W, H = tonumber(W), tonumber(H)
local touch, locale = false, "pt-br"
for _, a in process.args do
	touch = touch or a == "touch"
	locale = if a == "en" then "en" else locale
end

local UDim2, UDim, Vector2, Color3, Enum =
	roblox.UDim2, roblox.UDim, roblox.Vector2, roblox.Color3, roblox.Enum

-- ------------------------------------------------------------- instâncias
local Signal = {}
Signal.__index = Signal
function Signal.new()
	return setmetatable({ list = {} }, Signal)
end
function Signal:Connect(f)
	self.list[f] = true
	return {
		Connected = true,
		Disconnect = function()
			self.list[f] = nil
		end,
	}
end
Signal.Once = Signal.Connect
function Signal:Wait()
	return task.wait(1e6)
end
function Signal:Fire(...)
	for f in table.clone(self.list) do
		f(...)
	end
end

local EVENTS = {}
for name in
	string.gmatch(
		"AttributeChanged Activated MouseButton1Click MouseButton1Down MouseButton1Up MouseEnter MouseLeave InputBegan InputChanged InputEnded Changed ChildAdded ChildRemoved DescendantAdded DescendantRemoving AncestryChanged Destroying FocusLost Focused RenderStepped Heartbeat Stepped PreRender PostSimulation OnClientEvent CharacterAdded CharacterRemoving PlayerAdded PlayerRemoving Died Triggered PromptTriggered PromptShown PromptHidden WindowFocused WindowFocusReleased LastInputTypeChanged TouchTap TouchPan TouchPinch TouchLongPress TouchStarted TouchMoved TouchEnded TouchTapInWorld JumpRequest Completed Ended Event",
		"%S+"
	)
do
	EVENTS[name] = true
end

local DEFAULTS = {
	Visible = true,
	Enabled = true,
	Size = UDim2.new(0, 0, 0, 0),
	Position = UDim2.new(0, 0, 0, 0),
	AnchorPoint = Vector2.new(0, 0),
	BackgroundTransparency = 0,
	BackgroundColor3 = Color3.fromRGB(163, 162, 165),
	ZIndex = 1,
	LayoutOrder = 0,
	Rotation = 0,
	Text = "",
	TextSize = 14,
	TextColor3 = Color3.new(0, 0, 0),
	TextTransparency = 0,
	Scale = 1,
	ViewportSize = Vector2.new(W, H),
	AbsoluteSize = Vector2.new(400, 300),
	AbsolutePosition = Vector2.new(20, 20),
	CanvasPosition = Vector2.new(0, 0),
	TouchEnabled = touch,
	MouseEnabled = not touch,
	KeyboardEnabled = not touch,
}
local methods = {}
local meta = {}
local function instance(class, name)
	return setmetatable(
		{ ClassName = class, _p = { Name = name or class }, _kids = {}, _sig = {} },
		meta
	)
end
meta.__index = function(self, key)
	if methods[key] then
		return methods[key]
	end
	local value = self._p[key]
	if value ~= nil then
		return value
	end
	if EVENTS[key] then
		self._sig[key] = self._sig[key] or Signal.new()
		return self._sig[key]
	end
	for _, kid in self._kids do
		if kid._p.Name == key then
			return kid
		end
	end
	if key == "AbsoluteSize" and self.ClassName == "ScreenGui" then
		return Vector2.new(W, H)
	end
	if key == "AbsoluteSize" and self.ClassName == "ScrollingFrame" then
		return Vector2.new(W, 200)
	end
	return DEFAULTS[key]
end
meta.__newindex = function(self, key, value)
	local old = self._p[key]
	if key == "Parent" then
		if old then
			local at = table.find(old._kids, self)
			if at then
				table.remove(old._kids, at)
			end
		end
		if value then
			table.insert(value._kids, self)
		end
	end
	self._p[key] = value
	if old ~= value and self._sig["prop:" .. key] then
		self._sig["prop:" .. key]:Fire()
	end
end
function methods:GetPropertyChangedSignal(key)
	key = "prop:" .. key
	self._sig[key] = self._sig[key] or Signal.new()
	return self._sig[key]
end
function methods:GetChildren()
	return table.clone(self._kids)
end
function methods:GetDescendants()
	local all = {}
	local function walk(i)
		for _, k in i._kids do
			table.insert(all, k)
			walk(k)
		end
	end
	walk(self)
	return all
end
function methods:ClearAllChildren()
	for _, k in table.clone(self._kids) do
		k:Destroy()
	end
end
function methods:FindFirstChild(name, deep)
	for _, k in if deep then self:GetDescendants() else self._kids do
		if k._p.Name == name then
			return k
		end
	end
	return nil
end
function methods:IsFocused()
	return false
end
function methods:WaitForChild(name)
	local kid = self:FindFirstChild(name)
	if not kid then
		kid = instance("Folder", name)
		kid.Parent = self
	end
	return kid
end
function methods:FindFirstChildOfClass(class)
	for _, k in self._kids do
		if k.ClassName == class then
			return k
		end
	end
	return nil
end
methods.FindFirstChildWhichIsA = methods.FindFirstChildOfClass
function methods:IsA(class)
	local c = self.ClassName
	if class == "GuiButton" then
		return c == "TextButton" or c == "ImageButton"
	elseif class == "GuiObject" then
		return string.match(c, "^Text%u") ~= nil
			or string.match(c, "Frame$") ~= nil
			or string.match(c, "^Image") ~= nil
	end
	return c == class
end
function methods:IsDescendantOf()
	return true
end
function methods:Destroy()
	self.Parent = nil
end
function methods:Clone()
	local copy = instance(self.ClassName)
	for k, v in self._p do
		if k ~= "Parent" then
			copy._p[k] = v
		end
	end
	for _, k in self._kids do
		k:Clone().Parent = copy
	end
	return copy
end
function methods:GetAttribute(key)
	return self._p["@" .. key]
end
function methods:SetAttribute(key, value)
	self._p["@" .. key] = value
end
function methods:GetFocusedTextBox()
	return nil
end
function methods:GetTagged()
	return {}
end
function methods:GetPlayers()
	return {}
end
function methods:GetServerTimeNow()
	return os.time()
end
function methods:IsStudio()
	return true
end
function methods:FireServer(...)
	self:GetPropertyChangedSignal("server"):Fire(...)
end
for name in
	string.gmatch(
		"SetCoreGuiEnabled SetCore BindAction BindActionAtPriority UnbindAction BindToRenderStep UnbindFromRenderStep PreloadAsync Play Stop Pause AddTag RemoveTag CaptureFocus ReleaseFocus",
		"%S+"
	)
do
	methods[name] = function() end
end
function methods:GetInstanceAddedSignal()
	return Signal.new()
end
methods.GetInstanceRemovedSignal = methods.GetInstanceAddedSignal
methods.GetAttributeChangedSignal = methods.GetInstanceAddedSignal
-- Animação: vai direto ao fim.
function methods:Create(target, _, goals)
	local tween = instance("Tween")
	rawset(tween, "Play", function()
		for k, v in goals do
			target[k] = v
		end
		tween.Completed:Fire()
	end)
	return tween
end

local services = {}
local game = instance("DataModel", "game")
function methods:GetService(name)
	services[name] = services[name] or instance(name)
	return services[name]
end
local workspace = game:GetService("Workspace")
workspace.CurrentCamera = instance("Camera")
local player = instance("Player", "Prévia")
player.UserId = 1
player.Parent = game:GetService("Players")
game:GetService("Players").LocalPlayer = player
local playerGui = instance("PlayerGui")
playerGui.Parent = player

-- ---------------------------------------------------------------- módulos
local cache = {}
local overrides = {}
local scriptOf
local pathMeta = {}
pathMeta.__index = function(self, key)
	if key == "Parent" then
		return scriptOf((string.gsub(rawget(self, "path"), "/[^/]+$", "")))
	end
	return scriptOf(rawget(self, "path") .. "/" .. key)
end
function scriptOf(path)
	return setmetatable({ path = path }, pathMeta)
end
game:GetService("ReplicatedStorage")._p.Shared = scriptOf("src/shared")
local env
local function load(target)
	local path = if type(target) == "table" then rawget(target, "path") else target
	if overrides[path] then
		return overrides[path]
	end
	if cache[path] == nil then
		local file = path .. ".luau"
		if not fs.isFile(file) then
			file = path .. "/init.luau"
		end
		local own = table.clone(env)
		own.script = scriptOf(path)
		cache[path] = luau.load(fs.readFile(file), { debugName = file, environment = own })()
	end
	return cache[path]
end
env = {
	game = game,
	workspace = workspace,
	require = load,
	task = task,
	warn = warn,
	tick = os.clock,
	Instance = { new = instance },
	typeof = function(v)
		return if type(v) == "table" and getmetatable(v) == meta then "Instance" else typeof(v)
	end,
	TweenInfo = {
		new = function()
			return {}
		end,
	},
	RaycastParams = {
		new = function()
			return {}
		end,
	},
}
for _, name in
	{
		"UDim2",
		"UDim",
		"Vector2",
		"Vector3",
		"Color3",
		"Enum",
		"CFrame",
		"Font",
		"NumberRange",
		"NumberSequence",
		"NumberSequenceKeypoint",
		"ColorSequence",
		"ColorSequenceKeypoint",
		"Rect",
	}
do
	env[name] = roblox[name]
end
overrides["src/shared/Build/ItemModel"] = {
	build = function(_, item)
		local model = instance("Model", item.id)
		return model
	end,
	worldBounds = function()
		return roblox.Vector3.new(), roblox.Vector3.new(4, 4, 4)
	end,
}

-- ------------------------------------------------------------------ HTML
local function css(c)
	return string.format(
		"%d,%d,%d",
		math.round(c.R * 255),
		math.round(c.G * 255),
		math.round(c.B * 255)
	)
end
local function len(u)
	if u.Scale == 0 then
		return string.format("%.2fpx", u.Offset) -- % some em pai de altura automática
	end
	return string.format("calc(%.3f%% + %.2fpx)", u.Scale * 100, u.Offset)
end
local function escape(s)
	return (string.gsub(s, "[&<>]", { ["&"] = "&amp;", ["<"] = "&lt;", [">"] = "&gt;" }))
end
local ALIGN = {
	Left = "flex-start",
	Center = "center",
	Right = "flex-end",
	Top = "flex-start",
	Bottom = "flex-end",
}
local function name(e, default)
	return if e == nil then default else e.Name
end
local function emit(i, buffer, flow, cell)
	if not i:IsA("GuiObject") or not i.Visible then
		return
	end
	local mods = {}
	for _, k in i._kids do
		mods[k.ClassName] = k
	end
	local st = {}
	local function add(...)
		table.insert(st, string.format(...))
	end
	local size = if cell then cell else i.Size
	local auto = name(i._p.AutomaticSize, "None")
	local anchor = i.AnchorPoint
	if flow then
		add("position:relative;flex:none")
	else
		add("position:absolute;left:%s;top:%s", len(i.Position.X), len(i.Position.Y))
	end
	local autoX, autoY = string.find(auto, "X") ~= nil, string.find(auto, "Y") ~= nil
	add(if autoX then "min-width:%s;width:max-content" else "width:%s", len(size.X))
	add(if autoY then "min-height:%s;height:max-content" else "height:%s", len(size.Y))
	-- Proporção fixa: a altura manda (telas deitadas).
	if mods.UIAspectRatioConstraint then
		add("width:auto;aspect-ratio:%.3f", mods.UIAspectRatioConstraint.AspectRatio)
	end
	if mods.UISizeConstraint and mods.UISizeConstraint.MaxSize then
		local m = mods.UISizeConstraint.MaxSize
		add("max-width:%dpx;max-height:%dpx", math.min(m.X, 9999), math.min(m.Y, 9999))
	end
	add(
		"transform:translate(%.2f%%,%.2f%%) scale(%.3f) rotate(%ddeg);transform-origin:%d%% %d%%",
		if flow then 0 else -anchor.X * 100,
		if flow then 0 else -anchor.Y * 100,
		if mods.UIScale then mods.UIScale.Scale else 1,
		i.Rotation,
		anchor.X * 100,
		anchor.Y * 100
	)
	add("z-index:%d", i.ZIndex)
	if i.BackgroundTransparency < 1 then
		add("background:rgba(%s,%.2f)", css(i.BackgroundColor3), 1 - i.BackgroundTransparency)
	end
	if mods.UIGradient and i.BackgroundTransparency < 1 then
		local keys = mods.UIGradient.Color.Keypoints
		add(
			"background:linear-gradient(%ddeg,rgb(%s),rgb(%s))",
			90 + (mods.UIGradient.Rotation or 0),
			css(keys[1].Value),
			css(keys[#keys].Value)
		)
	end
	if mods.UICorner then
		add("border-radius:%s", len(mods.UICorner.CornerRadius or UDim.new(0, 8)))
	end
	if mods.UIStroke and mods.UIStroke.Enabled then
		local s = mods.UIStroke
		add(
			"box-shadow:0 0 0 %.1fpx rgba(%s,%.2f)",
			s.Thickness or 1,
			css(s.Color),
			1 - (s.Transparency or 0)
		)
	end
	local scroll = i.ClassName == "ScrollingFrame"
	if scroll then
		add("overflow:auto")
	elseif i.ClipsDescendants then
		add("overflow:hidden")
	end
	local inner = {}
	local p = mods.UIPadding
	local function pad(k)
		return if p and p[k] then p[k].Offset else 0
	end
	table.insert(buffer, `<div data-n="{escape(i.Name)}" style="{table.concat(st, ";")}">`)
	if i.ClassName == "ViewportFrame" then
		table.insert(buffer, '<div class="v3">3D</div>')
	end
	local text = i.Text
	if (i.ClassName == "TextBox") and text == "" then
		text = i._p.PlaceholderText or ""
	end
	if string.match(i.ClassName, "^Text") and text ~= "" then
		local font = name(i._p.Font, "GothamMedium")
		table.insert(
			buffer,
			string.format(
				'<div class="t%s" data-max="%d" style="%sjustify-content:%s;text-align:%s;align-items:%s;padding:%dpx %dpx %dpx %dpx;font-size:%.1fpx;font-weight:%d;color:rgba(%s,%.2f);white-space:%s"><span>%s</span></div>',
				if i._p.TextScaled then " fit" else "",
				if mods.UITextSizeConstraint then mods.UITextSizeConstraint.MaxTextSize else 100,
				if autoY
					then "position:relative;"
					elseif autoX then "position:relative;height:100%;"
					else "position:absolute;inset:0;",
				ALIGN[name(i._p.TextXAlignment, "Center")],
				string.lower(name(i._p.TextXAlignment, "Center")),
				ALIGN[name(i._p.TextYAlignment, "Center")],
				pad("PaddingTop"),
				pad("PaddingRight"),
				pad("PaddingBottom"),
				pad("PaddingLeft"),
				i.TextSize * 0.93,
				if font == "GothamBlack" then 900 elseif font == "GothamBold" then 700 else 500,
				css(i.TextColor3),
				1 - i.TextTransparency,
				if i._p.TextWrapped then "pre-wrap" else "pre",
				escape(text)
			)
		)
	end
	local list, gridLayout = mods.UIListLayout, mods.UIGridLayout
	local kids = i:GetChildren()
	local style = string.format(
		"position:%s;left:0;top:0;%s",
		if autoX or autoY or (scroll and (list or gridLayout)) then "relative" else "absolute",
		string.format(
			"margin:%dpx %dpx %dpx %dpx;",
			pad("PaddingTop"),
			pad("PaddingRight"),
			pad("PaddingBottom"),
			pad("PaddingLeft")
		)
	)
	if not autoX then
		style ..= `width:calc(100% - {pad("PaddingLeft") + pad("PaddingRight")}px);`
	end
	if not autoY then
		style ..= `height:calc(100% - {pad("PaddingTop") + pad("PaddingBottom")}px);`
	end
	if list or gridLayout then
		table.sort(kids, function(a, b)
			return (a.LayoutOrder or 0) < (b.LayoutOrder or 0)
		end)
	end
	if list then
		local horizontal = name(list._p.FillDirection, "Vertical") == "Horizontal"
		local x = ALIGN[name(list._p.HorizontalAlignment, "Left")]
		local y = ALIGN[name(list._p.VerticalAlignment, "Top")]
		style ..= `display:flex;flex-direction:{if horizontal then "row" else "column"};gap:{if list._p.Padding
			then list.Padding.Offset
			else 0}px;justify-content:{if horizontal then x else y};align-items:{if horizontal
			then y
			else x};`
		if list._p.Wraps then
			style ..= "flex-wrap:wrap;"
		end
	elseif gridLayout then
		local gap = gridLayout._p.CellPadding or UDim2.fromOffset(5, 5)
		style ..= `display:flex;flex-wrap:wrap;align-content:flex-start;gap:{gap.Y.Offset}px {gap.X.Offset}px;`
	end
	for _, k in kids do
		emit(
			k,
			inner,
			list ~= nil or gridLayout ~= nil,
			if gridLayout then gridLayout.CellSize else nil
		)
	end
	if #inner > 0 then
		table.insert(buffer, `<div style="{style}">{table.concat(inner)}</div>`)
	end
	table.insert(buffer, "</div>")
end

local function render()
	local screens = {}
	for _, g in playerGui._kids do
		if g.ClassName == "ScreenGui" and g.Enabled then
			table.insert(screens, g)
		end
	end
	table.sort(screens, function(a, b)
		return (a.DisplayOrder or 0) < (b.DisplayOrder or 0)
	end)
	local buffer = {}
	for _, g in screens do
		local s = g:FindFirstChildOfClass("UIScale")
		local k = if s then s.Scale else 1
		table.insert(
			buffer,
			`<div class="screen" style="width:{W / k}px;height:{H / k}px;transform:scale({k})">`
		)
		for _, child in g._kids do
			emit(child, buffer, false)
		end
		table.insert(buffer, "</div>")
	end
	fs.writeFile(
		out,
		`<!doctype html><meta charset=utf-8><style>*\{box-sizing:border-box}body\{margin:0;width:{W}px;height:{H}px;overflow:hidden;position:relative;background:linear-gradient(#86b7e8,#7fae76);font-family:Montserrat,'Liberation Sans','DejaVu Sans','Noto Color Emoji',sans-serif}.screen\{position:absolute;left:0;top:0;transform-origin:0 0;pointer-events:none}.t\{display:flex;line-height:1.2}.v3\{position:absolute;inset:8%;border:2px dashed #8fa3d8;border-radius:8px;color:#8fa3d8;display:flex;align-items:center;justify-content:center;font-size:12px}::-webkit-scrollbar\{display:none}</style>{table.concat(
			buffer
		)}`
	)
end

local scene = require("./scenes")[sceneName]
assert(scene, `cena desconhecida: {sceneName}`)
-- Telas com laço próprio seguram o processo: o erro da cena precisa encerrar.
local ok, problem = xpcall(scene, debug.traceback, {
	load = load,
	locale = locale,
	playerGui = playerGui,
	remote = function(remoteName)
		return game:GetService("ReplicatedStorage"):WaitForChild("Remotes"):WaitForChild(remoteName)
	end,
	wait = task.wait,
	-- Troca um módulo por outro (ex.: câmera, que a prévia não tem).
	stub = function(path, module)
		overrides[path] = module
	end,
	-- Toca num botão pelo nome, como o jogador faria.
	type = function(name, text)
		for _, d in playerGui:GetDescendants() do
			if d.Name == name and d.ClassName == "TextBox" then
				d.Text = text
				return
			end
		end
		error(`caixa não encontrada: {name}`)
	end,
	press = function(name)
		for _, d in playerGui:GetDescendants() do
			if d.Name == name and d.ClassName == "TextButton" then
				d.Activated:Fire()
				return
			end
		end
		error(`botão não encontrado: {name}`)
	end,
})
if not ok then
	stdio.ewrite(`{problem}\n`)
	process.exit(1)
end
-- `buttons`: em vez da imagem, aperta cada botão visível da cena e lista os que
-- dão erro ou não têm ação nenhuma.
local function visible(i)
	while i and i ~= playerGui do
		if i.ClassName == "ScreenGui" and not i.Enabled then
			return false
		elseif i.ClassName ~= "ScreenGui" and i.Visible == false then
			return false
		end
		i = i._p.Parent
	end
	return i == playerGui
end
if table.find(process.args, "buttons") then
	local seen, count, bad = {}, 0, 0
	-- Fechar e sair ficam para o fim: antes deles, tudo o que o painel mostra.
	local function leaves(b): boolean
		for _, word in { "Close", "Exit", "Back", "Fold", "home", "build", "expand" } do
			if string.find(b.Name, word, 1, true) then
				return true
			end
		end
		return false
	end
	local function crawl(limit, last)
		for _, b in playerGui:GetDescendants() do
			if
				b.ClassName == "TextButton"
				and not seen[b]
				and count < limit
				and leaves(b) == last
				and visible(b)
			then
				seen[b] = true
				count += 1
				local where = `{b.Name} "{b.Text}"`
				local wired = false
				for _, event in { "Activated", "InputBegan", "MouseButton1Click" } do
					wired = wired or (b._sig[event] and next(b._sig[event].list) ~= nil)
				end
				if not wired then
					bad += 1
					print(`SEM AÇÃO {sceneName}: {where}`)
				elseif b._sig.Activated then
					local ok, why = pcall(function()
						b.Activated:Fire()
						task.wait(0.02)
					end)
					if not ok then
						bad += 1
						print(`ERRO {sceneName}: {where}: {string.sub(tostring(why), 1, 200)}`)
					end
				end
			end
		end
	end
	for _ = 1, 3 do
		for _ = 1, 4 do
			crawl(600, false)
		end
		crawl(600, true)
	end
	print(`{sceneName}: {count} botões, {bad} com problema`)
	process.exit(0)
end
render()
process.exit(0)
