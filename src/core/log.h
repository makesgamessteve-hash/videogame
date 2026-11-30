#ifndef BS_LOG_H
#define BS_LOG_H
#include <stdarg.h>

typedef enum { BS_LOG_DEBUG, BS_LOG_INFO, BS_LOG_WARN, BS_LOG_ERROR } bs_log_level;
typedef void (*bs_log_sink)(bs_log_level lvl, const char *msg, void *ud);

void bs_log(bs_log_level lvl, const char *fmt, ...);
void bs_logv(bs_log_level lvl, const char *fmt, va_list ap);
/* Replace the output sink (NULL restores stderr). Used by tests. */
void bs_log_set_sink(bs_log_sink sink, void *ud);
int bs_log_error_count(void);

#define BS_INFO(...) bs_log(BS_LOG_INFO, __VA_ARGS__)
#define BS_WARN(...) bs_log(BS_LOG_WARN, __VA_ARGS__)
#define BS_ERROR(...) bs_log(BS_LOG_ERROR, __VA_ARGS__)
#endif
