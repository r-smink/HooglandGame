"""Polygon helpers, ground layers and a small triangle mesh builder."""

from __future__ import annotations

from dataclasses import dataclass

import mapbox_earcut as earcut
import numpy as np
import shapely
from shapely.geometry import MultiPolygon, Polygon

GRID = 0.01
MIN_AREA = 0.02


@dataclass
class Layer:
    """A ground surface. Earlier layers in the list cut holes in later ones."""

    material: str
    shape: object
    height: float = 0.0


def polygons(shape) -> list[Polygon]:
    """Return all usable polygons in any geometry."""
    if shape is None or shape.is_empty:
        return []
    if isinstance(shape, Polygon):
        return [shape] if shape.area > MIN_AREA else []
    if hasattr(shape, "geoms"):
        return [p for part in shape.geoms for p in polygons(part)]
    return []


def union(shapes):
    shapes = [s for s in shapes if s is not None and not s.is_empty]
    return shapely.union_all(shapes, grid_size=GRID) if shapes else MultiPolygon()


def difference(a, b):
    return a if a.is_empty or b.is_empty else shapely.difference(a, b, grid_size=GRID)


def intersection(a, b):
    return MultiPolygon() if a.is_empty or b.is_empty else shapely.intersection(a, b, grid_size=GRID)


def triangulate(polygon: Polygon) -> tuple[np.ndarray, np.ndarray]:
    """Return 2D points and triangle indices of a polygon."""
    rings = [np.asarray(polygon.exterior.coords)[:-1, :2]]
    rings += [np.asarray(r.coords)[:-1, :2] for r in polygon.interiors]
    points = np.vstack(rings)
    ends = np.cumsum([len(r) for r in rings]).astype(np.uint32)
    return points, np.asarray(earcut.triangulate_float64(points, ends)).reshape(-1, 3)


class Mesh:
    """Collects triangles of one material in game coordinates.

    add() fixes the winding from the normals: Godot sees clockwise triangles as front faces.
    """

    def __init__(self) -> None:
        self.parts: list[tuple[np.ndarray, ...]] = []
        self.count = 0

    def add(self, points, normals, triangles, uv=None, uv2=None, color=None) -> None:
        points = np.asarray(points, float)
        triangles = np.array(triangles, np.int64).reshape(-1, 3)
        if len(triangles) == 0:
            return
        n = len(points)
        normals = np.broadcast_to(np.asarray(normals, float), (n, 3))
        a, b, c = (points[triangles[:, i]] for i in range(3))
        wrong = np.einsum("ij,ij->i", np.cross(b - a, c - a), normals[triangles[:, 0]]) > 0
        triangles[wrong] = triangles[wrong][:, [0, 2, 1]]

        def fill(value, width):
            return np.zeros((n, width)) if value is None else np.broadcast_to(np.asarray(value, float), (n, width))

        self.parts.append((points, normals, fill(uv, 2), fill(uv2, 2),
                           np.ones((n, 4)) if color is None else fill(color, 4), triangles + self.count))
        self.count += n

    def add_flat(self, shape, height: float, color=None) -> None:
        """Add polygons as horizontal surfaces."""
        for polygon in polygons(shape):
            points, triangles = triangulate(polygon)
            self.add(np.column_stack([points[:, 0], np.full(len(points), height), points[:, 1]]),
                     (0, 1, 0), triangles, color=color)

    def add_heights(self, shape, height_of, color=None) -> None:
        """Add polygons with a height per point. height_of maps an (n, 2) array to n heights."""
        for polygon in polygons(shape):
            points, triangles = triangulate(polygon)
            vertices = np.column_stack([points[:, 0], height_of(points), points[:, 1]])
            # Flat shaded, so every triangle has its own normal.
            corners = vertices[triangles].reshape(-1, 3)
            normals = np.cross(corners[1::3] - corners[0::3], corners[2::3] - corners[0::3])
            length = np.linalg.norm(normals, axis=1)
            keep = length > 1e-6
            normals = normals[keep] / length[keep, None]
            normals[normals[:, 1] < 0] *= -1
            corners = corners[np.repeat(keep, 3)]
            self.add(corners, np.repeat(normals, 3, axis=0), np.arange(len(corners)), color=color)

    def add_skirt(self, shape, top: float, bottom: float, color=None) -> None:
        """Add vertical sides around polygons, facing outwards."""
        for polygon in polygons(shape):
            polygon = shapely.geometry.polygon.orient(polygon)
            for ring in [polygon.exterior, *polygon.interiors]:
                p = np.asarray(ring.coords)[:, :2]
                a, b = p[:-1], p[1:]
                length = np.linalg.norm(b - a, axis=1)
                keep = length > 1e-3
                a, b, length = a[keep], b[keep], length[keep]
                along, n = b - a, len(a)
                normal = np.column_stack([along[:, 1], np.zeros(n), -along[:, 0]]) / length[:, None]
                low, high = np.full(n, bottom), np.full(n, top)
                quad = np.stack([
                    np.column_stack([a[:, 0], low, a[:, 1]]), np.column_stack([b[:, 0], low, b[:, 1]]),
                    np.column_stack([b[:, 0], high, b[:, 1]]), np.column_stack([a[:, 0], high, a[:, 1]])], axis=1)
                index = np.arange(n)[:, None] * 4
                self.add(quad.reshape(-1, 3), np.repeat(normal, 4, axis=0),
                         np.vstack([index + [0, 1, 2], index + [0, 2, 3]]), color=color)

    def arrays(self, origin: tuple[float, float]) -> tuple[np.ndarray, ...]:
        """Return points, normals, uv, uv2, color and triangles relative to a chunk origin."""
        points, normals, uv, uv2, color, triangles = (np.vstack(group) for group in zip(*self.parts))
        points = points - [origin[0], 0.0, origin[1]]
        return (*(a.astype("<f4") for a in (points, normals, uv, uv2, color)), triangles.astype("<i4"))
