class World
  def initialize(game)
    @game = game
  end

  def tick_count
    Kernel.tick_count
  end

  def chicken
    @game.chicken
  end

  def summon(enemy)
    @game.add_enemy(enemy)
  end

  def on_screen?(entity)
    @game.camera.on_screen?(entity)
  end
end

class PhysicsEngine

  STEP_HEIGHT = 16

  def initialize(level)
    @level = level
  end

  def step_up(entity, hit)
    rise = hit[:y] + hit[:h] - entity.y
    return false if rise <= 0 || rise > STEP_HEIGHT

    old_y = entity.y
    entity.y = hit[:y] + hit[:h]

    if @level.find_blocking_rect(entity, :x, entity.velocity_x)
      entity.y = old_y
      false
    else
      true
    end
  end

  def terminal_velocity_y(entity)
    entity.gliding? ?  -entity.gliding_terminal_velocity_y : -entity.terminal_velocity_y
  end

  def apply_physics(entity)
    entity.on_ground = false
    entity.blocked_horizontally = false
    entity.velocity_y -= entity.gravity
    entity.velocity_y = [entity.velocity_y, terminal_velocity_y(entity) ].max

    unless entity.moving_horizontally
      entity.velocity_x -= entity.friction if entity.velocity_x > 0
      entity.velocity_x += entity.friction if entity.velocity_x < 0
    end

    entity.velocity_x = entity.velocity_x.clamp(-entity.max_speed, entity.max_speed)

    entity.x += entity.velocity_x
    hit = @level.find_blocking_rect(entity, :x, entity.velocity_x)

    if hit && !step_up(entity, hit)
      entity.x = entity.velocity_x > 0 ? hit[:x] - entity.w : hit[:x] + hit[:w]
      entity.velocity_x = 0
      entity.blocked_horizontally = true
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

  def on_screen?(entity)
    entity.x + entity.w > @x && entity.x < @x + HALF_W * 2 &&
    entity.y + entity.h > @y && entity.y < @y + HALF_H * 2
  end
end
