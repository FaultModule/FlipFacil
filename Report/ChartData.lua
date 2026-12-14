-- FlipFacil: dados dos graficos: resultado por dia, lucro por item, preco, livro de ofertas, horarios e oportunidades
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local NAMES, BuildModel, ItemName, Market = NS.NAMES, NS.BuildModel, NS.ItemName, NS.Market
local Midnight, RowProfitHour, StockCost = NS.Midnight, NS.RowProfitHour, NS.StockCost
local Totals, TrustedRate = NS.Totals, NS.TrustedRate

---------------------------------------------------------------------------
-- Graficos: so le os dados salvos e devolve tabelas prontas pra desenhar
-- (UI/ChartsWindow.lua). Dinheiro em cobre, tempo em segundos (time()).
-- O resultado segue as contas do Extrato (Ledger/LedgerStats.lua): venda
-- com o dinheiro a caminho do correio ja conta, pela estimativa; venda de
-- antes do extrato (pre) nao conta.
---------------------------------------------------------------------------
local HOUR = 3600
local MAX_DAYS = 90      -- "Tudo": no maximo os ultimos 90 dias (mais que isso, barra fina demais)
local MAX_POINTS = 400   -- pontos do historico de preco num grafico (o resto e pulado por igual)
local BOOK_LEVELS = 12   -- niveis do livro de ofertas no grafico
local TOP_ITEMS = 10     -- itens no "lucro por item"
local TOP_LOSERS = 3     -- dos quais ate 3 sao os de prejuizo (no fim da lista)
local WEEKDAYS = { "Dom", "Seg", "Ter", "Qua", "Qui", "Sex", "Sab" } -- date("*t").wday: 1 = domingo
-- grupo de cada secao da janela no grafico de oportunidades
local OPP_GROUPS = { fav = "Receitas", ess = "Receitas", bolt = "Receitas", flip = "Revenda", deal = "Desencanto" }

-- periodos dos graficos: dias pra tras (nil = tudo) e o tamanho das barras
local PERIODS = {
  { key = "hoje", text = "Hoje", days = 1, bucket = "hour" },
  { key = "7d", text = "7 dias", days = 7, bucket = "day" },
  { key = "30d", text = "30 dias", days = 30, bucket = "day" },
  { key = "tudo", text = "Tudo", bucket = "day" },
}
local PERIOD_BY_KEY = {}
for _, p in ipairs(PERIODS) do PERIOD_BY_KEY[p.key] = p end

local function PeriodOf(key)
  return PERIOD_BY_KEY[key] or PERIODS[2]
end

-- inicio do periodo: meia-noite de N dias atras; "Tudo" = o dia do
-- primeiro movimento do extrato (no maximo MAX_DAYS)
local function PeriodFrom(key)
  local p = PeriodOf(key)
  if p.days then return Midnight(p.days - 1) end
  local first = DB.ledger[1] and DB.ledger[1].t
  local from = first and Midnight(0, first) or Midnight(0)
  return math.max(from, Midnight(MAX_DAYS - 1))
end

-- inicio do historico de preco: o do periodo; "Tudo" = todo o historico
-- guardado (0), que nao depende do extrato
local function PriceFrom(key)
  local p = PeriodOf(key)
  return p.days and Midnight(p.days - 1) or 0
end

-- baldes do periodo (um por hora de hoje, ou um por dia), mais o indice
-- pra achar o balde de um momento
local function Buckets(p, from)
  local list, index = {}, {}
  if p.bucket == "hour" then
    for h = 0, 23 do
      list[h + 1] = { t = from + h * HOUR, label = string.format("%02dh", h), got = 0, pend = 0, spent = 0 }
    end
    return list, index
  end
  local n = math.floor((Midnight(0) - from) / 86400 + 0.5) + 1
  for i = 1, n do
    local t = Midnight(n - i)
    list[i] = { t = t, label = date("%d/%m", t), got = 0, pend = 0, spent = 0 }
    index[date("%Y%m%d", t)] = list[i]
  end
  return list, index
end

local function BucketAt(p, list, index, t)
  if p.bucket == "hour" then
    if date("%Y%m%d", t) ~= date("%Y%m%d") then return nil end
    return list[tonumber(date("%H", t)) + 1]
  end
  return index[date("%Y%m%d", t)]
end

-- balde de um movimento: o da hora dele; "a receber" de antes do periodo
-- vai pro primeiro (como no Totals, o que esta a caminho conta sempre)
local function BucketOf(p, list, index, e, from)
  if e.pre or not e.t then return nil end
  if e.t >= from then return BucketAt(p, list, index, e.t) end
  if e.k == "receber" then return list[1] end
end

