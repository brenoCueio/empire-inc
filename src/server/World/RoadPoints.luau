--!strict
--[[
	RoadPoints: do trajeto em células (Parking, DriveThruLogic) para pontos do
	mundo, na altura da pista.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local City = require(ReplicatedStorage.Shared.Config.City)
local Estate = require(ReplicatedStorage.Shared.Config.Estate)

local RoadPoints = {}

local function at(territory: any, x: number, z: number, y: number?): Vector3
	local wx, wz = City.localToWorld(territory, x, z)
	return Vector3.new(wx, City.GROUND_Y + (if z >= 0 then 1.22 else 0.25) + (y or 0), wz)
end

function RoadPoints.of(territory: any, cells: { any }): { Vector3 }
	local list = {}
	for _, p in cells do
		table.insert(list, at(territory, (p.x + 0.5) * Estate.CELL, (p.z + 0.5) * Estate.CELL, p.y))
	end
	return list
end

-- Ponto da avenida em frente ao terreno, onde o carro aparece e some.
function RoadPoints.street(territory: any): Vector3
	return at(territory, City.TERRITORY / 2, -math.min(65, territory.driveLength + 16))
end

return RoadPoints
