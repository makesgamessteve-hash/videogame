#ifndef BS_UTF8_H
#define BS_UTF8_H
/* Decode one code point and advance *s. Malformed input yields U+FFFD (one byte consumed). */
unsigned bs_utf8_next(const char **s);
#endif
