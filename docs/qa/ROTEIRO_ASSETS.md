# Roteiro de assets da Creator Store

Lista do que procurar e importar no Studio, em ordem de impacto na cena da
loja de esquina e nos segmentos. Quem executa é a thread do PC. Regras do
capítulo 11 do Prompt Mestre V50 e de `docs/ASSETS.md`.

Decisão do Breno (2026-12-28): meta inicial de **400 decorações de alta
qualidade** (2.000 fica como objetivo futuro) e aproveitar ao máximo os
recursos gratuitos e auditados da Creator Store.

## 1. Auditoria de cada item (obrigatória)

1. Só itens **gratuitos**, de criador identificável, com boa avaliação. Prefira
   criadores verificados e o próprio Roblox. Busque em inglês e em português.
2. Abra no place DEV (nunca direto na TESTE). Inspecione todos os
   descendentes: scripts, módulos, `require` por id, RemoteEvents, sons,
   ProximityPrompts, assentos, luzes, constraints e partículas.
3. **Apague todo script.** Se o item só funciona com script, ele é recusado.
   O teste `AssetsSpec` falha se sobrar script no `.rbxm`.
4. Ajuste: pivô na base e no centro, frente do item virada para **+Z local**
   (lado do cliente), escala pelas medidas de `docs/DIMENSIONS.md` (avatar de
   5,5 studs como régua), `Anchored = true`, colisão só onde a pessoa encosta,
   cores e materiais da paleta do jogo. Tire logotipos de marcas reais, textos
   em outro idioma e propaganda.
5. Limites: **adereço até 60 peças**, móvel até 120, veículo ou prédio até 300.
   Prefira MeshPart. Recuse o que tiver textura com marca de terceiros.
6. Exporte como `assets/<Categoria>/<Nome>.rbxm` e registre em
   `src/shared/Config/Assets.luau` (id, autor, licença, data, scripts removidos,
   peças). Achou e não importou ainda: anote como **candidato** na tabela do fim.
   Só vira **em uso** depois de importar, integrar e ver no Studio.
7. Mostruário: um print de dia e um de noite ao lado do avatar.

Sons: anote o id do áudio, o autor, a duração e o volume sugerido em
`src/shared/Config/Sounds.luau` (campo `id`). Enquanto o id for 0, o jogo
usa um som embutido do Roblox, então nada quebra.

Animações: o Roblox só toca animação **do dono da experiência ou do próprio
Roblox**. Animação de outro criador na Creator Store não toca na TESTE. Use
as do Roblox ou crie no Animation Editor e publique na conta do Breno. Anote o
id em `src/shared/Config/Sounds.luau`, na seção `ANIMATIONS`.

## 2. Prioridade A: loja de esquina (primeira cena que o jogador vê)

| # | Procurar (EN / PT) | Tamanho alvo | Uso no jogo (chave) |
| --- | --- | --- | --- |
| A1 | "checkout counter cash register" / "caixa de supermercado" | 8 × 4 × 4, até 120 peças | `furniture.counter` (já existe, trocar se o novo for melhor) |
| A2 | "grocery shelf gondola" / "gôndola mercado" | 8 × 3 × 7 | `furniture.shelf` |
| A3 | "glass door fridge drinks" / "geladeira expositora" | 4 × 3 × 8 | `furniture.fridge` |
| A4 | "chest freezer ice cream" / "freezer horizontal" | 6 × 3 × 3,5 | `furniture.freezer` (novo) |
| A5 | "shopping cart" / "carrinho de compras" | 2,5 × 4 × 3,5 | `props.cart` (novo: carrinhos e baia de carrinhos) |
| A6 | "shopping basket" / "cesta de compras" | 1,5 × 1 × 1 | `props.basket` (novo: pilha na entrada) |
| A7 | "cardboard box" / "caixa de papelão" | 2 × 2 × 2 | `props.box` (novo: caixas carregadas e no depósito) |
| A8 | "store awning" / "toldo de loja" | 8 × 3 × 2 | `props.awning` (novo) |
| A9 | "potted plant indoor" / "vaso de planta" | 2 × 2 × 4 | `nature.pottedPlant` (novo) |
| A10 | "atm machine" / "caixa eletrônico" (sem logotipo de banco real) | 3 × 2 × 6 | `furniture.atm` (novo) |

## 3. Prioridade B: rua e logística

| # | Procurar (EN / PT) | Tamanho alvo | Uso no jogo (chave) |
| --- | --- | --- | --- |
| B1 | "low poly car" (3 a 5 modelos diferentes) | 6 × 14 × 5, até 300 peças | `vehicles.carD`, `vehicles.carE` (trânsito) |
| B2 | "delivery van" / "van de entrega" | 7 × 16 × 8 | `vehicles.van` (frota) |
| B3 | "box truck" / "caminhão baú" | 9 × 26 × 11 | `vehicles.truck` (frota) |
| B4 | "pickup truck low poly" | 7 × 15 × 6 | `vehicles.pickup` |
| B5 | "warehouse pallet rack" / "porta-palete" | 8 × 4 × 10 | `furniture.rack` |
| B6 | "pallet jack" / "paleteira" | 2,5 × 5 × 4 | `props.palletJack` (novo, decoração do depósito) |
| B7 | "traffic light" / "semáforo" | 1 × 1 × 14 | `props.trafficLight` (novo: semáforos da cidade) |
| B8 | "fire hydrant", "trash can", "street sign" | adereço, até 60 peças | `props.*` (cidade) |
| B9 | "house low poly" (2 ou 3 casas e 1 prédio baixo) | até 300 peças | `buildings.houseD`, `buildings.shopFront` |

