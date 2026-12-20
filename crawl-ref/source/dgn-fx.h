#pragma once

#include <string>
#include "coord-def.h"

class FontWrapper;

// Element colour theme for spells, beams & special combat VFX
enum DgnFxElement
{
    FX_ELEM_ARCANE = 0, // Electric cyan-violet
    FX_ELEM_FIRE   = 1, // Blazing amber-orange
    FX_ELEM_COLD   = 2, // Frost ice-blue
    FX_ELEM_POISON = 3, // Toxic emerald-acid
    FX_ELEM_HOLY   = 4, // Radiant gold
    FX_ELEM_SHADOW = 5, // Crimson-violet dark energy
};

// Trigger dynamic 2.5D / 2D dungeon combat, spell & world VFX
void dgn_fx_on_melee_hit(const coord_def &attacker_pos,
                         const coord_def &defender_pos,
                         int damage,
                         bool player_attack,
                         bool crit = false);
void dgn_fx_on_kill(const coord_def &pos, bool player_kill = true);
void dgn_fx_on_spell_hit(const coord_def &target_pos, int damage, bool player_cast = true,
                         const coord_def &caster_pos = coord_def(0, 0),
                         DgnFxElement elem = FX_ELEM_ARCANE);
void dgn_fx_on_heal(const coord_def &target_pos, int amount);
void dgn_fx_on_miss_or_block(const coord_def &target_pos, bool blocked);
void dgn_fx_on_player_step(const coord_def &old_pos, const coord_def &new_pos);
void dgn_fx_on_pickup(const coord_def &pos);
void dgn_fx_on_level_up(const coord_def &pos);
void dgn_fx_on_cast_aura(const coord_def &pos, DgnFxElement elem = FX_ELEM_ARCANE);
void dgn_fx_on_game_message(const string &raw_msg);

// Micro camera screen-shake offset in logical screen pixels (decays smoothly to 0)
void dgn_fx_get_shake_offset(float &out_dx, float &out_dy);

// Frame lifecycle & query
bool dgn_fx_has_active();
bool dgn_fx_in_dungeon_mode();
void dgn_fx_update_hud_snapshot();

// Desktop combat/dungeon SFX controls (Windows PlaySound / macOS AudioToolbox)
void dgn_fx_init_sfx_prefs();
bool dgn_fx_sfx_enabled();
void dgn_fx_set_sfx_enabled(bool enabled, bool persist = true);
bool dgn_fx_toggle_sfx();

// Ground-layer rendering (legacy 2D fallback)
void dgn_fx_render_ground(int view_w, int view_h, int cx_to_gx, int cy_to_gy);

// World-space foreground rendering (legacy 2D fallback)
void dgn_fx_render_world(int view_w, int view_h, int cx_to_gx, int cy_to_gy);

// 2.5D Isometric high-precision Additive-Glow OpenGL ES combat & spell VFX
void dgn_fx_render_iso_combat();

// Screen-space rendering (called after glmanager->reset_scissor(), draws crisp floating numbers)
void dgn_fx_render_screen(FontWrapper *font,
                          int region_sx, int region_sy,
                          int cell_dx, int cell_dy,
                          int cx_to_gx, int cy_to_gy);
