-- Wo und wie du mehr verdienst: das gefragte Viertel, die Zielrichtung und die Serie.
local D, W, S, K, U = require("daten"), require("wirtschaft"), require("spiel"), require("konto"), require("sprache")
local O, N = require("plaetze"), require("abo")
local M = {zone = nil}  -- zone: {n =, x =, y =, faktor =, bis = Spieluhr}

-- ---- Das gefragte Viertel ----
function M.neue_zone(p)
  local l = O.viertel_um(p, D.ZONE.weit[1], D.ZONE.weit[2])
  if #l == 0 then M.zone = nil return end
  local alt = M.zone and M.zone.n
  local v = S.wahl(l)
  if v.n == alt and #l > 1 then v = l[1] == v and l[2] or l[1] end
  M.zone = {n = v.n, x = v.x, y = v.y, faktor = S.wahl(D.ZONE.faktor), bis = S.uhr() + math.random(D.ZONE.stunden[1], D.ZONE.stunden[2])}
  return M.zone
end
function M.in_zone(p)
  if not M.zone then return false end
  local o = O.naechster(p, 400)
  return o ~= nil and o[2] == M.zone.n
end
-- Der Aufschlag für eine Fahrt, die bei p anfängt. -> Aufschlag, ob das Viertel gerade gefragt ist
function M.aufschlag(auf, p)
  if not M.in_zone(p) then return auf, false end
  return math.floor(math.min(D.ZONE.hoechstens, auf * M.zone.faktor) * 10 + .5) / 10, true
end

-- ---- Zielrichtung: nur Fahrten, die dich näher an ein Viertel bringen ----
function M.richtung_rest()
  local r = K.s.richtungen
  return (N.hat("richtungen") or D.RICHTUNG.frei) - (r.datum == S.datum() and r.n or 0)
end
function M.richtung_setzen(v)
  if M.richtung_rest() <= 0 then return false, "Für heute verbraucht. Mit einem Abo geht es öfter." end
  local heute = S.datum()
  local r = K.s.richtungen
  K.s.richtungen = {datum = heute, n = (r.datum == heute and r.n or 0) + 1}
  K.s.richtung = {n = v.n, x = v.x, y = v.y}
  K.speichern()
  return true, U("Ab jetzt kommen nur Fahrten Richtung %s.", v.n)
end
function M.richtung_aus() K.s.richtung = false K.speichern() end
function M.richtung_ziel(p) return K.s.richtung and O.richtung(p, K.s.richtung) or nil end

-- ---- Serie: Fahrten hintereinander, ohne eine abzulehnen ----
function M.stufe(n)
  for _, s in ipairs(D.SERIE.stufen) do if n < s[1] then return s[1], s[2] end end
  local letzte = D.SERIE.stufen[#D.SERIE.stufen]
  return (n // letzte[1] + 1) * letzte[1], letzte[2]
end
function M.serie_aus() K.s.serie = 0 end
-- Nach jeder Fahrt. -> ein Satz für den Hinweis, oder nil
function M.nach_fahrt(art)
  if not D.SERIE.zaehlt[art] then
    if not D.SERIE.egal[art] then M.serie_aus() end
    return
  end
  local ab, lohn = M.stufe(K.s.serie)
  K.s.serie = K.s.serie + 1
  if K.s.serie < ab then return end
  local mal = N.hat("serie") or 1
  if mal > 1 then N.spart(lohn * (mal - 1)) end
  K.gutschrift("Serienprämie", lohn * mal)
  return U("%d Fahrten in Serie: %s Prämie.", K.s.serie, W.geld(lohn * mal))
end

-- ---- Automatisch annehmen ----
function M.nimmt_an(a)
  if a.heikel then return false end  -- das entscheidest immer du
  if K.s.annehmen == "alle" then return true end
  return K.s.annehmen == "gute" and (a.essen or (a.summe or a.preis) >= D.AUTOMATIK.ab and a.sterne >= D.AUTOMATIK.sterne)
end

-- ---- Flitz Black ----
-- Was dafür nötig ist: Liste aus {Text, erfüllt}. -> Liste, ob alles passt
function M.black(auto)
  local e = auto and K.eintrag(auto)
  local l = {
    {"Luxusauto", auto ~= nil and e ~= nil and S.modell_in(auto, D.BLACK.modelle)},
    {"Innen sauber", e ~= nil and not e.dreckig},
    {U("Zustand ab %d %%", D.BLACK.zustand * 100 // 1), auto ~= nil and S.zustand(auto) >= D.BLACK.zustand},
    {U("Mindestens %s Sterne", W.sterne(D.BLACK.schnitt)), K.schnitt() >= D.BLACK.schnitt},
    {U("Mindestens %d Fahrten", D.BLACK.fahrten), K.s.fahrten >= D.BLACK.fahrten},
  }
  for _, z in ipairs(l) do if not z[2] then return l, false end end
  return l, true
end
-- Ob die nächste Bestellung etwas Besonderes ist: "vip", "fluechtig", "kurier" oder nil
function M.besonders(auto)
  if K.schnitt() < D.SCHLECHT then return end
  local h = S.stunde()
  if K.s.heikel and math.random() < ((h >= 21 or h < 5) and D.HEIKEL.nacht or D.HEIKEL.tag) then return S.wahl({"fluechtig", "kurier"}) end
  if K.s.black and select(2, M.black(auto)) and math.random() < D.BLACK.anteil then return "vip" end
end

-- Alle zwei Sekunden
function M.tick(online, beschaeftigt)
  if online or beschaeftigt then N.tag() end
  local ich = S.ort(S.ich())
  if online and (not M.zone or S.uhr() >= M.zone.bis or M.zone.bis - S.uhr() > 24) and S.zeit() >= (M.wieder or 0) then
    M.wieder = S.zeit() + 60000  -- weit draußen gibt es kein Viertel, dann nicht dauernd suchen
    local z = M.neue_zone(ich)
    if z and not beschaeftigt then S.hinweis(U("Gerade gefragt: %s, %s-fache Preise.", z.n, W.sterne(z.faktor)), "Flitz") end
  end
  if K.s.richtung and not beschaeftigt and S.abstand(ich, K.s.richtung) < D.RICHTUNG.da then
    S.hinweis(U("Du bist in %s. Ab jetzt kommen wieder Fahrten in alle Richtungen.", K.s.richtung.n), "Flitz")
    M.richtung_aus()
  end
end
return M
