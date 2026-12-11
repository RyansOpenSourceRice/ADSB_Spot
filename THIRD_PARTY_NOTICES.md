# Third-party notices — adsb_spot

This project bundles no third-party source. Its dependencies (resolved via
Alire at build time) and their licenses:

- `spark_bits` 0.1.0 — Apache-2.0 — https://github.com/RyansOpenSourceRice/spark-bits
  (zero runtime dependencies beyond `Interfaces`)
- `aunit` 26.0.0 (test only) — GPL-3.0-or-later with GCC Runtime Exception —
  Alire community index
- `gnatprove` 16.1.0 (proof tooling) — GPL-3.0-or-later — Alire community index

Full license texts ship with each dependency. This file satisfies the
open-source license disclosure rule alongside the in-app/about equivalent
for downstream applications.

## References (no code bundled)

- Sun, The 1090MHz Riddle (CC BY-NC-SA 4.0) — frame vectors and the
  altitude/CPR/velocity field descriptions used to cross-check tests.
- `dump1090` (GPL-2.0-or-later) and `pyModeS` (GPL-3.0-or-later) —
  independent implementations used only to cross-check the Gillham,
  movement, and surface-CPR test vectors. No source code from either
  project is copied or linked; the implementations here are written
  from the ICAO/DO-260B field contracts.
