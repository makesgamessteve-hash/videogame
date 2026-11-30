#include "kite/kjson.h"
#include <SDL3/SDL.h>

typedef struct { kvm *vm; const char *p, *end; char *err; int errsz; } J;

static int jerr(J *j, const char *m) {
    SDL_snprintf(j->err, (size_t)j->errsz, "%s", m);
    return -1;
}

static void ws(J *j) { while (j->p < j->end && (*j->p == ' ' || *j->p == '\n' || *j->p == '\r' || *j->p == '\t')) j->p++; }

static int value(J *j, kv *out, int depth);

static int string(J *j, kv *out) {
    j->p++;
    char *buf = SDL_malloc((size_t)(j->end - j->p) + 1);
    int n = 0;
    while (j->p < j->end && *j->p != '"') {
        if (*j->p == '\\' && j->p + 1 < j->end) {
            char e = j->p[1];
            j->p += 2;
            if (e == 'u') {
                if (j->end - j->p < 4) { SDL_free(buf); return jerr(j, "bad \\u escape"); }
                char hex[5] = {j->p[0], j->p[1], j->p[2], j->p[3], 0};
                unsigned cp = (unsigned)SDL_strtoul(hex, NULL, 16);
                j->p += 4;
                if (cp < 0x80) buf[n++] = (char)cp;
                else if (cp < 0x800) { buf[n++] = (char)(0xC0 | cp >> 6); buf[n++] = (char)(0x80 | (cp & 0x3F)); }
                else { buf[n++] = (char)(0xE0 | cp >> 12); buf[n++] = (char)(0x80 | (cp >> 6 & 0x3F)); buf[n++] = (char)(0x80 | (cp & 0x3F)); }
                continue;
            }
            buf[n++] = e == 'n' ? '\n' : e == 't' ? '\t' : e == 'r' ? '\r' : e == 'b' ? '\b' : e == 'f' ? '\f' : e;
            continue;
        }
        buf[n++] = *j->p++;
    }
    if (j->p >= j->end) { SDL_free(buf); return jerr(j, "unterminated string"); }
    j->p++;
    *out = kstr_new(&j->vm->heap, buf, n);
    SDL_free(buf);
    return 0;
}

static int value(J *j, kv *out, int depth) {
    if (depth > 32) return jerr(j, "too deeply nested");
    ws(j);
    if (j->p >= j->end) return jerr(j, "unexpected end");
    char c = *j->p;
    if (c == '{' || c == '[') {
        int obj = c == '{';
        j->p++;
        *out = obj ? kdict_new(&j->vm->heap, KT_DICT) : klist_new(&j->vm->heap, 4);
        ws(j);
        if (j->p < j->end && *j->p == (obj ? '}' : ']')) { j->p++; return 0; }
        for (;;) {
            kv k = KNIL, v;
            if (obj) {
                ws(j);
                if (j->p >= j->end || *j->p != '"') return jerr(j, "expected a key");
                if (string(j, &k)) return -1;
                ws(j);
                if (j->p >= j->end || *j->p != ':') return jerr(j, "expected ':'");
                j->p++;
            }
            if (value(j, &v, depth + 1)) return -1;
            if (obj) kdict_set(&j->vm->heap, KDICT(*out), k, v);
            else klist_push(&j->vm->heap, KLIST(*out), v);
            ws(j);
            if (j->p < j->end && *j->p == ',') { j->p++; continue; }
            if (j->p < j->end && *j->p == (obj ? '}' : ']')) { j->p++; return 0; }
            return jerr(j, obj ? "expected ',' or '}'" : "expected ',' or ']'");
        }
    }
    if (c == '"') return string(j, out);
    if (j->end - j->p >= 4 && !SDL_strncmp(j->p, "true", 4)) { j->p += 4; *out = kv_bool(1); return 0; }
    if (j->end - j->p >= 5 && !SDL_strncmp(j->p, "false", 5)) { j->p += 5; *out = kv_bool(0); return 0; }
    if (j->end - j->p >= 4 && !SDL_strncmp(j->p, "null", 4)) { j->p += 4; *out = KNIL; return 0; }
    if (c == '-' || SDL_isdigit(c)) {
        char buf[64];
        int n = 0, is_float = 0;
        while (j->p < j->end && n < 63 && (SDL_isdigit(*j->p) || SDL_strchr("+-.eE", *j->p))) {
            if (SDL_strchr(".eE", *j->p)) is_float = 1;
            buf[n++] = *j->p++;
        }
        buf[n] = 0;
        *out = is_float ? kv_float(SDL_strtod(buf, NULL)) : kv_int(SDL_strtoll(buf, NULL, 10));
        return 0;
    }
    return jerr(j, "unexpected character");
}

int kjson_parse(kvm *vm, const char *text, size_t len, kv *out, char *err, int errsz) {
    J j = {vm, text, text + len, err, errsz};
    if (len > (1u << 20)) return jerr(&j, "file too big");
    if (value(&j, out, 0)) return -1;
    ws(&j);
    if (j.p != j.end) return jerr(&j, "trailing data");
    return 0;
}