-- resultado por balde: got = vendas pegas no correio, pend = a caminho
-- (estimado, ja limitado ao lote como no Extrato), spent = compras e
-- depositos perdidos; net = got + pend - spent; cum = net acumulado.
-- Devolve os baldes e os totais do periodo (Totals)
local function Flow(key)
  local p = PeriodOf(key)
  local from = PeriodFrom(key)
  local list, index = Buckets(p, from)
  local T = Totals(from)
  for _, e in ipairs(DB.ledger) do
    local b = BucketOf(p, list, index, e, from)
    if b then
      if e.k == "venda" then
        b.got = b.got + (e.v or 0)
      elseif e.k == "receber" then
        local pv = T.pendOf[e] and T.pendOf[e].v
        if pv then b.pend = b.pend + pv end
      elseif e.k == "compra" or e.k == "deposito" then
        b.spent = b.spent + (e.v or 0)
      end
    end
  end
  local run = 0
  for _, b in ipairs(list) do
    b.net = b.got + b.pend - b.spent
    run = run + b.net
    b.cum = run
  end
  return list, T
end

-- lucro realizado do periodo (soma de it.realized: o que voltou menos o
-- custo do que vendeu; deposito perdido entra como prejuizo) e o custo do
-- que vendeu (pra margem em %)
local function Realized(T)
  local profit, cost = 0, 0
  for _, it in pairs(T.items) do
    profit = profit + it.realized
    local revenue = it.got + it.pend
    if revenue > 0 then cost = cost + (revenue - it.realized) end
  end
  return profit, cost
end

