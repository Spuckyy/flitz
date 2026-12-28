-- Unten rechts beim Fahren: Straße, Tempolimit und Geschwindigkeit.
-- Das Feld ist ein fertiges Bild und wird nur bei neuer Straße oder neuem Limit gemalt. Je Bild kommen nur Zahl und Balken dazu.
local S, K, B, U = require("spiel"), require("konto"), require("fahrstil"), require("sprache")
local Y = {zeigt = false, strasse = nil, limit = nil, v = 0}
local TINTE, GELB, WEISS, GRAU, ROT = 0x1B2333EB, 0xF7B91EFF, 0xFFFFFFFF, 0xB9C2D3FF, 0xFF6B52FF
local SPUR, DUNKEL = 0xFFFFFF2E, 0x1B2333FF
-- Maße in Anteilen der Bildhöhe
local BREIT, HOCH, RAND, LUFT = .250, .118, .030, .014

function Y.einheit() return K.s.mph and "mph" or "km/h" end
function Y.zahl(v) return math.floor(v * (K.s.mph and 2.23694 or 3.6) + .5) end
function Y.schild(v) return (Y.zahl(v) + 2) // 5 * 5 end  -- Schilder zeigen nur Fünferschritte

local naechste_strasse, naechste_lage, still = 0, 0, false
-- Zehnmal in der Sekunde. dienst: ob du gerade für Flitz unterwegs bist
function Y.tick(dienst)
  Y.zeigt = false
  if K.s.tacho == "aus" or K.s.tacho ~= "immer" and not dienst then return end
  local auto = S.auto()
  if not auto then return end
  local t = S.zeit()
  if t >= naechste_lage or naechste_lage - t > 1000 then
    naechste_lage = t + 500
    local z = vh.game_state()
    still = z and (z.cutscene or z.dead or z.loading or z.faded_out or z.map or z.pause_menu or z.switching or z.shop_menu) or false
  end
  if still then return end
  Y.v = S.tempo(auto)
  if t >= naechste_strasse or naechste_strasse - t > 5000 then
    naechste_strasse = t + 1200
    local p = S.ort(auto)
    local v, bekannt = B.limit(p)
    Y.limit = bekannt and v or nil
    Y.strasse = S.strassenname(p) or nil
  end
  Y.zeigt = true
end

local function kuerze(t, s, max)
  if vh.text_width(t, s, 0) <= max then return t end
  local n = utf8.len(t) or 1
  while n > 1 and vh.text_width(t:sub(1, utf8.offset(t, n) - 1) .. "…", s, 0) > max do n = n - 1 end
  return t:sub(1, utf8.offset(t, n) - 1) .. "…"
end
local function feld(x, y, f)
  vh.draw.gradient(x, y, BREIT * f, HOCH, TINTE, TINTE, false, .014)
  vh.draw.rect(x + LUFT * f, y + .017, .005 * f, .020, GELB)
  vh.draw.text(kuerze(Y.strasse or U("Unbekannte Straße"), .021, (BREIT - LUFT * 2 - .012) * f), x + (LUFT + .012) * f, y + .013, .021, WEISS)
  if Y.limit then
    local w, h = .050, .052
    local sx, sy = x + (BREIT - LUFT - w) * f, y + .046
    vh.draw.gradient(sx, sy, w * f, h, WEISS, WEISS, false, .007)
    vh.draw.gradient(sx + .003 * f, sy + .003, (w - .006) * f, h - .006, DUNKEL, DUNKEL, false, .005, .002)
    vh.draw.text("LIMIT", sx + w / 2 * f, sy + .007, .011, DUNKEL, 1)
    vh.draw.text(tostring(Y.schild(Y.limit)), sx + w / 2 * f, sy + .017, .027, DUNKEL, 1)
  end
end
-- Der Blitzerwarner, eine Zeile über dem Feld
local warnebene, warninhalt
local function warnung(x, y, f)
  local b = S.blitzwarnung
  if not b or S.zeit() > b.bis then return end
  local t = U("Blitzer in %d m", b.d // 10 * 10)
  local neu = t .. tostring(b.schnell) .. f
  if neu ~= warninhalt then
    local l = vh.layer_begin(warnebene)
    if not l then return end
    warnebene, warninhalt = l, neu
    local grund = b.schnell and ROT or GELB
    vh.draw.gradient(x, y - .050, BREIT * f, .042, grund, grund, false, .012)
    vh.draw.text(t, x + BREIT / 2 * f, y - .042, .023, DUNKEL, 1)
    vh.layer_end()
  end
  vh.draw.layer(warnebene)
end
local ebene, inhalt
local tausch = nil  -- Breite der Zahl, damit die Einheit direkt dahinter steht
function Y.bild(verdeckt)
  if verdeckt or not Y.zeigt then return end
  local w, h = vh.screen()
  local f = w and h / w or 9 / 16
  local x, y = 1 - (BREIT + RAND) * f, 1 - HOCH - RAND
  warnung(x, y, f)
  local neu = (Y.strasse or "") .. "|" .. (Y.limit and Y.schild(Y.limit) or "") .. "|" .. tostring(U.en) .. f
  if neu ~= inhalt then
    local l = vh.layer_begin(ebene)
    if not l then return end
    ebene, inhalt = l, neu
    feld(x, y, f)
    vh.layer_end()
  end
  vh.draw.layer(ebene)
  -- Rot heißt: ab hier zählt es als zu schnell. Gelb heißt: über dem Schild, aber noch geduldet
  local v, limit = Y.v, Y.limit
  local farbe = limit and (v > B.grenze(limit) and ROT or v > limit + 1 and GELB) or WEISS
  local zahl = tostring(Y.zahl(v))
  if not tausch or tausch.t ~= zahl or tausch.f ~= f then tausch = {t = zahl, f = f, w = vh.text_width(zahl, .044, 0)} end
  local zx = x + LUFT * f
  vh.draw.text(zahl, zx, y + .041, .044, farbe)
  vh.draw.text(Y.einheit(), zx + tausch.w + .007 * f, y + .063, .018, GRAU)
  local b = (BREIT - LUFT * 3 - .050) * f
  vh.draw.rect(zx, y + .096, b, .004, SPUR)
  vh.draw.rect(zx, y + .096, b * math.min(1, v / (limit and B.grenze(limit) or 45)), .004, farbe == WEISS and GELB or farbe)
end
return Y
