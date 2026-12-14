* Counts loop passes during 50 video frames, prints the count in hex at line 10.
        org     $2000
start   orcc    #$50
        ldx     #0
        ldb     #50
        lda     $ff02
w0      tst     $ff03           wait for the first frame start
        bpl     w0
        lda     $ff02
loop    leax    1,x
        tst     $ff03
        bpl     loop
        lda     $ff02
        decb
        bne     loop
        andcc   #$af
        tfr     x,d
        ldu     #$0400+32*15
        bsr     hex
        tfr     b,a
        bsr     hex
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
        adda    #$41-10
        sta     ,u+
        rts
num     adda    #$70
        sta     ,u+
        rts
