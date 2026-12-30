# Anonymní statistiky

Rajón posílá malou sadu anonymních událostí přes
[`ol1n_telemetry`](https://github.com/lioilsources/Ol1nTelemetry) na vlastní server
(StoreMetrics, id `rajon`). Seznam níže se přesně shoduje se slovníkem v
`lib/game/measure.dart`, hlídá to `test/measure_test.dart`.

- Žádný identifikátor, jméno, kód místnosti, poloha ani text. Jen výčty, pásma a čísla.
- Bez `TELEMETRY_KEY` a `TELEMETRY_HOST` v buildu se nic nezaznamená ani neodešle
  a vypínač v Nastavení není vidět.
- Vypnutí v Nastavení smaže i neodeslané události.
- Nová událost nebo vlastnost je změna stránky o soukromí: nejdřív se zeptat Olina.

Žádost o hodnocení řídí `ol1n_liveops`: po dokončené zakázce nebo získané čtvrti,
nejdřív třetí aktivní den a po pěti zakázkách, nejvýš třikrát za rok.

## Common properties

Sent with every event.

| Property | Type | Values |
|---|---|---|
| `app_version` | enum | version of the installed app |
| `platform` | enum | `ios`, `android`, `macos`, `windows`, `linux`, `other` |
| `lang` | enum | `cs`, `en` |
| `session_band` | enum | `1`, `2`, `3-5`, `6-10`, `11+` |
| `days_band` | enum | `0`, `1`, `2-6`, `7-29`, `30+`, `pre` |
| `first_session` | bool | yes/no |
| `tester` | bool | yes/no |

## Events

### `app_open`

Core event (ol1n_telemetry).

| Property | Type | Values |
|---|---|---|
| `start` | enum | `cold`, `resume` |
| `session_band_first` | bool | yes/no |
| `days_band_first` | bool | yes/no |
| `day_first` | bool | yes/no |
| `week_first` | bool | yes/no |
| `month_first` | bool | yes/no |
| `install_week` | int | optional, 0–10000 |
| `day_index` | int | optional, 0–400 |
| `campaign` | campaign | optional, `^[a-z0-9-]{1,24}$` |

### `screen_view`

Core event (ol1n_telemetry).

| Property | Type | Values |
|---|---|---|
| `screen` | enum | `title`, `wardrobe`, `room`, `game`, `map`, `settings`, `other` |
| `prev` | enum | `title`, `wardrobe`, `room`, `game`, `map`, `settings`, `other`, `none` |

### `screen_leave`

Core event (ol1n_telemetry).

| Property | Type | Values |
|---|---|---|
| `screen` | enum | `title`, `wardrobe`, `room`, `game`, `map`, `settings`, `other` |
| `secs` | int | 0–86400 |
| `actions` | int | 0–100000 |

### `session_pause`

Core event (ol1n_telemetry).

| Property | Type | Values |
|---|---|---|
| `active_secs` | int | 0–86400 |
| `screen` | enum | `title`, `wardrobe`, `room`, `game`, `map`, `settings`, `other`, `none` |
| `screen_secs` | int | 0–86400 |

### `activation`

Core event (ol1n_telemetry).

| Property | Type | Values |
|---|---|---|
| `secs` | int | 0–86400 |

### `feature_use`

Core event (ol1n_telemetry).

| Property | Type | Values |
|---|---|---|
| `feature` | enum | `coop`, `network`, `gamepad` |

### `feature_snapshot`

Core event (ol1n_telemetry).

| Property | Type | Values |
|---|---|---|
| `f_coop` | bool | yes/no |
| `f_network` | bool | yes/no |
| `f_gamepad` | bool | yes/no |
| `features_used` | int | 0–3 |

### `game_start`

A game begins: a new one, the saved one, or one over the network. `players` counts everyone in it.

| Property | Type | Values |
|---|---|---|
| `mode` | enum | `new`, `saved`, `network` |
| `players` | int | 0–8 |

### `net_end`

A network game ends on this device: left on purpose, the line broke, or the worlds drifted apart.

| Property | Type | Values |
|---|---|---|
| `result` | enum | `left`, `lost`, `drifted` |

### `core_action`

A job from a dispatch was finished.

| Property | Type | Values |
|---|---|---|
| `action` | enum | `job_done` |

### `paywall_view`

Part of the shared LiveOps set. The game sells nothing, so it is never sent.

| Property | Type | Values |
|---|---|---|

### `review_requested`

The system's review dialog was asked for, and after what.

| Property | Type | Values |
|---|---|---|
| `moment` | enum | `job_done`, `district_won` |

### `store_review_link`

“Rate the game” was tapped in Settings.

| Property | Type | Values |
|---|---|---|
