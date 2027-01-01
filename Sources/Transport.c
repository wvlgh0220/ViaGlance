#include "Transport.h"
#include <curl/curl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
typedef struct {
  char *data;
  size_t length, cap;
  ConfirmRoute check;
  void *state;
} Response;
void outlet_init(void) { curl_global_init(CURL_GLOBAL_DEFAULT); }
static size_t append(char *ptr, size_t n, size_t s, void *opaque) {
  Response *r = opaque;
  if (!n || s > (r->cap - r->length) / n)
    return 0;
  size_t bytes = n * s;
  char *tmp = realloc(r->data, r->length + bytes + 1);
  if (!tmp)
    return 0;
  r->data = tmp;
  memcpy(tmp + r->length, ptr, bytes);
  r->length += bytes;
  tmp[r->length] = 0;
  return bytes;
}
static int check(void *p, char *a, char *b, int remote, int local) {
  Response *r = p;
  return r->check(r->state, local) ? CURL_PREREQFUNC_OK : CURL_PREREQFUNC_ABORT;
}
static char *fetch(CURL *c, Response *r) {
  curl_easy_setopt(c, CURLOPT_WRITEFUNCTION, append);
  curl_easy_setopt(c, CURLOPT_WRITEDATA, r);
  curl_easy_setopt(c, CURLOPT_NOSIGNAL, 1L);
  curl_easy_setopt(c, CURLOPT_HTTP_VERSION, CURL_HTTP_VERSION_1_1);
  curl_easy_setopt(c, CURLOPT_FOLLOWLOCATION, 0L);
  CURLcode result = curl_easy_perform(c);
  long code = 0;
  curl_easy_getinfo(c, CURLINFO_RESPONSE_CODE, &code);
  curl_easy_cleanup(c);
  if (result == CURLE_OK && code == 200)
    return r->data;
  free(r->data);
  return NULL;
}
char *outlet_read(const char *sock, const char *path) {
  if (strcmp(path, "/configs") && strcmp(path, "/connections") &&
      strcmp(path, "/proxies"))
    return NULL;
  CURL *c = curl_easy_init();
  if (!c)
    return NULL;
  Response r = {.cap = 24 * 1024 * 1024};
  char url[80];
  snprintf(url, sizeof url, "http://localhost%s", path);
  curl_easy_setopt(c, CURLOPT_URL, url);
  curl_easy_setopt(c, CURLOPT_UNIX_SOCKET_PATH, sock);
  curl_easy_setopt(c, CURLOPT_HTTP_VERSION, CURL_HTTP_VERSION_1_1);
  curl_easy_setopt(c, CURLOPT_PROXY, "");
  curl_easy_setopt(c, CURLOPT_TIMEOUT_MS, 1500L);
  return fetch(c, &r);
}
char *outlet_probe(int port, const char *url, ConfirmRoute callback,
                   void *ctx) {
  if (port <= 0 || port > 65535 || !callback || strncmp(url, "https://", 8))
    return NULL;
  CURL *c = curl_easy_init();
  if (!c)
    return NULL;
  Response r = {.cap = 16384, .check = callback, .state = ctx};
  char proxy[80];
  snprintf(proxy, sizeof proxy, "http://127.0.0.1:%d", port);
  curl_easy_setopt(c, CURLOPT_URL, url);
  curl_easy_setopt(c, CURLOPT_PROXY, proxy);
  curl_easy_setopt(c, CURLOPT_NOPROXY, "");
  curl_easy_setopt(c, CURLOPT_CONNECTTIMEOUT_MS, 6500L);
  curl_easy_setopt(c, CURLOPT_TIMEOUT_MS, 9500L);
  curl_easy_setopt(c, CURLOPT_USERAGENT, "OutletCheck/1.0");
  curl_easy_setopt(c, CURLOPT_PREREQDATA, &r);
  if (curl_easy_setopt(c, CURLOPT_PREREQFUNCTION, check) != CURLE_OK) {
    curl_easy_cleanup(c);
    return NULL;
  }
  return fetch(c, &r);
}
