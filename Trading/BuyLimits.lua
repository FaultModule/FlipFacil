-- FlipFacil: preco maximo de compra: ate quanto pagar, pelo que voce vai fazer com o item
local ADDON_NAME, NS = ...
local BOLTS, ESS_PAIR, NAMES = NS.BOLTS, NS.ESS_PAIR, NS.NAMES
local DisenchantValue, Fee, Market, Money, Price = NS.DisenchantValue, NS.Fee, NS.Market, NS.Money, NS.Price
local MaxBuy = NS.MaxBuy

---------------------------------------------------------------------------
-- Preco maximo de compra
---------------------------------------------------------------------------
-- O mesmo item vale mais ou menos conforme o uso: revender, virar Bolt,
-- desencantar, converter essencia. Pra cada uso, o maximo e o que volta por
-- unidade (ja sem a taxa) dividido por 1 + margem (MaxBuy): comprando ate
-- ele, o lucro bate a margem (DB.margin).

-- ate quanto pagar por unidade, por uso, do maior pro menor:
--   { { how = "revender", upTo = cobre, detail = "pela media de 7 dias" }, ... }
-- lista vazia = nenhum uso com preco conhecido
local function BuyLimits(id, link)
  local fee = Fee()
  local L = {}
  local function Add(how, net, detail)
    if net and net > 0 then L[#L + 1] = { how = how, upTo = MaxBuy(net), detail = detail } end
  end

  -- media de 2 dias ou mais (com 1 dia so, a "media" e o preco de hoje)
  local mk = Market(id)
  if mk and mk.days >= 2 then Add("revender", mk.med * (1 - fee), "pela media de " .. mk.days .. " dias") end

  for _, b in ipairs(BOLTS) do
    local bolt = b[2] == id and Price(b[3])
    if bolt then
      Add("fazer Bolt", bolt * (1 - fee) / b[4], b[4] .. " por " .. NAMES[b[3]] .. " a " .. Money(bolt))
    end
  end

  local de = DisenchantValue(link or id) -- ja sem a taxa
  if de then Add("desencantar", de, "valor medio do que sai") end

  local pair = ESS_PAIR[id]
  local other = pair and Price(pair.other)
  if other then
    if pair.kind == "lesser" then
      Add("juntar 3 em Greater", other * (1 - fee) / 3, "Greater a " .. Money(other))
    else
      Add("quebrar em 3 Lesser", 3 * other * (1 - fee), "Lesser a " .. Money(other))
    end
  end

  table.sort(L, function(a, b) return a.upTo > b.upTo end)
  return L
end

NS.BuyLimits = BuyLimits
