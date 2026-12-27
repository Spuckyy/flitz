-- Das Fahrer-Abo. Es kostet nur an Spieltagen, an denen du fährst, und zeigt dir, ob es sich lohnt.
local D, W, S, K, A, U = require("daten"), require("wirtschaft"), require("spiel"), require("konto"), require("karte"), require("sprache")
local N = {}

function N.plan(id) for i, p in ipairs(D.ABOS) do if p.id == id then return p, i end end end
-- Das gebuchte Abo, auch wenn es gerade ruht
function N.gebucht() return K.s.abo and N.plan(K.s.abo.id) or nil end
function N.ruht() return K.schnitt() < D.SCHLECHT end
-- Das Abo, das jetzt wirkt: heute bezahlt und nicht wegen schlechter Bewertung ausgesetzt
function N.aktiv()
  local a = K.s.abo
  return a and a.datum == S.datum() and not N.ruht() and N.plan(a.id) or nil
end
function N.hat(was) local p = N.aktiv() return p and p[was] or nil end

-- Was Flitz von einer Fahrt behält. Ohne Angabe zählt das Abo, das gerade wirkt
function N.satz(plan)
  local r = K.rang().provision
  if plan == nil then plan = N.aktiv() end
  return plan and math.max(plan.mindestens, r - plan.provision) or r
end
function N.spart(cent) if K.s.abo and cent > 0 then K.s.abo.gespart = K.s.abo.gespart + cent end end
-- Provision für einen Betrag; was das Abo dabei spart, wird mitgezählt
function N.provision(cent)
  local r, s = K.rang().provision, N.satz()
  N.spart(math.floor(cent * (r - s) + .5))
  return math.floor(cent * s + .5)
end

local function starte(p, cent)
  K.s.abo = {id = p.id, datum = S.datum(), gespart = 0, bezahlt = cent}
  K.speichern()
end
-- fn(ok, Text)
function N.buche(id, fn)
  local a, p, nr = K.s.abo, N.plan(id)
  if N.ruht() then return fn(false, "Ein Abo gibt es erst ab 3 Sternen.") end
  if a and a.id == id then
    a.danach = nil
    K.speichern()
    return fn(true, U("%s läuft weiter.", p.name))
  end
  if a and a.datum == S.datum() then
    local alt, alte_nr = N.plan(a.id)
    if nr < alte_nr then  -- für heute ist das größere schon bezahlt
      a.danach = id
      K.speichern()
      return fn(true, U("Ab morgen hast du %s.", p.name))
    end
    local mehr = p.preis - alt.preis
    return K.zahle(mehr, p.name, function(ok, warum)
      if not ok then return fn(false, warum) end
      a.id, a.danach, a.bezahlt = id, nil, a.bezahlt + mehr
      K.speichern()
      fn(true, U("%s ist aktiv.", p.name))
    end)
  end
  if not K.s.probe then
    K.s.probe = true
    starte(p, 0)
    return fn(true, U("%s ist aktiv. Der erste Tag ist gratis.", p.name))
  end
  K.zahle(p.preis, p.name, function(ok, warum)
    if not ok then return fn(false, warum) end
    starte(p, p.preis)
    fn(true, U("%s ist aktiv.", p.name))
  end)
end
function N.kuendige(fn)
  local a = K.s.abo
  if not a then return end
  local heute = a.datum == S.datum()
  if heute then a.danach = "ende" else K.s.abo = false end
  K.speichern()
  fn(true, heute and "Gekündigt. Heute gilt dein Abo noch." or "Dein Abo ist beendet.")
end

-- Ein neuer Spieltag, an dem du fährst: Wechsel, Kündigung und Abbuchung
function N.tag()
  local a, heute = K.s.abo, S.datum()
  if not a or a.datum == heute then return end
  if a.danach == "ende" then
    K.s.abo = false
    K.speichern()
    return S.hinweis("Dein Abo ist beendet.", "Flitz")
  end
  if N.ruht() then return end  -- ruht und kostet nichts
  if a.danach then a.id, a.danach = a.danach, nil end
  local p = N.plan(a.id)
  if K.s.guthaben - p.preis < -D.KREDIT then
    K.s.abo = false
    K.speichern()
    return A.melde(U("Dein Guthaben reicht nicht für %s. Das Abo ist beendet.", p.name))
  end
  a.datum, a.bezahlt = heute, a.bezahlt + p.preis
  K.bussgeld(p.name, p.preis)
  K.speichern()
end
return N
