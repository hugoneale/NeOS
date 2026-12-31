/* tests/win/cprog.c: a Windows program written the ordinary way (docs/WINAPPS.md, W.5): a main, the C library, malloc and a
   printf with a text, whole numbers, a number with a point, and a letter. Built by tests/win/build.sh with the compiler's own
   start-up code, which is what asks most of Windows before main is reached. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
int main(int argc, char **argv) {
    char *b = malloc(64);
    if (!b) return 1;
    strcpy(b, "printf");
    printf("Hello from %s: %d %4.2f %s|%-6x|%c\n", b, argc, 3.14159, argv[0], 255, 'z');
    free(b);
    return 7;
}
