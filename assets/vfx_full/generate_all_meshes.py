"""
Procedural generator for 17 high-detail UV-mapped 3D VFX Wavefront .obj meshes
(8 Core Energy/Slash + 9 Canon Signature Hero Meshes) and a 5x4 preview sheet.

Usage:
    python generate_all_meshes.py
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
PREVIEW_PATH = ROOT_DIR / "preview_all_meshes_sheet.png"

Vec3 = Tuple[float, float, float]
Vec2 = Tuple[float, float]
TriIdx = Tuple[int, int, int]
MeshPartData = Tuple[
    np.ndarray,
    np.ndarray,
    np.ndarray,
    List[TriIdx],
    List[TriIdx],
    List[TriIdx],
]


def _norm3(v: np.ndarray) -> np.ndarray:
    n = np.linalg.norm(v, axis=-1, keepdims=True)
    safe_n = np.where(n > 1e-8, n, 1.0)
    out = np.where(n > 1e-8, v / safe_n, np.array([0.0, 1.0, 0.0], dtype=np.float64))
    return out


def _clamp01(x: float) -> float:
    return max(0.0, min(1.0, x))


def _signed_volume(verts: np.ndarray, faces: Sequence[TriIdx]) -> float:
    vol = 0.0
    for i0, i1, i2 in faces:
        p0, p1, p2 = verts[i0], verts[i1], verts[i2]
        vol += float(np.dot(p0, np.cross(p1 - p0, p2 - p0))) / 6.0
    return vol


def _ensure_outward_faces(verts: np.ndarray, faces: List[TriIdx]) -> List[TriIdx]:
    if _signed_volume(verts, faces) < 0.0:
        return [(a, c, b) for a, b, c in faces]
    return faces


def compute_smooth_normals(vertices: np.ndarray, faces: Sequence[TriIdx]) -> np.ndarray:
    """Area-weighted smooth vertex normals aligned with outward triangle winding."""
    acc = np.zeros_like(vertices, dtype=np.float64)
    for i0, i1, i2 in faces:
        p0, p1, p2 = vertices[i0], vertices[i1], vertices[i2]
        fn = np.cross(p1 - p0, p2 - p0)
        acc[i0] += fn
        acc[i1] += fn
        acc[i2] += fn
    return _norm3(acc)


def compute_flat_normals(
    vertices: np.ndarray, faces: Sequence[TriIdx]
) -> Tuple[np.ndarray, List[TriIdx]]:
    """Per-triangle flat normals for crystalline/faceted hero & shatter meshes."""
    flat_norms: List[Vec3] = []
    face_norm_indices: List[TriIdx] = []
    for f_idx, (i0, i1, i2) in enumerate(faces):
        p0, p1, p2 = vertices[i0], vertices[i1], vertices[i2]
        fn = np.cross(p1 - p0, p2 - p0)
        ln = float(np.linalg.norm(fn))
        unit = fn / ln if ln > 1e-9 else np.array([0.0, 1.0, 0.0], dtype=np.float64)
        flat_norms.append((float(unit[0]), float(unit[1]), float(unit[2])))
        face_norm_indices.append((f_idx, f_idx, f_idx))
    return np.asarray(flat_norms, dtype=np.float64), face_norm_indices


def compute_auto_smooth_normals(
    vertices: np.ndarray, faces: Sequence[TriIdx], crease_deg: float = 55.0
) -> Tuple[np.ndarray, List[TriIdx]]:
    """
    Auto-smooth per-corner normals (welding spatial UV seams smoothly when dihedral
    angle <= crease_deg, and splitting crisp creases on razor edges/tips).
    Guarantees positive dot product with every incident triangle face normal.
    """
    cos_thresh = math.cos(math.radians(crease_deg))
    n_f = len(faces)
    face_areas = np.zeros((n_f, 3), dtype=np.float64)
    face_units = np.zeros((n_f, 3), dtype=np.float64)
    pos_to_faces: dict[Tuple[int, int, int], List[int]] = {}

    for f_idx, (i0, i1, i2) in enumerate(faces):
        p0, p1, p2 = vertices[i0], vertices[i1], vertices[i2]
        fn = np.cross(p1 - p0, p2 - p0)
        ln = float(np.linalg.norm(fn))
        unit = fn / ln if ln > 1e-9 else np.array([0.0, 1.0, 0.0], dtype=np.float64)
        face_areas[f_idx] = fn
        face_units[f_idx] = unit
        for vi in (i0, i1, i2):
            key = (int(round(vertices[vi, 0] * 1e5)), int(round(vertices[vi, 1] * 1e5)), int(round(vertices[vi, 2] * 1e5)))
            pos_to_faces.setdefault(key, []).append(f_idx)

    norms: List[Vec3] = []
    f_norm_indices: List[TriIdx] = []
    for f_idx, (i0, i1, i2) in enumerate(faces):
        u_f = face_units[f_idx]
        c_indices: List[int] = []
        for vi in (i0, i1, i2):
            key = (int(round(vertices[vi, 0] * 1e5)), int(round(vertices[vi, 1] * 1e5)), int(round(vertices[vi, 2] * 1e5)))
            acc = face_areas[f_idx].copy()
            for nb_idx in pos_to_faces[key]:
                if nb_idx != f_idx and float(np.dot(u_f, face_units[nb_idx])) >= cos_thresh:
                    acc += face_areas[nb_idx]
            ln = float(np.linalg.norm(acc))
            n_final = acc / ln if ln > 1e-9 else u_f
            c_indices.append(len(norms))
            norms.append((float(n_final[0]), float(n_final[1]), float(n_final[2])))
        f_norm_indices.append((c_indices[0], c_indices[1], c_indices[2]))

    return np.asarray(norms, dtype=np.float64), f_norm_indices


def merge_parts(parts: Sequence[MeshPartData]) -> MeshPartData:
    """Combine multiple watertight anatomical sub-parts cleanly into one mesh."""
    v_chunks: List[np.ndarray] = []
    uv_chunks: List[np.ndarray] = []
    n_chunks: List[np.ndarray] = []
    all_faces: List[TriIdx] = []
    all_f_uvs: List[TriIdx] = []
    all_f_norms: List[TriIdx] = []

    v_off = 0
    uv_off = 0
    n_off = 0
    for v_arr, uv_arr, n_arr, faces, f_uvs, f_norms in parts:
        v_chunks.append(v_arr)
        uv_chunks.append(uv_arr)
        n_chunks.append(n_arr)
        for a, b, c in faces:
            all_faces.append((a + v_off, b + v_off, c + v_off))
        for a, b, c in f_uvs:
            all_f_uvs.append((a + uv_off, b + uv_off, c + uv_off))
        for a, b, c in f_norms:
            all_f_norms.append((a + n_off, b + n_off, c + n_off))
        v_off += len(v_arr)
        uv_off += len(uv_arr)
        n_off += len(n_arr)

    return (
        np.vstack(v_chunks),
        np.vstack(uv_chunks),
        np.vstack(n_chunks),
        all_faces,
        all_f_uvs,
        all_f_norms,
    )


def mirror_part_x(part: MeshPartData) -> MeshPartData:
    """Mirror a watertight part across X = 0 preserving outward winding and valid UVs/normals."""
    v_arr, uv_arr, n_arr, faces, f_uvs, f_norms = part
    mv = v_arr.copy()
    mv[:, 0] = -mv[:, 0]
    mn = n_arr.copy()
    mn[:, 0] = -mn[:, 0]
    m_faces = [(a, c, b) for a, b, c in faces]
    m_f_uvs = [(a, c, b) for a, b, c in f_uvs]
    m_f_norms = [(a, c, b) for a, b, c in f_norms]
    return mv, uv_arr.copy(), mn, m_faces, m_f_uvs, m_f_norms


def _parallel_transport_frames(points: np.ndarray, init_up: np.ndarray | None = None) -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Compute twist-free Bishop orthonormal frames (tangent, normal, binormal) along a polyline."""
    n_pts = len(points)
    tangents = np.zeros((n_pts, 3), dtype=np.float64)
    for k in range(n_pts):
        if k == 0:
            t = points[1] - points[0]
        elif k == n_pts - 1:
            t = points[-1] - points[-2]
        else:
            t = points[k + 1] - points[k - 1]
        lt = float(np.linalg.norm(t))
        tangents[k] = t / lt if lt > 1e-9 else np.array([0.0, 1.0, 0.0], dtype=np.float64)

    normals = np.zeros((n_pts, 3), dtype=np.float64)
    binormals = np.zeros((n_pts, 3), dtype=np.float64)

    ref = init_up if init_up is not None else np.array([0.0, 0.0, 1.0], dtype=np.float64)
    if abs(float(np.dot(tangents[0], ref))) > 0.92:
        ref = np.array([1.0, 0.0, 0.0], dtype=np.float64)
    n0 = np.cross(ref, tangents[0])
    n0 /= max(1e-9, float(np.linalg.norm(n0)))
    normals[0] = n0
    binormals[0] = np.cross(tangents[0], normals[0])

    for k in range(1, n_pts):
        t_prev = tangents[k - 1]
        t_curr = tangents[k]
        axis = np.cross(t_prev, t_curr)
        sin_a = float(np.linalg.norm(axis))
        cos_a = float(np.clip(np.dot(t_prev, t_curr), -1.0, 1.0))
        n_vec = normals[k - 1]
        if sin_a > 1e-7:
            axis_u = axis / sin_a
            # Rodrigues rotation
            n_vec = (
                n_vec * cos_a
                + np.cross(axis_u, n_vec) * sin_a
                + axis_u * float(np.dot(axis_u, n_vec)) * (1.0 - cos_a)
            )
        # Re-orthogonalize against tangent
        n_vec = n_vec - tangents[k] * float(np.dot(n_vec, tangents[k]))
        ln = float(np.linalg.norm(n_vec))
        normals[k] = n_vec / ln if ln > 1e-9 else normals[k - 1]
        binormals[k] = np.cross(tangents[k], normals[k])

    return tangents, normals, binormals


