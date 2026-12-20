#include "haoke_tcp_bridge.h"

#include <cstdio>
#include <cstdlib>
#include <cstring>

#ifdef _WIN32
#ifndef WIN32_LEAN_AND_MEAN
#define WIN32_LEAN_AND_MEAN
#endif
#include <winsock2.h>
#include <ws2tcpip.h>
#else
#include <arpa/inet.h>
#include <cerrno>
#include <fcntl.h>
#include <netinet/in.h>
#include <netinet/tcp.h>
#include <poll.h>
#include <sys/socket.h>
#include <unistd.h>
#endif

#ifdef __ANDROID__
#include <android/log.h>
#define HAOKE_LOG(...) __android_log_print(ANDROID_LOG_INFO, "HaokeDCSS", __VA_ARGS__)
#else
#define HAOKE_LOG(...) do { fprintf(stderr, "[HaokeDCSS] "); fprintf(stderr, __VA_ARGS__); fprintf(stderr, "\n"); fflush(stderr); } while (0)
#endif

static std::atomic<int> g_haoke_bound_port(0);
static std::atomic<bool> g_haoke_stop_requested(false);

int haoke_bridge_get_bound_port()
{
    return g_haoke_bound_port.load();
}

void haoke_bridge_request_stop()
{
    g_haoke_stop_requested.store(true);
}

bool haoke_bridge_stop_requested()
{
    return g_haoke_stop_requested.load();
}

void haoke_bridge_reset_stop()
{
    g_haoke_stop_requested.store(false);
    g_haoke_bound_port.store(0);
}

static void _close_socket_fd(
#ifdef _WIN32
    uintptr_t s
#else
    int s
#endif
)
{
#ifdef _WIN32
    if (s != ~(uintptr_t)0)
        closesocket((SOCKET)s);
#else
    if (s >= 0)
        close(s);
#endif
}

static void _set_nodelay(
#ifdef _WIN32
    uintptr_t s
#else
    int s
#endif
)
{
    int flag = 1;
#ifdef _WIN32
    setsockopt((SOCKET)s, IPPROTO_TCP, TCP_NODELAY, (const char *)&flag, sizeof(flag));
#else
    setsockopt(s, IPPROTO_TCP, TCP_NODELAY, &flag, sizeof(flag));
#endif
}

HaokeTcpBridge::HaokeTcpBridge()
{
#ifdef _WIN32
    static bool wsa_inited = false;
    if (!wsa_inited)
    {
        WSADATA wsa;
        if (WSAStartup(MAKEWORD(2, 2), &wsa) == 0)
            wsa_inited = true;
    }
#endif
}

HaokeTcpBridge::~HaokeTcpBridge()
{
    shutdown();
}

