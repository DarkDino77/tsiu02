jmp SETUP
jmp BSD
jmp MUX

; Översättning till display
NUMBER: 
	.db 0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7C, 0x07, 0x7F, 0x67

; Största värden för TIME
MAX_NUMBER:
    .db $0A, $06, $0A, $06, $FF, $00

SETUP:
	ldi		r16,HIGH(RAMEND)
	out		SPH,r16
	ldi		r16,LOW(RAMEND)
	out		SPL,r16
	; PORTA/B utgångar
	ldi		r16,$FF
	out		DDRA,r16
	out		DDRB,r16
	; sätt avbrottsanledning
	ldi		r16,(1<<ISC01)|(1<<ISC11)
	out		MCUCR,r16
	; aktivera avbrott
	ldi		r16,(1<<INT0)|(1<<INT1)
	out		GICR,r16
	; variabel definition
	.dseg
POSITION:		.byte 1
TIME:			.byte 4
	.cseg

	; Macros
	.macro PUSHZ
		push ZH
		push ZL
	.endmacro

	.macro POPZ
		pop ZL
		pop ZH
	.endmacro

	.macro PUSHY
		push YH
		push YL
	.endmacro

	.macro POPY
		pop YL
		pop YH
	.endmacro

	.macro PUSHLOCAL_VARS
		push r16
		push r17
	.endmacro

	.macro POPLOCAL_VARS
		pop	 r17
		pop  r16
	.endmacro

	; initiera TIME och POSITION med 0
	call INIT_ZERO
	clr		r16
	sts	 POSITION, r16

	sei

MAIN:
	jmp MAIN

INIT_ZERO:
	PUSHZ
	PUSHLOCAL_VARS
   
    ldi     r16, 0        
    ldi     ZL, LOW(TIME)  
    ldi     ZH, HIGH(TIME)
    ldi     r17, 4          

INIT_TIME_LOOP:
    st      Z+, r16         
    dec     r17             
    brne    INIT_TIME_LOOP
	
	POPLOCAL_VARS
	POPZ
	ret

BSD:
	PUSHY
    PUSHZ
    push    r16
    in      r16, SREG					; spara SREG
    PUSHLOCAL_VARS						; r16, r17

	ldi		ZH, HIGH(MAX_NUMBER*2)
	ldi		ZL, LOW(MAX_NUMBER*2)

	ldi		r17, 0
	add		ZL, r17
	ldi		r17, 0
	adc		ZH, r17
	lpm		r17, Z+

    ldi     YL, LOW(TIME)
    ldi     YH, HIGH(TIME)

BSD_LOOP:
    ld      r16, Y
    inc     r16							; Öka TIME

    cp     r16, r17						; Om TIME är MAX_NUMBER -> RESET
    breq    RESET

    st      Y, r16
    rjmp    END

RESET:
    ldi     r16, 0
    st      Y+, r16						; Sätt till 0 och peka på nästa TIME
	lpm		r17, Z+						; Hämta nästa MAX_NUMBER
	cpi		r17, $FF					; Om alla TIME värden har ändrats -> END, annars loopa
	breq	END
    rjmp    BSD_LOOP

END:
    POPLOCAL_VARS						; r16,r17
	out     SREG, r16
    pop     r16
    POPZ
	POPY
    reti

LOOKUP:
	PUSHZ

	ldi		ZH, HIGH(NUMBER*2)
	ldi		ZL, LOW(NUMBER*2)

	add		ZL, r16
	ldi		r16, 0
	adc		ZH, r16
	lpm		r16, Z

	POPZ
	ret

MUX:
	PUSHY
	PUSHZ
    push    r16
    in      r16, SREG
    PUSHLOCAL_VARS						; r16,r17

    ldi     ZH, HIGH(TIME)
	ldi     ZL, LOW(TIME)
	ldi		YH, HIGH(POSITION)
	ldi		YL, LOW(POSITION)

CLEAR_OLD_POSITION:
    ld		r17, Y
	out		PORTA,r17
	clr		r16
	out		PORTB,r16

FIND_NEW_POSITION:
	inc		r17
	cpi		r17,4
	breq	RESET_POSITION
	jmp		SAVE_NEW_POSITIONS

RESET_POSITION:
	ldi		r17,0

SAVE_NEW_POSITIONS:
	st		Y, r17

OUTPUT_NEW_VALUE:	
	add		ZL, r17
	ldi		r16, 0
	adc		ZH, r16
	
	ld		r16,Z
	call	LOOKUP
	out		PORTA,r17
	out		PORTB,r16

END_MUX:
	POPLOCAL_VARS
    out     SREG, r16
    pop     r16
    POPZ
	POPY
	reti
