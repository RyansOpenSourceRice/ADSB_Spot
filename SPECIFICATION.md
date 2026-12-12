# SPECIFICATION.md — adsb_spot v0.1

> Audience: a reviewer, tester, or downstream user. Answers "what is the
> contract?" — not "why?" (that is DESIGN.md).

## Frames

- Input is `Spark_Bits.Byte_Array`: 7 bytes (56-bit short: DF0/4/5/11) or
  14 bytes (112-bit long: DF16/17/18/19/20/21/24). Any other length:
  `Ok := False`.
- Bit numbering is MSB-first within each byte (bit 0 = MSB of `Buf'First`),
  inherited from `Spark_Bits.Cursor`.
- `Decode_Frame` dispatches on DF (first 5 bits):
  `0 | 4 | 5 | 11 | 16 | 17 | 18 | 19 | 20 | 21 | 24..31` recognised;
  anything else: `Ok := False`, `DF = DF_Unknown`. DF24..31 are all
  Comm-D (ELM) and are reported as `DF_24` with the raw value in
  `DF_Raw`.

## Decoder contract (`ADSB_Spot.Decoder`)

- `Get_DF (Frame) return 0..31`: reads bits 1..5. Fails closed via cursor
  (`Truncated` when the frame is short).
- `Get_ICAO (Frame, ICAO, Ok)`: bits 9..32 (24 bits) — DF11/17/18 only.
  DF0/4/5/20/21 carry the address XORed into the parity overlay, not in the
  clear, so `Ok` is False for them (ICAO 0). Never returns overlay bits as
  if they were an address.
- `Get_Type_Code (Frame, TC, Ok)`: DF17/18 only; first 5 bits of ME
  (frame bits 33..37). Non-DF17/18: `Ok := False`.
- `Validate_Squitter (Frame, Ok)`: CRC-24 over the data bytes (all but the
  last 3) must equal the transmitted PI field. Applies to DF17/18 and DF11
  with II=0. DF11 with non-zero II needs the interrogator ID and is out of
  scope (documented, not guessed).
- `Validate_Addressed (Frame, Address, Ok)`:
  `CRC-24(data) xor Address = PI`. Applies to DF0/4/5/20/21
  (AP = CRC XOR AA). A wrong address fails; there is no default address.
- `Decode_Frame (Frame, Info)`: length gate, DF dispatch, ICAO extraction
  (clear-text DFs only), ME-present flag (long frames), Type_Code when
  DF17/18, squitter check reported as `CRC_Squitter_Ok`. Top-level `Ok` is
  true only for self-validating frames (DF17/18, DF11 II=0) whose length,
  DF, and squitter check all pass. Addressed replies (DF0/4/5/20/21/24..31)
  never reach `Ok=True` here — authenticating them needs
  `Validate_Addressed` with the caller-known address.
- Payload fields exposed by `Decode_Frame`:
  `ME_Data` (7 bytes) for DF17/18, `CF` for DF18, `MB` (7 bytes) for
  DF20/21, and `KE`/`ND`/`MD` (10 bytes) for DF24..31. The matching
  `Has_*` flags say whether the field was present. Short frames leave
  them zeroed and flagged absent.
- `Is_TISB_Fine (Info)`: true for DF18 with CF=2. TIS-B coarse (CF=3)
  and management (CF=4) are exposed as `CF` values but are not decoded
  as position reports here.

## CPR contract (`ADSB_Spot.CPR`)

- Input: one even + one odd frame, each with `Lat_CPR`, `Lon_CPR` in
  `0 .. 131071` (17 bits) and the `Odd` flag as transmitted (F=0 even, F=1
  odd). Caller pairs them (same ICAO, < 10 s apart); the library does not
  track time.
- `Decode_Global` is airborne (NZ=15). `Decode_Surface_Global` is
  surface (NZ=19): 90-degree latitude cells, `max(NL-1, 1)` longitude
  zones, and quadrant selection from a caller reference position
  (`Ref_Lat` in -90..90, `Ref_Lon` in -180..180). Surface latitude is
  chosen nearest the reference (with the -90/0/+90 special case);
  longitude is moved by whole 90-degree quadrants towards the reference
  and normalised to `[-180, 180)`. NL-zone mismatch, an out-of-range
  latitude, or a non-finite/out-of-range longitude fails closed.
- `NL (Lat)`: branch table over |lat| derived from the ICAO 9871 / RTCA
  DO-260B formula `floor(2*pi / arccos(1 - c/cos^2(lat)))`, `c=1-cos(pi/30)`
  (see Sun, The 1090MHz Riddle, Ch. 5). Boundaries rounded to 3 decimals;
  verified against the formula over 0..87 deg (agreement everywhere except
  within 0.002 deg of a boundary). Special cases per the reference:
  0 -> 59, 87 -> 2, > 87 -> 1. A boundary-adjacent pair can only fail
  closed (NL mismatch), never decode a wrong position. The range 1..59 is
  carried in the `Zone_Count` subtype (not just a postcondition) so the
  downstream int-to-float conversions stay provable at SPARK Silver.