def build_loft_tube(
    centers: np.ndarray,
    profile_xy: Sequence[Tuple[float, float]],
    radii_or_scales: Sequence[Tuple[float, float]] | Sequence[float],
    cap_start: bool = True,
    cap_end: bool = True,
    flat: bool = False,
    twist_angles: Sequence[float] | None = None,
    uv_along_u: bool = False,
    init_up: np.ndarray | None = None,
) -> MeshPartData:
    """
    Swept watertight closed-profile tube along 3D spline `centers` with outward normals.
    If `cap_start` / `cap_end` are True, caps both ends to centroids to ensure closed volume.
    """
    n_ax = len(centers)
    n_prof = len(profile_xy)
    _, frame_n, frame_b = _parallel_transport_frames(centers, init_up=init_up)

    verts: List[Vec3] = []
    uvs: List[Vec2] = []
    ring_stride = n_prof + 1

    # Parametric arc-length progress
    dists = [0.0]
    for k in range(1, n_ax):
        dists.append(dists[-1] + float(np.linalg.norm(centers[k] - centers[k - 1])))
    total_len = max(1e-6, dists[-1])

    for k in range(n_ax):
        t = dists[k] / total_len
        sc = radii_or_scales[k]
        if isinstance(sc, (tuple, list)):
            sx, sy = float(sc[0]), float(sc[1])
        else:
            sx = sy = float(sc)
        tw = twist_angles[k] if twist_angles is not None else 0.0
        ct, st = math.cos(tw), math.sin(tw)
        c = centers[k]
        nv, bv = frame_n[k], frame_b[k]

        for j in range(ring_stride):
            jm = j % n_prof
            px, py = profile_xy[jm]
            rx = (px * ct - py * st) * sx
            ry = (px * st + py * ct) * sy
            pt = c + nv * rx + bv * ry
            verts.append((float(pt[0]), float(pt[1]), float(pt[2])))
            v_ring = j / n_prof
            if uv_along_u:
                uvs.append((t, v_ring))
            else:
                uvs.append((v_ring, t))

    faces: List[TriIdx] = []
    for k in range(n_ax - 1):
        ra = k * ring_stride
        rb = (k + 1) * ring_stride
        for j in range(n_prof):
            a0, a1 = ra + j, ra + j + 1
            b0, b1 = rb + j, rb + j + 1
            faces.append((a0, b0, b1))
            faces.append((a0, b1, a1))

    start_cap_idx = -1
    end_cap_idx = -1
    cap_faces: List[TriIdx] = []
    if cap_start:
        start_cap_idx = len(verts)
        sc0 = centers[0]
        verts.append((float(sc0[0]), float(sc0[1]), float(sc0[2])))
        uvs.append((0.5, 0.0 if not uv_along_u else 0.5))
        for j in range(n_prof):
            cap_faces.append((start_cap_idx, j, j + 1))
    if cap_end:
        end_cap_idx = len(verts)
        sc1 = centers[-1]
        verts.append((float(sc1[0]), float(sc1[1]), float(sc1[2])))
        uvs.append((0.5, 1.0 if not uv_along_u else 0.5))
        r_last = (n_ax - 1) * ring_stride
        for j in range(n_prof):
            cap_faces.append((end_cap_idx, r_last + j + 1, r_last + j))

    vert_arr = np.asarray(verts, dtype=np.float64)
    uv_arr = np.asarray(uvs, dtype=np.float64)
    all_raw_faces = faces + cap_faces

    # Guarantee outward winding
    if _signed_volume(vert_arr, all_raw_faces) < 0.0:
        faces = [(a, c, b) for a, b, c in faces]
        cap_faces = [(a, c, b) for a, b, c in cap_faces]
        all_raw_faces = faces + cap_faces

    if flat:
        norms, f_norms = compute_flat_normals(vert_arr, all_raw_faces)
        return vert_arr, uv_arr, norms, all_raw_faces, all_raw_faces, f_norms

    norms, f_norms = compute_auto_smooth_normals(vert_arr, all_raw_faces, crease_deg=55.0)
    return vert_arr, uv_arr, norms, all_raw_faces, all_raw_faces, f_norms


def build_uv_ellipsoid(
    center: Vec3,
    radii: Vec3,
    n_lon: int,
    n_lat: int,
    deform_fn: Callable[[float, float, float], Vec3] | None = None,
    rot_matrix: np.ndarray | None = None,
) -> MeshPartData:
    """Build a watertight seam-welded sculpted ellipsoid part."""
    verts: List[Vec3] = []
    uvs: List[Vec2] = []
    rx, ry, rz = radii
    cx, cy, cz = center

    for j in range(n_lat + 1):
        v_frac = j / n_lat
        phi = (1.0 - v_frac) * math.pi
        sp, cp = math.sin(phi), math.cos(phi)
        for i in range(n_lon + 1):
            u_frac = i / n_lon
            theta = u_frac * 2.0 * math.pi
            px = rx * sp * math.cos(theta)
            py = ry * cp
            pz = rz * sp * math.sin(theta)
            if deform_fn is not None:
                px, py, pz = deform_fn(px, py, pz)
            p = np.array([px, py, pz], dtype=np.float64)
            if rot_matrix is not None:
                p = rot_matrix @ p
            verts.append((float(p[0] + cx), float(p[1] + cy), float(p[2] + cz)))
            uvs.append((u_frac, v_frac))

    vert_arr = np.asarray(verts, dtype=np.float64)
    uv_arr = np.asarray(uvs, dtype=np.float64)
    stride = n_lon + 1
    faces: List[TriIdx] = []

    for j in range(n_lat):
        for i in range(n_lon):
            i0 = j * stride + i
            i1 = i0 + 1
            i2 = (j + 1) * stride + i
            i3 = i2 + 1
            if j > 0:
                faces.append((i0, i3, i1))
            if j < n_lat - 1:
                faces.append((i0, i2, i3))

    faces = _ensure_outward_faces(vert_arr, faces)
    norms, f_norms = compute_auto_smooth_normals(vert_arr, faces, crease_deg=60.0)
    return vert_arr, uv_arr, norms, faces, faces, f_norms


def build_double_walled_revolved_shell(
    n_az: int,
    n_ax: int,
    outer_pts_fn: Callable[[float, float], Vec3],
    inner_pts_fn: Callable[[float, float], Vec3],
    uv_fn: Callable[[float, float], Vec2],
    inner_axial_steps: int | None = None,
) -> MeshPartData:
    """
    Build a watertight double-walled hollow shell (outer + inner + top/bottom rims)
    with crisp split crease normals between outer wall, inner wall, and both rims.
    """
    n_ax_in = inner_axial_steps if inner_axial_steps is not None else n_ax
    verts: List[Vec3] = []
    uvs: List[Vec2] = []

    n_o = n_ax + 1
    n_i = n_ax_in + 1
    stride = n_o + n_i

    for i in range(n_az + 1):
        u_az = i / n_az
        theta = u_az * 2.0 * math.pi
        for k in range(n_o):
            t = k / n_ax
            verts.append(outer_pts_fn(theta, t))
            uvs.append(uv_fn(u_az, t))
        for k in range(n_i):
            t = k / n_ax_in
            verts.append(inner_pts_fn(theta, t))
            uvs.append(uv_fn(u_az, t))

    vert_arr = np.asarray(verts, dtype=np.float64)
    uv_arr = np.asarray(uvs, dtype=np.float64)

    outer_faces: List[TriIdx] = []
    inner_faces: List[TriIdx] = []
    start_rim: List[TriIdx] = []
    end_rim: List[TriIdx] = []

    for i in range(n_az):
        a = i * stride
        b = (i + 1) * stride
        for k in range(n_ax):
            oa0, oa1 = a + k, a + k + 1
            ob0, ob1 = b + k, b + k + 1
            outer_faces.append((oa0, ob0, ob1))
            outer_faces.append((oa0, ob1, oa1))
        for k in range(n_ax_in):
            ia0, ia1 = a + n_o + k, a + n_o + k + 1
            ib0, ib1 = b + n_o + k, b + n_o + k + 1
            inner_faces.append((ia0, ib1, ib0))
            inner_faces.append((ia0, ia1, ib1))

        # Start rim (k=0) and end rim (t=1)
        start_rim.append((a, a + n_o, b + n_o))
        start_rim.append((a, b + n_o, b))
        end_rim.append((a + n_o - 1, b + n_o - 1, b + stride - 1))
        end_rim.append((a + n_o - 1, b + stride - 1, a + stride - 1))

    combined = outer_faces + inner_faces + start_rim + end_rim
    if _signed_volume(vert_arr, combined) < 0.0:
        outer_faces = [(x, z, y) for x, y, z in outer_faces]
        inner_faces = [(x, z, y) for x, y, z in inner_faces]
        start_rim = [(x, z, y) for x, y, z in start_rim]
        end_rim = [(x, z, y) for x, y, z in end_rim]
        combined = outer_faces + inner_faces + start_rim + end_rim

    norms_out = compute_smooth_normals(vert_arr, outer_faces)
    norms_in = compute_smooth_normals(vert_arr, inner_faces)
    for j in range(stride):
        mo = _norm3(norms_out[j] + norms_out[n_az * stride + j])
        norms_out[j] = mo
        norms_out[n_az * stride + j] = mo
        mi = _norm3(norms_in[j] + norms_in[n_az * stride + j])
        norms_in[j] = mi
        norms_in[n_az * stride + j] = mi

    rim_norms_start, rim_start_fni = compute_flat_normals(vert_arr, start_rim)
    rim_norms_end, rim_end_fni = compute_flat_normals(vert_arr, end_rim)

    nv = len(vert_arr)
    rs_base = 2 * nv
    re_base = rs_base + len(rim_norms_start)
    all_norms = np.vstack([norms_out, norms_in, rim_norms_start, rim_norms_end])

    f_norms: List[TriIdx] = []
    f_norms.extend(outer_faces)
    for x, y, z in inner_faces:
        f_norms.append((nv + x, nv + y, nv + z))
    for x, y, z in rim_start_fni:
        f_norms.append((rs_base + x, rs_base + y, rs_base + z))
    for x, y, z in rim_end_fni:
        f_norms.append((re_base + x, re_base + y, re_base + z))

    return vert_arr, uv_arr, all_norms, combined, combined, f_norms


def _circle_profile(n: int, aspect_x: float = 1.0, aspect_y: float = 1.0, super_exp: float = 1.0) -> List[Tuple[float, float]]:
    pts: List[Tuple[float, float]] = []
    for j in range(n):
        a = (j / n) * 2.0 * math.pi
        ca, sa = math.cos(a), math.sin(a)
        if abs(super_exp - 1.0) > 1e-4:
            ca = math.copysign(abs(ca) ** super_exp, ca)
            sa = math.copysign(abs(sa) ** super_exp, sa)
        pts.append((aspect_x * ca, aspect_y * sa))
    return pts


