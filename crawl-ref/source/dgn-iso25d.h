#pragma once

#include <string>

// Cross-platform Haoke visual rendering mode:
//   0 = HAOKE_VIEW_PIXEL  : 2D classic 32x32 crisp pixel art (GL_NEAREST, zero wall occlusion)
//   1 = HAOKE_VIEW_HD2D   : 3D steep top-down camera over the real 3D Blender dungeon
//   2 = HAOKE_VIEW_ISO25D : 3D dark-fantasy Diablo isometric camera with front-wall cutaway
enum HaokeViewMode
{
    HAOKE_VIEW_PIXEL  = 0,
    HAOKE_VIEW_HD2D   = 1,
    HAOKE_VIEW_ISO25D = 2,
};

HaokeViewMode haoke_get_view_mode();
void haoke_set_view_mode(HaokeViewMode mode, bool persist = true);
HaokeViewMode haoke_cycle_view_mode();
bool haoke_consume_textures_dirty();
void haoke_init_view_mode();
bool haoke_is_pixel_mode();
const char *haoke_view_mode_code(HaokeViewMode mode);
string haoke_view_mode_display_name(HaokeViewMode mode);

// Persistent cross-platform preference helpers for desktop builds (F6 view mode / F7 SFX)
bool haoke_load_pref_value(const string &key, string &out_val);
void haoke_save_pref_value(const string &key, const string &val);

#ifdef USE_TILE_LOCAL
// Desktop F6 (3-mode view switch) / F7 (combat SFX toggle) handler
bool haoke_handle_desktop_hotkey(int sym);
#endif

#ifdef USE_TILE_LOCAL

#include "coord-def.h"
#include "rltiles/tiledef_defines.h"
#include "viewgeom.h"

class ImageManager;
class FontWrapper;
struct dolls_data;

// Check if 2.5D isometric dungeon rendering is active for the current frame (all platforms)
bool dgn_iso_is_active();

// Synchronize the 2.5D isometric camera geometry from DungeonRegion layout
void dgn_iso_update_camera(int region_sx, int region_sy,
                           int region_w, int region_h,
                           int cell_dx, int cell_dy,
                           int cx_to_gx, int cy_to_gy,
                           int view_w, int view_h);

// Exact forward/inverse isometric transforms shared by rendering, touch hit-testing,
// combat VFX, floating damage numbers, and hover tags.
void dgn_iso_grid_to_screen(float gx, float gy, float gz_tiles,
                            float &out_px, float &out_py);

bool dgn_iso_screen_to_grid(int screen_px, int screen_py,
                            int &out_gx, int &out_gy);

float dgn_iso_tile_width();
float dgn_iso_tile_height();

// Main full-scene 2.5D isometric OpenGL/GLES dungeon renderer
void dgn_iso_render_dungeon(const ImageManager *im,
                            const crawl_view_buffer &vbuf,
                            int cx_to_gx, int cy_to_gy,
                            const coord_def &mouse_cursor,
                            const coord_def &tut_cursor,
                            const coord_def &map_cursor);

// Continuous world-space 2D HD ground, 4-way autotiled walls & curved shorelines renderer
bool dgn_cont2d_render_ground(const crawl_view_buffer &vbuf,
                              int cx_to_gx, int cy_to_gy);

// ============================================================================
// Haoke v3 3D-to-2D ("3渲2") Hero/Monster Animation, 3D Weapons & VFX Engine
// ============================================================================
bool haoke_3d2d_draw_ui_tile(tileidx_t tile, int x, int y, int size_px);
bool haoke_3d2d_draw_player_doll(const dolls_data &doll, int x, int y, int size_px);
bool haoke_3d2d_is_fg_tile_handled(tileidx_t fg_idx);
void haoke_3d2d_notify_player_move(const coord_def &from, const coord_def &to);
void haoke_3d2d_notify_melee_attack(const coord_def &attacker, const coord_def &target,
                                    bool is_player, bool crit);
void haoke_3d2d_notify_spell_cast(const coord_def &caster);
bool haoke_3d2d_has_active_anim();
void haoke_3d2d_render_2d_actors(const crawl_view_buffer &vbuf,
                                 int cx_to_gx, int cy_to_gy);
void haoke_3d2d_render_2d_vfx_cellspace(int view_w, int view_h,
                                        int cx_to_gx, int cy_to_gy);

// Smooth 60 FPS animated pacing for click-to-walk & auto-explore in 3D mode
void haoke_3d_animate_travel_step(bool is_explore);

#endif // USE_TILE_LOCAL
