class Game
  attr_dr

  DEBUG = false

  def chicken
    state.chicken
  end

  def entities
    state.entities
  end

  def enemies
    entities.select { |e| e.is_a?(Enemy) }
  end

  def pois
    level.pois
  end

  def spawners
    level.spawners
  end

  def hazards
    level.hazards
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
    entities.select { |e| e.is_a?(Renderable) }
  end

  def physicables
    entities.select { |e| e.is_a?(Physicsable) }
  end

  def direct_inputs
    chicken.inputs[:left]  = args.inputs.keyboard.left
    chicken.inputs[:right] = args.inputs.keyboard.right
    chicken.inputs[:jump]  = args.inputs.keyboard.key_down.space
    chicken.inputs[:glide] = args.inputs.keyboard.key_held.space
    chicken.direction = -1 if chicken.inputs[:left]
    chicken.direction =  1 if chicken.inputs[:right]
  end

  def remove_defeated_enemies
    state.entities -= enemies.select(&:defeated?)
  end

  def render
    renderables.each { |renderable| args.outputs.sprites << renderable.render_for(camera) }
    hazards.each { |hazard| args.outputs.sprites << hazard.render_for(camera) }
    args.outputs.labels << chicken.hp_label(40, 690)
    enemies.each do |enemy|
      next unless enemy.hp > 0
      args.outputs.labels << enemy.hp_label(enemy.screen_center_x(camera), enemy.screen_top_y(camera) + 24, size_enum: 0, alignment_enum: 1)
    end
    if DEBUG
      args.outputs.solids << level.debug_collision_rects_for(camera)
      args.outputs.labels << level.debug_gid_labels_for(camera)
      args.outputs.solids << chicken.debug_collision_rect_for(camera)
      spawners.each { |s| args.outputs.solids << s.debug_collision_rect_for(camera) }
      hazards.each { |h| args.outputs.solids << h.debug_collision_rect_for(camera) }
      enemies.each do |e|
        args.outputs.solids << e.debug_collision_rect_for(camera)
        args.outputs.labels << {
          x: e.screen_center_x(camera), y: e.screen_top_y(camera) + 60,
          text: "vx=#{e.velocity_x.round} vy=#{e.velocity_y.round} g=#{e.on_ground} d=#{e.direction}",
          size_enum: 0, alignment_enum: 1, r: 0, g: 0, b: 255
        }
      end
    end
    if chicken.gliding? && DEBUG
      args.outputs.labels << {
        x: 700, y: 500,
        text: "Glide",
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
    state.chicken  = nil
    state.entities = nil
  end

  def check_win
    state.won = true if enemies.any? { |e| e.boss? && e.defeated? }
  end

  def restart_after_win
    return unless args.inputs.keyboard.key_down.space
    state.won = false
    reset_game
  end

  def render_win
    args.outputs.solids << { x: 0, y: 0, w: 1280, h: 720, r: 0, g: 0, b: 0, a: 140 }
    args.outputs.labels << { x: 640, y: 420, text: "YOU WIN!", size_enum: 30, alignment_enum: 1, r: 255, g: 255, b: 255 }
    args.outputs.labels << { x: 640, y: 340, text: "Press SPACE to play again", size_enum: 4, alignment_enum: 1, r: 255, g: 255, b: 255 }
  end

  def resolve_enemy_contact
    chicken.colliding_enemies.each do |enemy|
      if chicken.stomping?(enemy)
        enemy.damage
        chicken.bounce
      elsif chicken.collision_side(enemy) != :top
        return chicken.damage
      end
    end
    nil
  end

  def handle_enemy_invulnerability
    enemies.each(&:handle_invulnerability)
  end

  def handle_chicken_invulnerability
    chicken.handle_invulnerability
  end

  def resolve_enemy_special_abilities
    enemies.dup.each do |enemy|
      enemy.abilities.each { |ability| ability.perform(enemy, world) }
    end
  end

  def resolve_spawners
    spawners.each do |spawner|
      next unless spawner.always? || world.on_screen?(spawner)
      spawner.abilities.each { |ability| ability.perform(spawner, world) }
    end
  end

  def resolve_hazard_contact
    chicken.damage if hazards.any? { |hazard| chicken.collides_with?(hazard) }
  end

  def world
    @world ||= World.new(self)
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

  def add_enemy(enemy)
    state.entities << enemy
  end

  def resolve_health
    reset_game if chicken.hp <= 0
  end


  def tick
    state.level          ||= Level.new(args, 'sprites/tileset/Basic Map.tmj')
    state.camera         ||= Camera.new
    state.chicken        ||= Chicken.new(level&.chicken_start&.first || 576, level&.chicken_start&.second || 5500)
    state.physics_engine ||= PhysicsEngine.new(level)

    unless state.entities
      state.entities = [chicken]
      level.spawns.each { |s| add_enemy(s[:klass].new(x: s[:x], y: s[:y])) }
      state.entities << level
    end

    if state.won
      render
      render_win
      restart_after_win
      return
    end

    direct_inputs
    update_movements
    apply_physics
    camera_follow
    detect_collisions
    resolve_enemy_contact
    resolve_hazard_contact
    check_win
    remove_defeated_enemies
    handle_enemy_invulnerability
    resolve_enemy_special_abilities
    resolve_spawners
    handle_chicken_invulnerability
    render_active_poi
    render unless state.entities.nil?
    resolve_health
  end
end
