;******************************************************
;
; This is a disassembly of the Heathkit GC-1000
; Most Accurate Clock. Disassembly by Kenneth Henrich
;  
; The machine code came from a prototyping eprom from
; an ex Heath employee. This code does run properly.
;  
; This disassembly is for study to understand how the
; clock works.
;
;******************************************************
;
; MOSTEK 3870 CPU
; cpu registers
; 	accumulator (A)  (8 bits)
; 	Program counter (PC0)  (11 bits)
; 	Program Counter buffer or Stack register (PC1)  (11 bits)
; 	Data Counter (DC0)   (11 bits)
; 	Data Counter buffer (DC1)   (11 bits)
; 	Scratchpad address register (ISAR)   (6 bits)
; 	Status register (W)    (5 bits)
;
; There are 64 scratchpad registers 0-63
; There are 2048 bytes of ROM 0-2047
; The status register is ICB, O, Z, C, S
;	ICB interrupt control bit
;	O overflow bit
;	Z zero bit
;	C carry bit
;	S sign bit
; Addressing modes
;	direct	mem locs 0-11 can be addressed directly
;	implied scratchpad addressing - address is in ISAR register
;	implied addressing
; The chip has 4, 8 bit ports
;	addressed at 0, 1, 4 and 5
; The chip has one timer
;	located at port 7
; The chip has one configuration register
;	located at port 6
;	write register
;		bit	description
;		0	interrupts enabled (0=disable)
;		1	timer/counter interrupt enabled (0=disabled)
;		2	external interrupt (0=active low)
;		3	timer control
;		4	timer control
;		5	/2 prescaler
;		6	/5 prescaler
;		7	/20 prescaler
;*****************************************************
;   For RS232 operation the defines are as follows
;     the interrupt line is used to signal the request
;     to send time
;
; port 4 inputs the switches
;p4_0 equ bs0
;p4_1 equ bs1
;p4_2 equ bs2
;p4_3 equ ys0
;p4_4 equ ys1
;p4_5 equ ys2
;p4_6 equ ys3
;p4_7 equ auto

bs0  equ 0
bs1  equ 1
bs2  equ 2
ys0  equ 3
ys1  equ 4
ys2  equ 5
ys3  equ 6
auto equ 7
;
; Port 0 is used to snatch the time from the other cpu
;
; Port 1 bit 0 is the RS232 output pin
;
; Port 5 bit 7 is low for clock cpu and high for rs232 cpu
;
; Port 5 bit 5 is the number of stop bits
;
;*******************************************************
; HINTS
; 1. Trim DAC. At startup, is initialized with 7FH causing 2.5V output
  2. At startup all numeric displays are off.
; 3. Status LEDs are direct driven
; 4. Test mode:
;      a. When test mode switch set to test, display is 88:88:88.1 and all status LEDS on.
;      b. When stop switch is pressed momentarily, display is 1000__.2 and P0-3 toggles at 1000hz
;      c. When stop switch is pressed momentarily again, display is 1200__.3 and P0-3 toggles at 1200Hz
;      d. When stop switch is pressed momentarily again, display is 0000__.4 and counts up at 1 sec rate
;      e. When stop switch is pressed momentarily again, display is 000000.5 and counts up at 1 sec rate
;      f. When stop switch is pressed and held in d or e, count rate is faster
; 5. Clock mode:
;      a. Pressing the stop switch stops the display from updating until released.  Time is maintained.
; 6. Color burst freq is 3.5795454545454545454545454545455e6 making cpu clock period 5.5873015873015873015873015873016e-7s
;*******************************************************
;
; When used for clock, these are the variables
;
; peripheral addresses
thenths 	equ 0
secondsunits 	equ 1
secondstens 	equ 2
minuetesunits 	equ 3
minutestens 	equ 4
hoursunits 	equ 5
hourstens 	equ 6
reads201 	equ 6
reads202 	equ 7
dacstrobe1 	equ 8
dacstrobe2 	equ 9
;
; p1-0  am 
; p1-1  pm
; p1-2  hi-spec
; p1-3  capture
; p1-4  15mhz
; p1-5  10mhz
; p1-6  5mhz
; p1-7  audio mute
;  
;
;******************************************************
 
         CPU     "3870.TBL"    ; CPU TABLE
         HOF     "INT8"        ; HEX OUTPUT FORMAT
;
;******************************************************
;
RAM:
addr0	equ	0
StatusLEDs	equ	1
SerialDataOut	equ	1
addr2	equ	2
addr3	equ	3
addr4	equ	4
addr5	equ	5
addr6	equ	6
addr7	equ	7
AccumStore equ	8
addr9	equ	9
addra	equ	0ah
; variables for clock mode
addr16 equ 16
addr17 equ 17
addr20 equ 20
addr24 equ 24
addr25 equ 25
addr27 equ 27
addr29 equ 29
addr30 equ 30
addr31 equ 31
addr32 equ 32
addr34 equ 34
addr35 equ 35 ;possibly status port shadow register
addr36 equ 36
addr39 equ 39
addr46 equ 46
addr50 equ 50
addr58 equ 58
addr59 equ 59
;
;Port addresses
; port 0 lower nibble sets the peripheral address
; port 0 higher nibble sends data to DAC and led segment
; port 1 drives the small individual leds
; port 4 reads the dip switches
; port 5 bits 0-2 set the band switching
; port 5 bit 3 is the agc a to d results
; external interrupt is tied to the 100hz detect
; port 5 bit 5 is the 1000hz detect
;
DisplayPort equ 0
StatusPort equ 1
SwitchesPort equ 4
TestNormClkSerPort equ 5
Btimer equ 7
ICP equ 6
; ************** Power up execution starts here ***********
start: clr   	;70 set accumulator to zero	
; turn off all LEDs
 outs DisplayPort 		;B0	set port 0 outputs high
 outs StatusPort 		;B1 set port 1 outputs high
; clear ram routine
loc3:      lr is, a   	;B	load isar pointer with 0
 clr   			;70	clear the accumulator
 lr s, A 		;5C	clear loc pointed to by isar
 lr a,is   		;A	put isar into accumulator
 inc   			;1F	increment the accumulator
 ni 03Fh  		;21 3F	mask 6 lower bits
 bnz loc3  		;94 F8	loop if address is <64
;	end clear ram
;	determine if clock or rs232 use
 ins TestNormClkSerPort 		;A5	check if cpu for clock/rs232. Pin V=0 for clock 
 bm loc1B  		;91 D	branch for clock
				; RS232 PROCESSING BEGINS HERE
			; 	move 5 bytes of data at loc7c8
			;	to 100100 backwards
 dci loc7C8		;2A 7 C8 init DC0 with address of table at loc7c8
 lisu 04h 		;64	load isar reg with 100100 or 36
 lisl 04h 		;6C
loc14:      lm   	;16	get byte from table at loc7c8 then point to next	
 lr d, A 		;5E	put byte at loc pointed to by isar and dec isar 3 lsb's
 br7 loc14  		;8F FD	loop until isar 3lsb's = 111
 jmp Serial		;29 6 30 goto Serial
loc1B:      jmp ClockMode	;29 1 D3 goto Clock
 ;
 ;
 dfb 0   		;0 	not used.
 dfb 0    		;0	not used.
 ;
 ;
 org 020h
 TimerInt:		;Timer Interrupts come here.
 lr H'8', A		;    save processor accumulator
 lr j, w   		;1E  save processor status reg
 lis 02h 		;72  determine operating mode: clock/rs232 
 ns H'0'  		;F0   
 bnz loc2E  		;94 9 branch for clock mode
 lr a, H'1'  		;41  get serialdataout
 outs StatusPort 		;B1  write serialdataout
 sr 1   		;12  setup next bit for output
 lr H'1', A 		;51  save output byte
 lr a, H'8'  		;48  restore processor accumulator
 ds H'2'  		;32  decrement counter at mem loc 2
 ei   			;1B  enable interrupts
 pop   			;1C  Return from interrupt