-- itens que mais deram lucro no periodo e, no fim, os de prejuizo, pelo
-- lucro realizado: { name, id, value, sold (unidades), revenue }
local function ItemProfit(T)
  local win, lose = {}, {}
  for _, it in pairs(T.items) do
    if it.realized ~= 0 then
      local row = { name = it.n, id = it.id, value = it.realized, sold = it.qs + it.qp, revenue = it.got + it.pend }
      if it.realized > 0 then win[#win + 1] = row else lose[#lose + 1] = row end
    end
  end
  table.sort(win, function(a, b) return a.value > b.value end)
  table.sort(lose, function(a, b) return a.value > b.value end) -- o pior por ultimo
  local nLose = math.min(#lose, TOP_LOSERS)
  local out = {}
  for i = 1, math.min(#win, TOP_ITEMS - nLose) do out[#out + 1] = win[i] end
  for i = #lose - nLose + 1, #lose do out[#out + 1] = lose[i] end
  return out
end

-- historico de preco de um item desde from: pontos { x = hora, y = menor
-- anuncio de cada pesquisa }, a media de cada dia (dos ultimos 7), a
-- media de mercado (Market) e o custo do seu estoque (StockCost)
local function PriceSeries(id, from)
  local pts = {}
  for _, h in ipairs(DB.history) do
    if h.id == id and h.t >= from then pts[#pts + 1] = { x = h.t, y = h.p } end
  end
  if #pts > MAX_POINTS then
    local step, thin = #pts / MAX_POINTS, {}
    for i = 1, MAX_POINTS do thin[i] = pts[math.floor((i - 1) * step) + 1] end
    thin[MAX_POINTS] = pts[#pts]
    pts = thin
  end
  local days = {}
  local M = DB.market[id]
  for d, b in pairs(M and M.days or {}) do
    local x = d * 86400 + 43200 -- meio do dia (os dias do Market sao em UTC)
    if (b.n or 0) > 0 and x >= from then days[#days + 1] = { x = x, y = b.s / b.n } end
  end
  table.sort(days, function(a, b) return a.x < b.x end)
  return pts, days, Market(id), StockCost(id)
end

-- livro de ofertas da ultima foto do item (Market/Sales.lua): niveis de
-- preco do mais barato pro mais caro, { price, others, mine, cum } (cum =
-- unidades ate esse nivel, contando ele). rate = vendas por hora confiavel
-- (pra "some em ~X"); more = tinha mais niveis. nil sem foto
local function Book(id)
  local d = DB.depth[id]
  if not d then return nil end
  local byPrice = {}
  local function Add(levels, field)
    for _, l in ipairs(levels or {}) do
      local e = byPrice[l[1]]
      if not e then
        e = { price = l[1], others = 0, mine = 0 }
        byPrice[l[1]] = e
      end
      e[field] = e[field] + l[2]
    end
  end
  Add(d.lv, "others") -- foto antiga (sem others) tinha tudo junto: conta como dos outros
  Add(d.mine, "mine")
  local list = {}
  for _, e in pairs(byPrice) do list[#list + 1] = e end
  table.sort(list, function(a, b) return a.price < b.price end)
  local out, cum = {}, 0
  for i = 1, math.min(#list, BOOK_LEVELS) do
    local e = list[i]
    cum = cum + e.others + e.mine
    e.cum = cum
    out[i] = e
  end
  return { levels = out, t = d.t, rate = TrustedRate(id), more = #list > BOOK_LEVELS }
end

-- quando voce vende: valor (ja sem a taxa) e numero de vendas por hora do
-- dia e por dia da semana, pela hora em que achou comprador
local function SalesTiming(key)
  local from = PeriodFrom(key)
  local hours, week = {}, {}
  for h = 0, 23 do hours[h + 1] = { label = string.format("%02dh", h), v = 0, n = 0 } end
  for i, w in ipairs(WEEKDAYS) do week[i] = { label = w, v = 0, n = 0 } end
  local T = Totals(from)
  for _, e in ipairs(DB.ledger) do
    if not e.pre and e.t and e.t >= from and (e.k == "venda" or e.k == "receber") then
      local v = e.k == "venda" and e.v or (T.pendOf[e] and T.pendOf[e].v)
      if v then
        local tt = date("*t", e.t)
        local hb, wb = hours[tt.hour + 1], week[tt.wday]
        hb.v, hb.n = hb.v + v, hb.n + 1
        wb.v, wb.n = wb.v + v, wb.n + 1
      end
    end
  end
  return hours, week
end

-- oportunidades de agora: as linhas da janela principal com lucro e giro
-- medido (sem giro nao da pra por no eixo). { name, id, group, pct, rate,
-- giro (texto), profit (por unidade), profitHour, stale, warn (aviso: pico) }
local function Opportunities()
  local list = {}
  for _, s in ipairs(BuildModel()) do
    local group = OPP_GROUPS[s.key]
    if group then
      for _, row in ipairs(s.rows) do
        if row.pct and row.rate and row.rate > 0 then
          list[#list + 1] = { name = row.name, id = type(row.link) == "number" and row.link or nil,
            group = group, pct = row.pct, rate = row.rate, giro = row.giro, profit = row.profit,
            profitHour = RowProfitHour(row), stale = row.stale, warn = row.warn }
        end
      end
    end
  end
  return list
end

-- as n oportunidades com mais lucro por hora (so as que dao lucro)
local function TopProfitHour(list, n)
  local out = {}
  for _, o in ipairs(list) do
    if o.profitHour and o.profitHour > 0 then out[#out + 1] = o end
  end
  table.sort(out, function(a, b) return a.profitHour > b.profitHour end)
  for i = #out, n + 1, -1 do out[i] = nil end
  return out
end

-- nomes ja achados nesta sessao: o jogo pode nao ter o nome na hora (pede
-- ao servidor) e o historico de preco guarda so as pesquisas mais novas
local nameCache = {}

-- nome de um item pros graficos: o do jogo ou um guardado (rastreados e,
-- com saved, historico de preco e extrato). nil = ninguem sabe ainda: o
-- jogo foi pedir ao servidor e avisa com GET_ITEM_INFO_RECEIVED
local function ChartItemName(id, saved)
  local n = nameCache[id] or ItemName(id) or NAMES[id] or (saved and saved[id])
  nameCache[id] = n
  return n
end

-- nomes guardados no historico de preco e no extrato: { [id] = nome }
local function SavedNames()
  local names = {}
  for _, h in ipairs(DB.history) do
    if h.n then names[h.id] = h.n end
  end
  for _, e in ipairs(DB.ledger) do
    if e.id and e.n then names[e.id] = e.n end
  end
  return names
end

-- itens com preco guardado (o de agora, mesmo antigo, a media de 7 dias ou
-- a foto do livro de ofertas), por nome: { id, name, low = nome em
-- minusculas }. Item sem nome conhecido entra quando o jogo mandar o nome
local function ChartItems()
  local saved, seen, list = SavedNames(), {}, {}
  local function Add(id)
    if seen[id] or type(id) ~= "number" then return end
    seen[id] = true
    local n = ChartItemName(id, saved)
    if n then list[#list + 1] = { id = id, name = n, low = n:lower() } end
  end
  for id in pairs(DB.prices) do Add(id) end
  for id in pairs(DB.market) do Add(id) end
  for id in pairs(DB.depth) do Add(id) end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

-- itens da lista (ChartItems) com o texto no nome, sem diferenca de
-- maiusculas: primeiro os que comecam com ele, depois os que tem uma
-- palavra comecando com ele, depois o resto; por nome dentro de cada
-- grupo. Texto vazio: a lista toda
local function ChartSearch(list, text)
  text = (text or ""):lower()
  if text == "" then return list end
  local found = {}
  for _, it in ipairs(list) do
    local pos = it.low:find(text, 1, true)
    if pos then
      local rank = (pos == 1 and 1) or (it.low:find(" " .. text, 1, true) and 2) or 3
      found[#found + 1] = { it = it, rank = rank }
    end
  end
  table.sort(found, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    return a.it.name < b.it.name
  end)
  for i, f in ipairs(found) do found[i] = f.it end
  return found
end

NS.CHART_PERIODS = PERIODS
NS.ChartPeriod = PeriodOf
NS.ChartPriceFrom = PriceFrom
NS.ChartFlow = Flow
NS.ChartRealized = Realized
NS.ChartItemProfit = ItemProfit
NS.ChartPriceSeries = PriceSeries
NS.ChartBook = Book
NS.ChartSalesTiming = SalesTiming
NS.ChartOpportunities = Opportunities
NS.ChartTopProfitHour = TopProfitHour
NS.ChartItems = ChartItems
NS.ChartItemName = ChartItemName
NS.ChartSearch = ChartSearch
