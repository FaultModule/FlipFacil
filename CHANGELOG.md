# Changelog

# v2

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
- **Receitas favoritas de qualquer profissão**: nova seção "FAVORITOS" no
  topo do relatório, com o lucro de comprar os materiais, fazer e vender
  cada receita escolhida (mais lucrativa primeiro; "minério até X" em
  receita de um material só).
  - Importação automática das receitas ao abrir a janela de qualquer
    profissão (`C_TradeSkillUI`), inclusive link de profissão de outro
    jogador. Catálogo salvo em `DB.recipes`, compartilhado entre os
    personagens da conta.
  - **Catálogo de todas as profissões** (`Catalogo.lua`, arquivo novo —
    feche e abra o jogo depois de atualizar; o `/reload` não carrega
    arquivo novo): as 1099 receitas do Classic que fazem item (Alchemy,
    Blacksmithing, Cooking, Enchanting, Engineering, First Aid,
    Leatherworking, Mining, Tailoring) aparecem na janela Receitas e podem
    ser favoritadas sem ter a profissão (antes só entravam as profissões
    que você abriu, ou pelo link de outro jogador). Base: wow-classic-items
    (MIT), conferida com os dados de receitas do Zygor do Forever e com as
    receitas lidas do seu jogo. A receita lida do jogo continua valendo
    mais (o Forever mudou algumas e tem novas); no login o addon tenta
    conferir cada receita do catálogo pela API (`GetRecipeSchematic`).
    Substitui as receitas prontas (`PRESETS`: fundição da Mining e `Red
Mageweave Bag`, que segue favoritada por padrão), que ficam só de
    reserva se o arquivo não carregar (o chat avisa). Substitui também a
    antiga tabela `CRAFTS`, que nunca foi lançada.
  - Itens de coleta na janela Receitas: Herbalism (ervas), Mining
    (minérios, pedras, gemas), Skinning (couros, escamas) e Fishing
    (peixes), com preço e giro. Clicar acompanha o preço (seção OUTROS); o
    tooltip mostra as receitas que usam o item, com o lucro de cada.
    `/ff fav [erva]` também acompanha o preço.
  - Item feito por duas receitas (`Gold Bar` e `Truesilver Bar`: fundir ou
    transmutar; `Essence of Water`/`Essence of Earth`; `Gordok Ogre Suit`)
    aparece duas vezes, cada uma um favorito (a segunda com a chave
    `-feitiço` em `DB.favs`).
  - Preço aproximado de NPC (`NPC ~`) pra 46 materiais de vendedor
    (frascos, linhas, tintas, temperos...) até você abrir o vendedor —
    sem isso, toda poção ficava "sem preço" pra quem nunca abriu um
    vendedor de frasco. Vale também na lista de compras da janela Upar.
  - Janela Receitas: só cria as linhas que cabem na tela e troca o conteúdo
    ao rolar (a lista passou de mil linhas). **Marcar todas** vai até 300
    de uma vez (uma profissão inteira) e também marca os itens de coleta.
  - Extrato: a fabricação estimada (`fez ~N`) só usa receita do catálogo de
    profissão que algum personagem seu tem.
  - Correção: ler uma profissão guardava uma receita por item, e a última
    lida apagava as outras (ler a Alchemy apagaria a fundição de `Gold Bar`
    da Mining). Agora a segunda receita do mesmo item fica em
    `DB.recipes[-feitiço]`, com a mesma chave de favorito do catálogo.
  - Correção: receita que usa o próprio produto (`The Mortar: Reloaded`,
    que recarrega o `Goblin Mortar`) tomava o lugar da receita do item.
    Agora não é lida, e a que já estava salva sai ao carregar.
  - Janela "Receitas" (`/ff receitas` ou botão): busca, filtro por
    profissão e por todas/favoritas/aprendidas, estrela de favorito e lucro
    por linha.
  - `/ff fav [item]`: favorita pela linha de comando — produto, material de
    uma receita só (ex.: minério → barra) ou, sem receita conhecida, só
    acompanha o preço (seção "OUTROS"; substitui a antiga tabela `WATCH`,
    que nunca foi lançada).
  - `/ff receita [Produto] = 2 [Material] ...`: cria receita na mão.
  - `/ff limparreceitas`: apaga o catálogo importado (favoritos ficam).
- Tooltip: em itens ligados aos favoritos, mostra o lucro de transformar o
  item (ex.: `Copper Ore` → `-> Copper Bar: 10s (50%)`) e o custo pra fazer.
- Preço de vendedor (NPC): abrir um vendedor guarda o preço de tudo que ele
  vende; material de NPC entra no custo das receitas (`(NPC)` no relatório).
- Pesquisa automática: botão/comando "Pesquisar favoritos"
  (`/ff pesquisar fav`), só com os itens dos favoritos; as buscas passam a
  ser montadas na hora, sem repetir busca já coberta por outra.
- **Janela principal interativa** (antes era um bloco de texto):
  - uma linha por item, com ícone, nome e lucro em ouro e % na cor do
    lucro; seções com contagem que se escondem/mostram com um clique (fica
    salvo, e a seção escondida mostra o melhor %);
  - tooltip em cada linha com a conta inteira e a idade de cada preço;
  - clique na linha: atualiza só os preços daquela linha e deixa o item
    pra comprar na tela do leilão (busca exata pela barra do próprio
    leilão; troca pra aba Comprar se precisar); Shift+clique: link no chat;
    botão direito: tira dos favoritos/OUTROS; linha "nenhum favorito" abre a
    janela Receitas;
  - ícone de relógio em preço com mais de 1 hora;
  - botões Pesquisar tudo (vira **Parar** durante a pesquisa) / Pesquisar
    favoritos / Receitas / **?** (ajuda rápida);
  - barra de status com o progresso da pesquisa e "Última pesquisa: há X";
  - rodapé com **taxa do leilão e margem editáveis** (antes só por comando)
    e legenda das cores;
  - rolagem quando passa de 80% da altura da tela.
- Fim da pesquisa (tudo/favoritos): resumo no chat com os 3 favoritos que
  mais dão lucro.
- **Atualizar uma seção só**: setinhas ao lado do título de cada seção da
  janela (FAVORITOS, ESSENCIAS, TECIDOS -> BOLT, MINHAS COMPRAS, POS,
  OUTROS) pesquisam só os itens dela; também por comando,
  `/ff pesquisar essencias|tecidos|pos|compras|outros`. As buscas de cada
  seção ficam em `SECTION_SCAN`, e Pesquisar tudo/favoritos passam a ser
  só a soma das seções (`SCAN_SETS`), com as mesmas buscas de antes.
