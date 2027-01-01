--[[
	Modal: um painel grande por vez. Roda o módulo real do cliente com
	painéis falsos. Caso do reteste 0g: painel registrado SEM onHide
	(Mapa, Fornecedor, Códigos, Ajustes) também precisa fechar.
]]
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local function fakePanel(name: string)
	local listeners = {}
	local state = { Visible = false, Name = name }
	local panel = setmetatable({}, {
		__index = function(_, k)
			if k == "FindFirstChildOfClass" then
				return function(_, class)
					return if class == "UIScale" then state.scale else nil
				end
			end
			if k == "GetPropertyChangedSignal" then
				return function(_, _prop)
					return {
						Connect = function(_, fn)
							table.insert(listeners, fn)
						end,
					}
				end
			end
			return state[k]
		end,
		__newindex = function(_, k, v)
			local changed = state[k] ~= v
			state[k] = v
			if changed and k == "Visible" then
				for _, fn in listeners do
					fn()
				end
			end
		end,
	})
	return panel, state
end

local function loadModal()
	local played = {}
	local tweens = {}
	local mouse: any = { step = nil, MouseBehavior = "Default", clicks = 0 }
	mouse.signal = {
		Connect = function()
			mouse.clicks += 1
			return {
				Disconnect = function()
					mouse.clicks -= 1
				end,
			}
		end,
	}
	local env = setmetatable({
		script = {
			Parent = {
				ClientState = "ClientState",
				Controllers = { SoundController = "SoundController" },
			},
		},
		game = {
			GetService = function(_, name)
				if name == "UserInputService" then
					mouse.InputBegan = mouse.signal
					return mouse
				end
				return {
					Create = function(_, target, _, goal)
						table.insert(tweens, { target = target, goal = goal, from = target.Scale })
						return { Play = function() end }
					end,
					BindToRenderStep = function(_, _, _, fn)
						mouse.step = fn
					end,
					UnbindFromRenderStep = function()
						mouse.step = nil
					end,
				}
			end,
		},
		TweenInfo = { new = function() end },
		Enum = {
			EasingStyle = {},
			EasingDirection = {},
			RenderPriority = { Last = { Value = 2000 } },
			MouseBehavior = { LockCenter = "LockCenter", Default = "Default" },
		},
		Instance = {
			new = function()
				return setmetatable({}, {
					__newindex = function(self, k, v)
						rawset(self, k, v)
						if k == "Parent" then
							v.scale = self
						end
					end,
				})
			end,
		},
		require = function(_)
			return {
				play = function(key)
					table.insert(played, key)
				end,
			}
		end,
	}, { __index = _G })
	local source = fs.readFile("src/client/Modal.luau")
	local chunk = luau.load(source, { debugName = "Modal", environment = env })
	return chunk(), played, tweens, mouse
end

return function(t)
	t.describe("Painéis (Modal)", function()
		t.it("painel aberto solta o mouse da primeira pessoa; fechado, não mexe", function()
			local Modal, _, _, mouse = loadModal()
			local finance, lift = fakePanel("Finance"), fakePanel("Lift")
			Modal.register(finance)
			Modal.needsMouse(lift)
			t.eq(mouse.step, nil)
			finance.Visible = true
			mouse.MouseBehavior = "LockCenter"
			mouse.step()
			t.eq(mouse.MouseBehavior, "Default")
			-- Girar com o botão direito continua preso onde está.
			mouse.MouseBehavior = "LockCurrentPosition"
			mouse.step()
			t.eq(mouse.MouseBehavior, "LockCurrentPosition")
			finance.Visible = false
			t.eq(mouse.step, nil)
			t.eq(mouse.clicks, 0)
			lift.Visible = true
			t.truthy(mouse.step, "elevador também solta o mouse")
			lift.Visible = false
			t.eq(mouse.step, nil)
		end)

		t.it("abrir um painel sem onHide fecha os outros e é fechado pelos outros", function()
			local Modal, played = loadModal()
			local hidden = 0
			local supply, map, company = fakePanel("Supply"), fakePanel("Map"), fakePanel("Company")
			Modal.register(supply)
			Modal.register(map)
			Modal.register(company, function()
				hidden += 1
			end)
			supply.Visible = true
			map.Visible = true
			t.eq(supply.Visible, false, "Fornecedor devia fechar ao abrir o Mapa")
			company.Visible = true
			t.eq(map.Visible, false, "Mapa devia fechar ao abrir Minha empresa")
			t.truthy(Modal.anyOpen(), "anyOpen vê o painel aberto")
			company.Visible = false
			t.eq(hidden, 1)
			t.falsy(Modal.anyOpen(), "nada aberto")
			t.truthy(#played >= 3, "som de abrir")
		end)

		t.it("todo painel abre com a animação, uma vez por abertura", function()
			local Modal, _, tweens = loadModal()
			local plain = fakePanel("Map")
			local own, ownState = fakePanel("Finance")
			ownState.scale = { Scale = 1 } -- UI/Panel já traz a própria
			Modal.register(plain)
			Modal.register(own)
			plain.Visible = true
			t.eq(#tweens, 1)
			t.truthy(tweens[1].from < 1, "começa menor")
			t.eq(tweens[1].goal.Scale, 1, "termina no tamanho certo")
			own.Visible = true
			t.eq(#tweens, 1, "painel com animação própria não ganha outra")
		end)

		t.it("HUD volta só quando o último painel fecha, mesmo sem onHide", function()
			local Modal = loadModal()
			local back = 0
			Modal.setAllClosed(function()
				back += 1
			end)
			local codes = fakePanel("Codes")
			Modal.register(codes)
			codes.Visible = true
			t.truthy(Modal.anyOpen())
			codes.Visible = false
			t.eq(back, 1)
		end)
	end)
end
