# Estacionamento no subsolo: o que falta para ligar

A diretriz de 2026-12-29 pede só a preparação da arquitetura. Nada disto está
ligado no jogo: construir abaixo do térreo continua recusado.

## Como fica guardado

O andar continua sendo o número `f` de cada peça: 0 é o térreo, -1 o primeiro
subsolo, -2 o segundo. A altura é sempre `f * FLOOR_HEIGHT`. Nenhuma peça que já
existe muda de lugar nem de número.

## O que já funciona com f negativo

- `Parking.find`, `survey` e `check`: rota do carro pela rampa do térreo até o
  -1 e altura certa dos pontos (teste em `RampSpec`).
- `RampPath`: o traçado não depende do andar.
- `BuildLogic.cellKey`: a chave aceita andar negativo.

## O que precisa mudar

| Onde | Hoje | Mudança |
|---|---|---|
| `ProfileSchema` (validação) | `f` só de 0 para cima | Aceitar até `-ESTATE_MAX_BASEMENTS` e um campo `estate.basements` |
| `EstateLogic.floorAllowed` | recusa `f < 0` | Liberar conforme `estate.basements` |
| `BuildService` (3 validações e elevador) | mínimo 0 | Mínimo `-MAX_BASEMENTS` |
| `BuildLogic.validatePlace` | apoio só quando `f > 0` | Exigir piso também quando `f < 0` |
| `BuildLogic.claims`, `Access`, `Parking` | elevador ocupa de 0 a 9 | Começar no subsolo mais fundo liberado |
| `Access` | chão natural só no térreo; piso exigido só com `f > 0` | Exigir piso em todo `f ~= 0` |
| `AccessService.route` | andar mínimo 0 | Descobrir o andar sem esse limite |
| Construir (cliente) | seletor começa no térreo | Botões S1 e S2, e esconder o térreo ao olhar para baixo |
| `ElevatorController`, `ExpandController` | andares de 0 a 9 | Incluir os subsolos |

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
- O número da versão é dado pela integração ao juntar.

## Ordem sugerida

1. Chão recortado, medido no Studio, sem nada ligado.
2. Perfil novo, com `MAX_BASEMENTS = 0` (tudo pronto e desligado).
3. Construção, elevador e Diagnóstico com teste no -1.
4. Seletor de andar e câmera no Construir.
5. `MAX_BASEMENTS = 2` só na TESTE.

O preço de cada subsolo é decisão do Breno, antes do passo 5.
