# Plano de realismo e interações físicas (V50)

Texto integral das diretrizes do Breno: `docs/prompts/DIRETRIZES_2026-12-29.md`.
Regra permanente: um objeto só está concluído quando responde às 11 perguntas
da seção 13 (vida real, quem usa, interação, animação, som, consequência
visual, estado, clientes, funcionários e jogadores, andares, celular, testado
no jogo).

Cada rodada é pequena, vai para a TESTE e o relatório separa quatro coisas:
o que está implementado, o que foi publicado, o que tem teste automático e o
que foi conferido no Roblox. A medição do roteiro 0bn (12, 20, 30 e 40 clientes)
é refeita a cada rodada com os efeitos novos.

## O que já existe

| Tema | Hoje |
| --- | --- |
| Reserva de estoque | ShopLogic reserva a unidade (`sim.reserved`) quando o cliente pega o produto e só cobra no balcão (hold). Desistência devolve e conta como perda |
| Cesta lógica | Cada cliente tem `basket` com as linhas. Ainda não existe cesta física |
| Dinheiro subindo | `saleFx` faz subir `+$` sobre o caixa e toca o som da venda |
| Produtos nas prateleiras | Só os expositores com modelo da Creator Store mostram mercadoria, e ela some proporcionalmente ao estoque. Os modelos próprios não mostram nada por unidade |
| Caixas na mão | Pegar, guardar e repor existem; caixa aberta volta ao depósito com o resto (`shop.partial`) |
| NPCs | Aparência variada (NpcStyle), uniforme por função (UniformLogic), gesto de passar item, braços de carregar caixa |
| Carros de cliente | Chegam e param num ponto fixo do terreno; não usam vaga, porta nem porta-malas |
| Portas, elevador e decorações | Portas de vidro automáticas, elevador com cabine, decorações animadas, escada rolante com degraus andando |
| Sons | 30 sons da Creator Store ligados (loja, interface, veículos, segmentos, água, rangido) |

## Ordem das rodadas

**R1. Uma compra simples e inteira no supermercado (primeira demonstração).**
- **Mercadoria por unidade.** O expositor desenha uma grade de unidades a partir da capacidade (50 posições), e a unidade some ou aparece pela quantidade. É só visual, no cliente: o expositor continua sendo uma peça de construção, e o servidor manda apenas a quantidade (atributo `Units`).
- **Unidade que sai do expositor.** Quando o cliente pega, a posição correspondente apaga e a unidade aparece na mão do boneco e depois na cesta.
- **Formas por família:** garrafa, lata, saco, pacote, caixa, fruta, bandeja e cabide.
  - Cada família usa poucas peças reaproveitadas, com a cor da marca fictícia.
  - Longe da câmera a prateleira vira blocos.
- **Cesta física:**
  - Suporte de cestas na entrada.
  - O cliente pega a cesta, enche, apoia no balcão e devolve.
- **Caixa:**
  - Esteira animada com os produtos andando.
  - Scanner com luz e o som de leitura que já existe.
  - Monitor com o valor.
  - Sacola enchendo.
- **Venda confirmada:** o `+$` já sobe; falta o efeito de moedas e o saldo do HUD animando.
- **Reposição progressiva:** a unidade aparece a cada gesto do repositor.
- **Testes automáticos:**
  - Uma unidade sai e só uma (50 para 49).
  - Dois clientes disputando a última unidade.
  - Desistência devolve a reserva.
  - Venda creditada uma vez só.
  - O ShopLogic já cobre parte disso; os casos novos entram no ShopLogicSpec.

**R2. Carrinho e carro do cliente.**
- **Carrinhos:**
  - Estação com carrinhos encaixados.
  - Escolha entre cesta e carrinho pelo tamanho da compra.
  - O cliente empurra com as duas mãos; rodinhas giram e as da frente viram.
  - O carrinho enche, é esvaziado no caixa, vai até o carro e volta para a estação.
- **Carro:**
  - Procura a vaga livre (`parking_spot`), estaciona, abre a porta, desce e fecha.
  - Na saída, abre o porta-malas, guarda as compras e vai embora.
  - Precisa de um carro com portas e porta-malas articulados. Os carros da Creator Store são uma peça só, então o carro do cliente passa a ser um modelo próprio.

**R3. Doca e reposição detalhadas.**
- Luz de sinalização da doca e porta traseira do caminhão abrindo.
- Caixas visíveis na carroceria.
- Transpaleteira e carrinho de carga.
- Identificação nas caixas do depósito.
- Caixa vazia descartada e papelão juntando na reciclagem.

**R4. Funcionários trabalhando.**
- Um gesto por profissão, com os braços posicionados por código como hoje: varrer, mexer, servir, contar notas, conferir ingresso.
- Repouso natural quando o funcionário está sem tarefa.
- Funções novas: garçom, segurança, bancário, barista, jardineiro.

**R5. Segmentos, um por vez:** restaurante, açaí e sorveteria, banco, cinema, academia, concessionária e o movimento do shopping (sacolas, bancos, famílias).

**R6. Ambiente:**
- Árvores e bandeiras balançando, ventiladores, relógios, TVs e monitores com conteúdo próprio.
- Vapor das máquinas.
- Setas, freio, pisca-alerta e rodas girando nos veículos.
- Passos conforme o piso.

## O que não sai como descrito, e a alternativa

| Pedido | Limite no Roblox | Alternativa |
| --- | --- | --- |
| Animações de corpo inteiro por profissão (sentar comendo, varrer, cortar) | Animação só toca se for publicada pela conta dona da experiência ou pelo Roblox | Gestos feitos por código nas juntas (já usado no caixa e nas caixas). Quando o Breno publicar animações na conta dele, os ids entram em `Sounds.ANIMATIONS` sem mudar o resto |
| Vídeos curtos como evidência | Daqui não há tela | A thread do PC grava no Studio; daqui saem roteiro e prévias de geometria |
| 50 unidades físicas em cada expositor, com milhares de produtos | Custo de peças com 40 clientes e no celular | As unidades são desenhadas só no cliente e só perto da câmera (cerca de 60 studs). Longe, um bloco por prateleira. A quantidade continua vindo do servidor |
| Carrinho elétrico com cliente dirigindo | Exige veículo controlado por NPC nos corredores | Fica para depois de R2, reaproveitando o carrinho comum com assento |
| Jogador usando carrinho | Depende de ferramenta na mão do avatar | Depois de R2: a cesta vira ferramenta segurada; o carrinho é empurrado por solda ao personagem |
