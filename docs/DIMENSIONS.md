# Padrão dimensional do Empire Tycoon Inc.

Valores em studs. A fonte de verdade no código é `src/shared/Config/Dimensions.luau`;
o catálogo (`Config/Catalog.luau`) e os modelos (`Build/ItemModel.luau`) usam esta tabela.
Todo asset importado é encaixado nestas medidas antes de entrar no jogo (ver `docs/ASSETS.md`).

## Régua: o personagem

| Medida | Valor | Observação |
| --- | --- | --- |
| Altura do personagem R15 padrão | ~5,5 | Base de tudo |
| Largura (ombros) | ~2,3 | Passagens têm no mínimo 3 de vão livre |
| 1 stud | ~0,32 m | Arredondado para ficar bom na câmera em terceira pessoa |

## Grade e andares

| Medida | Valor |
| --- | --- |
| Célula de construção | 4 × 4 |
| Parcela | 20 × 20 células = 80 × 80 |
| Território | 5 × 5 parcelas = 400 × 400 |
| Piso a piso (altura do andar) | 12 |
| Espessura do piso | 0,2 |

## Paredes, portas e janelas

| Medida | Valor | Observação |
| --- | --- | --- |
| Altura da parede | 12 | Encosta no piso do andar de cima, sem fresta |
| Espessura | 0,8 | Centrada na borda da célula e passa 0,4 de cada ponta: cantos fecham |
| Mureta / guarda-corpo | 3,5 | |
| Porta simples | vão 3 × 7,5 | 1 célula |
| Porta dupla | vão 7 × 7,5 | 2 células |
| Janela | peitoril 3, topo 9 | Vidro entre os dois |

## Escadas

| Medida | Valor |
| --- | --- |
| Largura × comprimento | 2 × 4 células (8 × 16) |
| Degraus | 16 de 0,75 de altura por 1 de piso (≈37°) |
| Rampa invisível | Sim: o personagem sobe andando, sem pular |
| Corrimão | 3 de altura; opção sem corrimão (escada aberta) |
| Chegada | Exatamente no piso do andar de cima, na borda do lado da rua (giro 0) |

## Móveis e equipamentos

| Item | Altura | Pegada (células) |
| --- | --- | --- |
| Balcão / caixa (tampo 3,2; com a registradora 4,2) | 4,2 | 2×1 / 3×1 |
| Mesa | 2,8 | 2×2 |
| Assento de cadeira | 1,7 | 1×1 |
| Prateleira / gôndola | 5,6 | 2×1 / 3×1 |
| Geladeiras (conjunto de 3 portas) | 6,5 | 3×1 |
| Porta-paletes | 9 | 3×1 |
| Elevador | 12 por andar | 2×2 |

## Logística e trânsito

| Item | Medida |
| --- | --- |
| Faixa de rua | 14 (rua com 36 de largura) |
| Vaga de estacionamento | 3 × 5 células (12 × 20) |
| Doca de carga | 3 × 2 células, plataforma a 4 (altura da carroceria) |
| Picape | 6,5 × 14 × 6 |
| Van | 7 × 16 × 8 |
| Caminhão | 9 × 30 × 12 |

## Assets importados

`ItemModel` encaixa o modelo na pegada e na altura do item (escala uniforme, lado
comprido do modelo no lado comprido do item). Na cidade, `AssetLibrary.place`
recebe altura e lado máximo. Se um modelo ficar visualmente errado no Studio,
ajuste a altura do item nesta tabela e no catálogo, não o modelo.
