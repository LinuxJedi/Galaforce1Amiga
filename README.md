# Galaforce for the Amiga

An Amiga port of **Kevin Edwards'** Galaforce, the BBC Micro shoot-em-up
published by Superior Software in 1986. It is written in 68000 assembly from
the [6502 source code](https://github.com/KevEdwards/Galaforce1BBC) that Kevin
made public, and shared here with his permission.

There are two versions of the game on the one floppy: an enhanced one, with new
graphics, music and sound effects, and the original as it was on the BBC. F3
and F4 change between them at any moment, even in the middle of a game.

![Changing from the enhanced version to the original and back in mid game](docs/images/switch.gif)

| Enhanced | Original |
|---|---|
| ![The enhanced title screen](docs/images/title-enhanced.png) | ![The original title screen](docs/images/title-original.png) |
| ![Zone 1 in the enhanced version](docs/images/zone1-enhanced.png) | ![Zone 1 in the original version](docs/images/zone1-original.png) |
| ![Zone 4 in the enhanced version](docs/images/zone4.png) | ![Zone 14 in the enhanced version](docs/images/zone14.png) |

The last two pictures are zones 4 and 14, both in the enhanced version.

## Play it in your browser

Nothing to install: these links open the web version of the
[Copperline](https://copperline.dev/) Amiga emulator with the floppy already in
the drive.

- **[Play with a keyboard or a gamepad](https://copperline.dev/try/?machine=A500&fdspeed=turbo&df0=https://raw.githubusercontent.com/LinuxJedi/Galaforce1Amiga/main/disk/Galaforce.adf)**
- **[Play on a phone or tablet](https://copperline.dev/try/?machine=A500&joy=touch&fdspeed=turbo&df0=https://raw.githubusercontent.com/LinuxJedi/Galaforce1Amiga/main/disk/Galaforce.adf)**
  with a joystick on the screen

Then:

1. Press **Start Galaforce**, and wait about 20 seconds while the Amiga starts
   up and loads the game. A window with some text in it comes first.
2. Press **Space** to start with the keyboard: the cursor keys move and
   **Return** fires. With a gamepad, start with its fire button instead. On a
   phone or tablet press **FIRE** to start, and steer with the stick.
3. **F3** changes to the original and **F4** back to the enhanced version. On a
   phone or tablet, press **Input** under the screen and then **Keyboard** to
   get at them.

To do it by hand, download `Galaforce.adf` from the
[latest release](https://github.com/LinuxJedi/Galaforce1Amiga/releases/latest),
open [copperline.dev/try](https://copperline.dev/try/), press **Open a disk...**
and choose the file, and then press **Start Galaforce**.

## Play it on an Amiga or in another emulator

Download `Galaforce.adf` from the
[latest release](https://github.com/LinuxJedi/Galaforce1Amiga/releases/latest)
and boot from it. It needs 512K and Kickstart 1.2 or later. A plain A500 is
fast enough, in either version.

It is a PAL game. An NTSC Amiga with an ECS or AGA chipset is switched to PAL
while the game runs, and back again when it ends.

The floppy also holds an ordinary program, `Galaforce`, which can be copied to
a hard disk and run from a Shell.

With [Copperline](https://github.com/CopperlineHQ/Copperline) on your computer:

	copperline --model A500 Galaforce.adf

## Controls

The joystick goes in port 2. Starting with Space plays with the keyboard, and
starting with fire plays with the joystick.

| Key | |
|---|---|
| Space, or joystick fire | Start |
| Z X, or cursor left and right | Left, right |
| ; or ', and / (or cursor up and down) | Up, down |
| Return or Ctrl | Fire |
| P | Pause, and again to carry on |
| S, K | Sound on or off, keyboard or joystick (hold briefly) |
| M | Music on or off, in the enhanced version |
| F1, F2 | Speed: smooth, or BBC |
| F3, F4 | Version: original, or enhanced |
| Esc | Give up the game; on the title screen or in the demo, quit |

F1, the default, makes one pass of the game per frame. That is perfectly
smooth, but about 11% slower than the BBC, which runs as fast as it can and out
of step with the display. F2 plays at the BBC's speed, with a slight judder.

## The two versions

| | Original (F3) | Enhanced (F4) |
|---|---|---|
| Picture | 160 x 256, the BBC's 8 colours | 320 x 256, 16 colours for the playfield, 15 for the ship, and a sky that changes colour down the screen |
| Aliens | as on the BBC | redrawn, and glide from one position to the next |
| Background | coloured stars | four layers of stars at different speeds, and planets and skies that change with the zone |
| Explosions | as on the BBC | twelve frames of fire, and the screen lights up and shakes when your ship is hit |
| Music | the BBC's three voices | arrangements of the same tunes with drums, bass and chords, and music during the game |
| Sound effects | the BBC's envelopes | samples, with new ones for hits, bombs and the warp |

The game underneath is the same one: the aliens fly the same paths and the
scores mean the same thing. That is tested, by playing 61 games on the port and
on Kevin's 6502 code side by side and comparing the two after every step.

## What is here

- [`bbc/`](bbc): Kevin's repository, untouched apart from being moved into a
  directory. Its [README](bbc/README.md) tells the story of the original.
- [`amiga/`](amiga): the port. Its [README](amiga/README.md) covers building
  and testing.
- [`docs/PORTING.md`](docs/PORTING.md): how the port was made and checked, what
  went wrong on the way, and some things it turned up about the original.
- [`disk/`](disk): the floppy image that the links above use, the same file as
  in the release.

## Credits and copyright

Galaforce is (c) Kevin Edwards 1985-2019, and the copyright and ownership
remain his. The design, the code that this follows, the alien formations and
flight paths, the tunes, and the original version's graphics and sounds all come
from his game.

He made the source public on the condition that nobody uses it for profit or
gain in any way whatsoever, and that the original is always credited. He was
[happy for this port to be shared](https://bsky.app/profile/kevedwardsretro.bsky.social/post/3n5qnvfe2tc2w)
on the same footing, and those conditions cover everything here, the Amiga
code, art and music included. **You may not sell it, or use it for profit or
gain in any way, and you must keep the credit to Kevin Edwards.**

The Amiga version was made for [LinuxJedi](https://github.com/LinuxJedi) by
Claude, an AI, as [docs/PORTING.md](docs/PORTING.md) explains.
