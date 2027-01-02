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
| Lavagem | $6.500 | 7 h |
| Cobertura sobre 2 baias | $2.400 | 12 h |
| Totem de preços, com 2 baias | $1.200 | 8 h |

A rua não entra na conta. Cobertura e totem também valem para os outros
serviços, então pagam antes num posto completo.