## 4. Prioridade C: segmentos

| # | Segmento | Procurar (EN / PT) | Uso no jogo (chave) |
| --- | --- | --- | --- |
| C1 | Restaurante e lanches | "commercial kitchen stove", "fryer", "restaurant table chairs" | `furniture.stove`, `furniture.fryer`, `furniture.diningSet` |
| C2 | Açaí e sorvete | "ice cream display", "blender counter" | `furniture.gelatoCase`, `props.blender` |
| C3 | Cafeteria | "espresso machine", "pastry display" | `props.espresso`, `furniture.pastryCase` |
| C4 | Moda | "clothing rack", "mannequin", "fitting room" | `furniture.clothesRack`, `props.mannequin` |
| C5 | Joalheria | "jewelry display case glass" | `furniture.jewelryCase` |
| C6 | Eletrônicos | "tv display wall", "phone display table" | `furniture.tvWall`, `furniture.phoneTable` |
| C7 | Cinema | "cinema seat", "popcorn machine", "ticket booth" | `furniture.cinemaSeat`, `props.popcorn` |
| C8 | Academia | "treadmill", "dumbbell rack", "bench press" | `furniture.treadmill`, `furniture.weights` |
| C9 | Hotel | "hotel bed", "reception desk", "luggage cart" | `furniture.hotelBed`, `furniture.reception` |
| C10 | Oficina e concessionária | "car lift", "tool cabinet", "tire stack" | `furniture.carLift`, `props.tools` |
| C11 | Banco | "bank counter", "vault door" (sem marca real) | `furniture.bankCounter`, `props.vault` |

## 5. Sons (todos com fallback; ordem de impacto)

### 5a. O que falta (lista curta, 2026-12-29)

Conferência dos 24 sons já trazidos: todos têm uso agora. Motor, freio e ré
tocavam em lugar nenhum e passaram a tocar na direção (motor muda de tom com
a velocidade). Chapa, liquidificador, pipoca, academia, sino do hotel e chave
da oficina passaram a tocar no lugar do item (3D, só o dono ouve). Faltam,
por ordem de impacto:

| # | Procurar | Duração | Chave | Situação hoje |
| --- | --- | --- | --- | --- |
| ~~F1~~ ligado 9112820612 (0bl) | "supermarket ambience" / "store interior ambience" (sem música, sem fala legível) | laço 30 a 90 s | `ambStore` | **mudo** dentro da empresa |
| ~~F2~~ ligado 9113866991 (0bl) | "notification chime" / "soft ui pop" | até 0,5 s | `notify` | bipe embutido do Roblox em todo aviso |
| ~~F3~~ ligado 9119625937 (0bl) | "espresso machine" / "coffee machine steam" | 1 a 3 s | `espresso` | **mudo** nas vendas da cafeteria |
| F4 | "fountain water loop" / "water stream" | laço | `water` (chave nova) | chafariz, vulcão e roda d'água sem som |
| F5 | "wooden creak loop" / "ferris wheel" | laço | `creak` (chave nova) | roda-gigante, balanços e moinho animados sem som |
| F6 | "ice cream scoop" | até 1 s | `scoop` (chave nova) | sorveteria usa o liquidificador |

F4 a F6 precisam de código depois de escolhidos (avisar a thread de
desenvolvimento com o id). Mesma auditoria da seção 1: só áudio com uso
liberado, autor e data anotados na linha da chave.

| # | Procurar | Duração | Chave em `Config/Sounds.luau` | Quando toca |
| --- | --- | --- | --- | --- |
| S1 | "cash register" / "cha ching" | até 1,5 s | `sale` | venda no balcão |
| S2 | "barcode scanner beep" | até 0,3 s | `scan` | cada item passado no caixa |
| S3 | "coin" / "money pickup" | até 0,8 s | `money` | dinheiro entra no saldo |
| S4 | "sliding door" | até 1,5 s | `doorSlide` | porta de vidro abre |
| S5 | "roller shutter" / "garage door" | 2 a 4 s | `shutter` | porta da doca |
| S6 | "cardboard box pick up", "box drop" | até 0,6 s | `boxPick`, `boxDrop` | pegar e largar caixa |
| S7 | "ui click", "ui open", "ui error" | até 0,3 s | `click`, `open`, `error` | botões e painéis |
| S8 | "level up" / "achievement" | até 2 s | `levelUp` | empresa sobe de nível |
| S9 | "place object" / "build" | até 0,5 s | `place`, `sell` | construir e vender item |
| S10 | "supermarket ambience" / "mall ambience" | laço 30 a 90 s | `ambStore` | dentro da empresa |
| S11 | "city ambience traffic" | laço 30 a 90 s | `ambCity` | na rua |
| S12 | "night crickets" | laço | `ambNight` | à noite |
| S13 | "engine idle", "brake", "reverse beep" | laço / curto | `engine`, `brake`, `reverse` | veículos |
| S14 | "frying", "blender", "espresso", "popcorn", "weights drop", "hotel bell", "air wrench" | curto ou laço | `fry`, `blend`, `espresso`, `popcorn`, `gym`, `bell`, `wrench` | segmentos |

