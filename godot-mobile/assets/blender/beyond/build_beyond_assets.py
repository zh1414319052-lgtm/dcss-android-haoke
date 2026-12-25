#!/usr/bin/env python3
"""
Haoke DCSS 3D — Beyond Floor 1 Master Blender 5.2 Asset & Benchmark Generator
Generates:
  1. assets/moonvault/realms_beyond.glb      (Zones 6-9 architecture + Grand Landmarks + BossHalo)
  2. assets/moonvault/marginalia_beyond.glb  (Zones 6-9 animated paving marginalia)
  3. assets/moonvault/monsters/*.glb         (8 bespoke sculpted hero-tier monsters)
  4. Optional Cycles AgX vertical-slice reference render (--render-ref <out.png>)

All assets are pure procedural bmesh geometry authored cleanly in Blender 5.2 (CC0/original),
using CORNER BYTE_COLOR 'Color' vertex colors with baked cavity & height AO, matching
realms.glb exact tile/wall coordinate conventions (TILE=1.8m, wall front at Blender Y=-0.90m).
"""
import argparse
import math
import os
import random
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector


# ==============================================================================
#  Geometry & Vertex-Color Helpers (Blender 5.2 bmesh, baked cavity/height AO)
# ==============================================================================

def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def srgb_to_linear(c):
    if c <= 0.04045:
        return c / 12.92
    return ((c + 0.055) / 1.055) ** 2.4


def col_lin(r, g, b, a=1.0):
    return (srgb_to_linear(max(0.0, min(1.0, r))),
            srgb_to_linear(max(0.0, min(1.0, g))),
            srgb_to_linear(max(0.0, min(1.0, b))),
            a)


def hex_col(h, mul=1.0):
    h = h.lstrip("#")
    r = int(h[0:2], 16) / 255.0 * mul
    g = int(h[2:4], 16) / 255.0 * mul
    b = int(h[4:6], 16) / 255.0 * mul
    return (max(0.0, min(1.0, r)), max(0.0, min(1.0, g)), max(0.0, min(1.0, b)), 1.0)


class MeshBuilder:
    """Clean multi-part vertex-colored bmesh builder with baked cavity/height AO."""

    def __init__(self, name):
        self.name = name
        self.bm = bmesh.new()
        self.clayer = self.bm.loops.layers.color.new("Color")
        self.rng = random.Random(hash(name) & 0xFFFFFFFF)

    def _paint_faces(self, faces, base_rgba, shade_z=0.18, z_ref=None, jitter=0.035, ao_floor=0.0):
        """Paint faces with per-vertex directional/height shading & micro-variation."""
        faces = [f for f in faces if f.is_valid]
        verts = set()
        for f in faces:
            for v in f.verts:
                verts.add(v)
        if not verts:
            return
        zmin = min(v.co.z for v in verts) if z_ref is None else z_ref[0]
        zmax = max(v.co.z for v in verts) if z_ref is None else z_ref[1]
        zspan = max(0.001, zmax - zmin)
        r0, g0, b0, a0 = base_rgba
        for f in faces:
            fn = f.normal
            # Subtle directional cavity tint: upward faces slightly brighter, downward darker
            n_bias = 0.86 + 0.20 * max(-1.0, min(1.0, fn.z * 0.75 + 0.25))
            for loop in f.loops:
                co = loop.vert.co
                hz = (co.z - zmin) / zspan
                h_mul = (1.0 - shade_z) + shade_z * max(0.0, min(1.0, hz))
                if ao_floor > 0.0:
                    h_mul *= 0.62 + 0.38 * min(1.0, max(0.0, co.z / ao_floor))
                j = 1.0 + (math.sin(co.x * 29.3 + co.y * 41.7 + co.z * 17.9) * jitter)
                m = n_bias * h_mul * j
                loop[self.clayer] = (
                    max(0.0, min(1.0, r0 * m)),
                    max(0.0, min(1.0, g0 * m)),
                    max(0.0, min(1.0, b0 * m)),
                    a0,
                )

    def add_box(self, size, loc=(0, 0, 0), rot=(0, 0, 0), color=(0.4, 0.4, 0.4, 1.0),
                bevel=0.0, shade_z=0.18, ao_floor=0.0):
        mat = Matrix.Translation(loc) @ Euler(rot, 'XYZ').to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
        res = bmesh.ops.create_cube(self.bm, size=1.0, matrix=mat)
        verts = res["verts"]
        faces = list({f for v in verts for f in v.link_faces})
        if bevel > 0.0:
            edges = list({e for f in faces for e in f.edges})
            b_res = bmesh.ops.bevel(self.bm, geom=edges, offset=bevel, segments=1,
                                    affect='EDGES', clamp_overlap=True)
            b_verts = [v for v in b_res.get("verts", []) if v.is_valid]
            faces = list({f for f in faces if f.is_valid}
                         | {f for f in b_res.get("faces", []) if f.is_valid}
                         | {f for v in b_verts for f in v.link_faces if f.is_valid})
        self.bm.normal_update()
        self._paint_faces(faces, color, shade_z=shade_z, ao_floor=ao_floor)
        return faces

    def add_cone(self, r1, r2, depth, segs=8, loc=(0, 0, 0), rot=(0, 0, 0),
                 color=(0.4, 0.4, 0.4, 1.0), shade_z=0.20, cap=True, ao_floor=0.0):
        mat = Matrix.Translation(loc) @ Euler(rot, 'XYZ').to_matrix().to_4x4()
        res = bmesh.ops.create_cone(
            self.bm, cap_ends=cap, cap_tris=False, segments=segs,
            radius1=r1, radius2=r2, depth=depth, matrix=mat
        )
        verts = res["verts"]
        faces = list({f for v in verts for f in v.link_faces})
        self.bm.normal_update()
        self._paint_faces(faces, color, shade_z=shade_z, ao_floor=ao_floor)
        return faces

    def add_icosphere(self, radius, subdiv=2, scale=(1, 1, 1), loc=(0, 0, 0), rot=(0, 0, 0),
                      color=(0.5, 0.5, 0.5, 1.0), shade_z=0.15, noise=0.0):
        mat = Matrix.Translation(loc) @ Euler(rot, 'XYZ').to_matrix().to_4x4() @ Matrix.Diagonal((scale[0], scale[1], scale[2], 1.0))
        res = bmesh.ops.create_icosphere(self.bm, subdivisions=subdiv, radius=radius, matrix=mat)
        verts = res["verts"]
        if noise > 0.0:
            for v in verts:
                n = math.sin(v.co.x * 11.7 + v.co.y * 17.3) * math.cos(v.co.z * 13.1 - v.co.x * 7.9)
                v.co += (v.co - Vector(loc)).normalized() * (n * noise)
        faces = list({f for v in verts for f in v.link_faces})
        for f in faces:
            f.smooth = True
        self.bm.normal_update()
        self._paint_faces(faces, color, shade_z=shade_z)
        return faces

    def add_torus(self, major_r, minor_r, major_seg=24, minor_seg=8, loc=(0, 0, 0), rot=(0, 0, 0),
                  color=(0.7, 0.55, 0.25, 1.0), shade_z=0.14, flatten_z=1.0):
        mat = Matrix.Translation(loc) @ Euler(rot, 'XYZ').to_matrix().to_4x4()
        ring_verts = []
        for i in range(major_seg):
            theta = (i / major_seg) * math.tau
            ct, st = math.cos(theta), math.sin(theta)
            ring = []
            for j in range(minor_seg):
                phi = (j / minor_seg) * math.tau
                cp, sp = math.cos(phi), math.sin(phi)
                rr = major_r + minor_r * cp
                p = Vector((rr * ct, rr * st, minor_r * sp * flatten_z))
                ring.append(self.bm.verts.new(mat @ p))
            ring_verts.append(ring)
        faces = []
        for i in range(major_seg):
            i2 = (i + 1) % major_seg
            for j in range(minor_seg):
                j2 = (j + 1) % minor_seg
                try:
                    f = self.bm.faces.new((ring_verts[i][j], ring_verts[i2][j],
                                           ring_verts[i2][j2], ring_verts[i][j2]))
                    f.smooth = True
                    faces.append(f)
                except ValueError:
                    pass
        self.bm.normal_update()
        self._paint_faces(faces, color, shade_z=shade_z)
        return faces

    def add_tube(self, points, radii, segs=7, color=(0.5, 0.5, 0.5, 1.0),
                 cap_start=True, cap_end=True, shade_z=0.18, end_color=None):
        """Swept organic tube along 3D polyline with per-station radius and optional gradient color."""
        n = len(points)
        assert n >= 2 and len(radii) == n
        rings = []
        prev_n = Vector((0, 0, 1))
        for idx, (pt, rad) in enumerate(zip(points, radii)):
            p = Vector(pt)
            if idx == 0:
                tang = (Vector(points[1]) - p).normalized()
            elif idx == n - 1:
                tang = (p - Vector(points[idx - 1])).normalized()
            else:
                tang = (Vector(points[idx + 1]) - Vector(points[idx - 1])).normalized()
            if tang.length < 1e-5:
                tang = Vector((0, 0, 1))
            ref = prev_n if abs(tang.dot(prev_n)) < 0.92 else Vector((1, 0, 0))
            if abs(tang.dot(ref)) > 0.92:
                ref = Vector((0, 1, 0))
            u = tang.cross(ref).normalized()
            v = tang.cross(u).normalized()
            prev_n = u
            ring = []
            for k in range(segs):
                a = (k / segs) * math.tau
                vp = p + (u * math.cos(a) + v * math.sin(a)) * rad
                ring.append(self.bm.verts.new(vp))
            rings.append(ring)
        faces = []
        for idx in range(n - 1):
            r0, r1 = rings[idx], rings[idx + 1]
            t_col = idx / max(1, n - 2)
            c = color
            if end_color is not None:
                c = tuple(color[k] * (1.0 - t_col) + end_color[k] * t_col for k in range(4))
            step_faces = []
            for k in range(segs):
                k2 = (k + 1) % segs
                try:
                    f = self.bm.faces.new((r0[k], r0[k2], r1[k2], r1[k]))
                    f.smooth = True
                    step_faces.append(f)
                    faces.append(f)
                except ValueError:
                    pass
            if end_color is not None:
                self.bm.normal_update()
                self._paint_faces(step_faces, c, shade_z=0.10)
        if cap_start:
            try:
                f = self.bm.faces.new(list(reversed(rings[0])))
                faces.append(f)
                if end_color is not None:
                    self._paint_faces([f], color, shade_z=0.05)
            except ValueError:
                pass
        if cap_end:
            try:
                f = self.bm.faces.new(rings[-1])
                faces.append(f)
                if end_color is not None:
                    self._paint_faces([f], end_color, shade_z=0.05)
            except ValueError:
                pass
        if end_color is None:
            self.bm.normal_update()
            self._paint_faces(faces, color, shade_z=shade_z)
        return faces

    def add_crystal(self, base_loc, direction, length, radius, sides=6, color=(0.5, 0.8, 1.0, 1.0),
                    tip_color=None, tip_ratio=0.30):
        """Sharp faceted hexagonal/pentagonal mineral crystal prism + pyramidal point."""
        d = Vector(direction).normalized()
        up = Vector((0, 0, 1)) if abs(d.z) < 0.92 else Vector((1, 0, 0))
        u = d.cross(up).normalized()
        v = d.cross(u).normalized()
        p0 = Vector(base_loc)
        p1 = p0 + d * (length * (1.0 - tip_ratio))
        p2 = p0 + d * length
        ring0 = [self.bm.verts.new(p0 + (u * math.cos(k / sides * math.tau) + v * math.sin(k / sides * math.tau)) * radius) for k in range(sides)]
        ring1 = [self.bm.verts.new(p1 + (u * math.cos(k / sides * math.tau) + v * math.sin(k / sides * math.tau)) * (radius * 0.84)) for k in range(sides)]
        apex = self.bm.verts.new(p2)
        body_faces, tip_faces = [], []
        for k in range(sides):
            k2 = (k + 1) % sides
            try:
                body_faces.append(self.bm.faces.new((ring0[k], ring0[k2], ring1[k2], ring1[k])))
                tip_faces.append(self.bm.faces.new((ring1[k], ring1[k2], apex)))
            except ValueError:
                pass
        self.bm.normal_update()
        self._paint_faces(body_faces, color, shade_z=0.14)
        self._paint_faces(tip_faces, tip_color if tip_color else color, shade_z=0.06)
        return body_faces + tip_faces

    def add_arch_ribbon(self, center, rx, rz, depth, thickness, segs=14,
                        color=(0.35, 0.35, 0.38, 1.0), pointed=0.18, y_tilt=0.0):
        """Pointed Gothic or Romanesque architectural arch rib extruded along Y."""
        cx, cy, cz = center
        rings = []
        for i in range(segs + 1):
            t = i / segs
            ang = math.pi * t
            # Pointed gothic apex lift
            px = math.cos(ang) * rx
            pz = math.sin(ang) * rz + pointed * rz * (1.0 - abs(t - 0.5) * 2.0) ** 1.6
            # Outward normal in XZ
            nx = math.cos(ang)
            nz = math.sin(ang)
            in_p = Vector((cx + px, cy, cz + pz))
            out_p = Vector((cx + px + nx * thickness, cy + y_tilt, cz + pz + nz * thickness))
            hy = depth * 0.5
            r = [
                self.bm.verts.new(in_p + Vector((0, -hy, 0))),
                self.bm.verts.new(out_p + Vector((0, -hy, 0))),
                self.bm.verts.new(out_p + Vector((0, hy, 0))),
                self.bm.verts.new(in_p + Vector((0, hy, 0))),
            ]
            rings.append(r)
        faces = []
        for i in range(segs):
            a, b = rings[i], rings[i + 1]
            for k in range(4):
                k2 = (k + 1) % 4
                try:
                    faces.append(self.bm.faces.new((a[k], a[k2], b[k2], b[k])))
                except ValueError:
                    pass
        try:
            faces.append(self.bm.faces.new(list(reversed(rings[0]))))
            faces.append(self.bm.faces.new(rings[-1]))
        except ValueError:
            pass
        self.bm.normal_update()
        self._paint_faces(faces, color, shade_z=0.20)
        return faces

    def build_object(self, mat=None, smooth_angle_deg=35.0):
        # Clean degenerate faces & ensure outward normals
        bmesh.ops.recalc_face_normals(self.bm, faces=self.bm.faces)
        mesh = bpy.data.meshes.new(self.name)
        self.bm.to_mesh(mesh)
        self.bm.free()

        # Convert FLOAT_COLOR to BYTE_COLOR 'Color' matching realms.glb contract
        if "Color" in mesh.color_attributes:
            src = mesh.color_attributes["Color"]
            if src.data_type != 'BYTE_COLOR':
                vals = [0.0] * (len(src.data) * 4)
                src.data.foreach_get("color", vals)
                mesh.color_attributes.remove(src)
                dst = mesh.color_attributes.new(name="Color", type='BYTE_COLOR', domain='CORNER')
                dst.data.foreach_set("color", vals)
                mesh.color_attributes.active_color = dst

        # Preserve per-face smooth/flat flags set by primitives (smooth curves, crisp facets)
        obj = bpy.data.objects.new(self.name, mesh)
        bpy.context.collection.objects.link(obj)
        if mat is not None:
            obj.data.materials.append(mat)
        return obj