def _rot_xyz(rx_deg: float, ry_deg: float, rz_deg: float) -> np.ndarray:
    rx, ry, rz = math.radians(rx_deg), math.radians(ry_deg), math.radians(rz_deg)
    cx, sx = math.cos(rx), math.sin(rx)
    cy, sy = math.cos(ry), math.sin(ry)
    cz, sz = math.cos(rz), math.sin(rz)
    mx = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]], dtype=np.float64)
    my = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]], dtype=np.float64)
    mz = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]], dtype=np.float64)
    return mz @ my @ mx


# =============================================================================
# 1-8: CORE ENERGY & SLASH MESHES
# =============================================================================

def build_vortex_tornado() -> MeshPartData:
    """
    1. Mesh_VortexTornado.obj
    Hollow spiraling wind/fire tornado funnel (height 2.4, base r=0.26, top mouth r=1.0,
    4 helical tornado ribs + slight S-curve lean, smooth cylindrical UV).
    """
    def _rad(theta: float, t: float) -> float:
        flare = 0.26 + 0.74 * (t ** 1.38)
        env = 0.35 + 0.65 * math.sin(t * math.pi)
        rib = 0.085 * math.sin(4.0 * theta - 7.5 * t) * env
        return flare + rib

    def _wobble(t: float) -> Tuple[float, float]:
        amp = 0.075 * math.sin(t * math.pi)
        return amp * math.cos(4.2 * t), amp * math.sin(4.2 * t)

    def outer_fn(theta: float, t: float) -> Vec3:
        r = _rad(theta, t)
        wx, wz = _wobble(t)
        return (r * math.cos(theta) + wx, t * 2.4, r * math.sin(theta) + wz)

    def inner_fn(theta: float, t: float) -> Vec3:
        r = max(0.08, _rad(theta, t) - (0.026 + 0.014 * t))
        wx, wz = _wobble(t)
        return (r * math.cos(theta) + wx, t * 2.4, r * math.sin(theta) + wz)

    return build_double_walled_revolved_shell(
        n_az=32,
        n_ax=16,
        outer_pts_fn=outer_fn,
        inner_pts_fn=inner_fn,
        uv_fn=lambda u_az, t: (u_az, t),
    )


def build_energy_tube() -> MeshPartData:
    """
    2. Mesh_EnergyTube.obj
    Smooth subdivided open-ended cylindrical beam jacket (36 radial x 16 lengthwise rings,
    slight tapered ends, straight [0..1] UV along length for scrolling Beam_EnergyFlow).
    Oriented along -Z..+Z (length 2.4).
    """
    def _rad(t: float) -> float:
        return 0.50 * (0.72 + 0.28 * (math.sin(math.pi * t) ** 0.55))

    def outer_fn(theta: float, t: float) -> Vec3:
        r = _rad(t)
        return (r * math.cos(theta), r * math.sin(theta), -1.2 + 2.4 * t)

    def inner_fn(theta: float, t: float) -> Vec3:
        r = max(0.10, _rad(t) - 0.024)
        return (r * math.cos(theta), r * math.sin(theta), -1.2 + 2.4 * t)

    # U straight [0..1] along length t; V [0..1] radially around cylinder
    return build_double_walled_revolved_shell(
        n_az=36,
        n_ax=16,
        outer_pts_fn=outer_fn,
        inner_pts_fn=inner_fn,
        uv_fn=lambda u_az, t: (t, u_az),
    )


def build_half_dome() -> MeshPartData:
    """
    3. Mesh_HalfDome.obj
    Smooth hollow hemisphere explosion/barrier dome (open bottom, 40x18 segments,
    polar UV from zenith t=0 to rim t=1).
    """
    def outer_fn(theta: float, t: float) -> Vec3:
        # Clamp tiny zenith radius (0.008) so open zenith stays watertight without degenerate pole tris
        phi = 0.008 + (math.pi * 0.5 - 0.008) * t
        sp, cp = math.sin(phi), math.cos(phi)
        return (sp * math.cos(theta), cp, sp * math.sin(theta))

    def inner_fn(theta: float, t: float) -> Vec3:
        phi = 0.008 + (math.pi * 0.5 - 0.008) * t
        r = 0.945
        sp, cp = r * math.sin(phi), r * math.cos(phi)
        return (sp * math.cos(theta), max(0.0, cp), sp * math.sin(theta))

    return build_double_walled_revolved_shell(
        n_az=40,
        n_ax=18,
        outer_pts_fn=outer_fn,
        inner_pts_fn=inner_fn,
        uv_fn=lambda u_az, t: (u_az, t),
        inner_axial_steps=14,
    )


def _build_swept_crescent(
    arc_deg: float,
    n_arc: int,
    outer_r_mid: float,
    tip_r: float,
    inner_width_mid: float,
    thickness_mid: float,
    wake_pitch_amp: float,
    is_wide_wave: bool,
) -> MeshPartData:
    """Shared sculpted crescent / wide wave slash builder tapering to needle tips."""
    half_rad = math.radians(arc_deg * 0.5)
    # Razor airfoil cross-section in local (radial_inward, vertical_y)
    # 0 = razor outer edge, progressing top inner spine -> inner rim -> bottom inner spine
    if is_wide_wave:
        prof = [
            (0.00, 0.000),   # razor front edge
            (0.22, 0.340),   # forward bevel crest top
            (0.58, 0.420),   # wide wake hump top
            (1.00, 0.080),   # trailing curled edge top
            (1.00, -0.080),  # trailing edge bottom
            (0.58, -0.340),  # wake bottom
            (0.22, -0.280),  # forward bevel bottom
        ]
    else:
        prof = [
            (0.00, 0.000),   # outer razor cutting edge
            (0.45, 0.550),   # upper beveled spine
            (1.00, 0.160),   # thick inner spine top
            (1.00, -0.160),  # inner spine bottom
            (0.45, -0.550),  # lower beveled spine
        ]
    n_prof = len(prof)
    ring_stride = n_prof + 1

    verts: List[Vec3] = []
    uvs: List[Vec2] = []
    # Leave small smooth taper then close to single needle apex at each end
    inner_steps = n_arc - 2
    for k in range(inner_steps + 1):
        t = 0.02 + 0.96 * (k / inner_steps)
        ang = (t - 0.5) * 2.0 * half_rad
        env_w = math.sin(math.pi * t) ** 0.78
        env_h = math.sin(math.pi * t) ** 1.15
        r_out = tip_r + (outer_r_mid - tip_r) * (math.sin(math.pi * t) ** 0.65)
        w_cur = inner_width_mid * env_w
        h_cur = thickness_mid * env_h
        y_sweep = wake_pitch_amp * math.sin(math.pi * t) * (t - 0.35)
        ca, sa = math.sin(ang), -math.cos(ang)  # -Z forward center, +X/-X lateral sweep

        for j in range(ring_stride):
            jm = j % n_prof
            in_frac, y_norm = prof[jm]
            r = r_out - in_frac * w_cur
            y = y_sweep + y_norm * h_cur
            verts.append((r * ca, y, r * sa))
            uvs.append((t, in_frac))

    faces: List[TriIdx] = []
    for k in range(inner_steps):
        ra = k * ring_stride
        rb = (k + 1) * ring_stride
        for j in range(n_prof):
            a0, a1 = ra + j, ra + j + 1
            b0, b1 = rb + j, rb + j + 1
            faces.append((a0, b0, b1))
            faces.append((a0, b1, a1))

    # Needle tip apex vertices at t=0 and t=1
    idx_tip_a = len(verts)
    verts.append((tip_r * math.sin(-half_rad), 0.0, -tip_r * math.cos(-half_rad)))
    uvs.append((0.0, 0.5))
    idx_tip_b = len(verts)
    verts.append((tip_r * math.sin(half_rad), 0.0, -tip_r * math.cos(half_rad)))
    uvs.append((1.0, 0.5))

    for j in range(n_prof):
        faces.append((idx_tip_a, j, j + 1))
    last_r = inner_steps * ring_stride
    for j in range(n_prof):
        faces.append((idx_tip_b, last_r + j + 1, last_r + j))

    vert_arr = np.asarray(verts, dtype=np.float64)
    uv_arr = np.asarray(uvs, dtype=np.float64)
    faces = _ensure_outward_faces(vert_arr, faces)
    norms, f_norms = compute_auto_smooth_normals(vert_arr, faces, crease_deg=55.0)
    return vert_arr, uv_arr, norms, faces, faces, f_norms


def build_slash_crescent() -> MeshPartData:
    """
    4. Mesh_SlashCrescent.obj
    Sculpted 3D anime sword-slash crescent (115 deg arc, needle tips, sharp outer cutting edge).
    """
    return _build_swept_crescent(
        arc_deg=115.0,
        n_arc=48,
        outer_r_mid=1.22,
        tip_r=0.92,
        inner_width_mid=0.34,
        thickness_mid=0.09,
        wake_pitch_amp=0.05,
        is_wide_wave=False,
    )


def build_slash_wave_wide() -> MeshPartData:
    """
    5. Mesh_SlashWaveWide.obj
    Grand Emperor 165-deg sweeping slash wave with flared trailing air-wake curve.
    """
    return _build_swept_crescent(
        arc_deg=165.0,
        n_arc=56,
        outer_r_mid=1.42,
        tip_r=0.98,
        inner_width_mid=0.62,
        thickness_mid=0.12,
        wake_pitch_amp=0.14,
        is_wide_wave=True,
    )


