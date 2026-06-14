module Physicsable
  attr_accessor :speed, :velocity_x, :velocity_y,
                :friction, :direction,
                :gravity, :on_ground, :max_speed,
                :current_number_of_jumps,
                :moving_horizontally

  def initialize(_x, _y)
    @speed = 10.0
    @jump_speed = 20.0
    @friction = @speed / 2.0
    @gravity = 1.0
    @max_speed = 20.0
    @max_number_of_jumps = 900.0
    @velocity_x = 0.0
    @velocity_y = 0.0
  end
end

module Renderable
  def render_for(camera)
    {
      x: x - camera.x,
      y: y - camera.y,
      w: w, h: h, path: path,
      flip_horizontally: direction == 1
    }
  end

  def screen_center_x(camera)
    x + w / 2 - camera.x
  end

  def screen_top_y(camera)
    y + h - camera.y
  end

end

# collision_rect.x = Bottom Left Point
# collision_rect.y = Bottom Left Point
module Collidable

  def collision_rect
    ox, oy, w, h = self.class::HITBOX
    { x: x + ox, y: y + oy, w: w, h: h }
  end

  def collides_with?(other)
    a = collision_rect
    b = other.collision_rect
    a[:x] < b[:x] + b[:w] &&
    a[:x] + a[:w] > b[:x] &&
    a[:y] < b[:y] + b[:h] &&
    a[:y] + a[:h] > b[:y]
  end

  def debug_collision_rect_for(camera)
    r = collision_rect
    {
      x: (r[:x] - camera.x).to_i,
      y: (r[:y] - camera.y).to_i,
      w: r[:w], h: r[:h],
      r: 255, g: 255, b: 0, a: 90
    }
  end

  def collision_side(other)
    a = collision_rect
    b = other.collision_rect

    overlap_x = [a[:x] + a[:w], b[:x] + b[:w]].min - [a[:x], b[:x]].max
    overlap_y = [a[:y] + a[:h], b[:y] + b[:h]].min - [a[:y], b[:y]].max

    a_center_x = a[:x] + a[:w] / 2
    a_center_y = a[:y] + a[:h] / 2
    b_center_x = b[:x] + b[:w] / 2
    b_center_y = b[:y] + b[:h] / 2

    if overlap_y < overlap_x
      a_center_y > b_center_y ? :top : :bottom
    else
      a_center_x > b_center_x ? :right : :left
    end
  end

end

class Poi
  attr_accessor :x, :y, :w, :h
  attr_reader :text

  include Collidable

  def initialize(x:, y:, text:, w:, h:)
    @x, @y = x, y
    @w = w
    @h = h
    @text = text
  end

  def collision_rect
    { x: @x, y: @y, w: @w, h: @h }
  end
end

class Chicken
  attr_sprite
  attr_accessor :inputs, :colliding_enemies, :attacking

  include Physicsable
  include Renderable
  include Collidable

  HITBOX = [30, 5, 68, 80]   # [x_off, y_off, w, h] — tune to tighten

  def initialize(x = 576, y = 5500)
    super(x, y)
    @x = x
    @y = y
    @w = 128
    @h = 101
    @path = 'sprites/cucco/standing-transparent.png'
    @velocity_x = 0
    @velocity_y = 0 
    @direction = 1
    @on_ground = false
    @attacking = false
    @inputs = { left: false, right: false, jump: false }
    @current_number_of_jumps = 0

    @speed = 10
    @jump_speed = 20
    @friction = @speed / 2
    @gravity = 1
    @max_speed = 20
    @max_number_of_jumps = 900
    @colliding_enemies = []
    @prev_velocity_y = 0
  end

  def update_movement(_level)
    @prev_velocity_y = @velocity_y
    apply_inputs
  end

  def descending?
    @prev_velocity_y < 0
  end

  def stomping?(enemy)
    @attacking && descending? && collision_side(enemy) == :top
  end

  def apply_inputs
    @attacking = false
    @velocity_x += @speed if @inputs[:right]
    @velocity_x -= @speed if @inputs[:left]
    @moving_horizontally = @inputs[:left] || @inputs[:right]

    if @inputs[:jump] 
      @attacking = true
      if @current_number_of_jumps < @max_number_of_jumps
        @velocity_y = @jump_speed
        @on_ground = false
        @current_number_of_jumps += 1
      end
      @inputs[:left] = @inputs[:right] = @inputs[:jump] = false
    end
  end
