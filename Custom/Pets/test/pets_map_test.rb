# Test script for a COPY of the project (replaces "Main" there): Begleiter on
# the FE tactics map (Map002, like squad_test) - deployment next to the
# squad, the "Begleiter" command and its orders, the Begleiter phase (AI),
# solo battles in the battle screen, enemy preferences, KO and victory.
# Writes petmap_log.txt. Begleiter made here only exist in this test.
$log = []
def log(s)
  $log.push(s)
  File.open("petmap_progress.txt", "a") { |f| f.write(s + "\n") }
end
def check(name, ok)
  log((ok ? "OK    " : "FAIL  ") + name)
end

#--- simulated keys: C every 4 frames (closes reward panels), or a plan ------
$frame = 0
$press = []
$plan = nil
module Input
  class << self
    alias pm_update update
    def update
      pm_update
      $frame += 1
      if $plan != nil
        $press = $plan.shift || []
      else
        $press = ($frame % 4 == 0) ? [Input::C] : []
      end
      raise "test timeout" if $frame > 40000
    end
    def trigger?(k); return $press.include?(k); end
    def press?(k);   return $press.include?(k); end
    def repeat?(k);  return $press.include?(k); end
    def dir4; return 0; end
    def dir8; return 0; end
  end
end
# record the battle screen's party and who acted in it
$battles = []
class Scene_FESkirmish
  alias pm_start_phase4 start_phase4
  def start_phase4
    $battles.push($game_party.actors.collect { |a| a.class.to_s + ":" + a.name }) if $game_temp.battle_turn <= 1 and $battles[-1] != :open
    pm_start_phase4
  end
end
$inputs = 0
class Scene_Battle
  alias pm_bui_start_input bui_start_input
  def bui_start_input
    $inputs += 1
    pm_bui_start_input
  end
end