loc2E:
 lr a,is   		;A   Fetch ISAR register
 lisu 02h 		;62  Set ISAR = 010111 or 23 dec
 lisl 07h 		;6F
 lr s, A 		;5C  Save accumulator in (ISAR)
 lisl 05h 		;6D  Set ISAR = 010101 or 23 dec
 ds s  			;3C  decrement ISAR
 bnz loc70  	;94 3B branch if ISAR = 0
 li 050h  		;20 50 set accumulator = 50h
 lr d, A 		;5E save accumulator at (ISAR) dec ISAR
 ds d  			;3E decrement (ISAR) and decrement ISAR
 xdc   			;2C save dc0 in dc1
 dci loc61F		;2A 6 1F load dc0 with table ptr loc61f
loc3E:      lr a, s  ;4C
 xm   ;8C
 bnz loc53  ;94 12
 clr   ;70
 lr d, A ;5E
 br7 loc3E  ;8F F9
 lisu 06h ;66
 lisl 02h ;6A
loc48:      lr a, s  ;4C
 ai 010h  ;24 10
 cm   ;8D
 bc loc56  ;82 9
 ni 0Fh  ;21 F
 lr d, A ;5E
 br loc48  ;90 F6
loc53:      li 067h  ;20 67
 asd s  ;DC
loc56:      lr s, A ;5C
 xdc   ;2C
 ins TestNormClkSerPort 			;A5 Check status of STOP switch
 ni 010h  			;21 10
 bnz loc70  			;94 14
 lis 04h 			;74
 ns H'0'  ;F0
 bnz loc70  ;94 10
 lr a, H'0'  ;40
 oi 08h  ;22 8
 lr H'0', A ;50
 lisu 03h ;63
 lisl 03h ;6B
 lis 07h ;77
 sl 4   ;15
 asd s  ;DC
 lr d, A ;5E
 bnc loc70  ;92 4
 lis 07h ;77
 asd s  ;DC
 lr s, A ;5C
loc70:      lisu 02h ;62
 lisl 05h ;6D
 lr a, s  ;4C
 com   ;18
 inc   ;1F
 ni 07h  ;21 7
 lr H'7', A ;57
 inc   ;1F
 xi 07h  ;23 7
 sr 1   ;12
 lr is, a   ;B
 lisu 03h ;63
 lis 01h ;71
 outs DisplayPort ;B0
 ns H'7'  ;F7
 lr a, s  ;4C
 bnz loc85  ;94 2
 sr 4   ;14
loc85:      sl 4   ;15
 xs H'7'  ;E7
 com   ;18
 outs DisplayPort ;B0
 jmp loc11E; 29 1 1E
 ;
 ;
 ;
 ; These locations appear to be unused.
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
  dfb 0
 ;**************************************************************
 ;
 ;External Interrupts come here
 ;
 ;**************************************************************
 org 0A0h
ExtInt:			;
 lr H'8', A		;58 save processor accumulator
 lr j, w   		;1E save processor status
 lis 02h 		;72 determine operating mode: clock/rs232
 ns H'0'  		;F0
 bnz locB1  		;94 C branch to clock mode code
 lr a, H'0'  		;40 Set bit 1 of memloc0 high to send rs232 data
 oi 01h  		;22 1
 lr H'0', A 		;50
 li 024h  		;20 24 set /2 prescale & ext int active high
 outs ICP 		;B6
 lr w,j   		;1D restore processor status
 lr a, H'8'  		;48 restore processor accumulator
 ei   			;1B Enable interrupt
 pop   			;1C Return from interrupt
;
; Clock mode external interrupt processing
locB1:      lr a,is   	;A  
 lisu 02h ;62  Setup for memloc 23
 lisl 07h ;6F
 lr s, A ;5C
 lisu 05h ;65  Setup for memloc 44
 lisl 04h ;6C
 lr a, s  ;4C
 ci 023h  ;25 23
 bnc locE8  ;92 2D
 lisl 06h ;6E
 ds s  ;3C
 lis 07h ;77
 xs s  ;EC
 bnz locD6  ;94 15
locC2:      lr a, s  ;4C
 ni 07h  ;21 7
 ci 02h  ;25 2
 bc locDB  ;82 13
 lr is, a   ;B
 lisu 07h ;67
 lr a,is   ;A
 lr H'5', A ;55
 li 010h  ;20 10
 lr s, A ;5C
 lisu 05h ;65  Setup for memloc 47
 lisl 07h ;6F
 lis 09h ;79
 lr s, A ;5C
 br locDF  ;90 A
locD6:      lisl 07h ;6F
 lr a, s  ;4C
 ns d  ;FE
 bz locC2  ;84 E8
locDB:      lr a, H'0'  ;40
 oi 020h  ;22 20
 lr H'0', A ;50
locDF:      li 06Ah  ;20 6A
 outs ICP ;B6
 lisu 05h ;65  Setup for memloc  44
 lisl 04h ;6C
 li 05Ah  ;20 5A
 br loc111  ;90 2A
locE8:      lisl 06h ;6E
 lis 08h ;78
 xs s  ;EC
 bz loc10C  ;84 20
 lr a, H'5'  ;45
 lr is, a   ;B
 lis 01h ;71
 ns s  ;FC
 bnz loc10A  ;94 18
 lisu 05h ;65  Setup for memloc 44
 lisl 04h ;6C
 lr a, s  ;4C
 ci 042h  ;25 42
 bnc loc103  ;92 A
 lr a, H'5'  ;45
 lr is, a   ;B
 lr a, s  ;4C
 sr 1   ;12
 ai 080h  ;24 80
 lr s, A ;5C
 br loc10C  ;90 A
loc103:      lr a, H'5'  ;45
 lr is, a   ;B
 lr a, s  ;4C
 sr 1   ;12
 lr s, A ;5C
 br loc10C  ;90 3
loc10A:      xs s  ;EC
 lr s, A ;5C
loc10C:      lisu 05h ;65  Setup for memloc 47
 lisl 07h ;6F
 ds s  ;3C
 br locDF  ;90 CF
loc111:      lr s, A ;5C
 lisu 02h ;62
 lis 0Ah ;7A
 as s  ;CC
 lr s, A ;5C
 lr w,j   ;1D
 lisu 02h ;62  setup for memloc 23
 lisl 07h ;6F
 lr a, s  ;4C
 lr is, a   ;B
 lr a, H'8'  ;48
 ei   ;1B
 pop   ;1C	Return from external interrupt
 ;
loc11E:      lis 07h ;77
 ns H'7'  ;F7
 bnz loc12B  ;94 A
 lisu 04h ;64  Setup for memloc 36
 lisl 04h ;6C
 lr a, s  ;4C
 ci 018h  ;25 18
 bc loc135  ;82 D
 lis 0Fh ;7F
 outs DisplayPort ;B0
loc12B:      lr a, H'7'  ;47
 ci 05h  ;25 5
 bc loc135  ;82 6
 lr is, a   ;B
 lisu 04h ;64
 ins SwitchesPort ;A4
 com   ;18
 lr s, A ;5C
loc135:     
 ins TestNormClkSerPort 		;A5 Check Test switch on P5-6 
 sl 1   ;13
 bp loc160  ;81 28
 lr a, H'0'  ;40
 ni 020h  ;21 20
 lisu 04h ;64    Setup for memloc 35
 lisl 03h ;6B
 bz loc16F  ;84 30
 lr H'2', A ;52
 li 0F7h  ;20 F7
 ns s  ;FC
 lr i, A ;5D
 lisu 05h ;65
 ins TestNormClkSerPort ;A5
 ns H'2'  ;F2
 li 05Ah  ;20 5A
 bz loc1A5  ;84 5A
 xs s  ;EC
 bnz loc19F  ;94 51
 lisu 02h ;62    Setup for memloc 21
 lisl 05h ;6D
 lr a, s  ;4C
 lisu 04h ;64
 lr s, A ;5C
 lisu 02h ;62   Setup for memloc 18
 lisl 02h ;6A
 lr a, s  ;4C
 lisu 05h ;65
 lr i, A ;5D
 lisu 02h ;62
 lr a, s  ;4C
 lisu 05h ;65
 lr i, A ;5D
