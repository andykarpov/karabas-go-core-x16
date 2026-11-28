; VERA registers and helpers of the test ROMs
VERA_ADDR_L  = $9F20
VERA_ADDR_M  = $9F21
VERA_ADDR_H  = $9F22   ; bit 0 addr16, 1 nibble address (0 = high nibble), 2 nibble increment, 3 decrement, 7..4 increment
VERA_DATA0   = $9F23
VERA_DATA1   = $9F24
VERA_CTRL    = $9F25   ; bit 0 ADDRSEL, 6..1 DCSEL
VERA_IEN     = $9F26
VERA_ISR     = $9F27
VERA_DC_VIDEO  = $9F29 ; DCSEL 0
VERA_DC_HSCALE = $9F2A
VERA_DC_VSCALE = $9F2B
VERA_DC_BORDER = $9F2C
VERA_FX_CTRL   = $9F29 ; DCSEL 2: 7 transparent, 6 cache write, 5 cache fill, 4 one byte cycling, 2 4-bit mode
VERA_L0_CONFIG   = $9F2D
VERA_L0_MAPBASE  = $9F2E
VERA_L0_TILEBASE = $9F2F
RES = $0300            ; the results (low RAM, dumped by the harness at 0x800300)

.macro vaddr addr, incr
    lda #<(addr)
    sta VERA_ADDR_L
    lda #>(addr)
    sta VERA_ADDR_M
    lda #((((addr) >> 16) & 1) | ((incr) << 4))
    sta VERA_ADDR_H
.endmacro

.macro vectors
.segment "VECTORS"
    .word nmi, reset, irq
.segment "CODE"
.endmacro
VIA1_T1CL = $9F04
VIA1_T1CH = $9F05
VIA1_T2CL = $9F08
VIA1_T2CH = $9F09
VIA1_ACR  = $9F0B
VIA1_IFR  = $9F0D
VIA1_IER  = $9F0E
YM_ADDR   = $9F40
YM_DATA   = $9F41
