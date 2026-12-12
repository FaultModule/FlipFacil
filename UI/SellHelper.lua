-- FlipFacil: ajuda na hora de anunciar (aba Vender do leilao)
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local END, GRAY, After, DisenchantValue, Fee = NS.END, NS.GRAY, NS.After, NS.DisenchantValue, NS.Fee
local FmtQty, GetIcon, GetInfo, GetRecipe = NS.FmtQty, NS.GetIcon, NS.GetInfo, NS.GetRecipe
local Market, MatCost, Money, NameOf = NS.Market, NS.MatCost, NS.Money, NS.NameOf
local SalesRate, SalesText, Say, StockCost = NS.SalesRate, NS.SalesText, NS.Say, NS.StockCost
local Ago, LastBuy, TargetSell, Theme = NS.Ago, NS.LastBuy, NS.TargetSell, NS.Theme

---------------------------------------------------------------------------
-- Ajuda na hora de anunciar (aba Vender do leilao)
---------------------------------------------------------------------------
-- Com um item na tela de venda, um painel embaixo do leilao mostra o menor
-- anuncio de outro vendedor (e o seu, se tiver), a media de 7 dias, quanto
-- o item te custou (extrato, Minhas compras ou o custo de fazer hoje), a
-- partir de quanto da lucro, o preco da margem, quanto o NPC paga e quanto
-- voce ganha (ou perde) no preco digitado, pelo seu custo e pela ultima
-- compra do item. O botao "Usar" poe o preco
-- sugerido: um pouco abaixo do menor anuncio de outro vendedor, se ainda da
-- lucro (veja Suggest), e nunca abaixo do que o NPC paga.
-- Ganchos: UpdatePostState das telas de venda (o jogo chama a cada mudanca
-- de item, preco ou quantidade; o Zygor do Forever usa o mesmo).
-- /ff venda liga/desliga (DB.ui.sellHelpOff).
local RefreshSellHelper -- usada pelo /ff venda

local panel, icon, title, useBtn
local lines = {}
local hooked, pending, errShown = false, false, false
local costCache = {} -- itemID -> { custo, de onde, unidades, quando }: nao muda enquanto voce digita

local function ItemOf(loc)
  if type(loc) ~= "table" or not (C_Item and C_Item.GetItemID) then return nil end
  local ok, id = pcall(C_Item.GetItemID, loc)
  return ok and id or nil
end

-- tela de venda aberta com um item: frame, local do item, commodity?
local function CurrentSell()
  local AH = AuctionHouseFrame
  if not AH or not AH:IsShown() then return nil end
  for _, sf in ipairs({ AH.CommoditiesSellFrame, AH.ItemSellFrame }) do
    if type(sf) == "table" and sf.IsVisible and sf:IsVisible() then
      local disp = sf.ItemDisplay
      local loc = disp and disp.GetItemLocation and disp:GetItemLocation()
      if not loc and sf.GetItem then loc = sf:GetItem() end
      if ItemOf(loc) then return sf, loc, sf == AH.CommoditiesSellFrame end
    end
  end
end

-- menor preco por unidade de outro vendedor e o seu menor, pelo resultado
-- da busca que a propria tela de venda faz ao receber o item (equipamento:
-- a chave da lista que ela mostra, que pode trazer o nivel do item)
local function Competition(sf, id, loc, commodity)
  local CA = C_AuctionHouse
  local other, own
  if not CA then return nil end
  if commodity then
    for i = 1, (CA.GetNumCommoditySearchResults and CA.GetNumCommoditySearchResults(id)) or 0 do
      local r = CA.GetCommoditySearchResultInfo(id, i)
      if r and r.unitPrice and r.unitPrice > 0 then
        local mine = r.numOwnerItems or (r.containsOwnerItem and r.quantity) or 0
        if mine > 0 and (not own or r.unitPrice < own) then own = r.unitPrice end
        if (r.quantity or 0) > mine and (not other or r.unitPrice < other) then other = r.unitPrice end
      end
    end
  elseif CA.GetNumItemSearchResults then
    local key = sf.listDisplayedItemKey
    if type(key) ~= "table" or key.itemID ~= id then
      local ok, k = pcall(CA.GetItemKeyFromItem, loc)
      key = ok and k or nil
    end
    for i = 1, (key and CA.GetNumItemSearchResults(key)) or 0 do
      local r = CA.GetItemSearchResultInfo(key, i)
      local buyout = r and (r.buyoutAmount or r.buyoutPrice)
      if buyout and buyout > 0 then
        local unit = math.floor(buyout / math.max(1, r.quantity or 1) + 0.5)
        if r.containsOwnerItem then
          if not own or unit < own then own = unit end
        elseif not other or unit < other then
          other = unit
        end
      end
    end
  end
  return other, own