def build_razor_disc() -> MeshPartData:
    """
    6. Mesh_RazorDisc.obj
    Ultra-thin aerodynamic Ki disc with 16 subtle swept serrated razor teeth & radial UV.
    """
    n_teeth = 16
    steps_per_tooth = 6
    n_az = n_teeth * steps_per_tooth  # 96
    # Outer radius profile per tooth phase (swept sawtooth)
    tooth_shape = [0.92, 0.94, 0.98, 1.02, 0.94, 0.90]
    radii_fracs = [0.22, 0.56, 0.84, 1.00]
    heights = [0.055, 0.036, 0.016, 0.004]

    verts: List[Vec3] = []
    uvs: List[Vec2] = []
    # 0..3 top rings + 4..7 bottom rings (reverse r) -> 8 verts per az slice
    n_rings = len(radii_fracs)
    stride = n_rings * 2

    def _edge_rad(i_az: int) -> Tuple[float, float]:
        ang_shift = 0.0
        sub = i_az % steps_per_tooth
        r_outer = tooth_shape[sub]
        if sub == 3:
            ang_shift = 0.016  # slight forward rake on serrated razor tip
        return r_outer, ang_shift

    for i in range(n_az + 1):
        u_az = i / n_az
        r_outer, rake = _edge_rad(i)
        theta = u_az * 2.0 * math.pi + rake
        ct, st = math.cos(theta), math.sin(theta)
        # Top rings inner -> outer
        for rf, hh in zip(radii_fracs, heights):
            r = rf * (r_outer if rf > 0.85 else 0.96)
            verts.append((r * ct, hh, r * st))
            uvs.append((u_az, rf))
        # Bottom rings outer -> inner
        for rf, hh in zip(reversed(radii_fracs), reversed(heights)):
            r = rf * (r_outer if rf > 0.85 else 0.96)
            verts.append((r * ct, -hh, r * st))
            uvs.append((u_az, rf))

    top_pole_idx = len(verts)
    verts.append((0.0, 0.068, 0.0))
    uvs.append((0.5, 0.0))
    bot_pole_idx = len(verts)
    verts.append((0.0, -0.068, 0.0))
    uvs.append((0.5, 0.0))

    faces: List[TriIdx] = []
    for i in range(n_az):
        a = i * stride
        b = (i + 1) * stride
        # Top center fan
        faces.append((top_pole_idx, b, a))
        # Side & surface quads around full top->edge->bottom profile
        for j in range(stride - 1):
            faces.append((a + j, b + j, b + j + 1))
            faces.append((a + j, b + j + 1, a + j + 1))
        # Bottom center fan
        faces.append((bot_pole_idx, a + stride - 1, b + stride - 1))

    vert_arr = np.asarray(verts, dtype=np.float64)
    uv_arr = np.asarray(uvs, dtype=np.float64)
    faces = _ensure_outward_faces(vert_arr, faces)
    norms, f_norms = compute_auto_smooth_normals(vert_arr, faces, crease_deg=55.0)
    return vert_arr, uv_arr, norms, faces, faces, f_norms


def build_cursed_spike() -> MeshPartData:
    """
    7. Mesh_CursedSpike.obj
    Elongated jagged faceted anime thorn/nail spike (height 2.6, 8-rib fluted star profile
    with mid-height thorn barb flare & crisp faceted normals).
    """
    n_ribs = 8
    pts_2d: List[Tuple[float, float]] = []
    for k in range(n_ribs * 2):
        ang = (k / (n_ribs * 2)) * 2.0 * math.pi
        r = 1.0 if (k % 2 == 0) else 0.62
        pts_2d.append((r * math.cos(ang), r * math.sin(ang)))

    # Axial profile from pommel base y=0 to needle point y=2.55
    steps = 12
    centers = np.zeros((steps, 3), dtype=np.float64)
    scales: List[float] = []
    twists: List[float] = []
    y_vals = [0.00, 0.08, 0.25, 0.52, 0.68, 0.78, 1.05, 1.38, 1.72, 2.05, 2.34, 2.55]
    r_vals = [0.18, 0.24, 0.22, 0.27, 0.36, 0.24, 0.20, 0.16, 0.12, 0.08, 0.038, 0.006]

    for idx, (yv, rv) in enumerate(zip(y_vals, r_vals)):
        centers[idx] = [0.04 * math.sin(yv * 1.4), yv, 0.03 * math.cos(yv * 1.2)]
        scales.append(rv)
        twists.append(math.radians(26.0 * (idx / (steps - 1))))

    return build_loft_tube(
        centers=centers,
        profile_xy=pts_2d,
        radii_or_scales=scales,
        cap_start=True,
        cap_end=True,
        flat=True,
        twist_angles=twists,
    )


def build_space_tear() -> MeshPartData:
    """
    8. Mesh_SpaceTear.obj
    Twisted, jagged 3D spatial reality rift blade along X [-1.8..+1.8],
    wide fractured center tapering to razor points at both ends.
    """
    # 8-vertex jagged crack blade cross-section in local (Y vertical width, Z depth)
    prof = [
        (1.00, 0.00),    # top jagged lip edge
        (0.55, 0.55),    # upper-front bevel
        (0.05, 1.00),    # center front ridge
        (-0.55, 0.55),   # lower-front bevel
        (-1.00, 0.00),   # bottom jagged lip edge
        (-0.55, -0.55),  # lower-back bevel
        (0.05, -1.00),   # center back ridge
        (0.55, -0.55),   # upper-back bevel
    ]
    n_ax = 27
    xs = np.linspace(-1.80, 1.80, n_ax)
    centers = np.zeros((n_ax, 3), dtype=np.float64)
    scales: List[Tuple[float, float]] = []
    twists: List[float] = []

    for k, xv in enumerate(xs):
        t = k / (n_ax - 1)  # 0..1
        env = math.sin(math.pi * t) ** 0.85
        jag = 1.0 + 0.24 * math.sin(k * 2.15) * env + 0.14 * math.cos(k * 3.7)
        y_zig = 0.075 * math.sin(k * 1.9) * env
        centers[k] = [float(xv), y_zig, 0.025 * math.cos(k * 2.3) * env]
        sy = max(0.006, 0.34 * env * jag)
        sz = max(0.005, 0.11 * env)
        scales.append((sy, sz))
        twists.append(math.radians(24.0 * (t * 2.0 - 1.0)))

    return build_loft_tube(
        centers=centers,
        profile_xy=prof,
        radii_or_scales=scales,
        cap_start=True,
        cap_end=True,
        flat=True,
        twist_angles=twists,
        uv_along_u=True,
        init_up=np.array([0.0, 1.0, 0.0], dtype=np.float64),
    )


# =============================================================================
# 9-17: CANON SIGNATURE HERO MESHES
# =============================================================================

def _build_superbox_part(
    center: Vec3,
    half_ext: Vec3,
    n_u: int,
    n_v: int,
    power: float = 0.36,
    deform_fn: Callable[[float, float, float], Vec3] | None = None,
) -> MeshPartData:
    """Superellipsoid helper for sculpted chunky anime palm/fist shapes."""
    def _sup(px: float, py: float, pz: float) -> Vec3:
        nx = px / max(1e-6, half_ext[0])
        ny = py / max(1e-6, half_ext[1])
        nz = pz / max(1e-6, half_ext[2])
        # Morph unit sphere coords into superellipsoid
        d = max(1e-6, (abs(nx) ** (2.0 / power) + abs(ny) ** (2.0 / power) + abs(nz) ** (2.0 / power)) ** (power * 0.5))
        # Blend sphere & superbox smoothly
        sx = (px / d) * 0.72 + px * 0.28
        sy = (py / d) * 0.72 + py * 0.28
        sz = (pz / d) * 0.72 + pz * 0.28
        if deform_fn is not None:
            return deform_fn(sx, sy, sz)
        return (sx, sy, sz)

    return build_uv_ellipsoid(center, half_ext, n_u, n_v, deform_fn=_sup)


def build_giant_fist() -> MeshPartData:
    """
    9. Mesh_GiantFist.obj
    Sculpted stylized anime giant clenched fist: forearm cuff + chunky knuckle-bridged palm
    + 4 curled segmented fingers with clear knuckle ridges + tucked thumb (punching toward +Z).
    """
    parts: List[MeshPartData] = []
    squircle = _circle_profile(10, aspect_x=1.0, aspect_y=0.90, super_exp=0.82)
    ring_cuff = _circle_profile(14, 1.0, 0.88)

    # 1. Forearm & flared cuff extending along -Z
    cuff_pts = np.array([
        [0.0, -0.08, -1.35],
        [0.0, -0.06, -0.98],
        [0.0, -0.05, -0.62],
        [0.0, -0.03, -0.35],
    ], dtype=np.float64)
    cuff_r = [0.40, 0.46, 0.42, 0.46]
    parts.append(build_loft_tube(cuff_pts, ring_cuff, cuff_r, cap_start=True, cap_end=True, flat=False, init_up=np.array([0.0, 1.0, 0.0])))

    # 2. Broad palm & dorsal knuckle core
    def palm_deform(x: float, y: float, z: float) -> Vec3:
        # Slight arch across knuckles (+Y dorsal top) & narrower heel toward -Z
        arch = 0.09 * math.cos(min(1.5, abs(x) * 2.1))
        taper = 0.85 + 0.15 * ((z + 0.52) / 1.04)
        return (x * taper, y + arch * (0.5 + 0.5 * (z / 0.52)), z)

    parts.append(_build_superbox_part((0.0, 0.04, 0.06), (0.62, 0.36, 0.54), 16, 10, power=0.45, deform_fn=palm_deform))

    # 3. Four curled fingers wrapping from dorsal knuckles (+Y,+Z) down and inward (-Y,+Z->-Z)
    finger_xs = [-0.41, -0.14, 0.13, 0.39]
    finger_rads = [0.132, 0.138, 0.132, 0.118]
    finger_reach = [0.58, 0.62, 0.59, 0.52]
    for fx, fr, freach in zip(finger_xs, finger_rads, finger_reach):
        # Smooth anatomical 3-segment fist curl arc
        pts = np.array([
            [fx, 0.30, 0.20],
            [fx, 0.34, freach * 0.72],
            [fx, 0.26, freach + 0.08],
            [fx, 0.02, freach + 0.14],
            [fx, -0.24, freach + 0.06],
            [fx, -0.36, freach * 0.55],
            [fx, -0.26, 0.08],
        ], dtype=np.float64)
        r_prof = [fr * 0.90, fr * 1.12, fr * 1.18, fr * 1.05, fr * 1.10, fr * 0.96, fr * 0.84]
        parts.append(build_loft_tube(pts, squircle, r_prof, cap_start=True, cap_end=True, flat=False, init_up=np.array([1.0, 0.0, 0.0])))

    # 4. Tucked thumb wrapping tightly across lower radial front of curled fingers
    thumb_pts = np.array([
        [-0.48, -0.10, -0.14],
        [-0.64, -0.22, 0.12],
        [-0.58, -0.34, 0.44],
        [-0.36, -0.36, 0.64],
        [-0.10, -0.28, 0.62],
        [0.06, -0.20, 0.50],
    ], dtype=np.float64)
    thumb_r = [0.18, 0.17, 0.16, 0.15, 0.13, 0.105]
    parts.append(build_loft_tube(thumb_pts, squircle, thumb_r, cap_start=True, cap_end=True, flat=False, init_up=np.array([0.0, 1.0, 0.0])))

    return merge_parts(parts)


