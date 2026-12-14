-- FlipFacil: ajuda na hora de comprar (aba Comprar do leilao)
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local END, GRAY, Ago, BuyLimits = NS.END, NS.GRAY, NS.Ago, NS.BuyLimits
local DaysToSell, Fee, FmtQty, GetIcon, GetInfo = NS.DaysToSell, NS.Fee, NS.FmtQty, NS.GetIcon, NS.GetInfo
local LastBuy, LastSale, Money, NameOf, Say = NS.LastBuy, NS.LastSale, NS.Money, NS.NameOf, NS.Say
local CreateAHPanel, PlaceUnderAH, Theme = NS.CreateAHPanel, NS.PlaceUnderAH, NS.Theme

---------------------------------------------------------------------------
-- Ajuda na hora de comprar (aba Comprar do leilao)
---------------------------------------------------------------------------
-- Com um item aberto na tela de compra, um painel embaixo do leilao mostra:
--   1: ate quanto pagar por unidade, por uso (BuyLimits), o melhor primeiro
--   2: commodity: quanto custa a quantidade escolhida (media e o anuncio
--      mais caro que ela pega) e quantas unidades estao ate o maximo;
--      item: quantos anuncios estao ate o maximo e o mais barato
--   3: em quantos dias o leilao absorve o que voce vai ter, pelo giro
--   4: sua ultima compra e venda do item (pra nao recomprar caro o que
--      acabou de vender barato)
-- Vermelho = passou do maximo: comprar mais caro que isso nao bate a margem.
-- A tela de compra nao avisa quando a quantidade muda: o painel confere a
-- cada POLL segundos enquanto o leilao esta aberto.
-- /ff compra liga/desliga (DB.ui.buyHelpOff).
local NUM_LINES = 4
local POLL = 0.3
local FULL_REFRESH = 5  -- refaz tudo de vez em quando (precos novos)
local SLOW_DAYS = 3     -- mais dias que isso pra vender: aviso
local RECENT_SALE = 86400
local RED, GREEN, ORANGE = "|cffef5350", "|cff26a69a", "|cffe3b341"

local panel, maxBtn
local driver
local lastSig, sinceFull, errShown = nil, 0, false

-- chama obj:metodo() se existir, sem erro
local function Call(obj, method, ...)
  if type(obj) == "table" and type(obj[method]) == "function" then
    local ok, v = pcall(obj[method], obj, ...)
    if ok then return v end
  end
end

-- tela de compra aberta: frame, itemID, commodity?, itemKey
local function CurrentBuy()
  local AH = AuctionHouseFrame
  if not AH or not AH:IsShown() then return nil end
  local cf = AH.CommoditiesBuyFrame
  if type(cf) == "table" and cf.IsVisible and cf:IsVisible() then
    local bd = cf.BuyDisplay
    local id = Call(cf, "GetItemID") or Call(bd, "GetItemID") or (type(bd) == "table" and bd.itemID) or cf.itemID
    if id then return cf, id, true end
  end
  local itf = AH.ItemBuyFrame
  if type(itf) == "table" and itf.IsVisible and itf:IsVisible() then
    local disp = itf.ItemDisplay
    local key = itf.itemKey or Call(itf, "GetItemKey") or Call(disp, "GetItemKey")
      or (type(disp) == "table" and disp.itemKey)
    if type(key) == "table" and key.itemID then return itf, key.itemID, false, key end
  end
end

-- o leilao manda os anuncios aos poucos: ja chegaram todos? (sem a funcao
-- no cliente: supoe que sim)
local function HasAll(id, commodity, key)
  local CA = C_AuctionHouse
  local fn = commodity and CA.HasFullCommoditySearchResults or (not commodity and CA.HasFullItemSearchResults)
  if not fn then return true end
  local ok, full = pcall(fn, commodity and id or key)
  return not ok or full ~= false
end

