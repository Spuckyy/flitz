// FlitzGeld: die Geldbrücke für den Lua-Mod "Flitz". Lua kann in ViceHook kein Spielgeld buchen, ein Modul schon.
// Auftrag  flitz:geld          {"id":7,"betrag":-250}   betrag in ganzen Dollar, 0 fragt nur den Kontostand ab
// Antwort  flitz:geld_antwort  {"id":7,"ok":true,"stand":1234}
#include "main.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>

namespace {
HMODULE g_modul;
constexpr long long kHoechstens = 20000;  // so viel passt in die Geldbörse
constexpr int kVersuche = 120;            // in manchen Bildern nimmt das Spiel keine Buchung an

struct Auftrag { long long id, betrag; int versuche; };
std::deque<Auftrag> g_auftraege;  // nur im Skript-Thread benutzt

bool zahl(const char* json, const char* feld, long long* aus) {
    const char* p = json ? std::strstr(json, feld) : nullptr;
    if (!p) return false;
    p += std::strlen(feld);
    while (*p == ' ' || *p == ':') ++p;
    char* ende = nullptr;
    *aus = std::strtoll(p, &ende, 10);
    return ende != p;
}

void antwort(long long id, bool ok) {
    char text[128];
    std::snprintf(text, sizeof text, "{\"id\":%lld,\"ok\":%s,\"stand\":%lld}", id, ok ? "true" : "false",
                  static_cast<long long>(moneyGet(VH_MONEY_WALLET)));
    eventEmit("flitz:geld_antwort", text);
}

void auftragKommt(const char*, const char* json, void*) {
    Auftrag a{0, 0, 0};
    if (!zahl(json, "\"id\"", &a.id) || !zahl(json, "\"betrag\"", &a.betrag)) return;
    if (a.betrag > kHoechstens || a.betrag < -kHoechstens || g_auftraege.size() > 32) return antwort(a.id, false);
    g_auftraege.push_back(a);
}

void lauf() {
    eventSubscribe(g_modul, "flitz:geld", auftragKommt, nullptr);
    for (;;) {
        if (!g_auftraege.empty()) {
            Auftrag& a = g_auftraege.front();
            const long long stand = moneyGet(VH_MONEY_WALLET);
            int fertig = 0;  // 1 gebucht, -1 abgelehnt
            if (stand >= 0) {
                if (a.betrag == 0) fertig = 1;
                else if (a.betrag < 0 && stand < -a.betrag) fertig = -1;
                else if (a.betrag > 0 && stand + a.betrag > kHoechstens) fertig = -1;
                else if (moneyAdd(VH_MONEY_WALLET, a.betrag)) fertig = 1;
            }
            if (!fertig && ++a.versuche >= kVersuche) fertig = -1;
            if (fertig) {
                const Auftrag b = a;
                g_auftraege.pop_front();
                for (int i = 0; i < 10 && b.betrag; ++i) WAIT(0);  // der neue Stand kommt ein paar Bilder später
                antwort(b.id, fertig > 0);
            }
        }
        WAIT(0);
    }
}
}  // namespace

BOOL APIENTRY DllMain(HMODULE modul, DWORD grund, LPVOID) {
    if (grund == DLL_PROCESS_ATTACH) {
        g_modul = modul;
        scriptRegister(modul, lauf);
    } else if (grund == DLL_PROCESS_DETACH) {
        scriptUnregister(modul);
    }
    return TRUE;
}
