<div align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/hero-dark.svg" />
    <source media="(prefers-color-scheme: light)" srcset="docs/images/hero-light.svg" />
    <img src="docs/images/hero-light.svg" alt="Goose Feather. One texture. Every colour." width="100%" />
  </picture>
  <p>Modular palette extraction, interactive index picking, and zero-disk runtime palette tinting for Godot 4.</p>

  <p>
    <img src="https://img.shields.io/badge/Godot-4.8-478CBF?logo=godotengine&logoColor=white&style=flat&labelColor=1D1D1F&color=0071E3" alt="Godot 4.8" />
    <img src="https://img.shields.io/badge/Language-GDScript%20%2B%20GDShader-355570?style=flat&labelColor=1D1D1F&color=0071E3" alt="GDScript + GDShader" />
    <img src="https://img.shields.io/badge/Version-0.1.0-blue?style=flat&labelColor=1D1D1F&color=0071E3" alt="Version 0.1.0" />
    <img src="https://img.shields.io/badge/License-MIT-green?style=flat&labelColor=1D1D1F&color=0071E3" alt="MIT License" />
    <img src="https://img.shields.io/badge/Status-Active%20Development-success?style=flat&labelColor=1D1D1F&color=0071E3" alt="Status" />
  </p>

  <br />

  <img src="docs/images/use_cases_demo.png" alt="Goose Feather Runtime Use Cases Demo" width="760" />
  <p><em>Runtime use cases: RPG inventory UI tinting, animated elemental campfires, and enemy variants from single base textures.</em></p>
</div>

---

## Overview

**Goose Feather** eliminates the need to duplicate sprite sheets or UI assets for color variants in Godot 4. It extracts unique opaque colors from any `Texture2D` or `SpriteFrames` into `N × 1` palette PNGs organized per texture folder, lets you paint single or multi-color layers in an interactive Editor Dock, and applies luminance-preserving shader tints at runtime without touching disk.

Everything—core scripts, 2D/3D shaders, editor UI, custom SVG icons, and the test suite—is self-contained inside `addons/goose_feather/` for drop-in portability across projects.

---

## Key Features

- <img src="addons/goose_feather/icons/palette_extract.svg" width="16" height="16" alt="" /> **Lossless Palette Extraction:** `GoosePaletteExtractor` reads uncompressed source PNGs from disk when available (avoiding VRAM S3TC compression artifacts) and scans all frames of `SpriteFrames` for animated sprites.
- <img src="addons/goose_feather/icons/goose_feather.svg" width="16" height="16" alt="" /> **Per-Texture Palette Folders & Asset References:** `Extract & Save` writes `palette_base.png` and `<variant>.png` to `res://assets/palettes/<subpath>/<texture_name>/`. Updating a saved palette PNG reloads it with `CACHE_MODE_REPLACE` so every node referencing it updates automatically.
- <img src="addons/goose_feather/icons/palette_layer.svg" width="16" height="16" alt="" /> **Multi-Color & Layered Palettes:** Assign independent colors to different palette indices in the dock, merge multiple saved mod palettes (`Layer` / `apply_multi_palette()`), and enforce folder scoping per texture.
- **2D, 3D, UI & Custom Node Support:** Works on `Sprite2D`, `AnimatedSprite2D`, `TextureRect`, `TextureButton`, `TouchScreenButton`, `NinePatchRect`, `Polygon2D`, `Line2D`, `PointLight2D`, `Sprite3D`, `AnimatedSprite3D`, `MeshInstance3D`, and custom user nodes exposing `texture`, `texture_normal`, or `albedo_texture`.
- **Inspector & Live Viewport Sync:** `GoosePaletteInspectorPlugin` injects a `TINTED` / `Original` status badge, folder palette loader, and quick actions directly alongside texture properties, while the dock auto-loads selected scene nodes without overwriting existing tints.
- <img src="addons/goose_feather/icons/palette_clear.svg" width="16" height="16" alt="" /> **Adaptive Tolerance:** `GoosePaletteTint.get_recommended_tolerance()` automatically adapts `color_tolerance` (`0.05` for `AnimatedSprite2D`/`AnimatedSprite3D`, `0.045` for `AtlasTexture`/`CompressedTexture2D`, `0.02` otherwise).

---

## Visual Showcase

| 2D Nodes (Original \| Tinted) | 3D Nodes (Original \| Tinted) |
| :---: | :---: |
| ![2D Test Suite](docs/images/test_suite_2d.png) | ![3D Test Suite](docs/images/test_suite_3d.png) |

> *Tip:* Open `res://addons/goose_feather/tests/palette_tint_test.tscn` in the Godot Editor (2D or 3D tab) to inspect all pairs live without launching the game. *(Record a short GIF of the interactive pixel picker in `GoosePaletteDock` if you want to showcase editor workflow.)*

---

## Installation

1. Copy `addons/goose_feather/` into your Godot 4 project's `addons/` directory.
2. Open **Project → Project Settings → Plugins** and enable **Goose Feather**.
3. The **Goose Feather** dock opens in the right-hand dock slot (`DOCK_SLOT_RIGHT_UL`).

---

## Usage & Examples

### 1. Single-Color Runtime Tint (`set_tint`)

Auto-extracts and caches the palette on first call if `palette_texture` is omitted, and auto-attaches the 2D (`canvas_item`) or 3D (`spatial`) `ShaderMaterial` if the target node has none:

```gdscript
# Auto-resolve palette and adaptive tolerance
GoosePaletteTint.set_tint(sprite, [1, 2], Color(1.0, 0.25, 0.25, 1.0), 0.85)

# With an explicit pre-saved palette PNG
const STAFF_BASE := preload("res://assets/palettes/weapons/wpn_staff_blue/palette_base.png")
GoosePaletteTint.set_tint(sprite, [1, 2], Color(0.2, 0.8, 1.0, 1.0), 0.90, -1.0, STAFF_BASE)
```

### 2. Reference-Based Multi-Color & Layered Palettes

```gdscript
# Apply a saved N x 1 mod palette by reference
const FIRE_MOD := preload("res://assets/palettes/props/campfire_16x16/arcane_flame.png")
GoosePaletteTint.apply_palette(campfire, FIRE_MOD, null, 0.90)

# Merge multiple mod palettes in order (later opaque indices override earlier ones)
GoosePaletteTint.apply_multi_palette(hero_sprite, [ARMOR_MOD, WEAPON_MOD], null, 0.90)

# Clear the Goose Feather shader from any 2D or 3D node
GoosePaletteTint.clear_tint(sprite)
```

### API Reference (`GoosePaletteTint`)

| Method | Parameters & Defaults | Description |
| :--- | :--- | :--- |
| `set_tint` | `(target: Node, indexes_to_change: Array, tint: Color, strength: float = 0.85, tolerance: float = -1.0, palette_texture: Texture2D = null)` | Tints up to `32` (`MAX_ACTIVE_INDICES`) palette indices while preserving luminance and alpha. |
| `apply_palette` | `(target: Node, mod_palette: Texture2D, base_palette: Texture2D = null, strength: float = 0.85, tolerance: float = -1.0)` | Applies a multi-color `N × 1` mod palette PNG by reference (validating folder ownership when loaded from disk). |
| `apply_multi_palette` | `(target: Node, mod_palettes: Array[Texture2D], base_palette: Texture2D = null, strength: float = 0.85, tolerance: float = -1.0)` | Merges an ordered array of mod palettes and applies the result to `target`. |
| `get_recommended_tolerance` | `(target: Node, explicit_tolerance: float = -1.0) -> float` | Returns `explicit_tolerance` if `>= 0.0`, else `0.05` (animated), `0.045` (atlas/compressed), or `0.02`. |
| `resolve_texture` | `(target: Node) -> Texture2D` | Resolves the primary `Texture2D` from built-in 2D/3D nodes or custom nodes. |
| `clear_tint` | `(target: Node) -> void` | Clears `material` (2D) or `material_override` (3D). |

---

## Project Structure

```text
goose-feather/
├── README.md
├── project.godot
├── docs/
│   └── images/
│       ├── test_suite_2d.png
│       ├── test_suite_3d.png
│       └── use_cases_demo.png
└── addons/
    └── goose_feather/
        ├── plugin.cfg
        ├── goose_feather.gd                  # EditorPlugin entry point
        ├── core/
        │   ├── palette_data.gd               # GoosePaletteData Resource
        │   ├── palette_extractor.gd          # GoosePaletteExtractor (PNG & SpriteFrames)
        │   ├── palette_generator.gd          # GoosePaletteGenerator (per-texture folders & merge)
        │   └── palette_tint.gd               # GoosePaletteTint runtime & editor API
        ├── editor/
        │   ├── palette_dock.tscn             # GoosePaletteDock UI
        │   ├── palette_dock.gd
        │   └── palette_inspector_plugin.gd   # GoosePaletteInspectorPlugin
        ├── icons/
        │   ├── goose_feather.svg
        │   ├── palette_extract.svg
        │   ├── palette_layer.svg
        │   └── palette_clear.svg
        ├── shaders/
        │   ├── palette_indexed_tint.gdshader     # 2D canvas_item shader
        │   └── palette_indexed_tint_3d.gdshader  # 3D spatial shader
        └── tests/
            ├── palette_tint_test.tscn        # 2D & 3D Original vs. Tinted suite
            ├── palette_tint_test.gd
            ├── use_cases_demo.tscn           # GUI menu, animated campfires & enemy variants
            ├── use_cases_demo.gd
            ├── custom_textured_node_2d.gd    # Custom Node2D example
            └── custom_textured_node_3d.gd    # Custom MeshInstance3D example
```

---

## Roadmap

- [x] Lossless palette extraction for static `Texture2D` and multi-frame `SpriteFrames`
- [x] Interactive Editor Dock with pixel picking, multi-color layering, and live viewport sync
- [x] 2D (`canvas_item`) and 3D (`spatial`) luminance-preserving shaders
- [x] Inspector integration with `TINTED` / `Original` status badge and folder-scoped palette loader
- [ ] Record an animated GIF of the interactive Editor Dock workflow
- [x] Add a `LICENSE` file for public release

---

## License

Distributed under the MIT License. See [`LICENSE`](LICENSE) for more information.

---

## Credits

- **Author:** [AnalogicGoose](https://github.com/orgs/AnalogicGoose/repositories)
- **Animated 16×16 Campfire Sprite Sheet** (`assets/sprites/props/campfire_16x16.png`): CC0 Public Domain via OpenGameArt (*krial*).