- **Extrato** (`/ff extrato` ou botão **Extrato** no topo da janela): log
  de quanto saiu e quanto voltou no leilão, com o saldo em verde ou
  vermelho, por período (hoje / 7 dias / 30 dias / tudo) e por item.
  - Compras: commodity (agora com o preço final do `COMMODITY_PRICE_UPDATED`,
    somando todos os lotes — também melhora o custo médio de "minhas
    compras") e compra direta de item (`PlaceBid` +
    `AUCTION_HOUSE_PURCHASE_COMPLETED`).
  - Vendas: "a receber" assim que o jogo avisa que achou comprador
    (`AUCTION_HOUSE_SHOW_FORMATTED_NOTIFICATION`, ligado ao anúncio pelos
    hooks de `PostCommodity`/`PostItem`); valor exato quando o dinheiro é
    pego no correio (nota do leilão via `GetInboxInvoiceInfo`, hooks em
    `TakeInboxMoney`/`AutoLootMailItem`, sem contar duas vezes cliques
    repetidos).
  - Depósito perdido quando o anúncio expira ou é cancelado.
  - `/ff limparextrato` apaga o extrato.
  - Fabricação no extrato: cada craft (`UNIT_SPELLCAST_SUCCEEDED` com o
    feitiço da receita lida) e cada conversão de essência (1 Greater ↔ 3
    Lesser, pela mudança nas bolsas) vira um movimento `fez`. A visão "por
    item" conta um estoque por item em ordem de tempo e passa o custo dos
    materiais pro produto: Copper + Tin compradas e viradas Bronze Bar
    ficam com saldo 0 e o lucro aparece na Bronze Bar (antes Copper/Tin
    ficavam no vermelho com "falta vender" e a Bronze sem custo). Venda
    maior do que o comprado/feito, com os materiais da receita comprados,
    é tratada como fabricação estimada (`fez ~N`), o que corrige o extrato
    de antes desta versão.
  - Correção: venda de commodity entrava com quantidade 0 (a nota do
    correio vem com 0 neste cliente). Agora a quantidade sai do assunto da
    carta ou de valor ÷ preço unitário anunciado; extrato antigo com 0 é
    tratado como "não sabe quanto".
  - Venda com o dinheiro a caminho já conta: o "a receber" entra no saldo
    do item e no saldo geral pela estimativa (com `~`; "vendeu 10 (no
    correio)", "chega em N min"). Antes o produto vendido ficava no
    vermelho com "falta vender" até o dinheiro chegar.
  - Aba Leilões do leilão: com o leilão aberto (ao abrir, ao abrir o
    Extrato ou depois de um aviso de venda) o addon lê seus anúncios
    (`QueryOwnedAuctions` + `OWNED_AUCTIONS_UPDATED`). As linhas "Sold"
    dão a quantidade e o valor exatos do que está a caminho, inclusive
    venda feita com você offline; as ativas guardam o preço por unidade.
  - "Por item": material que foi todo pra fabricação não aparece mais
    sozinho com 0c — fica embaixo do produto ("usou 20 Solid Stone",
    com o custo), e o produto mostra o lucro.
  - Correção: toda venda de commodity gerava um "depósito perdido" falso
    (o jogo também avisa que o anúncio vendido saiu da lista). Agora o
    addon espera 3s e descarta se veio o aviso de venda; os falsos que já
    estão no extrato saem quando dá pra ligar à venda (mesmo segundo do "a
    receber", ou pela aba Leilões).
  - Correção: a carta pegava o "a receber" mais antigo do item, mesmo de
    outra venda (a carta da 1ª Bronze Bar "comia" o aviso da 2ª). Agora
    precisa bater o valor e ter dado tempo de chegar (1h); a venda fica na
    hora em que achou comprador.
  - Correção: a fabricação estimada (`fez ~N`) pegava material que um
    craft visto ia usar (1 Crafted Heavy Shot vendido levava um Copper Bar
    comprado pra Bronze Bar: "comprou 10 / usou 11").
  - Começo do extrato (`DB.ledgerFrom`): venda de anúncio de antes do
    extrato começar, ou de antes do `/ff limparextrato`, aparece em cinza
    e não entra no saldo (o custo dela não está no extrato).
- **Upar profissão** (`/ff upar` ou botão **Upar** na janela): escolha a
  profissão e o nível atual e veja quanto custa ir até 300 — rota passo a
  passo, lista de compras, sobras pra vender e **Pesquisar materiais** pra
  atualizar os preços. Rotas (`LEVEL_ROUTES`) pra Alchemy, Blacksmithing,
  Cooking, Enchanting, Engineering, First Aid, Leatherworking e Tailoring,
  baseadas nos guias de Classic; usa o que passos anteriores fizeram e faz
  material intermediário quando sai mais barato que o leilão.
  - Importação de receitas: passa a guardar também as que não fazem item
    (encantamentos, em `DB.spells`), a cor de cada receita no seu nível
    (`diff`) e o seu nível na profissão (`DB.profRead[prof].skill`).
  - `ReadProfession` ganhou o parâmetro `focus` (false = não abre a janela
    Receitas depois de ler).
  - Funciona sem ter a profissão: `LEVEL_RECIPES`/`LEVEL_NAMES` trazem os
    materiais de todas as receitas das rotas (e das que fazem material
    delas); receita lida do jogo continua tendo prioridade.
  - Lista de materiais em primeiro, no formato `Item - N un - custo`;
    material de NPC (`VENDOR_ITEMS`) aparece como `vendedor` e não é
    pesquisado no leilão; resumo do custo no chat no fim da pesquisa
    (`section.done` no `StartScanList`).
  - Rodapé da janela em três linhas (botões, custo, sobras): o texto do
    custo cortava as sobras.
  - Correção: material intermediário sem preço no leilão era feito em vez
    de comprado, em cascata (Leatherworking pedia ~20 mil Heavy Leather pra
    fazer Thick/Rugged Leather). Agora só faz quando o preço do leilão é
    conhecido e fazer sai mais barato; sem preço, entra na lista pra
    pesquisar.
- Janela Receitas: ordem por lucro %, lucro em ouro ou nome; filtros
  (profissão, mostrar, ordem) salvos entre sessões; Shift+clique põe o link
  no chat.
- Botão no minimapa (clique: janela; direito: receitas; arrastar: move;
  `/ff minimapa` esconde/mostra).
- Tooltip de item: título "FlipFacil" no bloco do addon e idade do preço
  (`20s (ha 5 min)`) no lugar do genérico "(antigo)".
- **Giro (vendas por hora)**: nova coluna `vende/h` na janela principal e
  na janela Receitas, mais tooltips e `/ff chat`.
  - Estimativa: a cada pesquisa o addon guarda uma foto das listagens mais
    baratas de cada item acompanhado (`DB.depth`) e, na pesquisa seguinte
    (entre 2 min e 12 h depois), conta como vendido o que sumiu de baixo
    pra cima. Listagem nova e leilão caro que expirou não entram. Medições
    acumuladas em `DB.sales`, com meia-vida de 2 dias.
  - As pesquisas (tudo/favoritos) ganham uma busca por item pra cada
    produto favorito, item de OUTROS e de MINHAS COMPRAS; o "tudo" faz
    também pras essências (Lesser e Greater), Bolts e pós — sem isso a
    coluna `vende/h` dessas seções nunca enchia. Clicar numa linha ou num
    item na tela do leilão também mede.
  - "Lucro/h possível" no tooltip das receitas (lucro por craft × vendas/h).
  - Ordenar: botão direito no título FAVORITOS troca entre lucro %, giro e
    lucro/h; na janela Receitas, `Ordem: giro`.
  - Títulos das seções mostram os rótulos das colunas (`vende/h`, `lucro`,
    `preco`...); janela principal mais larga (480) pra caber a coluna.
  - `/ff limpar` também apaga as medições de giro.
- Correção: preço de item comum (não-commodity) vindo da busca por item
  nunca era salvo (o código lia `buyoutPrice`; o campo certo é
  `buyoutAmount`).
- **Suas profissões** na janela Receitas: um botão por profissão do
  personagem que faz item (coleta, pesca e arqueologia ficam de fora).
  Lida = mostra a contagem e filtra a lista (botão direito relê); não lida =
  `Ler <profissão>`, que abre a janela da profissão
  (`C_TradeSkillUI.OpenTradeSkill`), lê as receitas e já filtra nela.
  Profissões lidas ficam em `DB.profRead`.
- Aviso no chat ao entrar no jogo (uma vez por sessão) quando alguma
  profissão sua ainda não foi lida — antes a culinária, por exemplo, só
  aparecia se você abrisse a janela dela por conta própria.
- Janela Receitas: botão **Marcar todas / Desmarcar todas** favorita ou
  tira dos favoritos tudo que está na lista (com a busca e os filtros). A
  contagem de receitas foi pra cima da lista, pra não ficar cortada entre
  os botões.
- **Pesquisar lista** (janela Receitas, com o leilão aberto): pesquisa o
  preço de produtos e materiais de todas as receitas visíveis, sem precisar
  favoritar — ex.: `Prof: Cooking` + Pesquisar lista mostra o lucro de cada
  comida. Resumo das 3 melhores no chat; limite de 200 buscas.
- Tooltip das receitas avisa quando falta preço de material (pesquisar ou,
  se for de NPC, abrir o vendedor).
- Correção: o arquivo passou de 200 variáveis locais (limite do Lua do
  WoW), o que impediria o addon de carregar. As seções grandes agora ficam
  em blocos `do ... end`.
- Correção: abrir/fechar o leilão não atualizava a janela Receitas (o botão
  Pesquisar lista ficava ligado com o leilão fechado).
- **Média de 7 dias** (`Market`, dados em `DB.market`): além do menor preço
  de agora, o addon guarda um resumo por dia de cada item visto nas buscas
  (buscas a menos de 30 min uma da outra contam como uma) e calcula a média
  de mercado = mediana das médias diárias dos últimos 7 dias.
  - Tooltip: linha `Media 7 dias` (`agora 20% abaixo  25s (3 dias)`) e o
    aviso **ABAIXO DA MEDIA!** quando comprar agora e revender pela média dá
    a margem (já com a taxa), com o lucro e o "compre até". Só com preço de
    2 dias ou mais e preço de agora com menos de 1 hora.
  - Janela: nova seção **ABAIXO DA MÉDIA**, logo depois dos FAVORITOS, com
    os itens acompanhados que estão baratos agora; setinhas do título ou
    `/ff pesquisar media` conferem.
  - Média também nos tooltips das linhas de preço, de MINHAS COMPRAS e dos
    itens de coleta da janela Receitas.
  - `/ff limpar` também apaga as médias.
- **Conta em cadeia nas receitas**: `RecipeProfit` usa `MatCost(m, receita)`,
  que compara comprar o material com fazer ele (até 3 níveis: `Bronze Bar`
  pelo `Copper Bar` + `Tin Bar`, e essas pelo minério), com receita da
  mesma profissão, manual ou de profissão já lida. Material sem preço no
  leilão que dá pra fazer não deixa a receita "sem preço". Tooltip mostra
  `(fazer)` e o que vai no material; as pesquisas (favoritos, clique na
  linha, Pesquisar lista) buscam também os materiais dos materiais
  (`ChainNames`). A janela Upar continua com a conta dela (`MatCost(m)` só
  compra).
- **Ajuda na hora de anunciar**: painel embaixo do leilão, na aba Vender,
  com o menor anúncio de outro vendedor (e o seu), a média de 7 dias, o seu
  custo (Extrato, Minhas compras ou custo de fazer hoje), o mínimo pra
  margem, o lucro ou **PREJUIZO** do preço digitado (por unidade e no
  total) e avisos (acima do menor anúncio, menor anúncio abaixo do seu
  mínimo, bem abaixo da média, rende mais desencantar). Botão **Usar X**
  põe o preço sugerido (1c ou 1s abaixo do menor anúncio, nunca abaixo do
  seu mínimo). Ganchos em `UpdatePostState` das telas de venda, como o
  Zygor do Forever. `/ff venda` liga/desliga (`DB.ui.sellHelpOff`).
  - Ajuste: a margem deixou de ser piso da sugestão. Com lucro abaixo da
    margem, o botão segue o mercado (1c abaixo do menor anúncio) e a dica
    mostra o lucro e a margem; só sobe pro preço da margem quando seguir o
    mercado dá prejuízo. Antes, um item com lucro de 15% e margem de 30%
    recebia uma sugestão acima do menor anúncio, que não vendia.
  - **Preço do NPC**: o painel mostra quanto o vendedor paga, nunca sugere
    um preço que renda menos que isso e avisa quando o NPC paga mais que o
    leilão (ex.: comida) ou quando tem anúncio abaixo do preço do NPC
    (comprar e vender pro vendedor dá lucro).
  - Linha do preço digitado mostra quanto você recebe já sem a taxa; linha
    do custo mostra a partir de quanto dá lucro (custo + taxa) além do
    preço da margem; o aviso "menor anúncio abaixo do seu mínimo" virou
    "abaixo do seu custo" (só quando vender agora dá prejuízo).
  - Tooltip e MINHAS COMPRAS: "Venda mínima p/ lucro" (que já incluía a
    margem) virou duas linhas, "Lucro acima de" e "Venda p/ margem X%".
- **Coluna "% compra"** na janela principal (à esquerda do vende/h): lucro
  em % vendendo agora pelo menor anúncio (já sem a taxa) sobre o preço por
  unidade da última compra do item — a compra mais nova do Extrato ou, sem
  ela, o custo médio de Minhas compras. Mesmas cores do lucro (verde 10%+,
  amarelo 3%+, vermelho abaixo). Só aparece em itens que você comprou; o
  tooltip da linha mostra o preço pago e a conta. Janela 55px mais larga.
- **Cabeçalho único das colunas** (`Item | % Compra | Venda/h | Lucro`),
  fixo em cima da lista (não rola). Os rótulos repetidos em cada seção
  saíram; o título da seção escondida continua mostrando o "melhor %".
  Passar o mouse em cada coluna explica o que ela mostra. Em seções onde a
  coluna Lucro mostra outra coisa (MINHAS COMPRAS: venda mínima; POS e
  OUTROS: preço), o tooltip do título da seção avisa.
- **Código dividido em módulos.** O `FlipFacil.lua` (6.700 linhas) virou
  33 arquivos em `Core/`, `Data/`, `Prices/`, `Recipes/`, `Market/`,
  `Trading/`, `Ledger/`, `Report/`, `Leveler/`, `Scan/` e `UI/`, cada um
  com uma responsabilidade (veja "Estrutura do código" no README). Os
  arquivos conversam pela tabela `NS`; o estado da sessão dividido fica em
  `NS.State`; o banco chega em cada arquivo por `NS.OnDBReady`. Os blocos
  `do ... end` (contorno do limite de 200 locais por arquivo) saíram.
  Sem mudança de comportamento, a não ser a organização:
  - Valores padrão do banco em `Core/Database.lua` (`InitDB`), fora do
    tratamento de eventos.
  - `Core/Events.lua` só encaminha cada evento pro módulo dono; a
    detecção de compra (`Trading/BuyDetect.lua`) e a captura de preços dos
    resultados do leilão (`Prices/AuctionCapture.lua`) têm o próprio código.
  - Profissões do personagem (`MyProfessions`, `ProfRead`...) saíram da
    janela Receitas pra `Recipes/Professions.lua`; `CoverNames` foi pra
    pesquisa automática.
  - A janela principal e a janela Receitas não expõem mais os frames:
    `ResetWindowPosition`, `SetScanProgress` e `IsPickerShown`.
  - **Depois de atualizar: feche e abra o jogo** (arquivo novo não entra
    com `/reload`).
- **Visual novo em todas as janelas** (principal, Receitas, Upar,
  Extrato, log e o painel da ajuda na hora de anunciar): fundo escuro liso
  com borda fina, barra de título com a linha verde do FlipFacil e o nome
  da janela, botão de fechar discreto (fica vermelho no mouse), botões
  lisos com destaque verde no mouse (a ação principal de cada janela é
  verde: Pesquisar tudo, Pesquisar lista, Pesquisar materiais, Usar X),
  fundo mais escuro atrás das listas, linhas alternadas e títulos de seção
  com faixa verde. Barra de progresso da pesquisa na cor do addon. Botões
  que não tinham texto de ajuda ganharam (Pesquisar tudo, Pesquisar
  favoritos, Receitas, Meu nível, fechar). A janela do `/ff log` agora
  fecha com Esc. Tudo vem de `UI/Theme.lua`, que substituiu o fundo, o
  título, o fechar e o realce de linha que cada janela montava sozinha (e
  os cabeçalhos de seção iguais do Upar e do Extrato).
- **Ajuda na hora de anunciar: linha da última compra.** Embaixo do
  resultado do preço digitado (que usa o custo médio do que sobrou), uma
  linha nova compara o mesmo preço com a última compra do item (Extrato
  ou, sem ela, Minhas compras): lucro ou **PREJUIZO** por unidade e no
  total, nas mesmas cores, com o preço pago e há quanto tempo. Painel 15px
  mais alto. `LastBuy` saiu do relatório pra `Trading/Purchases.lua`, e as
  duas linhas usam a mesma `ProfitLine`.

- **Ajuda na hora de comprar** (`UI/BuyHelper.lua`, `/ff compra`): na aba
  Comprar do leilão, um painel embaixo da janela mostra até quanto pagar
  por unidade pelo melhor uso do item (revender pela média de 7 dias,
  virar Bolt, desencantar, juntar/quebrar essência — `Trading/BuyLimits.lua`),
  quanto custa a quantidade escolhida (média e o anúncio mais caro, em
  vermelho quando passa do máximo), quantas unidades estão até o máximo
  (com o botão **Qtd até o máximo**), em quantos dias o leilão absorve o
  seu estoque pelo giro (`DaysToSell`) e a sua última compra e venda do
  item, com aviso de recompra mais cara do que vendeu.
- **Desencanto no Extrato**: o feitiço Disenchant vira um movimento
  "desencantou" com o que saiu (pó, essência, fragmento). O custo do item
  passa pro que saiu, dividido pelo preço de cada um, igual à fabricação.
  Antes, o item desencantado ficava como estoque parado e o pó aparecia
  como lucro sem custo; a ajuda na hora de anunciar também passa a saber o
  custo do pó (`Ledger/Ledger.lua`, `Totals` em `Ledger/LedgerStats.lua`).
- **Seção COMPRAR PRA DESENCANTAR** na janela principal: equipamento visto
  no leilão nas últimas 24 h que vale mais desencantado do que custa, com
  a sua margem (`DisenchantDeals` em `Trading/Disenchant.lua`). As
  setinhas da seção conferem os itens e o preço dos pós e essências.
- **Ajuda na hora de anunciar**: mostra o depósito da duração escolhida
  (volta se vender) e dois avisos novos — essência que rende mais na outra
  forma (junte 3 Lesser em 1 Greater ou quebre) e lote grande demais pro
  giro (mais do que o leilão compra em 12 h: `SuggestedLot`). O painel
  usa o novo `UI/AHPanel.lua`, que também serve à ajuda na hora de
  comprar.
- **Tooltip**: "Você vendeu há X por Y" quando você vendeu o item nas
  últimas 24 h (`LastSale`).
- **Taxa do leilão**: banco novo começa com 5% (antes 0%), e o rótulo da
  taxa na janela principal fica vermelho quando ela está em 0.
- **Depois de atualizar: feche e abra o jogo** (três arquivos novos:
  `Trading/BuyLimits.lua`, `UI/AHPanel.lua`, `UI/BuyHelper.lua`).

- **Correções da varredura do código:**
  - **Extrato — uma carta paga vários "a receber".** Cada comprador de um
    commodity gera um aviso de venda, mas o jogo junta as vendas numa carta
    só. Antes a carta fechava só um aviso (e muitas vezes nenhum, porque
    exigia o valor exato de um aviso): os outros ficavam "no correio" por 31
    dias e o dinheiro contava duas vezes. Agora a carta fecha todos os que
    ela paga, do mais antigo pro mais novo, até somar a quantidade e o valor
    (`MatchPending`/`OnTakeMail` em `Ledger/Ledger.lua`).
  - **Extrato — anúncio vendido em parte não some mais.** O aviso de que o
    anúncio saiu da lista (que o jogo manda também numa venda) apagava o
    anúncio guardado; os avisos de venda seguintes do mesmo lote ficavam
    sem preço e sem quantidade, e a perda do depósito do resto não era
    registrada (`AuctionLost`).
  - **Extrato — "a receber" sem quantidade não zera mais o estoque** do
    item (estragava o custo do que sobrou e o "Seu custo" da venda rápida),
    e a fabricação estimada usa o material mais escasso, não o mais
    abundante (`Totals` em `Ledger/LedgerStats.lua`).
  - **Extrato — duas cartas iguais** (mesmo item, quantidade e valor): a
    segunda não é mais ignorada quando a caixa do correio encolhe.
  - **Extrato — aba Leilões**: leitura pedida cedo demais fica marcada pra
    alguns segundos depois, em vez de ser descartada.
  - **"Compre até" com uma conta só** (`MaxBuy` em `Core/Util.lua`): na
    seção TECIDOS -> BOLT e nas receitas de um material, o "compre até" era
    o ponto de empate (0% de lucro); agora inclui a margem, como no resto
    do addon. "Lucro acima de" também virou uma função só (`ProfitFloor`).
  - **Ajuda na hora de comprar**: "revender" só com média de 2 dias ou
    mais; o painel some quando o leilão fecha (antes reaparecia com o item
    antigo); contagens com "+" e sem o botão de quantidade enquanto o
    leilão ainda não mandou a lista inteira.
  - **`/ff taxa` e `/ff margem`** aceitam só 0 a 99 (taxa 100 dividia por
    zero) e atualizam as janelas.
  - **Menos travada**: o histórico de preços corta em lotes de 500 (antes
    movia a lista inteira a cada preço novo) e a seção COMPRAR PRA
    DESENCANTAR refaz a lista no máximo a cada 10 s.
  - **Desencanto**: pega o item também quando o clique passa pelo
    `PickupContainerItem`, aceita o nome com sufixo ("of the Monkey") e um
    clique só vale pra um desencanto.
  - **Varinhas (wands) fora do desencanto**: neste servidor elas não
    desencantam. Saem do valor de desencanto no tooltip, da seção COMPRAR
    PRA DESENCANTAR, do "compre até pra desencantar" da ajuda na hora de
    comprar e do aviso "desencantar rende mais" da venda rápida
    (`CanDisenchant` em `Trading/Disenchant.lua`).
  - **COMPRAR PRA DESENCANTAR mostra o "compre até"** na coluna da direita
    (com o % na cor do lucro) e o preço de agora ao lado do nome, em vez do
    lucro por item: o lucro do desencanto é uma média, só vale em
    quantidade e só pro anúncio mais barato. O lucro estimado continua no
    tooltip da linha (`DealRow` em `Report/Report.lua`).
  - **Desencanto numa linha só**: desencantos do mesmo item com menos de
    5 min entre um e outro juntam na mesma linha mesmo com avisos de venda
    ou outros itens no meio (antes, 53 capas viraram 7 linhas). A linha só
    fecha com outro movimento do próprio item: comprar mais, fabricar ou
    vender (`OpenDisenchantLine` em `Ledger/Ledger.lua`).
  - **"A receber" limitado ao lote**: os avisos sem quantidade de um
    anúncio, somados com as vendas exatas dele (aba Leilões ou correio),
    não passam mais do tamanho do lote (antes um lote de 30 Strange Dust
    chegou a contar 43). `LotTake` em `Totals`.
  - Botão "Ler" da janela Upar ganhou texto de ajuda; o "?" da janela
    principal fala da ajuda na hora de comprar e da seção de desencanto.
  - **Venda parcial não apaga outra venda do mesmo lote**: o jogo às vezes
    usa o mesmo número de anúncio na linha vendida de outra venda parcial;
    o addon sobrescrevia a quantidade e o valor da primeira (12 Strange
    Dust viraram 9, 20 Campfire viraram 4). Agora valor diferente vira
    outra venda (`SoldRow`, hoje `SyncSold`, em `Ledger/Ledger.lua`).
  - **Carta de várias vendas não sai mais do lucro por causa de aviso
    velho**: ao juntar os "a receber" que uma carta paga, os de antes do
    extrato entravam primeiro (eram os mais antigos) e a venda inteira
    ficava marcada como de antes do extrato (uma carta de 122 Strange Dust
    vendidos na hora sumiu do lucro). Agora os do extrato vêm primeiro e os
    velhos só entram se sobrar (`MatchPending` em `Ledger/Ledger.lua`).
- **Coluna "% Compra" virou "% Custo"**: o lucro em % agora é sobre o
  custo do que você tem no estoque do Extrato (comprado, fabricado com o
  custo dos materiais ou saído do desencanto), não sobre a última compra
  do próprio item. Antes, Bolt fabricado com Linen comprado aparecia com
  ~2% (usava Bolts comprados prontos a 55c) quando o real era ~57%, e pó
  de desencanto ficava vazio. Sem estoque no Extrato, continua usando a
  última compra. O extrato é calculado uma vez por atualização da janela
  (`AddCostPct` em `Report/Report.lua`, `StockCostIn` em
  `Ledger/LedgerStats.lua`).
- **Seção ABAIXO DA MÉDIA virou MATERIAL BARATO** (avaliação de 14/12):
  - **Só o que você compra**: materiais dos favoritos, OUTROS e MINHAS
    COMPRAS, fora material de NPC e o que você fabrica ou desencanta. Pra
    esses, preço abaixo da média quer dizer "segure", não "compre" (a
    seção mandava comprar Bolt, Robe, pó e essência). `BuyItems` e
    `MadeItems` em `Report/Report.lua`.
  - **O seu anúncio não é mais o "preço de agora"**: a busca por item
    separa os seus anúncios dos outros (`CommodityBook`/`ItemBook` em
    `Market/Sales.lua`), e a busca por nome descarta o menor preço quando
    ele pode ser o seu (`SaveBrowse`/`OwnMin` em
    `Prices/AuctionCapture.lua`). Em 14/12 a seção mandava comprar Stylish
    Red Shirt a 2s85: eram as suas camisas.
  - **Queda do mercado não é oportunidade**: pela foto da última busca por
    item (até 1 h), se já tem mais unidade barata do que perto da média
    (até 10% acima ou abaixo), é queda — a média de 7 dias é que está
    atrasada. O item sai da seção, e o tooltip mostra "caiu" e "Preço
    caiu" em amarelo no lugar do ABAIXO DA MEDIA! (`DipCheck` em
    `Market/Sales.lua`, `Market` em `Prices/Prices.lua`). Em 14/12 a White
    Linen Robe a 4s99 (média 8s82) aparecia como "+68%", com 48 unidades
    já no preço novo.
  - **Lucro total possível** ao lado do nome: unidades à venda até o
    "compre até" × lucro por unidade, no máximo o que o giro vende em um
    dia; a seção ordena por ele. Sem foto recente, "não conferido" (o
    tooltip do item também avisa).
  - `/ff pesquisar barato` (ou `material`); `media` continua valendo.
