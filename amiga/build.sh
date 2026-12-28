#!/bin/sh
# Build the game:	./build.sh
# and a floppy image:	./build.sh adf
#
# Needs vasm (vasmm68k_mot) and, for the floppy, copperline-ctl. Set VASM or
# COPPERLINE_CTL if they are not on the path.
set -e
cd "$(dirname "$0")"
VASM=${VASM:-vasmm68k_mot}
command -v "$VASM" >/dev/null 2>&1 || VASM=/opt/amiga/bin/vasmm68k_mot
mkdir -p build
"$VASM" -quiet -Fhunkexe -kick1hunks -nosym -m68000 -Isrc \
	-o build/Galaforce src/galaforce.s
if [ "$1" = adf ]; then
	"${COPPERLINE_CTL:-copperline-ctl}" exe2adf build/Galaforce --boot \
		--out build/Galaforce.adf
fi
