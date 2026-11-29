#!/bin/sh
#  Silver proof entry point. Fails loudly on any unproved check.
set -eu
eval "$(alr printenv)"
gnatprove -P adsb_spot.gpr --mode=silver --level=2 --timeout=60 --checks-as-errors=on --warnings=continue