- **Giro conta o que compram do seu anúncio e não confunde cancelamento com
  venda**: a foto do leilão guarda os seus anúncios à parte (`mine` em
  `DB.depth`). O que você anuncia ou tira sem vender (cancelou, expirou)
  muda a foto anterior na hora (`OwnChanged` em `Market/Sales.lua`,
  chamado pelo extrato): cancelar um lote de Bolts pra anunciar mais
  barato não conta mais como venda do lote inteiro, e o que compram do seu
  lote novo entre duas pesquisas passa a contar.
- **Ajuda na hora de anunciar** (`UI/SellHelper.lua`):
  - **Preço atrás dos lotes que somem rápido**: num commodity com giro
    medido, os lotes pequenos mais baratos que o leilão leva em até 30 min
    são ignorados, e a sugestão fica um passo abaixo do primeiro lote
    grande, explicando quantas unidades ficam na frente e em quanto tempo
    somem (`BehindQuickLots` e `UnitsAhead` em `Market/Sales.lua`). Item
    que não empilha (roupa) segue um passo abaixo do mais barato.
  - Preço acima do menor anúncio: "na sua frente: N un., somem em ~X min"
    pelo giro (`AheadHint`).
  - **Aviso de commodity de 48h**: o depósito é o maior e se perde se não
    vender; mostra o de 12h pra comparar (`LongPostHint`).
