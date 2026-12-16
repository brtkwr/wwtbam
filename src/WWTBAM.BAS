' ===========================================================================
'  WWTBAM.BAS  --  WHO WANTS TO BE A MILLIONAIRE
'  by Bharat Bikram Kunwar, KGOI (Kunwar Group Of Industries), 2002
'
'  RECONSTRUCTED SOURCE -- recovered by reverse engineering WWTBAM.EXE
'  (QuickBASIC 4.5, compiled standalone with BC /O /E -- the /E is
'  required by the ON ERROR handlers).
'
'  What is EXACT (recovered verbatim from the EXE data segment):
'    - the messages, menu items and dialogue (some display strings, such
'      as the padded banner and title$, are composed here rather than
'      copied; the Help screen's ASCII-art banner is not reproduced)
'    - both money ladders (stored as IEEE doubles in the literal pool)
'    - the 50:50 pair table (DATA: AB BA BC CB CD DC AD DA AC CA BD DB)
'    - the title-animation letter DATA block
'    - the PLAY music notes (re-timed against the captured intro audio)
'    - the SHELL "REN ..." file-masking scheme
'    - the registry code "WWTBAM_KGOI_BBK_"
'    - file names: ql1-3.BBK, help.BBK, hsl.BBK, f1-5.fnt, p1.bmp, a*.exe
'  What is RECONSTRUCTED (control flow, variable names, exact coordinates
'  were not recoverable from the compiled binary; the original runs in EGA
'  SCREEN 9 (640x350, 25 rows of 8x14 text), and the rows, columns, colours
'  and box coordinates below are measured off the DOSBox captures in
'  docs/screenshots/; screens with no capture follow the same style):
'    - procedure structure, variable names, loop bounds, screen coordinates
' ===========================================================================

