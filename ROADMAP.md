# ROADMAP.md — adsb_spot

## Now (v0.1)

- DF dispatch + ICAO/Type-Code + CRC validators (squitter vs addressed).
- CPR airborne global decode (even+odd), Q-bit altitude, callsign,
  TC19 subsonic/supersonic components.
- AUnit suite with CPR pair vectors; SPARK Silver proof closure.

## Next

- Gillham (Q=0) altitude table, fail-closed with its own test vectors.
- Surface-position (TC5..8) movement + CPR surface (NZ=19) decode.
- DF24 Comm-B extended handling; TIS-B (TC20..22) fine decoding.
- Alire index publication (`alr publish`) once API review closes.

## Explicitly not building

- RF demodulation / SDR front end (receiver's job).
- Multilateration / tracking (consumer's job).
- Mode S interrogations (UF) uplink encoding.
