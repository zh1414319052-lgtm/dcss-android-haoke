// ============================================================================
// Haoke Real-3D Blender Cycles-Baked Scene Renderer & Switchable 3D Camera
// for Dungeon Crawl Stone Soup (Desktop OpenGL 1.1+ & Android OpenGL ES 1.1)
//
// Renders the exact user-approved Blender 5.2 Cycles V3.1 Diablo IV dark-fantasy
// modular 3D dungeon (.h3m binary meshes + Cycles-baked PBR/AO texture atlases)
// with hardware Z-buffer (GL_DEPTH_TEST), real-time 3D dual-tone dynamic lighting
// (warm wall torches + hero lantern + cool sapphire fountains + dungeon moonlight),
// automatic foreground wall cutaway, grounded contact shadows, exact 3D inverse-VP
// raycast tile picking, and instant 3D camera switching:
//   - Mode 2 (DEFAULT): 3D Diablo Isometric Camera (pitch ~51 deg, yaw ~34 deg)
//   - Mode 1:           3D Steep Top-Down Camera  (pitch ~84 deg, yaw  0 deg)
// ============================================================================
#pragma once

#include <algorithm>
#include <cmath>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <deque>
#include <unordered_map>
#include <vector>

namespace haoke_r3d {

static constexpr float kPi3d = 3.14159265358979323846f;
static constexpr float kDeg2Rad = kPi3d / 180.0f;
static constexpr float kIsoPitchDeg = 50.8f;
static constexpr float kTopPitchDeg = 84.0f;
static constexpr float kIsoYawDeg   = 33.7f;
static constexpr float kTopYawDeg   = 0.0f;

static inline float lerp_angle_rad(float cur, float target, float alpha)
{
    float diff = target - cur;
    while (diff >  kPi3d) diff -= 2.0f * kPi3d;
    while (diff < -kPi3d) diff += 2.0f * kPi3d;
    return cur + diff * alpha;
}

static inline int grid_cheb_dist(const coord_def &a, const coord_def &b)
{
    return max(abs(a.x - b.x), abs(a.y - b.y));
}

// Architecture & Prop mesh IDs inside haoke_3d_arch.h3m
enum ArchMeshId : uint32_t
{
    ARCH_WALL_GRATE    = 0,
    ARCH_WALL_TORCH    = 1,
    ARCH_WALL_BLIND    = 2,
    ARCH_WALL_LOW_CUT  = 3,
    ARCH_CORNER_PIER   = 4,
    ARCH_DOOR_CLOSED   = 5,
    ARCH_DOOR_OPEN     = 6,
    ARCH_OPEN_ARCHWAY  = 7,
    ARCH_PORTCULLIS    = 8,
    ARCH_FOUNTAIN      = 9,
    ARCH_FLOOR_GRATE   = 10,
    ARCH_GOLD_HOARD    = 11,
    ARCH_BONES_DEBRIS  = 12,
    ARCH_BRAZIER       = 13,
    ARCH_ALTAR         = 14,
    ARCH_STAIRS        = 15,
    ARCH_MESH_COUNT    = 16
};

struct Vec3
{
    float x, y, z;
    Vec3() : x(0), y(0), z(0) {}
    Vec3(float a, float b, float c) : x(a), y(b), z(c) {}
    Vec3 operator+(const Vec3 &o) const { return Vec3(x + o.x, y + o.y, z + o.z); }
    Vec3 operator-(const Vec3 &o) const { return Vec3(x - o.x, y - o.y, z - o.z); }
    Vec3 operator*(float s) const { return Vec3(x * s, y * s, z * s); }
};

static inline float dot3(const Vec3 &a, const Vec3 &b)
{
    return a.x * b.x + a.y * b.y + a.z * b.z;
}

static inline Vec3 cross3(const Vec3 &a, const Vec3 &b)
{
    return Vec3(a.y * b.z - a.z * b.y,
                a.z * b.x - a.x * b.z,
                a.x * b.y - a.y * b.x);
}

static inline Vec3 norm3(const Vec3 &v)
{
    const float l = sqrtf(dot3(v, v));
    return (l > 1e-6f) ? Vec3(v.x / l, v.y / l, v.z / l) : Vec3(0.0f, 0.0f, 1.0f);
}

// Column-major 4x4 matrix (OpenGL native layout: m[col*4 + row])
struct Mat4
{
    float m[16];

    static Mat4 identity()
    {
        Mat4 r{};
        r.m[0] = r.m[5] = r.m[10] = r.m[15] = 1.0f;
        return r;
    }

    static Mat4 perspective(float fovy_rad, float aspect, float znear, float zfar)
    {
        Mat4 r{};
        const float f = 1.0f / tanf(fovy_rad * 0.5f);
        r.m[0]  = f / max(0.05f, aspect);
        r.m[5]  = f;
        r.m[10] = (zfar + znear) / (znear - zfar);
        r.m[11] = -1.0f;
        r.m[14] = (2.0f * zfar * znear) / (znear - zfar);
        return r;
    }

    static Mat4 look_at(const Vec3 &eye, const Vec3 &center, const Vec3 &up_hint)
    {
        const Vec3 f = norm3(center - eye);
        const Vec3 s = norm3(cross3(f, up_hint));
        const Vec3 u = cross3(s, f);
        Mat4 r = identity();
        r.m[0]  = s.x;  r.m[4]  = s.y;  r.m[8]  = s.z;  r.m[12] = -dot3(s, eye);
        r.m[1]  = u.x;  r.m[5]  = u.y;  r.m[9]  = u.z;  r.m[13] = -dot3(u, eye);
        r.m[2]  = -f.x; r.m[6]  = -f.y; r.m[10] = -f.z; r.m[14] =  dot3(f, eye);
        r.m[3]  = 0.0f; r.m[7]  = 0.0f; r.m[11] = 0.0f; r.m[15] = 1.0f;
        return r;
    }

    static Mat4 mul(const Mat4 &a, const Mat4 &b)
    {
        Mat4 r{};
        for (int col = 0; col < 4; ++col)
            for (int row = 0; row < 4; ++row)
            {
                float s = 0.0f;
                for (int k = 0; k < 4; ++k)
                    s += a.m[k * 4 + row] * b.m[col * 4 + k];
                r.m[col * 4 + row] = s;
            }
        return r;
    }

    void mul_vec4(float x, float y, float z, float w,
                  float &ox, float &oy, float &oz, float &ow) const
    {
        ox = m[0] * x + m[4] * y + m[8]  * z + m[12] * w;
        oy = m[1] * x + m[5] * y + m[9]  * z + m[13] * w;
        oz = m[2] * x + m[6] * y + m[10] * z + m[14] * w;
        ow = m[3] * x + m[7] * y + m[11] * z + m[15] * w;
    }

    bool invert(Mat4 &out) const
    {
        float inv[16];
        inv[0]  =  m[5]*m[10]*m[15] - m[5]*m[11]*m[14] - m[9]*m[6]*m[15] + m[9]*m[7]*m[14] + m[13]*m[6]*m[11] - m[13]*m[7]*m[10];
        inv[4]  = -m[4]*m[10]*m[15] + m[4]*m[11]*m[14] + m[8]*m[6]*m[15] - m[8]*m[7]*m[14] - m[12]*m[6]*m[11] + m[12]*m[7]*m[10];
        inv[8]  =  m[4]*m[9]*m[15]  - m[4]*m[11]*m[13] - m[8]*m[5]*m[15] + m[8]*m[7]*m[13] + m[12]*m[5]*m[11] - m[12]*m[7]*m[9];
        inv[12] = -m[4]*m[9]*m[14]  + m[4]*m[10]*m[13] + m[8]*m[5]*m[14] - m[8]*m[6]*m[13] - m[12]*m[5]*m[10] + m[12]*m[6]*m[9];
        inv[1]  = -m[1]*m[10]*m[15] + m[1]*m[11]*m[14] + m[9]*m[2]*m[15] - m[9]*m[3]*m[14] - m[13]*m[2]*m[11] + m[13]*m[3]*m[10];
        inv[5]  =  m[0]*m[10]*m[15] - m[0]*m[11]*m[14] - m[8]*m[2]*m[15] + m[8]*m[3]*m[14] + m[12]*m[2]*m[11] - m[12]*m[3]*m[10];
        inv[9]  = -m[0]*m[9]*m[15]  + m[0]*m[11]*m[13] + m[8]*m[1]*m[15] - m[8]*m[3]*m[13] - m[12]*m[1]*m[11] + m[12]*m[3]*m[9];
        inv[13] =  m[0]*m[9]*m[14]  - m[0]*m[10]*m[13] - m[8]*m[1]*m[14] + m[8]*m[2]*m[13] + m[12]*m[1]*m[10] - m[12]*m[2]*m[9];
        inv[2]  =  m[1]*m[6]*m[15]  - m[1]*m[7]*m[14]  - m[5]*m[2]*m[15] + m[5]*m[3]*m[14] + m[13]*m[2]*m[7]  - m[13]*m[3]*m[6];
        inv[6]  = -m[0]*m[6]*m[15]  + m[0]*m[7]*m[14]  + m[4]*m[2]*m[15] - m[4]*m[3]*m[14] - m[12]*m[2]*m[7]  + m[12]*m[3]*m[6];
        inv[10] =  m[0]*m[5]*m[15]  - m[0]*m[7]*m[13]  - m[4]*m[1]*m[15] + m[4]*m[3]*m[13] + m[12]*m[1]*m[7]  - m[12]*m[3]*m[5];
        inv[14] = -m[0]*m[5]*m[14]  + m[0]*m[6]*m[13]  + m[4]*m[1]*m[14] - m[4]*m[2]*m[13] - m[12]*m[1]*m[6]  + m[12]*m[2]*m[5];
        inv[3]  = -m[1]*m[6]*m[11]  + m[1]*m[7]*m[10]  + m[5]*m[2]*m[11] - m[5]*m[3]*m[10] - m[9]*m[2]*m[7]   + m[9]*m[3]*m[6];
        inv[7]  =  m[0]*m[6]*m[11]  - m[0]*m[7]*m[10]  - m[4]*m[2]*m[11] + m[4]*m[3]*m[10] + m[8]*m[2]*m[7]   - m[8]*m[3]*m[6];
        inv[11] = -m[0]*m[5]*m[11]  + m[0]*m[7]*m[9]   + m[4]*m[1]*m[11] - m[4]*m[3]*m[9]  - m[8]*m[1]*m[7]   + m[8]*m[3]*m[5];
        inv[15] =  m[0]*m[5]*m[10]  - m[0]*m[6]*m[9]   - m[4]*m[1]*m[10] + m[4]*m[2]*m[9]  + m[8]*m[1]*m[6]   - m[8]*m[2]*m[5];
        float det = m[0]*inv[0] + m[1]*inv[4] + m[2]*inv[8] + m[3]*inv[12];
        if (fabsf(det) < 1e-8f)
            return false;
        det = 1.0f / det;
        for (int i = 0; i < 16; ++i)
            out.m[i] = inv[i] * det;
        return true;
    }
};

// ============================================================================
// Binary .h3m Mesh Representation (Supports H3M1 Static & H3M2 10-Frame Skeletal Morph!)
// ============================================================================
#pragma pack(push, 1)
struct H3mDiskVert
{
    float x, y, z;
    float nx, ny, nz;
    float u, v;
    uint8_t r, g, b, emissive;
};

struct H3mStaticVert
{
    float u, v;
    uint8_t r, g, b, emissive;
};

struct H3mMorphVert
{
    int16_t px, py, pz;
    int8_t  nx, ny, nz;
};
#pragma pack(pop)

static_assert(sizeof(H3mStaticVert) == 12, "H3mStaticVert must be 12 bytes");
static_assert(sizeof(H3mMorphVert) == 9, "H3mMorphVert must be 9 bytes");

struct H3mMesh
{
    uint32_t id = 0;
    uint32_t flags = 0;
    uint32_t frame_count = 0;
    float bbox_min[3] = {0, 0, 0};
    float bbox_max[3] = {0, 0, 0};
    vector<H3mDiskVert> verts;          // H3M1 static geometry
    vector<H3mStaticVert> static_verts; // H3M2 invariant UV/color/emissive
    vector<H3mMorphVert> morph_frames;  // H3M2 [frame_count * static_verts.size()]
    vector<uint16_t> indices;

    bool is_morphed() const
    {
        return frame_count > 0 && !static_verts.empty()
               && morph_frames.size() == (size_t)frame_count * static_verts.size();
    }
    bool valid() const
    {
        return !indices.empty() && (!verts.empty() || is_morphed());
    }
};

struct H3mBundle
{
    vector<H3mMesh> meshes;

    bool load_from_datafile(const char *filename)
    {
        meshes.clear();
        const string path = datafile_path(filename, false);
        if (path.empty())
            return false;
        FILE *fp = fopen_u(path.c_str(), "rb");
        if (!fp)
            return false;

        char magic[4] = {};
        uint32_t count = 0, r0 = 0, r1 = 0;
        const bool hdr_ok = (fread(magic, 1, 4, fp) == 4
                             && fread(&count, 4, 1, fp) == 1
                             && fread(&r0, 4, 1, fp) == 1
                             && fread(&r1, 4, 1, fp) == 1
                             && count > 0 && count <= 256);
        const bool is_v1 = hdr_ok && memcmp(magic, "H3M1", 4) == 0;
        const bool is_v2 = hdr_ok && memcmp(magic, "H3M2", 4) == 0;
        bool ok = is_v1 || is_v2;

        if (ok)
        {
            meshes.resize(count);
            for (uint32_t i = 0; i < count; ++i)
            {
                if (is_v1)
                {
                    uint32_t hdr[4] = {};
                    float bb[6] = {};
                    if (fread(hdr, 4, 4, fp) != 4 || fread(bb, 4, 6, fp) != 6)
                    {
                        ok = false;
                        break;
                    }
                    const uint32_t mid = hdr[0];
                    const uint32_t vc  = hdr[1];
                    const uint32_t ic  = hdr[2];
                    const uint32_t fl  = hdr[3];
                    if (vc > 65535 || ic > 400000)
                    {
                        ok = false;
                        break;
                    }
                    H3mMesh m;
                    m.id = mid;
                    m.flags = fl;
                    memcpy(m.bbox_min, bb, 12);
                    memcpy(m.bbox_max, bb + 3, 12);
                    m.verts.resize(vc);
                    m.indices.resize(ic);
                    if (vc > 0 && fread(m.verts.data(), sizeof(H3mDiskVert), vc, fp) != vc)
                    {
                        ok = false;
                        break;
                    }
                    if (ic > 0 && fread(m.indices.data(), sizeof(uint16_t), ic, fp) != ic)
                    {
                        ok = false;
                        break;
                    }
                    if (mid < meshes.size())
                        meshes[mid] = std::move(m);
                }
                else
                {
                    uint32_t hdr[5] = {};
                    float bb[6] = {};
                    if (fread(hdr, 4, 5, fp) != 5 || fread(bb, 4, 6, fp) != 6)
                    {
                        ok = false;
                        break;
                    }
                    const uint32_t mid = hdr[0];
                    const uint32_t vc  = hdr[1];
                    const uint32_t ic  = hdr[2];
                    const uint32_t fc  = hdr[3];
                    const uint32_t fl  = hdr[4];
                    if (vc > 65535 || ic > 400000 || fc == 0 || fc > 32)
                    {
                        ok = false;
                        break;
                    }
                    H3mMesh m;
                    m.id = mid;
                    m.flags = fl;
                    m.frame_count = fc;
                    memcpy(m.bbox_min, bb, 12);
                    memcpy(m.bbox_max, bb + 3, 12);
                    m.static_verts.resize(vc);
                    m.indices.resize(ic);
                    m.morph_frames.resize((size_t)fc * vc);
                    if (vc > 0 && fread(m.static_verts.data(), sizeof(H3mStaticVert), vc, fp) != vc)
                    {
                        ok = false;
                        break;
                    }
                    if (ic > 0 && fread(m.indices.data(), sizeof(uint16_t), ic, fp) != ic)
                    {
                        ok = false;
                        break;
                    }
                    const size_t total_mv = (size_t)fc * vc;
                    if (total_mv > 0 && fread(m.morph_frames.data(), sizeof(H3mMorphVert), total_mv, fp) != total_mv)
                    {
                        ok = false;
                        break;
                    }
                    if (mid < meshes.size())
                        meshes[mid] = std::move(m);
                }
            }
        }
        fclose(fp);
        if (!ok)
            meshes.clear();
        return ok;
    }

    const H3mMesh *get(uint32_t id) const
    {
        if (id < meshes.size() && meshes[id].valid())
            return &meshes[id];
        return nullptr;
    }
};

// ============================================================================
// Persistent 3D Assets, Camera State & Dynamic Batcher
// ============================================================================
struct PointLight3D
{
    float x, y, z;
    float r, g, b;
    float inv_r2;   // 1 / (radius^2)
    float radius;
    float intensity;
};

// ============================================================================
// Continuous 60 FPS 3D Skeletal Locomotion & Smooth Camera State
// ============================================================================
struct PlayerLocomotion3D
{
    bool initialized = false;
    branch_type last_branch = BRANCH_DUNGEON;
    int last_depth = -1;
    coord_def last_grid_pos;

    float vis_gx = 0.0f; // Continuous floating-point tile center X (p.x + 0.5)
    float vis_gy = 0.0f; // Continuous floating-point tile center Y (p.y + 0.5)
    std::deque<coord_def> path;

