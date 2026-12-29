--!strict
--[[
	Ramps: traçado das rampas veiculares, em células, com giro 0 (a rampa sobe
	a partir do lado +Z da área ocupada).

	Cada pista começa em `x, z` (borda de baixo) andando para -Z e segue os
	trechos: { "line", comprimento } ou { "arc", raio, graus } (curva para -X).
	dir: "both" (mão dupla alternada), "up" ou "down".
	Peça nova: respeitar o raio mínimo do veículo (Infra.VEHICLES) e a altura
	livre onde a pista passa por cima dela mesma (RampSpec confere).
]]

local Ramps = {}

export type Lane = { x: number, z: number, width: number, dir: string, path: { { any } } }
export type Ramp = { lanes: { Lane }, truck: boolean, core: { number }? }

local function straight(x: number, length: number, width: number, dir: string): Lane
	return { x = x, z = length, width = width, dir = dir, path = { { "line", length } } }
end

Ramps.ITEMS = {
	ramp_straight = { lanes = { straight(1.5, 10, 3, "both") }, truck = false },
	ramp_up = { lanes = { straight(1.5, 10, 3, "up") }, truck = false },
	ramp_down = { lanes = { straight(1.5, 10, 3, "down") }, truck = false },
	-- Mão direita: quem sobe vai pela pista +X.
	ramp_wide = {
		lanes = { straight(4.5, 10, 3, "up"), straight(1.5, 10, 3, "down") },
		truck = false,
	},
	ramp_truck = { lanes = { straight(2.5, 14, 5, "both") }, truck = true },
	ramp_curve_90 = {
		lanes = {
			{
				x = 6.5,
				z = 8,
				width = 3,
				dir = "both",
				path = { { "line", 4 }, { "arc", 2.5, 90 }, { "line", 4 } },
			},
		},
		truck = false,
	},
	ramp_curve_180 = {
		lanes = {
			{
				x = 6.5,
				z = 8,
				width = 3,
				dir = "both",
				path = { { "line", 4 }, { "arc", 2.5, 180 }, { "line", 4 } },
			},
		},
		truck = false,
	},
	-- Uma volta inteira; `core` é o centro da coluna que segura a espiral.
	ramp_helix = {
		lanes = {
			{
				x = 6.5,
				z = 8,
				width = 3,
				dir = "both",
				path = { { "line", 4 }, { "arc", 2.5, 360 }, { "line", 4 } },
			},
		},
		truck = false,
		core = { 4, 4 },
	},
} :: { [string]: Ramp }

-- Trecho, em células, em que a inclinação cresce no começo e some no fim.
Ramps.EASE = 1.5
Ramps.STEP = 0.75 -- distância máxima entre pontos do traçado (células)
Ramps.SLAB = 0.8 -- espessura da laje da rampa (studs)

return Ramps
