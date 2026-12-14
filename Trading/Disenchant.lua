-- FlipFacil: desencanto: valor de um item e itens do leilao que valem mais desencantados
local ADDON_NAME, NS = ...
local DE, ID, NAMES, Fee, GetIlvl, GetInfo = NS.DE, NS.ID, NS.NAMES, NS.Fee, NS.GetIlvl, NS.GetInfo
local MaxBuy, Price, STALE = NS.MaxBuy, NS.Price, NS.STALE
local DB
NS.OnDBReady(function(db) DB = db end)

---------------------------------------------------------------------------
-- Desencanto
---------------------------------------------------------------------------
local CLASS_WEAPON, CLASS_ARMOR = 2, 4
-- varinha (wand): neste servidor nao desencanta
local SUBCLASS_WAND = (Enum and Enum.ItemWeaponSubclass and Enum.ItemWeaponSubclass.Wand) or 19

-- o item desencanta? true/false; nil = o jogo ainda nao mandou a
-- informacao do item. So equipamento verde ou azul, menos varinha
local function CanDisenchant(link)
  local _, _, quality, _, _, _, _, _, _, _, _, classID, subclassID = GetInfo(link)
  if not quality then return nil end
  if quality ~= 2 and quality ~= 3 then return false end
  if classID == CLASS_WEAPON then return subclassID ~= SUBCLASS_WAND end
  return classID == CLASS_ARMOR
end

-- retorna valor medio (ja sem taxa) ou nil, lista de itens sem preco
local function DisenchantValue(link)
  if not CanDisenchant(link) then return end
  local _, _, quality, ilvl, _, _, _, _, _, _, _, classID = GetInfo(link)
  local detailed = GetIlvl and GetIlvl(link)
  ilvl = detailed or ilvl
  if not ilvl or ilvl < 5 then return end

  local row
  for _, r in ipairs(DE) do
    if ilvl >= r[1] and ilvl <= r[2] then row = r break end
  end
  if not row then row = DE[#DE] end

  local missing, anyStale = {}, false
  local function P(id)
    local p, stale = Price(id)
    if not p then missing[#missing + 1] = NAMES[id] or tostring(id) return 0 end
    if stale then anyStale = true end
    return p
  end

  local value
  if quality == 2 then
    local wd, we = 0.75, 0.20          -- armadura: mais po
    if classID == CLASS_WEAPON then wd, we = 0.20, 0.75 end -- arma: mais essencia
    value = wd * row[4] * P(row[3]) + we * row[6] * P(row[5])
    if row[7] then value = value + 0.05 * P(row[7]) end
  else
    value = P(row[7] or ID.SGlim)
  end
  if #missing > 0 then return nil, missing, ilvl end
  return value * (1 - Fee()), nil, ilvl, anyStale
end

-- itens com preco no leilao que valem mais desencantados: comprar ate o
-- valor do desencanto / (1 + margem) bate a margem. So preco das ultimas
-- DEAL_MAX_AGE (o item barato some rapido). Lista do maior lucro % pro menor:
--   { id, price, de, profit, pct, upTo, t, stale }
local DEAL_MAX_AGE = 24 * 3600
local DEAL_CACHE = 10 -- a janela atualiza a cada resultado do leilao: refaz no maximo a cada 10s
local notDE = {} -- itemID que nunca desencanta (cinza, branco, varinha, nao e equipamento)
local cached, cachedAt, cachedKey

local function DisenchantDeals()
  local now = time()
  local key = (DB.margin or 15) .. ":" .. (DB.fee or 0)
  if cached and now - cachedAt < DEAL_CACHE and key == cachedKey then return cached end
  local deals = {}
  for id, e in pairs(DB.prices) do
    if not notDE[id] and e.p and e.p > 0 and now - (e.t or 0) <= DEAL_MAX_AGE then
      local can = CanDisenchant(id)
      if can == false then
        notDE[id] = true
      elseif can then
        local de = DisenchantValue(id)
        local upTo = de and MaxBuy(de)
        if upTo and e.p <= upTo then
          local profit = de - e.p
          deals[#deals + 1] = { id = id, price = e.p, de = de, profit = profit, pct = profit / e.p * 100,
            upTo = upTo, t = e.t, stale = now - e.t > STALE }
        end
      end
    end
  end
  table.sort(deals, function(a, b) return a.pct > b.pct end)
  cached, cachedAt, cachedKey = deals, now, key
  return deals
end

NS.CanDisenchant = CanDisenchant
NS.DisenchantValue = DisenchantValue
NS.DisenchantDeals = DisenchantDeals
