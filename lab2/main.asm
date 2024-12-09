/*
AaBbCcDdEeFfGgHhIiJjKkLlMmNnOoPpQqRrSsTtUuWwVvXxYyZz
T : Tonhöjd
N : Hastighet
*/ 

.equ T = 17
.equ N = 85

ldi r16,HIGH(RAMEND)
out SPH,r16
ldi r16,LOW(RAMEND)
out SPL,r16

clr r16
ldi r16, $FF
out DDRB, r16

jmp MORSE

MESSAGE:
	.db "ANDERS NILSSON", $00

BTAB:
	.db $60, $88, $A8, $90, $40, $28, $D0, $08, $20, $78, $B0, $48, $E0, $A0, $F0, $68, $D8, $50, $10, $C0, $30, $18, $70, $98, $B8, $C8

DELAY:
	push r18
	push r17

    ldi r18, T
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

CYCLE:
	sbi PORTB, 7
	call DELAY
	cbi PORTB, 7
	call DELAY
	ret

NOCYCLE:
	cbi PORTB, 7
	call DELAY
	cbi PORTB, 7
	call DELAY
	ret

BEEP:
	push ZH
	push ZL

	in ZH, SPH 
	in ZL, SPL
	
	push r16
	push r17

	ldd r17, Z + 5     

BEEP1:        
	ldi r16, N         

BEEP2:	
	call CYCLE
	dec r16
	brne BEEP2
	dec r17
	brne BEEP1

	pop r17
	pop r16
	pop ZL
	pop ZH
	ret

NOBEEP:
	push ZH
	push ZL

	in ZH, SPH 
	in ZL, SPL
	
	push r16
	push r17

	ldd r17, Z + 5     

NOBEEP1:  
	ldi r16, N         

NOBEEP2:	
	call NOCYCLE
	dec r16
	brne NOBEEP2
	dec r17
	brne NOBEEP1

	pop r17
	pop r16
	pop ZL
	pop ZH

	ret
		
SEND_BEEP:
	push ZH
	push ZL

	in ZH, SPH 
	in ZL, SPL
	
	push r18
	push r17
	
	ldd r18, Z + 5
	push r18
	call BEEP
	pop r18

	ldi r17, 1
	push r17
	call NOBEEP
	pop r17

	pop r17
	pop r18
	pop ZL
	pop ZH

	ret 

SEND:	
	push r20
	push r18

SEND1:
	lsl r20
	breq DONE_SEND
	brcc SHORT_BIT
	
	jmp LONG_BIT
	
SHORT_BIT:
	ldi r18, 1
	push r18
	call SEND_BEEP
	pop r18

	jmp SEND1

LONG_BIT:
	ldi r18,3
	push r18
	call SEND_BEEP
	pop r18
	
	jmp SEND1

DONE_SEND:
	ldi r18,2 
	push r18
	call NOBEEP
	pop r18

	pop r18
	pop r20
	ret
	
GET_CHAR:
	lpm r20, Z+
	ret
	
LOOKUP:
	
	push ZL
	push ZH
	
	//hämta vad som är i r20 i BTAB
	ldi ZH, HIGH(BTAB*2)
	ldi ZL, LOW(BTAB*2)

	subi r20, $41

	add ZL, r20
	ldi r20, 0
	adc ZH, r20
	lpm r20, Z

	pop ZH
	pop ZL
	ret

MORSE:
	ldi ZH, HIGH(MESSAGE*2)
	ldi ZL, LOW(MESSAGE*2)

MORSE1:
	call GET_CHAR				;Get char in MESSAGE
	cpi r20, $00		
	breq END					;When the word is finished, branch to END

	cpi r20, $41          
    brlo INVALID_CHAR			;If the char is < A, branch to INVALID_CHAR

    cpi r20, $5B          
    brsh INVALID_CHAR			;if the char is > Z, branch to INVALID_CHAR

	call LOOKUP					;Lookup char in table BTAB and convert to byte
	call SEND					;convert byte to morse
	
	jmp MORSE1

INVALID_CHAR:
	ldi r18,4 
	push r18
	call NOBEEP
	pop r18

	jmp MORSE1 

END:
	jmp END



/*DIT:
	push r16

	ldi r16, N
DIT1:	
	call CYCLE
	dec r16
	brne DIT1

	pop r16
	ret

DAH:
	push r16
	
	ldi r16, N * 3
DAH1:	
	call CYCLE
	dec r16
	brne DAH1

	pop r16
	ret

NODIT:
	push r16

	ldi r16, N
NODIT1:	
	call NOCYCLE
	dec r16
	brne NODIT1

	pop r16
	ret

	LONG_BEEP:
	push r18

	ldi r18, 3
	push r18
	call BEEP
	pop r18

	ldi r18,1 
	push r18
	call NOBEEP
	pop r18

	pop r18
	ret 

SHORT_BEEP:
	push r18

	ldi r18, 1
	push r18
	call BEEP
	pop r18

	ldi r18,1 
	push r18
	call NOBEEP
	pop r18

	pop r18
	ret 

*/