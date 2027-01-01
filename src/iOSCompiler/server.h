/* server.h - see server.c */
#include <stddef.h>
/* The port, 0 - an error. A server which works already stays */
int server_start(const char *folder);
/* The data can be read once, from the path */
void server_request(const void *data, size_t size, char path[80]);
