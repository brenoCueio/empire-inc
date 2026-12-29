--!strict
--[[
	OrbitCamera: contas da câmera livre do Construir e do Expandir. Gira em
	volta de um ponto como a câmera do personagem: sobe até quase a vista de
	cima, desce até a altura dos olhos e olha para cima, sem furar o chão.
	Módulo PURO (só números).
]]

local OrbitCamera = {}

OrbitCamera.MIN_PITCH = math.rad(-60)
OrbitCamera.MAX_PITCH = math.rad(88)
OrbitCamera.MIN_DIST = 6
OrbitCamera.MAX_DIST = 420
OrbitCamera.HEAD = 4 -- o olhar mira esta altura acima do piso (studs)
OrbitCamera.CLEARANCE = 1 -- a câmera nunca desce mais que isto do piso
OrbitCamera.MOUSE_YAW = 0.007 -- radianos por pixel
OrbitCamera.MOUSE_PITCH = 0.006
OrbitCamera.TOUCH_SCALE = 1.15

-- Arrastar dx, dy pixels: direita gira, para cima olha mais para cima.
function OrbitCamera.drag(
	yaw: number,
	pitch: number,
	dx: number,
	dy: number,
	scale: number?
): (number, number)
	local k = scale or 1
	local y = (yaw - dx * OrbitCamera.MOUSE_YAW * k) % (2 * math.pi)
	return y, OrbitCamera.clampPitch(pitch + dy * OrbitCamera.MOUSE_PITCH * k)
end

function OrbitCamera.clampPitch(pitch: number): number
	return math.clamp(pitch, OrbitCamera.MIN_PITCH, OrbitCamera.MAX_PITCH)
end

function OrbitCamera.clampDistance(distance: number): number
	return math.clamp(distance, OrbitCamera.MIN_DIST, OrbitCamera.MAX_DIST)
end

-- Roda do mouse: cada passo muda a distância na mesma proporção.
function OrbitCamera.wheel(distance: number, steps: number): number
	return OrbitCamera.clampDistance(distance * 0.88 ^ steps)
end

-- Distância usada no quadro. Olhando para cima a câmera se aproxima do
-- ponto em vez de entrar no chão, como faz a do personagem.
function OrbitCamera.eyeDistance(distance: number, pitch: number): number
	if pitch >= 0 then
		return distance
	end
	local room = OrbitCamera.HEAD - OrbitCamera.CLEARANCE
	return math.min(distance, room / math.sin(-pitch))
end

-- Deslocamento no plano (x, z) para andar `side` à direita e `ahead` à frente.
function OrbitCamera.pan(yaw: number, side: number, ahead: number): (number, number)
	return side * math.cos(yaw) - ahead * math.sin(yaw),
		-side * math.sin(yaw) - ahead * math.cos(yaw)
end

-- Ângulo de partida igual ao de quem olha na direção (x, z).
function OrbitCamera.yawFor(lookX: number, lookZ: number): number
	return math.atan2(-lookX, -lookZ) % (2 * math.pi)
end

return OrbitCamera