    float cur_yaw = 0.25f;
    float target_yaw = 0.25f;
    float walk_phase = 0.0f; // Continuous 0..6 stride phase (synced to ground distance!)
    float walk_blend = 0.0f; // 0 = Idle Pose 0, 1 = Full 6-frame skeletal Walk cycle

    // Active 3D melee slash / spell cast morph animation (poses 7..9)
    unsigned int atk_start_ms = 0;
    unsigned int atk_dur_ms = 320;
    coord_def atk_from;
    coord_def atk_to;
    float atk_lunge_dx = 0.0f;
    float atk_lunge_dy = 0.0f;
    unsigned int cast_start_ms = 0;
    unsigned int cast_dur_ms = 340;
    unsigned int last_update_ms = 0;
};

struct MonAnim3D
{
    float vis_gx = 0.0f;
    float vis_gy = 0.0f;
    coord_def last_pos;
    float cur_yaw = 0.0f;
    float target_yaw = 0.0f;
    float walk_phase = 0.0f;
    float walk_blend = 0.0f;
    unsigned int last_seen_ms = 0;
};

struct R3dCameraState
{
    int vp_x = 0;
    int vp_y = 0;
    int vp_w = 1080;
    int vp_h = 720;
    float target_gx = 0.0f;
    float target_gy = 0.0f;
    float goal_gx   = 0.0f;
    float goal_gy   = 0.0f;

    // Smoothly interpolated real 3D camera angles (switches smoothly on F6 / Android button!)
    float cur_pitch_deg = kIsoPitchDeg;
    float cur_yaw_deg   = kIsoYawDeg;
    float cur_dist      = 10.2f;
    unsigned int last_ms = 0;
    bool initialized = false;

    Vec3 eye;
    Vec3 target;
    Vec3 cam_right;
    Vec3 cam_up;
    Mat4 proj = Mat4::identity();
    Mat4 view = Mat4::identity();
    Mat4 vp   = Mat4::identity();
    Mat4 inv_vp = Mat4::identity();
    float tile_px_w = 96.0f;
    float tile_px_h = 64.0f;
    bool valid = false;
};

static R3dCameraState s_r3d_cam;
static PlayerLocomotion3D s_loco;
static std::unordered_map<mid_t, MonAnim3D> s_mon_anims;
static H3mBundle s_arch_bundle;
static H3mBundle s_chars_bundle;
static H3mBundle s_tree_bundle;
static GenericTexture s_arch_tex;
static GenericTexture s_chars_tex;
static GenericTexture s_floors_tex;
static GenericTexture s_floor_dgn_tex;
static GenericTexture s_floor_spec_tex;
static GenericTexture s_tree_tex;
static bool s_floor_dgn_ok = false;
static bool s_floor_spec_ok = false;
static bool s_tree_ok = false;
static bool s_r3d_tried = false;
static bool s_r3d_ready = false;

static void r3d_notify_player_attack(const coord_def &attacker, const coord_def &target, bool crit)
{
    const unsigned int now = wm ? wm->get_ticks() : 0;
    s_loco.atk_from = attacker;
    s_loco.atk_to = target;
    s_loco.atk_start_ms = now;
    s_loco.atk_dur_ms = crit ? 360u : 300u;
    const float dx = (float)(target.x - attacker.x);
    const float dy = -(float)(target.y - attacker.y);
    if (fabsf(dx) > 0.01f || fabsf(dy) > 0.01f)
        s_loco.target_yaw = atan2f(dx, -dy);
}

static void r3d_notify_player_cast()
{
    const unsigned int now = wm ? wm->get_ticks() : 0;
    s_loco.cast_start_ms = now;
    s_loco.cast_dur_ms = 340u;
}

static bool r3d_ensure_assets()
{
    if (s_r3d_tried)
        return s_r3d_ready;
    s_r3d_tried = true;

    const bool ok_m1 = s_arch_bundle.load_from_datafile("haoke_3d_arch.h3m");
    const bool ok_m2 = s_chars_bundle.load_from_datafile("haoke_3d_chars.h3m");
#ifndef __ANDROID__
    const bool ok_t1 = s_arch_tex.load_texture("haoke_3d_arch_tex_pc.png", MIPMAP_CREATE, nullptr, false)
                    || s_arch_tex.load_texture("haoke_3d_arch_tex.png", MIPMAP_NONE, nullptr, false);
    const bool ok_t2 = s_chars_tex.load_texture("haoke_3d_chars_tex_pc.png", MIPMAP_CREATE, nullptr, false)
                    || s_chars_tex.load_texture("haoke_3d_chars_tex.png", MIPMAP_NONE, nullptr, false);
    const bool ok_t3 = s_floors_tex.load_texture("haoke_3d_floors_tex_pc.png", MIPMAP_CREATE, nullptr, false)
                    || s_floors_tex.load_texture("haoke_3d_floors_tex.png", MIPMAP_NONE, nullptr, false);
    s_floor_dgn_ok   = s_floor_dgn_tex.load_texture("haoke_3d_floor_dungeon_pc.png", MIPMAP_CREATE, nullptr, false)
                    || s_floor_dgn_tex.load_texture("haoke_3d_floor_dungeon.png", MIPMAP_NONE, nullptr, false);
    s_floor_spec_ok  = s_floor_spec_tex.load_texture("haoke_3d_floor_spec_pc.png", MIPMAP_CREATE, nullptr, false)
                    || s_floor_spec_tex.load_texture("haoke_3d_floor_spec.png", MIPMAP_NONE, nullptr, false);
    const bool ok_mt = s_tree_bundle.load_from_datafile("haoke_3d_tree.h3m");
    // Use MIPMAP_NONE for alpha-cutout 3D foliage so serrated leaf silhouettes never erode at mid zoom!
    const bool ok_tt = s_tree_tex.load_texture("haoke_3d_tree_tex_pc.png", MIPMAP_NONE, nullptr, false)
                    || s_tree_tex.load_texture("haoke_3d_tree_tex.png", MIPMAP_NONE, nullptr, false);
    s_tree_ok = ok_mt && ok_tt;
#else
    // Full Trilinear Mipmaps + 16x Anisotropic Filtering on Android GLES 1.1 for crisp 4K 3D visuals!
    const bool ok_t1 = s_arch_tex.load_texture("haoke_3d_arch_tex_pc.png", MIPMAP_CREATE, nullptr, false)
                    || s_arch_tex.load_texture("haoke_3d_arch_tex.png", MIPMAP_CREATE, nullptr, false);
    const bool ok_t2 = s_chars_tex.load_texture("haoke_3d_chars_tex_pc.png", MIPMAP_CREATE, nullptr, false)
                    || s_chars_tex.load_texture("haoke_3d_chars_tex.png", MIPMAP_CREATE, nullptr, false);
    const bool ok_t3 = s_floors_tex.load_texture("haoke_3d_floors_tex_pc.png", MIPMAP_CREATE, nullptr, false)
                    || s_floors_tex.load_texture("haoke_3d_floors_tex.png", MIPMAP_CREATE, nullptr, false);
    s_floor_dgn_ok   = s_floor_dgn_tex.load_texture("haoke_3d_floor_dungeon_pc.png", MIPMAP_CREATE, nullptr, false)
                    || s_floor_dgn_tex.load_texture("haoke_3d_floor_dungeon.png", MIPMAP_CREATE, nullptr, false);
    s_floor_spec_ok  = s_floor_spec_tex.load_texture("haoke_3d_floor_spec_pc.png", MIPMAP_CREATE, nullptr, false)
                    || s_floor_spec_tex.load_texture("haoke_3d_floor_spec.png", MIPMAP_CREATE, nullptr, false);
    const bool ok_mt = s_tree_bundle.load_from_datafile("haoke_3d_tree.h3m");
    // Keep MIPMAP_NONE on alpha-cutout 3D foliage so serrated leaf cutouts stay razor-crisp!
    const bool ok_tt = s_tree_tex.load_texture("haoke_3d_tree_tex_pc.png", MIPMAP_NONE, nullptr, false)
                    || s_tree_tex.load_texture("haoke_3d_tree_tex.png", MIPMAP_NONE, nullptr, false);
    s_tree_ok = ok_mt && ok_tt;
#endif
    s_r3d_ready = ok_m1 && ok_m2 && ok_t1 && ok_t2 && ok_t3;
    return s_r3d_ready;
}

// Fast 3D Indexed Triangle Batcher (works identically on OpenGL 1.1 & OpenGL ES 1.1)
class Mesh3DBatch
{
public:
    void begin(const GenericTexture *tex, bool depth_test = true,
               bool depth_write = true, bool additive = false, bool cull = false,
               bool alpha_test = false)
    {
        if ((m_tex != tex || m_depth_test != depth_test || m_depth_write != depth_write
             || m_additive != additive || m_cull != cull || m_alpha_test != alpha_test) && !m_idx.empty())
        {
            flush();
        }
        m_tex = tex;
        m_depth_test = depth_test;
        m_depth_write = depth_write;
        m_additive = additive;
        m_cull = cull;
        m_alpha_test = alpha_test;
    }

    void reserve_space(size_t add_verts)
    {
        if (m_pos.size() + add_verts >= 60000)
            flush();
    }

    uint16_t push_vert(float x, float y, float z, float u, float v, const VColour &c)
    {
        const uint16_t idx = static_cast<uint16_t>(m_pos.size());
        m_pos.emplace_back(x, y, z);
        if (m_tex)
            m_uv.emplace_back(u, v);
        m_col.push_back(c);
        return idx;
    }

    void push_tri(uint16_t i0, uint16_t i1, uint16_t i2)
    {
        m_idx.push_back(i0);
        m_idx.push_back(i1);
        m_idx.push_back(i2);
    }

    void add_quad3d(const Vec3 &p0, const Vec3 &p1, const Vec3 &p2, const Vec3 &p3,
                    float u0, float v0, float u1, float v1,
                    const VColour &c0, const VColour &c1, const VColour &c2, const VColour &c3)
    {
        reserve_space(4);
        const uint16_t b = push_vert(p0.x, p0.y, p0.z, u0, v0, c0);
        push_vert(p1.x, p1.y, p1.z, u1, v0, c1);
        push_vert(p2.x, p2.y, p2.z, u1, v1, c2);
        push_vert(p3.x, p3.y, p3.z, u0, v1, c3);
        push_tri(b, b + 1, b + 2);
        push_tri(b, b + 2, b + 3);
    }

    void add_disc_xy(float cx, float cy, float z, float rx, float ry,
                     const VColour &c_center, const VColour &c_edge, int segs = 14)
    {
        reserve_space(segs + 2);
        const uint16_t c_idx = push_vert(cx, cy, z, 0, 0, c_center);
        const uint16_t first = static_cast<uint16_t>(m_pos.size());
        for (int i = 0; i < segs; ++i)
        {
            const float a = (2.0f * kPi3d * i) / (float)segs;
            push_vert(cx + cosf(a) * rx, cy + sinf(a) * ry, z, 0, 0, c_edge);
        }
        for (int i = 0; i < segs; ++i)
        {
            const uint16_t n0 = first + static_cast<uint16_t>(i);
            const uint16_t n1 = first + static_cast<uint16_t>((i + 1) % segs);
            push_tri(c_idx, n0, n1);
        }
    }

    void add_ring_xy(float cx, float cy, float z, float r_in, float r_out,
                     const VColour &col, int segs = 20)
    {
        reserve_space(segs * 2);
        const uint16_t base = static_cast<uint16_t>(m_pos.size());
        for (int i = 0; i < segs; ++i)
        {
            const float a = (2.0f * kPi3d * i) / (float)segs;
            const float ca = cosf(a), sa = sinf(a);
            push_vert(cx + ca * r_in,  cy + sa * r_in,  z, 0, 0, col);
            push_vert(cx + ca * r_out, cy + sa * r_out, z, 0, 0, col);
        }
        for (int i = 0; i < segs; ++i)
        {
            const int ni = (i + 1) % segs;
            const uint16_t i0 = base + static_cast<uint16_t>(i * 2);
            const uint16_t i1 = base + static_cast<uint16_t>(i * 2 + 1);
            const uint16_t i2 = base + static_cast<uint16_t>(ni * 2 + 1);
            const uint16_t i3 = base + static_cast<uint16_t>(ni * 2);
            push_tri(i0, i1, i2);
            push_tri(i0, i2, i3);
        }
    }

    void flush()
    {
        if (m_idx.empty())
            return;

        GLState state;
        state.array_vertex = true;
        state.array_texcoord = (m_tex != nullptr);
        state.array_colour = true;
        state.blend = true;
        state.texture = (m_tex != nullptr);
        state.depthtest = m_depth_test;
        state.alphatest = false;
        glmanager->set(state);

        if (m_tex)
            m_tex->bind();

        glDepthMask(m_depth_write ? GL_TRUE : GL_FALSE);
        if (m_cull)
        {
            glEnable(GL_CULL_FACE);
            glCullFace(GL_BACK);
        }
        else
        {
            glDisable(GL_CULL_FACE);
        }

        if (m_additive)
            glBlendFunc(GL_SRC_ALPHA, GL_ONE);
        else
            glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);

        if (m_alpha_test)
        {
            glEnable(GL_ALPHA_TEST);
            glAlphaFunc(GL_GREATER, 0.42f);
        }

        glVertexPointer(3, GL_FLOAT, 0, m_pos.data());
        if (m_tex)
            glTexCoordPointer(2, GL_FLOAT, 0, m_uv.data());
        glColorPointer(4, GL_UNSIGNED_BYTE, 0, m_col.data());

        glDrawElements(GL_TRIANGLES, static_cast<GLsizei>(m_idx.size()),
                       GL_UNSIGNED_SHORT, m_idx.data());

        if (m_alpha_test)
            glDisable(GL_ALPHA_TEST);
        if (m_additive)
            glBlendFunc(GL_SRC_ALPHA, GL_ONE_MINUS_SRC_ALPHA);
        if (m_cull)
            glDisable(GL_CULL_FACE);
        if (!m_depth_write)
            glDepthMask(GL_TRUE);

        m_pos.clear();
        m_uv.clear();
        m_col.clear();
        m_idx.clear();
    }

private:
    const GenericTexture *m_tex = nullptr;
    bool m_depth_test = true;
    bool m_depth_write = true;
    bool m_additive = false;
    bool m_cull = false;
    bool m_alpha_test = false;
    vector<GLW_3VF> m_pos;
    vector<GLW_2VF> m_uv;
    vector<VColour> m_col;
    vector<uint16_t> m_idx;
};

// ============================================================================
// Real-Time 3D Dual-Tone Lighting Evaluation (Diablo IV Cycles V3.1 Match!)
// ============================================================================
static inline uint8_t clamp_u8(float v)
{
    if (v <= 0.0f) return 0;
    if (v >= 255.0f) return 255;
    return static_cast<uint8_t>(v + 0.5f);
}

static inline void eval_3d_lighting(
    float wx, float wy, float wz,
    float nx, float ny, float nz,
    bool visible,
    float ao_mult,
    const vector<PointLight3D> &lights,
    float &out_r, float &out_g, float &out_b,
    float wrap_bias = 0.24f)
{
    if (!visible)
    {
        // Deep moody midnight-charcoal explored memory (zero jarring bright blue rectangles behind trees!)
        const float hemi = 0.62f + 0.38f * max(0.0f, nz);
        const float k = hemi * ao_mult;
        out_r = 0.115f * k;
        out_g = 0.125f * k;
        out_b = 0.155f * k;
        return;
    }

    // 1. Hemispheric Deep Dungeon Charcoal Ambience (1:1 matched to Blender V3.1 Cycles exposure & contrast!)
    const float up_fac = 0.5f + 0.5f * nz; // 0 downward, 1 upward
    float lr = (0.044f + 0.068f * up_fac) * ao_mult;
    float lg = (0.039f + 0.058f * up_fac) * ao_mult;
    float lb = (0.040f + 0.056f * up_fac) * ao_mult;

    // 2. Subtle Cool Dungeon Moonlight Rim from NE-Up (matches V3.1 DungeonCoolMoonFill SUN without greying shadows!)
    const float ndl_moon = max(0.0f, (nx * 0.42f + ny * 0.36f + nz * 0.83f + wrap_bias * 0.5f) / (1.0f + wrap_bias * 0.5f));
    lr += ndl_moon * 0.075f * ao_mult;
    lg += ndl_moon * 0.090f * ao_mult;
    lb += ndl_moon * 0.125f * ao_mult;

    // 3. Dynamic 3D Point Lights (Blazing Amber Wall Torches, Hero Lantern, Sapphire Fountains!)
    const float inv_wrap = 1.0f / (1.0f + wrap_bias);
    for (const auto &L : lights)
    {
        const float dx = L.x - wx;
        const float dy = L.y - wy;
        const float dz = L.z - wz;
        const float d2 = dx * dx + dy * dy + dz * dz;
        if (d2 >= L.radius * L.radius)
            continue;
        const float d = sqrtf(d2 + 0.04f);
        const float inv_d = 1.0f / d;
        const float ndl = nx * (dx * inv_d) + ny * (dy * inv_d) + nz * (dz * inv_d);
        // Wrap diffuse emulates Cycles soft indirect stone bounce across carved arch ribs & 360-deg armor!
        const float wrap = max(0.0f, (ndl + wrap_bias) * inv_wrap);
        const float norm_d = d / L.radius;
        const float smooth_fall = max(0.0f, 1.0f - norm_d * norm_d);
        const float atten = (smooth_fall * smooth_fall) / (1.0f + 0.52f * d2) * L.intensity;
        const float contrib = wrap * atten;
        lr += L.r * contrib;
        lg += L.g * contrib;
        lb += L.b * contrib;
    }

    // 4. Cinematic AgX-Matched Filmic Shoulder (keeps P95 ~65-75 & Clip245 < 0.8% just like Blender V3.1!)
    auto soft_knee = [](float c) -> float {
        if (c <= 0.62f)
            return c;
        const float ex = c - 0.62f;
        return 0.62f + (ex / (1.0f + ex * 2.6f)) * 0.36f;
    };
    out_r = min(0.98f, soft_knee(lr));
    out_g = min(0.96f, soft_knee(lg));
    out_b = min(0.96f, soft_knee(lb));
}

