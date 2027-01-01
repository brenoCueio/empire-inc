# Teste na tela em 01/01/2027, DEV no test cd96aa0 (main 9a7fc14, PRs 20 a 23)

## Shopping por 30 minutos (06:58 às 07:28)
Modo de teste, shopping demonstrativo, Clientes 100, bonecos no servidor.

| Minuto | Entraram | Compraram | Desistiram | Técnicas |
|---|---|---|---|---|
| 3 | 109 | 53 | 20 | 0 |
| 8 | 212 | 129 | 47 | 0 |
| 13 | 317 | 192 | 89 | 0 |
| 17 | 435 | 273 | 124 | 0 |
| 22 | 552 | 350 | 164 | 0 |
| 27 | 657 | 416 | 203 | 0 |
| 30 | 734 | 464 | 233 | 0 |

- Compras: 63% dos que entraram (antes, 13%). Não houve desistência técnica nem bloqueio (antes, 35).
- Motivos no fim: slowQueue 164, browse 40, missing 19, queueFull 10 (antes, queueFull 1.249).
- Simulados ficaram entre 33 e 42, mesmo com o ajuste em 100. Servidor de 43 a 52 Hz, cliente com 40 a 54 fps (01 e 02).
- Não vi a fila de cada caixa, porque o painel de Finanças ficou preso na tela.

## Finanças
- Aos 27 minutos: lucro de $21.376. Cinema +$9.081, Varejo +$7.918, Academia +$1.725. Banco, Cafeteria e Eletrônicos -$54, Joalheria -$108, Moda -$135 (03). Os negócios com custo próprio aparecem.
- O X não fecha com clique simples: nem com a câmera longe, nem com hover antes, nem com o medidor fechado (04). A roda rola a lista. A tecla J fecha o painel (05). Esc só abre o menu da Roblox.

## Retestes 0fx
- Busca: digitar "vaga" logo depois do clique dá "aga" (06).
- Segundo piso de vagas no Construir: aparece transparente, com o carro em cima (07). PgUp e a seta de cima continuam em "Andar 1".

## Equipamentos 0sk e 0sl (cartões)
- Setinhas: balcão com caixa 1/4, máquina de café 1/3, estação de açaí 1/2, freezer de cubas 1/2, arara 1/3, estante de calçados 1/2, vitrine de joias 1/3, mesa de demonstração 1/3, banca de hortifrúti 1/2, balcão de açougue 1/2 (08 a 12).
- Provador: sem setinhas, em Funcionalidades > Por negócio, sem busca nem filtro (09). Pelo roteiro, teria 2 modelos.
- Fichas: a ilha de congelados e o freezer vertical aparecem brancos e opacos na prévia (13 e 14).

## Não feito nesta liberação
A tela expirou e o Studio recusa abrir arquivos novos ("out of date"):
- quadros MD, ME, MH a MM e a lineup dos equipamentos
- X da Loja, das Recompensas e da Empresa, e a cor do X de Finanças ao passar o mouse
- código de diagnóstico [X]: a janela de confirmação foi cancelada

## Breno testa
- Abastecer os móveis novos e ver um cliente comprar.
- 0cr: picape e caminhão nas rampas.
- Medida do chão do subsolo.
- Alguém comendo sentado na praça de alimentação.