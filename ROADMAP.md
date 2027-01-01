# ROADMAP — Rajon

Akční hra shora (Flutter + Flame, iOS/Android/desktop) na skutečné mapě Hanspaulky z OSM; deterministické jádro, lockstep po síti přes relay na Cloudflare Workers, nebo po Wi-Fi přes zařízení zakladatele.

Rozdíl mezi plánem a skutečným stavem k **1. 1. 2027**, ověřeno proti hlavní větvi repa. Co z repa ověřit nejde, je označené „neověřeno“.

## Stav

- Stav: aktivní (v0.15.x-alpha)
- Poslední commit 2027-01-01
- Sdílené balíčky: telemetrie, žádost o hodnocení; chybí Ol1n Pass

## Zbývá

- [x] Z6c „Na špiona“ (v0.14.0-alpha, `docs/spion.md`) a hra po Wi-Fi bez internetu (v0.15.0-alpha, `docs/sit.md`); na skutečných telefonech neověřeno
- [ ] Z6c: další herní režimy po jednom: Policajti a zloději, obrana základny, domination, deathmatch/vlajka/S&D (`Prompts/09-PLAN-zabava.md` §7.3 a tabulka kroků)
- [ ] Vnitřky budov pro loupež (druhá vrstva mapy, spolu s kanalizací) (`Prompts/09-PLAN-zabava.md` §7.4)
- [ ] Z7: příběh (zátah na gang, útěk, volba nové čtvrti) a větší mapa po prstencích (Střešovice…Únětice), svět po oblastech místo jednoho `world.bin` 6,8 MB (`Prompts/09-PLAN-zabava.md` §8)
- [ ] Vlastní tvář hráče z Avataru: export „herního balíčku“ (`Prompts/rajon-balicek.md` v repu Avatar; neověřeno)
- [ ] Vydání do obchodů a ruční kroky: `docs/release.md`; screenshoty a video handoffy `Prompts/02`, `03` (stav neověřen)
- [ ] Plány M7 (postup party, den/noc, tramvaje a vlaky), M8 (počasí; M8.2 hotové), M9 (základna, gangy; hotové), M10 (ovladač; hotové): M7b tramvaje/vlaky neověřeno

## Údržba

Po milníku odškrtni hotové, doplň nové a oprav datum. Podrobnosti patří do plánů, tady je jen výtah.