def make_vc_material(name="BeyondVC", roughness=0.58, metallic=0.12):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    vc = nt.nodes.new("ShaderNodeVertexColor")
    vc.layer_name = "Color"
    nt.links.new(vc.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    return mat


# ==============================================================================
#  PART 1: REALMS BEYOND (Zones 6, 7, 8, 9 + Grand Landmarks + BossHalo)
#  Wall modules match realms.glb: X in [-0.88, +0.88], Y in [-1.52, -0.85], Z in [0, 1.92]
# ==============================================================================

def build_zone6_war_forge(mat):
    """Zone 6 — 铁砧战窟 (Orc / Bailey / Gauntlet / Arena)."""
    objs = []

    # 1. WarArch (Main): Riveted forged-iron buttress arch + spiked portcullis + recessed furnace glow
    mb = MeshBuilder("WarArch")
    iron_dark = hex_col("464b56")
    iron_mid = hex_col("656c7a")
    brass_rim = hex_col("c98d40")
    ember_core = hex_col("ff6c18")
    ember_hot = hex_col("ffcf48")
    # Heavy flank piers
    for sx in (-1, 1):
        mb.add_box((0.26, 0.44, 1.84), (sx * 0.72, -1.06, 0.92), color=iron_dark, bevel=0.025, ao_floor=0.35)
        mb.add_box((0.32, 0.50, 0.24), (sx * 0.72, -1.08, 0.12), color=iron_mid, bevel=0.02)
        mb.add_box((0.32, 0.50, 0.20), (sx * 0.72, -1.08, 1.78), color=iron_mid, bevel=0.02)
        # Riveted iron bands + brass bolts
        for bz in (0.52, 0.98, 1.44):
            mb.add_box((0.30, 0.48, 0.08), (sx * 0.72, -1.07, bz), color=brass_rim, bevel=0.01)
            for rx in (-0.09, 0.09):
                mb.add_icosphere(0.026, 1, loc=(sx * 0.72 + rx, -1.32, bz), color=hex_col("d9a252"))
    # Twin riveted arched lintel
    mb.add_arch_ribbon((0.0, -1.08, 1.18), 0.62, 0.54, 0.42, 0.18, segs=12, color=iron_dark, pointed=0.10)
    mb.add_arch_ribbon((0.0, -1.24, 1.18), 0.58, 0.50, 0.12, 0.08, segs=12, color=brass_rim, pointed=0.10)
    # Recessed furnace backplate & iron grate bars
    mb.add_box((1.14, 0.12, 1.56), (0.0, -0.90, 0.80), color=hex_col("241510"))
    mb.add_box((0.92, 0.08, 0.62), (0.0, -0.95, 0.36), color=ember_core, shade_z=0.35)
    mb.add_box((0.68, 0.09, 0.30), (0.0, -0.96, 0.28), color=ember_hot, shade_z=0.20)
    for gx in (-0.42, -0.21, 0.0, 0.21, 0.42):
        mb.add_box((0.045, 0.09, 1.38), (gx, -1.08, 0.88), color=iron_mid)
        # Spiked portcullis tips hanging from arch
        mb.add_cone(0.036, 0.004, 0.22, 6, loc=(gx, -1.16, 1.24), rot=(math.pi, 0, 0), color=hex_col("727884"))
    for gz in (0.48, 0.92):
        mb.add_box((1.12, 0.07, 0.05), (0.0, -1.08, gz), color=iron_dark)
    # Center war-crest shield medallion at keystone
    mb.add_cone(0.18, 0.14, 0.10, 6, loc=(0.0, -1.30, 1.72), rot=(math.pi * 0.5, 0, 0), color=brass_rim)
    mb.add_cone(0.08, 0.01, 0.12, 6, loc=(0.0, -1.37, 1.72), rot=(-math.pi * 0.5, 0, 0), color=hex_col("e0aa50"))
    objs.append(mb.build_object(mat))

    # 2. ForgeBrazier (Sub): Hanging spiked iron fire-bowl on heavy chains
    mb = MeshBuilder("ForgeBrazier")
    mb.add_box((1.12, 0.18, 0.14), (0.0, -0.98, 1.76), color=iron_dark, bevel=0.015)
    mb.add_box((0.18, 0.54, 0.16), (0.0, -1.16, 1.68), color=iron_mid, bevel=0.015)
    # Chain links down to hanging iron fire basket
    for sx in (-0.28, 0.28):
        for k in range(5):
            cz = 1.56 - k * 0.125
            mb.add_torus(0.055, 0.016, 10, 5, loc=(sx * (0.65 + k * 0.09), -1.26, cz),
                         rot=(math.pi * 0.5 if k % 2 == 0 else 0.0, math.pi * 0.5, 0.0), color=iron_mid)
    # Forged iron fire cauldron bowl
    mb.add_cone(0.24, 0.38, 0.28, 8, loc=(0.0, -1.26, 0.88), color=iron_dark)
    mb.add_torus(0.37, 0.04, 12, 6, loc=(0.0, -1.26, 1.02), color=brass_rim)
    for k in range(8):
        a = k / 8 * math.tau
        mb.add_cone(0.035, 0.004, 0.16, 5, loc=(math.cos(a) * 0.37, -1.26 + math.sin(a) * 0.37, 1.10), color=iron_mid)
    # Heaped glowing magma coals inside bowl
    mb.add_icosphere(0.27, 2, scale=(1.0, 1.0, 0.55), loc=(0.0, -1.26, 1.04), color=ember_core, noise=0.04)
    for k in range(6):
        a = k / 6 * math.tau + 0.3
        mb.add_icosphere(0.09, 1, loc=(math.cos(a) * 0.14, -1.26 + math.sin(a) * 0.14, 1.12), color=ember_hot)
    # Wall bracket iron support underneath
    mb.add_box((0.14, 0.36, 0.42), (0.0, -1.04, 0.56), rot=(0.45, 0, 0), color=iron_dark, bevel=0.01)
    mb.add_box((0.46, 0.28, 0.22), (0.0, -1.00, 0.11), color=iron_dark, bevel=0.02)
    objs.append(mb.build_object(mat))

    # 3. WarBanner (Accent): Jagged crimson war banner hanging from horned brass bar
    mb = MeshBuilder("WarBanner")
    crimson = hex_col("7c1d18")
    crimson_trim = hex_col("c98b34")
    mb.add_cone(0.032, 0.032, 1.24, 8, loc=(0.0, -1.06, 1.72), rot=(0, math.pi * 0.5, 0), color=iron_mid)
    for sx in (-1, 1):
        mb.add_cone(0.055, 0.008, 0.18, 6, loc=(sx * 0.68, -1.06, 1.72), rot=(0, sx * math.pi * 0.5, 0), color=brass_rim)
    # Cloth body (segmented for subtle vertex sway)
    for seg in range(6):
        z0 = 1.64 - seg * 0.21
        w = 0.88 - seg * 0.035
        yoff = -1.04 - 0.025 * math.sin(seg * 0.9)
        mb.add_box((w, 0.028, 0.22), (0.0, yoff, z0 - 0.10), color=crimson, shade_z=0.10)
        if seg in (0, 2, 4):
            mb.add_box((w + 0.02, 0.034, 0.045), (0.0, yoff - 0.005, z0 - 0.10), color=crimson_trim)
    # Swallow-tail jagged bottom tips
    for sx in (-0.28, 0.0, 0.28):
        mb.add_cone(0.14, 0.01, 0.30, 4, loc=(sx, -1.05, 0.32), rot=(math.pi, 0, math.pi * 0.25), color=crimson)
    # Central iron emblem chevron
    mb.add_box((0.22, 0.045, 0.22), (0.0, -1.07, 1.18), rot=(0, math.pi * 0.25, 0), color=crimson_trim)
    objs.append(mb.build_object(mat))

    # 4. AnvilStand (Wall-foot prop, centered at 0,0)
    mb = MeshBuilder("AnvilStand")
    mb.add_cone(0.26, 0.22, 0.34, 8, loc=(0.0, 0.0, 0.17), color=hex_col("3b291d"), ao_floor=0.25)
    mb.add_torus(0.24, 0.025, 10, 5, loc=(0.0, 0.0, 0.28), color=iron_mid)
    # Horned anvil body
    mb.add_box((0.36, 0.18, 0.14), (0.0, 0.0, 0.41), color=iron_dark, bevel=0.015)
    mb.add_box((0.46, 0.20, 0.10), (0.02, 0.0, 0.52), color=iron_mid, bevel=0.012)
    mb.add_cone(0.085, 0.012, 0.26, 6, loc=(0.34, 0.0, 0.52), rot=(0, math.pi * 0.5, 0), color=iron_mid)
    # Scattered glowing slag & iron ingots around base
    for (ix, iy, rz, col) in [(-0.34, 0.14, 0.4, iron_mid), (0.32, -0.16, -0.6, brass_rim),
                              (-0.22, -0.22, 1.1, ember_core), (0.18, 0.22, 0.2, ember_hot)]:
        mb.add_box((0.15, 0.07, 0.05), (ix, iy, 0.028), rot=(0, 0, rz), color=col, bevel=0.008)
    objs.append(mb.build_object(mat))

    # 5. IronTrack (Floor inlay)
    mb = MeshBuilder("IronTrack")
    for sy in (-0.42, 0.42):
        mb.add_box((1.38, 0.11, 0.028), (0.0, sy, 0.015), color=iron_mid, bevel=0.005)
    for sx in (-0.52, -0.18, 0.18, 0.52):
        mb.add_box((0.10, 1.06, 0.020), (sx, 0.0, 0.011), color=iron_dark, bevel=0.004)
        for sy in (-0.42, 0.42):
            mb.add_icosphere(0.022, 1, loc=(sx, sy, 0.032), color=brass_rim)
    mb.add_box((0.48, 0.48, 0.016), (0.0, 0.0, 0.010), rot=(0, 0, math.pi * 0.25), color=hex_col("5e3824"))
    objs.append(mb.build_object(mat))
    return objs


def build_zone7_frost_cathedral(mat):
    """Zone 7 — 寒霜镜狱 (Coc / IceCv / Desolation)."""
    objs = []
    ice_deep = hex_col("3f6f96")
    ice_mid = hex_col("6eb4db")
    ice_bright = hex_col("bceeff")
    slate_cold = hex_col("495f78")
    silver_trim = hex_col("b2cee6")

    # 1. FrostSpire (Main): Glacial crystal gothic arch + soaring faceted ice needles + aurora core
    mb = MeshBuilder("FrostSpire")
    for sx in (-1, 1):
        mb.add_box((0.24, 0.42, 1.82), (sx * 0.72, -1.05, 0.91), color=slate_cold, bevel=0.025, ao_floor=0.35)
        mb.add_crystal((sx * 0.68, -1.20, 0.02), (sx * 0.06, -0.08, 1.0), 1.92, 0.14, 6, color=ice_deep, tip_color=ice_bright)
        mb.add_crystal((sx * 0.52, -1.24, 0.02), (sx * 0.14, -0.16, 0.95), 1.18, 0.10, 6, color=ice_mid, tip_color=ice_bright)
        mb.add_crystal((sx * 0.76, -1.26, 0.02), (sx * -0.04, -0.22, 0.92), 0.74, 0.08, 5, color=ice_mid, tip_color=ice_bright)
    mb.add_arch_ribbon((0.0, -1.10, 1.16), 0.62, 0.58, 0.36, 0.15, segs=14, color=slate_cold, pointed=0.28)
    mb.add_arch_ribbon((0.0, -1.24, 1.16), 0.56, 0.52, 0.10, 0.07, segs=14, color=silver_trim, pointed=0.28)
    # Recessed translucent frozen mirror bay + central crystal obelisk
    mb.add_box((1.06, 0.10, 1.56), (0.0, -0.92, 0.80), color=ice_deep)
    mb.add_crystal((0.0, -1.04, 0.16), (0.0, -0.05, 1.0), 1.24, 0.13, 6, color=ice_mid, tip_color=ice_bright)
    for sx in (-0.24, 0.24):
        mb.add_crystal((sx, -1.06, 0.14), (sx * 0.45, -0.12, 0.96), 0.82, 0.085, 6, color=ice_deep, tip_color=ice_bright)
    # Hanging frozen key-icicles from arch crown
    for ix, ilen in [(-0.26, 0.34), (0.0, 0.52), (0.26, 0.34)]:
        mb.add_crystal((ix, -1.24, 1.66), (0.0, 0.0, -1.0), ilen, 0.055, 6, color=ice_mid, tip_color=ice_bright)
    objs.append(mb.build_object(mat))

    # 2. IcicleVeil (Sub): Row of jagged crystalline icicle spires hanging from frosted lintel
    mb = MeshBuilder("IcicleVeil")
    mb.add_box((1.62, 0.34, 0.18), (0.0, -1.04, 1.80), color=slate_cold, bevel=0.02)
    mb.add_box((1.56, 0.38, 0.10), (0.0, -1.08, 1.72), color=ice_mid, bevel=0.015)
    for k in range(9):
        fx = -0.68 + k * 0.17
        length = 0.42 + 0.44 * abs(math.sin(k * 1.43 + 0.4))
        rad = 0.042 + 0.025 * (length / 0.86)
        mb.add_crystal((fx, -1.16 - (k % 2) * 0.06, 1.72), (0.0, -0.03, -1.0), length, rad, 6,
                       color=ice_mid, tip_color=ice_bright)
    objs.append(mb.build_object(mat))

    # 3. FrostCasket (Sub2): Frozen crystalline niche housing a trapped pale frost lantern
    mb = MeshBuilder("FrostCasket")
    mb.add_box((0.92, 0.38, 0.22), (0.0, -1.06, 0.11), color=slate_cold, bevel=0.02)
    mb.add_box((0.80, 0.28, 1.32), (0.0, -1.02, 0.88), color=ice_deep, bevel=0.03)
    mb.add_box((0.54, 0.18, 1.02), (0.0, -1.12, 0.88), color=ice_mid, bevel=0.02)
    # Glowing core crystal suspended inside
    mb.add_icosphere(0.18, 1, scale=(0.8, 0.8, 1.45), loc=(0.0, -1.18, 0.94), color=ice_bright)
    for sx in (-1, 1):
        mb.add_crystal((sx * 0.42, -1.18, 0.16), (sx * 0.18, -0.14, 0.96), 0.72, 0.08, 6, color=ice_mid, tip_color=ice_bright)
    mb.add_cone(0.46, 0.06, 0.34, 4, loc=(0.0, -1.04, 1.70), rot=(0, 0, math.pi * 0.25), color=silver_trim)
    objs.append(mb.build_object(mat))

    # 4. RimeCluster (Wall-foot prop)
    mb = MeshBuilder("RimeCluster")
    specs = [
        ((0.0, 0.0, 0.0), (0.05, -0.08, 1.0), 0.64, 0.10),
        ((-0.24, 0.08, 0.0), (-0.28, 0.12, 0.92), 0.46, 0.08),
        ((0.26, -0.06, 0.0), (0.30, -0.14, 0.90), 0.50, 0.085),
        ((-0.14, -0.18, 0.0), (-0.18, -0.32, 0.88), 0.36, 0.065),
        ((0.14, 0.18, 0.0), (0.20, 0.28, 0.86), 0.34, 0.06),
    ]
    for loc, d, ln, r in specs:
        mb.add_crystal(loc, d, ln, r, 6, color=ice_mid, tip_color=ice_bright)
    objs.append(mb.build_object(mat))

    # 5. FrostSigil (Floor inlay): 6-pointed glacial star inlay
    mb = MeshBuilder("FrostSigil")
    for k in range(6):
        a = k / 6 * math.tau
        mb.add_box((0.68, 0.075, 0.022), (math.cos(a) * 0.30, math.sin(a) * 0.30, 0.012),
                   rot=(0, 0, a), color=ice_mid, bevel=0.004)
        mb.add_box((0.22, 0.05, 0.024), (math.cos(a) * 0.44 + math.cos(a + 0.9) * 0.08,
                                         math.sin(a) * 0.44 + math.sin(a + 0.9) * 0.08, 0.013),
                   rot=(0, 0, a + 0.7), color=ice_bright)
    mb.add_torus(0.22, 0.025, 12, 5, loc=(0, 0, 0.015), color=silver_trim, flatten_z=0.5)
    objs.append(mb.build_object(mat))
    return objs


def build_zone8_living_slime(mat):
    """Zone 8 — 活体酸渊 (Slime / Crucible)."""
    objs = []
    chitin = hex_col("384d40")
    bio_dark = hex_col("3d6e4c")
    acid_mid = hex_col("52cc56")
    acid_glow = hex_col("a8ff4f")
    spore_cyan = hex_col("4ae6c2")

    # 1. AcidArch (Main): Organic ribbed chitin bio-arch cradling 3 pulsing luminous acid sacs
    mb = MeshBuilder("AcidArch")
    for sx in (-1, 1):
        pts = [(sx * 0.76, -0.96, 0.0), (sx * 0.72, -1.16, 0.58),
               (sx * 0.64, -1.20, 1.18), (sx * 0.36, -1.14, 1.66), (0.0, -1.10, 1.84)]
        rads = [0.16, 0.13, 0.11, 0.10, 0.11]
        mb.add_tube(pts, rads, segs=7, color=chitin, end_color=bio_dark)
        # Secondary creeping vein rib
        pts2 = [(sx * 0.56, -0.98, 0.0), (sx * 0.48, -1.18, 0.68), (sx * 0.24, -1.24, 1.40)]
        mb.add_tube(pts2, [0.08, 0.065, 0.045], segs=6, color=bio_dark, end_color=acid_mid)
    # Recessed glistening bio-wall
    mb.add_box((1.16, 0.12, 1.60), (0.0, -0.90, 0.82), color=chitin)
    # 3 bulging pulsing luminous acid sacs nestled inside the ribs
    mb.add_icosphere(0.32, 2, scale=(1.05, 0.62, 1.35), loc=(0.0, -1.04, 0.96), color=acid_mid, noise=0.03)
    mb.add_icosphere(0.22, 2, scale=(1.0, 0.68, 1.15), loc=(-0.34, -1.08, 0.58), color=acid_glow, noise=0.025)
    mb.add_icosphere(0.20, 2, scale=(1.0, 0.68, 1.10), loc=(0.34, -1.08, 0.64), color=spore_cyan, noise=0.025)
    # Translucent outer bubbles
    for (bx, by, bz, br) in [(-0.14, -1.24, 1.18, 0.08), (0.18, -1.23, 0.84, 0.09), (0.0, -1.25, 0.44, 0.11)]:
        mb.add_icosphere(br, 1, loc=(bx, by, bz), color=acid_glow)
    objs.append(mb.build_object(mat))

    # 2. SlimeVeil (Sub): Viscous dripping luminous slime strands hanging down the wall
    mb = MeshBuilder("SlimeVeil")
    mb.add_box((1.56, 0.26, 0.18), (0.0, -1.02, 1.78), color=bio_dark, bevel=0.03)
    for k in range(8):
        fx = -0.64 + k * 0.18
        drop_len = 0.52 + 0.58 * abs(math.cos(k * 1.31))
        pts = [(fx, -1.08, 1.72), (fx + 0.03 * math.sin(k), -1.16, 1.72 - drop_len * 0.45),
               (fx, -1.18, 1.72 - drop_len)]
        mb.add_tube(pts, [0.068, 0.034, 0.018], segs=6, color=acid_mid, end_color=acid_glow)
        mb.add_icosphere(0.052, 1, scale=(0.85, 0.85, 1.35), loc=(fx, -1.18, 1.70 - drop_len), color=acid_glow)
    objs.append(mb.build_object(mat))

    # 3. CausticVat (Sub2): Overflowing carved basalt acid cauldron niche
    mb = MeshBuilder("CausticVat")
    mb.add_cone(0.42, 0.52, 0.56, 8, loc=(0.0, -1.16, 0.30), color=chitin)
    mb.add_torus(0.49, 0.065, 12, 6, loc=(0.0, -1.16, 0.58), color=bio_dark)
    mb.add_icosphere(0.42, 2, scale=(1.0, 0.92, 0.24), loc=(0.0, -1.16, 0.58), color=acid_glow, noise=0.025)
    for k in range(5):
        a = k / 5 * math.tau
        mb.add_icosphere(0.08 + 0.03 * (k % 2), 1, loc=(math.cos(a) * 0.22, -1.16 + math.sin(a) * 0.18, 0.68), color=acid_glow)
    # Dripping overflow stream down the front lip
    mb.add_tube([(0.0, -1.62, 0.58), (0.04, -1.60, 0.30), (0.0, -1.56, 0.04)],
                [0.07, 0.045, 0.09], segs=6, color=acid_glow, end_color=acid_mid)
    objs.append(mb.build_object(mat))

    # 4. SlimePods (Wall-foot prop)
    mb = MeshBuilder("SlimePods")
    for (px, py, r, h, c) in [(0.0, 0.0, 0.18, 0.32, acid_mid), (-0.26, 0.10, 0.13, 0.22, acid_glow),
                              (0.24, -0.08, 0.14, 0.24, spore_cyan), (0.08, 0.22, 0.09, 0.14, acid_glow)]:
        mb.add_icosphere(r, 2, scale=(1.0, 1.0, h / r), loc=(px, py, h * 0.52), color=c, noise=0.018)
    objs.append(mb.build_object(mat))

    # 5. MyceliumPad (Floor inlay): Branching luminescent slime veins
    mb = MeshBuilder("MyceliumPad")
    for k in range(6):
        a = k / 6 * math.tau + 0.22
        pts = [(0.0, 0.0, 0.015),
               (math.cos(a) * 0.32, math.sin(a) * 0.32, 0.018),
               (math.cos(a + 0.28) * 0.66, math.sin(a + 0.28) * 0.66, 0.012)]
        mb.add_tube(pts, [0.055, 0.036, 0.016], segs=5, color=bio_dark, end_color=acid_glow)
    mb.add_icosphere(0.14, 1, scale=(1.0, 1.0, 0.22), loc=(0, 0, 0.02), color=acid_glow)
    objs.append(mb.build_object(mat))
    return objs


def build_zone9_zot_sanctum(mat):
    """Zone 9 — 佐特星穹圣殿 (Zot / Abyss / Pan / WizLab / Zig / Necropolis) — 100× Beyond Floor 1."""
    objs = []
    obsidian = hex_col("3b3452")
    basalt_p = hex_col("524773")
    electrum = hex_col("e0ae4e")
    gold_hi = hex_col("fae08c")
    violet_mid = hex_col("8f4ef2")
    violet_hi = hex_col("d49eff")
    cyan_star = hex_col("74f0ff")

    # 1. ZotObelisk (Main): Stepped obsidian & electrum cosmic cathedral bay with star-rift portal
    mb = MeshBuilder("ZotObelisk")
    for sx in (-1, 1):
        # Tapered stepped obsidian pylon
        mb.add_box((0.28, 0.46, 1.88), (sx * 0.72, -1.07, 0.94), color=obsidian, bevel=0.025, ao_floor=0.35)
        mb.add_box((0.34, 0.54, 0.24), (sx * 0.72, -1.10, 0.12), color=basalt_p, bevel=0.02)
        mb.add_box((0.34, 0.52, 0.18), (sx * 0.72, -1.10, 1.82), color=electrum, bevel=0.02)
        # Vertical glowing electrum rune channels along the pylon front
        mb.add_box((0.055, 0.05, 1.48), (sx * 0.72, -1.31, 0.96), color=electrum)
        for rz in (0.44, 0.88, 1.32):
            mb.add_box((0.18, 0.08, 0.05), (sx * 0.72, -1.32, rz), color=gold_hi)
            mb.add_icosphere(0.036, 1, loc=(sx * 0.72, -1.36, rz + 0.18), color=violet_hi)
        # Crowned pinnacle spire on each pylon
        mb.add_crystal((sx * 0.72, -1.12, 1.88), (0.0, 0.0, 1.0), 0.34, 0.09, 4, color=electrum, tip_color=violet_hi)
    # High pointed cosmic double-arch
    mb.add_arch_ribbon((0.0, -1.08, 1.14), 0.62, 0.62, 0.42, 0.16, segs=16, color=obsidian, pointed=0.34)
    mb.add_arch_ribbon((0.0, -1.26, 1.14), 0.57, 0.56, 0.10, 0.065, segs=16, color=electrum, pointed=0.34)
    # Deep starry void recessed mirror + twin flanking amethyst crystal pylons
    mb.add_box((1.12, 0.10, 1.60), (0.0, -0.90, 0.82), color=hex_col("140f24"))
    mb.add_box((0.72, 0.08, 1.24), (0.0, -0.95, 0.88), color=violet_mid)
    mb.add_crystal((0.0, -1.05, 0.20), (0.0, 0.0, 1.0), 0.44, 0.10, 6, color=violet_mid, tip_color=violet_hi)
    # Stepped altar sill at foot
    mb.add_box((1.22, 0.44, 0.16), (0.0, -1.14, 0.08), color=basalt_p, bevel=0.02)
    mb.add_box((1.06, 0.48, 0.05), (0.0, -1.16, 0.18), color=electrum, bevel=0.01)
    objs.append(mb.build_object(mat))

    # 2. AstralArch (Sub): Fractured gothic obsidian lancet with electrum filigree & floating shards
    mb = MeshBuilder("AstralArch")
    for sx in (-1, 1):
        mb.add_box((0.20, 0.36, 1.80), (sx * 0.68, -1.02, 0.90), color=obsidian, bevel=0.02)
        mb.add_box((0.04, 0.05, 1.56), (sx * 0.68, -1.21, 0.92), color=electrum)
    mb.add_arch_ribbon((0.0, -1.04, 1.12), 0.58, 0.56, 0.30, 0.13, segs=14, color=basalt_p, pointed=0.30)
    mb.add_arch_ribbon((0.0, -1.18, 1.12), 0.54, 0.52, 0.06, 0.05, segs=14, color=violet_hi, pointed=0.30)
    # 3 floating miniature violet-gold obelisk crystals suspended inside the arch
    for (fx, fz, h) in [(-0.26, 0.72, 0.34), (0.0, 1.04, 0.48), (0.26, 0.72, 0.34)]:
        mb.add_crystal((fx, -1.14, fz - h * 0.5), (0, 0, 1), h, 0.055, 6, color=violet_mid, tip_color=cyan_star)
        mb.add_crystal((fx, -1.14, fz - h * 0.5), (0, 0, -1), h * 0.48, 0.055, 6, color=obsidian, tip_color=electrum)
    objs.append(mb.build_object(mat))

    # 3. ZotSpinnerA & ZotSpinnerB (Animated wall astrolabe rings, local pivot at 0,0,0 in XZ plane!)
    mb = MeshBuilder("ZotSpinnerA")
    mb.add_torus(0.42, 0.032, 24, 6, rot=(math.pi * 0.5, 0, 0), color=electrum)
    mb.add_torus(0.32, 0.018, 20, 5, rot=(math.pi * 0.5, 0, 0), color=violet_hi)
    for k in range(8):
        a = k / 8 * math.tau
        mb.add_cone(0.038, 0.005, 0.14, 4, loc=(math.cos(a) * 0.46, 0.0, math.sin(a) * 0.46),
                    rot=(0, -a + math.pi * 0.5, 0), color=gold_hi)
    objs.append(mb.build_object(mat))

    mb = MeshBuilder("ZotSpinnerB")
    mb.add_torus(0.24, 0.024, 18, 6, rot=(math.pi * 0.5, 0, 0), color=gold_hi)
    for k in range(4):
        a = k / 4 * math.tau
        mb.add_box((0.036, 0.036, 0.44), (0, 0, 0), rot=(0, a, 0), color=electrum)
    mb.add_icosphere(0.095, 1, loc=(0, 0, 0), color=cyan_star)
    objs.append(mb.build_object(mat))

    # 4. VoidCrystals (Wall-foot prop)
    mb = MeshBuilder("VoidCrystals")
    for loc, d, ln, r, tc in [
        ((0.0, 0.0, 0.0), (0.04, -0.06, 1.0), 0.68, 0.095, violet_hi),
        ((-0.24, 0.08, 0.0), (-0.30, 0.14, 0.90), 0.48, 0.075, cyan_star),
        ((0.24, -0.08, 0.0), (0.28, -0.16, 0.90), 0.52, 0.080, gold_hi),
        ((0.06, 0.20, 0.0), (0.14, 0.30, 0.88), 0.36, 0.060, violet_hi),
    ]:
        mb.add_crystal(loc, d, ln, r, 6, color=obsidian, tip_color=tc)
    objs.append(mb.build_object(mat))

    # 5. AstralInlay (Floor inlay): Sacred octagonal gold & amethyst star compass
    mb = MeshBuilder("AstralInlay")
    mb.add_torus(0.62, 0.030, 16, 5, loc=(0, 0, 0.014), color=electrum, flatten_z=0.45)
    mb.add_torus(0.38, 0.022, 16, 5, loc=(0, 0, 0.016), color=violet_hi, flatten_z=0.45)
    for k in range(8):
        a = k / 8 * math.tau
        mb.add_box((0.54, 0.042, 0.018), (math.cos(a) * 0.30, math.sin(a) * 0.30, 0.013),
                   rot=(0, 0, a), color=gold_hi if k % 2 == 0 else violet_mid)
    mb.add_icosphere(0.11, 1, scale=(1, 1, 0.22), loc=(0, 0, 0.018), color=cyan_star)
    objs.append(mb.build_object(mat))

    # 6. ZotNexusBase + ZotNexusRings + ZotNexusOrb (Grand Centerpiece Sanctuary beyond D:1 Orrery!)
    mb = MeshBuilder("ZotNexusBase")
    # Stepped octagonal obsidian & electrum dais (flush floor landmark, walkable height <= 0.09m!)
    mb.add_cone(2.25, 2.15, 0.045, 8, loc=(0, 0, 0.022), color=obsidian)
    mb.add_torus(2.14, 0.055, 24, 6, loc=(0, 0, 0.048), color=electrum, flatten_z=0.55)
    mb.add_cone(1.55, 1.48, 0.036, 8, loc=(0, 0, 0.052), color=basalt_p)
    mb.add_torus(1.48, 0.040, 24, 6, loc=(0, 0, 0.072), color=violet_hi, flatten_z=0.55)
    for k in range(8):
        a = k / 8 * math.tau
        mb.add_box((0.92, 0.075, 0.026), (math.cos(a) * 1.05, math.sin(a) * 1.05, 0.068),
                   rot=(0, 0, a), color=gold_hi)
        # 8 corner miniature crystalline runes on outer rim
        mb.add_crystal((math.cos(a) * 2.04, math.sin(a) * 2.04, 0.04),
                       (math.cos(a) * 0.16, math.sin(a) * 0.16, 1.0), 0.34, 0.075, 6,
                       color=obsidian, tip_color=violet_hi if k % 2 == 0 else cyan_star)
    objs.append(mb.build_object(mat))

    mb = MeshBuilder("ZotNexusRings")
    # Giant hovering gimballed celestial eclipse rings (local pivot at 0,0,0 -> placed at y=1.65m!)
    mb.add_torus(1.18, 0.052, 32, 8, rot=(math.pi * 0.36, 0.15, 0), color=electrum)
    mb.add_torus(0.92, 0.042, 28, 8, rot=(-math.pi * 0.32, 0.42, 0.3), color=violet_hi)
    mb.add_torus(0.68, 0.032, 24, 6, rot=(math.pi * 0.5, 0.0, 0.7), color=gold_hi)
    for k in range(12):
        a = k / 12 * math.tau
        p = Euler((math.pi * 0.36, 0.15, 0)).to_matrix() @ Vector((math.cos(a) * 1.24, math.sin(a) * 1.24, 0.0))
        mb.add_icosphere(0.055, 1, loc=p, color=gold_hi if k % 2 == 0 else cyan_star)
    objs.append(mb.build_object(mat))

    mb = MeshBuilder("ZotNexusOrb")
    # Faceted radiant celestial core suspended inside the rings
    mb.add_icosphere(0.36, 2, loc=(0, 0, 0), color=violet_hi, noise=0.025)
    for k in range(6):
        a = k / 6 * math.tau
        mb.add_crystal((0, 0, 0), (math.cos(a), math.sin(a), 0.45 if k % 2 == 0 else -0.45),
                       0.58, 0.07, 4, color=gold_hi, tip_color=cyan_star)
    objs.append(mb.build_object(mat))

    # 7. BossHalo: Sculpted floating 8-point runic crown halo for Unique Bosses & High-Threat Elites
    mb = MeshBuilder("BossHalo")
    mb.add_torus(0.46, 0.026, 24, 6, loc=(0, 0, 0), color=electrum)
    mb.add_torus(0.36, 0.016, 20, 5, loc=(0, 0, 0.02), color=gold_hi)
    for k in range(8):
        a = k / 8 * math.tau
        ln = 0.24 if k % 2 == 0 else 0.14
        mb.add_crystal((math.cos(a) * 0.46, math.sin(a) * 0.46, 0.0),
                       (math.cos(a) * 0.45, math.sin(a) * 0.45, 0.88),
                       ln, 0.032, 4, color=electrum, tip_color=gold_hi)
    objs.append(mb.build_object(mat))
    return objs


def export_realms_beyond(out_path):
    clear_scene()
    mat = make_vc_material("BeyondRealmMat", roughness=0.55, metallic=0.18)
    build_zone6_war_forge(mat)
    build_zone7_frost_cathedral(mat)
    build_zone8_living_slime(mat)
    build_zone9_zot_sanctum(mat)
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format='GLB',
        export_yup=True,
        export_normals=True,
        export_attributes=True,
        export_materials='EXPORT',
    )
    print(f"EXPORTED_REALMS_BEYOND: {out_path} ({os.path.getsize(out_path)} bytes)")


