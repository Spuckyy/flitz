-- Touren ohne Fahrgast: Essen ausliefern, Eilkurier und Fundsachen zurückbringen.
local D, W, S, K = require("daten"), require("wirtschaft"), require("spiel"), require("konto")
local O, B, X, T = require("plaetze"), require("fahrstil"), require("faelle"), require("ziele")
local C, U, N = require("streife"), require("sprache"), require("abo")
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

-- Eilkurier: Ware abholen, ab dann läuft die Uhr
function L.suche_eil(ich, aufschlag)
  local w = S.wahl(D.EIL.waren)
  local laden = w.klinik and O.zwischen(ich, 120, 2500, O.klinik)
  if w.klinik and not laden then w = D.EIL.waren[1] end
  laden = laden or O.zwischen(ich, 120, 1200) or O.zwischen(ich, 60, 3000)
  L.leer = laden == nil
  if not laden then return end
  S.luft_holen()
  local start = {x = laden[3], y = laden[4]}
  local kunde = O.zwischen(start, 900, 3800)
  if not kunde then return end
  local meter, anfahrt = O.weit(kunde, start) * 1.3, O.weit(laden, ich) * 1.3
  local zeit = math.floor((meter / w.tempo + w.luft) / 5) * 5
  return {essen = true, art = "eil", ware = w.name, heil = w.heil, zeit = zeit, zusatz = U("%s, %d:%02d Minuten Zeit", w.name, zeit // 60, zeit % 60),
    name = S.wahl(D.NAMEN[S.wahl({"w", "m"})]), sterne = 4 + math.random(), start = start, startname = laden[1],
    ziel = {x = kunde[3], y = kunde[4]}, zielname = kunde[1], viertel = kunde[2], meter = meter, anfahrt = anfahrt, aufschlag = aufschlag,
    preis = math.floor((D.EIL.grund + D.EIL.km * meter / 1000) * w.faktor * aufschlag / 10) * 10, dauer = anfahrt / 7 + 120}
end
-- Was vom Preis bleibt: mehr, wenn viel Zeit übrig ist, weniger, wenn es zu spät ist. rest: Sekunden, unter 0 zu spät
function L.eil_anteil(l, rest)
  if rest >= l.zeit * D.EIL.rest then return 1 + D.EIL.zuschlag end
  if rest >= 0 then return 1 end
  return math.max(D.EIL.mindestens, 1 - math.ceil(-rest / 20) * D.EIL.spaet)
end

function L.starte(a)
  a.art, a.phase, a.zustand, a.patzer = a.art or "essen", "holen", 100, {}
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
  local eil, preis = l.art == "eil", l.preis
  if eil then
    local anteil = L.eil_anteil(l, (l.frist - t) / 1000)
    preis = math.floor(l.preis * anteil * (l.zustand < 50 and .5 or 1) / 10) * 10
    l.schnell = anteil > 1
  end
  local tipp = sterne >= 4 and math.random() < (sterne == 5 and .5 or .2) and math.max(100, math.floor(l.preis * (.1 + math.random() * .15) / 100 + .5) * 100) or 0
  local summe = preis - N.provision(preis) + tipp
  K.bewertet(sterne, l.name, sterne == 5 and (eil and "eil_top" or "essen_top") or matsch > spaet * 1.5 and (eil and "eil_matsch" or "essen_matsch") or sterne < 4 and (eil and "eil_spaet" or "essen_spaet") or "ok")
  K.gutschrift({eil and "Eilkurier für %s" or "Essen für %s", l.name}, summe)
  if not eil then T.plus("essen", 1) end
  T.plus("trink", tipp)
  X.takt()
  K.speichern()
  S.hinweis(U("%s, %s von %s.", tipp > 0 and U("%s mit %s Trinkgeld", W.geld(summe), W.geld(tipp)) or W.geld(summe), W.zahl_sterne(sterne), l.name) .. (l.schnell and " " .. U("Mit Express-Zuschlag.") or ""), "Flitz")
  local auto = S.auto()
  L.nach(auto and K.eintrag(auto), rang)
end

function L.absagen(warum)
  local l = L.l
  if not l then return end
  ende()
  if l.art == "fund" then return end  -- bleibt in der Liste
  local _, rang = K.rang()
  K.bewertet(l.phase == "bringen" and 1 or 2, l.name, l.art == "eil" and "eil_weg" or "essen_weg")
  K.speichern()
  S.hinweis(warum or "Du hast die Lieferung abgesagt. Das kostet Sterne.", "Flitz")
  local auto = S.auto()
  L.nach(auto and K.eintrag(auto), rang)
end
function L.stopp() if L.l then ende() end end

function L.tick(t)
  local l = L.l
  local auto, p = S.auto(), S.ort(S.ich())
  if l.art ~= "fund" and l.phase == "bringen" and auto then
    if l.auto ~= auto then l.auto, l.stil = auto, B.neu(auto, t) end
    for _, k in ipairs(B.tick(l.stil, t)) do
      local s = D.ESSEN.schaden[k]
      if s and (l.heil or 1) > 0 then
        l.zustand = math.max(0, l.zustand - math.floor(s * (l.heil or 1) + .5))
        S.hinweis(U(l.art == "eil" and "Die Ware ist noch zu %d %% in Ordnung." or "Das Essen ist noch zu %d %% in Ordnung.", l.zustand), "Flitz", 2.5)
      end
      C.vergehen(k, auto)
    end
  end
  if l.art ~= "fund" and t > l.frist + 240000 then  -- viel zu spät: der Kunde hat abbestellt
    return L.absagen(U("%s hat das Warten aufgegeben und abbestellt.", l.name))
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
    if l.art == "eil" then
      l.frist = t + l.zeit * 1000
      S.hinweis(U("%s an Bord. Die Zeit läuft!", l.ware), "Flitz")
    else
      S.hinweis("Bestellung ist an Bord. Fahr vorsichtig, sonst gibt es Matsch.", "Flitz")
    end
  else
    l.seit = nil
  end
end
function L.zeile(t)
  local l = L.l
  local weg = l.seit and "Bleib kurz stehen" or (l.d or 999) < 24 and "Halt an" or W.strecke(l.d or 0)
  if l.art == "fund" then return U("Fundsache für %s: %s", l.name, l.zielname), weg end
  local rest = (l.frist - t) // 1000
  local zeit = rest >= 0 and ("%d:%02d"):format(rest // 60, rest % 60) or "zu spät"
  local rot = (rest < 0 or l.zustand < 60) and 0xFF8A70FF or nil
  if l.art == "eil" then
    if l.phase == "holen" then return U("%s abholen: %s", l.ware, l.startname), U("%s, %s", weg, zeit), rot end
    return U("%s für %s: %s", l.ware, l.name, l.zielname), l.heil > 0 and U("%s, %s, Ware %d %%", weg, zeit, l.zustand) or U("%s, %s", weg, zeit), rot
  end
  if l.phase == "holen" then return U("Essen abholen: %s", l.startname), U("%s, %s", weg, zeit), rot end
  return U("Essen für %s: %s", l.name, l.zielname), U("%s, %s, Essen %d %%", weg, zeit, l.zustand), rot
end
return L
