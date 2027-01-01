#pragma once
typedef int (*ConfirmRoute)(void *state, int localPort);
void outlet_init(void);
char *outlet_read(const char *unixPath, const char *apiPath);
char *outlet_probe(int port, const char *url, ConfirmRoute confirm,
                   void *state);