end

class Enemy
  attr_sprite

  include Physicsable
  include Renderable
  include Collidable

  SPRITE = nil
  WIDTH = 128
  HEIGHT = 101
  SPEED = 10
  HITBOX = [0, 0, 128, 101]

  def initialize(x:, y:)
    super(x, y)
    @x = x
    @y = y
    @w = self.class::WIDTH
    @h = self.class::HEIGHT
    @path = self.class::SPRITE
    @speed = self.class::SPEED
    @velocity_x = 0
    @velocity_y = 0 
    @direction = 1 
  end

  def walk
    @velocity_x = @speed * @direction
  end

  def turn_at_cliff_edge(level)
    return unless @on_ground
    intended_vx = @speed * @direction
    @direction *= -1 if level.on_cliff_edge?(self, intended_vx)
  end

  def update_movement(level)
    turn_at_cliff_edge(level)
    walk
  end

  def defeated?
    @defeated
  end

  def defeat
    @defeated = true
  end
end

class Slime < Enemy
  SPRITE = 'Slimes/SlimeGreen/SlimeBasic_00000.png'
  SPEED = 6
  HITBOX = [20, 10, 88, 60]
end

class Tentacle < Enemy
  SPRITE = 'sprites/Silly Lovecraft Monsters Pack/Battlers/Tentacle.png'
  SPEED = 0
  HITBOX = [40, 0, 48, 101]
end

class Cthuling < Enemy
  SPRITE = 'sprites/Silly Lovecraft Monsters Pack/Battlers/Cthuling.png'
  HITBOX = [10, 20, 108, 70]
end

class Princess < Enemy
  SPRITE = 'sprites/Silly Lovecraft Monsters Pack/Battlers/Cthulu_Princess.png'
  HITBOX = [30, 0, 68, 101]
end

class Dog < Enemy
  SPRITE = 'sprites/Silly Lovecraft Monsters Pack/Battlers/Cthulu_Dog.png'
end


class PhysicsEngine

  def initialize(level)
    @level = level
  end
  
  def apply_physics(entity)
    entity.on_ground = false
    entity.velocity_y -= entity.gravity

    unless entity.moving_horizontally                                                                                                                                             
      entity.velocity_x -= entity.friction if entity.velocity_x > 0                                                                                                                 
      entity.velocity_x += entity.friction if entity.velocity_x < 0                                                                                                                 
    end     

    entity.velocity_x = entity.velocity_x.clamp(-entity.max_speed, entity.max_speed)

    entity.x += entity.velocity_x
    hit = @level.find_blocking_rect(entity, :x, entity.velocity_x)

    if hit
      entity.x = entity.velocity_x > 0 ? hit[:x] - entity.w : hit[:x] + hit[:w]
      entity.velocity_x = 0
    end

    entity.y += entity.velocity_y
    hit = @level.find_blocking_rect(entity, :y, entity.velocity_y)
    if hit
      if entity.velocity_y > 0
        entity.y = hit[:y] - entity.h
      else
        entity.y = hit[:y] + hit[:h]
        entity.on_ground = true
        entity.current_number_of_jumps = 0
      end
      entity.velocity_y = 0
    end
  end
end

class Camera
  attr_dr
  attr_accessor :x, :y

  HALF_W = 640
  HALF_H = 360

  def initialize
    @x = 0
    @y = 0
  end

  def follow(target)
    @x = (target.x - HALF_W).to_i
    @y = (target.y - HALF_H).to_i
  end
end

