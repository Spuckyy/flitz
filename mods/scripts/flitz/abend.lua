-- Großer Abend: Spiel im Stadion, Konzert oder Clubnacht. Erst wollen alle hin, danach alle heim.
-- K.s.abend: tag = Spieltag, art, n, v, x, y, dabei, fahrten, geld, ergebnis (nur Stadion). nichts = heute ist nichts los
local D, W, S, K, A, O, U = require("daten"), require("wirtschaft"), require("spiel"), require("konto"), require("karte"), require("plaetze"), require("sprache")
local R = {}

local function stunden(e) return S.uhr() - e.tag * 24 end
-- Der Abend, der heute ansteht oder gerade läuft, und seine Phase: "vorher", "hin", "mitte" oder "weg"
function R.jetzt()
  local e = K.s.abend
  local art = e.art and D.ABEND.arten[e.art]
  if not art then return end
  local h = stunden(e)
  if h < 0 or h >= art.weg[2] then return end
  return e, h < art.hin[1] and "vorher" or h < art.hin[2] and "hin" or h < art.weg[1] and "mitte" or "weg", art
end
function R.name(e) return D.ABEND.arten[e.art].name end

-- Sucht für heute einen Ort in deiner Nähe. art: nur zum Testen
function R.plane(p, art)
  local h, arten = S.stunde(), {}
  for _, k in ipairs({"stadion", "konzert", "club"}) do if h < D.ABEND.arten[k].hin[2] and (not art or art == k) then arten[#arten + 1] = k end end
  while #arten > 0 do
    local k = table.remove(arten, math.random(#arten))
    local l = {}
    for _, o in ipairs(O[k]) do
      local d = O.weit(o, p)
      if d < D.ABEND.weit then l[#l + 1] = {o, d} end
    end
    table.sort(l, function(a, b) return a[2] < b[2] end)
    if #l > 0 then
      local o = l[math.random(math.min(3, #l))][1]
      K.s.abend = {tag = S.tag(), art = k, n = o[1], v = o[2], x = o[3], y = o[4], dabei = false, fahrten = 0, geld = 0, ergebnis = k == "stadion" and S.wahl({"gewonnen", "verloren"}) or nil}
      return K.s.abend
    end
  end
end
function R.mitmachen()
  local e = R.jetzt()
  if not e then return end
  if K.schnitt() < D.SCHLECHT then return "Unter 3 Sternen darfst du nicht mitmachen." end
  e.dabei = true
  K.s.modus = "fahrt"
  K.speichern()
  return U("Du bist dabei. Erst bringst du Leute zu %s, danach wollen alle heim.", e.n)
end
function R.aussteigen() local e = K.s.abend e.dabei = false K.speichern() end
-- Die nächste Prämie: Fahrten, Cent, oder nil
function R.stufe(n) for _, s in ipairs(D.ABEND.stufen) do if n < s[1] then return s[1], s[2] end end end

-- Welche Fahrt der Abend gerade bringt, wenn du bei p stehst. -> nil oder {wie = "hin" | "weg" | "her", e =, typ =, froh =}
-- her: eine normale Fahrt, die dich näher zum Ort bringt
function R.auftrag(p)
  local e, phase, art = R.jetzt()
  if not e or not e.dabei or K.schnitt() < D.SCHLECHT then return end
  local d = S.abstand(p, e)
  if phase == "hin" then
    if d < 500 or d > D.ABEND.weit then return end
    return {wie = "hin", e = e, typ = S.wahl(art.gaeste.hin), spruch = "hin"}
  elseif phase == "weg" then
    if d > D.ABEND.nah then return {wie = "her", e = e} end
    local was = e.ergebnis or "weg"
    return {wie = "weg", e = e, typ = S.wahl(art.gaeste[was]), spruch = was, froh = was == "gewonnen"}
  end
end
function R.aufschlag(auf, wie) return math.max(auf, math.min(D.ABEND.hoechstens, D.ABEND.faktor[wie] * math.max(1, auf ^ .5) * 10 // 1 / 10)) end
function R.spruch(f) return S.wahl(D.ABENDSPRUCH[f.abend.art][f.abend.spruch]) end
-- Wo viel los ist, kommen die Bestellungen schneller
function R.schneller()
  local e, phase = R.jetzt()
  if not e or not e.dabei then return 1 end
  if phase == "hin" or phase == "weg" and S.abstand(S.ort(S.ich()), e) < D.ABEND.nah * 2 then return D.ABEND.schneller end
  return 1
end
-- Auch deine Fahrer nehmen an so einem Abend mehr ein
function R.flotte()
  local e, phase = R.jetzt()
  return e and phase ~= "vorher" and D.ABEND.flotte or 1
end
-- Wohin du als Nächstes solltest, für die Zeile oben: Text, Entfernung, oder nil
function R.hinweg(p)
  local e, phase = R.jetzt()
  if not e or not e.dabei or phase ~= "weg" and phase ~= "mitte" then return end
  local d = S.abstand(p, e)
  if d > D.ABEND.nah then return e.n, d end
end

-- Nach einer Fahrt des Abends. -> ein Satz für den Hinweis, oder nil
function R.nach_fahrt(f, r)
  if not f.abend or r.art ~= "ok" then return end
  local e = K.s.abend
  if e.tag ~= f.abend.tag then return end
  local ab, lohn = R.stufe(e.fahrten)
  e.fahrten, e.geld = e.fahrten + 1, e.geld + r.summe
  if not ab or e.fahrten < ab then return end
  e.geld = e.geld + lohn
  K.gutschrift({"Prämie: %s", R.name(e)}, lohn)
  return U("%d Fahrten beim Großen Abend: %s Prämie.", e.fahrten, W.geld(lohn))
end

-- Alle zwei Sekunden
function R.tick(aktiv)
  local e = K.s.abend
  if e.art and not R.jetzt() then
    if e.dabei and e.fahrten > 0 then A.melde(U("Der Große Abend ist vorbei: %s, zusammen %s.", W.zahl_fahrten(e.fahrten), W.geld(e.geld))) end
    K.s.abend = {tag = e.tag}  -- für diesen Tag erledigt
    K.speichern()
    return
  end
  if not aktiv then return end
  if not e.art and e.tag ~= S.tag() and S.stunde() >= 8 and S.zeit() >= (R.wieder or 0) then
    local w = S.wochentag()
    if w ~= 5 and w ~= 6 and math.random() >= D.ABEND.chance then K.s.abend = {tag = S.tag()}
    elseif not R.plane(S.ort(S.ich())) then R.wieder = S.zeit() + 60000 end  -- weit draußen gibt es nichts
    return
  end
  local jetzt, phase, art = R.jetzt()
  if jetzt and not e.gemeldet and not e.dabei and (phase == "hin" or phase == "vorher" and stunden(e) >= art.hin[1] - 1) and K.schnitt() >= D.SCHLECHT then
    e.gemeldet = true
    A.melde(U("%s bei %s, los geht es um %d Uhr. Mitmachen kannst du in der App unter Fahrten.", U(art.name), e.n, art.hin[1]))
  end
end
return R
