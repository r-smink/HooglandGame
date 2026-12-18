# World format

Contract between the map pipeline (Python), the bake step and the game. Positions are in meters:
x east, y up, z south. Chunk (cx, cz) covers x from cx*256 to cx*256+256, z likewise. The ground is flat at y 0.

## Python modules in tools/mapgen/mapgen
Each module exposes the functions below. `meshes` is a `defaultdict(Mesh)` keyed by material name,
`box` is the chunk as a shapely box. Everything is in world coordinates, export shifts it to the chunk.

| Module | Functions |
|---|---|
| `roads` | `build_roads(osm) -> list[Road]`, `footprint(road)`, `build_layers(roads, urban) -> list[Layer]`, `find_junctions(roads) -> dict[int, Junction]`, `build_markings(roads, junctions, osm) -> (white, red)` polygon lists, `build_name_signs(roads, junctions, blocked) -> list[sign]`, `build_streets(roads, osm) -> dict` |
| `landcover` | `urban_area(osm)`, `build_layers(osm) -> list[Layer]`, `Water(osm, roads)` with `.shape` and `.add_chunk(box, meshes)`, `Barriers(osm, roads)` with `.add_chunk(box, meshes)`, `add_extras_chunk(osm_extras, box, meshes)` for pitch lines, rails and bridge rails |
| `buildings` | `Buildings()` with `.footprints` (list of polygons) and `.add_chunk(key, meshes)`, key is (cx, cz), each building belongs to the chunk of its centroid |
| `props` | `build_props(osm, roads, blocked, urban) -> dict[key, dict[str, list[[x, y, z, yaw, scale]]]]` in world coordinates |
| `minimap` | `render(layers, water, footprints, path) -> dict` with the image bounds |

`Road` has: id, kind (highway tag), name, line, refs, tags, lanes, oneway, width, material, is_bridge, is_roundabout, is_car.

## Materials
Ground, shaded from world position, no uv: `asphalt, klinker, concrete, gravel, cycle_red, tiles, parking, grass,
meadow, farmland, forest_floor, garden, shrub_floor, sand, turf, ballast, dirt, curb`.
Flat colors: `marking_white, marking_red, rail, metal, wood, hedge, brick_wall`.
- `water`: surface at y -0.45, no collision.
- Buildings with their own look add 1024 * style to uv2.x of `facade`: material 0 brick, 1 plaster, 2 wood, 3 panels, plus 4 for dark frames, plus 8 or 16 for a shop front with a dark or light sign band. `roof_tile`: uv2.x = 1 is thatch.
- `facade`: uv = (meters along the wall, height), uv2 = (wall width, eave height), color rgb = brick color,
  alpha = kind: 0.0 no windows, 0.5 industrial, 1.0 house or flat. Windows and doors are drawn by the shader.
- `roof_tile`: uv = (meters along the ridge, meters up the slope), color = tile color. `roof_flat`: color only.

No collision: `water, marking_white, marking_red`. All other materials collide.
Heights: roads 0, sidewalks and footways 0.08 with skirts, markings 0.012, water bed down to -1.6.

## Chunk files (build/world/)
`chunk_<cx>_<cz>.json`:
```
{"surfaces": {"asphalt": {"vertices": 10, "indices": 12, "offset": 0}},
 "props": {"tree_a": [[x, y, z, yaw, scale]]},
 "signs": [{"x": 1.0, "z": 2.0, "boards": [{"text": "Hamseweg", "yaw": 0.5}]}]}
```
`chunk_<cx>_<cz>.bin`: per surface from its byte offset, little endian: positions float32x3, normals float32x3,
uv float32x2, uv2 float32x2, color float32x4, indices int32. Props and signs are relative to the chunk origin.
The bake step writes `res://world/generated/chunk_<cx>_<cz>.scn`.
Sign yaw turns a board that runs along local +X to run along its street.

## Global files in res://world/generated/
- `world.json`: `{"bounds": [x0, z0, x1, z1], "chunks": [[cx, cz]], "minimap": {"bounds": [x0, z0, x1, z1]},
  "places": [{"name": "Hoogland centrum", "x": 0, "z": 0, "yaw": 0}]}`, places double as teleport targets and spawn (first one)
- `streets.json`: `{"streets": [{"name": "", "kind": "", "points": [[x, z]]}], "districts": [{"name": "", "rings": [[[x, z]]]}]}`
- `minimap.png`: north up, 1 pixel per meter

## Props in res://world/props/
One `<name>.res` ArrayMesh per prop, standing on y 0, front towards -Z. Names: `tree_a, tree_b, tree_c, shrub, street_lamp,
traffic_light, bench, bin, bollard, post_box, bus_stop, power_tower, sign_post, sign_board` (sign_board: 1 x 0.2 m, centered).
`res://world/props/props.json`: per prop `{"view_distance": 300, "collider": {"radius": 0.2, "height": 4.0}}`, collider optional.
Materials: `res://world/materials/<material>.tres`.