- **Extrato** (`Ledger/Ledger.lua`, salvo onde diz outro arquivo):
  - **Desencanto com o item errado**: clicar numa pilha de pó logo antes de
    desencantar gravava "desencantou Strange Dust". Clique em item que não
    desencanta não conta mais (`CanDisenchant`, agora publicada em `NS`);
    sem clique nem nome do alvo, vale o item do desencanto anterior, até
    5 min (`DisenchantSource`).
  - **Venda casada com o aviso de outro leilão**: a linha da aba Leilões só
    completa aviso do mesmo anúncio ou aviso que veio sem número
    (`NoticeOrNew`, `ClosestNotice`).
  - **Vendas parciais iguais do mesmo lote** (mesma quantidade e valor) não
    viram uma venda só, e a carta pega antes de o addon ler a aba Leilões
    não volta como "a receber" (`AlreadyTaken`). A separação pela hora da
    carta (`SameSale`) foi trocada depois: ver **Extrato — a mesma venda
    contada várias vezes**, mais abaixo.
  - **Avisos sem quantidade do mesmo anúncio numa linha só** na janela
    Extrato (`- N avisos`), com o valor do que falta do lote, ou "já
    contado". Antes cada aviso aparecia com o valor do lote inteiro (27
    linhas no lote de 405 Campfire Kit); o saldo já era limitado, agora a
    lista bate com ele (`pendOf` em `Totals`, `Ledger/LedgerStats.lua`;
    `EntryRow`/`RefreshLedger` em `UI/LedgerWindow.lua`).
  - **"A receber" sem carta sai sozinho**: ao fechar o correio, o aviso
    cuja carta devia ter chegado há mais de 1 h e não está lá sai do
    extrato, com aviso no chat; se a carta aparecer depois, ela entra
    quando você pegar (`DropMissing`). Com mais cartas do que o correio
    mostra, não confere.
  - **Fabricação numa linha só**: crafts da mesma receita com menos de
    5 min entre um e outro juntam mesmo com compras ou vendas de outros
    itens no meio (antes, as compras de ombreira feitas enquanto fabricava
    partiam os Bolts em várias linhas). Movimento do produto ou de um
    material continua fechando a linha (`OpenCraftLine`).
  - **Depósito perdido sem valor guardado** (anúncio que o addon não viu
    ser criado, como os 437 Soul Dust): commodity entra com o que o jogo
    cobra na menor duração que bate com o tempo que faltava, marcado
    "(estimado)"; item comum fica de fora, com aviso no chat
    (`EstimateDeposit`; `dur` em `DB.auctions`).
  - Arquivo salvo de 14/12 corrigido à mão, com o jogo fechado (backup
    `FlipFacil.lua.bak-pendencias`): três desencantos gravados com o item
    errado e quatro "a receber" de vendas antigas que nunca iam chegar.
