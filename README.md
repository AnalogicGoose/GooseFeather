# <img src="addons/goose_feather/icons/goose_feather.svg" width="28" height="28" alt="Goose Feather Logo" /> Goose Feather

A modular, self-contained **Godot 4** plugin by **AnalogicGoose** for palette extraction, interactive pixel-index inspection, multi-color layered palettes, and zero-disk runtime palette tinting across **2D, 3D, UI, animated, and custom user nodes**.

---

## Features

- <img src="addons/goose_feather/icons/palette_extract.svg" width="16" height="16" alt="Extract" /> **Lossless Palette Extraction**: Extracts unique opaque colors from any `Texture2D` (reading uncompressed source PNGs when available to avoid VRAM S3TC artifacts, plus full `SpriteFrames` scanning across all animation frames).
- <img src="addons/goose_feather/icons/goose_feather.svg" width="16" height="16" alt="Folders" /> **Per-Texture Palette Folders & Asset References**:
  - Unified **Extract & Save** saves `palette_base.png` and `<variant>.png` inside `res://assets/palettes/<subpath>/<texture_name>/`.
  - Palettes are referenced as Godot `Texture2D` assets—editing and re-saving a palette PNG updates all nodes referencing it automatically.
  - Enforces folder scoping so a texture only loads palettes from its own palette folder.
- <img src="addons/goose_feather/icons/palette_layer.svg" width="16" height="16" alt="Layer" /> **Multi-Color & Layered Tinting**:
  - Paint different palette indices with independent colors in the dock, or merge multiple saved palettes (`Layer` / `GoosePaletteTint.apply_multi_palette()`).
- <img src="addons/goose_feather/icons/palette_clear.svg" width="16" height="16" alt="Reset" /> **Adaptive Tolerance & Clean Reset**: Automatically adapts `color_tolerance` (`0.05` for `AnimatedSprite2D`/`AnimatedSprite3D`, `0.045` for `AtlasTexture`/`CompressedTexture2D`, `0.02` for uncompressed static textures) and lets you reset layers or clear shaders in one click.
- **Inspector Integration**: Integrated directly with `Texture` / `SpriteFrames` / `Material Override` properties in the Inspector, displaying a **`TINTED`** / **`Original`** status badge, palette folder dropdown, **Edit Palette in Dock**, and **Clear Tint**.
- **Interactive Editor Dock**:
  - Auto-loads any selected 2D/3D node in the Scene Tree (just like the Inspector) without overwriting existing tints.
  - Click swatches or click pixels directly on the sprite preview to toggle indices.
  - Live **Auto** sync to the 2D/3D editor viewport without launching the game.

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

Everything required by the plugin (shaders, editor UI, custom SVG icons, and test suite) is encapsulated inside `addons/goose_feather/`.

---

## Runtime API

```gdscript
# 1. Single-tint API (auto-adapts tolerance for animated/compressed nodes)
GoosePaletteTint.set_tint(sprite, [1, 2], Color(1.0, 0.25, 0.25, 1.0), 0.85)

# 2. Reference-based multi-color / mod palette PNG (updates across all scenes when edited)
const FIRE_MOD := preload("res://assets/palettes/props/campfire_16x16/arcane_flame.png")
GoosePaletteTint.apply_palette(campfire, FIRE_MOD, null, 0.90)

# 3. Combine multiple mod palette layers at runtime
GoosePaletteTint.apply_multi_palette(hero_sprite, [ARMOR_MOD, WEAPON_MOD], null, 0.90)

# 4. Remove tint shader from a 2D or 3D node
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
│   ├── palette_extractor.gd          # GoosePaletteExtractor (PNG & SpriteFrames)
│   ├── palette_generator.gd          # GoosePaletteGenerator (per-texture folders & merging)
│   └── palette_tint.gd               # GoosePaletteTint runtime & editor API
├── editor/
│   ├── palette_dock.tscn             # Dock UI scene
│   ├── palette_dock.gd               # GoosePaletteDock controller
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
