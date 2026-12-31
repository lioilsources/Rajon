# Na špiona (plán Z6c)

Plán: `Prompts/09-PLAN-zabava.md`, §7.3. První soutěžní režim po síti, 2–8 hráčů.
Pravidla jsou v `lib/core/modes/spy.dart`, čísla v `balance.dart` (`spy…`).

## Pravidla

- Zakladatel vybere čtvrť. Hra v ní najde místo s nejvíc chodníky a vyznačí kruh
  (50 m + 8 m za hráče).
- Každý hráč vypadá jako náhodný chodec. Nemá jmenovku, kroužek ani zvláštní tečku na mapě;
  svůj tenký kroužek vidí jen on sám.
- **Splynout** (tlačítko Čin): postava jde po chodníku stejným kódem jako chodci, včetně
  přecházení a útěku před střelbou. Zbraň není vidět a zdraví se vrací. Končí dalším stiskem,
  páčkou, úderem, úskokem nebo zásahem.
- Úder zezadu vyřadí hned a je za 2 body, jiné vyřazení za 1 bod. Pěst nebo pistole s 6 náboji.
- Zabitý chodec stojí bod a hráče 10 s všichni vidí. Totéž platí mimo kruh po 4 s.
- Vyřazený hráč se hned vrátí jinde v kruhu v jiném převleku. Na místě zůstane tělo.
- Kolo trvá 5 minut. Pak 12 s výsledky a další kolo na jiném místě čtvrti.

Policie, zakázky, gangy, obchody, auta a nálezy v režimu odpočívají (`Sim._stepTown` neběží).

## Jak to drží pohromadě

- `PlayerState.guise` je chodec, za kterého hráč jde. Je v `Pedestrians.led`, ne ve `walkers`:
  jinde ve hře ho zastupuje hráč sám.
- Vzhled dává číslo chodce (`SpyAgent.look`), takže tělo po hráči vypadá stejně jako on.
- Chodci i splývající hráči se na okraji kruhu otáčejí, dav má stálý počet
  (60 + 8 za hráče).
- Úder se natáčí na nejbližšího člověka, ať je to chodec nebo hráč, aby neprozradil, kdo je kdo.

Testy: `test/core/modes/spy_test.dart`, `test/net/relay_game_test.dart` a průchod
`integration_test/spy_tour_test.dart` (potřebuje `cd server/relay && npm run dev`).
