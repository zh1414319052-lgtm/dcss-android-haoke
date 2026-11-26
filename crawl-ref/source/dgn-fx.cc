#include "AppHdr.h"
#include "dgn-fx.h"
#include "dgn-iso25d.h"

#ifdef USE_TILE_LOCAL

#include <algorithm>
#include <atomic>
#include <cmath>
#include <mutex>
#include <vector>

#include "branch.h"
#include "colour.h"
#include "env.h"
#include "format.h"
#include "glwrapper.h"
#include "item-name.h"
#include "monster.h"
#include "player.h"
#include "state.h"
#include "stringutil.h"
#include "terrain.h"
#include "tilebuf.h"
#include "tilefont.h"
#include "ui.h"
#include "viewgeom.h"
#include "windowmanager.h"
#include "zh-ui.h"

#ifdef USE_GL
# ifdef USE_SDL
#  ifdef USE_GLES
#   ifdef __ANDROID__
#    include <SDL.h>
#   else
#    include <SDL2/SDL.h>
#    include <SDL_gles.h>
#   endif
#   include <GLES/gl.h>
#  else
#   include <SDL_opengl.h>
#  endif
# endif
#endif

#ifdef __ANDROID__
#include <jni.h>
#endif

namespace {

static constexpr float kPi = 3.14159265358979323846f;

enum SfxBit : uint32_t
{
    SFX_BIT_SWORD_HIT   = 1u << 0,
    SFX_BIT_SWORD_CRIT  = 1u << 1,
    SFX_BIT_PLAYER_HURT = 1u << 2,
    SFX_BIT_BLOCK_MISS  = 1u << 3,
    SFX_BIT_SPELL_CAST  = 1u << 4,
    SFX_BIT_STEP        = 1u << 5,
    SFX_BIT_PICKUP      = 1u << 6,
    SFX_BIT_POTION      = 1u << 7,
    SFX_BIT_LEVEL_UP    = 1u << 8,
};

static std::atomic<uint32_t> s_sound_mask{0};
static int s_last_xl = -1;
static int s_last_hp = -1;

static inline void _emit_sfx(uint32_t bit)
{
    s_sound_mask.fetch_or(bit, std::memory_order_relaxed);
}

static inline VColour _elem_primary_col(DgnFxElement elem)
{
    switch (elem)
    {
    case FX_ELEM_FIRE:   return VColour(255, 138, 42, 255);
    case FX_ELEM_COLD:   return VColour(108, 224, 255, 255);
    case FX_ELEM_POISON: return VColour(92, 242, 118, 255);
    case FX_ELEM_HOLY:   return VColour(255, 222, 102, 255);
    case FX_ELEM_SHADOW: return VColour(216, 76, 255, 255);
    case FX_ELEM_ARCANE:
    default:             return VColour(102, 206, 255, 255);
    }
}

static inline VColour _elem_core_col(DgnFxElement elem)
{
    switch (elem)
    {
    case FX_ELEM_FIRE:   return VColour(255, 244, 188, 255);
    case FX_ELEM_COLD:   return VColour(235, 252, 255, 255);
    case FX_ELEM_POISON: return VColour(218, 255, 198, 255);
    case FX_ELEM_HOLY:   return VColour(255, 252, 224, 255);
    case FX_ELEM_SHADOW: return VColour(255, 198, 255, 255);
    case FX_ELEM_ARCANE:
    default:             return VColour(236, 248, 255, 255);
    }
}

struct SlashFx
{
    coord_def from;
    coord_def to;
    unsigned int start_ms;
    unsigned int dur_ms;
    bool player_attack;
    bool crit;
    float tilt; // slight angle variation so rapid hits look dynamic
};

struct BeamFx
{
    coord_def from;
    coord_def to;
    unsigned int start_ms;
    unsigned int dur_ms;
    VColour outer_col;
    VColour core_col;
};

struct ShockRingFx
{
    coord_def gc;
    float z_tiles;
    float r_start;  // multiplier of tw
    float r_end;
    float thickness;
    int segs;       // 6 = arcane/shield hexagon, 24 = smooth ring
    bool spin;
    unsigned int start_ms;
    unsigned int dur_ms;
    VColour col;
};

struct PillarFx
{
    coord_def gc;
    float width_tiles;
    float height_tiles;
    unsigned int start_ms;
    unsigned int dur_ms;
    VColour outer_col;
    VColour core_col;
};

struct SparkFx
{
    float gx;
    float gy;
    float gz;
    float vx;      // screen-normalized tile velocity
    float vy;
    float vz;
    float gravity; // downward acceleration in tile-height/s^2
    float size;
    float streak;  // elongation factor along velocity
    unsigned int start_ms;
    unsigned int dur_ms;
    VColour col;
};

struct HitBoxFx
{
    coord_def gc;
    unsigned int start_ms;
    unsigned int dur_ms;
    VColour col;
};

struct FloatTextFx
{
    coord_def gc;
    string text;
    unsigned int start_ms;
    unsigned int dur_ms;
    int colour;
    bool large;
};

struct StepFx
{
    coord_def gc;
    unsigned int start_ms;
    unsigned int dur_ms;
};

struct HudSnapshot
{
    bool in_dungeon = false;
    bool popup_open = false;
    int hp = 0;
    int hp_max = 1;
    int mp = 0;
    int mp_max = 0;
    int xl = 1;
    int ac = 0;
    int ev = 0;
    int sh = 0;
    string place;
    string weapon;
    string name;
    string interact_key;
    string interact_label;
};

static vector<SlashFx> s_slashes;
static vector<BeamFx> s_beams;
static vector<ShockRingFx> s_rings;
static vector<PillarFx> s_pillars;
static vector<SparkFx> s_sparks;
static vector<HitBoxFx> s_hitboxes;
static vector<FloatTextFx> s_floats;
static vector<StepFx> s_steps;

static unsigned int s_shake_start_ms = 0;
static unsigned int s_shake_dur_ms = 0;
static float s_shake_amp = 0.0f;

static unsigned int s_hurt_vignette_start_ms = 0;
static unsigned int s_hurt_vignette_dur_ms = 0;

static coord_def s_last_player_pos(0, 0);
static bool s_has_last_pos = false;
static unsigned int s_seed = 0x9E3779B9u;

static std::mutex s_hud_mutex;
static HudSnapshot s_hud_snapshot;

static float _rand01()
{
    s_seed = s_seed * 1664525u + 1013904223u;
    return ((s_seed >> 8) & 0xFFFFFFu) / 16777216.0f;
}

static unsigned int _now_ms()
{
    return wm ? wm->get_ticks() : 0;
}

static inline VColour _with_alpha(const VColour &c, float alpha_01)
{
    const float clamped = max(0.0f, min(1.0f, alpha_01));
    return VColour(c.r, c.g, c.b, (unsigned char)(c.a * clamped));
}

template <typename T>
static void _prune_vec(vector<T> &vec, unsigned int now)
{
    vec.erase(std::remove_if(vec.begin(), vec.end(),
        [now](const T &e) {
            return now < e.start_ms || (now - e.start_ms) >= e.dur_ms;
        }), vec.end());
}

static void _prune_expired(unsigned int now)
{
    _prune_vec(s_slashes, now);
    _prune_vec(s_beams, now);
    _prune_vec(s_rings, now);
    _prune_vec(s_pillars, now);
    _prune_vec(s_sparks, now);
    _prune_vec(s_hitboxes, now);
    _prune_vec(s_floats, now);
    _prune_vec(s_steps, now);
}

static void _trigger_shake(float amp_px, unsigned int dur_ms)
{
    const unsigned int now = _now_ms();
    if (amp_px >= s_shake_amp || now >= s_shake_start_ms + s_shake_dur_ms)
    {
        s_shake_start_ms = now;
        s_shake_dur_ms = dur_ms;
        s_shake_amp = amp_px;
    }
}

static void _spawn_sparks_custom(const coord_def &gc, float z0, int count,
                                 const VColour &col_a, const VColour &col_b,
                                 float speed_min, float speed_max,
                                 float vz_min, float vz_max,
                                 float gravity, float streak,
                                 unsigned int dur_min, unsigned int dur_var)
{
    const unsigned int now = _now_ms();
    for (int i = 0; i < count; ++i)
    {
        SparkFx sp;
        sp.gx = (float)gc.x + 0.5f + (_rand01() - 0.5f) * 0.28f;
        sp.gy = (float)gc.y + 0.5f + (_rand01() - 0.5f) * 0.28f;
        sp.gz = z0 + (_rand01() - 0.5f) * 0.14f;
        const float ang = _rand01() * 2.0f * kPi;
        const float spd = speed_min + _rand01() * (speed_max - speed_min);
        sp.vx = cosf(ang) * spd;
        sp.vy = sinf(ang) * spd;
        sp.vz = vz_min + _rand01() * (vz_max - vz_min);
        sp.gravity = gravity;
        sp.size = 0.032f + _rand01() * 0.036f;
        sp.streak = streak;
        sp.start_ms = now;
        sp.dur_ms = dur_min + (unsigned int)(_rand01() * (float)dur_var);
        sp.col = (_rand01() > 0.42f) ? col_a : col_b;
        s_sparks.push_back(sp);
    }
    if (s_sparks.size() > 260)
        s_sparks.erase(s_sparks.begin(), s_sparks.begin() + (s_sparks.size() - 260));
}

#ifdef USE_GL
// High-precision OpenGL ES 1.1 triangle VFX batcher supporting both normal alpha & Additive Glow
class VfxBatch
{
public:
    void begin(bool additive)
    {
        if (m_additive != additive && !m_pos.empty())
            flush();
        m_additive = additive;
    }

