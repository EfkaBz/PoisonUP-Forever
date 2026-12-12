-- Skin.lua - PoisonUp (Forever) - par Daeler
-- Habillage maison, sans aucun template de Blizzard : fenêtres arrondies en
-- dégradé avec ombre et halo, lueur intérieure qui respire, animations
-- adoucies (ouverture, fermeture, survols, sections), le tout dans les verts
-- toxiques de l'icône. Même moteur que Books on map.
local ADDON, ns = ...

local S = {}
ns.Skin = S

local WHITE = "Interface\\Buttons\\WHITE8x8"
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\adds\\UI\\"
S.MEDIA = MEDIA

-- Palette ------------------------------------------------------------------
local function hex(h)
  return { tonumber(h:sub(2, 3), 16) / 255, tonumber(h:sub(4, 5), 16) / 255, tonumber(h:sub(6, 7), 16) / 255, 1 }
end

local C = {
  bg1      = hex("#2C1D12"), -- window gradient, top (old leather)
  bg2      = hex("#140D08"), -- window gradient, bottom
  well     = hex("#0E0906"), -- inside of boxes, checkboxes, tracks
  trim     = hex("#7A5A32"), -- borders (tarnished bronze)
  ring     = hex("#B08A4E"), -- active / hover border
  rule     = { 0.30, 0.22, 0.12, 1 }, -- dividers
  bar      = { 0, 0, 0, 0.30 },
  gold     = hex("#E6C47E"), -- accent: gilded titles and values
  text     = hex("#EADCBC"), -- parchment ink
  muted    = hex("#9A8766"),
  dim      = hex("#A69472"),
  good     = hex("#7BE04A"),
  bad      = hex("#FF6B6B"),
  btn1     = hex("#3A2717"), btn2 = hex("#1B110A"),
  primary1 = hex("#3F6A1E"), primary2 = hex("#1C360D"), -- poison green
  pill1    = hex("#4A7A22"), pill2 = hex("#1F380F"),
  fill1    = hex("#C8F07A"), fill2 = hex("#3E8A14"),   -- venom ink
  gold1    = hex("#C8F07A"), gold2 = hex("#3E8A14"),
}
C.glow = { 0.55, 0.95, 0.25, 1 } -- halos et lueurs (vert poison)
C.wash = { 0.61, 0.92, 0.24, 1 } -- voile de survol des lignes et onglets
C.accent, C.border, C.card, C.bg = C.gold, C.trim, C.well, C.bg2
S.C = C

-- Thèmes -------------------------------------------------------------------
-- « default » : l'habillage maison ci-dessus. « forever » : l'interface du jeu,
-- comme Dungeon Quests Forever : fenêtre à portrait, fond parchemin, boutons,
-- cases et curseurs du jeu, palette or et brun. Les fenêtres sont construites
-- différemment : le thème est fixé une fois au chargement (NS.Boot, avant
-- toute fenêtre) et en changer recharge l'interface.
local FOREVER = {
  bg1 = { 0.09, 0.07, 0.05, 1 }, bg2 = { 0.03, 0.025, 0.02, 1 },
  well = { 0.04, 0.03, 0.02, 1 },
  trim = { 0.6, 0.5, 0.2, 1 }, ring = { 1, 0.82, 0, 1 },
  rule = { 0.32, 0.26, 0.12, 1 },
  gold = { 1, 0.82, 0, 1 }, -- le jaune du jeu (GameFontNormal)
  text = { 1, 1, 1, 1 },
  muted = { 0.66, 0.62, 0.52, 1 }, dim = { 0.72, 0.68, 0.58, 1 },
  btn1 = { 0.2, 0.15, 0.08, 1 }, btn2 = { 0.08, 0.06, 0.03, 1 },
  primary1 = { 0.55, 0.12, 0.08, 1 }, primary2 = { 0.3, 0.05, 0.03, 1 },
  pill1 = { 0.35, 0.27, 0.1, 1 }, pill2 = { 0.16, 0.12, 0.05, 1 },
  fill1 = { 1, 0.9, 0.5, 1 }, fill2 = { 0.8, 0.55, 0.1, 1 },
  glow = { 1, 0.8, 0.3, 1 }, wash = { 1, 0.82, 0.3, 1 },
}

-- Les tables de la palette sont modifiées sur place : les autres fichiers en
-- gardent des références (S.C.gold, W.GOLD...).
function S.ApplyTheme(theme)
  S.FOREVER = theme == "forever"
  if not S.FOREVER then return end
  for key, col in pairs(FOREVER) do
    local t = C[key]
    t[1], t[2], t[3], t[4] = col[1], col[2], col[3], col[4]
  end
end

-- Fonds du jeu (thème Forever).
S.DIALOG = {
  bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
  tile = true, tileSize = 32, edgeSize = 24,
  insets = { left = 6, right = 6, top = 6, bottom = 6 },
}
-- Petits panneaux : fond sombre, fine bordure dorée.
S.SMALL = {
  bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
  edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Gold-Border",
  tile = true, tileSize = 32, edgeSize = 16,
  insets = { left = 4, right = 4, top = 4, bottom = 4 },
}
S.SLIDER = {
  bgFile = "Interface\\Buttons\\UI-SliderBar-Background",
  edgeFile = "Interface\\Buttons\\UI-SliderBar-Border",
  tile = true, tileSize = 8, edgeSize = 8,
  insets = { left = 3, right = 3, top = 6, bottom = 6 },
}

-- Pose un fond du jeu sur n'importe quel cadre (le mixin est ajouté au besoin).
-- f:SetBorderColor reste disponible, comme avec S.Box.
function S.Backdrop(f, def, bg, border)
  if not f.SetBackdrop then
    if not (Mixin and BackdropTemplateMixin) then return f end
    Mixin(f, BackdropTemplateMixin)
    f:HookScript("OnSizeChanged", f.OnBackdropSizeChanged)
  end
  f:SetBackdrop(def)
  f:SetBackdropColor(unpack(bg or { 1, 1, 1, 1 }))
  f:SetBackdropBorderColor(unpack(border or { 1, 1, 1, 1 }))
  f.SetBorderColor = function(self, r, g, b, a) self:SetBackdropBorderColor(r, g, b, a or 1) end
  return f
end

local function color(t, a) return t[1], t[2], t[3], a or t[4] end
S.Color = color

