-- FlipFacil: janela Graficos: resultado no tempo, lucro por item, preco e livro de ofertas, oportunidades e horarios
local ADDON_NAME, NS = ...
local State = NS.State
local DB
NS.OnDBReady(function(db) DB = db end)
local BRAND, CHART_PERIODS, CLOCK, END, GOOD = NS.BRAND, NS.CHART_PERIODS, NS.CLOCK, NS.END, NS.GOOD
local GRAY, LOT_HOURS, MID, ROW_H, STALE = NS.GRAY, NS.LOT_HOURS, NS.MID, NS.ROW_H, NS.STALE
local Ago, Color, FmtQty, GetIcon = NS.Ago, NS.Color, NS.FmtQty, NS.GetIcon
local LinkToChat, Money, MoneyPlain, MoneyRounded = NS.LinkToChat, NS.Money, NS.MoneyPlain, NS.MoneyRounded
local MoneyShort, Price, ProfitFloor, SalesRate = NS.MoneyShort, NS.Price, NS.ProfitFloor, NS.SalesRate
local SalesText, SignedMoney, StartScanList, SuggestedLot = NS.SalesText, NS.SignedMoney, NS.StartScanList,
  NS.SuggestedLot
local Trim1 = NS.Trim1
local ChartBook, ChartFlow, ChartItemName = NS.ChartBook, NS.ChartFlow, NS.ChartItemName
local ChartItemProfit, ChartItems, ChartSearch = NS.ChartItemProfit, NS.ChartItems, NS.ChartSearch
local ChartOpportunities, ChartPeriod, ChartPriceFrom = NS.ChartOpportunities, NS.ChartPeriod, NS.ChartPriceFrom
local ChartPriceSeries, ChartRealized, ChartSalesTiming = NS.ChartPriceSeries, NS.ChartRealized, NS.ChartSalesTiming
local ChartTopProfitHour = NS.ChartTopProfitHour
local ChartKit, Theme = NS.ChartKit, NS.Theme
local COLORS = Theme.COLORS
local ToggleCharts, ShowChartsItem, RefreshCharts, RefreshChartSearch

---------------------------------------------------------------------------
-- Janela Graficos
---------------------------------------------------------------------------
-- Abas em cima (Resultado, Item, Oportunidades, Horarios) e o periodo a
-- direita. Cada aba tem 4 cartoes de indicador e os graficos; toda marca
-- tem dica do mouse e todo grafico tem o botao Tabela com os numeros. Os
-- dados vem de Report/ChartData.lua; o desenho, de UI/ChartKit.lua.
local CHW_W, CHW_H = 760, 600
local MARGIN = Theme.MARGIN
local GAP = 8                                  -- entre cartoes
local INNER_W = CHW_W - 2 * MARGIN
local CONTENT_Y = Theme.TOP + 34               -- abaixo das abas e do periodo
local CONTENT_H = CHW_H - CONTENT_Y - MARGIN
local TILE_W = math.floor((INNER_W - 3 * GAP) / 4)
local BELOW_TILES = Theme.TILE_H + GAP         -- graficos abaixo dos cartoes
local HALF_W = math.floor((INNER_W - GAP) / 2)
local WIDE_W = 456                             -- grafico grande ao lado de um estreito
local NARROW_W = INNER_W - WIDE_W - GAP
local RESULT_ROW_H = 210                       -- resultado por dia e saldo acumulado
local SCATTER_H = 240                          -- lucro x giro
local ITEM_LABEL_W = 170  -- nomes nas barras de item
local REFRESH_EVERY = 1   -- segundos entre redesenhos (a pesquisa pede muitos)
local TOP_PROFIT_HOUR = 8 -- barras no lucro por hora
local LABEL_TOP = 3       -- nomes escritos no grafico de pontos (os de mais lucro por hora)
local DIM_ALPHA = 0.45    -- ponto de preco antigo e anuncio acima do "compre ate": apagados
local HOUR, DAY = 3600, 86400
local NONE = GRAY .. "-" .. END
-- cor fixa de cada grupo de oportunidade (a mesma nos pontos e nas barras)
local GROUPS = { "Receitas", "Revenda", "Desencanto" }
local GROUP_COLOR = { Receitas = COLORS.blue, Revenda = COLORS.orange, Desencanto = COLORS.aqua }
local DAY_NAMES = { Dom = "Domingo", Seg = "Segunda", Ter = "Terca", Qua = "Quarta", Qui = "Quinta",
  Sex = "Sexta", Sab = "Sabado" }

local TABS = {
  { key = "resultado", text = "Resultado", tip = "Quanto voce ganhou ou perdeu no periodo: o resultado de cada dia, "
    .. "o saldo acumulado e os itens que mais deram lucro (e prejuizo)." },
  { key = "item", text = "Item", tip = "Historico de preco de um item com a media de 7 dias, o 'compre ate' e o seu "
    .. "custo, mais o livro de ofertas: quantas unidades estao a venda a cada preco." },
  { key = "opp", text = "Oportunidades", tip = "As oportunidades da janela principal num grafico de lucro x giro: "
    .. "as melhores ficam em cima e a direita (muito lucro e vendem rapido)." },
  { key = "horas", text = "Horarios", tip = "Em que hora do dia e em que dia da semana as suas vendas acontecem: "
    .. "anuncie um pouco antes desses horarios." },
}
local PERIOD_TIP = "Periodo dos graficos. As vendas a caminho do correio contam pela estimativa, como no Extrato."

local frame, tabSeg, periodSeg
local pages, charts, tiles = {}, {}, {}
local searchBox, suggest  -- busca da aba Item e a lista de sugestoes embaixo dela
local searchDirty = false -- nome de item chegou com a lista aberta: refaz no proximo quadro livre
local dirty, drawnAt = false, -REFRESH_EVERY
local Render
local RenderItem, CreateItemPage, RefreshSuggest -- da aba Item (no bloco dela, mais abaixo)

local function CUI() return DB.ui.charts end

---------------------------------------------------------------------------
-- Textos
---------------------------------------------------------------------------
local function PctAxis(v) return Trim1(v) .. "%" end
local function PerHour(v) return MoneyShort(v) .. "/h" end
local function PctText(pct) return string.format("%s%+.0f%%%s", Color(pct), pct, END) end

-- giro no eixo log: "10/h", "1/h", "2.4/dia"
local function RateAxis(v)
  if v >= 1 then return string.format("%g/h", v) end
  return string.format("%g/dia", tonumber(string.format("%.2g", v * 24)))
end

-- duracao: "40 min", "5.5 h", "3 dias"
local function Duration(h)
  if h < 1 then return math.max(1, math.floor(h * 60 + 0.5)) .. " min" end
  if h < 48 then return Trim1(h) .. " h" end
  return math.floor(h / 24 + 0.5) .. " dias"
end

local function Dim(c) return { c[1], c[2], c[3], DIM_ALPHA } end

local function ItemNameOf(id)
  return ChartItemName(id) or ("item " .. id)
