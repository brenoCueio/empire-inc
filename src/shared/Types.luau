--!strict
--[[
	Types: tipos que cruzam a fronteira cliente/servidor.
	O formato completo do perfil salvo fica só no servidor
	(ServerScriptService.Server.Core.ProfileSchema).
]]

export type EstateState = {
	territoryId: string,
	parcels: { string }, -- "px,pz" liberadas
	floors: number,
	premiumFloors: boolean,
	topFloor: number, -- maior índice de andar liberado (0 = térreo)
	nextParcelPrice: number?,
	nextFloorNumber: number?,
	nextFloorPrice: number?,
	itemCount: number,
	maxItems: number,
	partCount: number, -- peças 3D (o que pesa no aparelho)
	maxParts: number,
	passes: { string }, -- Game Passes de território já entregues
	spots: number, -- vagas compradas (direito permanente)
	spotsInstalled: number, -- vagas que estão no terreno agora
}

-- Estado que o servidor envia ao cliente pelo remote StateSync.
export type ClientState = {
	environment: string,
	locale: string,
	folders: { { n: string, i: { [string]: boolean } } }?, -- pastas de favoritos
	favorites: { [string]: boolean }?, -- itens favoritos do catálogo do Construir
	swatches: { { c: number, m: number? } }?, -- cores salvas do pincel
	graphics: { p: string, o: { [string]: number }, v: { [string]: number } }?, -- Ajustes
	ui: { map: number, fold: boolean }?, -- minimapa (0 a 2) e menu recolhido
	personalCash: number,
	diamonds: number,
	devTools: boolean,
	sandbox: boolean?,
	tutorialStep: string,
	-- Território do jogador NESTE servidor (nil até carregar).
	estate: EstateState?,
	-- Últimas movimentações do patrimônio pessoal (mais recentes primeiro).
	recent: { { amount: number, reason: string, at: number } },
	-- Gráfico de Finanças: faixas de 10 min (entradas r, saídas e).
	finance: { { t: number, r: number, e: number } }?,
	totals: { businessCash: number, revenue: number, expenses: number, profit: number },
	businesses: {
		[string]: { cash: number, revenue: number, expenses: number, cogs: number?, bought: number? },
	},
	-- Loja (V0.3): depósito, capacidade e pedidos a caminho (ShopService).
	shop: {
		stock: { [string]: number },
		stored: number,
		pendingBoxes: number,
		capacity: number,
		hasDock: boolean,
		-- u unidades, o nº do pedido, s segundos de viagem, d veículo do motorista.
		pending: {
			{
				lot: string,
				p: string,
				b: number,
				eta: number,
				u: number?,
				o: number?,
				s: number?,
				d: string?,
			}
		},
		free: number?,
		dockOpen: { [string]: number }?,
		orders: { { o: number, l: { { p: string, u: number, g: number, c: number } } } }?,
		deliverySeconds: number?,
		pickup: { p: string, n: number, got: number, state: string? }?,
		level: number,
	}?,
	-- Picape (V0.3b): chamada, carga na caçamba e se está no pátio/na doca.
	vehicle: {
		spawned: boolean,
		cargo: { [string]: number },
		boxes: number,
		capacity: number,
		nearDC: boolean,
		nearDock: boolean,
		cargoOpen: { [string]: number }?,
		dock: { x: number, y: number, z: number }?,
	}?,
	-- Recompensas: quantas esperam hoje, presentes guardados e impulsos.
	rewards: {
		ready: number,
		inv: { [string]: number },
		pend: number,
		free: number,
		boost: { pct: number, left: number }?,
	}?,
	-- Evento em andamento: resgates prontos na aba Eventos.
	event: { id: string, ready: number }?,
	-- Presentes de campanha à espera, e se a conta abre o painel administrativo.
	campaigns: number?,
	admin: boolean?,
	-- Loja premium: modo de compra, vagas do jogador e últimas compras.
	premium: {
		mode: string,
		spots: number,
		hist: { { id: string, o: string, a: number, r: number, t: number, s: boolean } },
	}?,
	-- Objetivo que o jogador escolheu acompanhar na tela (nil = nenhum).
	mission: {
		id: string,
		icon: string,
		progress: number,
		target: number,
	}?,
	-- Operação da loja (V0.3): aberta, requisitos, nota, clientes, expositores.
	store: {
		open: boolean,
		level: number,
		xp: number,
		xpNext: number,
		prices: { [string]: { pct: number, price: number } },
		ready: boolean,
		req: { door: boolean, checkout: boolean, stocked: boolean },
		rating: number,
		ratings: number,
		stats: { sales: number, units: number, customers: number, lost: number },
		customers: number,
		queue: number,
		arrivals: number,
		checkouts: number,
		upkeep: number,
		shelves: {
			{
				pid: string,
				i: string?,
				kind: string,
				capacity: number,
				p: string?,
				u: number,
				assign: string?,
			}
		},
		stations: { { pid: string, menu: string, off: { string }, stock: { [string]: number } } }?,
	}?,
	-- Padaria (BakeryService): fornos, fornadas e o total assado e perdido.
	ovens: {
		{
			pid: string,
			item: string,
			num: number, -- nº entre os iguais
			stock: { [string]: number },
			off: { string }, -- receitas desligadas para o padeiro
			jobs: { { r: string, ends: number, seconds: number, ready: boolean } },
			have: { [string]: number }, -- unidades de cada receita na empresa
			homes: { [string]: boolean }, -- receitas com vitrine para o padeiro
		}
	}?,
	baked: { n: { [string]: number }, lost: { [string]: number } }?,
	-- Máquinas que vendem sozinhas (MachineService).
	machines: {
		{
			pid: string,
			item: string,
			num: number, -- nº entre as iguais
			status: string, -- on, off, blocked, empty
			level: number,
			cap: number, -- unidades por espaço
			seconds: number,
			rate: number, -- clientes por minuto
			slots: { { p: string?, u: number, f: string? } },
			price: number?, -- ficha (uso pago, sem mercadoria)
			by: number?,
			ask: boolean,
			upgrade: number?, -- preço do próximo nível
			today: { n: number, r: number, c: number },
			week: { n: number, r: number, c: number },
			total: { n: number, r: number, c: number },
			days: { { d: number, n: number, r: number, c: number } },
		}
	}?,
}

return nil
