* iMMUnity board RAM test at the three SAM speeds.
* Fills every 7th board RAM block (blocks $38-$3F excluded) through the
* $8000-$9FFF window, then checks it. The pattern includes the block
* number, so the test also finds blocks that alias.
* Prints the error counts in hex on line 10:
* S=slow, A=address-dependent fast ($FFD7), F=fast ($FFD9).
        org     $2000
start   orcc    #$50
        ldx     #dat0
        ldy     #$ffa0
        ldb     #8
cp      lda     ,x+
        sta     ,y+
        decb
        bne     cp
        clr     $ff91           task 0
        lda     #$c0            MMU on, vectors from the machine
        sta     $ff90

        jsr     test            slow
        std     errs
        sta     $ffd7           address-dependent fast
        jsr     test
        std     errs+2
        sta     $ffd6
        sta     $ffd9           fast
        jsr     test
        std     errs+4
        sta     $ffd8

        lda     #$3c
        sta     $ffa4
        lda     #$80            MMU off
        sta     $ff90
        andcc   #$af

        ldx     #$0400+32*10
        lda     #$53            'S'
        ldy     errs
        bsr     show
        lda     #$41            'A'
        ldy     errs+2
        bsr     show
        lda     #$46            'F'
        ldy     errs+4
        bsr     show
        rts

* show: A = letter, Y = count. Writes "L=XXXX " at X.
show    sta     ,x+
        lda     #$7d            '='
        sta     ,x+
        tfr     y,d
        bsr     hex
        tfr     b,a
        bsr     hex
        lda     #$60            space
        sta     ,x+
        rts
hex     pshs    a
        lsra
        lsra
        lsra
        lsra
        bsr     dig
        puls    a
        anda    #$0f
dig     cmpa    #10
        blo     num
        adda    #$41-10         'A'..'F'
        sta     ,x+
        rts
num     adda    #$70            '0'..'9'
        sta     ,x+
        rts

* test: returns D = number of bad bytes (saturates at $FFFF)
test    clr     blk
fill    lda     blk
        cmpa    #$38
        blo     f0
        cmpa    #$40
        blo     fnext
f0      sta     $ffa4
        ldx     #$8000
f1      tfr     x,d
        pshs    a
        eorb    ,s+
        eorb    blk
        stb     ,x+
        cmpx    #$a000
        bne     f1
fnext   lda     blk
        adda    #7
        sta     blk
        bcc     fill

        ldd     #0
        std     count
        clr     blk
chk     lda     blk
        cmpa    #$38
        blo     c0
        cmpa    #$40
        blo     cnext
c0      sta     $ffa4
        ldx     #$8000
c1      tfr     x,d
        pshs    a
        eorb    ,s+
        eorb    blk
        cmpb    ,x+
        beq     c2
        ldd     count
        addd    #1
        beq     c2
        std     count
c2      cmpx    #$a000
        bne     c1
cnext   lda     blk
        adda    #7
        sta     blk
        bcc     chk
        ldd     count
        rts

dat0    fcb     $38,$39,$3a,$3b,$3c,$3d,$3e,$3f
blk     rmb     1
count   rmb     2
errs    rmb     6