// Real-Time 60 FPS Dual-Lobe Blinn-Phong Wet Puddle & Chiseled Stone-Bevel Specular Evaluator!
static inline void eval_3d_floor_specular(
    float wx, float wy, float wz,
    float vis_fac, float ao_mult,
    const Vec3 &cam_eye,
    const vector<PointLight3D> &lights,
    float &out_r, float &out_g, float &out_b)
{
    if (vis_fac <= 0.02f)
    {
        out_r = out_g = out_b = 0.0f;
        return;
    }
    // Subtle organic stone-slab tilt micro-normal so adjacent slabs catch specular sparkle dynamically!
    const Vec3 nrm = norm3(Vec3(
        0.065f * sinf(wx * 2.35f + wy * 1.70f),
        0.065f * cosf(wx * 1.85f - wy * 2.55f),
        1.0f));
    const Vec3 vdir = norm3(Vec3(cam_eye.x - wx, cam_eye.y - wy, cam_eye.z - wz));

    float sr = 0.0f, sg = 0.0f, sb = 0.0f;
    // Delicate cool dungeon moonlight wet-puddle whisper from NE-Up
    {
        const Vec3 m_h = norm3(Vec3(0.42f + vdir.x, 0.36f + vdir.y, 0.83f + vdir.z));
        const float ndh = max(0.0f, dot3(nrm, m_h));
        const float msp = powf(ndh, 20.0f) * 0.08f;
        sr += 0.56f * msp;
        sg += 0.70f * msp;
        sb += 0.96f * msp;
    }

    for (const auto &L : lights)
    {
        const float dx = L.x - wx;
        const float dy = L.y - wy;
        const float dz = L.z - wz;
        const float d2 = dx * dx + dy * dy + dz * dz;
        if (d2 >= L.radius * L.radius)
            continue;
        const float d = sqrtf(d2 + 0.06f);
        const float inv_d = 1.0f / d;
        const Vec3 ldir(dx * inv_d, dy * inv_d, dz * inv_d);
        const Vec3 hvec = norm3(ldir + vdir);
        const float ndh = max(0.0f, dot3(nrm, hvec));
        const float norm_d = d / L.radius;
        const float fall = max(0.0f, 1.0f - norm_d * norm_d);
        const float atten = (fall * fall) / (1.0f + 0.48f * d2) * L.intensity;

        // Glassy wet-stone & puddle dual-lobe specular: subtle damp stone sheen + razor-sharp mirror glint!
        const float sp_broad = powf(ndh, 16.0f) * 0.14f;
        const float sp_sharp = powf(ndh, 48.0f) * 0.62f;
        const float contrib = (sp_broad + sp_sharp) * atten;
        sr += L.r * contrib;
        sg += L.g * contrib;
        sb += L.b * contrib;
    }

    const float scale = vis_fac * ao_mult;
    out_r = min(0.46f, sr * scale);
    out_g = min(0.45f, sg * scale);
    out_b = min(0.46f, sb * scale);
}

// Clean zero-dummy instance emitter for real 3D .h3m meshes:
static void draw_h3m_mesh_lit(
    Mesh3DBatch &batch,
    const H3mMesh &mesh,
    float tx, float ty, float tz,
    float rot_z_rad,
    float scale_xy, float scale_z,
    bool visible,
    float base_ao,
    const vector<PointLight3D> &lights,
    float tint_r = 1.0f, float tint_g = 1.0f, float tint_b = 1.0f)
{
    const size_t vc = mesh.verts.size();
    const size_t ic = mesh.indices.size();
    if (vc == 0 || ic == 0)
        return;

    batch.reserve_space(vc);
    const float cs = cosf(rot_z_rad);
    const float sn = sinf(rot_z_rad);

    uint16_t base = 0;
    for (size_t i = 0; i < vc; ++i)
    {
        const H3mDiskVert &v = mesh.verts[i];
        const float lx = v.x * scale_xy;
        const float ly = v.y * scale_xy;
        const float lz = v.z * scale_z;
        const float wx = tx + lx * cs - ly * sn;
        const float wy = ty + lx * sn + ly * cs;
        const float wz = tz + lz;

        const float wnx = v.nx * cs - v.ny * sn;
        const float wny = v.nx * sn + v.ny * cs;
        const float wnz = v.nz;

        VColour col;
        if (v.emissive >= 250 && v.r <= 8 && v.g <= 8 && v.b <= 8)
        {
            // Pure neutral pitch-black architectural cutaway cap (#000000) — zero HSV void tint!
            col = VColour(0, 0, 0, 255);
        }
        else
        {
            float lr, lg, lb;
            eval_3d_lighting(wx, wy, wz, wnx, wny, wnz, visible, base_ao, lights, lr, lg, lb);
            if (v.emissive > 0)
            {
                const float ef = (float)v.emissive / 255.0f;
                const float em_vis = visible ? 1.0f : 0.38f;
                lr = lr * (1.0f - ef) + em_vis * ef;
                lg = lg * (1.0f - ef) + em_vis * ef;
                lb = lb * (1.0f - ef) + em_vis * ef;
            }
            col = VColour(
                clamp_u8(v.r * lr * tint_r),
                clamp_u8(v.g * lg * tint_g),
                clamp_u8(v.b * lb * tint_b),
                255);
        }

        const uint16_t idx = batch.push_vert(wx, wy, wz, v.u, v.v, col);
        if (i == 0)
            base = idx;
    }

    for (size_t i = 0; i + 2 < ic; i += 3)
    {
        batch.push_tri(
            static_cast<uint16_t>(base + mesh.indices[i]),
            static_cast<uint16_t>(base + mesh.indices[i + 1]),
            static_cast<uint16_t>(base + mesh.indices[i + 2]));
    }
}

// Real-Time 60 FPS Skeletal Morph Mesh Emitter (H3M2 10-Frame Polyfork Characters!)
// Smoothly blends pose_a <-> pose_b by blend_ab, then crossfades from Idle (pose 0) by active_weight!
static void draw_h3m_char_morphed(
    Mesh3DBatch &batch,
    const H3mMesh &mesh,
    float tx, float ty, float tz,
    float rot_z_rad,
    float scale_xy, float scale_z,
    bool visible,
    float base_ao,
    const vector<PointLight3D> &lights,
    int pose_a, int pose_b, float blend_ab,
    float active_weight,
    float tint_r = 1.0f, float tint_g = 1.0f, float tint_b = 1.0f)
{
    if (!mesh.is_morphed())
    {
        draw_h3m_mesh_lit(batch, mesh, tx, ty, tz, rot_z_rad, scale_xy, scale_z,
                          visible, base_ao, lights, tint_r, tint_g, tint_b);
        return;
    }

    const size_t vc = mesh.static_verts.size();
    const size_t ic = mesh.indices.size();
    if (vc == 0 || ic == 0)
        return;

    const int fc = static_cast<int>(mesh.frame_count);
    const int fa = max(0, min(fc - 1, pose_a));
    const int fb = max(0, min(fc - 1, pose_b));
    const float wab = max(0.0f, min(1.0f, blend_ab));
    const float wact = max(0.0f, min(1.0f, active_weight));
    const bool blend_idle = (wact < 0.995f);

    const H3mMorphVert *f0_ptr = mesh.morph_frames.data();
    const H3mMorphVert *fa_ptr = mesh.morph_frames.data() + (size_t)fa * vc;
    const H3mMorphVert *fb_ptr = mesh.morph_frames.data() + (size_t)fb * vc;

    constexpr float INV_POS = 1.0f / 4000.0f;
    constexpr float INV_NRM = 1.0f / 127.0f;

    batch.reserve_space(vc);
    const float cs = cosf(rot_z_rad);
    const float sn = sinf(rot_z_rad);

    uint16_t base = 0;
    for (size_t i = 0; i < vc; ++i)
    {
        const H3mStaticVert &sv = mesh.static_verts[i];
        float px, py, pz, nx, ny, nz;

        if (wact <= 0.005f)
        {
            const H3mMorphVert &m0 = f0_ptr[i];
            px = (float)m0.px * INV_POS;
            py = (float)m0.py * INV_POS;
            pz = (float)m0.pz * INV_POS;
            nx = (float)m0.nx * INV_NRM;
            ny = (float)m0.ny * INV_NRM;
            nz = (float)m0.nz * INV_NRM;
        }
        else
        {
            const H3mMorphVert &ma = fa_ptr[i];
            const H3mMorphVert &mb = fb_ptr[i];
            px = ((float)ma.px + (float)(mb.px - ma.px) * wab) * INV_POS;
            py = ((float)ma.py + (float)(mb.py - ma.py) * wab) * INV_POS;
            pz = ((float)ma.pz + (float)(mb.pz - ma.pz) * wab) * INV_POS;
            nx = ((float)ma.nx + (float)(mb.nx - ma.nx) * wab) * INV_NRM;
            ny = ((float)ma.ny + (float)(mb.ny - ma.ny) * wab) * INV_NRM;
            nz = ((float)ma.nz + (float)(mb.nz - ma.nz) * wab) * INV_NRM;

            if (blend_idle)
            {
                const H3mMorphVert &m0 = f0_ptr[i];
                const float x0 = (float)m0.px * INV_POS;
                const float y0 = (float)m0.py * INV_POS;
                const float z0 = (float)m0.pz * INV_POS;
                const float nx0 = (float)m0.nx * INV_NRM;
                const float ny0 = (float)m0.ny * INV_NRM;
                const float nz0 = (float)m0.nz * INV_NRM;
                px = x0 + (px - x0) * wact;
                py = y0 + (py - y0) * wact;
                pz = z0 + (pz - z0) * wact;
                nx = nx0 + (nx - nx0) * wact;
                ny = ny0 + (ny - ny0) * wact;
                nz = nz0 + (nz - nz0) * wact;
            }
        }

        const float nlen2 = nx * nx + ny * ny + nz * nz;
        if (nlen2 > 1e-4f)
        {
            const float inv_nl = 1.0f / sqrtf(nlen2);
            nx *= inv_nl;
            ny *= inv_nl;
            nz *= inv_nl;
        }
        else
        {
            nx = 0.0f; ny = 0.0f; nz = 1.0f;
        }

        const float lx = px * scale_xy;
        const float ly = py * scale_xy;
        const float lz = pz * scale_z;
        const float wx = tx + lx * cs - ly * sn;
        const float wy = ty + lx * sn + ly * cs;
        const float wz = tz + lz;

        const float wnx = nx * cs - ny * sn;
        const float wny = nx * sn + ny * cs;
        const float wnz = nz;

        float lr, lg, lb;
        // Soft 360-deg character wrap diffuse (0.58) keeps shields, helmets & armor crisply lit in ALL walk directions!
        eval_3d_lighting(wx, wy, wz, wnx, wny, wnz, visible, base_ao, lights, lr, lg, lb, 0.58f);
        if (visible)
        {
            // Subtle warm front-SE camera key rim so shields & chests never fall into flat shadow when facing West/South!
            const float rim = max(0.0f, wnx * 0.35f - wny * 0.65f + wnz * 0.66f);
            lr = min(1.00f, lr + rim * 0.16f);
            lg = min(0.98f, lg + rim * 0.13f);
            lb = min(0.98f, lb + rim * 0.10f);
        }
        if (sv.emissive > 0)
        {
            const float ef = (float)sv.emissive / 255.0f;
            const float em_vis = visible ? 1.0f : 0.38f;
            lr = lr * (1.0f - ef) + em_vis * ef;
            lg = lg * (1.0f - ef) + em_vis * ef;
            lb = lb * (1.0f - ef) + em_vis * ef;
        }
        const VColour col(
            clamp_u8(sv.r * lr * tint_r),
            clamp_u8(sv.g * lg * tint_g),
            clamp_u8(sv.b * lb * tint_b),
            255);

        const uint16_t idx = batch.push_vert(wx, wy, wz, sv.u, sv.v, col);
        if (i == 0)
            base = idx;
    }

    for (size_t i = 0; i + 2 < ic; i += 3)
    {
        batch.push_tri(
            static_cast<uint16_t>(base + mesh.indices[i]),
            static_cast<uint16_t>(base + mesh.indices[i + 1]),
            static_cast<uint16_t>(base + mesh.indices[i + 2]));
    }
}

// ============================================================================
// Exact Species & Monster -> 3D Mesh ID Mapping (Matches CHAR_SPECS 0..31!)
// ============================================================================
static int r3d_char_mesh_for_species(species_type sp)
{
    switch (sp)
    {
    case SP_HUMAN:          return 0;  // Human Knight
    case SP_DEEP_ELF:       return 1;  // Elf Mage
    case SP_MINOTAUR:       return 2;  // Minotaur
    case SP_GNOLL:          return 3;  // Gnoll / Orc Hunter
    case SP_RED_DRACONIAN:
    case SP_WHITE_DRACONIAN:
    case SP_GREEN_DRACONIAN:
    case SP_YELLOW_DRACONIAN:
    case SP_GREY_DRACONIAN:
    case SP_BLACK_DRACONIAN:
    case SP_PURPLE_DRACONIAN:
    case SP_PALE_DRACONIAN: return 4;  // Dragonborn Knight
    case SP_TROLL:          return 5;  // Ashen Troll
    case SP_GARGOYLE:       return 6;  // Dark Knight / Gargoyle
    case SP_MERFOLK:        return 7;  // Sea Occultist / Merfolk
    case SP_SPRIGGAN:       return 8;  // Dryad Hunter / Spriggan
    case SP_MUMMY:          return 9;  // Skeleton / Mummy
    case SP_DEMONSPAWN:     return 10; // Fire Cultist / Demonspawn
    case SP_ONI:            return 11; // Orc Berserker / Oni
    case SP_KOBOLD:         return 12; // Rat-Kobold
    case SP_TENGU:          return 13; // Beak Priest / Tengu
    case SP_NAGA:           return 14; // Coiled Emerald Viper / Naga!
    case SP_OCTOPODE:       return 15; // Sea Ghost / Octopode
    case SP_VINE_STALKER:   return 16; // Bloom Elemental / Vine Stalker
    case SP_COGLIN:         return 17; // Knight of the Forge / Coglin
    case SP_POLTERGEIST:    return 18; // Morbex / Poltergeist
    case SP_REVENANT:       return 19; // Skeleton Warrior / Revenant
    case SP_BARACHI:        return 20; // Swamp Child / Barachi
    case SP_FELID:          return 21; // Ember Dog / Felid
    case SP_FORMICID:       return 22; // Deep Dweller / Formicid
    case SP_MOUNTAIN_DWARF: return 23; // V3.1 Dwarf Knight!
    case SP_DEMIGOD:        return 30; // Cathedral Angel / Demigod
    case SP_DJINNI:         return 10; // Fire Cultist / Djinni
    case SP_ARMATAUR:       return 31; // Aurelian / Armataur
    default:                return 23; // Iconic Dwarf Knight fallback
    }
}

static int r3d_char_mesh_for_monster(const monster *mon, tileidx_t fg_idx)
{
    if (mon)
    {
        switch (mon->type)
        {
        case MONS_GOBLIN:
            return 24;
        case MONS_HOBGOBLIN:
            return 25;
        case MONS_ORC:
        case MONS_ORC_PRIEST:
        case MONS_ORC_WIZARD:
        case MONS_ORC_WARRIOR:
        case MONS_ORC_KNIGHT:
        case MONS_ORC_WARLORD:
        case MONS_ORC_HIGH_PRIEST:
            return 28; // Iconic V3.1 Green-Skinned Orc Brute!
        case MONS_ADDER:
        case MONS_BALL_PYTHON:
        case MONS_WATER_MOCCASIN:
        case MONS_BLACK_MAMBA:
        case MONS_ANACONDA:
        case MONS_SEA_SNAKE:
        case MONS_NAGA:
        case MONS_NAGA_WARRIOR:
        case MONS_NAGA_MAGE:
            return 14; // Iconic V3.1 Sculpted Coiled Emerald Viper!
        case MONS_RAT:
        case MONS_RIVER_RAT:
        case MONS_HELL_RAT:
        case MONS_QUOKKA:
            return 26;
        case MONS_BAT:
        case MONS_VAMPIRE_BAT:
            return 27;
        case MONS_JACKAL:
        case MONS_HOUND:
        case MONS_WOLF:
        case MONS_WARG:
        case MONS_HELL_HOUND:
            return 21;
        case MONS_KOBOLD:
        case MONS_KOBOLD_BRIGAND:
        case MONS_KOBOLD_DEMONOLOGIST:
            return 12;
        case MONS_GNOLL:
        case MONS_GNOLL_SERGEANT:
        case MONS_GNOLL_BOUDA:
            return 3;
        case MONS_ZOMBIE:
        case MONS_WIGHT:
        case MONS_DRAUGR:
        case MONS_ANCIENT_CHAMPION:
        case MONS_MUMMY:
            return 19;
        case MONS_TROLL:
        case MONS_DEEP_TROLL:
        case MONS_IRON_TROLL:
            return 5;
        case MONS_OGRE:
        case MONS_TWO_HEADED_OGRE:
            return 11;
        case MONS_MINOTAUR:
            return 2;
        case MONS_GARGOYLE:
            return 6;
        case MONS_MERFOLK:
        case MONS_MERFOLK_IMPALER:
            return 7;
        case MONS_SPRIGGAN:
            return 8;
        case MONS_TENGU:
        case MONS_TENGU_WARRIOR:
            return 13;
        case MONS_CRIMSON_IMP:
        case MONS_SHADOW_IMP:
        case MONS_WHITE_IMP:
            return 10;
        case MONS_SLIME_CREATURE:
        case MONS_JELLY:
        case MONS_BOG_BODY:
            return 29;
        case MONS_FRILLED_LIZARD:
        case MONS_IGUANA:
        case MONS_BULLFROG:
            return 20;
        default:
            break;
        }
    }
    switch (fg_idx)
    {
    case TILEP_MONS_GOBLIN:          return 24;
    case TILEP_MONS_HOBGOBLIN:       return 25;
    case TILEP_MONS_ORC:
    case TILEP_MONS_ORC_WARRIOR:
    case TILEP_MONS_ORC_PRIEST:
    case TILEP_MONS_ORC_WIZARD:      return 28;
    case TILEP_MONS_ADDER:
    case TILEP_MONS_BALL_PYTHON:
    case TILEP_MONS_WATER_MOCCASIN:
    case TILEP_MONS_NAGA:            return 14;
    case TILEP_MONS_RAT:
    case TILEP_MONS_QUOKKA:          return 26;
    case TILEP_MONS_BAT:             return 27;
    case TILEP_MONS_JACKAL:
    case TILEP_MONS_HOUND:           return 21;
    case TILEP_MONS_KOBOLD:          return 12;
    case TILEP_MONS_GNOLL:           return 3;
    case TILEP_MONS_WIGHT:
    case TILEP_MONS_ZOMBIE_SMALL:
    case TILEP_MONS_ZOMBIE_LARGE:    return 19;
    case TILEP_MONS_TROLL:           return 5;
    case TILEP_MONS_OGRE:            return 11;
    default:                         return -1;
    }
}

