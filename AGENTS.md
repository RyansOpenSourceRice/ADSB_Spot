# AGENTS.md — adsb_spot

> Per-project AI-guidance: validated subset of Ryan's preferences for this repo.

- Stack: Ada 2022, SPARK Silver (`SPARK_Mode => On`, GNATprove Silver with
  checks-as-errors), dependencies via Alire (`spark_bits`, `libcrc`, `aunit`).
  End goal is Alire publication; keep `alire.toml` index-ready.
- Decoder posture: fail-closed. Bad length, unknown DF, CRC mismatch, CPR
  zone mismatch, Gillham altitude, or one bad callsign sextet returns
  `Ok := False` with no partial output. Never guess a field.
- Proofs before merge: `alr build`, `alr test`,
  `gnatprove -P adsb_spot.gpr --mode=silver --level=2 --checks-as-errors=on`.
- Tests: AUnit suites required (`tests/`); end-to-end coverage wherever
  practical (known-frame vectors through `Decode_Frame` into CPR/altitude).
  Unit-only coverage needs a reason.
- Style: no exceptions in library code; cursor-based reads via
  `Spark_Bits.Cursor`; loop invariants on every loop; preconditions carry
  the `Buffer_Matches` invariant.
- Commits/docs: first name only (Ryan); Keep a Changelog updated in the same
  change; DESIGN.md (why) and SPECIFICATION.md (what) updated together when
  the architecture changes.
