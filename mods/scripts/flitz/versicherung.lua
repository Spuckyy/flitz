-- Die Versicherung: Haftpflicht, Teilkasko oder Vollkasko, mit Rabatt für schadenfreie Tage.
-- K.s.police: id = was du gewählt hast, heute = was gerade gilt, frei = Rabattstufe, schaden = heute etwas gemeldet, erstattet = Cent insgesamt
local D, W, S, K, N, U = require("daten"), require("wirtschaft"), require("spiel"), require("konto"), require("abo"), require("sprache")
local Q = {}

function Q.stufe(id) for i, v in ipairs(D.VERSICHERUNG) do if v.id == id then return v, i end end return D.VERSICHERUNG[1], 1 end
function Q.gewaehlt() return Q.stufe(K.s.police.id) end
-- Was gerade gilt: bis zur nächsten Zahlung das zuletzt Bezahlte
function Q.aktiv() return Q.stufe(K.s.police.heute) end
function Q.rabatt() return K.s.police.frei * D.KASKO.rabatt end
-- Der Preis für einen Spieltag. Ein Abo mit Versicherung übernimmt davon die Haftpflicht
function Q.preis(v)
  local fahrer = 0
  for _, a in ipairs(K.s.autos) do if a.fahrer then fahrer = fahrer + 1 end end
  local voll = (v.preis + v.flotte * fahrer) * (1 - Q.rabatt())
  if N.hat("versicherung") then voll = voll - D.VERSICHERUNG[1].preis * (1 - Q.rabatt()) end
  return math.floor(voll / 100 + .5) * 100
end
function Q.waehle(id)
  local p, v = K.s.police, Q.stufe(id)
  p.id = v.id
  K.speichern()
  if p.heute == v.id then return U("%s gilt weiter.", v.name) end
  return U(K.s.versichert == S.datum() and "%s gilt ab morgen. Heute hast du schon bezahlt." or "%s gilt, sobald du online gehst.", v.name)
end

-- Beim ersten Onlinegehen an einem Spieltag
function Q.tag()
  local p, heute = K.s.police, S.datum()
  if K.s.versichert == heute then return end
  if p.heute ~= "" and not p.schaden then p.frei = math.min(D.KASKO.stufen, p.frei + 1) end
  p.schaden = false
  local v = Q.gewaehlt()
  local preis = Q.preis(v)
  if v.id ~= "basis" and K.s.guthaben < preis then
    S.hinweis(U("Für %s reicht dein Guthaben nicht. Heute gilt nur die Haftpflicht.", v.name), "Flitz")
    v = D.VERSICHERUNG[1]
    preis = Q.preis(v)
  end
  if N.hat("versicherung") then N.spart(math.floor(D.VERSICHERUNG[1].preis * (1 - Q.rabatt()) + .5)) end
  p.heute, K.s.versichert = v.id, heute
  if preis > 0 then K.bussgeld("Tagesversicherung", preis) end
  K.speichern()
end

-- Was von einem Schaden bei dir bleibt
function Q.eigen(cent) return math.floor(cent * Q.aktiv().anteil / 100 + .5) * 100 end
-- Meldet einen Schaden. -> dein Anteil. Zahlt die Versicherung etwas, sinkt der Rabatt
function Q.melde(cent)
  local eigen, p = Q.eigen(cent), K.s.police
  if eigen < cent then
    p.frei, p.schaden, p.erstattet = math.max(0, p.frei - D.KASKO.zurueck), true, (p.erstattet or 0) + cent - eigen
  end
  return eigen
end
function Q.hat(was) return Q.aktiv()[was] end

-- ---- Das eigene Auto reparieren ----
-- Was die Reparatur ohne Versicherung kostet, oder nil, wenn nichts zu tun ist
function Q.schaden(auto)
  local z = S.zustand(auto)
  if z >= D.KASKO.ab then return end
  return math.floor((1 - z) * D.KASKO.reparatur / 100 + .5) * 100
end
function Q.reparieren(auto, fn)
  if S.tempo(auto) > 1.2 then return fn(false, "Halt erst an.") end
  local e, cent = K.eintrag(auto), Q.schaden(auto)
  if not e or not cent then return end
  local eigen = Q.eigen(cent)
  local noetig = S.zustand(auto) < D.HU_ZUSTAND  -- sonst käme man ohne Geld nie durch die Untersuchung
  if eigen > 0 and not noetig and K.s.guthaben < eigen then return K.zahle(eigen, "Reparatur", fn) end  -- sagt, wie viel fehlt
  if not S.reparieren(auto) then return fn(false, "Das ging gerade nicht. Fahr in eine Werkstatt.") end
  Q.melde(cent)
  local text = U(eigen == 0 and "Repariert. Das zahlt deine Versicherung." or "Repariert. Dein Anteil: %s.", W.geld(eigen))
  if eigen == 0 then K.speichern() return fn(true, text) end
  K.zahle(eigen, "Reparatur", function(ok, warum) fn(ok, ok and text or warum) end, noetig)
end
return Q
