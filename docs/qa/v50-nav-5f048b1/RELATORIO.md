# Shopping por 30 minutos (DEV no test 5f048b1, Studio Play, Modo de teste)

## Condições
- Das 17:12 às 17:42 (horário do PC), com o shopping demonstrativo e 100 clientes ao mesmo tempo. Os bonecos ficaram no servidor.
- Não usei a barra de comandos: os números vêm do medidor do jogo, no campo "visitas".
- Não conferi se o evento "Virada na Cidade" estava ligado no DEV, porque o medidor não mostra isso.
- Os números incluem uma rajada: entre 17:15 e 17:16, a lotação passou rapidamente por 150 e 200 enquanto eu a fazia voltar a 100.

## Contagem
| Hora | entraram | compraram | desistiram | técnicas | fila cheia | fila lenta | só olhando | sem produto | prateleira bloqueada | caixa travado |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 17:12 | 101 | 1 | 7 | 0 | - | - | 5 | 2 | - | - |
| 17:16 | 431 | 49 | 224 | 1 | 173 | 14 | 28 | 8 | - | 1 |
| 17:23 | 832 | 107 | 566 | 10 | 414 | 64 | 55 | 23 | 9 | 1 |
| 17:28 | 1203 | 160 | 879 | 17 | 639 | 114 | 78 | 31 | 16 | 1 |
| 17:33 | 1585 | 210 | 1216 | 22 | 874 | 176 | 97 | 47 | 20 | 2 |
| 17:37 | 1857 | 242 | 1453 | 27 | 1046 | 212 | 110 | 58 | 25 | 2 |
| 17:41 | 2200 | 292 | 1750 | 35 | 1249 | 261 | 133 | 72 | 33 | 2 |

Resultado: só 13% dos clientes compram. 80% desistem, e 71% das desistências são por fila cheia. As técnicas somam 35, e a meta era zero.

## Pontos de bloqueio que o medidor mostrou
- O caixa p392 está em (-1266.5, -458). O cliente chegou (chegou=true), mas ficou a 24.8 de distância: stuckCheckout.
- A prateleira p399-s2 está em (-1303.4, -416), sem chegar.
- A prateleira p400-s2 está em (-1291.4, -415), sem chegar. Foi o último bloqueio, às 17:41.
- A prateleira p825-s1 está em (-1258.4, -414), sem chegar.

## Defeitos
1. Fila cheia: a maior causa de perda. O gerente avisa "37 clientes saíram sem comprar no último minuto: fila cheia" (02). A capacidade dos caixas não acompanha 100 clientes.
2. A cena "compra de um cliente" desliga a multidão. Depois dela, os simulados caíram de 96 para 2 e o número de entradas parou. Só voltou quando mudei a lotação no painel.
3. Há 35 desistências técnicas: 33 por prateleira bloqueada, perto de z -415, e 2 no caixa p392.

## O que funcionou
- Carros chegam e estacionam (06).
- O cliente da cena sai pela porta com a sacola e vai até o carro com a cesta (03 e 04).
- O dinheiro sobe com o efeito "+$".
- O servidor ficou entre 37 e 59 Hz, e o fps entre 35 e 59.

## Breno testa ou fica para depois
- Salários e lucro em Finanças.
- Estoquista e repositor durante a operação. Não consegui chegar à doca andando, e a câmera livre não estava nesta versão.