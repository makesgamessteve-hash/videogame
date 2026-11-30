#include "script/lcov.h"
#include <SDL3/SDL.h>
#include <stdio.h>
#include "lua.h"
#include "lobject.h"
#include "lstate.h"
#include "lfunc.h"
#include "ldebug.h"

typedef struct {
    char *source; /* chunk name without '@' */
    char *real;   /* real file path for the report */
    int maxline;
    unsigned char *exec;
    unsigned *hits;
} lcov_file;

static int g_on;
static lcov_file *g_files;
static int g_nfiles;
static const char *g_last_src;
static lcov_file *g_last_file;

void bs_lcov_enable(int on) { g_on = on; }
int bs_lcov_enabled(void) { return g_on; }

static lcov_file *find(const char *source) {
    for (int i = 0; i < g_nfiles; i++)
        if (SDL_strcmp(g_files[i].source, source) == 0) return &g_files[i];
    return NULL;
}

static void mark(lcov_file *f, int line) {
    if (line <= 0) return;
    if (line > f->maxline) {
        f->exec = SDL_realloc(f->exec, (size_t)line + 1);
        f->hits = SDL_realloc(f->hits, sizeof(unsigned) * ((size_t)line + 1));
        SDL_memset(f->exec + f->maxline + 1, 0, (size_t)(line - f->maxline));
        SDL_memset(f->hits + f->maxline + 1, 0, sizeof(unsigned) * (size_t)(line - f->maxline));
        f->maxline = line;
    }
    f->exec[line] = 1;
}

static void walk(lcov_file *f, const Proto *p) {
    /* The final instruction is the implicit 'return' on the closing 'end' line, which never
       runs when every path returns explicitly; leave it out so it is not reported as missed. */
    int start = p->is_vararg ? 1 : 0; /* VARARGPREP carries the definition line */
    for (int pc = start; pc < p->sizecode - 1; pc++) mark(f, luaG_getfuncline(p, pc));
    for (int i = 0; i < p->sizep; i++) walk(f, p->p[i]);
}

void bs_lcov_register(lua_State *L, const char *realpath) {
    if (!g_on || !lua_isfunction(L, -1)) return;
    const LClosure *cl = clLvalue(s2v(L->top.p - 1));
    const char *src = getstr(cl->p->source);
    if (*src == '@') src++;
    lcov_file *f = find(src);
    if (!f) {
        g_files = SDL_realloc(g_files, sizeof *g_files * (size_t)(g_nfiles + 1));
        f = &g_files[g_nfiles++];
        SDL_zerop(f);
        f->source = SDL_strdup(src);
        f->real = SDL_strdup(realpath);
        g_last_src = NULL; /* realloc may have moved the cache target */
    }
    walk(f, cl->p);
}

static void hook(lua_State *L, lua_Debug *ar) {
    lua_getinfo(L, "S", ar);
    if (ar->source != g_last_src) {
        g_last_src = ar->source;
        g_last_file = find(*ar->source == '@' ? ar->source + 1 : ar->source);
    }
    if (g_last_file && ar->currentline > 0 && ar->currentline <= g_last_file->maxline)
        g_last_file->hits[ar->currentline]++;
}

void bs_lcov_attach(lua_State *L) {
    if (g_on) lua_sethook(L, hook, LUA_MASKLINE, 0);
}

void bs_lcov_totals(int *lines, int *hit) {
    *lines = *hit = 0;
    for (int i = 0; i < g_nfiles; i++)
        for (int l = 1; l <= g_files[i].maxline; l++)
            if (g_files[i].exec[l]) {
                (*lines)++;
                if (g_files[i].hits[l]) (*hit)++;
            }
}

int bs_lcov_write(const char *path) {
    FILE *fp = fopen(path, "wb"); /* "\n" endings on every OS */
    if (!fp) return -1;
    for (int i = 0; i < g_nfiles; i++) {
        lcov_file *f = &g_files[i];
        int n = 0, h = 0;
        fprintf(fp, "SF:%s\n", f->real);
        for (int l = 1; l <= f->maxline; l++)
            if (f->exec[l]) {
                fprintf(fp, "DA:%d,%u\n", l, f->hits[l]);
                n++;
                h += f->hits[l] > 0;
            }
        fprintf(fp, "LH:%d\nLF:%d\nend_of_record\n", h, n);
    }
    fclose(fp);
    return 0;
}

void bs_lcov_reset(void) {
    for (int i = 0; i < g_nfiles; i++) {
        SDL_free(g_files[i].source);
        SDL_free(g_files[i].real);
        SDL_free(g_files[i].exec);
        SDL_free(g_files[i].hits);
    }
    SDL_free(g_files);
    g_files = NULL;
    g_nfiles = 0;
    g_last_src = NULL;
    g_last_file = NULL;
}
