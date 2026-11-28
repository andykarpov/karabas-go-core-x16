; VRAM through the SRAM shim: whole-byte writes and reads, FX 4-bit nibble writes (the part-byte
; path of x16_vram_sram: read, pending write), a nibble write read back at once (forwarding).
; RES+0: errors of the byte test (0 = ok), RES+1..8: the 8 bytes after the nibble writes
; (expect 12 34 56 78 9A BC DE F0), RES+9: the byte read right after a nibble write (expect 35)
; RES+10: $AA = done
.include "x16.inc"
.segment "CODE"
reset:
    sei
    cld
    ldx #$FF
    txs
    lda #0
    sta VERA_CTRL
    ; ---- 1. bytes 0..255 at $00000 (increment 1), read back
    vaddr $00000, 1
    ldx #0
:   stx VERA_DATA0
    inx
    bne :-
    vaddr $00000, 1
    ldy #0
    ldx #0
:   txa
    cmp VERA_DATA0
    beq :+
    iny
:   inx
    bne :--
    sty RES+0
    vaddr $00000, 1
    ldx #0
:   lda VERA_DATA0
    sta RES+16,x
    inx
    cpx #16
    bne :-
    ; ---- 2. FX 4-bit mode, nibble increment: 16 nibbles 1..15,0 from $01000 nibble 0
    lda #(2 << 1)          ; DCSEL 2
    sta VERA_CTRL
    lda #$04               ; 4-bit mode
    sta VERA_FX_CTRL
    lda #$00
    sta VERA_ADDR_L
    lda #$10
    sta VERA_ADDR_M
    lda #$04               ; nibble increment, nibble 0 (the high nibble), increment 0
    sta VERA_ADDR_H
    ldx #1
:   txa
    and #$0F
    sta tmp
    asl a
    asl a
    asl a
    asl a
    ora tmp                ; the nibble in both halves
    sta VERA_DATA0
    inx
    cpx #17
    bne :-
    lda #$00
    sta VERA_FX_CTRL
    lda #0
    sta VERA_CTRL
    vaddr $01000, 1
    ldx #0
:   lda VERA_DATA0
    sta RES+1,x
    inx
    cpx #8
    bne :-
    ; ---- 3. $02000 = $A5, then a nibble write (high nibble := 3) with increment 0 and a read back at once
    vaddr $02000, 0
    lda #$A5
    sta VERA_DATA0
    lda #(2 << 1)
    sta VERA_CTRL
    lda #$04
    sta VERA_FX_CTRL
    lda #$00               ; nibble 0 = the high nibble, no nibble increment, increment 0
    sta VERA_ADDR_H
    lda #$33
    sta VERA_DATA0         ; $A5 -> $35
    lda VERA_DATA0         ; the fetch-ahead of the same address: must be $35
    sta RES+9
    lda #$00
    sta VERA_FX_CTRL
    lda #0
    sta VERA_CTRL
    lda #$AA
    sta RES+10
done:
    jmp done
nmi:
irq:
    rti
.segment "BSS"
tmp: .res 1
    vectors
