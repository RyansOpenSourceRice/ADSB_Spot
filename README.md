# ADSB_Spot

[![License](https://img.shields.io/badge/license-Apache--2.0-blue?style=flat-square)](LICENSE)
[![Alire](https://img.shields.io/badge/alire-adsb__spot-orange?style=flat-square)](https://alire.ada.dev/crates/adsb_spot.html)
[![SPARK Silver](https://img.shields.io/badge/SPARK-silver-lightgrey?style=flat-square)](https://docs.adacore.com/gnat_ugn/html/gnat_ugn/gnat_ugn/gnatprove.html)
[![CI](https://img.shields.io/github/actions/workflow/status/RyansOpenSourceRice/ADSB_Spot/ci.yml?style=flat-square)](https://github.com/RyansOpenSourceRice/ADSB_Spot/actions)

Independent Ada/SPARK decoder for Mode S / ADS-B 1090ES (DF17/18 squitters,
DF0/4/5/11/20/21, DF24..31 Comm-D, CPR position, CRC-24) — fail-closed,
built on spark-bits. Unofficial implementation; no affiliation with ICAO,
EUROCAE, or dump1090 authors.

## Scope (v0.2)

- `ADSB_Spot.Decoder` — DF (5 bits), CA, ICAO/AA (24 bits, DF11/17/18 only),
  Type Code (5 bits); frame-length gate (7 vs 14 bytes); CRC-24/Mode S via
  `Spark_Bits.CRC_Mode_S` (squitter: CRC(data) = PI; addressed:
  CRC(data) xor AA = AP). Fail-closed: bad length, unknown DF, CRC mismatch,
  clear-text ICAO requested from an addressed DF, or CPR zone-mismatch
  returns `Ok := False`, never a guessed field.
- `ADSB_Spot.CPR` — compact-position-report global decode (even + odd pair,
  airborne NZ=15); NL via branch table (no trig imports); range-checked
  `Long_Float` lat/lon; zone-mismatch and polar cases fail closed.
- `ADSB_Spot.Altitude` — Q-bit barometric altitude (`N * 25 - 1000` ft),
  Gillham (Q=0) reflected-Gray altitude with fail-closed invalid codes,
  and TC20..22 GNSS height in metres (converted to feet).
- `ADSB_Spot.Callsign` — 8 x 6-bit ICAO callsign (A-Z, 0-9, space); any other
  6-bit value fails the whole callsign.
- `ADSB_Spot.Velocity` — TC19 subtypes 1-2 airborne components (E-W, N-S in
  kt, vertical rate in ft/min, supersonic x4 scale); heading/speed-magnitude
  left to the caller (no trig in the proof closure).
- `ADSB_Spot.Surface` — TC5..8 movement/track and raw CPR fields.
- `ADSB_Spot.Position` — shared BDS 0,5 fields for barometric (TC9..18),
  GNSS/TIS-B fine (TC20..22), and surface (TC5..8) position messages.
- `ADSB_Spot.CPR` — airborne and surface global decode (surface takes a
  reference position for quadrant resolution).
- `ADSB_Spot.Decoder` — DF24..31 Comm-D fields (KE/ND/MD), DF20/21 Comm-B
  MB, DF18 CF/TIS-B fine classification, plus ME extraction.
- Built on `spark-bits` (`Spark_Bits.Cursor`, `Spark_Bits.CRC_Mode_S`).
  No exceptions, SPARK Silver.

Out of scope: RF demodulation, Mode S interrogations (UF), multilateration,
tracking/smoothing, semantic BDS register dispatch, and TIS-B coarse/management
position decoding.

## Use

```ada
with ADSB_Spot.Decoder;

--  14-byte 1090ES frame from your receiver:
Frame : Spark_Bits.Byte_Array (1 .. 14) := (...);
Info  : ADSB_Spot.Decoder.Frame_Info;
begin
   ADSB_Spot.Decoder.Decode_Frame (Frame, Info);
   if Info.Ok and then Info.DF = 17 then
      --  Info.ICAO, Info.Type_Code, Info.ME_Valid ...
   end if;
end;
```

## Proof and test

```sh
alr pin spark_bits --use https://github.com/RyansOpenSourceRice/spark-bits.git --branch main
alr build
alr test
sh scripts/prove-silver.sh
```

## License

Apache-2.0. See LICENSE and THIRD_PARTY_NOTICES.md.
