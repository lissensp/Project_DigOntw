# Game Store — PS-assisted game downloading (Option A)

Branch `feature/game-store` adds the Zynq PS into the design: the ARM runs an
HTTP client that logs in via QR + homelab SSO, lists "ROMs" from a blob store,
and either selects a game on the library bitstream or loads a per-game
bitstream as a PYNQ overlay.

## Architecture

```
            phone                    homelab (services VM)
┌───────────────┐   scan    ┌──────────────────────────────────────┐
│ Authelia SSO  │──────────►│ games-auth.lissensp.be (authelia:true)│
│  approve page │  approve  │   /verify /approve                   │
└───────────────┘           │ games.lissensp.be (authelia:false)   │
                            │   /device/code /device/token /roms/* │
                            └──────────────┬───────────────────────┘
   PYNQ-Z2                                  │ HTTP(S)
┌──────────────────────┐                    │
│  PS (ARM, Linux)     │◄───────────────────┘
│  ps/store_client.py  │  device flow + download
│   │ AXI GPIO (BD)    │
│   ▼                  │  PL:
│  iSel/start/fire ────┼──► top_store.v (same game signaling)
│  QR bytes ───────────┼──► qr_overlay.v (33x33 bitmap -> VGA)
└──────────────────────┘
```

## New pieces vs `feature/game-library`

| Piece | File | Role |
|---|---|---|
| QR overlay | `src/games/qr_overlay.v` | 33×33 QR RAM (byte-written via GPIO), rendered centered on VGA |
| Store top | `src/top_store.v` | like `top_games` but iSel/start/fire come from AXI GPIO; physical buttons via `gpio1[5]` |
| Block design | `bd/build_bd.tcl` | Zynq PS + dual AXI GPIO + full bitstream build |
| Client | `ps/store_client.py` | device flow, QR upload, ROM list/download, `pynq.Overlay` load |
| Blob store | homelab `stacks/gamestore` | device-auth service + ROM files (see its README) |

## GPIO map

One dual-channel `axi_gpio` peripheral at `GPIO_BASE` (Vivado Address Editor
assigns it — first axi_gpio typically lands at `0x4120_0000`; confirm in
Window > Address Editor, the generated `.hwh`, or `xparameters.h`).

| Register | Offset | Bits |
|---|---|---|
| ch1 data | +0x00 | `[2:0]` iSel, `[3]` start, `[4]` fire, `[5]` physical-buttons enable |
| ch2 data | +0x08 | `[7:0]` QR data byte, `[14:8]` byte addr, `[15]` write strobe, `[16]` show |

## Build & run

```bash
vivado -mode batch -source bd/build_bd.tcl   # -> out/top_store.bit + .hwh
# on the board (PYNQ image):
python3 ps/store_client.py --base https://games.lissensp.be
# then pick a game -> client sets iSel or loads the downloaded .bit
```

## Auth sequence detail

1. `POST /device/code` → `{device_code, user_code}`
2. Client uploads QR(`https://games-auth.lissensp.be/verify?c=<user_code>`)
   bitmap into `qr_overlay` via gpio2, shows it on VGA
3. Phone scans → Authelia SSO → Approve → server marks code for that user
4. Client polls `POST /device/token` (HTTP 428 until approved) → bearer token
5. `GET /roms/index.json` + `GET /roms/<file>` with the token

The board never does SSO — it only needs network reachability to
`games.lissensp.be`. Humans authenticate on their own device.
