-- FlipFacil: precos dos vendedores (NPC)
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)

---------------------------------------------------------------------------
-- Precos do vendedor (NPC)
---------------------------------------------------------------------------
-- Ao abrir qualquer vendedor, guarda o preco de tudo que ele vende. Assim
-- material de NPC (linha, tinta, frasco, fluxo...) entra no custo das
-- receitas mesmo sem ninguem vendendo no leilao.
local function SaveVendorPrices()
  if not DB or not GetMerchantNumItems or not GetMerchantItemLink then return end
  for i = 1, GetMerchantNumItems() or 0 do
    local link = GetMerchantItemLink(i)
    local id = link and tonumber(link:match("item:(%d+)"))
    local price, stack, extended
    if GetMerchantItemInfo then
      local _
      _, _, price, stack, _, _, _, extended = GetMerchantItemInfo(i)
    elseif C_MerchantFrame and C_MerchantFrame.GetItemInfo then
      local info = C_MerchantFrame.GetItemInfo(i)
      if info then price, stack, extended = info.price, info.stackCount, info.hasExtendedCost end
    end
    -- ignora item pago com token/moeda especial
    if id and price and price > 0 and not extended then
      DB.vendor[id] = price / math.max(1, stack or 1)
    end
  end
end

NS.SaveVendorPrices = SaveVendorPrices
