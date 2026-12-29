--!strict
--[[
	HotelLogic: quartos, reservas, chaves temporárias e governança (cap. 8).

	Cada quarto (pid) tem capacidade e estado: livre (limpo), reservado,
	ocupado ou sujo. A reserva só pega quarto livre e limpo, do menor que
	cabe o grupo; um quarto reservado nunca vai para outro hóspede. No
	check-in o hóspede recebe um cartão (chave) com número novo; a saída
	invalida a chave e deixa o quarto sujo até a equipe arrumar.

	Salvo no perfil (shop.hotel): estadias atravessam saídas do jogador sem
	duplicar diária nem chave. Valores em $ inteiros; a "noite" do jogo dura
	NIGHT segundos.
]]

local HotelLogic = {}

HotelLogic.NIGHT = 60
HotelLogic.HOLD = 60 -- reserva sem check-in expira
HotelLogic.RATES = table.freeze({ [1] = 120, [2] = 180, [4] = 320 })

export type Room = {
	cap: number,
	status: "free" | "reserved" | "occupied" | "dirty",
	guest: number?,
	key: number?, -- número do cartão válido
	untilT: number?, -- fim da reserva (reserved) ou da estadia (occupied)
}
export type Hotel = {
	rooms: { [string]: Room },
	keySeq: number,
	guestSeq: number,
	stays: number,
}

function HotelLogic.new(): Hotel
	return { rooms = {}, keySeq = 0, guestSeq = 0, stays = 0 }
end

-- Diária pela capacidade (o maior degrau que não passa dela).
function HotelLogic.rate(cap: number): number
	local best = 0
	for c, price in HotelLogic.RATES do
		if c <= cap and price > best then
			best = price
		end
	end
	return best
end

-- Acompanha a planta: quarto novo entra livre; quarto removido encerra a
-- estadia (a chave deixa de valer). Devolve os quartos encerrados.
function HotelLogic.reconcile(h: Hotel, rooms: { [string]: number }): { string }
	local ended = {}
	for pid, cap in rooms do
		local r = h.rooms[pid]
		if not r then
			h.rooms[pid] = { cap = cap, status = "free" }
		else
			r.cap = cap
		end
	end
	for pid, r in h.rooms do
		if rooms[pid] == nil then
			if r.status == "occupied" then
				table.insert(ended, pid)
			end
			h.rooms[pid] = nil
		end
	end
	table.sort(ended)
	return ended
end

local function sortedPids(h: Hotel): { string }
	local ids = {}
	for pid in h.rooms do
		table.insert(ids, pid)
	end
	table.sort(ids)
	return ids
end

-- Reserva o menor quarto livre que cabe o grupo. Devolve pid e hóspede.
-- off: quartos sem acesso agora (não recebem hóspede novo).
function HotelLogic.reserve(
	h: Hotel,
	guests: number,
	now: number,
	off: { [string]: boolean }?
): (string?, number?)
	local best: string? = nil
	for _, pid in sortedPids(h) do
		local r = h.rooms[pid]
		if r.status == "free" and r.cap >= guests and not (off and off[pid]) then
			if best == nil or r.cap < h.rooms[best].cap then
				best = pid
			end
		end
	end
	if not best then
		return nil, nil
	end
	h.guestSeq += 1
	local r = h.rooms[best]
	r.status, r.guest, r.untilT = "reserved", h.guestSeq, now + HotelLogic.HOLD
	return best, h.guestSeq
end

-- Check-in do hóspede da reserva: cartão novo e valor da estadia.
function HotelLogic.checkIn(
	h: Hotel,
	pid: string,
	guest: number,
	nights: number,
	now: number
): (number?, number?)
	local r = h.rooms[pid]
	if not r or r.status ~= "reserved" or r.guest ~= guest then
		return nil, nil
	end
	if nights < 1 or nights % 1 ~= 0 then
		return nil, nil
	end
	h.keySeq += 1
	r.status, r.key, r.untilT = "occupied", h.keySeq, now + nights * HotelLogic.NIGHT
	return r.key, HotelLogic.rate(r.cap) * nights
end

-- O cartão abre a porta só enquanto for o cartão atual do quarto ocupado.
function HotelLogic.validKey(h: Hotel, pid: string, key: number): boolean
	local r = h.rooms[pid]
	return r ~= nil and r.status == "occupied" and r.key == key
end

-- Saída: invalida a chave e deixa o quarto sujo.
function HotelLogic.checkOut(h: Hotel, pid: string): boolean
	local r = h.rooms[pid]
	if not r or r.status ~= "occupied" then
		return false
	end
	r.status, r.key, r.guest, r.untilT = "dirty", nil, nil, nil
	h.stays += 1
	return true
end

-- Governança: só quarto sujo volta a ficar livre.
function HotelLogic.clean(h: Hotel, pid: string): boolean
	local r = h.rooms[pid]
	if not r or r.status ~= "dirty" then
		return false
	end
	r.status = "free"
	return true
end

-- Saídas vencidas e reservas esquecidas. Devolve os quartos que saíram.
function HotelLogic.tick(h: Hotel, now: number): { string }
	local out = {}
	for _, pid in sortedPids(h) do
		local r = h.rooms[pid]
		if r.status == "occupied" and r.untilT and now >= r.untilT then
			HotelLogic.checkOut(h, pid)
			table.insert(out, pid)
		elseif r.status == "reserved" and r.untilT and now >= r.untilT then
			r.status, r.guest, r.untilT = "free", nil, nil
		end
	end
	return out
end

function HotelLogic.dirtyRooms(h: Hotel): { string }
	local out = {}
	for _, pid in sortedPids(h) do
		if h.rooms[pid].status == "dirty" then
			table.insert(out, pid)
		end
	end
	return out
end

function HotelLogic.isValid(h: any): boolean
	if type(h) ~= "table" or type(h.rooms) ~= "table" then
		return false
	end
	for _, k in { "keySeq", "guestSeq", "stays" } do
		if type(h[k]) ~= "number" or h[k] < 0 then
			return false
		end
	end
	for pid, r in h.rooms do
		if type(pid) ~= "string" or type(r) ~= "table" or type(r.cap) ~= "number" then
			return false
		end
		local st = r.status
		if st ~= "free" and st ~= "reserved" and st ~= "occupied" and st ~= "dirty" then
			return false
		end
		if st == "occupied" and (type(r.key) ~= "number" or type(r.untilT) ~= "number") then
			return false
		end
		if (st == "reserved" or st == "occupied") and type(r.guest) ~= "number" then
			return false
		end
	end
	return true
end

return HotelLogic
