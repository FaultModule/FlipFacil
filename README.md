# FlipFacil

Addon para o servidor privado **WoW Forever** (conteúdo Classic, nível 1-60).
Ajuda a lucrar no Auction House. Vem com cálculos prontos para as duas
profissões do autor — **Enchanting** (desencanto, essências) e
**Tailoring** (tecido → bolt) — e deixa você escolher receitas
**favoritas de qualquer profissão** (ex.: minério → barra na Mining, poção
na Alchemy) pra ver se compensa fazer e revender. Já vem com o catálogo de
todas as receitas do Classic (e ervas, minérios, couros e peixes), mesmo
das profissões que você não tem.

O addon não tem acesso a nenhuma API de mercado externa: ele **aprende os
preços sozinho**, observando o que você já vê no leilão (buscas manuais ou a
pesquisa automática do próprio addon), e guarda isso entre sessões.

## Funcionalidades

1. **Tooltip de desencanto** — ao passar o mouse num item verde/azul de
   armadura ou arma (menos varinha: neste servidor ela não desencanta), mostra (num bloco com o título "FlipFacil"):
   - preço mínimo visto no leilão para aquele item, com a idade do preço
     (`20s (ha 5 min)`);
   - valor médio estimado de desencanto (baseado no ilvl do item);
   - até quanto vale comprar o item só para desencantar, dada uma margem
     mínima configurável;
   - aviso de "OPORTUNIDADE" quando o preço do leilão está abaixo desse
     limite.
   - comparação Lesser ↔ Greater quando o item é uma essência;
   - para itens ligados aos seus favoritos: o lucro de transformar aquele
     item (ex.: passar o mouse no `Copper Ore` mostra
     `-> Copper Bar: 10s (50%)`, por craft) e o custo pra fazer o item;
   - a média de 7 dias e o aviso **ABAIXO DA MEDIA!** (ver item 11).

2. **Janela principal** (`/ff` ou botão no minimapa) — fica em
   `FrameStrata` `HIGH` (acima da maioria dos componentes do jogo, como
   barras de ação), com rolagem quando o conteúdo passa de 80% da altura da
   tela. É uma lista interativa, uma linha por item (ícone, nome, lucro em
   ouro e %, na cor do lucro), em seções sempre do mais lucrativo pro
   menos lucrativo:
   - **FAVORITOS** (no topo): as receitas que você escolheu, de qualquer
     profissão (ver item 3);
   - **ABAIXO DA MÉDIA**: itens acompanhados que estão baratos agora,
     comparando com a média de 7 dias (ver item 11);
   - **ESSÊNCIAS**: arbitragem entre Lesser e Greater (comprar uma forma e
     vender na outra);
   - **TECIDOS -> BOLT**: tecido cru em Bolt (Tailoring);
   - **COMPRAR PRA DESENCANTAR**: equipamento verde ou azul visto no
     leilão nas últimas 24 h cujo preço está abaixo do valor do desencanto
     com a sua margem (até 15 itens, maior % primeiro). A coluna da direita
     mostra o **"compre até"** (o número que serve na hora de comprar) com o
     % na cor do lucro; o preço de agora fica ao lado do nome. O lucro em
     ouro fica só no tooltip, marcado como estimativa: o desencanto é uma
     média e só vale em quantidade. O addon
     só conhece o preço do que você já viu: navegue pelas categorias de
     armadura e arma no leilão;
   - **MINHAS COMPRAS**: o que você pagou e a venda mínima;
   - **PÓS**: preço atual dos 5 pós de encantamento;
   - **OUTROS**: itens favoritados que não têm receita conhecida (só o
     preço).

   Como usar a lista:
   - **passar o mouse** numa linha mostra a conta inteira (cada material,
     preço de venda, lucro, "compre até", idade de cada preço);
   - **clicar** numa linha (com o leilão aberto) atualiza o preço só
     daquela linha e já deixa na tela do leilão o item pra comprar (ex.:
     clicar em `Copper Bar` mostra os `Copper Ore` à venda). Funciona até
     se o leilão estiver na aba Vender ou na tela de um item;
   - **Shift+clique** põe o link do item no chat;
   - **botão direito** tira a receita dos favoritos (ou o item de OUTROS);
   - **clicar no título** de uma seção esconde/mostra ela (fica salvo). Seção
     escondida continua mostrando o melhor % dela, pra não perder
     oportunidade;
   - **setinhas ao lado do título** de cada seção: atualizam só os preços
     daquela seção (ex.: só as ESSENCIAS). Ficam apagadas com o leilão
     fechado ou com outra pesquisa rodando;
   - preço com mais de 1 hora ganha um **ícone de relógio**.

   No topo: **Pesquisar tudo** (vira **Parar** durante a pesquisa),
   **Pesquisar favoritos**, **Receitas** e **?** (ajuda rápida). Embaixo
   deles, a barra de status mostra o progresso da pesquisa e, parada,
   "Última pesquisa: há X min". No rodapé dá pra **editar a taxa do leilão
   e a margem** direto (digita e Enter), sem comando. Com a taxa em 0, o
   rótulo fica vermelho ("zerada!"): todo lucro apareceria maior do que é.
   Banco novo começa com taxa de 5% (leilão da facção).

