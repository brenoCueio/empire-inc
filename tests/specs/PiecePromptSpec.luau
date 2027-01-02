--!nocheck
-- Aviso (E) das peças com StreamingEnabled: o modelo chega vazio, as partes
-- vêm depois, saem e voltam. Roda o módulo de verdade com um Roblox de mentira.
local fs = require("@lune/fs")
local luau = require("@lune/luau")

local function signal()
	local list = {}
	return {
		Connect = function(_, fn)
			list[fn] = true
			return {
				Disconnect = function()
					list[fn] = nil
				end,
			}
		end,
		fire = function(...)
			for fn in table.clone(list) do
				fn(...)
			end
		end,
	}
end

local function new(class, name)
	local o = { ClassName = class, Name = name or class, kids = {}, attrs = {} }
	o.ChildAdded, o.ChildRemoved, o.DescendantAdded = signal(), signal(), signal()
	o.Triggered = signal()
	function o.IsA(_, c)
		return c == class or (c == "BasePart" and class == "Part")
	end
	function o.GetAttribute(_, k)
		return o.attrs[k]
	end
	function o.GetChildren()
		return table.clone(o.kids)
	end
	function o.FindFirstChild(_, n, deep)
		for _, k in o.kids do
			local hit = if k.Name == n then k else deep and k:FindFirstChild(n, true)
			if hit then
				return hit
			end
		end
		return nil
	end
	function o.FindFirstChildWhichIsA(_, c)
		for _, k in o.kids do
			if k:IsA(c) then
				return k
			end
		end
		return nil
	end
	return setmetatable({}, {
		__index = o,
		__newindex = function(self, k, v)
			if k ~= "Parent" then
				o[k] = v
				return
			end
			local old = o.Parent
			if old then
				table.remove(old.kids, table.find(old.kids, self))
				old.ChildRemoved.fire(self)
			end
			o.Parent = v
			if v then
				table.insert(v.kids, self)
				v.ChildAdded.fire(self)
				local up = v
				while up do
					up.DescendantAdded.fire(self)
					up = up.Parent
				end
			end
		end,
	})
end

return function(t)
	local function world()
		local w = { items = new("Folder", "Items"), opened = 0, mode = "play" }
		local fakes = {
			PromptText = {
				set = function() end,
			},
			ClientState = {
				subscribe = function(fn)
					w.state = fn
				end,
			},
			Mode = {
				get = function()
					return w.mode
				end,
			},
			Territory = {
				items = function()
					return w.items
				end,
			},
		}
		local path = setmetatable({}, {
			__index = function(self, k)
				return fakes[k] or self
			end,
		})
		local chunk = luau.load(fs.readFile("src/client/PiecePrompt.luau"), {
			environment = {
				game = {
					GetService = function()
						return path
					end,
				},
				script = path,
				require = function(m)
					return m
				end,
				Instance = { new = new },
				Enum = { KeyCode = { E = "E" } },
				-- spawn roda até a primeira espera; a conferência periódica é chamada à mão.
				task = {
					defer = function(fn, ...)
						fn(...)
					end,
					spawn = function(fn)
						coroutine.wrap(fn)()
					end,
					wait = function()
						coroutine.yield()
					end,
				},
			},
		})
		w.start = function()
			return chunk().start({
				name = "Aviso",
				action = "a",
				object = "b",
				accepts = function(id)
					return id == "gas_pump"
				end,
				open = function()
					w.opened += 1
				end,
			})
		end
		w.piece = function(id)
			local m = new("Model")
			m.attrs.ItemId = id
			return m
		end
		return w
	end
	local function part(model)
		local p = new("Part", "Root")
		p.Parent = model
		return p
	end

	t.describe("Aviso das peças (PiecePrompt)", function()
		t.it("modelo que chega vazio ganha o aviso quando a parte chega", function()
			local w = world()
			w.start()
			local pump, other = w.piece("gas_pump"), w.piece("bench")
			pump.Parent, other.Parent = w.items, w.items
			t.eq(pump:FindFirstChild("Aviso", true), nil)
			part(pump)
			part(pump)
			part(other)
			local prompt = pump:FindFirstChild("Aviso", true)
			t.truthy(prompt)
			t.eq(other:FindFirstChild("Aviso", true), nil)
			prompt.Triggered.fire()
			t.eq(w.opened, 1)
			w.mode = "build"
			prompt.Triggered.fire()
			t.eq(w.opened, 1)
		end)
		t.it("a parte sai e volta: o aviso volta junto, um só", function()
			local w = world()
			local pump = w.piece("gas_pump")
			pump.Parent = w.items
			w.start()
			local root = part(pump)
			root.Parent = nil
			t.eq(pump:FindFirstChild("Aviso", true), nil)
			part(pump)
			part(pump)
			local n = 0
			for _, p in pump:GetChildren() do
				n += if p:FindFirstChild("Aviso") then 1 else 0
			end
			t.eq(n, 1)
		end)
		t.it("o terreno pode chegar depois, ou ser trocado", function()
			local w = world()
			local folder = w.items
			w.items = nil
			local check = w.start()
			local pump = w.piece("gas_pump")
			part(pump)
			pump.Parent = folder
			w.items = folder
			check()
			t.truthy(pump:FindFirstChild("Aviso", true))
		end)
	end)
end