# ==============================================================================
#  PART 2: MARGINALIA BEYOND (Zones 6-9 Animated Footstep Micro-Sculptures)
# ==============================================================================

def export_marginalia_beyond(out_path):
    clear_scene()
    mat = make_vc_material("BeyondMargMat", roughness=0.45, metallic=0.22)

    # Zone 6: AnvilSpark (forged angular ember shard)
    mb = MeshBuilder("AnvilSpark")
    mb.add_crystal((0, 0, -0.04), (0.1, 0.0, 1.0), 0.12, 0.032, 4, color=hex_col("ff6a18"), tip_color=hex_col("ffe37a"))
    mb.add_crystal((0, 0, -0.04), (-0.1, 0.0, -1.0), 0.07, 0.032, 4, color=hex_col("5e2414"), tip_color=hex_col("ff6a18"))
    mb.build_object(mat)

    # Zone 7: FrostBloom (6-petaled crystalline ice flower)
    mb = MeshBuilder("FrostBloom")
    for k in range(6):
        a = k / 6 * math.tau
        mb.add_crystal((0, 0, 0.02), (math.cos(a) * 0.88, math.sin(a) * 0.88, 0.42),
                       0.28, 0.055, 4, color=hex_col("62b6e6"), tip_color=hex_col("d9f6ff"))
    mb.add_icosphere(0.065, 1, loc=(0, 0, 0.06), color=hex_col("ffffff"))
    mb.build_object(mat)

    # Zone 8: AcidPearl (glistening luminous acid droplet + satellite bead)
    mb = MeshBuilder("AcidPearl")
    mb.add_icosphere(0.085, 2, scale=(1.0, 1.0, 1.25), loc=(0, 0, 0.09), color=hex_col("7ef23d"), noise=0.008)
    mb.add_icosphere(0.042, 1, loc=(0.07, 0.04, 0.16), color=hex_col("caff78"))
    mb.build_object(mat)

    # Zone 9: VoidPrism (gold-collared floating amethyst octahedron)
    mb = MeshBuilder("VoidPrism")
    mb.add_crystal((0, 0, 0.0), (0, 0, 1), 0.18, 0.085, 4, color=hex_col("8f4ef5"), tip_color=hex_col("70ecff"))
    mb.add_crystal((0, 0, 0.0), (0, 0, -1), 0.18, 0.085, 4, color=hex_col("341b66"), tip_color=hex_col("d9a34a"))
    mb.add_torus(0.125, 0.014, 14, 5, loc=(0, 0, 0.0), color=hex_col("f2c25e"))
    mb.build_object(mat)

    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format='GLB',
        export_yup=True,
        export_normals=True,
        export_attributes=True,
        export_materials='EXPORT',
    )
    print(f"EXPORTED_MARGINALIA_BEYOND: {out_path} ({os.path.getsize(out_path)} bytes)")