loc15D:      lisu 05h ;65  Setup for memloc 44
 lisl 04h ;6C
 ds s  ;3C
loc160:      br loc1CB  ;90 6A
loc162:      lr a, H'0'  ;40
 oi 010h  ;22 10
 lr H'0', A ;50
loc166:      lr a, H'0'  ;40
 oi 020h  ;22 20
 lr H'0', A ;50
 li 06Ah  ;20 6A
 outs ICP ;B6
 br loc1BD  ;90 4F
loc16F:      lisu 02h ;62
 lisl 05h ;6D
 lr a, s  ;4C
 lisu 04h ;64
 xs s  ;EC
 bnz loc19F  ;94 2A
 lisu 05h ;65    Setup for memloc 43
 lisl 03h ;6B
 li 068h  ;20 68
 asd s  ;DC
 ni 0Fh  ;21 F
 lisu 02h ;62
 xs s  ;EC
 bz loc1BA  ;84 3A
 lr a, s  ;4C
 lisu 05h ;65
 xs d  ;EE
 bnz loc19F  ;94 1A
 lr a, s  ;4C
 ns s  ;FC
 li 059h  ;20 59
 bz loc18F  ;84 4
 li 0FFh  ;20 FF
 asd s  ;DC
loc18F:      lisu 02h ;62
 xs s  ;EC
 bnz loc19F  ;94 D
 lisu 05h ;65  Setup for memloc 46
 lisl 06h ;6E
 lis 03h ;73
 xs i  ;ED
 bnz loc166  ;94 CE
 lr a, s  ;4C
 ns s  ;FC
 bnz loc166  ;94 CA
 br loc162  ;90 C4
loc19F:      lr a, H'7'  ;47
 sl 4   ;15
 bz loc15D  ;84 BB
 br loc1CB  ;90 27
loc1A5:      xs s  ;EC
 bz loc1CB  ;84 24
 lr a, s  ;4C
 ci 0Fh  ;25 F
 bnc loc1C8  ;92 1C
 li 0DFh  ;20 DF
 ns H'0'  ;F0
 lr H'0', A ;50
 lisu 05h ;65    Setup for memloc 46
 lisl 06h ;6E
 lis 08h ;78
 lr i, A ;5D
 lisu 06h ;66
 li 067h  ;20 67
 asd s  ;DC
 lr s, A ;5C
loc1BA:      li 06Fh  ;20 6F
 outs ICP ;B6
loc1BD:      lisu 02h ;62
 lisl 04h ;6C
 li 0C8h  ;20 C8
 lr d, A ;5E
 lisu 04h ;64
 lr a, s  ;4C
 oi 08h  ;22 8
 lr i, A ;5D
 lisu 05h ;65
loc1C8:      li 05Ah  ;20 5A
 lr s, A ;5C
loc1CB:      lr w,j   ;1D
 lisu 02h ;62    Setup for memloc 23
 lisl 07h ;6F
 lr a, s  ;4C
 lr is, a   ;B
 lr a, H'8'  ;48
 ei   ;1B
 pop   ;1C
 ;*************************CLOCK MODE STARTS HERE***********************
ClockMode:
 li 026h  ;20 26  	put 38 in memory
 lr H'0', A ;50   	save 38 in memloc 0
 clr   ;70          load accum with 0 
 lisu 03h ;63  		IS < address 011011 = 27
 lisl 03h ;6B
 com   ;18   		change accumulator to FF
 ; next two lines set each memory location 27, 28, 29, 30 to FFH
loc1DA:      lr d, A ;5E  (reg addressed by IS) < A and IS is incremented
 br7 loc1DA  ;8F FE this branches if 3 lsb of IS are NOT 7
 li 07Fh  ;20 7F	initialize status LEDS
 lr s, A ;5C		save in memory loc 31
 outs StatusPort ;B1		actual output to drive LEDS
 lisu 05h ;65       set IS for address 101100 or 44
 lisl 04h ;6C
 li 05Ah  ;20 5A	load accumulator with 	90
 lr s, A ;5C		(mem loc 44) < 90
 lisu 06h ;66		set IS for address 110010 or 50
 lisl 02h ;6A
loc1E8:      li 01Ah  ;20 1A	load accumulator with 26
 lr d, A ;5E        (mem loc 44) < 1AH
 lis 0Bh ;7B         Set accumulator = 1BH or  27
 lr d, A ;5E		(mem loc 45) < 1BH
 lis 0Ch ;7C		Set accumulator = 1CH or  28
 lr s, A ;5C
 lr a,is   ;A
 ci 038h  ;25 38
 lisu 07h ;67		setup for address 111010 or 58
 lisl 02h ;6A
 bnz loc1E8  ;94 F3
 li 03Fh  ;20 3F
 lr H'5', A ;55
 lisu 05h ;65		setup for address 101110 or 46
 lisl 06h ;6E
 lis 08h ;78
 lr i, A ;5D
 li 0E1h  ;20 E1 makes 3.897ms (255 * sys clk per * 31)
 outs Btimer ;B7  
 li 06Ah  ;20 6A  this is an invalid setting
 outs ICP ;B6
 lis 01h ;71
 lr H'4', A ;54
 lisu 04h ;64		setup for address 100000 or 32
 lisl 00h ;68
 lr s, A ;5C
 ei   ;1B
 jmp loc5DE; 29 5 DE
loc20C:      ins TestNormClkSerPort ;A5  Check P5-6 bit TEST(1) or Norm(0)
 sl 1   ;13
 bp loc213  ;81 4  			Take branch if clock mode
 jmp loc2D9; 29 2 D9		Else do Test processing
loc213:      li 06Ah  ;20 6A
 outs ICP ;B6
 li 026h  ;20 26
 lr H'0', A ;50
 lis 01h ;71
 lr H'3', A ;53
loc21B:      lis 08h ;78
 lisu 02h ;62		setup for address 010100 or 20
 lisl 04h ;6C
 lr s, A ;5C
loc21F:      lr a, s  ;4C
 ni 0Fh  ;21 F
 bnz loc21F  ;94 FC
 ins TestNormClkSerPort 			;A5 Check state of STOP switch	
 sr 1   ;12
 sl 4   ;15
 bp loc22C  ;81 4
 lis 01h ;71
 as H'3'  ;C3
 lr H'3', A ;53
loc22C:     
 ins TestNormClkSerPort 			;A5 Check state of TEST switch NORM=low on pin
 sl 1   ;13	moves bit into seventh position for eval
 bm loc274  ;91 45 branch if NORM
 lr a, H'3'  ;43
 ci 01h  ;25 1
 bnc loc243  ;92 F
 clr   ;70 
 outs StatusPort ;B1  Lights all discrete leds
 lisu 03h ;63  Set IS=011000B or 24
 lisl 00h ;68
 ; Light 7 segment displays to 88:88:88.1
 li 088h  ;20 88
 lr i, A ;5D
 lr i, A ;5D
 lr i, A ;5D
 li 010h  ;20 10
 lr i, A ;5D
 br loc21B  ;90 D9
 ;
loc243:      ci 02h  ;25 2
 bnc loc262  ;92 1C
 li 0B4h  ;20 B4
 outs Btimer ;B7
 lisu 03h ;63		setup for address 011000 or 24
 lisl 00h ;68
 li 010h  ;20 10
 lr i, A ;5D
 clr   ;70
 lr i, A ;5D
 com   ;18
 lr i, A ;5D
 li 020h  ;20 20
 lr s, A ;5C
loc256:      li 07Fh  ;20 7F  Turns off all status LEDs
 outs StatusPort ;B1		
 ins TestNormClkSerPort 			;A5 Check state of 1KHz tone detect
 ni 020h  ;21 20	Mask off all other bits leaving only 1000hz
 sr 1   ;12	These shifts look wrong.  It puts 1000Hz on AM led  SERIAL processing??
 sr 4   ;14
 com   ;18
 outs StatusPort ;B1
 br loc21B  ;90 BA
