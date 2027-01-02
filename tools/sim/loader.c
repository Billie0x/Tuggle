// Every program the simulator starts gets this, and only SpringBoard gets the tweak, as on a phone.
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

__attribute__((constructor)) static void load(void) {
    const char *tweak = getenv("PROBE_TWEAK");
    if (!tweak || strcmp(getprogname(), "SpringBoard")) return;
    if (!dlopen(tweak, RTLD_NOW)) fprintf(stderr, "can't load the tweak: %s\n", dlerror());
}