- **Visual novo, com cara de app de corretora** (`UI/Theme.lua` reescrito;
  todas as janelas usam ele):
  - Fundo escuro liso, cartões com borda fina, texto claro com cinza nos
    rótulos, fonte estreita (Arial Narrow; a padrão do jogo em russo e nas
    línguas asiáticas) em tamanhos fixos. O verde do FlipFacil (`#2ee6a6`)
    fica só na ação principal e na aba escolhida.
  - Cores de resultado novas, as mesmas no chat e nas janelas, sempre junto
    de sinal ou texto: verde-água `#26a69a` (10%+ / lucro), âmbar `#e3b341`
    (3%+ / aviso), vermelho `#ef5350` (abaixo de 3% / prejuízo), cinza
    `#8b949e` (`NS.GOOD`, `NS.MID`, `NS.BAD`, `NS.GRAY`, `NS.BRAND` em
    `Core/Core.lua`; o critério dos níveis ficou só em `ProfitLevel`,
    `Core/Util.lua`).
  - Peças novas no `Theme`: botões lisos (principal, secundário, só texto,
    parar), abas com sublinhado, grupo de botões lado a lado (período),
    campo com borda verde ao digitar, busca com "x", barra de rolagem fina
    que só aparece quando a lista não cabe, cartão de indicador
    (`StatTile`), selo de % (`Badge`/`SetPctBadge`) e cabeçalho de seção.