    void add_tri(float x0, float y0, const VColour &c0,
                 float x1, float y1, const VColour &c1,
                 float x2, float y2, const VColour &c2)
    {
        m_pos.emplace_back(x0, y0, 0.0f);
        m_pos.emplace_back(x1, y1, 0.0f);
        m_pos.emplace_back(x2, y2, 0.0f);
        m_col.push_back(c0);
        m_col.push_back(c1);
        m_col.push_back(c2);
        if (m_pos.size() >= 15000)
            flush();
    }

    void add_quad(float x0, float y0, const VColour &c0,
                  float x1, float y1, const VColour &c1,
                  float x2, float y2, const VColour &c2,
                  float x3, float y3, const VColour &c3)
    {
        add_tri(x0, y0, c0, x1, y1, c1, x2, y2, c2);
        add_tri(x0, y0, c0, x2, y2, c2, x3, y3, c3);
    }

    void add_radial_disc(float cx, float cy, float rx, float ry,
                         const VColour &center_col, const VColour &edge_col,
                         int segs = 18)
    {
        for (int i = 0; i < segs; ++i)
        {
            const float a0 = (2.0f * kPi * i) / segs;
            const float a1 = (2.0f * kPi * (i + 1)) / segs;
            add_tri(cx, cy, center_col,
                    cx + cosf(a0) * rx, cy + sinf(a0) * ry, edge_col,
                    cx + cosf(a1) * rx, cy + sinf(a1) * ry, edge_col);
        }
    }

    void add_ring(float cx, float cy, float rx_in, float ry_in,
                  float rx_out, float ry_out,
                  const VColour &col_in, const VColour &col_out,
                  int segs = 24, float rot_rad = 0.0f)
    {
        for (int i = 0; i < segs; ++i)
        {
            const float a0 = rot_rad + (2.0f * kPi * i) / segs;
            const float a1 = rot_rad + (2.0f * kPi * (i + 1)) / segs;
            const float c0 = cosf(a0), s0 = sinf(a0);
            const float c1 = cosf(a1), s1 = sinf(a1);
            add_quad(cx + c0 * rx_in,  cy + s0 * ry_in,  col_in,
                     cx + c0 * rx_out, cy + s0 * ry_out, col_out,
                     cx + c1 * rx_out, cy + s1 * ry_out, col_out,
                     cx + c1 * rx_in,  cy + s1 * ry_in,  col_in);
        }
    }

    // Sharp 4-point optical starburst lens flare
    void add_starburst(float cx, float cy, float len_long, float len_short,
                       float half_w, float rot_rad,
                       const VColour &center_col, const VColour &tip_col)
    {
        for (int k = 0; k < 4; ++k)
        {
            const float a = rot_rad + k * (kPi * 0.5f);
            const float len = (k % 2 == 0) ? len_long : len_short;
            const float ca = cosf(a), sa = sinf(a);
            const float px = -sa * half_w, py = ca * half_w;
            const float tx = cx + ca * len, ty = cy + sa * len;
            add_tri(cx + px, cy + py, center_col,
                    tx, ty, tip_col,
                    cx - px, cy - py, center_col);
        }
    }

    // Velocity-stretched tapered comet spark needle
    void add_comet(float hx, float hy, float tx, float ty, float half_w,
                   const VColour &head_col, const VColour &tail_col)
    {
        float dx = hx - tx;
        float dy = hy - ty;
        float len = sqrtf(dx * dx + dy * dy);
        if (len < 0.5f)
        {
            add_radial_disc(hx, hy, half_w * 1.4f, half_w * 1.4f, head_col, tail_col, 8);
            return;
        }
        const float nx = (-dy / len) * half_w;
        const float ny = ( dx / len) * half_w;
        const float mx = hx - dx * 0.22f;
        const float my = hy - dy * 0.22f;
        const float tipx = hx + (dx / len) * (half_w * 1.15f);
        const float tipy = hy + (dy / len) * (half_w * 1.15f);
        // Front sharp nose + long glowing tail
        add_tri(tipx, tipy, head_col, mx + nx, my + ny, head_col, mx - nx, my - ny, head_col);
        add_tri(mx + nx, my + ny, head_col, tx, ty, tail_col, mx - nx, my - ny, head_col);
    }

    // Smooth tapered 24-segment crescent slash ribbon with outer glow & white-hot core
    void add_tapered_crescent(float mx, float my, float rx, float ry,
                              float ang_start, float ang_end, float max_half_w,
                              const VColour &outer_col, const VColour &core_col,
                              int segs = 22)
    {
        if (segs < 3)
            return;
        const VColour outer_zero(outer_col.r, outer_col.g, outer_col.b, 0);
        auto emit_ribbon = [&](float width_scale, const VColour &mid_c, const VColour &edge_c) {
            for (int i = 0; i < segs; ++i)
            {
                const float f0 = (float)i / (float)segs;
                const float f1 = (float)(i + 1) / (float)segs;
                const float a0 = ang_start + (ang_end - ang_start) * f0;
                const float a1 = ang_start + (ang_end - ang_start) * f1;

                // Taper sharply at tail (f->0) and razor-point at leading edge (f->1)
                const float w0 = sinf(f0 * kPi) * (0.35f + 0.65f * f0) * max_half_w * width_scale;
                const float w1 = sinf(f1 * kPi) * (0.35f + 0.65f * f1) * max_half_w * width_scale;

                const float c0 = cosf(a0), s0 = sinf(a0);
                const float c1 = cosf(a1), s1 = sinf(a1);

                const float x0_in  = mx + c0 * max(1.0f, rx - w0);
                const float y0_in  = my + s0 * max(1.0f, ry - w0 * 0.78f);
                const float x0_mid = mx + c0 * rx;
                const float y0_mid = my + s0 * ry;
                const float x0_out = mx + c0 * (rx + w0 * 1.15f);
                const float y0_out = my + s0 * (ry + w0 * 0.90f);

                const float x1_in  = mx + c1 * max(1.0f, rx - w1);
                const float y1_in  = my + s1 * max(1.0f, ry - w1 * 0.78f);
                const float x1_mid = mx + c1 * rx;
                const float y1_mid = my + s1 * ry;
                const float x1_out = mx + c1 * (rx + w1 * 1.15f);
                const float y1_out = my + s1 * (ry + w1 * 0.90f);

                const float alpha0 = powf(sinf(f0 * kPi), 0.75f);
                const float alpha1 = powf(sinf(f1 * kPi), 0.75f);
                const VColour mc0 = _with_alpha(mid_c, alpha0);
                const VColour mc1 = _with_alpha(mid_c, alpha1);
                const VColour ec0 = _with_alpha(edge_c, alpha0 * 0.15f);
                const VColour ec1 = _with_alpha(edge_c, alpha1 * 0.15f);

                add_quad(x0_in, y0_in, ec0, x0_mid, y0_mid, mc0, x1_mid, y1_mid, mc1, x1_in, y1_in, ec1);
                add_quad(x0_mid, y0_mid, mc0, x0_out, y0_out, ec0, x1_out, y1_out, ec1, x1_mid, y1_mid, mc1);
            }
        };

        emit_ribbon(1.65f, outer_col, outer_zero);
        emit_ribbon(0.58f, core_col, _with_alpha(outer_col, 0.35f));
    }

