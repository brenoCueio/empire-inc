# Franquias: plano (nada disto está no jogo)

Diretriz do Breno de 2027-01-02, item 4: o jogador escolhe entre abrir a própria marca ou
usar uma franquia do universo do jogo. Só planejamento. Sem cobrança real; pacotes
cosméticos premium ficam para uma decisão separada do Breno.

## Como funcionaria

1. Em Empresa > Marca, ao lado de "Minha marca", entra "Franquias". Cada cartão mostra o que
   vem junto, a taxa de entrada, a taxa sobre as vendas e as regras.
2. Ao assinar, o jogador recebe o direito de usar a identidade: peças, uniforme, embalagens,
   cardápio e fachada. Ele continua construindo como quiser, no tamanho que quiser.
3. Sair é livre. As peças construídas ficam, com a marca própria do jogador no lugar.

Na TESTE e na produção a franquia da açaiteria é a fictícia Casa Roxa. Big Açaí só aparece
onde `Config/Brands` permite.

## Números para começar a simular (proposta, não aprovada)

Base: açaiteria de 1 caixa e 1 balcão, `lune run tools/acai_sim`, por minuto: faturamento
$118,5 e lucro bruto $67,0.

| Taxa sobre as vendas | Custo por minuto | Clientes a mais para empatar |
|---|---|---|
| 3% | $3,6 | 5,6% |
| 5% | $5,9 | 9,7% |
| 8% | $9,5 | 16,5% |

O empate já conta a taxa sobre as vendas extras: taxa × 118,5 ÷ (67,0 − taxa × 118,5).

- Proposta: 5% das vendas de açaí e 12% mais clientes, sobra de cerca de $1,4 por minuto
  nessa loja. A franquia ajuda quem começa e não vira obrigação.
- Taxa de entrada: $5.000, próxima de um quiosque ($3.600) mais letreiro e uniforme. Com
  $1,4 por minuto ela não se paga sozinha em pouco tempo; o que se compra é a identidade
  pronta. Antes de aprovar, simular lojas de 2 e 4 caixas.
- Marca própria: sem taxa e sem bônus, como hoje.

## O que já existe e serve de base

- Identidade: `Config/Brands` (marca), `Config/BrandKits` (peças), cor 9 do uniforme,
  `Build/CupBuild` (copo e sacola).
- Marca do jogador: `profile.brand` (`BrandLogic`).
- Receita por negócio: relatório da Açaiteria, onde a taxa entraria como despesa.

## O que falta construir, em ordem

1. Simulador com 1, 2 e 4 caixas e a tabela acima.
2. Chave opcional `profile.franchise = { id, since }`, com validação no servidor.
3. Cobrança da taxa no fechamento das vendas, pelo `EconomyService`, com linha própria em Finanças.
4. Tela de escolha e de saída, com confirmação.
5. Produtos exclusivos e modelos prontos de quiosque.

## Decisões do Breno

- Aprovar a taxa de entrada, a taxa sobre as vendas e o bônus de clientes.
- Dizer se os 7 produtos especiais ficam só para franqueados ou continuam abertos a todos.
  Recomendo abertos: tirar produto de quem já usa piora o jogo.
