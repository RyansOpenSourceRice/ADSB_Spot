# DESIGN.md — adsb_spot v0.1

> Audience: the next maintainer. Answers "why is the project shaped this way?"

## What this project is

`adsb_spot` is an Ada/SPARK Silver library crate that decodes Mode S / ADS-B
1090ES frames. It sits on top of `spark-bits` (cursor + CRC-24/Mode S) and
adds the ADS-B layer: DF dispatch, ICAO/Type-Code extraction, CPR global
position, Q-bit altitude, callsign, and TC19 velocity components.

## Why this shape

- **Thin decoder over a shared cursor.** Every format decoder re-implements
  "offset + length" checks; the compositional failure (offset arithmetic vs
  length check at the boundary) is what breaks parsers. `spark-bits` owns
  that composition (`Buffer_Matches`, monotone `Pos`, fail-closed reads).
  This crate owns only ADS-B field semantics. No bit logic is re-derived here.
- **Fail-closed everywhere.** A short frame, an unknown DF, a CRC mismatch,
  a zone-mismatched CPR pair, a Gillham altitude, or one bad callsign sextet
  returns `Ok := False` with no partial output. There is no "best effort"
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
- **Gillham explicitly unsupported.** DF0/4/5 altitude with Q=0 is Gillham
  coded. Decoding it wrong invents an altitude. v0.1 returns
  `Supported := False`; Gillham is a named ROADMAP item, not a silent gap.

## Rejected alternatives

- **Re-deriving CRC-24 locally.** Rejected: `spark-bits` already instantiates
  CRC-24/Mode S (poly `0x864CFB`, seed 0) over the shared OpenPGP table from
  `LibCRC`. A second table here would be a second source of truth.
- **Float heading/speed in the library.** Rejected for v0.1: `atan2`/`sqrt`
  would widen the proof closure for a value the caller (which already has a
  float environment for display) can compute. Components are the contract.
- **Surface-position movement decoding.** Rejected for v0.1: track-angle
  quantisation belongs with a surface-model consumer, not the core decoder.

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

- Gillham (Q=0) altitude table: implement in-crate or delegate to a
  mode-c crate? Currently ROADMAP, leaning in-crate for the same fail-closed
  reason.
- DF24 Comm-B extended-length handling: needed for a wire-consuming
  application, out of scope for a squitter-first library.
- `container` (Trivy) and `dynamic` (Nyx) CI jobs are skipped: no container
  image and no network runtime in this library. `reliability` (Plumbline)
  is skipped: no LLM/agent code. OpenGrep `sast` runs.