end

local function Line(tt, left, right) tt:AddDoubleLine(left, right, 1, 1, 1, 1, 1, 1) end
local function Total(tt, left, right) tt:AddDoubleLine(left, right, 1, 0.82, 0, 1, 1, 1) end
local function Note(tt, text) tt:AddLine(text, 0.6, 0.6, 0.6, true) end
local function Hint(tt, text) tt:AddLine(text, 0.2, 1, 0.6) end

-- dica do jogo pro item, com uma linha de ajuda embaixo
local function ItemTip(owner, anchor, id, hint)
  GameTooltip:SetOwner(owner, anchor)
  if GameTooltip.SetItemByID then GameTooltip:SetItemByID(id) else GameTooltip:AddLine(ItemNameOf(id), 1, 1, 1) end
  Hint(GameTooltip, hint)
  GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Cartoes e paginas
---------------------------------------------------------------------------
-- cartao: rotulo, valor, detalhe e o valor exato (pra dica)
local function SetTile(t, label, value, sub, exact)
  t:Set(label, value, sub)
  t.exact = exact
end

local function ShowTileTip(self, tip)
  Theme.ShowTip(self, tip[1], tip[2])
  if self.exact then Total(GameTooltip, "Exato:", self.exact) end
  GameTooltip:Show()
end

