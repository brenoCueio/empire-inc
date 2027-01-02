# Padaria com produção própria

Regra em `Logic/BakeryLogic`, números em `Config/Bakery`, mundo em
`BakeryService`, painel em `OvenController`. Perfil: `shop.ovens` e `shop.baked`
(opcionais, sem versão nova); receita desligada em `shop.menuOff`.

Ciclo: fornecedor, depósito, forno, fornada, vitrine ou depósito, cliente, caixa.
Uma fornada rende sempre uma caixa do produto, então ela anda pelo jogo como
qualquer caixa. O produto pronto também se compra no fornecedor, mais caro.

| Forno (já existia) | Fornadas | Tempo | Assa |
|---|---|---|---|
| Industrial, $1.800 | 2 | normal | pães, salgados e doces; continua servindo pratos |
| A lenha, $1.600 | 1 | 25% mais rápido | pães e salgados |

Receitas: pão francês, baguete, croissant, pão de queijo, enroladinho de
salsicha, pão doce, cookie e bolo de chocolate. Queijo, salsicha e leite em pó
são os mesmos da lanchonete e da açaiteria. O custo dos ingredientes fica entre
20% e 45% do preço (o teste confere), contra cerca de 70% do produto pronto.

Simulação (`lune run tools/bakery_sim`, 1 caixa, 4 estantes, por minuto de jogo):

| Padaria | Un./min | Faturamento | Lucro bruto | Depois do padeiro ($7) |
|---|---|---|---|---|
| pronto do fornecedor, pães | 16,2 | $63,7 | $14,1 | $14,1 |
| forno a lenha, pães | 14,8 | $56,0 | $31,8 | $24,8 |
| forno industrial, pães | 16,0 | $63,1 | $35,0 | $28,0 |
| pronto do fornecedor, com doces | 16,2 | $165,6 | $40,9 | $40,9 |
| forno industrial, com doces | 13,2 | $97,7 | $57,4 | $50,4 |

Não inclui repositor, caixa nem custo de loja aberta. A açaiteria completa dá $63
de lucro bruto por minuto. Com bolos, um forno só não acompanha a procura: dois
fornos ou dois padeiros rendem mais. Gás e energia não são cobrados.

O padeiro só começa uma fornada que tem vitrine: uma que já expõe o produto, uma
fixada nele ou uma livre (`BakeryLogic.homes`). Sem essa regra, com uma vitrine e
o depósito cheio, as fornadas prontas ocupavam os fornos para sempre. Uma fornada
pronta ainda espera no forno enquanto a vitrine não tem lugar para meia caixa.

Em Finanças, pão de queijo e croissant comprados prontos são da Cafeteria; os
assados na casa são da Padaria, com o custo dos ingredientes (`BakeryLogic.ownSales`).

Um padeiro ($7/min) não se paga com uma vitrine só. No shopping de teste, 30 min
simulados: com uma vitrine a padaria perde; com três (vitrine e duas estantes)
sobram cerca de $100 depois do salário, sem mexer em preço.

Receita nova: uma linha em `Bakery.RECIPES`, o produto e os ingredientes em
`Products`, a capacidade em `Bakery.CAP` e os textos.

Falta: balança, batedeira e descanso da massa com função, encomendas de bolo,
horário de pico no painel e transferência entre negócios próprios.
