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

class Spawner < Poi
  attr_reader :abilities

  def initialize(x:, y:, w:, h:, minion:, every:, max:, always: false)
    super(x: x, y: y, w: w, h: h, text: nil)
    @always = always
    @abilities = [SpawnMinions.new(minion: minion, every: every, max: max)]
  end

  def always?
    @always
  end

  def direction
    1
  end
end

class Hazard
  attr_accessor :x, :y, :w, :h, :path

  include Collidable

  # [x_off, y_off, w, h] as fractions of the placed size — tight to the thorn
  # body so the empty arc corners and sparse spike tips don't deal damage.
  HITBOX = {
    'thorn_arc_wide.png' => [0.03, 0.15, 0.95, 0.66],
    'thorn_arc_tall.png' => [0.05, 0.19, 0.88, 0.68],
    'thorn_arch.png'     => [0.11, 0.06, 0.81, 0.84],
    'thorn_med.png'      => [0.05, 0.18, 0.89, 0.69],
    'thorn_small.png'    => [0.10, 0.05, 0.82, 0.85],
    'thorn_low.png'      => [0.03, 0.14, 0.95, 0.67]
  }
  DEFAULT_HITBOX = [0, 0, 1, 1]
  SOLID_INSET = 12

  def initialize(x:, y:, w:, h:, path:)
    @x, @y = x, y
    @w = w
    @h = h
    @path = path
    @hitbox = HITBOX[path.split('/').last] || DEFAULT_HITBOX
  end

  def collision_rect
    fx, fy, fw, fh = @hitbox || HITBOX[@path.split('/').last] || DEFAULT_HITBOX
    { x: @x + fx * @w, y: @y + fy * @h, w: fw * @w, h: fh * @h }
  end

  # Slightly smaller than the damage rect, so an entity blocked flush against it
  # still overlaps the damage rect and takes a hit (lands on / bonks the thorn).
  def solid_rect
    r = collision_rect
    { x: r[:x] + SOLID_INSET, y: r[:y] + SOLID_INSET, w: r[:w] - 2 * SOLID_INSET, h: r[:h] - 2 * SOLID_INSET }
  end

  def render_for(camera)
    { x: @x - camera.x, y: @y - camera.y, w: @w, h: @h, path: @path }
  end
end

class Chicken
  attr_sprite
  attr_accessor :inputs, :colliding_enemies, :attacking

  include Physicsable
  include Renderable
  include Collidable
  include HitPointable

  HP                  = 3
  GRAVITY             = 0.8
  MAX_NUMBER_OF_JUMPS = 1
  JUMP_SPEED          = 22
  CAN_GLIDE           = true

  HITBOX = [20, 5, 88, 80]   # [x_off, y_off, w, h] — tune to tighten

  def initialize(x, y)
    super(x, y)
    @x = x
    @y = y
    @w = 128
    @h = 101
    @path = 'sprites/cucco/standing-transparent.png'
    @on_ground = false
    @attacking = false
    @inputs = { left: false, right: false, jump: false }
    @current_number_of_jumps = 0
    @colliding_enemies = []
    @prev_velocity_y = 0

    init_hitpoints
  end

  def update_movement(_level)
    @prev_velocity_y = @velocity_y
    apply_inputs
  end

  def descending?
    @prev_velocity_y < 0
  end

  def stomping?(enemy)
    descending? && collision_side(enemy) == :top
  end

  def bounce
    @velocity_y = @jump_speed
    @current_number_of_jumps = 0
  end

  def apply_inputs
    @attacking = false
    @velocity_x += @speed if @inputs[:right]
    @velocity_x -= @speed if @inputs[:left]
    @moving_horizontally = @inputs[:left] || @inputs[:right]

    if @inputs[:jump] && @current_number_of_jumps < @max_number_of_jumps
      @attacking = true
      @velocity_y = @jump_speed
      @on_ground = false
      @current_number_of_jumps += 1
    end

    @gliding = @can_glide && @inputs[:glide] && !@on_ground
  end
end

class Enemy
  attr_sprite

  include Physicsable
  include Renderable
  include Collidable
  include HitPointable

  SPRITE = nil
  WIDTH = 128
  HEIGHT = 101
  SPEED = 10
  HITBOX = [0, 0, 128, 101]
  HP = 0
  GRAVITY = 1

  attr_reader :abilities

  def initialize(x:, y:)
    super(x, y)
    @x = x
    @y = y
    @w = self.class::WIDTH
    @h = self.class::HEIGHT
    @path = self.class::SPRITE
    init_hitpoints
    @abilities = build_abilities
  end

  def walk
    @velocity_x = @speed * @direction
  end

  def turn_at_cliff_edge(level)
    return unless @on_ground
    intended_vx = @speed * @direction
    @direction *= -1 if level.on_cliff_edge?(self, intended_vx)
  end

  def turn_at_wall_edge(_level)
    @direction *= -1 if @blocked_horizontally
  end

  def update_movement(level)
    turn_at_cliff_edge(level)
    turn_at_wall_edge(level)
    walk
  end

  def build_abilities
    []
  end

  def boss?
    false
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
  GRAVITY = 0
  INVINCIBLE = true
end

class Cthuling < Enemy
  SPRITE = 'sprites/Silly Lovecraft Monsters Pack/Battlers/Cthuling.png'
  HITBOX = [10, 20, 108, 70]
  GRAVITY = 0
end

class Princess < Enemy
  SPRITE = 'sprites/Silly Lovecraft Monsters Pack/Battlers/Cthulu_Princess.png'
  HITBOX = [30, 0, 68, 101]
  HP = 3
  GRAVITY = 0
  SPEED = 10

  def build_abilities
    [SpawnMinions.new(minion: Dog, every: 300)]
  end

  def boss?
    true
  end
end

class Dog < Enemy
  SPRITE = 'sprites/Silly Lovecraft Monsters Pack/Battlers/Cthulu_Dog.png'
end

class SpawnMinions
  def initialize(minion:, every:, max: nil)
    @minion  = minion
    @every   = every
    @max     = max
    @last    = nil
    @spawned = []
  end

  def perform(summoner, world)
    @spawned.reject!(&:defeated?)
    return if @max && @spawned.size >= @max
    return unless @last.nil? || world.tick_count - @last >= @every
    @last = world.tick_count
    minion = @minion.new(x: summoner.x, y: summoner.y)
    minion.direction = -summoner.direction
    @spawned << minion
    world.summon(minion)
  end
end
