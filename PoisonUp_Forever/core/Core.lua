-- Core.lua - PoisonUp (Forever) - par Daeler
-- Modèle de données (ce qu'il y a dans les sacs, ce qu'il y a sur les armes)
-- et fabrication des macros sécurisées.

local ADDON_NAME, NS = ...
local L = NS.L

NS.inventory = {}       -- liste ordonnée des consommables disponibles
NS.dirty = true         -- le modèle doit-il être reconstruit ?

-- =========================================================
-- INFOS OBJET
-- =========================================================
local function ItemInfo(itemID)
  local name = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(itemID)
  if not name then
    name = GetItemInfo and GetItemInfo(itemID) or nil
  end
  if not name then NS.RequestItemName(itemID) end
  local icon
  if C_Item and C_Item.GetItemIconByID then
    icon = C_Item.GetItemIconByID(itemID)
  end
  if not icon and GetItemIcon then
    icon = GetItemIcon(itemID)
  end
  return name, icon or 134400
end
NS.ItemInfo = ItemInfo

-- =========================================================
-- CONSTRUCTION DU MODÈLE
-- =========================================================
-- Le principe de la version TBC est conservé : on n'affiche que ce que le
-- joueur porte, groupé par type de poison, du meilleur rang au moins bon.
function NS.RebuildInventory()
  local counts, where = NS.ScanBags()
  local perCategory = {}

  for itemID, count in pairs(counts) do
    local index = NS.ITEM_INDEX[itemID]
    if index and NS.CategoryVisible(index.category) then
      local name, icon = ItemInfo(itemID)
      local at = where[itemID] or {}
      perCategory[index.category] = perCategory[index.category] or {}
      table.insert(perCategory[index.category], {
        itemID = itemID,
        rank = index.rank,
        count = count,
        name = name or ("item:" .. itemID),
        icon = icon,
        category = index.category,
        bag = at.bag,
        slot = at.slot,
      })
    end
  end

  local list = {}
  -- L'ordre des types peut être réarrangé par le joueur (Button Sorting).
  for _, category in ipairs(NS.OrderedCategories()) do
    local entries = perCategory[category]
    if entries then
      -- rang décroissant : le plus haut rang possédé arrive en tête
      table.sort(entries, function(a, b) return a.rank > b.rank end)
      for position, entry in ipairs(entries) do
        entry.best = (position == 1)
        list[#list + 1] = entry
      end
    end
  end

  NS.inventory = list
  NS.dirty = false
  return list
end

function NS.Inventory()
  if NS.dirty then NS.RebuildInventory() end
  return NS.inventory
end

function NS.FindEntry(itemID)
  for _, entry in ipairs(NS.Inventory()) do
    if entry.itemID == itemID then return entry end
  end
end

-- =========================================================
-- APPLICATION DU POISON
-- =========================================================
-- Appliquer un poison est une action protégée : impossible depuis du Lua
-- (le client lève ADDON_ACTION_FORBIDDEN), il faut un clic du joueur sur un
-- bouton sécurisé. Comme la version TBC : "/use <objet>" met le poison
-- sur le curseur, "/use 16" le dépose sur l'arme. Voir NS.WireSlot plus bas
-- pour les différentes façons de câbler ça sur le bouton.
-- Validation automatique de la fenêtre « Remplacer l'enchantement ? ».
-- Avant, la macro finissait par « /click StaticPopup1Button1 » : elle validait
-- la PREMIÈRE fenêtre de confirmation affichée, quelle qu'elle soit
-- (invitation de groupe, résurrection, objet lié...). Elle clique désormais
-- ce bouton invisible, qui ne valide que la fenêtre de remplacement
-- d'enchantement et ignore toutes les autres.
local REPLACE_POPUPS = { REPLACE_ENCHANT = true }

local function AcceptButton(popup, index)
  return _G["StaticPopup" .. index .. "Button1"] or popup.button1
    or (popup.GetButton1 and popup:GetButton1())
    or (popup.ButtonContainer and popup.ButtonContainer.Button1)
end

local confirm = CreateFrame("Button", "PoisonUpForever_Confirm", UIParent)
confirm:Hide()
confirm:SetScript("OnClick", function()
  for index = 1, (STATICPOPUP_NUMDIALOGS or 4) do
    local popup = _G["StaticPopup" .. index]
    if popup and popup:IsShown() then
      if REPLACE_POPUPS[popup.which] then
        local accept = AcceptButton(popup, index)
        if accept and accept:IsShown() then accept:Click() end
        return
      end
      NS.Debug("popup ignored: " .. tostring(popup.which))
    end
  end
end)

local CONFIRM_MACRO = "/click PoisonUpForever_Confirm"

local function ConfirmLine()
  return NS.DB().autoConfirm and ("\n" .. CONFIRM_MACRO) or ""
end

-- Comment désigner l'objet dans la macro. La version TBC écrivait le
-- NOM de l'objet ("/use Poison instantané VI") : certaines versions du parseur
-- de macros ne reconnaissent pas la forme "item:1234", donc on privilégie le
-- nom dès que le client nous l'a donné, avec repli sur l'identifiant.
function NS.ItemRef(itemID)
  if NS.DB().useItemName then
    local name = ItemInfo(itemID)
    if name and name ~= "" then return name end
  end
  return "item:" .. itemID
end

-- Ligne de sonde ajoutée aux macros en mode debug : voir core/Debug.lua.
local function DebugLine(itemID)
  return NS.DebugLine and NS.DebugLine(itemID) or ""
end

-- La séquence appliquée à une main : "/use <objet>" met le poison sur le
-- curseur, "/use 16" (ou 17) le dépose sur l'arme.
function NS.MacroFor(itemID, slot)
  return string.format("/use %s\n/use %d%s", NS.ItemRef(itemID), slot, ConfirmLine())
end

-- =========================================================
-- CÂBLAGE DES BOUTONS SÉCURISÉS
-- =========================================================
-- Appliquer un poison ne peut se faire que depuis un bouton sécurisé, et la
-- séquence est celle de la version TBC : "/use <objet>" met le poison sur
-- le curseur, "/use 16" (ou 17) le dépose sur l'arme. Le texte vit sur
-- l'attribut du bouton ; rien n'est écrit dans la liste de macros du joueur.
--
-- ATTENTION, le piège de ce client : ses boutons sécurisés agissent à
-- l'ENFONCEMENT du bouton de souris. Un bouton enregistré avec
-- RegisterForClicks("AnyUp") reçoit bien le clic — PreClick, OnClick et
-- PostClick partent tous — mais le gestionnaire sécurisé ressort à sa première
-- ligne, sans même lire son attribut "type", et sans aucun message d'erreur.
-- D'où l'obligation d'enregistrer "AnyDown" en plus. Voir Menu.lua.
--
-- Les attributs sont posés à la fois suffixés par bouton (type1 = clic gauche,
-- type2 = clic droit) et non suffixés, la macro non suffixée distinguant
-- elle-même les mains avec [button:1] / [button:2] : selon le client, l'une ou
-- l'autre voie est empruntée, et les deux donnent le même résultat.
local function ClearWiring(button, suffix)
  for _, attribute in ipairs({ "type", "item", "target-slot", "macrotext" }) do
    button:SetAttribute(attribute .. suffix, nil)
  end
end

-- suffix : "1" (clic gauche), "2" (clic droit) ou "3" (clic milieu).
function NS.WireSlot(button, suffix, itemID, slot)
  if InCombatLockdown() then return false end
  ClearWiring(button, suffix)
  if not itemID then return false end
  button:SetAttribute("type" .. suffix, "macro")
  button:SetAttribute("macrotext" .. suffix,
    NS.MacroFor(itemID, slot) .. DebugLine(itemID))
  return true
end

-- Câble les deux mains sur un bouton du menu.
function NS.WireItemButton(button, itemID)
  if InCombatLockdown() then return false end

  NS.WireSlot(button, "1", itemID, NS.SLOT_MAINHAND)
  NS.WireSlot(button, "2", itemID, NS.SLOT_OFFHAND)

  local ref = NS.ItemRef(itemID)
  button:SetAttribute("type", "macro")
  button:SetAttribute("macrotext", table.concat({
    "/use [button:2] " .. ref,
    "/use [button:2] " .. NS.SLOT_OFFHAND,
    "/use [button:1] " .. ref,
    "/use [button:1] " .. NS.SLOT_MAINHAND,
  }, "\n") .. ConfirmLine() .. DebugLine(itemID))

  -- Maj + clic mémorise le favori au lieu d'appliquer : une valeur vide sur
  -- les attributs préfixés "shift-" neutralise l'action.
  button:SetAttribute("shift-type", "")
  button:SetAttribute("shift-type1", "")
  button:SetAttribute("shift-type2", "")
  return true
end

-- =========================================================
-- BOUTON RAPIDE : LES QUATRE JEUX DE POISONS
-- =========================================================
-- Reprise du « bouton rapide » de la version TBC : un seul bouton applique les
-- deux mains d'un coup, et le jeu appliqué dépend du modificateur tenu.
--
-- Les modificateurs, eux, sont bien transmis sur ce client (ils ne dépendent
-- pas du bouton de souris cliqué), donc [modifier:shift] et compagnie
-- fonctionnent. Clic gauche = main droite, clic droit = main gauche, comme
-- dans le menu.
local PRESET_CONDITION = {
  default = "nomodifier",
  shift = "modifier:shift",
  ctrl = "modifier:ctrl",
  alt = "modifier:alt",
}

function NS.QuickMacro()
  local lines, any = {}, false

  -- Main gauche d'abord (clic droit), puis main droite : l'ordre de la version
  -- TBC, pour que la dernière confirmation concerne la main droite.
  for _, hand in ipairs({
    { key = "oh", button = "button:2", slot = NS.SLOT_OFFHAND },
    { key = "mh", button = "button:1", slot = NS.SLOT_MAINHAND },
  }) do
    local used = false
    for _, preset in ipairs(NS.PRESET_KEYS) do
      local itemID = NS.Preset(preset)[hand.key]
      if itemID then
        lines[#lines + 1] = string.format("/use [%s,%s] %s",
          PRESET_CONDITION[preset], hand.button, NS.ItemRef(itemID))
        used, any = true, true
      end
    end
    if used then
      lines[#lines + 1] = string.format("/use [%s] %d", hand.button, hand.slot)
    end
  end

  if not any then return nil end
  if NS.DB().autoConfirm then
    lines[#lines + 1] = CONFIRM_MACRO
  end
  return table.concat(lines, "\n")
end

-- Résumé lisible d'un jeu, pour les infobulles.
function NS.PresetLabel(key)
  local preset = NS.Preset(key)
  local parts = {}
  if preset.mh then
    parts[#parts + 1] = L.MAINHAND .. " : " .. (ItemInfo(preset.mh) or preset.mh)
  end
  if preset.oh then
    parts[#parts + 1] = L.OFFHAND .. " : " .. (ItemInfo(preset.oh) or preset.oh)
  end
  if #parts == 0 then return nil end
  return table.concat(parts, "  |  ")
end

-- Annonce dans le chat, option « Afficher les poisons choisis sur le chat ».
function NS.Announce(itemID, slot)
  if not NS.DB().announceChat then return end
  local name = ItemInfo(itemID) or ("item:" .. itemID)
  local hand = (slot == NS.SLOT_OFFHAND) and L.OFFHAND or L.MAINHAND
  NS.Print(string.format(L.APPLIED, name, hand))
end

-- L'annonce attend que l'application ait réussi : avant, elle partait dès le
-- clic, même si l'incantation était refusée ou interrompue. Deux preuves
-- possibles : le sort de l'objet a abouti, ou l'enchantement de l'arme vient
-- d'être renouvelé (relevé de chaque seconde).
local APPLY_TIMEOUT = 10
local pending

local function EnchantOf(state, hand, itemID)
  local slot = state and state[hand] or {}
  local index = NS.ITEM_INDEX[itemID]
  if index and index.kind == "poison" then return slot end
  return slot.stone or {}
end

function NS.BeginApply(itemID, hand)
  local slot = EnchantOf(NS.enchantState, hand, itemID)
  pending = {
    itemID = itemID, hand = hand, at = GetTime(),
    before = slot.active and slot.remaining or 0,
  }
end

local function ApplySucceeded()
  local done = pending
  pending = nil
  if NS.DB().overwritePresets then
    NS.Presets().default[done.hand] = done.itemID
    if NS.UpdateQuickMacro then NS.UpdateQuickMacro() end
    if NS.RefreshOptions then NS.RefreshOptions() end
  end
  NS.RememberUsed(done.itemID, done.hand)
  NS.Announce(done.itemID, done.hand == "oh" and NS.SLOT_OFFHAND or NS.SLOT_MAINHAND)
end

local function PendingAlive()
  if pending and GetTime() - pending.at > APPLY_TIMEOUT then pending = nil end
  return pending ~= nil
end

local function CheckApplied(state)
  if not PendingAlive() then return end
  local slot = EnchantOf(state, pending.hand, pending.itemID)
  if slot.active and (slot.remaining or 0) >= pending.before + 30 then ApplySucceeded() end
end

local castFrame = CreateFrame("Frame")
if castFrame.RegisterUnitEvent then
  pcall(castFrame.RegisterUnitEvent, castFrame, "UNIT_SPELLCAST_SUCCEEDED", "player")
end
castFrame:SetScript("OnEvent", function(_, _, unit, _, spellID)
  if unit ~= "player" or not PendingAlive() then return end
  if issecretvalue and issecretvalue(spellID) then return end
  if not (C_Item and C_Item.GetItemSpell) then return end
  local ok, _, itemSpell = pcall(C_Item.GetItemSpell, pending.itemID)
  if ok and itemSpell and itemSpell == spellID then ApplySucceeded() end
end)

-- Décrit le câblage d'un bouton, pour /poisonup status et le mode debug.
function NS.DescribeWiring(button, suffix)
  local macrotext = button:GetAttribute("macrotext" .. suffix)
  return string.format("type%s=%s macro%s=%s",
    suffix, tostring(button:GetAttribute("type" .. suffix)),
    suffix, macrotext and L.MACRO_CHARS:format(#macrotext) or "nil")
end


-- Enregistre un poison dans un jeu, pour une main donnée.
-- hand vaut "mh" (main droite) ou "oh" (main gauche) ; itemID nil efface.
function NS.SetPresetItem(presetKey, hand, itemID)
  local preset = NS.Presets()[presetKey]
  if not preset then return false end
  preset[hand] = itemID
  local label = NS.PresetLabel(presetKey)
  NS.Print(string.format(L.PRESET_SET, L["PRESET_" .. presetKey:upper()],
    label or L.NONE_SET))
  if NS.UpdateQuickMacro then NS.UpdateQuickMacro() end
  if NS.RefreshOptions then NS.RefreshOptions() end
  return true
end

-- =========================================================
-- SURVEILLANCE DES ENCHANTEMENTS
-- =========================================================
-- Ajout par rapport à la version TBC : au lieu d'un simple minuteur
-- affiché, on prévient quand une arme tombe à sec ou approche de l'expiration.
-- Étape déjà annoncée pour chaque main : false, "soon" (bientôt expiré) ou
-- "expired" (plus rien). Deux étapes distinctes : avant, l'alerte « bientôt »
-- faisait taire celle de l'expiration.
local warned = { mh = false, oh = false }
-- Alerte « charges basses », séparée de celle du temps : elle se déclenche
-- une fois quand les charges passent sous le seuil.
local chargeWarned = { mh = false, oh = false }

-- Délai de grâce après une connexion, un /reload ou un écran de chargement :
-- l'état des armes (infobulle) n'est pas encore lisible, et l'addon prenait
-- un poison bien présent pour expiré, d'où un avertissement fugace à chaque
-- connexion. Rien n'est signalé pendant ces quelques secondes.
local GRACE_SECONDS = 10
local graceUntil = GetTime() + GRACE_SECONDS
local graceFrame = CreateFrame("Frame")
graceFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
graceFrame:SetScript("OnEvent", function()
  graceUntil = GetTime() + GRACE_SECONDS
  warned.mh, warned.oh = false, false
  chargeWarned.mh, chargeWarned.oh = false, false
end)

-- Sons d'alerte au choix (onglet Timer). Les identifiants numériques servent
-- de secours si la constante SOUNDKIT n'existe pas sur le client.
NS.ALERT_SOUNDS = {
  { key = "ding",    label = "SOUND_DING",    kit = "TELL_MESSAGE",          id = 3081 },
  { key = "ping",    label = "SOUND_PING",    kit = "MAP_PING",              id = 3175 },
  { key = "bell",    label = "SOUND_BELL",    kit = "ALARM_CLOCK_WARNING_3", id = 12889 },
  { key = "warning", label = "SOUND_WARNING", kit = "RAID_WARNING",          id = 8959 },
}

function NS.PlayAlertSound(key)
  key = key or NS.DB().warnSoundKey
  local chosen = NS.ALERT_SOUNDS[1]
  for _, sound in ipairs(NS.ALERT_SOUNDS) do
    if sound.key == key then chosen = sound break end
  end
  local id = (SOUNDKIT and SOUNDKIT[chosen.kit]) or chosen.id
  pcall(PlaySound, id, "Master")
end

local function SlotLabel(key)
  return (key == "mh") and L.MAINHAND or L.OFFHAND
end

local function SlotIndex(key)
  return (key == "mh") and NS.SLOT_MAINHAND or NS.SLOT_OFFHAND
end

-- Les trois canaux d'avertissement de l'onglet Timer sont indépendants :
-- chat, cadre d'erreur rouge en haut de l'écran, et cadre d'aura.
function NS.Alert(message)
  local db = NS.DB()
  if db.warnChat then NS.Print(message) end
  if db.warnError and UIErrorsFrame then
    UIErrorsFrame:AddMessage(message, 1, 0.3, 0.3, 1, 5)
  end
  if db.warnAura and NS.ShowAura then NS.ShowAura(message) end
  if db.warnSound then NS.PlayAlertSound() end
  if NS.FlashButton then NS.FlashButton() end
end

-- « Ignorer les avertissements lors de la pêche » : inutile de rappeler qu'un
-- poison expire quand on ne frappe rien.
-- GetItemInfo n'existe pas comme global sur ce client, et son nom de
-- sous-type dépend de la langue : on passe par la classification numérique.
-- Classe 2 = arme, sous-classe 20 = canne à pêche.
local WEAPON_CLASS, FISHING_POLE_SUBCLASS = 2, 20

local function Fishing()
  local mainHand = GetInventoryItemID and GetInventoryItemID("player", NS.SLOT_MAINHAND)
  if not mainHand then return false end
  if not (C_Item and C_Item.GetItemInfoInstant) then return false end

  local ok, _, _, _, _, _, classID, subclassID =
    pcall(C_Item.GetItemInfoInstant, mainHand)
  return ok and classID == WEAPON_CLASS and subclassID == FISHING_POLE_SUBCLASS
end

-- Instance au sens large : donjon, raid, arène ou champ de bataille.
-- Le type est vérifié en plus du booléen, qui n'est pas fiable sur tous les
-- clients.
local function InInstance()
  if not IsInInstance then return false end
  local inInstance, instanceType = IsInInstance()
  if not inInstance then return false end
  return instanceType == nil or instanceType ~= "none"
end

-- Filtres de contexte de l'onglet Timer (pêche, instance seulement), partagés
-- par les alertes et les carrés d'arme : sans ça, les carrés s'affichaient
-- partout malgré l'option « instance seulement ».
function NS.WarningContextAllowed()
  local db = NS.DB()
  if db.ignoreFishing and Fishing() then return false end
  if db.warnInstanceOnly and not InInstance() then return false end
  return true
end

local function WarningsAllowed()
  local db = NS.DB()
  if not db.warnEnabled or not NS.IsEnabled() then return false end
  return NS.WarningContextAllowed()
end

function NS.CheckEnchants()
  local state = NS.WeaponEnchants()
  NS.enchantState = state
  CheckApplied(state)

  if not WarningsAllowed() then return state end
  if GetTime() < graceUntil then return state end
  local db = NS.DB()
  local threshold = (db.warnMinutes or 2) * 60
  -- Même seuil que les carrés d'arme (liste de l'onglet Timer, 0 = jamais).
  local chargeThreshold = db.indicatorWarnCharges or 0

  for _, key in ipairs({ "mh", "oh" }) do
    local watched = (key == "mh") and db.checkMainHand or db.checkOffHand
    local slot = NS.TrackedEnchant(state[key])
    if not watched or not NS.HasWeapon(SlotIndex(key)) then
      warned[key] = false
      chargeWarned[key] = false
    elseif not slot.active then
      chargeWarned[key] = false
      if warned[key] ~= "expired" then
        NS.Alert(string.format(L.WARN_EXPIRED, SlotLabel(key)))
        warned[key] = "expired"
      end
    elseif (slot.remaining or 0) <= threshold then
      if not warned[key] then
        NS.Alert(string.format(L.WARN_SOON, SlotLabel(key), NS.FormatTime(slot.remaining)))
      end
      warned[key] = "soon"
    else
      warned[key] = false
      local charges = slot.charges
      if charges and chargeThreshold > 0 and charges <= chargeThreshold then
        if not chargeWarned[key] then
          NS.Alert(string.format(L.WARN_CHARGES, SlotLabel(key), charges))
          chargeWarned[key] = true
        end
      else
        chargeWarned[key] = false
      end
    end
  end

  return state
end

-- =========================================================
-- STOCK BAS
-- =========================================================
-- Prévient quand il ne reste presque plus, dans les sacs, d'un consommable
-- qu'on utilise : ceux du jeu « Défaut » et les derniers appliqués depuis la
-- barre. Une seule alerte par objet, jusqu'à ce que le stock remonte.
local stockWarned = {}

function NS.RememberUsed(itemID, hand)
  if type(PoisonUpCharDB_Forever) ~= "table" then PoisonUpCharDB_Forever = {} end
  local char = PoisonUpCharDB_Forever
  char.lastUsed = type(char.lastUsed) == "table" and char.lastUsed or {}
  char.lastUsed[hand] = itemID
end

local function WatchedItems()
  local items, seen = {}, {}
  local function add(itemID)
    if type(itemID) == "number" and not seen[itemID] then
      seen[itemID] = true
      items[#items + 1] = itemID
    end
  end
  local default = NS.Preset("default")
  add(default.mh); add(default.oh)
  local char = PoisonUpCharDB_Forever
  local used = type(char) == "table" and type(char.lastUsed) == "table" and char.lastUsed or {}
  add(used.mh); add(used.oh)
  return items
end

function NS.CheckStock()
  local db = NS.DB()
  local limit = db.stockWarn or 0
  if limit <= 0 or not db.warnEnabled or not NS.IsEnabled() then return end
  -- Sacs pas encore tous lus juste après la connexion.
  if GetTime() < graceUntil then return end
  local counts = NS.ScanBags()
  for _, itemID in ipairs(WatchedItems()) do
    local count = counts[itemID] or 0
    if count > limit then
      stockWarned[itemID] = nil
    elseif not stockWarned[itemID] and ItemInfo(itemID) then
      -- Sans nom (objet plus en sac, pas encore chargé par le jeu), l'alerte
      -- attend : ItemInfo l'a demandé, et sa réception relance ce contrôle.
      stockWarned[itemID] = true
      local name = ItemInfo(itemID)
      local message = count == 0 and L.STOCK_EMPTY:format(name)
        or L.STOCK_LOW:format(count, name)
      if db.warnChat then NS.Print(message) end
      if db.warnError and UIErrorsFrame then
        UIErrorsFrame:AddMessage(message, 1, 0.82, 0, 1, 5)
      end
    end
  end
end

-- =========================================================
-- ÉVÉNEMENTS
-- =========================================================
local core = CreateFrame("Frame", "PoisonUpForever_Core")

NS.RegisterEvents(core, {
  "PLAYER_LOGIN",
  "BAG_UPDATE_DELAYED",
  "UNIT_INVENTORY_CHANGED",
  "PLAYER_EQUIPMENT_CHANGED",
  "PLAYER_REGEN_ENABLED",
  "PLAYER_REGEN_DISABLED",
  "GET_ITEM_INFO_RECEIVED",
  "ITEM_DATA_LOAD_RESULT",
})

-- Reconstruction regroupée : dehors, les événements d'objets et d'inventaire
-- arrivent en rafales (joueurs alentour, infobulles d'autres addons). Une
-- seule reconstruction par rafale au lieu d'une par événement.
local refreshPending = false
local function ScheduleRefresh()
  NS.dirty = true
  if refreshPending then return end
  refreshPending = true
  C_Timer.After(0.2, function()
    refreshPending = false
    if NS.RefreshSecureState then NS.RefreshSecureState() end
    pcall(NS.CheckStock)
    -- Les listes de sets affichent les noms dès qu'ils arrivent.
    local options = _G["PoisonUpForever_Options"]
    if options and options:IsShown() then NS.RefreshOptions() end
  end)
end

-- Buffs du joueur : le carré Furie-des-vents suit le totem tout de suite au
-- lieu d'attendre le prochain tic. Regroupé, UNIT_AURA part en rafale en combat.
local auraPending = false
local auraFrame = CreateFrame("Frame")
if auraFrame.RegisterUnitEvent then
  pcall(auraFrame.RegisterUnitEvent, auraFrame, "UNIT_AURA", "player")
else
  NS.RegisterEvents(auraFrame, { "UNIT_AURA" })
end
auraFrame:SetScript("OnEvent", function(_, _, unit)
  if unit ~= "player" or auraPending then return end
  if not NS.DB().showWindfuryIndicator then return end
  auraPending = true
  C_Timer.After(0.25, function()
    auraPending = false
    pcall(NS.CheckEnchants)
    if NS.UpdateIndicators then pcall(NS.UpdateIndicators) end
  end)
end)

core:SetScript("OnEvent", function(_, event, arg1)
  -- Seul l'inventaire du joueur nous concerne : l'événement part aussi pour
  -- les autres unités (groupe, joueurs proches).
  if event == "UNIT_INVENTORY_CHANGED" and arg1 ~= "player" then return end
  -- Seuls nos poisons / pierres / huiles nous intéressent ; et tant que
  -- leurs noms manquent, le cache des noms de poison est à refaire.
  if event == "GET_ITEM_INFO_RECEIVED" or event == "ITEM_DATA_LOAD_RESULT" then
    if not (arg1 and NS.ITEM_INDEX and NS.ITEM_INDEX[arg1]) then return end
    if NS.ResetPoisonNames then NS.ResetPoisonNames() end
    ScheduleRefresh()
    return
  end
  if event == "PLAYER_REGEN_DISABLED" then
    -- Un bouton sécurisé en plein glisser resterait collé à la souris : on le
    -- pose ici, dernier instant où c'est permis.
    for _, button in ipairs({ NS.button, NS.quickButton }) do
      local stop = button.isMoving and button:GetScript("OnDragStop")
      if stop then pcall(stop, button) end
    end
    -- Option « Masquer automatiquement lors de l'entrée en combat ».
    if NS.DB().hideInCombat and NS.CloseMenu then NS.CloseMenu() end
    if NS.MenuEnterCombat then NS.MenuEnterCombat() end
    -- État relu tout de suite : le carré doit apparaître dès l'engagement,
    -- sans attendre le prochain tic du minuteur.
    pcall(NS.CheckEnchants)
    if NS.UpdateIndicators then pcall(NS.UpdateIndicators) end
    return
  end
  if event == "PLAYER_REGEN_ENABLED" and NS.MenuLeaveCombat then
    NS.MenuLeaveCombat()
  end
  if event == "PLAYER_REGEN_ENABLED" and NS.buttonsPending and NS.UpdateButtons then
    pcall(NS.UpdateButtons)
  end
  if event == "PLAYER_REGEN_ENABLED" and NS.UpdateIndicators then
    pcall(NS.UpdateIndicators)
  end
  NS.dirty = true
  if event == "PLAYER_LOGIN" then
    if NS.Boot then NS.Boot() end
    return
  end
  -- PLAYER_REGEN_ENABLED compris : les attributs sécurisés n'ont pas pu être
  -- écrits pendant le combat, on rattrape le retard dès la sortie.
  ScheduleRefresh()
end)

-- Le temps restant n'émet aucun événement : il faut l'interroger. Une seconde
-- de période suffit largement et reste négligeable côté performances.
-- Chaque étape est protégée : une erreur dans l'une ne doit pas arrêter les
-- autres (les carrés restaient figés). L'erreur est signalée une seule fois.
local tickErrors = {}
-- Mesure de chaque étape (/poisonup perf) : pire temps et moyenne, en ms.
NS.perf = {}
local clock = debugprofilestop
local function SafeStep(name, fn)
  if type(fn) ~= "function" then return end
  local start = clock and clock()
  local ok, err = pcall(fn)
  if start then
    local spent = clock() - start
    local entry = NS.perf[name]
    if not entry then
      entry = { max = 0, total = 0, count = 0 }
      NS.perf[name] = entry
    end
    entry.count = entry.count + 1
    entry.total = entry.total + spent
    if spent > entry.max then entry.max = spent end
  end
  if not ok and not tickErrors[name] then
    tickErrors[name] = true
    -- Gardée aussi dans les variables sauvegardées, lisible après un /reload.
    local db = NS.DB()
    db.tickErrors = db.tickErrors or {}
    db.tickErrors[name] = tostring(err)
    NS.Print("|cffff4040" .. L.TICK_ERROR:format(L[name] or name) .. "|r : " .. tostring(err))
  end
end

-- Au repos (addon désactivé pour ce personnage), une dernière passe masque
-- minuteurs et carrés, puis le minuteur ne fait plus rien jusqu'à la
-- réactivation.
local idle = false
C_Timer.NewTicker(1, function()
  local active = NS.IsEnabled()
  if not active and idle then return end
  idle = not active
  SafeStep("STEP_ENCHANTS", NS.CheckEnchants)
  SafeStep("STEP_TIMERS", NS.UpdateTimers)
  SafeStep("STEP_INDICATORS", NS.UpdateIndicators)
end)
