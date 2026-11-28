; YM2151 channel 0, algorithm 7, only M1 sounding (MUL 1), KC $4A = A4: 440 Hz.
.include "x16.inc"
.segment "CODE"
reset:
    sei
    cld
    ldx #$FF
    txs
    ldx #0
:   lda regs,x              ; register, value pairs, $FF ends
    cmp #$FF
    beq :+
    jsr ymw
    inx
    inx
    bne :-
:   lda #$AA
    sta RES+0
done:
    jmp done
ymw:                        ; A = register, regs+1,x = value
    pha
:   bit YM_DATA             ; busy (bit 7)
    bmi :-
    pla
    sta YM_ADDR
    nop
    nop
    lda regs+1,x
    sta YM_DATA
    rts
regs:
    .byte $20, $C7          ; RL on, FB 0, CON 7
    .byte $28, $4A          ; KC A4
    .byte $30, $00          ; KF
    .byte $40, $01          ; M1 DT1 0 MUL 1
    .byte $48, $01, $50, $01, $58, $01
    .byte $60, $00          ; M1 TL 0
    .byte $68, $7F, $70, $7F, $78, $7F   ; the others silent
    .byte $80, $1F, $88, $1F, $90, $1F, $98, $1F   ; AR 31
    .byte $A0, $00, $A8, $00, $B0, $00, $B8, $00
    .byte $C0, $00, $C8, $00, $D0, $00, $D8, $00
    .byte $E0, $0F, $E8, $0F, $F0, $0F, $F8, $0F
    .byte $08, $78          ; key on, all operators, channel 0
    .byte $FF
nmi:
irq:
    rti
    vectors
