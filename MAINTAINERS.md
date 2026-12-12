# MAINTAINERS.md — adsb_spot

- Maintainer: Ryan (solo maintainer).
- Scope: independent Ada/SPARK decoder for Mode S / ADS-B 1090ES —
  DF dispatch, CRC-24, CPR (airborne and surface), altitude (Q-bit,
  Gillham, GNSS), callsign, velocity components, surface movement/track,
  Comm-B/Comm-D payload exposure, and TIS-B fine position fields.
- What this library does not do: RF demodulation, interrogations,
  multilateration, tracking/smoothing, semantic BDS register dispatch.
  Those belong in receiver/tracker crates, not here.
- Becoming a co-maintainer: sustained, reviewed contributions plus
  agreement to the fail-closed decoder posture (no guessing decodes)
  and SPARK Silver proof gate. Proposed in an issue; decided by Ryan.
