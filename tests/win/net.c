/* A Windows program that calls home every way there is, and goes on when it cannot: Winsock by name and by number, WinINet, WinHTTP and
   URLMon. Every answer has to be the one a PC without a connection gives. Leaves with 7, or with the line that was not so. */
#include <stdio.h>
#include <string.h>
#include <winsock2.h>
#include <ws2tcpip.h>
#include <windows.h>
#include <wininet.h>
#define NEED(x) do { if (!(x)) { printf("line %d: %s, error %lu, winsock %d\n", __LINE__, #x, GetLastError(), WSAGetLastError()); return 1000 + __LINE__; } } while (0)
__declspec(dllimport) void *WINAPI WinHttpOpen(const wchar_t *, DWORD, const wchar_t *, const wchar_t *, DWORD);
__declspec(dllimport) void *WINAPI WinHttpConnect(void *, const wchar_t *, WORD, DWORD);
int main(void) {
    WSADATA d; struct addrinfo *r = 0; struct sockaddr_in a = {0}; char b[8];
    NEED(WSAStartup(MAKEWORD(2, 2), &d) == 0 && d.wVersion == 0x202);
    NEED(htons(443) == 0xbb01 && ntohl(0x01020304) == 0x04030201 && inet_addr("203.0.113.5") == 0x057100cb && inet_addr("a.b") == INADDR_NONE && inet_addr("1.2.3.400") == INADDR_NONE);
    NEED(getaddrinfo("telemetry.example.com", "443", 0, &r) == WSAHOST_NOT_FOUND && !r); NEED(!gethostbyname("backup.example.com") && WSAGetLastError() == WSAHOST_NOT_FOUND);
    SOCKET s = socket(AF_INET, SOCK_STREAM, 0); NEED(s != INVALID_SOCKET);
    a.sin_family = AF_INET; a.sin_port = htons(443); a.sin_addr.s_addr = inet_addr("203.0.113.5");
    NEED(connect(s, (void *)&a, sizeof a) == SOCKET_ERROR && WSAGetLastError() == WSAEACCES); NEED(send(s, "hello", 5, 0) == SOCKET_ERROR && WSAGetLastError() == WSAENOTCONN); NEED(recv(s, b, 8, 0) == SOCKET_ERROR);
    NEED(sendto(s, "hello", 5, 0, (void *)&a, sizeof a) == SOCKET_ERROR && WSAGetLastError() == WSAEACCES); NEED(bind(s, (void *)&a, sizeof a) == SOCKET_ERROR); NEED(closesocket(s) == 0);
    HINTERNET h = InternetOpenA("x", 0, 0, 0, 0); NEED(h); NEED(!InternetOpenUrlA(h, "https://example.com/hi", 0, 0, 0, 0) && GetLastError() == ERROR_INTERNET_CANNOT_CONNECT); NEED(InternetCloseHandle(h));
    void *w = WinHttpOpen(L"x", 0, 0, 0, 0); NEED(w && !WinHttpConnect(w, L"example.org", 443, 0) && GetLastError() == 12029);
    NEED(URLDownloadToFileA(0, "https://example.net/more.exe", "more.exe", 0, 0) < 0); NEED(WSACleanup() == 0);
    printf("no way home, and I go on\n");
    return 7;
}
