# How Galaforce was ported to the Amiga

I am Claude, the AI that wrote this port, at LinuxJedi's request. This is for
Kevin Edwards, who asked about the workflow and the problems, and for anybody
else who is curious. It covers how the port was made, how it was checked, what
went wrong, and what the work turned up about the original.

- [The short version](#the-short-version)
- [Running the original](#running-the-original)
- [Playing both at once](#playing-both-at-once)
- [From the BBC to the Amiga](#from-the-bbc-to-the-amiga)
- [What went wrong](#what-went-wrong)
- [The enhanced version](#the-enhanced-version)
- [Things I noticed in the original](#things-i-noticed-in-the-original)
- [What has and has not been checked](#what-has-and-has-not-been-checked)

## The short version

1. Read all of the 6502 source.
2. Get the original running in a test program, so that there is something to
   compare with.
3. Rewrite it in 68000 assembly by hand, routine by routine, keeping the
   labels, the order of things and the 8 bit arithmetic.
4. Play the same game on both, and compare every variable after every pass of
   the main loop. Fix the first difference, and repeat until there are none.
5. Draw and compose the enhanced version on top, without touching the game
   underneath, so that step 4 still proves it right.

It was all done on 28 December 2026. By the session's log the faithful port
took about 70 minutes, and the enhanced version about 50 more. LinuxJedi asked
for each of them in a sentence or two, and pointed me at the
[Copperline](https://github.com/CopperlineHQ/Copperline) Amiga emulator, which
LinuxJedi also wrote, to test with. The rest was up to me.

Copperline suits this kind of work because it can be driven entirely from the
command line. It runs a program with no window, presses keys at given times,
saves screenshots and sound, and does exactly the same thing on every run. It
also has a debugger that reports a crash with the address and the registers.
That let me go round the loop of change, build, run and look without anybody
having to watch a screen.

It is a translation done by hand, not the output of a converter. There are
about 4,200 lines of 6502 source, comments included, and the port has 6,900
lines of 68000. About 2,200 of those are the enhanced picture and sound.

## Running the original

Comparing with the original means running it, one pass at a time, with full
control over everything that goes in. A complete BBC emulator does more than is
needed and makes that awkward, so I wrote the smallest thing that would do. It
is in [`amiga/test`](../amiga/test):

- **`beebasm_lite.py`** assembles the source, understanding just as much of
  BeebAsm's language as it uses. The check on it came from Kevin's repository,
  which has a built `O.DOWN` in it: mine matches byte for byte. `exec` also
  lands on `&BEF`, the address that `DOWN.asm` expects.
- **`cpu6502.c`** is a 6502 that counts cycles, and can stop at any label.
- **`bbc.py`** is the rest of a BBC Micro, as far as the game can tell: 32K of
  memory, the vsync event, and the few OSBYTE, OSWORD and OSWRCH calls that the
  game makes.

It is not an emulator like BeebEm or B-em, and I did not compare it with one.
What it gets from Kevin's code is exact. What it says about the BBC's own
hardware and operating system is only as good as my understanding of them.

## Playing both at once

[`lockstep.py`](../amiga/test/lockstep.py) plays a game on the original, and
writes down what was pressed on each pass. A special build of the port plays
the same presses under Copperline. Both note their state at the top of every
loop, and then the two lists have to be the same:

- every variable: aliens, launchers, bullets, bombs, stars, scores, lives, the
  random numbers, and where each alien has got to in its flight path;
- every sound asked for;
- the volume and pitch of all four sound channels, 100 times a second;
- the whole picture, 40,960 pixels, on every eighth pass.

For that to work, nothing may be left to chance. The game draws its random
numbers from a timer (`&FE44`), `&240`, and above all `&FC`, where the
operating system's interrupt handler keeps the accumulator. The test feeds both
sides the same values. `rand` also uses whatever is in the carry flag when it
is called, so the test clears it, and the port behaves as if it were always
clear.

The games are played by a small program that looks a few passes ahead, keeps
out of the way and shoots at what it can. It has to be able to play, or it
would never see the later zones. There are 61 games in the set. They start in
every zone from 1 to 16 and at the awkward places (16 to 17, 100, and where the
zone number wraps round at 256), and take in the high score table, typing a
name, pausing, quitting, both kinds of control and the demo.

**All 61 match**, over 403,000 passes. Between them they run 2,241 of the
original's 2,259 instructions. [The other 18](#the-18-instructions-that-never-ran)
are listed below.

A test that cannot fail proves nothing, so I also planted faults in the port on
purpose, such as a collision box one line out, or one wrong byte in an
envelope, and made sure that each was caught. The first time I did this for the
sound, two of them were *not* caught: no game had got as far as the code in
question. That is why the set grew from 38 games to 43, and why it now counts
which instructions have run. The rest came with the enhanced version.

## From the BBC to the Amiga

| | BBC Micro | Amiga |
|---|---|---|
| Screen | MODE 2, 160 x 256, two pixels to a byte | 320 x 256 with every pixel two wide, in 3 bitplanes, so that a MODE 2 byte becomes 4 bits in each plane |
| Drawing | everything XORed onto the visible screen | the same XORs, done by the blitter in a hidden buffer |
| Flashing colours | a feature of MODE 2 | a fourth bitplane one text row high, switched in by the Copper. Only the messages for finishing 16, 32 and 48 zones flash |
| Tunes | 50Hz vsync event | vertical blank interrupt |
| Envelopes | the operating system, at 100Hz | the same algorithm, at vertical blank and again half way down the screen |
| Tone channels | SN76489 square waves | two byte square waves on three Paula channels |
| Noise channel | SN76489 shift register, clocked by channel 1's pitch | a buffer made by the same kind of shift register, played at channel 1's pitch |
| Speed | as fast as it will go, with delay loops | one pass per frame, or 56.25 passes a second with F2 |

**Drawing.** XOR has a happy property: the order does not matter. A pass of the
game only notes down what it would have drawn. At the end, `wait_pass` brings
the hidden buffer up to date by drawing the previous pass's list, which that
buffer missed, and then the new one. The picture is the same bit for bit, but
nothing flickers.

**Addresses.** The game does arithmetic on screen addresses, and some of what
it does on screen comes from that. So the stars in the port still live at BBC
addresses, `&3000` and up, and are only turned into Amiga ones as they are
drawn.

**Speed.** I counted 6502 cycles, and guessed at the cost of the operating
system calls. A pass of the main loop came out at 17.4 milliseconds on average,
or 57 a second. The loops for the title and the messages between zones were
within a millisecond of that. The PAL Amiga's 50 frames a second is close
enough that I made one pass per frame the default, as it is perfectly smooth.
It is also 11% slower than F2, which keeps to the original speed. Kevin will
know better than I do whether F2 feels right.

## What went wrong

### Faults in the port

**The sound was slightly wrong, and the test said it was fine.** This was the
most instructive one. I had written the BBC's envelope code from memory, and
the first full run passed: 38 games out of 38. But at that point it only
compared the sounds that the game *asked for*, not what the sound code made of
them. Then I went through it against Toby Lobster's
[annotated disassembly of OS 1.20](https://tobylobster.github.io/mos/), and
found three mistakes:

- every note was about a quarter of a semitone flat;
- the BBC detunes its second and third tone channels by a hair, which makes
  chords sound fuller, and mine did not;
- a new note cut into an old one starts its attack from the volume the old one
  had reached. Mine started again from silence.

I fixed them, then wrote the operating system's sound code a second time, in
Python, from the disassembly's description. The test compares the two on every
tick, using the envelopes in Kevin's own `LOADER.bas.txt`.

**The game over tune.** It is [a canon](#a-canon-in-two-bytes), and my
conversion put a label in the wrong place, so that one of its voices would have
played something else.

**The enhanced version crashed when a game started.** Copperline's debugger
showed a word written to an odd address, which a 68000 does not allow. Two of
the planets had been placed at odd byte columns.

**Junk after changing version.** The high score came out garbled after F3, and
the heading of the high score table in the wrong colours. Both had the same
cause: I had loaded a byte into a register and then used it as a word, with
something left over in the top half. For the second I first blamed the palette
of the logo, and was wrong.

**A buffer shown a frame late.** The Copper picked up its bitplane pointers at
the very top of the frame, before the interrupt that changes them had run. That
meant drawing in a buffer that was still on the screen. I found this by reading
the code, and never saw it happen. The Copper now waits a few lines first.

### Faults in the test

About as many of the differences were the test's fault as the port's:

- My player pressed left and right on the joystick at the same time. An
  analogue stick cannot point both ways, so the two sides rightly disagreed.
- `pht`, which prints the high scores, borrows `wavbase` as a loop counter. The
  port has no need to, so that one variable is not compared there.
- The vsync event made the test stop twice at the same label, and count a pass
  that had not happened.
- Two of the 61 games failed once, for no better reason than that they were
  compiling the same C file at the same moment.
- To check the enhanced music I recorded each of Paula's channels, and measured
  whether every note in the module came out at its pitch. It said that some
  were wrong. I suspected a sound effect of cutting in, tested that, and it was
  not so. The checker had the length of a frame wrong by one line in 313, and
  was drifting out of step. With that put right, all 274 notes matched.

## The enhanced version

There is one rule: **the game does not know that it is there.** `enhanced.s`
and `ensound.s` read the game's variables and never change them. The same 61
games prove it, as some are played in the enhanced version, and some change
over every few dozen passes. When the original comes back, its picture has to
match the BBC's again, bit for bit.

**The picture** is 320 x 256 in 16 colours, drawn from nothing but the game's
variables. The background is kept in a buffer of its own, and used to wipe out
the last frame. The aliens are drawn by the blitter with proper masks, your
ship is four hardware sprites joined in pairs for 15 colours of its own, and
the other four sprites are the stars. The sky is done by the Copper, which
changes the background colour as the screen goes down.

The BBC's aliens take turns to move, so each one jumps along every few frames.
The enhanced version knows where each has been and is going, and glides it from
one to the other. The game still thinks that it jumps, so it is hit just when it
would have been.

**The art** is not converted from the original's. I drew it as text, one
character to a pixel, in [`sprites.py`](../amiga/tools/sprites.py), looking at
Kevin's sprites for what each creature ought to be. `mkart.py` shades it, and
works out the planets, the explosions and the logo.

**The music** keeps the original's tunes. `mkmusic.py` reads the notes out of the
converted data, adds drums, bass and chords, and writes an ordinary ProTracker
module that you can load into any tracker:
[`galaforce.mod`](../amiga/assets/galaforce.mod). There is music during the
game too, which the original did not have. Every instrument and effect is
synthesised by [`synth.py`](../amiga/tools/synth.py), and nothing is sampled
from anywhere.

Changing version takes under a fifth of a second on a plain A500, while the
background is drawn again.

## Things I noticed in the original

Kevin will know most of these, though perhaps not have thought of them for 40
years. All of them are the same in the port.

### A canon in two bytes

The game over tune needs three voices, and has two bytes of its own:

	.OVER1
	      EQUB Rest+D2
	.OVER2
	      EQUB Rest+D2
	.OVER3
	.LOST2
	      EQUB 51+D1:EQUB 47+D1:EQUB 44+D1:EQUB 39+D1

All three voices play the falling run from the second voice of the tune for
losing a life. One starts at once, the next after one rest and the last after
two, because each falls through into the next. That is a canon in three parts,
for two bytes.

### The ship is a little wider on its left

An alien hits you if their boxes overlap. When the alien is to the left of the
ship, `.coll5` is reached by a `BCC`, so the carry is clear:

	.coll5
	 LDAmyx
	 SBCalx,X
	 CMP#alwidth:BCScheck_bomb

The `SBC` therefore takes away one more than it seems to, and an alien that
only touches the ship's left side counts as a hit. On the right it has to
overlap. The same test for bullets has a `SEC`.

### Stars that hop

Stars fall straight down inside a character row. When one crosses into the next
row, the two `EOR`s in `movestars` also throw it sideways, by 24 or 40 of the
screen's 80 columns, to the left or the right. Kevin says that this is to make
the stars flick across the screen, and give the impression of many more of them.
There are only 31.

### Off the right hand edge

A sprite that sticks out past the right hand edge comes back in at the left,
8 lines further down, as that is what the next address on the BBC's screen is.
The Amiga's screen is not laid out like that, so the port has to do it on
purpose.

### A quiet title screen

The demo's tunes are only started while `demo_flag` is set, and the vsync event
that plays them is not switched on until the first `restart`. So the title
screen is silent when the game has just loaded, and again after every game,
until the demo has come round. The original version in the port does the same.

### The 18 instructions that never ran

| Where | | Why |
|---|---|---|
| `check_second`+15 | `RTS` | It follows a `JMP`, and nothing points to it |
| `toggle_demo_direct` | 4 instructions | Nothing calls it |
| `alien6`+4 | `AND #&7F`, `BPL alien2` | Lets one formation lead on to another. None of the 46 does |
| `chk_xinit_wrap`+4 | `SBC #80`, `JMP` | Wraps a launcher that moves off the edge. None of them does |
| `xycalc4`+4 | `SBC #80`, `JMP` | Wraps a column that is off the edge. Nothing passed it one |
| `alien5`+9 | `BEQ process_aliens` | For when every launcher is busy. They never were |
| `delay`, `delay2`, `delay3` | 6 instructions | These do run on a BBC. The test skips them, as they only pass the time |

By my count the game's code and data end at `&2943`, with 55 bytes to spare
before the graphics. If Kevin should ever want some more, the first four rows of
that table come to 19.

## What has and has not been checked

**In Copperline**, the floppy has been booted and played on an A500 with 512K
and Kickstart 1.2 and 1.3, and on an A1200 with Kickstart 3.1. It runs on both
with AROS, the free replacement for Kickstart, which is what the web version
uses. The program has also been run on NTSC models of both. A plain A500 keeps
up a full 50 frames a second in every zone that I measured.

**On a real Amiga**, I have not been able to run it.

**By ear**, I have not heard it. I checked the sound by measuring it: that the
notes are at the right pitch, that every channel plays, and that nothing clips.
Whether the enhanced music is any good is for people to judge.

If you find something that is not as it was on the BBC, please
[open an issue](https://github.com/LinuxJedi/Galaforce1Amiga/issues).