loc262:      ci 03h  ;25 3
 bnc loc285  ;92 20
 li 096h  ;20 96
 outs Btimer ;B7
 lisu 03h ;63		setup for address 011000 or 24
 lisl 00h ;68
 li 012h  ;20 12
 lr s, A ;5C
 lisl 03h ;6B
 li 030h  ;20 30
 lr s, A ;5C
 br loc256  ;90 E3
loc274:      li 022h  ;20 22
 lr H'0', A ;50
 lisu 02h ;62		setup for address 010100 or 20
 lisl 04h ;6C
 li 061h  ;20 61
 lr s, A ;5C
 lisu 05h ;65
 li 05Ah  ;20 5A
 lr d, A ;5E
 li 0E1h  ;20 E1
 outs Btimer ;B7
 br loc2D9  ;90 55
loc285:      ci 04h  ;25 4
 bnc loc29C  ;92 14
 li 07Fh  ;20 7F	Turns off all status leds
 outs StatusPort ;B1
 lisu 06h ;66		setup for address 110010 or 50
 lisl 02h ;6A
 li 0Ah  ;20 A
 lr d, A ;5E
 li 06Bh  ;20 6B
 lr d, A ;5E
 li 0Ch  ;20 C
 lr s, A ;5C
 ins TestNormClkSerPort 			;A5 Check P5-6 bit TEST(1) or Norm(0)
 ni 040h  ;21 40
 bnz loc274  ;94 D9		Branch if Norm
loc29C:      lisu 03h ;63	setup for address 011000 or 24
 lisl 00h ;68
 clr   ;70
 lr i, A ;5D
 lr i, A ;5D
 lr i, A ;5D
 li 040h  ;20 40
 lr s, A ;5C
loc2A5:     
 ins TestNormClkSerPort 			;A5 Check P5-6 bit TEST(1) or Norm(0)	
 sl 1   ;13
 bp loc2B6  ;81 E		If Test branch
 lisu 02h ;62		setup for address 010011 or 19
 lisl 03h ;6B
 clr   ;70
 lr d, A ;5E
 lr d, A ;5E
loc2AE:      lisu 03h ;63
 lr a, s  ;4C
 lisu 02h ;62
 lr d, A ;5E
 br7 loc2AE  ;8F FB
 br loc274  ;90 BF
loc2B6:      sl 1   ;13
 sl 1   ;13
 lis 01h ;71
 bm loc2BC  ;91 2
 lis 0Ah ;7A
loc2BC:      lisu 02h ;62
 lisl 04h ;6C
 lr s, A ;5C
loc2BF:      lr a, s  ;4C
 as s  ;CC
 bnz loc2BF  ;94 FD
 lisu 03h ;63		setup for address 011001 or 25
 lisl 01h ;69
 li 067h  ;20 67
 asd s  ;DC
 ci 059h  ;25 59
 bc loc2D6  ;82 B
 clr   ;70
 lr d, A ;5E
 li 067h  ;20 67
 asd s  ;DC
 ci 023h  ;25 23
 bc loc2D6  ;82 2
 clr   ;70
loc2D6:      lr s, A ;5C
 br loc2A5  ;90 CD
loc2D9:      lr a, H'7'  ;47
 lr H'3', A ;53
 ins TestNormClkSerPort ;A5
 sl 1   ;13
 sl 1   ;13
 ns H'0'  ;F0
 ni 020h  ;21 20
 bz loc300  ;84 1E
 lisu 02h ;62		setup for address 010100 or 20
 lisl 04h ;6C
 lis 04h ;74
 xs s  ;EC
 sl 4   ;15
 bnz loc300  ;94 17
 lisu 04h ;64		setup for address 010000 or 16
 lisl 00h ;68
 li 0F9h  ;20 F9
 as H'3'  ;C3
 com   ;18
 as s  ;CC
 as i  ;CD
 sl 1   ;13
 sl 1   ;13
 lr H'3', A ;53
 ai 0C0h  ;24 C0
 com   ;18
 as d  ;CE
 ci 042h  ;25 42
 bnc loc300  ;92 4
 lr a, H'3'  ;43
 as i  ;CD
 lr s, A ;5C
loc300:      dci loc629; 2A 6 29
 lisu 04h ;64		setup for address 010000 or 16
 lisl 00h ;68
 lr a, s  ;4C
 adc   ;8E
 lisl 06h ;6E
 lr a, s  ;4C
 nm   ;8A
 bnz loc32D  ;94 22
 lisu 02h ;62		setup for address 010100 or 20
 lisl 04h ;6C
 li 01Fh  ;20 1F
 ns d  ;FE
 bnz loc387  ;94 75
 lisu 04h ;64		setup for address 100100 or 36
 lis 04h ;74
 ns d  ;FE
 bz loc31F  ;84 8
 lr a, s  ;4C
 ns s  ;FC
 bz loc36A  ;84 4F
 ds s  ;3C
 br loc384  ;90 66
loc31F:      lisu 02h ;62
 lisl 04h ;6C
 li 0FFh  ;20 FF
 ns s  ;FC
 bz loc36A  ;84 45
 li 020h  ;20 20
 ns H'0'  ;F0
 bnz loc337  ;94 D
 br loc384  ;90 58
loc32D:      ai 0C0h  ;24 C0
 lr H'3', A ;53
 clr   ;70
 lisu 04h ;64		setup for address 100010 or 34
 lisl 02h ;6A
 lr s, A ;5C
 lr a, H'3'  ;43
 br loc33E  ;90 8
loc337:      lisu 02h ;62
 lisl 04h ;6C
 lr a, s  ;4C
 ci 061h  ;25 61
 bnc loc387  ;92 4A
loc33E:      dci loc62E - 1; 2A 6 2D
 ci 041h  ;25 41
 bnc loc34F  ;92 B
 dci loc62E; 2A 6 2E
 ci 021h  ;25 21
 bnc loc34F  ;92 4
 dci loc62F; 2A 6 2F
loc34F:      lm   ;16
loc350:      outs TestNormClkSerPort ;B5
 xi 04h  ;23 4
 lr H'3', A ;53
 outs TestNormClkSerPort ;B5
 lisu 04h ;64		setup for address 100000 or 32
 lisl 00h ;68
 xi 03h  ;23 3
 lr s, A ;5C
 lisl 03h ;6B
 lis 07h ;77
 ns s  ;FC
 lr s, A ;5C
 lr a, H'3'  ;43
 sl 1   ;13
 bnz loc363  ;94 2
 inc   ;1F
loc363:      sl 4   ;15
 as s  ;CC
 ai 080h  ;24 80
 lr s, A ;5C
 br loc384  ;90 1B
loc36A:      lisu 04h ;64			setup for address 010011 or 19
 lisl 03h ;6B
 li 0FBh  ;20 FB
 ns s  ;FC
 lr s, A ;5C
 lisl 01h ;69
 lis 03h ;73
 ns s  ;FC
 bnz loc37C  ;94 8
 lisu 02h ;62		setup for address 010100 or 20
 lisl 04h ;6C
 li 061h  ;20 61
 lr s, A ;5C
 br loc387  ;90 C
loc37C:      xi 07h  ;23 7
 lr H'3', A ;53
 clr   ;70
 lr s, A ;5C
 lr a, H'3'  ;43
 br loc350  ;90 CD
loc384:      lisu 02h ;62
 lisl 04h ;6C
 ds s  ;3C
loc387:      li 010h  ;20 10
 ns H'0'  ;F0
 bz loc3E1  ;84 56
 lisu 07h ;67		setup for address 111011 or 59
 lisl 03h ;6B
 li 0F1h  ;20 F1
 ns s  ;FC
 lr i, A ;5D
 lis 03h ;73
 ns s  ;FC
 lr s, A ;5C
 lisl 06h ;6E
 li 03Fh  ;20 3F
 ns s  ;FC
 lr i, A ;5D
 li 07Fh  ;20 7F
 ns s  ;FC
 lr s, A ;5C
 lisu 06h ;66
 xs d  ;EE
 bnz loc3F4  ;94 53
 lr a,is   ;A
 ci 032h  ;25 32
 bz loc3E3  ;84 3D
 lisu 07h ;67
 lr a, s  ;4C
 lr H'8', A ;58
 ns H'4'  ;F4
