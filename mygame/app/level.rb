class TileSet
  def initialize
    @path = 'sprites/tileset/set.png'
    @tile_size = 512
    @columns = 7
    @margin = 0
    @spacing = 0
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
  50 => Cthuling,
  51 => Princess,
  52 => Dog,
  53 => Tentacle,
  54 => Slime,
}

ENEMY_BY_NAME = ENEMY_BY_GID.values.each_with_object({}) { |klass, h| h[klass.name] = klass }

class Level
  include Renderable

  RENDER_SIZE = 128
  SCREEN_W = 1280
  SCREEN_H = 720

  attr_reader :width, :height, :tileset, :spawns, :pois, :spawners, :hazards, :chicken_start

  GID_FLAG_MASK = 0x1FFFFFFF
  FLIP_H = 0x80000000
  FLIP_V = 0x40000000
  FLIP_D = 0x20000000

  def initialize(args, json_path)
    data = args.gtk.parse_json_file(json_path)
    @width  = data['width']
    @height = data['height']
    map_layer    = data['layers'].find { |l| l['name'] == 'map' }
    enemy_layer  = data['layers'].find { |l| l['name'] == 'enemies' }
    poi_layer    = data['layers'].find { |l| l['name'] == 'pois' }
    hazard_layer = data['layers'].find { |l| l['name'] == 'hazards' }

    @data   = map_layer['data'].map { |gid| gid & GID_FLAG_MASK }
    @flags  = map_layer['data'].map { |gid| gid & ~GID_FLAG_MASK }
    @tile_shapes = load_tile_shapes(data['tilesets'])
    image_paths  = load_image_tiles(data['tilesets'])

    tile_w = data['tilewidth'].to_f
    tile_h = data['tileheight'].to_f

    # Enemies are tile-objects (anchored bottom-left), gid maps to the class.
    @spawns = []
    if enemy_layer && enemy_layer['objects']
      enemy_layer['objects'].each do |obj|
        gid = obj['gid']
        next unless gid
        klass = ENEMY_BY_GID[gid & GID_FLAG_MASK]
        next unless klass
        @spawns << {
          klass: klass,
          x: (obj['x'] / tile_w) * RENDER_SIZE,
          y: (@height - (obj['y'] / tile_h)) * RENDER_SIZE
        }
      end
    end

    @pois = []
    @spawners = []
    if poi_layer && poi_layer['objects']
      poi_layer['objects'].each do |poi|
        if poi['name'] == 'Chicken Start'
          @chicken_start = [
            (poi['x'] / tile_w) * RENDER_SIZE,
            (@height - (poi['y'] / tile_h)) * RENDER_SIZE
          ]
          next
        end

        props = (poi['properties'] || []).each_with_object({}) { |p, h| h[p['name']] = p['value'] }
        world_x = (poi['x'] / tile_w) * RENDER_SIZE
        world_y = (@height - (poi['y'] / tile_h)) * RENDER_SIZE

        if props['spawns']
          klass = ENEMY_BY_NAME[props['spawns']]
          next unless klass

          @spawners << Spawner.new(
            x: world_x - RENDER_SIZE / 2,
            y: world_y - RENDER_SIZE / 2,
            w: (props['width'] || 128).to_i,
            h: (props['height'] || 128).to_i,
            minion: klass,
            every: (props['every'] || 300).to_i,
            max: (props['max'] || 3).to_i,
            always: props['always'].to_s == 'true'
          )
        elsif props['text']
          @pois << Poi.new(
            text: props['text'],
            x: world_x - RENDER_SIZE / 2,
            y: world_y - RENDER_SIZE / 2,
            w: (props['width'] || 128).to_i,
            h: (props['height'] || 128).to_i
          )
        end
      end
    end

    # Hazards are tile-objects from an image-collection tileset; gid maps to a
    # sprite path and the object's own size/position place it freely.
    @hazards = []
    if hazard_layer && hazard_layer['objects']
      hazard_layer['objects'].each do |obj|
        gid = obj['gid']
        next unless gid
        path = image_paths[gid & GID_FLAG_MASK]
        next unless path
        @hazards << Hazard.new(
          x: (obj['x'] / tile_w) * RENDER_SIZE,
          y: (@height - (obj['y'] / tile_h)) * RENDER_SIZE,
          w: (obj['width'] / tile_w) * RENDER_SIZE,
          h: (obj['height'] / tile_h) * RENDER_SIZE,
          path: path
        )
      end
    end

    @tileset = TileSet.new
  end

  # Build gid => sprite path for image-collection tilesets (each tile carries its
  # own image instead of a slice of one sheet). Used for hazards and props.
  def load_image_tiles(tilesets)
    paths = {}
    tilesets.each do |ts|
      next unless ts['tiles']
      ts['tiles'].each do |tile|
        next unless tile['image']
        paths[ts['firstgid'] + tile['id']] = "sprites/hazards/#{tile['image'].split('/').last}"
      end
    end
    paths
  end

  # Build gid => [cell-local rect, ...] from the embedded tilesets' collision
  # shapes. Tiled stores them in tile pixels, y-down from the tile top-left; we
  # scale to RENDER_SIZE and flip to y-up so they match the rest of the level.
  def load_tile_shapes(tilesets)
    shapes = {}
    tilesets.each do |ts|
      next unless ts['tiles']
      scale = RENDER_SIZE / ts['tilewidth'].to_f
      cell  = ts['tileheight'].to_f
      ts['tiles'].each do |tile|
        group   = tile['objectgroup']
        objects = group && group['objects']
        next unless objects && !objects.empty?
        shapes[ts['firstgid'] + tile['id']] = objects.map do |o|
          [o['x'] * scale, (cell - o['y'] - o['height']) * scale, o['width'] * scale, o['height'] * scale]
        end
      end
    end
    shapes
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

  # True when the world point falls inside one of the tile's collision shapes —
  # shape-accurate, so AI probes respect partial tiles (e.g. platform end caps).
  def solid_at_point?(wx, wy)
    solid_shapes_at(world_to_tile_x(wx), world_to_tile_y(wy)).any? do |r|
      wx >= r[:x] && wx < r[:x] + r[:w] && wy >= r[:y] && wy < r[:y] + r[:h]
    end
  end

  # World-space collision rects for a tile — one per collision shape on it,
  # each flipped/rotated to match how the tile is drawn.
  def solid_shapes_at(tx, ty)
    return [] if tx < 0 || tx >= @width || ty < 0 || ty >= @height
    bounds = @tile_shapes[@data[ty * @width + tx]]
    return [] unless bounds

    flags    = @flags[ty * @width + tx]
    origin_x = tx * RENDER_SIZE
    origin_y = (@height - 1 - ty) * RENDER_SIZE
    bounds.map do |shape|
      x_off, y_off, w, h = flipped_bounds(shape, flags)
      { x: origin_x + x_off, y: origin_y + y_off, w: w, h: h }
    end
  end

  # Flip/rotate the collision bounds the same way flip_attrs_at flips the sprite,
  # so a tile's hitbox follows its grass instead of staying put. No-op when unflipped.
  def flipped_bounds(bounds, f)
    return bounds if f.nil? || f == 0

    ox, oy, w, h = bounds
    s = RENDER_SIZE
    flip_h = (f & FLIP_H) != 0
    flip_v = (f & FLIP_V) != 0
    diagonal = (f & FLIP_D) != 0

    move =
      if diagonal
        if flip_h && !flip_v then ->(x, y) { [y, s - x] }       # rotated 90° CW
        elsif flip_v && !flip_h then ->(x, y) { [s - y, x] }    # rotated 90° CCW
        elsif flip_h && flip_v  then ->(x, y) { [y, x] }
        else ->(x, y) { [s - y, s - x] }
        end
      else
        ->(x, y) { [flip_h ? s - x : x, flip_v ? s - y : y] }
      end

    corners = [[ox, oy], [ox + w, oy], [ox, oy + h], [ox + w, oy + h]].map { |x, y| move[x, y] }
    xs = corners.map(&:first)
    ys = corners.map(&:last)
    [xs.min, ys.min, xs.max - xs.min, ys.max - ys.min]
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
        solid_shapes_at(tx, ty).each do |rect|
          best = closer_blocker(best, rect, axis, velocity, cx1, cx2, cy1, cy2)
        end
      end
    end
    @hazards.each do |hazard|
      best = closer_blocker(best, hazard.solid_rect, axis, velocity, cx1, cx2, cy1, cy2)
    end
    best
  end

  # Returns whichever of `best`/`rect` is the nearer blocker in the direction of
  # travel, or `best` unchanged if `rect` doesn't overlap the entity's AABB.
  def closer_blocker(best, rect, axis, velocity, cx1, cx2, cy1, cy2)
    return best if cx2 <= rect[:x] || cx1 >= rect[:x] + rect[:w]
    return best if cy2 <= rect[:y] || cy1 >= rect[:y] + rect[:h]

    if axis == :x
      if velocity > 0
        return rect if best.nil? || rect[:x] < best[:x]
      elsif velocity < 0
        return rect if best.nil? || rect[:x] + rect[:w] > best[:x] + best[:w]
      end
    else
      if velocity > 0
        return rect if best.nil? || rect[:y] < best[:y]
      else
        return rect if best.nil? || (rect[:y] + rect[:h]) > (best[:y] + best[:h])
      end
    end
    best
  end

  def on_cliff_edge?(entity, velocity_x)
    return false if velocity_x == 0
    probe_x = velocity_x > 0 ? entity.x + entity.w : entity.x - 1
    !solid_at_point?(probe_x, entity.y - 1)
  end

  def on_wall_edge?(entity, velocity_x)
    return false if velocity_x == 0
    probe_x = velocity_x > 0 ? entity.x + entity.w : entity.x - 1
    solid_at_point?(probe_x, entity.y + entity.h / 2)
  end

  def each_tile
    @data.each_with_index do |gid, i|
      next if gid == 0
      yield gid, i % @width, i.idiv(@width)
    end
  end

  def on_screen?(tx, ty, camera)
    sx = tx * RENDER_SIZE - camera.x
    sy = (@height - 1 - ty) * RENDER_SIZE - camera.y
    sx > -RENDER_SIZE && sx < SCREEN_W && sy > -RENDER_SIZE && sy < SCREEN_H
  end

  def render_for(camera)
    sprites = []
    each_tile do |gid, tx, ty|
      next unless on_screen?(tx, ty, camera)
      world_x = tx * RENDER_SIZE
      world_y = (@height - 1 - ty) * RENDER_SIZE
      sprites << @tileset.sprite_for(
        gid,
        (world_x - camera.x).to_i,
        (world_y - camera.y).to_i,
        RENDER_SIZE
      ).merge(flip_attrs_at(tx, ty))
    end
    sprites
  end

  def debug_collision_rects_for(camera)
    rects = []
    each_tile do |_, tx, ty|
      next unless on_screen?(tx, ty, camera)
      solid_shapes_at(tx, ty).each do |r|
        rects << {
          x: (r[:x] - camera.x).to_i,
          y: (r[:y] - camera.y).to_i,
          w: r[:w], h: r[:h],
          r: 255, g: 0, b: 0, a: 90
        }
      end
    end
    rects
  end

  # Draws each tile's gid at its center, for matching collision against the art.
  def debug_gid_labels_for(camera)
    labels = []
    each_tile do |gid, tx, ty|
      next unless on_screen?(tx, ty, camera)
      world_x = tx * RENDER_SIZE
      world_y = (@height - 1 - ty) * RENDER_SIZE
      labels << {
        x: (world_x - camera.x + RENDER_SIZE / 2).to_i,
        y: (world_y - camera.y + RENDER_SIZE / 2).to_i,
        text: gid.to_s,
        size_enum: 2,
        alignment_enum: 1,
        r: 255, g: 255, b: 0
      }
    end
    labels
  end
end
