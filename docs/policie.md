# Policie, svědci a pověst čtvrtí (plán Z3)

Logika je v `lib/core/law/law.dart`, čísla v `Balance` (sekce „the law“). Plán: `Prompts/09-PLAN-zabava.md` §4.

## Činy a svědci
- Činy: rychlá jízda před policií, krádež auta s řidičem, střelba (nejvýš jednou za 2 s), zraněný chodec, zabitý chodec, zraněný a zabitý policista.
- Čin se počítá, jen když ho viděl chodec nebo policie do 40 m a mezi nimi nic nestojí. Výstřel slyší každý do 120 m. Zraněný policista čin vidí vždy.
- Každý čin přidá body (`Balance.crimeHeat`). Prahy `Balance.wantedHeat` (1, 4, 8, 13, 20) dávají hledanost 1–5.
- Volný výhled testuje `CollisionMap.clearLine` (úsečka proti zdem a budovám). `Combat.lineOfSight` ji používá taky, takže gang ani parta už nestřílí přes domy.

## Co hledanost přinese
| Hledanost | Reakce |
|---|---|
| 0 | dvě hlídková auta v provozu u hráče; rychlá jízda před nimi = pokuta na místě |
| 1 | jedno auto přijede podle pravidel, strážníci vystoupí a dají pokutu |
| 2 | pronásledování: auta jedou na majáky přes křižovatky, trasa se přepočítává každé 1,5 s |
| 3 | zátarasy: auto napříč silnicí a dva strážníci na nejbližších výjezdech ze čtvrti (hlavní silnice, 60–450 m od hráče); plakát „Hledá se“ u míst ve čtvrti |
| 4–5 | strážníci střílejí (na 5 samopaly) |

- Policie střílí i dřív, když hráč zranil policistu.
- Auta pronásledovatelů vznikají mimo dohled na silnicích 80–170 m od hráče a jedou po síti jako auta gangu (`Traffic.routeTo`). U hráče pěšky nebo v zastaveném autě (do 16 m) zastaví a strážníci běží (5,6 m/s, hráč 6).
- Strážník, který zůstane přes 90 m za hráčem a mimo dohled, z mapy zmizí; pošle se další auto.

## Setřesení
- Mimo dohled policie (55 m, v noci a za špatného počasí méně) klesá hledanost o stupeň za 10–30 s podle stupně.
- Dílna: přestříkání nebo nová poznávací značka (90 Kč) hledanost hned smaže. Na služebně se dá zaplatit pokuta.

## Dopadení
Strážník u hráče pěšky (nebo u zastaveného auta) 0,8 s, nebo hráč pod 25 HP a strážník do 15 m. Hra se zastaví a panel nabídne:
- **Vzdát se:** pokuta podle stupně (80–800 Kč). Od stupně 2 zabaví náboje (pistole si nechá 12) a hráč se probere před nejbližší služebnou. Sklad na základně zůstává.
- **Uplatit:** cena 60–750 Kč, s vlivem ve čtvrti až o polovinu levnější, ve vlastní čtvrti ještě o 30 % levnější. Šance 90 % až 30 %, s vlivem vyšší. Nevyjde-li, peníze zůstanou a hledanost stoupne.
- **Utéct:** hledanost +1 a 4 s náskok, kdy hráče nikdo nechytí.

## Víc hráčů
- Hledanost je společná (rozhodnutí 30. 12. 2026): čin jednoho platí pro všechny a hvězdy vidí každý.
- Auta i strážníci jdou po nejbližším hráči. Nová auta a zátarasy se posílají za tím, kdo je nejblíž místu, kde policie naposledy někoho viděla (`Law.lastSeen`). Počet aut se s počtem hráčů nezvyšuje.
- Hledanost klesá, jen když policie nevidí nikoho.
- Zatčený je vždy jen jeden hráč najednou; panel vidí a odpovídá jen on (`Arrest.player`). Ostatní hrají dál a policie po nich jde.
- Pokutu nebo úplatek platí zatčený a tím je čisto pro všechny. Útěk zvedne hledanost všem.
- Po síti má na odpověď 15 s (`Balance.arrestAnswer`), pak se vzdá sám.

## Čtvrti
- Ve vlastní čtvrti (vliv od 60) činy, které by daly jen hledanost 1, projdou.
- Zabitý chodec ubere 6 vlivu ve čtvrti a 60 Kč odškodného.
- Pod 10 vlivu čtvrť hráče **nenávidí**: obchody o 25 % dražší, činy váží 1,5×, vliv se sám nevrací. Dispečink pak nabízí zakázku **Smír** (zásilka napříč čtvrtí, 220 Kč); po ní je vliv zpět na 20.

## Mapa, zvuk a uložení
- Služebny: role místa 9 z `amenity=police` (v OSM jen Dejvice a Bubeneč) a dvě doplněné v `overrides.yaml` (Hanspaulka, Podbaba).
- Policejní auto: bílé s modrým pruhem a majákem, který při hledanosti bliká; siréna je syntetizovaná smyčka (`tool/audio/make_sounds.py`). Megafon je zatím jen titulek; hlas přijde s hlasy ulice v Z5.
- Uložení verze 7: hledanost, body, plakáty. Policie se po načtení vrací mimo dohled.