## 6. Animações (do Roblox ou publicadas na conta do Breno)

| # | Animação | Chave | Observação |
| --- | --- | --- | --- |
| N1 | Carregar caixa (braços à frente) | `carry` | hoje os braços são posicionados por código |
| N2 | Repor prateleira | `stock` | estoquista e repositor |
| N3 | Passar item no caixa | `scan` | funcionário do caixa |
| N4 | Sentar | `sit` | cinema, restaurante, banco da praça |
| N5 | Cozinhar | `cook` | lanches e restaurante |
| N6 | Treinar (esteira, peso) | `gym` | academia |
| N7 | Acenar / comemorar | `cheer` | cliente satisfeito, subir de nível |

## 7. Registro de candidatos e itens em uso

| Chave | Id | Autor | Estado (candidato / em uso) | Peças | Scripts removidos | Data |
| --- | --- | --- | --- | --- | --- | --- |
| `furniture.freezer` | 10784955262 | pretztailz | em uso | 94 | 0 | 2026-12-28 |
| `furniture.atm` | 16392449897 | two_blacktea | em uso | 20 | 0 | 2026-12-28 |
| `furniture.rack` | 75551392146474 | JEFFY19245 | em uso | 40 | 0 | 2026-12-28 |
| `props.cart` | 440060223 | UltimatDragon4 | em uso (2 carrinhos e baia) | 60 | 0 | 2026-12-28 |
| `props.awning` | 6198115651 | Abnextro | em uso (postes próprios) | 4 | 0 | 2026-12-28 |
| `props.pallet` | 123396936487456 | RustyPeanuts3 | em uso | 28 | 0 | 2026-12-28 |
| caixas do palete e do porta-palete | 12084344112 | NickiBreeki | em uso | 1 | 0 | 2026-12-28 |
| `nature.pottedPlant` | 15415467 | farinhimlich | em uso (Planta e Planta grande) | 5 | 0 | 2026-12-28 |
| `furniture.counter` | 116873106188757 | cube3D | recusado: só funciona com scripts | - | - | 2026-12-28 |
| `vehicles.carD` | 6418239833 | Roblox | em uso (Sedan white: rua e carros de clientes) | 40 | 14 | 2026-12-28 |
| `vehicles.carE` | 6418239833 | Roblox | em uso (Sedan black) | 40 | 14 | 2026-12-28 |
| `vehicles.van` | 6433316269 | Roblox | importado, falta a frota usar a carroceria | 26 | 14 | 2026-12-28 |
| `vehicles.pickup` | 6418225759 | Roblox | importado, falta a frota usar a carroceria | 41 | 14 | 2026-12-28 |
| `furniture.fridge` | 10821124288 | pretztailz | importado como `furniture.fridgeSoda` | 72 | 0 | 2026-12-28 |
| `furniture.fridge` (leite) | 10821636591 | pretztailz | importado como `furniture.fridgeMilk` | 72 | 0 | 2026-12-28 |
| `furniture.shelf` | 5452093753 | jrex78 | importado como `furniture.shelfStore` | 27 | 0 | 2026-12-28 |
| `furniture.shelf` | 10463197885 | imliamob | importado como `furniture.shelfFood` | 5 | 0 | 2026-12-28 |
| `props.basket` | 112327883845967 | NoNa99 | importado como `props.basket` | 4 | 0 | 2026-12-28 |
| `props.basket` | 3354789028 | Ben123654 | importado como `props.basketRed` | 2 | 0 | 2026-12-28 |
| `vehicles.truck` | 7170735914 | alosks | importado como `vehicles.truck` | 4 | 0 | 2026-12-28 |

Prints da leva 1, com o modelo antigo atrás e o novo na frente: `docs/qa/roteiro-unico/assets-leva1-dia.jpg` e `assets-leva1-noite.jpg`.

Leva 2 (veículos): o kit de veículos do próprio Roblox baixa direto pelo `assetdelivery` sem login, e foi limpo no Lune. Ficou só a carroceria visível (sem chassi, assentos, scripts, sons, GUIs e restrições). Print: `docs/qa/roteiro-unico/assets-leva2-veiculos-dia.jpg`. Os modelos de outros criadores (geladeira, gôndolas, cestas e caminhão) não carregam nem pelo Command Bar ("Requester does not have permission for Asset"): foram inseridos pela Caixa de ferramentas do Studio, salvos num rbxl local e limpos no Lune. Print: `docs/qa/roteiro-unico/assets-leva2-lojas-dia.jpg`.
