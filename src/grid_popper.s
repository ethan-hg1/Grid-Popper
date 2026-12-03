# Grid-Popper
# Enter fills the next square black, right to left, top to bottom.
# Enter on a full grid clears it. Backspace removes the last tile.
#
# No resolution setting needed: the program reads the monitor size at
# startup and sizes and centers the grid to fit. Small monitors give small
# tiles (64x48 is the smallest size with tiles you can clearly see).
# Follows reference/grid.c, function for function.

# ---- Grid size (.equ takes plain numbers only) ----
.equ N, 8                   # cells per side
.equ TOTAL, 64              # N * N

# ---- Hardware ----
.equ FB, 0x20000000         # framebuffer, 1 byte per pixel, row stride = width
.equ VGA_W, 0x21001000      # monitor width in pixels (read only)
.equ VGA_H, 0x21001004      # monitor height in pixels (read only)
.equ PRESENT, 0x21001008    # any write shows the frame
.equ HELD, 0x40000028       # key held now, 0 if none
.equ KEYS, 0x4000002c       # next buffered key, 0 if empty; read consumes

# ---- Keys and colors (default palette) ----
.equ KEY_ENTER, 13
.equ KEY_BACK, 8
.equ C_BLACK, 0
.equ C_WHITE, 1
.equ C_LINE, 9

.data
count:  .word 0             # tiles filled, 0..TOTAL; also the next tile
g_w:    .word 0             # monitor width (row stride)
g_cell: .word 0             # pixels per cell: 6x6 tile + 1-pixel line, scaled
g_size: .word 0             # grid square side = N * g_cell + 1
g_x0:   .word 0             # grid left edge (centered)
g_y0:   .word 0             # grid top edge (centered)

.text
# ---------------------------------------------------------------
# main: size the grid to the monitor, draw it, then poll the keyboard forever
# ---------------------------------------------------------------
main:
    call setup_grid
    call draw_grid
main_loop:
    call poll_key
    j    main_loop

# ---------------------------------------------------------------
# setup_grid()   read the monitor size and store the grid layout
# cell = (min(W, H) - 1) / N, so the grid always fits; size = N*cell + 1
# t2 = min(W, H), t3 = N, t4 = size
# ---------------------------------------------------------------
setup_grid:
    addi sp, sp, -16
    sw   ra, 12(sp)

    li   t0, VGA_W
    lw   a0, 0(t0)          # a0 = W
    lw   a1, 4(t0)          # a1 = H

    la   t1, g_w
    sw   a0, 0(t1)

    mv   t2, a0             # min(W, H)
    ble  t2, a1, sg_min
    mv   t2, a1
sg_min:
    addi t2, t2, -1
    li   t3, N
    div  t2, t2, t3         # cell = (min - 1) / N
    la   t1, g_cell
    sw   t2, 0(t1)

    mul  t4, t2, t3         # N * cell
    addi t4, t4, 1          # size = N * cell + 1
    la   t1, g_size
    sw   t4, 0(t1)

    sub  t5, a0, t4         # x0 = (W - size) / 2
    srai t5, t5, 1
    la   t1, g_x0
    sw   t5, 0(t1)

    sub  t5, a1, t4         # y0 = (H - size) / 2
    srai t5, t5, 1
    la   t1, g_y0
    sw   t5, 0(t1)

    lw   ra, 12(sp)
    addi sp, sp, 16
    ret

# ---------------------------------------------------------------
# fill_rect(a0=x, a1=y, a2=w, a3=h, a4=color)   leaf
# t0 = row start, t1 = pixel pointer, t2 = pixels left in row, t3 = stride
# ---------------------------------------------------------------
fill_rect:
    la   t3, g_w
    lw   t3, 0(t3)          # stride = monitor width
    mul  t0, a1, t3         # y * W
    add  t0, t0, a0         # + x
    li   t1, FB
    add  t0, t0, t1         # row = FB + y*W + x
fr_row:
    blez a3, fr_done
    mv   t1, t0             # p = row
    mv   t2, a2             # i = w
fr_pixel:
    blez t2, fr_next
    sb   a4, 0(t1)
    addi t1, t1, 1
    addi t2, t2, -1
    j    fr_pixel
fr_next:
    add  t0, t0, t3         # next row
    addi a3, a3, -1
    j    fr_row
fr_done:
    ret

# ---------------------------------------------------------------
# draw_grid()   white square, then N+1 vertical + N+1 horizontal lines
# s0 = offset of this line, s1 = line number (0..N)
# ---------------------------------------------------------------
draw_grid:
    addi sp, sp, -16
    sw   ra, 12(sp)
    sw   s0, 8(sp)
    sw   s1, 4(sp)

    la   t0, g_x0           # fill_rect(x0, y0, size, size, white)
    lw   a0, 0(t0)
    la   t0, g_y0
    lw   a1, 0(t0)
    la   t0, g_size
    lw   a2, 0(t0)
    lw   a3, 0(t0)
    li   a4, C_WHITE
    call fill_rect

    li   s0, 0
    li   s1, 0
