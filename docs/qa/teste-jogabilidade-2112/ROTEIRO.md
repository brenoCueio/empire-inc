# Roteiro da revisão de jogabilidade (TESTE privado)

Estado: aguardando QA manual. Não aprovado. Não publicar produção.

1. Entrar em servidor novo. Confirmar atalho Fornecedor no HUD. No painel, marcar fornecedor e observar destino.
2. Chamar picape. Ver marcador do pátio e dirigir até ele; carregar caixas; retornar e descarregar.
3. Construir depósito, doca, prateleira/geladeira e caixa. Fazer reposição manual e observar unidade/capacidade. Caixa parcial ainda não pode ser guardada.
4. Contratar caixa, estoquista e repositor. Verificar que nascem separados na calçada, não empilham e chegam às áreas de uso. Sem mercadoria, esperam perto do posto; com caixas, ver viagem do estoquista/repositor. Testar demissão e movimentação de equipamento.
5. Abrir Minha empresa e consultar Tabela de preços. Nenhum controle para alterar valor; conferir mesmo preço em duas contas.
6. Com entrada, caixa e exposição abastecida, clicar Abrir empresa. Aguardar clientes a pé, observar compra/fila/pagamento e saldo. Clientes em carros ainda não implementados.
7. Reentrar: conferir dinheiro, caixas, equipe, objetos e produtos; verificar controles do celular.
8. Registrar resultado OK, FALHOU ou NÃO TESTADO para cada passo e prints.

Limite: CI valida lógica e montagem, mas não simula a física e navegação real de Humanoids. Movimento/visual só podem ser aprovados dentro de Roblox/Studio. Transferências de estoque da equipe ainda acontecem na regra antes da animação.