end

-- quanto cada unidade te custou: o extrato (comprou ou fabricou e ainda nao
-- vendeu), Minhas compras ou, se e produto de receita, o custo de fazer
-- hoje (com a conta em cadeia). custo, de onde, unidades
local function CostOf(id)
  local c = costCache[id]
  if c and GetTime() - c[4] < 10 then return c[1], c[2], c[3] end
  local unit, q = StockCost(id)
  local how = unit and "extrato"
  if not unit then
    local p = DB.purchases[id]
    if p and p.unit and p.unit > 0 then
      unit, how, q = p.unit, "compras", p.qty
    else
      local r = GetRecipe(id)
      if r and r.mats and #r.mats > 0 then
        local cost = 0
        for _, m in ipairs(r.mats) do
          local u = MatCost(m, r)
          if not u then cost = nil break end
          cost = cost + u * m.q
        end
        if cost and cost > 0 then unit, how = cost / ((r.made and r.made > 0) and r.made or 1), "fazer" end
      end
    end
  end
  costCache[id] = { unit, how, q, GetTime() }
  return unit, how, q
end

-- de quanto em quanto o preco anda: sem a caixinha de cobre (leilao novo
-- esconde), so prata inteira
local function PriceStep(sf)
  local mif = sf.PriceInput and sf.PriceInput.MoneyInputFrame
  local cb = mif and mif.CopperBox
  if type(cb) == "table" and cb.IsShown and cb:IsShown() then return 1 end
  return 100
end

-- quanto o vendedor (NPC) paga por 1 unidade; nil = nao compra
local function NpcSell(id, link)
  local ok, v = pcall(function() return select(11, GetInfo(link or id)) end)
  v = ok and tonumber(v)
  if v and v > 0 then return v end
end

-- o menor preco (no passo) em que o leilao, ja sem a taxa, paga mais que o NPC
local function NpcFloor(npc, fee, step)
  if not npc or fee >= 1 then return nil end
  return math.floor(npc / (1 - fee) / step) * step + step
end

-- preco sugerido e o porque. O alvo e vender: igual ao seu anuncio, se ele
-- ja e o mais barato; senao um passo abaixo do menor de outro vendedor; sem
-- ninguem vendendo, a media de 7 dias. Com o seu custo:
--   * da lucro, mesmo abaixo da margem: segue o mercado (o porque mostra o
--     lucro e a margem). A margem e meta, nao trava: subir acima do menor
--     anuncio so faz o item nao vender
--   * da prejuizo: sobe pro seu minimo (custo + margem), que so vende se o
--     mercado subir
-- E nunca num preco que rende menos que vender pro NPC
local function Suggest(other, own, mk, cost, minSell, npcFloor, step, fee)
  local s, why
  if own and (not other or own <= other) then
    s, why = own, "igual ao seu anuncio, que ja e o mais barato"
  elseif other then
    s, why = math.floor((other - 1) / step) * step, (step == 1 and "1c" or "1s") .. " abaixo do menor anuncio de outro vendedor"
  elseif mk and mk.obs >= 2 then
    s, why = math.floor(mk.med / step) * step, "a media de 7 dias (ninguem vendendo agora)"
  end
  if cost and minSell then
    local margin = FmtQty(DB.margin or 15)
    if not s then
      s, why = math.ceil(minSell / step) * step, "o seu minimo (custo + margem de " .. margin .. "%): nao tem "
        .. "preco do mercado pra comparar"
    elseif s * (1 - fee) <= cost then
      s, why = math.ceil(minSell / step) * step, "o seu minimo (custo + margem de " .. margin .. "%). Seguir o "
        .. "mercado agora da prejuizo, entao esse preco so vende se o mercado subir"
    elseif s < minSell then
      local profit = s * (1 - fee) - cost
      why = string.format("%s. Lucro %s por unidade (%.0f%%): abaixo da sua margem de %s%% (que pediria %s, "
        .. "acima do mercado), mas vende", why, Money(profit), profit / cost * 100, margin, Money(minSell))
    end
  end
  if npcFloor and (not s or s < npcFloor) then
    s, why = npcFloor, "o menor preco que rende mais que vender pro NPC. O mercado esta abaixo disso: "
      .. "vender pro vendedor rende mais"
  end
  if s and s < step then s = step end
  return s, why