dg_loop:
    li   t0, N
    bgt  s1, t0, dg_done    # while (i <= N)

    la   t0, g_x0           # vertical line at x0 + offset
    lw   a0, 0(t0)
    add  a0, a0, s0
    la   t0, g_y0
    lw   a1, 0(t0)
    li   a2, 1
    la   t0, g_size
    lw   a3, 0(t0)
    li   a4, C_LINE
    call fill_rect

    la   t0, g_x0           # horizontal line at y0 + offset
    lw   a0, 0(t0)
    la   t0, g_y0
    lw   a1, 0(t0)
    add  a1, a1, s0
    la   t0, g_size
    lw   a2, 0(t0)
    li   a3, 1
    li   a4, C_LINE
    call fill_rect

    la   t0, g_cell         # offset += cell
    lw   t0, 0(t0)
    add  s0, s0, t0
    addi s1, s1, 1
    j    dg_loop
dg_done:
    li   t0, PRESENT
    sw   zero, 0(t0)

    lw   s1, 4(sp)
    lw   s0, 8(sp)
    lw   ra, 12(sp)
    addi sp, sp, 16
    ret

# ---------------------------------------------------------------
# fill_tile(a0=n, a1=color)   paint the inside of tile n
# row = n / N, col = N - 1 - n % N (right to left, top to bottom)
# ---------------------------------------------------------------
fill_tile:
    addi sp, sp, -16
    sw   ra, 12(sp)

    li   t2, N
    divu t0, a0, t2         # row = n / N
    remu t1, a0, t2         # n % N
    li   t2, N-1
    sub  t1, t2, t1         # col = N - 1 - n % N
    mv   a4, a1             # color

    la   t3, g_cell
    lw   t3, 0(t3)
    mul  t1, t1, t3
    mul  t0, t0, t3
    la   t2, g_x0
    lw   t2, 0(t2)
    add  a0, t1, t2
    addi a0, a0, 1          # x = x0 + col*cell + 1 (skip the line)
    la   t2, g_y0
    lw   t2, 0(t2)
    add  a1, t0, t2
    addi a1, a1, 1          # y = y0 + row*cell + 1
    addi a2, t3, -1         # tile is cell-1 pixels square
    addi a3, t3, -1
    call fill_rect

    li   t0, PRESENT
    sw   zero, 0(t0)

    lw   ra, 12(sp)
    addi sp, sp, 16
    ret

# ---------------------------------------------------------------
# on_enter()   fill the next tile, or clear a full grid
# ---------------------------------------------------------------
on_enter:
    addi sp, sp, -16
    sw   ra, 12(sp)

    la   t0, count
    lw   a0, 0(t0)
    li   t1, TOTAL
    beq  a0, t1, oe_reset

    addi t1, a0, 1          # count = count + 1
    sw   t1, 0(t0)
    li   a1, C_BLACK        # a0 is still the old count
    call fill_tile
    j    oe_done
oe_reset:
    sw   zero, 0(t0)        # count = 0
    call draw_grid
oe_done:
    lw   ra, 12(sp)
    addi sp, sp, 16
    ret

# ---------------------------------------------------------------
# on_backspace()   remove the last tile; nothing if empty
# ---------------------------------------------------------------
on_backspace:
    addi sp, sp, -16
    sw   ra, 12(sp)

    la   t0, count
    lw a0, 0(t0)
    blez a0, ob_done
    addi a0, a0, -1         # count = count - 1
    sw   a0, 0(t0)
    li   a1, C_WHITE
    call fill_tile
ob_done:
    lw   ra, 12(sp)
    addi sp, sp, 16
    ret

# ---------------------------------------------------------------
# wait_release()   leaf; discard repeats so one press = one action
# ---------------------------------------------------------------
wait_release:
    li   t0, HELD
    li   t1, KEYS
wr_held:
    lw   t2, 0(t0)
    beqz t2, wr_drain
    lw   t2, 0(t1)          # throw away a repeat
    j    wr_held
wr_drain:
    lw   t2, 0(t1)          # repeats queued before the release
    bnez t2, wr_drain
    ret

# ---------------------------------------------------------------
# poll_key()   handle at most one key press
# ---------------------------------------------------------------
poll_key:
    addi sp, sp, -16
    sw   ra, 12(sp)

    li   t0, KEYS
    lw   t0, 0(t0)
    beqz t0, pk_done        # no key

    li   t1, KEY_ENTER
    beq  t0, t1, pk_enter
    li   t1, KEY_BACK
    beq  t0, t1, pk_back
    j    pk_release         # any other key
pk_enter:
    call on_enter
    j    pk_release
pk_back:
    call on_backspace
pk_release:
    call wait_release
pk_done:
    lw   ra, 12(sp)
    addi sp, sp, 16
    ret
