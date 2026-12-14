-- FlipFacil: giro: estimativa de quanto vende por hora no leilao
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local NAMES, STALE, GetRecipe = NS.NAMES, NS.STALE, NS.GetRecipe

---------------------------------------------------------------------------
-- Giro: estimativa de quanto vende por hora no leilao
---------------------------------------------------------------------------
-- O leilao nao informa o que foi vendido, entao o addon estima: a cada
-- pesquisa de um item ele guarda uma "foto" das listagens mais baratas
-- (preco e quantidade). Na pesquisa seguinte, o que sumiu de baixo pra
-- cima (dos mais baratos, que e por onde quem compra comeca) conta como
-- vendido. Listagem nova nao atrapalha, e leilao caro que expirou ou foi
-- cancelado nao entra na conta. A foto separa os seus anuncios dos outros:
-- o seu nao e preco de mercado nem concorrencia (DipCheck, ajuda de
-- anunciar), mas o que compram dele e venda e conta no giro. O que voce
-- anuncia ou tira sem vender muda a foto anterior na hora (OwnChanged):
-- cancelar pra anunciar de novo nao parece venda.
--   DB.depth[itemID] = { t = quando, lv = { { preco, qtd }, ... } dos outros,
--                        mine = os seus, no mesmo formato (nil = nenhum),
--                        others = true (foto antiga sem isso tinha tudo
--                        junto em lv) }
--   DB.sales[itemID] = { sold = unidades, hours = horas observadas,
--                        n = medicoes, t = ultima medicao }
local DEPTH_LEVELS = 40           -- niveis de preco guardados por foto
local SALES_MIN_GAP = 120         -- foto com menos de 2 min da anterior: espera
local SALES_MAX_GAP = 12 * 3600   -- mais de 12 h entre fotos: nao da pra medir
local SALES_HALF_LIFE = 2 * 86400 -- medicao antiga vale metade a cada 2 dias
local SALES_COLOR = "|cff80c8ff"

-- unidades que sairam do fundo do livro (dos mais baratos pra cima)
local function EatenFromBottom(prev, cur)
  local left = {}
  for _, l in ipairs(cur) do left[l[1]] = (left[l[1]] or 0) + l[2] end
  local sold = 0
  for _, l in ipairs(prev) do
    local remain = left[l[1]] or 0
    if remain >= l[2] then break end -- nivel intacto: os compradores pararam antes
    sold = sold + (l[2] - remain)
    if remain > 0 then break end     -- comido so em parte: para aqui
  end
  return sold
end

