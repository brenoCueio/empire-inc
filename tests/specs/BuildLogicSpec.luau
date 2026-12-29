local Build = require("../../src/shared/Config/Build")
local Catalog = require("../../src/shared/Config/Catalog")
local Estate = require("../../src/shared/Config/Estate")
local BuildLogic = require("../../src/shared/Logic/BuildLogic")
local EstateLogic = require("../../src/shared/Logic/EstateLogic")

local function ctxFor(estate)
	return {
		getItem = Catalog.get,
		gridN = Estate.gridCells(),
		maxFloors = Estate.MAX_FLOORS,
		maxItems = Estate.MAX_ITEMS,
		ownsCell = function(x, z)
			return EstateLogic.ownsCell(estate, x, z, Estate)
		end,
		floorAllowed = function(f)
			return EstateLogic.floorAllowed(estate, f, Estate)
		end,
		sellRefund = Build.SELL_REFUND,
		undoWindow = Build.UNDO_WINDOW,
		paletteSize = #Build.PALETTE,
		materialCount = #Build.MATERIALS,
	}
end

-- Os testes usam a parcela do meio (2,2), liberada à parte: célula 40.
local C = 2 * Estate.PARCEL_CELLS
local function newEstate()
	local e = EstateLogic.new(Estate)
	e.parcels["2,2"] = true
	return e
end

