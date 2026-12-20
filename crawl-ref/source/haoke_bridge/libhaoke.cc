/**
 * @file
 * @brief Clean cross-platform headless console implementation for Haoke 3D bridge.
 *
 * Replaces ncurses (libunix.cc) and Win32 Console (libw32c.cc) when USE_HAOKE_BRIDGE
 * is enabled, routing all input/output cleanly through TilesFramework (tileweb.cc)
 * over the loopback TCP NDJSON bridge.
 */

#include "AppHdr.h"

#ifdef USE_HAOKE_BRIDGE

#include <chrono>
#include <cstdarg>
#include <cstdio>
#include <thread>

#include "cio.h"
#include "colour.h"
#include "coord.h"
#include "dgn-fx.h"
#include "haoke_bridge/haoke_tcp_bridge.h"
#include "haoke_bridge/relic-fx.h"
#include "libconsole.h"
#include "options.h"
#include "state.h"
#include "tileweb.h"
#include "ui.h"
#include "unicode.h"
#include "viewgeom.h"

static constexpr int HAOKE_TERM_COLS = 100;
static constexpr int HAOKE_TERM_LINES = 34;

static int g_cur_x = 1;
static int g_cur_y = 1;
static bool g_cursor_enabled = false;
static bool g_headless_flag = true;
static wint_t g_pending_key = 0;

bool in_headless_mode()
{
    return g_headless_flag;
}

void enter_headless_mode()
{
    g_headless_flag = true;
}

void w32_cancel_waiting_for_input()
{
}

void fakecursorxy(int x, int y)
{
    gotoxy_sys(x, y);
}

void console_startup()
{
    g_headless_flag = true;
    crawl_view.init_geometry();
    ui::resize(crawl_view.termsz.x, crawl_view.termsz.y);
    tiles.resize();
}

void console_shutdown()
{
}

int get_number_of_lines()
{
    return HAOKE_TERM_LINES;
}

int get_number_of_cols()
{
    return HAOKE_TERM_COLS;
}

int num_to_lines(int num)
{
    return num;
}

void clrscr_sys()
{
    g_cur_x = 1;
    g_cur_y = 1;
    tiles.clrscr();
}

void clear_to_end_of_line()
{
    tiles.clear_to_end_of_line();
}

void gotoxy_sys(int x, int y)
{
    g_cur_x = x;
    g_cur_y = y;
    tiles.cgotoxy(x, y);
}

void textcolour(int c)
{
    tiles.textcolour(c);
}

void textbackground(int c)
{
    tiles.textbackground(c);
}

COLOURS default_hover_colour()
{
    return DARKGREY;
}

lib_display_info::lib_display_info()
    : type("haoke-3d-bridge"),
      term("haoke-tcp-ndjson"),
      fg_colors(16),
      bg_colors(16)
{
}

void putwch(char32_t chr)
{
    if (!chr)
        chr = ' ';
    if (chr == '\n')
    {
        g_cur_x = 1;
        g_cur_y++;
    }
    else
    {
        g_cur_x += wcwidth(chr);
        if (g_cur_x > HAOKE_TERM_COLS)
        {
            g_cur_y++;
            g_cur_x -= HAOKE_TERM_COLS;
        }
    }
    char32_t buf[2] = { chr, 0 };
    tiles.put_ucs_string(buf);
}

void cprintf(const char *format, ...)
{
    char buffer[4096];
    va_list argp;
    va_start(argp, format);
    vsnprintf(buffer, sizeof(buffer), format, argp);
    va_end(argp);

    const char *p = buffer;
    while (*p)
    {
        char32_t c = 0;
        int n = utf8towc(&c, p);
        if (n <= 0)
            break;
        putwch(c);
        p += n;
    }
}

int wherex()
{
    return g_cur_x;
}

int wherey()
{
    return g_cur_y;
}

int getch_ck()
{
    tiles.redraw();

    if (g_pending_key)
    {
        wint_t c = g_pending_key;
        g_pending_key = 0;
        return (int)c;
    }

    if (haoke_bridge_stop_requested())
    {
        crawl_state.seen_hups = 1;
        return ESCAPE;
    }

    wint_t c = tiles.await_input([]() { return haoke_bridge_stop_requested(); });
    if (c != 0)
        return (int)c;

    if (haoke_bridge_stop_requested())
    {
        crawl_state.seen_hups = 1;
        return ESCAPE;
    }

    return ESCAPE;
}

bool kbhit()
{
    if (g_pending_key)
        return true;
    wint_t c = tiles.try_await_input();
    if (c != 0)
    {
        g_pending_key = c;
        return true;
    }
    return false;
}

