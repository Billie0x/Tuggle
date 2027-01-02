// Every program the simulator starts gets this, and only SpringBoard gets the tweak, as on a phone.
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>

__attribute__((constructor)) static void load(void) {
    const char *tweak = getenv("PROBE_TWEAK");
    if (!tweak || strcmp(getprogname(), "SpringBoard")) return;
    const char *error = dlopen(tweak, RTLD_NOW) ? NULL : dlerror();
    FILE *f = fopen(getenv("PROBE_OUT") ?: "/dev/null", "a");
    if (!f) return;
    char now[16]; time_t t = time(NULL);
    strftime(now, sizeof now, "%T", localtime(&t));
    fprintf(f, "%s SpringBoard started, process %d, tweak %s\n", now, getpid(), error ?: "loaded");
    fclose(f);
}
