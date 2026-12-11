# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/).

## [Unreleased]

### Added

- Initial `adsb_spot` crate: `Decoder`, `CPR`, `Altitude`, `Callsign`,
  `Velocity` child packages over `spark-bits`, SPARK Silver, AUnit suite.
- Owned-repo standard files: `DESIGN.md` / `SPECIFICATION.md` split,
  `ROADMAP.md`, `MAINTAINERS.md`, `GOVERNANCE.md`, `SECURITY.md`,
  `CITATION.cff`, `AGENTS.md`, `THIRD_PARTY_NOTICES.md`, `renovate.json`,
  `.pre-commit-config.yaml`, GitHub Actions CI (`pre-commit`, `test`, `sast`).
- Gillham altitude with invalid-digit, metric (`M=1`), and all-zero
  fail-closed vectors; `Decode_AC_12` for ADS-B; GNSS height decode.
- `ADSB_Spot.CPR.Decode_Surface_Global` (NZ=19, reference quadrant).
- `ADSB_Spot.Surface` (TC5..8 movement/track/CPR) and
  `ADSB_Spot.Position` (TC9..18, TC20..22, TC5..8 shared fields).
- AUnit suites for surface movement/CPR, position/TIS-B, Comm-B/Comm-D,
  and the new altitude paths (36 tests total).

### Changed

- `ADSB_Spot.Altitude.Decode_AC_13` now decodes Gillham (Q=0) instead of
  reporting it unsupported, and `Alt_Result` carries `Source`, plus
  `Alt_M` for GNSS results. The AC13 Q=1 bit removal was corrected (the
  old test vector was an AC12 value; AC13 `0x1838` is the 38000 ft code).
- `ADSB_Spot.Decoder.To_DF` maps every raw DF from 24 through 31 to
  `DF_24` (Comm-D is identified by its `11` prefix, not a 5-bit code).
- `ADSB_Spot.Decoder.Frame_Info` now exposes CF, ME, MB, KE/ND/MD, and
  `Is_TISB_Fine`; addressed replies still require `Validate_Addressed`.
- CI: pinned GitHub Actions to full commit SHAs and installed OpenGrep
  from a checksum-verified release asset (no `curl | sh`), clearing the
  Opengrep supply-chain warnings.
