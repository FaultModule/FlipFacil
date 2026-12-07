# FlipFacil

Addon para o servidor privado **WoW Forever** (conteúdo Classic, nível 1-60).
Ajuda a lucrar no Auction House, focado nas duas profissões do autor:
**Enchanting** (desencanto, essências) e **Tailoring** (tecido → bolt).

O addon não tem acesso a nenhuma API de mercado externa: ele **aprende os
preços sozinho**, observando o que você já vê no leilão (buscas manuais ou a
pesquisa automática do próprio addon), e guarda isso entre sessões.

## Funcionalidades

1. **Tooltip de desencanto** — ao passar o mouse num item verde/azul de
   armadura ou arma, mostra:
   - preço mínimo visto no leilão para aquele item;
   - valor médio estimado de desencanto (baseado no ilvl do item);
   - até quanto vale comprar o item só para desencantar, dada uma margem
     mínima configurável;
   - aviso de "OPORTUNIDADE" quando o preço do leilão está abaixo desse
     limite.
   - comparação Lesser ↔ Greater quando o item é uma essência.

2. **Janela de relatório** (`/ff`) — fica em `FrameStrata` `HIGH` (acima da
   maioria dos componentes do jogo, como barras de ação), mostrando sempre
   do mais lucrativo pro menos lucrativo:
   - arbitragem entre essências Lesser e Greater (comprar uma, "equivaler"
     na outra forma e vender);
   - conversão de tecido cru em Bolt (Tailoring);
   - preço atual dos 5 pós de encantamento.

3. **Pesquisa automática no leilão** (`/ff pesquisar`) — com o Auction House
   aberto, dispara uma sequência de buscas (`Essence`, `Dust`, `Shard`,
   tecidos) para atualizar os preços rastreados de uma vez.

