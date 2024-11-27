jmp SETUP
jmp BSD	;time increment
jmp MUX	;time draw

NUMBER: 
	.db 0x3F, 0x06, 0x5B, 0x4F, 0x66, 0x6D, 0x7C, 0x07, 0x7F, 0x67

INIT_ZERO:
   ; Initialize TIME to 0
    ldi     r16, 0          ; Clear r16 (value to store)
    ldi     ZL, LOW(TIME)  ; Load low byte of TIME into Z register
    ldi     ZH, HIGH(TIME) ; Load high byte of TIME into Z register
    ldi     r17, 4          ; Set loop counter (size of TIME array)

INIT_TIME_LOOP:
    st      Z+, r16         ; Store r16 (0) at Z and increment Z
    dec     r17             ; Decrement counter
    brne    INIT_TIME_LOOP  ; Repeat until all bytes are cleared
	ret

SETUP:
	ldi		r16,HIGH(RAMEND)
	out		SPH,r16
	ldi		r16,LOW(RAMEND)
	out		SPL,r16
	; -- PORTA utgångar
	ldi		r16,$FF
	out		DDRA,r16
	; -- PORTB utgångar
	ldi		r16,$FF
	out		DDRB,r16
	; -- sätt avbrottsanledning
	ldi		r16,(1<<ISC01)|(1<<ISC11)
	out		MCUCR,r16
	; -- aktivera avbrott
	ldi		r16,(1<<INT0)|(1<<INT1)	; PD2
	out		GICR,r16
	; -- variabel definition
	.dseg
TIME:	.byte 4
	.cseg

	call INIT_ZERO

	.macro PUSHZ
		push ZH
		push ZL
	.endmacro

	.macro POPZ
		pop ZL
		pop ZH
	.endmacro

	; -- tillåt avbrott globalt. GO!
	clr		r16
	sei

MAIN:
	jmp MAIN
	
BSD:
	; som bevarar r16 i SRAM
	push	r16
	push	ZL
	push	ZH
	ldi     ZL, LOW(TIME)  ; Load low byte of TIME into Z register
    ldi     ZH, HIGH(TIME) ; Load high byte of TIME into Z register

BSD1:
	ld		r16,Z
	inc		r16
	cpi		r16,10
	breq	RESET
	st		Z,r16
	jmp		END
RESET:
	ldi		r16,0
	st		Z+,r16
	jmp		BSD1
END:
	push	ZH
	push	ZL
	pop		r16
	reti

LOOKUP:
	push	ZL
	push	ZH

	ldi		ZH, HIGH(NUMBER*2)
	ldi		ZL, LOW(NUMBER*2)

	add		ZL, r17
	ldi		r17, 0
	adc		ZH, r17
	lpm		r17, Z

	pop		ZH
	pop		ZL
	ret

MUX:
	push	r16
	push	r17
	push	ZL
	push	ZH
		
	ldi     ZL, LOW(TIME)  ; Load low byte of TIME into Z register
    ldi     ZH, HIGH(TIME) ; Load high byte of TIME into Z register
    ldi     r18, 4          ; Set loop counter (size of TIME array)
	ldi		r19 , 4
	add		ZL, r19
	ldi		r19, 0
	adc		ZH, r19
MUX_LOOP:
	ld		r17,Z-
	call	LOOKUP

	out PORTA, r18
	out		PORTB, r17
	dec		r18
	brne	MUX_LOOP
	
	pop		ZH
	pop		ZL
	pop		r17
	pop		r16
	
	reti