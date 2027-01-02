# Frentes de trabalho em paralelo (desde 2026-12-29)

Pedido do Breno (2026-12-29 15:06 UTC): agentes em paralelo, integração
centralizada, um agente por vez no computador dele. Diretriz completa em
`docs/prompts/DIRETRIZ_2026-12-29_INFRA.md`.

| Frente (thread) | Cuida de | Arquivos principais |
|---|---|---|
| **Integração** ("Construir Empire Inc. no Roblox") | Junta código no main, publica na TESTE e confere o log. Clientes, funcionários, veículos em movimento, multidão (C2), shopping demonstrativo, sons, animações, acabamento visual. | ShopService, CustomerVisuals, CrowdController, GoodsController, DemoMall, DevToolsService |
| **Ruas, vagas e rampas** ("Construir ruas, vagas e rampas") | Vagas com a curva aprovada (docs/PARKING_CURVE.md), asfalto funcional e categoria Ruas e Infraestrutura, faixa de manobra, rampas, rede de navegação, regra de acesso dos objetos, avisos e Diagnóstico da empresa (§1–11, §16 das vagas). | BuildLogic, Catalog (itens novos no fim), novo Logic/ParkingLogic, novo Logic/NavLogic, BuildController (hologramas) |
| **Fornecedor e compras** ("Reformular fornecedor e compras") | Diretriz de 2027-01-01 (fornecedor), seções 1–8: compra por unidades, categorias, filtros, carrinho, entrega/retirada, GPS. | SupplyController, StockLogic, Products |
| **Máquinas automáticas** ("Criar máquinas automáticas de venda") | Diretriz de 2027-01-01 (expansão) §1, 2, 19, 22, 24, 25 e (fornecedor) §11, 18: máquinas de venda, autoatendimento, painel por equipamento. Ver docs/MACHINES.md. | Config/Machines, Config/VendingKits, Logic/MachineLogic, MachineService, MachineController, Catalog (fim), Store |
| **Recompensas, loja e menus** ("Criar recompensas, loja e menus") | Recompensas P1–P4 (docs/REWARDS_PLAN.md), loja premium e pacotes em modo de simulação (§12–15), menu gráfico, revisão da interface. Sem cobrança real. | ReceiptProcessor, MonetizationService, novas telas no cliente, Strings |
| **Marcas e açaiteria** ("Criar marcas próprias e Big Açaí") | Diretriz de 2027-01-02: marcas, Big Açaí, embalagens, montagem do copo. Ver docs/BRANDS.md. | Config/Brands, Config/BrandKits, CupBuild, GoodsBuild (cores), BrandController, CupController, RecipeLogic.ACAI |

Diretrizes de 2027-01-01: `docs/prompts/DIRETRIZ_2027-01-01_EXPANSAO.md` e
`docs/prompts/DIRETRIZ_2027-01-01_FORNECEDOR.md` ("tudo por categorias").

Qualidade e testes no Studio: thread do PC ("Preparar PC da empresa e
testar"), só quando a tela for liberada. Uma thread por vez no computador.

## Como as frentes mandam código

- PR pequeno contra `main`, com `stylua`, `selene`, `lune run tests/run.luau`
  e a fumaça passando. Avisar a integração. Só a integração junta e publica.
- Nunca mexer na branch `test` (ela publica na TESTE).
- Arquivos grandes compartilhados (Catalog, Strings, ShopService): só
  acrescentar no fim de listas e tabelas; não reordenar nem reformatar o que
  é de outra frente.

## Perfil salvo: versão e migração sem colisão

Hoje `ProfileSchema.CURRENT_VERSION = 10`.

1. Cada frente guarda seus dados numa chave própria no topo do perfil:
   `profile.parking` (ruas e vagas), `profile.rewards` e `profile.store`
   (recompensas e loja). Ninguém muda chave de outra frente.
2. Campo novo opcional com valor padrão lido no código (`x = p.parking or
   default`) não precisa de versão. Só sobe versão quando um dado salvo
   precisa ser transformado (ex.: vagas antigas viram desbloqueio
   permanente sem cobrança retroativa).
3. O PR escreve a migração como função nomeada (`migrateParking(p)`) e NÃO
   escolhe o número. A integração dá o número na hora de juntar
   (`MIGRATIONS[n]`, `CURRENT_VERSION = n + 1`), na ordem de chegada.
4. Toda migração tem teste em ProfileSchemaSpec com um perfil da versão
   anterior, e preserva dinheiro, itens e desbloqueios (diretriz: "Preservar
   os dados existentes").

Números já dados: **v11 (MIGRATIONS[10]) = vagas** (estate.spots e marca o=true nas
vagas antigas, sem cobrança). Recompensas e loja usam chaves opcionais
(`profile.rewards`, `profile.store`, `profile.gems`) conferidas no
ProfileSchema.validate, sem subir versão. Próximo número livre: v12.

## Vaga e carro (combinado com a frente de ruas)

- `Parking.find` mantém `{ pid, route }`; pontos da rota podem ter `f` (andar)
  e `y` (altura em studs). Quem ignora f e y continua certo no térreo.
- `Parking.find` e `survey` trazem também `exit` (da vaga até a rua) quando há
  rampa de mão única; sem `exit`, a saída é a rota de entrada ao contrário.
- `Parking.survey(layout, ...)` devolve o estado e o motivo de cada vaga numa
  busca só (a integração usa no ShopService em vez de buscar por cliente).
- `capacity(vagas operantes)` é função pura (3 / 5 por vaga / teto 200). A
  integração liga ao `sim.crowdCap` quando a medição permitir.
- A frente de ruas mexe só no estacionamento de Config/DemoMall.luau (asfalto,
  corredores de 3 blocos, ligação com a rua); o prédio é da integração.

## Rota de reserva a pé (para clientes e funcionários)

`AccessService.route(player, de, ate, who)` recebe e devolve pontos do mundo:
lista de `{ position, f, stairs? }`, na altura do piso, sem o ponto de partida.
`who` é "customer" ou "staff" (a equipe passa pela porta de doca). Sem caminho
devolve `nil` e o motivo: "from" ou "to" (nenhuma célula livre por perto),
"path" (não existe ligação a pé) ou "unloaded". `stairs = true` marca as duas
pontas de uma escada, com `f` do andar de cada uma. Não usa elevador nem rampa
de carro. A parte pura é `Logic/AccessRoute.find`. No shopping a rota mais lenta
medida no Lune levou cerca de 7 ms: usar só quando o PathfindingService falhar.
