#include "AppHdr.h"
#include "dgn-iso25d.h"

#ifdef USE_TILE_LOCAL
#ifdef USE_GL

#include <algorithm>
#include <cmath>
#include <vector>

#include "cloud.h"
#include "colour.h"
#include "dgn-fx.h"
#include "env.h"
#include "files.h"
#include "glwrapper.h"
#include "monster.h"
#include "options.h"
#include "player.h"
#include "rltiles/tiledef-dngn.h"
#include "rltiles/tiledef-icons.h"
#include "rltiles/tiledef-main.h"
#include "rltiles/tiledef-player.h"
#include "state.h"
#include "terrain.h"
#include "tile-flags.h"
#include "tilemcache.h"
#include "tilepick.h"
#include "tiles-build-specific.h"
#include "tiletex.h"
#include "windowmanager.h"

#ifdef USE_SDL
# ifdef USE_GLES
#  ifdef __ANDROID__
#   include <SDL.h>
#  else
#   include <SDL2/SDL.h>
#   include <SDL_gles.h>
#  endif
#  include <GLES/gl.h>
# else
#  include <SDL_opengl.h>
# endif
#endif

namespace {

static constexpr float kPi = 3.14159265358979323846f;

struct IsoCamera
{
    int sx = 0;
    int sy = 0;
    int w = 1080;
    int h = 1920;
    float origin_x = 540.0f;
    float origin_y = 960.0f;
    float center_gx = 0.0f;
    float center_gy = 0.0f;
    float tw = 128.0f; // isometric diamond width in logical px
    float th = 64.0f;  // isometric diamond height (tw * 0.5)
    float wall_h = 88.0f; // full 3D wall elevation in logical px
    bool valid = false;
};

static IsoCamera s_cam;

// Fast dynamic OpenGL ES 1.1 triangle batcher (arbitrary quads, polygons, radial fans)
class IsoBatch
{
public:
    void begin(const GenericTexture *tex, bool additive = false)
    {
        if ((m_tex != tex || m_additive != additive) && !m_pos.empty())
            flush();
        m_tex = tex;
        m_additive = additive;
    }

    void add_tri(float x0, float y0, float u0, float v0, const VColour &c0,
                 float x1, float y1, float u1, float v1, const VColour &c1,
                 float x2, float y2, float u2, float v2, const VColour &c2)
    {
        m_pos.emplace_back(x0, y0, 0.0f);
        m_pos.emplace_back(x1, y1, 0.0f);
        m_pos.emplace_back(x2, y2, 0.0f);
        if (m_tex)
        {
            m_uv.emplace_back(u0, v0);
            m_uv.emplace_back(u1, v1);
            m_uv.emplace_back(u2, v2);
        }
        m_col.push_back(c0);
        m_col.push_back(c1);
        m_col.push_back(c2);
        if (m_pos.size() >= 18000)
            flush();
    }

    // Add an arbitrary 4-corner textured or untextured quad (p0=TL, p1=TR, p2=BR, p3=BL)
    // Optional slight outward expansion (expand_px) eliminates 1px subpixel hairline seams.
    void add_quad(float x0, float y0, float x1, float y1,
                  float x2, float y2, float x3, float y3,
                  float u0, float v0, float u1, float v1,
                  const VColour &col, float expand_px = 0.0f)
    {
        if (expand_px > 0.0f)
        {
            const float cx = (x0 + x1 + x2 + x3) * 0.25f;
            const float cy = (y0 + y1 + y2 + y3) * 0.25f;
            auto push_out = [cx, cy, expand_px](float &px, float &py) {
                const float dx = px - cx;
                const float dy = py - cy;
                const float d = sqrtf(dx * dx + dy * dy);
                if (d > 0.001f)
                {
                    px += (dx / d) * expand_px;
                    py += (dy / d) * expand_px;
                }
            };
            push_out(x0, y0);
            push_out(x1, y1);
            push_out(x2, y2);
            push_out(x3, y3);
        }

        // Triangle 1: p0 -> p1 -> p2, Triangle 2: p0 -> p2 -> p3
        add_tri(x0, y0, u0, v0, col,
                x1, y1, u1, v0, col,
                x2, y2, u1, v1, col);
        add_tri(x0, y0, u0, v0, col,
                x2, y2, u1, v1, col,
                x3, y3, u0, v1, col);
    }

    void add_quad_grad(float x0, float y0, float x1, float y1,
                       float x2, float y2, float x3, float y3,
                       const VColour &c0, const VColour &c1,
                       const VColour &c2, const VColour &c3)
    {
        add_tri(x0, y0, 0, 0, c0,
                x1, y1, 0, 0, c1,
                x2, y2, 0, 0, c2);
        add_tri(x0, y0, 0, 0, c0,
                x2, y2, 0, 0, c2,
                x3, y3, 0, 0, c3);
    }

    // Smooth radial elliptical gradient disc (for volumetric torchlights & contact shadows)
    void add_ellipse_radial(float cx, float cy, float rx, float ry,
                            const VColour &center_col, const VColour &edge_col,
                            int segs = 18)
    {
        for (int i = 0; i < segs; ++i)
        {
            const float a0 = (2.0f * kPi * i) / segs;
            const float a1 = (2.0f * kPi * (i + 1)) / segs;
            add_tri(cx, cy, 0, 0, center_col,
                    cx + cosf(a0) * rx, cy + sinf(a0) * ry, 0, 0, edge_col,
                    cx + cosf(a1) * rx, cy + sinf(a1) * ry, 0, 0, edge_col);
        }
    }

    // Smooth elliptical outline ring (for hero golden ring & enemy crimson target ring)
    void add_ellipse_ring(float cx, float cy, float rx_in, float ry_in,
                          float rx_out, float ry_out,
                          const VColour &col, int segs = 22)
    {
        for (int i = 0; i < segs; ++i)
        {
            const float a0 = (2.0f * kPi * i) / segs;
            const float a1 = (2.0f * kPi * (i + 1)) / segs;
            const float c0 = cosf(a0), s0 = sinf(a0);
            const float c1 = cosf(a1), s1 = sinf(a1);
            add_quad(cx + c0 * rx_in,  cy + s0 * ry_in,
                     cx + c0 * rx_out, cy + s0 * ry_out,
                     cx + c1 * rx_out, cy + s1 * ry_out,
                     cx + c1 * rx_in,  cy + s1 * ry_in,
                     0, 0, 0, 0, col);
        }
    }

    void flush()
    {
        if (m_pos.empty())
            return;

        GLState state;
        state.array_vertex = true;
        state.array_texcoord = (m_tex != nullptr);
        state.array_colour = true;
        state.blend = true;
        state.texture = (m_tex != nullptr);
        state.depthtest = false;
        state.alphatest = false;
        glmanager->set(state);

        if (m_tex)
            m_tex->bind();

        if (m_additive)
            glBlendFunc(GL_SRC_ALPHA, GL_ONE);
        else
            glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);

        glVertexPointer(3, GL_FLOAT, 0, &m_pos[0]);
        if (m_tex)
            glTexCoordPointer(2, GL_FLOAT, 0, &m_uv[0]);
        glColorPointer(4, GL_UNSIGNED_BYTE, 0, &m_col[0]);

        glDrawArrays(GL_TRIANGLES, 0, (GLsizei)m_pos.size());

        if (m_additive)
            glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);

        m_pos.clear();
        m_uv.clear();
        m_col.clear();
    }

private:
    const GenericTexture *m_tex = nullptr;
    bool m_additive = false;
    vector<GLW_3VF> m_pos;
    vector<GLW_2VF> m_uv;
    vector<VColour> m_col;
};