    // Soft rising 3D light beam / soul pillar with glowing bright core
    void add_light_pillar(float cx, float foot_y, float half_w_bot, float half_w_top,
                          float height, const VColour &outer_col, const VColour &core_col)
    {
        const VColour outer_zero(outer_col.r, outer_col.g, outer_col.b, 0);
        const VColour core_zero(core_col.r, core_col.g, core_col.b, 0);
        const float top_y = foot_y - height;

        // Outer feathered halo wings (left & right fade to zero)
        add_quad(cx - half_w_top, top_y, outer_zero,
                 cx, top_y, outer_zero,
                 cx, foot_y, outer_col,
                 cx - half_w_bot, foot_y, outer_zero);
        add_quad(cx, top_y, outer_zero,
                 cx + half_w_top, top_y, outer_zero,
                 cx + half_w_bot, foot_y, outer_zero,
                 cx, foot_y, outer_col);

        // Inner intense core beam
        const float cw_b = half_w_bot * 0.42f;
        const float cw_t = half_w_top * 0.35f;
        add_quad(cx - cw_t, top_y, core_zero,
                 cx, top_y, core_zero,
                 cx, foot_y, core_col,
                 cx - cw_b, foot_y, core_zero);
        add_quad(cx, top_y, core_zero,
                 cx + cw_t, top_y, core_zero,
                 cx + cw_b, foot_y, core_zero,
                 cx, foot_y, core_col);
    }

    void flush()
    {
        if (m_pos.empty())
            return;

        GLState state;
        state.array_vertex = true;
        state.array_texcoord = false;
        state.array_colour = true;
        state.blend = true;
        state.texture = false;
        state.depthtest = false;
        state.alphatest = false;
        glmanager->set(state);

        if (m_additive)
            glBlendFunc(GL_SRC_ALPHA, GL_ONE);
        else
            glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);

        glVertexPointer(3, GL_FLOAT, 0, &m_pos[0]);
        glColorPointer(4, GL_UNSIGNED_BYTE, 0, &m_col[0]);
        glDrawArrays(GL_TRIANGLES, 0, (GLsizei)m_pos.size());

        // ALWAYS restore standard alpha blending so subsequent fonts/UI never wash out!
        if (m_additive)
            glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);

        m_pos.clear();
        m_col.clear();
    }

private:
    bool m_additive = false;
    vector<GLW_3VF> m_pos;
    vector<VColour> m_col;
};
#endif

static void _add_bordered_box(ShapeBuffer &buf, float x, float y, float thickness,
                              const VColour &border_col, const VColour &fill_col)
{
    if (fill_col.a > 0)
        buf.add(x + thickness, y + thickness, x + 1.0f - thickness, y + 1.0f - thickness, fill_col);
    buf.add(x, y, x + 1.0f, y + thickness, border_col);
    buf.add(x, y + 1.0f - thickness, x + 1.0f, y + 1.0f, border_col);
    buf.add(x, y + thickness, x + thickness, y + 1.0f - thickness, border_col);
    buf.add(x + 1.0f - thickness, y + thickness, x + 1.0f, y + 1.0f - thickness, border_col);
}

static void _add_contact_shadow(ShapeBuffer &buf, float x, float y, unsigned char max_alpha)
{
    const unsigned char a1 = (unsigned char)(max_alpha * 0.34f);
    const unsigned char a2 = (unsigned char)(max_alpha * 0.45f);
    const unsigned char a3 = (unsigned char)(max_alpha * 0.52f);
    buf.add(x + 0.12f, y + 0.77f, x + 0.88f, y + 0.96f, VColour(8, 6, 12, a1));
    buf.add(x + 0.19f, y + 0.74f, x + 0.81f, y + 0.97f, VColour(6, 4, 10, a2));
    buf.add(x + 0.27f, y + 0.80f, x + 0.73f, y + 0.94f, VColour(4, 2, 6, a3));
}

static void _add_foot_ring(ShapeBuffer &buf, float x, float y, const VColour &col)
{
    const VColour outer(col.r, col.g, col.b, (unsigned char)(col.a * 0.42f));
    const VColour core(col.r, col.g, col.b, col.a);
    buf.add(x + 0.10f, y + 0.82f, x + 0.90f, y + 0.94f, outer);
    buf.add(x + 0.16f, y + 0.85f, x + 0.84f, y + 0.92f, core);
    buf.add(x + 0.24f, y + 0.79f, x + 0.76f, y + 0.85f, outer);
}

static void _add_corner_brackets(ShapeBuffer &buf, float x, float y, float len, float thick,
                                 const VColour &col)
{
    buf.add(x + 0.02f, y + 0.02f, x + 0.02f + len, y + 0.02f + thick, col);
    buf.add(x + 0.02f, y + 0.02f, x + 0.02f + thick, y + 0.02f + len, col);
    buf.add(x + 0.98f - len, y + 0.02f, x + 0.98f, y + 0.02f + thick, col);
    buf.add(x + 0.98f - thick, y + 0.02f, x + 0.98f, y + 0.02f + len, col);
    buf.add(x + 0.02f, y + 0.98f - thick, x + 0.02f + len, y + 0.98f, col);
    buf.add(x + 0.02f, y + 0.98f - len, x + 0.02f + thick, y + 0.98f, col);
    buf.add(x + 0.98f - len, y + 0.98f - thick, x + 0.98f, y + 0.98f, col);
    buf.add(x + 0.98f - thick, y + 0.98f - len, x + 0.98f, y + 0.98f, col);
}

} // namespace

void dgn_fx_on_melee_hit(const coord_def &attacker_pos,
                         const coord_def &defender_pos,
                         int damage,
                         bool player_attack,
                         bool crit)
{
    if (!wm || !crawl_state.need_save)
        return;

    const unsigned int now = _now_ms();
    const float tilt = (_rand01() - 0.5f) * 0.35f;
    s_slashes.push_back({attacker_pos, defender_pos, now, crit ? 380u : 290u, player_attack, crit, tilt});
    if (crit)
    {
        // Dramatic cross-slash second arc slightly delayed in phase for critical hits!
        s_slashes.push_back({attacker_pos, defender_pos, now, 420u, player_attack, true, -tilt + 0.72f});
    }

    // Expanding 2.5D shockwave ring on impact
    s_rings.push_back({
        defender_pos, 0.25f,
        0.16f, crit ? 0.92f : 0.62f, crit ? 0.13f : 0.09f,
        24, false, now, crit ? 380u : 280u,
        crit ? VColour(255, 218, 92, 235)
             : (player_attack ? VColour(115, 232, 255, 215) : VColour(255, 78, 66, 225))
    });

    s_hitboxes.push_back({
        defender_pos, now, crit ? 360u : 280u,
        crit ? VColour(255, 215, 95, 240)
             : (player_attack ? VColour(255, 118, 72, 225) : VColour(255, 48, 48, 240))
    });

    // Velocity-stretched glowing comet sparks with parabolic gravity
    const VColour col_a = crit ? VColour(255, 238, 128, 255)
                               : (player_attack ? VColour(138, 240, 255, 255) : VColour(255, 96, 78, 255));
    const VColour col_b = crit ? VColour(255, 134, 48, 255)
                               : (player_attack ? VColour(255, 212, 110, 255) : VColour(255, 194, 86, 255));
    _spawn_sparks_custom(defender_pos, 0.42f, crit ? 34 : 20, col_a, col_b,
                         1.4f, crit ? 4.4f : 3.2f,
                         0.8f, crit ? 2.8f : 1.9f,
                         5.2f, crit ? 1.55f : 1.25f,
                         240u, 240u);

    if (crit)
        _trigger_shake(7.5f, 175u);
    else if (!player_attack && damage > 0)
    {
        _trigger_shake(5.5f, 145u);
        s_hurt_vignette_start_ms = now;
        s_hurt_vignette_dur_ms = 340u;
    }
    else if (damage >= 8)
        _trigger_shake(3.0f, 95u);

    if (damage > 0)
    {
        if (player_attack)
            _emit_sfx(crit ? SFX_BIT_SWORD_CRIT : SFX_BIT_SWORD_HIT);
        else
            _emit_sfx(SFX_BIT_PLAYER_HURT);

        FloatTextFx ft;
        ft.gc = defender_pos;
        ft.text = crit ? make_stringf("-%d!", damage) : make_stringf("-%d", damage);
        ft.start_ms = now;
        ft.dur_ms = crit ? 920u : 780u;
        ft.colour = player_attack ? (crit ? YELLOW : LIGHTRED) : RED;
        ft.large = true;
        s_floats.push_back(std::move(ft));
    }
}