end

local function SetLine(i, text) lines[i]:SetText(text or "") end

-- "<prefixo>: lucro X por unidade (Y%)" ou PREJUIZO, na cor do resultado:
-- vermelho = prejuizo, amarelo = lucro abaixo da margem, verde = bateu a margem
local function ProfitLine(prefix, net, cost, qty, margin)
  local profit = net - cost
  if profit < 0 then
    return "|cffff4040" .. prefix .. ": PREJUIZO de " .. Money(-profit) .. " por unidade"
      .. ((qty > 1) and ("  (x" .. qty .. ": -" .. Money(-profit * qty) .. ")") or "") .. "|r"
  end
  local pct = profit / cost * 100
  local total = (qty > 1) and ("  (x" .. qty .. ": " .. Money(profit * qty) .. ")") or ""
  if pct < margin then
    return string.format("|cffffff00%s: lucro %s por unidade (%.0f%%), abaixo da sua margem de %s%%%s|r",
      prefix, Money(profit), pct, FmtQty(margin), total)
  end
  return string.format("|cff00ff00%s: lucro %s por unidade (%.0f%%)%s|r", prefix, Money(profit), pct, total)
end

-- linha 4: o mesmo preco comparado com a ultima compra do item (a linha 3
-- usa o custo medio do que sobrou)
local function LastBuyLine(id, net, qty, margin)
  local last, _, when = LastBuy(id)
  if not last then
    return GRAY .. "Ultima compra: nenhuma registrada (extrato ou Minhas compras)" .. END
  end
  local label = "Pela ultima compra (" .. Money(last) .. (when and (", " .. Ago(when)) or "") .. ")"
  if not net then return GRAY .. label .. END end
  return ProfitLine(label, net, last, qty, margin)
end

-- as abas do leilao (Buy/Sell/Auctions) ficam penduradas embaixo da janela:
-- o painel vai logo abaixo delas. Mede a aba mais baixa (a selecionada e
-- maior); sem achar as abas, usa a altura padrao delas
local TAB_GAP = 34
local placedGap
local function PlacePanel()
  local AH = AuctionHouseFrame
  local bottom = AH.GetBottom and AH:GetBottom()
  local tabs = AH.Tabs
  if type(tabs) ~= "table" then
    tabs = { _G.AuctionHouseFrameBuyTab, _G.AuctionHouseFrameSellTab, _G.AuctionHouseFrameAuctionsTab }
  end
  local gap
  if bottom then
    for _, t in pairs(tabs) do
      local tb = type(t) == "table" and t.IsShown and t:IsShown() and t.GetBottom and t:GetBottom()
      if tb then gap = math.max(gap or 0, bottom - tb + 2) end
    end
  end
  gap = math.min(math.max(gap or TAB_GAP, 2), 80)
  if gap == placedGap then return end
  placedGap = gap
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", AH, "BOTTOMLEFT", 0, -gap)
  panel:SetPoint("TOPRIGHT", AH, "BOTTOMRIGHT", 0, -gap)
end

