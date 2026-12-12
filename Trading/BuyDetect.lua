-- FlipFacil: deteccao automatica de compra de commodities
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local LedgerAdd, ItemName, Money, NAMES = NS.LedgerAdd, NS.ItemName, NS.Money, NS.NAMES
local RegisterPurchase, Say, TargetSell = NS.RegisterPurchase, NS.Say, NS.TargetSell

---------------------------------------------------------------------------
-- Deteccao automatica de compra
---------------------------------------------------------------------------
-- Itens empilhaveis (po/essencia/farpa/tecido) sao "commodities" na AH
-- nova: o jogo chama StartCommoditiesPurchase antes de confirmar. A gente
-- anota preco e quantidade ali, e grava quando a compra realmente completa
-- (evento COMMODITY_PURCHASE_SUCCEEDED). Se cancelar/falhar, descarta.
local pendingBuy

if C_AuctionHouse and C_AuctionHouse.StartCommoditiesPurchase then
  pcall(hooksecurefunc, C_AuctionHouse, "StartCommoditiesPurchase", function(itemID, quantity)
    if not itemID or not quantity or quantity <= 0 then return end
    -- preco do lote mais barato; o jogo manda o preco final (somando os
    -- lotes) no COMMODITY_PRICE_UPDATED, antes de voce confirmar
    local info = C_AuctionHouse.GetCommoditySearchResultInfo and C_AuctionHouse.GetCommoditySearchResultInfo(itemID, 1)
    pendingBuy = { id = itemID, qty = quantity, unit = info and info.unitPrice }
  end)
end

-- preco final da compra (unitario, total), somando todos os lotes
local function OnPriceUpdated(_, total)
  if pendingBuy and total and total > 0 then
    pendingBuy.total = total
    pendingBuy.unit = math.floor(total / pendingBuy.qty + 0.5)
  end
end

-- grava em Minhas compras e no extrato
local function OnPurchaseSucceeded()
  local b = pendingBuy
  pendingBuy = nil
  if not (b and b.unit) then return end
  local name = ItemName(b.id) or NAMES[b.id]
  local total = b.total or b.unit * b.qty
  local p = RegisterPurchase(b.id, name, b.unit, b.qty)
  LedgerAdd({ k = "compra", id = b.id, n = name, q = b.qty, v = total })
  Say(string.format("compra detectada: %s x%d por %s  ->  venda minima %s",
    name or tostring(b.id), b.qty, Money(total), Money(TargetSell(p.unit))))
end

local HANDLERS = {
  COMMODITY_PRICE_UPDATED = OnPriceUpdated,
  COMMODITY_PURCHASE_SUCCEEDED = OnPurchaseSucceeded,
  COMMODITY_PURCHASE_FAILED = function() pendingBuy = nil end,
}

local f = CreateFrame("Frame")
for ev in pairs(HANDLERS) do pcall(f.RegisterEvent, f, ev) end
f:SetScript("OnEvent", function(_, event, ...)
  if not DB then return end
  HANDLERS[event](...)
  NS.QueueRefresh()
end)