class TileSet
  # Per-gid solid rect, cell-local pixels at Level::RENDER_SIZE scale.
  # [x_off, y_off, w, h] with y measured up from the cell's bottom (Y-up).
  # Missing entries fall back to the full cell.
  BOUNDS = {
    # Row 0 — top-edge tiles (grass along top of cell)
    1  => [0, 90, 128, 38],
    2  => [0, 90, 128, 38],
    3  => [0, 90, 128, 38],
    4  => [0, 90, 128, 38],

    # Row 1 — side edges (interior tiles 8/9 treated as full cell)
    7  => [0,   0,  28, 128],  # left edge
    8  => [0,   0, 128, 128],
    9  => [0,   0, 128, 128],
    10 => [100, 0,  28, 128],  # right edge

    # Row 2 — bottom-edge tiles + corners
    13 => [0, 0, 128, 30],
    14 => [0, 0, 128, 30],
    15 => [0, 0, 128, 30],
    16 => [0, 0, 128, 30],

    # Row 3 — thin floating platforms (grass top + bottom)
    19 => [128, 35, 128, 70],
    20 => [0, 35, 128, 70],
    21 => [0, 35, 58, 70],
    22 => [50, 0, 28, 128],   # vertical thin piece
  }

  def initialize
    @path = 'sprites/tileset/set.png'
    @tile_size = 512
    @columns = 6
    @margin = 1
    @spacing = 1
  end

  def bounds_for(gid, cell_size)
    BOUNDS[gid] || [0, 0, cell_size, cell_size]
  end

  def tile_for(gid)
    local = gid - 1
    col   = local % @columns
    row   = local.idiv(@columns)

    {
      tile_x: @margin + col * (@tile_size + @spacing) + 1,
      tile_y: @margin + row * (@tile_size + @spacing) + 1,
      tile_w: @tile_size - 2,
      tile_h: @tile_size - 2
    }
  end     

  def sprite_for(gid, screen_x, screen_y, render_size)
    { x: screen_x, y: screen_y,
      w: render_size, h: render_size,
      path: @path,
      **tile_for(gid) }
  end
end

ENEMY_BY_GID = {
  38 => Cthuling,
  39 => Princess,
  40 => Dog,
  41 => Tentacle,
  42 => Slime,
}

