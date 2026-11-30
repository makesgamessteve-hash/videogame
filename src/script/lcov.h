#ifndef BS_LCOV_H
#define BS_LCOV_H
/* Exact Lua line coverage. Executable lines come from the compiled function prototypes,
   executed lines from a line hook. Results merge across Lua states. Output: lcov .info */
typedef struct lua_State lua_State;

void bs_lcov_enable(int on);
int  bs_lcov_enabled(void);
void bs_lcov_attach(lua_State *L);                         /* install the line hook */
void bs_lcov_register(lua_State *L, const char *realpath); /* chunk on top of stack */
int  bs_lcov_write(const char *path);                      /* 0 on success */
/* Totals for tests: executable and hit line counts over all registered files. */
void bs_lcov_totals(int *lines, int *hit);
void bs_lcov_reset(void);
#endif
