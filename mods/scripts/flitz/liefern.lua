-- Touren ohne Fahrgast: Essen ausliefern und Fundsachen zurückbringen.
local D, W, S, K = require("daten"), require("wirtschaft"), require("spiel"), require("konto")
local O, B, X, T = require("plaetze"), require("fahrstil"), require("faelle"), require("ziele")
local C = require("streife")
local L = {l = nil, leer = false, nach = nil}  -- nach(eintrag, rang): Folgen einer Bewertung, setzt fahrt.lua
local STEHT = 1.2

-- Sucht Restaurant und Kunde. -> Bestellung für die App oder nil
function L.suche(ich, aufschlag)
  local laden = O.zwischen(ich, 120, 1400, O.kueche) or O.zwischen(ich, 60, 3000, O.kueche)
  L.leer = laden == nil
  if not laden then return end
  S.luft_holen()
  local start = {x = laden[3], y = laden[4]}
  local kunde = O.zwischen(start, 400, 1800)
  if not kunde then return end
  local meter = O.weit(kunde, start) * 1.3
  local anfahrt = O.weit(laden, ich) * 1.3
  local wer = S.wahl({"w", "m"})
  return {essen = true, name = S.wahl(D.NAMEN[wer]), sterne = 4 + math.random(), start = start, startname = laden[1],
    ziel = {x = kunde[3], y = kunde[4]}, zielname = kunde[1], viertel = kunde[2], meter = meter, anfahrt = anfahrt, aufschlag = aufschlag,
    preis = math.floor((D.ESSEN.grund + D.ESSEN.km * (meter + anfahrt * .4) / 1000) * aufschlag / 10) * 10,
    dauer = (meter + anfahrt) / 9 + 100}
end

function L.starte(a)
  a.art, a.phase, a.zustand, a.patzer = "essen", "holen", 100, {}
  a.frist = S.zeit() + a.dauer * 1000
  L.l = a
  S.ziel({x = a.start.x, y = a.start.y, z = S.ort(S.ich()).z}, "friendly")
end
function L.bring_zurueck(s)
  L.l = {art = "fund", fall = s, phase = "bringen", name = s.n, ziel = {x = s.x, y = s.y}, zielname = s.ort}
  S.ziel({x = s.x, y = s.y, z = S.ort(S.ich()).z})
end

local function ende()
  L.l = nil
  S.ziel_weg()
end
local function fertig(l, t)
  ende()
  if l.art == "fund" then
    local _, rang = K.rang()
    S.hinweis(X.zurueck(l.fall), "Flitz")
    return L.nach(nil, rang)
  end
  local _, rang = K.rang()
  local spaet = math.max(0, (t - l.frist) / 60000)
  local matsch = (100 - l.zustand) / 25
  local sterne = W.grenze(math.floor(5 - matsch - spaet * 1.5 + .5), 1, 5)
  local tipp = sterne >= 4 and math.random() < (sterne == 5 and .5 or .2) and math.max(100, math.floor(l.preis * (.1 + math.random() * .15) / 100 + .5) * 100) or 0
  local summe = l.preis - math.floor(l.preis * K.rang().provision + .5) + tipp
  K.bewertet(sterne, l.name, sterne == 5 and "essen_top" or matsch > spaet * 1.5 and "essen_matsch" or sterne < 4 and "essen_spaet" or "ok")
  K.gutschrift("Essen für " .. l.name, summe)
  T.plus("essen", 1)
  T.plus("trink", tipp)
  X.takt()
  K.speichern()
  S.hinweis(("%s%s, %d %s von %s."):format(W.geld(summe), tipp > 0 and " mit " .. W.geld(tipp) .. " Trinkgeld" or "", sterne, sterne == 1 and "Stern" or "Sterne", l.name), "Flitz")
  local auto = S.auto()
  L.nach(auto and K.eintrag(auto), rang)
end

function L.absagen(warum)
  local l = L.l
  if not l then return end
  ende()
  if l.art == "fund" then return end  -- bleibt in der Liste
  local _, rang = K.rang()
  K.bewertet(l.phase == "bringen" and 1 or 2, l.name, "essen_weg")
  K.speichern()
  S.hinweis(warum or "Du hast die Lieferung abgesagt. Das kostet Sterne.", "Flitz")
  local auto = S.auto()
  L.nach(auto and K.eintrag(auto), rang)
end
function L.stopp() if L.l then ende() end end

function L.tick(t)
  local l = L.l
  local auto, p = S.auto(), S.ort(S.ich())
  if l.art == "essen" and l.phase == "bringen" and auto then
    if l.auto ~= auto then l.auto, l.stil = auto, B.neu(auto, t) end
    for _, k in ipairs(B.tick(l.stil, t)) do
      local s = D.ESSEN.schaden[k]
      if s then
        l.zustand = math.max(0, l.zustand - s)
        S.hinweis("Das Essen ist noch zu " .. l.zustand .. " % in Ordnung.", "Flitz", 2.5)
      end
      C.vergehen(k, auto)
    end
  end
  if l.art == "essen" and t > l.frist + 240000 then  -- viel zu spät: der Kunde hat abbestellt
    return L.absagen(l.name .. " hat das Warten aufgegeben und abbestellt.")
  end
  local h = l.phase == "holen" and l.start or l.ziel
  O.haltepunkt(h, p)
  local d = math.min(S.abstand(p, h.punkt or h), S.abstand(p, h))
  l.d = d
  if d < 24 and (not auto or S.tempo(auto) < STEHT) then
    l.seit = l.seit or t
    if t - l.seit < D.ESSEN.steht * 1000 then return end
    l.seit = nil
    if l.phase == "bringen" then return fertig(l, t) end
    l.phase = "bringen"
    S.ziel({x = l.ziel.x, y = l.ziel.y, z = p.z})
    S.hinweis("Bestellung ist an Bord. Fahr vorsichtig, sonst gibt es Matsch.", "Flitz")
  else
    l.seit = nil
  end
end
function L.zeile(t)
  local l = L.l
  local weg = l.seit and "Bleib kurz stehen" or (l.d or 999) < 24 and "Halt an" or W.strecke(l.d or 0)
  if l.art == "fund" then return "Fundsache für " .. l.name .. ": " .. l.zielname, weg end
  local rest = (l.frist - t) // 1000
  local zeit = rest >= 0 and ("%d:%02d"):format(rest // 60, rest % 60) or "zu spät"
  local rot = (rest < 0 or l.zustand < 60) and 0xFF8A70FF or nil
  if l.phase == "holen" then return "Essen abholen: " .. l.startname, weg .. ", " .. zeit, rot end
  return "Essen für " .. l.name .. ": " .. l.zielname, ("%s, %s, Essen %d %%"):format(weg, zeit, l.zustand), rot
end
return L
