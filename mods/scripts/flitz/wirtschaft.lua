-- Preise, Nachfrage, Bewertungen. Reine Rechnung ohne Spiel, damit sie sich testen lässt. Geld in Cent.
local D, U = require("daten"), require("sprache")
local W = {}

local STUNDE = {[0] = .75, .8, .75, .6, .4, .3, .4, .65, .8, .7, .5, .45, .5, .5, .45, .5, .6, .75, .85, .8, .7, .7, .75, .8}

function W.grenze(v, a, b) return math.max(a, math.min(b, v)) end
local function rund(v) return math.floor(v + 0.5) end

-- 0 bis 1. tag: 0 ist Sonntag
function W.nachfrage(stunde, tag, regen)
  local n = STUNDE[stunde] or .5
  if (tag == 5 or tag == 6) and stunde >= 20 or (tag == 6 or tag == 0) and stunde < 4 then n = n + .2 end
  if regen then n = n + .2 end
  return W.grenze(n, 0, 1)
end
-- Der Aufschlag: ab mittlerer Nachfrage wird es teurer, bis 1,8-fach
function W.aufschlag(n) return rund((1 + math.max(0, n - .5) * 1.6) * 10) / 10 end

function W.preis(meter, sekunden, klasse, aufschlag)
  local t = D.TARIF
  local p = math.max(t.mindest, t.grund + t.km * meter / 1000 + t.minute * sekunden / 60)
  return rund(p * D.KLASSEN[klasse].faktor * aufschlag / 10) * 10
end

function W.schnitt(liste, start)
  -- Fünf gedachte Bewertungen mit dem Startwert, damit die erste schlechte nicht alles kippt
  local summe, n = (start or D.START) * 5, 5
  for _, b in ipairs(liste) do summe, n = summe + b.s, n + 1 end
  return summe / n
end
function W.rang(fahrten, schnitt)
  local r, nr = D.RAENGE[1], 1
  for i, x in ipairs(D.RAENGE) do if fahrten >= x.fahrten and schnitt >= x.schnitt then r, nr = x, i end end
  return r, nr
end

-- Lost einen Fahrgasttyp aus. zufall: Zahl von 0 bis unter 1. schwierig: nur aus D.SCHWIERIG
function W.typ(stunde, zufall, schwierig, filter)
  local reihe = schwierig and D.SCHWIERIG or D.REIHE
  local feld = (stunde >= 21 or stunde < 5) and "nacht" or "tag"
  -- filter: wie oft du solche Fahrgäste schlecht bewertet hast (bis 3), dann kommen sie seltener
  local function menge(k) return D.TYPEN[k][feld] * (1 - .25 * math.min(3, not schwierig and filter and filter[k] or 0)) end
  local summe = 0
  for _, k in ipairs(reihe) do summe = summe + menge(k) end
  local z = zufall * summe
  for _, k in ipairs(reihe) do
    z = z - menge(k)
    if z < 0 then return k end
  end
  return reihe[1]
end

-- Was die Vergehen an Sternen kosten. -> Summe, schlimmstes, dessen Abzug
function W.fahrabzug(vergehen, typ)
  local nerven, summe, grund, schlimm = D.NERVEN[typ] or D.NERVEN.normal, 0, nil, 0
  for _, k in ipairs(D.VERGEHEN_REIHE) do
    local v = D.VERGEHEN[k]
    local a = math.min(v.max, (vergehen[k] or 0) * v.abzug * (nerven[k] or nerven.alle))
    summe = summe + a
    if a > schlimm then grund, schlimm = k, a end
  end
  return summe, grund, schlimm
end
function W.laune(vergehen, typ) return W.grenze(5 - W.fahrabzug(vergehen, typ), 1, 5) end
-- "2x Unfall, Rote Ampel"
function W.liste(vergehen)
  local t = {}
  for _, k in ipairs(D.VERGEHEN_REIHE) do
    local n = vergehen[k] or 0
    if n > 0 then t[#t + 1] = (n > 1 and n .. "x " or "") .. U(D.VERGEHEN[k].name) end
  end
  return table.concat(t, ", ")
end

-- p: was unterwegs passiert ist {vergehen = {rot = 2, ...}, verspaetung (0..), wartezeit (0..), dreckig, nichtgehalten, abgesetzt, snack, ende}
-- -> Sterne 1 bis 5, Grund
function W.bewertung(p, typ)
  if p.ende == "rauswurf" then return 1, "rauswurf" end
  if p.ende == "polizei" then return 1, "rache" end
  if p.ende == "panik" then return 1, "polizei" end
  local abzug = {
    {"langsam", math.min(2, (p.verspaetung or 0) * ((typ == "eilig" or typ == "fluechtig") and 3 or 1.5))},
    {"spaet", math.min(1.5, (p.wartezeit or 0))},
    {"dreckig", p.dreckig and 1.5 or 0},
    {"anhalten", p.nichtgehalten and .5 or 0},
    {"abgesetzt", p.abgesetzt and 1.5 or 0},
    {"wunsch", p.wunsch == false and D.WUNSCH.nein or 0},
    {"muede", p.muede and .5 or 0},
    {"gespraech", (p.draht or 0) < 0 and D.DRAHT.schlecht or 0},
  }
  local fahrt, grund, schlimm = W.fahrabzug(p.vergehen or {}, typ)
  local s = 5 - fahrt
  for _, a in ipairs(abzug) do
    s = s - a[2]
    if a[2] > schlimm then grund, schlimm = a[1], a[2] end
  end
  if typ == "eilig" and p.vergehen and (p.vergehen.tempo or 0) > 0 then s = s + .4 end
  if p.snack then s = s + .4 end
  if p.wunsch then s = s + D.WUNSCH.ja end
  if (p.draht or 0) > 0 then s = s + D.DRAHT.gut end
  if typ == "aggressiv" then s = s - 1.2 elseif typ == "junkie" then s = s - .3 end
  s = W.grenze(rund(s), 1, 5)
  if s >= 5 then return 5, "top" end
  return s, schlimm >= .5 and grund or "ok"
end

function W.trinkgeld(preis, sterne, typ, snack, z1, z2)
  local chance = D.TYPEN[typ].trinkgeld * (sterne >= 5 and 1 or sterne == 4 and .5 or 0) + (snack and sterne >= 4 and .2 or 0)
  if z1 >= chance then return 0 end
  local anteil = .08 + z2 * .17
  if typ == "betrunken" and z2 > .85 then anteil = .6 end  -- hat sich beim Tippen vertan
  return math.max(100, rund(preis * anteil / 100) * 100)
end

function W.geld(cent)
  local minus = cent < 0 and "-" or ""
  cent = math.abs(rund(cent))
  local g = tostring(cent // 100):reverse():gsub("(%d%d%d)", "%1."):reverse():gsub("^%.", "")
  if U.en then return ("%s$%s.%02d"):format(minus, (g:gsub("%.", ",")), cent % 100) end
  return ("%s%s,%02d $"):format(minus, g, cent % 100)
end
local function komma(t) return U.en and t or (t:gsub("%.", ",")) end
function W.sterne(s) return komma(("%.1f"):format(s)) end
function W.zahl_sterne(n) return U(n == 1 and "%d Stern" or "%d Sterne", n) end
function W.zahl_fahrten(n) return U(n == 1 and "%d Fahrt" or "%d Fahrten", n) end
function W.zahl_punkte(n) return U(n == 1 and "%d Punkt" or "%d Punkte", n) end
function W.strecke(m)
  if m < 1000 then return ("%d m"):format(m // 10 * 10) end
  return komma(("%.1f km"):format(m / 1000))
end
return W
