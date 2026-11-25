"""
Procedural generator for 6 clean, UV-mapped Gojo 3D VFX Wavefront .obj meshes
and a 3x2 shaded + wireframe preview contact sheet.

Usage:
    python generate_meshes.py
"""

from __future__ import annotations

import math
from pathlib import Path
from typing import Callable, List, Sequence, Tuple

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from mpl_toolkits.mplot3d.art3d import Poly3DCollection
import numpy as np

ROOT_DIR = Path(__file__).resolve().parent
MESH_DIR = ROOT_DIR / "meshes"
PREVIEW_PATH = ROOT_DIR / "preview_meshes_sheet.png"

Vec3 = Tuple[float, float, float]
Vec2 = Tuple[float, float]
Face3 = Tuple[Tuple[int, int, int], Tuple[int, int, int], Tuple[int, int, int]]


def _norm3(v: np.ndarray) -> np.ndarray:
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    safe_n = np.where(n > 1e-8, n, 1.0)
    return np.where(n > 1e-8, v / safe_n, np.array([0.0, 1.0, 0.0], dtype=np.float64))


def _clamp01(x: float) -> float:
    return max(0.0, min(1.0, x))


def write_obj(
    out_path: Path,
    object_name: str,
    vertices: np.ndarray,
    uvs: np.ndarray,
    normals: np.ndarray,
    faces: Sequence[Tuple[int, int, int]],
    face_uvs: Sequence[Tuple[int, int, int]] | None = None,
    face_normals: Sequence[Tuple[int, int, int]] | None = None,
) -> None:
    """Write a Wavefront .obj with explicit 1-based v/vt/vn indices."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    uv_faces = face_uvs if face_uvs is not None else faces
    vn_faces = face_normals if face_normals is not None else faces

    lines: List[str] = [
        f"# Anime Multiverse Squad - Gojo VFX Mesh: {object_name}",
        f"# Vertices: {len(vertices)}, Triangles: {len(faces)}",
        f"o {object_name}",
    ]
    for vx, vy, vz in vertices:
        lines.append(f"v {vx:.6f} {vy:.6f} {vz:.6f}")
    for u, v in uvs:
        lines.append(f"vt {_clamp01(float(u)):.6f} {_clamp01(float(v)):.6f}")
    for nx, ny, nz in normals:
        lines.append(f"vn {nx:.6f} {ny:.6f} {nz:.6f}")

    for (vi0, vi1, vi2), (ti0, ti1, ti2), (ni0, ni1, ni2) in zip(faces, uv_faces, vn_faces):
        lines.append(
            f"f {vi0 + 1}/{ti0 + 1}/{ni0 + 1} "
            f"{vi1 + 1}/{ti1 + 1}/{ni1 + 1} "
            f"{vi2 + 1}/{ti2 + 1}/{ni2 + 1}"
        )

    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def compute_smooth_normals(vertices: np.ndarray, faces: Sequence[Tuple[int, int, int]]) -> np.ndarray:
    """Area-weighted smooth vertex normals from triangle winding."""
    acc = np.zeros_like(vertices, dtype=np.float64)
    for i0, i1, i2 in faces:
        p0, p1, p2 = vertices[i0], vertices[i1], vertices[i2]
        fn = np.cross(p1 - p0, p2 - p0)
        acc[i0] += fn
        acc[i1] += fn
        acc[i2] += fn
    return _norm3(acc)


def build_shock_ring() -> Tuple[np.ndarray, np.ndarray, np.ndarray, List[Tuple[int, int, int]], List[Tuple[int, int, int]], List[Tuple[int, int, int]]]:
    """
    1. Mesh_ShockRing.obj
    Thin beveled hollow circular shockwave ring:
    inner radius 0.62, outer radius 1.00, thickness 0.06,
    circumferential UV (U around ring 0..1, V inner-to-outer 0..1).
    """
    n_az = 48
    r_in, r_out, half_h = 0.62, 1.00, 0.03
    # 6-point closed chamfered annulus cross-section (clockwise in r-y gives CCW outer/top normals when swept +theta)
    profile = [
        (r_in, 0.0, 0.0),
        (r_in + 0.03, half_h, (0.65 - r_in) / (r_out - r_in)),
        (r_out - 0.03, half_h, (0.97 - r_in) / (r_out - r_in)),
        (r_out, 0.0, 1.0),
        (r_out - 0.03, -half_h, (0.97 - r_in) / (r_out - r_in)),
        (r_in + 0.03, -half_h, (0.65 - r_in) / (r_out - r_in)),
    ]
    n_prof = len(profile)

    verts: List[Vec3] = []
    uvs: List[Vec2] = []
    # Duplicate seam ring at i = n_az so U spans clean 0..1 without wrapping backward
    for i in range(n_az + 1):
        u = i / n_az
        theta = u * 2.0 * math.pi
        ct, st = math.cos(theta), math.sin(theta)
        for r, y, v_coord in profile:
            verts.append((r * ct, y, r * st))
            uvs.append((u, v_coord))

    vert_arr = np.asarray(verts, dtype=np.float64)
    uv_arr = np.asarray(uvs, dtype=np.float64)

    faces: List[Tuple[int, int, int]] = []
    for i in range(n_az):
        ring_a = i * n_prof
        ring_b = (i + 1) * n_prof
        for j in range(n_prof):
            jn = (j + 1) % n_prof
            a0 = ring_a + j
            a1 = ring_a + jn
            b0 = ring_b + j
            b1 = ring_b + jn
            # theta increases from +X toward +Z; (a0 -> b0 = +Z) x (a0 -> a1 = +X) = +Y outward
            faces.append((a0, b0, b1))
            faces.append((a0, b1, a1))

    # Weld normals across azimuthal seam (i=0 and i=n_az share exact 3D points)
    norms = compute_smooth_normals(vert_arr, faces)
    for j in range(n_prof):
        merged = _norm3(norms[j] + norms[n_az * n_prof + j])
        norms[j] = merged
        norms[n_az * n_prof + j] = merged

    return vert_arr, uv_arr, norms, faces, faces, faces


def build_wind_cone() -> Tuple[np.ndarray, np.ndarray, np.ndarray, List[Tuple[int, int, int]], List[Tuple[int, int, int]], List[Tuple[int, int, int]]]:
    """
    2. Mesh_WindCone.obj
    Watertight double-walled open-ended aerodynamic Mach shockwave cone:
    front open radius 0.32 at z = -1.6, flared rear open radius 1.00 at z = 0.0 (length 1.6 along -Z),
    cylindrical UV (U around circumference 0..1, V front-to-back 0..1) and split outer/inner/rim crease normals.
    """
    n_az = 40
    n_ax = 7
    wall = 0.024

    verts: List[Vec3] = []
    uvs: List[Vec2] = []
    n_rings_per_wall = n_ax + 1
    stride = n_rings_per_wall * 2  # outer [0..n_ax] + inner [n_ax+1 .. 2*n_ax+1]

    for i in range(n_az + 1):
        u = i / n_az
        theta = u * 2.0 * math.pi
        ct, st = math.cos(theta), math.sin(theta)
        # Outer wall: front -> rear
        for k in range(n_rings_per_wall):
            t = k / n_ax
            z = -1.6 + 1.6 * t
            r = 0.32 + (1.00 - 0.32) * (t ** 0.72)
            verts.append((r * ct, r * st, z))
            uvs.append((u, t))
        # Inner wall: front -> rear
        for k in range(n_rings_per_wall):
            t = k / n_ax
            z = -1.6 + 1.6 * t
            r = max(0.06, 0.32 + (1.00 - 0.32) * (t ** 0.72) - wall)
            verts.append((r * ct, r * st, z))
            uvs.append((u, t))

    vert_arr = np.asarray(verts, dtype=np.float64)
    uv_arr = np.asarray(uvs, dtype=np.float64)

    outer_faces: List[Tuple[int, int, int]] = []
    inner_faces: List[Tuple[int, int, int]] = []
    front_cap_faces: List[Tuple[int, int, int]] = []
    rear_cap_faces: List[Tuple[int, int, int]] = []

    for i in range(n_az):
        a = i * stride
        b = (i + 1) * stride
        for k in range(n_ax):
            # Outer shell (+R normal)
            oa0, oa1 = a + k, a + k + 1
            ob0, ob1 = b + k, b + k + 1
            outer_faces.append((oa0, ob0, ob1))
            outer_faces.append((oa0, ob1, oa1))
            # Inner shell (-R normal)
            ia0, ia1 = a + n_rings_per_wall + k, a + n_rings_per_wall + k + 1
            ib0, ib1 = b + n_rings_per_wall + k, b + n_rings_per_wall + k + 1
            inner_faces.append((ia0, ib1, ib0))
            inner_faces.append((ia0, ia1, ib1))

        # Front open rim cap (k = 0, normal -Z)
        fa_out, fb_out = a, b
        fa_in, fb_in = a + n_rings_per_wall, b + n_rings_per_wall
        front_cap_faces.append((fa_out, fa_in, fb_in))
        front_cap_faces.append((fa_out, fb_in, fb_out))

        # Rear open rim cap (k = n_ax, normal +Z)
        ra_out, rb_out = a + n_ax, b + n_ax
        ra_in, rb_in = a + n_rings_per_wall + n_ax, b + n_rings_per_wall + n_ax
        rear_cap_faces.append((ra_out, rb_out, rb_in))
        rear_cap_faces.append((ra_out, rb_in, ra_in))

    norms_outer = compute_smooth_normals(vert_arr, outer_faces)
    norms_inner = compute_smooth_normals(vert_arr, inner_faces)
    for j in range(stride):
        mo = _norm3(norms_outer[j] + norms_outer[n_az * stride + j])
        norms_outer[j] = mo
        norms_outer[n_az * stride + j] = mo
        mi = _norm3(norms_inner[j] + norms_inner[n_az * stride + j])
        norms_inner[j] = mi
        norms_inner[n_az * stride + j] = mi

    n_v = len(vert_arr)
    cap_norms = np.array([[0.0, 0.0, -1.0], [0.0, 0.0, 1.0]], dtype=np.float64)
    all_norms = np.vstack([norms_outer, norms_inner, cap_norms])

    all_faces: List[Tuple[int, int, int]] = []
    face_norm_indices: List[Tuple[int, int, int]] = []
    for f in outer_faces:
        all_faces.append(f)
        face_norm_indices.append(f)
    for f in inner_faces:
        all_faces.append(f)
        face_norm_indices.append((n_v + f[0], n_v + f[1], n_v + f[2]))
    front_ni = 2 * n_v
    rear_ni = 2 * n_v + 1
    for f in front_cap_faces:
        all_faces.append(f)
        face_norm_indices.append((front_ni, front_ni, front_ni))
    for f in rear_cap_faces:
        all_faces.append(f)
        face_norm_indices.append((rear_ni, rear_ni, rear_ni))

    return vert_arr, uv_arr, all_norms, all_faces, all_faces, face_norm_indices


def build_uv_sphere_mesh(
    n_lon: int,
    n_lat: int,
    radius_fn: Callable[[float, float], float] | None = None,
    invert: bool = False,
) -> Tuple[np.ndarray, np.ndarray, np.ndarray, List[Tuple[int, int, int]], List[Tuple[int, int, int]], List[Tuple[int, int, int]]]:
    """Build a seam-clean subdivided UV sphere with optional displacement or inverted winding."""
    verts: List[Vec3] = []
    uvs: List[Vec2] = []

    for j in range(n_lat + 1):
        v_frac = j / n_lat  # 0 south pole -> 1 north pole (or vice versa)
        phi = (1.0 - v_frac) * math.pi  # pi at bottom -> 0 at top
        sp, cp = math.sin(phi), math.cos(phi)
        for i in range(n_lon + 1):
            u_frac = i / n_lon
            theta = u_frac * 2.0 * math.pi
            r = radius_fn(theta, phi) if radius_fn is not None else 1.0
            x = r * sp * math.cos(theta)
            y = r * cp
            z = r * sp * math.sin(theta)
            verts.append((x, y, z))
            uvs.append((u_frac, v_frac))

    vert_arr = np.asarray(verts, dtype=np.float64)
    uv_arr = np.asarray(uvs, dtype=np.float64)
    stride = n_lon + 1
    faces: List[Tuple[int, int, int]] = []

    for j in range(n_lat):
        for i in range(n_lon):
            i0 = j * stride + i
            i1 = i0 + 1
            i2 = (j + 1) * stride + i
            i3 = i2 + 1

            # i0 -> i2 moves +Y (bottom to top), i0 -> i1 moves +Z at theta=0; (+Y) x (+Z) = +X outward!
            if j > 0:
                tri1 = (i0, i3, i1)
                faces.append((tri1[0], tri1[2], tri1[1]) if invert else tri1)
            if j < n_lat - 1:
                tri2 = (i0, i2, i3)
                faces.append((tri2[0], tri2[2], tri2[1]) if invert else tri2)

    norms = compute_smooth_normals(vert_arr, faces)
    # Weld azimuthal seam normals & pole normals
    for j in range(n_lat + 1):
        a = j * stride
        b = j * stride + n_lon
        merged = _norm3(norms[a] + norms[b])
        norms[a] = merged
        norms[b] = merged
    # Enforce pure radial direction on poles
    pole_sign = -1.0 if invert else 1.0
    for i in range(stride):
        norms[i] = np.array([0.0, -pole_sign, 0.0], dtype=np.float64)
        norms[n_lat * stride + i] = np.array([0.0, pole_sign, 0.0], dtype=np.float64)

    return vert_arr, uv_arr, norms, faces, faces, faces


def build_swirl_sphere() -> Tuple[np.ndarray, np.ndarray, np.ndarray, List[Tuple[int, int, int]], List[Tuple[int, int, int]], List[Tuple[int, int, int]]]:
    """
    3. Mesh_SwirlSphere.obj
    Sculpted churning 3-lobe helical sinusoidal displaced energy sphere (amp = 0.085),
    subdivided 36x22 UV sphere (~1,512 tris).
    """
    def disp(theta: float, phi: float) -> float:
        pole_env = math.sin(phi) ** 1.25
        primary = math.sin(3.0 * theta + 4.0 * phi)
        secondary = 0.25 * math.cos(6.0 * theta - 3.0 * phi)
        return 1.0 + 0.085 * pole_env * (primary + secondary) / 1.25

    return build_uv_sphere_mesh(36, 22, radius_fn=disp, invert=False)


def build_domain_sphere_inverted() -> Tuple[np.ndarray, np.ndarray, np.ndarray, List[Tuple[int, int, int]], List[Tuple[int, int, int]], List[Tuple[int, int, int]]]:
    """
    4. Mesh_DomainSphere_Inverted.obj
    High-segment (48x32) sphere with INVERTED triangle winding & inward-facing vertex normals (-N).
    """
    vert_arr, uv_arr, norms, faces, f_uvs, f_norms = build_uv_sphere_mesh(48, 32, radius_fn=None, invert=True)
    # Exact analytical inward normals (-position) ensure completely artifact-free skybox/cosmos interior
    inward_norms = -_norm3(vert_arr)
    return vert_arr, uv_arr, inward_norms, faces, f_uvs, f_norms


def build_debris_rock() -> Tuple[np.ndarray, np.ndarray, np.ndarray, List[Tuple[int, int, int]], List[Tuple[int, int, int]], List[Tuple[int, int, int]]]:
    """
    5. Mesh_DebrisRock.obj
    Sharp faceted asymmetric angular anime slate boulder (~224 tris) with per-triangle flat normals.
    """
    n_lon, n_lat = 14, 9
    raw_verts, raw_uvs, _, raw_faces, _, _ = build_uv_sphere_mesh(n_lon, n_lat, radius_fn=None, invert=False)

    # Cleavage planes + asymmetric angular rock shard shaping
    planes = [
        (np.array([0.85, 0.35, 0.38]), 0.80),
        (np.array([-0.78, 0.22, 0.58]), 0.76),
        (np.array([0.12, -0.92, 0.36]), 0.72),
        (np.array([-0.25, 0.48, -0.84]), 0.78),
        (np.array([0.45, 0.82, -0.35]), 0.88),
    ]

    sculpted = raw_verts.copy()
    for idx in range(len(sculpted)):
        p = sculpted[idx].copy()
        # Faceted angular cleavage clamping
        for nrm, lim in planes:
            n_unit = nrm / np.linalg.norm(nrm)
            proj = float(np.dot(p, n_unit))
            if proj > lim:
                p -= n_unit * ((proj - lim) * 0.72)
        # Elongate into dynamic shard with diagonal chisel shear
        p[0] *= 0.82
        p[1] *= 1.32
        p[2] *= 0.68
        p[0] += 0.16 * p[1]
        p[2] -= 0.10 * p[1]
        # Asymmetric chiseled ridges
        ridge = 1.0 + 0.14 * math.sin(3.0 * p[0] + 2.5 * p[1]) - 0.10 * abs(math.cos(4.0 * p[2] - p[1]))
        sculpted[idx] = p * ridge

    # Normalize max extent cleanly around radius 1.0
    max_ext = float(np.max(np.linalg.norm(sculpted, axis=-1)))
    if max_ext > 1e-6:
        sculpted /= max_ext

    # Emit crisp per-triangle flat normals
    flat_norms: List[Vec3] = []
    face_norm_indices: List[Tuple[int, int, int]] = []
    for f_idx, (i0, i1, i2) in enumerate(raw_faces):
        p0, p1, p2 = sculpted[i0], sculpted[i1], sculpted[i2]
        fn = np.cross(p1 - p0, p2 - p0)
        ln = float(np.linalg.norm(fn))
        if ln > 1e-8:
            fn = fn / ln
        else:
            fn = np.array([0.0, 1.0, 0.0], dtype=np.float64)
        flat_norms.append((float(fn[0]), float(fn[1]), float(fn[2])))
        face_norm_indices.append((f_idx, f_idx, f_idx))

    return sculpted, raw_uvs, np.asarray(flat_norms, dtype=np.float64), raw_faces, raw_faces, face_norm_indices


def build_crater_bowl() -> Tuple[np.ndarray, np.ndarray, np.ndarray, List[Tuple[int, int, int]], List[Tuple[int, int, int]], List[Tuple[int, int, int]]]:
    """
    6. Mesh_CraterBowl.obj
    Circular raised jagged crater rim bowl: hollow open center (radius ~0.52),
    jagged raised rocky rim (height ~0.28), tapered outer skirt to radius 1.00, clean radial UV.
    """
    n_az = 44
    # Closed cross-section profile around crater wall: 8 segments (7 intervals -> bottom inner -> rim peak -> outer -> bottom)
    base_profile = [
        (0.52, 0.00, 0.00),  # 0: inner floor edge
        (0.57, 0.14, 0.18),  # 1: inner cliff face
        (0.64, 0.28, 0.36),  # 2: jagged crater ridge peak
        (0.74, 0.22, 0.56),  # 3: upper rocky outer shoulder
        (0.87, 0.09, 0.78),  # 4: lower earth slope
        (1.00, 0.00, 1.00),  # 5: outer rim ground edge
        (0.76, 0.00, 0.50),  # 6: underside inner brace (watertight bottom)
    ]
    n_prof = len(base_profile)

    verts: List[Vec3] = []
    uvs: List[Vec2] = []
    for i in range(n_az + 1):
        u = i / n_az
        theta = u * 2.0 * math.pi
        ct, st = math.cos(theta), math.sin(theta)
        jagged_h = 1.0 + 0.26 * math.sin(5.0 * theta + 0.4) + 0.16 * math.cos(9.0 * theta - 0.8) + 0.10 * math.sin(13.0 * theta)
        jagged_r = 0.032 * math.cos(7.0 * theta + 1.1) + 0.018 * math.sin(11.0 * theta)

        for k, (r_base, y_base, v_coord) in enumerate(base_profile):
            if k in (1, 2, 3, 4):
                r = max(0.50, min(0.99, r_base + jagged_r * (1.2 if k == 2 else 0.7)))
                y = max(0.02, y_base * jagged_h)
            elif k == 0:
                r = r_base + jagged_r * 0.45
                y = 0.0
            else:
                r = r_base
                y = y_base
            verts.append((r * ct, y, r * st))
            uvs.append((u, v_coord))

    vert_arr = np.asarray(verts, dtype=np.float64)
    uv_arr = np.asarray(uvs, dtype=np.float64)

    top_faces: List[Tuple[int, int, int]] = []
    bottom_faces: List[Tuple[int, int, int]] = []
    for i in range(n_az):
        ring_a = i * n_prof
        ring_b = (i + 1) * n_prof
        for j in range(n_prof):
            jn = (j + 1) % n_prof
            a0, a1 = ring_a + j, ring_a + jn
            b0, b1 = ring_b + j, ring_b + jn
            target = top_faces if j < 5 else bottom_faces
            target.append((a0, b0, b1))
            target.append((a0, b1, a1))

    norms_top = compute_smooth_normals(vert_arr, top_faces)
    for j in range(n_prof):
        merged = _norm3(norms_top[j] + norms_top[n_az * n_prof + j])
        norms_top[j] = merged
        norms_top[n_az * n_prof + j] = merged

    down_idx = len(vert_arr)
    all_norms = np.vstack([norms_top, np.array([[0.0, -1.0, 0.0]], dtype=np.float64)])
    all_faces = top_faces + bottom_faces
    face_norm_indices = list(top_faces) + [(down_idx, down_idx, down_idx)] * len(bottom_faces)

    return vert_arr, uv_arr, all_norms, all_faces, all_faces, face_norm_indices


def verify_obj_file(path: Path, expect_inward: bool = False) -> Tuple[int, int, Tuple[float, float]]:
    """Parse generated .obj and verify vertices, UVs in [0,1], normals, and winding orientation."""
    v_list: List[Vec3] = []
    vt_list: List[Vec2] = []
    vn_list: List[Vec3] = []
    f_tris: List[Tuple[Tuple[int, int, int], ...]] = []

    for line in path.read_text(encoding="utf-8").splitlines():
        if line.startswith("v "):
            _, x, y, z = line.split()
            v_list.append((float(x), float(y), float(z)))
        elif line.startswith("vt "):
            _, u, v = line.split()
            vt_list.append((float(u), float(v)))
        elif line.startswith("vn "):
            _, nx, ny, nz = line.split()
            vn_list.append((float(nx), float(ny), float(nz)))
        elif line.startswith("f "):
            parts = line.split()[1:]
            assert len(parts) == 3, f"Non-triangle face in {path.name}"
            tri = []
            for p in parts:
                vi, ti, ni = (int(idx) - 1 for idx in p.split("/"))
                assert 0 <= vi < len(v_list) and 0 <= ti < len(vt_list) and 0 <= ni < len(vn_list)
                tri.append((vi, ti, ni))
            f_tris.append(tuple(tri))

    assert len(v_list) > 0 and len(vt_list) > 0 and len(vn_list) > 0 and len(f_tris) > 0
    vt_arr = np.asarray(vt_list, dtype=np.float64)
    u_min, u_max = float(vt_arr.min()), float(vt_arr.max())
    assert u_min >= -1e-6 and u_max <= 1.0 + 1e-6, f"UV out of [0,1] in {path.name}"

    v_arr = np.asarray(v_list, dtype=np.float64)
    vn_arr = np.asarray(vn_list, dtype=np.float64)

    signed_vol = 0.0
    for (v0, _, n0), (v1, _, n1), (v2, _, n2) in f_tris:
        p0, p1, p2 = v_arr[v0], v_arr[v1], v_arr[v2]
        fn = np.cross(p1 - p0, p2 - p0)
        signed_vol += float(np.dot(p0, fn)) / 6.0
        for ni in (n0, n1, n2):
            assert float(np.dot(fn, vn_arr[ni])) > -1e-5, f"Normal opposes face winding in {path.name}"
        if expect_inward:
            centroid = (p0 + p1 + p2) / 3.0
            assert float(np.dot(fn, centroid)) < 0.0, f"Expected inward face normal in {path.name}"
            assert float(np.dot(vn_arr[n0], p0)) < 0.0, f"Expected inward vertex normal in {path.name}"

    if expect_inward:
        assert signed_vol < 0.0, f"Expected negative signed volume for inverted mesh {path.name}, got {signed_vol}"
    else:
        assert signed_vol > 0.0, f"Expected positive signed volume for outward mesh {path.name}, got {signed_vol}"

    return len(v_list), len(f_tris), (u_min, u_max)


def render_mesh_preview_sheet(
    mesh_specs: List[Tuple[str, np.ndarray, List[Tuple[int, int, int]], bool, str]]
) -> None:
    """Render a clean 3x2 dark-themed shaded + wireframe preview contact sheet (upright Y-up -> Matplotlib Z-up)."""
    fig = plt.figure(figsize=(18, 11), dpi=130, facecolor="#0B0E17")
    fig.suptitle(
        "Gojo VFX Asset Pack — 6 UV-Mapped 3D Meshes Preview",
        color="#E2E8F0",
        fontsize=18,
        fontweight="bold",
        y=0.97,
    )

    light_dir = np.array([0.45, -0.55, 0.75], dtype=np.float64)
    light_dir /= np.linalg.norm(light_dir)

    # Match view_init(elev=24, azim=42) eye vector in Matplotlib (x, y, z)
    elev_r, azim_r = math.radians(24), math.radians(42)
    cam_vec = np.array(
        [math.cos(elev_r) * math.cos(azim_r), math.cos(elev_r) * math.sin(azim_r), math.sin(elev_r)],
        dtype=np.float64,
    )

    for idx, (filename, verts, faces, is_inverted, subtitle) in enumerate(mesh_specs):
        ax = fig.add_subplot(2, 3, idx + 1, projection="3d", facecolor="#111624")

        # Map Roblox Y-up (X, Y, Z) -> Matplotlib Z-up (X, -Z, Y) and center around origin for framing
        disp_verts = np.column_stack([verts[:, 0], -verts[:, 2], verts[:, 1]]).astype(np.float64)
        disp_verts -= (disp_verts.max(axis=0) + disp_verts.min(axis=0)) * 0.5

        poly_verts: List[np.ndarray] = []
        face_colors: List[Tuple[float, float, float, float]] = []

        for i0, i1, i2 in faces:
            p0, p1, p2 = disp_verts[i0], disp_verts[i1], disp_verts[i2]
            fn = np.cross(p1 - p0, p2 - p0)
            ln = float(np.linalg.norm(fn))
            fn_unit = fn / ln if ln > 1e-8 else np.array([0.0, 0.0, 1.0])

            if is_inverted and float(np.dot(fn_unit, cam_vec)) <= 0.0:
                # Hide back-facing triangles relative to inward normals to expose concave interior cleanly
                continue

            poly_verts.append(np.vstack([p0, p1, p2]))
            diff = max(0.0, float(np.dot(fn_unit, light_dir)))
            if is_inverted:
                diff = max(diff, 0.50 * abs(float(np.dot(fn_unit, light_dir))))
            base_rgb = np.array([0.46, 0.28, 0.92]) if "Swirl" in filename or "Domain" in filename else np.array([0.22, 0.68, 0.96])
            if "Debris" in filename or "Crater" in filename:
                base_rgb = np.array([0.46, 0.50, 0.62])
            shaded = np.clip(base_rgb * (0.28 + 0.78 * diff), 0.0, 1.0)
            face_colors.append((float(shaded[0]), float(shaded[1]), float(shaded[2]), 0.92))

        collection = Poly3DCollection(
            poly_verts,
            facecolors=face_colors,
            edgecolors=(0.78, 0.92, 1.0, 0.34),
            linewidths=0.45,
        )
        ax.add_collection3d(collection)

        max_rad = max(0.8, float(np.max(np.abs(disp_verts))))
        ax.set_xlim(-max_rad * 1.05, max_rad * 1.05)
        ax.set_ylim(-max_rad * 1.05, max_rad * 1.05)
        ax.set_zlim(-max_rad * 1.05, max_rad * 1.05)
        ax.set_box_aspect([1.0, 1.0, 1.0])
        ax.view_init(elev=24, azim=42)
        ax.set_axis_off()

        ax.set_title(
            f"{filename}\n{len(faces)} tris  |  {subtitle}",
            color="#F8FAFC",
            fontsize=11,
            fontweight="bold",
            pad=6,
        )

    plt.tight_layout(rect=[0.01, 0.02, 0.99, 0.93])
    fig.savefig(PREVIEW_PATH, facecolor=fig.get_facecolor(), dpi=130)
    plt.close(fig)


def main() -> None:
    MESH_DIR.mkdir(parents=True, exist_ok=True)
    builders = [
        ("Mesh_ShockRing.obj", build_shock_ring, False, "Beveled Annulus | UV u:ring v:width"),
        ("Mesh_WindCone.obj", build_wind_cone, False, "Open Mach Bell Cone (-Z) | UV u:circ v:len"),
        ("Mesh_SwirlSphere.obj", build_swirl_sphere, False, "3-Lobe Helical Displaced Sphere"),
        ("Mesh_DomainSphere_Inverted.obj", build_domain_sphere_inverted, True, "48x32 Inverted Normals (-N Cutaway View)"),
        ("Mesh_DebrisRock.obj", build_debris_rock, False, "Faceted Slate Rock Shard (Flat VN)"),
        ("Mesh_CraterBowl.obj", build_crater_bowl, False, "Hollow Center Jagged Rim Crater"),
    ]

    preview_specs: List[Tuple[str, np.ndarray, List[Tuple[int, int, int]], bool, str]] = []
    for fname, builder, expect_inv, desc in builders:
        verts, uvs, norms, faces, f_uvs, f_norms = builder()
        out_file = MESH_DIR / fname
        write_obj(out_file, fname.replace(".obj", ""), verts, uvs, norms, faces, f_uvs, f_norms)
        v_cnt, tri_cnt, uv_range = verify_obj_file(out_file, expect_inward=expect_inv)
        print(f"[OK] {fname}: {v_cnt} verts, {tri_cnt} tris, UV in [{uv_range[0]:.2f}, {uv_range[1]:.2f}], inward={expect_inv}")
        preview_specs.append((fname, verts, faces, expect_inv, desc))

    render_mesh_preview_sheet(preview_specs)
    print(f"[OK] Saved mesh preview contact sheet -> {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