def build_giant_palm() -> MeshPartData:
    """
    10. Mesh_GiantPalm.obj
    Sculpted stylized anime open outstretched hand/palm: wrist cuff + sculpted palm
    + 4 slightly splayed tapered fingers + opposed open thumb (+Y fingers, +Z palm face).
    """
    parts: List[MeshPartData] = []
    finger_prof = _circle_profile(10, aspect_x=1.0, aspect_y=0.86, super_exp=0.88)
    wrist_prof = _circle_profile(14, 1.0, 0.72)

    # 1. Forearm / Wrist transition (-Y -> 0)
    wrist_pts = np.array([
        [0.0, -1.25, -0.02],
        [0.0, -0.92, -0.01],
        [0.0, -0.58, 0.0],
    ], dtype=np.float64)
    parts.append(build_loft_tube(wrist_pts, wrist_prof, [0.36, 0.42, 0.40], cap_start=True, cap_end=True))

    # 2. Graceful Palm block (broad knuckle line y=+0.35 narrowing to wrist heel y=-0.52)
    def palm_shape(x: float, y: float, z: float) -> Vec3:
        yn = (y + 0.55) / 1.05  # 0 heel .. 1 knuckle edge
        width_scale = 0.74 + 0.30 * math.sin(min(1.0, max(0.0, yn)) * math.pi * 0.62)
        cup = -0.055 * (1.0 - min(1.0, (x / 0.52) ** 2)) if z > 0 else 0.0
        return (x * width_scale, y, z + cup)

    parts.append(_build_superbox_part((0.0, -0.06, 0.0), (0.60, 0.56, 0.20), 16, 10, power=0.42, deform_fn=palm_shape))

    # 3. Four splayed tapered fingers fanning along +Y
    finger_specs = [
        (-0.44, 0.92, 20.0, 0.112),   # index
        (-0.15, 1.06, 7.0, 0.118),    # middle
        (0.15, 0.96, -6.0, 0.112),    # ring
        (0.42, 0.78, -20.0, 0.098),   # pinky
    ]
    for bx, flen, spread_deg, fr in finger_specs:
        sp_r = math.radians(spread_deg)
        sx_dir = -math.sin(sp_r)
        sy_dir = math.cos(sp_r)
        base = np.array([bx, 0.34, 0.01], dtype=np.float64)
        p_arr: List[List[float]] = []
        r_arr: List[float] = []
        ts = [0.0, 0.28, 0.58, 0.84, 1.0]
        r_mults = [1.02, 0.95, 0.88, 0.78, 0.52]
        for t, rm in zip(ts, r_mults):
            curl_z = 0.13 * (t ** 1.7)  # gentle natural palmward curl
            pos = base + np.array([sx_dir * flen * t, sy_dir * flen * t, curl_z])
            p_arr.append([float(pos[0]), float(pos[1]), float(pos[2])])
            r_arr.append(fr * rm)
        parts.append(build_loft_tube(np.asarray(p_arr, dtype=np.float64), finger_prof, r_arr, cap_start=True, cap_end=True, init_up=np.array([0.0, 0.0, 1.0])))

    # 4. Opposed Thumb arching outward-left & forward
    thumb_pts = np.array([
        [-0.42, -0.32, 0.05],
        [-0.68, -0.10, 0.14],
        [-0.90, 0.14, 0.22],
        [-1.04, 0.38, 0.28],
    ], dtype=np.float64)
    parts.append(build_loft_tube(thumb_pts, finger_prof, [0.155, 0.135, 0.118, 0.088], cap_start=True, cap_end=True, init_up=np.array([0.0, 0.0, 1.0])))

    return merge_parts(parts)


def build_energy_blade() -> MeshPartData:
    """
    11. Mesh_EnergyBlade.obj
    Sculpted anime greatsword/katana blade: beveled double-edged diamond blade + fuller spine,
    swept stylized wing crossguard/tsuba, ergonomic octagonal grip & crystal pommel.
    """
    parts: List[MeshPartData] = []

    # 1. Double-edge beveled fuller blade (8-pt sharp edge diamond profile in X/Z)
    blade_prof = [
        (0.24, 0.00),     # right razor edge
        (0.11, 0.055),    # right shoulder
        (0.00, 0.085),    # central ridge spine front
        (-0.11, 0.055),   # left shoulder
        (-0.24, 0.00),    # left razor edge
        (-0.11, -0.055),
        (0.00, -0.085),   # central ridge spine back
        (0.11, -0.055),
    ]
    # Normalize profile so radii scale cleanly
    blade_norm = [(px / 0.24, pz / 0.085) for px, pz in blade_prof]
    ys_blade = [0.05, 0.22, 0.65, 1.25, 1.95, 2.48, 2.78, 3.05, 3.22]
    # Slight anime broadsword flare before razor spear point
    wx_blade = [0.16, 0.19, 0.21, 0.24, 0.27, 0.25, 0.16, 0.065, 0.008]
    wz_blade = [0.055, 0.055, 0.052, 0.050, 0.048, 0.042, 0.030, 0.015, 0.004]
    blade_pts = np.array([[0.0, yv, 0.025 * ((yv / 3.22) ** 2)] for yv in ys_blade], dtype=np.float64)
    parts.append(build_loft_tube(blade_pts, blade_norm, list(zip(wx_blade, wz_blade)), cap_start=True, cap_end=True, flat=True, init_up=np.array([1.0, 0.0, 0.0])))

    # 2. Swept wing Tsuba / Crossguard arching upward at tips
    guard_prof = [(1.0, 0.0), (0.3, 1.0), (-0.7, 0.8), (-1.0, 0.0), (-0.7, -0.8), (0.3, -1.0)]
    n_g = 15
    g_pts = np.zeros((n_g, 3), dtype=np.float64)
    g_scales: List[Tuple[float, float]] = []
    for k in range(n_g):
        s = (k / (n_g - 1)) * 2.0 - 1.0  # -1..+1
        g_pts[k] = [s * 0.56, 0.02 + 0.14 * (s * s), 0.0]
        thick = 0.095 - 0.070 * abs(s)
        g_scales.append((max(0.015, thick), max(0.015, thick * 0.85)))
    parts.append(build_loft_tube(g_pts, guard_prof, g_scales, cap_start=True, cap_end=True, flat=True, init_up=np.array([0.0, 1.0, 0.0])))

    # 3. Octagonal Grip + Crystal Pommel
    grip_prof = _circle_profile(8, 1.0, 0.78)
    grip_pts = np.array([
        [0.0, -0.88, 0.0],
        [0.0, -0.78, 0.0],
        [0.0, -0.68, 0.0],
        [0.0, -0.36, 0.0],
        [0.0, -0.08, 0.0],
        [0.0, 0.04, 0.0],
    ], dtype=np.float64)
    grip_r = [0.012, 0.115, 0.072, 0.068, 0.075, 0.10]
    parts.append(build_loft_tube(grip_pts, grip_prof, grip_r, cap_start=True, cap_end=True, flat=True, init_up=np.array([1.0, 0.0, 0.0])))

    return merge_parts(parts)


def build_dharma_wheel() -> MeshPartData:
    """
    12. Mesh_DharmaWheel.obj
    Iconic Eight-Handled Mahoraga Dharma Wheel (Phap Luan 8 Chau):
    outer torus rim + central circular medallion hub + 8 radial spokes terminating in 8 handle knobs.
    """
    parts: List[MeshPartData] = []

    # 1. Outer Torus Ring in X-Z horizontal plane (R=0.86, r=0.085)
    n_maj, n_min = 40, 10
    r_maj, r_min = 0.86, 0.082
    verts: List[Vec3] = []
    uvs: List[Vec2] = []
    stride = n_min + 1
    for i in range(n_maj + 1):
        u = i / n_maj
        theta = u * 2.0 * math.pi
        ct, st = math.cos(theta), math.sin(theta)
        for j in range(stride):
            v = j / n_min
            phi = v * 2.0 * math.pi
            cp, sp = math.cos(phi), math.sin(phi)
            rad = r_maj + r_min * cp
            verts.append((rad * ct, r_min * sp, rad * st))
            uvs.append((u, v))
    t_verts = np.asarray(verts, dtype=np.float64)
    t_uvs = np.asarray(uvs, dtype=np.float64)
    t_faces: List[TriIdx] = []
    for i in range(n_maj):
        ra = i * stride
        rb = (i + 1) * stride
        for j in range(n_min):
            t_faces.append((ra + j, rb + j, rb + j + 1))
            t_faces.append((ra + j, rb + j + 1, ra + j + 1))
    t_faces = _ensure_outward_faces(t_verts, t_faces)
    t_norms = compute_smooth_normals(t_verts, t_faces)
    for j in range(stride):
        m = _norm3(t_norms[j] + t_norms[n_maj * stride + j])
        t_norms[j] = m
        t_norms[n_maj * stride + j] = m
    for i in range(n_maj + 1):
        a = i * stride
        b = a + n_min
        m = _norm3(t_norms[a] + t_norms[b])
        t_norms[a] = m
        t_norms[b] = m
    parts.append((t_verts, t_uvs, t_norms, t_faces, t_faces, t_faces))

    # 2. Central Medallion Hub (stepped circular disc)
    hub_prof = _circle_profile(24, 1.0, 1.0)
    hub_pts = np.array([
        [0.0, -0.10, 0.0],
        [0.0, -0.05, 0.0],
        [0.0, 0.05, 0.0],
        [0.0, 0.10, 0.0],
    ], dtype=np.float64)
    parts.append(build_loft_tube(hub_pts, hub_prof, [0.14, 0.24, 0.24, 0.14], cap_start=True, cap_end=True, init_up=np.array([1.0, 0.0, 0.0])))

    # 3. 8 Symmetrical Radial Spokes + 8 Spherical Handle Knobs
    spoke_prof = _circle_profile(8, 1.0, 1.0)
    for k in range(8):
        ang = (k / 8.0) * 2.0 * math.pi
        dx, dz = math.cos(ang), math.sin(ang)
        spoke_pts = np.array([
            [dx * 0.16, 0.0, dz * 0.16],
            [dx * 0.56, 0.0, dz * 0.56],
            [dx * 0.86, 0.0, dz * 0.86],
            [dx * 1.06, 0.0, dz * 1.06],
        ], dtype=np.float64)
        parts.append(build_loft_tube(spoke_pts, spoke_prof, [0.052, 0.044, 0.062, 0.046], cap_start=True, cap_end=True, init_up=np.array([0.0, 1.0, 0.0])))

        # Spherical handle knob terminating spoke
        parts.append(build_uv_ellipsoid((dx * 1.12, 0.0, dz * 1.12), (0.115, 0.115, 0.115), 10, 6))

    return merge_parts(parts)


