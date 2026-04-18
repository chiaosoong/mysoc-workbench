#include <stdint.h>

#define LED_OUT (*(volatile uint32_t*)0x10001000)

static void delay(volatile uint32_t n) {
    while (n--) {
        __asm__ volatile ("nop");
    }
}

int main(void) {
    uint32_t x = 1;

    while (1) {
        LED_OUT = x;
        delay(500000);

        x <<= 1;
        if (x == 0 || x > 0x8000)
            x = 1;
    }
}
