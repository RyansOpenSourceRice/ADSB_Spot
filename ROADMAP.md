# ROADMAP.md — adsb_spot

## Done (v0.1)

- DF dispatch + ICAO/Type-Code + CRC validators (squitter vs addressed).
- CPR airborne global decode (even+odd), Q-bit altitude, callsign,
  TC19 subsonic/supersonic components.
- AUnit suite with CPR pair vectors; SPARK Silver proof closure.

## Done (v0.2)

- Gillham (Q=0) altitude for AC13 and AC12, fail-closed with its own
  test vectors (invalid 100-ft digits, metric `M=1`, all-zero code).
- Surface-position (TC5..8) movement/track decode plus CPR surface
  global decode (NZ=19), reference-position quadrant resolution.
- DF24..31 Comm-D (ELM) handling (KE/ND/80-bit MD); DF20/21 Comm-B MB
  payload exposure; addressed-parity validation unchanged.
- TIS-B fine decoding (DF18 CF=2, TC20..22 GNSS height in metres) and
  a shared airborne-position field decoder.
- AUnit vectors for every new decoder path; GNSS/Comm-D vectors include
  synthetic frames with recomputed parity.

## Remaining operator step

- Alire index publication (`alr publish`) once API review closes.
  Deliberately excluded from the v0.2 implementation change.

## Explicitly not building

- RF demodulation / SDR front end (receiver's job).
- Multilateration / tracking (consumer's job).
- Mode S interrogations (UF) uplink encoding.
- Containers, hosted services, or runtime probes.