# ==============================================================================
#  PART 3: 8 BESPOKE HERO-TIER MONSTER MODELS (Blender 5.2 Sculpted Multi-Part)
#  Orientation: Facing Blender -Y (which exports to Godot +Z forward!). Grounded Z >= 0.
# ==============================================================================

def _export_single_monster(out_dir, filename, builder_fn):
    clear_scene()
    mat = make_vc_material(filename + "_Mat", roughness=0.46, metallic=0.22)
    builder_fn(mat)
    out_path = Path(out_dir) / filename
    out_path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=str(out_path),
        export_format='GLB',
        export_yup=True,
        export_normals=True,
        export_attributes=True,
        export_materials='EXPORT',
    )
    print(f"EXPORTED_MONSTER: {out_path.name} ({os.path.getsize(out_path)} bytes)")


def build_mon_orb_of_fire(mat):
    """火焰法球 (Orb of Fire / Zot Guardians): Molten core + 3 nested rune rings + solar darts."""
    mb = MeshBuilder("Core")
    mb.add_icosphere(0.42, 3, loc=(0, 0, 1.08), color=hex_col("ff4e12"), noise=0.045)
    mb.add_icosphere(0.32, 2, loc=(0, 0, 1.08), color=hex_col("ffcf48"), noise=0.02)
    # 8 radial solar flame spikes erupting from core
    for k in range(8):
        a = k / 8 * math.tau
        el = 0.35 if k % 2 == 0 else -0.35
        d = (math.cos(a) * math.cos(el), math.sin(a) * math.cos(el), math.sin(el))
        mb.add_crystal((d[0] * 0.34, d[1] * 0.34, 1.08 + d[2] * 0.34), d, 0.34, 0.08, 4,
                       color=hex_col("ff6c1a"), tip_color=hex_col("fff08a"))
    mb.build_object(mat)

    # Outer gimbal ring (child object named SpinRingA so Godot can counter-rotate it!)
    r1 = MeshBuilder("SpinRingA")
    r1.add_torus(0.68, 0.046, 28, 6, rot=(0.45, 0.25, 0), color=hex_col("2a1d28"))
    r1.add_torus(0.68, 0.026, 28, 5, rot=(0.45, 0.25, 0), color=hex_col("e6a63e"))
    for k in range(8):
        a = k / 8 * math.tau
        p = Euler((0.45, 0.25, 0)).to_matrix() @ Vector((math.cos(a) * 0.72, math.sin(a) * 0.72, 0.0))
        r1.add_crystal(p, p.normalized(), 0.22, 0.048, 4, color=hex_col("d99838"), tip_color=hex_col("ff6c1a"))
    o1 = r1.build_object(mat)
    o1.location = (0, 0, 1.08)

    # Inner gimbal ring (SpinRingB)
    r2 = MeshBuilder("SpinRingB")
    r2.add_torus(0.54, 0.036, 24, 6, rot=(-0.55, 0.65, 0.3), color=hex_col("ff8b2b"))
    for k in range(6):
        a = k / 6 * math.tau
        p = Euler((-0.55, 0.65, 0.3)).to_matrix() @ Vector((math.cos(a) * 0.56, math.sin(a) * 0.56, 0.0))
        r2.add_icosphere(0.055, 1, loc=p, color=hex_col("fff199"))
    o2 = r2.build_object(mat)
    o2.location = (0, 0, 1.08)