-- 4 cartoes lado a lado a y pixels do topo da pagina; tips = { { titulo, texto } }
local function NewTiles(page, key, tips, y)
  local list = {}
  for i, tip in ipairs(tips) do
    local t = Theme.StatTile(page, TILE_W)
    t:SetPoint("TOPLEFT", (i - 1) * (TILE_W + GAP), -y)
    t:SetScript("OnEnter", function(self) ShowTileTip(self, tip) end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    list[i] = t
  end
  tiles[key] = list
end

local function NewPage(f, key)
  local p = CreateFrame("Frame", nil, f)
  p:SetPoint("TOPLEFT", MARGIN, -CONTENT_Y)
  p:SetSize(INNER_W, CONTENT_H)
  p:Hide()
  pages[key] = p
  return p
end

-- grafico na pagina, a x, y pixels do canto de cima
local function Place(chart, x, y)
  chart.frame:SetPoint("TOPLEFT", chart.frame:GetParent(), "TOPLEFT", x, -y)
  return chart
end

local function EmptyChart(c, text, cols)
  c:SetLegend({})
  c:Clear()
  c:SetEmpty(text)
  c:SetTable(cols, {})
end

local function GroupLegend()
  local items = {}
  for i, g in ipairs(GROUPS) do items[i] = { text = g, color = GROUP_COLOR[g] } end
  return items
end

---------------------------------------------------------------------------
-- Aba Resultado
---------------------------------------------------------------------------
local RESULT_TIPS = {
  { "Resultado do periodo", "O que voltou das vendas (com o que esta a caminho do correio) menos o que voce "
    .. "gastou no leilao: o saldo do Extrato. Embaixo, o mesmo se vendesse pelo preco de agora o que sobrou." },
  { "Lucro realizado", "Lucro so do que ja vendeu: o que voltou menos o custo do que saiu (a compra ou os "
    .. "materiais). O estoque que sobrou nao entra. Embaixo, em % sobre esse custo." },
  { "Vendido", "Tudo que voltou das vendas no periodo, ja sem a taxa do leilao, contando o que esta a caminho "
    .. "do correio (estimado)." },
  { "Estoque", "Quanto vale no leilao, ja sem a taxa, o que voce comprou ou fabricou no periodo e ainda nao "
    .. "vendeu." },
}
local FLOW_COLS = { { title = "Quando", width = 46 }, { title = "Entrou", width = 88, justify = "RIGHT" },
  { title = "Saiu", width = 88, justify = "RIGHT" }, { title = "Resultado", width = 92, justify = "RIGHT" } }
local CUM_COLS = { { title = "Quando", width = 46 }, { title = "Resultado", width = 120, justify = "RIGHT" },
  { title = "Acumulado", width = 120, justify = "RIGHT" } }
local ITEMS_COLS = { { title = "Item", width = 260 }, { title = "Vendeu", width = 60, justify = "RIGHT" },
  { title = "Recebeu", width = 140, justify = "RIGHT" }, { title = "Lucro", width = 140, justify = "RIGHT" } }

local function SetResultTiles(T, profit, cost)
  local t, approx = tiles.resultado, T.pend > 0
  SetTile(t[1], "Resultado do periodo", SignedMoney(T.saldo, approx, MoneyRounded),
    T.stock > 0 and ("com o estoque: " .. SignedMoney(T.saldo + T.stock, true, MoneyRounded))
      or "vendas menos compras", SignedMoney(T.saldo, approx))
  local pct = cost > 0 and profit / cost * 100 or nil
  SetTile(t[2], "Lucro realizado", SignedMoney(profit, approx, MoneyRounded),
    pct and (PctText(pct) .. " sobre o custo") or "nada vendido", SignedMoney(profit, approx))
  local sold = T.got + T.pend
  SetTile(t[3], "Vendido", (approx and "~" or "") .. MoneyRounded(sold),
    approx and ("~" .. MoneyRounded(T.pend) .. " no correio") or "ja sem a taxa", Money(sold))
  SetTile(t[4], "Estoque", MoneyRounded(T.stock), "comprado e nao vendido", Money(T.stock))
end

local function Moved(b) return b.got ~= 0 or b.pend ~= 0 or b.spent ~= 0 end

local function WhenText(b, byHour)
  return byHour and (b.label .. " de hoje") or date("%d/%m/%Y", b.t)
end

local function FlowTip(tt, b, byHour)
  tt:AddLine(WhenText(b, byHour), 1, 1, 1)
  Line(tt, "Vendas pegas no correio:", Money(b.got))
  if b.pend > 0 then Line(tt, "A caminho do correio:", "~" .. Money(b.pend)) end
  Line(tt, "Compras e depositos:", Money(b.spent))
  Total(tt, "Resultado:", SignedMoney(b.net, b.pend > 0))
  Line(tt, "Acumulado no periodo:", SignedMoney(b.cum))
end

local function RenderFlow(list, byHour)
  local data, rows = {}, {}
  for i, b in ipairs(list) do
    data[i] = { label = b.label, value = b.net, tip = function(tt) FlowTip(tt, b, byHour) end }
  end
  for i = #list, 1, -1 do -- tabela: do mais novo pro mais velho, so o que teve movimento
    local b = list[i]
    if Moved(b) then
      rows[#rows + 1] = { b.label, (b.pend > 0 and "~" or "") .. Money(b.got + b.pend), Money(b.spent),
        SignedMoney(b.net, b.pend > 0) }
    end
  end
  local c = charts.flow
  c:SetTitle(byHour and "Resultado por hora" or "Resultado por dia", "vendas (com o correio) menos compras")
  c:Columns(data, { signed = true, empty = "Nenhuma compra ou venda no periodo" })
  c:SetTable(FLOW_COLS, rows)
end

local function CumTip(tt, b, byHour)
  tt:AddLine(WhenText(b, byHour), 1, 1, 1)
  Line(tt, "Resultado:", SignedMoney(b.net, b.pend > 0))
  Total(tt, "Acumulado:", SignedMoney(b.cum))
end

-- saldo acumulado em degraus: cada balde fica no saldo do fim dele; o
-- ultimo vai ate agora
local function RenderCum(list, byHour)
  local c = charts.cum
  local len, now = byHour and HOUR or DAY, time()
  local pts, rows, active = {}, {}, false
  for _, b in ipairs(list) do
    if Moved(b) then active = true end
    if b.t <= now then pts[#pts + 1] = { x = b.t, y = b.cum, hx = b.t + len / 2, b = b } end
  end
  if not active then
    EmptyChart(c, "Nenhuma compra ou venda no periodo", CUM_COLS)
    return
  end
  local x1 = list[#list].t + len
  pts[#pts + 1] = { x = math.min(now, x1), y = pts[#pts].y, skip = true }
  for i = #list, 1, -1 do
    local b = list[i]
    if Moved(b) then rows[#rows + 1] = { b.label, SignedMoney(b.net, b.pend > 0), SignedMoney(b.cum) } end
  end
  c:Lines({ { name = "Saldo", color = COLORS.up, points = pts, step = true, area = true, signed = true } },
    { x0 = list[1].t, x1 = x1, zero = true, tip = function(tt, p) CumTip(tt, p.b, byHour) end })
  c:SetTable(CUM_COLS, rows)
end

local function ItemProfitTip(tt, r)
  tt:AddLine(r.name, 1, 1, 1)
  Total(tt, "Lucro realizado:", SignedMoney(r.value))
  if r.sold > 0 then Line(tt, "Vendeu:", FmtQty(r.sold) .. " un") end
  if r.revenue > 0 then Line(tt, "Recebeu:", Money(r.revenue)) end
  local cost = r.revenue - r.value
  if r.revenue > 0 and cost > 0 then Line(tt, "Margem:", PctText(r.value / cost * 100)) end
  Note(tt, "O que voltou menos o custo so do que ja vendeu (compra, materiais ou deposito perdido).")
  if r.id then Hint(tt, "Clique: graficos do item") end
end

local function RenderItemProfit(T)
  local data, rows = {}, {}
  for i, r in ipairs(ChartItemProfit(T)) do
    data[i] = { label = r.name, value = r.value, id = r.id, tip = function(tt) ItemProfitTip(tt, r) end }
    rows[i] = { r.name, FmtQty(r.sold), Money(r.revenue), SignedMoney(r.value) }
  end
  charts.items:HBars(data, { signed = true, labelW = ITEM_LABEL_W, empty = "Nenhuma venda no periodo",
    onClick = function(d) if d.id then ShowChartsItem(d.id) end end })
  charts.items:SetTable(ITEMS_COLS, rows)
end

local function RenderResult(period)
  local list, T = ChartFlow(period)
  local byHour = ChartPeriod(period).bucket == "hour"
  SetResultTiles(T, ChartRealized(T))
  RenderFlow(list, byHour)
  RenderCum(list, byHour)
  RenderItemProfit(T)
end

local function CreateResultPage(f)
  local p = NewPage(f, "resultado")
  NewTiles(p, "resultado", RESULT_TIPS, 0)
  charts.flow = Place(ChartKit.New(p, HALF_W, RESULT_ROW_H, "Resultado por dia"), 0, BELOW_TILES)
  charts.cum = Place(ChartKit.New(p, INNER_W - HALF_W - GAP, RESULT_ROW_H, "Saldo acumulado",
    "soma do resultado desde o inicio do periodo"), HALF_W + GAP, BELOW_TILES)
  local y = BELOW_TILES + RESULT_ROW_H + GAP
  charts.items = Place(ChartKit.New(p, INNER_W, CONTENT_H - y, "Lucro por item",
    "lucro do que ja vendeu, depois da taxa; clique numa barra: graficos do item"), 0, y)
end

---------------------------------------------------------------------------
-- Aba Item
---------------------------------------------------------------------------
-- A aba fica num bloco do...end: as locais dela somem no fim do bloco. O
-- jogo compila o arquivo inteiro como uma funcao, que aceita no maximo 200
-- locais ativas; com mais, o arquivo nao carrega e a janela nao abre
do
local PICKER_H = 24                            -- linha de escolha do item
local ITEM_TOP = PICKER_H + GAP                -- cartoes do item
local SEARCH_W = 200
local SUGGEST_MAX = 8                          -- itens na lista de sugestoes da busca
local SUGGEST_W = 340                          -- mais larga que a busca: cabe nome comprido
local SUGGEST_PAD = 2
local SUGGEST_PRICE_W = 80                     -- preco a direita de cada sugestao
local SUGGEST_ICON = 16
local NAV_W = 24                               -- botoes < e >
local ITEM_NAME_W = 250
local SCAN_W = 96
local ICON_SIZE = 20
local ICON_CROP = 0.08
local BOOK_LABEL_W = 80   -- precos no livro de ofertas
local DOTS_MAX = 40       -- historico com ate tantos precos ganha um marcador em cada
local TABLE_MAX = 200     -- linhas na tabela do historico de preco
local ICON_Q = "Interface\\Icons\\INV_Misc_QuestionMark"
local itemIcon, itemName, itemPos, scanItemBtn
local itemList = {}    -- itens com dados (ChartItems), da ultima vez que a aba Item desenhou
local suggestRows = {} -- o que cada linha da lista mostra: { item } | { scan = texto } | { note = texto }

local ITEM_TIPS = {
  { "Agora", "Menor anuncio do item na ultima pesquisa e quanto esta acima ou abaixo da media de 7 dias. "
    .. "Relogio: preco com mais de 1 hora." },
  { "Media 7 dias", "Mediana das medias de cada dia dos ultimos 7 dias: um dia de alguem despejando barato nao "
    .. "puxa a media." },
  { "Compre ate", "O maximo a pagar por unidade pra revender pela media de 7 dias com a sua margem, ja sem a "
    .. "taxa do leilao." },
  { "Giro", "Quantas unidades o leilao vende por hora (ou por dia), medido entre duas pesquisas. Embaixo, o lote "
    .. "pra anunciar de uma vez: o que vende em " .. LOT_HOURS .. " horas." },
}
local PRICE_COLS = { { title = "Quando", width = 90 }, { title = "Serie", width = 110 },
  { title = "Preco", width = 180, justify = "RIGHT" } }
local BOOK_COLS = { { title = "Preco", width = 70 }, { title = "Outros", width = 34, justify = "RIGHT" },
  { title = "Seus", width = 30, justify = "RIGHT" }, { title = "Ate aqui", width = 44, justify = "RIGHT" },
  { title = "Somem em", width = 40, justify = "RIGHT" } }

-- texto da busca, sem espaco nas pontas
local function SearchText()
  return ((searchBox:GetText() or ""):match("^%s*(.-)%s*$"))
end

-- itens da lista que batem com a busca (todos, sem busca), o melhor primeiro
local function Matches()
  return ChartSearch(itemList, SearchText())
end

local function IndexIn(list, id)
  for i, it in ipairs(list) do
    if it.id == id then return i end
  end
end

local function SelectItem(id)
  CUI().item = id
  Render()
end

-- < e >: o anterior ou o proximo da lista (dos que batem com a busca)
local function StepItem(dir)
  local list = Matches()
  if #list == 0 then return end
  local i = (IndexIn(list, CUI().item) or 0) + dir
  if i < 1 then i = #list elseif i > #list then i = 1 end
  SelectItem(list[i].id)
end

---------------------------------------------------------------------------
-- Busca do item: lista de sugestoes
---------------------------------------------------------------------------
-- Digitar mostra, embaixo da busca, os itens com preco guardado que tem o
-- texto no nome (o melhor primeiro, com o preco de agora). O item da tela
-- so muda ao escolher: clique ou Enter no primeiro. A ultima linha
-- pesquisa o texto no leilao, pra achar item que o addon ainda nao viu

-- ultima linha: pesquisar o texto no leilao. Sem leilao aberto (ou com
-- outra pesquisa andando), o motivo, so quando nenhum item bate
local function ScanRow(text, found)
  if State.ahOpen and not State.scan then return { scan = text } end
  if found then return nil end
  if State.scan then return { note = "Espere a pesquisa atual terminar" } end
  return { note = "Abra o leilao pra pesquisar esse nome" }
end

-- o que cada linha da lista mostra pra busca de agora
local function SuggestRows(text)
  local list, rows = Matches(), {}
  for i = 1, math.min(#list, SUGGEST_MAX) do rows[i] = { item = list[i] } end
  if #list > SUGGEST_MAX then
    rows[#rows + 1] = { note = "mais " .. (#list - SUGGEST_MAX) .. " itens: continue digitando" }
  elseif #list == 0 then
    rows[#rows + 1] = { note = "Nenhum item com preco guardado tem \"" .. text .. "\"" }
  end
  rows[#rows + 1] = ScanRow(text, #list > 0)
  return rows
end

local function FillSuggestRow(b, r)
  local it = r.item
  b.r = r
  Theme.Toggle(b.icon, it ~= nil)
  b.price:SetText("")
  -- o nome vai ate o preco (item) ou ate o fim da linha (aviso, pesquisar)
  b.name:SetPoint("RIGHT", it and b.price or b, it and "LEFT" or "RIGHT", -6, 0)
  if it then
    local cur, stale = Price(it.id)
    b.icon:SetTexture((GetIcon and GetIcon(it.id)) or ICON_Q)
    b.name:SetText(it.name)
    b.price:SetText(cur and ((stale and CLOCK or "") .. MoneyRounded(cur)) or NONE)
  elseif r.scan then
    b.name:SetText(BRAND .. "Pesquisar \"" .. r.scan .. "\" no leilao" .. END)
  else
    b.name:SetText(GRAY .. r.note .. END)
  end
  b:EnableMouse(r.note == nil) -- aviso nao e clicavel
end

-- mostra a lista pra busca de agora (sem texto, some)
local function FillSuggest()
  local text = SearchText()
  if text == "" then
    suggestRows = {}
    suggest:Hide()
    return
  end
  suggestRows = SuggestRows(text)
  for i, b in ipairs(suggest.rows) do
    local r = suggestRows[i]
    Theme.Toggle(b, r ~= nil)
    if r then FillSuggestRow(b, r) end
  end
  suggest:SetHeight(#suggestRows * ROW_H + 2 * SUGGEST_PAD)
  suggest:Show()
end

-- os itens de novo (nomes que o jogo mandou, precos novos) e a lista
function RefreshSuggest()
  searchDirty, drawnAt = false, GetTime()
  itemList = ChartItems()
  FillSuggest()
end

-- escolheu um item: mostra ele (o texto fica: < e > passam pelos que batem)
local function ChooseItem(id)
  suggest:Hide()
  searchBox:ClearFocus()
  SelectItem(id)
end

-- pesquisa o texto no leilao, como a busca do proprio leilao (o preco de
-- tudo que aparecer fica guardado); no fim, a lista volta com os itens
-- achados, se a busca ainda for a mesma
local function ScanText(text)
  suggest:Hide()
  searchBox:ClearFocus()
  StartScanList({ text }, "linha", nil, { done = function()
    if pages.item:IsVisible() and SearchText() == text then RefreshSuggest() end
  end })
end

-- Enter na busca: o primeiro item da lista (sem item, pesquisa no leilao)
local function PickFirst()
  for _, r in ipairs(suggestRows) do
    if r.item then return ChooseItem(r.item.id) end
    if r.scan then return ScanText(r.scan) end
  end
end

local function OnSuggestClick(self)
  local r = self.r
  if not r then return end
  if r.item then ChooseItem(r.item.id) elseif r.scan then ScanText(r.scan) end
end

local function ShowSuggestTip(self)
  local r = self.r
  if not r then return end
  if r.item then
    ItemTip(self, "ANCHOR_RIGHT", r.item.id, "Clique: ver este item nos graficos")
  elseif r.scan then
    Theme.ShowTip(self, "Pesquisar no leilao", "Busca esse texto no leilao, como a busca do proprio leilao, e "
      .. "guarda o preco de tudo que aparecer. No fim, os itens achados aparecem nesta lista.", "ANCHOR_RIGHT")
  end
end

-- digitou na busca: atualiza a lista (o item da tela muda so ao escolher)
local function OnSearch()
  if frame and (searchBox:HasFocus() or SearchText() == "") then FillSuggest() end
end

local function NewSuggestRow(s, i)
  local b = CreateFrame("Button", nil, s)
  b:SetSize(SUGGEST_W - 2 * SUGGEST_PAD, ROW_H)
  b:SetPoint("TOPLEFT", SUGGEST_PAD, -SUGGEST_PAD - (i - 1) * ROW_H)
  Theme.AddHover(b)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetSize(SUGGEST_ICON, SUGGEST_ICON)
  b.icon:SetPoint("LEFT", 4, 0)
  b.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
  b.price = Theme.Text(b, "small", "RIGHT", SUGGEST_PRICE_W)
  b.price:SetPoint("RIGHT", -6, 0)
  b.name = Theme.Text(b, "body", "LEFT")
  b.name:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
  b:SetScript("OnClick", OnSuggestClick)
  b:SetScript("OnEnter", ShowSuggestTip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:Hide()
  return b
end

-- lista de sugestoes embaixo da busca, por cima dos cartoes e graficos
local function CreateSuggest(p)
  suggest = Theme.Card(p, SUGGEST_W, ROW_H)
  suggest:SetPoint("TOPLEFT", searchBox, "BOTTOMLEFT", 0, -2)
  suggest:SetFrameStrata("FULLSCREEN_DIALOG")
  suggest:EnableMouse(true) -- clique num aviso nao passa pro grafico de baixo
  suggest:Hide()
  suggest.rows = {}
  -- linhas: os itens, "mais N itens" e pesquisar no leilao
  for i = 1, SUGGEST_MAX + 2 do suggest.rows[i] = NewSuggestRow(suggest, i) end
  searchBox:HookScript("OnEditFocusGained", RefreshSuggest) -- o que chegou desde o ultimo desenho
  searchBox:HookScript("OnEditFocusLost", function()
    if not suggest:IsMouseOver() then suggest:Hide() end -- clicou numa linha: ela fecha a lista
  end)
  searchBox:HookScript("OnEscapePressed", function() suggest:Hide() end)
  searchBox:HookScript("OnEnterPressed", PickFirst)
  p:HookScript("OnHide", function() suggest:Hide() end)
end

local function ScanItem()
  local id = CUI().item
  if id then StartScanList({ '"' .. ItemNameOf(id) .. '"' }, "linha") end
end

local function SetItemHeader(id)
  local list = Matches()
  local i = IndexIn(list, id)
  itemIcon:SetTexture((GetIcon and GetIcon(id)) or ICON_Q)
  itemIcon:Show()
  itemName:SetText(ItemNameOf(id))
  itemPos:SetText(i and (i .. " de " .. #list) or (#list .. " itens"))
  if State.ahOpen and not State.scan then scanItemBtn:Enable() else scanItemBtn:Disable() end
end

local function SetItemTiles(id, mk)
  local t = tiles.item
  local cur, stale, seen = Price(id)
  if cur then
    local age = (stale and CLOCK or "") .. Ago(seen)
    local diff = mk and mk.diff and string.format("%s%+.0f%%%s vs media  ", mk.diff < 0 and GOOD or MID,
      mk.diff * 100, END) or ""
    SetTile(t[1], "Agora", MoneyRounded(cur), diff .. age, Money(cur))
  else
    SetTile(t[1], "Agora", NONE, "sem preco")
  end
  if mk then
    SetTile(t[2], "Media 7 dias", MoneyRounded(mk.med), mk.days .. (mk.days == 1 and " dia, " or " dias, ")
      .. mk.obs .. " precos", Money(mk.med))
    SetTile(t[3], "Compre ate", MoneyRounded(mk.upTo), "margem " .. FmtQty(DB.margin or 15) .. "%, taxa "
      .. FmtQty(DB.fee or 0) .. "%", Money(mk.upTo))
  else
    SetTile(t[2], "Media 7 dias", NONE, "sem preco em 7 dias")
    SetTile(t[3], "Compre ate", NONE, "precisa da media")
  end
  local rate, hours = SalesRate(id)
  local lot = SuggestedLot(id)
  SetTile(t[4], "Giro", rate and SalesText(rate, hours) or NONE, (lot and ("anuncie ate " .. lot .. " por vez"))
    or (rate and "medindo (menos de 1 h)") or "pesquise 2x pra medir")
end

local function PriceTip(tt, p)
  local daily = p.series and p.series.daily
  tt:AddLine(daily and ("Media do dia " .. date("%d/%m", p.x)) or date("%d/%m %H:%M", p.x), 1, 1, 1)
  Line(tt, daily and "Media das pesquisas:" or "Menor anuncio:", Money(p.y))
end

-- linhas de referencia: media, "compre ate" e o preco que paga o seu custo
local function PriceRefs(mk, cost)
  local refs = {}
  if mk then
    refs[#refs + 1] = { y = mk.med, label = "media 7d", color = COLORS.text2 }
    refs[#refs + 1] = { y = mk.upTo, label = "compre ate", color = COLORS.up }
  end
  local floor = cost and ProfitFloor(cost)
  if floor then refs[#refs + 1] = { y = floor, label = "lucro acima de", color = COLORS.warn } end
  return refs
end

-- tabela do preco: as referencias e o historico, do mais novo pro mais velho
local function PriceRows(pts, days, refs)
  local rows, all = {}, {}
  for _, r in ipairs(refs) do rows[#rows + 1] = { "agora", r.label, Money(r.y) } end
  for _, p in ipairs(pts) do all[#all + 1] = { p.x, "menor anuncio", p.y } end
  for _, p in ipairs(days) do all[#all + 1] = { p.x, "media do dia", p.y, true } end
  table.sort(all, function(a, b) return a[1] > b[1] end)
  for i = 1, math.min(#all, TABLE_MAX) do
    local r = all[i]
    rows[#rows + 1] = { date(r[4] and "%d/%m" or "%d/%m %H:%M", r[1]), r[2], Money(r[3]) }
  end
  return rows
end

local function RenderPrice(from, pts, days, mk, cost)
  local x1 = time()
  for _, p in ipairs(days) do x1 = math.max(x1, p.x) end
  local x0 = from
  if from == 0 then -- "Tudo": do preco mais velho guardado
    x0 = x1 - DAY
    if pts[1] then x0 = math.min(x0, pts[1].x) end
    if days[1] then x0 = math.min(x0, days[1].x) end
  end
  local series = {}
  if pts[1] then
    series[#series + 1] = { name = "Menor anuncio", color = COLORS.blue, points = pts, dots = #pts <= DOTS_MAX }
  end
  if days[1] then
    series[#series + 1] = { name = "Media do dia", color = COLORS.orange, points = days, dots = true, daily = true }
  end
  local legend = {}
  if #series >= 2 then
    for i, s in ipairs(series) do legend[i] = { text = s.name, color = s.color } end
  end
  local refs = PriceRefs(mk, cost)
  local c = charts.price
  c:SetLegend(legend)
  c:Lines(series, { x0 = x0, x1 = x1, refs = refs, tip = PriceTip,
    empty = "Sem preco deste item no periodo: pesquise com o leilao aberto" })
  c:SetTable(PRICE_COLS, PriceRows(pts, days, refs))
end

local function BookTip(tt, l, rate, upTo)
  tt:AddLine(Money(l.price) .. " cada", 1, 1, 1)
  if l.others > 0 then Line(tt, "Outros vendedores:", l.others .. " un") end
  if l.mine > 0 then Line(tt, "Seus anuncios:", l.mine .. " un") end
  Total(tt, "Ate este preco:", l.cum .. " un")
  if rate then Line(tt, "Somem em:", "~" .. Duration(l.cum / rate) .. GRAY .. "  (pelo giro)" .. END) end
  if upTo and l.price <= upTo then
    Note(tt, "Ate o 'compre ate': comprar aqui e revender pela media da a sua margem.")
  elseif upTo then
    Note(tt, "Acima do 'compre ate': comprar aqui nao paga a sua margem.")
  end
end

-- livro de ofertas: unidades a cada preco, do mais barato (em cima) pro mais
-- caro; os anuncios dos outros acima do "compre ate" ficam apagados
local function RenderBook(id, mk)
  local c = charts.book
  local book = ChartBook(id)
  if not book or not book.levels[1] then
    c:SetTitle("Livro de ofertas", "quantas unidades a cada preco")
    EmptyChart(c, "Sem foto dos anuncios: pesquise o item", BOOK_COLS)
    return
  end
  local upTo = mk and mk.upTo
  local dim = Dim(COLORS.blue)
  local data, rows, cheap = {}, {}, 0
  for i, l in ipairs(book.levels) do
    local above = upTo and l.price > upTo
    if upTo and not above then cheap = i end
    data[i] = { label = MoneyPlain(l.price), value = l.others + l.mine,
      parts = { { v = l.others, color = above and dim or COLORS.blue }, { v = l.mine, color = COLORS.orange } },
      tip = function(tt) BookTip(tt, l, book.rate, upTo) end }
    rows[i] = { MoneyPlain(l.price), tostring(l.others), tostring(l.mine), tostring(l.cum),
      book.rate and Duration(l.cum / book.rate) or "-" }
  end
  local old = time() - book.t > STALE
  c:SetTitle("Livro de ofertas", (old and CLOCK or "") .. "foto " .. Ago(book.t)
    .. (book.more and ", os mais baratos" or ""))
  c:SetLegend({ { text = "outros", color = COLORS.blue }, { text = "seus", color = COLORS.orange } })
  c:HBars(data, { fmt = FmtQty, labelW = BOOK_LABEL_W,
    split = upTo and { after = cheap, label = "compre ate " .. MoneyShort(upTo) } or nil })
  c:SetTable(BOOK_COLS, rows)
end

function RenderItem(period)
  itemList = ChartItems()
  if suggest:IsShown() then FillSuggest() end -- precos e itens novos na lista aberta
  local ui = CUI()
  if not ui.item and itemList[1] then ui.item = itemList[1].id end
  local id = ui.item
  if not id then
    itemIcon:Hide()
    itemName:SetText(GRAY .. "Nenhum item com preco guardado: pesquise no leilao" .. END)
    itemPos:SetText("")
    scanItemBtn:Disable()
    SetItemTiles(nil, nil)
    EmptyChart(charts.price, "Sem itens com preco", PRICE_COLS)
    EmptyChart(charts.book, "Sem itens com preco", BOOK_COLS)
    return
  end
  SetItemHeader(id)
  local from = ChartPriceFrom(period)
  local pts, days, mk, cost = ChartPriceSeries(id, from)
  SetItemTiles(id, mk)
  RenderPrice(from, pts, days, mk, cost)
  RenderBook(id, mk)
end

-- icone e nome do item: dica do jogo e Shift+clique pro chat
local function CreateItemName(p)
  local b = CreateFrame("Button", nil, p)
  b:SetPoint("TOPLEFT", itemIcon, "TOPLEFT")
  b:SetPoint("BOTTOMRIGHT", itemName, "BOTTOMRIGHT")
  b:SetScript("OnEnter", function(self)
    local id = CUI().item
    if id then ItemTip(self, "ANCHOR_BOTTOMLEFT", id, "Shift+clique: link no chat") end
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  b:SetScript("OnClick", function()
    local id = CUI().item
    if id and IsShiftKeyDown() then LinkToChat(id) end
  end)
end

-- busca, < >, icone, nome, posicao na lista e Pesquisar
local function CreateItemPicker(p)
  searchBox = Theme.SearchBox(p, { width = SEARCH_W, height = PICKER_H, placeholder = "Buscar item",
    onChange = OnSearch, tipTitle = "Buscar item", tip = "Digite parte do nome: aparece a lista dos itens com "
      .. "preco guardado que tem esse nome, com o preco de agora. Clique num deles (ou Enter no primeiro). Com o "
      .. "leilao aberto, a ultima linha pesquisa o nome no leilao, pra item que o addon ainda nao viu." })
  searchBox:SetPoint("TOPLEFT", 0, 0)
  local prev = Theme.Button(p, "<", NAV_W, PICKER_H)
  prev:SetPoint("LEFT", searchBox, "RIGHT", 6, 0)
  prev:SetScript("OnClick", function() StepItem(-1) end)
  Theme.SimpleTip(prev, "Item anterior", "Na lista dos itens com preco guardado, em ordem de nome. Com texto na "
    .. "busca, so os que batem, na ordem da lista de sugestoes.")
  local nextB = Theme.Button(p, ">", NAV_W, PICKER_H)
  nextB:SetPoint("LEFT", prev, "RIGHT", 4, 0)
  nextB:SetScript("OnClick", function() StepItem(1) end)
  Theme.SimpleTip(nextB, "Proximo item", "Na lista dos itens com preco guardado, em ordem de nome. Com texto na "
    .. "busca, so os que batem, na ordem da lista de sugestoes.")
  itemIcon = p:CreateTexture(nil, "ARTWORK")
  itemIcon:SetSize(ICON_SIZE, ICON_SIZE)
  itemIcon:SetPoint("LEFT", nextB, "RIGHT", 10, 0)
  itemIcon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
  itemName = Theme.Text(p, "title", "LEFT", ITEM_NAME_W)
  itemName:SetPoint("LEFT", itemIcon, "RIGHT", 6, 0)
  CreateItemName(p)
  scanItemBtn = Theme.Button(p, "Pesquisar", SCAN_W, PICKER_H)
  scanItemBtn:SetPoint("TOPRIGHT", 0, 0)
  scanItemBtn:SetScript("OnClick", ScanItem)
  Theme.SimpleTip(scanItemBtn, "Pesquisar este item", "Atualiza no leilao o preco e a foto dos anuncios do item "
    .. "e mostra ele na aba Comprar (com o leilao aberto).")
  itemPos = Theme.Text(p, "small", "RIGHT")
  itemPos:SetPoint("RIGHT", scanItemBtn, "LEFT", -10, 0)
end

function CreateItemPage(f)
  local p = NewPage(f, "item")
  CreateItemPicker(p)
  CreateSuggest(p)
  NewTiles(p, "item", ITEM_TIPS, ITEM_TOP)
  local y = ITEM_TOP + BELOW_TILES
  local h = CONTENT_H - y
  charts.price = Place(ChartKit.New(p, WIDE_W, h, "Preco", "menor anuncio a cada pesquisa; tracejado: "
    .. "referencias de agora"), 0, y)
  charts.book = Place(ChartKit.New(p, NARROW_W, h, "Livro de ofertas"), WIDE_W + GAP, y)
end

end -- fim do bloco da aba Item

---------------------------------------------------------------------------
-- Aba Oportunidades
---------------------------------------------------------------------------
local OPP_TIPS = {
  { "Acima da margem", "Quantas oportunidades da janela principal (com giro medido) dao pelo menos a sua margem "
    .. "de lucro agora." },
  { "Melhor lucro/h", "A oportunidade com mais lucro por hora: lucro por unidade x quantas o leilao vende por "
    .. "hora." },
  { "Melhor %", "A oportunidade com o maior lucro em %, ja sem a taxa do leilao." },
  { "Vende mais rapido", "A oportunidade com mais vendas por hora no leilao: a mais facil de revender." },
}
local OPP_COLS = { { title = "Item", width = 250 }, { title = "Grupo", width = 90 },
  { title = "Lucro", width = 70, justify = "RIGHT" }, { title = "Venda/h", width = 70, justify = "RIGHT" },
  { title = "Lucro/h", width = 120, justify = "RIGHT" } }
local PH_COLS = { { title = "Item", width = 260 }, { title = "Grupo", width = 100 },
  { title = "Lucro/h", width = 140, justify = "RIGHT" }, { title = "Lucro", width = 70, justify = "RIGHT" } }

-- a oportunidade com o maior valor no campo (so valores acima de zero)
local function Best(list, field)
  local best
  for _, o in ipairs(list) do
    if o[field] and o[field] > 0 and (not best or o[field] > best[field]) then best = o end
  end
  return best
end

local function SetOppTiles(list)
  local t, margin = tiles.opp, DB.margin or 15
  local n = 0
  for _, o in ipairs(list) do
    if o.pct >= margin then n = n + 1 end
  end
  SetTile(t[1], "Acima da margem", tostring(n), "de " .. #list .. " com giro medido")
  local ph, pct, fast = Best(list, "profitHour"), Best(list, "pct"), Best(list, "rate")
  SetTile(t[2], "Melhor lucro/h", ph and (MoneyRounded(ph.profitHour) .. "/h") or NONE, ph and ph.name or "",
    ph and (Money(ph.profitHour) .. "/h"))
  SetTile(t[3], "Melhor %", pct and PctText(pct.pct) or NONE, pct and pct.name or "")
  SetTile(t[4], "Vende mais rapido", fast and (fast.giro or RateAxis(fast.rate)) or NONE, fast and fast.name or "")
end

local function OppTip(tt, o)
  tt:AddLine(o.name, 1, 1, 1)
  tt:AddLine(o.group, 0.6, 0.6, 0.6)
  Line(tt, "Lucro:", (o.profit and (Money(o.profit) .. "  ") or "") .. PctText(o.pct))
  Line(tt, "Venda/h:", o.giro or RateAxis(o.rate))
  if o.profitHour then Total(tt, "Lucro por hora:", SignedMoney(o.profitHour) .. "/h") end
  if o.stale then tt:AddLine(CLOCK .. "Preco antigo: pesquise de novo", 1, 0.82, 0) end
  if o.warn then
    tt:AddLine(MID .. o.warn .. END .. ": o preco de venda esta acima da media de 7 dias; o lucro pode sumir "
      .. "quando ele voltar", 1, 1, 1, true)
  end
  if o.id then Hint(tt, "Clique: graficos do item") end
end

local function OpenOpp(o)
  if o.id then ShowChartsItem(o.id) end
end

local function RenderScatter(list)
  local ranked = {}
  for i, o in ipairs(list) do ranked[i] = o end
  table.sort(ranked, function(a, b) return (a.profitHour or -math.huge) > (b.profitHour or -math.huge) end)
  local rank, rows = {}, {}
  for i, o in ipairs(ranked) do
    rank[o] = i
    rows[i] = { o.name, o.group, PctText(o.pct), o.giro or RateAxis(o.rate),
      o.profitHour and (SignedMoney(o.profitHour) .. "/h") or "-" }
  end
  local points = {}
  for i, o in ipairs(list) do
    local color = GROUP_COLOR[o.group] or COLORS.blue
    points[i] = { x = o.rate, y = o.pct, label = o.name, rank = rank[o], color = o.stale and Dim(color) or color,
      o = o }
  end
  local c = charts.scatter
  c:SetLegend(GroupLegend())
  c:Scatter(points, { xFmt = RateAxis, yFmt = PctAxis, labelTop = LABEL_TOP,
    refs = { { y = DB.margin or 15, label = "sua margem", color = COLORS.text2 } },
    empty = "Nenhuma oportunidade com giro medido: pesquise o mesmo item 2 vezes, com tempo entre elas",
    tip = function(tt, p) OppTip(tt, p.o) end, onClick = function(p) OpenOpp(p.o) end })
  c:SetTable(OPP_COLS, rows)
end

local function RenderProfitHour(list)
  local data, rows = {}, {}
  for i, o in ipairs(ChartTopProfitHour(list, TOP_PROFIT_HOUR)) do
    data[i] = { label = o.name, value = o.profitHour, color = GROUP_COLOR[o.group], o = o,
      tip = function(tt) OppTip(tt, o) end }
    rows[i] = { o.name, o.group, Money(o.profitHour) .. "/h", PctText(o.pct) }
  end
  local c = charts.profitHour
  c:SetLegend(GroupLegend())
  c:HBars(data, { fmt = PerHour, labelW = ITEM_LABEL_W, empty = "Nenhuma oportunidade com lucro e giro medido",
    onClick = function(d) OpenOpp(d.o) end })
  c:SetTable(PH_COLS, rows)
end

local function RenderOpp()
  local list = ChartOpportunities()
  SetOppTiles(list)
  RenderScatter(list)
  RenderProfitHour(list)
end

local function CreateOppPage(f)
  local p = NewPage(f, "opp")
  NewTiles(p, "opp", OPP_TIPS, 0)
  charts.scatter = Place(ChartKit.New(p, INNER_W, SCATTER_H, "Lucro x giro", "cada ponto e uma oportunidade da "
    .. "janela principal: mais alto = mais lucro, mais a direita = vende mais rapido"), 0, BELOW_TILES)
  local y = BELOW_TILES + SCATTER_H + GAP
  charts.profitHour = Place(ChartKit.New(p, INNER_W, CONTENT_H - y, "Lucro por hora possivel",
    "lucro por unidade x vendas por hora do leilao: onde o seu tempo rende mais"), 0, y)
end

---------------------------------------------------------------------------
-- Aba Horarios
---------------------------------------------------------------------------
local HOURS_TIPS = {
  { "Melhor hora", "A hora do dia em que as suas vendas somaram mais dinheiro no periodo. Anuncie um pouco "
    .. "antes." },
  { "Melhor dia", "O dia da semana em que as suas vendas somaram mais dinheiro no periodo." },
  { "Vendas", "Quantas vendas no periodo (avisos de venda e dinheiro pego no correio)." },
  { "Por venda", "Valor medio de cada venda, ja sem a taxa do leilao." },
}
local HOUR_COLS = { { title = "Hora", width = 60 }, { title = "Vendas", width = 60, justify = "RIGHT" },
  { title = "Valor", width = 140, justify = "RIGHT" }, { title = "Por venda", width = 140, justify = "RIGHT" } }
local WEEK_COLS = { { title = "Dia", width = 40 }, { title = "Vendas", width = 44, justify = "RIGHT" },
  { title = "Valor", width = 70, justify = "RIGHT" }, { title = "Por venda", width = 70, justify = "RIGHT" } }

-- "14h-15h" (b.label = "14h")
local function HourRange(b)
  local h = tonumber(b.label:sub(1, 2)) or 0
  return string.format("%02dh-%02dh", h, (h + 1) % 24)
end

local function DayName(b) return DAY_NAMES[b.label] or b.label end

-- o balde com mais dinheiro vendido
local function Peak(list)
  local best
  for _, b in ipairs(list) do
    if b.v > 0 and (not best or b.v > best.v) then best = b end
  end
  return best
end

local function PeakSub(b)
  return MoneyRounded(b.v) .. " em " .. b.n .. (b.n == 1 and " venda" or " vendas")
end

local function SetHoursTiles(hours, week)
  local t = tiles.horas
  local h, d = Peak(hours), Peak(week)
  local n, v = 0, 0
  for _, b in ipairs(hours) do n, v = n + b.n, v + b.v end
  SetTile(t[1], "Melhor hora", h and HourRange(h) or NONE, h and PeakSub(h) or "sem vendas no periodo",
    h and Money(h.v))
  SetTile(t[2], "Melhor dia", d and DayName(d) or NONE, d and PeakSub(d) or "sem vendas no periodo", d and Money(d.v))
  SetTile(t[3], "Vendas", tostring(n), MoneyRounded(v) .. " no total", Money(v))
  SetTile(t[4], "Por venda", n > 0 and MoneyRounded(v / n) or NONE, "media, sem a taxa", n > 0 and Money(v / n) or nil)
end

local function TimingTip(tt, b, title)
  tt:AddLine(title, 1, 1, 1)
  Line(tt, "Vendas:", tostring(b.n))
  Total(tt, "Valor (sem a taxa):", Money(b.v))
  if b.n > 0 then Line(tt, "Por venda:", Money(b.v / b.n)) end
end

-- colunas e tabela de um grafico de horarios. titleOf(b) = titulo da dica;
-- money = formato do dinheiro na tabela
local function TimingData(list, titleOf, money)
  local data, rows = {}, {}
  for i, b in ipairs(list) do
    data[i] = { label = b.label, value = b.v, tip = function(tt) TimingTip(tt, b, titleOf(b)) end }
    rows[i] = { b.label, tostring(b.n), money(b.v), b.n > 0 and money(b.v / b.n) or "-" }
  end
  return data, rows
end

local function RenderHours(period)
  local hours, week = ChartSalesTiming(period)
  SetHoursTiles(hours, week)
  local data, rows = TimingData(hours, HourRange, Money)
  charts.hours:Columns(data, { color = COLORS.blue, empty = "Nenhuma venda no periodo" })
  charts.hours:SetTable(HOUR_COLS, rows)
  data, rows = TimingData(week, DayName, MoneyRounded)
  charts.week:Columns(data, { color = COLORS.blue, empty = "Nenhuma venda no periodo" })
  charts.week:SetTable(WEEK_COLS, rows)
end

local function CreateHoursPage(f)
  local p = NewPage(f, "horas")
  NewTiles(p, "horas", HOURS_TIPS, 0)
  local h = CONTENT_H - BELOW_TILES
  charts.hours = Place(ChartKit.New(p, WIDE_W, h, "Vendas por hora do dia", "valor vendido (sem a taxa) pela hora "
    .. "em que achou comprador"), 0, BELOW_TILES)
  charts.week = Place(ChartKit.New(p, NARROW_W, h, "Por dia da semana", "valor vendido, sem a taxa"),
    WIDE_W + GAP, BELOW_TILES)
end

---------------------------------------------------------------------------
-- Montagem
---------------------------------------------------------------------------
local RENDER = { resultado = RenderResult, item = RenderItem, opp = RenderOpp, horas = RenderHours }
local PERIOD_KEYS = {}
for _, p in ipairs(CHART_PERIODS) do PERIOD_KEYS[p.key] = true end

Render = function()
  if not frame or not frame:IsShown() or not DB then return end
  dirty, searchDirty, drawnAt = false, false, GetTime() -- a aba Item refaz a lista da busca aberta
  local ui = CUI()
  if not RENDER[ui.tab] then ui.tab = "resultado" end
  if not PERIOD_KEYS[ui.period or ""] then ui.period = "7d" end
  tabSeg:Select(ui.tab)
  periodSeg:Select(ui.period)
  Theme.Toggle(periodSeg, ui.tab ~= "opp") -- oportunidades sao de agora
  for key, page in pairs(pages) do Theme.Toggle(page, key == ui.tab) end
  RENDER[ui.tab](ui.period)
end

local function CreateCharts()
  if frame then return end
  local f = Theme.CreateWindow({ name = "FlipFacilChartsFrame", width = CHW_W, height = CHW_H, title = "Graficos",
    escClose = true })
  frame = f
  f:Hide()
  f:SetPoint("CENTER")
  tabSeg = Theme.Segmented(f, TABS, { onSelect = function(k) CUI().tab = k Render() end })
  tabSeg:SetPoint("TOPLEFT", MARGIN, -Theme.TOP)
  local pItems = {}
  for i, p in ipairs(CHART_PERIODS) do pItems[i] = { key = p.key, text = p.text, tip = PERIOD_TIP } end
  periodSeg = Theme.Segmented(f, pItems, { onSelect = function(k) CUI().period = k Render() end })
  periodSeg:SetPoint("TOPRIGHT", -MARGIN, -Theme.TOP)
  CreateResultPage(f)
  CreateItemPage(f)
  CreateOppPage(f)
  CreateHoursPage(f)
  f:SetScript("OnShow", Render)
  -- pedidos de redesenho (pesquisa, extrato) e nomes de item que chegam
  -- juntam: no maximo 1 por REFRESH_EVERY
  f:SetScript("OnUpdate", function()
    if GetTime() - drawnAt < REFRESH_EVERY then return end
    if dirty then Render() elseif searchDirty then RefreshSuggest() end
  end)
end

ToggleCharts = function()
  CreateCharts()
  if frame:IsShown() then frame:Hide() else frame:Show() end
end

-- abre a aba Item com esse item (Ctrl+clique numa linha, cartao Melhor)
ShowChartsItem = function(id)
  CreateCharts()
  local ui = CUI()
  ui.tab, ui.item = "item", id
  searchBox:SetText("")
  if frame:IsShown() then Render() else frame:Show() end
end

-- os dados mudaram: redesenha (se a janela estiver aberta) no proximo quadro livre
RefreshCharts = function()
  if frame and frame:IsShown() then dirty = true end
end

-- nome de item chegou do servidor: com a lista da busca aberta, ela pode
-- ganhar itens (refaz no proximo quadro livre)
RefreshChartSearch = function()
  if suggest and suggest:IsVisible() then searchDirty = true end
end

NS.ToggleCharts = ToggleCharts
NS.ShowChartsItem = ShowChartsItem
NS.RefreshCharts = RefreshCharts
NS.RefreshChartSearch = RefreshChartSearch
