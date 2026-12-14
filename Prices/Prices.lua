-- FlipFacil: precos do leilao: guarda, consulta e media de 7 dias
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local NAMES, STALE, Fee, ItemName, Money = NS.NAMES, NS.STALE, NS.Fee, NS.ItemName, NS.Money
local MaxBuy = NS.MaxBuy

-- retorna preco, antigo(bool), quando foi visto (timestamp)
local function Price(id)
  if not DB or not id then return end
  local e = DB.prices[id]
  if not e then
    -- reserva: preco guardado pelo nome (se o ID no servidor for outro)
    local n = NAMES[id] or ItemName(id)
    if n then e = DB.byName[n] end
  end
  if e then return e.p, (time() - e.t) > STALE, e.t end
  -- reserva: Auctionator, se estiver instalado
  if Auctionator and Auctionator.API and Auctionator.API.v1
     and Auctionator.API.v1.GetAuctionPriceByItemID then
    local ok, p = pcall(Auctionator.API.v1.GetAuctionPriceByItemID, ADDON_NAME, id)
    if ok and p and p > 0 then return p, true end
  end
end

-- Media de mercado: o preco de agora e so o menor anuncio da ultima busca
-- (um anuncio barato sozinho muda tudo). Por isso o addon tambem guarda um
-- resumo por dia de cada item: soma e quantidade das observacoes dos
-- ultimos 7 dias. Uma observacao = o menor preco de uma busca; buscas do
-- mesmo item a menos de 30 min uma da outra contam como uma so (vale a mais
-- recente), pra uma tarde de muitas pesquisas nao pesar mais que um dia.
--   DB.market[itemID] = { t = quando comecou a observacao atual, v = valor
--     dela, d = dia dela, days = { [dia] = { s = soma, n = observacoes } } }
-- (dia = dias desde 1970, em UTC)
local SavePrice, Market

local HIST_CAP = 5000
local HIST_TRIM = 500 -- corta em lote: tirar 1 do comeco a cada preco novo
                      -- move a lista inteira (travava na pesquisa)
local MARKET_DAYS = 7
local MARKET_GAP = 30 * 60
-- preco de agora 20% ou mais acima da media de 7 dias = pico (alguem
-- comprou o barato todo; quando os vendedores voltam, o preco cai)
local SPIKE = 0.20
local pruned = false

local function Day(t) return math.floor(t / 86400) end

-- uma vez por sessao: tira dia velho e item sem preco nos ultimos 7 dias
local function PruneMarket(today)
  pruned = true
  for id, M in pairs(DB.market) do
    local keep = false
    for d in pairs(M.days or {}) do
      if today - d < MARKET_DAYS then keep = true else M.days[d] = nil end
    end
    if not keep then DB.market[id] = nil end
  end
end

local function Observe(id, price, now)
  local today = Day(now)
  if not pruned then PruneMarket(today) end
  local M = DB.market[id]
  if not M then
    M = { days = {} }
    DB.market[id] = M
  end
  local b = M.days[today]
  if b and M.d == today and M.t and now - M.t < MARKET_GAP then
    b.s = b.s - (M.v or price) + price -- mesma observacao: fica o preco novo
  else
    if not b then
      b = { s = 0, n = 0 }
      M.days[today] = b
      for d in pairs(M.days) do
        if today - d >= MARKET_DAYS then M.days[d] = nil end
      end
    end
    b.s, b.n = b.s + price, b.n + 1
    M.t, M.d = now, today
  end
  M.v = price
end

