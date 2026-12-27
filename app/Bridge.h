#pragma once
typedef struct SlipEngine SlipEngine;
SlipEngine *slip_new(const char *words);
void slip_free(SlipEngine *);
char *slip_lint(SlipEngine *, const char *text);
void slip_free_str(char *);