def build_mon_hydra(mat):
    """多头九头蛇 (Hydra): Armored scaled reptilian body + 5 independent fanged serpent heads!"""
    scale_dark = hex_col("1f422b")
    scale_mid = hex_col("326e3c")
    belly_gold = hex_col("968e4c")
    horn_bone = hex_col("d6c9a5")
    venom_glow = hex_col("92ff38")
    eye_red = hex_col("ff3c1f")

    mb = MeshBuilder("HydraBody")
    # Massive coiled lower reptile body + tail
    tail_pts = [(0.0, -0.10, 0.42), (0.18, 0.35, 0.30), (0.48, 0.68, 0.22),
                (0.25, 0.98, 0.16), (-0.28, 0.92, 0.12), (-0.64, 0.62, 0.09)]
    mb.add_tube(tail_pts, [0.46, 0.38, 0.28, 0.20, 0.13, 0.04], segs=9, color=scale_dark, end_color=scale_mid)
    # Armored chest torso & 4 clawed legs
    mb.add_icosphere(0.48, 2, scale=(1.15, 1.25, 0.85), loc=(0.0, -0.05, 0.50), color=scale_dark, noise=0.03)
    mb.add_icosphere(0.36, 2, scale=(0.95, 1.05, 0.60), loc=(0.0, -0.22, 0.36), color=belly_gold)
    for sx in (-1, 1):
        for sy, zleg in [(-0.34, 0.26), (0.28, 0.22)]:
            mb.add_tube([(sx * 0.40, sy, 0.42), (sx * 0.60, sy - 0.12, 0.24), (sx * 0.56, sy - 0.18, 0.05)],
                        [0.16, 0.12, 0.11], segs=6, color=scale_mid)
            for c in (-0.07, 0.0, 0.07):
                mb.add_crystal((sx * 0.56 + c, sy - 0.24, 0.04), (c * 1.5, -1.0, -0.15), 0.14, 0.025, 4, color=horn_bone)
    # Dorsal ridge spines
    for k in range(6):
        mb.add_crystal((0.0, -0.10 + k * 0.16, 0.72 - k * 0.06), (0.0, 0.35, 0.92), 0.22 - k * 0.02, 0.045, 4,
                       color=scale_dark, tip_color=horn_bone)

    # 5 Distinct Sinuous Serpentine Necks & Fanged Dragon Heads!
    neck_specs = [
        (-0.66, -0.42, 1.38, -0.45),
        (-0.34, -0.56, 1.72, -0.22),
        (0.00,  -0.64, 1.94,  0.00),
        (0.34,  -0.56, 1.72,  0.22),
        (0.66,  -0.42, 1.38,  0.45),
    ]
    for hx, hy, hz, yaw in neck_specs:
        sx = hx * 0.36
        pts = [
            (sx, -0.22, 0.64),
            (hx * 0.72, -0.12, 0.64 + (hz - 0.64) * 0.45),
            (hx * 1.05, hy * 0.55, 0.64 + (hz - 0.64) * 0.85),
            (hx, hy, hz),
        ]
        mb.add_tube(pts, [0.16, 0.13, 0.11, 0.10], segs=7, color=scale_dark, end_color=scale_mid)
        # Sculpted horned head + gaping upper/lower jaws + fangs + venom glow!
        fwd = Vector((math.sin(yaw), -math.cos(yaw), -0.18)).normalized()
        side = Vector((math.cos(yaw), math.sin(yaw), 0.0))
        hpos = Vector((hx, hy, hz))
        # Upper skull & snout
        mb.add_box((0.20, 0.34, 0.13), hpos + fwd * 0.14 + Vector((0, 0, 0.05)), rot=(-0.18, 0, yaw), color=scale_mid, bevel=0.025)
        # Lower jaw gaping open
        mb.add_box((0.16, 0.28, 0.07), hpos + fwd * 0.14 + Vector((0, 0, -0.09)), rot=(0.35, 0, yaw), color=belly_gold, bevel=0.015)
        # Glowing venom throat
        mb.add_icosphere(0.075, 1, loc=hpos + fwd * 0.12 + Vector((0, 0, -0.02)), color=venom_glow)
        # Twin upper fangs + swept horns + glowing eyes
        for sgn in (-1, 1):
            mb.add_crystal(hpos + fwd * 0.26 + side * (sgn * 0.06) + Vector((0, 0, 0.02)),
                           (0, 0, -1), 0.11, 0.018, 4, color=horn_bone)
            mb.add_crystal(hpos - fwd * 0.04 + side * (sgn * 0.08) + Vector((0, 0, 0.08)),
                           (-fwd.x * 0.7 + side.x * sgn * 0.5, -fwd.y * 0.7 + side.y * sgn * 0.5, 0.65),
                           0.24, 0.028, 4, color=scale_dark, tip_color=horn_bone)
            mb.add_icosphere(0.028, 1, loc=hpos + fwd * 0.12 + side * (sgn * 0.095) + Vector((0, 0, 0.08)), color=eye_red)
    mb.build_object(mat)