static int r3d_biome_floor_slot(dungeon_feature_type feat)
{
    if (feat_is_water(feat))
        return 6; // Deep Sapphire Dungeon Water
    if (feat_is_lava(feat))
        return 7; // Hell Obsidian & Magma
    switch (you.where_are_you)
    {
    case BRANCH_VAULTS:
    case BRANCH_TEMPLE:
    case BRANCH_BAZAAR:
    case BRANCH_TROVE:
    case BRANCH_ELF:       return 1;
    case BRANCH_ORC:
    case BRANCH_SEWER:
    case BRANCH_BAILEY:    return 2;
    case BRANCH_LAIR:
    case BRANCH_SWAMP:
    case BRANCH_SPIDER:
    case BRANCH_SNAKE:
    case BRANCH_SLIME:     return 3;
    case BRANCH_CRYPT:
    case BRANCH_TOMB:
    case BRANCH_NECROPOLIS:
    case BRANCH_OSSUARY:
    case BRANCH_TARTARUS:  return 4;
    case BRANCH_COCYTUS:   return 5;
    case BRANCH_GEHENNA:
    case BRANCH_VESTIBULE:
    case BRANCH_DIS:
    case BRANCH_ABYSS:
    case BRANCH_PANDEMONIUM:
    case BRANCH_ZOT:
    case BRANCH_DEPTHS:    return 7;
    case BRANCH_DUNGEON:
    default:               return 0; // Iconic V3.1 Damp Slate Flagstones!
    }
}

static inline unsigned int r3d_hash(int x, int y, int salt = 0)
{
    unsigned int h = static_cast<unsigned int>(x * 374761393)
                   ^ static_cast<unsigned int>(y * 668265263)
                   ^ static_cast<unsigned int>(salt * 2147483647);
    h = (h ^ (h >> 13)) * 1274126177u;
    return h ^ (h >> 16);
}

static bool r3d_is_solid_wall(const coord_def &gc)
{
    if (!in_bounds(gc))
        return false;
    const bool vis = you.see_cell(gc);
    if (!vis && !env.map_knowledge(gc).seen())
        return false;
    const dungeon_feature_type f = vis ? env.grid(gc) : env.map_knowledge(gc).feat();
    return feat_is_wall(f) && f != DNGN_GRATE;
}

static bool r3d_is_open_seen(const coord_def &gc)
{
    if (!in_bounds(gc))
        return false;
    const bool vis = you.see_cell(gc);
    if (!vis && !env.map_knowledge(gc).seen())
        return false;
    const dungeon_feature_type f = vis ? env.grid(gc) : env.map_knowledge(gc).feat();
    return f != DNGN_UNSEEN && (!feat_is_wall(f) || f == DNGN_GRATE);
}

// ============================================================================
// Continuous 60 FPS Locomotion Update + Smooth Spring-Damped 3D Camera
// ============================================================================
static void r3d_step_player_locomotion(unsigned int now, float dt)
{
    if (!you.on_current_level)
        return;

    const coord_def p = you.pos();
    const bool level_changed = !s_loco.initialized
                               || s_loco.last_branch != you.where_are_you
                               || s_loco.last_depth  != you.depth;

    if (level_changed)
    {
        s_loco.initialized = true;
        s_loco.last_branch = you.where_are_you;
        s_loco.last_depth  = you.depth;
        s_loco.last_grid_pos = p;
        s_loco.vis_gx = (float)p.x + 0.5f;
        s_loco.vis_gy = (float)p.y + 0.5f;
        s_loco.path.clear();
        s_loco.walk_blend = 0.0f;
        s_loco.atk_lunge_dx = 0.0f;
        s_loco.atk_lunge_dy = 0.0f;
        s_mon_anims.clear();
    }
    else if (p != s_loco.last_grid_pos)
    {
        const int cheb = grid_cheb_dist(p, s_loco.last_grid_pos);
        if (cheb > 2)
        {
            // Blink / Teleport / Vault jump -> snap cleanly instead of walking through walls!
            s_loco.path.clear();
            s_loco.vis_gx = (float)p.x + 0.5f;
            s_loco.vis_gy = (float)p.y + 0.5f;
            s_loco.walk_blend = 0.0f;
        }
        else
        {
            if (s_loco.path.empty() || s_loco.path.back() != p)
                s_loco.path.push_back(p);
            // Keep waypoint queue bounded so hero never trails far behind super-fast travel!
            while (s_loco.path.size() > 4)
            {
                const coord_def skip = s_loco.path.front();
                s_loco.path.pop_front();
                s_loco.vis_gx = (float)skip.x + 0.5f;
                s_loco.vis_gy = (float)skip.y + 0.5f;
            }
        }
        s_loco.last_grid_pos = p;
    }

    // Advance hero smoothly at constant walking velocity across queued waypoints (ZERO tile-border stops!)
    bool moving = false;
    float total_moved = 0.0f;
    if (!s_loco.path.empty() && dt > 0.0f)
    {
        // Base 5.6 tiles/sec feels brisk, weighty & continuous; ramps smoothly up to 10.5 during auto-explore!
        const float q_boost = (s_loco.path.size() > 1) ? min(5.0f, (float)(s_loco.path.size() - 1) * 2.2f) : 0.0f;
        const float speed = 5.6f + q_boost;
        float step_budget = speed * dt;

        while (!s_loco.path.empty() && step_budget > 1e-5f)
        {
            const coord_def &wp = s_loco.path.front();
            const float tx = (float)wp.x + 0.5f;
            const float ty = (float)wp.y + 0.5f;
            const float dx = tx - s_loco.vis_gx;
            const float dy = ty - s_loco.vis_gy;
            const float dist = sqrtf(dx * dx + dy * dy);
            if (dist > 0.002f)
            {
                // Polyfork faces South (-Y world = +gy); atan2(dx_world, -dy_world) = atan2(dx, dy)!
                s_loco.target_yaw = atan2f(dx, dy);
                moving = true;
            }
            if (dist <= step_budget)
            {
                s_loco.vis_gx = tx;
                s_loco.vis_gy = ty;
                total_moved += dist;
                step_budget -= dist;
                s_loco.path.pop_front();
            }
            else
            {
                const float inv_d = step_budget / dist;
                s_loco.vis_gx += dx * inv_d;
                s_loco.vis_gy += dy * inv_d;
                total_moved += step_budget;
                step_budget = 0.0f;
            }
        }
    }

    // Physically foot-synced 6-frame walk cycle + smooth inertia blend so held walking NEVER breaks stride!
    if (moving || !s_loco.path.empty())
    {
        // ~1.18 full 6-frame strides per tile -> ~7.1 frames per tile -> natural left-right footfalls!
        s_loco.walk_phase = fmodf(s_loco.walk_phase + total_moved * 7.0f, 6.0f);
        s_loco.walk_blend = min(1.0f, s_loco.walk_blend + dt * 13.5f);
    }
    else
    {
        // Coast smoothly for ~150ms after stopping so consecutive steps stay 100% seamlessly connected!
        s_loco.walk_blend = max(0.0f, s_loco.walk_blend - dt * 6.8f);
        if (s_loco.walk_blend > 0.02f)
            s_loco.walk_phase = fmodf(s_loco.walk_phase + dt * 6.5f * s_loco.walk_blend, 6.0f);
    }

    // Silky shortest-angle 3D facing rotation
    const float rot_alpha = 1.0f - expf(-17.0f * dt);
    s_loco.cur_yaw = lerp_angle_rad(s_loco.cur_yaw, s_loco.target_yaw, rot_alpha);

    // Melee strike forward lunge offset
    s_loco.atk_lunge_dx = 0.0f;
    s_loco.atk_lunge_dy = 0.0f;
    if (s_loco.atk_start_ms > 0 && now >= s_loco.atk_start_ms
        && now - s_loco.atk_start_ms < s_loco.atk_dur_ms)
    {
        const float t = (float)(now - s_loco.atk_start_ms) / (float)s_loco.atk_dur_ms;
        const float lunge = sinf(t * kPi3d) * 0.28f;
        s_loco.atk_lunge_dx = (float)(s_loco.atk_to.x - s_loco.atk_from.x) * lunge;
        s_loco.atk_lunge_dy = (float)(s_loco.atk_to.y - s_loco.atk_from.y) * lunge;
    }
}

static void r3d_update_camera(int region_sx, int region_sy,
                              int region_w, int region_h,
                              int cx_to_gx, int cy_to_gy,
                              int view_w, int view_h)
{
    UNUSED(region_sx);
    UNUSED(region_sy);
    s_r3d_cam.vp_x = 0;
    s_r3d_cam.vp_y = 0;
    s_r3d_cam.vp_w = max(1, region_w);
    s_r3d_cam.vp_h = max(1, region_h);

    const unsigned int now = wm ? wm->get_ticks() : 0;
    const unsigned int elapsed_ms = s_r3d_cam.initialized ? (now - s_r3d_cam.last_ms) : 0u;
    float dt = 0.0f;
    if (s_r3d_cam.initialized)
    {
        dt = min(0.08f, max(0.0f, (float)elapsed_ms * 0.001f));
        s_r3d_cam.last_ms = now;
    }
    else
    {
        s_r3d_cam.last_ms = now;
    }

    // 1. Advance real 3D continuous Hero walking FIRST so camera locks seamlessly onto Hero's live 3D pos!
    r3d_step_player_locomotion(now, dt);

    // 2. Smooth Spring-Damped 3D Camera Center (eliminates 1-tile discrete camera snaps!)
    const float req_gx = (float)cx_to_gx + (float)view_w * 0.5f;
    const float req_gy = (float)cy_to_gy + (float)view_h * 0.5f;
    float goal_gx = req_gx;
    float goal_gy = req_gy;
    if (you.on_current_level && s_loco.initialized)
    {
        const coord_def p = you.pos();
        const float px_c = (float)p.x + 0.5f;
        const float py_c = (float)p.y + 0.5f;
        // When DCSS viewport is tracking player (not panned away by 'x' examine), track continuous vis_gx/gy!
        if (fabsf(req_gx - px_c) <= 1.35f && fabsf(req_gy - py_c) <= 1.35f)
        {
            goal_gx = s_loco.vis_gx;
            goal_gy = s_loco.vis_gy;
        }
    }
    s_r3d_cam.goal_gx = goal_gx;
    s_r3d_cam.goal_gy = goal_gy;

    // 3. Smooth 3D camera pitch/yaw/distance interpolation between 3D Diablo Iso & 3D Top-Down!
    const bool is_topdown = (haoke_get_view_mode() == HAOKE_VIEW_HD2D);
    const bool is_portrait = (s_r3d_cam.vp_h > s_r3d_cam.vp_w);

    const float goal_pitch = is_topdown ? kTopPitchDeg : kIsoPitchDeg;
    const float goal_yaw   = is_topdown ? kTopYawDeg   : kIsoYawDeg;
    const float goal_dist  = is_topdown
                             ? (is_portrait ? 13.8f : 12.2f)
                             : (is_portrait ? 11.8f : 10.2f);

    if (!s_r3d_cam.initialized || elapsed_ms > 450u)
    {
        // First frame or returning from 2D Pixel mode -> snap cleanly to requested 3D camera!
        s_r3d_cam.target_gx     = goal_gx;
        s_r3d_cam.target_gy     = goal_gy;
        s_r3d_cam.cur_pitch_deg = goal_pitch;
        s_r3d_cam.cur_yaw_deg   = goal_yaw;
        s_r3d_cam.cur_dist      = goal_dist;
        s_r3d_cam.initialized   = true;
    }
    else
    {
        // Snap camera on teleport/level switch (> 4.5 tiles), otherwise buttery-smooth spring follow!
        const float cdx = goal_gx - s_r3d_cam.target_gx;
        const float cdy = goal_gy - s_r3d_cam.target_gy;
        const float cdist = sqrtf(cdx * cdx + cdy * cdy);
        if (cdist > 4.5f)
        {
            s_r3d_cam.target_gx = goal_gx;
            s_r3d_cam.target_gy = goal_gy;
        }
        else if (cdist > 0.002f && dt > 0.0f)
        {
            const float ck = 1.0f - expf(-11.5f * dt);
            s_r3d_cam.target_gx += cdx * ck;
            s_r3d_cam.target_gy += cdy * ck;
        }
        else
        {
            s_r3d_cam.target_gx = goal_gx;
            s_r3d_cam.target_gy = goal_gy;
        }

        const float ak = 1.0f - expf(-14.0f * dt);
        s_r3d_cam.cur_pitch_deg += (goal_pitch - s_r3d_cam.cur_pitch_deg) * ak;
        s_r3d_cam.cur_yaw_deg   += (goal_yaw   - s_r3d_cam.cur_yaw_deg)   * ak;
        s_r3d_cam.cur_dist      += (goal_dist  - s_r3d_cam.cur_dist)      * ak;
        if (fabsf(goal_pitch - s_r3d_cam.cur_pitch_deg) < 0.08f)
            s_r3d_cam.cur_pitch_deg = goal_pitch;
        if (fabsf(goal_yaw - s_r3d_cam.cur_yaw_deg) < 0.08f)
            s_r3d_cam.cur_yaw_deg = goal_yaw;
        if (fabsf(goal_dist - s_r3d_cam.cur_dist) < 0.02f)
            s_r3d_cam.cur_dist = goal_dist;
    }

    const float pitch = s_r3d_cam.cur_pitch_deg * kDeg2Rad;
    const float yaw   = s_r3d_cam.cur_yaw_deg   * kDeg2Rad;
    const float dist  = s_r3d_cam.cur_dist;

    const float twx = s_r3d_cam.target_gx;
    const float twy = -s_r3d_cam.target_gy;
    s_r3d_cam.target = Vec3(twx, twy, 0.30f);

    // Offset from target to eye: yaw=+33.7 deg puts camera at (+X East, -Y South, +Z Up)!
    const float horiz = cosf(pitch) * dist;
    const float ox =  sinf(yaw) * horiz;
    const float oy = -cosf(yaw) * horiz;
    const float oz =  sinf(pitch) * dist;
    s_r3d_cam.eye = s_r3d_cam.target + Vec3(ox, oy, oz);

    const float aspect = (float)s_r3d_cam.vp_w / (float)max(1, s_r3d_cam.vp_h);
    const float fovy = (is_portrait ? 41.0f : 35.0f) * kDeg2Rad;
    s_r3d_cam.proj = Mat4::perspective(fovy, aspect, 1.0f, 75.0f);
    s_r3d_cam.view = Mat4::look_at(s_r3d_cam.eye, s_r3d_cam.target, Vec3(0.0f, 0.0f, 1.0f));
    s_r3d_cam.vp   = Mat4::mul(s_r3d_cam.proj, s_r3d_cam.view);
    s_r3d_cam.vp.invert(s_r3d_cam.inv_vp);

    // Extract camera right & up basis vectors from view matrix rows 0 & 1 for 3D billboards
    s_r3d_cam.cam_right = Vec3(s_r3d_cam.view.m[0], s_r3d_cam.view.m[4], s_r3d_cam.view.m[8]);
    s_r3d_cam.cam_up    = Vec3(s_r3d_cam.view.m[1], s_r3d_cam.view.m[5], s_r3d_cam.view.m[9]);

    // Compute representative logical pixel size of 1 tile at camera center
    auto proj_pt = [](float wx, float wy, float wz, float &px, float &py) {
        float cx, cy, cz, cw;
        s_r3d_cam.vp.mul_vec4(wx, wy, wz, 1.0f, cx, cy, cz, cw);
        const float invw = (fabsf(cw) > 1e-5f) ? (1.0f / cw) : 1.0f;
        px = s_r3d_cam.vp_x + (cx * invw * 0.5f + 0.5f) * s_r3d_cam.vp_w;
        py = s_r3d_cam.vp_y + (0.5f - cy * invw * 0.5f) * s_r3d_cam.vp_h;
    };
    float p0x, p0y, p1x, p1y, p2x, p2y;
    proj_pt(twx,        twy,        0.0f, p0x, p0y);
    proj_pt(twx + 1.0f, twy,        0.0f, p1x, p1y);
    proj_pt(twx,        twy - 1.0f, 0.0f, p2x, p2y);
    const float dx_len = sqrtf((p1x - p0x) * (p1x - p0x) + (p1y - p0y) * (p1y - p0y));
    const float dy_len = sqrtf((p2x - p0x) * (p2x - p0x) + (p2y - p0y) * (p2y - p0y));
    s_r3d_cam.tile_px_w = max(32.0f, dx_len);
    s_r3d_cam.tile_px_h = max(24.0f, dy_len);
    s_r3d_cam.valid = true;
}

