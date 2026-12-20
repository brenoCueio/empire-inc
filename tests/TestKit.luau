--!strict
-- TestKit: mini framework de testes para rodar no Lune (sem Roblox).
-- Uso em um spec: return function(t) t.it("faz algo", function() t.eq(1, 1) end) end

local TestKit = {}

export type Kit = {
	describe: (name: string, fn: () -> ()) -> (),
	it: (name: string, fn: () -> ()) -> (),
	eq: (actual: any, expected: any, message: string?) -> (),
	truthy: (value: any, message: string?) -> (),
	falsy: (value: any, message: string?) -> (),
}

function TestKit.new(): (Kit, () -> (number, number, { string }))
	local prefix: { string } = {}
	local passed, failed = 0, 0
	local failures: { string } = {}

	local function fail(message: string)
		error(message, 3)
	end

	local kit: Kit = {
		describe = function(name, fn)
			table.insert(prefix, name)
			fn()
			table.remove(prefix)
		end,
		it = function(name, fn)
			local fullName = table.concat(prefix, " > ") .. " > " .. name
			local ok, err = pcall(fn)
			if ok then
				passed += 1
				print("  ok   " .. fullName)
			else
				failed += 1
				table.insert(failures, fullName .. "\n       " .. tostring(err))
				print("  FAIL " .. fullName .. "\n       " .. tostring(err))
			end
		end,
		eq = function(actual, expected, message)
			if actual ~= expected then
				fail(
					`{message or "eq"}: esperado {tostring(expected)}, recebido {tostring(actual)}`
				)
			end
		end,
		truthy = function(value, message)
			if not value then
				fail(`{message or "truthy"}: recebido {tostring(value)}`)
			end
		end,
		falsy = function(value, message)
			if value then
				fail(`{message or "falsy"}: recebido {tostring(value)}`)
			end
		end,
	}

	return kit, function()
		return passed, failed, failures
	end
end

return TestKit