local function QuantityOf(cf)
  local bd = cf.BuyDisplay
  local q = Call(bd and bd.QuantityInput, "GetQuantity") or Call(bd, "GetQuantitySelected")
  return (tonumber(q) or 0) > 0 and tonumber(q) or 1
end

-- comprar qty unidades, dos mais baratos pra cima (sem os seus anuncios):
-- quantas tem, total, o preco mais caro que pega, unidades ate maxUnit
local function CommodityCost(id, qty, maxUnit)
  local CA = C_AuctionHouse
  local need, got, total, top, under = qty, 0, 0, nil, 0
  for i = 1, (CA.GetNumCommoditySearchResults and CA.GetNumCommoditySearchResults(id)) or 0 do
    local r = CA.GetCommoditySearchResultInfo(id, i)
    if r and r.unitPrice and r.quantity then
      local avail = r.quantity - (r.numOwnerItems or 0)
      if avail > 0 then
        if maxUnit and r.unitPrice <= maxUnit then under = under + avail end
        if need > 0 then
          local take = math.min(need, avail)
          got, total, need, top = got + take, total + take * r.unitPrice, need - take, r.unitPrice
        end
      end
    end
  end
  return got, total, top, under
end

-- anuncios de um item comum (sem os seus): o mais barato por unidade,
-- quantos anuncios ate maxUnit
local function ItemListings(key, maxUnit)
  local CA = C_AuctionHouse
  local cheapest, under = nil, 0
  for i = 1, (CA.GetNumItemSearchResults and CA.GetNumItemSearchResults(key)) or 0 do
    local r = CA.GetItemSearchResultInfo(key, i)
    local buyout = r and (r.buyoutAmount or r.buyoutPrice)
    if buyout and buyout > 0 and not r.containsOwnerItem then
      local unit = buyout / math.max(1, r.quantity or 1)
      if not cheapest or unit < cheapest then cheapest = unit end
      if maxUnit and unit <= maxUnit then under = under + 1 end
    end
  end
  return cheapest, under
end