void dgn_fx_on_kill(const coord_def &pos, bool player_kill)
{
    if (!wm || !crawl_state.need_save)
        return;

    const unsigned int now = _now_ms();
    const VColour outer = player_kill ? VColour(255, 186, 68, 210) : VColour(190, 82, 255, 195);
    const VColour core  = player_kill ? VColour(255, 246, 198, 240) : VColour(245, 200, 255, 220);

    // Rising soul/victory light pillar + twin expanding rings + floating embers
    s_pillars.push_back({pos, 0.62f, 2.35f, now, 520u, outer, core});
    s_rings.push_back({pos, 0.06f, 0.14f, 1.05f, 0.12f, 24, false, now, 460u, outer});
    _spawn_sparks_custom(pos, 0.20f, 22, core, outer,
                         0.35f, 1.85f,
                         1.4f, 3.2f,
                         -0.6f, 1.10f, // gentle upward soul drift!
                         380u, 360u);
    if (player_kill)
        _trigger_shake(5.0f, 140u);
}

void dgn_fx_on_spell_hit(const coord_def &target_pos, int damage, bool player_cast,
                         const coord_def &caster_pos, DgnFxElement elem)
{
    if (!wm || !crawl_state.need_save || damage <= 0)
        return;

    _emit_sfx(SFX_BIT_SPELL_CAST);

    const unsigned int now = _now_ms();
    const VColour primary = _elem_primary_col(elem);
    const VColour core    = _elem_core_col(elem);

    // Glowing projectile energy beam from caster -> target if caster is valid & distinct
    if (!caster_pos.origin() && caster_pos != target_pos && grid_distance(caster_pos, target_pos) <= 12)
        s_beams.push_back({caster_pos, target_pos, now, 260u, primary, core});

    // Dual arcane impact rings (smooth outer shockwave + rotating hexagonal magic sigil)
    s_rings.push_back({target_pos, 0.18f, 0.16f, 0.96f, 0.12f, 24, false, now, 380u, primary});
    s_rings.push_back({target_pos, 0.08f, 0.20f, 0.78f, 0.08f, 6,  true,  now, 440u, core});
    s_hitboxes.push_back({target_pos, now, 320u, primary});

    _spawn_sparks_custom(target_pos, 0.36f, 24, core, primary,
                         1.2f, 3.6f,
                         0.8f, 2.5f,
                         3.6f, 1.40f,
                         260u, 260u);

    if (!player_cast)
    {
        _trigger_shake(5.0f, 140u);
        s_hurt_vignette_start_ms = now;
        s_hurt_vignette_dur_ms = 320u;
    }
    else if (damage >= 12)
        _trigger_shake(4.0f, 115u);

    FloatTextFx ft;
    ft.gc = target_pos;
    ft.text = make_stringf("-%d", damage);
    ft.start_ms = now;
    ft.dur_ms = 800u;
    ft.colour = player_cast ? LIGHTCYAN : LIGHTMAGENTA;
    ft.large = true;
    s_floats.push_back(std::move(ft));
}

void dgn_fx_on_heal(const coord_def &target_pos, int amount)
{
    if (!wm || !crawl_state.need_save)
        return;

    _emit_sfx(SFX_BIT_POTION);
    const unsigned int now = _now_ms();
    const VColour green_out(78, 242, 138, 215);
    const VColour green_core(224, 255, 220, 235);

    s_pillars.push_back({target_pos, 0.56f, 1.95f, now, 580u, green_out, green_core});
    s_rings.push_back({target_pos, 0.08f, 0.22f, 0.85f, 0.09f, 24, false, now, 480u, green_out});
    _spawn_sparks_custom(target_pos, 0.12f, 18, green_core, green_out,
                         0.25f, 1.05f,
                         1.5f, 2.8f,
                         -0.8f, 1.15f,
                         400u, 320u);

    if (amount > 0)
    {
        FloatTextFx ft;
        ft.gc = target_pos;
        ft.text = make_stringf("+%d", amount);
        ft.start_ms = now;
        ft.dur_ms = 780u;
        ft.colour = LIGHTGREEN;
        ft.large = false;
        s_floats.push_back(std::move(ft));
    }
}

void dgn_fx_on_miss_or_block(const coord_def &target_pos, bool blocked)
{
    if (!wm || !crawl_state.need_save)
        return;

    _emit_sfx(SFX_BIT_BLOCK_MISS);
    const unsigned int now = _now_ms();

    if (blocked)
    {
        // Glowing hexagonal arcane/steel shield deflection ward + deflected sparks
        s_rings.push_back({target_pos, 0.44f, 0.18f, 0.64f, 0.10f, 6, true, now, 320u, VColour(115, 224, 255, 235)});
        _spawn_sparks_custom(target_pos, 0.44f, 12, VColour(235, 250, 255, 255), VColour(105, 210, 255, 255),
                             1.2f, 2.8f, 0.5f, 1.6f, 4.5f, 1.15f, 200u, 160u);
    }
    else
    {
        // Subtle silver-white wind dodge whoosh ring
        s_rings.push_back({target_pos, 0.26f, 0.20f, 0.56f, 0.06f, 20, false, now, 240u, VColour(220, 232, 245, 165)});
    }

    FloatTextFx ft;
    ft.gc = target_pos;
    if (zh_ui_active())
        ft.text = blocked ? "格挡" : "闪避";
    else
        ft.text = blocked ? "BLOCK" : "MISS";
    ft.start_ms = now;
    ft.dur_ms = 580u;
    ft.colour = blocked ? LIGHTCYAN : LIGHTGREY;
    ft.large = false;
    s_floats.push_back(std::move(ft));
}

void dgn_fx_on_player_step(const coord_def &old_pos, const coord_def &new_pos)
{
    if (!wm || !crawl_state.need_save || old_pos == new_pos)
        return;
    _emit_sfx(SFX_BIT_STEP);
    const unsigned int now = _now_ms();
    s_steps.push_back({old_pos, now, 260u});
}

void dgn_fx_on_pickup(const coord_def &pos)
{
    if (!wm || !crawl_state.need_save)
        return;
    const unsigned int now = _now_ms();
    const VColour gold(255, 218, 96, 220);
    const VColour shine(255, 248, 202, 240);
    s_rings.push_back({pos, 0.06f, 0.14f, 0.68f, 0.08f, 20, false, now, 360u, gold});
    _spawn_sparks_custom(pos, 0.15f, 12, shine, gold,
                         0.35f, 1.45f, 1.1f, 2.3f, 0.6f, 0.95f, 280u, 240u);
}