def build_dragon_head() -> MeshPartData:
    """
    13. Mesh_DragonHead.obj
    Sculpted stylized Eastern Anime Dragon Head roaring toward -Z:
    upper cranium + snout + brow ridges + hinged roaring lower jaw + 6 fangs
    + twin S-curved antler horns + swept cheek/whisker fins.
    """
    parts: List[MeshPartData] = []
    oct_prof = _circle_profile(10, 1.0, 0.82, super_exp=0.75)

    # 1. Upper Cranium & Snout (neck z=+0.55 -> brow z=-0.35 -> roaring snout z=-1.32)
    snout_pts = np.array([
        [0.0, 0.14, 0.58],
        [0.0, 0.24, 0.16],
        [0.0, 0.26, -0.30],
        [0.0, 0.20, -0.78],
        [0.0, 0.22, -1.14],
        [0.0, 0.16, -1.36],
    ], dtype=np.float64)
    snout_scales = [
        (0.46, 0.40),
        (0.54, 0.42),
        (0.44, 0.34),
        (0.34, 0.24),
        (0.36, 0.22),
        (0.24, 0.16),
    ]
    parts.append(build_loft_tube(snout_pts, oct_prof, snout_scales, cap_start=True, cap_end=True, flat=False, init_up=np.array([1.0, 0.0, 0.0])))

    # 2. Lower Roaring Jaw (hinged open downward ~28 deg)
    jaw_pts = np.array([
        [0.0, -0.04, 0.25],
        [0.0, -0.14, -0.18],
        [0.0, -0.26, -0.66],
        [0.0, -0.34, -1.04],
        [0.0, -0.30, -1.24],
    ], dtype=np.float64)
    jaw_scales = [(0.38, 0.22), (0.34, 0.20), (0.28, 0.16), (0.24, 0.14), (0.14, 0.10)]
    parts.append(build_loft_tube(jaw_pts, oct_prof, jaw_scales, cap_start=True, cap_end=True, flat=False, init_up=np.array([1.0, 0.0, 0.0])))

    # 3. Sculpted Chin Beard Spine
    chin_pts = np.array([[0.0, -0.36, -0.92], [0.0, -0.52, -0.82], [0.0, -0.68, -0.64]], dtype=np.float64)
    parts.append(build_loft_tube(chin_pts, _circle_profile(6, 1.0, 0.7), [0.10, 0.06, 0.015], init_up=np.array([1.0, 0.0, 0.0])))

    # Symmetrical Paired Left/Right Anatomy (+X built, mirrored to -X)
    fang_prof = _circle_profile(6, 1.0, 1.0)
    horn_prof = _circle_profile(8, 1.0, 0.85)
    fin_prof = [(1.0, 0.0), (0.2, 0.6), (-1.0, 0.0), (0.2, -0.6)]

    # 4. Supraorbital Flared Brow Horn Ridge (+X)
    brow_pts = np.array([
        [0.24, 0.34, -0.82],
        [0.42, 0.46, -0.44],
        [0.54, 0.56, -0.04],
        [0.64, 0.62, 0.34],
    ], dtype=np.float64)
    brow_r = build_loft_tube(brow_pts, horn_prof, [0.08, 0.14, 0.12, 0.03], init_up=np.array([0.0, 1.0, 0.0]))
    parts.extend([brow_r, mirror_part_x(brow_r)])

    # 5. Swept-back S-Curved Antler Horn (+X) + Side Tine Branch
    antler_pts = np.array([
        [0.22, 0.42, 0.02],
        [0.32, 0.64, 0.34],
        [0.40, 0.84, 0.72],
        [0.48, 1.06, 1.08],
        [0.56, 1.28, 1.24],
        [0.52, 1.44, 1.06],
    ], dtype=np.float64)
    antler_r = build_loft_tube(antler_pts, horn_prof, [0.14, 0.12, 0.10, 0.08, 0.055, 0.02], init_up=np.array([1.0, 0.0, 0.0]))
    tine_pts = np.array([[0.36, 0.78, 0.60], [0.58, 0.96, 0.52], [0.72, 1.12, 0.42]], dtype=np.float64)
    tine_r = build_loft_tube(tine_pts, horn_prof, [0.075, 0.045, 0.015], init_up=np.array([0.0, 1.0, 0.0]))
    parts.extend([antler_r, mirror_part_x(antler_r), tine_r, mirror_part_x(tine_r)])

    # 6. Upper & Lower Curved Fangs (+X mirrored to -X)
    up_fang = build_loft_tube(
        np.array([[0.22, 0.08, -1.16], [0.22, -0.05, -1.19], [0.20, -0.18, -1.16]], dtype=np.float64),
        fang_prof,
        [0.052, 0.032, 0.008],
        init_up=np.array([1.0, 0.0, 0.0]),
    )
    lo_fang = build_loft_tube(
        np.array([[0.17, -0.22, -1.04], [0.17, -0.10, -1.06], [0.16, 0.02, -1.03]], dtype=np.float64),
        fang_prof,
        [0.044, 0.026, 0.008],
        init_up=np.array([1.0, 0.0, 0.0]),
    )
    back_fang = build_loft_tube(
        np.array([[0.27, 0.06, -0.78], [0.27, -0.04, -0.79], [0.26, -0.13, -0.77]], dtype=np.float64),
        fang_prof,
        [0.045, 0.028, 0.008],
        init_up=np.array([1.0, 0.0, 0.0]),
    )
    parts.extend([up_fang, mirror_part_x(up_fang), lo_fang, mirror_part_x(lo_fang), back_fang, mirror_part_x(back_fang)])

    # 7. Swept Cheek Whisker / Jaw Fins (+X mirrored)
    fin_upper = build_loft_tube(
        np.array([[0.38, 0.14, -0.12], [0.64, 0.24, 0.28], [0.84, 0.34, 0.74]], dtype=np.float64),
        fin_prof,
        [(0.14, 0.045), (0.11, 0.035), (0.02, 0.01)],
        flat=True,
        init_up=np.array([0.0, 1.0, 0.0]),
    )
    fin_lower = build_loft_tube(
        np.array([[0.34, -0.06, -0.10], [0.58, -0.04, 0.32], [0.76, 0.02, 0.72]], dtype=np.float64),
        fin_prof,
        [(0.12, 0.04), (0.09, 0.03), (0.02, 0.01)],
        flat=True,
        init_up=np.array([0.0, 1.0, 0.0]),
    )
    parts.extend([fin_upper, mirror_part_x(fin_upper), fin_lower, mirror_part_x(fin_lower)])

    return merge_parts(parts)


def build_energy_wing_pair() -> MeshPartData:
    """
    14. Mesh_EnergyWingPair.obj
    Dynamic symmetrical pair of swept stylized anime energy wings with 7 layered
    feather-blade pinions fanning outward & upward per wing.
    """
    wing_parts_right: List[MeshPartData] = []

    # Wing leading arm spar (+X outward, +Y upward arch)
    arm_pts = np.array([
        [0.14, 0.05, 0.0],
        [0.52, 0.42, 0.12],
        [0.98, 0.72, 0.28],
        [1.46, 0.88, 0.46],
    ], dtype=np.float64)
    wing_parts_right.append(build_loft_tube(arm_pts, _circle_profile(8, 1.0, 0.72), [0.10, 0.11, 0.085, 0.045], init_up=np.array([0.0, 0.0, 1.0])))

    # 7 Layered Razor Feather-Blade Pinions
    feather_prof = [(1.0, 0.0), (0.32, 0.85), (-0.42, 0.72), (-1.0, 0.0), (-0.42, -0.72), (0.32, -0.85)]
    feather_specs = [
        # (root_xyz, tip_xyz, mid_arc_offset, width_mid)
        ((1.35, 0.82, 0.42), (2.38, 1.32, 0.82), (0.16, 0.22, 0.05), 0.145),
        ((1.15, 0.74, 0.34), (2.20, 0.98, 0.78), (0.14, 0.15, 0.05), 0.155),
        ((0.94, 0.64, 0.26), (1.96, 0.60, 0.72), (0.12, 0.10, 0.06), 0.155),
        ((0.76, 0.50, 0.20), (1.68, 0.24, 0.65), (0.10, 0.06, 0.06), 0.145),
        ((0.58, 0.36, 0.14), (1.38, -0.08, 0.58), (0.08, 0.03, 0.05), 0.135),
        ((0.40, 0.22, 0.08), (1.06, -0.34, 0.48), (0.05, 0.00, 0.04), 0.125),
        ((0.24, 0.10, 0.04), (0.74, -0.54, 0.36), (0.03, -0.02, 0.03), 0.105),
    ]
    for root_xyz, tip_xyz, mid_off, w_mid in feather_specs:
        r_v = np.array(root_xyz, dtype=np.float64)
        t_v = np.array(tip_xyz, dtype=np.float64)
        m1 = r_v * 0.72 + t_v * 0.28 + np.array(mid_off, dtype=np.float64) * 0.7
        m2 = r_v * 0.44 + t_v * 0.56 + np.array(mid_off, dtype=np.float64)
        m3 = r_v * 0.18 + t_v * 0.82 + np.array(mid_off, dtype=np.float64) * 0.6
        f_pts = np.vstack([r_v, m1, m2, m3, t_v])
        f_scales = [(w_mid * 0.65, 0.028), (w_mid, 0.036), (w_mid * 0.92, 0.032), (w_mid * 0.55, 0.022), (0.010, 0.005)]
        wing_parts_right.append(build_loft_tube(f_pts, feather_prof, f_scales, flat=True, init_up=np.array([0.0, 0.0, 1.0])))

    right_wing = merge_parts(wing_parts_right)
    left_wing = mirror_part_x(right_wing)
    return merge_parts([right_wing, left_wing])