DECLARE SUB Lozenge (x1%, y1%, x2%, y2%, ins%, clr%, fill%)
DECLARE SUB LozengePair (x1%, y1%, x2%, y2%, ins%, clr%, fill%, wl%, wr%)
DECLARE SUB CenterText (row%, txt$, clr%)
DECLARE SUB Frame ()
DECLARE SUB Banner (clr%)
DECLARE SUB DrawBoard ()
DECLARE SUB DrawLifelines ()
DECLARE SUB ShowQuestion ()
DECLARE SUB FiftyFifty ()
DECLARE SUB PhoneAFriend ()
DECLARE SUB AudienceVote ()
DECLARE SUB UnmaskFiles ()
DECLARE SUB MaskFiles ()
DECLARE SUB Delay (s!)
DECLARE SUB WaitMark (t0!, m!)
DECLARE FUNCTION Money$ (amt#)

DIM SHARED qln$(2)                   ' two question lines
DIM SHARED opt$(4)                   ' options A-D
DIM SHARED ans$                      ' correct answer text
DIM SHARED ansL%                     ' correct answer letter 1-4
DIM SHARED gone1%, gone2%            ' options removed by 50:50
DIM SHARED qno%                      ' current question number 1-15
DIM SHARED won#                      ' amount won so far
DIM SHARED ladder#(15)               ' money ladder
DIM SHARED curr$                     ' "Rs." / "$" / "points"
DIM SHARED country%                  ' 1 = Eastern, 2 = Western
DIM SHARED age%                      ' 1 = Above 14, 2 = 14 and below
DIM SHARED paf%, ff%, av%            ' lifelines used flags
DIM SHARED registered%
DIM SHARED plr$                      ' player name
DIM SHARED introskip%                ' set when ESC pressed during the intro

' ===========================================================================
'                                   START
' ===========================================================================
RANDOMIZE TIMER
country% = 1: age% = 1: curr$ = "Rs."

' --- registration state lives in help.BBK ---------------------------------
' help.BBK holds the help-topic lines followed by a flag line:
'   "011001011100" = registered, "100111110001" = unregistered
' (verified by toggling the flag and observing the "Unregistered" banner).
registered% = 0
helpok% = 1
ON ERROR GOTO NoHelpFile
OPEN "help.BBK" FOR INPUT AS #1
DO WHILE NOT EOF(1)
  LINE INPUT #1, rg$
  IF rg$ = "011001011100" THEN registered% = 1
LOOP
CLOSE #1
SeenHelpFile:
ON ERROR GOTO 0
' No help.BBK yet (first run): write the help topics and the unregistered
' flag.  These are the EXE's own literals, stored right after "help.BBK"
' and before both flags.
IF helpok% = 0 THEN
  OPEN "help.BBK" FOR OUTPUT AS #1
  PRINT #1, "1-About the programmer "
  PRINT #1, "2-About the game"
  PRINT #1, "3-Controls"
  PRINT #1, "4-System requirements"
  PRINT #1, "5-Support information"
  PRINT #1, "6-Back"
  PRINT #1, "7-Register"
  PRINT #1, "100111110001"                ' the "unregistered" flag
  CLOSE #1
END IF

' --- make sure the question banks exist and hold enough questions ---------
FOR f% = 1 TO 3
  n% = 0
  ON ERROR GOTO BadQFile
  OPEN "ql" + LTRIM$(STR$(f%)) + ".BBK" FOR INPUT AS #1
  DO WHILE NOT EOF(1)
    LINE INPUT #1, t$
    n% = n% + 1
  LOOP
  CLOSE #1
  ON ERROR GOTO 0
  IF n% = 0 THEN
    SCREEN 0: CLS
    PRINT "The question file #"; f%; " is empty or does not exist !!!"
    PRINT "Please add questions from the question adder on the option"
    PRINT "menu or please visit http://kunwar.funurl.com !!!"
    END
  ELSEIF n% \ 7 < 5 THEN
    SCREEN 0: CLS
    PRINT "  There is no enough questions to play the game in the file !!!"
    PRINT "Please add questions from the question adder on the option menu or"
    PRINT "please visit http://kunwar.funurl.com !!!"
    END
  END IF
NEXT f%

' ===========================================================================
'                              TITLE SCREEN
' ===========================================================================
' The intro sequence, reconstructed stage by stage from a frame-by-frame
' DOSBox capture of the original EXE.  The stage boundaries and the note
' schedule are transcribed from a DOSBox Staging recording of the EXE
' (docs/intro-theme.wav, pitch-tracked note by note), so
' the animation is paced against the wall clock to land on the music
' (it is the show's "lights down" theme).  Default tempo (T120, a crotchet
' is 0.5 s) and octave 3 (o3 D = 587 Hz, as measured; "L4 o3 D." is an
' EXE literal):
'    0.0- 3.0  rings    D. C(L7) C...(L2)
'    3.0- 7.0  spokes   D E- D. C(L7) C...(L2)
'    7.1-13.9  letters  D E- C. D. E- C D E- F G..
'   14.0-15.9  hold     C... (L2)
'   15.9-21.7  credits  C. D. E- C D E- F G..
Title:
SCREEN 9: COLOR 15, 0: CLS
IF registered% = 0 THEN Banner 15                ' white on the intro
introskip% = 0                                 ' ESC at any point skips ahead
t0! = TIMER

' --- stage 1: the spotlight rings, built from concentric ellipses ---------
' (the original visibly draws dozens of CIRCLEs, not PAINT fills -- the
'  moire banding of the individual ellipses shows on screen).  Centre
'  (300,170), SCREEN 9's default aspect; radii measured off
'  docs/screenshots/01a-intro-rings.png and 01-title-animation.png.
PLAY "MB L4 o3 D. L7 C L2 C..."
CIRCLE (300, 170), 210, 9                      ' outer rim, thin
CIRCLE (300, 170), 190, 9                      ' inner rim of outer ring
FOR r% = 130 TO 188 STEP 2                     ' the wide dark-blue band
  CIRCLE (300, 170), r%, 1
NEXT r%
FOR r% = 190 TO 210                            ' thicken the rim light blue
  CIRCLE (300, 170), r%, 9
NEXT r%
FOR r% = 110 TO 130                            ' the magenta ring (attr 5)
  CIRCLE (300, 170), r%, 5
NEXT r%
WaitMark t0!, 3.03
IF introskip% THEN GOTO SkipIntro

' --- stage 2: the fan of white spokes sweeping round the hub --------------
PLAY "MB L4 D E- D. L7 C L2 C..."
k% = 0
FOR a! = 1.5708 TO 7.85 STEP .31
  LINE (300, 170)-(300 + 109 * COS(a!), 170 + 79 * SIN(a!)), 15
  k% = k% + 1: WaitMark t0!, 3.03 + k% * .19   ' paced off t0!, so the 55 ms TIMER tick cannot pile up
  IF introskip% THEN EXIT FOR
NEXT a!
WaitMark t0!, 7.05
IF introskip% THEN GOTO SkipIntro

' --- stage 3: the title fills in from the centre outwards -----------------
' The seed letter (the E of "BE", position 15 of 29) is printed first, then
' the letters appear alternately right/left of it:  16,14,17,13,18,12 ...
' 29,1.  That order is exactly the scrambled DATA block recovered from the
' EXE:  " ","B","A"," "," ","O","M","T","I"," ","L","S","L","T","I","N",
'        "O","A","N","W","A"," ","I","O","R","H","E","W"
' so each READ letter goes straight to its slot of "WHO WANTS TO BE A
' MILLIONAIRE" on row 13.
col% = 24                                      ' the E of "BE" lands on the hub, col 38
PLAY "MB L4 D E- C. D. E- C D E- F L2 G.."
COLOR 13: LOCATE 13, col% + 14: PRINT "E"
RESTORE TitleLetters
FOR i% = 1 TO 28
  READ l$
  IF i% MOD 2 = 1 THEN p% = 15 + (i% + 1) \ 2 ELSE p% = 15 - i% \ 2
  COLOR 13: LOCATE 13, col% + p% - 1: PRINT l$
  WaitMark t0!, 7.05 + i% * .23
  IF introskip% THEN EXIT FOR
NEXT i%
WaitMark t0!, 13.98
IF introskip% THEN GOTO SkipIntro
PLAY "MB L2 C..."                              ' the logo-complete hold note
WaitMark t0!, 15.6
IF introskip% THEN GOTO SkipIntro

' --- stage 4: flood dark blue, then the lavender credits card -------------
' The floods are PALETTE tricks on attribute 0, using EGA palette values:
' 1 is the deep blue, 15 the lavender (170,170,255) of
' docs/screenshots/01c-intro-credits.png -- not one of the 16 default
' colours -- and the credits text (colour 1) sits on it with no black
' character-cell boxes.
CLS
PALETTE 0, 1                                   ' deep blue wash
WaitMark t0!, 15.9
PALETTE 0, 15                                  ' lavender
PLAY "MB L4 C. D. E- C D E- F L2 G.."
COLOR 1
LOCATE 12, 28: PRINT "BY BHARAT BIKRAM KUNWAR"
LOCATE 13, 27: PRINT STRING$(25, 205)
LOCATE 15, 28: PRINT "bharatkunwar@hotmail.com"
LOCATE 16, 28: PRINT "http://kunwar.funurl.com"
WaitMark t0!, 21.7
SkipIntro:
PALETTE                                        ' back to the default colours
' ...and straight on to the menu, no key needed

' ===========================================================================
'                                MAIN MENU
' ===========================================================================
Menu:
' layout measured off docs/screenshots/02-main-menu.png
SCREEN 9: COLOR 14, 0: CLS
Frame
IF registered% = 0 THEN Banner 14
sel% = 1
DO
  Lozenge 80, 60, 545, 100, 25, 14, 0: CenterText 6, "MENU", 14
  Lozenge 116, 130, 509, 160, 14, 14, -(sel% = 1): CenterText 11, "Play", 14
  Lozenge 116, 190, 509, 220, 14, 14, -(sel% = 2): CenterText 15, "Option", 14
  Lozenge 116, 250, 509, 280, 14, 14, -(sel% = 3): CenterText 19, "Quit", 14
  COLOR 14: LOCATE 22, 19: PRINT "Press <H> for help and support informations.";
  DO: k$ = INKEY$: LOOP WHILE k$ = ""
  SELECT CASE UCASE$(k$)
    CASE CHR$(0) + "H": sel% = sel% - 1: IF sel% < 1 THEN sel% = 3
    CASE CHR$(0) + "P": sel% = sel% + 1: IF sel% > 3 THEN sel% = 1
    CASE "H": GOSUB HelpMenu: GOTO Menu
    CASE CHR$(13)
      SELECT CASE sel%
        CASE 1: GOTO PlayGame
        CASE 2: GOSUB OptionMenu: GOTO Menu
        CASE 3: END
      END SELECT
  END SELECT
LOOP

' ===========================================================================
'                               OPTION MENU
' ===========================================================================
OptionMenu:
' no capture of this screen: same style as the main menu
SCREEN 9: COLOR 14, 0: CLS
Frame
IF registered% = 0 THEN Banner 14
DO: LOOP WHILE INKEY$ <> ""          ' flush the ENTER that opened this menu
osel% = 1
DO
  Lozenge 80, 60, 545, 100, 25, 14, 0: CenterText 6, "OPTION", 14
  Lozenge 116, 115, 509, 145, 14, 14, -(osel% = 1): CenterText 10, "Country", 14
  Lozenge 116, 165, 509, 195, 14, 14, -(osel% = 2): CenterText 13, "Player's Age", 14
  Lozenge 116, 215, 509, 245, 14, 14, -(osel% = 3): CenterText 17, "Questions", 14
  Lozenge 116, 260, 509, 290, 14, 14, -(osel% = 4): CenterText 20, "DONE", 14
  DO: k$ = INKEY$: LOOP WHILE k$ = ""
  SELECT CASE k$
    CASE CHR$(0) + "H": osel% = osel% - 1: IF osel% < 1 THEN osel% = 4
    CASE CHR$(0) + "P": osel% = osel% + 1: IF osel% > 4 THEN osel% = 1
    CASE CHR$(13)
      SELECT CASE osel%
        CASE 1: GOSUB CountryMenu
        CASE 2: GOSUB AgeMenu
        CASE 3: GOSUB QuestionMaker
        CASE 4: RETURN
      END SELECT
      COLOR 14, 0: CLS
      Frame
      IF registered% = 0 THEN Banner 14
  END SELECT
LOOP

CountryMenu:
COLOR 14, 0: CLS
Frame
IF registered% = 0 THEN Banner 14
DO: LOOP WHILE INKEY$ <> ""          ' flush the ENTER that opened this menu
CenterText 6, "COUNTRY", 14
CenterText 22, "Press <RIGHT> or <LEFT> key to select option....", 14
DO
  LozengePair 60, 163, 300, 191, 25, 14, -(country% = 1), 30, 329: COLOR 14: LOCATE 13, 20: PRINT "Eastern"
  LozengePair 330, 163, 570, 191, 25, 14, -(country% = 2), 301, 605: COLOR 14: LOCATE 13, 54: PRINT "Western"
  DO: k$ = INKEY$: LOOP WHILE k$ = ""
  SELECT CASE k$
    CASE CHR$(0) + "M": country% = 2
    CASE CHR$(0) + "K": country% = 1
    CASE CHR$(13): EXIT DO
  END SELECT
LOOP
IF age% = 2 THEN curr$ = "points" ELSE IF country% = 1 THEN curr$ = "Rs." ELSE curr$ = "$"
RETURN

AgeMenu:
COLOR 14, 0: CLS
Frame
IF registered% = 0 THEN Banner 14
DO: LOOP WHILE INKEY$ <> ""          ' flush the ENTER that opened this menu
CenterText 6, "PLAYER'S AGE", 14
CenterText 22, "Press <RIGHT> or <LEFT> key to select option....", 14
DO
  LozengePair 60, 163, 300, 191, 25, 14, -(age% = 1), 30, 329: COLOR 14: LOCATE 13, 18: PRINT "  Above 14"
  LozengePair 330, 163, 570, 191, 25, 14, -(age% = 2), 301, 605: COLOR 14: LOCATE 13, 51: PRINT "14 and below"
  DO: k$ = INKEY$: LOOP WHILE k$ = ""
  SELECT CASE k$
    CASE CHR$(0) + "M": age% = 2
    CASE CHR$(0) + "K": age% = 1
    CASE CHR$(13): EXIT DO
  END SELECT
LOOP
IF age% = 2 THEN curr$ = "points" ELSE IF country% = 1 THEN curr$ = "Rs." ELSE curr$ = "$"
RETURN

' --- the question adder is a separate masked program, qm.exe ----------------
QuestionMaker:
IF registered% = 0 THEN
  COLOR 14, 0: CLS
  CenterText 11, "This feature is unavailable in the unregistered version !!!", 12
  CenterText 13, "To register, please visit http://kunwar.funurl.com !!!", 12
  DO: k$ = INKEY$: LOOP WHILE k$ = ""
ELSE
  SHELL "REN qm.BBK qm.exe"
  SHELL "qm.exe"
  SHELL "REN qm.exe qm.BBK"
END IF
RETURN

' ===========================================================================
'                                GAME PLAY
' ===========================================================================
PlayGame:
' fill the ladder for the chosen country / age
RESTORE EasternLadder
IF country% = 2 OR age% = 2 THEN RESTORE WesternLadder
' READ into a double goes through QB45's imprecise decimal parser (10000
' arrives as 9999.999...); rounding through a single snaps each value back
' to the exact integer, matching the exact doubles in the original's
' literal pool.
FOR i% = 1 TO 15: READ v!: ladder#(i%) = v!: NEXT i%

' --- loading screen --------------------------------------------------------
' layout measured off docs/screenshots/03-loading.png (no grey frame here)
SCREEN 9: COLOR 14, 0: CLS
IF registered% = 0 THEN Banner 14
' two nested boxes round the title, each with doubled 2-pixel sides
LINE (170, 33)-(438, 63), 13, B: LINE (171, 33)-(437, 63), 13, B
LINE (173, 35)-(435, 61), 13, B: LINE (174, 35)-(434, 61), 13, B
COLOR 9: LOCATE 4, 23: PRINT "Who wants to be a millionaire !!"
COLOR 3: LOCATE 8, 14: PRINT "Loading....."
LINE (104, 117)-(503, 117), 4: LINE (104, 119)-(503, 119), 4
FOR p% = 0 TO 100 STEP 5
  IF p% THEN LINE (104, 140)-(104 + p% * 4.07, 153), 2, BF
  COLOR 14: LOCATE 12, 14: PRINT p%; "%"
  Delay .13
NEXT p%
COLOR 2
IF registered% = 0 THEN
  LOCATE 19, 1: PRINT "Random question and option feature is not available in the uregistered version !";
  LOCATE 20, 16: PRINT "So, please register it to get this feature !!!"
END IF
LOCATE 22, 26: PRINT "Kunwar's Automated Loader"
LOCATE 23, 29: PRINT "Copyright(c) 2002"
COLOR 5: LOCATE 15, 24: PRINT "Press any key to continue...."
DO: k$ = INKEY$: LOOP WHILE k$ = ""

won# = 0: paf% = 0: ff% = 0: av% = 0
' one flag per question per bank, cleared at the start of every game (REDIM
' re-allocates and zeroes it; a static DIM would keep the flags from the
' last game and eventually spin forever looking for an unused question)
REDIM used%(1 TO 3, 1 TO 500)

FOR qno% = 1 TO 15
  ' question level: 1-5 easy, 6-10 medium, 11-15 hard
  lvl% = (qno% - 1) \ 5 + 1
  f$ = "ql" + LTRIM$(STR$(lvl%)) + ".BBK"

  ' count the questions in the bank
  n% = 0
  OPEN f$ FOR INPUT AS #1
  DO WHILE NOT EOF(1): LINE INPUT #1, t$: n% = n% + 1: LOOP
  CLOSE #1
  n% = n% \ 7
  IF n% > 500 THEN n% = 500

  ' registered version picks a random unused question, unregistered
  ' version just walks the file in order.  The original starts the walk at
  ' the SECOND record of each bank: docs/screenshots/04-question.png and
  ' 05-correct-answer.png show the wall question (record 2 of ql1) as
  ' question 1, and 06-audience-vote.png shows record 3 as question 2.
  IF registered% = 1 THEN
    DO: pick% = INT(RND * n%) + 1: LOOP WHILE used%(lvl%, pick%)
    used%(lvl%, pick%) = 1
  ELSE
    pick% = ((qno% - 1) MOD 5 + 1) MOD n% + 1
  END IF

  ' read the picked question: 7 lines each --
  '   question line 1 / question line 2 / option 1-4 / correct answer
  OPEN f$ FOR INPUT AS #1
  FOR s% = 1 TO (pick% - 1) * 7: LINE INPUT #1, t$: NEXT s%
  LINE INPUT #1, qln$(1)
  LINE INPUT #1, qln$(2)
  FOR o% = 1 TO 4: LINE INPUT #1, opt$(o%): NEXT o%
  LINE INPUT #1, ans$
  CLOSE #1
  ansL% = 0
  FOR o% = 1 TO 4
    IF opt$(o%) = ans$ THEN ansL% = o%
  NEXT o%

  gone1% = 0: gone2% = 0
  DrawBoard

AskAgain:
  DO: k$ = INKEY$: LOOP WHILE k$ = ""
  SELECT CASE UCASE$(k$)
    CASE "A", "B", "C", "D"
      pickL% = ASC(UCASE$(k$)) - 64
      IF pickL% = gone1% OR pickL% = gone2% THEN GOTO AskAgain
      GOSUB Answer
      IF right% = 0 THEN GOTO Lost
    CASE "1": PhoneAFriend: DrawBoard: GOTO AskAgain
    CASE "2": FiftyFifty: DrawBoard: GOTO AskAgain
    CASE "3": AudienceVote: DrawBoard: GOTO AskAgain
    CASE CHR$(27)
      CenterText 10, "Are you sure you want to quit (Y/N) ?", 12
      DO: q$ = UCASE$(INKEY$): LOOP UNTIL q$ = "Y" OR q$ = "N"
      IF q$ = "Y" THEN
        ' the message area is rows 8-13, between the lifelines and the strap
        LINE (31, 98)-(604, 195), 0, BF
        COLOR 15: LOCATE 10, 28: PRINT "You have won " + curr$ + Money$(won#) + " !"
        CenterText 13, "Press any key to quit....", 15
        DO: k$ = INKEY$: LOOP WHILE k$ = ""
        GOSUB HiScore
        GOTO Menu
      END IF
      DrawBoard: GOTO AskAgain
    CASE ELSE
      GOTO AskAgain
  END SELECT
NEXT qno%
GOTO Winner

' --- judge an answer --------------------------------------------------------
Answer:
' light the chosen lozenge green
GOSUB PaintPick
right% = 0
IF pickL% = ansL% THEN
  right% = 1
  won# = ladder#(qno%)
  ' rows, columns and white text as in docs/screenshots/05-correct-answer.png
  CenterText 8, "Yeah ! You are right !", 15
  COLOR 15: LOCATE 10, 28: PRINT "You have won " + curr$ + Money$(won#) + " !"
  PLAY "MB L2 G.."
  COLOR 15: LOCATE 13, 25: PRINT "Press <ENTER> to continue....."
  DO: k$ = INKEY$: LOOP UNTIL k$ = CHR$(13)
ELSE
  CenterText 8, "Oh no ! You made it wrong !", 15
  CenterText 10, "Better luck next time !", 15
  PLAY "MB o3 L4 e-"
END IF
RETURN

Lost:
' fell back to last milestone (after q5 / q10)
IF qno% > 10 THEN
  won# = ladder#(10)
ELSEIF qno% > 5 THEN
  won# = ladder#(5)
ELSE
  won# = 0
END IF
COLOR 15: LOCATE 12, 28: PRINT "You have won " + curr$ + Money$(won#) + " !"
CenterText 13, "Press any key to quit....", 15
DO: k$ = INKEY$: LOOP WHILE k$ = ""
GOSUB HiScore
GOTO Menu

' --- the millionaire screen -------------------------------------------------
Winner:
COLOR 14, 0: CLS
FOR i% = 1 TO 18
  CIRCLE (300, 170), i% * 11, i% MOD 15 + 1
  PLAY "MB L7 C"
NEXT i%
CenterText 12, "You are a winner !!!", 14
CenterText 14, "You have won " + curr$ + Money$(won#) + " !", 11
PLAY "MB L4 o3 D. L7 C l2 C... l4 D o3 L4 e- l4 C. D. E- F L2 G.. >C"
CenterText 17, "Press any key to quit....", 13
DO: k$ = INKEY$: LOOP WHILE k$ = ""
GOSUB HiScore
GOTO Menu

PaintPick:
SELECT CASE pickL%
  CASE 1: LozengePair 55, 255, 300, 280, 25, 14, 1, 30, 319
  CASE 2: LozengePair 320, 255, 575, 280, 25, 14, 1, 301, 605
  CASE 3: LozengePair 55, 285, 300, 310, 25, 14, 1, 30, 319
  CASE 4: LozengePair 320, 285, 575, 310, 25, 14, 1, 301, 605
END SELECT
RETURN

' ===========================================================================
'                               HISCORES
' ===========================================================================
HiScore:
' no capture of this screen; laid out for SCREEN 9's 25 rows
SCREEN 9: COLOR 14, 0: CLS
IF registered% = 0 THEN Banner 14
COLOR 11: LOCATE 10, 15: PRINT "Enter your name ? (Max : 8 letters !!!)"
LOCATE 12, 15: LINE INPUT plr$
IF plr$ = "" THEN plr$ = "---"
plr$ = LEFT$(plr$, 8)
p$ = "No": IF paf% THEN p$ = "Yes"
f$ = "No": IF ff% THEN f$ = "Yes"
a$ = "No": IF av% THEN a$ = "Yes"
OPEN "hsl.BBK" FOR APPEND AS #1
PRINT #1, plr$; ","; Money$(won#); ","; DATE$; ","; TIME$; ","; p$; ","; f$; ","; a$
CLOSE #1

CLS
CenterText 2, "Hiscore List", 14
COLOR 11
LOCATE 4, 3: PRINT "Name";
LOCATE 4, 14: PRINT "Score won";
LOCATE 4, 30: PRINT "Date";
LOCATE 4, 42: PRINT "Time";
LOCATE 4, 53: PRINT "PAF used";
LOCATE 4, 63: PRINT "50:50 used";
LOCATE 4, 75: PRINT "AV used"
row% = 6
OPEN "hsl.BBK" FOR INPUT AS #1
DO WHILE NOT EOF(1) AND row% < 18
  INPUT #1, n$, s$, d$, t$, p$, f$, a$
  COLOR 7
  LOCATE row%, 3: PRINT n$;
  LOCATE row%, 14: PRINT s$;
  LOCATE row%, 30: PRINT d$;
  LOCATE row%, 42: PRINT t$;
  LOCATE row%, 53: PRINT p$;
  LOCATE row%, 63: PRINT f$;
  LOCATE row%, 75: PRINT a$
  row% = row% + 1
LOOP
CLOSE #1
COLOR 13
LOCATE 19, 3: PRINT "<Name>      = Name of the player"
LOCATE 20, 3: PRINT "<Score won> = The score earned by the player (in Rs. or $ or points)"
LOCATE 21, 3: PRINT "<Date>      = Date of play"
LOCATE 22, 3: PRINT "<Time>      = Time of play"
LOCATE 23, 3: PRINT "<PAF>       = Phone a friend life line"
LOCATE 24, 3: PRINT "<5050>      = 50:50 life line"
LOCATE 25, 3: PRINT "<AV>"; SPC(8); "= Audience vote life line";  ' split this way in the EXE
DO: k$ = INKEY$: LOOP WHILE k$ = ""
RETURN

' ===========================================================================
'                              HELP / SUPPORT
' ===========================================================================
HelpMenu:
' layout measured off docs/screenshots/07-help-and-support.png: cyan on a
' blue background, everything from column 3.  The banner lines are the
' EXE's own 76-character literals (lines 4 and 5 are stored with their
' runs of spaces compressed, which SPACE$ restores).
SCREEN 9: COLOR 11, 1: CLS
LOCATE 2, 3: PRINT " |   | /--- |    /---\       |    /---\ |   | /---\ /---\ /---\ /---\ ----- "
LOCATE 3, 3: PRINT " |   | |    |    |   |    /---    |     |   | |   | |   | |   | |   |   |   "
LOCATE 4, 3: PRINT " |---| |--- |    |___/    \__     \___  |   | |___/ |___/ |   | |___/   |   "
LOCATE 5, 3: PRINT " |   | |    |    |"; SPACE$(8); "\___"; SPACE$(8); "\ |   | |     |     |   | | \     |   "
LOCATE 6, 3: PRINT " |   | |___ |___ |"; SPACE$(12); "|    ___/ \___/ |     |     \___/ |   \   |   "
LOCATE 7, 4: PRINT STRING$(74, "=")
IF registered% = 0 THEN COLOR 14: LOCATE 9, 3: PRINT "Unregistered Version !!!"
COLOR 11: LOCATE 11, 3: PRINT "Help Topics:"
' the topic lines are read from help.BBK (everything but the flag line),
' which is how "7-Register" disappears once the program is registered
row% = 13
ON ERROR GOTO NoHelpTopics
OPEN "help.BBK" FOR INPUT AS #1
DO WHILE NOT EOF(1) AND row% < 25
  LINE INPUT #1, t$
  IF t$ <> "100111110001" AND t$ <> "011001011100" AND RTRIM$(t$) <> "" THEN
    LOCATE row%, 3: PRINT RTRIM$(t$): row% = row% + 1
  END IF
LOOP
CLOSE #1
HelpTopicsDone:
ON ERROR GOTO 0
' The EXE also holds "Press the indicated numeric value of the topic.",
' but the capture shows nothing below the topics, so it is not printed.
DO
  k$ = INKEY$
  SELECT CASE k$
    CASE "1": CALL UnmaskFiles: SHELL "a1.exe": CALL MaskFiles: GOTO HelpMenu
    CASE "2": CALL UnmaskFiles: SHELL "a2.exe": CALL MaskFiles: GOTO HelpMenu
    CASE "3": CALL UnmaskFiles: SHELL "a5.exe": CALL MaskFiles: GOTO HelpMenu
    CASE "4": CALL UnmaskFiles: SHELL "a4.exe": CALL MaskFiles: GOTO HelpMenu
    CASE "5"
      IF registered% = 1 THEN
        CALL UnmaskFiles: SHELL "a31.exe": CALL MaskFiles
      ELSE
        CALL UnmaskFiles: SHELL "a32.exe": CALL MaskFiles
      END IF
      GOTO HelpMenu
    CASE "6": RETURN
    CASE "7": IF registered% = 0 THEN GOSUB Register: GOTO HelpMenu
  END SELECT
LOOP

' ===========================================================================
'                              REGISTRATION
' ===========================================================================
Register:
' layout of docs/screenshots/08-registration-success.png: cyan on blue,
' printed line after line from the top-left, no banner
SCREEN 9: COLOR 11, 1: CLS
LINE INPUT "Enter the registry code : "; code$
' The real check (recovered from the EXE at 0xBB1D / 0xBB86): the code must
' start with the prefix AND the three characters after it must read 999 --
' the EXE stores the 999 as an IEEE single, so the comparison is done in
' single precision.  That matters: QB45's VAL("999") actually returns the
' double 998.9999999999997, which only equals 999 after rounding to single.
' The intended code is therefore  WWTBAM_KGOI_BBK_999  (anything typed after
' the 999 is ignored, so WWTBAM_KGOI_BBK_999xyz is accepted too).
v! = VAL(MID$(code$, 17, 3))
IF INSTR(code$, "WWTBAM_KGOI_BBK_") <> 1 OR v! <> 999 THEN
  PRINT "Your registry code is incorrect. Wan't to try registry again ? (y/n)"
  DO: q$ = LCASE$(INKEY$): LOOP UNTIL q$ = "y" OR q$ = "n"
  IF q$ = "y" THEN GOTO Register
  RETURN
END IF
PRINT "Your registry code is correct."
PRINT "Please enter your adminstrator password so that some security will"
PRINT "be applied within the program";
LINE INPUT pw$
PRINT "Registering";
FOR i% = 1 TO 12: PRINT "."; : Delay .25: NEXT i%
PRINT
' rewrite help.BBK as registered: the same topic literals the first run
' writes, minus "7-Register", then the "registered" flag.  Where the
' original stores pw$ was not recovered, so it is not written anywhere.
OPEN "help.BBK" FOR OUTPUT AS #1
PRINT #1, "1-About the programmer "
PRINT #1, "2-About the game"
PRINT #1, "3-Controls"
PRINT #1, "4-System requirements"
PRINT #1, "5-Support information"
PRINT #1, "6-Back"
PRINT #1, "011001011100"                  ' the "registered" flag
CLOSE #1
registered% = 1
PRINT "You have registered your software successfully !!!"
PRINT "You have to restart the program in order to get the best results."
PRINT "So the program is restarting in 5 seconds."
PRINT "Press <ENTER> to start....";
DO: k$ = INKEY$: LOOP UNTIL k$ = CHR$(13)
CLS
FOR i% = 1 TO 5
  CenterText 12, LTRIM$(STR$(i%)) + "...", 11
  Delay .65
NEXT i%
CenterText 14, "Restarting......", 11
RUN

' ===========================================================================
'                            ERROR HANDLERS
' ===========================================================================
NoHelpFile:
helpok% = 0
RESUME SeenHelpFile

NoHelpTopics:
RESUME HelpTopicsDone

BadQFile:
SCREEN 0: CLS
PRINT "The question file #"; f%; " is empty or does not exist !!!"
PRINT "Please add questions from the question adder on the option"
PRINT "menu or please visit http://kunwar.funurl.com !!!"
END

' ===========================================================================
'                              DATA BLOCKS
' ===========================================================================
' ------------------------------- money ladders ----------------------------
' Recovered verbatim from the EXE literal pool (IEEE doubles at 0x1E92A+).
' The Eastern ladder is the Kaun Banega Crorepati ladder, top prize 1 crore.
EasternLadder:
DATA 1000,2000,3000,5000,10000,20000,40000,80000,160000,320000
DATA 625000,1250000,2500000,5000000,10000000

WesternLadder:
DATA 100,200,300,500,1000,2000,4000,8000,16000,32000
DATA 62500,125000,250000,500000,1000000

' ------------------------ title animation letters --------------------------
' Recovered verbatim (the scrambled fly-in order of the title letters):
TitleLetters:
DATA " ","B","A"," "," ","O","M","T","I"," ","L","S","L","T","I","N","O","A","N","W","A"," ","I","O","R","H","E","W"

' ------------------------------ 50:50 pairs --------------------------------
' Recovered verbatim: the two options left standing after 50:50
FiftyPairs:
DATA AB,BA,BC,CB,CD,DC,AD,DA,AC,CA,BD,DB

' ===========================================================================
'                                  SUBS
' ===========================================================================
SUB AudienceVote
  IF av% THEN
    CenterText 8, "Your audience vote life line is already used.", 12
    Delay 1.2
    EXIT SUB
  END IF
  av% = 1
  DrawLifelines                                ' lights the icon green
  ' row 8, column 15, white: docs/screenshots/06-audience-vote.png
  COLOR 15: LOCATE 8, 15: PRINT "Audiences will be given 10 seconds to give vote !!!"
  CenterText 10, "And the time starts....", 15
  Delay .8
  CenterText 12, "NOW !!!", 14
  FOR t% = 10 TO 1 STEP -1
    LINE (31, 98)-(604, 181), 0, BF            ' clear rows 8-13
    CenterText 10, LTRIM$(STR$(t%)), 14
    Delay .8
  NEXT t%
  ' cook the vote: correct answer gets the biggest slice
  ' (51-84 % keeps it above whatever is left for any single wrong option,
  ' and the last wrong option still standing takes the remainder so the
  ' bars always add up to 100)
  DIM v%(4)
  v%(ansL%) = 51 + INT(RND * 34)
  left% = 100 - v%(ansL%)
  last% = 0
  FOR o% = 1 TO 4
    IF o% <> ansL% AND o% <> gone1% AND o% <> gone2% THEN last% = o%
  NEXT o%
  FOR o% = 1 TO 4
    IF o% <> ansL% THEN
      IF o% = gone1% OR o% = gone2% THEN
        v%(o%) = 0
      ELSEIF o% = last% THEN
        v%(o%) = left%: left% = 0
      ELSE
        v%(o%) = INT(RND * left%): left% = left% - v%(o%)
      END IF
    END IF
  NEXT o%
  IF last% = 0 THEN v%(ansL%) = 100
  ' draw the result chart in the message area (rows 7-14), leaving the
  ' lifeline icons above and the straps below untouched
  LINE (31, 84)-(604, 195), 0, BF
  FOR o% = 1 TO 4
    x% = 195 + (o% - 1) * 60
    IF v%(o%) THEN LINE (x%, 164)-(x% + 30, 164 - v%(o%) * .75), 11, BF
    COLOR 14: LOCATE 13, x% \ 8 + 1: PRINT CHR$(64 + o%); ":"; LTRIM$(STR$(v%(o%))); "%"
  NEXT o%
  ' the caller redraws the board (CLS), so hold the chart until a key
  CenterText 14, "Press any key to continue....", 15
  DO: k$ = INKEY$: LOOP WHILE k$ = ""
END SUB

' Banner across the top row (24 characters, as the EXE stores it).
SUB Banner (clr%)
  COLOR clr%: LOCATE 1, 27: PRINT "Unregistered Version !!!";
END SUB

' Centre text on column 38 (x = 300, the board's middle).
SUB CenterText (row%, txt$, clr%)
  c% = 38 - LEN(txt$) \ 2
  IF c% < 1 THEN c% = 1
  COLOR clr%
  LOCATE row%, c%
  PRINT txt$;
END SUB

SUB DrawBoard
  COLOR 14, 0: CLS
  Frame
  IF registered% = 0 THEN Banner 14
  DrawLifelines
  ShowQuestion
END SUB

' The three lifeline icons, measured off docs/screenshots/04-question.png:
' yellow ellipses (radius 25, SCREEN 9's default aspect) at x 202/299/402,
' filled green once used, with yellow labels 1-3 on row 6.
SUB DrawLifelines
  ' 1 - phone a friend: a white receiver
  CIRCLE (202, 50), 25, 14
  IF paf% THEN PAINT (202, 35), 2, 14
  FOR r% = 6 TO 10
    CIRCLE (202, 51), r%, 15, .9, 5.4
  NEXT r%
  ' 2 - 50:50
  CIRCLE (299, 50), 25, 14
  IF ff% THEN PAINT (299, 36), 2, 14
  COLOR 14: LOCATE 4, 36: PRINT "50:50";
  ' 3 - audience vote: four outlined bars
  CIRCLE (402, 50), 25, 14
  IF av% THEN PAINT (385, 40), 2, 14
  LINE (390, 50)-(395, 61), 14, B: LINE (395, 41)-(400, 61), 14, B
  LINE (402, 35)-(407, 61), 14, B: LINE (407, 55)-(411, 61), 14, B
  COLOR 14
  LOCATE 6, 26: PRINT "1";
  LOCATE 6, 38: PRINT "2";
  LOCATE 6, 51: PRINT "3";
END SUB

SUB FiftyFifty
  IF ff% THEN
    CenterText 8, "Your 50:50 life line is already used.", 12
    Delay 1.2
    EXIT SUB
  END IF
  ff% = 1
  DrawLifelines                                ' lights the icon green
  CenterText 8, "Let the two incorrect answers be gone....", 15
  Delay .95
  ' keep the right answer plus one wrong one, chosen from the pair table
  ' recovered from the EXE (AB BA BC CB CD DC AD DA AC CA BD DB): draw
  ' pairs at random until one contains the right answer, and keep its
  ' other letter.  How the original indexes the table was not recovered.
  IF ansL% < 1 THEN EXIT SUB                    ' answer not among the options
  a$ = CHR$(64 + ansL%)
  DO
    RESTORE FiftyPairs
    FOR i% = 1 TO INT(RND * 12) + 1: READ pr$: NEXT i%
  LOOP UNTIL INSTR(pr$, a$) > 0
  IF LEFT$(pr$, 1) = a$ THEN keep% = ASC(RIGHT$(pr$, 1)) - 64 ELSE keep% = ASC(LEFT$(pr$, 1)) - 64
  g% = 0
  FOR o% = 1 TO 4
    IF o% <> ansL% AND o% <> keep% THEN
      IF g% = 0 THEN gone1% = o%: g% = 1 ELSE gone2% = o%
    END IF
  NEXT o%
  ' the caller redraws the board, and ShowQuestion leaves these two blank
END SUB

' The show's hexagonal strap: ins% is how far the pointed ends stick out,
' and the wing lines run out to the grey frame (x 30 and 605).  The inside
' is cleared first, so an old label or highlight never survives, then
' painted green when fill% is set (the label is drawn afterwards by the
' caller; a picked answer keeps no label, as in 05-correct-answer.png).
SUB Lozenge (x1%, y1%, x2%, y2%, ins%, clr%, fill%)
  LozengePair x1%, y1%, x2%, y2%, ins%, clr%, fill%, 30, 605
END SUB

' wl%/wr% bound the wing lines, so two straps on one row don't draw
' through each other's inside.
SUB LozengePair (x1%, y1%, x2%, y2%, ins%, clr%, fill%, wl%, wr%)
  my% = (y1% + y2%) \ 2
  LINE (x1% + ins%, y1% + 1)-(x2% - ins%, y2% - 1), 0, BF
  LINE (x1%, my%)-(x1% + ins%, y1%), clr%
  LINE (x1% + ins%, y1%)-(x2% - ins%, y1%), clr%
  LINE (x2% - ins%, y1%)-(x2%, my%), clr%
  LINE (x2%, my%)-(x2% - ins%, y2%), clr%
  LINE (x2% - ins%, y2%)-(x1% + ins%, y2%), clr%
  LINE (x1% + ins%, y2%)-(x1%, my%), clr%
  LINE (wl%, my%)-(x1%, my%), clr%
  LINE (x2%, my%)-(wr%, my%), clr%
  IF fill% THEN
    PAINT ((x1% + x2%) \ 2, my%), 2, clr%
  ELSE
    PAINT ((x1% + x2%) \ 2, my%), 0, clr%
  END IF
END SUB

' Grey surround with a black playing area, as on every game and menu
' capture (02, 04, 05, 06).
SUB Frame
  LINE (0, 0)-(639, 349), 8, BF
  LINE (30, 18)-(605, 317), 0, BF
END SUB

SUB PhoneAFriend
  IF paf% THEN
    CenterText 8, "Your phone a friend life line is already used.", 12
    Delay 1.2
    EXIT SUB
  END IF
  paf% = 1
  DrawLifelines                                ' lights the icon green

  ' five different friends, five different scripts -- all dialogue
  ' recovered verbatim from the EXE.  Rows 7-13, between the icons and the
  ' question strap.
  friend% = INT(RND * 5) + 1
  r% = 7
  SELECT CASE friend%
    CASE 1
      CenterText r%, "Hello !", 11
      CenterText r% + 1, "Hi ! How's the game goin ?", 11
      CenterText r% + 2, "Your question is preety dificult ! I am not much sure about it !!", 11
      CenterText r% + 3, "But I think, only think that the answer is " + CHR$(64 + ansL%), 14
      CenterText r% + 4, "Well it's upon you now !", 11
      CenterText r% + 5, "What do you think ?", 11
    CASE 2
      CenterText r%, "Hello... hey, its you... hi !", 11
      CenterText r% + 1, "How're you playing ? Must be doin good !", 11
      CenterText r% + 2, "Keep it up !", 11
      CenterText r% + 3, "Well, let me see your question....", 11
      CenterText r% + 4, "Uff... it looks hard... !", 11
      ' the other letter is any wrong option still on the board, and the
      ' two are named in a random order
      DO: o2% = INT(RND * 4) + 1: LOOP WHILE o2% = ansL% OR o2% = gone1% OR o2% = gone2%
      IF RND > .5 THEN t% = o2%: o2% = ansL% ELSE t% = ansL%
      CenterText r% + 5, "But I think that the answer is between " + CHR$(64 + t%) + " and " + CHR$(64 + o2%), 14
      CenterText r% + 6, "Now, decide the answer yourself...", 11
    CASE 3
      CenterText r%, "Hello ! Who's it ?", 11
      CenterText r% + 1, "Oh, its you ! How are you doing ? Hope you are doing nice !", 11
      CenterText r% + 2, "Well, lets go to the question !", 11
      CenterText r% + 3, "Hey, I had never thought of these things !", 11
      CenterText r% + 4, "I can't figure which one is the answer !", 12
      CenterText r% + 5, "OK, do it on your own !", 11
      CenterText r% + 6, "I am really sorry to disappoint you !", 11
    CASE 4
      CenterText r%, "Oh... hi, how'z you doing ?", 11
      CenterText r% + 1, "What's your question !", 11
      CenterText r% + 2, "OK, I see... !", 11
      CenterText r% + 3, "I think the answer is " + CHR$(64 + ansL%), 14
      CenterText r% + 4, "Fine...", 11
      CenterText r% + 5, "Play well !", 11
    CASE 5
      CenterText r%, "Hello... whos speakin ?", 11
      CenterText r% + 1, "Hey, hi ! Hope you're doin well !", 11
      CenterText r% + 2, "Do your best !", 11
      CenterText r% + 3, "Now, let me judge your question....", 11
      CenterText r% + 4, "Oh no ! It looks hard to be judged...", 11
      pc$ = "only 49 %": IF RND > .5 THEN pc$ = "51 %"   ' both literals in the EXE
      CenterText r% + 5, "But to make sure, I got " + pc$ + " for " + CHR$(64 + ansL%), 14
      CenterText r% + 6, "Well, what do you think ?", 11
  END SELECT

  ' the player's reply prompt (literal from the EXE, next to "30/30") on
  ' row 14, then the 30 second clock; 1 or 2 answers the friend and stops it
  CenterText r% + 7, "(1) OK! / (2) Be serious coz I dont think so!", 14
  FOR t% = 30 TO 1 STEP -1
    COLOR 14: LOCATE 3, 68: PRINT LTRIM$(STR$(t%)); "/30 ";
    k$ = INKEY$
    IF k$ = "1" OR k$ = "2" THEN EXIT FOR
    Delay .38
  NEXT t%
  LINE (31, 84)-(604, 195), 0, BF              ' clear rows 7-14
  IF t% < 1 THEN CenterText 8, "Sorry, the time is up !!!", 12
  SELECT CASE friend%
    CASE 1: CenterText 10, "It's your decision...", 11: CenterText 11, "OK, play well !", 11: CenterText 12, "Bye...", 11
    CASE 2: CenterText 10, "OK, give it your best !", 11: CenterText 11, "Bye and goodluck !", 11
    CASE 3: CenterText 10, "Goodluck and Goodbye...", 11
    CASE 4: CenterText 10, "Bye !!", 11
    CASE 5: CenterText 10, "Its upto you ! Bye !", 11
  END SELECT
  CenterText 14, "Press any key to continue....", 15
  DO: k$ = INKEY$: LOOP WHILE k$ = ""
END SUB

SUB MaskFiles
  SHELL "REN f1.fnt f1.BBK"
  SHELL "REN f2.fnt f2.BBK"
  SHELL "REN f3.fnt f3.BBK"
  SHELL "REN f4.fnt f4.BBK"
  SHELL "REN f5.fnt f5.BBK"
  SHELL "REN p1.bmp p1.BBK"
  SHELL "REN a1.exe a1.BBK"
  SHELL "REN a2.exe a2.BBK"
  SHELL "REN a31.exe a31.BBK"
  SHELL "REN a32.exe a32.BBK"
  SHELL "REN a4.exe a4.BBK"
  SHELL "REN a5.exe a5.BBK"
END SUB

FUNCTION Money$ (amt#)
  Money$ = STR$(amt#)
END FUNCTION

' Question and answer straps, measured off docs/screenshots/04-question.png:
' question strap y 200-250, tips at x 55/575; answers A/B on y 255-280 and
' C/D on y 285-310; white text, question from row 16 column 12, answers on
' rows 20/22 at columns 11/44.
SUB ShowQuestion
  Lozenge 55, 200, 575, 250, 25, 14, 0
  COLOR 15: LOCATE 16, 12
  PRINT LTRIM$(STR$(qno%)); " . "; qln$(1)
  IF qln$(2) <> "" THEN LOCATE 17, 12: PRINT qln$(2)
  LozengePair 55, 255, 300, 280, 25, 14, 0, 30, 319
  LozengePair 320, 255, 575, 280, 25, 14, 0, 301, 605
  LozengePair 55, 285, 300, 310, 25, 14, 0, 30, 319
  LozengePair 320, 285, 575, 310, 25, 14, 0, 301, 605
  ' options removed by 50:50 stay blank on every redraw
  COLOR 15
  IF gone1% <> 1 AND gone2% <> 1 THEN LOCATE 20, 11: PRINT "A. "; opt$(1)
  IF gone1% <> 2 AND gone2% <> 2 THEN LOCATE 20, 44: PRINT "B. "; opt$(2)
  IF gone1% <> 3 AND gone2% <> 3 THEN LOCATE 22, 11: PRINT "C. "; opt$(3)
  IF gone1% <> 4 AND gone2% <> 4 THEN LOCATE 22, 44: PRINT "D. "; opt$(4)
END SUB

SUB UnmaskFiles
  SHELL "REN f1.BBK f1.fnt"
  SHELL "REN f2.BBK f2.fnt"
  SHELL "REN f3.BBK f3.fnt"
  SHELL "REN f4.BBK f4.fnt"
  SHELL "REN f5.BBK f5.fnt"
  SHELL "REN p1.BBK p1.bmp"
  SHELL "REN a1.BBK a1.exe"
  SHELL "REN a2.BBK a2.exe"
  SHELL "REN a31.BBK a31.exe"
  SHELL "REN a32.BBK a32.exe"
  SHELL "REN a4.BBK a4.exe"
  SHELL "REN a5.BBK a5.exe"
END SUB

' Wall-clock pacing.  The original paced everything with raw FOR..NEXT busy
' loops tuned for a 2002-era PC; TIMER-based waits give the same feel at any
' CPU speed (QB45 TIMER ticks at 18.2 Hz, fine for delays of 0.1s and up).
SUB Delay (s!)
  t! = TIMER
  DO
    IF TIMER < t! THEN t! = t! - 86400!        ' midnight wrap
  LOOP UNTIL TIMER - t! >= s!
END SUB

' Wait until m! seconds after the t0! reference, so a stage starts on its
' mark in the intro music no matter how long the drawing before it took.
' ESC sets introskip% and returns immediately (queued PLAY notes cannot be
' flushed in QB45, so a few may trail off after a skip).
SUB WaitMark (t0!, m!)
  DO
    IF introskip% THEN EXIT SUB
    IF INKEY$ = CHR$(27) THEN introskip% = 1: EXIT SUB
    IF TIMER < t0! THEN t0! = t0! - 86400!     ' midnight wrap
  LOOP UNTIL TIMER - t0! >= m!
END SUB