loc3AB:      lr a, H'0'  ;40
 oi 060h  ;22 60
 ni 0EFh  ;21 EF
 lr H'0', A ;50
 bm loc405  ;91 53
loc3B3:      lisu 02h ;62
 lisl 01h ;69
 lr a, s  ;4C
 lisu 06h ;66		setup for address 011111 or 31
 lisl 07h ;6F
 xs d  ;EE
 bnz loc3DD  ;94 23
 lr a, s  ;4C
 lisu 02h ;62		setup for address 010000 or 16
 lisl 00h ;68
 xs s  ;EC
 bnz loc3DD  ;94 1D
 lisu 06h ;66
 li 030h  ;20 30
 ns s  ;FC
 sr 4   ;14
 lisl 04h ;6C
 xs s  ;EC
 bnz loc3DD  ;94 14
 lisl 02h ;6A
 lr a, d  ;4E
 sr 4   ;14
 lr H'3', A ;53
 li 0F0h  ;20 F0
 ns s  ;FC
 as H'3'  ;C3
 lisl 05h ;6D
 xs s  ;EC
 bnz loc3DD  ;94 8
 lisl 03h ;6B
 lr a, s  ;4C
 lisu 03h ;63		setup for address 011110 or 30
 lisl 06h ;6E
 xs s  ;EC
 bz loc42C  ;84 50
loc3DD:      li 0CFh  ;20 CF
 ns H'0'  ;F0
 lr H'0', A ;50
loc3E1:      br loc432  ;90 50
loc3E3:      li 040h  ;20 40
 ns H'0'  ;F0
 bz loc3AB  ;84 C4
 lis 04h ;74
 ns H'0'  ;F0
 bnz loc405  ;94 1A
 lr a, H'0'  ;40
 oi 080h  ;22 80
 ni 0BFh  ;21 BF
 lr H'0', A ;50
 br loc3B3  ;90 C0
loc3F4:      lisu 07h ;67
 li 02Fh  ;20 2F
 ns H'0'  ;F0
 lr H'0', A ;50
 xs i  ;ED
loc3FA:      lr a, s  ;4C
 lisu 06h ;66
 lr d, A ;5E
 lr a,is   ;A
 ci 032h  ;25 32
 bz loc432  ;84 31
 lisu 07h ;67
 br loc3FA  ;90 F6
loc405:      lisl 03h ;6B
 lr a, s  ;4C
 lisu 03h ;63		setup for address 011110 or 30
 lisl 06h ;6E
 lr s, A ;5C
 lisu 06h ;66		setup for address 011101 or 29
 lisl 05h ;6D
 lr a, d  ;4E
 lr H'3', A ;53
 lr a, s  ;4C
 lisl 00h ;68
 sl 4   ;15
 lr H'6', A ;56
 li 0CFh  ;20 CF
 ns s  ;FC
 as H'6'  ;C6
 lr i, A ;5D
 li 0F0h  ;20 F0
 ns H'3'  ;F3
 ai 0Bh  ;24 B
 lr i, A ;5D
 lr a, H'3'  ;43
 sl 4   ;15
 ai 0Ah  ;24 A
 lr s, A ;5C
 lisl 06h ;6E
 lr a, s  ;4C
 lisu 02h ;62		setup for address 010000 or 16
 lisl 00h ;68
 lr d, A ;5E
 lisu 07h ;67
 lr a, s  ;4C
 lisu 02h ;62		setup for address 010000 or 17
 lisl 01h ;69
 lr s, A ;5C
loc42C:      lr a, H'0'  ;40
 oi 0E0h  ;22 E0
 ni 0EBh  ;21 EB
 lr H'0', A ;50
loc432:      lis 08h ;78
 ns H'0'  ;F0
 bnz loc439  ;94 4
 jmp loc584; 29 5 84
loc439:      lisu 04h ;64		setup for address 100111 or 39
 lisl 07h ;6F
 lr a, d  ;4E
 sl 1   ;13
 lis 07h ;77
 lr H'1', A ;51
 bp loc452  ;81 12
 lisu 03h ;63		setup for address 011001 or 25
 lis 01h ;71
 ns s  ;FC
 lr a, s  ;4C
 bnz loc44D  ;94 7
 sr 1   ;12
 sr 4   ;14
 com   ;18
 asd H'4'  ;D4
 br loc44F  ;90 3
loc44D:      sr 1   ;12
 sr 4   ;14
loc44F:      ai 066h  ;24 66
 asd H'1'  ;D1
loc452:      lr H'1', A ;51
 lisu 02h ;62		setup for address 010000 or 16
 lisl 00h ;68
 lr a, s  ;4C
 lisu 03h ;63		
 lr i, A ;5D
 lisu 02h ;62		
 lr a, s  ;4C
 lisu 03h ;63
 lr i, A ;5D
 lisu 02h ;62
 lr a, s  ;4C
 lisu 03h ;63
 lr i, A ;5D
 lisu 02h ;62
 lr a, H'1'  ;41
 ai 066h  ;24 66
 asd s  ;DC
 lisu 03h ;63
 lr H'3', A ;53
 sl 4   ;15
 lr d, A ;5E
 lr a, H'3'  ;43
 sr 4   ;14
 bz loc4A5  ;84 39
 lisu 02h ;62
 dci loc620; 2A 6 20
 ai 066h  ;24 66
loc473:      asd s  ;DC
 lisu 03h ;63
 cm   ;8D
 bc loc4A4  ;82 2D
 sl 4   ;15
 sr 4   ;14
 lr d, A ;5E
 lr a,is   ;A
 xi 018h  ;23 18
 li 067h  ;20 67
 lisu 02h ;62
 bnz loc473  ;94 F1
 asd s  ;DC
 lisu 03h ;63
 cm   ;8D
 bc loc489  ;82 2
 clr   ;70
loc489:      lr s, A ;5C
 lisu 03h ;63		setup for address 011011 or 27
 lisl 03h ;6B
 lr a, s  ;4C
 ns i  ;FD
 bnz loc4A5  ;94 16
 lisu 04h ;64
 lr a, s  ;4C
 ci 030h  ;25 30
 bnc loc498  ;92 3
 inc   ;1F
 lr s, A ;5C
loc498:      lisu 06h ;66
 lisl 06h ;6E
 li 067h  ;20 67
 asd s  ;DC
 ci 017h  ;25 17
 bc loc4A2  ;82 2
 clr   ;70
loc4A2:      lr i, A ;5D
 clr   ;70
loc4A4:      lr s, A ;5C
loc4A5:      lisu 04h ;64		setup for address 100111 or 39
 lisl 07h ;6F
 lr a, s  ;4C
 ns d  ;FE
 bm loc4EC  ;91 42
 lisu 03h ;63
 ns s  ;FC
 ni 010h  ;21 10
 lisu 02h ;62
 lr s, A ;5C
 lisu 04h ;64
 lis 07h ;77
 ns s  ;FC
 lr H'3', A ;53
 lr a, s  ;4C
 dci loc626; 2A 6 26
 sl 1   ;13
 sr 4   ;14
 ni 03h  ;21 3
 adc   ;8E
 lr a, H'3'  ;43
 ai 066h  ;24 66
 amd   ;89
 lr H'3', A ;53
 lisu 02h ;62
 lr a, s  ;4C
 ns s  ;FC
 bz loc4D2  ;84 B
 li 0FFh  ;20 FF
 asd H'3'  ;D3
 ci 099h  ;25 99
 bnz loc4D1  ;94 3
 li 023h  ;20 23
