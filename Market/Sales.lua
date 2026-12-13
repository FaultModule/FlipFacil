-- FlipFacil: giro: estimativa de quanto vende por hora no leilao
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local NAMES, GetRecipe = NS.NAMES, NS.GetRecipe

---------------------------------------------------------------------------
-- Giro: estimativa de quanto vende por hora no leilao
---------------------------------------------------------------------------
-- O leilao nao informa o que foi vendido, entao o addon estima: a cada
-- pesquisa de um item ele guarda uma "foto" das listagens mais baratas
-- (preco e quantidade). Na pesquisa seguinte, o que sumiu de baixo pra
-- cima (dos mais baratos, que e por onde quem compra comeca) conta como
-- vendido. Listagem nova nao atrapalha, e leilao caro que expirou ou foi
-- cancelado nao entra na conta.
--   DB.depth[itemID] = { t = quando, lv = { { preco, qtd }, ... } }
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

-- listagens de um commodity (minerio, barra, tecido...) ja pesquisado
local function CommodityBook(itemID)
  local AH, entries = C_AuctionHouse, {}
  for i = 1, (AH.GetNumCommoditySearchResults and AH.GetNumCommoditySearchResults(itemID)) or 0 do
    local r = AH.GetCommoditySearchResultInfo(itemID, i)
    if r and r.unitPrice and r.quantity and r.quantity > 0 then
      entries[#entries + 1] = { r.unitPrice, r.quantity }
    end
  end
  return BookLevels(entries)
end

-- listagens de um item comum (bolsa, equipamento): preco por unidade
local function ItemBook(itemKey)
  local AH, entries = C_AuctionHouse, {}
  for i = 1, (AH.GetNumItemSearchResults and AH.GetNumItemSearchResults(itemKey)) or 0 do
    local r = AH.GetItemSearchResultInfo(itemKey, i)
    local buyout = r and (r.buyoutAmount or r.buyoutPrice)
    local q = (r and r.quantity) or 1
    if buyout and buyout > 0 and q > 0 then
      entries[#entries + 1] = { math.floor(buyout / q + 0.5), q }
    end
  end
  return BookLevels(entries)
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

-- guarda a foto nova e mede o que vendeu desde a anterior
local function RecordDepth(id, levels)
  local now = time()
  local old = DB.depth[id]
  if old then
    local dt = now - old.t
    if dt < SALES_MIN_GAP then return end -- mede contra a foto mais antiga
    if dt <= SALES_MAX_GAP then
      local s = DB.sales[id] or { sold = 0, hours = 0, n = 0, t = now }
      local k = 0.5 ^ ((now - s.t) / SALES_HALF_LIFE)
      s.sold = s.sold * k + EatenFromBottom(old.lv, levels)
      s.hours = s.hours * k + dt / 3600
      s.n, s.t = s.n + 1, now
      DB.sales[id] = s
    end
  end
  DB.depth[id] = { t = now, lv = levels }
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

-- "35/h", "4.5/h", "12/dia"; cinza com "~" enquanto tem menos de 1 h observada
local function SalesText(rate, hours)
  if not rate then return "" end
  local txt
  if rate >= 10 then txt = string.format("%.0f/h", rate)
  elseif rate >= 1 then txt = string.format("%.1f/h", rate)
  elseif rate * 24 >= 10 then txt = string.format("%.0f/dia", rate * 24)
  elseif rate > 0 then txt = string.format("%.1f/dia", rate * 24)
  else txt = "0/h" end
  if (hours or 0) < 1 then return "|cff888888~" .. txt .. "|r" end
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
    tt:AddDoubleLine("Vende no leilao (estimativa):", SalesText(rate, hours) .. "|cff888888  ("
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
NS.SalesRate = SalesRate
NS.DaysToSell = DaysToSell
NS.SuggestedLot = SuggestedLot
NS.LOT_HOURS = LOT_HOURS
NS.SalesText = SalesText
NS.AddSalesLine = AddSalesLine
