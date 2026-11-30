#include "core/log.h"
#include <stdio.h>

static bs_log_sink g_sink;
static void *g_ud;
static int g_errors;

void bs_log_set_sink(bs_log_sink sink, void *ud) { g_sink = sink; g_ud = ud; }
int bs_log_error_count(void) { return g_errors; }

void bs_logv(bs_log_level lvl, const char *fmt, va_list ap) {
    static const char *names[] = {"debug", "info", "warn", "error"};
    char buf[1024];
    vsnprintf(buf, sizeof buf, fmt, ap);
    if (lvl == BS_LOG_ERROR) g_errors++;
    if (g_sink) g_sink(lvl, buf, g_ud);
    else fprintf(stderr, "[%s] %s\n", names[lvl], buf);
}

void bs_log(bs_log_level lvl, const char *fmt, ...) {
    va_list ap;
    va_start(ap, fmt);
    bs_logv(lvl, fmt, ap);
    va_end(ap);
}
