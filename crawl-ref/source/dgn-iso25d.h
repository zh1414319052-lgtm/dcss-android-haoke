#pragma once

#ifdef USE_TILE_LOCAL

#include "coord-def.h"
#include "viewgeom.h"

class ImageManager;
class FontWrapper;

// Check if Android 2.5D isometric dungeon rendering is active for the current frame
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

// Main full-scene 2.5D isometric OpenGL ES dungeon renderer
void dgn_iso_render_dungeon(const ImageManager *im,
                            const crawl_view_buffer &vbuf,
                            int cx_to_gx, int cy_to_gy,
                            const coord_def &mouse_cursor,
                            const coord_def &tut_cursor,
                            const coord_def &map_cursor);

#endif // USE_TILE_LOCAL
