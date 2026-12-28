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
	return panel
end

local function loadModal()
	local played = {}
	local env = setmetatable({
		script = { Parent = { Controllers = { SoundController = "SoundController" } } },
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
	return chunk(), played
end

return function(t)
	t.describe("Painéis (Modal)", function()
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
