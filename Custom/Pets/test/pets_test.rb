# Test script for a COPY of the project (replaces "Main" there): Begleiter
# (Pets script) - game data, event commands, save files and the menu
# "Begleiter". Writes pets_log.txt. Begleiter made here only exist in this test.
$log = []
def log(s)
  $log.push(s)
  File.open("pets_progress.txt", "a") { |f| f.write(s + "\n") }
end
def check(name, ok)
  log((ok ? "OK    " : "FAIL  ") + name)
end

#--- simulated keys ----------------------------------------------------------
$press = []
module Input
  class << self
    def trigger?(k); return $press.include?(k); end
    def press?(k);   return $press.include?(k); end
    def repeat?(k);  return $press.include?(k); end
  end
end
def key(scene, k)
  $press = [k]
  scene.update
  $press = []
  scene.update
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
  $game_temp = Game_Temp.new; $game_system = Game_System.new
  $game_switches = Game_Switches.new; $game_variables = Game_Variables.new
  $game_self_switches = Game_SelfSwitches.new; $game_screen = Game_Screen.new
  $game_actors = Game_Actors.new; $game_party = Game_Party.new
  $game_troop = Game_Troop.new; $game_map = Game_Map.new; $game_player = Game_Player.new
  $game_party.setup_starting_members
  $game_map.setup($data_system.start_map_id)

  # two test Begleiter
  cfg = Attributes.config
  cfg["pets"] = {}
  base = { "max_level" => 20.0, "hp" => 30.0, "hp_max" => 250.0, "sp" => 10.0, "sp_max" => 40.0,
           "str" => 5.0, "str_max" => 20.0, "mg" => 5.0, "mg_max" => 20.0, "spd" => 5.0, "spd_max" => 20.0,
           "luck" => 5.0, "luck_max" => 20.0, "def" => 5.0, "def_max" => 20.0, "res" => 5.0, "res_max" => 20.0,
           "move" => 5.0, "move_max" => 5.0, "crit_rate" => 5.0, "crit_damage" => 100.0,
           "intel" => 7.0, "intel_max" => 60.0, "walk" => "", "battler" => "",
           "hp_p1" => 0.0, "hp_p2" => 100.0, "str_p1" => 100.0, "str_p2" => 0.0, "def_p1" => 0.0, "def_p2" => 0.0,
           "intel_p1" => 100.0, "intel_p2" => 0.0 }
  skills = (1...$data_skills.size).select { |i| $data_skills[i] != nil }
  cfg["pets"][1] = base.merge({ "name" => "Salamander", "learnings" => "1:#{skills[0]};3:#{skills[1]};8:#{skills[2]}" })
  cfg["pets"][2] = base.merge({ "name" => "Greif", "max_level" => 5.0, "learnings" => "" })
  cfg["settings"] = {} unless cfg["settings"].is_a?(Hash)
  cfg["settings"]["all_pets"] = false

  #=== 1 database and a new Begleiter =========================================
  check("database: ids #{Pets.ids.inspect}, names #{Pets.name(1)} / #{Pets.name(2)}", Pets.ids == [1, 2] && Pets.name(1) == "Salamander")
  check("learnings parsed #{Pets.learnings(1).inspect}", Pets.learnings(1).size == 3)
  check("owns nothing at the start", $game_party.pets.empty? && !Pets.owned?(1))
  p1 = Pets.add(1, 1)
  check("Pets.add(1, 1): Lv 1, HP #{p1.maxhp} = Level 1 value, Intelligenz #{p1.intel}, skill of Lv 1 learned #{p1.skills.inspect}",
        p1.level == 1 && p1.maxhp == 30 && p1.intel == 7 && p1.skills == [skills[0]] && p1.hp == 30)
  p1.exp += 250
  check("+250 EXP (100 per level): Lv #{p1.level}, EXP #{p1.exp}", p1.level == 3 && p1.exp == 250)
  check("own chances: HP always +2 -> #{p1.maxhp} (30 + 4), Str always +1 -> #{p1.str} (5 + 2), Def never -> #{p1.pdef}, Int +1 -> #{p1.intel}",
        p1.maxhp == 34 && p1.str == 7 && p1.pdef == 5 && p1.intel == 9)
  check("skill of Lv 3 learned, Lv 8 not yet #{p1.skills.inspect}", p1.skills.include?(skills[1]) && !p1.skills.include?(skills[2]))
  p1.exp = 99999
  check("EXP capped at the max level 20 (Lv #{p1.level}, Str #{p1.str} capped by max value 20)", p1.level == 20 && p1.str == 20)
  p2 = Pets.add(2, 9)
  check("Pets.add(2, 9) on max level 5 -> Lv #{p2.level}", p2.level == 5)

  #=== 2 remove :keep / :forget ===============================================
  Pets.remove(1, :keep)
  check("remove :keep -> not owned, remembered", !Pets.owned?(1) && $game_party.pet_store[1] != nil)
  q = Pets.add(1, 3)
  check("added again: same Begleiter, still Lv #{q.level} (a lower level doesn't lower it)", q.equal?(p1) && q.level == 20)
  Pets.remove(1, :forget)
  check("remove :forget -> gone from memory", !Pets.owned?(1) && $game_party.pet_store[1] == nil)
  q = Pets.add(1, 4)
  check("added again after forget: fresh at Lv #{q.level}, EXP #{q.exp}", !q.equal?(p1) && q.level == 4 && q.exp == 300)
  p1 = q

  #=== 3 test setting "all Begleiter available" ===============================
  Pets.remove(2, :forget)
  cfg["settings"]["all_pets"] = true
  check("all_pets: every database Begleiter owned (#{$game_party.pets.collect { |x| x.name }.inspect})", $game_party.pets.size == 2)
  cfg["settings"]["all_pets"] = false

  #=== 4 groups ===============================================================
  $game_party.assign_pet(1, 0)
  check("assign Salamander -> Gruppe I", $game_party.pet_of_group(0).equal?(p1) && $game_party.menu_companion(0).equal?(p1))
  $game_party.assign_pet(1, 1)
  check("assign it to Gruppe II -> moves (I empty)", $game_party.pet_of_group(0) == nil && $game_party.pet_group_index(1) == 1)
  $game_party.assign_pet(2, 1)
  check("Greif to Gruppe II -> replaces Salamander there", $game_party.pet_groups[1] == 2 && $game_party.pet_group_index(1) == nil)
  $game_party.assign_pet(nil, 1)
  check("no Begleiter for Gruppe II", $game_party.pet_of_group(1) == nil)

  #=== 5 save file ============================================================
  $game_party.assign_pet(1, 0)
  p1.hp = 11
  data = Marshal.dump($game_party)
  back = Marshal.load(data)
  bp = back.pet(1)
  check("save/load: owned #{back.pet_owned.inspect}, Gruppe I = #{back.pet_groups[0]}, Lv #{bp.level}, KP #{bp.hp}, skills #{bp.skills.size}",
        back.pet_owned.include?(1) && back.pet_groups[0] == 1 && bp.level == p1.level && bp.hp == 11 && bp.skills == p1.skills)

  #=== 6 menu: Begleiter -> list -> group =====================================
  $game_party.assign_pet(nil, 0)
  s = Scene_Menu.new
  s.create
  $scene = s
  key(s, Input::DOWN); key(s, Input::DOWN)
  check("cursor on 'Begleiter' (#{s.index})", s.index == 2)
  key(s, Input::C)
  check("C opens the Begleiter list (#{s.pet_list ? s.pet_list.instance_variable_get(:@item_max) : '-'} rows)", s.pet_list != nil)
  key(s, Input::C)
  check("C on Salamander -> choose a group (cursor on Gruppe I's paw slot)", s.pet_list == nil && s.pick_pet.equal?(p1) && s.focus == :groups && s.col == 3 && s.row == 0)
  key(s, Input::C)
  check("C -> Salamander in Gruppe I, back to the menu", $game_party.pet_of_group(0).equal?(p1) && s.pick_pet == nil && s.focus == :left)
  key(s, Input::C); key(s, Input::C); key(s, Input::C)
  check("same Begleiter, same group again -> removed from it", $game_party.pet_of_group(0) == nil)
  key(s, Input::C); key(s, Input::C); key(s, Input::B)
  check("B while choosing the group -> back to the list, nothing changed", s.pet_list != nil && $game_party.pet_of_group(0) == nil)
  key(s, Input::B)
  check("B closes the list", s.pet_list == nil && s.focus == :left)
  # paw slot of Gruppe I
  key(s, Input::RIGHT)
  key(s, Input::RIGHT); key(s, Input::RIGHT); key(s, Input::RIGHT)
  check("cursor on Gruppe I's paw slot (col #{s.col})", s.focus == :groups && s.col == 3)
  key(s, Input::C)
  check("C on the paw slot opens the list with 'Kein Begleiter' first", s.pet_list != nil && s.pet_list.none?)
  key(s, Input::DOWN)
  key(s, Input::C)
  check("choose Salamander there -> assigned to Gruppe I directly", $game_party.pet_of_group(0).equal?(p1) && s.pet_list == nil)
  key(s, Input::C)
  check("list opens on the current Begleiter (index #{s.pet_list.index})", s.pet_list.index == 1)
  key(s, Input::UP)
  key(s, Input::C)
  check("'Kein Begleiter' -> Gruppe I has none", $game_party.pet_of_group(0) == nil)
  $game_party.assign_pet(1, 0)
  s.redraw_groups
  walkers = s.instance_variable_get(:@row_sprites).size
  check("paw slot draws the Begleiter (no map graphic set -> name only, #{walkers} walk sprites)", walkers >= 1)
  s.dispose
rescue Exception => e
  log("ERROR " + e.class.to_s + ": " + e.message + "\n" + (e.backtrace || [])[0, 10].join("\n"))
end
File.open("pets_log.txt", "w") { |f| f.write($log.join("\n")) }
exit
