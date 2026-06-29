# GC1000-Assembly-Code
The GC1000 was a clock kit sold by Heathkit.  There is alot of interest in this clock.  Mods have been made to the hardware, but not the software.  This repository is an incomplete disassembly of the clock binary which may allow code modifications.

Hello,

I am the GC1000 clockmaster.  I've got over 25 years of experience with this clock.  I've repaired or upgraded 100's of them.

Over the years many hardware improvements have been tried. The tone decoders have been tweaked and even replaced with digital
versons. 

Twenty years ago, I was interested in rewriting the program hard coded into the cpu.  I got a version of the ROM from the 
internet and proceeded to reverse engineer it.  I wrote a 2 pass disassembler to convert the binary code into readable 
assembler source.  The source "compiled" and produced exactly the same binary image as the the original binary file.  

Sometime later, I began to dig into the code and replace machine generated labels with human understandable ones.  For instance LOC4032 with RS232entry. This is a long and tedious task of looking at pin function and finding it in the code. There is an incredible amount
of sleuthing to be done to fully flesh out the code.

Recognizing that there are only a few people interested in this clock.  I've decided to publish my work to date.  I encourage other 
interested parties to continue the work and add it to my GIThub project. 

To what end?  Mostly to have fun.  However, if we can understand the code and have it in a modifiable form, we can.

1. Improve the decoding of the 100 and 1K Hz pulses.
2. Add features like: alternate display of time and date.  Set the clock time/date so it is useful immediately.

To get involved, you'll need:
1. The schematics for the clock.
2. The Heath description of operation.
3. An assembler for the F8.  (Google for free ones.)
4. A MOSTEK development cpu and eprom
5. An eprom programmer
6. An eprom eraser
7. A lot of time.

Best
The GC1000 Clockmaster