loc4D1:      lr H'3', A ;53
loc4D2:      lr a, H'3'  ;43
 lisu 05h ;65		setup for address 101001 or 41
 lisl 01h ;69
 lr d, A ;5E
 lisu 03h ;63
 li 08Ah  ;20 8A
 asd s  ;DC
 lisu 05h ;65
 lr s, A ;5C
 lr a, H'3'  ;43
 com   ;18
 asd H'4'  ;D4
 ai 066h  ;24 66
 asd s  ;DC
 lr s, A ;5C
 ci 023h  ;25 23
 bc loc4EA  ;82 4
 li 0DCh  ;20 DC
 asd s  ;DC
loc4EA:      lisu 03h ;63
 lr s, A ;5C
loc4EC:      lisu 06h ;66
 lisl 00h ;68
 clr   ;70
 lr H'3', A ;53
 li 03Fh  ;20 3F
 ns s  ;FC
 lr d, A ;5E
 lisu 04h ;64
 lr a, i  ;4D
 sl 1   ;13
 sl 1   ;13
 bm loc526  ;91 2D
 lisu 03h ;63
 lr a, s  ;4C
 ci 011h  ;25 11
 clr   ;70
 bc loc503  ;82 3
 li 040h  ;20 40
loc503:      ai 040h  ;24 40
 lisu 06h ;66
 xs s  ;EC
 lr s, A ;5C
 sr 4   ;14
 sr 1   ;12
 sr 1   ;12
 lr H'3', A ;53
 lisu 03h ;63
 lr a, s  ;4C
 ci 00h  ;25 0
 bnc loc517  ;92 6
 li 012h  ;20 12
 lr s, A ;5C
 br loc526  ;90 10
loc517:      ci 012h  ;25 12
 bc loc51F  ;82 5
 li 0EEh  ;20 EE
 asd s  ;DC
 lr s, A ;5C
loc51F:      sr 4   ;14
 bnz loc526  ;94 5
 li 0F0h  ;20 F0
 xs s  ;EC
 lr s, A ;5C
; This segment processes AM/PM and saves in shadow register 35d
loc526:      lisu 04h ;64		setup for address 100011 or 35
 lisl 03h ;6B
 li 0FCh  ;20 FC
 ns s  ;FC
 xs H'3'  ;E3
 lr s, A ;5C
; Move memory.  (58:63) < (50:55)
 lisu 06h ;66		setup for address 110010 or 50
 lisl 02h ;6A
loc52F:      lr a, s  ;4C
 lisu 07h ;67
 lr d, A ;5E
 lisu 06h ;66
 br7 loc52F  ;8F FB
;
 lisu 07h ;67		setup for address 111000 or 56
 lisl 00h ;68
 li 03Fh  ;20 3F
 ns s  ;FC
 lr d, A ;5E
 lisu 04h ;64
 lr a, s  ;4C
 ns s  ;FC
 bm loc578  ;91 39
 lisu 05h ;65		setup for address 101001 or 41
 lisl 01h ;69
 lr a, d  ;4E
 ci 011h  ;25 11
 bnc loc560  ;92 1A
 lr a, s  ;4C
 ci 023h  ;25 23
 bnc loc578  ;92 2D
 lisu 07h ;67		setup for address 010010 or 58
 lisl 02h ;6A
loc54E:      lr a, s  ;4C
 sr 4   ;14
 bnz loc55A  ;94 9
 li 090h  ;20 90
 as s  ;CC
 lr d, A ;5E
 br7 loc54E  ;8F F7
 br loc578  ;90 1F
loc55A:      li 0F0h  ;20 F0
 as s  ;CC
 lr s, A ;5C
 br loc578  ;90 19
loc560:      lr a, s  ;4C
 ci 023h  ;25 23
 bc loc578  ;82 14
 lisu 07h ;67		setup for address 010010 or 58
 lisl 02h ;6A
loc567:      lr a, s  ;4C
 ci 08Fh  ;25 8F
 bc loc574  ;82 9
 li 0Fh  ;20 F
 ns s  ;FC
 lr d, A ;5E
 br7 loc567  ;8F F6
 br loc578  ;90 5
loc574:      li 010h  ;20 10
 as s  ;CC
 lr s, A ;5C
loc578:      lisu 06h ;66		setup for address 110000 or 48
 lisl 00h ;68
 li 0C0h  ;20 C0
 ns s  ;FC
 lisu 07h ;67
 xs s  ;EC
 lr s, A ;5C
 li 0F7h  ;20 F7
 ns H'0'  ;F0
 lr H'0', A ;50
loc584:      lr a, H'0'  ;40
 ns H'0'  ;F0
 bp loc5F7  ;81 70
 sl 1   ;13
 bp loc5F7  ;81 6D
 lisu 04h ;64		setup for address 100111 or 39
 lisl 07h ;6F
 lis 0Fh ;7F
 ns s  ;FC
 lr H'3', A ;53
 com   ;18
 inc   ;1F
 ai 04Ch  ;24 4C
 lisu 05h ;65		setup for address 101101 or 45
 lisl 05h ;6D
 lr s, A ;5C
 lisu 02h ;62		setup for address 010010 or 18
 lisl 02h ;6A
 lr a, i  ;4D
 ci 027h  ;25 27
 bc loc5B6  ;82 19
 sl 4   ;15
 as s  ;CC
 ci 083h  ;25 83
 bnc loc5B6  ;92 13
 ci 082h  ;25 82
 bc loc5BB  ;82 14
 lisu 04h ;64		setup for address 100101 or 37
 lisl 05h ;6D
 lr a, d  ;4E
 as H'3'  ;C3
 com   ;18
 inc   ;1F
 ai 050h  ;24 50
 bm loc5BB  ;91 A
 ci 0Ah  ;25 A
 bc loc5CE  ;82 19
loc5B6:      lisu 03h ;63		setup for address 011111 or 31
 lisl 07h ;6F
 ds s  ;3C
 bnz loc5C2  ;94 8
loc5BB:      lisu 03h ;63		setup for address 011111 or 31
 lisl 07h ;6F
 lr a, s  ;4C
 inc   ;1F
 bz loc5C2  ;84 2
 lr s, A ;5C
loc5C2:      lisu 02h ;62		setup for address 010010 or 18
 lisl 02h ;6A
 li 058h  ;20 58
 lr i, A ;5D
 lis 03h ;73
 lr s, A ;5C
 lisu 05h ;65		setup for address 101101 or 45
 lisl 05h ;6D
 lr a, s  ;4C
 lisu 02h ;62
 lr d, A ;5E
loc5CE:      li 02Fh  ;20 2F
 ns H'0'  ;F0
 lr H'0', A ;50
 lisu 04h ;64
 clr   ;70
 lr d, A ;5E
 li 07Fh  ;20 7F
 ns s  ;FC
 oi 04h  ;22 4
 lr d, A ;5E
 li 0FFh  ;20 FF
 lr s, A ;5C
loc5DE:      lisu 03h ;63		setup for address 011111 or 31
 lisl 07h ;6F  
 lr a, s  ;4C	accumulator < (IS) and leave IS unchanged
 com   ;18  invert bits
 sl 4   ;15   move lower nibble to upper nibble which is digit value
 oi 07h  ;22 7  make lower nibble = 7
 di   ;1A  Turn off Interrupts - timing is critical here
 outs DisplayPort ;B0  Light LED at position of lower nibble
 xi 07h  ;23 7 make lower nibble = 0
 outs DisplayPort ;B0 This makes a glitch
 lr a, s  ;4C	accumulator < (IS) and leave IS unchanged
 com   ;18 invert bits
 sr 4   ;14  these two shifts clear the low nibble
 sl 4   ;15
 oi 06h  ;22 6  make lower nibble = 6
 outs DisplayPort ;B0
loc5F1:      xi 06h  ;23 6   This makes a glitch
 outs DisplayPort ;B0  
 ei   ;1B   Turn on Interrupts
 lis 08h ;78 accumulator < 78H
 outs DisplayPort ;B0
loc5F7:      lis 07h ;77  accumulator < 77H
 xs H'7'  ;E7 
 bz loc601  ;84 7
 lr a, H'0'  ;40
 oi 01h  ;22 1
 lr H'0', A ;50
 br ShowStatusLEDS  ;90 17
