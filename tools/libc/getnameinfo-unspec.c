#include <sys/types.h>
#include <sys/socket.h>
#include <netinet/in.h>
#include <arpa/inet.h>
#include <netdb.h>
#include <stdio.h>
#include <string.h>
static void try(const char *a, int flags)
{
	struct sockaddr_in6 s6;
	char h[NI_MAXHOST], s[NI_MAXSERV];
	int e;

	memset(&s6, 0, sizeof(s6));
	s6.sin6_family = AF_INET6;
	s6.sin6_port = htons(22);
	inet_pton(AF_INET6, a, &s6.sin6_addr);
	e = getnameinfo((struct sockaddr *)&s6, sizeof(s6), h, sizeof(h), s,
	    sizeof(s), flags);
	printf("%-24s flags %d -> %s\n", a, flags, e ? gai_strerror(e) : h);
}
int main(void)
{
	struct addrinfo hints, *res;
	unsigned char *p;
	int i;

	try("::", NI_NUMERICHOST | NI_NUMERICSERV);
	try("::", NI_NUMERICHOST);
	try("::1", NI_NUMERICHOST | NI_NUMERICSERV);
	try("2001:db8:42:1::22", NI_NUMERICHOST | NI_NUMERICSERV);
	memset(&hints, 0, sizeof(hints));
	hints.ai_family = AF_INET6;
	hints.ai_socktype = SOCK_STREAM;
	hints.ai_flags = AI_PASSIVE;
	if (getaddrinfo(NULL, "22", &hints, &res) == 0) {
		p = (unsigned char *)res->ai_addr;
		printf("getaddrinfo(::):");
		for (i = 0; i < (int)res->ai_addrlen; i++)
			printf(" %02x", p[i]);
		printf("\n");
	}
	return 0;
}
