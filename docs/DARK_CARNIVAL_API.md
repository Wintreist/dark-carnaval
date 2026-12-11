# Dark Carnival GC API (working notes)

## Tickets (Overworld tokens)

Tickets shown in the event map "Билеты" section are **Overworld tokens**.

```protobuf
CMsgClientToGCOverworldGetUserData        // msg 8944
CMsgClientToGCOverworldGetUserDataResponse // msg 8945

CMsgOverworldUserData {
  CMsgOverworldTokenQuantity token_inventory = 1;
}
CMsgOverworldTokenQuantity {
  repeated CMsgOverworldTokenCount token_counts = 1;
}
CMsgOverworldTokenCount {
  uint32 token_id = 1;
  uint32 token_count = 2;
}
```

Request:

```lua
local req = protobuf.encodeFromJSON("CMsgClientToGCOverworldGetUserData", '{"overworld_id":12}')
GC.SendMessage(req.binary, 8944, req.size)
```

Response handler (msg 8945): decode
`CMsgClientToGCOverworldGetUserDataResponse`, read
`user_data.token_inventory.token_counts[]`.

### Token id -> ticket (event 54, overworld 12)

```text
1  Empress        (Императрица)
2  Hierophant     (Верховный жрец)
3  Chariot        (Колесница)
4  Justice        (Правосудие)
5  Hanged Man     (Повешенный)
6  Temperance     (Умеренность)
7  Tower          (Башня)
8  Moon           (Луна)
9  Sun            (Солнце)
10 Judgement      (Суд)
11 World          (Мир)
18 Carnival Scrap (Обрывки)
```

Verified against the in-game values (47 Justice / 29 Sun / 25 Scraps etc.).

## Act (season) selection

```protobuf
CMsgDOTAGetEventPoints { uint32 event_id; uint32 account_id; }        // 7387
CMsgDOTAGetEventPointsResponse {
  ...
  uint32 active_season_id = 10;                                        // 7388
}
CMsgClientToGCSetEventActiveSeasonID { uint32 event_id; uint32 active_season_id; } // 8806
CMsgClientToGCSetEventActiveSeasonIDResponse                                        // 8807
```

`active_season_id` in the event-points response is the currently selected act.

Season -> overworld mapping (from `scripts/events/dark_carnival.eventdef`):

```text
season_id 1 -> overworld_id 11
season_id 2 -> overworld_id 12
```

So: request event points -> read `active_season_id` -> query the matching
overworld -> read `token_inventory`.

## Hero -> tickets mapping

Each hero gives three tickets. The mapping lives client-side in the overworld
definition (compiled resource), not in GC:

```text
scripts/events/dark_carnival/darkcarnival_act1.vdata   # overworld 11
scripts/events/dark_carnival/darkcarnival_act2.vdata   # overworld 12
```

Parsed fields:

```text
m_vecTokenTypes[]  -> { m_unID, m_sName }          // token id -> name
m_vecHeroRewards[] -> { m_unHeroID, m_vecTokenNames[] } // hero -> 3 token names
m_unScrapTokenID   = 18 (CarnivalScrap)
```

The Lua script embeds the roster subset as `HERO_TICKETS[season][hero] = {token_id, ...}`
in `DarkCarnaval/modules/autoplay.lua`. Ticket farming ranks each checked hero by the sum of
its three ticket counts (lower = scarcer tickets) and picks that hero first.

To re-extract after a game update, decompile the two `.vdata_c` resources
(e.g. with `ValveResourceFormat` / `@gmvjs/source2`), read `m_vecTokenTypes`
and `m_vecHeroRewards`, then regenerate `HERO_TICKETS`.