loc601:      lis 01h ;71
 ns H'0'  ;F0
 bz ShowStatusLEDS  ;84 13
 lisu 07h ;67		setup for address 111010 or 58
 lisl 02h ;6A
loc607:      lis 0Bh ;7B Set accumulator lower nibble to BH
 lr H'3', A ;53  (mem loc 3) < accumulator
 lr a, d  ;4E  accumulator < (IS) and increment IS
 com   ;18
 outs DisplayPort ;B0
loc60C:      ds H'3'  ;33  (mem loc 3) < (mem loc 3)-1
 bnz loc60C  ;94 FE
 br7 loc607  ;8F F7
 li 0FEh  ;20 FE  (accumulator) < FEH  or 254d
 ns H'0'  ;F0  clear accumulator lower nibble
 lr H'0', A ;50  (0H) < accumulator
 br loc5DE  ;90 C8  branch unconditionally
;
; This snippet lights the status leds 
ShowStatusLEDS:      lisu 04h ;64		setup for address 100011 or 35
 lisl 03h ;6B
 lr a, s  ;4C	Get contents of mem loc 35.  
 com   ;18
 outs StatusPort ;B1  Light Status leds
 jmp loc20C; 29 2 C
 ;
 ;This stuff is referenced by clock routines.  Looks like data. Redone below as dfb's
;loc61F:      lr p, k   ;9
;loc620:      lr H'9', A ;59
; lr H'9', A ;59
; xi 09Ah  ;23 9A
; bf 0Bh, loc5F1  ;9B CC
;loc626:      lr a, ku    ;0
; lr k, p   ;8
; lr k, p   ;8
;loc629:      lm   ;16
; bt 00h, loc66B  ;80 40
; li 06h  ;20 6
;loc62E:      lr kl, a   ;5
;loc62F:      lr ku, a   ;4
;
loc61F:  dfb 009H	;looks like tenths rollover
loc620:  dfb 059H	;looks like seconds rollover
		 dfb 059H	;looks like minutes rollover
		 dfb 023H	;looks like hours rollover
		 dfb 09Ah
		 dfb 09BH
		 dfb 0CCH
loc626:  dfb 000H
		 dfb 008H
		 dfb 008H
loc629:  dfb 016H
		 dfb 080H
		 dfb 040H
		 dfb 020H
		 dfb 006H
loc62e:  dfb 005H
loc62f:  dfb 004H
;
;************************************************************
; RS232 code
; This code reads time and date info from main cpu
; Main cpu puts the data out on its DisplayPort and RS232
; cpu reads data on its DisplayPort 
;
; When requested, RS232 cpu will output
;  09:12:52.3_AM_06/23/87_<CR>
;  the underscores show spaces
;  time is reported in format chosen for clock
;  if time is in 24Hr mode, AM is replaced by spaces
;  year data is read directly from switches
;  24 bytes of data is required if punctuation is included
;  15 bytes of data is required without punctuation
;************************************************************
Serial:      
 li 0C5h  			;20 C5 Setup timer for:
					; external interrupts enabled
					; timer interrupts disabled
					; external interrupt active low
					; enable interval/event modes
					; use interval timer mode  
					; divide by 100 prescaler
 outs ICP 			;B6
 ei   				;1B allow interrupts
loc634:      			;Get time from clock cpu
 ins DisplayPort 			;A0 Read time from port 0
 com   				;18 Remove port inversion
 ni 0Fh  			;21 F Clear high nibble (now have digit index)
 bnz loc634  			;94 FB Loop until 0 is received
loc63A:
 ins DisplayPort 			;A0 Read data for digit
 lr H'5', A 			;55 Save data in memloc5
 ins DisplayPort 			;A0 Read data from port again
 xs H'5'  			;E5 Check if data is different from mem
 bnz loc63A  			;94 FB If same, loop back to loc63a
 lr a, H'5'  			;45 Fetch saved data with all bits
 oi 030h  			;22 30 Calculate where to save it
 lr is, a   			;B  Put address into ISAR
 lr a, H'5'  			;45 Fetch saved data with all bits
 lr s, A 			;5C Save data in buffer
 lr a,is   			;A  Get buffer pointer into accumulator
 ci 033h  			;25 33 Check for end condition
 bnz loc63A  			;94 F0 Not end, loop for more data
 lisu 07h 			;67 Set ISAR = 3fH or memloc 63
 lisl 07h 			;6F
loc64D:      lr a, s  		;4C Get data from buffer
 com   				;18 Must be raw port data and needs inversion
 sr 4   			;14 Data is in high nibble, make it low nib
 ai 030h  			;24 30 Make it ASCII??????
 lr d, A 			;5E Save it and point to next location (dec)
 br7 loc64D  			;8F F9 Loop until 6 bytes done
 lisu 06h 			;66 Change upper index to next bank
loc656:     
 lr a, s  			;4C Repeat same conversion on this bank
 com   				;18
 sr 4   			;14
 ai 030h  			;24 30
 lr d, A 			;5E
 br7 loc656  			;8F F9
 lisu 06h 			;66 Set ISAR = 110011 or 51 dec
 lisl 03h 			;6B
 lis 0Ch 			;7C Load accumulator with 0Ch
 ns d  				;FE 
 sr 1   ;12
 lr i, A ;5D
 li 0F3h  ;20 F3
 ns s  ;FC
 lr s, A ;5C
 lisu 07h ;67
 lisl 01h ;69
 lr a, s  ;4C
loc66B:      xi 03Fh  ;23 3F
 bnz loc672  ;94 4
 li 030h  ;20 30
 lr s, A ;5C
loc672:      lisu 05h ;65
 lisl 06h ;6E
 li 0E9h  ;20 E9
 lr H'5', A ;55
 ins SwitchesPort ;A4
 com   ;18
 sl 1   ;13
 sr 4   ;14
 lr H'4', A ;54
 asd H'5'  ;D5
 lr H'5', A ;55
 ni 0Fh  ;21 F
 ai 030h  ;24 30
 lr d, A ;5E
 lr a, H'5'  ;45
 sr 4   ;14
 ai 030h  ;24 30
 lr s, A ;5C
 lis 03h ;73
 ds H'4'  ;34
 ns H'4'  ;F4
 bz loc692  ;84 6
 li 0F7h  ;20 F7
 ns H'0'  ;F0
 br loc695  ;90 4
loc692:      lr a, H'0'  ;40
 oi 08h  ;22 8
loc695:      lr H'0', A ;50
 lisu 06h ;66
 lisl 05h ;6D
 lis 0Fh ;7F
 ns d  ;FE
 lr H'5', A ;55
 lr a, d  ;4E
 sl 4   ;15
 as H'5'  ;C5
 lr H'5', A ;55
 lr H'4', A ;54
 ns H'4'  ;F4
 bz loc6B9  ;84 17
 lis 08h ;78
 ns H'0'  ;F0
 bz loc6A8  ;84 2
 ds H'4'  ;34
loc6A8:      lr a, H'4'  ;44
 ci 065h  ;25 65
 bc loc6C8  ;82 1C
 lr a, s  ;4C
 ci 033h  ;25 33
 bnz loc6C8  ;94 17
 li 030h  ;20 30
 lr s, A ;5C
 lis 01h ;71
 lr H'5', A ;55
 br loc6C8  ;90 10
loc6B9:      lr a, s  ;4C
 ci 030h  ;25 30
 bnz loc6C8  ;94 B
 li 033h  ;20 33
 lr s, A ;5C
 lis 08h ;78
 ns H'0'  ;F0
 sl 1   ;13
 sr 4   ;14
 ai 065h  ;24 65
 lr H'5', A ;55
loc6C8:      lisl 03h ;6B
 lis 01h ;71
 lr H'3', A ;53
 lr H'2', A ;52
 dci loc7AC; 2A 7 AC
 lis 08h ;78
 ns H'0'  ;F0
 bz loc6F3  ;84 21
 lis 03h ;73
 ns s  ;FC
 bnz loc6EB  ;94 15
 lr a, H'5'  ;45
 ci 060h  ;25 60
 bnz loc6E3  ;94 8
 lis 02h ;72
 lr H'2', A ;52
 li 029h  ;20 29
 lr H'5', A ;55
 br loc71A  ;90 38