static GenericTexture s_iso_creatures_tex;
static GenericTexture s_iso_props_tex;
static GenericTexture s_iso_terrain_tex;
static bool s_iso_hd_loaded = false;
static bool s_iso_creatures_ok = false;
static bool s_iso_props_ok = false;
static bool s_iso_terrain_ok = false;

static void _ensure_iso_hd_textures()
{
    if (s_iso_hd_loaded)
        return;
    s_iso_hd_loaded = true;
    // wm->load_texture automatically resolves files inside dat/tiles/ just like floor.png & player.png
    s_iso_creatures_ok = s_iso_creatures_tex.load_texture("iso_creatures_hd.png", MIPMAP_NONE, nullptr, false);
    s_iso_props_ok = s_iso_props_tex.load_texture("iso_props_hd.png", MIPMAP_NONE, nullptr, false);
    s_iso_terrain_ok = s_iso_terrain_tex.load_texture("iso_terrain_hd.png", MIPMAP_NONE, nullptr, false);
}

static inline unsigned int _coord_hash(int x, int y)
{
    unsigned int h = (unsigned int)(x * 374761393) ^ (unsigned int)(y * 668265263);
    h = (h ^ (h >> 13)) * 1274126177u;
    return h ^ (h >> 16);
}

// 4x4 iso_terrain_hd.png UV helper with tight bleed guard
static void _terrain_uv(int slot, float &u0, float &v0, float &u1, float &v1)
{
    const int c = slot & 3;
    const int r = (slot >> 2) & 3;
    constexpr float step = 0.25f;
    constexpr float pad = 0.0045f;
    u0 = c * step + pad;
    v0 = r * step + pad;
    u1 = (c + 1) * step - pad;
    v1 = (r + 1) * step - pad;
}

// Draw a 2.5D diamond floor using the 256x256/cell iso_terrain_hd.png atlas (with optional 90-deg UV rotation)
static void _draw_terrain_diamond(IsoBatch &batch, int slot,
                                  float gx, float gy, float gz,
                                  const VColour &col, int rot90 = 0, float expand_px = 0.85f)
{
    float u0, v0, u1, v1;
    _terrain_uv(slot, u0, v0, u1, v1);

    float nx, ny, ex, ey, sx, sy, wx, wy;
    dgn_iso_grid_to_screen(gx,        gy,        gz, nx, ny);
    dgn_iso_grid_to_screen(gx + 1.0f, gy,        gz, ex, ey);
    dgn_iso_grid_to_screen(gx + 1.0f, gy + 1.0f, gz, sx, sy);
    dgn_iso_grid_to_screen(gx,        gy + 1.0f, gz, wx, wy);

    if (expand_px > 0.0f)
    {
        const float cx = (nx + ex + sx + wx) * 0.25f;
        const float cy = (ny + ey + sy + wy) * 0.25f;
        auto push_out = [cx, cy, expand_px](float &px, float &py) {
            const float dx = px - cx;
            const float dy = py - cy;
            const float d = sqrtf(dx * dx + dy * dy);
            if (d > 0.001f)
            {
                px += (dx / d) * expand_px;
                py += (dy / d) * expand_px;
            }
        };
        push_out(nx, ny);
        push_out(ex, ey);
        push_out(sx, sy);
        push_out(wx, wy);
    }

    // 4 UV corners rotated cleanly by rot90 (0..3) to eliminate repeating stone patterns
    float cu[4] = {u0, u1, u1, u0};
    float cv[4] = {v0, v0, v1, v1};
    const int k = rot90 & 3;

    batch.begin(&s_iso_terrain_tex);
    batch.add_tri(nx, ny, cu[k],         cv[k],         col,
                  ex, ey, cu[(k+1) & 3], cv[(k+1) & 3], col,
                  sx, sy, cu[(k+2) & 3], cv[(k+2) & 3], col);
    batch.add_tri(nx, ny, cu[k],         cv[k],         col,
                  sx, sy, cu[(k+2) & 3], cv[(k+2) & 3], col,
                  wx, wy, cu[(k+3) & 3], cv[(k+3) & 3], col);
}

// Draw a thin crisp architectural bevel highlight segment between two points
static void _draw_bevel_edge(IsoBatch &batch, float x0, float y0, float x1, float y1,
                             float thickness, const VColour &col)
{
    const float dx = x1 - x0;
    const float dy = y1 - y0;
    const float len = sqrtf(dx * dx + dy * dy);
    if (len < 0.5f)
        return;
    const float nx = (-dy / len) * (thickness * 0.5f);
    const float ny = ( dx / len) * (thickness * 0.5f);
    batch.add_quad(x0 + nx, y0 + ny,
                   x1 + nx, y1 + ny,
                   x1 - nx, y1 - ny,
                   x0 - nx, y0 - ny,
                   0, 0, 0, 0, col);
}

// Returns cell index (0..15) inside 4x4 iso_creatures_hd.png, or -1 if fallback to player.png
static int _hd_creature_slot(tileidx_t idx, const monster *mon = nullptr)
{
    // All zombie variants share the dedicated 256x256 armored rotting zombie sprite (slot 13)
    if (mon && mon->type == MONS_ZOMBIE)
        return 13;

    switch (idx)
    {
    case TILEP_BASE_HUMAN:
    case TILEP_PLAYER:
        return 0; // Heavy armored wolf-shield hero
    case TILEP_MONS_GOBLIN:
    case TILEP_MONS_GOBLIN_RIDER:
    case TILEP_MONS_GOBLIN_RIDER_GOOD_SPEAR:
    case TILEP_MONS_GOBLIN_RIDER_SPEARLESS:
        return 1; // Goblin scout
    case TILEP_MONS_HOBGOBLIN:
        return 2; // Hobgoblin brute
    case TILEP_MONS_QUOKKA:
        return 3; // Quokka
    case TILEP_MONS_ORC:
    case TILEP_MONS_ORC_WARRIOR:
    case TILEP_MONS_ORC_KNIGHT:
    case TILEP_MONS_ORC_WARLORD:
        return 4; // Armored Orc Warrior
    case TILEP_MONS_ADDER:
        return 5; // Emerald Viper
    case TILEP_MONS_JACKAL:
    case TILEP_MONS_HOUND:
        return 6; // Dungeon Jackal
    case TILEP_MONS_DRAUGR_MEDIUM:
    case TILEP_MONS_DRAUGR_SMALL:
    case TILEP_MONS_DRAUGR_LARGE:
    case TILEP_MONS_WIGHT:
        return 7; // Armored Skeleton Warrior
    // Wave 2 (rows 2-3): 8 most frequent early-dungeon creatures
    case TILEP_MONS_RAT:
    case TILEP_MONS_RIVER_RAT:
    case TILEP_MONS_HELL_RAT:
        return 8; // Giant red-eyed dungeon rat
    case TILEP_MONS_FRILLED_LIZARD:
    case TILEP_MONS_IGUANA:
    case TILEP_MONS_BULLFROG:
        return 9; // Frilled lizard
    case TILEP_MONS_BAT:
    case TILEP_MONS_VAMPIRE_BAT:
    case TILEP_MONS_VAMPIRE_BAT_GREEN:
    case TILEP_MONS_VAMPIRE_BAT_ORANGE:
    case TILEP_MONS_VAMPIRE_BAT_RED:
    case TILEP_MONS_VAMPIRE_BAT_PURPLE:
    case TILEP_MONS_VAMPIRE_BAT_BLUE:
        return 10; // Violet-winged vampire bat
    case TILEP_MONS_KOBOLD:
    case TILEP_MONS_KOBOLD_BRIGAND:
    case TILEP_MONS_KOBOLD_DEMONOLOGIST:
    case TILEP_MONS_KOBOLD_BLASTMINER:
    case TILEP_MONS_KOBOLD_FLESHCRAFTER:
    case TILEP_MONS_KOBOLD_GEOMANCER:
        return 11; // Hooded dagger kobold
    case TILEP_MONS_JELLY:
    case TILEP_MONS_SLIME_CREATURE:
    case TILEP_MONS_SLIME_CREATURE_1:
    case TILEP_MONS_SLIME_CREATURE_2:
    case TILEP_MONS_SLIME_CREATURE_3:
    case TILEP_MONS_SLIME_CREATURE_4:
        return 12; // Glowing acid-green dungeon slime
    case TILEP_MONS_BALL_PYTHON:
    case TILEP_MONS_WATER_MOCCASIN:
        return 14; // Amber-patterned ball python
    case TILEP_MONS_CRIMSON_IMP:
    case TILEP_MONS_SHADOW_IMP:
    case TILEP_MONS_WHITE_IMP:
        return 15; // Crimson winged imp
    default:
        return -1;
    }
}