- Global decode: `j`, `rlat0/rlat1` per ICAO 9871 with `floor` semantics
  (Ada `Integer` rounds — the Riddle and the N4LLZ guide both stress that
  `floor(-10.5) = -11`, not -10); fold >= 270 by -360;
  if `NL(rlat0) /= NL(rlat1)` then `Ok := False`; `ni = NL - Odd`,
  `m = floor(even_lon*(nl-1) - odd_lon*nl + 0.5)`; `lon` folded to
  `[-180, 180)`; polar `ni < 1` fails closed.
- Output `Lat in [-90, 90]`, `Lon in [-180, 180)` as `Long_Float`.
  Out-of-range results fail closed rather than wrapping silently.

## Altitude contract (`ADSB_Spot.Altitude`)

- `Alt_Result`: `Ok`, `Supported`, `Source` (`Barometric` | `Geometric`),
  `Alt_Ft`, and `Alt_M` (GNSS metres; zero for barometric results).
- `Decode_Qbit (N : 0 .. 2047; ...)`: `Alt = N*25-1000`, range
  `-1000 .. 50175`, `Source = Barometric`.
- `Decode_AC_13 (AC13 : 0 .. 8191; ...)`: M = bit 6, Q = bit 4.
  - `M=1`: metric encoding is not implemented; `Supported := False`,
    `Ok := False` (never reinterpret metric bits as feet).
  - `M=0, Q=1`: remove M and Q, decode the 11-bit N with `Decode_Qbit`.
  - `M=0, Q=0`: Gillham. Reorder the non-M/non-Q bits to
    `D2 D4 A1 A2 A4 B1 B2 B4 C1 C2 C4`, Gray-decode the 8-bit and
    3-bit halves, remap a 100-ft digit of 7 to 5, invert the 100-ft
    digit for odd 500-ft counts, and return
    `500*N500 + 100*N100 - 1300` ft. Codes with a 100-ft digit of
    0/5/6, all-zero AC, all-zero C digits, or a result below -1200 ft
    fail closed (`Ok := False`, `Supported := True`).
- `Decode_AC_12 (AC12 : 0 .. 4095; ...)`: inserts M=0 at bit 6 and
  reuses the AC13 Q/Gillham decoder. This is the ADS-B TC9..18 field.
- `Decode_GNSS_Height (Meters : 0 .. 4095; ...)`: TC20..22 GNSS height
  is a plain unsigned integer in metres; `Alt_M` is the raw value and
  `Alt_Ft` is `round(Meters * 3.28084)`. Zero means unavailable
  (`Ok := False`, `Supported := True`, `Source = Geometric`).
- Never returns a Gillham number as if it were Q=1 linear, and never
  returns a metric altitude as if it were feet.

## Callsign contract (`ADSB_Spot.Callsign`)

- Input: 8 x 6-bit values (48-bit ME subfield, TC1..4). Per the Riddle
  Ch. 4 table (`#ABCDEFGHIJKLMNOPQRSTUVWXYZ#####` ...): 1..26 -> 'A'..'Z';
  48..57 -> '0'..'9'; 32 -> ' '. Value 0 (`#`, unused) and anything else:
  `Ok := False`, output blanked (8 spaces).
- Output is always 8 characters; trailing padding is spaces, preserved
  (not trimmed) so round-trips are exact.

## Velocity contract (`ADSB_Spot.Velocity`)

- Input: TC19 ST1/ST2 10-bit E-W and N-S rates with sign bits, 9-bit
  vertical rate with sign (Riddle Ch. 7). Sew/Sns/Svr 0 = positive
  (east/north/up), 1 = negative. Speed = rate - 1 (x4 supersonic ST2);
  vertical = +/-64*(VR - 1) fpm.
- Rate 0 in either horizontal block: `Ok := False` (no data is not
  zero velocity). VR = 0: `Vr_Available := False` but `Ok` stays true —
  the horizontal components remain valid.
- Output: `Vx_Kt`, `Vy_Kt` in kt (signed, exact per spec; max encodable
  (1023-1)*4 = 4088), `Supersonic` echo, `Vr_Fpm` meaningful only when
  `Vr_Available`. No heading/speed magnitude (caller-side trig).

## Surface contract (`ADSB_Spot.Surface`)

