
#include <stdint.h>

#define N          8        /* cells per side */
#define TOTAL      64       /* N * N */
#define KEY_ENTER  13
#define KEY_BACK   8        /* Backspace */
#define C_BLACK    0        /* tile */
#define C_WHITE    1        /* empty cell */
#define C_LINE     9        /* light gray grid line */

#ifndef FB                  
#define FB         ((volatile uint8_t  *)0x20000000)
#define VGA_W()    (*(volatile uint32_t *)0x21001000)   /* monitor width, read only */
#define VGA_H()    (*(volatile uint32_t *)0x21001004)   /* monitor height, read only */
#define PRESENT()  (*(volatile uint32_t *)0x21001008 = 1)
#define READ_KEY() (*(volatile uint32_t *)0x4000002c)   /* 0 if empty; consumes */
#define READ_HELD() (*(volatile uint32_t *)0x40000028)  /* 0 if no key is down */
#endif

int count = 0;              
int scr_w = 0;          
int cell = 0;            
int size = 0;           
int x0 = 0;           
int y0 = 0;         


void setup_grid(void) {
    int w = VGA_W();
    int h = VGA_H();
    int m = w < h ? w : h;
    scr_w = w;
    cell = (m - 1) / N;     
    size = N * cell + 1;
    x0 = (w - size) / 2;
    y0 = (h - size) / 2;
}


void fill_rect(int x, int y, int w, int h, int color) {
    volatile uint8_t *row = FB + y * scr_w + x;
    while (h > 0) {
        volatile uint8_t *p = row;
        int i = w;
        while (i > 0) { *p = color; p = p + 1; i = i - 1; }
        row = row + scr_w;
        h = h - 1;
    }
}


void draw_grid(void) {
    fill_rect(x0, y0, size, size, C_WHITE);
    int offset = 0;
    int i = 0;
    while (i <= N) {
        fill_rect(x0 + offset, y0, 1, size, C_LINE);
        fill_rect(x0, y0 + offset, size, 1, C_LINE);
        offset = offset + cell;
        i = i + 1;
    }
    PRESENT();
}


void fill_tile(int n, int color) {
    int row = n / N;
    int col = (N - 1) - (n % N);
    fill_rect(x0 + col * cell + 1, y0 + row * cell + 1,
              cell - 1, cell - 1, color);
    PRESENT();
}


void on_enter(void) {
    if (count == TOTAL) {
        draw_grid();
        count = 0;
    } else {
        fill_tile(count, C_BLACK);
        count = count + 1;
    }
}


void on_backspace(void) {
    if (count > 0) {
        count = count - 1;
        fill_tile(count, C_WHITE);
    }
}

void wait_release(void) {
    while (READ_HELD() != 0) READ_KEY();
    while (READ_KEY() != 0) { }     
}


void poll_key(void) {
    int k = READ_KEY();
    if (k == 0) return;
    if (k == KEY_ENTER) on_enter();
    if (k == KEY_BACK)  on_backspace();
    wait_release();
}

#ifndef TEST
int main(void) {
    setup_grid();
    draw_grid();
    while (1) poll_key();
}
#endif
