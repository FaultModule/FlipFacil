# Changelog

## 1.2 (não lançado)

- `DB.history`: registra cada preço novo encontrado (item, id, preço,
  data/hora), limitado a 5000 entradas.
- `/ff log`: abre uma janela com o histórico em CSV, pronto para copiar e
  colar fora do jogo.
- `/ff limparlog`: apaga só o histórico, sem mexer nos preços atuais.
- Relatório (`BuildReport`, usado por `/ff` e `/ff chat`): essências e
  tecidos agora aparecem ordenados do mais lucrativo pro menos lucrativo,
  em vez de ordem fixa.
- `/ff comprei [item] preco [qtd]`: registra o custo médio real pago por um
  item. O tooltip passa a mostrar esse custo e o preço mínimo de venda pra
  bater a margem configurada; a janela ganha a seção "MINHAS COMPRAS".
  `/ff vendi [item]` remove um registro, `/ff limparcompras` apaga todos.
- Detecção automática de compra: comprar um item rastreado (commodity) no
  leilão já registra sozinho em "minhas compras", via hook em
  `C_AuctionHouse.StartCommoditiesPurchase` + eventos
  `COMMODITY_PURCHASE_SUCCEEDED`/`FAILED`. `/ff comprei` continua existindo
  como registro manual/reserva.
- Janela: `FrameStrata` mudado pra `HIGH` (antes `MEDIUM`), pra abrir acima
  da maioria dos componentes do jogo (barras de ação, etc.).

## 1.1

- Versão inicial publicada: tooltip de valor de desencanto, comparação
  Lesser/Greater de essências, conversão tecido → Bolt, janela de
  relatório, pesquisa automática no leilão, comandos `/ff`.
