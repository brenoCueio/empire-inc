# Roteiro 0sv: salvamento e recuperação do progresso (item 9)

Versão: test 7485149 ou mais nova. Fora do Modo de teste (o Modo de teste fica
só na memória e nunca é salvo). Uns 10 minutos. Pode ser no Studio (Play) ou no
app, na experiência TESTE.

1. Entre no jogo e anote: saldo, nível, número de peças (canto do Construir) e
   quantos funcionários de cada função (painel da loja).
2. Construa 3 peças novas: uma máquina de venda, uma bomba de combustível e uma
   gôndola. Abasteça a gôndola. Contrate 1 funcionário.
3. No Fornecedor, ponha 2 produtos no carrinho sem comprar. Compre 1 caixa de
   outro produto.
4. Anote de novo: saldo, peças, funcionários, o que está no carrinho e o que
   está no depósito.
5. Saia do jogo (no Studio, Stop). Espere 30 s.
6. Entre de novo e compare com o passo 4: saldo igual, mesmas peças no mesmo
   lugar, mesmos funcionários, carrinho e depósito iguais, gôndola com o mesmo
   número de unidades.
7. Repita os passos 5 e 6 mais uma vez.

Anote também qualquer aviso de "salvamento" ou "dados" que aparecer.
Testes automáticos já conferem: o perfil volta igual do DataStore, campo por
campo (teste do servidor), mas só o que está no perfil: o carrinho do
Fornecedor só passa a ser salvo com a correção da frente do fornecedor (até lá,
o passo 6 do carrinho deve falhar); um shopping operando passa na validação e cabe numa
chave; 10 mil peças usam menos da metade de uma chave.