-- 1: ate quanto pagar, o melhor uso primeiro
local function LimitsLine(limits)
  local best = limits[1]
  if not best then
    return GRAY .. "Compre ate: sem referencia (a media de 7 dias precisa de preco de 2 dias: pesquise o "
      .. "item em dias diferentes)" .. END
  end
  local parts = { GREEN .. "Compre ate " .. Money(best.upTo) .. "|r pra " .. best.how .. GRAY .. " ("
    .. best.detail .. ")" .. END }
  for i = 2, #limits do
    parts[#parts + 1] = limits[i].how .. ": " .. Money(limits[i].upTo)
  end
  return table.concat(parts, GRAY .. "   |   " .. END)
end

-- 2 (commodity): o que a quantidade escolhida custa
-- full = todos os anuncios ja chegaram (senao as contagens sao "pelo menos")
local function CommodityLine(id, qty, maxUnit, full)
  local got, total, top, under = CommodityCost(id, qty, maxUnit)
  local more = full and "" or "+"
  if got == 0 then return GRAY .. "Ninguem vendendo (alem de voce)" .. END, under end
  local over = maxUnit and top > maxUnit
  local s = (over and RED or "") .. "Comprando " .. got .. ": media " .. Money(total / got) .. ", o mais caro "
    .. Money(top) .. (over and " - PASSOU do maximo|r" or "")
  if got < qty then s = s .. GRAY .. " (so tem " .. got .. " a venda)" .. END end
  if maxUnit then
    s = s .. GRAY .. "   |   " .. END .. (under > 0 and (under .. more .. " un ate o maximo")
      or (RED .. "nada ate o maximo|r"))
  end
  return s, under
end

-- 2 (item): o mais barato e quantos anuncios estao ate o maximo
local function ItemLine(key, maxUnit, full)
  local cheapest, under = ItemListings(key, maxUnit)
  local more = full and "" or "+"
  if not cheapest then return GRAY .. "Ninguem vendendo (alem de voce)" .. END end
  local over = maxUnit and cheapest > maxUnit
  local s = (over and RED or "") .. "Mais barato: " .. Money(cheapest) .. (over and " - acima do maximo|r" or "")
  if maxUnit then s = s .. GRAY .. "   |   " .. END .. under .. more .. (under == 1 and " anuncio" or " anuncios") .. " ate o maximo" end
  return s
end

-- 3: quanto tempo pra vender o que voce vai ter
local function StockLine(id, buying)
  local days, perDay, have = DaysToSell(id, buying)
  if not days then
    return GRAY .. "Giro: ainda sem medida (pesquise o item de novo mais tarde pra saber quanto vende)" .. END
  end
  local s = string.format("Voce tem %d, comprando mais %d: ~%s dias pra vender tudo (vende ~%s/dia)",
    have, buying, FmtQty(math.floor(days * 10 + 0.5) / 10), FmtQty(math.floor(perDay * 10 + 0.5) / 10))
  if days > SLOW_DAYS then return ORANGE .. s .. " - muito pra esse mercado|r" end
  return s
end

-- 4: sua ultima compra e venda; aviso de recompra mais cara
local function HistoryLine(id, unitNow)
  local parts = {}
  local buy, _, bt = LastBuy(id)
  if buy then parts[#parts + 1] = "Sua ultima compra: " .. Money(buy) .. (bt and (" " .. Ago(bt)) or "") end
  local sale, st = LastSale(id)
  if sale then
    local recent = st and time() - st < RECENT_SALE
    local net = sale * (1 - Fee())
    if recent and unitNow and unitNow > net then
      parts[#parts + 1] = ORANGE .. "voce vendeu por " .. Money(sale) .. " " .. Ago(st)
        .. ": recomprando mais caro do que vendeu|r"
    else
      parts[#parts + 1] = "ultima venda: " .. Money(sale) .. (st and (" " .. Ago(st)) or "")
    end
  end
  if #parts == 0 then return GRAY .. "Sem compra nem venda deste item no extrato" .. END end
  return table.concat(parts, GRAY .. "   |   " .. END)
end

local function Update()
  local f, id, commodity, key = CurrentBuy()
  if not DB or DB.ui.buyHelpOff or not f then
    panel:Hide()
    return
  end
  local link = select(2, GetInfo(id))
  local limits = BuyLimits(id, link)
  local maxUnit = limits[1] and limits[1].upTo
  local qty = commodity and QuantityOf(f) or 1
  local full = HasAll(id, commodity, key)

  panel.icon:SetTexture((GetIcon and GetIcon(id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
  panel.title:SetText("|cff2ee6a6FlipFacil|r  -  comprando " .. NameOf(id))
  panel:SetLine(1, LimitsLine(limits))

  local unitNow, under
  if commodity then
    local line
    line, under = CommodityLine(id, qty, maxUnit, full)
    panel:SetLine(2, line)
    local got, total = CommodityCost(id, qty, nil)
    unitNow = got > 0 and total / got or nil
  else
    panel:SetLine(2, ItemLine(key, maxUnit, full))
    unitNow = ItemListings(key, nil)
  end
  panel:SetLine(3, StockLine(id, qty))
  panel:SetLine(4, HistoryLine(id, unitNow))

  -- botao: escolhe a quantidade que cabe ate o maximo (so com a lista
  -- inteira: com parte dela, a conta fica curta)
  if commodity and full and maxUnit and under and under > 0 and under ~= qty then
    maxBtn.frame, maxBtn.qty, maxBtn.maxUnit = f, under, maxUnit
    maxBtn:SetText("Qtd ate o maximo: " .. under)
    maxBtn:Show()
  else
    maxBtn:Hide()
  end
  PlaceUnderAH(panel)
  panel:Show()
end

local function SafeUpdate()
  local ok, err = pcall(Update)
  if not ok then
    panel:Hide()
    if not errShown then
      errShown = true
      Say("|cffef5350a ajuda na hora de comprar falhou:|r " .. tostring(err))
    end
  end
end

-- o que muda a tela: item, quantidade e quantos anuncios tem
local function Signature()
  local f, id, commodity, key = CurrentBuy()
  if not f then return "none" end
  local CA = C_AuctionHouse
  local n
  if commodity then
    n = CA.GetNumCommoditySearchResults and CA.GetNumCommoditySearchResults(id)
  else
    n = CA.GetNumItemSearchResults and CA.GetNumItemSearchResults(key)
  end
  return id .. ":" .. (commodity and QuantityOf(f) or 1) .. ":" .. tostring(n)
end

local function OnTick(elapsed)
  if DB.ui.buyHelpOff then
    if panel:IsShown() then panel:Hide() end
    return
  end
  sinceFull = sinceFull + elapsed
  local sig = Signature()
  if sig ~= lastSig or sinceFull >= FULL_REFRESH then
    lastSig, sinceFull = sig, 0
    SafeUpdate()
  end
end

local function CreatePanel()
  local p = CreateAHPanel("FlipFacilBuyHelper", NUM_LINES)
  panel = p

  -- fechar = desligar (o /ff compra liga de novo)
  Theme.SimpleTip(p.close, "Desligar a ajuda", "Esconde este painel ate voce usar /ff compra de novo.")
  p.close:SetScript("OnClick", function()
    DB.ui.buyHelpOff = true
    p:Hide()
    Say("ajuda na hora de comprar desligada (/ff compra liga de novo).")
  end)

  maxBtn = Theme.Button(p, nil, 150, nil, true)
  maxBtn:SetPoint("RIGHT", p.close, "LEFT", -6, 0)
  maxBtn:SetScript("OnClick", function(self)
    local bd = self.frame and self.frame.BuyDisplay
    if not bd then return end
    if type(bd.SetQuantitySelected) == "function" then
      Call(bd, "SetQuantitySelected", self.qty)
    else
      Call(bd.QuantityInput, "SetQuantity", self.qty)
    end
    lastSig = nil -- confere de novo no proximo tique
  end)
  maxBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Quantidade ate o preco maximo", 1, 0.82, 0)
    GameTooltip:AddLine("Poe " .. (self.qty or 0) .. " na quantidade: todas as unidades a venda ate "
      .. Money(self.maxUnit) .. " cada (o maximo que ainda bate a sua margem de " .. FmtQty(DB.margin or 15)
      .. "%). Voce ainda confirma no botao do leilao.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  maxBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  maxBtn:Hide()

  -- confere a tela enquanto o leilao esta aberto (filho do leilao: para
  -- sozinho quando ele fecha)
  driver = CreateFrame("Frame", nil, AuctionHouseFrame)
  local acc = 0
  driver:SetScript("OnUpdate", function(_, elapsed)
    acc = acc + elapsed
    if acc < POLL then return end
    OnTick(acc)
    acc = 0
  end)
end

-- liga ou desliga (/ff compra): true = ligada agora
local function ToggleBuyHelper()
  DB.ui.buyHelpOff = not DB.ui.buyHelpOff or nil
  lastSig = nil
  return not DB.ui.buyHelpOff
end

local ef = CreateFrame("Frame")
for _, ev in ipairs({ "ADDON_LOADED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED" }) do
  pcall(ef.RegisterEvent, ef, ev)
end
ef:SetScript("OnEvent", function(_, event, a1)
  if event == "AUCTION_HOUSE_CLOSED" then
    -- o painel e filho do leilao: sem isso ele reaparece com o item antigo
    -- ao abrir o leilao de novo
    if panel then panel:Hide() end
    lastSig = nil
    return
  end
  if event == "ADDON_LOADED" and a1 ~= "Blizzard_AuctionHouseUI" then return end
  if panel or not AuctionHouseFrame then return end
  CreatePanel()
end)

NS.ToggleBuyHelper = ToggleBuyHelper
