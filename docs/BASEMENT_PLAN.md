# Estacionamento no subsolo: o que falta para ligar

A diretriz de 2026-12-29 pede só a preparação da arquitetura. Nada disto está
ligado no jogo: construir abaixo do térreo continua recusado.

## Como fica guardado

O andar continua sendo o número `f` de cada peça: 0 é o térreo, -1 o primeiro
subsolo, -2 o segundo. A altura é sempre `f * FLOOR_HEIGHT`. Nenhuma peça que já
existe muda de lugar nem de número.

## O que já funciona com f negativo (com testes)

- Rota do carro pela rampa até o -1 (`Parking`), traçado das rampas e chaves.
- `EstateLogic.floorAllowed`: libera conforme `estate.basements` e
  `Estate.BASEMENT_FLOORS` (hoje 0, então nada é liberado).
- `BuildLogic`: piso exigido no subsolo, vão da escada e da rampa no térreo,
  poço do elevador passando pelos subsolos.
- `Access`: objeto no subsolo precisa de escada, rampa ou elevador; o vão fecha a
  passagem no térreo.
- `BuildService` e `AccessService`: os limites já saem de `Estate.BASEMENT_FLOORS`.

## O que falta

| Onde | Mudança |
|---|---|
| Chão da cidade | Recorte (ver abaixo) |
| `ProfileSchema` | Campo `estate.basements`, `f` negativo na validação e migração |
| `EstateService` | Compra do subsolo, com preço decidido pelo Breno |
| `ItemModel` (elevador) | Cabine e portas nos andares de baixo |
| `ElevatorController`, Construir e Expandir | Botões S1 e S2, e esconder o térreo ao olhar para baixo |
| Diagnóstico | Nome do andar ("Subsolo 1") no lugar do número |

## O problema do chão

O chão da cidade é uma peça grande por baixo de todos os terrenos. Sem abrir um
buraco nela, o subsolo ficaria dentro do chão: o carro atravessaria e a câmera não
veria nada. Proposta: recortar o ladrilho da cidade em volta dos dez terrenos e
dar a cada terreno a sua própria tampa, dividida em parcelas. A parcela com
subsolo troca a tampa inteira por pedaços em volta do vão da rampa. Precisa ser
medido no Studio, porque aumenta o número de peças do mapa.

## Progresso salvo

- Precisa de versão nova do perfil. Um perfil com `f = -1` lido por uma versão
  antiga do jogo seria recusado na validação, então voltar a versão depois de
  ligar o subsolo não é seguro.
- Migração: `estate.basements = 0` para todos. Nenhuma cobrança e nenhuma peça
  movida.
- Reservada a v12 (`MIGRATIONS[11]`). Ela só entra junto com o chão pronto: uma
  versão nova impede voltar atrás e hoje não traria nada ao jogador.

## Ordem sugerida

1. Chão recortado, medido no Studio, sem nada ligado.
2. Seletor de andar, câmera e elevador no cliente.
3. Perfil v12 e compra do subsolo, com `BASEMENT_FLOORS` ainda em 0.
4. `BASEMENT_FLOORS = 2` só na TESTE.

O preço de cada subsolo é decisão do Breno, antes do passo 3.
