; Written by tools/mkart.py

BOB_ALIEN	equ	0
BOB_BLAST	equ	24
BOB_SMALL	equ	36
BOB_BULLET	equ	48
BOB_BOMB	equ	50
BLASTFRAMES	equ	12
LOGO_WIDTH	equ	38
LOGO_HEIGHT	equ	44
SKIES	equ	8

; Picture, bytes from it to its mask, words wide, clear pixels at the right,
; lines, and where it goes relative to an alien
BOBTABLE	macro
	dc.l	0
	dc.w	256,2,8,16,0,0
	dc.l	512
	dc.w	256,2,8,16,0,0
	dc.l	1024
	dc.w	256,2,8,16,0,0
	dc.l	1536
	dc.w	256,2,8,16,0,0
	dc.l	2048
	dc.w	256,2,8,16,0,0
	dc.l	2560
	dc.w	256,2,8,16,0,0
	dc.l	3072
	dc.w	256,2,8,16,0,0
	dc.l	3584
	dc.w	256,2,8,16,0,0
	dc.l	4096
	dc.w	256,2,8,16,0,0
	dc.l	4608
	dc.w	256,2,8,16,0,0
	dc.l	5120
	dc.w	256,2,8,16,0,0
	dc.l	5632
	dc.w	256,2,8,16,0,0
	dc.l	6144
	dc.w	256,2,8,16,0,0
	dc.l	6656
	dc.w	224,2,8,14,0,1
	dc.l	7104
	dc.w	256,2,8,16,0,0
	dc.l	7616
	dc.w	224,2,8,14,0,1
	dc.l	8064
	dc.w	256,2,8,16,0,0
	dc.l	8576
	dc.w	256,2,8,16,0,0
	dc.l	9088
	dc.w	256,2,8,16,0,0
	dc.l	9600
	dc.w	256,2,10,16,1,0
	dc.l	10112
	dc.w	256,2,8,16,0,0
	dc.l	10624
	dc.w	256,2,10,16,1,0
	dc.l	11136
	dc.w	256,2,8,16,0,0
	dc.l	11648
	dc.w	256,2,10,16,1,0
	dc.l	12160
	dc.w	48,1,10,6,8,5
	dc.l	12256
	dc.w	80,1,3,10,5,2
	dc.l	12416
	dc.w	288,2,12,18,2,-1
	dc.l	12992
	dc.w	368,2,10,23,1,-4
	dc.l	13728
	dc.w	432,2,7,27,0,-6
	dc.l	14592
	dc.w	448,2,5,28,-1,-7
	dc.l	15488
	dc.w	480,2,4,30,-1,-8
	dc.l	16448
	dc.w	512,2,2,32,-2,-8
	dc.l	17472
	dc.w	480,2,2,30,-3,-8
	dc.l	18432
	dc.w	464,2,3,29,-2,-8
	dc.l	19360
	dc.w	464,2,3,29,-2,-8
	dc.l	20288
	dc.w	448,2,2,28,-3,-8
	dc.l	21184
	dc.w	16,1,13,2,10,7
	dc.l	21216
	dc.w	40,1,10,5,9,6
	dc.l	21296
	dc.w	64,1,5,8,6,4
	dc.l	21424
	dc.w	96,1,2,12,5,2
	dc.l	21616
	dc.w	120,1,1,15,5,0
	dc.l	21856
	dc.w	272,2,15,17,4,-1
	dc.l	22400
	dc.w	288,2,14,18,3,-1
	dc.l	22976
	dc.w	320,2,13,20,2,-2
	dc.l	23616
	dc.w	320,2,14,20,3,-2
	dc.l	24256
	dc.w	320,2,13,20,3,-2
	dc.l	24896
	dc.w	320,2,14,20,3,-2
	dc.l	25536
	dc.w	160,1,3,20,2,-2
	dc.l	25856
	dc.w	96,1,12,12,2,-1
	dc.l	26048
	dc.w	88,1,10,11,1,-1
	dc.l	26224
	dc.w	80,1,8,10,0,-1
	dc.l	26384
	dc.w	72,1,9,9,0,0
	dc.l	26528
	dc.w	80,1,8,10,0,-1
	dc.l	26688
	dc.w	72,1,9,9,1,0
	endm

; Planets: offset, bytes wide, lines
PLANETTABLE	macro
	dc.w	0,12,96
	dc.w	4608,12,96
	dc.w	9216,16,128
	dc.w	17408,12,96
	endm

PLAYFIELDCOLOURS	macro
	dc.w	$000,$125,$24b,$39f,$8ef,$162,$2b3,$af4
	dc.w	$711,$d22,$f82,$fe4,$718,$e4c,$99b,$fff
	endm
SHIPCOLOURS	macro
	dc.w	$000,$fff,$fe4,$f92,$e31,$3ef,$07d,$025
	dc.w	$811,$446,$88a,$cdf,$ffb,$335,$557,$9ac
	endm
LOGOCOLOURS	macro
	dc.w	$000,$013,$026,$04a,$17d,$4af,$8df,$dff
	dc.w	$210,$520,$940,$d71,$fa3,$fd7,$ffc,$fff
	endm
