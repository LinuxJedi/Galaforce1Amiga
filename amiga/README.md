# The Amiga port

How to build and test it. To play it, see the [main README](../README.md); for
how it was made, see [PORTING.md](../docs/PORTING.md).

## Building

	./build.sh		# build/Galaforce
	./build.sh adf		# and build/Galaforce.adf

This needs [vasm](http://sun.hasenbraten.de/vasm/) (`vasmm68k_mot`), and
`copperline-ctl` from [Copperline](https://github.com/CopperlineHQ/Copperline)
for the floppy image. The original version's graphics come straight from
`../bbc/object`.

The enhanced version's are in `assets`, and are made by two Python scripts
that need nothing but Python 3:

	tools/mkart.py		# the graphics, drawn in sprites.py and font.py
	tools/mkmusic.py	# galaforce.mod and the effects, from synth.py

`galaforce.mod` is an ordinary ProTracker module with all the tunes in it, one
after another. Its melodies are read from `src/tunedata.s`.

`src/wavedata.s` and `src/tunedata.s` are the original's tables in a readable
form, written by `tools/mkdata.py`.

## How it works

The game code in `src` follows the original routine by routine, with the same
labels and the same 8 bit arithmetic, quirks included. What is new:

- `display.s`: the original XORs everything onto the visible screen. Here each
  pass notes down what it draws, and the blitter does the lot in a hidden
  buffer.
- `sound.s`: the BBC operating system's pitch and volume envelopes, for Paula.
- `system.s`: taking over the machine and giving it back.
- `enhanced.s`: the enhanced version's picture. It is drawn afresh from the
  game's variables in every pass, and the game knows nothing about it.
- `ensound.s`: the enhanced version's music and sound effects.

## Testing

`test/lockstep.py` plays the same game on the port, under Copperline, and on
the original 6502 code, running on a small stand-in for a BBC. After every pass
it compares all the variables, the sounds asked for, and the volume and pitch
of each sound channel; every eighth pass it compares the whole picture. All of
it has to match exactly.

The enhanced version is put through the same test, all but its picture and the
sound that it makes, as the BBC has nothing to compare those with. Some of the
games change version every few passes: whenever the original is back, its
picture has to match again.

	COPPERLINE=/path/to/copperline test/lockstep.py

It needs Python 3, clang and vasm. The full set takes about ten minutes, and
ends by listing the few of the original's instructions that it never reached.
