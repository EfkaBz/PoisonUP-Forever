-- Menu.lua - PoisonUp (Forever) - par Daeler
-- La barre de poisons qui sort du bouton.
--
-- Même présentation que la version TBC : une simple rangée d'icônes collée au
-- bouton, une icône par type de poison (le meilleur rang possédé), avec la
-- quantité en bas à droite.
--
-- OUVERTURE EN COMBAT
--
-- En combat, le code d'un addon ne peut ni afficher ni masquer la barre (elle
-- contient des boutons sécurisés), et ce client ne sait pas exécuter les
-- snippets SecureHandler. La barre est donc affichée, transparente, à l'entrée
-- en combat ; l'ouvrir ou la fermer ne fait alors que changer son opacité.
-- Contrepartie assumée : fermée, elle capte toujours les clics pendant le
-- combat. NE PAS remettre d'option ni de verrou ici : celui de la 2.1.1
-- empêchait d'appliquer un poison en combat. Voir NS.MenuEnterCombat.

local ADDON_NAME, NS = ...
local L = NS.L

local ICON_SIZE = 32
local MAX_BUTTONS = 32     -- doit correspondre au nombre déclaré dans le XML

local dressed = {}
local shown = {}           -- boutons actuellement affichés, dans l'ordre

local menu = _G["PoisonUpForever_MenuFrame"]
if not menu then
  menu = CreateFrame("Frame", "PoisonUpForever_MenuFrame", UIParent)
  menu:SetFrameStrata("DIALOG")
  menu:Hide()
  NS.xmlMissing = true
end
NS.menu = menu

-- =========================================================
-- HABILLAGE DES BOUTONS DÉCLARÉS EN XML
-- =========================================================
local function Dress(button)
  button:SetSize(ICON_SIZE, ICON_SIZE)
  -- Enfoncement ET relâchement : sur ce client le gestionnaire sécurisé ignore
  -- le relâchement seul. Voir Core.lua.
  button:RegisterForClicks("AnyDown", "AnyUp")


  button.icon = button:CreateTexture(nil, "ARTWORK")
  button.icon:SetPoint("TOPLEFT", 2, -2)
  button.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  button.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  -- Cadre grimoire : cuir, bronze, coins ciselés (Widgets.lua).
  NS.W.SkinSquare(button, 11, 2)

  button.count = button:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  button.count:SetPoint("BOTTOMRIGHT", -2, 2)

  -- Survol : lueur verte maison (Skin.lua) plutôt que le carré de Blizzard.
  button:SetHighlightTexture(NS.Skin.MEDIA .. "Glow")
  local highlight = button:GetHighlightTexture()
  if highlight then
    highlight:SetBlendMode("ADD")
    highlight:SetVertexColor(0.55, 0.95, 0.25, 0.7)
    highlight:ClearAllPoints()
    highlight:SetPoint("TOPLEFT", -8, 8)
    highlight:SetPoint("BOTTOMRIGHT", 8, -8)
  end

  button:SetScript("OnEnter", function(self)
    if not self.itemID or not NS.MenuShown() then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if NS.DB().tooltipMode == "name" then
      GameTooltip:AddLine(self.itemName or "", 1, 1, 1)
    elseif not pcall(GameTooltip.SetItemByID, GameTooltip, self.itemID) then
      GameTooltip:SetHyperlink("item:" .. self.itemID)
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(L.TT_APPLY_MH, 1, 1, 1)
    GameTooltip:AddLine(L.TT_APPLY_OH, 1, 1, 1)
    GameTooltip:AddLine(L.TT_FAVOURITE, 0.7, 0.7, 0.7)
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function()
    GameTooltip:Hide()
    NS.ScheduleAutoClose()
  end)

  -- AUCUN PreClick : du code d'addon exécuté avant l'action souille le
  -- déroulement du clic. Tout ce qui n'est pas l'action passe en PostClick,
  -- lequel ne tourne d'ailleurs pas en combat sans risque : il ne fait que
  -- lire et imprimer.
  -- Le gestionnaire sécurisé agit à l'enfoncement ou au relâchement selon le
  -- client : l'essai est noté au premier des deux, et l'annonce part quand
  -- l'application a réussi (NS.BeginApply).
  button:SetScript("PostClick", function(self, mouseButton, down)
    if not self.itemID then return end
    if mouseButton ~= "LeftButton" and mouseButton ~= "RightButton" then return end
    local offhand = (mouseButton == "RightButton")
    local hand = offhand and "oh" or "mh"

    if IsShiftKeyDown() then
      self.applyNoted = nil
      if not down then NS.SetPresetItem("default", hand, self.itemID) end
      return
    end

    if not NS.HasWeapon(offhand and NS.SLOT_OFFHAND or NS.SLOT_MAINHAND) then
      if not down then
        NS.Print(string.format(L.NO_WEAPON, offhand and L.OFFHAND or L.MAINHAND))
      end
      return
    end

    if down or not self.applyNoted then NS.BeginApply(self.itemID, hand) end
    self.applyNoted = down and true or nil
    -- La barre reste ouverte : on la referme soi-même avec le bouton.
  end)