function SavePrice(id, price)
  if not DB or not id or not price or price <= 0 then return end
  local now = time()
  local e = DB.prices[id]
  -- na mesma busca (ultimos 5s) guarda o menor preco
  if e and (now - e.t) <= 5 and e.p <= price then return end
  DB.prices[id] = { p = price, t = now }
  local n = ItemName(id)
  if n then DB.byName[n] = { p = price, t = now } end

  local h = DB.history
  h[#h + 1] = { id = id, n = n, p = price, t = now }
  if #h > HIST_CAP + HIST_TRIM then
    local keep = {}
    for i = #h - HIST_CAP + 1, #h do keep[#keep + 1] = h[i] end
    DB.history = keep
  end
  if DB.market then Observe(id, price, now) end
end

-- media de mercado de um item (nil se nunca viu preco nos ultimos 7 dias):
--   med   = mediana das medias de cada dia (um dia estranho, de alguem
--           despejando barato, nao puxa a media)
--   days  = dias com preco; obs = observacoes
--   cur   = menor preco agora; stale = com mais de 1 hora
--   diff  = cur / med - 1 (-0.2 = 20% abaixo da media)
--   upTo  = compre ate: o maximo a pagar pra revender pela media com a margem
--   flip  = { profit, pct, upTo, book } quando comprar agora e revender pela
--           media da a margem (precisa de preco de 2 dias ou mais e preco
--           fresco) e nao e queda do mercado. book = DipCheck (Market/Sales):
--           unidades baratas, perto da media e lucro total; nil sem foto
--           recente das listagens (nao deu pra conferir)
--   drop  = o mesmo, quando a foto mostra queda: mais unidade barata do que
--           perto da media. Nao e oportunidade: a media e que esta atrasada
--   spike = true quando o preco de agora (fresco, com 2 dias ou mais de
--           media) esta 20% ou mais acima da media: pico. Lucro que depende
--           de vender por esse preco pode sumir
--   text  = "agora 20% abaixo  25s (3 dias)", pro lado direito dos tooltips
function Market(id)
  local M = DB and DB.market and id and DB.market[id]
  if not M or not M.days then return nil end
  local today = Day(time())
  local vals, obs = {}, 0
  for d, b in pairs(M.days) do
    if today - d < MARKET_DAYS and (b.n or 0) > 0 then
      vals[#vals + 1] = b.s / b.n
      obs = obs + b.n
    end
  end
  local k = #vals
  if k == 0 then return nil end
  table.sort(vals)
  local med = (k % 2 == 1) and vals[(k + 1) / 2] or (vals[k / 2] + vals[k / 2 + 1]) / 2
  -- upTo: o maximo a pagar pra revender pela media com a margem (vale
  -- mesmo sem oportunidade agora; os graficos mostram como linha)
  local mk = { med = med, days = k, obs = obs, upTo = MaxBuy(med * (1 - Fee())) }
  local cur, stale = Price(id)
  local cmp = ""
  if cur and cur > 0 then
    mk.cur, mk.stale, mk.diff = cur, stale, cur / med - 1
    mk.spike = (k >= 2 and not stale and mk.diff >= SPIKE) or nil
    local net = med * (1 - Fee())
    local profit = net - cur
    local pct = profit / cur * 100
    local margin = DB.margin or 15
    if k >= 2 and not stale and pct >= margin then
      local f = { profit = profit, pct = pct, upTo = mk.upTo }
      f.book = NS.DipCheck(id, med, net, f.upTo) -- Market/Sales.lua carrega depois: so na hora de usar
      if f.book and f.book.drop then mk.drop = f else mk.flip = f end
    end
    if mk.drop then
      cmp = string.format("|cffe3b341caiu: agora %.0f%% abaixo|r  ", math.abs(mk.diff) * 100)
    elseif math.abs(mk.diff) >= 0.005 then
      cmp = string.format(mk.diff < 0 and "|cff26a69aagora %.0f%% abaixo|r  " or "|cffe3b341agora %.0f%% acima|r  ",
        math.abs(mk.diff) * 100)
    end
  end
  mk.text = cmp .. Money(med) .. " |cff8b949e(" .. k .. (k == 1 and " dia" or " dias") .. ")|r"
  return mk
end

-- preco so pelo nome (reserva pra itens de receita cujo ID nao bateu)
local function PriceByName(name)
  if not DB then return end
  local e = DB.byName[name]
  if e then return e.p, (time() - e.t) > STALE, e.t end
end

NS.Price = Price
NS.SavePrice = SavePrice
NS.Market = Market
NS.PriceByName = PriceByName
