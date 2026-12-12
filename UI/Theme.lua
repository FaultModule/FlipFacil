-- FlipFacil: visual das janelas: cores, fundo, barra de titulo, botoes, listas e cabecalhos
-- Todas as janelas do addon usam estas funcoes, pra ficarem com a mesma
-- cara: fundo escuro liso, borda fina, barra de titulo com a linha verde do
-- FlipFacil, botoes lisos e listas com linhas alternadas.
local ADDON_NAME, NS = ...
local END = NS.END

local WHITE = "Interface\\Buttons\\WHITE8X8" -- textura branca pra pintar cor solida
local TITLE_H = 26     -- altura da barra de titulo
local CLOSE_SIZE = 18  -- botao de fechar
local BUTTON_H = 22    -- altura padrao dos botoes
local ACCENT_HEX = "|cff33ff99"

-- paleta { r, g, b, a }
local COLORS = {
  window      = { 0.055, 0.063, 0.078, 0.95 }, -- fundo da janela
  titleBar    = { 0.090, 0.105, 0.130, 1 },
  edge        = { 0.22, 0.25, 0.29, 1 },       -- borda de janela e de botao
  accent      = { 0.20, 1.00, 0.60, 1 },       -- verde do FlipFacil
  inset       = { 0, 0, 0, 0.30 },             -- fundo das listas
  section     = { 0.20, 1.00, 0.60, 0.08 },    -- fundo do titulo de secao
  stripe      = { 1, 1, 1, 0.035 },            -- linha sim, linha nao
  hover       = { 1, 1, 1, 0.08 },
  button      = { 0.13, 0.15, 0.18, 1 },
  buttonHover = { 0.20, 1.00, 0.60, 0.16 },
  primary     = { 0.09, 0.40, 0.26, 1 },       -- botao da acao principal
  closeHover  = { 0.85, 0.20, 0.20, 0.85 },
  barBg       = { 0, 0, 0, 0.40 },
  bar         = { 0.20, 1.00, 0.60, 0.35 },    -- progresso da pesquisa
}

local function Paint(tex, c)
  if tex.SetColorTexture then
    tex:SetColorTexture(c[1], c[2], c[3], c[4])
  else
    tex:SetTexture(WHITE)
    tex:SetVertexColor(c[1], c[2], c[3], c[4])
  end
end

-- textura de cor solida
local function Fill(frame, layer, c)
  local t = frame:CreateTexture(nil, layer)
  Paint(t, c)
  return t
end

-- frame com BackdropTemplate quando o cliente tem (senao, sem)
local function NewFrame(kind, name, parent)
  local ok, f = pcall(CreateFrame, kind, name, parent, "BackdropTemplate")
  if not ok then f = CreateFrame(kind, name, parent) end
  return f
end

-- fundo liso com borda de 1 pixel
local function SetFlatBackdrop(frame, bg, edge)
  edge = edge or COLORS.edge
  if frame.SetBackdrop then
    frame:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    frame:SetBackdropColor(bg[1], bg[2], bg[3], bg[4])
    frame:SetBackdropBorderColor(edge[1], edge[2], edge[3], edge[4])
  else
    Fill(frame, "BACKGROUND", bg):SetAllPoints()
  end
end

local function SimpleTip(frame, title, text)
  frame:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:AddLine(title, 1, 0.82, 0)
    if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
    GameTooltip:Show()
  end)
  frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- clarear ao passar o mouse (linhas, cabecalhos)
local function AddHover(frame)
  local hl = Fill(frame, "HIGHLIGHT", COLORS.hover)
  hl:SetAllPoints()
  return hl
end

-- "x" que fica vermelho no mouse; por padrao esconde a janela
local function CloseButton(parent)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(CLOSE_SIZE, CLOSE_SIZE)
  Fill(b, "HIGHLIGHT", COLORS.closeHover):SetAllPoints()
  local x = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
  x:SetPoint("CENTER", 0, 1)
  x:SetText("x")
  b:SetScript("OnClick", function() parent:Hide() end)
  SimpleTip(b, "Fechar", "Esc tambem fecha.")
  return b
end

-- botao liso com o texto no meio. primary = acao principal da janela (verde)
local function Button(parent, text, width, height, primary)
  local b = NewFrame("Button", nil, parent)
  b:SetSize(width or 100, height or BUTTON_H)
  SetFlatBackdrop(b, primary and COLORS.primary or COLORS.button)
  local fs = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  fs:SetPoint("CENTER")
  b:SetFontString(fs)
  b:SetNormalFontObject("GameFontHighlightSmall")
  b:SetHighlightFontObject("GameFontHighlightSmall")
  b:SetDisabledFontObject("GameFontDisableSmall")
  local hl = Fill(b, "HIGHLIGHT", COLORS.buttonHover)
  hl:SetPoint("TOPLEFT", 1, -1)
  hl:SetPoint("BOTTOMRIGHT", -1, 1)
  if b.SetPushedTextOffset then b:SetPushedTextOffset(1, -1) end
  b:SetScript("OnDisable", function(self) self:SetAlpha(0.55) end)
  b:SetScript("OnEnable", function(self) self:SetAlpha(1) end)
  if text then b:SetText(text) end
  return b
