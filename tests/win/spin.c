/* tests/win/spin.c: a Windows program that never ends and never asks anything (docs/WINAPPS.md, W.4). The box takes the
   processor back at every turn and closes the program when its time is used up. Built by tests/win/build.sh. */
static volatile int go = 1;
void start(void) {
    while (go) { }
}