4. **Histórico / log de pesquisas** (`/ff log`) — abre uma janela com o
   histórico de preços observados, em formato CSV, pronto para copiar
   (Ctrl+A, Ctrl+C) e colar num `.csv`/`.txt` fora do jogo. Ver
   [Limitações](#limitações-conhecidas) sobre por que isso não é um export
   automático de arquivo.

5. **Minhas compras** — registra o preço que você realmente pagou por um
   item (custo médio, se comprar mais de uma vez). A partir daí, toda vez
   que você olhar aquele item de novo (nas bags, no leilão, etc.) o
   tooltip mostra o custo médio e o **preço mínimo de venda** pra bater sua
   margem configurada — resolve o problema de comprar barato e esquecer
   por quanto era pra vender depois.
   - **Automático**: comprar um dos itens rastreados (pó/essência/farpa/
     tecido) no leilão já registra sozinho — o addon fica de olho na
     função de compra de commodity da própria Auction House. Ver
     [Limitações](#limitações-conhecidas).
   - **Manual** (reserva, ou pra outros itens): `/ff comprei [item] preco
     [qtd]`.

## Comandos

| Comando | Efeito |
|---|---|
| `/ff` | abre/fecha a janela |
| `/ff pesquisar` | pesquisa todos os itens rastreados (precisa do leilão aberto) |
| `/ff chat` | manda o relatório no chat |
| `/ff log` | abre o histórico de preços em CSV, pronto para copiar |
| `/ff taxa N` | define a taxa do leilão (%) usada nos cálculos |
| `/ff margem N` | define o lucro mínimo (%) usado no "compre até" do tooltip |
| `/ff reset` | volta a janela para a posição padrão (canto direito) |
| `/ff limpar` | apaga os preços atuais guardados |
| `/ff limparlog` | apaga o histórico de pesquisas (`/ff log`), sem mexer nos preços atuais |
| `/ff comprei [item] preco [qtd]` | registra o preço pago (shift-clique o item junto com o comando) |
| `/ff vendi [item]` | remove o registro de compra daquele item (depois de vender) |
| `/ff limparcompras` | apaga todos os registros de compra |

## Itens rastreados

Cadeia completa de matéria-prima do Classic (1-60) para as duas profissões
do autor — confirmado que não falta nenhum tier nesse escopo:

- **Enchanting**: Strange/Soul/Vision/Dream/Illusion Dust; os 5 pares
  Lesser/Greater de essência (Magic, Astral, Mystic, Nether, Eternal); os 4
  pares Small/Large de farpa (Glimmering, Glowing, Radiant, Brilliant).
- **Tailoring**: Linen, Wool, Silk, Mageweave, Runecloth e seus respectivos
  Bolts.

Todos os IDs estão na tabela `ID` no topo de `FlipFacil.lua`.

## Como os preços são aprendidos

- Eventos de busca do Auction House (`AUCTION_HOUSE_BROWSE_RESULTS_*`,
  `COMMODITY_SEARCH_RESULTS_UPDATED`, `ITEM_SEARCH_RESULTS_UPDATED`)
  alimentam `SavePrice(id, price)`.
- `SavePrice` guarda sempre o **menor preço visto**, com timestamp; se dois
  preços chegam a menos de 5 segundos de diferença (resultado da mesma
  busca), mantém o menor.
- Um preço com mais de 1 hora (`STALE`) é marcado como "(antigo)" na
  interface, mas ainda é usado.
- Se o Auctionator estiver instalado, é usado como reserva quando o
  FlipFacil não tem preço próprio para um item.

## Lógica de cálculo

- **Desencanto** (`DisenchantValue`): usa a tabela `DE`, que mapeia faixas
  de ilvl para o pó/essência/farpa esperado e a quantidade média obtida.
  Armadura pesa mais o pó (0.75/0.20), arma pesa mais a essência
  (0.20/0.75). Itens raros (azul) usam só a farpa.
- **Essência Lesser↔Greater**: compara o lucro de comprar 1 Greater e tratar
  como equivalente a 3 Lesser (`p1`) contra comprar 3 Lesser e tratar como 1
  Greater (`p2`); usa o que der mais lucro. **Isso é só inteligência de
  mercado** — não existe receita no jogo que converta uma na outra.
- **Tecido → Bolt**: lucro = preço do Bolt (menos taxa) − custo das N
  unidades de tecido cru que entram na receita.
- **Cores**: verde ≥ 10% de lucro, amarelo ≥ 3%, vermelho abaixo disso.
- **Venda mínima (`TargetSell`)**: dado o custo médio pago por um item,
  `custo * (1 + margem/100) / (1 - taxa)` — o preço de venda necessário pra
  o lucro líquido (depois da taxa do leilão) bater a margem configurada.

## Dados salvos (SavedVariables)

Tudo fica em `FlipFacilDB`, salvo em
`WTF\Account\<CONTA>\SavedVariables\FlipFacil.lua`, regravado pelo próprio
WoW a cada `/reload` ou logout.

| Campo | Conteúdo |
|---|---|
| `prices` | `{ [itemID] = { p = preco, t = timestamp } }` — preço atual por item |
| `byName` | mesmo formato, indexado pelo nome do item (reserva) |
| `history` | lista de `{ id, n, p, t }`, um registro por preço novo encontrado, limitada a 5000 entradas |
| `purchases` | `{ [itemID] = { unit = custo medio, qty, t, n = nome } }` — o que você registrou com `/ff comprei` |
| `fee` | taxa do leilão em % |
| `margin` | margem mínima em % usada no "compre até" |
| `pos` | posição salva da janela |
| `shown` | se a janela deve abrir automaticamente no login |

## Limitações conhecidas

- **Addons de WoW não conseguem gravar arquivos no disco.** O `/ff log` só
  monta o texto e seleciona ele numa caixa — salvar como arquivo fora do
  jogo é manual (copiar e colar). O único arquivo real gravado pelo jogo é
  o próprio SavedVariables.
- A busca por texto (`Essence`, `Dust`, `Shard`...) traz ruído: itens que
  batem a palavra-chave mas não são material de desencanto/tailoring (ex:
  `Essence of Anarchy`, `Bone Dust`, `Crystallized Shard`). Isso não afeta
  os cálculos (que só olham os IDs certos), só aparece no histórico bruto.
- As oportunidades de "comprar item pra desencantar" só aparecem no
  tooltip, ao vivo — o histórico salvo não guarda ilvl/qualidade do item,
  só preços de materiais.
- Cálculos assumem o escopo do servidor confirmado com o autor: só
  conteúdo Classic (1-60), sem tiers de expansão (Arcane Dust, Netherweave,
  etc.).
- **Detecção automática de compra só cobre commodities** (itens
  empilháveis vendidos por quantidade, sem lance — o caso de todos os
  pós/essências/farpas/tecidos rastreados). Ela depende de
  `C_AuctionHouse.StartCommoditiesPurchase` e dos eventos
  `COMMODITY_PURCHASE_SUCCEEDED`/`FAILED` existirem nesse servidor
  customizado; o addon tenta de forma defensiva (sem travar se não
  existirem), mas não há garantia 100% nesse "Forever". `/ff comprei` e
  `/ff vendi` continuam disponíveis como registro manual/reserva, inclusive
  pra qualquer item que não seja commodity.

## Estrutura do código

Um arquivo só, `FlipFacil.lua`, dividido em seções (procure os comentários
`----` como separador):

1. Itens e nomes (`ID`, `NAMES`, `ESSENCES`, `BOLTS`, `DE`)
2. Utilidades (`Money`, `Price`, `SavePrice`, `Pct`, `Color`)
3. Desencanto (`DisenchantValue`)
4. Tooltip (`AddLines`, `OnTooltip`)
5. Relatório (`BuildReport`)
6. Janela (`CreateWindow`, `ShowWindow`, `RefreshWindow`)
7. Exportar log (`CreateExportWindow`, `BuildLogText`)
8. Pesquisa automática (`StartScan`, `SendNext`)
9. Comandos (`/ff ...`)
10. Eventos (`ADDON_LOADED`, `AUCTION_HOUSE_*`, resultados de busca)

Veja também o [CHANGELOG.md](CHANGELOG.md) para o histórico de versões.