end

-- janela com fundo, barra de titulo arrastavel, titulo e botao de fechar.
-- opts = { name, parent, width, height, title, strata, escClose }
-- devolve a janela; janela.close = botao de fechar, janela.titleBar = barra
local function CreateWindow(opts)
  local f = NewFrame("Frame", opts.name, opts.parent or UIParent)
  f:SetSize(opts.width, opts.height)
  f:SetFrameStrata(opts.strata or "DIALOG")
  f:SetClampedToScreen(true)
  SetFlatBackdrop(f, COLORS.window)

  local bar = Fill(f, "BORDER", COLORS.titleBar)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(TITLE_H)
  local line = Fill(f, "ARTWORK", COLORS.accent)
  line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT")
  line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT")
  line:SetHeight(1)
  line:SetAlpha(0.6)
  f.titleBar = bar

  local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("LEFT", bar, "LEFT", 10, 0)
  title:SetText(ACCENT_HEX .. "FlipFacil" .. END .. (opts.title and ("  |cffffffff" .. opts.title .. END) or ""))

  f.close = CloseButton(f)
  f.close:SetPoint("RIGHT", bar, "RIGHT", -4, 0)

  f:SetMovable(true)
  f:EnableMouse(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", f.StartMoving)
  f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if opts.escClose and opts.name and UISpecialFrames then table.insert(UISpecialFrames, opts.name) end
  return f
end

-- painel preso em outra janela (ajuda na hora de anunciar): fundo liso e
-- linha verde em cima
local function StylePanel(p)
  SetFlatBackdrop(p, COLORS.window)
  local line = Fill(p, "ARTWORK", COLORS.accent)
  line:SetPoint("TOPLEFT", 1, -1)
  line:SetPoint("TOPRIGHT", -1, -1)
  line:SetHeight(2)
  line:SetAlpha(0.7)
end

-- fundo mais escuro atras de uma lista com rolagem (inclui a barra de rolar)
local function AddInset(parent, scroll)
  local t = Fill(parent, "BORDER", COLORS.inset)
  t:SetPoint("TOPLEFT", scroll, "TOPLEFT", -4, 4)
  t:SetPoint("BOTTOMRIGHT", scroll, "BOTTOMRIGHT", 24, -4)
  return t
end

-- linha horizontal de 1 pixel
local function Separator(parent)
  local t = Fill(parent, "ARTWORK", COLORS.edge)
  t:SetHeight(1)
  return t
end

-- linhas alternadas: AddStripe cria o fundo; SetStripe(row, n) mostra nas pares
local function AddStripe(row)
  row.stripe = Fill(row, "BACKGROUND", COLORS.stripe)
  row.stripe:SetAllPoints()
  row.stripe:Hide()
end

local function SetStripe(row, n)
  if not row.stripe then return end
  if n % 2 == 0 then row.stripe:Show() else row.stripe:Hide() end
end

-- titulo de secao de uma lista: fundo verde claro e barrinha na esquerda
local function StyleSection(h)
  Fill(h, "BACKGROUND", COLORS.section):SetAllPoints()
  local mark = Fill(h, "ARTWORK", COLORS.accent)
  mark:SetPoint("TOPLEFT")
  mark:SetPoint("BOTTOMLEFT")
  mark:SetWidth(2)
end

-- cabecalho de secao simples (titulo na esquerda, texto na direita)
local function SectionHeader(parent, height)
  local h = CreateFrame("Frame", nil, parent)
  h:SetHeight(height or 20)
  StyleSection(h)
  h.title = h:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  h.title:SetPoint("LEFT", 8, 0)
  h.right = h:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  h.right:SetPoint("RIGHT", -4, 0)
  return h
end

-- barra de progresso lisa
local function StyleStatusBar(bar)
  bar:SetStatusBarTexture(WHITE)
  local c = COLORS.bar
  bar:SetStatusBarColor(c[1], c[2], c[3], c[4])
  Fill(bar, "BACKGROUND", COLORS.barBg):SetAllPoints()
end

NS.Theme = {
  CreateWindow = CreateWindow,
  StylePanel = StylePanel,
  Button = Button,
  CloseButton = CloseButton,
  SimpleTip = SimpleTip,
  AddHover = AddHover,
  AddInset = AddInset,
  Separator = Separator,
  AddStripe = AddStripe,
  SetStripe = SetStripe,
  StyleSection = StyleSection,
  SectionHeader = SectionHeader,
  StyleStatusBar = StyleStatusBar,
}
