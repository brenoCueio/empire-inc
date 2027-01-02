# Drive-thru: o atendente se paga?

Números da regra de verdade (`lune run tools/drive_sim`, 4 horas de jogo por
linha, pista do shopping de teste, estação sempre abastecida). "Sobra" é o
lucro da comida menos o salário de $6 por minuto.

| Cardápio | Baixo (92%) | Médio (130%) | Alto (200%) |
|---|---|---|---|
| 1 sorvete | -$2,9 | -$1,6 | $0,9 |
| 1 lanche | $0,0 | $2,5 | $7,2 |
| 2 sorvetes | $1,8 | $4,9 | $10,7 |
| 2 lanches | $6,7 | $11,9 | $21,1 |
| Sorveteria inteira (3) | $8,2 | $14,3 | $25,3 |
| Chapa inteira (3) | $10,7 | $17,7 | $30,7 |
| Açaí (6) | $21,4 | $31,5 | $50,3 |
| Pratos (3) | $22,5 | $34,3 | $56,7 |

- Baixo (92%) é o menor movimento que o jogo permite hoje: sem divulgação e
  cobrando estacionamento de todos. Alto (200%) é o teto da divulgação.
- O atendente empata com cerca de 0,6 carro por minuto de sorvete, 0,5 de
  lanche, 0,4 de açaí e 0,3 de pratos.
- Com a metade do movimento normal (não acontece hoje), toda estação inteira
  ainda sobra de $1,7 a $9,4 por minuto.
- Só dá prejuízo constante com uma única opção barata ligada ou com estoque.
  O painel avisa quando há menos de 4 opções.
- Sem comida nenhuma, o salário continua, como em toda função da empresa. O
  painel diz que falta comida; "Parar de receber carros" não demite ninguém.

## O que a simulação mudou

O segundo atendente nunca se pagava. Ele só acelerava o preparo, e mesmo com o
movimento no teto a fila não esperava pelo preparo: eram $6 por minuto jogados
fora. O máximo passou de 2 para 1, e quem já tinha 2 fica com 1.

O salário, os preços e o movimento não mudaram.