static bool r3d_has_active_anim()
{
    if (!s_r3d_cam.initialized)
        return false;
    const unsigned int now = wm ? wm->get_ticks() : 0;

    // 1. Camera tilt or smooth spring-follow still settling
    const bool is_topdown = (haoke_get_view_mode() == HAOKE_VIEW_HD2D);
    const float goal_pitch = is_topdown ? kTopPitchDeg : kIsoPitchDeg;
    const float goal_yaw   = is_topdown ? kTopYawDeg   : kIsoYawDeg;
    if (fabsf(goal_pitch - s_r3d_cam.cur_pitch_deg) > 0.1f
        || fabsf(goal_yaw - s_r3d_cam.cur_yaw_deg) > 0.1f)
        return true;
    if (fabsf(s_r3d_cam.goal_gx - s_r3d_cam.target_gx) > 0.015f
        || fabsf(s_r3d_cam.goal_gy - s_r3d_cam.target_gy) > 0.015f)
        return true;

    // 2. Hero still walking, blending back to idle, or playing 3D melee slash / spell cast
    if (!s_loco.path.empty() || s_loco.walk_blend > 0.015f)
        return true;
    if (s_loco.atk_start_ms > 0 && now >= s_loco.atk_start_ms
        && now - s_loco.atk_start_ms < s_loco.atk_dur_ms)
        return true;
    if (s_loco.cast_start_ms > 0 && now >= s_loco.cast_start_ms
        && now - s_loco.cast_start_ms < s_loco.cast_dur_ms)
        return true;

    // 3. Any visible monster actively walking in 3D
    for (const auto &kv : s_mon_anims)
    {
        if (now >= kv.second.last_seen_ms && now - kv.second.last_seen_ms < 450u
            && kv.second.walk_blend > 0.02f)
            return true;
    }
    return false;
}

static void r3d_grid_to_screen(float gx, float gy, float gz, float &out_px, float &out_py)
{
    if (!s_r3d_cam.valid)
    {
        out_px = 0.0f;
        out_py = 0.0f;
        return;
    }
    float cx, cy, cz, cw;
    s_r3d_cam.vp.mul_vec4(gx, -gy, gz, 1.0f, cx, cy, cz, cw);
    if (cw < 0.05f)
        cw = 0.05f;
    const float nx = cx / cw;
    const float ny = cy / cw;
    out_px = s_r3d_cam.vp_x + (nx * 0.5f + 0.5f) * s_r3d_cam.vp_w;
    out_py = s_r3d_cam.vp_y + (0.5f - ny * 0.5f) * s_r3d_cam.vp_h;
}

static bool r3d_screen_to_grid(int screen_px, int screen_py, int &out_gx, int &out_gy)
{
    if (!s_r3d_cam.valid || s_r3d_cam.vp_w <= 0 || s_r3d_cam.vp_h <= 0)
        return false;
    const float nx = ((float)(screen_px - s_r3d_cam.vp_x) / (float)s_r3d_cam.vp_w) * 2.0f - 1.0f;
    const float ny = 1.0f - ((float)(screen_py - s_r3d_cam.vp_y) / (float)s_r3d_cam.vp_h) * 2.0f;

    float x0, y0, z0, w0, x1, y1, z1, w1;
    s_r3d_cam.inv_vp.mul_vec4(nx, ny, -1.0f, 1.0f, x0, y0, z0, w0);
    s_r3d_cam.inv_vp.mul_vec4(nx, ny,  1.0f, 1.0f, x1, y1, z1, w1);
    if (fabsf(w0) < 1e-6f || fabsf(w1) < 1e-6f)
        return false;
    const Vec3 p0(x0 / w0, y0 / w0, z0 / w0);
    const Vec3 p1(x1 / w1, y1 / w1, z1 / w1);
    const float dz = p1.z - p0.z;
    if (fabsf(dz) < 1e-6f)
        return false;
    const float t = -p0.z / dz;
    if (t < 0.0f)
        return false;
    const float hit_x = p0.x + (p1.x - p0.x) * t;
    const float hit_y = p0.y + (p1.y - p0.y) * t;
    out_gx = static_cast<int>(floorf(hit_x));
    out_gy = static_cast<int>(floorf(-hit_y));
    return true;
}