class Level
  RENDER_SIZE = 128

  attr_reader :width, :height, :tileset, :spawns, :pois
  
  GID_FLAG_MASK = 0x1FFFFFFF
  FLIP_H = 0x80000000
  FLIP_V = 0x40000000
  FLIP_D = 0x20000000

  def initialize(args, json_path)
    data = args.gtk.parse_json_file(json_path)
    @width  = data['width']
    @height = data['height']
    map_layer   = data['layers'].find { |l| l['name'] == 'map' }
    enemy_layer = data['layers'].find { |l| l['name'] == 'enemies' }
    poi_layer   = data['layers'].find { |l| l['name'] == 'pois' }

    @data   = map_layer['data'].map { |gid| gid & GID_FLAG_MASK }
    @flags  = map_layer['data'].map { |gid| gid & ~GID_FLAG_MASK }

    @spawns = []
    if enemy_layer
      enemy_layer['data'].each_with_index do |raw_gid, i|
        klass = ENEMY_BY_GID[raw_gid & GID_FLAG_MASK]
        next unless klass
        tx = i % @width
        ty = i.idiv(@width)
        @spawns << {
          klass: klass,
          x: tx * RENDER_SIZE,
          y: (@height - 1 - ty) * RENDER_SIZE
        }
      end
    end

    @pois = []
    if poi_layer && poi_layer['objects']
      tile_w = data['tilewidth'].to_f
      tile_h = data['tileheight'].to_f
      poi_layer['objects'].each do |poi|
        props = (poi['properties'] || []).each_with_object({}) { |p, h| h[p['name']] = p['value'] }
        next unless props['text']

        world_x = (poi['x'] / tile_w) * RENDER_SIZE
        world_y = (@height - (poi['y'] / tile_h)) * RENDER_SIZE

        @pois << Poi.new(
          text: props['text'],
          x: world_x - RENDER_SIZE / 2,
          y: world_y - RENDER_SIZE / 2,
          w: (props['width'] || 128).to_i,
          h: (props['height'] || 128).to_i
        )
      end
    end
    @tileset = TileSet.new
  end

  # Tiled encodes rotation as a diagonal-flip bit combined with h/v flips.
  def flip_attrs_at(tx, ty)
    f = @flags[ty * @width + tx]
    h = (f & FLIP_H) != 0
    v = (f & FLIP_V) != 0
    d = (f & FLIP_D) != 0

    if d
      if h && !v then { angle: -90 }
      elsif v && !h then { angle: 90 }
      elsif h && v  then { angle: -90, flip_horizontally: true }
      else { angle: 90, flip_horizontally: true }
      end
    else
      attrs = {}
      attrs[:flip_horizontally] = true if h
      attrs[:flip_vertically]   = true if v
      attrs
    end
  end

  def world_w
    @width * RENDER_SIZE 
  end

  def world_h
    @height * RENDER_SIZE
  end

  def world_to_tile_x(world_x)
    world_x.idiv(RENDER_SIZE)
  end

  def world_to_tile_y(world_y)
    @height - 1 - world_y.idiv(RENDER_SIZE)
  end

  def solid?(tx, ty)
    return false if tx < 0 || tx >= @width || ty < 0 || ty >= @height
    @data[ty * @width + tx] != 0
  end

  def solid_rect_at(tx, ty)
    return nil if tx < 0 || tx >= @width || ty < 0 || ty >= @height
    gid = @data[ty * @width + tx]
    return nil if gid == 0
    x_off, y_off, w, h = @tileset.bounds_for(gid, RENDER_SIZE)
    {
      x: tx * RENDER_SIZE + x_off,
      y: (@height - 1 - ty) * RENDER_SIZE + y_off,
      w: w, h: h
    }
  end

  def find_blocking_rect(entity, axis, velocity)
    cx1 = entity.x
    cx2 = entity.x + entity.w
    cy1 = entity.y
    cy2 = entity.y + entity.h

    left      = world_to_tile_x(cx1)
    right     = world_to_tile_x(cx2 - 1)
    bottom_ty = world_to_tile_y(cy1)
    top_ty    = world_to_tile_y(cy2 - 1)

    best = nil
    (left..right).each do |tx|
      (top_ty..bottom_ty).each do |ty|
        rect = solid_rect_at(tx, ty)
        next unless rect
        next if cx2 <= rect[:x] || cx1 >= rect[:x] + rect[:w]
        next if cy2 <= rect[:y] || cy1 >= rect[:y] + rect[:h]

        if axis == :x
          if velocity > 0
            best = rect if best.nil? || rect[:x] < best[:x]
          elsif velocity < 0
            best = rect if best.nil? || rect[:x] + rect[:w] > best[:x] + best[:w]
          end
        else
          if velocity > 0
            best = rect if best.nil? || rect[:y] < best[:y]
          else
            best = rect if best.nil? || (rect[:y] + rect[:h]) > (best[:y] + best[:h])
          end
        end
      end
    end
    best
  end

  def on_cliff_edge?(entity, velocity_x)
    return false if velocity_x == 0
    probe_x = velocity_x > 0 ? entity.x + entity.w : entity.x - 1
    probe_y = entity.y - 1
    !solid?(world_to_tile_x(probe_x), world_to_tile_y(probe_y))
  end

  def each_tile
    return enum_for(:each_tile) unless block_given?
    @data.each_with_index do |gid, i|
      next if gid == 0
      yield gid, i % @width, i.idiv(@width)
    end
  end

  def render_for(camera)
    each_tile.map do |gid, tx, ty|
      world_x = tx * RENDER_SIZE
      world_y = (@height - 1 - ty) * RENDER_SIZE
      @tileset.sprite_for(
        gid,
        (world_x - camera.x).to_i,
        (world_y - camera.y).to_i,
        RENDER_SIZE
      ).merge(flip_attrs_at(tx, ty))
    end
  end

  def debug_collision_rects_for(camera)
    each_tile.filter_map do |_, tx, ty|
      r = solid_rect_at(tx, ty)
      next unless r
      {
        x: (r[:x] - camera.x).to_i,
        y: (r[:y] - camera.y).to_i,
        w: r[:w], h: r[:h],
        r: 255, g: 0, b: 0, a: 90
      }
    end
  end