void dgn_fx_on_level_up(const coord_def &pos)
{
    if (!wm || !crawl_state.need_save)
        return;
    const unsigned int now = _now_ms();
    const VColour gold_out(255, 208, 72, 235);
    const VColour gold_core(255, 252, 220, 250);
    s_pillars.push_back({pos, 0.88f, 3.60f, now, 920u, gold_out, gold_core});
    s_rings.push_back({pos, 0.08f, 0.16f, 1.45f, 0.14f, 24, false, now, 720u, gold_out});
    s_rings.push_back({pos, 0.12f, 0.22f, 1.12f, 0.09f, 6,  true,  now, 840u, gold_core});
    _spawn_sparks_custom(pos, 0.15f, 32, gold_core, gold_out,
                         0.45f, 2.20f, 1.8f, 3.8f, -0.5f, 1.35f, 520u, 440u);
    _trigger_shake(4.5f, 160u);

    FloatTextFx ft;
    ft.gc = pos;
    ft.text = zh_ui_active() ? "升级!" : "LEVEL UP!";
    ft.start_ms = now;
    ft.dur_ms = 1100u;
    ft.colour = YELLOW;
    ft.large = true;
    s_floats.push_back(std::move(ft));
}

void dgn_fx_on_cast_aura(const coord_def &pos, DgnFxElement elem)
{
    if (!wm || !crawl_state.need_save)
        return;
    const unsigned int now = _now_ms();
    const VColour primary = _elem_primary_col(elem);
    const VColour core    = _elem_core_col(elem);
    s_rings.push_back({pos, 0.08f, 0.24f, 0.88f, 0.09f, 6, true, now, 420u, primary});
    s_pillars.push_back({pos, 0.48f, 1.55f, now, 360u, _with_alpha(primary, 0.72f), _with_alpha(core, 0.78f)});
    _spawn_sparks_custom(pos, 0.18f, 14, core, primary,
                         0.35f, 1.35f, 1.3f, 2.6f, -0.6f, 1.05f, 300u, 240u);
}

void dgn_fx_on_game_message(const string &raw_msg)
{
    if (!crawl_state.need_save || raw_msg.empty())
        return;
    if (raw_msg.find("You pick up ") == 0 || raw_msg.find("You now have ") == 0)
    {
        _emit_sfx(SFX_BIT_PICKUP);
        if (you.on_current_level)
            dgn_fx_on_pickup(you.pos());
    }
    else if (raw_msg.find("You drink ") == 0 || raw_msg.find("You quaff ") == 0
             || raw_msg.find("You feel better.") == 0 || raw_msg.find("HP restored.") == 0)
    {
        _emit_sfx(SFX_BIT_POTION);
        if (you.on_current_level)
            dgn_fx_on_heal(you.pos(), 0);
    }
    else if (raw_msg.find("You cast ") == 0 || raw_msg.find("You read ") == 0
             || raw_msg.find("You add the spell ") == 0)
    {
        _emit_sfx(SFX_BIT_SPELL_CAST);
        if (you.on_current_level)
            dgn_fx_on_cast_aura(you.pos(), raw_msg.find("You read ") == 0 ? FX_ELEM_HOLY : FX_ELEM_ARCANE);
    }
    else if (raw_msg.find("You block ") == 0 || raw_msg.find("blocks your attack") != string::npos
             || raw_msg.find("You dodge ") == 0)
    {
        _emit_sfx(SFX_BIT_BLOCK_MISS);
    }
    else if (raw_msg.find("You have reached level ") == 0)
    {
        _emit_sfx(SFX_BIT_LEVEL_UP);
        if (you.on_current_level)
            dgn_fx_on_level_up(you.pos());
    }
}

void dgn_fx_get_shake_offset(float &out_dx, float &out_dy)
{
    out_dx = 0.0f;
    out_dy = 0.0f;
    if (!wm || s_shake_dur_ms == 0)
        return;
    const unsigned int now = _now_ms();
    if (now < s_shake_start_ms || now >= s_shake_start_ms + s_shake_dur_ms)
    {
        s_shake_dur_ms = 0;
        s_shake_amp = 0.0f;
        return;
    }
    const float t = (float)(now - s_shake_start_ms) / (float)s_shake_dur_ms;
    const float decay = (1.0f - t) * (1.0f - t);
    const float phase = (float)(now - s_shake_start_ms) * 0.068f;
    out_dx = sinf(phase * 1.7f) * s_shake_amp * decay;
    out_dy = cosf(phase * 2.3f) * s_shake_amp * decay * 0.78f;
}

bool dgn_fx_has_active()
{
    if (!wm)
        return false;
    const unsigned int now = _now_ms();
    _prune_expired(now);
    const bool shaking = (s_shake_dur_ms > 0 && now < s_shake_start_ms + s_shake_dur_ms);
    const bool hurting = (s_hurt_vignette_dur_ms > 0 && now < s_hurt_vignette_start_ms + s_hurt_vignette_dur_ms);
    return shaking || hurting
           || !s_slashes.empty() || !s_beams.empty() || !s_rings.empty()
           || !s_pillars.empty() || !s_sparks.empty() || !s_hitboxes.empty()
           || !s_floats.empty() || !s_steps.empty();
}

bool dgn_fx_in_dungeon_mode()
{
    return crawl_state.need_save && you.on_current_level && !crawl_state.game_is_arena();
}

void dgn_fx_update_hud_snapshot()
{
    HudSnapshot snap;
    snap.in_dungeon = dgn_fx_in_dungeon_mode();
    snap.popup_open = snap.in_dungeon && ui::has_layout();
    if (snap.in_dungeon)
    {
        snap.hp = you.hp;
        snap.hp_max = max(1, you.hp_max);
        snap.mp = you.magic_points;
        snap.mp_max = max(0, you.max_magic_points);
        snap.xl = you.experience_level;
        snap.ac = you.armour_class_scaled(1);
        snap.ev = you.evasion_scaled(1);
        snap.sh = player_displayed_shield_class();
        snap.name = you.your_name;

        const PlaceInfo &pi = you.get_place_info();
        string bname = branches[pi.branch].shortname;
        if (zh_ui_active())
            bname = zh_translate_text(bname);
        if (brdepth[pi.branch] > 1)
            snap.place = make_stringf("%s %dF", bname.c_str(), you.depth);
        else
            snap.place = bname;

        const item_def *wpn = you.weapon();
        if (wpn)
            snap.weapon = zh_translate_text(wpn->name(DESC_PLAIN, true));
        else
            snap.weapon = zh_ui_active() ? "徒手" : "Unarmed";

        // Detect underfoot contextual interaction: ground item pickup, stairs, shop, altar
        const int igrd = you.visible_igrd(you.pos());
        if (igrd != NON_ITEM)
        {
            snap.interact_key = "g";
            const item_def &it = env.item[igrd];
            string iname = it.name(DESC_PLAIN, true);
            if (zh_ui_active())
                iname = zh_translate_text(iname);
            // Sanitize delimiter '|' just in case
            for (char &ch : iname)
                if (ch == '|') ch = ' ';
            if (it.link != NON_ITEM)
                snap.interact_label = zh_ui_active() ? "拾取物品" : "Pick up items";
            else
                snap.interact_label = (zh_ui_active() ? "拾取 · " : "Pick up · ") + iname;
        }
        else
        {
            const dungeon_feature_type feat = env.grid(you.pos());
            const command_type sdir = feat_stair_direction(feat);
            if (feat == DNGN_ENTER_SHOP)
            {
                snap.interact_key = "<";
                snap.interact_label = zh_ui_active() ? "进入商店" : "Enter Shop";
            }
            else if (feat == DNGN_EXIT_DUNGEON)
            {
                // Only prompt exiting the dungeon once the player actually carries the Orb of Zot!
                if (player_has_orb())
                {
                    snap.interact_key = "<";
                    snap.interact_label = zh_ui_active() ? "携宝珠逃离" : "Escape!";
                }
            }
            else if (sdir == CMD_GO_DOWNSTAIRS)
            {
                snap.interact_key = ">";
                snap.interact_label = zh_ui_active() ? "下楼" : "Down";
            }
            else if (sdir == CMD_GO_UPSTAIRS)
            {
                snap.interact_key = "<";
                snap.interact_label = zh_ui_active() ? "上楼" : "Up";
            }
            else if (feat_is_altar(feat))
            {
                snap.interact_key = "p";
                snap.interact_label = zh_ui_active() ? "祈祷" : "Pray";
            }
        }

        if (s_has_last_pos && s_last_player_pos != you.pos()
            && grid_distance(s_last_player_pos, you.pos()) <= 2)
        {
            dgn_fx_on_player_step(s_last_player_pos, you.pos());
        }
        if (s_last_xl > 0 && snap.xl > s_last_xl)
        {
            _emit_sfx(SFX_BIT_LEVEL_UP);
            dgn_fx_on_level_up(you.pos());
        }
        if (s_last_hp > 0 && snap.hp >= s_last_hp + 4)
        {
            dgn_fx_on_heal(you.pos(), snap.hp - s_last_hp);
        }
        s_last_xl = snap.xl;
        s_last_hp = snap.hp;

        s_last_player_pos = you.pos();
        s_has_last_pos = true;
    }
    else
    {
        s_has_last_pos = false;
        s_last_xl = -1;
        s_last_hp = -1;
    }

    std::lock_guard<std::mutex> lock(s_hud_mutex);
    s_hud_snapshot = std::move(snap);
}

