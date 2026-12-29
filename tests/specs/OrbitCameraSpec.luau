--!strict
-- Câmera livre do Construir: gira, inclina, aproxima e não fura o chão.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox") :: any
local Orbit = require("../../src/shared/Logic/OrbitCamera")

-- Roda o UI/BuildCamera de verdade com serviços falsos.
local function harness()
	local fire: { [string]: (...any) -> () } = {}
	local pressed: { [any]: boolean } = {}
	local function signal(name: string)
		return {
			Connect = function(_, fn)
				fire[name] = fn
				return {
					Disconnect = function()
						fire[name] = nil :: any
					end,
				}
			end,
		}
	end
	local uis: any = setmetatable({
		MouseBehavior = "Default",
		IsKeyDown = function()
			return false
		end,
		IsMouseButtonPressed = function(_, b)
			return pressed[b] == true
		end,
		GetFocusedTextBox = function()
			return nil
		end,
	}, {
		__index = function(_, k)
			return signal(k)
		end,
	})
	local camera: any = { CFrame = roblox.CFrame.new() }
	local shared = { Shared = { Logic = { OrbitCamera = "orbit" } } }
	local services: { [string]: any } = {
		UserInputService = uis,
		RunService = { RenderStepped = signal("frame") },
		Workspace = { CurrentCamera = camera },
		ReplicatedStorage = shared,
		Players = {
			LocalPlayer = {
				FindFirstChildOfClass = function()
					return nil
				end,
			},
		},
	}
	local enum = setmetatable({}, {
		__index = function(_, _group)
			return setmetatable({}, {
				__index = function(_, name)
					return name
				end,
			})
		end,
	})
	local source = fs.readFile("src/client/UI/BuildCamera.luau")
	local cam = (luau.load(source, {
		debugName = "BuildCamera",
		environment = {
			game = {
				GetService = function(_, name)
					return services[name]
				end,
			},
			Enum = enum,
			Vector3 = roblox.Vector3,
			Vector2 = roblox.Vector2,
			CFrame = roblox.CFrame,
			require = function()
				return Orbit
			end,
		},
	}) :: any)()
	cam.enter(roblox.Vector3.new(0, 0, 0), { minX = -200, maxX = 200, minZ = -200, maxZ = 200 }, 70)
	return cam, fire, pressed, uis, camera
end

return function(t: any)
	t.it("câmera: arrastar gira a volta toda e inclina até os limites", function()
		local yaw, pitch = 0, math.rad(35)
		for _ = 1, 400 do
			yaw = Orbit.drag(yaw, pitch, 10, 0)
			t.truthy(yaw >= 0 and yaw < 2 * math.pi, "giro sempre dentro de uma volta")
		end
		local _, up = Orbit.drag(0, pitch, 0, -5000)
		local _, down = Orbit.drag(0, pitch, 0, 5000)
		t.truthy(up == Orbit.MIN_PITCH, "arrastar para cima olha para cima")
		t.truthy(up < 0, "chega abaixo da linha dos olhos")
		t.truthy(down == Orbit.MAX_PITCH, "arrastar para baixo chega à vista de cima")
	end)
	t.it("câmera: nunca entra no chão, em nenhum ângulo ou zoom", function()
		for deg = -60, 88 do
			for _, dist in { 6, 25, 140, 420 } do
				local p = math.rad(deg)
				local height = Orbit.HEAD + math.sin(p) * Orbit.eyeDistance(dist, p)
				t.truthy(height >= Orbit.CLEARANCE - 1e-6, `{deg} graus a {dist}`)
			end
		end
	end)
	t.it("câmera: zoom vai e volta e respeita os limites", function()
		local d = Orbit.wheel(Orbit.wheel(100, 3), -3)
		t.truthy(math.abs(d - 100) < 1e-6, "volta ao mesmo lugar")
		t.truthy(Orbit.wheel(10, 100) == Orbit.MIN_DIST, "perto")
		t.truthy(Orbit.wheel(10, -100) == Orbit.MAX_DIST, "longe")
	end)
	t.it("câmera: andar para a frente segue o olhar", function()
		for deg = 0, 350, 10 do
			local lx, lz = math.sin(math.rad(deg)), math.cos(math.rad(deg))
			local dx, dz = Orbit.pan(Orbit.yawFor(lx, lz), 0, 1)
			t.truthy(math.abs(dx - lx) < 1e-6 and math.abs(dz - lz) < 1e-6, `{deg} graus`)
		end
	end)
	t.it("câmera: segurar o botão direito prende o mouse, gira e solta", function()
		local cam, fire, pressed, uis, camera = harness()
		fire.frame(0)
		local before = camera.CFrame.LookVector
		pressed.MouseButton2 = true
		fire.InputBegan({ UserInputType = "MouseButton2" }, false)
		fire.frame(0)
		t.eq(uis.MouseBehavior, "LockCurrentPosition", "sem prender, o Delta vem zero")
		fire.InputChanged(
			{ UserInputType = "MouseMovement", Delta = roblox.Vector3.new(100, -120, 0) },
			false
		)
		fire.frame(0)
		local after = camera.CFrame.LookVector
		t.truthy(after.Y > before.Y, "mouse para cima olha mais para cima")
		t.truthy(math.abs(after.X - before.X) > 0.1, "girou")
		pressed.MouseButton2 = nil
		fire.InputEnded({ UserInputType = "MouseButton2" })
		t.eq(uis.MouseBehavior, "Default", "solta o mouse")
		-- Botão solto fora da janela: o quadro seguinte devolve o mouse.
		pressed.MouseButton2 = true
		fire.InputBegan({ UserInputType = "MouseButton2" }, false)
		fire.frame(0)
		pressed.MouseButton2 = nil
		fire.frame(0)
		t.eq(uis.MouseBehavior, "Default", "não fica preso")
		pressed.MouseButton2 = true
		fire.InputBegan({ UserInputType = "MouseButton2" }, false)
		fire.frame(0)
		cam.exit()
		t.eq(uis.MouseBehavior, "Default", "sair devolve o mouse")
	end)
	t.it("câmera: toque usa só o que mudou, um dedo gira e dois movem", function()
		local _, fire, _, _, camera = harness()
		local V2 = roblox.Vector2
		fire.frame(0)
		local p0 = camera.CFrame.Position
		fire.TouchPan({ 1, 2 }, V2.new(0, 0), nil, "Begin", false)
		fire.TouchPan({ 1, 2 }, V2.new(50, 0), nil, "Change", false)
		fire.frame(0)
		local p1 = camera.CFrame.Position
		fire.TouchPan({ 1, 2 }, V2.new(50, 0), nil, "Change", false)
		fire.frame(0)
		t.truthy((p1 - p0).Magnitude > 1, "dois dedos movem")
		t.truthy((camera.CFrame.Position - p1).Magnitude < 1e-3, "dedo parado, câmera parada")
		local look = camera.CFrame.LookVector
		fire.TouchPan({ 1 }, V2.new(0, 0), nil, "Begin", false)
		fire.TouchPan({ 1 }, V2.new(80, 0), nil, "Change", false)
		fire.frame(0)
		t.truthy((camera.CFrame.LookVector - look).Magnitude > 0.1, "um dedo gira")
	end)
end