3. **Receitas favoritas de todas as profissões** (`/ff receitas` ou botão
   **Receitas**):
   - **Catálogo** (arquivo `Catalogo.lua`): as **1099 receitas do Classic**
     que fazem item, de todas as profissões — Alchemy 112, Blacksmithing
     240, Cooking 81, Enchanting 19 (varinhas, bastões e óleos; encantamento
     não vira item), Engineering 163, First Aid 13, Leatherworking 233,
     Mining 12 e Tailoring 226 —, com produto, quantos faz, nível e
     materiais. Aparecem na janela Receitas mesmo sem você ter a profissão
     (ou sem ter aberto ela), e dá pra favoritar qualquer uma. A base vem do
     [wow-classic-items](https://github.com/nexus-devs/wow-classic-items)
     (MIT, dados do Classic), conferida com os dados de receitas do Zygor do
     Forever (os materiais batem em 1099 de 1100; a que faltava, `Alchemist's
Stone`, veio de lá) e com as receitas que o jogo devolveu nas suas
     profissões (o número do feitiço bateu em 256 de 256).
     - **O Forever mudou algumas receitas** do Classic (ex.: os foguetes
       pequenos fazem 5 em vez de 3, a Rough Dynamite usa 1 pó em vez de 2) e
       tem receitas novas. Por isso, a receita lida do jogo sempre vale mais
       que a do catálogo; e ao entrar no jogo o addon pergunta à API
       (`GetRecipeSchematic`) cada receita do catálogo — se o jogo devolver,
       fica a versão do jogo (tooltip: "conferida com o jogo"). Receita nova
       do Forever de profissão que você não tem só aparece lendo a
       profissão (link no chat de outro jogador).
     - Item feito por **duas receitas** aparece duas vezes: `Gold Bar` e
       `Truesilver Bar` (fundir na Mining ou transmutar na Alchemy),
       `Essence of Water`/`Essence of Earth` (duas transmutações cada) e
       `Gordok Ogre Suit` (Tailoring e Leatherworking). Cada uma é um
       favorito separado.
     - **Itens de coleta** (sem receita): Herbalism (31 ervas), Mining (32
       minérios, pedras e gemas), Skinning (28 couros e escamas) e Fishing
       (25 peixes) aparecem na lista com o preço e o giro. Clicar acompanha
       o preço (seção OUTROS da janela); o tooltip mostra em quais receitas o
       item entra e o lucro de cada uma.
     - **Preço de NPC aproximado**: 46 materiais de vendedor (frascos,
       linhas, tintas, temperos, fluxos...) já vêm com o preço do catálogo,
       marcado `NPC ~`, pra receita não ficar "sem preço" (quase toda poção
       usa frasco). Ao abrir um vendedor que venda o item, fica o preço de
       verdade.
     - O `Catalogo.lua` é um arquivo novo: depois de atualizar o addon,
       **feche e abra o jogo** (o `/reload` não carrega arquivo novo). Se
       ele não carregar, o chat avisa e ficam só as receitas básicas de
       antes (`PRESETS`: fundição da Mining e `Red Mageweave Bag`).
   - **Importação automática**: ao abrir a janela de qualquer profissão no
     jogo (Mining/Smelting, Alchemy, Blacksmithing, Leatherworking,
     Engineering, Cooking, Tailoring...), o addon lê todas as receitas de lá
     pela API do jogo (`C_TradeSkillUI`) — produto, quantidade feita e
     materiais com quantidade — e avisa no chat quantas leu. Funciona também
     com o link de profissão de outro jogador no chat (aí a receita entra
     sem a marca de "aprendida"). Encantamentos que não geram item são
     ignorados (não dá pra vender no leilão). Entram **todas** as receitas
     que a janela da profissão lista, inclusive as que você ainda não
     aprendeu — dá pra ver se vale a pena aprender/upar antes. A receita
     lida substitui a mesma receita do catálogo. Se duas receitas lidas
     fazem o mesmo item (ex.: `Gold Bar` na Mining e na Alchemy), as duas
     ficam (a segunda com a chave `-feitiço`). Receita que usa o próprio
     produto (ex.: `The Mortar: Reloaded`, que recarrega o `Goblin
Mortar`) não entra, porque não faz item novo pra vender.
   - **Suas profissões** (faixa embaixo da janela Receitas): um botão pra
     cada profissão do personagem que faz item (coleta, pesca e arqueologia
     ficam de fora). Profissão já lida mostra a contagem (`Mining: 18`; clique
     filtra a lista nela, botão direito abre de novo pra ler receitas novas).
     Profissão que falta aparece como **`Ler Cooking`**: o clique abre a
     janela da profissão, o addon lê as receitas e já mostra a lista
     filtrada nela. Ao entrar no jogo, o chat avisa (uma vez) se alguma
     profissão sua ainda não foi lida.
   - A `Red Mageweave Bag` já vem favoritada na primeira vez que o addon
     carrega.
   - **Janela Receitas** (`/ff receitas`, botão **Receitas** ou botão
     direito no minimapa): lista todas as receitas (catálogo + lidas do
     jogo) e os itens de coleta, com o lucro de cada receita (ou o preço do
     item de coleta), busca por nome de produto ou material, filtro por
     profissão (`Prof:`, com as 12 profissões), por todas/favoritas/
     aprendidas (`Mostrar:`) e ordem por lucro em %, lucro em ouro, giro ou
     nome (`Ordem:`; item de coleta vem depois das receitas, pelo preço) —
     clique esquerdo avança, direito volta, e os filtros ficam salvos.
     Clicar numa linha liga ou desliga a estrela (favorito, ou acompanhar o
     preço no item de coleta); Shift+clique põe o link no chat; passar o
     mouse mostra o detalhe do custo. A lista só cria as linhas que cabem na
     tela e troca o conteúdo ao rolar, então mais de mil linhas não pesam.
   - **Marcar todas (N)** (botão embaixo, à esquerda): favorita de uma vez
     todas as receitas que estão na lista (respeita a busca e os filtros) e
     acompanha o preço dos itens de coleta dela. Vai até **300 de uma vez**
     (uma profissão inteira cabe): com tudo marcado, a janela principal e o
     **Pesquisar favoritos** ficariam pesados — filtre por profissão antes.
     Quando todas já são favoritas, vira **Desmarcar todas (N)** e tira
     essas da lista dos favoritos. Pra limpar todos os favoritos:
     `Mostrar: favoritas` + **Desmarcar todas**.
   - **Pesquisar lista** (botão embaixo, com o leilão aberto): pesquisa o
     preço de tudo que está na lista naquele momento — produtos e materiais
     de todas as receitas visíveis, sem favoritar nada. É o jeito de
     responder "vale a pena fazer a comida X?": filtre `Prof: Cooking`,
     clique em **Pesquisar lista** e a lista fica com o lucro de cada
     receita, ordenada; o chat mostra as 3 melhores. Material de NPC
     (tempero, linha, frasco...) não é pesquisado: entra pelo preço do
     vendedor (o aproximado do catálogo até você abrir o vendedor). Limite
     de 200 buscas por vez (filtre ou use a busca se passar).
   - **Pelo chat**: `/ff fav [item]` (shift-clique o item). Se o item é
     produto de uma receita, favorita ela; se é material de uma receita só
     (ex.: `Copper Ore`), favorita essa receita (`Copper Bar`); se é item de
     coleta usado em várias receitas (ex.: uma erva), ou se nenhuma receita
     conhecida usa o item, passa a acompanhar só o preço dele (seção OUTROS
     — se depois a receita for importada, ele vira favorito sozinho, menos o
     item de coleta).
   - **Receita na mão** (pra receita que não está no catálogo nem no jogo):
     `/ff receita [Produto] = 2 [Material] 1 [Outro]`, com shift-clique nos
     itens e o número antes de cada um. Um número antes do produto diz
     quantos a receita faz (ex.: `/ff receita 2 [Bronze Bar] = 1 [Copper Bar]
1 [Tin Bar]`).

4. **Pesquisa automática no leilão** — com o Auction House aberto:
   - **Pesquisar tudo** (`/ff pesquisar`): as buscas fixas (`Essence`,
     `Dust`, `Shard`, tecidos) + os itens dos favoritos;
   - **Pesquisar favoritos** (`/ff pesquisar fav`): só os itens dos
     favoritos (produto e materiais), bem mais rápido. Material que já tem
     preço de vendedor (NPC) não é pesquisado, e uma busca que já cobre outra
     não se repete (`Iron Ore` já traz `Dark Iron Ore`).
   - **Uma seção só** (setinhas ao lado do título, ou
     `/ff pesquisar essencias|tecidos|pos|compras|outros`): só as buscas
     daquela seção — ESSENCIAS = `Essence`; TECIDOS -> BOLT = os 5 tecidos;
     POS = `Dust`; FAVORITOS = produtos e materiais das receitas; MINHAS
     COMPRAS e OUTROS = os itens delas — mais a busca por item (giro) dos
     itens da seção. O que cada seção pesquisa fica em `SECTION_SCAN`.
   - Depois das buscas de preço, as duas pesquisas fazem uma busca **por
     item** (a mesma que a tela do leilão faz quando você clica num item)
     pra cada produto favorito, item de OUTROS e de MINHAS COMPRAS; o
     **Pesquisar tudo** faz também pras essências (Lesser e Greater), Bolts
     e pós. É ela que mede o giro (item 5).
   - No fim, o chat mostra os 3 favoritos que mais dão lucro naquele
     momento (com o giro, quando já tem). A pesquisa pode ser interrompida
     pelo botão **Parar**.

5. **Giro — quanto vende por hora** (coluna `vende/h`) — o leilão não
   informa o que foi vendido, então o addon **estima**:
   - a cada pesquisa ele guarda uma "foto" das listagens mais baratas de
     cada item que você acompanha (preço e quantidade, até 40 níveis de
     preço);
   - na pesquisa seguinte, o que **sumiu de baixo pra cima** (dos mais
     baratos, que é por onde quem compra começa) conta como vendido. Ex.:
     tinha 20 a 30s e 200 a 30s 5c; duas horas depois os de 30s sumiram e
     sobraram 150 a 30s 5c → 70 vendidos em 2 h = **35/h**. Listagem nova
     (mesmo mais barata) não entra, e leilão caro que expirou ou foi
     cancelado também não;
   - as medições se acumulam, com as recentes pesando mais (uma medição
     de 2 dias atrás vale metade);
   - mostra `35/h` ou, pra item lento, `12/dia`. Em cinza com `~` enquanto
     tem menos de 1 hora observada.

   Onde aparece: coluna `vende/h` na janela principal e na janela
   Receitas, tooltip das linhas e do item (`Vende no leilão (estimativa)`,
   com quantas horas e medições), `/ff chat`, e o **lucro por hora
   possível** (lucro por craft × quanto o mercado compra por hora — um teto,
   se você vendesse tudo). Pra ordenar: **botão direito no título
   FAVORITOS** troca entre lucro %, giro e lucro/h; na janela Receitas,
   `Ordem: giro`.

   Pra medir, é preciso pesquisar o mesmo item **pelo menos duas vezes**,
   com mais de 2 minutos e menos de 12 horas entre uma e outra (ex.:
   **Pesquisar favoritos** quando chega no leilão e de novo antes de sair,
   ou a cada visita). Clicar numa linha, ou num item na própria tela do
   leilão, também conta como medição.

   As colunas têm um **cabeçalho único** em cima da lista
   (`Item | % Compra | Venda/h | Lucro`), que não rola; passar o mouse em
   cada uma explica o que ela mostra.

   **Coluna `% Compra`** (à esquerda do `Venda/h`): pra item que você
   comprou, quanto lucraria em % vendendo agora pelo menor anúncio (já sem
   a taxa) sobre o preço por unidade da **última compra** — a compra mais
   nova do Extrato ou, sem ela, o custo médio de Minhas compras. Mesmas
   cores do lucro (verde 10%+, amarelo 3%+, vermelho abaixo); o tooltip da
   linha mostra o preço pago e a conta. Fica vazia em item que você não
   comprou ou sem preço do leilão.

6. **Preço de vendedor (NPC)** — ao abrir qualquer vendedor, o addon guarda o
   preço de tudo que ele vende. Material de NPC (linha, tinta, frasco,
   fluxo, carvão...) entra no custo das receitas pelo mais barato entre NPC e
   leilão, marcado como `(NPC)` no relatório. Antes de você abrir um
   vendedor que venda o item, vale o preço aproximado do catálogo, marcado
   `NPC ~` (no tooltip das receitas e na lista de compras da janela Upar).

7. **Histórico / log de pesquisas** (`/ff log`) — abre uma janela com o
   histórico de preços observados, em formato CSV, pronto para copiar
   (Ctrl+A, Ctrl+C) e colar num `.csv`/`.txt` fora do jogo. Ver
   [Limitações](#limitações-conhecidas) sobre por que isso não é um export
   automático de arquivo.

8. **Minhas compras** — registra o preço que você realmente pagou por um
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

9. **Upar profissão** (`/ff upar` ou botão **Upar**) — escolha a profissão
   (as suas aparecem primeiro) e o nível atual (vem preenchido com o seu;
   **Meu nível** volta pra ele). O addon mostra quanto custa ir até 300
   (ou até o nível que você digitar). Funciona **mesmo sem ter a
   profissão** (o addon já traz os materiais de cada receita da rota):
   - **MATERIAIS (quantidade média)**: tudo que você vai precisar comprar,
     no formato `Copper Bar - 50 un - custo das 50`, do mais caro pro mais
     barato (clique: ver no leilão). Material vendido por NPC (linha,
     frasco, tinta, tempero, sal, fluxo) aparece como `vendedor` até você
     abrir um vendedor que venda — aí o preço entra sozinho;
   - **ROTA**: cada passo com a faixa de nível, a receita, quantas vezes
     fazer e o custo. Passe o mouse pra ver os materiais; clique pra
     pesquisar os materiais daquele passo no leilão. Se o jogo mostrou a
     receita cinza no seu nível, o passo avisa. Receita que nenhum
     personagem seu aprendeu ganha `(aprender)`.
   - **SOBRAS**: o que você fabrica pra subir de nível e nenhum passo
     seguinte usa (ex.: as 30 Thorium Widget de 260-285), com quanto vale
     no leilão hoje, já sem a taxa. É o que dá pra recuperar vendendo:
     custo real ≈ custo − sobras.
   - **Pesquisar materiais** (com o leilão aberto): atualiza o preço de
     tudo que a rota usa; o custo se recalcula sozinho no fim e sai um
     resumo no chat.

   Como a conta é feita:
   - as rotas (`LEVEL_ROUTES` no código) seguem os guias de Classic mais
     usados, pra Alchemy, Blacksmithing, Cooking, Enchanting, Engineering,
     First Aid, Leatherworking e Tailoring. "Vezes" é uma estimativa (já
     conta que receita amarela/verde nem sempre dá ponto); nível no meio de
     um passo conta só a parte que falta;
   - os materiais saem das receitas que o addon **leu da janela da
     profissão** (inclusive encantamentos, que não fazem item); se a
     profissão não foi lida, da tabela `LEVEL_RECIPES` que vem no addon
     (materiais do Forever; o tooltip do passo avisa quando usa ela);
   - material feito num passo anterior é usado antes de comprar (ex.: o
     Bolt of Linen Cloth de 1-50 vira material da Linen Bag);
   - material que a própria profissão faz (ex.: Copper Tube, Bolt of Silk
     Cloth) é feito em vez de comprado quando sai mais barato que o leilão;
   - o custo de aprender as receitas no treinador não entra.

10. **Extrato** (`/ff extrato` ou botão **Extrato** no topo da janela) —
    quanto você gastou no leilão, quanto voltou das vendas e se está **no
    verde ou no vermelho**. Tudo entra sozinho:
    - **comprou** — na hora da compra, com o valor pago (commodity: o preço
      final somando todos os lotes; item: só compra direta, lance não conta);
    - **a receber** — assim que o jogo avisa que achou comprador. O
      dinheiro chega pelo correio **1h depois**, mas a venda **já conta no
      saldo** pela estimativa (preço menos a taxa, com `~`) e mostra em
      quantos minutos chega. Com o leilão aberto, o addon lê a aba
      **Leilões** (as linhas "Sold") e pega a quantidade e o valor exatos —
      inclusive de venda que aconteceu com você offline. Sem isso, commodity
      conta como se o lote todo tivesse vendido (`vendeu ~N`), mas os avisos
      do mesmo anúncio, somados com as vendas exatas dele, nunca passam do
      tamanho do lote;
    - **vendeu** — quando você pega o dinheiro no correio: valor exato da
      nota do leilão (preço de venda menos a taxa, com o comprador). Fica no
      lugar do "a receber", na hora em que achou comprador. Cada comprador de
      um commodity gera um aviso de venda, mas o jogo junta as vendas numa
      carta só: a carta fecha **todos** os "a receber" que ela paga (do mesmo
      item e preço, que já podiam ter chegado — venda de 1h atrás ou mais —,
      do mais antigo pro mais novo, até somar a quantidade e o valor dela).
      Carta de venda que o addon não viu entra direto;
    - **depósito perdido** — anúncio que expirou ou foi cancelado. Quando o
      anúncio **vende**, o jogo também avisa que ele saiu da lista; o addon
      espera 3 segundos e, se veio o aviso de venda, não conta perda (o
      depósito volta junto com o dinheiro);
    - **fez** — você fabricou algo (o jogo avisa cada craft) ou converteu
      essência (1 Greater ↔ 3 Lesser, percebida pela mudança nas bolsas).
      Não mexe no dinheiro: o **custo dos materiais comprados passa pro
      produto**. Ex.: comprou 20 Solid Stone e fez 10 Solid Blasting Powder
      → no "por item", o Solid Blasting Powder mostra o lucro de verdade
      (venda menos o custo da pedra) e, embaixo dele, a linha "usou 20 Solid
      Stone" com quanto ela custou. Material que foi todo pra fabricação não
      aparece mais sozinho com 0c. Se você vende mais de um item do que
      comprou/fez e os materiais da receita dele foram comprados (e nenhum
      craft visto vai usá-los), o addon supõe que você fabricou (`fez ~N`,
      "estimado" no tooltip) — cobre o que foi fabricado antes desta versão;
    - **desencantou** — você desencantou um item (o addon junta o feitiço
      Disenchant com o item clicado na bolsa e com o que veio na janela de
      saque). Também não mexe no dinheiro: o **custo do item passa pro que
      saiu dele**, dividido pelo preço de cada um no leilão. Ex.: comprou
      108 luvas e desencantou → as luvas saem do estoque e o Strange Dust
      (e a essência, se veio) fica com o custo delas; no "por item" o lucro
      aparece no pó, com a linha "usou 108 Embossed Leather Gloves"
      embaixo. Desencantos do mesmo item com menos de 5 min entre um e
      outro viram uma linha só, mesmo com avisos de venda ou outros itens no
      meio. A linha só fecha se você comprar, fabricar ou vender o próprio
      item (o extrato conta em ordem de tempo).

    A quantidade vendida vem da nota do correio; em commodity ela vem 0
    neste cliente, então o addon usa a aba Leilões, o assunto da carta ou
    divide o valor da venda pelo preço unitário que você anunciou.

    **Começo do extrato.** O extrato conta do primeiro movimento (ou de
    quando você usou `/ff limparextrato`). Venda de anúncio de **antes**
    disso aparece em cinza nos movimentos ("de antes do extrato") e **não
    entra no saldo**, porque o custo dela não está no extrato. O addon sabe
    que é de antes porque o dinheiro leva 1h: carta pega menos de 1h depois
    do começo só pode ser de venda anterior.

    Embaixo: **Gasto**, **Retorno** + **no correio** e o **Saldo** grande
    (retorno + o que está no correio − gasto), em verde ou vermelho. Se
    sobrou coisa comprada ou fabricada e ainda não vendida, mostra quanto
    ela vale no leilão e como fica o saldo se vender tudo. **Período**:
    hoje, 7 dias, 30 dias ou tudo; **Ver**: cada movimento (agrupado por
    dia, com o saldo do dia) ou **por item** (gastou, voltou, saldo e quanto
    falta vender de cada um, com os materiais usados embaixo do produto).
    Ao fechar o correio, o chat resume quantas vendas entraram.

11. **Média de 7 dias e ABAIXO DA MÉDIA** — o preço de agora é só o menor
    anúncio da última busca (um anúncio barato sozinho muda tudo). Por
    isso o addon guarda também um resumo por dia de cada item que aparece
    nas buscas e calcula a **média de mercado dos últimos 7 dias**: a
    mediana das médias de cada dia, pra um dia estranho (alguém despejando
    barato) não puxar a média. Buscas do mesmo item a menos de 30 min uma
    da outra contam como uma só.
    - **Tooltip**: linha `Media 7 dias` (ex.: `agora 20% abaixo  25s (3
      dias)`) e, quando dá pra comprar agora e revender pela média com a
      sua margem (já tirando a taxa), o aviso **ABAIXO DA MEDIA!** com o
      lucro e até quanto comprar.
    - **Janela principal**: seção **ABAIXO DA MÉDIA**, logo depois dos
      FAVORITOS, com os itens acompanhados (favoritos e os materiais deles,
      pós, essências, tecidos, OUTROS, MINHAS COMPRAS) que estão baratos
      agora, o melhor primeiro. O tooltip da linha mostra o "compre até",
      quanto tem à venda até esse preço (pela última busca por item) e o
      giro. As setinhas do título (ou `/ff pesquisar media`) conferem se
      continuam baratos.
    - Só avisa com preço de **2 dias ou mais** e com o preço de agora com
      menos de 1 hora. Item que vende pouco (vende/h baixo) demora pra
      revender: olhe o giro antes de comprar.

12. **Conta em cadeia nas receitas** — o custo de um material que é
    produto de outra receita passa a ser o mais barato entre **comprar e
    fazer**: o `Bronze Tube` (Engineering) conta o `Bronze Bar` pelo preço
    de fundir `Copper Bar` + `Tin Bar`, e essas pelo preço do minério,
    quando sai mais barato (até 3 níveis). Só entra receita que você pode
    fazer: da mesma profissão, criada com `/ff receita`, ou de uma
    profissão que o addon já leu de um personagem seu ("Suas
    profissões") — a fundição só entra no `Bronze Tube` se a Mining de
    algum personagem seu foi lida.
    - No tooltip da receita, o material feito aparece com `(fazer)` e,
      embaixo, o que vai nele (`fazer: 1 Copper Bar + 1 Tin Bar (Mining)`)
      e quanto custa comprar pronto; na janela, ` (fazer)` na linha dos
      materiais.
    - Material sem preço no leilão que dá pra fazer não deixa mais a
      receita "sem preço".
    - Pesquisar favoritos e o Pesquisar lista da janela Receitas buscam
      também os materiais dos materiais (sem os de NPC).
    - A janela Upar continua com a conta própria (decide fazer x comprar
      com as quantidades da rota).

13. **Ajuda na hora de anunciar** — na aba **Vender** do leilão, com um
    item na tela de venda, aparece um painel embaixo da janela do leilão
    com:
    - o **menor anúncio de outro vendedor** (e o seu, se você já tem um), a
      média de 7 dias, o giro e **quanto o NPC paga** pelo item;
    - **quanto o item te custou** — do Extrato (o que você comprou ou
      fabricou e ainda não vendeu), de Minhas compras ou, se é produto de
      receita, o custo de fazer hoje (com a conta em cadeia) —, **a partir
      de quanto dá lucro** (custo + taxa) e o **preço da sua margem**;
    - o **resultado do preço digitado**, por unidade e no total da
      quantidade: quanto você recebe já sem a taxa do leilão e o lucro —
      verde com lucro na margem, amarelo com lucro abaixo da margem,
      vermelho **PREJUIZO**. O depósito não entra na conta: ele volta
      quando o item vende;
    - o mesmo preço comparado com a **última compra** do item (a compra
      mais nova do Extrato ou, sem ela, o custo médio de Minhas compras),
      com o preço pago e há quanto tempo, nas mesmas cores. A linha de
      cima usa o custo médio do que sobrou; esta mostra se você ganha ou
      perde em relação ao que pagou da última vez;
    - o **depósito** do anúncio na duração escolhida (12h, 24h ou 48h), no
      fim da linha do custo — ele volta se vender e só se perde se
      expirar ou você cancelar;
    - avisos: o NPC paga mais que o leilão (venda pro vendedor), tem
      anúncio abaixo do que o NPC paga (comprar e vender pro vendedor dá
      lucro), menor anúncio abaixo do seu custo (vender agora dá prejuízo:
      talvez valha esperar), preço acima do menor anúncio (só vende depois
      dos mais baratos), preço bem abaixo da média, equipamento que rende
      mais desencantado, **essência que rende mais na outra forma** (3
      Lesser valem mais que 1 Greater, ou o contrário: junte ou quebre
      antes) e **lote grande demais pro giro** (anunciar de uma vez mais do
      que o leilão compra em 12 h só derruba o preço: o aviso diz quantas
      vendem por dia e até quantas anunciar por vez);
    - botão **Usar X**: põe o preço sugerido na tela de venda — logo abaixo
      do menor anúncio de outro vendedor (1c abaixo, ou 1s quando o leilão
      não mostra o cobre), igual ao seu anúncio se ele já é o mais barato,
      ou a média de 7 dias se ninguém está vendendo. Se esse preço ainda dá
      lucro, mesmo abaixo da sua margem, ele fica (a dica do botão mostra o
      lucro e a margem): a margem é meta, não trava, porque anunciar acima
      do menor anúncio só faz o item ficar parado. Se dá prejuízo, sobe pro
      preço da sua margem (aí é esperar o mercado subir). E **nunca abaixo
      do que o NPC paga**. O anúncio você ainda confirma no botão do leilão.

    O X do painel desliga a ajuda; `/ff venda` liga e desliga.

14. **Ajuda na hora de comprar** — na aba **Comprar** do leilão, com um
    item aberto (a tela de compra de um commodity ou a lista de anúncios
    de um item), aparece um painel embaixo da janela do leilão com:
    - **até quanto pagar** por unidade, pelo que você vai fazer com o item
      — revender pela média de 7 dias, virar Bolt (tecido), desencantar,
      juntar/quebrar essência —, o melhor uso primeiro (em verde) e os
      outros depois. O máximo é o que volta por unidade, já sem a taxa,
      dividido por 1 + margem: comprando até ele, o lucro bate a margem;
    - **commodity**: quanto custa a quantidade escolhida — média por
      unidade e o anúncio mais caro que ela pega — em **vermelho
      ("PASSOU do máximo")** quando a compra chega em anúncio acima do
      máximo, e quantas unidades estão à venda até o máximo ("N+" enquanto
      o leilão ainda não mandou a lista inteira). O botão
      **Qtd até o máximo: N** põe essa quantidade na tela de compra (você
      ainda confirma no botão do leilão). É o que evita ir subindo o preço
      enquanto compra lote atrás de lote;
    - **item**: o anúncio mais barato (vermelho acima do máximo) e quantos
      anúncios estão até o máximo;
    - **quantos dias pra vender** o que você já tem (bolsas e banco) mais
      o que vai comprar, pelo giro medido — em laranja acima de 3 dias
      ("muito pra esse mercado");
    - **sua última compra e venda** do item, e um aviso laranja quando você
      vendeu o item nas últimas 24 h por menos do que vai pagar agora
      (recomprando mais caro do que vendeu).

    Seus próprios anúncios não entram nas contas. O X do painel desliga a
    ajuda; `/ff compra` liga e desliga. O tooltip de qualquer item também
    mostra "Você vendeu há X por Y" quando você vendeu o item nas últimas
    24 h.

## Comandos

| Comando                                   | Efeito                                                                                                                                                     |
| ----------------------------------------- | ---------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `/ff`                                     | abre/fecha a janela                                                                                                                                        |
| `/ff pesquisar`                           | pesquisa todos os itens rastreados (precisa do leilão aberto)                                                                                              |
| `/ff pesquisar fav`                       | pesquisa só os itens dos favoritos (mais rápido)                                                                                                           |
| `/ff pesquisar essencias`                 | atualiza só uma seção da janela (também `tecidos`, `pos`, `compras`, `outros`, `media` = ABAIXO DA MÉDIA) — igual às setinhas ao lado do título            |
| `/ff receitas`                            | abre/fecha a janela de receitas pra escolher os favoritos (todas as profissões, mais ervas, minérios, couros e peixes)                                     |
| `/ff upar`                                | abre/fecha a janela Upar: custo de upar uma profissão até 300, com rota, lista de compras e sobras                                                         |
| `/ff extrato`                             | abre/fecha o Extrato: gasto, retorno e saldo (verde/vermelho) das compras e vendas no leilão                                                               |
| `/ff limparextrato`                       | apaga o extrato e conta do zero a partir de agora (venda que já tinha comprador fica fora do saldo quando o dinheiro chegar)                               |
| `/ff fav [item]`                          | (des)favorita a receita que faz o item, ou a receita do material (ex.: minério); item de coleta (ex.: erva) ou sem receita conhecida: acompanha só o preço |
| `/ff receita [Produto] = 2 [Mat] 1 [Mat]` | cria uma receita na mão e já favorita (número antes de cada item = quantidade)                                                                             |
| `/ff limparreceitas`                      | apaga as receitas importadas/manuais (os favoritos ficam; reabra a profissão pra reimportar)                                                               |
| `/ff chat`                                | manda o relatório no chat                                                                                                                                  |
| `/ff log`                                 | abre o histórico de preços em CSV, pronto para copiar                                                                                                      |
| `/ff taxa N`                              | define a taxa do leilão (%) usada nos cálculos (0 a 99)                                                                                                    |
| `/ff margem N`                            | define o lucro mínimo (%) usado em todo "compre até" (0 a 99)                                                                                              |
| `/ff reset`                               | volta a janela para a posição padrão (canto direito)                                                                                                       |
| `/ff minimapa`                            | mostra/esconde o botão no minimapa (clique: janela; direito: receitas; arraste pra mover)                                                                  |
| `/ff venda`                               | liga/desliga a ajuda na hora de anunciar (painel embaixo do leilão, na aba Vender)                                                                         |
| `/ff compra`                              | liga/desliga a ajuda na hora de comprar (painel embaixo do leilão, na aba Comprar: preço máximo, dias pra vender)                                          |
| `/ff limpar`                              | apaga os preços atuais guardados, as médias de 7 dias e as medições de giro (vendas/h)                                                                     |
| `/ff limparlog`                           | apaga o histórico de pesquisas (`/ff log`), sem mexer nos preços atuais                                                                                    |
| `/ff comprei [item] preco [qtd]`          | registra o preço pago (shift-clique o item junto com o comando)                                                                                            |
| `/ff vendi [item]`                        | remove o registro de compra daquele item (depois de vender)                                                                                                |
| `/ff limparcompras`                       | apaga todos os registros de compra                                                                                                                         |

## Itens rastreados

Cadeia completa de matéria-prima do Classic (1-60) para as duas profissões
do autor — confirmado que não falta nenhum tier nesse escopo:

- **Enchanting**: Strange/Soul/Vision/Dream/Illusion Dust; os 5 pares
  Lesser/Greater de essência (Magic, Astral, Mystic, Nether, Eternal); os 4
  pares Small/Large de farpa (Glimmering, Glowing, Radiant, Brilliant).
- **Tailoring**: Linen, Wool, Silk, Mageweave, Runecloth e seus respectivos
  Bolts.

Todos os IDs estão na tabela `ID` em `Data/Items.lua`.

Além disso, qualquer receita favoritada (importada do jogo, criada na mão ou
do catálogo) tem o produto e os materiais rastreados pelo itemID, e os
itens de coleta marcados na janela Receitas (seção OUTROS) também — ver
item 3 das funcionalidades.

## Como os preços são aprendidos

- Eventos de busca do Auction House (`AUCTION_HOUSE_BROWSE_RESULTS_*`,
  `COMMODITY_SEARCH_RESULTS_UPDATED`, `ITEM_SEARCH_RESULTS_UPDATED`)
  alimentam `SavePrice(id, price)`.
- `SavePrice` guarda sempre o **menor preço visto**, com timestamp; se dois
  preços chegam a menos de 5 segundos de diferença (resultado da mesma
  busca), mantém o menor.
- Um preço com mais de 1 hora (`STALE`) é marcado como "(antigo)" na
  interface, mas ainda é usado.
- Cada preço salvo também entra na **média de 7 dias** (`DB.market`): um
  resumo por dia (soma e número de observações) de cada item. Uma
  observação é o menor preço de uma busca; buscas do mesmo item a menos de
  30 min uma da outra contam como uma só (vale a mais recente). Dia com 7
  dias ou mais sai da conta (e do arquivo: ao observar o item de novo e,
  uma vez por sessão, em todos os itens).
- Se o Auctionator estiver instalado, é usado como reserva quando o
  FlipFacil não tem preço próprio para um item.
- Preço de vendedor (NPC): `MERCHANT_SHOW`/`MERCHANT_UPDATE` guardam o preço
  unitário de cada item à venda (ignora item pago com token/moeda
  especial). Só é usado como custo de material.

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
- **Receitas favoritas** (`RecipeProfit`): custo = soma de cada material
  vezes a quantidade, usando o mais barato entre leilão, NPC e fazer
  (`MatCost(m, receita)`, conta em cadeia, abaixo; NPC = preço visto num
  vendedor ou, se não viu, o aproximado do catálogo, `NpcPrice`);
  receita = preço do produto no leilão × quantos a receita faz × (1 − taxa);
  lucro = receita − custo, e o % é sobre o custo. Se faltar preço de algum
  material ou do produto, a linha mostra "pesquise: ..." em vez do lucro.
  Em receita de um material só (minério → barra) o relatório mostra também
  "minério até X": o máximo que dá pra pagar no material sem prejuízo.
  Lucro positivo numa receita de minério → barra = vale mais vender a barra
  do que o minério (com taxa 0 a conta é exata; com taxa, o custo do
  minério é o preço de compra, sem descontar a taxa que você pagaria
  vendendo ele).
- **Giro** (`RecordDepth`, `EatenFromBottom`, `SalesRate`): compara a foto
  nova com a anterior, nível de preço por nível, do mais barato pro mais
  caro; soma o que sumiu de cada nível enquanto os níveis de baixo foram
  totalmente comprados, e para no primeiro nível que sobrou algo. Só mede
  se as fotos estão entre 2 min e 12 h de distância; antes de somar, o
  acumulado é multiplicado por `0.5 ^ (tempo desde a última medição / 2
dias)`. Taxa = vendidos / horas observadas.
- **Lucro/h possível**: lucro por craft × (vendas/h do produto ÷ quantos a
  receita faz).
- **Cores**: verde ≥ 10% de lucro, amarelo ≥ 3%, vermelho abaixo disso.
- **Venda mínima (`TargetSell`)**: dado o custo médio pago por um item,
  `custo * (1 + margem/100) / (1 - taxa)` — o preço de venda necessário pra
  o lucro líquido (depois da taxa do leilão) bater a margem configurada.
- **Conta em cadeia** (`MatCost(m, top)` → `ChainCost`): pra cada material,
  o custo de comprar (leilão ou NPC) é comparado com o de cada receita que
  faz o material e que quem faz a receita `top` pode fazer (`CanMake`: mesma
  profissão, `src = "manual"` ou profissão em `DB.profRead`): soma dos
  materiais dela (também em cadeia) ÷ quantos ela faz. Fica o fazer se sai
  mais barato ou se não tem preço pra comprar. Até 3 níveis; receita que
  volta pra um item que já está sendo calculado (ida e volta) fica de fora.
  O resultado fica guardado durante o frame (e é refeito quando chega preço
  novo); o índice de quem faz cada item (`Makers`) é refeito a cada 3s.
- **Média de 7 dias** (`Market`): média de cada dia = soma ÷ observações; a
  média de mercado é a **mediana** das médias dos dias dentro dos últimos 7
  (com 2 dias, a média dos dois).
- **Abaixo da média**: lucro = média × (1 − taxa) − preço de agora, e o % é
  sobre o preço de agora. Avisa quando o % passa da margem, com preço de 2
  dias ou mais e o preço de agora com menos de 1 hora. "Compre até" =
  média × (1 − taxa) ÷ (1 + margem/100).
- **Preço sugerido na venda**: custo = Extrato (`StockCost`: custo médio do
  que sobrou, comprado ou fabricado, depois de tirar o que já vendeu),
  senão Minhas compras, senão o custo de fazer hoje; mínimo =
  `TargetSell(custo)`; lucro a partir de `custo / (1 - taxa)`. Sugestão: o
  seu anúncio, se ele já é o mais barato; senão um passo abaixo do menor
  anúncio de outro vendedor (passo = 1c com a caixinha de cobre na tela, 1s
  sem ela); com ninguém vendendo, a média de 7 dias. Se esse preço ×
  (1 − taxa) não passa do custo (prejuízo), ou não tem preço do mercado,
  vale o mínimo da margem, arredondado pra cima no passo; com lucro abaixo
  da margem, fica o preço do mercado. Por fim, nunca abaixo de
  `NpcFloor`: o menor preço no passo em que preço × (1 − taxa) passa do
  que o NPC paga (`sellPrice` do `GetItemInfo`).

## Dados salvos (SavedVariables)

Tudo fica em `FlipFacilDB`, salvo em
`WTF\Account\<CONTA>\SavedVariables\FlipFacil.lua`, regravado pelo próprio
WoW a cada `/reload` ou logout.

| Campo        | Conteúdo                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| ------------ | ----------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `prices`     | `{ [itemID] = { p = preco, t = timestamp } }` — preço atual por item                                                                                                                                                                                                                                                                                                                                                                                                                                                                |
| `byName`     | mesmo formato, indexado pelo nome do item (reserva)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                 |
| `history`    | lista de `{ id, n, p, t }`, um registro por preço novo encontrado, limitada a 5000 entradas (corta em lotes de 500: pode chegar a 5500)                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `purchases`  | `{ [itemID] = { unit = custo medio, qty, t, n = nome } }` — o que você registrou com `/ff comprei`                                                                                                                                                                                                                                                                                                                                                                                                                                  |
| `recipes`    | `{ [itemID do produto] = { prof, out, n, made, mats = { { id, n, q } }, spell, learned, src, t } }` — receitas importadas do jogo (`src = "jogo"`) ou criadas com `/ff receita` (`src = "manual"`). A segunda receita lida que faz o mesmo item fica em `[-feitiço]`, com `key = -feitiço`                                                                                                                                                                                                                                          |
| `spells`     | `{ [recipeID] = { prof, rname, spell, mats, made, diff } }` — receitas que não fazem item (encantamentos), usadas só na janela Upar                                                                                                                                                                                                                                                                                                                                                                                                 |
| `favs`       | `{ [itemID do produto] = true }` — receitas favoritas. A segunda receita de um mesmo item, que só está no catálogo (ex.: `Transmute: Iron to Gold`, que faz `Gold Bar`), usa a chave `-feitiço` (ex.: `[-11479] = true`)                                                                                                                                                                                                                                                                                                            |
| `watch`      | `{ [itemID] = nome }` — itens só com o preço acompanhado (seção OUTROS): itens de coleta marcados na janela Receitas ou com `/ff fav`, e itens sem receita conhecida                                                                                                                                                                                                                                                                                                                                                                |
| `vendor`     | `{ [itemID] = preco unitario }` — preço visto em vendedor (NPC)                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |
| `ledger`     | extrato: lista de `{ t, k, id, n, q, v, ... }` com `k` = `compra`, `venda` (com `bid`, `cut`, `dep`, `who` da nota do leilão; `t` = hora em que achou comprador, `took` = hora em que pegou o dinheiro), `receber` (`auction`, `mailAt`; da aba Leilões: `row`, `q`, `gross`; só do aviso: `unit`, `upTo` ou `buyout`), `deposito`, `fez` (fabricou/converteu: `spell`, `made`, `crafts`, `mats = { { id, n, per } }`, sem valor) ou `desenc` (desencantou `q` unidades do item `id`: `out = { { id, n, q } }` o que saiu, `tl` = último desencanto da linha, sem valor). `pre = true` = venda de anúncio de antes do extrato começar (não conta no saldo); últimas 3000 |
| `ledgerFrom` | quando o extrato começou (primeiro movimento ou último `/ff limparextrato`)                                                                                                                                                                                                                                                                                                                                                                                                                                                         |
| `auctions`   | `{ [auctionID] = { id, n, q, unit ou buyout, dep, t } }` — seus anúncios, pra saber o que vendeu quando o jogo avisa (o aviso só traz o número do anúncio); some depois de 3 dias                                                                                                                                                                                                                                                                                                                                                   |
| `ui`         | preferências de interface: `collapsed` (seções escondidas), `picker` (filtros da janela Receitas: `prof`, `show`, `sort`), `level` (janela Upar: `prof`, `from`, `to`), `ledger` (Extrato: `period`, `view`), `minimapAngle`, `minimapHide`, `sellHelpOff` (ajuda na hora de anunciar desligada), `buyHelpOff` (ajuda na hora de comprar desligada)                                                                                                                                                                                                                                    |
| `lastScan`   | quando terminou a última pesquisa completa/de favoritos (status "Última pesquisa: há X")                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `depth`      | `{ [itemID] = { t, lv = { { preco, qtd }, ... } } }` — última "foto" das listagens mais baratas de cada item acompanhado                                                                                                                                                                                                                                                                                                                                                                                                            |
| `market`     | `{ [itemID] = { days = { [dia] = { s = soma, n = observações } }, t, v, d } }` — resumo por dia dos últimos 7 dias, pra média de mercado (dia = dias desde 1970, em UTC); `t`, `v` e `d` = começo, valor e dia da observação atual (buscas a menos de 30 min contam como uma só)                                                                                                                                                                                                                                                    |
| `sales`      | `{ [itemID] = { sold, hours, n, t } }` — giro acumulado: unidades vendidas estimadas, horas observadas (com peso no tempo), medições e a última                                                                                                                                                                                                                                                                                                                                                                                     |
| `profRead`   | `{ [profissão] = { t, n, skill } }` — profissões já lidas pelo addon (quando, quantas receitas com item e seu nível na hora), pra faixa "Suas profissões", o aviso de login e o nível da janela Upar                                                                                                                                                                                                                                                                                                                                |
| `fee`        | taxa do leilão em % (banco novo: 5)                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                              |
| `margin`     | margem mínima em % usada no "compre até"                                                                                                                                                                                                                                                                                                                                                                                                                                                                                            |
| `pos`        | posição salva da janela                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                             |
| `shown`      | se a janela deve abrir automaticamente no login                                                                                                                                                                                                                                                                                                                                                                                                                                                                                     |

## Limitações conhecidas

- **Extrato só vê o leilão.** Venda por troca (trade), compra em vendedor e
  lance que você ganhou (não compra direta) não entram. A venda só vira
  valor exato quando você pega o dinheiro no correio (antes disso é a
  estimativa, ou o valor da aba Leilões); se outro addon pegar o dinheiro
  sem passar por `TakeInboxMoney`/`AutoLootMailItem`, a venda não entra e
  o "a receber" fica até 31 dias. Anúncios feitos antes desta versão não
  têm o depósito guardado, então se expirarem o depósito perdido não
  aparece. A fabricação estimada (`fez ~N`) supõe que os materiais
  comprados no período foram usados no produto vendido — se você comprou o
  material pra outra coisa, o custo pode ir pro item errado (o saldo total
  não muda). Desencanto ainda não leva o custo do item desencantado pro
  pó/essência. O addon assume que o dinheiro da venda leva 1h pra chegar
  (como mostra a aba Leilões neste servidor).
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
- **Receitas do catálogo são do Classic.** O Forever mudou algumas e tem
  receitas novas; a versão exata só vem do jogo: abrindo a profissão (em
  qualquer personagem da conta — as receitas lidas são compartilhadas) ou
  pela conferência automática do login, se a API do jogo devolver receita
  de profissão que você não tem (não deu pra testar isso no jogo; se não
  devolver, fica a do catálogo). O botão `Ler ...` da janela Receitas abre
  a sua profissão por você (`C_TradeSkillUI.OpenTradeSkill`, fora de
  combate). A importação usa `C_TradeSkillUI`, a mesma API que outros
  addons do Forever (Zygor, TrainerSpells) usam; se ela falhar, o addon
  avisa uma vez no chat e `/ff receita` continua como alternativa.
- Profissão que **nenhum personagem seu tem** não dá pra ler pelo seu
  livro: o jogo só entrega as receitas de uma profissão aberta. Ela já
  aparece pelo catálogo; pra versão exata do Forever (e as receitas novas
  dele), clique no link de profissão de outro jogador no chat (o addon lê
  do mesmo jeito) ou use `/ff receita`.
- Favorito de "outra receita do mesmo item" que só existia como
  alternativa (chave `-feitiço`) e depois virou a única receita daquele
  item pode aparecer sem a estrela na janela Receitas (o relatório mostra
  certo). Caso raro: só com itens feitos por duas receitas.
- **Conta em cadeia**: só usa receita que você (ou outro personagem seu)
  pode fazer — da mesma profissão, criada a mão ou de profissão que o
  addon já leu. Sem a Mining lida, o `Bronze Bar` do `Bronze Tube` segue
  pelo preço do leilão. O custo de fazer é por unidade (receita que faz 2
  quando você precisa de 1 conta metade, sem a sobra) e não conta o tempo
  de fabricar. Até 3 níveis.
- **A média de 7 dias só aprende enquanto você pesquisa** no leilão (como o
  giro): item que você não busca há dias não tem média, e com preço de um
  dia só aparece a média, sem o aviso de ABAIXO DA MÉDIA. É a média dos
  menores preços vistos, não do preço em que o item de fato vendeu.
- **Ajuda na hora de anunciar**: usa a tela de venda do leilão novo
  (`AuctionHouseFrame.CommoditiesSellFrame`/`ItemSellFrame`: `PriceInput`,
  `ItemDisplay`, `UpdatePostState`), do mesmo jeito que o Zygor do
  Forever; **ainda não foi testada no jogo**. Se outro addon trocar essa
  tela, o painel não aparece (e não atrapalha). O menor anúncio vem da
  busca que a própria tela de venda faz ao receber o item. O passo do
  preço (1c ou 1s) sai da caixinha de cobre da tela: escondida, a sugestão
  anda de prata em prata, e o mínimo arredondado pra cima pode passar do
  menor anúncio (o painel avisa). Custo pelo Extrato só existe pro que foi
  comprado/fabricado depois que o extrato começou; item farmado sem
  receita fica "nao sei".
- Preço de NPC exato só existe depois que você abre um vendedor que vende o
  item; antes disso vale o aproximado do catálogo (`NPC ~`), que é uma
  média dos vendedores do Classic e pode ficar ~10% longe (ex.: Weak Flux
  `1s` no catálogo, `90c` no vendedor do Forever com desconto de
  reputação). Só 46 materiais de NPC estão no catálogo.
- **O giro é uma estimativa.** Quem cancela o próprio leilão mais barato
  (pra repostar) conta como venda; venda de listagem que foi postada e
  comprada entre duas pesquisas não aparece; e se o vendedor repõe no mesmo
  preço, parte da venda some da conta. Serve bem pra comparar quais itens
  giram mais, não como número exato. Só mede enquanto você está no leilão
  pesquisando (o addon não consegue olhar o leilão de longe).
- O clique numa linha usa a barra de busca da própria tela do leilão
  (`AuctionHouseFrame.SearchBar`, a mesma que o Zygor do Forever usa). Se
  outro addon trocar a tela do leilão e ela não existir, o preço ainda é
  atualizado, só não aparece a lista na tela.

## Estrutura do código

O código fica dividido em arquivos, cada um com uma responsabilidade, e o
`.toc` diz a ordem em que o jogo carrega cada um. **A ordem importa**: um
arquivo só pode pegar na carga o que os de cima já publicaram.

### Como os arquivos conversam

Todos dividem a tabela `NS`, que o WoW passa pra cada arquivo do addon
(`local ADDON_NAME, NS = ...`). A regra é a mesma em todos:

- **No fim do arquivo**, ele publica o que os outros usam: `NS.Money = Money`.
- **No começo**, ele pega o que vem de arquivos carregados **antes**:
  `local Money, Price = NS.Money, NS.Price`. O cabeçalho de cada arquivo
  mostra tudo de que ele depende.
- O que vem de arquivo carregado **depois** (ex.: o relatório chamando a
  janela Receitas) é chamado como `NS.TogglePicker()`, só na hora de usar.
- **Banco salvo**: `FlipFacilDB` só existe depois do `ADDON_LOADED`. Quem
  usa guarda a referência com
  `local DB` + `NS.OnDBReady(function(db) DB = db end)`.
- **Estado da sessão** que mais de um arquivo lê ou muda fica em
  `NS.State` (definido em `Core/Core.lua`): `ahOpen` (leilão aberto),
  `scan` (pesquisa em andamento) e `pendingFocus`. O resto do estado fica
  `local` no arquivo dono, e os outros mexem nele por funções (ex.:
  `NS.SetScanProgress`, `NS.ResetWindowPosition`, `NS.IsPickerShown`).

### Arquivos (na ordem do `.toc`)

| Arquivo | O que faz |
| --- | --- |
| `Core/Core.lua` | `NS`, `NS.State`, banco (`OnDBReady`/`SetDB`), cores e `Say` |
| `Data/Items.lua` | IDs e nomes (`ID`, `NAMES`, `ESSENCES`, `DUSTS`, `BOLTS`), `PRESETS` (receitas sem o catálogo), `DEFAULT_FAVS`, tabela de desencanto (`DE`, `ESS_PAIR`) |
| `Catalogo.lua` | só dado, gerado por script (não edite a mão): receitas do Classic, itens de coleta, preços aproximados de NPC e nomes, em `NS.catalog` |
| `Data/Catalog.lua` | `Catalog()` monta as tabelas do catálogo na primeira vez que alguém precisa |
| `Core/Util.lua` | `GetInfo`, `GetIcon`, `ItemName`, `Money`, `Fee`, `MaxBuy` (o único "compre até": volta por unidade / (1 + margem)), `ProfitFloor` ("lucro acima de"), `Ago`, `Pct`, `Color`, `FmtQty`, `After` (timer) |
| `Core/Database.lua` | `InitDB`: valores padrão do `FlipFacilDB` e limpeza de dados antigos |
| `Prices/Prices.lua` | `Price`, `PriceByName`, `SavePrice` (com histórico) e `Market` (média de 7 dias, `Observe`, `PruneMarket`) |
| `Recipes/Recipes.lua` | `GetRecipe`, `FavKey`, `AltView`, `AllRecipes`, `RecipesUsing`, `NameOf`, `NpcPrice`, `ToggleFav` |
| `Recipes/RecipeCost.lua` | `MatCost` (conta em cadeia: `BuyCost`, `ChainCost`, `Makers`, `CanMake`), `ChainNames`, `OutPrice`, `RecipeProfit` |
| `Recipes/Professions.lua` | `MyProfessions`, `ProfCounts`, `ProfRead`, `ReadProfession` |
| `Market/Sales.lua` | giro: `CommodityBook`, `ItemBook`, `RecordDepth`, `EatenFromBottom`, `SalesRate`, `SalesText`, `DaysToSell` (dias pra vender o estoque), `SuggestedLot` (lote que vende em 12 h) |
| `Trading/Purchases.lua` | Minhas compras: `RegisterPurchase`, `TargetSell`, `ParseBuyArgs`, `LastBuy` (preço da última compra) |
| `Trading/Disenchant.lua` | `CanDisenchant` (equipamento verde/azul, menos varinha), `DisenchantValue`, `DisenchantDeals` (itens do leilão que valem mais desencantados) |
| `Trading/BuyLimits.lua` | preço máximo de compra por uso: `BuyLimits` (revender, Bolt, desencantar, essência) |
| `Ledger/Ledger.lua` | extrato, registro: `LedgerAdd`; anúncios (hooks em `PostCommodity`/`PostItem`), aviso de venda, compra de item (`PlaceBid`), depósito perdido (`AuctionLost`), aba Leilões (`RequestOwned`, `SyncOwned`, `SoldRow`), correio (`RefreshMailCache`, `MatchPending`, `OnTakeMail`), fabricação (`RecipeForSpell`, `CheckEssences`, `AddCraft`), desencanto (`DisenchantSource`, `LootItems`, `AddDisenchant`), `Prune` |
| `Ledger/LedgerStats.lua` | extrato, contas: `Totals` (por item, com estoque, vendas a caminho e custo passado do material pro produto e do item desencantado pro que saiu), `PendInfo`, `StockCost`, `LastSale` (última venda do item) |
| `Report/Report.lua` | `BuildModel` (seções e linhas da janela), `BuildReport` (texto pro chat), `FavRow`, `FlipRow`, `RecipeTipBody`, coluna `% Compra` (`AddBuyPct`) |
| `Leveler/LevelerData.lua` | Upar: `LEVEL_ROUTES`, `LEVEL_RECIPES`, `LEVEL_NAMES`, `VENDOR_ITEMS` |
| `Leveler/LevelerPlan.lua` | Upar: `BuildPlan` (passos, compras e sobras), `UnitCost` (fazer x comprar) |
| `Scan/Scan.lua` | pesquisa automática: `SECTION_SCAN`, `SCAN_SETS`, `CoverNames`, `BuildQueries`, `StartScan`, `StartScanList`, `StopScan`, `SendNext`, `ScanGotItem` |
| `Prices/AuctionCapture.lua` | guarda os preços dos resultados de busca do leilão (`SaveBrowse`, `SaveBook`) |
| `Trading/BuyDetect.lua` | detecção de compra de commodity (`StartCommoditiesPurchase` + `COMMODITY_*`) |
| `Prices/VendorPrices.lua` | `SaveVendorPrices` |
| `Recipes/ProfessionImport.lua` | lê as receitas da profissão aberta (`SchematicOf`, `ImportOpenProfession`, `QueueImport`), confere o catálogo com o jogo (`CheckCatalog`) e avisa profissão não lida |
| `UI/Theme.lua` | visual comum das janelas: `CreateWindow` (fundo, barra de título, fechar), `Button` (`primary` = ação principal), `CloseButton`, `SimpleTip`, listas (`AddInset`, `AddStripe`/`SetStripe`, `AddHover`), cabeçalhos (`StyleSection`, `SectionHeader`), `StylePanel`, `StyleStatusBar`, `Separator` |
| `UI/AHPanel.lua` | painel embaixo do leilão (base das ajudas na compra e na venda): `CreateAHPanel`, `PlaceUnderAH` (encosta embaixo das abas) |
| `UI/Tooltip.lua` | linhas no tooltip dos itens (`AddLines`, `OnTooltip`) |
| `UI/MainWindow.lua` | janela principal (`CreateWindow`, `Render`, `RefreshWindow`, `RefreshAll`, `QueueRefresh`, `SetStatus`) |
| `UI/RecipePicker.lua` | janela Receitas (`CreatePicker`, `RefreshPicker`, `RenderPickerRows`, `TogglePicker`) |
| `UI/Minimap.lua` | botão do minimapa |
| `UI/LevelerWindow.lua` | janela Upar (`CreateLeveler`, `RefreshLeveler`, `ScanPlan`) |
| `UI/LedgerWindow.lua` | janela Extrato (`CreateLedger`, `RefreshLedger`, `EntryRow`, `ItemRows`) |
| `UI/LogExport.lua` | `/ff log` |
| `UI/SellHelper.lua` | ajuda na hora de anunciar (`Install`, `CurrentSell`, `Competition`, `CostOf`, `Suggest`, `ProfitLine`, `LastBuyLine`, `Deposit`, `EssenceHint`, `LotHint`, `Update`) |
| `UI/BuyHelper.lua` | ajuda na hora de comprar (`CurrentBuy`, `CommodityCost`, `ItemListings`, `LimitsLine`, `StockLine`, `HistoryLine`, `Update`, `ToggleBuyHelper`) |
| `Core/Commands.lua` | comandos `/ff` |
| `Core/Events.lua` | eventos gerais -> módulo que cuida de cada um (o Extrato, a ajuda na hora de anunciar e a detecção de compra têm os eventos nos próprios arquivos) |

### Criando código novo

- Função usada só no arquivo: `local function`.
- Usada por outro arquivo: publique no fim (`NS.Nome = Nome`). Quem usa
  pega no cabeçalho, se carrega depois; ou chama `NS.Nome(...)` na hora,
  se carrega antes.
- Arquivo novo: coloque no `.toc` depois dos arquivos de que ele depende.

Veja também o [CHANGELOG.md](CHANGELOG.md) para o histórico de versões.