end

class Game
  attr_dr

  DEBUG = true

  def chicken
    state.chicken
  end

  def enemies
    state.enemies
  end

  def pois
    level.pois
  end

  def camera
    state.camera
  end

  def level
    state.level
  end

  def physics_engine
    state.physics_engine
  end

  def renderables
    state.renderables
  end

  def physicables
    state.physicables
  end

  def direct_inputs
    chicken.inputs[:left]  = args.inputs.keyboard.left
    chicken.inputs[:right] = args.inputs.keyboard.right
    chicken.inputs[:jump]  = args.inputs.keyboard.key_down.space
    chicken.direction = -1 if chicken.inputs[:left]
    chicken.direction =  1 if chicken.inputs[:right]
  end

  def remove_defeated_enemies
    defeated = state.enemies.select(&:defeated?)
    return if defeated.empty?
    state.enemies      -= defeated
    state.renderables  -= defeated
    state.physicables  -= defeated
  end

  def render
    renderables.each{ |e| args.outputs.sprites << e.render_for(camera) }
    if DEBUG
      args.outputs.solids << level.debug_collision_rects_for(camera)
      args.outputs.solids << chicken.debug_collision_rect_for(camera)
      state.enemies.each { |e| args.outputs.solids << e.debug_collision_rect_for(camera) }
    end
    if chicken.attacking
      args.outputs.labels << {
        x: 700, y: 500,
        text: "Attack!",
        size_enum: 4,
        alignment_enum: 1,
        r: 0, g: 0, b: 0
      }
    end
  end

  def apply_physics
    physicables.each{ |e| physics_engine.apply_physics(e) }
  end

  def update_movements
    physicables.each{ |e| e.update_movement(level) }
  end

  def camera_follow
    camera.follow(chicken)
  end

  def detect_collisions
    detect_enemy_collisions
    detect_active_poi
  end

  def detect_enemy_collisions
    chicken.colliding_enemies = enemies.select { |e| chicken.collides_with?(e) }
  end

  def detect_active_poi
    state.active_poi = pois.find{ chicken.collides_with?(_1) }
  end

  def reset_game
    state.chicken      = nil
    state.enemies      = nil
    state.renderables  = nil
    state.physicables  = nil
  end

  def resolve_enemy_contact
    chicken.colliding_enemies.each do |enemy|
      if chicken.stomping?(enemy)
        enemy.defeat
      elsif chicken.collision_side(enemy) != :top
        return :died
      end
    end
    nil
  end

  def render_active_poi
    return unless state.active_poi

    text = state.active_poi.text
    cx = chicken.screen_center_x(camera)
    cy = chicken.screen_top_y(camera) + 10

    text_w, text_h = $gtk.calcstringbox(text, 1)
    pad = 8

    args.outputs.solids << {
      x: cx - text_w / 2 - pad,
      y: cy,
      w: text_w + 2 * pad,
      h: text_h + 2 * pad,
      r: 0, g:0, b: 0
    }

    args.outputs.labels << {
      x: cx, 
      y: cy + text_h + pad - 4,
      text: text,
      size_enum: 1,
      alignment_enum: 1,
      r: 255, g: 255, b: 255
    }

  end

  def tick
    state.level          ||= Level.new(args, 'sprites/tileset/Basic Map.tmj') 
    state.camera         ||= Camera.new
    state.chicken        ||= Chicken.new
    state.enemies        ||= level.spawns.map { |s| s[:klass].new(x: s[:x], y: s[:y]) }
    state.physics_engine ||= PhysicsEngine.new(level)
    state.renderables    ||= [chicken, *state.enemies, level]    
    state.physicables    ||= [chicken, *state.enemies]   

    direct_inputs
    update_movements
    apply_physics
    camera_follow
    detect_collisions
    if resolve_enemy_contact == :died
      reset_game
      return
    end
    remove_defeated_enemies
    render_active_poi
    render unless state.renderables.nil?
  end
end  


module Main

  $game = Game.new

  def tick args

    $game.args = args
    $game.tick
  end
end