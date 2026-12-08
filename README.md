# BOULDER QUEST

A classic Boulder Dash-inspired 2D mining adventure game built with Godot Engine 4.x.

## Features

- **Grid-based Movement**: Classic tile-based movement system
- **Physics Simulation**: Falling stones, rolling mechanics, chain reactions
- **Multiple Enemy Types**: Basic, Explosive, Armored, and Boss enemies
- **Bomb System**: Place bombs with timers, chain explosions
- **Diamond Collection**: Multiple diamond types with different values
- **30+ Levels**: Procedurally generated with increasing difficulty
- **Save System**: JSON-based persistent save/load
- **Cross-platform**: Windows PC and Android support
- **Touch Controls**: Virtual joystick and action buttons for mobile

## Controls

### Keyboard (PC)
- **Arrow Keys / WASD**: Move
- **Space / X**: Dig
- **B / C**: Place Bomb
- **ESC / P**: Pause

### Touch (Android)
- **Left Screen**: Virtual Joystick
- **Right Bottom**: Dig Button
- **Right Top**: Bomb Button
- **Top Right**: Pause Button

## Project Structure

```
boulder_quest/
├── assets/
│   ├── sprites/          # Graphics assets
│   ├── audio/            # Sound effects and music
│   ├── fonts/            # Font resources
│   └── shaders/          # Custom shaders
├── scenes/
│   ├── main/             # Main game scene
│   ├── player/           # Player character
│   ├── enemies/          # Enemy types
│   ├── objects/          # Interactive objects
│   ├── levels/           # Level scenes
│   └── ui/               # UI scenes
├── scripts/
│   ├── systems/          # Core game systems (autoloads)
│   ├── player/           # Player logic
│   ├── enemies/          # Enemy AI
│   ├── world/            # World mechanics
│   ├── ui/               # UI logic
│   ├── data/             # Level data
│   └── autoload/         # Global singletons
└── project.godot         # Project configuration
```

## Core Systems (Autoloads)

1. **GameManager** - Game state, score, lives, level progression
2. **LevelManager** - Level loading, grid management, tile operations
3. **SaveManager** - Persistent save/load with JSON
4. **AudioManager** - Music and SFX with bus mixing
5. **UIManager** - Menus, HUD, transitions
6. **PhysicsManager** - Stone gravity, rolling, collisions
7. **ExplosionManager** - Bombs, chain reactions
8. **InputManager** - Keyboard, gamepad, touch input

## Development Phases

- ✅ Phase 1: Project infrastructure and core systems
- 🔄 Phase 2: Player movement and digging
- ⏳ Phase 3: Stone physics and diamond collection
- ⏳ Phase 4: Enemy AI
- ⏳ Phase 5: Bomb system and chain reactions
- ⏳ Phase 6: Level system (30 levels)
- ⏳ Phase 7: Menus and UI
- ⏳ Phase 8: Save system and audio
- ⏳ Phase 9: Android and PC controls
- ⏳ Phase 10: Testing and polish

## Building

### PC (Windows/Linux/macOS)
1. Open project in Godot 4.x
2. Export → PC → Export Project

### Android
1. Open project in Godot 4.x
2. Configure Android export templates
3. Export → Android → Export Project (APK/AAB)

## License

MIT License - Feel free to use and modify.

## Credits

- Inspired by Boulder Dash (1984) by First Star Software
- Built with Godot Engine 4.x
- Pixel art style