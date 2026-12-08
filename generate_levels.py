#!/usr/bin/env python3
"""
BOULDER QUEST - Level Generator
Generates levels 11-30 programmatically based on difficulty progression
"""

import json
import os

def create_base_grid(width, height):
    """Create empty grid with walls"""
    grid = []
    for y in range(height):
        row = []
        for x in range(width):
            row.append(0)  # TILE_EMPTY
        grid.append(row)
    
    # Walls
    for x in range(width):
        grid[0][x] = 3  # TILE_WALL
        grid[height - 1][x] = 3
    for y in range(height):
        grid[y][0] = 3
        grid[y][width - 1] = 3
    
    return grid

def add_player_start(grid):
    """Add player start area"""
    grid[1][1] = 0
    grid[1][2] = 0
    grid[2][1] = 0

def add_exit(grid, width, height):
    """Add exit position"""
    exit_x = width - 2
    exit_y = height - 2
    grid[exit_y][exit_x] = 8  # TILE_EXIT_CLOSED
    return exit_x, exit_y

def fill_dirt(grid, width, height, density):
    """Fill with dirt"""
    import random
    count = int((width - 2) * (height - 2) * density)
    for _ in range(count):
        rx = random.randint(1, width - 2)
        ry = random.randint(1, height - 2)
        if grid[ry][rx] == 0 and (rx != 1 or ry != 1) and (rx != width - 2 or ry != height - 2):
            grid[ry][rx] = 1  # TILE_DIRT

def fill_stones(grid, width, height, density):
    """Fill with stones"""
    import random
    count = int((width - 2) * (height - 2) * density)
    for _ in range(count):
        rx = random.randint(1, width - 2)
        ry = random.randint(1, height - 2)
        if grid[ry][rx] == 0:
            grid[ry][rx] = 2  # TILE_STONE

def place_diamonds(grid, width, height, count, dirt_only=True):
    """Place diamonds"""
    import random
    placed = 0
    attempts = 0
    while placed < count and attempts < count * 10:
        rx = random.randint(1, width - 2)
        ry = random.randint(1, height - 2)
        if dirt_only:
            if grid[ry][rx] == 1:  # TILE_DIRT
                grid[ry][rx] = 4  # TILE_DIAMOND
                placed += 1
        else:
            if grid[ry][rx] == 0:
                grid[ry][rx] = 4
                placed += 1
        attempts += 1

def place_enemies(grid, width, height, config):
    """Place enemies based on config"""
    import random
    weights = config["weights"]
    total = sum(weights.values())
    normalized = {k: v/total for k, v in weights.items()}
    
    for _ in range(config["count"]):
        rx = random.randint(2, width - 3)
        ry = random.randint(2, height - 3)
        if grid[ry][rx] == 0:
            # Weighted random selection
            r = random.random()
            cumulative = 0
            for enemy_type, weight in normalized.items():
                cumulative += weight
                if r <= cumulative:
                    grid[ry][rx] = enemy_type
                    break

def maybe_add_boss(grid, width, height, level_id):
    """Add boss every 10 levels"""
    if level_id % 10 == 0 and level_id > 0:
        boss_x = width - 3
        boss_y = height - 3
        if grid[boss_y][boss_x] == 0:
            grid[boss_y][boss_x] = 14  # TILE_ENEMY_BOSS

def generate_level(level_id):
    """Generate a complete level"""
    import random
    random.seed(level_id * 42)  # Deterministic
    
    # Progression parameters
    if level_id <= 10:
        width, height = 20 + level_id * 0, 15 + level_id * 0
    elif level_id <= 20:
        width, height = 22 + (level_id - 10) * 1, 16 + (level_id - 10) * 1
    else:
        width, height = 26 + (level_id - 20) * 1, 18 + (level_id - 20) * 1
    
    width = int(width)
    height = int(height)
    
    # Ensure even dimensions
    if width % 2 == 1:
        width += 1
    if height % 2 == 1:
        height += 1
    
    grid = create_base_grid(width, height)
    add_player_start(grid)
    exit_x, exit_y = add_exit(grid, width, height)
    
    # Difficulty scaling
    dirt_density = 0.55 + min(0.15, level_id * 0.008)
    stone_density = 0.12 + min(0.1, level_id * 0.005)
    diamonds_required = 5 + (level_id - 1) * 1 + max(0, (level_id - 10) * 1)
    
    fill_dirt(grid, width, height, dirt_density)
    fill_stones(grid, width, height, stone_density)
    place_diamonds(grid, width, height, diamonds_required)
    
    # Enemy config
    if level_id <= 3:
        enemy_config = {"count": 2, "weights": {11: 1.0}}
    elif level_id <= 6:
        enemy_config = {"count": 3, "weights": {11: 0.8, 12: 0.2}}
    elif level_id <= 10:
        enemy_config = {"count": 4, "weights": {11: 0.6, 12: 0.3, 13: 0.1}}
    elif level_id <= 15:
        enemy_config = {"count": 5, "weights": {11: 0.5, 12: 0.3, 13: 0.2}}
    elif level_id <= 20:
        enemy_config = {"count": 6, "weights": {11: 0.4, 12: 0.3, 13: 0.3}}
    elif level_id <= 25:
        enemy_config = {"count": 7, "weights": {11: 0.3, 12: 0.3, 13: 0.4}}
    else:
        enemy_config = {"count": 8, "weights": {11: 0.2, 12: 0.3, 13: 0.5}}
    
    place_enemies(grid, width, height, enemy_config)
    maybe_add_boss(grid, width, height, level_id)
    
    # Time limit scaling
    time_limit = max(120, 300 - (level_id - 1) * 2 - max(0, level_id - 10) * 3)
    enemy_speed_mult = 1.02 ** (level_id - 1)
    
    return {
        "level_id": level_id,
        "grid_width": width,
        "grid_height": height,
        "tile_size": [32, 32],
        "player_start": [1, 1],
        "exit_position": [exit_x, exit_y],
        "diamonds_required": diamonds_required,
        "time_limit": time_limit,
        "enemy_speed_multiplier": enemy_speed_mult,
        "grid": grid
    }

def main():
    output_dir = "scripts/data/levels"
    os.makedirs(output_dir, exist_ok=True)
    
    for level_id in range(11, 31):
        level_data = generate_level(level_id)
        filepath = os.path.join(output_dir, f"level_{level_id}.json")
        with open(filepath, 'w') as f:
            json.dump(level_data, f, separators=(',', ':'))
        print(f"Generated level_{level_id}.json ({level_data['grid_width']}x{level_data['grid_height']}, {level_data['diamonds_required']} diamonds)")

if __name__ == "__main__":
    main()