local function lerp(a, b, p) return a + (b - a) * p end
local function lerpColor(c1, c2, p)
  return lerp(c1[1], c2[1], p), lerp(c1[2], c2[2], p), lerp(c1[3], c2[3], p), lerp(c1[4] or 1, c2[4] or 1, p)
end

-- gradient: c1 -> c2, top to bottom (or left to right when horizontal)
local function gradient(tex, c1, c2, horizontal, keepTexture)
  if not keepTexture then tex:SetTexture(WHITE) end
  tex:SetVertexColor(1, 1, 1, 1)
  local o = horizontal and "HORIZONTAL" or "VERTICAL"
  -- VERTICAL runs bottom -> top, HORIZONTAL left -> right
  local a, b = c1, c2
  if not horizontal then a, b = c2, c1 end
  if tex.SetGradient then
    local function col(c) return { r = c[1], g = c[2], b = c[3], a = c[4] or 1 } end
    if pcall(tex.SetGradient, tex, o, col(a), col(b)) then return end
  end
  if tex.SetGradientAlpha and pcall(tex.SetGradientAlpha, tex, o,
    a[1], a[2], a[3], a[4] or 1, b[1], b[2], b[3], b[4] or 1) then return end
  tex:SetVertexColor(color(c1))
end
S.Gradient = gradient

-- Tweens -------------------------------------------------------------------
local ease = {
  linear = function(p) return p end,
  outCubic = function(p) return 1 - (1 - p) ^ 3 end,
  inOutCubic = function(p) return p < 0.5 and 4 * p ^ 3 or 1 - (-2 * p + 2) ^ 3 / 2 end,
  outBack = function(p) local c = 1.70158; return 1 + (c + 1) * (p - 1) ^ 3 + c * (p - 1) ^ 2 end,
}
S.Ease = ease

local tweens = {}
local driver = CreateFrame("Frame")
driver:Hide()
-- Les callbacks (set/done) peuvent lancer ou arrêter d'autres tweens : on
-- parcourt une copie des clés pour ne jamais modifier la table pendant pairs().
local snapshot = {}
driver:SetScript("OnUpdate", function(self, elapsed)
  local n = 0
  for key in pairs(tweens) do n = n + 1; snapshot[n] = key end
  for i = 1, n do
    local key = snapshot[i]
    snapshot[i] = nil
    local t = tweens[key]
    if t then
      t.t = t.t + elapsed
      local p = math.min(1, t.t / t.dur)
      t.set(lerp(t.from, t.to, t.ease(p)), p)
      if p >= 1 then
        if tweens[key] == t then tweens[key] = nil end
        if t.done then t.done() end
      end
    end
  end
  if not next(tweens) then self:Hide() end
end)

-- S.Tween(key, { dur, from, to, ease, set(value, p), done }); same key = replaces the running one
function S.Tween(key, a)
  a.t, a.dur = 0, a.dur or 0.25
  a.ease = type(a.ease) == "function" and a.ease or ease[a.ease or "outCubic"]
  tweens[key] = a
  driver:Show()
end

function S.StopTween(key) tweens[key] = nil end

-- fades a region's alpha to a value
function S.FadeTo(region, alpha, dur, done)
  S.Tween(region, { dur = dur or 0.15, from = region:GetAlpha(), to = alpha,
    set = function(v) region:SetAlpha(v) end, done = done })
end

-- Fonts --------------------------------------------------------------------
-- the game font, with a soft shadow
-- Russe choisi sur un client qui ne l'est pas : la police par défaut n'a pas
-- l'alphabet cyrillique, le jeu en fournit une variante _CYR.
function S.Cyrillic()
  return ns.localeCode == "ruRU" and GetLocale() ~= "ruRU"
end

-- Police de base du jeu capable d'afficher le cyrillique.
function S.CyrillicFont()
  return GetLocale() == "ruRU" and STANDARD_TEXT_FONT or "Fonts\\FRIZQT___CYR.TTF"
end

local fonts = {}
local function font(size)
  local key = tostring(size)
  if not fonts[key] then
    local f = CreateFont("PoisonUpForeverFont" .. key)
    f:SetFont(ns.localeCode == "ruRU" and S.CyrillicFont() or STANDARD_TEXT_FONT, size, "")
    f:SetShadowColor(0, 0, 0, 0.9)
    f:SetShadowOffset(1, -1)
    fonts[key] = f
  end
  return fonts[key]
end