loc6E3:      bc loc6F3  ;82 F
loc6E5:      li 0FFh  ;20 FF
 asd H'5'  ;D5
 lr H'5', A ;55
 br loc6F3  ;90 9
loc6EB:      li 0FFh  ;20 FF
 ns H'5'  ;F5
 bnz loc6E5  ;94 F6
 ds s  ;3C
 br loc6E5  ;90 F3
loc6F3:      lis 03h ;73
 ns s  ;FC
 bz loc707  ;84 11
loc6F7:      li 067h  ;20 67
 asd H'2'  ;D2
 lr H'2', A ;52
 lm   ;16
 com   ;18
 asd H'3'  ;D3
 ai 066h  ;24 66
 asd H'5'  ;D5
 lr H'5', A ;55
 bc loc6F7  ;82 F4
 ds s  ;3C
 br loc6F3  ;90 ED
loc707:      lm   ;16
 com   ;18
 asd H'3'  ;D3
 ai 066h  ;24 66
 asd H'5'  ;D5
 bnc loc71A  ;92 C
 ni 0FFh  ;21 FF
 bz loc71A  ;84 8
 lr H'5', A ;55
 li 067h  ;20 67
 asd H'2'  ;D2
 lr H'2', A ;52
 br loc707  ;90 EE
loc71A:      lis 01h ;71
 xs H'2'  ;E2
 bz loc724  ;84 7
 lr a, H'0'  ;40
 oi 020h  ;22 20
 lr H'0', A ;50
 br loc730  ;90 D
loc724:      li 020h  ;20 20
 ns H'0'  ;F0
 bz loc730  ;84 8
 xs H'0'  ;E0
 lr H'0', A ;50
 lisu 02h ;62
 lisl 00h ;68
 lr a, s  ;4C
 inc   ;1F
 lr s, A ;5C
loc730:      lisu 05h ;65
 lisl 04h ;6C
 lis 0Fh ;7F
 ns H'5'  ;F5
 ai 030h  ;24 30
 lr d, A ;5E
 lr a, H'5'  ;45
 sr 4   ;14
 ai 030h  ;24 30
 lr d, A ;5E
 lis 0Fh ;7F
 ns H'2'  ;F2
 ai 030h  ;24 30
 lr d, A ;5E
 lr a, H'2'  ;42
 sr 4   ;14
 ai 030h  ;24 30
 lr i, A ;5D
 dci loc7CD; 2A 7 CD
 lisu 06h ;66
 lr a, s  ;4C
 adc   ;8E
 lisl 06h ;6E
 lm   ;16
 lr i, A ;5D
 lm   ;16
 lr s, A ;5C
 lis 01h ;71
 ns H'0'  ;F0
 bnz loc75C  ;94 8
 ins SwitchesPort 			;A4 Read auto switch
 com   				;18
 bm loc763  			;91 B Auto mode, go send data
 jmp Serial			;29 6 30 Manual mode, get new time
loc75C:     
 ins TestNormClkSerPort	 		;A5 Read port 5 bit 6
 sl 1   			;13
 com   				;18
 bm loc775  			;91 15
 br loc768  			;90 6
loc763:
 ins TestNormClkSerPort 			;A5 Read number of stop bits
 sl 1   			;13
 sl 1   			;13
 bm loc775 			;91 E
loc768:				;Put DEh into (4) and 0 into (5)      
 li 0DEh	  		;20 DE
 lr H'4', A 			;54
 clr   				;70
 lr H'5', A 			;55
loc76D:     			; (5) < (5) - 1
 ds H'5'  			;35
 bz loc772  			;84 3
 br loc76D  			;90 FC
loc772:     
 ds H'4'  			;34 (4) < (4) - 1
 bnz loc76D  			;94 F9
loc775:     
 ins TestNormClkSerPort 			;A5 Read TestNormClkSerPort bit 1
 com   				;18
 ni 01h  			;21 1
 lis 0Ah 			;7A
 bz loc77D  			;84 2
 inc   				;1F
loc77D:     
 lr H'3', A 			;53
 clr   				;70
 lr H'2', A 			;52
 ins SwitchesPort 			;A4 Get baud rate switch data
 com   				;18 invert raw port data
 ni 07h  			;21 7 bit rate is on lower 3 bits
 sl 1   			;13 mult bit rate by 2
 dci BitRateTbl			;2A 7 B8 load DC0 with bit rate table
 adc   				;8E Add offset from sw to ptr > DC0
 lm   				;16 Get 1st byte of bit rate 
 outs Btimer 			;B7 put in timer
 lm   				;16 Get 2nd byte of bit rate
 outs ICP 			;B6 put in timer
 dci loc7D3			;2A 7 D3 load DC0 with loc7d3 pointer
 li 019h  			;20 19 
 lr H'4', A 			;54
loc793:     
 lm   				;16 Get data from table, bump ptr up
 lr is, a   			;B
 lr a, s  ;4C
 sl 1   ;13
 com   ;18
 lr H'5', A ;55
loc799:      clr   ;70
 xs H'2'  ;E2
 bnz loc799  ;94 FD
 lr a, H'3'  ;43
 lr H'2', A ;52
 lr a, H'5'  ;45
 lr H'1', A ;51
 ds H'4'  ;34
 bnz loc793  ;94 F0
 di   ;1A
 li 020h  ;20 20
 ns H'0'  ;F0
 lr H'0', A ;50
 jmp Serial; 29 6 30
;
;
; Data tables
;
;

loc7AC:
 dfb 031h
 dfb 028h
 dfb 031h
 dfb 030h
 dfb 031h
 dfb 030h
 dfb 031h
 dfb 031h
 dfb 030h
 dfb 031h
 dfb 030h
 dfb 031h
BitRateTbl:      		; Timer values to set proper RS232 bit rate
 dfb 0A4h
 dfb 0CEh
 dfb 078h
 dfb 0CEh
 dfb 03Ch
 dfb 0CEh
 dfb 04Bh
 dfb 0AEh
 dfb 04Bh
 dfb 08Eh
 dfb 04Bh
 dfb 06Eh
 dfb 04Bh
 dfb 04Eh
 dfb 05Eh
 dfb 02Eh

; For RS232 this data gets moved to RAM during initialization
loc7C8:      
 dfb 0Dh
 dfb 02Fh
 dfb 020h
 dfb 02Eh
 dfb 03Ah
loc7CD:     
 dfb 020h
 dfb 020h
 dfb 041h
 dfb 04Dh
 dfb 050h
 dfb 04Dh
loc7D3:     
 dfb 039h			;9
 dfb 03Ah			;:
 dfb 020h			; <space>
 dfb 03Bh			;;
 dfb 03Ch			;<
 dfb 020h			; <space>
 dfb 03Dh			;= 
 dfb 03Eh			;>
 dfb 021h			;!
 dfb 03Fh			;?
 dfb 022h			;"
 dfb 036h			;6
 dfb 037h			;7
 dfb 022h			;"
 dfb 022h			;"
 dfb 029h			;)
 dfb 02Ah			;*
 dfb 023h			;#
 dfb 02Bh			;+
 dfb 02Ch			;,
 dfb 023h			;#
 dfb 02Dh			;-
 dfb 02Eh			;.
 dfb 024h			;$
 dfb 025h			;%
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 dfb 00h
 end
;The rs232 cpu gets data information from the clock cpu every 10ms. The
;rs232 cpu then converts the date from the Julian format into the 
;standard month and day format. It then reads the year from the dip switches
;and computes the year by adding 83. Next it corrects the month and day for
;leap year and the selected time zone.
;
;When the RTS is received by the cpu, it waits 1.00 seconds to allow time
;for the receiving computer to get ready. The rs232 cpu then determines the 
;bit rate, auto/normal mode, and the number of stop bits. 24 characters of
;data is then sent.
