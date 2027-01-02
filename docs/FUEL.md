# Posto: frentista, serviços, cobertura e totem

Números da regra de verdade (`lune run tools/fuel_sim`, 10 horas de jogo por
célula, 11 segundos da rua à baia, tanque sempre cheio). Lucro por minuto, em
quatro movimentos: 92% (o menor possível, cobrando estacionamento de todos),
100%, 130% (campanha) e 200% (teto da divulgação).

| | 92% | 100% | 130% | 200% |
|---|---|---|---|---|
| 1 baia de gasolina | $12,1 | $13,2 | $17,5 | $22,5 |
| 2 baias de gasolina | $22,2 | $23,6 | $30,4 | $43,1 |
| 1 recarga elétrica | $7,0 | $7,6 | $9,8 | $15,1 |
| 1 calibrador | $2,7 | $3,0 | $3,9 | $6,0 |
| 1 lavagem | $13,7 | $15,0 | $19,5 | $30,0 |
| 1 aspirador | $3,6 | $4,0 | $5,2 | $7,9 |

## Despesa nova: só o frentista, $4 por minuto

O que ele acrescenta ao lucro, antes do salário:

| | 92% | 100% | 130% | 200% |
|---|---|---|---|---|
| 1 baia | $6,3 | $6,7 | $8,4 | $4,1 |
| 2 baias | $10,8 | $11,0 | $15,1 | $9,6 |
| 4 baias | $17,4 | $17,6 | $24,1 | $29,1 |

Ele se paga em todos os casos. O mais apertado é uma baia só no movimento
máximo: a baia já vive cheia e sobram $0,1 por minuto. Com $5 de salário, esse
caso daria prejuízo; por isso ficou em $4. O máximo é 1, e um teste confere.
Com o tanque vazio o salário continua, como em toda função da empresa.

Recarga, calibrador e lavagem não têm custo por carro. Energia e água são
despesas da empresa que continuam desligadas; o preço por carro já é baixo para
o lucro ficar perto do da gasolina.

## Quanto tempo para pagar a obra (movimento de 100%)

| Conjunto | Preço | Tempo |
|---|---|---|
| Baia, bomba e tanque | $4.000 | 5 h |
| Baia e carregador | $2.300 | 5 h |
| Baia e calibrador | $1.800 | 10 h |
| Baia e aspirador | $2.100 | 9 h |
| Lavagem | $6.500 | 7 h |
| Cobertura sobre 2 baias | $2.400 | 12 h |
| Totem de preços, com 2 baias | $1.200 | 8 h |

A rua não entra na conta. Cobertura e totem também valem para os outros
serviços, então pagam antes num posto completo.

## Gerente do posto, $2 por minuto

Despesa nova. Ele pede combustível quando o tanque e o que vem a caminho ficam
abaixo de 35%, e nunca deixa o saldo abaixo de $1.000. O que ele acrescenta ao
lucro, já pago, com frentista, comparado ao dono que olha o posto de tempos em
tempos e enche o tanque:

| | 92% | 100% | 130% | 200% |
|---|---|---|---|---|
| 1 baia, dono olha a cada 15 min | -$2,0 | -$2,0 | -$1,8 | -$1,9 |
| 1 baia, a cada 30 min | $0,0 | $1,4 | $6,3 | $7,1 |
| 1 baia, a cada 60 min | $7,8 | $9,4 | $15,3 | $16,1 |
| 2 baias, a cada 15 min | $0,7 | $1,9 | $9,6 | $16,2 |
| 2 baias, a cada 30 min | $13,5 | $15,1 | $26,0 | $33,2 |
| 4 baias, a cada 30 min | $32,5 | $36,4 | $50,6 | $72,8 |

Com uma baia só e o dono sempre por perto, ele custa os $2 e não devolve nada:
é comodidade. Com 2 baias ou mais, ele se paga em todos os casos. É opcional.

## Óleo

Com frentista, 1 em cada 10 motoristas de combustível leva um óleo de motor. A
unidade sai do expositor da loja, ao preço de tabela ($65, custo de $50). Sem
óleo exposto, não há venda. Lucro a mais por minuto, no movimento de 100%: $2,4
com 1 baia, $4,3 com 2 e $6,9 com 4. Não há despesa fixa.

## Conveniência

A placa ($600) leva 35% de quem abastece ou recarrega para dentro da loja, como
cliente de compra rápida (um item). O mesmo carro vai da baia para uma vaga.
Precisa da loja aberta, de vaga livre ligada à rua e de lugar na fila. Não há
despesa fixa. Lucro a mais por minuto, numa loja pequena sempre abastecida:

| | 92% | 100% | 130% | 200% |
|---|---|---|---|---|
| 1 baia | $0,7 | $0,8 | $1,3 | $1,1 |
| 2 baias | $1,4 | $1,4 | $2,1 | $2,6 |
| 4 baias | $2,1 | $2,6 | $3,1 | $4,1 |

Com 2 baias, a placa se paga em cerca de 7 h. Uma loja com produtos mais caros
ganha mais.

## Etanol e diesel

Quanto cada um acrescenta ao lucro de quem já vende gasolina. Não há despesa
fixa: só o combustível comprado, que sempre é vendido com margem.

| | 92% | 100% | 130% | 200% |
|---|---|---|---|---|
| Etanol, 1 baia | $2,8 | $2,2 | $1,7 | -$0,1 |
| Diesel, 1 baia | $5,6 | $6,1 | $6,6 | $5,9 |
| Etanol, 2 baias | $5,9 | $6,2 | $5,3 | $0,4 |
| Diesel, 2 baias | $11,7 | $12,7 | $14,3 | $12,2 |
| Os dois, 4 baias | $29,8 | $32,3 | $39,2 | $35,6 |

- Os três combustíveis disputam as mesmas baias. Com uma baia só e movimento no
  teto, o etanol não acrescenta nada: o caminho é construir mais baias.
- Com 2 baias e movimento de 100%, o tanque de etanol ($2.000) se paga em cerca
  de 5 h e o de diesel ($3.400), em 4 h e meia.
- O frentista vendendo os três acrescenta de $5,9 a $33,2 por minuto, acima do
  salário de $4 em todos os casos.
- Com o posto cheio, a vez roda entre os combustíveis. Antes disso a gasolina
  ficava com todas as vagas, e o frentista com 2 baias no teto daria prejuízo.