begin
  $data_actors   = load_data("Data/Actors.rxdata")
  $data_classes  = load_data("Data/Classes.rxdata")
  $data_skills   = load_data("Data/Skills.rxdata")
  $data_items    = load_data("Data/Items.rxdata")
  $data_weapons  = load_data("Data/Weapons.rxdata")
  $data_armors   = load_data("Data/Armors.rxdata")
  $data_enemies  = load_data("Data/Enemies.rxdata")
  $data_troops   = load_data("Data/Troops.rxdata")
  $data_states   = load_data("Data/States.rxdata")
  $data_animations = load_data("Data/Animations.rxdata")
  $data_tilesets = load_data("Data/Tilesets.rxdata")
  $data_common_events = load_data("Data/CommonEvents.rxdata")
  $data_system   = load_data("Data/System.rxdata")
  $game_system   = Game_System.new
  $game_temp          = Game_Temp.new
  $game_switches      = Game_Switches.new
  $game_variables     = Game_Variables.new
  $game_self_switches = Game_SelfSwitches.new
  $game_screen        = Game_Screen.new
  $game_actors        = Game_Actors.new
  $game_party         = Game_Party.new
  $game_troop         = Game_Troop.new
  $game_map           = Game_Map.new
  $game_player        = Game_Player.new
  $game_party.setup_starting_members
  for e in $data_enemies.compact
    begin
      RPG::Cache.character(e.battler_name, 0)
    rescue Exception
      e.battler_name = "001-Fighter01"
    end
  end
  $game_map.setup(2)
  $game_player.moveto($data_system.start_x, $data_system.start_y)
  $game_player.refresh
  $game_map.update
  $game_party.actors.each { |a| a.recover_all }

  # a strong test Begleiter in Gruppe I
  cfg = Attributes.config
  cfg["pets"] = { 1 => { "name" => "Drache", "max_level" => 20.0, "hp" => 200.0, "hp_max" => 400.0, "sp" => 50.0, "sp_max" => 50.0,
                         "str" => 60.0, "str_max" => 90.0, "mg" => 5.0, "mg_max" => 5.0, "spd" => 99.0, "spd_max" => 99.0,
                         "luck" => 50.0, "luck_max" => 50.0, "def" => 40.0, "def_max" => 40.0, "res" => 5.0, "res_max" => 5.0,
                         "move" => 6.0, "crit_rate" => 0.0, "crit_damage" => 100.0, "intel" => 5.0,
                         "walk" => "", "battler" => "", "learnings" => "" } }
  pet = Pets.add(1, 1)
  $game_party.assign_pet(1, 0)

  def new_battle
    s = Scene_FEBattle.new(1, false)
    s.instance_eval do
      @saved_dx = $game_map.display_x
      @saved_dy = $game_map.display_y
      @player_was_transparent = $game_player.transparent
      @map_bgm = $game_system.playing_bgm
      @units = []
      @turn = 0
      @ended = false
      @state = :busy
      @sel = nil
      @shown_enemy = nil
      @spriteset = Spriteset_Map.new
      create_graphics
      build_grid
      @deploy_ok = deploy
      @cam_x = $game_map.display_x
      @cam_y = $game_map.display_y
    end
    return s
  end
  def iv(o, n); return o.instance_variable_get(n); end

  #=== 1 deployment ============================================================
  check("squads no longer contain the Begleiter (FE_Squad.members)", FE_Squad.all.flatten.find { |m| m.is_a?(Game_Pet) } == nil)
  b = new_battle
  units = iv(b, :@units)
  pu = units.find { |u| u.pet? }
  squad = units.find { |u| u.player? and !u.pet? and u.members.include?($game_party.actors[0]) }
  check("Begleiter deployed as its own unit (#{units.collect { |u| u.pet? ? 'pet' : u.team.to_s }.inspect})", pu != nil && pu.members == [pet])
  d = FE_Grid.span(pu.x, pu.y, 1, squad.x, squad.y, squad.size)[0]
  check("next to its squad (distance #{d}), linked both ways, team :player", d >= 1 && d <= 2 && squad.pet_unit == pu && pu.owner == squad && pu.player?)
  check("not one of the units the player moves", !b.instance_eval { ready_units }.include?(pu))
  check("map info shows 'Drache Lvl. 1' (#{FE_Draw.unit_name(pu.battler)}), green team colour", FE_Draw.unit_name(pu.battler) == "Drache Lvl. 1" && FE_Draw.team_color(pu).green == 230)
  check("Begleiter move = its Move value (#{pu.move_points})", pu.move_points == 6)

  #=== 2 command "Begleiter" and its orders =====================================
  b.instance_eval { @sel = squad; @cx = squad.x; @cy = squad.y; open_action_menu }
  items = iv(b, :@action_items)
  check("command window: #{items.inspect}", items.include?(FE_Config::TEXT_PET) && items[-1] == FE_Config::TEXT_WAIT)
  cw = iv(b, :@command_window)
  cw.index = items.index(FE_Config::TEXT_PET)
  $plan = [[Input::C], []]
  b.instance_eval { update_basic; input_action }
  ow = iv(b, :@order_window)
  check("C on 'Begleiter' -> order list #{ow ? (0...3).collect { |i| Pets::ORDER_NAMES[Pets::ORDERS[i]] }.inspect : '-'}, current order selected (#{ow ? ow.index : '-'})", ow != nil && ow.index == 0 && iv(b, :@state) == :pet_order)
  check("its tile is highlighted, info window shows it (#{iv(b, :@info_window).instance_variable_get(:@unit) == pu})", iv(b, :@info_window).instance_variable_get(:@unit) == pu && !iv(b, :@tile_pool).select { |t| t.visible }.empty?)
  $plan = [[Input::DOWN], [], [Input::C], []]
  4.times { b.instance_eval { update_basic; input_pet_order if @state == :pet_order } }
  check("Down + C -> order 'Bleib in der Nähe', back to the command window", pet.order == :near && iv(b, :@state) == :action && cw.visible && iv(b, :@order_window) == nil)
  b.instance_eval { open_pet_orders }
  $plan = [[Input::B], []]
  2.times { b.instance_eval { update_basic; input_pet_order if @state == :pet_order } }
  check("B -> nothing changed", pet.order == :near && iv(b, :@state) == :action)
  $plan = nil
  b.instance_eval { close_command; @state = :busy; @sel = nil }

  #=== 3 Begleiter phase: Bleib in der Nähe / im Hintergrund ===================
  owner = squad
  b.instance_eval { run_pet_phase }
  d = FE_Grid.span(pu.x, pu.y, 1, owner.x, owner.y, owner.size)[0]
  check("'Bleib in der Nähe': stays within #{FE_Config::PET_NEAR} tiles of its squad (#{d})", d <= FE_Config::PET_NEAR)
  foes = units.select { |u| u.team == :enemy }
  near0 = foes.collect { |f| FE_Grid.span(pu.x, pu.y, 1, f.x, f.y, f.size)[0] }.min
  pet.order = :hide
  b.instance_eval { run_pet_phase }
  near1 = foes.collect { |f| FE_Grid.span(pu.x, pu.y, 1, f.x, f.y, f.size)[0] }.min
  check("'Bleib im Hintergrund': moves away from the enemies (nearest #{near0} -> #{near1}), no fight", near1 >= near0 && $battles.empty?)

  #=== 4 enemies prefer targets that are not hiding ============================
  e = foes[0]
  free = b.instance_eval { r = search(e, 0); [r[0], dest_keys(e, r[0], r[2])] }
  # put the squad and the hiding Begleiter right next to the enemy
  around = [[e.x + 1, e.y], [e.x - 1, e.y], [e.x, e.y + 1], [e.x, e.y - 1]].select { |k| $game_map.valid?(k[0], k[1]) and b.instance_eval { unit_at(k[0], k[1]) }.nil? }
  if around.size >= 2
    squad.moveto(around[0][0], around[0][1])
    pu.moveto(around[1][0], around[1][1])
    plan = b.instance_eval { r = search(e, 0); best_action(e, [[e.x, e.y]], r[0]) }
    check("enemy next to a squad and a hiding Begleiter attacks the squad (#{plan ? (plan[1].pet? ? 'Begleiter' : 'squad') : '-'})", plan != nil && plan[1] == squad)
    pet.order = :attack
    plan2 = b.instance_eval { r = search(e, 0); best_action(e, [[e.x, e.y]], r[0]) }
    log("  (Begleiter not hiding: enemy picks the " + (plan2 && plan2[1].pet? ? "Begleiter" : "squad") + ")")
  else
    log("  (no free tiles around the enemy - skipped)")
  end

  #=== 5 Angreifen: a solo battle in the battle screen ==========================
  pet.order = :attack
  foe = foes.find { |f| b.instance_eval { @units.include?(f) } }
  foe.members.each { |m| m.hp = [m.hp, 5].min }
  exp0 = pet.exp
  hp_foe = foe.total_hp
  $inputs = 0
  b.instance_eval { run_combat(pu, foe) }
  check("battle screen party = only the Begleiter #{$battles[-1].inspect}", $battles[-1] == ["Game_Pet:Drache"])
  check("the player had no command input in it (#{$inputs})", $inputs == 0)
  check("the Begleiter fought: enemy KP #{hp_foe} -> #{foe.total_hp}", foe.total_hp < hp_foe)
  check("EXP for the Begleiter (#{exp0} -> #{pet.exp}, Lv #{pet.level})", pet.exp > exp0)

  #=== 6 KO: out of the map, back with 1 KP after a victory ======================
  b.instance_eval { units_of(:enemy).each { |u| u.members.each { |m| m.hp = 1 } } } rescue nil
  pet.hp = 0
  b.instance_eval { kill_unit(pu) if @units.include?(pu) }
  check("fallen Begleiter leaves the map, squad link cleared", !iv(b, :@units).include?(pu) && squad.pet_unit == nil)
  check("the map does not end while squads are left", !b.instance_eval { check_battle_end })
  b.instance_eval { restore_and_leave(0) }
  check("after the victory: back with 1 KP (#{pet.hp})", pet.hp == 1)
  b.instance_eval { dispose_graphics } rescue nil
  pet.hp = 0
  check("a fallen Begleiter is not deployed on the next map", new_battle.instance_variable_get(:@units).find { |u| u.pet? } == nil)
rescue Exception => ex
  log("ERROR " + ex.class.to_s + ": " + ex.message + "\n" + (ex.backtrace || [])[0, 12].join("\n"))
end
File.open("petmap_log.txt", "w") { |f| f.write($log.join("\n")) }
exit
