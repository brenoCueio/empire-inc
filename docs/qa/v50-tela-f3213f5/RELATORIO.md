# Teste na tela (test f3213f5, Studio Play, Modo de teste)

## Cena 8, compra de um cliente
- Bom: a geladeira p289 mostra as latas (01).
- Bom: o cliente pega a cesta, e a placa conta "Refrigerante lata · 28 (2 na cesta)" (02).
- Bom: a câmera acompanha o cliente.
- Defeito: o cliente para perto do balcão antes do caixa e fica mais de 45 s sem chegar à esteira (03). Por isso não vi esteira, leitor, monitor nem pagamento.

## Shopping
- Defeito: o gerente continua avisando "5 clientes saíram sem comprar no último minuto: caminho até o caixa bloqueado" (05).
- Defeito: com 100 clientes, a entrada fica lotada e muitos mostram o balão "Fila cheia demais" (09).
- Sem a barra de comandos, não consegui identificar em qual caixa eles param. O Studio voltou a pedir "Confio neste código", e quem digita é o Breno.

## Carros
- Bom: os carros de clientes chegam pela rua de acesso e estacionam nas vagas dos dois lados (04 e 06). Em 2 minutos, o estacionamento encheu bastante.

## C2 de cima, com 100 clientes (06, 07 e 08)
| Momento | fps | p95 | simulados | comércio | desenhados | c2 completos / simples / longe |
| --- | --- | --- | --- | --- | --- | --- |
| pico ao entrar | 13 | 116 ms | 96 | 60 | 115 | 1 / 103 / 0 |
| estável | 50 a 51 | 34 a 49 ms | 96 a 98 | 53 a 63 | 102 a 105 | 1 a 2 / 35 a 93 / 0 a 55 |

O servidor ficou em 50 a 52 Hz. A multidão agora aparece de cima.

## Cenas
- Cena 9, repositor: a cena abre, mas aparecem "Nada para repor: depósito vazio ou expositores cheios" e "O estoquista não consegue chegar ao depósito: caminho bloqueado. Abra espaço no ponto marcado.", com o marcador vermelho (10).
- Cena 10, escada rolante: a câmera fica embaixo da laje. Metade da imagem é teto, e a escada fica atrás de um pilar, então não deu para ver os degraus se mexendo (11).
- Cena 11, enfeites, e "Todas as cenas": os botões ficam abaixo da borda da tela. O painel não rola, então não dá para clicar neles na janela do Studio.

## Construir
- A aba Ruas abre com os asfaltos e a "Vaga de estacionamento" ($300, 3×5 células) (12).
- O holograma da vaga aparece com a vaga e a área de manobra. Fora do terreno fica vermelho, com "Compre esta parcela para construir aqui" (13).

## Quadros MA, ME, MF e MG (agora com login)
- MA, fachada de dia: boa.
- MF, café: bom, com mesas, guarda-sóis e balcão.
- MG, banco: bom, com guichês, atendentes e fila com pedestais.
- ME, átrio: um pilar escuro no centro tapa a vista.