- `Decode_Movement (Movement : 0 .. 127; ...)`: ADS-B v2 (DO-260B)
  piecewise-linear ground-speed table. Code 0 is `Ok=True,
  Available=False`; code 1 is stopped (0 kt); codes 2..8 step 0.125 kt,
  9..12 step 0.25 kt, 13..38 step 0.5 kt, 39..93 step 1 kt, 94..108
  step 2 kt, 109..123 step 5 kt, and 124 means 175 kt or greater.
  Reserved codes 125..127 fail closed (`Ok := False`).
- `Decode (ME : 7 bytes; ...)`: requires TC5..8. Exposes TC, movement,
  speed availability, track validity/degrees (`TRK * 360/128` when the
  status bit is set), time-sync, odd/even, and the raw 17-bit CPR
  latitude/longitude. A reserved movement code fails the whole message.
- The CPR pair is decoded with `ADSB_Spot.CPR.Decode_Surface_Global`.

## Position contract (`ADSB_Spot.Position`)

- `Decode (ME : 7 bytes; ...)` reads BDS 0,5 fields shared by ADS-B and
  TIS-B: TC, SS, SAF/NIC-B, 12-bit altitude, T, F, CPR lat/lon.
  - TC9..18 -> `Source = Barometric`, altitude via `Decode_AC_12`.
  - TC20..22 -> `Source = Geometric`, altitude via `Decode_GNSS_Height`
    (TIS-B fine uses these type codes on DF18 CF=2).
  - TC5..8 -> `Source = Surface`; altitude is not decoded here.
  - TC0, TC1..4, TC19, reserved TCs, and short ME arrays fail closed.
- `Ok` means the position fields decoded; altitude availability is
  reported separately by `Altitude.Ok` (an all-zero altitude does not
  invalidate a position report).

## Test vectors (all CRC-valid; cross-checked against Sun,
The 1090MHz Riddle, CC BY-NC-SA 4.0 — our independent implementation
uses the book's frames as vectors, not its text)

- `8D40621D58C382D690C8AC2863A7` (Riddle Ch. 5, even) /
  `8D40621D58C386435CC412692AD6` (Riddle Ch. 5, odd):
  DF17, ICAO `40621D`, TC 11, valid CRC-24/Mode S (data-vs-PI). The book's
  own parity bytes verify — no re-encoding was needed. CPR decodes to the
  book's answers: even-latest (52.25720214843750, 3.91937255859375),
  odd-latest (52.26578017412606, 3.938912527901786) (tolerance 0.001).
- `A0000C3800000000000000ED70D4`: DF20, AP = CRC xor `40621D`;
  `Validate_Addressed` passes with `40621D`, fails with any other address;
  `Decode_Frame` reports DF_20 with `Has_ICAO = False`, `Ok = False`
  (addressed replies need caller-side authentication by design).
- `5D40621D17B1C0` DF11 shape covered by dispatch test (CRC depends on II;
  suite asserts dispatch, not a fixed parity).
- `8D485020994409940838175B284F` (Riddle Ch. 7 msg A): CRC-valid;
  ST1, Sew=1/Vew=9, Sns=1/Vns=160, Svr=1/VR=14 ->
  Vx=-8, Vy=-159, Vr=-832 fpm (book's answers).
- `8D4840D6202CC371C32CE0576098` (Riddle Ch. 4): CRC-valid; TC4,
  sextets 11,12,13,49,48,50,51,32 -> "KLM1023 " (book's answer).
- Altitude: AC12 `0xC38` / AC13 `0x1838` -> N=1560 -> 38000 ft
  (Riddle Ch. 5 example: `110000111000`, Q-bit removed -> 1560).
  DF4 `20001718029FCD` carries AC13 `0x1718` (Q=1) -> 36000 ft.
  Gillham AC13 `0x0623` -> 50000 ft; AC13 `0x1100` has an invalid
  100-ft digit and fails closed. GNSS height 1000 m -> 3281 ft.
- Comm-B: `A000083E202CC371C31DE0AA1CCF` (DF20) exposes MB bytes
  33..88; `A8001EBCFFFB23286004A73F6A5B` (DF21) likewise.
- Surface: movement frames from the pyModeS v2 corpus decode to
  0/1/7.5/8/15/70/100/175 kt at codes 0/1/24/25/39/94/109/124.
  The LFBO pair `903a23ff426a38565950432ebf95` (even) /
  `903a23ff426a4e65f7487a775d17` (odd), referenced at 43.63 N,
  1.37 E, decodes to 43.62646 N, 1.37476 E (odd newest).
- TIS-B fine: a synthetic DF18 CF=2 frame carrying TC20 with 500 m
  GNSS height and recomputed parity; `Is_TISB_Fine` is true and
  `Position.Decode` reports `Source = Geometric`, `Alt_M = 500`.