end

local function GetButton(index)
  if index > MAX_BUTTONS then return nil end
  local button = _G["PoisonUpForever_Item" .. index]
  if not button then
    button = CreateFrame("Button", "PoisonUpForever_Item" .. index, menu,
      "SecureActionButtonTemplate")
    NS.xmlMissing = true
  end
  if not dressed[button] then
    Dress(button)
    dressed[button] = true
  end
  return button
end

-- =========================================================
-- CONSTRUCTION
-- =========================================================
-- Une icône par type de poison : le meilleur rang possédé, et la quantité
-- totale de ce rang. C'est ce que montrait la version TBC.
-- Pierres et huiles : chaque objet possédé a son icône, car le rang du
-- catalogue ne dit pas lequel convient à l'arme (niveau, type de dégâts).
local function BestPerCategory()
  local order = {}
  for _, entry in ipairs(NS.Inventory()) do
    local kind = NS.CATEGORIES[entry.category].kind
    if entry.best or kind == "stone" or kind == "oil" then order[#order + 1] = entry end
  end
  return order
end

-- Quel bouton la barre suit-elle ? L'onglet Menu décide.
local function ParentButton()
  if NS.DB().menuParent == "minimap" and NS.minimapButton
     and NS.minimapButton:IsShown() then
    return NS.minimapButton
  end
  if NS.button and NS.button:IsShown() then return NS.button end
  return NS.minimapButton or NS.button
end

-- Prépare tout ce qui ne pourra plus être touché une fois le combat engagé :
-- câblage des macros, placement des icônes, ancrage de la barre, snippets.
function NS.BuildMenu()
  if InCombatLockdown() then return false end

  local entries = BestPerCategory()
  local spacing = NS.DB().menuSpacing or 0
  local vertical = NS.DB().menuVertical and true or false
  -- Vertical : la barre monte quand elle est au-dessus du bouton, pour que
  -- la première icône reste la plus proche de lui ; sinon elle descend.
  local upward = vertical and (NS.DB().menuPosition or "RIGHT"):find("^TOP") ~= nil
  local previous

  for index = 1, MAX_BUTTONS do
    local button = _G["PoisonUpForever_Item" .. index]
    local entry = entries[index]

    if entry then
      button = GetButton(index)
      button.itemID = entry.itemID
      button.itemName = entry.name
      button.icon:SetTexture(entry.icon)
      button.count:SetText(entry.count > 1 and entry.count or "")
      NS.WireItemButton(button, entry.itemID)

      button:ClearAllPoints()
      if vertical and upward then
        if previous then
          button:SetPoint("BOTTOM", previous, "TOP", 0, 4 + spacing)
        else
          button:SetPoint("BOTTOM", menu, "BOTTOM", 0, 0)
        end
      elseif vertical then
        if previous then
          button:SetPoint("TOP", previous, "BOTTOM", 0, -(4 + spacing))
        else
          button:SetPoint("TOP", menu, "TOP", 0, 0)
        end
      elseif previous then
        button:SetPoint("LEFT", previous, "RIGHT", 4 + spacing, 0)
      else
        button:SetPoint("LEFT", menu, "LEFT", 0, 0)
      end
      button:Show()
      previous = button
    elseif button then
      button.itemID = nil
      button:Hide()
    end
  end

  shown = entries
  local step = ICON_SIZE + 4 + spacing
  local length = math.max(1, #entries * step - spacing - 4)
  if vertical then
    menu:SetSize(ICON_SIZE, length)
  else
    menu:SetSize(length, ICON_SIZE)
  end
  menu:SetScale(NS.DB().menuScale or 1.0)

  -- L'ancrage se fige ici : en combat, plus question de déplacer la barre.
  local parent = ParentButton()
  local position = NS.MENU_POSITIONS[NS.DB().menuPosition] or NS.MENU_POSITIONS.RIGHT
  menu:ClearAllPoints()
  if parent then
    menu:SetPoint(position[1], parent, position[2], position[3], position[4])
  else
    menu:SetPoint("CENTER")
  end

  return #entries > 0
end

-- =========================================================
-- OUVERTURE / FERMETURE
-- =========================================================
-- En combat, Show/Hide sont interdits sur la barre (elle contient des boutons
-- sécurisés), mais SetAlpha reste permis. À l'entrée en combat la barre est
-- donc affichée, transparente si elle était fermée, et c'est son opacité qui
-- fait office d'ouverture tant que dure le combat. À la sortie, on revient à
-- un vrai Show/Hide.
local combatOpen = false
local combatFade = false   -- barre posée : elle s'ouvre par l'opacité
local closeAfterCombat = false
local closing = false      -- fondu de fermeture en cours (hors combat)

-- =========================================================
-- ANIMATIONS (Skin.lua)
-- =========================================================
-- SetAlpha reste permis en combat, même sur des boutons sécurisés : seules
-- les opacités bougent ici, jamais la position, la taille ni Show/Hide.
local S = NS.Skin
local STAGGER, ICON_FADE = 0.035, 0.16

local function IconAlpha(alpha)
  for index = 1, #shown do
    local button = _G["PoisonUpForever_Item" .. index]
    if button then button:SetAlpha(alpha) end
  end
end

-- Ouverture : les icônes apparaissent l'une après l'autre en fondu, depuis le
-- bouton.
local function FadeIn()
  closing = false
  menu:SetAlpha(1)
  IconAlpha(0)
  local count = #shown
  local total = ICON_FADE + STAGGER * math.max(0, count - 1)
  S.Tween(menu, { dur = total, from = 0, to = total, ease = "linear", set = function(t)
    for index = 1, count do
      local button = _G["PoisonUpForever_Item" .. index]
      if button then
        local p = math.max(0, math.min(1, (t - (index - 1) * STAGGER) / ICON_FADE))
        button:SetAlpha(S.Ease.outCubic(p))
      end
    end
  end, done = function() IconAlpha(1) end })
end

-- Fermeture : toute la barre s'efface, puis done().
local function FadeOut(done)
  IconAlpha(1)
  S.Tween(menu, { dur = 0.18, from = menu:GetAlpha(), to = 0, set = function(v)
    menu:SetAlpha(v)
  end, done = done })
end

local function Frozen() return combatFade or InCombatLockdown() end

function NS.MenuShown()
  if Frozen() then return menu:IsShown() and combatOpen end
  return menu:IsShown() and not closing
end

-- silent : pas de message quand les sacs sont vides (ouverture au survol).
function NS.OpenMenu(silent)
  if not NS.IsEnabled() then return end
  if Frozen() then
    if not combatFade or not menu:IsShown() or #shown == 0 then return end
    combatOpen = true
    FadeIn()
    return
  end
  if not NS.BuildMenu() then
    if not silent then NS.Print(L.EMPTY) end
    return
  end
  menu:Show()
  FadeIn()
end

function NS.CloseMenu()
  if Frozen() then
    if not combatFade then
      -- Impossible de la masquer maintenant, et l'effacer laisserait une zone
      -- invisible qui capte les clics : elle se fermera à la fin du combat.
      closeAfterCombat = true
      return
    end
    combatOpen = false
    FadeOut()
    return
  end
  if not menu:IsShown() or closing then return end
  closing = true
  FadeOut(function()
    closing = false
    -- Le combat a pu commencer pendant le fondu : Hide n'est alors plus
    -- permis, la barre reste là, transparente.
    if InCombatLockdown() then return end
    menu:Hide()
    menu:SetAlpha(1)
  end)
end

function NS.ToggleMenu()
  -- Barre figée : on le dit, plutôt qu'un clic sans effet.
  if InCombatLockdown() and not combatFade then
    if NS.MenuShown() then NS.CloseMenu() end
    if NS.IsEnabled() and not NS.Throttle("menuCombat", 3) then NS.Print(L.COMBAT_LATER) end
    return
  end
  if NS.MenuShown() then NS.CloseMenu() else NS.OpenMenu() end
end

-- Appelé sur PLAYER_REGEN_DISABLED, dernier instant où Show est permis.
function NS.MenuEnterCombat()
  -- Déjà posée (NS.PrepareMenu) : la relire la croirait ouverte.
  if combatFade or InCombatLockdown() then return end
  if #shown == 0 then NS.BuildMenu() end
  combatOpen = menu:IsShown() and not closing
  if closing then
    S.StopTween(menu)
    closing = false
  end
  combatFade = NS.IsEnabled() and #shown > 0
  closeAfterCombat = false
  if combatFade then
    if not combatOpen then menu:SetAlpha(0) end
    menu:Show()
  elseif not combatOpen then
    menu:Hide()
    menu:SetAlpha(1)
  end
end

-- Appelé à la connexion et après un /reload. Rechargée en plein combat, l'UI ne
-- reçoit pas PLAYER_REGEN_DISABLED : la barre est posée ici, tant que le jeu
-- permet encore Show.
function NS.PrepareMenu()
  if InCombatLockdown() then return end
  NS.BuildMenu()
  if UnitAffectingCombat("player") then NS.MenuEnterCombat() end
end

-- Appelé sur PLAYER_REGEN_ENABLED : la barre retrouve un état normal.
function NS.MenuLeaveCombat()
  S.StopTween(menu)
  IconAlpha(1)
  menu:SetAlpha(1)
  if closeAfterCombat or not combatOpen then menu:Hide() end
  combatFade, closeAfterCombat = false, false
end

-- Fermeture au survol sortant, avec un court délai pour laisser au curseur le
-- temps de passer du bouton à la rangée, et d'une icône à l'autre.
local closeTimer
function NS.ScheduleAutoClose()
  if closeTimer then closeTimer:Cancel() end
  closeTimer = C_Timer.NewTimer(0.35, function()
    closeTimer = nil
    if not NS.DB().menuOnHover or InCombatLockdown() then return end
    for index = 1, #shown do
      local button = _G["PoisonUpForever_Item" .. index]
      if button and button:IsMouseOver() then return end
    end
    if NS.button and NS.button:IsMouseOver() then return end
    if NS.minimapButton and NS.minimapButton:IsMouseOver() then return end
    NS.CloseMenu()
  end)
end

-- Reconstruit la barre dès que les sacs ou les réglages changent, qu'elle soit
-- ouverte ou non : c'est ce qui la rend utilisable en combat, où plus rien ne
-- peut être préparé.
function NS.RefreshSecureState()
  if InCombatLockdown() then return end
  NS.BuildMenu()
  -- Lanceurs de sorts : l'addon s'active ou se masque selon les huiles en
  -- sac, il faut donc revoir la visibilité des boutons.
  if NS.UpdateButtons then NS.UpdateButtons() end
  if NS.UpdateQuickMacro then NS.UpdateQuickMacro() end
end
