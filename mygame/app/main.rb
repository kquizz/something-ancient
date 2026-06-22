require 'app/concerns.rb'
require 'app/entities.rb'
require 'app/level.rb'
require 'app/systems.rb'
require 'app/game.rb'

module Main

  $game = Game.new

  def tick args

    $game.args = args
    $game.tick
  end
end