local function Update()
  local sf, loc, commodity = CurrentSell()
  if not DB or DB.ui.sellHelpOff or not sf then
    if panel then panel:Hide() end
    return
  end
  local id = ItemOf(loc)
  local name = NameOf(id)
  local link
  if C_Item.GetItemLink then
    local ok, l = pcall(C_Item.GetItemLink, loc)
    if ok then link = l end
  end
  if not link then link = select(2, GetInfo(id)) end
  local step = PriceStep(sf)
  local other, own = Competition(sf, id, loc, commodity)
  local mk = Market(id)
  local fee, margin = Fee(), DB.margin or 15
  local cost, how, haveQ = CostOf(id)
  local minSell = cost and TargetSell(cost)
  local npc = NpcSell(id, link)
  local suggest, why = Suggest(other, own, mk, cost, minSell, NpcFloor(npc, fee, step), step, fee)
  local pi = sf.PriceInput
  local price = pi and pi.GetAmount and pi:GetAmount()
  local qi = sf.QuantityInput
  local qty = (commodity and qi and qi.GetQuantity and qi:GetQuantity()) or 1

  icon:SetTexture((GetIcon and GetIcon(id)) or "Interface\\Icons\\INV_Misc_QuestionMark")
  title:SetText("|cff33ff99FlipFacil|r  -  anunciando " .. name)

  -- 1: o mercado agora
  local parts = { "Menor de outro vendedor: " .. (other and Money(other) or (GRAY .. "ninguem" .. END)) }
  if own then parts[#parts + 1] = "seu menor: " .. Money(own) end
  if mk and mk.obs >= 2 then parts[#parts + 1] = "media 7 dias: " .. Money(mk.med) end
  local rate, hours = SalesRate(id)
  if rate then parts[#parts + 1] = "vende " .. SalesText(rate, hours) end
  if npc then parts[#parts + 1] = "NPC paga: " .. Money(npc) end
  SetLine(1, table.concat(parts, GRAY .. "   |   " .. END))

  -- 2: quanto te custou, a partir de quanto da lucro e o minimo pra margem
  if cost then
    local src = (how == "extrato" and ("extrato" .. (haveQ and (", " .. haveQ .. " un") or "")))
      or (how == "compras" and "Minhas compras") or "custo de fazer hoje"
    SetLine(2, "Seu custo: " .. Money(cost) .. GRAY .. " (" .. src .. ")" .. END
      .. "   ->   lucro acima de " .. Money(math.ceil(cost / (1 - fee)))
      .. GRAY .. "   |   " .. END .. "margem " .. FmtQty(margin) .. "%: " .. Money(minSell))
  else
    SetLine(2, GRAY .. "Seu custo: nao sei (nao esta no extrato nem em Minhas compras)" .. END)
  end

  -- 3: o preco digitado (por unidade): quanto chega sem a taxa e o lucro.
  -- O deposito nao entra: ele volta quando vende
  local de = link and DisenchantValue(link)
  local net = price and price > 0 and price * (1 - fee)
  if net then
    local got = "Preco " .. Money(price) .. ": voce recebe " .. Money(net) .. " (taxa " .. FmtQty(DB.fee or 0) .. "%)"
    if cost then
      SetLine(3, ProfitLine(got .. " - pelo seu custo", net, cost, qty, margin))
    else
      SetLine(3, got .. " por unidade" .. ((qty > 1) and ("  (x" .. qty .. ": " .. Money(net * qty) .. ")") or ""))
    end
  else
    SetLine(3, GRAY .. "Digite o preco (ou use o sugerido) pra ver o lucro" .. END)
  end
  SetLine(4, LastBuyLine(id, net, qty, margin))

  -- 5: avisos (o mais importante primeiro: a linha corta no fim)
  local hints = {}
  if npc then
    if net and net <= npc then
      hints[#hints + 1] = "|cffff4040o NPC paga mais: " .. Money(npc) .. " cada (aqui voce recebe " .. Money(net)
        .. "): venda pro vendedor|r"
    elseif not net and other and other * (1 - fee) <= npc then
      hints[#hints + 1] = "|cffff4040o leilao esta abaixo do NPC (" .. Money(npc) .. " cada): venda pro vendedor|r"
    end
    if other and other < npc then
      hints[#hints + 1] = "|cff00ff00tem anuncio abaixo do que o NPC paga: comprar e vender pro vendedor da lucro|r"
    end
  end
  if cost and other and other * (1 - fee) <= cost then
    hints[#hints + 1] = "|cffffaa00o menor anuncio esta abaixo do seu custo: vender agora da prejuizo, "
      .. "talvez valha esperar|r"
  end
  if net and other and price > other then
    hints[#hints + 1] = "acima do menor anuncio (" .. Money(other) .. "): so vende depois dos mais baratos"
  end
  if mk and mk.obs >= 2 and price and price > 0 and price < mk.med * 0.8 then
    hints[#hints + 1] = string.format("|cffffaa00%.0f%% abaixo da media de 7 dias|r", (1 - price / mk.med) * 100)
  end
  if de and price and price > 0 and de > price * (1 - fee) then
    hints[#hints + 1] = "|cffffaa00desencantar rende mais: ~" .. Money(de) .. "|r"
  end
  SetLine(5, table.concat(hints, GRAY .. "   |   " .. END))

  if suggest then
    useBtn.frame, useBtn.value, useBtn.why = sf, suggest, why
    useBtn:SetText("Usar " .. Money(suggest))
    useBtn:Show()
  else
    useBtn:Hide()
  end
  PlacePanel()
  panel:Show()
end

local function QueueUpdate()
  if pending or not panel then return end
  pending = true
  After(0.1, function()
    pending = false
    local ok, err = pcall(Update)
    if not ok then
      panel:Hide()
      if not errShown then
        errShown = true
        Say("|cffff4040a ajuda na hora de anunciar falhou:|r " .. tostring(err))
      end
    end
  end)
end

local function CreatePanel()
  local AH = AuctionHouseFrame
  local ok, p = pcall(CreateFrame, "Frame", "FlipFacilSellHelper", AH, "BackdropTemplate")
  if not ok then p = CreateFrame("Frame", "FlipFacilSellHelper", AH) end
  panel = p
  p:Hide()
  p:SetHeight(109)
  p:SetPoint("TOPLEFT", AH, "BOTTOMLEFT", 0, -TAB_GAP) -- PlacePanel acerta embaixo das abas
  p:SetPoint("TOPRIGHT", AH, "BOTTOMRIGHT", 0, -TAB_GAP)
  p:SetClampedToScreen(true)
  p:EnableMouse(true)
  Theme.StylePanel(p)
  icon = p:CreateTexture(nil, "ARTWORK")
  icon:SetSize(16, 16)
  icon:SetPoint("TOPLEFT", 10, -9)
  title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("LEFT", icon, "RIGHT", 6, 0)

  -- fechar = desligar (o /ff venda liga de novo)
  local close = Theme.CloseButton(p)
  close:SetPoint("TOPRIGHT", -5, -5)
  Theme.SimpleTip(close, "Desligar a ajuda", "Esconde este painel ate voce usar /ff venda de novo.")
  close:SetScript("OnClick", function()
    DB.ui.sellHelpOff = true
    p:Hide()
    Say("ajuda na hora de anunciar desligada (/ff venda liga de novo).")
  end)

  useBtn = Theme.Button(p, nil, 150, nil, true)
  useBtn:SetPoint("RIGHT", close, "LEFT", -6, 0)
  useBtn:SetScript("OnClick", function(self)
    local sf, v = self.frame, self.value
    local pi = sf and sf.PriceInput
    if not (pi and pi.SetAmount and v) then return end
    pcall(pi.SetAmount, pi, v)
    if sf.UpdatePostState then pcall(sf.UpdatePostState, sf) end
    QueueUpdate()
  end)
  useBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine("Preco sugerido: " .. Money(self.value), 1, 0.82, 0)
    GameTooltip:AddLine(self.why or "", 1, 1, 1, true)
    GameTooltip:AddLine("Clique: poe esse preco por unidade na tela de venda (voce ainda confirma no "
      .. "botao do leilao).", 0.2, 1, 0.6, true)
    GameTooltip:Show()
  end)
  useBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  for i = 1, 5 do
    local fs = p:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", 10, -30 - (i - 1) * 15)
    fs:SetPoint("RIGHT", p, "RIGHT", -10, 0)
    fs:SetJustifyH("LEFT")
    if fs.SetWordWrap then fs:SetWordWrap(false) end
    lines[i] = fs
  end
end

-- liga os ganchos quando a tela do leilao existe (ela so carrega quando
-- voce abre o leilao pela primeira vez)
local function Install()
  if hooked or not AuctionHouseFrame then return end
  hooked = true
  CreatePanel()
  local AH = AuctionHouseFrame
  for _, sf in ipairs({ AH.CommoditiesSellFrame, AH.ItemSellFrame }) do
    if type(sf) == "table" then
      if type(sf.UpdatePostState) == "function" then pcall(hooksecurefunc, sf, "UpdatePostState", QueueUpdate) end
      if sf.HookScript then
        pcall(sf.HookScript, sf, "OnShow", QueueUpdate)
        pcall(sf.HookScript, sf, "OnHide", QueueUpdate)
      end
    end
  end
end

RefreshSellHelper = function()
  if not panel then return end
  costCache = {}
  QueueUpdate()
end

local ef = CreateFrame("Frame")
for _, ev in ipairs({ "ADDON_LOADED", "AUCTION_HOUSE_SHOW", "AUCTION_HOUSE_CLOSED",
  "COMMODITY_SEARCH_RESULTS_UPDATED", "ITEM_SEARCH_RESULTS_UPDATED" }) do
  pcall(ef.RegisterEvent, ef, ev)
end
ef:SetScript("OnEvent", function(_, event, a1)
  if event == "ADDON_LOADED" then
    if a1 == "Blizzard_AuctionHouseUI" then Install() end
  elseif event == "AUCTION_HOUSE_SHOW" then
    Install()
    costCache = {}
    QueueUpdate()
  elseif event == "AUCTION_HOUSE_CLOSED" then
    if panel then panel:Hide() end
  else
    QueueUpdate() -- busca nova: o menor anuncio pode ter mudado
  end
end)

NS.RefreshSellHelper = RefreshSellHelper