void delay(unsigned int ms)
{
    if (ms == 0)
        return;
    tiles.redraw();
    tiles.flush_messages();
    if (ms > 120)
        ms = 120; // keep headless 3D front-end super snappy
    std::this_thread::sleep_for(std::chrono::milliseconds(ms));
}

void puttext(int x1, int y1, const crawl_view_buffer &vbuf)
{
    const screen_cell_t *cell = vbuf;
    const coord_def size = vbuf.size();
    for (int y = 0; y < size.y; ++y)
    {
        cgotoxy(x1, y1 + y);
        for (int x = 0; x < size.x; ++x)
        {
            put_colour_ch(cell->colour, cell->glyph);
            cell++;
        }
    }
}

void update_screen()
{
    tiles.set_need_redraw();
}

void set_cursor_enabled(bool enabled)
{
    g_cursor_enabled = enabled;
    tiles.set_text_cursor(enabled);
}

bool is_cursor_enabled()
{
    return g_cursor_enabled;
}

void set_mouse_enabled(bool /*enabled*/)
{
}

// Forward real-time DCSS combat/spell VFX events straight over the TCP NDJSON bridge!
void dgn_fx_on_melee_hit(const coord_def &attacker_pos,
                         const coord_def &defender_pos,
                         int damage,
                         bool player_attack,
                         bool crit)
{
    if (!tiles.has_receivers())
        return;
    tiles.send_message(
        "{\"msg\":\"haoke_fx\",\"kind\":\"melee_hit\",\"ax\":%d,\"ay\":%d,\"dx\":%d,\"dy\":%d,\"dmg\":%d,\"player\":%s,\"crit\":%s}",
        attacker_pos.x, attacker_pos.y, defender_pos.x, defender_pos.y,
        damage, player_attack ? "true" : "false", crit ? "true" : "false");
}

void dgn_fx_on_kill(const coord_def &pos, bool player_kill)
{
    if (!tiles.has_receivers())
        return;
    tiles.send_message(
        "{\"msg\":\"haoke_fx\",\"kind\":\"kill\",\"x\":%d,\"y\":%d,\"player\":%s}",
        pos.x, pos.y, player_kill ? "true" : "false");
}

void dgn_fx_on_spell_hit(const coord_def &target_pos, int damage, bool player_cast,
                         const coord_def &caster_pos, DgnFxElement elem)
{
    if (!tiles.has_receivers())
        return;
    const auto *cast = player_cast ? relic_fx::active() : nullptr;
    tiles.send_message(
        "{\"msg\":\"haoke_fx\",\"kind\":\"spell_hit\",\"ax\":%d,\"ay\":%d,\"dx\":%d,\"dy\":%d,\"dmg\":%d,\"player\":%s,\"elem\":%d,\"cast\":%u,\"art\":\"%s\"}",
        caster_pos.x, caster_pos.y, target_pos.x, target_pos.y,
        damage, player_cast ? "true" : "false", (int)elem,
        cast ? cast->id() : 0U, cast ? cast->power() : "");
}

void dgn_fx_on_miss_or_block(const coord_def &target_pos, bool blocked)
{
    if (!tiles.has_receivers())
        return;
    tiles.send_message(
        "{\"msg\":\"haoke_fx\",\"kind\":\"%s\",\"x\":%d,\"y\":%d}",
        blocked ? "block" : "miss", target_pos.x, target_pos.y);
}

void dgn_fx_on_game_message(const string & /*raw_msg*/)
{
}

void haoke_fx_on_ranged(int ax, int ay, int dx, int dy, int dmg,
                        bool player_attack, bool blocked, bool missed,
                        const char *proj)
{
    if (!tiles.has_receivers())
        return;
    tiles.send_message(
        "{\"msg\":\"haoke_fx\",\"kind\":\"ranged_hit\",\"ax\":%d,\"ay\":%d,\"dx\":%d,\"dy\":%d,\"dmg\":%d,\"player\":%s,\"blocked\":%s,\"missed\":%s,\"proj\":\"%s\"}",
        ax, ay, dx, dy, dmg,
        player_attack ? "true" : "false",
        blocked ? "true" : "false",
        missed ? "true" : "false",
        proj ? proj : "arrow");
}

void haoke_fx_on_spell_cast(int ax, int ay, int elem)
{
    if (!tiles.has_receivers())
        return;
    tiles.send_message(
        "{\"msg\":\"haoke_fx\",\"kind\":\"spell_cast\",\"ax\":%d,\"ay\":%d,\"elem\":%d}",
        ax, ay, elem);
}

#endif // USE_HAOKE_BRIDGE
