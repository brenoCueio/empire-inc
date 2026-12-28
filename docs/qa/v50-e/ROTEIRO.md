# QA v50-e: açaiteria, sorveteria, lanchonete e concessionária (TESTE)

Ambiente: experiência privada Empire Inc. [TESTE] (place 79122430274799), versão `test` a partir de a01d347.
Relatório: docs/qa/v50-e/RELATORIO.md (OK / FALHA / ressalva + print por passo).

1. Construir > Loja: colocar "Estação de açaí", "Freezer de cubas", "Chapa de lanches" e "Vaga de exposição". Conferir modelo, rótulo do holograma e faixa verde de acesso na frente.
2. Fornecedor (🚚) > abas Açaiteria, Sorveteria, Lanchonete: comprar 1 caixa de cada ingrediente (use o código de teste se faltar saldo).
3. Pegar uma caixa de polpa de açaí na doca e segurar E na estação: aviso "N unidades"; etiqueta da estação continua "Sem ingredientes" até ter copo + creme.
4. Abastecer creme e copos: a etiqueta mostra "Açaí 700 ml · N" (maior tamanho que sai).
5. Tentar pôr polpa de açaí numa prateleira comum e hambúrguer no freezer: devem ser recusados.
6. Abrir a empresa só com a estação abastecida: deve abrir. Clientes vão até a estação, pagam no caixa (demora de preparo), e o painel Finanças mostra linha "Açaiteria".
7. Repetir 3–6 com sorvete e lanches. Com mesas no salão, quem compra X-burger/X-salada senta para comer.
8. Contratar repositor com caixas de ingredientes no depósito: ele leva até a estação; a etiqueta atualiza logo após a reposição.
9. Vender a estação no modo construção: ingredientes voltam ao depósito em unidades inteiras.
10. Concessionária: na vaga vazia, R troca o modelo e segurar E compra (saldo cai pelo valor mostrado). O carro aparece; a placa mostra nome e preço.
11. Esperar compradores: placa muda para "Reservado" e "Em test-drive"; depois "Vendido" (aviso com margem) ou volta ao preço.
12. Sair e voltar ao jogo durante uma reserva: em até 3 min o carro volta ao pátio; nunca duplica nem some.