return function(t)
	t.describe("Subsolo (desligado no jogo: Estate.BASEMENT_FLOORS)", function()
		local on: any = table.clone(Estate)
		on.BASEMENT_FLOORS = 2
		local function ctxDown(estate)
			local ctx: any = ctxFor(estate)
			ctx.basements = on.BASEMENT_FLOORS
			ctx.floorAllowed = function(f)
				return EstateLogic.floorAllowed(estate, f, on)
			end
			return ctx
		end
		t.it("no jogo de hoje nenhum andar negativo é aceito", function()
			t.eq(Estate.BASEMENT_FLOORS, 0)
			local e = newEstate()
			e.basements = 2
			t.falsy(EstateLogic.floorAllowed(e, -1, Estate))
			local ok, err = BuildLogic.validatePlace({}, ctxFor(e), "floor_wood", C, C, -1, 0, 1e9)
			t.eq(ok, false)
			t.eq(err, "floor_locked")
		end)
		t.it("libera só os subsolos comprados", function()
			local e = newEstate()
			t.falsy(EstateLogic.floorAllowed(e, -1, on))
			e.basements = 1
			t.truthy(EstateLogic.floorAllowed(e, -1, on))
			t.falsy(EstateLogic.floorAllowed(e, -2, on))
			e.basements = 9
			t.falsy(EstateLogic.floorAllowed(e, -3, on))
			t.eq(EstateLogic.topFloor(e, on), 0)
		end)
		t.it("exige piso, abre o vão no térreo e o elevador desce", function()
			local e = newEstate()
			e.basements = 1
			local ctx = ctxDown(e)
			local layout: { [string]: any } = {}
			local function place(id, x, z, f)
				return BuildLogic.validatePlace(layout, ctx, id, x, z, f, 0, 1e9)
			end
			local ok, err = place("stairs", C, C, -1)
			t.eq(err, "no_support")
			for x = 0, 9 do
				for z = 0, 9 do
					layout[`b{x}_{z}`] =
						{ i = "floor_wood", x = C + x, z = C + z, f = -1, r = 0, t = 0 }
				end
			end
			t.truthy((place("stairs", C, C, -1)))
			-- Objeto no térreo em cima do vão, antes ou depois da escada.
			layout.shelf = { i = "shelf", x = C, z = C, f = 0, r = 0, t = 0 }
			ok, err = place("stairs", C, C, -1)
			t.eq(err, "blocked")
			layout.shelf = nil
			layout.stairs = { i = "stairs", x = C, z = C, f = -1, r = 0, t = 0 }
			ok, err = place("shelf", C, C, 0)
			t.eq(err, "no_support")
			t.truthy((place("shelf", C + 5, C, 0)))
			layout.box = { i = "shelf", x = C + 6, z = C + 6, f = -1, r = 0, t = 0 }
			ok, err = place("elevator", C + 6, C + 6, 0)
			t.eq(ok, false)
			t.eq(err, "blocked", "o poço do elevador passa pelo subsolo")
		end)
	end)

	t.describe("BuildLogic caixa cercado", function()
		t.it("frente toda fechada por parede bloqueia; porta ou parede só atrás não", function()
			for r = 0, 3 do
				local e = newEstate()
				local ctx = ctxFor(e)
				local function door(id: string): boolean
					return id == "wall_door"
				end
				local till = BuildLogic.place(e, "checkout", C + 4, C + 4, 0, r, 0, 3, nil)
				local item = Catalog.get("checkout")
				local cells = BuildLogic.cells(item :: any, C + 4, C + 4, r)
				local inside = {}
				for _, c in cells do
					inside[`{c[1]},{c[2]}`] = true
				end
				local step = ({ [0] = { 0, 1 }, [1] = { -1, 0 }, [2] = { 0, -1 }, [3] = { 1, 0 } })[r]
				local frontR = ({ [0] = 2, [1] = 3, [2] = 0, [3] = 1 })[r]
				local backR = (frontR + 2) % 4
				-- Parede atrás (lado do operador) não bloqueia.
				for _, c in cells do
					if not inside[`{c[1] - step[1]},{c[2] - step[2]}`] then
						BuildLogic.place(e, "wall", c[1], c[2], 0, backR, 0, 3, nil)
					end
				end
				t.falsy(BuildLogic.frontBlocked(e.layout, ctx, till, door), `r={r} só atrás`)
				local last
				for _, c in cells do
					if not inside[`{c[1] + step[1]},{c[2] + step[2]}`] then
						last = BuildLogic.place(e, "wall", c[1], c[2], 0, frontR, 0, 3, nil)
					end
				end
				t.truthy(BuildLogic.frontBlocked(e.layout, ctx, till, door), `r={r} frente fechada`)
				local w = e.layout[last]
				e.layout[last] = nil
				t.falsy(BuildLogic.frontBlocked(e.layout, ctx, till, door), `r={r} um vão aberto`)
				BuildLogic.place(e, "wall_door", w.x, w.z, 0, w.r, 0, 3, nil)
				t.falsy(BuildLogic.frontBlocked(e.layout, ctx, till, door), `r={r} porta na frente`)
			end
		end)
	end)

	t.describe("BuildLogic mover em grupo", function()
		t.it("grupo vai inteiro ou nada muda", function()
			local e = newEstate()
			local ctx = ctxFor(e)
			local a = BuildLogic.place(e, "wall", C, C, 0, 0, 1, 3, nil)
			local b = BuildLogic.place(e, "wall", C + 1, C, 0, 0, 1, 3, nil)
			local blocker = BuildLogic.place(e, "wall", C + 3, C, 0, 0, 1, 3, nil)
			-- Andar 2 casas: b cairia em cima do bloqueio (C+3): recusa tudo.
			t.falsy(BuildLogic.validateMoveGroup(e.layout, ctx, { a, b }, 2, 0))
			-- Andar 1 casa: a vai para onde b estava (b também anda): pode.
			t.truthy(BuildLogic.validateMoveGroup(e.layout, ctx, { a, b }, 1, 0))
			-- Sem deslocamento, repetido ou desconhecido: recusa.
			t.falsy(BuildLogic.validateMoveGroup(e.layout, ctx, { a, b }, 0, 0))
			t.falsy(BuildLogic.validateMoveGroup(e.layout, ctx, { a, a }, 0, 1))
			t.falsy(BuildLogic.validateMoveGroup(e.layout, ctx, { "nada" }, 0, 1))
			t.falsy(BuildLogic.validateMoveGroup(e.layout, ctx, { a }, 0.5, 0))
			-- Para fora do terreno: recusa.
			t.falsy(BuildLogic.validateMoveGroup(e.layout, ctx, { a, b }, 0, -60))
			t.truthy(blocker ~= nil)
		end)

		t.it("copiar grupo: tudo ou nada, custo total e sem encostar no original", function()
			local e = newEstate()
			local ctx = ctxFor(e)
			local a = BuildLogic.place(e, "wall", C, C, 0, 0, 1, 3, nil)
			local b = BuildLogic.place(e, "wall", C + 1, C, 0, 0, 1, 3, nil)
			local price = (ctx.getItem("wall") :: any).price
			local ok, err, total =
				BuildLogic.validateCopyGroup(e.layout, ctx, { a, b }, 2, 0, math.huge)
			t.truthy(ok, err)
			t.eq(total, price * 2)
			-- Cópia em cima do próprio grupo: recusa.
			t.falsy(BuildLogic.validateCopyGroup(e.layout, ctx, { a, b }, 1, 0, math.huge))
			-- Sem dinheiro para tudo: recusa com o custo.
			local ok2, err2 = BuildLogic.validateCopyGroup(e.layout, ctx, { a, b }, 2, 0, price)
			t.falsy(ok2)
			t.eq(err2, "insufficient_funds")
			t.falsy(BuildLogic.validateCopyGroup(e.layout, ctx, { a, a }, 2, 0, math.huge))
			t.falsy(BuildLogic.validateCopyGroup(e.layout, ctx, { a }, 0, 0, math.huge))
			t.eq(BuildLogic.count(e.layout), 2) -- validar não mexe no layout
		end)
	end)

	t.describe("BuildLogic troca de parede por janela/porta", function()
		t.it("5 segmentos: janela dupla em 2-3, porta em 4, demais intactos", function()
			local e = newEstate()
			local ctx = ctxFor(e)
			for k = 0, 4 do
				BuildLogic.place(e, "wall", C + k, C, 0, 0, 1, 3, nil)
			end
			t.eq(
				select(
					2,
					BuildLogic.validatePlace(
						e.layout,
						ctx,
						"wall_window_double",
						C + 1,
						C,
						0,
						0,
						1e9
					)
				),
				"blocked"
			)
			local ok, err, pids, cost =
				BuildLogic.replacePlan(e.layout, ctx, "wall_window_double", C + 1, C, 0, 0, 1e9)
			t.truthy(ok, tostring(err))
			t.eq(#(pids :: any), 2)
			t.eq(cost, 200 - 2 * 60)
			for _, pid in pids :: any do
				e.layout[pid] = nil
			end
			BuildLogic.place(e, "wall_window_double", C + 1, C, 0, 0, 1, 3, nil)
			local ok2, _, pids2, cost2 =
				BuildLogic.replacePlan(e.layout, ctx, "wall_door", C + 3, C, 0, 0, 1e9)
			t.truthy(ok2)
			t.eq(#(pids2 :: any), 1)
			t.eq(cost2, Catalog.get("wall_door").price - 60)
			-- Janela dupla deslocada cortaria a outra janela pela metade: recusa.
			t.falsy(
				BuildLogic.replacePlan(e.layout, ctx, "wall_window_double", C + 2, C, 0, 0, 1e9)
			)
			-- Trocar parede pela mesma parede: recusa (não vira "mover de graça").
			t.falsy(BuildLogic.replacePlan(e.layout, ctx, "wall", C + 3, C, 0, 0, 1e9))
			-- Sem saldo para a diferença: recusa.
			t.eq(
				select(2, BuildLogic.replacePlan(e.layout, ctx, "wall_glass", C + 4, C, 0, 0, 0)),
				if Catalog.get("wall_glass").price > 60 then "insufficient_funds" else nil
			)
		end)

		t.it("objeto (não parede) no caminho não é substituído", function()
			local e = newEstate()
			local ctx = ctxFor(e)
			t.falsy(BuildLogic.replacePlan(e.layout, ctx, "wall_window", C, C, 0, 0, 1e9))
			t.falsy(BuildLogic.replacePlan(e.layout, ctx, "shelf", C, C, 0, 0, 1e9))
		end)
	end)

	t.describe("BuildLogic (construção na grade)", function()
		t.it("coloca um item na parcela central", function()
			local e = newEstate()
			local ctx = ctxFor(e)
			local ok, err = BuildLogic.validatePlace(e.layout, ctx, "wall", C, C, 0, 0, 1e9)
			t.truthy(ok, tostring(err))
			local pid = BuildLogic.place(e, "wall", C, C, 0, 0, 100)
			t.eq(pid, "p1")
			t.eq(BuildLogic.count(e.layout), 1)
		end)

		t.it(
			"recusa fora do território, em parcela não comprada e argumentos forjados",
			function()
				local e = newEstate()
				local ctx = ctxFor(e)
				t.eq(
					select(2, BuildLogic.validatePlace(e.layout, ctx, "wall", 0, 0, 0, 0, 1e9)),
					"not_owned"
				)
				t.eq(
					select(2, BuildLogic.validatePlace(e.layout, ctx, "wall", -1, C, 0, 0, 1e9)),
					"out_of_bounds"
				)
				t.eq(
					select(2, BuildLogic.validatePlace(e.layout, ctx, "wall", 100, C, 0, 0, 1e9)),
					"out_of_bounds"
				)
				t.eq(
					select(2, BuildLogic.validatePlace(e.layout, ctx, "nope", C, C, 0, 0, 1e9)),
					"item_unknown"
				)
				t.eq(
					select(2, BuildLogic.validatePlace(e.layout, ctx, 123, C, C, 0, 0, 1e9)),
					"item_unknown"
				)
				for _, bad in
					{ { 1.5, C, 0, 0 }, { C, C, 0, 4 }, { C, C, 0 / 0, 0 }, { "a", C, 0, 0 } }
				do
					t.eq(
						select(
							2,
							BuildLogic.validatePlace(
								e.layout,
								ctx,
								"wall",
								bad[1],
								bad[2],
								bad[3],
								bad[4],
								1e9
							)
						),
						"bad_args"
					)
				end
				t.eq(
					select(2, BuildLogic.validatePlace(e.layout, ctx, "wall", C, C, 1, 0, 1e9)),
					"floor_locked"
				)
				t.eq(
					select(2, BuildLogic.validatePlace(e.layout, ctx, "wall", C, C, 0, 0, 1)),
					"insufficient_funds"
				)
			end
		)

		t.it("item que atravessa para parcela não comprada é recusado", function()
			local e = newEstate()
			EstateLogic.buyFloor(e)
			local ctx = ctxFor(e)
			-- Escada 1×3 começando na última linha da parcela central.
			local z = C + Estate.PARCEL_CELLS - 1
			t.eq(
				select(2, BuildLogic.validatePlace(e.layout, ctx, "stairs", C, z, 0, 0, 1e9)),
				"not_owned"
			)
		end)

		t.it("piso e objeto dividem a célula; dois objetos não", function()
			local e = newEstate()
			local ctx = ctxFor(e)
			BuildLogic.place(e, "floor_wood", C, C, 0, 0, 1)
			t.truthy((BuildLogic.validatePlace(e.layout, ctx, "table", C, C, 0, 0, 1e9)))
			BuildLogic.place(e, "table", C, C, 0, 0, 1)
			t.eq(
				select(2, BuildLogic.validatePlace(e.layout, ctx, "chair", C, C, 0, 0, 1e9)),
				"blocked"
			)
			t.eq(
				select(2, BuildLogic.validatePlace(e.layout, ctx, "floor_tile", C, C, 0, 0, 1e9)),
				"blocked"
			)
		end)

		t.it("andar de cima: precisa do andar liberado e de piso embaixo dos objetos", function()
			local e = newEstate()
			EstateLogic.buyFloor(e)
			local ctx = ctxFor(e)
			local function why(id, x, z)
				return select(2, BuildLogic.validatePlace(e.layout, ctx, id, x, z, 1, 0, 1e9))
			end
			t.eq(why("plant", C, C), "no_support")
			BuildLogic.place(e, "floor_concrete", C, C, 1, 0, 1)
			t.eq(why("plant", C, C), nil)
			-- Mesa 2×2 precisa de piso nas 4 células.
			t.eq(why("table", C, C), "no_support")
			BuildLogic.place(e, "floor_slab", C + 4, C, 1, 0, 1)
			t.eq(why("table", C + 4, C), nil)
			local plantPid = BuildLogic.place(e, "plant", C, C, 1, 0, 1)
			-- Não dá para tirar o piso com a planta em cima.
			t.truthy(BuildLogic.supports(e.layout, ctx, "p1"))
			e.layout[plantPid] = nil
			t.falsy(BuildLogic.supports(e.layout, ctx, "p1"))
		end)

		t.it("paredes ficam nas bordas: cantos, móvel encostado e borda única", function()
			local e = newEstate()
			e.parcels["2,1"] = true
			e.parcels["1,2"] = true
			local ctx = ctxFor(e)
			local function why(id, x, z, r)
				return select(2, BuildLogic.validatePlace(e.layout, ctx, id, x, z, 0, r, 1e9))
			end
			BuildLogic.place(e, "wall", C, C, 0, 0, 1)
			-- Canto: outra parede na mesma célula, na borda do lado.
			t.eq(why("wall", C, C, 3), nil)
			BuildLogic.place(e, "wall", C, C, 0, 3, 1)
			-- Prateleira encostada na parede, na mesma célula.
			t.eq(why("shelf", C, C, 0), nil)
			-- A mesma borda vista da célula de trás (r = 2 em z - 1) já está ocupada.
			t.eq(why("wall_window", C, C - 1, 2), "blocked")
			-- E a borda lateral vista da célula vizinha (r = 1 em x - 1).
			t.eq(why("wall", C - 1, C, 1), "blocked")
			-- Porta dupla ocupa duas bordas seguidas.
			t.eq(why("wall_door_double", C, C, 0), "blocked")
			t.eq(why("wall_door_double", C + 1, C, 0), nil)
			t.eq(BuildLogic.edgeOf(C, C, 0), `h{C}`)
			t.eq(select(2, BuildLogic.edgeOf(C, C, 2)), C + 1)
		end)

		t.it("piso de andar alto com parede em cima não sai", function()
			local e = newEstate()
			EstateLogic.buyFloor(e)
			local ctx = ctxFor(e)
			local floorPid = BuildLogic.place(e, "floor_concrete", C, C, 1, 0, 1)
			t.eq(
				select(2, BuildLogic.validatePlace(e.layout, ctx, "wall", C + 1, C, 1, 0, 1e9)),
				"no_support"
			)
			BuildLogic.place(e, "wall", C, C, 1, 0, 1)
			t.truthy(BuildLogic.supports(e.layout, ctx, floorPid))
		end)

		t.it("mover: sem custo, ignora o próprio item, respeita as mesmas regras", function()
			local e = newEstate()
			EstateLogic.buyFloor(e)
			local ctx = ctxFor(e)
			local shelf = BuildLogic.place(e, "shelf", C, C, 0, 0, 1, 3, 2)
			BuildLogic.place(e, "plant", C + 5, C, 0, 0, 1)
			-- Mover 1 célula para o lado: sobrepõe a si mesmo, e isso pode.
			t.truthy(BuildLogic.validateMove(e.layout, ctx, shelf, C + 1, C, 0, 0))
			-- Girar no mesmo lugar também.
			t.truthy(BuildLogic.validateMove(e.layout, ctx, shelf, C, C, 0, 1))
			-- Parado no mesmo lugar e giro: não é movimento.
			t.eq(select(2, BuildLogic.validateMove(e.layout, ctx, shelf, C, C, 0, 0)), "bad_args")
			t.eq(
				select(2, BuildLogic.validateMove(e.layout, ctx, shelf, C + 4, C, 0, 0)),
				"blocked"
			)
			t.eq(select(2, BuildLogic.validateMove(e.layout, ctx, shelf, 0, 0, 0, 0)), "not_owned")
			t.eq(select(2, BuildLogic.validateMove(e.layout, ctx, shelf, C, C, 1, 0)), "no_support")
			t.eq(
				select(2, BuildLogic.validateMove(e.layout, ctx, "p99", C, C, 0, 0)),
				"item_unknown"
			)
			-- Piso alto que segura algo não sai do lugar.
			local floorPid = BuildLogic.place(e, "floor_concrete", C + 10, C, 1, 0, 1)
			BuildLogic.place(e, "plant", C + 10, C, 1, 0, 1)
			t.eq(
				select(2, BuildLogic.validateMove(e.layout, ctx, floorPid, C + 11, C, 1, 0)),
				"supports"
			)
			-- Aplicar mantém cor, material e hora da compra.
			BuildLogic.move(e, shelf, C + 1, C + 2, 0, 1)
			local entry = e.layout[shelf]
			t.eq(entry.x, C + 1)
			t.eq(entry.z, C + 2)
			t.eq(entry.r, 1)
			t.eq(entry.c, 3)
			t.eq(entry.m, 2)
			t.eq(entry.t, 1)
		end)

		t.it("escada exige o andar de cima liberado e reserva o piso lá", function()
			local e = newEstate()
			local ctx = ctxFor(e)
			t.eq(
				select(2, BuildLogic.validatePlace(e.layout, ctx, "stairs", C, C, 0, 0, 1e9)),
				"floor_locked"
			)
			EstateLogic.buyFloor(e)
			t.truthy((BuildLogic.validatePlace(e.layout, ctx, "stairs", C, C, 0, 0, 1e9)))
			BuildLogic.place(e, "stairs", C, C, 0, 0, 1)
			t.eq(
				select(2, BuildLogic.validatePlace(e.layout, ctx, "floor_wood", C, C, 1, 0, 1e9)),
				"blocked"
			)
		end)

		t.it("elevador só no térreo e ocupa a coluna em todos os andares", function()
			local e = newEstate()
			EstateLogic.buyFloor(e)
			local ctx = ctxFor(e)
			t.eq(
				select(2, BuildLogic.validatePlace(e.layout, ctx, "elevator", C, C, 1, 0, 1e9)),
				"bad_args"
			)
			t.truthy((BuildLogic.validatePlace(e.layout, ctx, "elevator", C, C, 0, 0, 1e9)))
			BuildLogic.place(e, "elevator", C, C, 0, 0, 1)
			t.eq(
				select(
					2,
					BuildLogic.validatePlace(e.layout, ctx, "floor_wood", C + 1, C + 1, 1, 0, 1e9)
				),
				"blocked"
			)
		end)

		t.it("rotação troca largura e profundidade", function()
			local stairs = Catalog.get("stairs")
			local w0, d0 = BuildLogic.footprint(stairs, 0)
			local w1, d1 = BuildLogic.footprint(stairs, 1)
			t.eq(w0, d1)
			t.eq(d0, w1)
		end)

		t.it("limite de itens por território", function()
			local e = newEstate()
			local ctx = ctxFor(e)
			ctx.maxItems = 2
			BuildLogic.place(e, "plant", C, C, 0, 0, 1)
			BuildLogic.place(e, "plant", C + 1, C, 0, 0, 1)
			t.eq(
				select(2, BuildLogic.validatePlace(e.layout, ctx, "plant", C + 2, C, 0, 0, 1e9)),
				"max_items"
			)
		end)

		t.it("retirar devolve o que foi pago; presente e peça de teste, nada", function()
			local item = Catalog.get("counter")
			local ctx = ctxFor(newEstate())
			local entry = { i = "counter", x = 0, z = 0, r = 0, t = 1000 }
			t.eq(BuildLogic.refundFor(entry, item, ctx), item.price)
			t.eq(BuildLogic.refundFor({ i = "counter", x = 0, z = 0, r = 0, t = 0 }, item, ctx), 0)
			local gift: any = { i = "counter", x = 0, z = 0, r = 0, t = 1000, g = true }
			t.eq(BuildLogic.refundFor(gift, item, ctx), 0)
			t.truthy(Build.SELL_REFUND <= 1, "nunca volta mais do que foi pago")
		end)

		t.it("trocar e retirar em círculo nunca dá lucro", function()
			local edges = {}
			for _, item in Catalog.all() do
				if item.layer == "edge" and item.w == 1 then
					table.insert(edges, item)
				end
			end
			for _, a in edges do
				for _, b in edges do
					if a.id ~= b.id then
						for _, how in { "pago", "presente", "teste" } do
							local e = newEstate()
							local ctx = ctxFor(e)
							local pid = BuildLogic.place(
								e,
								a.id,
								C,
								C,
								0,
								0,
								if how == "teste" then 0 else 9
							)
							if how == "presente" then
								e.layout[pid].g = true
							end
							local spent = if how == "pago" then a.price else 0
							local ok, _, _, cost =
								BuildLogic.replacePlan(e.layout, ctx, b.id, C, C, 0, 0, 1e9)
							if ok then
								local back = BuildLogic.refundFor(
									{ i = b.id, x = C, z = C, r = 0, t = 9 },
									b,
									ctx
								)
								t.eq(back, spent + (cost :: number), `{a.id} -> {b.id} ({how})`)
							end
						end
					end
				end
			end
		end)

		t.it("cor e material: só índices válidos", function()
			local ctx = ctxFor(newEstate())
			t.truthy(BuildLogic.validStyle(nil, nil, ctx))
			t.truthy(BuildLogic.validStyle(1, #Build.MATERIALS, ctx))
			t.falsy(BuildLogic.validStyle(0, nil, ctx))
			t.falsy(BuildLogic.validStyle(#Build.PALETTE + 1, nil, ctx))
			t.falsy(BuildLogic.validStyle(nil, 1.5, ctx))
			t.falsy(BuildLogic.validStyle("1", nil, ctx))
		end)

		t.it("cellAt é o inverso de localCenter e fica dentro da grade", function()
			local item = Catalog.get("stairs")
			for r = 0, 3 do
				local lx, lz = BuildLogic.localCenter(item, 10, 20, r, Estate.CELL)
				local x, z = BuildLogic.cellAt(item, lx, lz, r, Estate.CELL, Estate.gridCells())
				t.eq(x, 10)
				t.eq(z, 20)
			end
			local x, z = BuildLogic.cellAt(item, 9999, -50, 0, Estate.CELL, Estate.gridCells())
			local w, d = BuildLogic.footprint(item, 0)
			t.eq(x, Estate.gridCells() - w)
			t.eq(z, 0)
			t.eq(d, d)
		end)
	end)
end