void dgn_fx_render_ground(int view_w, int view_h, int cx_to_gx, int cy_to_gy)
{
    if (!dgn_fx_in_dungeon_mode())
        return;

    const unsigned int now = _now_ms();
    const float pulse = 0.5f + 0.5f * sinf(now * 0.0042f);

    ShapeBuffer ground_buf;
    for (int vy = 0; vy < view_h; ++vy)
    {
        const int gy = vy + cy_to_gy;
        for (int vx = 0; vx < view_w; ++vx)
        {
            const int gx = vx + cx_to_gx;
            const coord_def gc(gx, gy);
            if (!in_bounds(gc))
                continue;
            const bool vis = you.see_cell(gc);
            if (!vis && !env.map_knowledge(gc).seen())
                continue;

            const dungeon_feature_type feat = vis ? env.grid(gc) : env.map_knowledge(gc).feat();
            if (feat == DNGN_UNSEEN || feat_is_wall(feat) || feat_is_closed_door(feat))
                continue;

            const float dim = vis ? 1.0f : 0.52f;
            const float fx = (float)vx;
            const float fy = (float)vy;

            auto _is_wall_at = [](const coord_def &p) -> bool {
                if (!in_bounds(p))
                    return false;
                const dungeon_feature_type f = you.see_cell(p)
                    ? env.grid(p) : env.map_knowledge(p).feat();
                return feat_is_wall(f) || feat_is_closed_door(f);
            };

            const bool wall_n = _is_wall_at(coord_def(gx, gy - 1));
            const bool wall_w = _is_wall_at(coord_def(gx - 1, gy));
            const bool wall_e = _is_wall_at(coord_def(gx + 1, gy));

            if (wall_n)
            {
                ground_buf.add(fx, fy, fx + 1.0f, fy + 0.09f, VColour(5, 6, 12, (unsigned char)(118.0f * dim)));
                ground_buf.add(fx, fy, fx + 1.0f, fy + 0.21f, VColour(5, 6, 12, (unsigned char)(66.0f * dim)));
                ground_buf.add(fx, fy, fx + 1.0f, fy + 0.35f, VColour(5, 6, 12, (unsigned char)(32.0f * dim)));
            }
            if (wall_w)
            {
                ground_buf.add(fx, fy, fx + 0.08f, fy + 1.0f, VColour(5, 6, 12, (unsigned char)(82.0f * dim)));
                ground_buf.add(fx, fy, fx + 0.19f, fy + 1.0f, VColour(5, 6, 12, (unsigned char)(36.0f * dim)));
            }
            if (wall_e)
                ground_buf.add(fx + 0.89f, fy, fx + 1.0f, fy + 1.0f, VColour(5, 6, 12, (unsigned char)(42.0f * dim)));
            if (!wall_n && !wall_w && _is_wall_at(coord_def(gx - 1, gy - 1)))
                ground_buf.add(fx, fy, fx + 0.18f, fy + 0.18f, VColour(5, 6, 12, (unsigned char)(52.0f * dim)));
        }
    }

    const coord_def ppos = you.pos();
    for (int dy = -8; dy <= 8; ++dy)
    {
        for (int dx = -8; dx <= 8; ++dx)
        {
            const coord_def gc(ppos.x + dx, ppos.y + dy);
            if (!in_bounds(gc) || !you.see_cell(gc))
                continue;
            const monster *mon = monster_at(gc);
            if (!mon || !you.can_see(*mon))
                continue;
            const float mx = (float)(gc.x - cx_to_gx);
            const float my = (float)(gc.y - cy_to_gy);
            if (mx < -1.0f || mx > view_w || my < -1.0f || my > view_h)
                continue;
            _add_contact_shadow(ground_buf, mx, my, 175);
            if (mon->friendly())
                _add_foot_ring(ground_buf, mx, my, VColour(85, 225, 135, 115));
            else
                _add_foot_ring(ground_buf, mx, my, VColour(225, 58, 52, (unsigned char)(95 + pulse * 35)));
        }
    }

    const float px = (float)(ppos.x - cx_to_gx);
    const float py = (float)(ppos.y - cy_to_gy);
    if (px >= -1.0f && px <= view_w && py >= -1.0f && py <= view_h)
    {
        _add_contact_shadow(ground_buf, px, py, 195);
        _add_foot_ring(ground_buf, px, py, VColour(255, 208, 102, (unsigned char)(110 + pulse * 45)));
        _add_corner_brackets(ground_buf, px, py, 0.20f, 0.045f,
                             VColour(245, 205, 108, (unsigned char)(140 + pulse * 55)));
    }
    ground_buf.draw();
}

void dgn_fx_render_world(int view_w, int view_h, int cx_to_gx, int cy_to_gy)
{
    if (!dgn_fx_in_dungeon_mode())
        return;

    const unsigned int now = _now_ms();
    _prune_expired(now);

    ShapeBuffer fx_buf;
    for (const auto &hb : s_hitboxes)
    {
        const float t = (float)(now - hb.start_ms) / (float)hb.dur_ms;
        const float ease = 1.0f - t * t;
        const float hx = (float)(hb.gc.x - cx_to_gx);
        const float hy = (float)(hb.gc.y - cy_to_gy);
        if (hx < -1.0f || hx > view_w || hy < -1.0f || hy > view_h)
            continue;
        VColour bcol = hb.col;
        bcol.a = (unsigned char)(hb.col.a * ease);
        VColour fcol = hb.col;
        fcol.a = (unsigned char)(115.0f * ease);
        _add_bordered_box(fx_buf, hx, hy, 0.075f, bcol, fcol);
    }
    if (fx_buf.size() > 0)
        fx_buf.draw();
}