def build_mon_slime_royal(mat):
    """皇家果冻 / 史莱姆 (Royal Jelly / Slime): Multi-lobed acid jelly + floating crystal core & bronze crown!"""
    jelly_dark = hex_col("1b6e42")
    jelly_mid = hex_col("39c95f")
    jelly_glow = hex_col("a3ff4a")
    core_cyan = hex_col("5af5e8")
    crown_gold = hex_col("e6b145")

    mb = MeshBuilder("SlimeBody")
    # Wide undulating gelatinous dome + drooping pseudopod base skirt
    mb.add_icosphere(0.64, 3, scale=(1.12, 1.12, 0.88), loc=(0, 0, 0.56), color=jelly_mid, noise=0.075)
    for k in range(10):
        a = k / 10 * math.tau
        rad = 0.20 + 0.06 * (k % 2)
        mb.add_icosphere(rad, 2, scale=(1.3, 0.9, 0.55),
                         loc=(math.cos(a) * 0.58, math.sin(a) * 0.58, 0.12), color=jelly_dark, noise=0.02)
    # Rising translucent dome bubbles & reaching pseudopods
    for k in range(5):
        a = k / 5 * math.tau + 0.35
        mb.add_icosphere(0.18, 2, loc=(math.cos(a) * 0.44, math.sin(a) * 0.44, 0.78 + 0.14 * (k % 2)), color=jelly_glow, noise=0.02)
    for sx in (-1, 1):
        pts = [(sx * 0.42, -0.22, 0.48), (sx * 0.64, -0.54, 0.56), (sx * 0.52, -0.82, 0.42)]
        mb.add_tube(pts, [0.16, 0.11, 0.06], segs=6, color=jelly_mid, end_color=jelly_glow)
    # Glowing faceted nucleus crystal protruding at crest
    mb.add_crystal((0, -0.04, 0.76), (0.05, -0.10, 1.0), 0.52, 0.18, 6, color=core_cyan, tip_color=hex_col("e8ffff"))
    # Absorbed ancient royal crown resting tilted atop the slime!
    mb.add_torus(0.32, 0.042, 16, 6, loc=(0.0, 0.0, 1.16), rot=(0.14, -0.12, 0), color=crown_gold)
    for k in range(6):
        a = k / 6 * math.tau
        p = Euler((0.14, -0.12, 0)).to_matrix() @ Vector((math.cos(a) * 0.32, math.sin(a) * 0.32, 0.0))
        mb.add_crystal(p + Vector((0, 0, 1.16)), (0, 0, 1), 0.22, 0.042, 4, color=crown_gold, tip_color=hex_col("ffef99"))
    mb.build_object(mat)


def build_mon_demon_lord(mat):
    """大恶魔 / 炎魔 / 恶魔领主 (Balrug / Brimstone Fiend / Hell & Pan Lords): Towering winged magma demon."""
    obsidian = hex_col("4a323b")
    crimson = hex_col("94282e")
    magma = hex_col("ff621c")
    magma_hi = hex_col("ffd95e")
    bone_horn = hex_col("d9c4a5")
    steel = hex_col("626878")

    mb = MeshBuilder("DemonLord")
    # Muscular digitigrade legs
    for sx in (-1, 1):
        mb.add_tube([(sx * 0.28, 0.0, 0.92), (sx * 0.36, -0.12, 0.50), (sx * 0.32, 0.08, 0.22), (sx * 0.32, -0.14, 0.06)],
                    [0.20, 0.15, 0.12, 0.15], segs=7, color=obsidian, end_color=crimson)
        for c in (-0.07, 0.0, 0.07):
            mb.add_crystal((sx * 0.32 + c, -0.24, 0.04), (c, -1.0, -0.1), 0.16, 0.025, 4, color=bone_horn)
    # Broad armored V-torso with glowing magma chest fissures
    mb.add_cone(0.32, 0.52, 0.86, 8, loc=(0, 0, 1.32), color=obsidian)
    mb.add_icosphere(0.34, 2, scale=(1.15, 0.72, 0.92), loc=(0, -0.20, 1.48), color=crimson, noise=0.02)
    # Glowing molten furnace heart & rib fissures
    mb.add_crystal((0, -0.44, 1.42), (0, -0.2, 1.0), 0.34, 0.11, 5, color=magma, tip_color=magma_hi)
    for rz in (1.24, 1.38, 1.54):
        for sx in (-1, 1):
            mb.add_box((0.24, 0.06, 0.045), (sx * 0.24, -0.40, rz), rot=(0, sx * 0.3, 0), color=magma)
    # Spiked obsidian pauldrons & muscular arms
    for sx in (-1, 1):
        mb.add_icosphere(0.26, 2, loc=(sx * 0.62, 0.0, 1.68), color=obsidian, noise=0.02)
        for sp in range(3):
            mb.add_crystal((sx * 0.64, -0.05 + sp * 0.08, 1.82), (sx * 0.65, 0.0, 0.85), 0.28, 0.042, 4, color=bone_horn)
        mb.add_tube([(sx * 0.62, 0.0, 1.62), (sx * 0.78, -0.18, 1.24), (sx * 0.66, -0.46, 0.98)],
                    [0.16, 0.13, 0.12], segs=7, color=crimson, end_color=obsidian)
    # Serrated Hellblade in right hand (-X)
    mb.add_box((0.08, 0.12, 1.54), (-0.66, -0.62, 1.18), rot=(-0.45, 0.15, 0), color=steel, bevel=0.01)
    mb.add_box((0.04, 0.08, 1.42), (-0.66, -0.68, 1.22), rot=(-0.45, 0.15, 0), color=magma)
    mb.add_box((0.36, 0.10, 0.08), (-0.66, -0.42, 0.88), rot=(-0.45, 0.15, 0), color=bone_horn)
    # Horned skull head + glowing molten eyes
    mb.add_icosphere(0.24, 2, scale=(0.95, 1.15, 1.05), loc=(0, -0.08, 1.94), color=obsidian, noise=0.015)
    for sx in (-1, 1):
        mb.add_icosphere(0.045, 1, loc=(sx * 0.09, -0.30, 1.98), color=magma_hi)
        # Huge curved ram/demon horns
        hpts = [(sx * 0.14, -0.04, 2.08), (sx * 0.36, 0.06, 2.28), (sx * 0.56, -0.10, 2.48), (sx * 0.48, -0.28, 2.66)]
        mb.add_tube(hpts, [0.075, 0.060, 0.040, 0.012], segs=6, color=obsidian, end_color=bone_horn)
    # Sweeping jagged bat-bone wings (left & right!)
    for sx in (-1, 1):
        # Upper wing bone spar
        wpts = [(sx * 0.24, 0.22, 1.62), (sx * 0.72, 0.42, 2.08), (sx * 1.24, 0.26, 2.22), (sx * 1.42, -0.04, 1.88)]
        mb.add_tube(wpts, [0.07, 0.055, 0.042, 0.018], segs=5, color=obsidian, end_color=bone_horn)
        # 3 wing finger ribs + tattered crimson membranes
        for fidx, (fx, fy, fz) in enumerate([(0.88, 0.46, 1.38), (1.16, 0.38, 1.24), (1.32, 0.14, 1.36)]):
            mb.add_tube([(sx * 0.72, 0.42, 2.04), (sx * fx, fy, fz)], [0.036, 0.015], segs=5, color=obsidian)
            # Wing membrane web panel
            mx = sx * (0.48 + fidx * 0.28)
            mb.add_box((0.36, 0.025, 0.74), (mx, 0.38 - fidx * 0.06, 1.66 - fidx * 0.08),
                       rot=(0.15, sx * (-0.25 - fidx * 0.15), sx * 0.35), color=crimson)
    # Whipping spiked tail
    mb.add_tube([(0, 0.24, 0.90), (0.14, 0.68, 0.68), (-0.18, 0.98, 0.52), (-0.42, 0.86, 0.72)],
                [0.10, 0.075, 0.05, 0.02], segs=6, color=obsidian, end_color=magma)
    mb.build_object(mat)


