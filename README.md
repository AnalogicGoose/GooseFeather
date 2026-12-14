# Goose Feather

A modular, self-contained **Godot 4** plugin by **AnalogicGoose** for palette extraction, interactive pixel-index inspection, and zero-disk runtime palette tinting across **2D, 3D, UI, animated, and custom user nodes**.

---

## Features

- **Palette Extraction**: Extracts unique opaque colors from any `Texture2D` (including VRAM-compressed textures and `AtlasTexture` frames) in discovery order.
- **N × 1 Palette PNG Export**: Generates and saves `N × 1` pixel `RGBA8` palette textures with nearest-neighbor sampling in the shader.
- **Interactive Editor Dock**:
  - Click swatches or click directly on the sprite preview to toggle palette indices.
  - Real-time pulsing **Index Highlight** and **Runtime Tint** previews with checkerboard transparency backgrounds.
  - **Auto** live sync to the currently selected 2D/3D scene node in the editor viewport (no need to run the game).
  - One-click `set_tint()` GDScript snippet generator.
- **Inspector Integration**: Selecting any 2D or 3D scene node that holds a `Texture2D` (`Sprite2D`, `AnimatedSprite2D`, `TextureRect`, `TextureButton`, `NinePatchRect`, `Polygon2D`, `Line2D`, `Sprite3D`, `AnimatedSprite3D`, `MeshInstance3D`, or custom user nodes) adds a **Goose Feather** header in the Inspector to jump straight into the dock or clear the tint.
- **Zero-Disk Runtime Tinting**:
  - Preserves relative luminance/shading and alpha.
  - Auto-assigns the 2D (`canvas_item`) or 3D (`spatial`) shader material if the target node does not have one yet.
  - Caches runtime-generated palettes in memory when no pre-saved palette PNG is passed.

---

## Showcase

### Runtime Use Cases (GUI Menu, Animated Campfires & Enemy Variants)

![Goose Feather Runtime Use Cases](docs/images/use_cases_demo.png)

### 2D Node Test Suite (Original vs. Tinted)

![Goose Feather 2D Test Suite](docs/images/test_suite_2d.png)

### 3D Node Test Suite (Original vs. Tinted)

![Goose Feather 3D Test Suite](docs/images/test_suite_3d.png)

---

## Installation

1. Copy `addons/goose_feather/` into your Godot 4 project's `addons/` directory.
2. Open **Project → Project Settings → Plugins** and enable **Goose Feather**.
3. The **Goose Feather** dock will appear on the right-hand dock slot.

Everything required by the plugin (including its shaders, editor UI, and test suite) is encapsulated inside `addons/goose_feather/`.

---

## Runtime API

```gdscript
# Basic usage (auto-extracts & caches palette from the node's texture on first call)
GoosePaletteTint.set_tint(sprite, [1, 2], Color(1.0, 0.25, 0.25, 1.0), 0.85)

# Explicit pre-saved N x 1 palette PNG (recommended for production)
const STAFF_PALETTE := preload("res://assets/palettes/weapons/wpn_staff_blue_palette.png")
GoosePaletteTint.set_tint(sprite, [1, 2], Color(0.2, 0.8, 1.0, 1.0), 0.90, 0.01, STAFF_PALETTE)

# Remove tint shader from a 2D or 3D node
GoosePaletteTint.clear_tint(sprite)
```

### Supported Node Types

| Category | Nodes |
| :--- | :--- |
| **2D / CanvasItem** | `Sprite2D`, `AnimatedSprite2D`, `TextureRect`, `TextureButton`, `TouchScreenButton`, `NinePatchRect`, `Polygon2D`, `Line2D`, `PointLight2D` |
| **3D / GeometryInstance3D** | `Sprite3D`, `AnimatedSprite3D`, `MeshInstance3D` |
| **Custom User Nodes** | Any `CanvasItem` or `GeometryInstance3D` exposing `texture`, `texture_normal`, or `albedo_texture` |

---

## Plugin Structure

```text
addons/goose_feather/
├── plugin.cfg
├── goose_feather.gd                  # EditorPlugin entry point
├── core/
│   ├── palette_data.gd               # GoosePaletteData Resource
│   ├── palette_extractor.gd          # GoosePaletteExtractor
│   ├── palette_generator.gd          # GoosePaletteGenerator (N x 1 PNG)
│   └── palette_tint.gd               # GoosePaletteTint runtime & editor API
├── editor/
│   ├── palette_dock.tscn             # Dock UI scene
│   ├── palette_dock.gd               # GoosePaletteDock controller
│   └── palette_inspector_plugin.gd   # GoosePaletteInspectorPlugin
├── shaders/
│   ├── palette_indexed_tint.gdshader     # 2D canvas_item shader
│   └── palette_indexed_tint_3d.gdshader  # 3D spatial shader
└── tests/
    ├── palette_tint_test.tscn        # 2D & 3D Original vs. Tinted showcase
    ├── palette_tint_test.gd
    ├── use_cases_demo.tscn           # GUI menu, animated campfires & enemy variants
    ├── use_cases_demo.gd
    ├── custom_textured_node_2d.gd    # Custom Node2D example
    └── custom_textured_node_3d.gd    # Custom MeshInstance3D example
```

---

## Credits

- Plugin & architecture: **AnalogicGoose**
- Animated 16×16 campfire sprite sheet (`assets/sprites/props/campfire_16x16.png`): CC0 Public Domain via OpenGameArt (*krial*).