def build_flame_bow() -> MeshPartData:
    """
    15. Mesh_FlameBow.obj
    Sleek curved recurve anime longbow (vertical Y in [-1.68..+1.68]):
    ergonomic grip riser, deep sweeping limbs, forward-curved recurve siyah tips & grip collars.
    """
    n_pts = 43
    ys = np.linspace(-1.66, 1.66, n_pts)
    centers = np.zeros((n_pts, 3), dtype=np.float64)
    scales: List[Tuple[float, float]] = []

    for k, yv in enumerate(ys):
        s = abs(yv) / 1.66  # 0 at grip center, 1 at tips
        # Forward curve at grip (-Z), deep sweeping limb curve (+Z), dramatic forward recurve near tip (-Z)!
        z_main = -0.32 + 0.96 * (s ** 1.55)
        recurve = -0.48 * max(0.0, (s - 0.66) / 0.34) ** 2.0
        centers[k] = [0.0, float(yv), z_main + recurve]

        # Thick sculpted handle riser -> sleek flat-bow limb -> crisp tapered string tip
        if s < 0.14:
            sx, sz = 0.095, 0.125
        else:
            t_limb = (s - 0.14) / 0.86
            sx = 0.092 * (1.0 - 0.72 * t_limb)
            sz = 0.072 * (1.0 - 0.64 * t_limb)
        scales.append((max(0.018, sx), max(0.018, sz)))

    bow_prof = [
        (1.0, 0.0), (0.65, 0.72), (0.0, 1.0), (-0.65, 0.72),
        (-1.0, 0.0), (-0.65, -0.72), (0.0, -1.0), (0.65, -0.72),
    ]
    bow_body = build_loft_tube(
        centers=centers,
        profile_xy=bow_prof,
        radii_or_scales=scales,
        cap_start=True,
        cap_end=True,
        flat=False,
        init_up=np.array([1.0, 0.0, 0.0]),
    )
    # Grip wrap accents (arrow shelf rings)
    c_prof = _circle_profile(12, 1.0, 1.25)
    collar_top = build_loft_tube(np.array([[0.0, 0.18, -0.29], [0.0, 0.26, -0.27]], dtype=np.float64), c_prof, [0.115, 0.105], init_up=np.array([1.0, 0.0, 0.0]))
    collar_bot = build_loft_tube(np.array([[0.0, -0.26, -0.27], [0.0, -0.18, -0.29]], dtype=np.float64), c_prof, [0.105, 0.115], init_up=np.array([1.0, 0.0, 0.0]))
    return merge_parts([bow_body, collar_top, collar_bot])


def build_flame_arrow() -> MeshPartData:
    """
    16. Mesh_FlameArrow.obj
    Razor-sharp stylized anime war arrow aimed forward along -Z:
    cylindrical shaft, broad barbed spear arrowhead & 3 swept fletching feather fins.
    """
    parts: List[MeshPartData] = []
    # 1. Shaft & sculpted nock collar (+1.38 -> -0.88 along Z)
    shaft_pts = np.array([
        [0.0, 0.0, 1.40],
        [0.0, 0.0, 1.33],
        [0.0, 0.0, 1.24],
        [0.0, 0.0, 0.88],
        [0.0, 0.0, 0.42],
        [0.0, 0.0, 0.00],
        [0.0, 0.0, -0.45],
        [0.0, 0.0, -0.80],
        [0.0, 0.0, -0.92],
    ], dtype=np.float64)
    parts.append(build_loft_tube(
        shaft_pts,
        _circle_profile(16, 1.0, 1.0),
        [0.022, 0.062, 0.042, 0.036, 0.036, 0.036, 0.036, 0.056, 0.040],
        init_up=np.array([0.0, 1.0, 0.0]),
    ))

    # 2. Broad Beveled Barbed Spear Arrowhead (z = -0.76 -> -1.62)
    head_prof = [(1.0, 0.0), (0.38, 0.68), (0.0, 1.0), (-0.38, 0.68), (-1.0, 0.0), (-0.38, -0.68), (0.0, -1.0), (0.38, -0.68)]
    head_pts = np.array([
        [0.0, 0.0, -0.74],
        [0.0, 0.0, -0.84],
        [0.0, 0.0, -0.98],
        [0.0, 0.0, -1.18],
        [0.0, 0.0, -1.40],
        [0.0, 0.0, -1.56],
        [0.0, 0.0, -1.64],
    ], dtype=np.float64)
    head_scales = [(0.19, 0.026), (0.28, 0.052), (0.23, 0.056), (0.16, 0.042), (0.088, 0.026), (0.034, 0.012), (0.006, 0.004)]
    parts.append(build_loft_tube(head_pts, head_prof, head_scales, flat=True, init_up=np.array([1.0, 0.0, 0.0])))

    # 3. 3 Swept Feather Fletching Fins spaced at 120 degrees
    fin_prof = [(1.0, 0.0), (0.3, 0.85), (-0.4, 0.75), (-1.0, 0.0), (-0.4, -0.75), (0.3, -0.85)]
    for k in range(3):
        ang = (k / 3.0) * 2.0 * math.pi + math.radians(30.0)
        ux, uy = math.cos(ang), math.sin(ang)
        rad_dir = np.array([ux, uy, 0.0], dtype=np.float64)
        fin_pts = np.array([
            [ux * 0.04, uy * 0.04, 0.68],
            [ux * 0.11, uy * 0.11, 0.84],
            [ux * 0.19, uy * 0.19, 1.04],
            [ux * 0.23, uy * 0.23, 1.24],
            [ux * 0.16, uy * 0.16, 1.38],
        ], dtype=np.float64)
        fin_scales = [(0.028, 0.010), (0.068, 0.014), (0.092, 0.014), (0.074, 0.011), (0.012, 0.005)]
        parts.append(build_loft_tube(fin_pts, fin_prof, fin_scales, flat=True, init_up=rad_dir))

    return merge_parts(parts)


def build_shrine_torii() -> MeshPartData:
    """
    17. Mesh_ShrineTorii.obj
    Iconic stylized Japanese Torii / Malevolent Shrine gate silhouette (upright on Y=0):
    twin inward-leaning cylindrical pillars + base plinths + nuki tie beam + center tablet
    + dramatic upward-curving Kasagi & Shimaki roof crossbeams.
    """
    parts: List[MeshPartData] = []
    pillar_prof = _circle_profile(16, 1.0, 1.0)
    oct_prof = _circle_profile(8, 1.0, 1.0)
    rect_chamfer = [
        (1.0, 0.72), (0.72, 1.0), (-0.72, 1.0), (-1.0, 0.72),
        (-1.0, -0.72), (-0.72, -1.0), (0.72, -1.0), (1.0, -0.72),
    ]

    # 1. Twin slightly inward-leaning Pillars (Hashira) + Kamebara stone plinths (+X mirrored to -X)
    pillar_r = build_loft_tube(
        np.array([
            [0.86, 0.00, 0.0],
            [0.85, 0.45, 0.0],
            [0.81, 1.40, 0.0],
            [0.77, 2.34, 0.0],
        ], dtype=np.float64),
        pillar_prof,
        [0.145, 0.138, 0.128, 0.118],
        init_up=np.array([0.0, 0.0, 1.0]),
    )
    plinth_r = build_loft_tube(
        np.array([
            [0.86, 0.00, 0.0],
            [0.86, 0.24, 0.0],
            [0.85, 0.34, 0.0],
        ], dtype=np.float64),
        oct_prof,
        [0.24, 0.21, 0.15],
        flat=True,
        init_up=np.array([0.0, 0.0, 1.0]),
    )
    parts.extend([pillar_r, mirror_part_x(pillar_r), plinth_r, mirror_part_x(plinth_r)])

    # 2. Lower Tie Beam (Nuki) piercing both pillars with protruding ends + wedge collars
    nuki_pts = np.array([[-1.24, 1.74, 0.0], [-0.80, 1.74, 0.0], [0.80, 1.74, 0.0], [1.24, 1.74, 0.0]], dtype=np.float64)
    parts.append(build_loft_tube(nuki_pts, rect_chamfer, [(0.045, 0.070), (0.068, 0.095), (0.068, 0.095), (0.045, 0.070)], flat=True, init_up=np.array([0.0, 1.0, 0.0])))

    # 3. Dramatic Upward-Sweeping Lower Beam (Shimaki)
    n_arc = 19
    xs_shim = np.linspace(-1.42, 1.42, n_arc)
    shim_pts = np.zeros((n_arc, 3), dtype=np.float64)
    shim_scales: List[Tuple[float, float]] = []
    for k, xv in enumerate(xs_shim):
        s = abs(xv) / 1.42
        sori = 0.26 * (s ** 2.4)
        shim_pts[k] = [float(xv), 2.26 + sori, 0.0]
        shim_scales.append((0.12 - 0.025 * s, 0.095 - 0.025 * s))
    parts.append(build_loft_tube(shim_pts, rect_chamfer, shim_scales, flat=True, init_up=np.array([0.0, 1.0, 0.0])))

    # 4. Grand Curved Roof Crown (Kasagi) overhanging Shimaki with sharp upturned horn wings
    kasagi_prof = [(1.0, -0.5), (0.55, 1.0), (-0.55, 1.0), (-1.0, -0.5), (-0.85, -1.0), (0.85, -1.0)]
    n_kas = 23
    xs_kas = np.linspace(-1.72, 1.72, n_kas)
    kas_pts = np.zeros((n_kas, 3), dtype=np.float64)
    kas_scales: List[Tuple[float, float]] = []
    for k, xv in enumerate(xs_kas):
        s = abs(xv) / 1.72
        sori = 0.42 * (s ** 2.35)
        kas_pts[k] = [float(xv), 2.44 + sori, 0.0]
        kas_scales.append((0.165 - 0.03 * s, 0.115 + 0.02 * s))
    parts.append(build_loft_tube(kas_pts, kasagi_prof, kas_scales, flat=True, init_up=np.array([0.0, 1.0, 0.0])))

    # 5. Center Tablet Strut (Gakuzuka) between Nuki (y=1.74) and Shimaki (y=2.26)
    tablet_pts = np.array([[0.0, 1.78, 0.0], [0.0, 2.02, 0.0], [0.0, 2.24, 0.0]], dtype=np.float64)
    parts.append(build_loft_tube(tablet_pts, rect_chamfer, [(0.11, 0.14), (0.125, 0.165), (0.11, 0.14)], flat=True, init_up=np.array([0.0, 0.0, 1.0])))

    return merge_parts(parts)


# =============================================================================
# OBJ SERIALIZATION, STRICT GEOMETRY AUDIT & 5x4 PREVIEW RENDERER
# =============================================================================