bool HaokeTcpBridge::listen_and_bind(const std::string &spec)
{
    shutdown();

    std::string host = "127.0.0.1";
    int port = 0;

    std::string s = spec;
    if (s.rfind("tcp:", 0) == 0)
        s = s.substr(4);

    size_t colon = s.rfind(':');
    if (colon != std::string::npos)
    {
        std::string h = s.substr(0, colon);
        if (!h.empty())
            host = h;
        port = std::atoi(s.substr(colon + 1).c_str());
    }
    else if (!s.empty())
    {
        port = std::atoi(s.c_str());
    }

#ifdef _WIN32
    SOCKET ls = socket(AF_INET, SOCK_STREAM, IPPROTO_TCP);
    if (ls == INVALID_SOCKET)
        return false;
    m_listen_sock = (socket_t)ls;
#else
    int ls = socket(AF_INET, SOCK_STREAM, 0);
    if (ls < 0)
        return false;
    m_listen_sock = ls;
#endif

    int reuse = 1;
#ifdef _WIN32
    setsockopt((SOCKET)m_listen_sock, SOL_SOCKET, SO_REUSEADDR, (const char *)&reuse, sizeof(reuse));
#else
    setsockopt(m_listen_sock, SOL_SOCKET, SO_REUSEADDR, &reuse, sizeof(reuse));
#endif

    sockaddr_in addr;
    std::memset(&addr, 0, sizeof(addr));
    addr.sin_family = AF_INET;
    addr.sin_port = htons((uint16_t)port);
    if (inet_pton(AF_INET, host.c_str(), &addr.sin_addr) != 1)
        addr.sin_addr.s_addr = htonl(INADDR_LOOPBACK);

#ifdef _WIN32
    if (bind((SOCKET)m_listen_sock, (sockaddr *)&addr, sizeof(addr)) == SOCKET_ERROR)
    {
        _close_listen();
        return false;
    }
    if (listen((SOCKET)m_listen_sock, 4) == SOCKET_ERROR)
    {
        _close_listen();
        return false;
    }
    sockaddr_in bound;
    int blen = sizeof(bound);
    if (getsockname((SOCKET)m_listen_sock, (sockaddr *)&bound, &blen) == 0)
        m_bound_port = ntohs(bound.sin_port);
#else
    if (bind(m_listen_sock, (sockaddr *)&addr, sizeof(addr)) < 0)
    {
        _close_listen();
        return false;
    }
    if (listen(m_listen_sock, 4) < 0)
    {
        _close_listen();
        return false;
    }
    sockaddr_in bound;
    socklen_t blen = sizeof(bound);
    if (getsockname(m_listen_sock, (sockaddr *)&bound, &blen) == 0)
        m_bound_port = ntohs(bound.sin_port);
#endif

    g_haoke_bound_port.store(m_bound_port);

    // Announce ephemeral port cleanly on stdout for desktop/UE5 launchers
    fprintf(stdout, "HAOKE_PORT=%d\n", m_bound_port);
    fflush(stdout);
    HAOKE_LOG("Listening on %s:%d", host.c_str(), m_bound_port);
    return true;
}

bool HaokeTcpBridge::_accept_if_pending(int timeout_ms)
{
    if (m_listen_sock == INVALID_SOCK)
        return false;

#ifdef _WIN32
    fd_set rfds;
    FD_ZERO(&rfds);
    FD_SET((SOCKET)m_listen_sock, &rfds);
    timeval tv;
    tv.tv_sec = timeout_ms / 1000;
    tv.tv_usec = (timeout_ms % 1000) * 1000;
    int r = select(0, &rfds, nullptr, nullptr, &tv);
    if (r <= 0)
        return false;
    SOCKET cs = accept((SOCKET)m_listen_sock, nullptr, nullptr);
    if (cs == INVALID_SOCKET)
        return false;
    _close_client();
    m_client_sock = (socket_t)cs;
#else
    pollfd pfd;
    pfd.fd = m_listen_sock;
    pfd.events = POLLIN;
    pfd.revents = 0;
    int r = poll(&pfd, 1, timeout_ms);
    if (r <= 0)
        return false;
    int cs = accept(m_listen_sock, nullptr, nullptr);
    if (cs < 0)
        return false;
    _close_client();
    m_client_sock = cs;
#endif
    _set_nodelay(m_client_sock);
    m_recv_buf.clear();
    HAOKE_LOG("Client connected on port %d", m_bound_port);

    // Flush any messages buffered before the first client connected
    if (!m_pre_connect_queue.empty())
    {
        auto queued = std::move(m_pre_connect_queue);
        m_pre_connect_queue.clear();
        for (const auto &line : queued)
            send_line(line);
    }
    return true;
}

bool HaokeTcpBridge::wait_for_client()
{
    while (!has_client() && !g_haoke_stop_requested.load())
    {
        if (_accept_if_pending(50))
            return true;
    }
    return has_client();
}

bool HaokeTcpBridge::has_client() const
{
    return m_client_sock != INVALID_SOCK;
}