-- fontstring: size, palette color name (weight: kept for callers, the game font has one)
function S.Text(parent, size, col, weight, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFontObject(font(size or 13))
  fs:SetTextColor(color(C[col or "text"]))
  fs:SetJustifyH("LEFT")
  return fs
end

-- Boxes --------------------------------------------------------------------
local function setBorderColor(f, r, g, b, a)
  for _, t in ipairs(f.borders) do
    if t.isCorner then t:SetVertexColor(r, g, b, a or 1) else t:SetColorTexture(r, g, b, a or 1) end
  end
end

local function frameLines(f, layer, sub, inset)
  local t, b, l, r = f:CreateTexture(nil, layer, nil, sub), f:CreateTexture(nil, layer, nil, sub),
    f:CreateTexture(nil, layer, nil, sub), f:CreateTexture(nil, layer, nil, sub)
  t:SetPoint("TOPLEFT", inset, -inset); t:SetPoint("TOPRIGHT", -inset, -inset); t:SetHeight(1)
  b:SetPoint("BOTTOMLEFT", inset, inset); b:SetPoint("BOTTOMRIGHT", -inset, inset); b:SetHeight(1)
  l:SetPoint("TOPLEFT", inset, -inset); l:SetPoint("BOTTOMLEFT", inset, inset); l:SetWidth(1)
  r:SetPoint("TOPRIGHT", -inset, -inset); r:SetPoint("BOTTOMRIGHT", -inset, inset); r:SetWidth(1)
  return { t, b, l, r }
end

-- square box: background (color, or {top, bottom} gradient) + 1px border (false: none)
function S.Box(f, bg, border)
  f.bg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
  f.bg:SetAllPoints()
  if bg and type(bg[1]) == "table" then gradient(f.bg, bg[1], bg[2])
  else f.bg:SetColorTexture(color(bg or C.well)) end
  if border ~= false then
    f.borders = frameLines(f, "BORDER", 0, 0)
    f.SetBorderColor = setBorderColor
    f:SetBorderColor(color(border or C.trim))
  end
  return f
end

-- 9-slice: a square texture with `margin` px corners (out of `size`) stretched over a frame,
-- corners drawn at `cs` px; returns the pieces keyed by point, each with .row = TOP/MID/BOTTOM
local POINTS = {
  { "TOPLEFT", "TOP" }, { "TOP", "TOP" }, { "TOPRIGHT", "TOP" },
  { "LEFT", "MID" }, { "CENTER", "MID" }, { "RIGHT", "MID" },
  { "BOTTOMLEFT", "BOTTOM" }, { "BOTTOM", "BOTTOM" }, { "BOTTOMRIGHT", "BOTTOM" },
}
-- anchor : le cadre que la pièce recouvre (f par défaut)
local function slice9(f, file, size, margin, cs, layer, sub, anchor)
  local m = margin / size
  local u = { 0, m, 1 - m, 1 }
  local tex = {}
  for i, p in ipairs(POINTS) do
    local col, row = (i - 1) % 3, math.floor((i - 1) / 3)
    local t = f:CreateTexture(nil, layer, nil, sub)
    t:SetTexture(file)
    t:SetTexCoord(u[col + 1], u[col + 2], u[row + 1], u[row + 2])
    t.row = p[2]
    tex[p[1]] = t
  end
  for _, k in ipairs({ "TOPLEFT", "TOPRIGHT", "BOTTOMLEFT", "BOTTOMRIGHT" }) do
    tex[k]:SetSize(cs, cs); tex[k]:SetPoint(k, anchor or f, k)
  end
  tex.TOP:SetPoint("TOPLEFT", tex.TOPLEFT, "TOPRIGHT"); tex.TOP:SetPoint("BOTTOMRIGHT", tex.TOPRIGHT, "BOTTOMLEFT")
  tex.BOTTOM:SetPoint("TOPLEFT", tex.BOTTOMLEFT, "TOPRIGHT"); tex.BOTTOM:SetPoint("BOTTOMRIGHT", tex.BOTTOMRIGHT, "BOTTOMLEFT")
  tex.LEFT:SetPoint("TOPLEFT", tex.TOPLEFT, "BOTTOMLEFT"); tex.LEFT:SetPoint("BOTTOMRIGHT", tex.BOTTOMLEFT, "TOPRIGHT")
  tex.RIGHT:SetPoint("TOPLEFT", tex.TOPRIGHT, "BOTTOMLEFT"); tex.RIGHT:SetPoint("BOTTOMRIGHT", tex.BOTTOMRIGHT, "TOPRIGHT")
  tex.CENTER:SetPoint("TOPLEFT", tex.TOPLEFT, "BOTTOMRIGHT"); tex.CENTER:SetPoint("BOTTOMRIGHT", tex.BOTTOMRIGHT, "TOPLEFT")
  return tex
end

S.Slice9 = slice9

-- grimoire lettering: the game's Morpheus face (no embedded font)
local TITLE_FONT = "Fonts\\MORPHEUS.TTF"
function S.TitleFont(fs, size)
  -- Thème Forever : la police de base du jeu, comme ses propres fenêtres.
  if S.FOREVER then
    fs:SetFontObject(font(size or 14))
    return
  end
  -- En russe, la police des titres n'a pas le cyrillique : police de base
  -- du jeu à la place. Les autres langues ne changent pas.
  local file = ns.localeCode == "ruRU" and S.CyrillicFont() or TITLE_FONT
  if not fs:SetFont(file, size or 14, "") then
    fs:SetFontObject(font(size or 14))
  end
  fs:SetShadowColor(0, 0, 0, 1)
  fs:SetShadowOffset(1, -1)
end

-- soft halo around a frame (black by default, or col)
function S.Shadow(f, size, alpha, col)
  size = size or 14
  local holder = CreateFrame("Frame", nil, f)
  holder:SetPoint("TOPLEFT", -size, size)
  holder:SetPoint("BOTTOMRIGHT", size, -size)
  holder:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
  col = col or { 0, 0, 0 }
  for _, t in pairs(slice9(holder, MEDIA .. "Shadow", 64, 16, size * 1.6, "BACKGROUND", -8)) do
    t:SetVertexColor(col[1], col[2], col[3], alpha or 0.7)
  end
  f.shadow = holder
  return holder
end

-- rounded box (radius r): vertical gradient (top, bottom) and a 1px border, both from
-- pre-drawn rounded textures so the corners line up exactly
function S.Rounded(f, r, top, bottom, border)
  r, top, bottom = r or 12, top or C.bg1, bottom or C.bg2
  local cs = r * 16 / 12 -- textures: radius 12 in a 16px margin
  for _, t in pairs(slice9(f, MEDIA .. "RoundFill", 64, 16, cs, "BACKGROUND", -7)) do
    if t.row == "TOP" then t:SetVertexColor(color(top))
    elseif t.row == "BOTTOM" then t:SetVertexColor(color(bottom))
    else gradient(t, top, bottom, false, true) end
  end
  f.borders = {}
  for _, t in pairs(slice9(f, MEDIA .. "RoundEdge", 64, 16, cs, "BORDER", 1)) do
    t.isCorner = true
    f.borders[#f.borders + 1] = t
  end
  f.SetBorderColor = setBorderColor
  f:SetBorderColor(color(border or C.trim))
  return f
end

-- line fading out on both sides (gold in the middle)
function S.Rule(parent, col, alpha)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetHeight(1)
  local c1, c2 = { col[1], col[2], col[3], 0 }, { col[1], col[2], col[3], alpha or 1 }
  local l = holder:CreateTexture(nil, "ARTWORK")
  l:SetPoint("TOPLEFT"); l:SetPoint("BOTTOMRIGHT", holder, "BOTTOM")
  gradient(l, c1, c2, true)
  local r = holder:CreateTexture(nil, "ARTWORK")
  r:SetPoint("TOPLEFT", holder, "TOP"); r:SetPoint("BOTTOMRIGHT")
  gradient(r, c2, c1, true)
  return holder
end

-- icon with a thin trim frame, cropped edges
function S.Icon(parent, size, layer)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(size, size)
  S.Box(holder, { 0, 0, 0, 1 }, C.trim)
  local tex = holder:CreateTexture(nil, layer or "ARTWORK")
  tex:SetPoint("TOPLEFT", 1, -1)
  tex:SetPoint("BOTTOMRIGHT", -1, 1)
  tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  holder.tex = tex
  local gloss = holder:CreateTexture(nil, "OVERLAY")
  gloss:SetAllPoints(tex)
  gloss:SetTexture(MEDIA .. "Gloss")
  return holder
end

-- smooth hover: a highlight region fades in/out with the mouse
function S.HoverFade(frame, region, alpha)
  region:SetAlpha(0)
  frame:HookScript("OnEnter", function() S.FadeTo(region, alpha or 1, 0.12) end)
  frame:HookScript("OnLeave", function() S.FadeTo(region, 0, 0.25) end)
end

-- row highlight: gold wash fading to the right + gold bar on the left
function S.RowHighlight(row)
  local hl = CreateFrame("Frame", nil, row)
  hl:SetAllPoints()
  local wash = hl:CreateTexture(nil, "BACKGROUND", nil, 1)
  wash:SetAllPoints()
  gradient(wash, { C.wash[1], C.wash[2], C.wash[3], 0.14 }, { C.wash[1], C.wash[2], C.wash[3], 0 }, true)
  local bar = hl:CreateTexture(nil, "ARTWORK")
  bar:SetPoint("TOPLEFT"); bar:SetPoint("BOTTOMLEFT"); bar:SetWidth(2)
  bar:SetColorTexture(color(C.gold))
  S.HoverFade(row, hl)
  return hl
end

-- Close button: gold x, red-gold glow on hover --------------------------------
function S.CloseButton(parent, onClick)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(22, 22)
  local glow = b:CreateTexture(nil, "BACKGROUND")
  glow:SetTexture(MEDIA .. "Glow")
  glow:SetPoint("CENTER")
  glow:SetSize(30, 30)
  glow:SetBlendMode("ADD")
  glow:SetVertexColor(1, 0.35, 0.35, 0.5)
  S.HoverFade(b, glow)
  b.x = S.Text(b, 15, "muted")
  b.x:SetPoint("CENTER", 0, 1)
  b.x:SetText("x")
  b:HookScript("OnEnter", function(self) self.x:SetTextColor(color(C.gold)) end)
  b:HookScript("OnLeave", function(self) self.x:SetTextColor(color(C.muted)) end)
  b:SetScript("OnClick", onClick or function() S.Close(parent) end)
  return b
end

-- Windows ------------------------------------------------------------------
-- opening: fade + short rise with a soft overshoot
function S.AnimateOpen(f, dx, dy)
  local p, rel, rp, x, y = f:GetPoint(1)
  if not p then return end
  f.home = f.home or { p, rel, rp, x, y }
  local h = f.home
  dx, dy = dx or 0, dy or -12
  f:SetAlpha(0)
  S.Tween(f, { dur = 0.32, from = 0, to = 1, ease = "outBack", set = function(v, pr)
    f:SetAlpha(math.min(1, pr * 2.5))
    f:ClearAllPoints()
    f:SetPoint(h[1], h[2], h[3], h[4] + dx * (1 - v), h[5] + dy * (1 - v))
  end })
end

-- closing: quick fade, then hide
function S.Close(f)
  if not f:IsShown() then return end
  S.Tween(f, { dur = 0.14, from = f:GetAlpha(), to = 0, set = function(v) f:SetAlpha(v) end,
    done = function() f:Hide(); f:SetAlpha(1) end })
end

-- closing the other way round from AnimateOpen: slides back (dx, dy) while fading, then hides
function S.AnimateClose(f, dx, dy)
  if not f:IsShown() then return end
  local p, rel, rp, x, y = f:GetPoint(1)
  f.home = f.home or { p, rel, rp, x, y }
  local h = f.home
  dx, dy = dx or 0, dy or -12
  local a0 = f:GetAlpha()
  S.Tween(f, { dur = 0.2, from = 0, to = 1, ease = "inOutCubic", set = function(v)
    f:SetAlpha(a0 * (1 - v))
    f:ClearAllPoints()
    f:SetPoint(h[1], h[2], h[3], h[4] + dx * v, h[5] + dy * v)
  end, done = function()
    f.closing = nil
    f:Hide()
    f:SetAlpha(1)
    f:ClearAllPoints()
    f:SetPoint(h[1], h[2], h[3], h[4], h[5])
  end })
end

-- collapsible section: clicking the header folds the body (height + fade), with a +/- sign
-- that morphs; isOpen() / setOpen(bool) store the state
function S.Collapsible(header, body, height, isOpen, setOpen)
  if body.SetClipsChildren then pcall(body.SetClipsChildren, body, true) end
  S.Foldable(header, isOpen, setOpen, function(p)
    body:SetHeight(math.max(0.01, height * p))
    body:SetAlpha(p)
    body:SetShown(p > 0.01)
  end)
end

-- clickable header with a +/- sign (left of `anchor`, or at the right edge); apply(p) gets the
-- open fraction (1 = open, 0 = folded) at every step of the eased animation
function S.Foldable(header, isOpen, setOpen, apply, anchor)
  header:EnableMouse(true)
  local sign = CreateFrame("Frame", nil, header)
  sign:SetSize(10, 10)
  if anchor then sign:SetPoint("RIGHT", anchor, "LEFT", -10, 0) else sign:SetPoint("RIGHT", 0, 2) end
  local hLine = sign:CreateTexture(nil, "OVERLAY")
  hLine:SetSize(10, 2); hLine:SetPoint("CENTER")
  local vLine = sign:CreateTexture(nil, "OVERLAY")
  vLine:SetSize(2, 10); vLine:SetPoint("CENTER")
  local function tint(col) for _, l in ipairs({ hLine, vLine }) do l:SetColorTexture(color(col)) end end
  tint(C.muted)

  local shown = isOpen() and 1 or 0
  local function step(v)
    shown = v
    vLine:SetHeight(math.max(0.01, 10 * (1 - v))) -- minus when open, plus when folded
    apply(v)
  end
  step(shown)
  header.foldShown = function() return shown end

  header:SetScript("OnMouseUp", function()
    local open = not isOpen()
    setOpen(open)
    S.Tween(header, { dur = 0.3, from = shown, to = open and 1 or 0, ease = "outCubic", set = step })
  end)
  header:SetScript("OnEnter", function() header.label:SetTextColor(1, 1, 1); tint(C.gold) end)
  header:SetScript("OnLeave", function() header.label:SetTextColor(color(C.gold)); tint(C.muted) end)
end

-- green light along the inner edges, fading toward the dark centre; depth 48 matches the
-- rounded box corners (radius 12), smaller depths give tighter corners
-- the glow breathes slowly
function S.EdgeGlow(f, depth, alpha)
  depth, alpha = depth or 48, alpha or 0.24
  local pieces = slice9(f, MEDIA .. "RoundGlow", 128, 48, depth, "BACKGROUND", -5)
  for _, t in pairs(pieces) do t:SetVertexColor(C.glow[1] * 0.8, C.glow[2] * 0.9, C.glow[3] * 0.7, alpha) end

  -- own driver frame: the owner's OnUpdate stays free; runs only while visible
  local driver = CreateFrame("Frame", nil, f)
  local clock = math.random() * 6
  driver:SetScript("OnUpdate", function(_, elapsed)
    clock = clock + elapsed
    local a = 0.9 + 0.1 * math.sin(clock * 1.6) -- ~4 s cycle, gentle
    for _, t in pairs(pieces) do t:SetAlpha(a) end
  end)
end

-- rounded gradient window, shadow, title row with a fading gold rule under it
function S.Window(name, parent, width, height, title)
  local f = CreateFrame("Frame", name, parent or UIParent)
  f:SetSize(width, height)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)
  S.Shadow(f, 16, 0.5, { 0.25, 0.7, 0.1 }) -- green halo outside
  S.Rounded(f, 12)
  S.EdgeGlow(f, 48, 0.18)

  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", 1, -1)
  bar:SetPoint("TOPRIGHT", -1, -1)
  bar:SetHeight(38)
  f.titleBar = bar
  local rule = S.Rule(bar, C.ring, 0.9)
  rule:SetPoint("BOTTOMLEFT", 10, 0)
  rule:SetPoint("BOTTOMRIGHT", -10, 0)

  f.title = S.Text(bar, 16, "gold", "extrabold")
  f.title:SetPoint("LEFT", 14, 0)
  f.title:SetText(title or "")

  f.close = S.CloseButton(f)
  f.close:SetPoint("RIGHT", bar, "RIGHT", -8, 0)
  f.close:SetFrameLevel(bar:GetFrameLevel() + 5) -- above the title bar, which takes the mouse for dragging
  f:HookScript("OnShow", function(self) S.AnimateOpen(self, self.openDX, self.openDY) end)
  return f
end

-- Thème Forever : la fenêtre à portrait du jeu, comme Dungeon Quests Forever.
-- L'icône de l'addon dans le rond, le titre (et la version) dans la bande du
-- haut, la croix rouge, le fond parchemin et une zone sombre bordée d'or pour
-- le contenu. f.titleBar est la rangée sous le titre, à droite du portrait,
-- pour les contrôles (langue, thème). L'en-tête fait FOREVER_HEADER px.
local FOREVER_HEADER = 60
S.FOREVER_HEADER = FOREVER_HEADER

local function atlasExists(name)
  return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil
end

-- page de grimoire derrière la fenêtre, à `top` px sous son bord haut
local function parchment(f, top)
  local page = f:CreateTexture(nil, "BACKGROUND", nil, 2)
  page:SetPoint("TOPLEFT", 6, -top)
  page:SetPoint("BOTTOMRIGHT", -6, 6)
  if atlasExists("spellbook-background-evergreen-left") then
    page:SetAtlas("spellbook-background-evergreen-left")
  else
    page:SetTexture("Interface\\Spellbook\\Spellbook-Page-1")
    page:SetTexCoord(0, 0.86, 0, 0.9)
  end
  return page
end

function S.GameWindow(name, parent, width, height, title, icon)
  local ok, f = pcall(CreateFrame, "Frame", name, parent or UIParent, "PortraitFrameTemplate")
  if not ok or not f then -- (template absent : la boîte de dialogue dorée)
    f = CreateFrame("Frame", name, parent or UIParent)
    S.Backdrop(f, S.DIALOG)
    f.CloseButton = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.CloseButton:SetPoint("TOPRIGHT", -4, -4)
  end
  f:SetSize(width, height)
  f:EnableMouse(true)
  f:SetClampedToScreen(true)

  -- portrait : l'icône de l'addon, découpée en rond
  local tex = (f.PortraitContainer and f.PortraitContainer.portrait) or f.portrait
  if not tex then
    tex = f:CreateTexture(nil, "OVERLAY")
    tex:SetSize(58, 58)
    tex:SetPoint("TOPLEFT", -5, 7)
  end
  tex:SetTexture(icon)
  if tex.SetMask then pcall(tex.SetMask, tex, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
  f.portraitTex = tex

  -- titre dans la bande du haut
  f.title = f.TitleText or (f.TitleContainer and f.TitleContainer.TitleText)
  if not f.title then
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOP", 0, -5)
  end
  f.title:SetText(title or "")

  -- parchemin, et la zone sombre bordée d'or où se pose le contenu
  f.parchment = parchment(f, FOREVER_HEADER)
  f.inset = CreateFrame("Frame", nil, f)
  f.inset:SetPoint("TOPLEFT", 8, -(FOREVER_HEADER + 2))
  f.inset:SetPoint("BOTTOMRIGHT", -8, 8)
  -- dessinée sur la fenêtre elle-même, au-dessus du parchemin et sous tous
  -- les textes ; f.inset ne fait que la placer
  for _, t in pairs(slice9(f, MEDIA .. "RoundFill", 64, 16, 8, "BACKGROUND", 3, f.inset)) do
    t:SetVertexColor(0.03, 0.025, 0.02, 0.88)
  end
  for _, t in pairs(slice9(f, MEDIA .. "RoundEdge", 64, 16, 8, "BACKGROUND", 4, f.inset)) do
    t:SetVertexColor(0.6, 0.5, 0.2, 0.9)
  end

  -- rangée sous le titre, à droite du portrait
  local bar = CreateFrame("Frame", nil, f)
  bar:SetPoint("TOPLEFT", 58, -22)
  bar:SetPoint("TOPRIGHT", -6, -22)
  bar:SetHeight(FOREVER_HEADER - 24)
  f.titleBar = bar

  -- la croix du modèle passe par HideUIPanel (bloqué en combat)
  f.close = f.CloseButton
  if f.close then f.close:SetScript("OnClick", function() S.Close(f) end) end
  return f
end

-- Thème Forever : le bouton rouge du jeu ; un texte trop large prend la
-- petite police.
local function gameButton(parent, text, width, height, onClick)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(width or 120, height or 26)
  b.fitWidth = (width or 120) - 8
  local setText = b.SetText
  local function fit(self)
    local small = self.text and self.text:GetStringWidth() > self.fitWidth
    self:SetNormalFontObject(small and GameFontNormalSmall or GameFontNormal)
    self:SetHighlightFontObject(small and GameFontHighlightSmall or GameFontHighlight)
    self:SetDisabledFontObject(small and GameFontDisableSmall or GameFontDisable)
  end
  function b:SetText(t)
    self:SetNormalFontObject(GameFontNormal) -- mesuré d'abord en taille normale
    setText(self, t or "")
    self.text = self:GetFontString()
    fit(self)
  end
  b:SetText(text)
  b:SetScript("OnClick", onClick)
  return b
end

-- makes a frame draggable by a handle (onStop: after moving)
function S.Draggable(f, handle, onStop)
  f:SetMovable(true)
  handle = handle or f
  handle:EnableMouse(true)
  handle:RegisterForDrag("LeftButton")
  handle:SetScript("OnDragStart", function() S.StopTween(f); f:SetAlpha(1); f:StartMoving() end)
  handle:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    local p, rel, rp, x, y = f:GetPoint(1)
    f.home = { p, rel, rp, x, y }
    if onStop then onStop(f) end
  end)
end

-- Section header: gold label, optional right text, rule fading to the right
function S.Section(parent, text)
  local h = CreateFrame("Frame", nil, parent)
  h:SetHeight(22)
  local dot = h:CreateTexture(nil, "ARTWORK")
  dot:SetSize(4, 4)
  dot:SetPoint("LEFT", 0, 2)
  dot:SetColorTexture(color(C.gold))
  h.label = S.Text(h, 13, "gold", "extrabold")
  h.label:SetPoint("LEFT", dot, "RIGHT", 7, 0)
  h.label:SetText(text or "")
  h.right = S.Text(h, 12, "muted", "medium")
  h.right:SetPoint("RIGHT", 0, 2)
  local line = h:CreateTexture(nil, "BORDER")
  line:SetPoint("BOTTOMLEFT"); line:SetPoint("BOTTOMRIGHT"); line:SetHeight(1)
  gradient(line, { C.ring[1], C.ring[2], C.ring[3], 0.7 }, { C.ring[1], C.ring[2], C.ring[3], 0 }, true)
  return h
end

-- Buttons ------------------------------------------------------------------
-- gradient button with gloss; hover = border tweens to gold + inner glow. primary = gold
function S.Button(parent, text, width, height, onClick, primary)
  if S.FOREVER then return gameButton(parent, text, width, height, onClick) end
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(width or 120, height or 26)
  local border = primary and C.ring or C.trim
  S.Box(b, primary and { C.primary1, C.primary2 } or { C.btn1, C.btn2 }, border)
  local gloss = b:CreateTexture(nil, "ARTWORK", nil, 1)
  gloss:SetPoint("TOPLEFT", 1, -1); gloss:SetPoint("BOTTOMRIGHT", -1, 1)
  gloss:SetTexture(MEDIA .. "Gloss")
  local glow = b:CreateTexture(nil, "ARTWORK", nil, 2)
  glow:SetPoint("TOPLEFT", 1, -1); glow:SetPoint("BOTTOMRIGHT", -1, 1)
  gradient(glow, { C.wash[1], C.wash[2], C.wash[3], 0 }, { C.wash[1], C.wash[2], C.wash[3], primary and 0.3 or 0.18 })
  glow:SetBlendMode("ADD")
  S.HoverFade(b, glow)

  b.text = S.Text(b, 12, primary and "gold" or "text")
  b.text:SetPoint("CENTER")
  b.text:SetJustifyH("CENTER")
  b.text:SetText(text)
  local function tint(to)
    local from = b.borderNow or border
    S.Tween(b.borders, { dur = 0.18, from = 0, to = 1, set = function(v)
      local r, g, bl, a = lerpColor(from, to, v)
      b.borderNow = { r, g, bl, a }
      b:SetBorderColor(r, g, bl, a)
    end })
  end
  b:HookScript("OnEnter", function() tint(C.gold) end)
  b:HookScript("OnLeave", function() tint(border) end)
  b:SetScript("OnMouseDown", function(self) self.text:SetPoint("CENTER", 0, -1) end)
  b:SetScript("OnMouseUp", function(self) self.text:SetPoint("CENTER") end)
  b:SetScript("OnClick", onClick)
  function b:SetText(t) self.text:SetText(t) end
  return b
end

-- row of toggle pills, one selected: options = { {value, text, tooltip}, ... }
function S.Segmented(parent, options, width, getValue, onSelect)
  local holder = CreateFrame("Frame", nil, parent)
  holder:SetSize(width * #options, 22)
  S.Box(holder, { C.btn1, C.btn2 }, C.trim)
  -- sliding gold pill behind the selected option
  local pill = CreateFrame("Frame", nil, holder)
  pill:SetSize(width - 2, 20)
  S.Box(pill, { C.pill1, C.pill2 }, C.ring)
  holder.buttons = {}
  local current
  local function refresh(animate)
    local v = getValue()
    for i, b in ipairs(holder.buttons) do
      local on = b.value == v
      b.text:SetTextColor(color(on and C.gold or C.dim))
      if on then
        local x = (i - 1) * width + 1
        if animate and current then
          local from = current
          S.Tween(pill, { dur = 0.3, from = from, to = x, ease = "outBack", set = function(px)
            pill:SetPoint("LEFT", px, 0)
          end })
        else
          pill:SetPoint("LEFT", x, 0)
        end
        current = x
      end
    end
  end
  for i, o in ipairs(options) do
    local b = CreateFrame("Button", nil, holder)
    b:SetSize(width, 22)
    b:SetPoint("LEFT", (i - 1) * width, 0)
    b:SetFrameLevel(pill:GetFrameLevel() + 1)
    b.value = o[1]
    b.text = S.Text(b, 11)
    b.text:SetPoint("CENTER")
    b.text:SetText(o[2])
    b:SetScript("OnClick", function() onSelect(o[1]); refresh(true) end)
    b:SetScript("OnEnter", function(self)
      self.text:SetTextColor(color(C.gold))
      if o[3] then
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:AddLine(o[3], 1, 1, 1)
        GameTooltip:Show()
      end
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide(); refresh() end)
    holder.buttons[i] = b
  end
  holder.Refresh = function() refresh(true) end
  refresh()
  return holder
end

-- Checkbox -----------------------------------------------------------------
-- dark well, trim border, gold check that pops in; the label is part of the clickable area
function S.Check(parent, label, size)
  size = size or 18
  local c = CreateFrame("CheckButton", nil, parent)
  c:SetSize(size, size)
  S.Box(c, C.well, C.trim)
  local inner = c:CreateTexture(nil, "ARTWORK")
  inner:SetPoint("TOPLEFT", 1, -1); inner:SetPoint("BOTTOMRIGHT", -1, 1)
  gradient(inner, { C.pill1[1], C.pill1[2], C.pill1[3], 1 }, { C.pill2[1], C.pill2[2], C.pill2[3], 1 })
  local glow = c:CreateTexture(nil, "BACKGROUND", nil, -7)
  glow:SetTexture(MEDIA .. "Glow")
  glow:SetBlendMode("ADD")
  glow:SetPoint("CENTER")
  glow:SetSize(size * 2.2, size * 2.2)
  glow:SetVertexColor(C.glow[1], C.glow[2], C.glow[3], 0.6)
  -- check mark drawn with two rotated lines (the game font has no check glyph)
  c.mark = CreateFrame("Frame", nil, c)
  c.mark:SetAllPoints()
  local k = size / 18
  local short = c.mark:CreateTexture(nil, "OVERLAY")
  short:SetTexture(WHITE)
  short:SetSize(6 * k, 2.2 * k)
  short:SetPoint("CENTER", -3 * k, -0.5 * k)
  short:SetRotation(math.rad(-45))
  local long = c.mark:CreateTexture(nil, "OVERLAY")
  long:SetTexture(WHITE)
  long:SetSize(11 * k, 2.2 * k)
  long:SetPoint("CENTER", 1.6 * k, 1 * k)
  long:SetRotation(math.rad(50))
  for _, l in ipairs({ short, long }) do l:SetVertexColor(color(C.fill1)) end

  local function update(self, animate)
    local on = self:GetChecked() and true or false
    if animate then
      S.FadeTo(self.mark, on and 1 or 0, 0.15)
      S.FadeTo(inner, on and 1 or 0, 0.15)
      if on then
        glow:SetAlpha(1)
        S.FadeTo(glow, 0, 0.5)
      end
    else
      self.mark:SetAlpha(on and 1 or 0)
      inner:SetAlpha(on and 1 or 0)
      glow:SetAlpha(0)
    end
  end
  local setChecked = c.SetChecked
  function c:SetChecked(v) setChecked(self, v); update(self) end
  c:SetScript("PostClick", function(self) update(self, true) end) -- callers own OnClick
  c:HookScript("OnEnter", function(self) self:SetBorderColor(color(C.gold)) end)
  c:HookScript("OnLeave", function(self) self:SetBorderColor(color(C.trim)) end)
  update(c)

  if label then
    c.text = S.Text(c, 13, "text", "medium")
    c.text:SetPoint("LEFT", c, "RIGHT", 8, 0)
    c.text:SetText(label)
    c:SetHitRectInsets(0, -(c.text:GetStringWidth() + 10), -3, -3)
    c:HookScript("OnEnter", function(self) self.text:SetTextColor(1, 1, 1) end)
    c:HookScript("OnLeave", function(self) self.text:SetTextColor(color(C.text)) end)
  end
  return c
end

-- Slider -------------------------------------------------------------------
-- label above the track (left), value in gold (right); "%d" in the label is dropped
function S.Slider(parent, width, min, max, label, onChange)
  local s = CreateFrame("Slider", nil, parent)
  s:SetOrientation("HORIZONTAL")
  s:SetSize(width, 16)
  s:SetMinMaxValues(min, max)
  s:SetValueStep(1)
  if s.SetObeyStepOnDrag then s:SetObeyStepOnDrag(true) end
  s:SetHitRectInsets(0, 0, -6, -6)
  s:EnableMouseWheel(true)

  local track = CreateFrame("Frame", nil, s)
  track:SetPoint("LEFT"); track:SetPoint("RIGHT"); track:SetHeight(6)
  track:SetFrameLevel(s:GetFrameLevel())
  S.Box(track, C.well, C.trim)

  local fill = s:CreateTexture(nil, "ARTWORK")
  fill:SetPoint("TOPLEFT", track, "TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMLEFT", track, "BOTTOMLEFT", 1, 1)
  gradient(fill, C.fill2, C.fill1, true)

  local glow = s:CreateTexture(nil, "OVERLAY", nil, 0)
  glow:SetTexture(MEDIA .. "Glow")
  glow:SetBlendMode("ADD")
  glow:SetSize(30, 30)
  glow:SetVertexColor(C.glow[1], C.glow[2], C.glow[3], 0.6)
  local thumb = s:CreateTexture(nil, "OVERLAY", nil, 2)
  thumb:SetTexture(WHITE)
  thumb:SetSize(8, 16)
  gradient(thumb, C.fill1, C.fill2)
  s:SetThumbTexture(thumb)
  local edge = s:CreateTexture(nil, "OVERLAY", nil, 1)
  edge:SetPoint("TOPLEFT", thumb, -1, 1); edge:SetPoint("BOTTOMRIGHT", thumb, 1, -1)
  edge:SetColorTexture(0, 0, 0, 1)
  glow:SetPoint("CENTER", thumb)
  fill:SetPoint("RIGHT", thumb, "CENTER")
  S.HoverFade(s, glow)

  s.label = S.Text(s, 12, "text", "medium")
  s.label:SetPoint("BOTTOMLEFT", s, "TOPLEFT", 0, 5)
  s.label:SetText((label:gsub("%s*:?%s*%%d", "")))
  s.value = S.Text(s, 12, "gold")
  s.value:SetPoint("BOTTOMRIGHT", s, "TOPRIGHT", 0, 5)

  s:SetScript("OnValueChanged", function(self, value)
    value = math.floor(value + 0.5)
    self.value:SetText(value)
    onChange(value)
  end)
  s:SetScript("OnMouseWheel", function(self, d) self:SetValue(self:GetValue() + d) end)
  return s
end

-- Progress bar -------------------------------------------------------------
-- gold gradient fill that eases to new values, gloss, glint on the leading edge,
-- and a shine sweeping over the fill every few seconds
function S.ProgressBar(parent, height)
  local bar = CreateFrame("Frame", nil, parent)
  bar:SetHeight(height or 12)
  S.Box(bar, { 0.02, 0.016, 0.012, 1 }, C.trim)
  bar.min, bar.max, bar.value = 0, 1, 0

  local fill = bar:CreateTexture(nil, "ARTWORK", nil, 0)
  fill:SetPoint("TOPLEFT", 1, -1)
  fill:SetPoint("BOTTOMLEFT", 1, 1)
  gradient(fill, C.gold1, C.gold2)
  fill:SetWidth(0.01)

  local gloss = bar:CreateTexture(nil, "ARTWORK", nil, 3)
  gloss:SetPoint("TOPLEFT", fill); gloss:SetPoint("BOTTOMRIGHT", fill)
  gloss:SetTexture(MEDIA .. "Gloss")

  local glint = bar:CreateTexture(nil, "OVERLAY", nil, 1)
  glint:SetSize(3, (height or 12) + 4)
  glint:SetPoint("CENTER", fill, "RIGHT")
  glint:SetColorTexture(0.92, 1, 0.8, 1)
  local halo = bar:CreateTexture(nil, "OVERLAY", nil, 0)
  halo:SetTexture(MEDIA .. "Glow")
  halo:SetBlendMode("ADD")
  halo:SetSize(36, 36)
  halo:SetPoint("CENTER", glint)
  halo:SetVertexColor(0.65, 1, 0.3, 0.7)

  -- shine: clipped to the fill
  local clip = CreateFrame("Frame", nil, bar)
  clip:SetPoint("TOPLEFT", fill); clip:SetPoint("BOTTOMRIGHT", fill)
  local canClip = clip.SetClipsChildren and pcall(clip.SetClipsChildren, clip, true)
  local shine = clip:CreateTexture(nil, "OVERLAY")
  shine:SetTexture(MEDIA .. "Shine")
  shine:SetBlendMode("ADD")
  shine:SetSize(60, height or 12)
  shine:SetVertexColor(0.9, 1, 0.75, 0.55)
  shine:Hide()

  local inner = function() return math.max(0, bar:GetWidth() - 2) end
  local shown = 0 -- displayed fraction
  local function place(frac)
    shown = frac
    local w = inner() * frac
    fill:SetWidth(math.max(0.01, w))
    fill:SetShown(w > 0.5)
    glint:SetShown(w > 0.5 and frac < 1)
    halo:SetShown(w > 0.5 and frac < 1)
  end

  function bar:SetMinMaxValues(lo, hi) self.min, self.max = lo, hi end
  function bar:SetValue(v)
    self.value = v
    local to = (self.max > self.min) and math.max(0, math.min(1, (v - self.min) / (self.max - self.min))) or 0
    if not self:IsVisible() then place(to) return end
    S.Tween(fill, { dur = 0.7, from = shown, to = to, ease = "outCubic", set = place })
  end
  bar:SetScript("OnSizeChanged", function() place(shown) end)

  -- idle: glint pulse + shine sweep
  local clock, nextSweep = 0, 1.5
  bar:SetScript("OnUpdate", function(_, elapsed)
    clock = clock + elapsed
    halo:SetAlpha(0.55 + 0.35 * math.sin(clock * 3))
    if not canClip then return end
    local w = inner() * shown
    if clock >= nextSweep and w > 20 then
      local t = clock - nextSweep
      local x = -60 + (w + 120) * (t / 1.1)
      if t >= 1.1 then
        shine:Hide()
        nextSweep = clock + 4
      else
        shine:Show()
        shine:SetPoint("LEFT", clip, "LEFT", x, 0)
      end
    end
  end)
  return bar
end

-- Scroll frame with a thin bar ---------------------------------------------
-- returns the scroll frame and its content (the caller sets the content width); smooth wheel
function S.Scroll(parent)
  local sf = CreateFrame("ScrollFrame", nil, parent)
  local content = CreateFrame("Frame", nil, sf)
  content:SetSize(1, 1)
  sf:SetScrollChild(content)

  local bar = CreateFrame("Slider", nil, parent)
  bar:SetOrientation("VERTICAL")
  bar:SetWidth(4)
  bar:SetPoint("TOPLEFT", sf, "TOPRIGHT", 4, -2)
  bar:SetPoint("BOTTOMLEFT", sf, "BOTTOMRIGHT", 4, 2)
  local track = bar:CreateTexture(nil, "BACKGROUND")
  track:SetAllPoints()
  track:SetColorTexture(0, 0, 0, 0.5)
  local thumb = bar:CreateTexture(nil, "OVERLAY")
  thumb:SetTexture(WHITE)
  thumb:SetSize(4, 30)
  thumb:SetVertexColor(color(C.trim))
  bar:SetThumbTexture(thumb)
  bar:SetMinMaxValues(0, 0)
  bar:SetValue(0)
  bar:SetScript("OnValueChanged", function(_, v) sf:SetVerticalScroll(v) end)
  bar:SetScript("OnEnter", function() thumb:SetVertexColor(color(C.gold)) end)
  bar:SetScript("OnLeave", function() thumb:SetVertexColor(color(C.trim)) end)

  sf:SetScript("OnScrollRangeChanged", function(self)
    local range = self:GetVerticalScrollRange()
    local h = self:GetHeight()
    bar:SetMinMaxValues(0, range)
    bar:SetShown(range > 0)
    if h > 0 then thumb:SetHeight(math.max(20, h * h / (h + range))) end
    if bar:GetValue() > range then bar:SetValue(range) end
  end)
  sf:EnableMouseWheel(true)
  local target = 0
  sf:SetScript("OnMouseWheel", function(_, d)
    local _, hi = bar:GetMinMaxValues()
    target = math.max(0, math.min(hi, (tweens[bar] and target or bar:GetValue()) - d * 60))
    S.Tween(bar, { dur = 0.25, from = bar:GetValue(), to = target, set = function(v) bar:SetValue(v) end })
  end)
  bar:Hide()
  sf.bar = bar
  return sf, content
end
