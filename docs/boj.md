# Boj (M4)

Jádro je v `lib/core/combat/`, čísla v `lib/core/balance.dart`, kreslení v `lib/game/combat_painter.dart`.

## Zbraně a poškození
- Ruční zbraně: pistole, samopal, granáty, raketomet, plamenomet (přepíná Zbraň / Q). Ve voze kulomet, v tanku kanón, náboje neomezené.
- Druhy poškození: kulka, výbuch, oheň, náraz. Kulky pancéřovanému autu ani tanku neublíží. Výbuch je ubírá zčásti. Oheň pancéřované auto pálí po 2 s souvislého plamene, tank po 4 s.
- Výbuch slábne ke kraji poloměru na 40 %. Vesta pohltí polovinu zásahu, dokud vydrží.
- Vůz má šest zón: čtyři rohy a dva boky. První zásah rohu zhasne jeho světlo. Opotřebení nad 8 % HP zónu promáčkne, nad 20 % ji rozbije. Dva rozbité přední rohy snižují nejvyšší rychlost.
- Pod 20 % HP vůz hoří a ztrácí 2 % HP za sekundu. Po vyhoření do 3 s vybuchne s poloměrem 8 m a zůstane z něj vrak. Hráč ve voze dostane hlášku, a když stojí venku poblíž, vidí kruh bezpečné vzdálenosti.
- Nárazy nad 4 m/s poškodí oba vozy. Vůz řízený hráčem srazí lidi.
- Miny: nejvýš 5 najednou, kladou se za vůz, odjistí se po 1,2 s.

## Míření (plán §7)
- Bez cíle se střílí po směru postavy s domířením na nejbližšího nepřítele v kuželu.
- Ťuknutí do světa zamkne cíl nebo bod. Ťuknutí na zámek ho zruší.
- Dvojí ťuknutí vystřelí nebo hodí granát na místo.
- Ve schématu B střílí pravá páčka nad 45 %. Na macOS myš míří a levé tlačítko střílí.

## Nepřátelé a parta
- Hlídky: 26 míst podle semínka světa, skupiny po 2–3. Objeví se, když je hráč 50–150 m daleko. Zmizí za 230 m, po vybití se obnoví za 2 min.
- Parta jde po stopě hráče, střílí na nepřátele a nastupuje s ním. Tlačítko Vysadit (X) ji vysadí.

## Nálezy
- Místa jsou lavičky a koše z OSM a body v parcích a lesích (`world.bin` v4). Aktivních je 5 % podle semínka světa.
- Nález obsahuje náboje do jedné zbraně nebo vestu. Sebraný se vrátí po 10 minutách.

## Ladění
Panel v ladicím buildu má tlačítka Pancíř, Oprava a + parťák. Do M5 zastupují dílnu a bar.

## Místa a obchody (M5)
- U vchodu místa (barevná plocha na silnici) se objeví tlačítko. Otevře panel místa a hra se zatím zastaví.
- Bistro prodává jídlo, zbrojnice vestu a náboje, benzín tankování. Dílna nabízí opravu, pancíř, mytí a lak. V baru se najímá parťák.
- Nákup jde do jádra jako `ShopOrder` v `PlayerIntent`, takže je deterministický.
- Ceny jsou v `Balance` (podle prototypu): jídlo 20, vesta 45, náboje 35, mytí 12, lak 25, nábor 80 a pancíř 320 Kč. Palivo stojí 0,85 Kč za jednotku, oprava 0,9 Kč za chybějící HP.
- Jízda mimo silnici auto zašpiní.
- Po smrti se hráč probere u vchodu nejbližšího bistra. Zaplatí pokutu 10 % peněz, nejméně 50 Kč.
- Místa mají stav s vlastníkem. Zatím je bez vlastníka, ale ukládá se.
