	; Konstant till fördröjning
	.equ T = 10

	; För subrutiner
	ldi r16,HIGH(RAMEND)
	out SPH,r16
	ldi r16,LOW(RAMEND)
	out SPL,r16
	
	clr r16

	; In och ut-portar
    out DDRA, r16
    ldi r16, $8F        
    out DDRB, r16

START:
	sbis PINA,0			;loopa tills PINA är hög
	jmp START
	
	ldi r16, T/2		;ladda t/2 i r16
	call DELAY			;fördröj med t/2

	sbis PINA,0			;om PINA fortfarande är hög, gå vidare
	jmp START			;annars loopa

	clr r20				;cleara för inläsning

	ldi r19, 4			;4 bits ska läsas
	ldi r16, T			;sätter T för delay

READ:
	call DELAY			;vänta till biten
	clc					

	in r22, PINA		;Läser in input till r22
	lsr r22				;right-shiftar ut biten till carry
	ror r20				;roterar in carry i r20

	dec r19
	brne READ			;kör read för alla 4 bitar

	swap r20			;byter plats på hög och låg set av 4 bitar
	out PORTB, r20
	jmp START
	
DELAY:
    sbi PORTB, 7            
    mov r18, r16
delay_outer_loop:
    ldi r17, $1F
delay_inner_loop:
    dec r17
    brne delay_inner_loop
    dec r18
    brne delay_outer_loop
    cbi PORTB, 7
    ret