- **Janela principal** (`UI/MainWindow.lua`, agora com 540 px):
  - Abas no alto — Mercado, Extrato, Gráficos, Receitas, Upar — e "?" com
    a ajuda rápida (clique: comandos no chat). Os botões Extrato, Receitas
    e Upar viraram essas abas.
  - 4 cartões: resultado de hoje (com os 7 dias embaixo), dinheiro a
    caminho do correio, estoque e a melhor oportunidade agora (mais lucro
    por hora; clique abre os gráficos dela). Os três primeiros abrem o
    Extrato. Recontados no máximo a cada 2 s.
  - "Pesquisar tudo" vira "Parar" vermelho durante a pesquisa; busca
    "Filtrar itens" mostra só as linhas com aquele nome, em todas as seções
    (inclusive as escondidas); barra fina de progresso embaixo do status.
  - Cabeçalho das colunas fixo, com dica em cada uma; linhas de 20 px (eram
    18; vale pra todas as listas) com o ícone sem a moldura; lucro com selo
    colorido de %. **Ctrl+clique** numa linha abre os gráficos do item.
  - Rodapé com a taxa, a margem e a legenda das cores.
- **Extrato** (`UI/LedgerWindow.lua`): período (Hoje, 7 dias, 30 dias,
  Tudo) e visão (Movimentos, Por item) viraram botões lado a lado no lugar
  dos botões que trocavam a cada clique; o rodapé virou 4 cartões (saldo do
  período, gasto, retorno, no correio), com o valor exato na dica.
