#include "AppHdr.h"

#ifdef USE_TILE_LOCAL

#include "tilereg-msg.h"

#include "command.h"
#include "libutil.h"
#include "format.h"
#include "macro.h"
#include "tilebuf.h"
#include "tilefont.h"
#include "tiles-build-specific.h"
#include "stringutil.h"
#include "zh-ui.h"

MessageRegion::MessageRegion(FontWrapper *font_arg) :
    TextRegion(font_arg),
    m_overlay(false)
{
}

int MessageRegion::handle_mouse(wm_mouse_event &event)
{
    if (m_overlay)
        return 0;

    // TODO enne - mouse scrolling here should mouse scroll up through
    // the message history in the message pane, without going to the CRT.

    if (!inside(event.px, event.py))
        return 0;

    if (event.event != wm_mouse_event::PRESS || event.button != wm_mouse_event::LEFT)
        return 0;

    if (mouse_control::current_mode() != MOUSE_MODE_COMMAND)
        return 0;

    return encode_command_as_key(CMD_REPLAY_MESSAGES);
}

bool MessageRegion::update_tip_text(string& tip)
{
    if (mouse_control::current_mode() != MOUSE_MODE_COMMAND)
        return false;

    tip = zh_ui_active() ? "[点击] 浏览历史消息" : "[L-Click] Browse message history";
    return true;
}

void MessageRegion::set_overlay(bool is_overlay, const VColour &col)
{
    m_overlay = is_overlay;
    m_overlay_col = col;
}

void MessageRegion::render()
{
#ifdef DEBUG_TILES_REDRAW
    cprintf("rendering MessageRegion\n");
#endif
    int idx = -1;
    char32_t char_back = 0;
    uint8_t col_back = 0;

    if (!m_overlay && !m_alt_text.empty())
    {
        coord_def min_pos(sx, sy);
        coord_def max_pos(ex, ey);
        // these hover strings never use the last line
        formatted_string parsed = formatted_string::parse_string(m_alt_text);
        if (zh_ui_active())
            parsed = zh_translate_formatted(parsed);
        formatted_string text = m_font->split(parsed,
                ex-sx-2*ox, ey-sy-2*oy-m_font->char_height());
        if (ends_with(text, ".."))
            text = text.substr_bytes(0, text.tostring().find_last_of('\n')) + "\n...";

        m_font->render_string(sx + ox, sy + oy, text);
        return;
    }

    if (!m_overlay && this == TextRegion::cursor_region && cursor_x > 0 && cursor_y > 0)
    {
        idx = cursor_x + mx * cursor_y;
        char_back = cbuf[idx];
        col_back  = abuf[idx];

        cbuf[idx] = '_';
        abuf[idx] = WHITE;
    }

    int text_pad_x = 0;
    int text_pad_y = 0;

    if (m_overlay)
    {
        int height;
        bool found = false;
        for (height = my; height > 0; height--)
        {
            char32_t *buf = &cbuf[mx * (height - 1)];
            for (int x = 0; x < mx; x++)
            {
                if (buf[x] != ' ')
                {
                    found = true;
                    break;
                }
            }

            if (found)
                break;
        }

        if (height > 0)
        {
            const int text_h = height * m_font->char_height();
            text_pad_x = 16;
            text_pad_y = 9;

            const int bx0 = sx;
            const int by0 = sy;
            const int bx1 = ex;
            const int by1 = sy + text_h + text_pad_y * 2;

            glmanager->reset_transform();

            ShapeBuffer buff;
            // Deep soft outer drop shadow for floating 3D plaque feel
            buff.add(bx0 - 4, by0 - 1, bx1 + 5, by1 + 6, VColour(2, 4, 8, 155));
            // Outer beveled bronze-gold metallic frame
            buff.add(bx0, by0, bx1, by1, VColour(216, 178, 102, 245));
            // Top metallic specular highlight rim
            buff.add(bx0 + 1, by0, bx1 - 1, by0 + 2, VColour(255, 232, 162, 240));
            // Engraved dark wrought-iron groove
            buff.add(bx0 + 2, by0 + 2, bx1 - 2, by1 - 2, VColour(30, 26, 24, 250));
            // Fine inner antique-gold trim
            buff.add(bx0 + 4, by0 + 4, bx1 - 4, by1 - 4, VColour(156, 122, 66, 225));
            // Translucent deep obsidian-slate plaque body (harmonizes with 2.5D cold-slate dungeon)
            buff.add(bx0 + 5, by0 + 5, bx1 - 5, by1 - 5, VColour(16, 19, 25, 228));
            // Subtle warm golden top inner sheen & bottom shadow bevel
            buff.add(bx0 + 5, by0 + 5, bx1 - 5, min(by1 - 5, by0 + 10), VColour(224, 184, 104, 40));
            buff.add(bx0 + 5, max(by0 + 5, by1 - 9), bx1 - 5, by1 - 5, VColour(4, 6, 10, 88));
            // Decorative left & right gilded accent bars inside plaque
            buff.add(bx0 + 8, by0 + 9, bx0 + 11, by1 - 9, VColour(228, 188, 104, 232));
            buff.add(bx1 - 11, by0 + 9, bx1 - 8, by1 - 9, VColour(170, 136, 74, 145));
            // Corner bright-gold rivets with dark seated halos
            const VColour rivet_dark(42, 30, 16, 240);
            const VColour rivet(252, 224, 146, 252);
            buff.add(bx0 + 2, by0 + 2, bx0 + 8, by0 + 8, rivet_dark);
            buff.add(bx1 - 8, by0 + 2, bx1 - 2, by0 + 8, rivet_dark);
            buff.add(bx0 + 2, by1 - 8, bx0 + 8, by1 - 2, rivet_dark);
            buff.add(bx1 - 8, by1 - 8, bx1 - 2, by1 - 2, rivet_dark);
            buff.add(bx0 + 3, by0 + 3, bx0 + 7, by0 + 7, rivet);
            buff.add(bx1 - 7, by0 + 3, bx1 - 3, by0 + 7, rivet);
            buff.add(bx0 + 3, by1 - 7, bx0 + 7, by1 - 3, rivet);
            buff.add(bx1 - 7, by1 - 7, bx1 - 3, by1 - 3, rivet);
            buff.draw();
        }

        // Replace legacy terminal turn-separator '_' at column 0 with clean space inside framed dialogue box
        for (int r = 0; r < my; ++r)
        {
            if (cbuf[r * mx] == '_')
                cbuf[r * mx] = ' ';
        }
    }

    m_font->render_textblock(sx + ox + text_pad_x, sy + oy + text_pad_y, cbuf, abuf, mx, my, m_overlay);

    if (idx >= 0)
    {
        cbuf[idx] = char_back;
        abuf[idx] = col_back;
    }
}

#endif
