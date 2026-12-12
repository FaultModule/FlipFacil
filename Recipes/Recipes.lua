-- FlipFacil: receitas (catalogo + lidas do jogo), nomes, NPC e favoritos
local ADDON_NAME, NS = ...
local DB
NS.OnDBReady(function(db) DB = db end)
local Catalog, ItemName = NS.Catalog, NS.ItemName

---------------------------------------------------------------------------
-- Receitas de qualquer profissao (catalogo + favoritos)
---------------------------------------------------------------------------
-- DB.recipes[itemID do produto] = receita importada da janela de uma
-- profissao (ou criada com /ff receita):
--   { prof, out = itemID, n = nome, made = quantos faz por craft,
--     mats = { { id, n, q } }, spell = recipeID, learned, src, t }
-- Outra receita lida que faz o mesmo item fica em DB.recipes[-recipeID]
-- (com key = -recipeID).
-- DB.favs[chave] = true -> entra no relatorio, no tooltip e na pesquisa
-- automatica (chave = itemID do produto; -feitico pra outra receita do
-- mesmo produto que so esta no catalogo, veja FavKey). DB.vendor[itemID] =
-- preco unitario no vendedor.

-- receita do catalogo vista como "outra receita do mesmo item" (chave
-- -feitico): o jogo leu uma receita diferente que faz o mesmo item (ex.:
-- leu a transmutacao de Gold Bar, e a fundicao da Mining so esta no
-- catalogo). Le tudo da receita original.
local function AltView(r)
  if r.key or not r.spell then return r end
  if not r.altView then r.altView = setmetatable({ key = -r.spell }, { __index = r }) end
  return r.altView
end

-- receita pela chave: a lida do jogo (ou manual) ou a do catalogo
local function GetRecipe(key)
  local r = DB.recipes[key]
  if r then return r end
  local C = Catalog()
  r = C.byKey[key]
  if not r and type(key) == "number" and key < 0 then
    r = C.bySpell[-key]
    if r then r = AltView(r) end
  end
  -- outra receita do mesmo produto (ex.: transmutacao): se o jogo ja leu
  -- essa mesma receita, vale a lida
  if r and r.key then
    local imp = DB.recipes[r.out]
    if imp and imp.spell == r.spell then return imp end
  end
  return r
end

-- chave do favorito em DB.favs (veja GetRecipe)
local function FavKey(r)
  return r.key or r.out
end

-- nome do item: o do jogo (se ja carregou) ou o que ficou guardado
local function NameOf(id, fallback)
  return (id and ItemName(id)) or fallback or ("item " .. tostring(id))
end

-- guarda na receita o nome dos itens que o jogo ja carregou (a pesquisa
-- automatica no leilao e feita pelo nome)
local function FillNames(r)
  if r.src == "padrao" then return end
  r.n = ItemName(r.out) or r.n
  for _, m in ipairs(r.mats) do m.n = ItemName(m.id) or m.n end
end

-- todas as receitas conhecidas: importadas/manuais + as do catalogo. A lida
-- do jogo substitui a do catalogo que e a mesma receita; se o jogo leu
-- outra receita que faz o mesmo item, a do catalogo continua na lista como
-- "outra receita" (chave -feitico)
local function AllRecipes()
  local list = {}
  for _, r in pairs(DB.recipes) do list[#list + 1] = r end
  for _, r in ipairs(Catalog().list) do
    local imp = DB.recipes[r.out]
    -- o jogo ja leu esta mesma receita (no itemID ou na chave -feitico)?
    local read = r.spell and (DB.recipes[-r.spell] or (imp and imp.spell == r.spell))
    if not read then
      if not imp then
        list[#list + 1] = r
      elseif r.spell then
        list[#list + 1] = AltView(r)
      end
    end
  end
  return list
end

-- receitas que usam este item como material (so as favoritas, se pedir)
local function RecipesUsing(id, onlyFavs)
  local list = {}
  local function check(r)
    for _, m in ipairs(r.mats) do
      if m.id == id then list[#list + 1] = r return end
    end
  end
  if onlyFavs then
    for out in pairs(DB.favs) do
      local r = GetRecipe(out)
      if r then check(r) end
    end
  else
    for _, r in ipairs(AllRecipes()) do check(r) end
  end
  return list
end

local function FindRecipeBySpell(spell)
  for _, r in pairs(DB.recipes) do
    if r.spell == spell then return r end
  end
  return Catalog().bySpell[spell]
end

-- preco no vendedor (NPC): o que voce viu ao abrir um vendedor ou, se
-- nunca viu, o aproximado do catalogo. Retorna preco, aproximado
local function NpcPrice(id)
  local p = DB.vendor[id]
  if p then return p, false end
  p = Catalog().vendor[id]
  if p then return p, true end
end

-- liga/desliga o favorito (chave: FavKey); retorna true se ficou favorito
local function ToggleFav(key)
  DB.favs[key] = (not DB.favs[key]) or nil
  return DB.favs[key] ~= nil
end

NS.GetRecipe = GetRecipe
NS.FavKey = FavKey
NS.NameOf = NameOf
NS.FillNames = FillNames
NS.AllRecipes = AllRecipes
NS.RecipesUsing = RecipesUsing
NS.FindRecipeBySpell = FindRecipeBySpell
NS.NpcPrice = NpcPrice
NS.ToggleFav = ToggleFav