def write_obj(out_path: Path, object_name: str, part: MeshPartData) -> None:
    verts, uvs, norms, faces, f_uvs, f_norms = part
    out_path.parent.mkdir(parents=True, exist_ok=True)
    lines: List[str] = [
        f"# Anime Multiverse Squad - VFX Mesh: {object_name}",
        f"# Vertices: {len(verts)}, Triangles: {len(faces)}",
        f"o {object_name}",
    ]
    for vx, vy, vz in verts:
        lines.append(f"v {vx:.6f} {vy:.6f} {vz:.6f}")
    for u, v in uvs:
        lines.append(f"vt {_clamp01(float(u)):.6f} {_clamp01(float(v)):.6f}")
    for nx, ny, nz in norms:
        lines.append(f"vn {nx:.6f} {ny:.6f} {nz:.6f}")
    for (v0, v1, v2), (t0, t1, t2), (n0, n1, n2) in zip(faces, f_uvs, f_norms):
        lines.append(f"f {v0 + 1}/{t0 + 1}/{n0 + 1} {v1 + 1}/{t1 + 1}/{n1 + 1} {v2 + 1}/{t2 + 1}/{n2 + 1}")
    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def verify_obj_file(path: Path) -> Tuple[int, int, Tuple[float, float]]:
    """Strict parse check: valid indices, UV strictly in [0,1], valid unit normals, non-degenerate tris, 350..2800 tris."""
    v_list: List[Vec3] = []
    vt_list: List[Vec2] = []
    vn_list: List[Vec3] = []
    f_tris: List[Tuple[TriIdx, TriIdx, TriIdx]] = []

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
            f_tris.append((tri[0], tri[1], tri[2]))

    tri_cnt = len(f_tris)
    assert 350 <= tri_cnt <= 2800, f"Triangle count {tri_cnt} outside [350, 2800] in {path.name}"
    vt_arr = np.asarray(vt_list, dtype=np.float64)
    u_min, u_max = float(vt_arr.min()), float(vt_arr.max())
    assert u_min >= -1e-6 and u_max <= 1.0 + 1e-6, f"UV out of [0,1] in {path.name}"

    v_arr = np.asarray(v_list, dtype=np.float64)
    vn_arr = np.asarray(vn_list, dtype=np.float64)
    vn_lens = np.linalg.norm(vn_arr, axis=-1)
    assert float(vn_lens.min()) > 0.99 and float(vn_lens.max()) < 1.01, f"Non-unit normal in {path.name}"

    signed_vol = 0.0
    for (v0, _, n0), (v1, _, n1), (v2, _, n2) in f_tris:
        p0, p1, p2 = v_arr[v0], v_arr[v1], v_arr[v2]
        fn = np.cross(p1 - p0, p2 - p0)
        area2 = float(np.linalg.norm(fn))
        assert area2 > 1e-10, f"Degenerate zero-area triangle in {path.name}"
        signed_vol += float(np.dot(p0, fn)) / 6.0
        for ni in (n0, n1, n2):
            assert float(np.dot(fn / area2, vn_arr[ni])) > 0.0, f"Normal opposes triangle winding in {path.name}"

    assert signed_vol > 0.0, f"Expected positive outward signed volume in {path.name}, got {signed_vol}"
    return len(v_list), tri_cnt, (u_min, u_max)


def render_mesh_preview_sheet(
    specs: Sequence[Tuple[str, np.ndarray, Sequence[TriIdx], str, Tuple[float, float, float], Tuple[float, float]]]
) -> None:
    """Render a crisp 5x4 shaded + subtle wireframe contact sheet for all 17 meshes."""
    fig = plt.figure(figsize=(24, 19), dpi=130, facecolor="#0B0F19")
    fig.suptitle(
        "Anime Multiverse Squad — 17 Procedural UV-Mapped 3D VFX Meshes (Shaded + Wireframe)",
        color="#F1F5F9",
        fontsize=20,
        fontweight="bold",
        y=0.975,
    )

    light_dir = np.array([0.42, -0.58, 0.70], dtype=np.float64)
    light_dir /= np.linalg.norm(light_dir)

    for idx, (fname, verts, faces, subtitle, rgb_col, (elev_deg, azim_deg)) in enumerate(specs):
        ax = fig.add_subplot(4, 5, idx + 1, projection="3d", facecolor="#121826")
        disp = np.column_stack([verts[:, 0], -verts[:, 2], verts[:, 1]]).astype(np.float64)
        disp -= (disp.max(axis=0) + disp.min(axis=0)) * 0.5

        poly_verts: List[np.ndarray] = []
        face_colors: List[Tuple[float, float, float, float]] = []
        base_rgb = np.array(rgb_col, dtype=np.float64)

        for i0, i1, i2 in faces:
            p0, p1, p2 = disp[i0], disp[i1], disp[i2]
            fn = np.cross(p1 - p0, p2 - p0)
            ln = float(np.linalg.norm(fn))
            unit = fn / ln if ln > 1e-8 else np.array([0.0, 0.0, 1.0])
            diff = max(0.0, float(np.dot(unit, light_dir)))
            rim = max(0.0, float(np.dot(unit, np.array([-0.5, 0.6, 0.3])))) * 0.25
            shaded = np.clip(base_rgb * (0.30 + 0.72 * diff + rim), 0.0, 1.0)
            poly_verts.append(np.vstack([p0, p1, p2]))
            face_colors.append((float(shaded[0]), float(shaded[1]), float(shaded[2]), 0.94))

        coll = Poly3DCollection(
            poly_verts,
            facecolors=face_colors,
            edgecolors=(0.82, 0.92, 1.0, 0.24),
            linewidths=0.35,
        )
        ax.add_collection3d(coll)

        max_rad = max(0.6, float(np.max(np.abs(disp))))
        ax.set_xlim(-max_rad * 1.02, max_rad * 1.02)
        ax.set_ylim(-max_rad * 1.02, max_rad * 1.02)
        ax.set_zlim(-max_rad * 1.02, max_rad * 1.02)
        ax.set_box_aspect([1.0, 1.0, 1.0])
        ax.view_init(elev=elev_deg, azim=azim_deg)
        ax.set_axis_off()
        ax.set_title(
            f"{idx + 1}. {fname}\n{len(faces)} tris  |  {subtitle}",
            color="#E2E8F0",
            fontsize=10.5,
            fontweight="bold",
            pad=5,
        )

    # Fill slots 18..20 cleanly with summary badge
    for empty_i in range(len(specs), 20):
        ax = fig.add_subplot(4, 5, empty_i + 1, facecolor="#0E1320")
        ax.set_xticks([])
        ax.set_yticks([])
        for spine in ax.spines.values():
            spine.set_edgecolor("#1E293B")
        if empty_i == len(specs):
            total_tris = sum(len(s[2]) for s in specs)
            summary = (
                "VFX MESH PACK SUMMARY\n\n"
                f"Total Meshes: {len(specs)} / 17\n"
                f"Total Triangles: {total_tris:,}\n"
                "UV Bounds: Strictly [0.0, 1.0]\n"
                "Winding: 100% Outward (+Vol)\n"
                "Normals: Smooth / Crisp Creases\n"
                "Target: Roblox Studio MeshPart"
            )
            ax.text(0.5, 0.5, summary, ha="center", va="center", color="#94A3B8", fontsize=11, family="monospace")

    plt.tight_layout(rect=[0.01, 0.01, 0.99, 0.945])
    fig.savefig(PREVIEW_PATH, facecolor=fig.get_facecolor(), dpi=130)
    plt.close(fig)


def main() -> None:
    MESH_DIR.mkdir(parents=True, exist_ok=True)
    catalog = [
        # Core Energy & Slash (8)
        ("Mesh_VortexTornado.obj", build_vortex_tornado, "4-Rib Helical Funnel", (0.22, 0.72, 0.96), (22, 42)),
        ("Mesh_EnergyTube.obj", build_energy_tube, "36x16 Beam Jacket", (0.16, 0.80, 0.96), (24, 38)),
        ("Mesh_HalfDome.obj", build_half_dome, "40x18 Hollow Dome", (0.48, 0.36, 0.96), (22, 42)),
        ("Mesh_SlashCrescent.obj", build_slash_crescent, "115-deg Razor Arc", (0.94, 0.34, 0.42), (38, 45)),
        ("Mesh_SlashWaveWide.obj", build_slash_wave_wide, "165-deg Emperor Wake", (0.86, 0.24, 0.36), (38, 42)),
        ("Mesh_RazorDisc.obj", build_razor_disc, "16-Tooth Ki Disc", (0.96, 0.72, 0.22), (34, 42)),
        ("Mesh_CursedSpike.obj", build_cursed_spike, "Faceted Thorn Spike", (0.56, 0.30, 0.86), (18, 36)),
        ("Mesh_SpaceTear.obj", build_space_tear, "Twisted Reality Rift", (0.78, 0.26, 0.82), (24, 52)),
        # Canon Signature Hero Meshes (9)
        ("Mesh_GiantFist.obj", build_giant_fist, "Clenched Red Roc Fist", (0.94, 0.42, 0.26), (24, -48)),
        ("Mesh_GiantPalm.obj", build_giant_palm, "Open Gigantesco Hand", (0.92, 0.62, 0.54), (18, -68)),
        ("Mesh_EnergyBlade.obj", build_energy_blade, "Beveled Anime Sword", (0.28, 0.78, 0.98), (18, 36)),
        ("Mesh_DharmaWheel.obj", build_dharma_wheel, "8-Handled Dharma Wheel", (0.92, 0.76, 0.28), (34, 24)),
        ("Mesh_DragonHead.obj", build_dragon_head, "Roaring Eastern Dragon", (0.92, 0.36, 0.24), (18, 62)),
        ("Mesh_EnergyWingPair.obj", build_energy_wing_pair, "7-Feather Energy Wings", (0.96, 0.56, 0.22), (20, -68)),
        ("Mesh_FlameBow.obj", build_flame_bow, "Recurve Kamino Bow", (0.96, 0.40, 0.18), (14, 14)),
        ("Mesh_FlameArrow.obj", build_flame_arrow, "Barbed Fletched Arrow", (0.96, 0.50, 0.22), (26, -42)),
        ("Mesh_ShrineTorii.obj", build_shrine_torii, "Malevolent Shrine Gate", (0.76, 0.20, 0.26), (18, -32)),
    ]

    preview_specs: List[Tuple[str, np.ndarray, Sequence[TriIdx], str, Tuple[float, float, float], Tuple[float, float]]] = []
    for fname, builder, desc, col, view_angles in catalog:
        part = builder()
        out_path = MESH_DIR / fname
        write_obj(out_path, fname.replace(".obj", ""), part)
        v_cnt, tri_cnt, uv_range = verify_obj_file(out_path)
        print(f"[OK] {fname:28s} {v_cnt:4d} verts | {tri_cnt:4d} tris | UV [{uv_range[0]:.2f}, {uv_range[1]:.2f}]")
        preview_specs.append((fname, part[0], part[3], desc, col, view_angles))

    render_mesh_preview_sheet(preview_specs)
    print(f"[OK] Saved 5x4 mesh contact sheet -> {PREVIEW_PATH}")


if __name__ == "__main__":
    main()