-- niveis de preco, do mais barato pro mais caro (junta o mesmo preco)
local function BookLevels(entries)
  table.sort(entries, function(a, b) return a[1] < b[1] end)
  local lv = {}
  for _, e in ipairs(entries) do
    local last = lv[#lv]
    if last and last[1] == e[1] then
      last[2] = last[2] + e[2]
    elseif #lv < DEPTH_LEVELS then
      lv[#lv + 1] = { e[1], e[2] }
    else
      break
    end
  end
  return lv
end

-- listagens de um commodity (minerio, barra, tecido...) ja pesquisado:
-- niveis dos outros vendedores, niveis seus
local function CommodityBook(itemID)
  local AH, entries, own = C_AuctionHouse, {}, {}
  for i = 1, (AH.GetNumCommoditySearchResults and AH.GetNumCommoditySearchResults(itemID)) or 0 do
    local r = AH.GetCommoditySearchResultInfo(itemID, i)
    if r and r.unitPrice and r.quantity and r.quantity > 0 then
      local mine = math.min(r.quantity, r.numOwnerItems or (r.containsOwnerItem and r.quantity) or 0)
      if r.quantity > mine then entries[#entries + 1] = { r.unitPrice, r.quantity - mine } end
      if mine > 0 then own[#own + 1] = { r.unitPrice, mine } end
    end
  end
  return BookLevels(entries), BookLevels(own)
end

-- listagens de um item comum (bolsa, equipamento), preco por unidade:
-- niveis dos outros vendedores, niveis seus
local function ItemBook(itemKey)
  local AH, entries, own = C_AuctionHouse, {}, {}
  for i = 1, (AH.GetNumItemSearchResults and AH.GetNumItemSearchResults(itemKey)) or 0 do
    local r = AH.GetItemSearchResultInfo(itemKey, i)
    local buyout = r and (r.buyoutAmount or r.buyoutPrice)
    local q = (r and r.quantity) or 1
    if buyout and buyout > 0 and q > 0 then
      local list = r.containsOwnerItem and own or entries
      list[#list + 1] = { math.floor(buyout / q + 0.5), q }
    end
  end
  return BookLevels(entries), BookLevels(own)
end

-- itens que o addon acompanha (so deles guarda foto)
local function Tracked(id)
  if NAMES[id] or DB.favs[id] or DB.watch[id] or DB.purchases[id] then return true end
  for key in pairs(DB.favs) do
    local r = GetRecipe(key)
    if r then
      if r.out == id then return true end -- favorito com chave -feitico
      for _, m in ipairs(r.mats) do
        if m.id == id then return true end
      end
    end
  end
  return false
end

-- os dois livros juntos (dos outros + os seus): o giro conta o que compram
-- de todo mundo
local function Merge(a, b)
  if not (b and b[1]) then return a end
  local all = {}
  for _, l in ipairs(a) do all[#all + 1] = l end
  for _, l in ipairs(b) do all[#all + 1] = l end
  return BookLevels(all)
end

-- guarda a foto nova e mede o que vendeu desde a anterior. levels = niveis
-- dos outros, mine = os seus (CommodityBook/ItemBook)
local function RecordDepth(id, levels, mine)
  local now = time()
  local old = DB.depth[id]
  if old then
    local dt = now - old.t
    if dt < SALES_MIN_GAP then return end -- mede contra a foto mais antiga
    if dt <= SALES_MAX_GAP then
      local s = DB.sales[id] or { sold = 0, hours = 0, n = 0, t = now }
      local k = 0.5 ^ ((now - s.t) / SALES_HALF_LIFE)
      s.sold = s.sold * k + EatenFromBottom(Merge(old.lv, old.mine), Merge(levels, mine))
      s.hours = s.hours * k + dt / 3600
      s.n, s.t = s.n + 1, now
      DB.sales[id] = s
    end
  end
  DB.depth[id] = { t = now, lv = levels, mine = (mine and mine[1]) and mine or nil, others = true }
end

-- poe (q > 0) ou tira (q < 0) unidades no nivel do preco
local function AddLevel(lv, price, q)
  for i, l in ipairs(lv) do
    if l[1] == price then
      l[2] = l[2] + q
      if l[2] <= 0 then table.remove(lv, i) end
      return
    end
    if l[1] > price then
      if q > 0 then table.insert(lv, i, { price, q }) end
      return
    end
  end
  if q > 0 then lv[#lv + 1] = { price, q } end
end

-- voce anunciou (q > 0) ou tirou sem vender (q < 0: cancelou, expirou)
-- unidades do item a esse preco por unidade, na hora at. A foto anterior
-- passa a ter a mudanca: senao a proxima medicao contaria o cancelado como
-- venda e nao veria o que compraram do anuncio novo. Foto do mesmo segundo
-- ou de depois ja tem a mudanca; foto antiga (sem others) fica como esta
local function OwnChanged(id, price, q, at)
  local d = id and DB.depth[id]
  if not (d and d.others and price and q and at) or d.t >= at then return end
  d.mine = d.mine or {}
  AddLevel(d.mine, price, q)
  if not d.mine[1] then d.mine = nil end
end

-- vendas por hora estimadas: taxa, horas observadas, medicoes (nil = sem dados)
local function SalesRate(id)
  local s = id and DB.sales[id]
  if not s or s.hours <= 0 then return nil end
  return s.sold / s.hours, s.hours, s.n
end

-- giro com pelo menos 1 h observada (menos que isso e chute): por hora
local function TrustedRate(id)
  local rate, hours = SalesRate(id)
  if rate and rate > 0 and (hours or 0) >= 1 then return rate end
end

-- quantos dias o leilao leva pra absorver qty unidades mais as que voce ja
-- tem (bolsas e banco), pelo giro medido: dias, vendas por dia, quantas tem.
-- nil sem giro confiavel
local GetCount = (C_Item and C_Item.GetItemCount) or GetItemCount
local function DaysToSell(id, qty)
  local rate = TrustedRate(id)
  if not rate then return nil end
  local have = 0
  if GetCount then
    local ok, n = pcall(GetCount, id, true)
    have = (ok and tonumber(n)) or 0
  end
  local perDay = rate * 24
  return (have + (qty or 0)) / perDay, perDay, have
end

-- lote pra anunciar de uma vez: o que o giro vende em LOT_HOURS. Anunciar
-- muito mais que isso so faz voce baixar o preco pra brigar com voce mesmo
-- (e quem vende depois cobre o seu). lote, vendas por dia; nil sem giro
local LOT_HOURS = 12
local function SuggestedLot(id)
  local rate = TrustedRate(id)
  if not rate then return nil end
  return math.max(1, math.ceil(rate * LOT_HOURS)), rate * 24
end

-- Abaixo da media: baixa passageira ou queda do mercado? Pela foto recente
-- (ate STALE) das listagens. Na baixa, poucas unidades estao baratas e o
-- grosso continua perto da media (alguem anunciou barato e vai ser
-- comprado); na queda, ja tem mais unidade barata do que perto da media (o
-- mercado mudou de preco e a media de 7 dias ainda nao acompanhou). Tambem
-- soma o lucro de comprar o que esta a venda ate o limite (upTo) e revender
-- pela media (net = media sem a taxa), do mais barato pra cima, no maximo o
-- que o giro vende em um dia. nil sem foto recente:
--   { cheap = un. ate o limite, near = un. perto da media, drop = queda?,
--     profit = lucro total, units = unidades que entram nele, t = hora da foto }
local NEAR_BAND = 0.10 -- "perto da media": ate 10% acima ou abaixo dela
local function DipCheck(id, med, net, upTo)
  local d = id and DB.depth[id]
  if not d or not d.others or time() - d.t > STALE then return nil end
  local rate = TrustedRate(id)
  local cap = rate and math.max(1, math.floor(rate * 24))
  local r = { cheap = 0, near = 0, profit = 0, units = 0, t = d.t }
  for _, l in ipairs(d.lv) do
    local p, q = l[1], l[2]
    if p <= upTo then
      r.cheap = r.cheap + q
      local take = cap and math.min(q, cap - r.units) or q
      if take > 0 then r.profit, r.units = r.profit + (net - p) * take, r.units + take end
    end
    if p >= med * (1 - NEAR_BAND) and p <= med * (1 + NEAR_BAND) then r.near = r.near + q end
  end
  r.drop = r.cheap > r.near
  return r
end

-- unidades dos outros vendedores na frente de quem anuncia a esse preco: as
-- mais baratas e as do mesmo preco (anunciadas antes). levels = CommodityBook
local function UnitsAhead(levels, price)
  local n = 0
  for _, l in ipairs(levels or {}) do
    if l[1] > price then break end
    n = n + l[2]
  end
  return n
end

-- onde anunciar um commodity sem brigar a toa: os lotes mais baratos que o
-- giro leva em ate AHEAD_MIN minutos vao sumir de qualquer jeito, entao o
-- preco fica um passo abaixo do primeiro lote que demora mais que isso.
-- levels = anuncios dos outros (CommodityBook), do mais barato pro mais caro.
-- { price, ahead = unidades na frente, mins = minutos pra elas sumirem,
-- rate = vendas/h }; nil sem giro confiavel ou quando o primeiro lote ja e
-- grande (ai vale o normal: um passo abaixo do mais barato)
local AHEAD_MIN = 30
local function BehindQuickLots(id, levels, step)
  local rate = TrustedRate(id)
  if not rate or not levels or not levels[1] then return nil end
  local quick = rate * AHEAD_MIN / 60
  local ahead = 0
  for _, l in ipairs(levels) do
    if ahead + l[2] > quick then
      local price = math.floor((l[1] - 1) / step) * step
      if ahead == 0 or price < levels[1][1] then return nil end
      local front = UnitsAhead(levels, price)
      return { price = price, ahead = front, mins = front / rate * 60, rate = rate }
    end
    ahead = ahead + l[2]
  end
end

-- "35/h", "4.5/h", "12/dia"; cinza com "~" enquanto tem menos de 1 h observada
local function SalesText(rate, hours)
  if not rate then return "" end
  local txt
  if rate >= 10 then txt = string.format("%.0f/h", rate)
  elseif rate >= 1 then txt = string.format("%.1f/h", rate)
  elseif rate * 24 >= 10 then txt = string.format("%.0f/dia", rate * 24)
  elseif rate > 0 then txt = string.format("%.1f/dia", rate * 24)
  else txt = "0/h" end
  if (hours or 0) < 1 then return "|cff8b949e~" .. txt .. "|r" end
  return SALES_COLOR .. txt .. "|r"
end

local function FmtHours(h)
  if h < 1 then return math.floor(h * 60 + 0.5) .. " min" end
  return string.format("%.1f h", h)
end

-- linha "vende no leilao" dos tooltips; retorna a taxa (ou nil)
local function AddSalesLine(tt, id)
  local rate, hours, n = SalesRate(id)
  if rate then
    tt:AddDoubleLine("Vende no leilao (estimativa):", SalesText(rate, hours) .. "|cff8b949e  ("
      .. FmtHours(hours) .. ", " .. n .. (n == 1 and " medicao" or " medicoes") .. ")|r", 1, 0.82, 0, 1, 1, 1)
  elseif id and DB.depth[id] then
    tt:AddLine("Vendas/h: pesquise de novo mais tarde pra medir", 0.6, 0.6, 0.6)
  end
  return rate
end

NS.CommodityBook = CommodityBook
NS.ItemBook = ItemBook
NS.Tracked = Tracked
NS.RecordDepth = RecordDepth
NS.OwnChanged = OwnChanged
NS.SalesRate = SalesRate
NS.TrustedRate = TrustedRate
NS.DaysToSell = DaysToSell
NS.SuggestedLot = SuggestedLot
NS.LOT_HOURS = LOT_HOURS
NS.DipCheck = DipCheck
NS.UnitsAhead = UnitsAhead
NS.BehindQuickLots = BehindQuickLots
NS.AHEAD_MIN = AHEAD_MIN
NS.SalesText = SalesText
NS.AddSalesLine = AddSalesLine
