-- FlipFacil: le as receitas da janela de profissao e confere o catalogo
local ADDON_NAME, NS = ...
local State = NS.State
local DB
NS.OnDBReady(function(db) DB = db end)
local After, Catalog, ItemName, MyProfessions = NS.After, NS.Catalog, NS.ItemName, NS.MyProfessions
local ProfCounts, ProfRead, Say = NS.ProfCounts, NS.ProfRead, NS.Say

---------------------------------------------------------------------------
-- Importar receitas da janela de profissao (qualquer profissao)
---------------------------------------------------------------------------
-- Quando voce abre uma profissao (ou clica no link de profissao de outro
-- jogador no chat), o addon le todas as receitas de la pela API do jogo
-- (C_TradeSkillUI) e guarda em DB.recipes. Depois e so escolher as
-- favoritas na janela Receitas.
local announced, lastImport = {}, {}
local importPending, importErrShown = false, false

local function NonEmpty(s)
  if type(s) == "string" and s ~= "" then return s end
end

local function OpenProfessionName()
  local T = C_TradeSkillUI
  local info = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
  local n = type(info) == "table" and (NonEmpty(info.parentProfessionName) or NonEmpty(info.professionName))
  if not n and ProfessionsFrame and ProfessionsFrame.GetProfessionInfo then
    info = ProfessionsFrame:GetProfessionInfo()
    n = type(info) == "table" and (NonEmpty(info.parentProfessionName) or NonEmpty(info.professionName))
  end
  if not n and GetTradeSkillLine then n = NonEmpty((GetTradeSkillLine())) end
  return n or "?"
end

-- itemID do que a receita produz (nil pra encantamento sem item)
local function RecipeOutput(T, rid, sch)
  if sch.outputItemID then return sch.outputItemID end
  if T.GetRecipeOutputItemData then
    local ok, d = pcall(T.GetRecipeOutputItemData, rid)
    if ok and type(d) == "table" and d.itemID then return d.itemID end
  end
  if T.GetRecipeItemLink then
    local ok, link = pcall(T.GetRecipeItemLink, rid)
    if ok and type(link) == "string" then return tonumber(link:match("|Hitem:(%d+)")) end
  end
end

-- pede pro jogo carregar o nome dos itens que ainda nao estao no cache
local function RequestNames(r)
  if not (C_Item and C_Item.RequestLoadItemDataByID) then return end
  if not ItemName(r.out) then C_Item.RequestLoadItemDataByID(r.out) end
  for _, m in ipairs(r.mats) do
    if not ItemName(m.id) then C_Item.RequestLoadItemDataByID(m.id) end
  end
end

