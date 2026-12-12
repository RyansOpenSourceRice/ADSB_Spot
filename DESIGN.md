# DESIGN.md — adsb_spot v0.1

> Audience: the next maintainer. Answers "why is the project shaped this way?"

## What this project is

`adsb_spot` is an Ada/SPARK Silver library crate that decodes Mode S / ADS-B
1090ES frames. It sits on top of `spark-bits` (cursor + CRC-24/Mode S) and
adds the ADS-B layer: DF dispatch, ICAO/Type-Code extraction, airborne and
surface CPR position, Q-bit/Gillham/GNSS altitude, callsign, TC19 velocity
components, surface movement/track, and Comm-B/Comm-D payload exposure.

## Why this shape

- **Thin decoder over a shared cursor.** Every format decoder re-implements
  "offset + length" checks; the compositional failure (offset arithmetic vs
  length check at the boundary) is what breaks parsers. `spark-bits` owns
  that composition (`Buffer_Matches`, monotone `Pos`, fail-closed reads).
  This crate owns only ADS-B field semantics. No bit logic is re-derived here.
- **Fail-closed everywhere.** A short frame, an unknown DF, a CRC mismatch,
  a zone-mismatched CPR pair, an invalid Gillham altitude, or one bad callsign
  sextet returns `Ok := False` with no partial output. There is no "best effort"
  decode path. This is the safety posture: a decoder that guesses invents
  traffic.
- **Integer-first, trig-free proof closure.** CPR needs an NL(latitude)
  function. The textbook form uses arccos; that would pull floating-point
  elementary functions into the SPARK closure. Instead NL is a branch table
  over |lat| (dump1090 thresholds), and velocity stops at components
  (E-W/N-S kt, vertical ft/min) so heading/speed-magnitude trig stays with
  the caller. CPR lat/lon themselves are range-checked `Long_Float`.
- **CRC overlay model kept explicit.** Squitters (DF17/18, DF11 II=0) carry
  bare CRC: the full-frame residue must be zero. Addressed replies
  (DF0/4/5/20/21) carry CRC XOR AA: the full-frame residue must equal the
  AA field. The two validators are separate procedures so a caller cannot
  silently validate an addressed reply against zero.
- **Gillham decoded as a separate, fail-closed path.** Q=0 is the legacy
  Mode C reflected-Gray encoding, not a high-altitude flag. v0.2
  reorders the digits, Gray-decodes the 500-ft and 100-ft halves, and
  rejects the 100-ft digits 0/5/6, the all-zero unavailable code, and
  results below -1200 ft. A Gillham result is never returned as if it
  were Q=1 linear, and `M=1` metric altitude still fails closed.
- **Surface position has a reference.** Surface CPR (NZ=19) is
  quadrant-ambiguous by design. `Decode_Surface_Global` therefore
  takes the receiver/reference latitude and longitude and selects the
  nearest valid quadrant; without a reference a global surface decode
  would have to guess, which the fail-closed posture forbids. Movement
  uses the DO-260B piecewise table with reserved codes failing closed.
- **TIS-B fine reuses the position field decoder.** DF18 CF=2 carries
  TC20..22 with GNSS height in metres. `ADSB_Spot.Position` owns the
  shared BDS 0,5 field layout; the decoder exposes CF so a caller can
  gate on `Is_TISB_Fine` without inventing a separate message path.
- **Comm-D is a distinct format.** DF24..31 share the `11` prefix; the
  low DF bits carry KE/ND rather than a 5-bit format number. The
  decoder maps all of 24..31 to `DF_24`, exposes KE/ND/MD, and keeps
  `Ok=False` until `Validate_Addressed` authenticates the AP overlay.

## Rejected alternatives

- **Re-deriving CRC-24 locally.** Rejected: `spark-bits` already instantiates
  CRC-24/Mode S (poly `0x864CFB`, seed 0) over the shared OpenPGP table from
  `LibCRC`. A second table here would be a second source of truth.
- **Float heading/speed in the library.** Rejected for v0.1: `atan2`/`sqrt`
  would widen the proof closure for a value the caller (which already has a
  float environment for display) can compute. Components are the contract.
- **Surface-position movement decoding.** Rejected for v0.1, then
  re-adopted in v0.2: the DO-260B movement/track fields are part of the
  wire format, not a consumer-side tracking model, so the library
  exposes speed and track but still does not integrate, smooth, or
  predict positions.

## Root-directory budget note

Per owned-repo standards the root prefers at most 8 files / 8 directories.
This repo intentionally exceeds the file budget at the root: the required
planning and disclosure files (`DESIGN.md`, `SPECIFICATION.md`,
`CHANGELOG.md`, `ROADMAP.md`, `MAINTAINERS.md`, `GOVERNANCE.md`,
`SECURITY.md`, `CITATION.cff`, `AGENTS.md`, `THIRD_PARTY_NOTICES.md`,
`renovate.json`, `alire.toml`, `adsb_spot.gpr`, `.pre-commit-config.yaml`,
`.gitignore`) plus the host-native CI config (`.github/`) are all required
by the same standards section. The overflow is intentional and documented
here rather than worked around with indirection.

## Open questions

- BDS register interpretation (Comm-B/BDS 2,0 callsign, BDS 5,0/6,0
  track and heading, BDS 4,0/4,4/6,5 selected altitude and status):
  the wire fields are exposed (MB/MD), but semantic BDS dispatch is a
  separate, larger contract. It is not silently guessed here.
- TIS-B coarse (DF18 CF=3) and management (CF=4) messages: CF is
  exposed, but only TIS-B fine (CF=2, TC20..22) is decoded as a
  position report.
- `container` (Trivy) and `dynamic` (Nyx) CI jobs are skipped: no container
  image and no network runtime in this library. `reliability` (Plumbline)
  is skipped: no LLM/agent code. OpenGrep `sast` runs.