void dgn_fx_render_iso_combat()
{
#ifdef USE_GL
    if (!dgn_fx_in_dungeon_mode() || !dgn_iso_is_active())
        return;

    const unsigned int now = _now_ms();
    _prune_expired(now);
    const bool hurting = (s_hurt_vignette_dur_ms > 0 && now < s_hurt_vignette_start_ms + s_hurt_vignette_dur_ms);
    if (!hurting && s_steps.empty() && s_hitboxes.empty() && s_slashes.empty()
        && s_beams.empty() && s_rings.empty() && s_pillars.empty() && s_sparks.empty())
        return;

    const float tw = dgn_iso_tile_width();
    const float th = dgn_iso_tile_height();
    VfxBatch vfx;

    // --- LAYER 1 (Standard Soft Alpha): Organic radial footstep dust clouds & hurt screen vignette ---
    vfx.begin(false);
    for (const auto &st : s_steps)
    {
        const float t = (float)(now - st.start_ms) / (float)st.dur_ms;
        const float ease = 1.0f - t;
        float cx, cy;
        dgn_iso_grid_to_screen((float)st.gc.x + 0.5f, (float)st.gc.y + 0.5f, 0.02f, cx, cy);
        const float spread = tw * (0.05f + t * 0.22f);
        const float rad = tw * (0.07f + t * 0.09f);
        const VColour dust_c(212, 206, 192, (unsigned char)(82.0f * ease * ease));
        const VColour dust_0(212, 206, 192, 0);
        const float rise = th * 0.24f * t;
        vfx.add_radial_disc(cx - spread, cy - rise * 0.8f, rad, rad * 0.68f, dust_c, dust_0, 12);
        vfx.add_radial_disc(cx + spread * 0.9f, cy - rise * 0.6f, rad * 0.9f, rad * 0.62f, dust_c, dust_0, 12);
        vfx.add_radial_disc(cx, cy - rise * 1.25f, rad * 0.78f, rad * 0.56f, dust_c, dust_0, 12);
    }

    // Subtle crimson edge vignette pulse when the hero takes damage
    if (hurting && wm)
    {
        const float t = (float)(now - s_hurt_vignette_start_ms) / (float)s_hurt_vignette_dur_ms;
        const float a = (1.0f - t) * (1.0f - t);
        const float sw = (float)wm->screen_width();
        const float sh = (float)wm->screen_height();
        const float edge = min(sw, sh) * 0.14f;
        const VColour vc(218, 22, 26, (unsigned char)(118.0f * a));
        const VColour v0(218, 22, 26, 0);
        // Top, bottom, left, right feathered warning glow bars
        vfx.add_quad(0, 0, vc, sw, 0, vc, sw, edge, v0, 0, edge, v0);
        vfx.add_quad(0, sh - edge, v0, sw, sh - edge, v0, sw, sh, vc, 0, sh, vc);
        vfx.add_quad(0, 0, vc, edge, 0, v0, edge, sh, v0, 0, sh, vc);
        vfx.add_quad(sw - edge, 0, v0, sw, 0, vc, sw, sh, vc, sw - edge, sh, v0);
    }
    vfx.flush();

    // --- LAYER 2 (Additive Glow Blending): 3A Light Pillars, Shockwave Rings, Beams, Slashes & Sparks ---
    vfx.begin(true);

    // A. Vertical Light Pillars (Kill soul burst, Heal emerald column, Level-up golden beam)
    for (const auto &pl : s_pillars)
    {
        const float t = (float)(now - pl.start_ms) / (float)pl.dur_ms;
        const float env_a = (t < 0.18f) ? (t / 0.18f) : powf(1.0f - (t - 0.18f) / 0.82f, 1.35f);
        float cx, fy;
        dgn_iso_grid_to_screen((float)pl.gc.x + 0.5f, (float)pl.gc.y + 0.5f, 0.0f, cx, fy);
        const float hb = tw * pl.width_tiles * (0.65f + 0.55f * t);
        const float ht = hb * 0.72f;
        const float height = th * pl.height_tiles * (0.70f + 0.50f * sinf(min(1.0f, t * 2.0f) * kPi * 0.5f));
        vfx.add_light_pillar(cx, fy + th * 0.15f, hb, ht, height,
                             _with_alpha(pl.outer_col, env_a * 0.85f),
                             _with_alpha(pl.core_col, env_a));
        // Base radial glow pool under pillar
        vfx.add_radial_disc(cx, fy + th * 0.08f, hb * 1.45f, hb * 0.72f,
                            _with_alpha(pl.outer_col, env_a * 0.80f),
                            VColour(pl.outer_col.r, pl.outer_col.g, pl.outer_col.b, 0), 18);
    }

    // B. 2.5D Perspective Expanding Shockwave Rings & Rotating Magic Sigils
    for (const auto &rg : s_rings)
    {
        const float t = (float)(now - rg.start_ms) / (float)rg.dur_ms;
        const float ease_out = 1.0f - (1.0f - t) * (1.0f - t);
        const float fade = powf(1.0f - t, 1.25f);
        float cx, cy;
        dgn_iso_grid_to_screen((float)rg.gc.x + 0.5f, (float)rg.gc.y + 0.5f, rg.z_tiles, cx, cy);
        const float rad_x = tw * (rg.r_start + (rg.r_end - rg.r_start) * ease_out);
        const float rad_y = rad_x * 0.52f; // True 2:1 isometric ground plane tilt!
        const float band = tw * rg.thickness * (1.0f - 0.55f * t);
        const float rot = rg.spin ? (t * 2.2f) : 0.0f;
        const VColour c_in(rg.col.r, rg.col.g, rg.col.b, 0);
        const VColour c_mid = _with_alpha(rg.col, fade);
        vfx.add_ring(cx, cy, max(1.0f, rad_x - band), max(1.0f, rad_y - band * 0.52f),
                     rad_x, rad_y, c_in, c_mid, rg.segs, rot);
        vfx.add_ring(cx, cy, rad_x, rad_y,
                     rad_x + band * 0.55f, rad_y + band * 0.28f, c_mid, c_in, rg.segs, rot);
    }

    // C. Soft Radial Impact Flash Orbs & Starburst Glints
    for (const auto &hb : s_hitboxes)
    {
        const float t = (float)(now - hb.start_ms) / (float)hb.dur_ms;
        const float ease = powf(1.0f - t, 1.6f);
        float hx, hy;
        dgn_iso_grid_to_screen((float)hb.gc.x + 0.5f, (float)hb.gc.y + 0.5f, 0.42f, hx, hy);
        const float r = tw * (0.38f + 0.28f * t);
        vfx.add_radial_disc(hx, hy, r, r * 0.85f,
                            _with_alpha(hb.col, ease * 0.72f),
                            VColour(hb.col.r, hb.col.g, hb.col.b, 0), 18);
        if (t < 0.55f)
        {
            const float st = 1.0f - t / 0.55f;
            vfx.add_starburst(hx, hy, tw * (0.48f * st + 0.14f), tw * (0.30f * st + 0.10f),
                              tw * 0.045f * st, 0.35f + t * 0.8f,
                              VColour(255, 252, 236, (unsigned char)(235.0f * st)),
                              VColour(hb.col.r, hb.col.g, hb.col.b, 0));
        }
    }

    // D. High-Energy Spell & Projectile Beams
    for (const auto &bm : s_beams)
    {
        const float t = (float)(now - bm.start_ms) / (float)bm.dur_ms;
        const float fade = (t < 0.22f) ? (t / 0.22f) : powf(1.0f - (t - 0.22f) / 0.78f, 1.3f);
        float x0, y0, x1, y1;
        dgn_iso_grid_to_screen((float)bm.from.x + 0.5f, (float)bm.from.y + 0.5f, 0.48f, x0, y0);
        dgn_iso_grid_to_screen((float)bm.to.x + 0.5f,   (float)bm.to.y + 0.5f,   0.48f, x1, y1);
        const float prog = min(1.0f, t * 3.2f);
        const float hx = x0 + (x1 - x0) * prog;
        const float hy = y0 + (y1 - y0) * prog;
        const float tail_p = max(0.0f, prog - 0.85f);
        const float tx = x0 + (x1 - x0) * tail_p;
        const float ty = y0 + (y1 - y0) * tail_p;
        vfx.add_comet(hx, hy, tx, ty, tw * 0.11f * fade,
                      _with_alpha(bm.outer_col, fade * 0.90f),
                      VColour(bm.outer_col.r, bm.outer_col.g, bm.outer_col.b, 0));
        vfx.add_comet(hx, hy, tx, ty, tw * 0.045f * fade,
                      _with_alpha(bm.core_col, fade),
                      VColour(bm.core_col.r, bm.core_col.g, bm.core_col.b, 0));
        vfx.add_radial_disc(hx, hy, tw * 0.24f * fade, tw * 0.24f * fade,
                            _with_alpha(bm.core_col, fade),
                            VColour(bm.outer_col.r, bm.outer_col.g, bm.outer_col.b, 0), 14);
    }

    // E. 3A Tapered Glowing Crescent Sword-Slash Ribbons
    for (const auto &sl : s_slashes)
    {
        const float t = (float)(now - sl.start_ms) / (float)sl.dur_ms;
        const float fade = (t < 0.20f) ? (t / 0.20f) : powf(1.0f - (t - 0.20f) / 0.80f, 1.35f);
        float fx, fy, tx, ty;
        dgn_iso_grid_to_screen((float)sl.from.x + 0.5f, (float)sl.from.y + 0.5f, 0.44f, fx, fy);
        dgn_iso_grid_to_screen((float)sl.to.x + 0.5f,   (float)sl.to.y + 0.5f,   0.44f, tx, ty);

        const float base_ang = atan2f(ty - fy, tx - fx) + sl.tilt;
        const float mx = fx * 0.22f + tx * 0.78f;
        const float my = fy * 0.22f + ty * 0.78f;

        const float rx = tw * (sl.crit ? 0.64f : 0.52f) * (0.86f + 0.22f * t);
        const float ry = rx * 0.74f;
        const float sweep = min(1.0f, t * 2.8f);
        const float tail_trim = max(0.0f, (t - 0.35f) / 0.65f);
        const float a_start = base_ang - 1.55f + tail_trim * 1.45f;
        const float a_end   = base_ang - 1.55f + sweep * 3.10f;

        const VColour outer = sl.crit
            ? VColour(255, 192, 54, (unsigned char)(238.0f * fade))
            : (sl.player_attack ? VColour(78, 224, 255, (unsigned char)(228.0f * fade))
                                : VColour(255, 68, 62, (unsigned char)(228.0f * fade)));
        const VColour core = sl.crit
            ? VColour(255, 252, 214, (unsigned char)(250.0f * fade))
            : VColour(246, 252, 255, (unsigned char)(245.0f * fade));

        if (a_end > a_start + 0.08f)
        {
            vfx.add_tapered_crescent(mx, my, rx, ry, a_start, a_end,
                                     tw * (sl.crit ? 0.135f : 0.105f),
                                     outer, core, 24);
        }
    }

    // F. Velocity-Stretched Glowing Comet Sparks (with parabolic gravity & air drag)
    for (const auto &sp : s_sparks)
    {
        const float t = (float)(now - sp.start_ms) / (float)sp.dur_ms;
        const float dt = (now - sp.start_ms) / 1000.0f;
        const float drag = 1.0f - 0.38f * t;
        const float cur_z = max(0.02f, sp.gz + sp.vz * dt - 0.5f * sp.gravity * dt * dt);
        float bx, by;
        dgn_iso_grid_to_screen(sp.gx, sp.gy, cur_z, bx, by);
        const float sx = bx + sp.vx * dt * drag * (tw * 0.52f);
        const float sy = by + sp.vy * dt * drag * (th * 0.72f);

        // Instantaneous velocity vector in screen px for comet stretching
        const float inst_vx = sp.vx * drag * (tw * 0.52f);
        const float inst_vy = sp.vy * drag * (th * 0.72f) - (sp.vz - sp.gravity * dt) * (th * 1.15f);
        const float tail_dt = 0.036f * sp.streak * (1.0f - 0.45f * t);
        const float tx = sx - inst_vx * tail_dt;
        const float ty = sy - inst_vy * tail_dt;

        const float hw = max(1.8f, sp.size * tw * (1.0f - 0.50f * t));
        const float alpha = powf(1.0f - t, 1.15f);
        vfx.add_comet(sx, sy, tx, ty, hw,
                      _with_alpha(sp.col, alpha),
                      VColour(sp.col.r, sp.col.g, sp.col.b, 0));
    }

    vfx.flush();
#endif
}