static void _draw_sheet_billboard(IsoBatch &batch, const GenericTexture &tex,
                                  int cols, int rows, int slot,
                                  float cx, float foot_y, float width, float height,
                                  const VColour &col, bool flip_x = false)
{
    const int c = slot % cols;
    const int r = slot / cols;
    const float du = 1.0f / (float)cols;
    const float dv = 1.0f / (float)rows;
    const float pad = 0.002f;
    float u0 = c * du + pad;
    float u1 = (c + 1) * du - pad;
    const float v0 = r * dv + pad;
    const float v1 = (r + 1) * dv - pad;
    if (flip_x)
        std::swap(u0, u1);
    batch.begin(&tex);
    const float x0 = cx - width * 0.5f;
    const float x1 = cx + width * 0.5f;
    const float y0 = foot_y - height;
    const float y1 = foot_y;
    batch.add_quad(x0, y0, x1, y0, x1, y1, x0, y1, u0, v0, u1, v1, col, 0.0f);
}

static bool _get_tile_uv(const TilesTexture &tex, tileidx_t idx,
                         float &u0, float &v0, float &u1, float &v1)
{
    float psx = 0, psy = 0, pex = 0, pey = 0;
    return tex.get_coords(idx, 0, 0, psx, psy, pex, pey, u0, v0, u1, v1, false);
}

static inline VColour _scale_col(unsigned char r, unsigned char g, unsigned char b,
                                 unsigned char a, float mult)
{
    auto clamp255 = [](float v) -> unsigned char {
        return (unsigned char)(v < 0.0f ? 0 : (v > 255.0f ? 255 : (int)v));
    };
    return VColour(clamp255(r * mult), clamp255(g * mult), clamp255(b * mult), a);
}

static bool _is_cell_wall_like(const coord_def &gc)
{
    if (!in_bounds(gc))
        return false;
    const bool vis = you.see_cell(gc);
    if (!vis && !env.map_knowledge(gc).seen())
        return false;
    const dungeon_feature_type f = vis ? env.grid(gc) : env.map_knowledge(gc).feat();
    return feat_is_wall(f);
}

static bool _is_cell_walkable_seen(const coord_def &gc)
{
    if (!in_bounds(gc))
        return false;
    const bool vis = you.see_cell(gc);
    if (!vis && !env.map_knowledge(gc).seen())
        return false;
    const dungeon_feature_type f = vis ? env.grid(gc) : env.map_knowledge(gc).feat();
    return f != DNGN_UNSEEN && !feat_is_wall(f);
}

static bool _is_upright_feat(dungeon_feature_type f)
{
    return feat_is_door(f) || feat_is_altar(f) || feat_is_fountain(f)
           || feat_is_statuelike(f) || feat_is_tree(f)
           || f == DNGN_ENTER_SHOP || f == DNGN_ABANDONED_SHOP
           || f == DNGN_STONE_ARCH;
}

static void _draw_billboard_tile(IsoBatch &batch, const TilesTexture &tex,
                                 tileidx_t idx, float cx, float foot_y,
                                 float width, float height, const VColour &col)
{
    float u0, v0, u1, v1;
    if (!_get_tile_uv(tex, idx, u0, v0, u1, v1))
        return;
    batch.begin(&tex);
    const float x0 = cx - width * 0.5f;
    const float x1 = cx + width * 0.5f;
    const float y0 = foot_y - height;
    const float y1 = foot_y;
    batch.add_quad(x0, y0, x1, y0, x1, y1, x0, y1, u0, v0, u1, v1, col, 0.0f);
}

static void _draw_diamond_tile(IsoBatch &batch, const TilesTexture &tex,
                               tileidx_t idx, float gx, float gy, float gz,
                               const VColour &col, float expand_px = 0.75f)
{
    float u0, v0, u1, v1;
    if (!_get_tile_uv(tex, idx, u0, v0, u1, v1))
        return;
    float nx, ny, ex, ey, sx, sy, wx, wy;
    dgn_iso_grid_to_screen(gx,        gy,        gz, nx, ny);
    dgn_iso_grid_to_screen(gx + 1.0f, gy,        gz, ex, ey);
    dgn_iso_grid_to_screen(gx + 1.0f, gy + 1.0f, gz, sx, sy);
    dgn_iso_grid_to_screen(gx,        gy + 1.0f, gz, wx, wy);
    batch.begin(&tex);
    batch.add_quad(nx, ny, ex, ey, sx, sy, wx, wy, u0, v0, u1, v1, col, expand_px);
}

} // namespace

bool dgn_iso_is_active()
{
#ifdef __ANDROID__
    return dgn_fx_in_dungeon_mode()
           && Options.tile_display_mode == "tiles"
           && !tiles.get_map_display();
#else
    return false;
#endif
}

void dgn_iso_update_camera(int region_sx, int region_sy,
                           int region_w, int region_h,
                           int cell_dx, int cell_dy,
                           int cx_to_gx, int cy_to_gy,
                           int view_w, int view_h)
{
    UNUSED(cell_dy);
    s_cam.sx = region_sx;
    s_cam.sy = region_sy;
    s_cam.w = max(1, region_w);
    s_cam.h = max(1, region_h);

    // Center precisely on viewport center (which tracks player & scrolling smoothly)
    s_cam.center_gx = (float)cx_to_gx + (float)view_w * 0.5f;
    s_cam.center_gy = (float)cy_to_gy + (float)view_h * 0.5f;

    // Slight vertical shift down in portrait so the top HUD + dialogue box never crowds the hero
    const bool is_portrait = (region_h > region_w);
    float shake_x = 0.0f, shake_y = 0.0f;
    dgn_fx_get_shake_offset(shake_x, shake_y);
    s_cam.origin_x = (float)region_sx + (float)region_w * 0.5f + shake_x;
    s_cam.origin_y = (float)region_sy + (float)region_h * (is_portrait ? 0.49f : 0.52f) + shake_y;

    // Responsive 2.5D diamond scale linked to DCSS zoom (cell_dx)
    const float min_side = (float)min(region_w, region_h);
    const float base_tw = max((float)cell_dx * 1.42f, min_side * (is_portrait ? 0.135f : 0.145f));
    s_cam.tw = max(78.0f, min(220.0f, base_tw));
    s_cam.th = s_cam.tw * 0.50f;
    s_cam.wall_h = s_cam.th * 1.48f;
    s_cam.valid = true;
}

