	
	; --- lab4spel.asm

	.equ	VMEM_SZ     = 5		; #rows on display
	.equ	AD_CHAN_X   = 0		; ADC0=PA0, PORTA bit 0 X-led
	.equ	AD_CHAN_Y   = 1		; ADC1=PA1, PORTA bit 1 Y-led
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
	.org	INT1addr
	jmp	MUX


START:
	; sätt stackpekaren
	ldi		r16,HIGH(RAMEND)
	out		SPH,r16
	ldi		r16,LOW(RAMEND)
	out		SPL,r16

	call	HW_INIT	
	call	WARM

RUN:
	;SPARA SREG I MUX
	call	JOYSTICK
	;fixa FLICKER, earesvm eller update?
	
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
/*	call	JOYSTICK
	

*** 	Vänta en stund så inte spelet går för fort 	***
	
*** 	Avgör om träff				 	***

	brne	NO_HIT	
	ldi	r16,BEEP_LENGTH
	call	BEEP
	call	WARM
NO_HIT:
	jmp	RUN*/

	; ---------------------------------------
	; --- Multiplex display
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


MUX:	

;*** 	skriv rutin som handhar multiplexningen och ***
;*** 	utskriften till diodmatrisen. Öka SEED.		***
	push	ZH
	push	ZL
    push    r16
    in      r16, SREG
	push	r16
	push	r17
	
	ldi     ZH, HIGH(VMEM)
	ldi     ZL, LOW(VMEM)

	lds		r17,LINE

CLEAR_OLD_POSITION:
	out		PORTD,r17
	ldi		r16, $00
	out		PORTB,r16

	inc		r17
	cpi		r17,5
	breq	RESET_LINE
	jmp		SAVE_NEW_LINE

RESET_LINE:
	ldi		r17,0
SAVE_NEW_LINE:
	sts		LINE,r17

	out		PORTD,r17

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
/*
*** 	skriv kod som ökar eller minskar POSX beroende 	***
*** 	på insignalen från A/D-omvandlaren i X-led...	***

*** 	...och samma för Y-led 				****/

	ldi		r16,AD_CHAN_X
	call	ADC8

	cpi		r17,0
	breq	LEFT
	cpi		r17,$FF
	breq	RIGTH
	jmp		DONE_POSX
LEFT:
	lds		r18, POSX
	dec		r18
	sts		POSX, r18 
	jmp		DONE_POSX

RIGTH:
	lds		r18, POSX
	inc		r18
	sts		POSX, r18
DONE_POSX:
	ldi		r16,AD_CHAN_Y
	call	ADC8
	cpi		r17,0
	breq	DOWN
	cpi		r17,$FF
	breq	UP
	jmp		JOY_LIM
DOWN:
	lds		r18, POSY
	dec		r18
	sts		POSY, r18 
	jmp		JOY_LIM

UP:
	lds		r18, POSY
	inc		r18
	sts		POSY, r18

JOY_LIM:
	call	LIMITS				; don't fall off world!

	ret


; ADC8C  in: r16 channel
;       out: r16 8-bit result
;         
ADC8:							; channel 0..7 in r16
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

/*	in		r17,ADMUX			; Get current ADMUX value
	andi	r17,$F8				; Clear channel bits
	or		r16,r17				; Set new channel
	out		ADMUX,r16			; Write updated ADMUX
CONVERT:
	sbi		ADCSRA,ADSC			; Start conversion
WAIT:
	sbic	ADCSRA,ADSC			; Wait for conversion to complete
	jmp		WAIT
	in		r16,ADCL			; Read low byte (LSB) of result
	in		r17,ADCH			; Read high byte (MSB*/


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
	out		DDRD,r16

	ldi		r16,0
	sts		LINE,r16
	sts		SEED,r16
	; sätt avbrottsanledning
	ldi		r16,(1<<ISC11)
	out		MCUCR,r16
	; aktivera avbrott
	ldi		r16,(1<<INT1)
	out		GICR,r16
	
	sbi		ADMUX,ADLAR			; Left adjust
	ldi		r16,(1<<ADEN)|4		; enable hardware, 1/16=125 kHz
	out		ADCSRA,r16

;*** 	Konfigurera hårdvara och MUX-avbrott enligt ***
;*** 	ditt elektriska schema. Konfigurera 		***
;*** 	flanktriggat avbrott på INT0 (PD2).			***
	
	sei			; display on
	ret

	; ---------------------------------------
	; --- WARM start. Set up a new game
WARM:

;*** 	Sätt startposition (POSX,POSY)=(0,2)		***

	/*push	r0		
	push	r0		
	call	RANDOM		; RANDOM returns x,y on stack
	pop		r16
	pop		r16*/
;*** 	Sätt startposition (TPOSX,POSY)				***
	push	r16
	ldi		r16,0
	
	sts		POSX,r16
	ldi		r16,2
	sts		POSY,r16

	push	r0
	push	r0
	call	RANDOM

	pop		r16
	sts		TPOSX,r16
	pop		r16
	sts		TPOSY,r16
	
	pop	r16
	ret

	; ---------------------------------------
	; --- RANDOM generate TPOSX, TPOSY
	; --- in variables passed on stack.
	; --- Usage as:
	; ---	push r0 
	; ---	push r0 
	; ---	call RANDOM
	; ---	pop TPOSX 
	; ---	pop TPOSY
	; --- Uses r16
/*RANDOM:
	in		r16,SPH
	mov		ZH,r16
	in		r16,SPL
	mov		ZL,r16
	lds		r16,SEED
	
/**** 	Använd SEED för att beräkna TPOSX		***
*** 	Använd SEED för att beräkna TPOSX		***

	***		; store TPOSX	2..6
	***		; store TPOSY   0..4
	ret*/
RANDOM:
    in    r16,SPH
    mov    ZH,r16
    in    r16,SPL
    mov    ZL,r16
    lds    r16,SEED
;     Använd SEED för att beräkna TPOSX        
    andi r16,7
    ldi r17,2
    ;ldi r18,7
    mov r18,r16
    rcall RANDOM_LOOP
STORE_X:
    adiw Z,3
    st Z+,r17
;     Använd SEED för att beräkna TPOSY        
    lds r16,SEED
    andi r16,7
    clr r17
    ldi r18,5
    rcall RANDOM_LOOP

STORE_Y:
    st Z,r17
;            ; store TPOSX    2..6
;            ; store TPOSY   0..4
    ret


RANDOM_LOOP:
    cpi r16,0
    brne DA_LOOP
    rjmp EXIT_LOOP
DA_LOOP:
    inc r17
    cp r17,r18
    breq MAX_VAL
    dec r16
    rjmp RANDOM_LOOP

MAX_VAL:
    dec r17
EXIT_LOOP:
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

	; ---------------------------------------
	; --- BEEP(r16) r16 half cycles of BEEP-PITCH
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
;*** skriv kod för ett ljud som ska markera träff 	***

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