void dgn_fx_render_screen(FontWrapper *font,
                          int region_sx, int region_sy,
                          int cell_dx, int cell_dy,
                          int cx_to_gx, int cy_to_gy)
{
    if (!font || s_floats.empty() || !dgn_fx_in_dungeon_mode())
        return;

    const unsigned int now = _now_ms();
    _prune_expired(now);

    const bool iso = dgn_iso_is_active();
    const float rise_span = iso ? (dgn_iso_tile_height() * 1.45f) : (cell_dy * 1.05f);

    for (const auto &ft : s_floats)
    {
        const float t = (float)(now - ft.start_ms) / (float)ft.dur_ms;
        // Snappy pop-out + smooth decelerating float
        const float pop = (t < 0.16f) ? (sinf((t / 0.16f) * kPi * 0.5f) * 0.28f) : 0.28f;
        const float rise = (pop + (1.0f - (1.0f - t) * (1.0f - t)) * 0.72f) * rise_span;

        int px = 0;
        int py = 0;
        if (iso)
        {
            float sx, sy;
            dgn_iso_grid_to_screen((float)ft.gc.x + 0.5f, (float)ft.gc.y + 0.5f, 1.02f, sx, sy);
            px = (int)sx;
            py = max(10, (int)(sy - rise));
        }
        else
        {
            const int gx = ft.gc.x - cx_to_gx;
            const int gy = ft.gc.y - cy_to_gy;
            px = region_sx + gx * cell_dx + cell_dx / 2;
            py = max(10, (int)(region_sy + gy * cell_dy - rise));
        }

        const formatted_string text(ft.text, ft.colour);
        font->render_hover_string(px, py, text);
    }
}

#ifdef __ANDROID__
extern "C" JNIEXPORT jstring JNICALL
Java_org_develz_crawl_DungeonCrawlStoneSoup_nativeGetHudState(JNIEnv *jenv, jclass /*clazz*/)
{
    HudSnapshot snap;
    {
        std::lock_guard<std::mutex> lock(s_hud_mutex);
        snap = s_hud_snapshot;
    }
    string payload = make_stringf("%d|%d|%d|%d|%d|%d|%s|%s|%s|%d|%d|%d|%s|%s|%d",
                                  snap.in_dungeon ? 1 : 0,
                                  snap.hp, snap.hp_max,
                                  snap.mp, snap.mp_max,
                                  snap.xl,
                                  snap.place.c_str(),
                                  snap.weapon.c_str(),
                                  snap.name.c_str(),
                                  snap.ac, snap.ev, snap.sh,
                                  snap.interact_key.c_str(),
                                  snap.interact_label.c_str(),
                                  snap.popup_open ? 1 : 0);
    return jenv->NewStringUTF(payload.c_str());
}

extern "C" JNIEXPORT jint JNICALL
Java_org_develz_crawl_DungeonCrawlStoneSoup_nativeDrainSoundMask(JNIEnv * /*jenv*/, jclass /*clazz*/)
{
    return static_cast<jint>(s_sound_mask.exchange(0u, std::memory_order_relaxed));
}
#endif

#else // !USE_TILE_LOCAL

void dgn_fx_on_melee_hit(const coord_def &, const coord_def &, int, bool, bool) {}
void dgn_fx_on_kill(const coord_def &, bool) {}
void dgn_fx_on_spell_hit(const coord_def &, int, bool, const coord_def &, DgnFxElement) {}
void dgn_fx_on_heal(const coord_def &, int) {}
void dgn_fx_on_miss_or_block(const coord_def &, bool) {}
void dgn_fx_on_player_step(const coord_def &, const coord_def &) {}
void dgn_fx_on_pickup(const coord_def &) {}
void dgn_fx_on_level_up(const coord_def &) {}
void dgn_fx_on_cast_aura(const coord_def &, DgnFxElement) {}
void dgn_fx_on_game_message(const string &) {}
void dgn_fx_get_shake_offset(float &dx, float &dy) { dx = 0.0f; dy = 0.0f; }
bool dgn_fx_has_active() { return false; }
bool dgn_fx_in_dungeon_mode() { return false; }
void dgn_fx_update_hud_snapshot() {}
void dgn_fx_render_ground(int, int, int, int) {}
void dgn_fx_render_world(int, int, int, int) {}
void dgn_fx_render_iso_combat() {}
void dgn_fx_render_screen(FontWrapper *, int, int, int, int, int, int) {}

#endif
