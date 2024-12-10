		; --- lab4spel.asm

	.equ	VMEM_SZ     = 5		; #rows on display
	.equ	AD_CHAN_X   = 3		; ADC0=PA0, PORTA bit 0 X-led
	.equ	AD_CHAN_Y   = 4		; ADC1=PA1, PORTA bit 1 Y-led
	.equ	GAME_SPEED  = 255	; inter-run delay (millisecs)
	.equ	PRESCALE    = 7		; AD-prescaler value
	.equ	BEEP_PITCH  = 20	; Victory beep pitch
	.equ	BEEP_LENGTH = 100	; Victory beep length
	
	; ---------------------------------------
	; --- Memory layout in SRAM
	.dseg
	.org	SRAM_START
POSX:	.byte	1	; Own position
POSY:	.byte 	1
TPOSX:	.byte	1	; Target position
TPOSY:	.byte	1
LINE:	.byte	1	; Current line	
VMEM:	.byte	VMEM_SZ ; Video MEMory
SEED:	.byte	1	; Seed for Random


	; ---------------------------------------
	; --- Macros for inc/dec-rementing
	; --- a byte in SRAM
	.macro INCSRAM	; inc byte in SRAM
		lds	r16,@0
		inc	r16
		sts	@0,r16
	.endmacro

	.macro DECSRAM	; dec byte in SRAM
		lds	r16,@0
		dec	r16
		sts	@0,r16
	.endmacro

	; ---------------------------------------
	; --- Code
	.cseg
	.org 	$0
	jmp	START
	.org	INT0addr
	jmp	MUX

START:
	ldi		r16,HIGH(RAMEND)
	out		SPH,r16
	ldi		r16,LOW(RAMEND)
	out		SPL,r16

	call	HW_INIT	
	call	WARM

RUN:
	call	JOYSTICK
	call	ERASE_VMEM
	call	UPDATE
	call	WAIT
	
	lds		r16,POSX
	lds		r17,TPOSX
	cp		r16,r17
	brne	NOHIT
	lds		r16,POSY
	lds		r17,TPOSY
	cp		r16,r17
	brne	NOHIT
	call	BEEP
	call	WARM
NOHIT:
	jmp		RUN

WAIT:
	ldi r23, 80
WAIT2:
	ldi r24,GAME_SPEED
WAIT1:
	sbiw r24,1
	brne WAIT1
	dec r23
	brne WAIT2
	ret

; ---------------------------------------
; --- Multiplex display
MUX:	
	push	ZH
	push	ZL
    push    r16
    in      r16, SREG
	push	r16
	push	r17
	
	ldi     ZH, HIGH(VMEM)
	ldi     ZL, LOW(VMEM)

	lds		r17,LINE

CLEAR_OLD_POSITION:		;for ghosting
	out		PORTA,r17
	ldi		r16, $00
	out		PORTB,r16

	dec		r17
	cpi		r17,255
	breq	RESET_LINE
	jmp		SAVE_NEW_LINE

RESET_LINE:
	ldi		r17,4
SAVE_NEW_LINE:

	sts		LINE,r17
	out		PORTA,r17


	add		ZL, r17
	ldi		r17, 0
	adc		ZH, r17

	ld		r16,Z
	out		PORTB,r16

	lds		r16,SEED
	inc		r16
	sts		SEED,r16
	
	pop		r17
	pop		r16
	out     SREG, r16
    pop     r16
	pop		ZL
	pop		ZH

	reti
	
		
	; ---------------------------------------
	; --- JOYSTICK Sense stick and update POSX, POSY
	; --- Uses r16
JOYSTICK:	
	ldi		r16,AD_CHAN_X
	call	ADC8

	cpi		r17,0
	breq	LEFT
	cpi		r17,3
	breq	RIGTH
	jmp		DONE_POSX
LEFT:
	DECSRAM POSX
	jmp		DONE_POSX

RIGTH:
	INCSRAM POSX

DONE_POSX:
	ldi		r16,AD_CHAN_Y
	call	ADC8
	cpi		r17,0
	breq	DOWN
	cpi		r17,3
	breq	UP
	jmp		JOY_LIM
DOWN:
	DECSRAM POSY 
	jmp		JOY_LIM

UP:
	INCSRAM POSY

JOY_LIM:
	call	LIMITS				; don't fall off world!
	ret
         
ADC8:							
	in		r17,ADMUX			; get current
	andi	r17,$F8				; clear channels
	or		r16,r17				; set new channel
	out		ADMUX,r16
CONVERT:
	sbi		ADCSRA,ADSC			; start conversion
WAIT_AD:
	sbic	ADCSRA,ADSC
	jmp		WAIT_AD
	in		r17,ADCH
	ret

	; ---------------------------------------
	; --- LIMITS Limit POSX,POSY coordinates	
	; --- Uses r16,r17
