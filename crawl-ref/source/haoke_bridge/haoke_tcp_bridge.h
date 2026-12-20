#pragma once

#include <atomic>
#include <string>
#include <vector>

// Cross-platform loopback TCP NDJSON bridge for Haoke 3D clients (Godot 4.7 Mobile + UE 5.8 PC).
// Used when USE_HAOKE_BRIDGE is defined in place of Unix-only SOCK_DGRAM sockets.
class HaokeTcpBridge
{
public:
    HaokeTcpBridge();
    ~HaokeTcpBridge();

    // Spec format: "tcp:127.0.0.1:0" or "tcp:0" or "tcp:19840"
    bool listen_and_bind(const std::string &spec);

    // Block until a client connects (or stop requested).
    bool wait_for_client();

    // Returns true if a client is currently connected.
    bool has_client() const;

    // Sends a single UTF-8 JSON line (appends '\n' automatically if missing).
    bool send_line(const std::string &json_line);

    // Receives one complete '\n'-delimited JSON line.
    // If blocking == true, waits until a line arrives, client disconnects, or stop requested.
    // Returns true iff a complete line was placed into out_line.
    bool recv_line(bool blocking, std::string &out_line);

    void shutdown();

    int bound_port() const { return m_bound_port; }

private:
#ifdef _WIN32
    using socket_t = uintptr_t;
    static constexpr socket_t INVALID_SOCK = ~(uintptr_t)0;
#else
    using socket_t = int;
    static constexpr socket_t INVALID_SOCK = -1;
#endif
    socket_t m_listen_sock = INVALID_SOCK;
    socket_t m_client_sock = INVALID_SOCK;
    int m_bound_port = 0;
    std::string m_recv_buf;
    std::vector<std::string> m_pre_connect_queue;

    void _close_client();
    void _close_listen();
    bool _try_pop_line(std::string &out_line);
    bool _accept_if_pending(int timeout_ms);
};

// Global runtime accessors (used by Android GDExtension / standalone CLI)
int haoke_bridge_get_bound_port();
void haoke_bridge_request_stop();
bool haoke_bridge_stop_requested();
void haoke_bridge_reset_stop();
