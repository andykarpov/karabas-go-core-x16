; VIA1 T2 counts CPU cycles (8 MHz, not the 96 MHz clk_sys): T2 = 2000, the loop until IFR bit 5
; takes 14 cycles per pass -> about 143 passes (at 96 MHz it would be 12) RES+0/1 = passes (LE), RES+2 = $AA.
.include "x16.inc"
.segment "ZEROPAGE"
cnt: .res 2
.segment "CODE"
reset:
    sei
    cld
    ldx #$FF
    txs
    lda #$7F
    sta VIA1_IER            ; no VIA interrupts
    lda #$00
    sta VIA1_ACR            ; T2 one-shot
    sta cnt
    sta cnt+1
    lda #<2000
    sta VIA1_T2CL
    lda #>2000
    sta VIA1_T2CH           ; start
wait:
    inc cnt                 ; 5 (zero page)
    lda VIA1_IFR            ; 4
    and #$20                ; 2
    beq wait                ; 3 -> 14 cycles per pass
    lda cnt
    sta RES+0
    lda cnt+1
    sta RES+1
    lda #$AA
    sta RES+2
done:
    jmp done
nmi:
irq:
    rti
    vectors
