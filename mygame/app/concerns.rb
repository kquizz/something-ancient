module Physicsable
  attr_accessor :speed, :velocity_x, :velocity_y,
                :friction, :direction,
                :gravity, :on_ground, :max_speed,
                :current_number_of_jumps,
                :moving_horizontally, :terminal_velocity_y,
                :gliding_terminal_velocity_y, :blocked_horizontally

  SPEED               = 10.0
  JUMP_SPEED          = 20.0
  GRAVITY             = 1.0
  MAX_SPEED           = 20.0
  MAX_NUMBER_OF_JUMPS = 900.0
  TERMINAL_VELOCITY_Y = 20.0
  GLIDING_TERMINAL_VELOCITY_Y = 10.0
  CAN_GLIDE           = false

  def initialize(_x, _y)
    init_physics
  end

  def init_physics
    @speed                       = self.class::SPEED
    @jump_speed                  = self.class::JUMP_SPEED
    @friction                    = @speed / 2.0
    @gravity                     = self.class::GRAVITY
    @max_speed                   = self.class::MAX_SPEED
    @max_number_of_jumps         = self.class::MAX_NUMBER_OF_JUMPS
    @terminal_velocity_y         = self.class::TERMINAL_VELOCITY_Y
    @gliding_terminal_velocity_y = self.class::GLIDING_TERMINAL_VELOCITY_Y
    @velocity_x                  = 0.0
    @velocity_y                  = 0.0
    @direction                   = 1
    @gliding                     = false
    @can_glide                   = self.class::CAN_GLIDE
    @blocked_horizontally        = false
  end

  def gliding?
    @gliding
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

  def above?(other)
    a = collision_rect
    b = other.collision_rect
    (a[:y] + a[:h] / 2) > (b[:y] + b[:h] / 2)
  end

end

module Invulnerable

  INVINCIBLE = false
  INVULNERABLE_FOR = 180

  def init_invulnerability
    @invulnerable     = self.class::INVINCIBLE
    @invulnerable_for = self.class::INVULNERABLE_FOR
  end

  def become_invulnerable
    @invulnerable = true
    @invulnerable_until_tick = Kernel.tick_count + @invulnerable_for
  end

  def handle_invulnerability
    return if @invulnerable_until_tick.nil?

    if Kernel.tick_count >= @invulnerable_until_tick
      @invulnerable = false
    end
  end

  def invulnerable?
    @invulnerable
  end
end

module HitPointable

  include Invulnerable
  attr_accessor :hp, :max_hp

  MAX_HP = 3
  HP = 0

  def init_hitpoints(hp = nil, max_hp = nil)
    @hp = hp || self.class::HP
    @max_hp = max_hp || self.class::MAX_HP
    init_invulnerability
  end

  def damage
    return if @invulnerable
    @hp -= 1
    defeat if @hp <= 0
    become_invulnerable
  end

  def defeat
    @defeated = true
  end

  def defeated?
    @defeated
  end

  def hp_label(x, y, size_enum: 12, alignment_enum: 0)
    {
      x: x, y: y,
      text: "♥" * @hp + "♡" * (@max_hp - @hp),
      size_enum: size_enum,
      alignment_enum: alignment_enum,
      r: 0, g: 0, b: 0
    }
  end
end