void dgn_iso_grid_to_screen(float gx, float gy, float gz_tiles,
                            float &out_px, float &out_py)
{
    const float rx = gx - s_cam.center_gx;
    const float ry = gy - s_cam.center_gy;
    out_px = s_cam.origin_x + (rx - ry) * (s_cam.tw * 0.5f);
    out_py = s_cam.origin_y + (rx + ry) * (s_cam.th * 0.5f) - gz_tiles * s_cam.wall_h;
}

bool dgn_iso_screen_to_grid(int screen_px, int screen_py,
                            int &out_gx, int &out_gy)
{
    if (!s_cam.valid || s_cam.tw <= 1.0f || s_cam.th <= 1.0f)
        return false;
    const float u = ((float)screen_px - s_cam.origin_x) / (s_cam.tw * 0.5f);
    const float v = ((float)screen_py - s_cam.origin_y) / (s_cam.th * 0.5f);
    const float gx = s_cam.center_gx + 0.5f * (u + v);
    const float gy = s_cam.center_gy + 0.5f * (v - u);
    out_gx = (int)floorf(gx);
    out_gy = (int)floorf(gy);
    return true;
}

float dgn_iso_tile_width()
{
    return s_cam.tw;
}

float dgn_iso_tile_height()
{
    return s_cam.th;
}

