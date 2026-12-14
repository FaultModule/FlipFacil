-- FlipFacil: painel embaixo da janela do leilao (base da ajuda na compra e na venda)
local ADDON_NAME, NS = ...
local Theme = NS.Theme

---------------------------------------------------------------------------
-- Painel embaixo do leilao
---------------------------------------------------------------------------
-- As abas do leilao (Buy/Sell/Auctions) ficam penduradas embaixo da janela:
-- o painel vai logo abaixo delas. Cada painel tem icone, titulo, um botao
-- de fechar e N linhas de texto que nao quebram (o mais importante vem
-- primeiro em cada linha: o fim corta).
local TAB_GAP = 34   -- altura padrao das abas, se nao achar elas
local LINE_H = 15
local TOP_H = 30     -- icone e titulo
local BOTTOM_PAD = 4
local ICON_CROP = 0.08 -- corta a moldura do icone do item

-- mede a aba mais baixa (a selecionada e maior) e encosta o painel nela
local function PlaceUnderAH(panel)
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
  if gap == panel.placedGap then return end
  panel.placedGap = gap
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", AH, "BOTTOMLEFT", 0, -gap)
  panel:SetPoint("TOPRIGHT", AH, "BOTTOMRIGHT", 0, -gap)
end

-- painel novo (escondido) preso ao leilao: p.icon, p.title, p.close e
-- p.lines[1..numLines]. p:SetLine(i, texto)
local function CreateAHPanel(name, numLines)
  local AH = AuctionHouseFrame
  local ok, p = pcall(CreateFrame, "Frame", name, AH, "BackdropTemplate")
  if not ok then p = CreateFrame("Frame", name, AH) end
  p:Hide()
  p:SetHeight(TOP_H + numLines * LINE_H + BOTTOM_PAD)
  p:SetPoint("TOPLEFT", AH, "BOTTOMLEFT", 0, -TAB_GAP) -- PlaceUnderAH acerta embaixo das abas
  p:SetPoint("TOPRIGHT", AH, "BOTTOMRIGHT", 0, -TAB_GAP)
  p:SetClampedToScreen(true)
  p:EnableMouse(true)
  Theme.StylePanel(p)

  p.icon = p:CreateTexture(nil, "ARTWORK")
  p.icon:SetSize(16, 16)
  p.icon:SetPoint("TOPLEFT", 10, -9)
  p.icon:SetTexCoord(ICON_CROP, 1 - ICON_CROP, ICON_CROP, 1 - ICON_CROP)
  p.title = Theme.Text(p, "title", "LEFT")
  p.title:SetPoint("LEFT", p.icon, "RIGHT", 6, 0)

  p.close = Theme.CloseButton(p)
  p.close:SetPoint("TOPRIGHT", -5, -5)

  p.lines = {}
  for i = 1, numLines do
    local fs = Theme.Text(p, "body", "LEFT")
    fs:SetPoint("TOPLEFT", 10, -TOP_H - (i - 1) * LINE_H)
    fs:SetPoint("TOPRIGHT", -10, -TOP_H - (i - 1) * LINE_H)
    p.lines[i] = fs
  end
  function p:SetLine(i, text) self.lines[i]:SetText(text or "") end
  return p
end

NS.PlaceUnderAH = PlaceUnderAH
NS.CreateAHPanel = CreateAHPanel
