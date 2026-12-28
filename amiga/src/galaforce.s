; Galaforce for the Amiga
;
; A 68000 port of Galaforce for the BBC Micro, (c) Kevin Edwards 1986-2019.
; The game code follows the original 6502 sources routine by routine and
; keeps their label names, so the two can be read side by side.
;
; Register use throughout:
;	a5	variables (see below)
;	a6	custom chip base, $dff000
;	d0-d7/a0-a4	scratch unless a routine says otherwise

	include	"hardware.i"
	include	"../assets/art.i"
	include	"../assets/music.i"

; ---------------------------------------------------------------------------
; Game constants (CONST.asm)

maxaliens	equ	40		; alien slots
maxpatt		equ	4		; formation launchers
mymaxbull	equ	3		; my bullets
almaxbull	equ	6		; alien bombs
process		equ	6		; aliens moved per pass of the main loop
numstars	equ	31

myheight	equ	16
alheight	equ	16
mywidth		equ	6		; widths are in MODE 2 bytes (two pixels)
alwidth		equ	6

GFX_EXPLODE	equ	0		; sprite numbers are even, as in the original
GFX_ALIEN	equ	12
GFX_SHIP	equ	36

; ---------------------------------------------------------------------------
; Records

		rsreset			; an alien
al_st		rs.b	1		; bit 7 in use, bit 0 exploding
al_gra		rs.b	1		; sprite number
al_patoff	rs.b	1		; offset into the flight path
al_count	rs.b	1		; hits left
al_mult		rs.b	1		; steps left in this direction
al_direct	rs.b	1		; direction
al_x		rs.b	1
al_y		rs.b	1
al_loop_count	rs.b	1
al_loop_start	rs.b	1
al_reflect	rs.b	1		; bit 7: path is mirrored
		rs.b	1
al_path		rs.l	1		; flight path
al_SIZEOF	rs.b	0

		rsreset			; a formation launcher
in_st		rs.b	1		; bit 7 in use
in_x		rs.b	1
in_y		rs.b	1
in_del		rs.b	1		; passes between launches
in_count	rs.b	1		; passes until the next one
in_num		rs.b	1		; aliens left to launch
in_relx		rs.b	1		; start position step
in_rely		rs.b	1
in_gra		rs.b	1
in_pnum		rs.b	1		; flight path number, bit 7 mirrored
in_SIZEOF	rs.b	0

		rsreset			; a bullet or a bomb
bu_st		rs.b	1		; bit 7 in use
bu_x		rs.b	1
bu_y		rs.b	1
bu_speed	rs.b	1		; bombs only: bit 7 set is full speed
bu_SIZEOF	rs.b	0

		rsreset			; a star
st_addr		rs.w	1		; BBC screen address
st_colour	rs.b	1		; MODE 2 pixel value
		rs.b	1
st_SIZEOF	rs.b	0

; ---------------------------------------------------------------------------
; Variables, addressed off a5

		rsreset
vars_alien	rs.b	maxaliens*al_SIZEOF
vars_init	rs.b	maxpatt*in_SIZEOF
vars_mybull	rs.b	mymaxbull*bu_SIZEOF
vars_albull	rs.b	almaxbull*bu_SIZEOF
vars_star	rs.b	numstars*st_SIZEOF
rnd		rs.l	1		; 24 bit shift register: rand1 is rnd+1
wavbase		rs.l	1		; current wave
entropy		rs.b	1		; stands in for the MOS's &FC
whichstar	rs.b	1
counter		rs.b	1
expldelay	rs.b	1
aliens		rs.b	1		; alien slots in use
aliensm1	rs.b	1		; the same, less one
lives		rs.b	1
myx		rs.b	1
myy		rs.b	1
myst		rs.b	1		; bit 7: I am dead
score_base	rs.b	0
myscore		rs.b	7		; one digit per byte
hiscore		rs.b	7
wavoff		rs.b	1
almove		rs.b	1		; aliens on screen, less one
curwave		rs.b	1
procst		rs.b	1		; next alien to move
mybullact	rs.b	1
albullact	rs.b	1
initact		rs.b	1
bombdel		rs.b	1
dem_section	rs.b	1
sound_flag	rs.b	1		; bit 7: sound on
key_joy_flag	rs.b	1		; bit 7: keyboard, else joystick
demo_flag	rs.b	1		; bit 7: demo running
demo_count	rs.b	1
demo_direction	rs.b	1
counter_sound	rs.b	1
extra_life_flag	rs.b	1
sixteen_flag	rs.b	1
pause_flag	rs.b	1		; bit 7: not paused
vars_traced	rs.b	0		; the lockstep test compares up to here

		rseven