- **Receitas, Upar, Log e painel do leilão** (`UI/RecipePicker.lua`,
  `UI/LevelerWindow.lua`, `UI/LogExport.lua`, `UI/AHPanel.lua`): mesmo
  visual (busca com "x", campos, listas em cartão, ícones sem moldura).
- **Janela Gráficos** (arquivos novos `Report/ChartData.lua`,
  `UI/ChartKit.lua` e `UI/ChartsWindow.lua` — feche e abra o jogo depois de
  atualizar; o `/reload` não carrega arquivo novo). Abre pela aba Gráficos
  da janela principal, por `/ff graficos`, com Ctrl+clique numa linha ou
  clicando no cartão da melhor oportunidade. Períodos Hoje / 7 dias /
  30 dias / Tudo; toda barra e todo ponto têm dica com os números, e todo
  gráfico tem o botão **Tabela**.
  - **Resultado**: cartões (resultado do período, lucro realizado com a
    margem em %, vendido, estoque); resultado por dia (por hora em "Hoje");
    saldo acumulado em degraus; lucro por item (os que mais deram lucro e,
    no fim, até 3 de prejuízo; clique abre o item).
  - **Item**: busca e < > pelos itens com preço guardado; cartões (preço
    de agora contra a média, média de 7 dias, "compre até", giro com o lote
    pra anunciar de uma vez); preço no tempo (menor anúncio de cada
    pesquisa e média de cada dia, com as linhas da média, do "compre até" e
    do "lucro acima de" do seu custo); livro de ofertas (unidades a cada
    preço, os seus anúncios em laranja, linha do "compre até", "somem em
    ~X" pelo giro); botão Pesquisar.
  - **Oportunidades**: lucro × giro (um ponto por oportunidade, cor pelo
    grupo — receitas, revenda, desencanto —, linha da sua margem, nome dos
    3 de mais lucro por hora; clique abre o item) e as 8 com mais lucro por
    hora possível.
  - **Horários**: melhor hora e melhor dia da semana pra vender, número de
    vendas e valor médio; colunas por hora do dia e por dia da semana.
  - `DB.ui.charts` guarda a aba, o período e o item escolhidos.
- `/ff graficos` (ou `grafico`, `charts`): abre/fecha a janela Gráficos.
- **Contas novas, cada uma num lugar só** (usadas pelos cartões e pelos
  gráficos):
  - `Totals` (`Ledger/LedgerStats.lua`): `T.saldo` (o saldo do período,
    antes somado em cada janela) e `it.realized` (lucro só do que já
    vendeu: o custo do que sobrou não entra).
  - `Market` (`Prices/Prices.lua`) devolve o "compre até" (`upTo`) sempre,
    não só quando há oportunidade.
  - `TrustedRate` publicada (`Market/Sales.lua`).
  - `Core/Util.lua`: `MoneyRounded` (números grandes dos cartões),
    `MoneyShort` (eixos: 120g, 4.5g, 80s), `SignedMoney` (+/- com cor),
    `Midnight` (meia-noite de N dias atrás), `Trim1`.
  - `Report/Report.lua`: `SetProfit` (lucro, dinheiro e % de uma linha) e
    `RowProfitHour` (lucro por hora de uma linha).
- **Extrato — a mesma venda contada várias vezes** (`Ledger/Ledger.lua`):
  neste cliente, o tempo até a carta chegar (`timeLeftSeconds`) das linhas
  "Sold" da aba Leilões muitas vezes volta perto de 1 h a cada leitura, em
  vez de diminuir. Como a venda era reconhecida pela hora da carta
  (`SameSale`), cada leitura virava mais um "a receber": a venda de 20
  Greater Mystic Essence (7g 03s) apareceu como 76 (26g 71s). Agora, a
  cada leitura, as vendas de um anúncio casam uma a uma, pelo valor, com
  as linhas dele que ainda esperam a carta (`SyncSold`, `LinkedSales`,
  `TakeSameValue`); só o que sobra vai pro aviso de venda dele ou vira
  venda nova (`NoticeOrNew`). A hora da carta só anda pra trás
  (`FillSold`): uma leitura travada em 1 h não adia mais a carta.
- **Extrato — "a receber" sem carta não saía**: o correio era contado ao
  fechar, quando o jogo pode não contar mais as cartas, e a limpeza achava
  que havia cartas escondidas. Agora a contagem é feita com o correio
  aberto (`RefreshMailCache`). Os 32 "a receber" sem carta do seu extrato
  (30 da Greater Mystic Essence, 1 Strange Dust, 1 Lesser Astral Essence)
  devem sair na próxima vez que você abrir e fechar o correio.
- **Extrato — venda repetida pelo jogo** (`Ledger/Ledger.lua`): em 15/12 o
  jogo mandou 4 vezes o aviso e a linha da aba Leilões das vendas de 22 e
  de 12 Bolt of Woolen Cloth de um anúncio, e o extrato ficou com 102 Bolts
  (~5g 30s) a mais do que o anúncio tinha. Agora o anúncio guarda quanto
  estava à venda numa hora base (`q0`, `qAt` em `DB.auctions`, ao anunciar
  ou na primeira leitura da aba Leilões) e, a cada leitura, as linhas dele
  não passam do que ele vendeu desde então (`q0` menos o que ainda está à
  venda; sem a parte à venda na leitura, `q0`). O que passa sai do "a
  receber" mais novo pro mais velho, com aviso no chat (`TrimOversold`,
  `TrimRepeats`). Se a carta de uma linha tirada chegar, ela entra quando
  você pegar.
