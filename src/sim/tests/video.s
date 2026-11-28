; Layer 0 bitmap 320 x 120, 8 bpp, scale x2 / x4: pixel (x, y) = (y * 320 + x) & 255 (the default palette).
; After the fill: FX 4-bit nibble writes to $1F000.. in a loop while the picture is shown (the part-byte
; path holds the layer port: the frames must stay the same). RES+0 = $AA when the fill is done.
.include "x16.inc"
.segment "CODE"
reset:
    sei
    cld
    ldx #$FF
    txs
    lda #0
    sta VERA_CTRL
    lda #$00
    sta VERA_DC_VIDEO       ; display off while filling
    vaddr $00000, 1
    ldy #0                  ; 150 pages of 256 = 38400 bytes
    lda #<150
    sta cnt
    lda #>150
    sta cnt+1
    ldx #0
fill:
    stx VERA_DATA0
    inx
    bne fill
    lda cnt
    bne :+
    dec cnt+1
:   dec cnt
    lda cnt
    ora cnt+1
    bne fill
    lda #$07                ; bitmap, 8 bpp
    sta VERA_L0_CONFIG
    lda #$00                ; base 0, width 320
    sta VERA_L0_TILEBASE
    lda #$40
    sta VERA_DC_HSCALE
    lda #$20
    sta VERA_DC_VSCALE
    lda #$00
    sta VERA_DC_BORDER
    lda #$11                ; L0 on, VGA
    sta VERA_DC_VIDEO
    lda #$AA
    sta RES+0
    ; ---- nibble writes forever
    lda #(2 << 1)
    sta VERA_CTRL
    lda #$04
    sta VERA_FX_CTRL
again:
    lda #$00
    sta VERA_ADDR_L
    lda #$F0
    sta VERA_ADDR_M
    lda #$05                ; addr16 = 1, nibble increment ($1F000, below the PSG / palette / sprites)
    sta VERA_ADDR_H
    ldx #0
:   stx VERA_DATA0          ; 256 nibbles = 128 bytes
    inx
    bne :-
    jmp again
nmi:
irq:
    rti
.segment "BSS"
cnt: .res 2
    vectors
