# Marcas próprias

Diretriz: docs/prompts/DIRETRIZ_2027-01-02_MARCAS.md. Frente: "Criar marcas próprias
e Big Açaí" (também dona da açaiteria desde 2027-01-02).

## Como funciona

- **Registro:** `Config/Brands`. Cada marca tem nome, cores, id da imagem do logotipo
  e os lugares onde está liberada. Marca real bloqueada vira a fictícia de `standIn`.
- **Pontos de aplicação:** peça com `brand` em `Config/BrandKits` (ou `brandSpot` no
  ItemModel). O servidor só marca a peça; o `BrandController` desenha a imagem ou,
  sem imagem, o nome nas cores da marca. Trocar o id no registro troca em tudo.
- **Nomes:** `chave` é o texto genérico e `chave@bigacai` o da marca. O padrão é o
  genérico; o aparelho liga os nomes da marca só onde ela está liberada.
- **Embalagens:** `Brands.packaging` dá a cor do produto. Fornecedor, prateleira,
  cesta e esteira usam a mesma peça (`GoodsBuild.unit`), então mudam juntos.
- **Copo:** `Build/CupBuild` monta o copo em camadas a partir do pedido
  (`RecipeLogic.code`). Perto, até 11 peças; além de 26 studs ou do 16º copo, 4;
  além de 60, nada. Nenhuma combinação é salva.

## Enviar a logomarca (uma vez, no PC)

**Não enviar ainda:** espera a decisão do Breno.

1. Creator Dashboard > Creations > Development Items > Images > Upload, na conta dona
   da experiência de TESTE. Arquivo: `branding/bigacai/logo-original.png`.
2. Esperar a moderação e copiar o id da **imagem** (não o do decal).
3. Pôr o id em `logo` de `bigacai`, em `Config/Brands`.

O arquivo tem 472 x 472 e fundo branco, sem transparência. Serve para copos, balcão e
placas, sempre sobre painel branco para não cortar o contorno. Para fachada e letreiro
recortado, falta o original em vetor ou PNG transparente de 1024 ou mais.

## Regras do Roblox (lidas em 2027-01-02)

Fontes: [Advertising Standards](https://en.help.roblox.com/hc/en-us/articles/13722260778260-Advertising-Standards)
(última mudança listada: 18/12/2026) e [Ad integrations](https://create.roblox.com/docs/production/promotion/ad-integrations).
Lidas por cópia resumida; conferir o texto na íntegra antes de qualquer publicação.

- Divulgar produto próprio que existe fora do Roblox conta como anúncio, mesmo no
  próprio jogo: registrar, enviar cada arte para análise e rotular como anúncio.
- **Comida e bebida** para 5 a 12 anos: só em parceria direta com o Roblox.
- **Serviço financeiro** em anúncio independente: proibido. VE Crédito não entra como
  marca real.
- Por isso a marca real aparece só no Studio (`envs`). Na TESTE e na produção, nome e
  logo são os da fictícia Casa Roxa.
- Para 13 anos ou mais não há regra própria de comida nas páginas lidas. Caminho provável
  para a produção (interpretação): registrar no Ads Manager, enviar as artes, rotular e
  mostrar a marca só a 13+, com a fictícia para os menores. O bloqueio por idade não existe ainda.
- As páginas não isentam experiência privada de teste. Quem libera a TESTE é o
  Breno: acrescentar `test = true` em `envs` troca nome e logo de uma vez.

## Estado

Implementado e com testes automáticos; falta ver na tela (docs/qa/v50-marcas/ROTEIRO.md):

- 12 peças: balcão, quiosque, freezer, mesa, guarda-sol, letreiro, totem, cardápio
  digital, banner, painel, placa de pedidos e copo gigante. Adesivo na estação antiga.
- 7 produtos especiais e 3 complementos novos (confetes, flocos de arroz, cereais
  coloridos). Simulação: lucro bruto de $63 para $67 por minuto (`lune run tools/acai_sim`).
- Copo montado no balcão por etapas, na mão do cliente e à mesa, com gesto de consumo.
- Atendente de açaí ($5/min, até 3, um por balcão): fica atrás do balcão ou dentro do
  quiosque, monta e entrega com gestos. O balcão funciona sem ele. Com ele, o pedido tem
  mais complementos (+25 pontos de chance) e 65% aceitam o próximo produto mais caro.
  Simulação com 1 caixa: lucro bruto de $67,0 para $72,8 por minuto, $0,8 depois do salário.
- Uniforme: a cor 9 da paleta é a da marca. Quem a veste (qualquer função) leva o logotipo
  no peito ou no avental e no boné. Peça nova: camiseta. A marca mostrada sai de
  `Config/Brands`, como em todo o resto.
- Embalagens: quem compra mais de um copo leva um na mão e até dois tampados na sacola da
  marca. Guardanapos e tampas no balcão; caixa de festa no quiosque (só decoração).
- Entrega: o copo pronto sai do tampo para a mão do atendente, que o estende ao cliente.
- Rótulos: cada marca fictícia tem letra, cor e contraste próprios (`Brands.label`). Na
  prateleira, o nome aparece nas unidades da frente a até 24 studs, no máximo 36 por vez
  (14 no celular); no fornecedor, embaixo da miniatura. Os 9 produtos iniciais sem marca no
  nome ganharam uma só na embalagem (`Brands.BASIC`).
- Fachada de três blocos e parede com papel da marca (camada de parede, dois lados).
- Moto com caixa térmica, mochila, furgão e caminhão frigorífico estacionados. O veículo do
  fornecedor leva a marca quando o pedido tem mercadoria da açaiteria.
- Big na Festa: balde lacrado de 10 L vendido no freezer (custo $185, venda $205, um por
  cliente, nível 3).
- Roupas, calçados, ferramentas e autopeças (`Config/Packs`): peça dobrada com cinta,
  caixa de sapato, cartela com a ferramenta à mostra, rolo de fita, pneu, galão e bateria.
  Marcas novas, só na embalagem: Fio Sereno (roupas), Pisaleve (calçados) e Motorva
  (autopeças). Uma busca simples na internet não achou empresas com esses nomes; não é
  pesquisa de registro no INPI. Ferramentas seguem com Brisol e Aurel, que já estão no nome.
- Araras, painel, mesa e estantes de calçados mostram o estoque de verdade, unidade por
  unidade: roupa no cabide, dobrada ou em caixa. Antes mostravam sempre as mesmas peças.
- Vitrine das marcas no painel Dev (`Config/DemoBrands`). O enquadramento se confere fora do
  Roblox com `tools/model-preview/showcase` (peças e câmeras de verdade, sem rótulo).
- Na gôndola larga cada unidade tem um terço de stud: o rótulo só se lê de muito perto.
- Cor de embalagem fixa para as 22 marcas fictícias das mercadorias.

Falta, nesta ordem:

1. Veículos da marca dirigíveis e entregador com uniforme (com a frente de delivery).
2. Marca fictícia para os veículos da concessionária (emblema e placa de preço).
3. Rótulo também nos produtos da cesta e da esteira (hoje só a cor).
4. Franquia (plano em docs/FRANCHISE.md): escolher entre marca própria e franquia. Custo em dinheiro do jogo só
   depois de simular; nada de cobrança real.
5. Vetorial Marketing e iTroca Prime: reservadas no registro, à espera da
   confirmação dos direitos e dos logotipos.