LIMITS:
	lds		r16,POSX	; variable
	ldi		r17,7		; upper limit+1
	call	POS_LIM		; actual work
	sts		POSX,r16
	lds		r16,POSY	; variable
	ldi		r17,5		; upper limit+1
	call	POS_LIM		; actual work
	sts		POSY,r16

	ret

POS_LIM:
	ori		r16,0		; negative?
	brmi	POS_LESS	; POSX neg => add 1
	cp		r16,r17		; past edge
	brne	POS_OK
	subi	r16,2
POS_LESS:
	inc		r16	
POS_OK:
	ret

	; ---------------------------------------
	; --- UPDATE VMEM
	; --- with POSX/Y, TPOSX/Y
	; --- Uses r16, r17
UPDATE:	
	clr		ZH 
	ldi		ZL,LOW(POSX)
	call 	SETPOS
	clr		ZH
	ldi		ZL,LOW(TPOSX)
	call	SETPOS

	ret

	; --- SETPOS Set bit pattern of r16 into *Z
	; --- Uses r16, r17
	; --- 1st call Z points to POSX at entry and POSY at exit
	; --- 2nd call Z points to TPOSX at entry and TPOSY at exit
SETPOS:
	ld		r17,Z+  		; r17=POSX
	call	SETBIT			; r16=bitpattern for VMEM+POSY
	ld		r17,Z			; r17=POSY Z to POSY
	ldi		ZL,LOW(VMEM)
	add		ZL,r17			; *(VMEM+T/POSY) ZL=VMEM+0..4
	ld		r17,Z			; current line in VMEM
	or		r17,r16			; OR on place
	st		Z,r17			; put back into VMEM

	ret
	
	; --- SETBIT Set bit r17 on r16
	; --- Uses r16, r17
SETBIT:
	ldi		r16,$01			; bit to shift
SETBIT_LOOP:
	dec 	r17			
	brmi 	SETBIT_END		; til done
	lsl 	r16				; shift
	jmp 	SETBIT_LOOP
SETBIT_END:
	ret

	; ---------------------------------------
	; --- Hardware init
	; --- Uses r16
HW_INIT:
	; PORTA/B utgångar
	ldi		r16,$FF
	out		DDRB,r16
	ldi		r16,$03
	out		DDRA,r16

	ldi		r16,0
	sts		LINE,r16
	sts		SEED,r16
	; sätt avbrottsanledning
	ldi		r16,(1<<ISC01)
	out		MCUCR,r16
	; aktivera avbrott
	ldi		r16,(1<<INT0)
	out		GICR,r16
	
/*	sbi		ADMUX,ADLAR			*/
	ldi		r16,(1<<ADEN)|4		; enable hardware, 1/16=125 kHz
	out		ADCSRA,r16

	
	sei			; display on
	ret

	; ---------------------------------------
	; --- WARM start. Set up a new game
WARM:

	push	r16

	; load player 0,2
	ldi		r16,0
	sts		POSX,r16
	ldi		r16,2
	sts		POSY,r16

	push	r0
	push	r0
	call	RANDOM

	; set target with random value
	pop		r16
	sts		TPOSX,r16
	pop		r16
	sts		TPOSY,r16
	
	pop	r16
	ret

RANDOM:
	push ZL
	push ZH
    in    r16,SPH
    mov    ZH,r16
    in    r16,SPL
    mov    ZL,r16
    lds    r16,SEED
	ldi r17, 5
	call	RANDOM_CALC

	std Z+6, r16

	 lds    r16,SEED
	ldi r17, 7
	call	RANDOM_CALC
	cpi r16,2
	brlo ADD_X
	rjmp END_RANDOM 
ADD_X:
	ldi r17,2
	add r16,r17
END_RANDOM:
	std Z+5, r16
	pop ZH
	pop ZL
	ret

RANDOM_CALC:
	
	;mod5
	cp r16, r17
	brlo END_RANDOM_CALC
	sub	r16,r17
	rjmp RANDOM_CALC
END_RANDOM_CALC:
	ret


	; ---------------------------------------
	; --- Erase Videomemory bytes
	; --- Clears VMEM..VMEM+4
	
ERASE_VMEM:
	push	r16
	clr r16

	sts		VMEM+0,r16
	sts		VMEM+1,r16
	sts		VMEM+2,r16
	sts		VMEM+3,r16
	sts		VMEM+4,r16

	pop		r16
	ret

BEEP:	

	ldi r17, 1
BEEP1:        
	ldi r16, BEEP_LENGTH         

BEEP2:	
	call CYCLE
	dec r16
	brne BEEP2
	dec r17
	brne BEEP1

	ret

CYCLE:
	sbi PORTB, 7
	call DELAY
	cbi PORTB, 7
	call DELAY
	ret

DELAY:
	push r18
	push r17

    ldi r18, BEEP_PITCH
delay_outer_loop:
    ldi r17, $08
delay_inner_loop:
    dec r17
    brne delay_inner_loop
    dec r18
    brne delay_outer_loop

	pop r17
	pop r18
    ret