void dgn_iso_render_dungeon(const ImageManager *im,
                            const crawl_view_buffer &vbuf,
                            int cx_to_gx, int cy_to_gy,
                            const coord_def &mouse_cursor,
                            const coord_def &tut_cursor,
                            const coord_def &map_cursor)
{
    if (!im || vbuf.empty() || !s_cam.valid)
        return;

    _ensure_iso_hd_textures();

    const int view_w = vbuf.size().x;
    const int view_h = vbuf.size().y;
    const unsigned int now = wm ? wm->get_ticks() : 0;
    const float pulse = 0.5f + 0.5f * sinf(now * 0.0040f);
    const float flicker = 0.5f + 0.30f * sinf(now * 0.0095f) + 0.20f * cosf(now * 0.0173f);

    const TilesTexture &tex_floor  = im->get_texture(TEX_FLOOR);
    const TilesTexture &tex_wall   = im->get_texture(TEX_WALL);
    const TilesTexture &tex_feat   = im->get_texture(TEX_FEAT);
    const TilesTexture &tex_player = im->get_texture(TEX_PLAYER);
    const TilesTexture &tex_main   = im->get_texture(TEX_DEFAULT);
    const TilesTexture &tex_icons  = im->get_texture(TEX_ICONS);

    const coord_def ppos = you.pos();
    const float tw = s_cam.tw;
    const float th = s_cam.th;
    const float pad_x = tw * 1.5f;
    const float pad_y = s_cam.wall_h * 2.2f;

    IsoBatch batch;

    // --- PASS 0: Subtle subterranean slate-blue atmospheric ambient vignette behind the dungeon ---
    batch.begin(nullptr);
    batch.add_ellipse_radial(s_cam.origin_x, s_cam.origin_y,
                             s_cam.w * 0.65f, s_cam.h * 0.55f,
                             VColour(22, 28, 44, 105), VColour(4, 5, 10, 0), 24);
    batch.flush();

    // --- PASS 1: 2.5D Isometric Diamond Floors ---
    for (int vy = 0; vy < view_h; ++vy)
    {
        for (int vx = 0; vx < view_w; ++vx)
        {
            const coord_def gc(vx + cx_to_gx, vy + cy_to_gy);
            if (!in_bounds(gc))
                continue;
            const screen_cell_t &sc = vbuf[view_w * vy + vx];
            const tileidx_t bg_idx = sc.tile.bg & TILE_FLAG_MASK;
            if (!bg_idx || bg_idx == TILE_DNGN_UNSEEN)
                continue;

            const bool vis = you.see_cell(gc);
            const dungeon_feature_type feat = vis ? env.grid(gc) : env.map_knowledge(gc).feat();
            if (feat == DNGN_UNSEEN || feat_is_wall(feat))
                continue;

            float cx, cy;
            dgn_iso_grid_to_screen((float)gc.x + 0.5f, (float)gc.y + 0.5f, 0.0f, cx, cy);
            if (cx < s_cam.sx - pad_x || cx > s_cam.sx + s_cam.w + pad_x
                || cy < s_cam.sy - pad_y || cy > s_cam.sy + s_cam.h + pad_y)
                continue;

            const float dist = sqrtf((float)((gc.x - ppos.x) * (gc.x - ppos.x)
                                           + (gc.y - ppos.y) * (gc.y - ppos.y)));
            const unsigned int fh = _coord_hash(gc.x, gc.y);
            const float tone_var = 0.94f + (float)(fh & 7u) * 0.015f; // subtle organic flagstone tonal shift
            VColour col;
            if (vis)
            {
                const float fall = max(0.0f, 1.0f - dist / 8.2f);
                const float warm = fall * fall;
                const float r = min(255.0f, (204.0f + warm * (51.0f + flicker * 6.0f)) * tone_var);
                const float g = min(255.0f, (212.0f + warm * (38.0f + flicker * 4.0f)) * tone_var);
                const float b = min(255.0f, (228.0f + warm * 14.0f) * tone_var);
                col = VColour((unsigned char)r, (unsigned char)g, (unsigned char)b, 255);
            }
            else
            {
                col = VColour(94, 106, 134, 255);
            }

            if (s_iso_terrain_ok)
            {
                // Native 256x256 2.5D flagstones, deep/shallow water caustics, stairs & trapdoors
                if (feat_is_water(feat))
                {
                    const VColour wcol = vis
                        ? (feat == DNGN_SHALLOW_WATER ? VColour(235, 250, 255, 255) : VColour(185, 218, 245, 255))
                        : VColour(74, 96, 126, 255);
                    _draw_terrain_diamond(batch, 15, (float)gc.x, (float)gc.y, 0.0f, wcol, (int)(fh & 3u), 0.90f);
                }
                else
                {
                    // Natural weighted blend of 4 hand-painted flagstone variants
                    const unsigned int fmod20 = (fh >> 4) % 20u;
                    int fslot = 0; // carved slate flagstones (65%)
                    if (fmod20 >= 13u && fmod20 <= 15u)      fslot = 1; // cracked mossy flagstones (15%)
                    else if (fmod20 >= 16u && fmod20 <= 18u) fslot = 3; // damp pebbled flagstones (15%)
                    else if (fmod20 == 19u)                  fslot = 2; // ornate bronze-inlaid hall tile (5%)
                    _draw_terrain_diamond(batch, fslot, (float)gc.x, (float)gc.y, 0.0f, col, (int)((fh >> 2) & 3u), 0.90f);

                    // Flush HD floor features (stairs, exit, escape hatches)
                    if (feat_is_stone_stair_down(feat))
                        _draw_terrain_diamond(batch, 12, (float)gc.x, (float)gc.y, 0.0f, col, 0, 0.78f);
                    else if (feat_is_stone_stair_up(feat) || feat == DNGN_EXIT_DUNGEON)
                        _draw_terrain_diamond(batch, 13, (float)gc.x, (float)gc.y, 0.0f, col, 0, 0.78f);
                    else if (feat == DNGN_ESCAPE_HATCH_DOWN)
                        _draw_terrain_diamond(batch, 14, (float)gc.x, (float)gc.y, 0.0f, col, 0, 0.78f);
                    else if (bg_idx >= TILE_WALL_MAX && bg_idx < TILE_FEAT_MAX && !_is_upright_feat(feat))
                        _draw_diamond_tile(batch, tex_feat, bg_idx, (float)gc.x, (float)gc.y, 0.0f, col, 0.70f);
                }
            }
            else
            {
                // Fallback to legacy floor.png
                tileidx_t floor_tile = TILE_FLOOR_NORMAL;
                if (bg_idx < TILE_FLOOR_MAX)
                    floor_tile = bg_idx;
                else if (sc.tile.flv.floor > 0 && sc.tile.flv.floor < TILE_FLOOR_MAX)
                    floor_tile = sc.tile.flv.floor;
                _draw_diamond_tile(batch, tex_floor, floor_tile, (float)gc.x, (float)gc.y, 0.0f, col, 0.85f);

                if (bg_idx >= TILE_WALL_MAX && bg_idx < TILE_FEAT_MAX && !_is_upright_feat(feat))
                    _draw_diamond_tile(batch, tex_feat, bg_idx, (float)gc.x, (float)gc.y, 0.0f, col, 0.70f);
            }
        }
    }
    batch.flush();

    // --- PASS 2: 2.5D Wall-Base Ambient Occlusion Contact Shadows on Diamond Floors ---
    batch.begin(nullptr);
    for (int vy = 0; vy < view_h; ++vy)
    {
        for (int vx = 0; vx < view_w; ++vx)
        {
            const coord_def gc(vx + cx_to_gx, vy + cy_to_gy);
            if (!_is_cell_walkable_seen(gc))
                continue;

            float cx, cy;
            dgn_iso_grid_to_screen((float)gc.x + 0.5f, (float)gc.y + 0.5f, 0.0f, cx, cy);
            if (cx < s_cam.sx - pad_x || cx > s_cam.sx + s_cam.w + pad_x
                || cy < s_cam.sy - pad_y || cy > s_cam.sy + s_cam.h + pad_y)
                continue;

            const bool vis = you.see_cell(gc);
            const unsigned char a_strong = vis ? 148 : 88;
            const unsigned char a_zero = 0;
            const VColour s_dark(4, 5, 11, a_strong);
            const VColour s_none(4, 5, 11, a_zero);

            const float fx = (float)gc.x;
            const float fy = (float)gc.y;

            // North wall (gc.y - 1) casts soft gradient shadow along top-right diamond edge
            if (_is_cell_wall_like(coord_def(gc.x, gc.y - 1)))
            {
                float x0, y0, x1, y1, x2, y2, x3, y3;
                dgn_iso_grid_to_screen(fx,        fy,        0.0f, x0, y0);
                dgn_iso_grid_to_screen(fx + 1.0f, fy,        0.0f, x1, y1);
                dgn_iso_grid_to_screen(fx + 1.0f, fy + 0.44f, 0.0f, x2, y2);
                dgn_iso_grid_to_screen(fx,        fy + 0.44f, 0.0f, x3, y3);
                batch.add_quad_grad(x0, y0, x1, y1, x2, y2, x3, y3, s_dark, s_dark, s_none, s_none);
            }
            // West wall (gc.x - 1) casts soft gradient shadow along top-left diamond edge
            if (_is_cell_wall_like(coord_def(gc.x - 1, gc.y)))
            {
                float x0, y0, x1, y1, x2, y2, x3, y3;
                dgn_iso_grid_to_screen(fx,        fy,        0.0f, x0, y0);
                dgn_iso_grid_to_screen(fx + 0.44f, fy,       0.0f, x1, y1);
                dgn_iso_grid_to_screen(fx + 0.44f, fy + 1.0f, 0.0f, x2, y2);
                dgn_iso_grid_to_screen(fx,        fy + 1.0f, 0.0f, x3, y3);
                batch.add_quad_grad(x0, y0, x1, y1, x2, y2, x3, y3, s_dark, s_none, s_none, s_dark);
            }
        }
    }
    batch.flush();

    // --- PASS 3: Strict Painter's Algorithm (Back-to-Front by depth = vx + vy) ---
    // Renders 3-face 3D gothic stone walls (with smart front-wall cutaway), upright dungeon
    // props (pillars, fountains, altars, doors), ground items (gold/potions), hero & monsters!
    struct TorchLight { float x; float y; };
    vector<TorchLight> torch_lights;

    for (int depth = 0; depth <= (view_w - 1) + (view_h - 1); ++depth)
    {
        const int vy_min = max(0, depth - (view_w - 1));
        const int vy_max = min(view_h - 1, depth);
        for (int vy = vy_min; vy <= vy_max; ++vy)
        {
            const int vx = depth - vy;
            const coord_def gc(vx + cx_to_gx, vy + cy_to_gy);
            if (!in_bounds(gc))
                continue;

            const screen_cell_t &sc = vbuf[view_w * vy + vx];
            const tileidx_t bg_idx = sc.tile.bg & TILE_FLAG_MASK;
            const tileidx_t fg_idx = sc.tile.fg & TILE_FLAG_MASK;
            if ((!bg_idx || bg_idx == TILE_DNGN_UNSEEN) && !fg_idx)
                continue;

            float cx, cy;
            dgn_iso_grid_to_screen((float)gc.x + 0.5f, (float)gc.y + 0.5f, 0.0f, cx, cy);
            if (cx < s_cam.sx - pad_x || cx > s_cam.sx + s_cam.w + pad_x
                || cy < s_cam.sy - pad_y || cy > s_cam.sy + s_cam.h + pad_y)
                continue;

            const bool vis = you.see_cell(gc);
            const dungeon_feature_type feat = vis ? env.grid(gc) : env.map_knowledge(gc).feat();
            const float dist = sqrtf((float)((gc.x - ppos.x) * (gc.x - ppos.x)
                                           + (gc.y - ppos.y) * (gc.y - ppos.y)));

            // A. 3D Extruded 3-Face Architectural Stone Wall (256x256 iso_terrain_hd.png)
            if (feat_is_wall(feat) || (bg_idx >= TILE_FLOOR_MAX && bg_idx < TILE_WALL_MAX))
            {
                // Smart Front-Wall Cutaway: lower walls immediately in front of walkable tiles/hero
                // so the player & nearby monsters are ALWAYS 100% unobstructed!
                bool cutaway = false;
                if (gc.x + gc.y > ppos.x + ppos.y && dist <= 4.6f)
                {
                    if (_is_cell_walkable_seen(coord_def(gc.x - 1, gc.y))
                        || _is_cell_walkable_seen(coord_def(gc.x, gc.y - 1))
                        || _is_cell_walkable_seen(coord_def(gc.x - 1, gc.y - 1)))
                    {
                        cutaway = true;
                    }
                }
                const float h_tiles = cutaway ? 0.34f : 1.0f;

                const float fx = (float)gc.x;
                const float fy = (float)gc.y;
                float bnx, bny, bex, bey, bsx, bsy, bwx, bwy;
                float tnx, tny, tex_x, tex_y, tsx, tsy, twx, twy;
                dgn_iso_grid_to_screen(fx,        fy,        0.0f,    bnx,   bny);
                dgn_iso_grid_to_screen(fx + 1.0f, fy,        0.0f,    bex,   bey);
                dgn_iso_grid_to_screen(fx + 1.0f, fy + 1.0f, 0.0f,    bsx,   bsy);
                dgn_iso_grid_to_screen(fx,        fy + 1.0f, 0.0f,    bwx,   bwy);
                dgn_iso_grid_to_screen(fx,        fy,        h_tiles, tnx,   tny);
                dgn_iso_grid_to_screen(fx + 1.0f, fy,        h_tiles, tex_x, tex_y);
                dgn_iso_grid_to_screen(fx + 1.0f, fy + 1.0f, h_tiles, tsx,   tsy);
                dgn_iso_grid_to_screen(fx,        fy + 1.0f, h_tiles, twx,   twy);

                const float lum = vis ? max(0.68f, 1.12f - dist * 0.055f) : 0.44f;
                const VColour col_left  = _scale_col(255, 244, 224, 255, lum);
                const VColour col_right = _scale_col(192, 206, 236, 255, lum * 0.78f);
                const VColour col_top   = _scale_col(174, 186, 210, 255, lum * 0.76f);

                const bool show_left  = !_is_cell_wall_like(coord_def(gc.x, gc.y + 1)) || cutaway;
                const bool show_right = !_is_cell_wall_like(coord_def(gc.x + 1, gc.y)) || cutaway;

                if (s_iso_terrain_ok)
                {
                    const unsigned int wh = _coord_hash(gc.x, gc.y);
                    const bool is_fortified = (feat == DNGN_METAL_WALL
                                               || feat == DNGN_GRATE
                                               || feat == DNGN_PERMAROCK_WALL
                                               || feat == DNGN_CRYSTAL_WALL
                                               || feat == DNGN_CLEAR_ROCK_WALL
                                               || feat == DNGN_CLEAR_STONE_WALL
                                               || feat == DNGN_CLEAR_PERMAROCK_WALL);
                    auto pick_wall_slot = [&](unsigned int face_salt, bool allow_torch) -> int {
                        if (is_fortified)
                            return 9; // Riveted bronze-iron dungeon bulkhead (replaces ugly cyan grate)
                        const unsigned int h2 = wh ^ (face_salt * 2654435761u);
                        if (allow_torch && !cutaway && (h2 % 7u) == 3u)
                            return 5; // Wrought-iron burning torch wall
                        const unsigned int m = (h2 >> 3) % 10u;
                        if (m < 4u) return 4; // Carved gothic pilaster brick wall
                        if (m < 7u) return 6; // Mossy ancient brick wall
                        return 7;             // Ornate bronze arch relief brick wall
                    };

                    const int left_slot  = pick_wall_slot(1u, vis && !_is_cell_wall_like(coord_def(gc.x, gc.y + 1)));
                    const int right_slot = pick_wall_slot(2u, vis && !_is_cell_wall_like(coord_def(gc.x + 1, gc.y)) && left_slot != 5);

                    batch.begin(&s_iso_terrain_tex);
                    if (show_left)
                    {
                        float lu0, lv0, lu1, lv1;
                        _terrain_uv(left_slot, lu0, lv0, lu1, lv1);
                        const float lv_bot = cutaway ? (lv0 + (lv1 - lv0) * 0.42f) : lv1;
                        batch.add_quad(twx, twy, tsx, tsy, bsx, bsy, bwx, bwy, lu0, lv0, lu1, lv_bot, col_left, 0.78f);
                        // Place volumetric torch glow EXACTLY on the rendered torch flame center!
                        if (left_slot == 5 && vis && !cutaway && dist <= 7.0f)
                        {
                            const float top_mx = (twx + tsx) * 0.5f;
                            const float top_my = (twy + tsy) * 0.5f;
                            const float bot_mx = (bwx + bsx) * 0.5f;
                            const float bot_my = (bwy + bsy) * 0.5f;
                            torch_lights.push_back({top_mx + (bot_mx - top_mx) * 0.34f,
                                                    top_my + (bot_my - top_my) * 0.34f});
                        }
                    }
                    if (show_right)
                    {
                        float ru0, rv0, ru1, rv1;
                        _terrain_uv(right_slot, ru0, rv0, ru1, rv1);
                        const float rv_bot = cutaway ? (rv0 + (rv1 - rv0) * 0.42f) : rv1;
                        batch.add_quad(tsx, tsy, tex_x, tex_y, bex, bey, bsx, bsy, ru0, rv0, ru1, rv_bot, col_right, 0.78f);
                        if (right_slot == 5 && vis && !cutaway && dist <= 7.0f)
                        {
                            const float top_mx = (tsx + tex_x) * 0.5f;
                            const float top_my = (tsy + tex_y) * 0.5f;
                            const float bot_mx = (bsx + bex) * 0.5f;
                            const float bot_my = (bsy + bey) * 0.5f;
                            torch_lights.push_back({top_mx + (bot_mx - top_mx) * 0.34f,
                                                    top_my + (bot_my - top_my) * 0.34f});
                        }
                    }
                    // Carved bronze-trimmed stone cap on top of every 3D wall block (slot 8)
                    float tu0, tv0, tu1, tv1;
                    _terrain_uv(8, tu0, tv0, tu1, tv1);
                    batch.add_quad(tnx, tny, tex_x, tex_y, tsx, tsy, twx, twy, tu0, tv0, tu1, tv1, col_top, 0.78f);

                    // Crisp 1.4px architectural edge bevel highlights on exposed wall eaves
                    if (vis && (show_left || show_right))
                    {
                        batch.begin(nullptr);
                        const VColour rim_warm(232, 224, 210, cutaway ? 92 : 128);
                        const VColour rim_cool(176, 194, 224, cutaway ? 76 : 108);
                        if (show_left)
                            _draw_bevel_edge(batch, twx, twy, tsx, tsy, 1.5f, rim_warm);
                        if (show_right)
                            _draw_bevel_edge(batch, tsx, tsy, tex_x, tex_y, 1.5f, rim_cool);
                    }
                }
                else
                {
                    tileidx_t wtile = (bg_idx >= TILE_FLOOR_MAX && bg_idx < TILE_WALL_MAX)
                                      ? bg_idx : TILE_WALL_NORMAL;
                    float u0, v0, u1, v1;
                    if (!_get_tile_uv(tex_wall, wtile, u0, v0, u1, v1))
                        continue;
                    const float v_bot = cutaway ? (v0 + (v1 - v0) * 0.42f) : v1;
                    batch.begin(&tex_wall);
                    if (show_left)
                        batch.add_quad(twx, twy, tsx, tsy, bsx, bsy, bwx, bwy, u0, v0, u1, v_bot, col_left, 0.75f);
                    if (show_right)
                        batch.add_quad(tsx, tsy, tex_x, tex_y, bex, bey, bsx, bsy, u0, v0, u1, v_bot, col_right, 0.75f);
                    float tu0 = u0, tv0 = v0, tu1 = u1, tv1 = v1;
                    _get_tile_uv(tex_wall, TILE_DNGN_STONE_WALL, tu0, tv0, tu1, tv1);
                    batch.add_quad(tnx, tny, tex_x, tex_y, tsx, tsy, twx, twy, tu0, tv0, tu1, tv1, col_top, 0.75f);
                }
                continue;
            }

            // B. Upright 2.5D Dungeon Features (Doors, Fountains, Altars, Pillars, Statues, Trees)
            if (bg_idx >= TILE_WALL_MAX && bg_idx < TILE_FEAT_MAX && _is_upright_feat(feat))
            {
                const VColour fcol = vis ? VColour(255, 250, 240, 255) : VColour(114, 124, 146, 255);
                // Ground shadow & signature ambient glow for magical fountains & rune altars
                batch.begin(nullptr);
                batch.add_ellipse_radial(cx, cy + th * 0.08f, tw * 0.34f, th * 0.34f,
                                         VColour(5, 4, 10, vis ? 175 : 95), VColour(5, 4, 10, 0), 16);
                if (vis && feat_is_fountain(feat))
                {
                    batch.add_ellipse_radial(cx, cy - th * 0.25f, tw * 0.95f, th * 0.95f,
                                             VColour(65, 230, 245, (unsigned char)(85 + pulse * 28)),
                                             VColour(40, 180, 220, 0), 18);
                }
                else if (vis && feat_is_altar(feat))
                {
                    batch.add_ellipse_radial(cx, cy - th * 0.25f, tw * 0.92f, th * 0.92f,
                                             VColour(255, 200, 90, (unsigned char)(90 + pulse * 28)),
                                             VColour(255, 160, 50, 0), 18);
                }
                const float spr_w = tw * (feat_is_door(feat) ? 0.92f : 0.96f);
                const float spr_h = spr_w * (feat_is_door(feat) ? 1.05f : 1.02f);
                if (s_iso_terrain_ok && (feat_is_closed_door(feat) || feat_is_open_door(feat)))
                {
                    const int dslot = feat_is_closed_door(feat) ? 10 : 11;
                    _draw_sheet_billboard(batch, s_iso_terrain_tex, 4, 4, dslot,
                                          cx, cy + th * 0.24f, spr_w, spr_h, fcol);
                }
                else
                {
                    int hd_prop = -1;
                    if (s_iso_props_ok)
                    {
                        if (feat_is_statuelike(feat)) hd_prop = 1;
                        else if (feat_is_fountain(feat)) hd_prop = 2;
                        else if (feat_is_altar(feat)) hd_prop = 3;
                    }
                    if (hd_prop >= 0)
                        _draw_sheet_billboard(batch, s_iso_props_tex, 4, 1, hd_prop,
                                              cx, cy + th * 0.24f, spr_w, spr_h, fcol);
                    else
                        _draw_billboard_tile(batch, tex_feat, bg_idx, cx, cy + th * 0.22f, spr_w, spr_h, fcol);
                }
            }

            // C. Foreground Entities: Ground Items, Hero, Monsters
            if (fg_idx)
            {
                const VColour ecol = vis ? VColour(255, 252, 245, 255) : VColour(110, 118, 138, 255);
                const bool is_player = (fg_idx == TILEP_PLAYER || gc == ppos);
                const monster *mon = vis ? monster_at(gc) : nullptr;
                const bool is_monster = (mon && you.can_see(*mon));
                const bool is_actor = is_player || is_monster
                                      || fg_idx >= TILEP_MCACHE_START
                                      || get_tile_texture(fg_idx) == TEX_PLAYER;

                // Subtle idle breathing bob for living actors
                const float bob = is_actor
                    ? sinf(now * 0.0045f + (float)(gc.x * 3 + gc.y * 5)) * (th * 0.025f)
                    : 0.0f;

                // Grounded contact shadow & refined hero/enemy underfoot aura ring
                batch.begin(nullptr);
                if (is_actor)
                {
                    batch.add_ellipse_radial(cx, cy + th * 0.12f, tw * 0.36f, th * 0.36f,
                                             VColour(4, 3, 8, 205), VColour(4, 3, 8, 0), 16);
                    if (is_player)
                    {
                        // Soft warm hero torch pool UNDER feet so it illuminates flagstones without hazing the warrior!
                        batch.add_ellipse_radial(cx, cy + th * 0.06f, tw * 2.05f, th * 2.05f,
                                                 VColour(255, 192, 96, (unsigned char)(52 + flicker * 16)),
                                                 VColour(255, 160, 60, 0), 22);
                        const VColour gold(255, 214, 112, (unsigned char)(185 + pulse * 55));
                        batch.add_ellipse_ring(cx, cy + th * 0.10f,
                                               tw * 0.32f, th * 0.32f,
                                               tw * 0.36f, th * 0.36f, gold, 22);
                    }
                    else if (is_monster)
                    {
                        const VColour rcol = mon->friendly()
                            ? VColour(85, 232, 138, 195)
                            : VColour(238, 62, 56, (unsigned char)(160 + pulse * 55));
                        batch.add_ellipse_ring(cx, cy + th * 0.10f,
                                               tw * 0.29f, th * 0.29f,
                                               tw * 0.33f, th * 0.33f, rcol, 20);
                    }
                }
                else
                {
                    batch.add_ellipse_radial(cx, cy + th * 0.12f, tw * 0.28f, th * 0.28f,
                                             VColour(4, 3, 8, 150), VColour(4, 3, 8, 0), 14);
                    if (fg_idx >= TILE_GOLD01 && fg_idx <= TILE_GOLD25)
                    {
                        batch.add_ellipse_radial(cx, cy, tw * 0.55f, th * 0.55f,
                                                 VColour(255, 215, 90, (unsigned char)(85 + pulse * 26)),
                                                 VColour(255, 190, 50, 0), 16);
                    }
                }

                const float foot_y = cy + th * 0.22f + bob;
                if (is_player)
                {
                    const float hw = tw * 1.18f;
                    const float hh = tw * 1.18f;
                    if (s_iso_creatures_ok)
                        _draw_sheet_billboard(batch, s_iso_creatures_tex, 4, 4, 0, cx, foot_y, hw, hh, ecol);
                    else
                        _draw_billboard_tile(batch, tex_player, TILEP_BASE_HUMAN, cx, foot_y, hw, hh, ecol);
                }
                else if (fg_idx >= TILEP_MCACHE_START)
                {
                    mcache_entry *entry = mcache.get(fg_idx);
                    if (entry)
                    {
                        tile_draw_info dinfo[mcache_entry::MAX_INFO_COUNT];
                        int cnt = entry->info(&dinfo[0]);
                        const int slot = (cnt > 0 && s_iso_creatures_ok) ? _hd_creature_slot(dinfo[0].idx, mon) : -1;
                        if (slot >= 0)
                        {
                            const float mw = tw * 1.12f;
                            const float mh = tw * 1.12f;
                            _draw_sheet_billboard(batch, s_iso_creatures_tex, 4, 4, slot,
                                                  cx, foot_y, mw, mh, ecol, gc.x > ppos.x);
                        }
                        else
                        {
                            const float mw = tw * 0.96f;
                            const float mh = tw * 0.96f;
                            for (int i = 0; i < cnt; ++i)
                            {
                                const float ox_px = (dinfo[i].ofs_x / 32.0f) * mw;
                                const float oy_px = (dinfo[i].ofs_y / 32.0f) * mh;
                                _draw_billboard_tile(batch, tex_player, dinfo[i].idx,
                                                     cx + ox_px, foot_y + oy_px, mw, mh, ecol);
                            }
                        }
                    }
                }
                else if (get_tile_texture(fg_idx) == TEX_PLAYER)
                {
                    const int slot = s_iso_creatures_ok ? _hd_creature_slot(fg_idx, mon) : -1;
                    if (slot >= 0)
                    {
                        const float mw = tw * 1.12f;
                        const float mh = tw * 1.12f;
                        _draw_sheet_billboard(batch, s_iso_creatures_tex, 4, 4, slot,
                                              cx, foot_y, mw, mh, ecol, gc.x > ppos.x);
                    }
                    else
                    {
                        const float mw = tw * 0.96f;
                        const float mh = tw * 0.96f;
                        _draw_billboard_tile(batch, tex_player, fg_idx, cx, foot_y, mw, mh, ecol);
                    }
                }
                else if (get_tile_texture(fg_idx) == TEX_DEFAULT)
                {
                    if (s_iso_props_ok && fg_idx >= TILE_GOLD01 && fg_idx <= TILE_GOLD25)
                    {
                        const float gw = tw * 0.78f;
                        _draw_sheet_billboard(batch, s_iso_props_tex, 4, 1, 0,
                                              cx, cy + th * 0.22f, gw, gw, ecol);
                    }
                    else
                    {
                        const float iw = tw * 0.68f;
                        const float ih = tw * 0.68f;
                        const tileidx_t base_item = tileidx_known_base_item(fg_idx);
                        if (base_item)
                            _draw_billboard_tile(batch, tex_main, base_item, cx, cy + th * 0.16f, iw, ih, ecol);
                        _draw_billboard_tile(batch, tex_main, fg_idx, cx, cy + th * 0.16f, iw, ih, ecol);
                    }
                }
            }

            // D. Clouds & spell zap overlays
            const tileidx_t cloud_idx = sc.tile.cloud & TILE_FLAG_MASK;
            if (cloud_idx && get_tile_texture(cloud_idx) == TEX_DEFAULT)
            {
                _draw_billboard_tile(batch, tex_main, cloud_idx, cx, cy + th * 0.22f,
                                     tw * 0.85f, tw * 0.85f, VColour(255, 255, 255, 190));
            }
            for (int oi = 0; oi < sc.tile.num_dngn_overlay; ++oi)
            {
                const tileidx_t ot = sc.tile.dngn_overlay[oi];
                if (ot >= TILE_DNGN_MAX && ot < TILE_MAIN_MAX)
                {
                    _draw_billboard_tile(batch, tex_main, ot, cx, cy + th * 0.16f,
                                         tw * 0.78f, tw * 0.78f, VColour(255, 255, 255, 240));
                }
            }

            // E. Monster health / damage indicator icons & mouse / tutorial cursor highlight
            if (sc.tile.fg & TILE_FLAG_MDAM_MASK)
            {
                const tileidx_t md = sc.tile.fg & TILE_FLAG_MDAM_MASK;
                tileidx_t ic = 0;
                if (md == TILE_FLAG_MDAM_LIGHT)      ic = TILEI_MDAM_LIGHTLY_DAMAGED;
                else if (md == TILE_FLAG_MDAM_MOD)   ic = TILEI_MDAM_MODERATELY_DAMAGED;
                else if (md == TILE_FLAG_MDAM_HEAVY) ic = TILEI_MDAM_HEAVILY_DAMAGED;
                else if (md == TILE_FLAG_MDAM_SEV)   ic = TILEI_MDAM_SEVERELY_DAMAGED;
                else if (md == TILE_FLAG_MDAM_ADEAD) ic = TILEI_MDAM_ALMOST_DEAD;
                if (ic)
                    _draw_billboard_tile(batch, tex_icons, ic, cx, cy + th * 0.22f,
                                         tw * 0.62f, tw * 0.62f, VColour::white);
            }

            if (gc == mouse_cursor || gc == tut_cursor || gc == map_cursor)
            {
                batch.begin(nullptr);
                batch.add_ellipse_ring(cx, cy + th * 0.04f,
                                       tw * 0.34f, th * 0.34f,
                                       tw * 0.39f, th * 0.39f,
                                       VColour(255, 232, 130, 175), 20);
            }
        }
    }
    batch.flush();

    // --- PASS 4: Additive-Glow Wall-Torch Blooms, Rising Sparks, Ambient Motes & Hero Aura ---
    batch.begin(nullptr, true);

    // Subtle soft breathing warm rim glow around visible wall torches + live rising spark streams
    for (size_t ti = 0; ti < torch_lights.size(); ++ti)
    {
        const auto &tl = torch_lights[ti];
        const float phase = (float)ti * 1.91f;
        const float lf = 0.5f + 0.30f * sinf(now * 0.011f + phase) + 0.20f * cosf(now * 0.019f + phase * 1.3f);
        const float r_out = tw * (1.02f + lf * 0.16f);
        const float r_mid = tw * (0.42f + lf * 0.08f);
        const float r_in  = tw * (0.16f + lf * 0.04f);

        batch.add_ellipse_radial(tl.x, tl.y, r_out, r_out * 0.86f,
                                 VColour(255, 134, 34, (unsigned char)(58 + lf * 24)),
                                 VColour(255, 90, 15, 0), 20);
        batch.add_ellipse_radial(tl.x, tl.y - r_in * 0.15f, r_mid, r_mid * 0.92f,
                                 VColour(255, 198, 76, (unsigned char)(82 + lf * 30)),
                                 VColour(255, 140, 35, 0), 16);
        batch.add_ellipse_radial(tl.x, tl.y - r_in * 0.25f, r_in, r_in * 1.35f,
                                 VColour(255, 250, 198, (unsigned char)(130 + lf * 40)),
                                 VColour(255, 200, 80, 0), 12);

        // 4 live rising ember sparks drifting upward from each burning sconce
        for (int e = 0; e < 4; ++e)
        {
            const float ef = fmodf(now * 0.00055f + phase * 0.37f + e * 0.25f, 1.0f);
            const float ex = tl.x + sinf(ef * 6.2f + phase + e * 2.1f) * (tw * 0.09f);
            const float ey = tl.y - ef * (s_cam.wall_h * 0.62f);
            const float ea = sinf(ef * kPi);
            const float er = (2.1f + (e % 2) * 1.1f) * (1.0f - ef * 0.45f);
            const VColour ec(255, (unsigned char)(228 - ef * 90), (unsigned char)(130 - ef * 80),
                             (unsigned char)(195.0f * ea));
            batch.add_ellipse_radial(ex, ey, er * 1.2f, er * 1.8f, ec, VColour(ec.r, ec.g, ec.b, 0), 8);
        }
    }

    // Floating warm embers & cool arcane dungeon motes in 2.5D visible space
    for (int i = 0; i < 32; ++i)
    {
        const float fi = (float)i;
        const float t = now * 0.00032f + fi * 1.43f;
        const float ox = sinf(t * 1.05f + fi * 2.1f) * 4.4f;
        const float oy = cosf(t * 0.85f + fi * 1.7f) * 4.2f;
        const coord_def gc(ppos.x + (int)floorf(ox + 0.5f), ppos.y + (int)floorf(oy + 0.5f));
        if (!in_bounds(gc) || !you.see_cell(gc) || feat_is_wall(env.grid(gc)))
            continue;
        const float rise_z = fmodf(now * 0.00030f + fi * 0.27f, 1.25f);
        float mx, my;
        dgn_iso_grid_to_screen((float)ppos.x + 0.5f + ox, (float)ppos.y + 0.5f + oy, rise_z, mx, my);
        const float twinkle = 0.20f + 0.80f * (0.5f + 0.5f * sinf(now * 0.0034f + fi * 2.7f));
        const int kind = i % 5;
        const float rad = (kind == 0) ? 4.2f : (kind == 1 ? 3.2f : 2.4f);
        VColour mc;
        if (kind == 0)
            mc = VColour(255, 186, 72, (unsigned char)(175.0f * twinkle));   // Warm torch ember
        else if (kind == 1)
            mc = VColour(108, 224, 255, (unsigned char)(135.0f * twinkle));  // Cool arcane wisp
        else
            mc = VColour(245, 232, 198, (unsigned char)(102.0f * twinkle));  // Soft floating dust
        batch.add_ellipse_radial(mx, my, rad, rad, mc, VColour(mc.r, mc.g, mc.b, 0), 8);
    }
    batch.flush();
}

#endif // USE_GL
#endif // USE_TILE_LOCAL