def build_mon_ice_fiend(mat):
    """冰魔 / 寒霜恶魔 / 霜巨人 (Ice Fiend / Blizzard Demon): Glacial crystal crown & frost halberd."""
    ice_dark = hex_col("3a6287")
    ice_mid = hex_col("6ab8e6")
    ice_hi = hex_col("d9f8ff")
    cloak = hex_col("425b7d")

    mb = MeshBuilder("IceFiend")
    # Floating tattered frost-cloak lower robe
    mb.add_cone(0.56, 0.28, 1.05, 8, loc=(0, 0, 0.56), color=cloak)
    for k in range(8):
        a = k / 8 * math.tau
        mb.add_crystal((math.cos(a) * 0.48, math.sin(a) * 0.48, 0.34),
                       (math.cos(a) * 0.3, math.sin(a) * 0.3, -1.0), 0.32, 0.07, 4, color=ice_dark, tip_color=ice_hi)
    # Sculpted crystal-armored torso + blazing frost heart
    mb.add_cone(0.28, 0.46, 0.76, 6, loc=(0, 0, 1.38), color=ice_dark)
    mb.add_crystal((0, -0.34, 1.36), (0, -0.15, 1.0), 0.36, 0.12, 6, color=ice_mid, tip_color=ice_hi)
    # Towering glacial crystal shoulder mantle
    for sx in (-1, 1):
        for k in range(3):
            mb.add_crystal((sx * (0.44 + k * 0.10), 0.04 + k * 0.04, 1.64),
                           (sx * (0.45 + k * 0.25), 0.18, 0.92), 0.54 - k * 0.08, 0.085, 6, color=ice_mid, tip_color=ice_hi)
        mb.add_tube([(sx * 0.50, 0.0, 1.62), (sx * 0.66, -0.18, 1.26), (sx * 0.54, -0.44, 1.04)],
                    [0.13, 0.10, 0.085], segs=6, color=ice_dark, end_color=ice_mid)
    # Razor crystal halberd in right hand
    mb.add_cone(0.030, 0.030, 2.05, 6, loc=(-0.56, -0.50, 1.18), rot=(-0.22, 0.08, 0), color=hex_col("6a8ba8"))
    mb.add_crystal((-0.58, -0.68, 1.88), (-0.1, -0.25, 1.0), 0.58, 0.12, 4, color=ice_mid, tip_color=ice_hi)
    mb.add_crystal((-0.58, -0.64, 1.72), (-0.9, -0.3, 0.3), 0.42, 0.09, 4, color=ice_mid, tip_color=ice_hi)
    # Frost sovereign head + 5-spire ice crown
    mb.add_icosphere(0.21, 2, scale=(0.9, 1.05, 1.15), loc=(0, -0.06, 1.92), color=ice_dark)
    for sx in (-0.08, 0.08):
        mb.add_icosphere(0.042, 1, loc=(sx, -0.25, 1.95), color=ice_hi)
    for k in range(5):
        a = (k - 2) * 0.42
        mb.add_crystal((math.sin(a) * 0.18, -0.06 + math.cos(a) * 0.08, 2.06),
                       (math.sin(a) * 0.35, 0.12, 1.0), 0.46 if k == 2 else 0.32, 0.048, 6,
                       color=ice_mid, tip_color=ice_hi)
    mb.build_object(mat)


def build_mon_watcher_eye(mat):
    """漂浮魔眼 / 闪耀之眼 (Floating Eye / Shining Eye): Arcane orb eye + iris + 6 trailing tentacles."""
    sclera = hex_col("d6d8e8")
    iris_col = hex_col("42c9ff")
    pupil = hex_col("120820")
    lid_purple = hex_col("5a2e7a")
    gold_ring = hex_col("e0a943")

    mb = MeshBuilder("WatcherEye")
    # Main floating eyeball sphere
    mb.add_icosphere(0.46, 3, loc=(0, 0, 1.18), color=sclera)
    # Ornate organic hooded eyelid carapace wrapping top/back
    mb.add_icosphere(0.50, 2, scale=(1.04, 0.92, 1.02), loc=(0, 0.10, 1.22), color=lid_purple, noise=0.03)
    # Glowing crystalline iris + vertical abyssal slit pupil facing -Y (Godot +Z!)
    mb.add_cone(0.28, 0.24, 0.08, 16, loc=(0, -0.42, 1.18), rot=(math.pi * 0.5, 0, 0), color=iris_col)
    mb.add_box((0.075, 0.06, 0.34), (0, -0.47, 1.18), color=pupil)
    mb.add_torus(0.30, 0.036, 18, 6, loc=(0, -0.40, 1.18), rot=(math.pi * 0.5, 0, 0), color=gold_ring)
    # 6 curling eldritch tentacles trailing downward
    for k in range(6):
        a = k / 6 * math.tau + 0.3
        cx, cy = math.cos(a), math.sin(a)
        pts = [
            (cx * 0.34, cy * 0.34, 0.86),
            (cx * 0.52, cy * 0.52, 0.58),
            (cx * 0.38, cy * 0.38 - 0.10, 0.32),
            (cx * 0.56, cy * 0.56 - 0.06, 0.12),
        ]
        mb.add_tube(pts, [0.095, 0.068, 0.044, 0.016], segs=6, color=lid_purple, end_color=iris_col)
    mb.build_object(mat)

    # Orbiting arcane glyph ring
    ring = MeshBuilder("SpinRingA")
    ring.add_torus(0.68, 0.028, 24, 6, rot=(0.25, 0.0, 0.0), color=gold_ring)
    for k in range(6):
        a = k / 6 * math.tau
        ring.add_crystal((math.cos(a) * 0.70, math.sin(a) * 0.70, 0.0),
                         (math.cos(a), math.sin(a), 0.2), 0.16, 0.038, 4, color=gold_ring, tip_color=iris_col)
    ro = ring.build_object(mat)
    ro.location = (0, 0, 1.18)


def build_mon_lich_king(mat):
    """古代巫妖 / 巫妖王 (Ancient Lich / Dread Lich): Levitating skeletal sovereign + orbiting soul skulls."""
    robe = hex_col("3c3257")
    trim = hex_col("e0b252")
    bone = hex_col("e6dcc5")
    soul = hex_col("60fff0")
    violet = hex_col("ad62ff")

    mb = MeshBuilder("LichBody")
    # Floating tattered cathedral mantle skirt
    mb.add_cone(0.54, 0.24, 1.18, 8, loc=(0, 0, 0.74), color=robe)
    mb.add_torus(0.46, 0.036, 16, 5, loc=(0, 0, 0.34), color=trim)
    # Ribcage + gilded necromantic breastplate & tall Gothic collar
    mb.add_cone(0.24, 0.38, 0.64, 8, loc=(0, 0, 1.46), color=robe)
    mb.add_box((0.26, 0.16, 0.44), (0, -0.22, 1.48), color=trim, bevel=0.02)
    mb.add_icosphere(0.11, 1, loc=(0, -0.32, 1.50), color=soul)
    # High flaring obsidian-gold collar behind skull
    mb.add_arch_ribbon((0, 0.14, 1.66), 0.38, 0.42, 0.12, 0.10, segs=10, color=robe, pointed=0.35)
    mb.add_arch_ribbon((0, 0.09, 1.66), 0.34, 0.38, 0.05, 0.04, segs=10, color=trim, pointed=0.35)
    # Skeletal arms + crescent necrotic staff
    for sx in (-1, 1):
        mb.add_box((0.24, 0.24, 0.14), (sx * 0.44, 0.0, 1.72), rot=(0, sx * 0.25, 0), color=trim, bevel=0.015)
        mb.add_tube([(sx * 0.44, 0.0, 1.68), (sx * 0.58, -0.22, 1.36), (sx * 0.44, -0.46, 1.24)],
                    [0.09, 0.07, 0.055], segs=6, color=robe, end_color=bone)
    # Crescent Necrotic Scepter in right hand
    mb.add_cone(0.026, 0.026, 1.98, 6, loc=(-0.46, -0.50, 1.26), rot=(-0.15, 0, 0), color=trim)
    mb.add_torus(0.20, 0.032, 16, 6, loc=(-0.46, -0.64, 2.22), rot=(math.pi * 0.5, 0, 0), color=trim)
    mb.add_icosphere(0.11, 2, loc=(-0.46, -0.64, 2.22), color=soul)
    # Horned Lich Skull + blazing cyan eyes + iron-gold crown
    mb.add_icosphere(0.20, 2, scale=(0.88, 1.0, 1.15), loc=(0, -0.06, 1.96), color=bone)
    mb.add_box((0.14, 0.14, 0.12), (0, -0.14, 1.80), color=bone, bevel=0.01)
    for sx in (-0.075, 0.075):
        mb.add_icosphere(0.044, 1, loc=(sx, -0.24, 1.98), color=soul)
    for k in range(5):
        a = (k - 2) * 0.45
        mb.add_crystal((math.sin(a) * 0.17, -0.06, 2.12), (math.sin(a) * 0.3, 0.1, 1.0),
                       0.36 if k == 2 else 0.24, 0.038, 4, color=trim, tip_color=violet)
    mb.build_object(mat)

    # Twin orbiting spectral soul-skulls (SpinRingA -> Godot slowly orbits them!)
    orbs = MeshBuilder("SpinRingA")
    for sx in (-1, 1):
        orbs.add_icosphere(0.14, 2, loc=(sx * 0.72, -0.10, 0.0), color=bone)
        orbs.add_icosphere(0.035, 1, loc=(sx * 0.72 - 0.04, -0.23, 0.02), color=soul)
        orbs.add_icosphere(0.035, 1, loc=(sx * 0.72 + 0.04, -0.23, 0.02), color=soul)
        orbs.add_crystal((sx * 0.72, 0.0, 0.12), (0, 0, 1), 0.18, 0.05, 4, color=violet, tip_color=soul)
    oo = orbs.build_object(mat)
    oo.location = (0, 0, 1.78)


