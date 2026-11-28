; VERA PSG voice 0: pulse 50 %, volume 63, both channels, F = 2684 -> 48828.125 * 2684 / 2^17 = 999.9 Hz.
.include "x16.inc"
.segment "CODE"
reset:
    sei
    cld
    ldx #$FF
    txs
    lda #0
    sta VERA_CTRL
    vaddr $1F9C0, 1
    lda #<2684
    sta VERA_DATA0
    lda #>2684
    sta VERA_DATA0
    lda #$FF                ; L + R, volume 63
    sta VERA_DATA0
    lda #$3F                ; pulse, width 63 (50 %)
    sta VERA_DATA0
    lda #$AA
    sta RES+0
done:
    jmp done
nmi:
irq:
    rti
    vectors
