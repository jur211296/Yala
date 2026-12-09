#include "YalaHotReloadBoot.h"

// Corre al cargar el dylib (DYLD_INSERT_LIBRARIES), antes de main().
__attribute__((constructor)) static void yhr_boot(void) {
    yhr_start();
}
