-- Die Zulassung: Personenbeförderungsschein, Auto anmelden, Hauptuntersuchung. Alles in der App unter Auto.
local D, W, S, K, U = require("daten"), require("wirtschaft"), require("spiel"), require("konto"), require("sprache")
local Z = {arbeitet = false}
local TITEL = "Zulassung"

local function bearbeite(preis, wofuer, danach, noetig)
  if Z.arbeitet then return end
  Z.arbeitet = true
  K.zahle(preis, wofuer, function(ok, warum)
    if not ok then
      Z.arbeitet = false
      return S.hinweis(warum, TITEL)
    end
    vh.after(0, function()
      vh.wait(D.ANTRAG_S * 1000)
      danach()
      K.speichern()
      Z.arbeitet = false
    end)
  end, noetig)
end

local function schein()
  bearbeite(D.GEBUEHR.schein, "Personenbeförderungsschein", function()
    K.s.schein = true
    S.hinweis("Dein Schein ist da. Melde jetzt dein Auto an.", TITEL)
  end)
end

-- Warum dieses Auto nicht angemeldet werden kann, oder nil
function Z.mangel(auto)
  if K.gesperrt(auto) then return "Flitz hat dieses Auto gesperrt. Du brauchst ein anderes." end
  local _, _, klasse = S.modell(auto)
  if klasse == "nein" then return "Dieses Fahrzeug eignet sich nicht für die Personenbeförderung." end
  local z = S.zustand(auto)
  local e = K.eintrag(auto)
  if e and math.min(e.reifen or 100, e.bremsen or 100) < D.WERKSTATT.warnung then return "Reifen oder Bremsen sind zu abgefahren. Fahr erst in eine Werkstatt." end
  if z < D.HU_ZUSTAND then return U("Zu beschädigt: Zustand %d %%, nötig sind %d %%. Lass es erst reparieren.", z * 100 // 1, D.HU_ZUSTAND * 100 // 1) end
end

local function anmelden(auto)
  local mangel = Z.mangel(auto)
  if mangel then return S.hinweis(mangel, TITEL) end
  if K.zahl_autos() >= D.MAX_AUTOS then return S.hinweis("Mehr als fünf Autos gehen nicht. Melde erst eins ab.", TITEL) end
  local schluessel, name, klasse = S.modell(auto)
  local schild = S.kennzeichen(auto)
  bearbeite(D.GEBUEHR.anmelden, {"Anmeldung %s", name}, function()
    table.insert(K.s.autos, {modell = schluessel, name = name, klasse = klasse, schild = schild, hu = D.HU_FAHRTEN, dreckig = false, fahrten = 0})
    S.hinweis(U("%s ist angemeldet. Du kannst online gehen.", name), TITEL)
  end, #K.s.autos == 0)
end

local function untersuchung(auto, e)
  local mangel = Z.mangel(auto)
  if mangel then return S.hinweis(mangel, TITEL) end
  bearbeite(D.GEBUEHR.hu, {"Hauptuntersuchung %s", e.name}, function()
    e.hu = D.HU_FAHRTEN
    S.hinweis(U("Bestanden. Gilt für %d Fahrten.", D.HU_FAHRTEN), TITEL)
  end, true)
end

-- Was man gerade beantragen kann: Liste aus {t = Text, preis = Cent, fn = Funktion}
function Z.angebot(auto)
  local l = {}
  if Z.arbeitet then return l end
  local e = auto and K.eintrag(auto)
  if not K.s.schein then l[#l + 1] = {t = "Schein beantragen", preis = D.GEBUEHR.schein, fn = schein} end
  if auto and not e and not K.gesperrt(auto) then l[#l + 1] = {t = "Auto anmelden", preis = D.GEBUEHR.anmelden, fn = function() anmelden(auto) end} end
  if K.s.punkte > 0 and K.s.schulung ~= S.datum() then
    l[#l + 1] = {t = "Nachschulung", preis = D.PUNKTE.schulung, fn = function()
      bearbeite(D.PUNKTE.schulung, "Nachschulung", function()
        K.s.punkte, K.s.schulung = math.max(0, K.s.punkte - D.PUNKTE.abbau), S.datum()
        S.hinweis(U("Geschafft. Du hast noch %s.", W.zahl_punkte(K.s.punkte)), TITEL)
      end)
    end}
  end
  if e and e.hu <= D.HU_FRUEH then l[#l + 1] = {t = "Hauptuntersuchung", preis = D.GEBUEHR.hu, fn = function() untersuchung(auto, e) end} end
  return l
end
return Z