def build_mon_abyss_star(mat):
    """深渊星魔 / 虚空畸变体 (Wretched Star / Starcursed Mass / Tentacled Monstrosity)."""
    void_dark = hex_col("3c2861")
    flesh_mag = hex_col("9e34a3")
    neon_pink = hex_col("fa6eff")
    void_cyan = hex_col("6ef0ff")

    mb = MeshBuilder("AbyssStar")
    mb.add_icosphere(0.46, 2, loc=(0, 0, 1.06), color=void_dark, noise=0.08)
    mb.add_icosphere(0.32, 2, loc=(0, -0.24, 1.06), color=neon_pink)
    mb.add_icosphere(0.18, 1, loc=(0, -0.44, 1.06), color=void_cyan)
    # 6 writhing tapered abyssal tentacles + sharp void crystal spines
    for k in range(6):
        a = k / 6 * math.tau
        cx, cy = math.cos(a), math.sin(a)
        pts = [
            (cx * 0.36, cy * 0.36, 1.04),
            (cx * 0.68, cy * 0.68, 0.88 + 0.24 * math.sin(k * 1.9)),
            (cx * 0.88, cy * 0.88 - 0.18, 0.56 + 0.28 * math.cos(k * 1.7)),
            (cx * 0.72, cy * 0.72 - 0.30, 0.18 + 0.16 * (k % 2)),
        ]
        mb.add_tube(pts, [0.13, 0.09, 0.055, 0.018], segs=6, color=void_dark, end_color=flesh_mag)
        mb.add_crystal((cx * 0.36, cy * 0.36, 1.24), (cx * 0.7, cy * 0.7, 0.75),
                       0.52, 0.08, 4, color=void_dark, tip_color=neon_pink if k % 2 == 0 else void_cyan)
    mb.build_object(mat)

    ring = MeshBuilder("SpinRingA")
    for k in range(5):
        a = k / 5 * math.tau
        ring.add_crystal((math.cos(a) * 0.74, math.sin(a) * 0.74, 0.0),
                         (0, 0, 1), 0.26, 0.05, 4, color=flesh_mag, tip_color=void_cyan)
    ro = ring.build_object(mat)
    ro.location = (0, 0, 1.12)


# ==============================================================================
#  PART 4: BLENDER 5.2 CYCLES AgX VERTICAL-SLICE REFERENCE RENDER (Zot:5)
#  Builds exact 1:1 miniature 7x7 Zot Sanctum room matching Godot camera & scale!
# ==============================================================================

def render_zot_cycles_reference(realms_glb, monsters_dir, out_png):
    clear_scene()
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.cycles.samples = 48
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.view_settings.view_transform = 'AgX'
    scene.view_settings.look = 'AgX - Punchy'
    scene.view_settings.exposure = 0.05

    # Controlled dark cosmic obsidian world (ZERO white light-box wash!)
    world = bpy.data.worlds.new("ZotWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.045, 0.052, 0.092, 1.0)
    bg.inputs["Strength"].default_value = 0.95

    # Import our newly built realms_beyond.glb objects as templates
    bpy.ops.import_scene.gltf(filepath=str(realms_glb))
    templates = {o.name: o for o in bpy.data.objects if o.type == 'MESH'}
    for o in templates.values():
        o.hide_render = True
        o.hide_viewport = True

    def place_copy(name, loc, rot_z=0.0, scale=1.0):
        src = templates[name]
        dup = src.copy()
        dup.data = src.data
        dup.hide_render = False
        dup.hide_viewport = False
        dup.location = loc
        dup.rotation_euler = (0.0, 0.0, rot_z)
        dup.scale = (scale, scale, scale)
        bpy.context.collection.objects.link(dup)
        return dup

    # Floor slab (7x7 tiles, TILE=1.8m, dark textured obsidian stone matching moon_stone district==9)
    TILE = 1.8
    floor_mat = bpy.data.materials.new("ZotFloorRef")
    floor_mat.use_nodes = True
    fnt = floor_mat.node_tree
    bsdf = fnt.nodes.get("Principled BSDF")
    tex_coord = fnt.nodes.new("ShaderNodeTexCoord")
    noise = fnt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 6.5
    noise.inputs["Detail"].default_value = 6.0
    ramp = fnt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0.075, 0.072, 0.125, 1.0)
    ramp.color_ramp.elements[1].color = (0.165, 0.155, 0.240, 1.0)
    fnt.links.new(tex_coord.outputs["Object"], noise.inputs["Vector"])
    fnt.links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    fnt.links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.44
    bsdf.inputs["Metallic"].default_value = 0.06
    bpy.ops.mesh.primitive_plane_add(size=TILE * 7.2, location=(0, 0, 0))
    fl = bpy.context.active_object
    fl.data.materials.append(floor_mat)

    wall_mat = bpy.data.materials.new("ZotWallRef")
    wall_mat.use_nodes = True
    wbsdf = wall_mat.node_tree.nodes.get("Principled BSDF")
    wbsdf.inputs["Base Color"].default_value = (0.115, 0.105, 0.175, 1.0)
    wbsdf.inputs["Roughness"].default_value = 0.58

    # Back wall row (Y = +3*TILE in Blender = Godot -Z behind the hall!)
    for ix in range(-3, 4):
        wx, wy = ix * TILE, 3.0 * TILE
        bpy.ops.mesh.primitive_cube_add(size=1.0, location=(wx, wy, 0.94), scale=(TILE, TILE, 1.88))
        w = bpy.context.active_object
        w.data.materials.append(wall_mat)
        if ix in (-2, 0, 2):
            place_copy("ZotObelisk", (wx, wy, 0.0), 0.0)
            place_copy("ZotSpinnerA", (wx, wy - 1.15, 1.02), 0.0)
            place_copy("ZotSpinnerB", (wx, wy - 1.18, 1.02), 0.0)
        elif ix in (-1, 1):
            place_copy("AstralArch", (wx, wy, 0.0), 0.0)
            place_copy("VoidCrystals", (wx, wy - 1.32, 0.0), 0.0)
    # Left & Right side walls
    for iy in range(-2, 3):
        for sx, rz in [(-3, -math.pi * 0.5), (3, math.pi * 0.5)]:
            wx, wy = sx * TILE, iy * TILE
            bpy.ops.mesh.primitive_cube_add(size=1.0, location=(wx, wy, 0.94), scale=(TILE, TILE, 1.88))
            w = bpy.context.active_object
            w.data.materials.append(wall_mat)
            if iy in (-1, 1):
                place_copy("ZotObelisk", (wx, wy, 0.0), rz)
            elif iy == 0:
                place_copy("AstralArch", (wx, wy, 0.0), rz)

    # Floor astral inlays + Grand ZotNexus centerpiece!
    place_copy("ZotNexusBase", (0.0, 0.0, 0.0), 0.0)
    place_copy("ZotNexusRings", (0.0, 0.0, 1.72), 0.0)
    place_copy("ZotNexusOrb", (0.0, 0.0, 1.72), 0.0)
    for (ax, ay) in [(-2 * TILE, -TILE), (2 * TILE, -TILE), (-2 * TILE, TILE), (2 * TILE, TILE)]:
        place_copy("AstralInlay", (ax, ay, 0.0), 0.0)

    # Import & place our flagship monsters around the Zot Nexus!
    monster_placements = [
        ("mon_orb_of_fire.glb", (-1.8, 1.2, 0.0), 0.35, 0.95),
        ("mon_lich_king.glb",   ( 1.9, 1.3, 0.0), -0.35, 0.95),
        ("mon_demon_lord.glb",  (-2.5, -0.8, 0.0), 0.65, 0.92),
        ("mon_ice_fiend.glb",   ( 2.4, -0.7, 0.0), -0.65, 0.92),
    ]
    for fn, loc, rz, sc in monster_placements:
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=str(Path(monsters_dir) / fn))
        added = [o for o in bpy.data.objects if o not in before]
        parent = bpy.data.objects.new(fn + "_Root", None)
        bpy.context.collection.objects.link(parent)
        parent.location = loc
        parent.rotation_euler = (0, 0, rz)
        parent.scale = (sc, sc, sc)
        for o in added:
            if o.parent is None:
                o.parent = parent

    # Controlled dark-fantasy lighting (matches Godot RoseWindow directional + Nexus core fill + warm explorer fill)
    sun_data = bpy.data.lights.new("MoonSun", type='SUN')
    sun_data.energy = 2.05
    sun_data.color = (0.76, 0.72, 1.0)
    sun_data.angle = math.radians(8.0)
    sun = bpy.data.objects.new("MoonSun", sun_data)
    sun.rotation_euler = Euler((math.radians(51), math.radians(-22), math.radians(-32)), 'XYZ')
    bpy.context.collection.objects.link(sun)

    core_data = bpy.data.lights.new("NexusLight", type='POINT')
    core_data.energy = 240.0
    core_data.color = (0.80, 0.52, 1.0)
    core_data.shadow_soft_size = 0.55
    core = bpy.data.objects.new("NexusLight", core_data)
    core.location = (0.0, 0.0, 1.95)
    bpy.context.collection.objects.link(core)

    warm_data = bpy.data.lights.new("HeroKey", type='POINT')
    warm_data.energy = 210.0
    warm_data.color = (1.0, 0.84, 0.62)
    warm_data.shadow_soft_size = 0.75
    warm = bpy.data.objects.new("HeroKey", warm_data)
    warm.location = (0.0, -3.4, 2.5)
    bpy.context.collection.objects.link(warm)

    # Oblique 3/4 gameplay camera matching Godot cam_preset 0 (looking from -Y toward +Y!)
    cam_data = bpy.data.cameras.new("SliceCam")
    cam_data.lens_unit = 'FOV'
    cam_data.angle = math.radians(42.0)
    cam = bpy.data.objects.new("SliceCam", cam_data)
    cam.location = (0.0, -7.8, 6.9)
    direction = Vector((0.0, 0.8, 0.9)) - cam.location
    cam.rotation_euler = direction.to_track_quat('-Z', 'Y').to_euler()
    bpy.context.collection.objects.link(cam)
    scene.camera = cam

    scene.render.filepath = str(out_png)
    bpy.ops.render.render(write_still=True)
    print(f"RENDERED_ZOT_REF: {out_png}")


def main():
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    ap = argparse.ArgumentParser()
    ap.add_argument("--assets-root", required=True)
    ap.add_argument("--render-ref", default="")
    args = ap.parse_args(argv)

    root = Path(args.assets_root)
    realms_out = root / "realms_beyond.glb"
    marg_out = root / "marginalia_beyond.glb"
    mon_dir = root / "monsters"

    export_realms_beyond(realms_out)
    export_marginalia_beyond(marg_out)

    _export_single_monster(mon_dir, "mon_orb_of_fire.glb", build_mon_orb_of_fire)
    _export_single_monster(mon_dir, "mon_hydra.glb", build_mon_hydra)
    _export_single_monster(mon_dir, "mon_slime_royal.glb", build_mon_slime_royal)
    _export_single_monster(mon_dir, "mon_demon_lord.glb", build_mon_demon_lord)
    _export_single_monster(mon_dir, "mon_ice_fiend.glb", build_mon_ice_fiend)
    _export_single_monster(mon_dir, "mon_watcher_eye.glb", build_mon_watcher_eye)
    _export_single_monster(mon_dir, "mon_lich_king.glb", build_mon_lich_king)
    _export_single_monster(mon_dir, "mon_abyss_star.glb", build_mon_abyss_star)

    if args.render_ref:
        render_zot_cycles_reference(realms_out, mon_dir, args.render_ref)


if __name__ == "__main__":
    main()