-- receita pela API do jogo (numero do feitico): schematic, materiais
-- obrigatorios { id, q, n } (ignora reagente opcional) e quantos faz.
-- nil se o jogo nao devolver
local function SchematicOf(T, rid)
  local ok, sch = pcall(T.GetRecipeSchematic, rid, false)
  if not ok or type(sch) ~= "table" then return nil, {}, 1 end
  local mats = {}
  if type(sch.reagentSlotSchematics) == "table" then
    for _, slot in ipairs(sch.reagentSlotSchematics) do
      local rg = type(slot.reagents) == "table" and slot.reagents[1]
      local q = slot.quantityRequired
      if rg and rg.itemID and q and q > 0 and slot.required ~= false then
        mats[#mats + 1] = { id = rg.itemID, q = q, n = ItemName(rg.itemID) }
      end
    end
  end
  local made = ((sch.quantityMin or 1) + (sch.quantityMax or sch.quantityMin or 1)) / 2
  return sch, mats, made > 0 and made or 1
end

-- Confere o catalogo com o jogo: se a API devolve a receita pelo feitico
-- (mesmo de profissao que voce nao tem), fica a versao do jogo, porque o
-- Forever mudou algumas (ex.: foguetes que fazem 5 em vez de 3). Roda uma
-- vez por sessao, 100 receitas por vez. Se a API nao devolver, fica a do
-- catalogo (base Classic).
local CheckCatalog

local checked = false
function CheckCatalog()
  local T = C_TradeSkillUI
  if checked or not (T and T.GetRecipeSchematic) then return end
  checked = true
  local C = Catalog()
  local i, changed = 0, 0
  local function Step()
    for _ = 1, 100 do
      i = i + 1
      local r = C.list[i]
      if not r then
        if changed > 0 then NS.QueueRefresh() end
        return
      end
      if r.spell then
        local sch, mats, made = SchematicOf(T, r.spell)
        local out = sch and RecipeOutput(T, r.spell, sch)
        if sch and #mats > 0 and (not out or out == r.out) then
          for _, m in ipairs(mats) do m.n = m.n or C.names[m.id] end
          r.mats, r.made, r.chk = mats, made, true
          changed = changed + 1
        end
      end
    end
    After(0.1, Step)
  end
  Step()
end

local function ImportOpenProfession()
  local T = C_TradeSkillUI
  if not DB or not T or not T.GetAllRecipeIDs or not T.GetRecipeSchematic then return end
  if T.IsTradeSkillReady and not T.IsTradeSkillReady() then return end
  -- profissao de outro jogador: importa as receitas, sem marcar "aprendida"
  local linked = (T.IsTradeSkillLinked and T.IsTradeSkillLinked())
    or (T.IsTradeSkillGuild and T.IsTradeSkillGuild())
  local prof = OpenProfessionName()
  local ids = T.GetAllRecipeIDs() or {}
  local li = lastImport[prof]
  if li and li.n == #ids and time() - li.t < 10 then return end -- acabou de ler

  local total, new = 0, 0
  for _, rid in ipairs(ids) do
    local sch, mats, made = SchematicOf(T, rid)
    local out = sch and RecipeOutput(T, rid, sch)
    local info
    if #mats > 0 then
      local okI
      okI, info = pcall(T.GetRecipeInfo, rid)
      if not okI or type(info) ~= "table" then info = {} end
    end
    -- receita que nao faz item (encantamento): nao vai pro leilao, mas
    -- conta pra upar a profissao (janela Upar)
    if not out and #mats > 0 and info.name then
      DB.spells[rid] = { prof = prof, rname = info.name, spell = rid, mats = mats, made = 1,
        diff = (not linked) and info.relativeDifficulty or nil }
    end
    -- receita que usa o proprio produto (ex.: The Mortar: Reloaded recarrega
    -- o Goblin Mortar): nao faz item novo pra vender, fica de fora (e sai a
    -- copia lida antes, que tomava o lugar da receita do item)
    local selfRef = false
    for _, m in ipairs(mats) do
      if m.id == out then selfRef = true end
    end
    if out and selfRef then
      for _, k in ipairs({ out, -rid }) do
        if DB.recipes[k] and DB.recipes[k].spell == rid then DB.recipes[k] = nil end
      end
    elseif out then
      if #mats > 0 then
        local old = DB.recipes[out]
        -- outra receita que faz o mesmo item (ex.: Gold Bar: fundir na
        -- Mining, transmutar na Alchemy) fica guardada a parte, com a chave
        -- -feitico: a que o catalogo ja trata assim (mesma chave do
        -- favorito), ou a que chegou depois de outra ja lida
        local cat = Catalog().bySpell[rid]
        local key = out
        if cat and cat.key then
          key = cat.key
        elseif old and old.src == "jogo" and old.spell and old.spell ~= rid then
          key = -rid
        end
        -- esta mesma receita guardada na outra chave (leitura anterior):
        -- sai de la, e o favorito vai junto
        local other = key == out and -rid or out
        local moved = DB.recipes[other]
        if moved and moved.spell == rid then
          DB.recipes[other] = nil
          if DB.favs[other] then DB.favs[other], DB.favs[key] = nil, true end
          if other == out then old = nil end
        else
          moved = nil
        end
        local prev = DB.recipes[key] or moved
        if not prev or prev.src ~= "jogo" then new = new + 1 end
        local r = {
          prof = prof, out = out, key = key ~= out and key or nil, n = ItemName(out) or (old and old.n),
          rname = info.name, made = made, mats = mats, spell = rid,
          learned = ((not linked) and info.learned) or (prev and prev.learned) or nil,
          -- cor no seu nivel quando leu: 0 laranja, 1 amarela, 2 verde, 3 cinza
          diff = (not linked) and info.relativeDifficulty or (prev and prev.diff) or nil,
          src = "jogo", t = time(),
        }
        DB.recipes[key] = r
        RequestNames(r)
        -- item que so tinha o preco acompanhado e agora tem receita (couro
        -- de esfolar continua so preco: foi marcado como item de coleta)
        if DB.watch[out] and not Catalog().isGather[out] then DB.watch[out] = nil DB.favs[out] = true end
        total = total + 1
      end
    end
  end
  lastImport[prof] = { t = time(), n = #ids }
  if not linked then
    local pi = T.GetBaseProfessionInfo and T.GetBaseProfessionInfo()
    DB.profRead[prof] = { t = time(), n = total, skill = type(pi) == "table" and pi.skillLevel or nil }
  end
  if total > 0 and (new > 0 or not announced[prof]) then
    announced[prof] = true
    Say(string.format("%d receitas de %s lidas (%d novas). Escolha as favoritas no botao Receitas (/ff receitas).",
      total, prof, new))
  end
  -- aberta pelo botao "Ler" da janela Receitas: ja mostra a lista dela
  if State.pendingFocus == prof then
    State.pendingFocus = nil
    DB.ui.picker.prof = prof
    NS.ShowPicker()
  end
end

local function QueueImport()
  if importPending then return end
  importPending = true
  After(1, function()
    importPending = false
    local ok, err = pcall(ImportOpenProfession)
    if not ok and not importErrShown then
      importErrShown = true
      Say("|cffff4040nao consegui ler as receitas desta profissao:|r " .. tostring(err))
    end
    NS.QueueRefresh()
  end)
end

-- ao entrar no jogo: avisa (uma vez) das profissoes suas que o addon ainda
-- nao leu, pra elas aparecerem na janela Receitas
local function UnreadProfessionsHint()
  local counts, unread = ProfCounts(), {}
  for _, p in ipairs(MyProfessions()) do
    if not ProfRead(p.name, counts) then unread[#unread + 1] = p.name end
  end
  if #unread > 0 then
    Say("receitas de " .. table.concat(unread, ", ") .. " ainda nao foram lidas. Abra a janela da "
      .. "profissao uma vez (ou Receitas > 'Ler ...') pra ver o lucro de cada receita.")
  end
end

NS.CheckCatalog = CheckCatalog
NS.QueueImport = QueueImport
NS.UnreadProfessionsHint = UnreadProfessionsHint