inputs		rs.w	1		; IN_xxx bits, sampled once a pass
msgcount	rs.b	1
tune_on		rs.b	1		; set once the first game has started
hsnum		rs.b	8*7
hstxt		rs.b	8*10

; sound
		rseven
snd_chan	rs.b	4*sc_SIZEOF
tune_ptr	rs.l	3		; next note for each channel
tune_cnt	rs.b	3		; ticks until it is due
tune_env	rs.b	3
tune_dur	rs.b	3
tune_spd	rs.b	4

; display
		rseven
backbuf		rs.l	1		; biased address, see display.s
frontbuf	rs.l	1
newops		rs.l	1		; draws made this pass
oldops		rs.l	1		; draws only the front buffer has
credit		rs.w	1		; passes owed, 8.8 fixed point
passrate	rs.w	1		; added to credit every frame
frames		rs.w	1
flashcount	rs.b	1
flipreq		rs.b	1		; back buffer is ready to show
skipped		rs.b	1		; last pass was not drawn

; keyboard and system
quitflag	rs.b	1
keyhead		rs.b	1
keytail		rs.b	1
KEYQ_SIZE	equ	16
keyqueue	rs.b	KEYQ_SIZE
keymatrix	rs.b	16		; one bit per raw key, set while held
ciapending	rs.b	1

; What is on the screen, for drawing it again in the other version. These are
; kept up to date whichever is showing.
wantmode	rs.b	1		; $ff enhanced, 0 original
enhanced	rs.b	1		; what it is now
modedue		rs.b	1		; set it up even if it has not changed
title_on	rs.b	1
flags_on	rs.b	1		; how many waves the flags show
ship_on		rs.b	1
game_on		rs.b	1		; a game or the demo is running
digits		rs.b	14		; both scores, $ff for a blank
		rseven
lives_on	rs.l	1		; a bit for each spare ship

; the enhanced version's display
en_back		rs.l	1
en_front	rs.l	1
en_put		rs.l	2		; what has been drawn in each buffer
en_set		rs.w	1		; 0 or 4: which was drawn last
en_count	rs.w	1
glide_step	rs.w	1
en_turn		rs.w	1
en_blast	rs.w	1
rowstale	rs.l	1		; character rows to make again
rowcopy		rs.l	2		; rows each buffer has not got yet
digitstale	rs.w	1
starfall	rs.b	STARLAYERS
backdrop	rs.b	1
skyflash	rs.b	1
shake		rs.b	1
title_shown	rs.b	1
title_colours	rs.b	1
flash_shown	rs.b	1
row_busy	rs.b	1
ship_shown	rs.b	1
ship_x		rs.b	1
ship_y		rs.b	1
ship_lastx	rs.b	1
ship_lean	rs.b	1

; and its sound
music_key	rs.b	1		; M has been pressed
music_off	rs.b	1
mus_song	rs.b	1		; order list position, -1 for none
mus_due		rs.b	1		; one to play next, plus one
mus_jingle	rs.b	1		; it will stop by itself
mus_pos		rs.b	1
mus_row		rs.b	1
mus_tick	rs.b	1
mus_speed	rs.b	1
		rseven
mus_on		rs.w	1		; channels to start
mus_loop	rs.w	1		; and those just started
		rseven
	ifd	TESTMODE
test_pass	rs.w	1
test_wave	rs.w	1
test_sndhash	rs.l	1
test_volhash	rs.l	1
test_scrhash	rs.l	1
test_ptr	rs.l	1
test_trails	rs.l	1
	endif
vars_SIZEOF	rs.b	0

; Input bits
IN_LEFT		equ	0		; Z
IN_RIGHT	equ	1		; X
IN_UP		equ	2		; *
IN_DOWN		equ	3		; /
IN_FIRE		equ	4		; RETURN
IN_SPACE	equ	5
IN_ESC		equ	6
IN_S		equ	7
IN_K		equ	8
IN_P		equ	9
IN_JLEFT	equ	10
IN_JRIGHT	equ	11
IN_JUP		equ	12
IN_JDOWN	equ	13
IN_JFIRE	equ	14
IN_VERSION	equ	15		; only for testing

STARLAYERS	equ	4

; ---------------------------------------------------------------------------

	section	code,code

	include	"system.s"		; must come first: holds the entry point
	include	"init.s"
	include	"aliens.s"
	include	"rout.s"
	include	"stars.s"
	include	"bombs.s"
	include	"text.s"
	include	"high.s"
	include	"music.s"
	include	"sound.s"
	include	"display.s"
	include	"enhanced.s"
	include	"ensound.s"
	ifd	TESTMODE
	include	"test.s"
	endif

	section	data,data

	include	"wavedata.s"
	include	"tunedata.s"

	section	bss,bss

	cnop	0,4
vars		ds.b	vars_SIZEOF
	cnop	0,4