- **Extrato — correio cheio avisa no chat**: com mais cartas do que o
  correio mostra, a limpeza dos "a receber" sem carta continua não
  tirando nada (a carta pode estar escondida, e tirar uma venda de verdade
  esconderia o dinheiro dela até você pegar), mas agora o chat diz quantos avisos ficaram e que é só pegar
  algumas cartas e abrir o correio de novo (`WarnHidden`, `MailLate`).
  Antes ela desistia em silêncio, e os 30 avisos falsos de Greater Mystic
  Essence ficaram no extrato.
- `MailTime` publicada (hora prevista da carta de um movimento; sem ela,
  1 h depois da venda); `NS.MAIL_DELAY` saiu (`UI/LedgerWindow.lua` usa
  `MailTime`).
- **Aviso de pico nas ESSÊNCIAS**: quando o preço do que você vende está
  20% ou mais acima da média de 7 dias (com 2 dias ou mais de média e
  preço de menos de 1 hora), a linha mostra `pico +X%` em âmbar e o tooltip
  mostra o resultado se o preço voltar pra média (com `PREJUIZO` quando
  perde). Ex.: Greater Mystic Essence a 37s logo depois de alguém comprar
  todo o barato, com média de 25s 33c — a conversão dava lucro pelo preço
  do momento e prejuízo pela média. Aparece também no cartão da melhor
  oportunidade, no `/ff chat`, na dica do gráfico lucro × giro e na ajuda
  da coluna Item (`spike` em `Market`, `Prices/Prices.lua`; `SpikeOf`,
  `SpikeTip` e `ResultText` em `Report/Report.lua`; `NameWithWarn` em
  `UI/MainWindow.lua`; campo `warn` nas linhas e em `Opportunities`,
  `Report/ChartData.lua`).
- **Gráficos — busca de item com lista de sugestões** (`UI/ChartsWindow.lua`):
  - Antes, digitar mostrava só o primeiro item que batia, sem lista e sem
    aviso quando nada batia. Agora aparece embaixo da busca a lista dos
    itens com o texto no nome (os que começam com ele primeiro, até 8), com
    ícone e preço de agora; clique num deles ou Enter no primeiro. O item
    da tela só muda ao escolher (`CreateSuggest`, `FillSuggest`, `PickFirst`).
  - Com o leilão aberto, a última linha pesquisa o texto no leilão, como a
    busca do próprio leilão; no fim, a lista volta com os itens achados
    (`ScanText`). É o jeito de achar item que o addon ainda não viu. Sem
    nenhum item, a lista diz por quê (nenhum item com preço guardado, abra
    o leilão ou espere a pesquisa atual).
  - A busca acha todo item com preço guardado (`DB.prices`: 4,5 mil itens
    no seu arquivo), e não só os com preço nos últimos 7 dias (1,5 mil).
    Nome que o jogo ainda não carregou vem do histórico de preço ou do
    Extrato; quando o jogo manda o nome, a lista aberta se atualiza
    (`GET_ITEM_INFO_RECEIVED` → `RefreshChartSearch`, em `Core/Events.lua`).
    O nome no alto da aba e o botão **Pesquisar** também usam esse nome
    (antes, sem o nome no jogo, apareciam "item 12345" e a pesquisa ia com
    esse texto). `ChartItems`, `ChartItemName` e `ChartSearch` em
    `Report/ChartData.lua`.
  - < e >: com texto na busca, passam pelos itens na ordem da lista de
    sugestões.
  - `StartScanList` (`Scan/Scan.lua`): `section.done` vale em qualquer tipo
    de pesquisa (o comentário só falava da seção).
  - **Correção: a janela Gráficos não abria** depois desta mudança. O
    `UI/ChartsWindow.lua` passou de 200 variáveis `local` ativas no nível de
    cima (chegou a 209; o Lua do jogo não aceita mais que 200 numa função, e
    o arquivo inteiro conta como uma). Com isso o arquivo inteiro não
    carregava, e a aba Gráficos ficava sem ação. Agora a aba Item fica num
    bloco `do ... end` (as constantes, o estado e as funções só dela foram
    pra dentro; ficam no topo só `RenderItem`, `CreateItemPage`,
    `RefreshSuggest`, `searchBox`, `suggest` e `searchDirty`, que outras
    partes usam). O pico caiu pra 182, sem mudar o que a janela faz.

## 1.1

- Versão inicial publicada: tooltip de valor de desencanto, comparação
  Lesser/Greater de essências, conversão tecido → Bolt, janela de
  relatório, pesquisa automática no leilão, comandos `/ff`.