bool HaokeTcpBridge::send_line(const std::string &json_line)
{
    if (json_line.empty())
        return true;

    std::string payload = json_line;
    if (payload.back() != '\n')
        payload.push_back('\n');

    if (!has_client())
    {
        if (m_pre_connect_queue.size() < 256)
            m_pre_connect_queue.push_back(std::move(payload));
        return true;
    }

    const char *ptr = payload.data();
    size_t remaining = payload.size();
    while (remaining > 0)
    {
#ifdef _WIN32
        int n = send((SOCKET)m_client_sock, ptr, (int)remaining, 0);
        if (n <= 0)
        {
            _close_client();
            return false;
        }
#else
        ssize_t n = send(m_client_sock, ptr, remaining, MSG_NOSIGNAL);
        if (n < 0)
        {
            if (errno == EINTR)
                continue;
            _close_client();
            return false;
        }
        if (n == 0)
        {
            _close_client();
            return false;
        }
#endif
        ptr += n;
        remaining -= (size_t)n;
    }
    return true;
}

bool HaokeTcpBridge::_try_pop_line(std::string &out_line)
{
    size_t nl = m_recv_buf.find('\n');
    if (nl == std::string::npos)
        return false;
    out_line = m_recv_buf.substr(0, nl);
    if (!out_line.empty() && out_line.back() == '\r')
        out_line.pop_back();
    m_recv_buf.erase(0, nl + 1);
    return true;
}

bool HaokeTcpBridge::recv_line(bool blocking, std::string &out_line)
{
    if (_try_pop_line(out_line))
        return true;

    while (!g_haoke_stop_requested.load())
    {
        if (!has_client())
        {
            if (!blocking)
                return false;
            if (!_accept_if_pending(50))
                continue;
            // Reconnected client: return synthetic spectator_joined so DCSS pushes full state!
            out_line = "{\"msg\":\"spectator_joined\"}";
            return true;
        }

        int timeout_ms = blocking ? 50 : 0;
#ifdef _WIN32
        fd_set rfds;
        FD_ZERO(&rfds);
        FD_SET((SOCKET)m_client_sock, &rfds);
        timeval tv;
        tv.tv_sec = timeout_ms / 1000;
        tv.tv_usec = (timeout_ms % 1000) * 1000;
        int r = select(0, &rfds, nullptr, nullptr, &tv);
        if (r == 0)
        {
            if (!blocking)
                return false;
            continue;
        }
        if (r < 0)
        {
            _close_client();
            if (!blocking)
                return false;
            continue;
        }
        char buf[4096];
        int n = recv((SOCKET)m_client_sock, buf, sizeof(buf), 0);
        if (n <= 0)
        {
            _close_client();
            if (!blocking)
                return false;
            continue;
        }
        m_recv_buf.append(buf, (size_t)n);
#else
        pollfd pfd;
        pfd.fd = m_client_sock;
        pfd.events = POLLIN;
        pfd.revents = 0;
        int r = poll(&pfd, 1, timeout_ms);
        if (r == 0)
        {
            if (!blocking)
                return false;
            continue;
        }
        if (r < 0)
        {
            if (errno == EINTR)
                continue;
            _close_client();
            if (!blocking)
                return false;
            continue;
        }
        char buf[4096];
        ssize_t n = recv(m_client_sock, buf, sizeof(buf), 0);
        if (n <= 0)
        {
            if (n < 0 && errno == EINTR)
                continue;
            _close_client();
            if (!blocking)
                return false;
            continue;
        }
        m_recv_buf.append(buf, (size_t)n);
#endif
        if (_try_pop_line(out_line))
            return true;
        if (!blocking)
            return false;
    }
    return false;
}

void HaokeTcpBridge::_close_client()
{
    if (m_client_sock != INVALID_SOCK)
    {
        _close_socket_fd(m_client_sock);
        m_client_sock = INVALID_SOCK;
    }
    m_recv_buf.clear();
}

void HaokeTcpBridge::_close_listen()
{
    if (m_listen_sock != INVALID_SOCK)
    {
        _close_socket_fd(m_listen_sock);
        m_listen_sock = INVALID_SOCK;
    }
    m_bound_port = 0;
}

void HaokeTcpBridge::shutdown()
{
    _close_client();
    _close_listen();
    m_pre_connect_queue.clear();
}
