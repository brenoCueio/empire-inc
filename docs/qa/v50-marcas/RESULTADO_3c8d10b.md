# QA na test 3c8d10b (parcial)

Studio Play no DEV, modo de teste, 02/01/2027 de manhã (horário de Brasília).
O controle da tela expirou no meio do item da padaria; o resto fica para a próxima rodada.

## 1. Vitrine dos equipamentos (0sm)

O botão novo do painel Dev percorre 21 peças e, depois da 21ª, volta à primeira. Todas apareceram montadas e funcionando:

| # | Peça | O que o print mostra |
| --- | --- | --- |
| 1 | Vaga de exposição iluminada | Sedã com placa $40.500 (na volta do ciclo a vaga estava "Vaga livre": o carro foi vendido e não foi reposto) |
| 2 | Vaga de pátio para venda | Picape $57.500 |
| 3 | Mesa de negociação | Mesa e estante de pneus |
| 4 | Painel de cores de carro | ok |
| 5 | Box com elevador pantográfico | Placas "Lavagem" e "Box livre" |
| 6 | Box de lavagem e estética | "Lavagem concluída $80" e "Sedã vendido por $45.500 (margem $7.600)" |
| 7 | Estante de autopeças | Pneu aro 15 · 25; o boneco tampa parte |
| 8 | Bancada do mecânico | ok |
| 9 | Balanceadora de pneus | O braço do boneco tampa bastante |
| 10 | Scanner automotivo | Carrinho do scanner com monitor, ao lado da balanceadora |
| 11 | Quarto de solteiro rústico | "Preço concluído $260" |
| 12 | Quarto duplo moderno | ok |
| 13 | Suíte real | ok |
| 14 | Recepção de hotel | Balcão com quadro de chaves |
| 15 | Carrinho de camareira | "Picape vendida por $57.500 (margem $10.000)" |
| 16 | Sala comercial | Duas salas com placa ALUGA-SE, sem inquilino |
| 17 | Sala comercial compacta | Sem placa ALUGA-SE e sem inquilino |
| 18 | Estação de trabalho | Baias com monitores |
| 19 | Mesa de reunião | "4 pneus concluído $1.500" |
| 20 | Mesa de diretoria | "Palhetas concluído $90" |
| 21 | Rack de servidores | ok |

Achados:
- Em várias peças a câmera fica atrás do próprio jogador e o boneco tampa a peça (1, 7, 9). Sugestão: afastar a câmera ou posicionar o jogador de lado.
- A vaga de exposição não é reabastecida depois da venda.
- Na peça 17 a sala compacta não tem a placa ALUGA-SE que a sala 16 tem. Pode ser de propósito.

**Finanças depois de mais de 5 minutos** (Faturamento $121.190, despesas $80.039, lucro $41.151):

| Negócio | Resultado | Lucro sobre o vendido |
| --- | --- | --- |
| Oficina | $20.659 | $6.259 |
| Concessionária | $18.068 | $18.068 |
| Hotel | $2.476 | $2.476 |
| Varejo | -$52 | -$52 |

## 2. Vitrine das marcas

A vitrine tem **19 pontos** (1 balcão e atendente, 5 caixa e clientes, 11 calçados na parede, 12 martelo e chaves, 13 trena e fita, 14 pneu e bateria, 15 óleo e palheta, 16 refrigerante, 19 furgão e caminhão); depois do 19 volta ao 1.

| Ponto | Enquadramento | Marca legível? |
| --- | --- | --- |
| 5 caixa e clientes | Bom, caixa no centro | BIG AÇAÍ nas placas ao fundo |
| 11 calçados na parede | Bom, estante de frente | Caixas "Passeio" legíveis de perto; etiqueta "Tênis casual 42 · 24" |
| 12 martelo e chaves | Bom, duas estantes de frente | Sim: Brisol e Aurel |
| 13 trena e fita | Bom | Sim: Brisol e Aurel |
| 14 pneu e bateria | Bom | Sim: Motorva (letra pequena nos pneus, mas lê) |
| 15 óleo e palheta | Bom | Sim: Motorva |
| 18 | Não capturado (pulei sem querer do 16 para o 19) | Breno testa ou próxima rodada |
| 19 furgão e caminhão | Bom | Sim: BIG AÇAÍ grande nos baús |

Os pontos que estavam mal enquadrados na aa9d6de agora estão bons.

## 3. Drive-thru e posto (shopping com 100 clientes)

- **Drive-thru:** os carros param na janela da atendente Olga Farias e saem em seguida; aparece "+$36,00". Nos zooms de 3 em 3 segundos **não consegui ver a sacola** sendo entregue (há um objeto branco no balcão). Breno testa de perto.
- **Posto** (painel "Ver posto"): 5 de 5 baias, gasolina 843 de 1.000 L, vende $6,00/L e compra $5,40/L, 11 carros, $1.607 em vendas e $171 de lucro; recarga elétrica 1, lavagem 2, aspirador 1, óleo 1, conveniência 1. Com o tanque a 84% o gerente **ainda não comprou combustível**; não deu tempo de esperar.

## 4. Padaria (passos 18 a 20)

Só comecei: cheguei ao forno pelo "Ir ao ponto". O salão mostra uma estante de pães e o forno "Pronto: Pão francês". O controle da tela expirou antes de contar as estantes, os kits aos 10/20/30 minutos e o fps nas três vistas. **Pendente.**

## 5. Pendentes desta rodada

- Padaria 18 a 20, terreno de 10.000 itens (linha "[Limpeza]"), print do Acabamentos ao entrar no Construir, ponto 18 das marcas, sacola do drive-thru, compra de combustível pelo gerente.
- Ver de novo se a busca do Fornecedor ainda perde a primeira letra ("refri" virou "efri" na 322d5b1).