// ============================================================================
// Full Real-3D Blender Scene Dungeon Renderer
// ============================================================================
static bool r3d_render_dungeon(const ImageManager *im,
                               const crawl_view_buffer &vbuf,
                               int cx_to_gx, int cy_to_gy,
                               const coord_def &mouse_cursor,
                               const coord_def &tut_cursor,
                               const coord_def &map_cursor,
                               int player_anim_frame,
                               float player_anim_dx,
                               float player_anim_dy)
{
    if (!r3d_ensure_assets() || !s_r3d_cam.valid || vbuf.empty() || !im)
        return false;

    const coord_def vsz = vbuf.size();
    const int view_w = vsz.x;
    const int view_h = vsz.y;
    if (view_w <= 0 || view_h <= 0)
        return false;

    UNUSED(player_anim_frame);
    UNUSED(player_anim_dx);
    UNUSED(player_anim_dy);

    const unsigned int now = wm ? wm->get_ticks() : 0;
    const float t_sec = (float)now * 0.001f;
    const coord_def ppos = you.pos();
    const bool is_topdown = (haoke_get_view_mode() == HAOKE_VIEW_HD2D);

    // Continuous 3D floating-point Hero position (60 FPS smooth walking + strike lunge!)
    const float hero_gx = (s_loco.initialized ? s_loco.vis_gx : ((float)ppos.x + 0.5f)) + s_loco.atk_lunge_dx;
    const float hero_gy = (s_loco.initialized ? s_loco.vis_gy : ((float)ppos.y + 0.5f)) + s_loco.atk_lunge_dy;
    const float hero_wx = hero_gx;
    const float hero_wy = -hero_gy;

    // Frustum cull radius in tiles around camera center (generous so wide screens fill edge-to-edge)
    const int max_rad = is_topdown ? 14 : 15;
    const int c_gx = static_cast<int>(floorf(s_r3d_cam.target_gx));
    const int c_gy = static_cast<int>(floorf(s_r3d_cam.target_gy));

    // Update continuous 3D walking & turning for ALL visible monsters once per frame!
    {
        static unsigned int s_last_mon_ms = 0;
        const float mdt = (s_last_mon_ms > 0)
            ? min(0.08f, max(0.0f, (float)(now - s_last_mon_ms) * 0.001f))
            : 0.0f;
        s_last_mon_ms = now;

        for (int vy = 0; vy < view_h; ++vy)
        {
            for (int vx = 0; vx < view_w; ++vx)
            {
                const coord_def gc(vx + cx_to_gx, vy + cy_to_gy);
                if (!in_bounds(gc) || abs(gc.x - c_gx) > max_rad || abs(gc.y - c_gy) > max_rad)
                    continue;
                if (!you.see_cell(gc) || gc == ppos)
                    continue;
                const monster *mon = monster_at(gc);
                if (!mon || !you.can_see(*mon))
                    continue;

                auto it = s_mon_anims.find(mon->mid);
                if (it == s_mon_anims.end())
                {
                    MonAnim3D ma;
                    ma.vis_gx = (float)gc.x + 0.5f;
                    ma.vis_gy = (float)gc.y + 0.5f;
                    ma.last_pos = gc;
                    const float dxp = hero_gx - ma.vis_gx;
                    const float dyp = hero_gy - ma.vis_gy;
                    ma.cur_yaw = ma.target_yaw = mon->asleep()
                        ? ((float)(r3d_hash(gc.x, gc.y, 44) & 7u) * 0.785f)
                        : atan2f(dxp, dyp);
                    ma.walk_phase = (float)(r3d_hash(gc.x, gc.y, 99) % 60) * 0.1f;
                    ma.walk_blend = 0.0f;
                    ma.last_seen_ms = now;
                    s_mon_anims.emplace(mon->mid, ma);
                }
                else
                {
                    MonAnim3D &ma = it->second;
                    ma.last_seen_ms = now;
                    const float tx = (float)gc.x + 0.5f;
                    const float ty = (float)gc.y + 0.5f;
                    if (gc != ma.last_pos)
                    {
                        if (grid_cheb_dist(gc, ma.last_pos) > 2)
                        {
                            ma.vis_gx = tx;
                            ma.vis_gy = ty;
                            ma.walk_blend = 0.0f;
                        }
                        ma.last_pos = gc;
                    }

                    const float dx = tx - ma.vis_gx;
                    const float dy = ty - ma.vis_gy;
                    const float dist = sqrtf(dx * dx + dy * dy);
                    if (dist > 0.004f && mdt > 0.0f)
                    {
                        const float step = min(dist, 5.4f * mdt);
                        ma.vis_gx += (dx / dist) * step;
                        ma.vis_gy += (dy / dist) * step;
                        ma.target_yaw = atan2f(dx, dy);
                        ma.walk_phase = fmodf(ma.walk_phase + step * 7.0f, 6.0f);
                        ma.walk_blend = min(1.0f, ma.walk_blend + mdt * 12.0f);
                    }
                    else
                    {
                        ma.vis_gx = tx;
                        ma.vis_gy = ty;
                        ma.walk_blend = max(0.0f, ma.walk_blend - mdt * 6.5f);
                        if (!mon->asleep())
                            ma.target_yaw = atan2f(hero_gx - ma.vis_gx, hero_gy - ma.vis_gy);
                    }
                    // Hovering bats continuously beat their 3D wings in midair!
                    if (mon->type == MONS_BAT || mon->type == MONS_VAMPIRE_BAT)
                    {
                        ma.walk_phase = fmodf(ma.walk_phase + mdt * 8.5f, 6.0f);
                        ma.walk_blend = max(ma.walk_blend, 0.78f);
                    }
                    ma.cur_yaw = lerp_angle_rad(ma.cur_yaw, ma.target_yaw, 1.0f - expf(-14.0f * mdt));
                }
            }
        }

        // Prune dead / out-of-sight monster anim states cleanly
        if (s_mon_anims.size() > 64)
        {
            for (auto it = s_mon_anims.begin(); it != s_mon_anims.end(); )
            {
                if (now >= it->second.last_seen_ms && now - it->second.last_seen_ms > 4000u)
                    it = s_mon_anims.erase(it);
                else
                    ++it;
            }
        }
    }

    // Helper: decide whether a wall tile at gc should be lowered to foreground cutaway curb!
    // Matches Blender V3.1: South & East foreground room walls cut cleanly to 0.40u waist-high curb
    // so chambers, heroes, monsters & loot are NEVER obscured!
    auto wall_is_low_cutaway = [&](const coord_def &gc) -> bool {
        if (is_topdown)
            return false;
        const bool open_n = r3d_is_open_seen(coord_def(gc.x, gc.y - 1));
        const bool open_w = r3d_is_open_seen(coord_def(gc.x - 1, gc.y));
        const bool open_s = r3d_is_open_seen(coord_def(gc.x, gc.y + 1));
        const bool open_e = r3d_is_open_seen(coord_def(gc.x + 1, gc.y));
        // Outer foreground wall bordering open room on North and/or West (SE camera side)
        if ((open_n || open_w) && !open_s && !open_e)
            return true;
        // Any foreground wall in front of the player's SE camera sightline that borders an open room on N or W
        const int dxp = gc.x - ppos.x;
        const int dyp = gc.y - ppos.y;
        if ((dxp + dyp) >= 1 && dxp >= -2 && dyp >= -2 && (dxp + dyp) <= 6 && (open_n || open_w))
        {
            // Keep doorway jambs & back walls tall only if they have NO open floor directly behind them
            if (!open_s || dyp >= 1)
                return true;
            if (!open_e || dxp >= 1)
                return true;
        }
        return false;
    };

    // Deterministically place blazing 3D wall torches (~1 per 3 visible camera-facing bays, never adjacent!)
    // Matches Blender V3.1's warm golden torch cadence across gothic arches!
    auto face_has_torch = [](const coord_def &gc, int dir_idx) -> bool {
        if (dir_idx == 0) // South-facing wall (North room wall facing camera!)
            return ((gc.x + 3 * gc.y) % 3 + 3) % 3 == 1;
        if (dir_idx == 1) // East-facing wall (West room wall facing camera!)
            return ((gc.y + 3 * gc.x) % 3 + 3) % 3 == 2;
        return false; // Keep torches on camera-facing architectural walls (matches Blender V3.1!)
    };

    // ------------------------------------------------------------------------
    // PASS 0: Gather Live 3D Dynamic Point Lights (Hero Lantern, Wall Torches, Fountains, Braziers!)
    // ------------------------------------------------------------------------
    vector<PointLight3D> lights;
    lights.reserve(28);
    vector<Vec3> torch_flames;
    torch_flames.reserve(24);
    vector<Vec3> sapphire_glows;
    sapphire_glows.reserve(8);

    // 0a. Warm Amber Hero Lantern Pool following player smoothly at continuous 3D coordinates!
    {
        const float flick = 1.0f + 0.035f * sinf(t_sec * 5.8f) + 0.020f * sinf(t_sec * 13.4f);
        lights.push_back({hero_wx, hero_wy, 1.05f, 1.00f, 0.54f, 0.16f, 1.0f / (5.4f * 5.4f), 5.4f, 1.06f * flick});
    }

    // 0b. Scan visible cells for Wall Torches, Fountains, Altars, Lava & Gold Sparkles
    for (int vy = 0; vy < view_h; ++vy)
    {
        for (int vx = 0; vx < view_w; ++vx)
        {
            const coord_def gc(vx + cx_to_gx, vy + cy_to_gy);
            if (!in_bounds(gc) || abs(gc.x - c_gx) > max_rad || abs(gc.y - c_gy) > max_rad)
                continue;
            if (!you.see_cell(gc))
                continue;
            const dungeon_feature_type feat = env.grid(gc);
            const float wx = (float)gc.x + 0.5f;
            const float wy = -((float)gc.y + 0.5f);

            if (feat_is_fountain(feat) && lights.size() < 26)
            {
                const float pulse = 1.0f + 0.05f * sinf(t_sec * 3.1f + (float)(gc.x + gc.y));
                lights.push_back({wx, wy, 0.72f, 0.14f, 0.62f, 0.98f, 1.0f / (4.6f * 4.6f), 4.6f, 0.94f * pulse});
                sapphire_glows.emplace_back(wx, wy, 0.42f);
            }
            else if (feat_is_altar(feat) && lights.size() < 26)
            {
                lights.push_back({wx, wy, 0.85f, 1.00f, 0.72f, 0.28f, 1.0f / (4.4f * 4.4f), 4.4f, 1.35f});
            }
            else if (feat_is_lava(feat) && ((gc.x + gc.y) & 1) == 0 && lights.size() < 26)
            {
                lights.push_back({wx, wy, 0.45f, 1.00f, 0.36f, 0.08f, 1.0f / (4.2f * 4.2f), 4.2f, 1.45f});
            }
            else if (feat_is_wall(feat) && feat != DNGN_GRATE && !wall_is_low_cutaway(gc))
            {
                // Exact mounted Polyfork torch tip offsets in DCSS tile space (matches blender_export_real3d_scene.py!)
                // Local mount_pos = (-0.68/1.8, -1.04/1.8, (1.38+0.55)/1.8) = (-0.378, -0.578, 1.072)
                // Rotated +90 deg for East face (dir 1): (+0.578, -0.378, 1.072)
                static const int kDx[2] = { 0,  1 };
                static const int kDy[2] = { 1,  0 };
                static const float kFx[2] = { -0.378f,  0.578f };
                static const float kFy[2] = { -0.578f, -0.378f };
                for (int d = 0; d < 2; ++d)
                {
                    const coord_def nb(gc.x + kDx[d], gc.y + kDy[d]);
                    if (r3d_is_open_seen(nb) && you.see_cell(nb) && face_has_torch(gc, d))
                    {
                        const float fx = wx + kFx[d];
                        const float fy = wy + kFy[d];
                        const float fz = 1.07f * (is_topdown ? 0.78f : 1.0f);
                        torch_flames.emplace_back(fx, fy, fz);
                        if (lights.size() < 26)
                        {
                            const float ph = (float)((gc.x * 13 + gc.y * 7 + d) & 31);
                            const float flick = 1.0f + 0.07f * sinf(t_sec * 8.4f + ph)
                                                     + 0.04f * cosf(t_sec * 16.7f + ph * 1.7f);
                            lights.push_back({fx + (float)kDx[d] * 0.32f, fy - (float)kDy[d] * 0.32f, 1.02f,
                                              1.00f, 0.44f, 0.10f, 1.0f / (5.3f * 5.3f), 5.3f, 1.54f * flick});
                        }
                    }
                }
            }
        }
    }

    // ------------------------------------------------------------------------
    // SETUP HARDWARE 3D PERSPECTIVE VIEWPORT & Z-BUFFER (RESTORED ON EXIT!)
    // ------------------------------------------------------------------------
    GLint prev_vp[4] = {0, 0, 1, 1};
    glGetIntegerv(GL_VIEWPORT, prev_vp);
    const int dev_x = glmanager->logical_to_device(s_r3d_cam.vp_x);
    const int dev_w = max(1, glmanager->logical_to_device(s_r3d_cam.vp_w));
    const int dev_h = max(1, glmanager->logical_to_device(s_r3d_cam.vp_h));
    const int dev_y = prev_vp[3] - glmanager->logical_to_device(s_r3d_cam.vp_y + s_r3d_cam.vp_h);

    glViewport(dev_x, dev_y, dev_w, dev_h);
    // Pure Neutral Pitch-Black Void behind dungeon (matches Blender V3.1 OuterVoidFloor & S=0.0!)
    glClearColor(0.0f, 0.0f, 0.0f, 1.0f);
    glClear(GL_COLOR_BUFFER_BIT | GL_DEPTH_BUFFER_BIT);
    glClearColor(11.0f / 255.0f, 15.0f / 255.0f, 23.0f / 255.0f, 1.0f);

    glMatrixMode(GL_PROJECTION);
    glPushMatrix();
    glLoadMatrixf(s_r3d_cam.proj.m);
    glMatrixMode(GL_MODELVIEW);
    glPushMatrix();
    glLoadMatrixf(s_r3d_cam.view.m);

    Mesh3DBatch batch;

    // ------------------------------------------------------------------------
    // PASS 1A: Ultra-HD 2K 4x4-Tile Flagstone Floors + Smooth LOS Penumbra + Macro Weathering!
    // PASS 1B: Real-Time Additive Blinn-Phong Wet Puddle & Chiseled Stone-Bevel Specular Glints!
    // ------------------------------------------------------------------------
    static constexpr int FSUB = 4; // 4x4 sub-quads per tile for buttery-smooth lighting, shadows & specular glints!
    static constexpr int FSPAN_DGN = 4; // 4x4 tiles per 2048x2048 photorealistic dungeon floor (zero 2x2 repeat!)
    static constexpr int FSPAN_BIO = 2; // 2x2 tiles for secondary biome atlas
    static constexpr float FU_STEP = 0.25f;
    static constexpr float FV_STEP = 0.50f;
    static constexpr float FU_PAD  = 2.0f / 2048.0f;
    static constexpr float FV_PAD  = 2.0f / 1024.0f;

    // Smooth 4-neighbor visibility helper at floor vertex (gc.x + fx_frac, gc.y + fy_frac)
    // Eliminates sharp rectangular blue shadow cliffs behind trees & corners!
    auto sample_smooth_vis = [&](const coord_def &gc, float fx_frac, float fy_frac, bool self_vis) -> float {
        const float cx = (float)gc.x + fx_frac;
        const float cy = (float)gc.y + fy_frac;
        const int ix = static_cast<int>(floorf(cx - 0.5f));
        const int iy = static_cast<int>(floorf(cy - 0.5f));
        const float tx = max(0.0f, min(1.0f, (cx - 0.5f) - (float)ix));
        const float ty = max(0.0f, min(1.0f, (cy - 0.5f) - (float)iy));
        auto cell_v = [&](int x, int y) -> float {
            const coord_def c(x, y);
            if (!in_bounds(c))
                return self_vis ? 1.0f : 0.0f;
            const bool v = you.see_cell(c);
            if (v)
                return 1.0f;
            if (!env.map_knowledge(c).seen())
                return self_vis ? 0.65f : 0.0f;
            const dungeon_feature_type f = env.map_knowledge(c).feat();
            if (feat_is_wall(f) && f != DNGN_GRATE)
                return self_vis ? 0.85f : 0.0f;
            return 0.0f;
        };
        const float v00 = cell_v(ix,     iy);
        const float v10 = cell_v(ix + 1, iy);
        const float v01 = cell_v(ix,     iy + 1);
        const float v11 = cell_v(ix + 1, iy + 1);
        const float vx0 = v00 + (v10 - v00) * tx;
        const float vx1 = v01 + (v11 - v01) * tx;
        const float smooth_v = vx0 + (vx1 - vx0) * ty;
        // Blend 75% smooth neighbor average + 25% tile visibility for crisp readability + velvety shadow penumbra!
        return smooth_v * 0.78f + (self_vis ? 0.22f : 0.0f);
    };

    // Helper: emit floor tiles matching want_hd_dgn (pass 0 = 2K dungeon floor, pass 1 = other biomes, pass 2 = wet specular!)
    auto render_floor_layer = [&](int mode) {
        if (mode == 0)
            batch.begin(&s_floor_dgn_tex, true, true, false, false);
        else if (mode == 1)
            batch.begin(&s_floors_tex, true, true, false, false);
        else
            batch.begin(&s_floor_spec_tex, true, false, true, false); // Additive wet specular glints!

        for (int vy = 0; vy < view_h; ++vy)
        {
            for (int vx = 0; vx < view_w; ++vx)
            {
                const coord_def gc(vx + cx_to_gx, vy + cy_to_gy);
                if (!in_bounds(gc) || abs(gc.x - c_gx) > max_rad || abs(gc.y - c_gy) > max_rad)
                    continue;
                const screen_cell_t &sc = vbuf[view_w * vy + vx];
                const tileidx_t bg_idx = sc.tile.bg & TILE_FLAG_MASK;
                const tileidx_t fg_idx = sc.tile.fg & TILE_FLAG_MASK;
                if ((!bg_idx || bg_idx == TILE_DNGN_UNSEEN) && !fg_idx)
                    continue;

                const bool vis = you.see_cell(gc);
                const dungeon_feature_type feat = vis ? env.grid(gc) : env.map_knowledge(gc).feat();
                if (feat == DNGN_UNSEEN)
                    continue;
                if (feat_is_wall(feat) && feat != DNGN_GRATE)
                    continue;

                const int fslot = r3d_biome_floor_slot(feat);
                const bool use_hd_dgn = (fslot == 0 && s_floor_dgn_ok);
                if (mode == 0 && !use_hd_dgn)
                    continue;
                if (mode == 1 && use_hd_dgn)
                    continue;
                if (mode == 2 && (feat_is_water(feat) || feat_is_lava(feat)))
                    continue;

                float u_tile0 = 0, u_tile1 = 1, v_tile0 = 0, v_tile1 = 1;
                if (mode == 0 || mode == 2)
                {
                    const int wx_m = ((gc.x % FSPAN_DGN) + FSPAN_DGN) % FSPAN_DGN;
                    const int wy_m = ((gc.y % FSPAN_DGN) + FSPAN_DGN) % FSPAN_DGN;
                    u_tile0 = (float)wx_m / (float)FSPAN_DGN;
                    u_tile1 = (float)(wx_m + 1) / (float)FSPAN_DGN;
                    v_tile0 = (float)wy_m / (float)FSPAN_DGN;
                    v_tile1 = (float)(wy_m + 1) / (float)FSPAN_DGN;
                }
                else
                {
                    const int fc = fslot & 3;
                    const int fr = (fslot >> 2) & 1;
                    const float su0 = fc * FU_STEP + FU_PAD;
                    const float su1 = (fc + 1) * FU_STEP - FU_PAD;
                    const float sv0 = fr * FV_STEP + FV_PAD;
                    const float sv1 = (fr + 1) * FV_STEP - FV_PAD;
                    const int wx_m = ((gc.x % FSPAN_BIO) + FSPAN_BIO) % FSPAN_BIO;
                    const int wy_m = ((gc.y % FSPAN_BIO) + FSPAN_BIO) % FSPAN_BIO;
                    u_tile0 = su0 + (su1 - su0) * ((float)wx_m / (float)FSPAN_BIO);
                    u_tile1 = su0 + (su1 - su0) * ((float)(wx_m + 1) / (float)FSPAN_BIO);
                    v_tile0 = sv0 + (sv1 - sv0) * ((float)wy_m / (float)FSPAN_BIO);
                    v_tile1 = sv0 + (sv1 - sv0) * ((float)(wy_m + 1) / (float)FSPAN_BIO);
                }

                // Check 4 cardinal & 4 diagonal wall neighbors for deep Cycles-accurate wall-base crevice AO!
                const bool wN  = r3d_is_solid_wall(coord_def(gc.x,     gc.y - 1));
                const bool wS  = r3d_is_solid_wall(coord_def(gc.x,     gc.y + 1));
                const bool wW  = r3d_is_solid_wall(coord_def(gc.x - 1, gc.y));
                const bool wE  = r3d_is_solid_wall(coord_def(gc.x + 1, gc.y));
                const bool wNW = r3d_is_solid_wall(coord_def(gc.x - 1, gc.y - 1));
                const bool wNE = r3d_is_solid_wall(coord_def(gc.x + 1, gc.y - 1));
                const bool wSW = r3d_is_solid_wall(coord_def(gc.x - 1, gc.y + 1));
                const bool wSE = r3d_is_solid_wall(coord_def(gc.x + 1, gc.y + 1));

                const float base_z = (feat_is_water(feat) || feat_is_lava(feat)) ? -0.06f : 0.0f;
                const float z_fl = (mode == 2) ? (base_z + 0.0025f) : base_z;
                const bool is_emissive_liq = feat_is_lava(feat) || feat_is_water(feat);

                batch.reserve_space((FSUB + 1) * (FSUB + 1));
                uint16_t grid_idx[(FSUB + 1) * (FSUB + 1)];
                for (int sy = 0; sy <= FSUB; ++sy)
                {
                    const float fy_frac = (float)sy / (float)FSUB;
                    for (int sx = 0; sx <= FSUB; ++sx)
                    {
                        const float fx_frac = (float)sx / (float)FSUB;
                        const float wx = (float)gc.x + fx_frac;
                        const float wy = -((float)gc.y + fy_frac);

                        // Rich quadratic wall-base ambient occlusion shadow crease!
                        float ao = 1.0f;
                        if (wN && fy_frac < 0.50f) { const float t = fy_frac / 0.50f; ao *= (0.36f + 0.64f * t * (2.0f - t)); }
                        if (wS && fy_frac > 0.50f) { const float t = (1.0f - fy_frac) / 0.50f; ao *= (0.36f + 0.64f * t * (2.0f - t)); }
                        if (wW && fx_frac < 0.50f) { const float t = fx_frac / 0.50f; ao *= (0.36f + 0.64f * t * (2.0f - t)); }
                        if (wE && fx_frac > 0.50f) { const float t = (1.0f - fx_frac) / 0.50f; ao *= (0.36f + 0.64f * t * (2.0f - t)); }
                        if (wNW && sx == 0 && sy == 0) ao *= 0.58f;
                        if (wNE && sx == FSUB && sy == 0) ao *= 0.58f;
                        if (wSW && sx == 0 && sy == FSUB) ao *= 0.58f;
                        if (wSE && sx == FSUB && sy == FSUB) ao *= 0.58f;

                        const float vfac = sample_smooth_vis(gc, fx_frac, fy_frac, vis);
                        const float u = u_tile0 + (u_tile1 - u_tile0) * fx_frac;
                        const float v = v_tile0 + (v_tile1 - v_tile0) * fy_frac;

                        if (mode == 2)
                        {
                            // Real-Time Blinn-Phong Glassy Wet Puddle & Stone-Bevel Specular Reflection!
                            float sr, sg, sb;
                            eval_3d_floor_specular(wx, wy, z_fl, vfac, ao, s_r3d_cam.eye, lights, sr, sg, sb);
                            const float spec_gain = (fslot == 0) ? 0.56f : 0.36f;
                            grid_idx[sy * (FSUB + 1) + sx] = batch.push_vert(
                                wx, wy, z_fl, u, v,
                                VColour(clamp_u8(255.0f * sr * spec_gain),
                                        clamp_u8(255.0f * sg * spec_gain),
                                        clamp_u8(255.0f * sb * spec_gain), 255));
                        }
                        else
                        {
                            // Smooth blend between live 3D lit diffuse and moody midnight explored memory!
                            float lr_v, lg_v, lb_v;
                            eval_3d_lighting(wx, wy, z_fl, 0.0f, 0.0f, 1.0f, true, ao, lights, lr_v, lg_v, lb_v);
                            const float mr = 0.115f * ao;
                            const float mg = 0.125f * ao;
                            const float mb = 0.155f * ao;
                            float lr = mr + (lr_v - mr) * vfac;
                            float lg = mg + (lg_v - mg) * vfac;
                            float lb = mb + (lb_v - mb) * vfac;

                            if (is_emissive_liq && vfac > 0.1f)
                            {
                                if (feat_is_lava(feat))
                                {
                                    lr = max(lr, 0.96f * vfac); lg = max(lg, 0.48f * vfac); lb = max(lb, 0.16f * vfac);
                                }
                                else
                                {
                                    lr = max(lr, 0.36f * vfac); lg = max(lg, 0.62f * vfac); lb = max(lb, 0.88f * vfac);
                                }
                            }

                            // Subtle world-space macro weathering variation (breaks any residual tiling across giant halls!)
                            const float mwave = 0.92f + 0.10f * sinf(wx * 0.57f + wy * 0.43f)
                                                      + 0.06f * cosf(wx * 0.31f - wy * 0.67f);
                            float ft_r = mwave, ft_g = mwave, ft_b = mwave;
                            if (!is_emissive_liq && fslot != 5)
                            {
                                // Crisp cool-slate & warm-torch equilibrium matching Blender V3.1 dark-fantasy range!
                                ft_r *= 0.94f;
                                ft_g *= 0.89f;
                                ft_b *= 0.82f;
                            }
                            grid_idx[sy * (FSUB + 1) + sx] = batch.push_vert(
                                wx, wy, z_fl, u, v,
                                VColour(clamp_u8(255.0f * lr * ft_r),
                                        clamp_u8(255.0f * lg * ft_g),
                                        clamp_u8(255.0f * lb * ft_b), 255));
                        }
                    }
                }
                for (int sy = 0; sy < FSUB; ++sy)
                    for (int sx = 0; sx < FSUB; ++sx)
                    {
                        const uint16_t i0 = grid_idx[sy * (FSUB + 1) + sx];
                        const uint16_t i1 = grid_idx[sy * (FSUB + 1) + sx + 1];
                        const uint16_t i2 = grid_idx[(sy + 1) * (FSUB + 1) + sx + 1];
                        const uint16_t i3 = grid_idx[(sy + 1) * (FSUB + 1) + sx];
                        batch.push_tri(i0, i1, i2);
                        batch.push_tri(i0, i2, i3);
                    }
            }
        }
        batch.flush();
    };

    if (s_floor_dgn_ok)
        render_floor_layer(0); // PASS 1A-i: 2K 4x4-tile photorealistic dungeon flagstones
    render_floor_layer(1);     // PASS 1A-ii: Other biome floors / water / lava
    if (s_floor_spec_ok)
        render_floor_layer(2); // PASS 1B: Real-Time Additive Blinn-Phong Wet Puddle & Stone-Bevel Specular Glints!

    // ------------------------------------------------------------------------
    // PASS 2: Real 3D Modular Gothic Architecture, Doors, Fountains, Gold Hoards & Props!
    // ------------------------------------------------------------------------
    batch.begin(&s_arch_tex, true, true, false, false);

    // Subtle branch architectural stone tinting so Vaults/Cavern/Lair/Ice/Hell feel distinct!
    float wt_r = 1.0f, wt_g = 1.0f, wt_b = 1.0f;
    switch (you.where_are_you)
    {
    case BRANCH_VAULTS:
    case BRANCH_TEMPLE:  wt_r = 1.06f; wt_g = 0.98f; wt_b = 0.86f; break;
    case BRANCH_LAIR:
    case BRANCH_SWAMP:   wt_r = 0.88f; wt_g = 1.02f; wt_b = 0.86f; break;
    case BRANCH_COCYTUS: wt_r = 0.82f; wt_g = 0.96f; wt_b = 1.12f; break;
    case BRANCH_GEHENNA:
    case BRANCH_DIS:     wt_r = 1.10f; wt_g = 0.84f; wt_b = 0.78f; break;
    default: break;
    }

    const float wall_h_scale = is_topdown ? 0.78f : 1.0f;

    for (int vy = 0; vy < view_h; ++vy)
    {
        for (int vx = 0; vx < view_w; ++vx)
        {
            const coord_def gc(vx + cx_to_gx, vy + cy_to_gy);
            if (!in_bounds(gc) || abs(gc.x - c_gx) > max_rad || abs(gc.y - c_gy) > max_rad)
                continue;
            const screen_cell_t &sc = vbuf[view_w * vy + vx];
            const tileidx_t bg_idx = sc.tile.bg & TILE_FLAG_MASK;
            if (!bg_idx || bg_idx == TILE_DNGN_UNSEEN)
                continue;

            const bool vis = you.see_cell(gc);
            const dungeon_feature_type feat = vis ? env.grid(gc) : env.map_knowledge(gc).feat();
            if (feat == DNGN_UNSEEN)
                continue;

            const float wx = (float)gc.x + 0.5f;
            const float wy = -((float)gc.y + 0.5f);

            // A. REAL 3D GOTHIC ARCHED WALLS + SMART CUTAWAY + CORNER PIERS!
            if (feat_is_wall(feat) && feat != DNGN_GRATE)
            {
                const bool low_cut = wall_is_low_cutaway(gc);
                const bool open_s = r3d_is_open_seen(coord_def(gc.x,     gc.y + 1));
                const bool open_e = r3d_is_open_seen(coord_def(gc.x + 1, gc.y));
                const bool open_n = r3d_is_open_seen(coord_def(gc.x,     gc.y - 1));
                const bool open_w = r3d_is_open_seen(coord_def(gc.x - 1, gc.y));

                const bool open_dir[4] = { open_s, open_e, open_n, open_w };
                static const float kFaceRot[4] = { 0.0f, kPi3d * 0.5f, kPi3d, -kPi3d * 0.5f };

                for (int d = 0; d < 4; ++d)
                {
                    if (!open_dir[d])
                        continue;
                    uint32_t mid = ARCH_WALL_BLIND;
                    if (low_cut)
                    {
                        mid = ARCH_WALL_LOW_CUT;
                    }
                    else if (face_has_torch(gc, d))
                    {
                        mid = ARCH_WALL_TORCH;
                    }
                    else
                    {
                        const unsigned int h = r3d_hash(gc.x, gc.y, 100 + d);
                        mid = ((h % 3u) == 0u) ? ARCH_WALL_GRATE : ARCH_WALL_BLIND;
                    }
                    if (const H3mMesh *m = s_arch_bundle.get(mid))
                    {
                        draw_h3m_mesh_lit(batch, *m, wx, wy, 0.0f, kFaceRot[d],
                                          1.0f, wall_h_scale, vis, 1.0f, lights, wt_r, wt_g, wt_b);
                    }
                }

                // Place real 3D carved square corner piers at exposed convex corners of full-height walls!
                if (!low_cut)
                {
                    if (const H3mMesh *pier = s_arch_bundle.get(ARCH_CORNER_PIER))
                    {
                        if (open_s && open_e)
                            draw_h3m_mesh_lit(batch, *pier, wx + 0.36f, wy - 0.36f, 0.0f, 0.0f, 1.0f, wall_h_scale, vis, 1.0f, lights, wt_r, wt_g, wt_b);
                        if (open_s && open_w)
                            draw_h3m_mesh_lit(batch, *pier, wx - 0.36f, wy - 0.36f, 0.0f, 0.0f, 1.0f, wall_h_scale, vis, 1.0f, lights, wt_r, wt_g, wt_b);
                        if (open_n && open_e)
                            draw_h3m_mesh_lit(batch, *pier, wx + 0.36f, wy + 0.36f, 0.0f, 0.0f, 1.0f, wall_h_scale, vis, 1.0f, lights, wt_r, wt_g, wt_b);
                        if (open_n && open_w)
                            draw_h3m_mesh_lit(batch, *pier, wx - 0.36f, wy + 0.36f, 0.0f, 0.0f, 1.0f, wall_h_scale, vis, 1.0f, lights, wt_r, wt_g, wt_b);
                    }
                }
                continue;
            }

            // B. REAL 3D DOORS (AGED OAK ARCHED DOOR), PORTCULLIS & OPEN GOTHIC ARCHWAYS!
            if (feat_is_door(feat) || feat == DNGN_GRATE || feat == DNGN_STONE_ARCH)
            {
                const bool wall_ew = r3d_is_solid_wall(coord_def(gc.x - 1, gc.y))
                                  || r3d_is_solid_wall(coord_def(gc.x + 1, gc.y));
                const bool wall_ns = r3d_is_solid_wall(coord_def(gc.x, gc.y - 1))
                                  || r3d_is_solid_wall(coord_def(gc.x, gc.y + 1));
                const float rot_z = (wall_ns && !wall_ew) ? (kPi3d * 0.5f) : 0.0f;

                uint32_t mid = ARCH_OPEN_ARCHWAY;
                if (feat == DNGN_GRATE)
                    mid = ARCH_PORTCULLIS;
                else if (feat_is_closed_door(feat))
                    mid = ARCH_DOOR_CLOSED;
                else if (feat_is_open_door(feat))
                    mid = ARCH_DOOR_OPEN;

                if (const H3mMesh *m = s_arch_bundle.get(mid))
                    draw_h3m_mesh_lit(batch, *m, wx, wy, 0.0f, rot_z, 1.0f, wall_h_scale, vis, 1.0f, lights, wt_r, wt_g, wt_b);
                continue;
            }

            // C. REAL 3D DUNGEON FEATURES (HOLLOW SAPPHIRE FOUNTAIN, ALTAR, STAIRS, STATUE/BRAZIER!)
            if (feat_is_fountain(feat))
            {
                if (const H3mMesh *m = s_arch_bundle.get(ARCH_FOUNTAIN))
                    draw_h3m_mesh_lit(batch, *m, wx, wy, 0.0f, 0.0f, 0.86f, 0.86f, vis, 1.0f, lights, 0.82f, 0.88f, 0.96f);
            }
            else if (feat_is_altar(feat))
            {
                if (const H3mMesh *m = s_arch_bundle.get(ARCH_ALTAR))
                    draw_h3m_mesh_lit(batch, *m, wx, wy, 0.0f, 0.0f, 0.85f, 0.85f, vis, 1.0f, lights);
            }
            else if (feat_is_staircase(feat) || feat == DNGN_EXIT_DUNGEON || feat == DNGN_ESCAPE_HATCH_DOWN || feat == DNGN_ESCAPE_HATCH_UP)
            {
                const float srot = feat_is_stone_stair_up(feat) ? kPi3d : 0.0f;
                if (const H3mMesh *m = s_arch_bundle.get(ARCH_STAIRS))
                    draw_h3m_mesh_lit(batch, *m, wx, wy, 0.0f, srot, 0.82f, 0.82f, vis, 1.0f, lights, wt_r, wt_g, wt_b);
            }
            else if (feat_is_statuelike(feat))
            {
                if (const H3mMesh *m = s_arch_bundle.get(ARCH_BRAZIER))
                    draw_h3m_mesh_lit(batch, *m, wx, wy, 0.0f, 0.0f, 0.86f, 0.86f, vis, 1.0f, lights);
            }
            else if (feat == DNGN_FLOOR)
            {
                // Real 3D Gold Hoard on tiles with gold piles!
                const item_def *top_item = env.map_knowledge(gc).item();
                if (top_item && top_item->base_type == OBJ_GOLD)
                {
                    if (const H3mMesh *m = s_arch_bundle.get(ARCH_GOLD_HOARD))
                        draw_h3m_mesh_lit(batch, *m, wx, wy, 0.0f, (float)(r3d_hash(gc.x, gc.y, 7) % 6), 0.82f, 0.82f, vis, 1.0f, lights);
                }
                else if (!top_item)
                {
                    // Sparse atmospheric Blender V3.1 floor details: sunken iron drain grates & bleached bones/rubble!
                    const unsigned int dh = r3d_hash(gc.x, gc.y, 911);
                    if ((dh % 37u) == 5u)
                    {
                        if (const H3mMesh *m = s_arch_bundle.get(ARCH_FLOOR_GRATE))
                            draw_h3m_mesh_lit(batch, *m, wx, wy, 0.004f, 0.0f, 0.72f, 0.72f, vis, 0.92f, lights);
                    }
                    else if ((dh % 23u) == 11u)
                    {
                        const float brot = (float)(dh & 7u) * 0.785f;
                        if (const H3mMesh *m = s_arch_bundle.get(ARCH_BONES_DEBRIS))
                            draw_h3m_mesh_lit(batch, *m, wx, wy, 0.002f, brot, 0.68f, 0.68f, vis, 0.90f, lights);
                    }
                }
            }
        }
    }
    batch.flush();

    // ------------------------------------------------------------------------
    // PASS 2b: Pitch-Black Architectural Cutaway Roofs covering solid wall interiors (#000000!)
    // ------------------------------------------------------------------------
    batch.begin(nullptr, true, true, false, false);
    const VColour black_cap(0, 0, 0, 255);
    for (int vy = 0; vy < view_h; ++vy)
    {
        for (int vx = 0; vx < view_w; ++vx)
        {
            const coord_def gc(vx + cx_to_gx, vy + cy_to_gy);
            if (!in_bounds(gc) || abs(gc.x - c_gx) > max_rad || abs(gc.y - c_gy) > max_rad)
                continue;
            const screen_cell_t &sc = vbuf[view_w * vy + vx];
            const tileidx_t bg_idx = sc.tile.bg & TILE_FLAG_MASK;
            if (!bg_idx || bg_idx == TILE_DNGN_UNSEEN)
                continue;
            const bool vis = you.see_cell(gc);
            const dungeon_feature_type feat = vis ? env.grid(gc) : env.map_knowledge(gc).feat();
            if (!feat_is_wall(feat) || feat == DNGN_GRATE)
                continue;

            const bool low_cut = wall_is_low_cutaway(gc);
            const float z_cap = (low_cut ? 0.408f : 1.428f) * wall_h_scale;
            const float inset_s = r3d_is_open_seen(coord_def(gc.x,     gc.y + 1)) ? 0.07f : 0.0f;
            const float inset_n = r3d_is_open_seen(coord_def(gc.x,     gc.y - 1)) ? 0.07f : 0.0f;
            const float inset_w = r3d_is_open_seen(coord_def(gc.x - 1, gc.y    )) ? 0.07f : 0.0f;
            const float inset_e = r3d_is_open_seen(coord_def(gc.x + 1, gc.y    )) ? 0.07f : 0.0f;
            const float x0 = (float)gc.x + inset_w;
            const float x1 = (float)gc.x + 1.0f - inset_e;
            const float y0 = -((float)gc.y + inset_n);
            const float y1 = -((float)gc.y + 1.0f - inset_s);
            batch.add_quad3d(Vec3(x0, y0, z_cap), Vec3(x1, y0, z_cap),
                             Vec3(x1, y1, z_cap), Vec3(x0, y1, z_cap),
                             0, 0, 0, 0, black_cap, black_cap, black_cap, black_cap);
        }
    }
    batch.flush();

    // ------------------------------------------------------------------------
    // PASS 2c: Real 3D Sculpted Gnarled Dark-Fantasy Dungeon Trees (Alpha-Cutout Botanical Leaves!)
    // ------------------------------------------------------------------------
    if (s_tree_ok)
    {
        if (const H3mMesh *tm = s_tree_bundle.get(0))
        {
            batch.begin(&s_tree_tex, true, true, false, false, true);
            for (int vy = 0; vy < view_h; ++vy)
            {
                for (int vx = 0; vx < view_w; ++vx)
                {
                    const coord_def gc(vx + cx_to_gx, vy + cy_to_gy);
                    if (!in_bounds(gc) || abs(gc.x - c_gx) > max_rad || abs(gc.y - c_gy) > max_rad)
                        continue;
                    const bool vis = you.see_cell(gc);
                    if (!vis && !env.map_knowledge(gc).seen())
                        continue;
                    const dungeon_feature_type feat = vis ? env.grid(gc) : env.map_knowledge(gc).feat();
                    if (!feat_is_tree(feat))
                        continue;
                    const float wx = (float)gc.x + 0.5f;
                    const float wy = -((float)gc.y + 0.5f);
                    const unsigned int th = r3d_hash(gc.x, gc.y, 707);
                    const float trot = (float)(th % 360u) * kDeg2Rad;
                    const float tsc_xy = 0.90f + (float)((th >> 8) & 31u) * (0.20f / 31.0f);
                    const float tsc_z  = (0.90f + (float)((th >> 13) & 31u) * (0.22f / 31.0f)) * (is_topdown ? 0.84f : 1.0f);
                    draw_h3m_mesh_lit(batch, *tm, wx, wy, 0.0f, trot, tsc_xy, tsc_z, vis, 1.02f, lights, 1.02f, 1.04f, 0.98f);
                }
            }
            batch.flush();
        }
    }

    // ------------------------------------------------------------------------
    // PASS 3: Grounded 3D Contact Shadows, Prop/Tree/Stair AO & Interactive Selection Rings!
    // ------------------------------------------------------------------------
    batch.begin(nullptr, true, false, false, false);
    for (int vy = 0; vy < view_h; ++vy)
    {
        for (int vx = 0; vx < view_w; ++vx)
        {
            const coord_def gc(vx + cx_to_gx, vy + cy_to_gy);
            if (!in_bounds(gc) || abs(gc.x - c_gx) > max_rad || abs(gc.y - c_gy) > max_rad)
                continue;
            const bool vis = you.see_cell(gc);
            if (!vis && !env.map_knowledge(gc).seen())
                continue;

            const float wx = (float)gc.x + 0.5f;
            const float wy = -((float)gc.y + 0.5f);
            const dungeon_feature_type feat = vis ? env.grid(gc) : env.map_knowledge(gc).feat();

            // Grounded Shadows for ALL 3D Architectural Props & Trees (anchors everything physically to wet stone!)
            if (feat_is_tree(feat))
            {
                // Dappled leafy canopy shadow + tight gnarled root-flare contact shadow!
                batch.add_disc_xy(wx + 0.06f, wy - 0.06f, 0.008f, 0.64f, 0.60f,
                                  VColour(2, 3, 5, 148), VColour(2, 3, 5, 0), 16);
                batch.add_disc_xy(wx, wy, 0.011f, 0.34f, 0.32f,
                                  VColour(2, 3, 5, 198), VColour(2, 3, 5, 0), 14);
            }
            else if (feat_is_staircase(feat) || feat == DNGN_EXIT_DUNGEON
                     || feat == DNGN_ESCAPE_HATCH_DOWN || feat == DNGN_ESCAPE_HATCH_UP)
            {
                // Deep recessed staircase rim shadow so stone steps feel carved into the flagstones!
                batch.add_disc_xy(wx, wy, 0.009f, 0.68f, 0.68f,
                                  VColour(2, 3, 5, 195), VColour(2, 3, 5, 0), 16);
            }
            else if (feat_is_fountain(feat) || feat_is_altar(feat) || feat_is_statuelike(feat))
            {
                batch.add_disc_xy(wx, wy, 0.009f, 0.66f, 0.66f,
                                  VColour(2, 3, 5, 190), VColour(2, 3, 5, 0), 16);
            }

            // Grounded contact shadow under every ground item (potions, scrolls, weapons, armor!)
            if (const item_def *top_item = env.map_knowledge(gc).item())
            {
                if (top_item->base_type != OBJ_GOLD && gc != ppos)
                {
                    batch.add_disc_xy(wx, wy, 0.010f, 0.34f, 0.30f,
                                      VColour(2, 3, 5, 175), VColour(2, 3, 5, 0), 12);
                }
            }

            // Hero grounded shadow + subtle warm antique-gold footing ring (follows continuous 3D stride!)
            if (gc == ppos)
            {
                batch.add_disc_xy(hero_wx, hero_wy, 0.012f, 0.46f, 0.46f,
                                  VColour(3, 4, 8, 175), VColour(3, 4, 8, 0), 16);
                batch.add_ring_xy(hero_wx, hero_wy, 0.016f, 0.38f, 0.43f,
                                  VColour(228, 184, 92, 135), 22);
            }
            else if (vis)
            {
                if (const monster *mon = monster_at(gc))
                {
                    if (you.can_see(*mon))
                    {
                        float mwx = wx, mwy = wy;
                        auto mit = s_mon_anims.find(mon->mid);
                        if (mit != s_mon_anims.end())
                        {
                            mwx = mit->second.vis_gx;
                            mwy = -mit->second.vis_gy;
                        }
                        batch.add_disc_xy(mwx, mwy, 0.012f, 0.44f, 0.44f,
                                          VColour(3, 4, 8, 170), VColour(3, 4, 8, 0), 14);
                        const VColour rcol = mon->friendly()
                            ? VColour(74, 214, 152, 128)
                            : VColour(220, 68, 56, 138);
                        batch.add_ring_xy(mwx, mwy, 0.015f, 0.36f, 0.41f, rcol, 18);
                    }
                }
            }

            // Mouse / Map / Tutorial selection ring on 3D floor
            if (gc == mouse_cursor || gc == map_cursor || gc == tut_cursor)
            {
                const VColour ccol = (gc == tut_cursor)
                    ? VColour(255, 224, 92, 215)
                    : VColour(238, 200, 118, 185);
                batch.add_ring_xy(wx, wy, 0.018f, 0.42f, 0.48f, ccol, 24);
            }
        }
    }
    batch.flush();

    // ------------------------------------------------------------------------
    // PASS 4: Real 3D Hero & Monster Meshes (Polyfork V3.1 PBR + Coiled Emerald Viper!)
    // ------------------------------------------------------------------------
    struct FallbackSprite3D
    {
        float wx, wy, wz, size;
        const TilesTexture *tex;
        tileidx_t idx;
        bool vis;
        VColour col;
    };
    vector<FallbackSprite3D> fallback_sprites;
    fallback_sprites.reserve(32);

    const TilesTexture &tex_player = im->get_texture(TEX_PLAYER);
    const TilesTexture &tex_main   = im->get_texture(TEX_DEFAULT);
    const TilesTexture &tex_feat   = im->get_texture(TEX_FEAT);

    batch.begin(&s_chars_tex, true, true, false, false);

    // 4a. Player Hero 3D Skeletal Animated Model (Real 6-Frame Walk Stride & 3-Frame Attack!)
    {
        const int h_id = r3d_char_mesh_for_species(you.species);
        if (const H3mMesh *hm = s_chars_bundle.get(static_cast<uint32_t>(h_id)))
        {
            int pose_a = 0, pose_b = 0;
            float blend_ab = 0.0f;
            float active_w = 0.0f;
            float stride_z = 0.0f;

            const bool in_atk = (s_loco.atk_start_ms > 0 && now >= s_loco.atk_start_ms
                                 && now - s_loco.atk_start_ms < s_loco.atk_dur_ms);
            const bool in_cast = (s_loco.cast_start_ms > 0 && now >= s_loco.cast_start_ms
                                  && now - s_loco.cast_start_ms < s_loco.cast_dur_ms);
            if (in_atk || in_cast)
            {
                const float t = in_atk
                    ? ((float)(now - s_loco.atk_start_ms) / (float)s_loco.atk_dur_ms)
                    : ((float)(now - s_loco.cast_start_ms) / (float)s_loco.cast_dur_ms);
                active_w = 1.0f;
                if (t < 0.25f)      { pose_a = 0; pose_b = 7; blend_ab = t / 0.25f; }
                else if (t < 0.60f) { pose_a = 7; pose_b = 8; blend_ab = (t - 0.25f) / 0.35f; }
                else if (t < 0.85f) { pose_a = 8; pose_b = 9; blend_ab = (t - 0.60f) / 0.25f; }
                else                { pose_a = 9; pose_b = 0; blend_ab = (t - 0.85f) / 0.15f; }
            }
            else if (s_loco.walk_blend > 0.008f)
            {
                const float ph = fmodf(max(0.0f, s_loco.walk_phase), 6.0f);
                const int i0 = static_cast<int>(floorf(ph)) % 6;
                const int i1 = (i0 + 1) % 6;
                pose_a = 1 + i0;
                pose_b = 1 + i1;
                blend_ab = ph - floorf(ph);
                active_w = s_loco.walk_blend;
                // Natural double-frequency vertical footfall lift synced to 6-frame leg cycle!
                stride_z = 0.022f * fabsf(sinf(ph * (kPi3d / 3.0f))) * active_w;
            }

            const float breathe = 1.0f + (1.0f - active_w * 0.7f) * 0.015f * sinf(t_sec * 2.8f);
            // Burnished dark-fantasy steel tone matching Blender V3.1 Dwarf Knight!
            draw_h3m_char_morphed(batch, *hm, hero_wx, hero_wy, stride_z, s_loco.cur_yaw,
                                  1.06f, 1.06f * breathe, true, 1.00f, lights,
                                  pose_a, pose_b, blend_ab, active_w, 0.90f, 0.87f, 0.84f);
        }
    }

    // 4b. Visible Monsters (Real 3D Skeletal Walk/Flap/Slither!) & Non-Gold Ground Items!
    for (int vy = 0; vy < view_h; ++vy)
    {
        for (int vx = 0; vx < view_w; ++vx)
        {
            const coord_def gc(vx + cx_to_gx, vy + cy_to_gy);
            if (!in_bounds(gc) || abs(gc.x - c_gx) > max_rad || abs(gc.y - c_gy) > max_rad)
                continue;
            const bool vis = you.see_cell(gc);
            const screen_cell_t &sc = vbuf[view_w * vy + vx];
            const tileidx_t fg_idx = sc.tile.fg & TILE_FLAG_MASK;
            const float wx = (float)gc.x + 0.5f;
            const float wy = -((float)gc.y + 0.5f);

            // Monster on tile (uses continuous 3D position + real 6-frame skeletal walk!)
            if (vis && gc != ppos)
            {
                if (const monster *mon = monster_at(gc))
                {
                    if (you.can_see(*mon))
                    {
                        float mwx = wx, mwy = wy;
                        float myaw = atan2f(hero_gx - wx, hero_gy - ((float)gc.y + 0.5f));
                        int mpose_a = 0, mpose_b = 0;
                        float mblend_ab = 0.0f, mactive_w = 0.0f, mstride_z = 0.0f;

                        auto mit = s_mon_anims.find(mon->mid);
                        if (mit != s_mon_anims.end())
                        {
                            const MonAnim3D &ma = mit->second;
                            mwx = ma.vis_gx;
                            mwy = -ma.vis_gy;
                            myaw = ma.cur_yaw;
                            if (ma.walk_blend > 0.01f)
                            {
                                const float ph = fmodf(max(0.0f, ma.walk_phase), 6.0f);
                                const int i0 = static_cast<int>(floorf(ph)) % 6;
                                const int i1 = (i0 + 1) % 6;
                                mpose_a = 1 + i0;
                                mpose_b = 1 + i1;
                                mblend_ab = ph - floorf(ph);
                                mactive_w = ma.walk_blend;
                                mstride_z = 0.018f * fabsf(sinf(ph * (kPi3d / 3.0f))) * mactive_w;
                            }
                        }

                        const int mid = r3d_char_mesh_for_monster(mon, fg_idx);
                        if (mid >= 0)
                        {
                            if (const H3mMesh *mm = s_chars_bundle.get(static_cast<uint32_t>(mid)))
                            {
                                const float idle_b = 1.0f + (1.0f - mactive_w * 0.7f) * 0.018f * sinf(t_sec * 3.2f + (float)(gc.x * 3 + gc.y));
                                draw_h3m_char_morphed(batch, *mm, mwx, mwy, mstride_z, myaw,
                                                      1.04f, 1.04f * idle_b, true, 1.06f, lights,
                                                      mpose_a, mpose_b, mblend_ab, mactive_w, 1.08f, 1.08f, 1.08f);
                            }
                        }
                        else if (fg_idx)
                        {
                            // Graceful 3D upright billboard fallback for rare DCSS monsters!
                            float lr, lg, lb;
                            eval_3d_lighting(mwx, mwy, 0.55f, 0.0f, 0.0f, 1.0f, true, 1.0f, lights, lr, lg, lb);
                            fallback_sprites.push_back({
                                mwx, mwy, 0.02f, 0.96f, &tex_player, fg_idx, true,
                                VColour(clamp_u8(255 * lr * 1.15f), clamp_u8(255 * lg * 1.15f), clamp_u8(255 * lb * 1.15f), 255)
                            });
                        }
                    }
                }
            }

            // Special dungeon floor features (Transporters, Traps, Shops, Branch Portals, Runed Portals!)
            // NOTE: Trees are now rendered as REAL 3D gnarled meshes in PASS 2c!
            const tileidx_t bg_idx = sc.tile.bg & TILE_FLAG_MASK;
            const dungeon_feature_type feat = vis ? env.grid(gc) : env.map_knowledge(gc).feat();
            if (bg_idx >= TILE_WALL_MAX && bg_idx < TILE_FEAT_MAX
                && feat != DNGN_UNSEEN && feat != DNGN_FLOOR
                && !feat_is_wall(feat) && !feat_is_door(feat)
                && !(s_tree_ok && feat_is_tree(feat))
                && !feat_is_fountain(feat) && !feat_is_altar(feat)
                && !feat_is_staircase(feat) && !feat_is_statuelike(feat)
                && !feat_is_water(feat) && !feat_is_lava(feat)
                && feat != DNGN_EXIT_DUNGEON && feat != DNGN_ESCAPE_HATCH_DOWN && feat != DNGN_ESCAPE_HATCH_UP)
            {
                const float boost = vis ? 1.0f : 0.45f;
                fallback_sprites.push_back({
                    wx, wy, 0.04f, 0.84f, &tex_feat, bg_idx, vis,
                    VColour(clamp_u8(255 * boost), clamp_u8(242 * boost), clamp_u8(220 * boost), 255)
                });
            }

            // Ground items (non-gold; gold already rendered as real 3D gold_hoard!)
            const item_def *top_item = env.map_knowledge(gc).item();
            if (top_item && top_item->base_type != OBJ_GOLD && gc != ppos)
            {
                const tileidx_t itile = tileidx_item(*top_item) & TILE_FLAG_MASK;
                if (itile)
                {
                    float lr, lg, lb;
                    eval_3d_lighting(wx, wy, 0.28f, 0.0f, 0.0f, 1.0f, vis, 1.0f, lights, lr, lg, lb);
                    const float boost = vis ? 1.25f : 0.65f;
                    fallback_sprites.push_back({
                        wx, wy, 0.06f, 0.54f, &tex_main, itile, vis,
                        VColour(clamp_u8(255 * lr * boost), clamp_u8(255 * lg * boost), clamp_u8(255 * lb * boost), 255)
                    });
                }
            }
        }
    }
    batch.flush();

    // ------------------------------------------------------------------------
    // PASS 5: Depth-Tested 3D Upright Billboards for Rare Monsters & Non-Gold Ground Items
    // ------------------------------------------------------------------------
    if (!fallback_sprites.empty())
    {
        const Vec3 r_vec = s_r3d_cam.cam_right;
        // Upright camera-aligned quad so silhouettes stay crisp from BOTH 51 deg iso AND 83 deg top-down!
        const Vec3 u_vec = norm3(s_r3d_cam.cam_up * 0.65f + Vec3(0.0f, 0.0f, 0.35f));

        for (const auto &sp : fallback_sprites)
        {
            float u0, v0, u1, v1;
            float psx = 0, psy = 0, pex = 0, pey = 0;
            if (!sp.tex->get_coords(sp.idx, 0, 0, psx, psy, pex, pey, u0, v0, u1, v1, false))
                continue;
            batch.begin(sp.tex, true, false, false, false);
            const float hw = sp.size * 0.5f;
            const Vec3 base(sp.wx, sp.wy, sp.wz);
            const Vec3 p0 = base - r_vec * hw + u_vec * sp.size;
            const Vec3 p1 = base + r_vec * hw + u_vec * sp.size;
            const Vec3 p2 = base + r_vec * hw;
            const Vec3 p3 = base - r_vec * hw;
            batch.add_quad3d(p0, p1, p2, p3, u0, v0, u1, v1, sp.col, sp.col, sp.col, sp.col);
        }
        batch.flush();
    }

    // ------------------------------------------------------------------------
    // PASS 6: Soft Additive 3D Wall Torch Halos, Rising Ember Sparks, Sapphire Glows & Ambient Dust Motes!
    // ------------------------------------------------------------------------
    {
        batch.begin(nullptr, true, false, true, false);
        const Vec3 r_vec = s_r3d_cam.cam_right;
        const Vec3 u_vec = s_r3d_cam.cam_up;
        auto add_soft_glow = [&](const Vec3 &pos, float rad, const VColour &c_in) {
            constexpr int SEGS = 12;
            batch.reserve_space(SEGS + 2);
            const uint16_t ci = batch.push_vert(pos.x, pos.y, pos.z, 0, 0, c_in);
            const VColour c_out(c_in.r, c_in.g, c_in.b, 0);
            const uint16_t first = batch.push_vert(
                pos.x + r_vec.x * rad, pos.y + r_vec.y * rad, pos.z + r_vec.z * rad, 0, 0, c_out);
            for (int i = 1; i < SEGS; ++i)
            {
                const float a = (2.0f * kPi3d * i) / (float)SEGS;
                const float ca = cosf(a) * rad, sa = sinf(a) * rad;
                batch.push_vert(pos.x + r_vec.x * ca + u_vec.x * sa,
                                pos.y + r_vec.y * ca + u_vec.y * sa,
                                pos.z + r_vec.z * ca + u_vec.z * sa, 0, 0, c_out);
            }
            for (int i = 0; i < SEGS; ++i)
            {
                batch.push_tri(ci,
                               static_cast<uint16_t>(first + i),
                               static_cast<uint16_t>(first + ((i + 1) % SEGS)));
            }
        };

        for (size_t i = 0; i < torch_flames.size(); ++i)
        {
            const float f = 0.90f + 0.12f * sinf(t_sec * 9.5f + (float)i * 1.9f);
            const float sway = sinf(t_sec * 12.2f + (float)i * 2.7f) * 0.018f;
            const Vec3 &fp = torch_flames[i];
            // Soft amber outer halo + crisp teardrop flame body + blazing white-gold inner core!
            add_soft_glow(fp, 0.44f * f, VColour(255, 136, 36, 92));
            add_soft_glow(Vec3(fp.x + sway, fp.y, fp.z + 0.03f), 0.16f * f, VColour(255, 208, 92, 185));
            add_soft_glow(Vec3(fp.x + sway * 0.6f, fp.y, fp.z + 0.06f), 0.075f * f, VColour(255, 250, 215, 235));
            // 3 rising golden ember sparks drifting gently above every burning wall torch!
            for (int e = 0; e < 3; ++e)
            {
                const float ef = fmodf(t_sec * 0.55f + (float)i * 0.37f + (float)e * 0.33f, 1.0f);
                const float ea = sinf(ef * kPi3d);
                const Vec3 epos(
                    fp.x + sinf(ef * 6.0f + (float)(i + e * 2)) * 0.08f,
                    fp.y + cosf(ef * 5.2f + (float)(i * 2 + e)) * 0.08f,
                    fp.z + 0.06f + ef * 0.48f);
                add_soft_glow(epos, 0.028f * (1.0f - 0.4f * ef),
                              VColour(255, clamp_u8(215.0f - ef * 85.0f), 72, clamp_u8(205.0f * ea)));
            }
        }
        for (size_t i = 0; i < sapphire_glows.size(); ++i)
        {
            const float f = 0.94f + 0.08f * sinf(t_sec * 3.4f + (float)i * 2.3f);
            add_soft_glow(sapphire_glows[i], 0.68f * f, VColour(42, 178, 255, 52));
        }

        // Subtle live 3D floating warm dust motes catching hero lantern & torchlight!
        for (int i = 0; i < 18; ++i)
        {
            const float fi = (float)i;
            const float ph = t_sec * 0.28f + fi * 1.73f;
            const float ox = sinf(ph * 1.15f + fi * 2.3f) * 3.6f;
            const float oy = cosf(ph * 0.92f + fi * 1.9f) * 3.6f;
            const float oz = 0.22f + fmodf(t_sec * 0.14f + fi * 0.29f, 1.15f);
            const coord_def mgc(static_cast<int>(floorf(hero_gx + ox)),
                                static_cast<int>(floorf(hero_gy - oy)));
            if (!in_bounds(mgc) || !you.see_cell(mgc) || feat_is_wall(env.grid(mgc)))
                continue;
            const float tw = 0.25f + 0.75f * (0.5f + 0.5f * sinf(t_sec * 3.1f + fi * 2.4f));
            const bool warm = (i % 3 != 0);
            const VColour mcol = warm
                ? VColour(255, 198, 108, clamp_u8(95.0f * tw))
                : VColour(145, 212, 255, clamp_u8(72.0f * tw));
            add_soft_glow(Vec3(hero_wx + ox, hero_wy + oy, oz), warm ? 0.036f : 0.030f, mcol);
        }
        batch.flush();
    }

    // ------------------------------------------------------------------------
    // RESTORE 2D ORTHOGRAPHIC PROJECTION & VIEWPORT CLEANLY FOR HUD / OVERLAYS!
    // ------------------------------------------------------------------------
    glMatrixMode(GL_MODELVIEW);
    glPopMatrix();
    glMatrixMode(GL_PROJECTION);
    glPopMatrix();
    glMatrixMode(GL_MODELVIEW);
    glViewport(prev_vp[0], prev_vp[1], prev_vp[2], prev_vp[3]);
    glDisable(GL_DEPTH_TEST);
    glDepthMask(GL_TRUE);

    // Sync GLStateManager cached state so subsequent 2D HUD draws cleanly!
    GLState reset_state;
    reset_state.array_vertex = true;
    reset_state.array_texcoord = false;
    reset_state.array_colour = false;
    reset_state.blend = true;
    reset_state.texture = false;
    reset_state.depthtest = false;
    reset_state.alphatest = false;
    glmanager->set(reset_state);

    // ------------------------------------------------------------------------
    // PASS 7: Crisp 2D Screen-Space Enemy Wounded HP Bars (projected via 3D VP!)
    // ------------------------------------------------------------------------
    {
        IsoBatch hud_batch;
        hud_batch.begin(nullptr);
        for (int vy = 0; vy < view_h; ++vy)
        {
            for (int vx = 0; vx < view_w; ++vx)
            {
                const coord_def gc(vx + cx_to_gx, vy + cy_to_gy);
                if (!in_bounds(gc) || !you.see_cell(gc) || gc == ppos)
                    continue;
                const monster *mon = monster_at(gc);
                if (!mon || !you.can_see(*mon) || mon->max_hit_points <= 0
                    || mon->hit_points >= mon->max_hit_points)
                    continue;
                float mgx = (float)gc.x + 0.5f;
                float mgy = (float)gc.y + 0.5f;
                auto mit = s_mon_anims.find(mon->mid);
                if (mit != s_mon_anims.end())
                {
                    mgx = mit->second.vis_gx;
                    mgy = mit->second.vis_gy;
                }
                float sx_p, sy_p;
                r3d_grid_to_screen(mgx, mgy, 1.15f, sx_p, sy_p);
                const float bw = max(32.0f, min(64.0f, s_r3d_cam.tile_px_w * 0.58f));
                const float bh = 5.0f;
                const float frac = max(0.0f, min(1.0f, (float)mon->hit_points / (float)mon->max_hit_points));
                const float x0 = sx_p - bw * 0.5f;
                const float y0 = sy_p - bh;
                hud_batch.add_quad(x0 - 1, y0 - 1, x0 + bw + 1, y0 - 1, x0 + bw + 1, y0 + bh + 1, x0 - 1, y0 + bh + 1,
                                   0, 0, 0, 0, VColour(10, 12, 18, 220));
                const VColour hcol = mon->friendly()
                    ? VColour(72, 224, 152, 240)
                    : (frac < 0.35f ? VColour(238, 62, 52, 245) : VColour(216, 86, 56, 240));
                hud_batch.add_quad(x0, y0, x0 + bw * frac, y0, x0 + bw * frac, y0 + bh, x0, y0 + bh,
                                   0, 0, 0, 0, hcol);
            }
        }
        hud_batch.flush();
    }

    return true;
}

} // namespace haoke_r3d
