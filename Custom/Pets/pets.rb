#==============================================================================
# ** Pets (Begleiter)  v1.1
#------------------------------------------------------------------------------
#  Companions like the dragons in Bahamut Lagoon (spec: Custom/Pets/
#  BEGLEITER_SPEC.md). Place below "Attributes", above "FE Tactics".
#
#  Database: the Attributes editor's "Pets – Begleiter" window, stored in
#  Data/Attributes.rxdata, section "pets": name, max_level, Level 1 / Max
#  level values ("hp" / "hp_max" ...), level-up chances ("hp_p1" / "hp_p2"),
#  "walk" (Graphics/PetWalk), "battler" (Graphics/PetBattlers), "learnings"
#  ("5:12;8:20" = skill 12 at level 5, skill 20 at level 8).
#
#  Stats grow like the party members': every level-up (100 EXP each) rolls
#  the Begleiter's own chances; value = Level 1 value + gains, capped by the
#  max level value (HP 10000, SP 1000, others 100).
#
#  Event commands (event command "Script..."):
#    Pets.add(1, 5)            Begleiter 1 joins at level 5 (a Begleiter that
#                              left with :keep comes back as it was; a higher
#                              level than its own raises it)
#    Pets.remove(1, :keep)     leaves, everything about it is remembered
#    Pets.remove(1, :forget)   leaves; next time it starts fresh
#    Pets.owned?(1)            true / false (for conditional branches)
#  Attributes editor, System page: "All Begleiter available (test)".
#
#  Menu (Book Menu): "Begleiter" lists the owned Begleiter; choose one, then
#  a group row to assign it (one Begleiter per group, one group per
#  Begleiter). The paw slot of a group also opens the list.
#
#  Intelligenz (1 - 10, spec section 7): how smart the AI acts.
#    1     battle: normal attacks only        map: attacks the closest enemy
#    2     battle: 50 % attack / 50 % a random skill (until SP run out)
#    3     map: skills too (closest target), never inside its own area
#    4+    battle and map: the best action ~70 % of the time (damage, kills,
#          no overkill, weakened targets); map: stays far away in skill reach
#    5+    "Passive Fähigkeiten" (editor list; effects come later)
#    6+    heals himself / player units below 50 % KP
#    7+    map: area skills that hit several targets
#    8+    map: back to his squad when it lost a fighter (not with "Bleib im
#          Hintergrund"); next to his own squad it gets +2 Def / +2 Res
#    9+    KP/SP +5, Str/Mg/Spd/Luck/Def/Res +2, Crit Rate +5, Move +1
#    10    learns the "Extra Skill via 10 Intelligenz"
#==============================================================================

module Pets
  WALK_DIR      = "Graphics/PetWalk/"
  BATTLER_DIR   = "Graphics/PetBattlers/"
  EXP_PER_LEVEL = 100
  KEYS = ["hp", "sp", "str", "mg", "spd", "luck", "def", "res", "move",
          "crit_rate", "crit_damage", "intel"]
  GROWTH_KEYS = ["hp", "sp", "str", "mg", "spd", "luck", "def", "res", "intel"]
  CAP = { "hp" => 10000, "sp" => 1000, "intel" => 10 }
  MAX_INTEL = 10
  BEST_CHANCE = 70        # Intelligenz 4+: % of the time the best action is taken
  GUARD_BONUS = 2         # Intelligenz 8+: Def / Res for the squad next to it
  # Intelligenz 9: stat boost
  BOOST = { "hp" => 5, "sp" => 5, "str" => 2, "mg" => 2, "spd" => 2, "luck" => 2,
            "def" => 2, "res" => 2, "crit_rate" => 5, "move" => 1 }
  # Orders on the FE map (default: attack)
  ORDERS      = [:attack, :near, :hide]
  ORDER_NAMES = { :attack => "Angreifen", :near => "Bleib in der Nähe",
                  :hide => "Bleib im Hintergrund" }

  #--------------------------------------------------------------------------
  # * Database
  #--------------------------------------------------------------------------
  def self.ids
    return Attributes.section("pets").keys.select { |k| k.is_a?(Integer) }.sort
  end
  def self.exist?(id)
    return Attributes.section("pets")[id].is_a?(Hash)
  end
  def self.data(id, key, default = nil)
    return Attributes.get("pets", id, key, default)
  end
  def self.name(id)
    return data(id, "name", "Begleiter " + id.to_s).to_s
  end
  def self.max_level(id)
    return [[data(id, "max_level", 20).to_i, 1].max, Attributes::MAX_LEVEL].min
  end
  def self.walk(id)
    return data(id, "walk", "").to_s
  end
  def self.battler(id)
    return data(id, "battler", "").to_s
  end
  # [[level, skill_id], ...] sorted by level
  def self.learnings(id)
    list = []
    data(id, "learnings", "").to_s.split(";").each do |part|
      a = part.split(":")
      next if a.size != 2
      list.push([a[0].to_i, a[1].to_i])
    end
    return list.sort
  end
  # Intelligenz 10 skill (0 = none)
  def self.extra_skill(id)
    return data(id, "extra_skill", 0).to_i
  end
  # Passive Fähigkeiten (skill ids)
  def self.passives(id)
    list = []
    data(id, "passives", "").to_s.split(";").each do |part|
      i = part.to_i
      list.push(i) if i > 0 and !list.include?(i)
    end
    return list
  end
  # Def / Res bonus of a party member (a Begleiter with Intelligenz 8+ stands
  # next to its squad on the FE map)
  def self.guard_bonus(actor)
    return 0 if $game_temp == nil or $game_temp.pet_guard == nil
    return $game_temp.pet_guard.include?(actor) ? GUARD_BONUS : 0
  end
  def self.walk_bitmap(id)
    w = walk(id)
    return nil if w == ""
    begin
      return RPG::Cache.load_bitmap(WALK_DIR, w)
    rescue
      return nil
    end
  end
  def self.battler_bitmap(id)
    b = battler(id)
    return nil if b == ""
    begin
      return RPG::Cache.load_bitmap(BATTLER_DIR, b)
    rescue
      return nil
    end
  end
  # Test setting of the Attributes editor: every Begleiter is available
  def self.all_test?
    return Attributes.setting("all_pets", false) == true
  end

  #--------------------------------------------------------------------------
  # * Event commands
  #--------------------------------------------------------------------------
  def self.add(id, level = 1)
    return $game_party.pet_add(id, level)
  end
  def self.remove(id, mode = :keep)
    return $game_party.pet_remove(id, mode)
  end
  def self.owned?(id)
    return $game_party.pet_owned.include?(id)
  end
  # After a won FE map: fallen Begleiter are back with 1 KP
  def self.revive_fallen
    $game_party.pets.each { |p| p.hp = 1 if p.dead? }
  end
end

#==============================================================================
# ** RPG::Cache - "Pet/name" loads from Graphics/PetWalk (map sprites) and
#    Graphics/PetBattlers (battle sprites), so the default sprite classes can
#    show Begleiter (their character_name / battler_name start with "Pet/")
#==============================================================================
module RPG
  module Cache
    class << self
      alias pets_character character
      alias pets_battler battler
      def character(filename, hue)
        if filename[0, 4] == "Pet/"
          return self.load_bitmap(Pets::WALK_DIR, filename[4, filename.size - 4], hue)
        end
        return pets_character(filename, hue)
      end
      def battler(filename, hue)
        if filename[0, 4] == "Pet/"
          return self.load_bitmap(Pets::BATTLER_DIR, filename[4, filename.size - 4], hue)
        end
        return pets_battler(filename, hue)
      end
    end
  end
end

#==============================================================================
# ** Game_Pet - one Begleiter (kept in Game_Party, so it is in the save file)
#==============================================================================
class Game_Pet < Game_Battler
  attr_reader   :pet_id, :level, :exp, :gains, :last_growth
  attr_accessor :order
  #--------------------------------------------------------------------------
  def initialize(pet_id, level = 1)
    super()
    @pet_id = pet_id
    @level = 1
    @exp = 0
    @gains = {}
    @last_growth = {}
    @skills = []
    @order = :attack
    exp_list
    learn_skills
    raise_level(level)
    recover_all
  end
  #--------------------------------------------------------------------------
  def name;          return Pets.name(@pet_id);    end
  def max_level;     return Pets.max_level(@pet_id); end
  # "Pet/<file>": loaded from Graphics/PetBattlers / Graphics/PetWalk
  def battler_name
    b = Pets.battler(@pet_id)
    return b == "" ? "" : "Pet/" + b
  end
  def battler_hue;   return 0;                     end
  def character_name
    w = Pets.walk(@pet_id)
    return w == "" ? "" : "Pet/" + w
  end
  def character_hue; return 0;                     end
  # RPG Maker's enemy targeting reads the class position (front / middle / rear)
  def class_id;      return 1;                     end
  def walk_name;     return Pets.walk(@pet_id);    end
  # EXP table like Game_Actor's (the reward panel reads it): EXP needed for
  # each level, 100 per level-up
  def exp_list
    if @exp_list == nil or @exp_list.size < Attributes::MAX_LEVEL + 2
      @exp_list = [0]
      for l in 1..(Attributes::MAX_LEVEL + 1)
        @exp_list[l] = (l - 1) * Pets::EXP_PER_LEVEL
      end
    end
    return @exp_list
  end
  #--------------------------------------------------------------------------
  # * Battle AI (the player only watches), by Intelligenz:
  #   1: attacks a random enemy.  2-3: 50 % attack / 50 % a random skill.
  #   4+: the best option ~70 % of the time (damage, kills, no overkill).
  #   6+: heals himself first when below 50 % KP.
  #--------------------------------------------------------------------------
  def make_pet_action
    exp_list
    @current_action.clear
    foes = $game_troop.enemies.select { |e| e.exist? }
    return if foes.empty?
    i = intel
    if i >= 6 and self.hp * 100 < self.maxhp * 50
      h = pet_best_heal
      return pet_set_action(h, self) if h != nil
    end
    if i <= 1
      return pet_set_action(nil, foes[rand(foes.size)])
    end
    if i <= 3
      usable = pet_usable_skills
      if !usable.empty? and rand(2) == 0
        sk = usable[rand(usable.size)]
        return pet_set_action(sk, pet_offensive?(sk) ? foes[rand(foes.size)] : self)
      end
      return pet_set_action(nil, foes[rand(foes.size)])
    end
    opts = pet_battle_options(foes)
    return pet_set_action(nil, foes[0]) if opts.empty?
    opts = opts.sort_by { |o| -o[0] }
    pick = opts[0]
    pick = opts[1 + rand(opts.size - 1)] if opts.size > 1 and rand(100) >= Pets::BEST_CHANCE
    pet_set_action(pick[1], pick[2])
  end
  # skill nil = normal attack; target: enemy or the Begleiter himself
  def pet_set_action(sk, target)
    if sk == nil
      @current_action.kind = 0
      @current_action.basic = 0
    else
      @current_action.kind = 1
      @current_action.skill_id = sk.id
    end
    @current_action.target_index = target.is_a?(Game_Pet) ? (target.index || 0) : target.index.to_i
  end
  def pet_usable_skills
    list = []
    for id in skills
      sk = $data_skills[id]
      next if sk == nil or !skill_can_use?(id)
      next unless [1, 2, 3, 4, 7].include?(sk.scope)   # no skills for fallen allies
      list.push(sk)
    end
    return list
  end
  def pet_offensive?(sk)
    return (sk.scope == 1 or sk.scope == 2)
  end
  def pet_heal?(sk)
    return (!pet_offensive?(sk) and sk.power < 0)
  end
  # heal skill that restores the most (without wasting much)
  def pet_best_heal
    best = nil
    top = nil
    pet_usable_skills.each do |sk|
      next unless pet_heal?(sk)
      v = [pet_skill_damage(sk, self).abs, self.maxhp - self.hp].min - sk.sp_cost * 0.1
      if top == nil or v > top
        top = v
        best = sk
      end
    end
    return best
  end
  # [[score, skill or nil, target], ...]
  def pet_battle_options(foes)
    opts = []
    foes.each do |e|
      d = pet_attack_damage(e)
      opts.push([pet_hit_value(d, e), nil, e])
    end
    pet_usable_skills.each do |sk|
      cost = sk.sp_cost * 0.3
      if pet_offensive?(sk)
        targets = sk.scope == 2 ? [foes] : foes.collect { |e| [e] }
        targets.each do |list|
          v = 0.0
          list.each do |e|
            d = pet_skill_damage(sk, e)
            v += pet_hit_value(d, e) if d > 0
            v += 5 if (sk.plus_state_set - e.states).size > 0
          end
          opts.push([v - cost, sk, list[0]]) if v > 0
        end
      elsif pet_heal?(sk) and self.hp < self.maxhp
        v = [pet_skill_damage(sk, self).abs, self.maxhp - self.hp].min * 0.8
        opts.push([v - cost, sk, self]) if v > 0
      end
    end
    return opts
  end
  # value of dealing d damage to e: damage that counts, a kill bonus and a
  # small penalty for damage wasted on overkill
  def pet_hit_value(d, e)
    v = [d, e.hp].min.to_f
    if d >= e.hp
      v += 40
      v -= (d - e.hp) * 0.02
    end
    return v
  end
  def pet_attack_damage(e)
    if defined?(FE_Combat)
      return FE_Combat.damage(self, e) * FE_Combat.hit(self, e) / 100
    end
    return [self.atk + self.str - e.pdef / 2, 0].max
  end
  # negative = healing
  def pet_skill_damage(sk, e)
    return FE_Combat.skill_damage(self, e, sk) if defined?(FE_Combat)
    return sk.power
  end
  def attack_value(e)
    return [[self.str - e.pdef, 0].max, e.hp].min
  end
  def skill_value(s, e)
    return 0 if s.power <= 0
    return [[pet_skill_damage(s, e).to_i, 0].max, e.hp].min
  end
  #--------------------------------------------------------------------------
  # * Intelligenz
  #--------------------------------------------------------------------------
  def intel
    return [[value("intel"), 1].max, Pets::MAX_INTEL].min
  end
  # Intelligenz 9 stat boost
  def boost(key)
    return intel >= 9 ? (Pets::BOOST[key] || 0) : 0
  end
  # Intelligenz 5: Passive Fähigkeiten (no effect yet)
  def passives
    return intel >= 5 ? Pets.passives(@pet_id) : []
  end
  # learned skills plus the Intelligenz 10 skill
  def skills
    list = @skills.dup
    x = Pets.extra_skill(@pet_id)
    list.push(x) if intel >= 10 and x > 0 and $data_skills[x] != nil and !list.include?(x)
    return list
  end
  # place in the party (only while it fights in the battle screen), else nil
  def index;         return $game_party.actors.index(self); end
  def order;         return @order || :attack;     end
  #--------------------------------------------------------------------------
  # * Value of an attribute: Level 1 value + gains, capped by the max level
  #   value (move, crit and other non-growing values stay at Level 1)
  #--------------------------------------------------------------------------
  def value(key)
    v1 = Pets.data(@pet_id, key, 0).to_i
    return v1 unless Pets::GROWTH_KEYS.include?(key)
    top = [Pets.data(@pet_id, key + "_max", v1).to_i, v1].max
    top = [top, Pets::CAP[key] || 100].min
    return [v1 + @gains[key].to_i, top].min
  end
  def base_maxhp;       return [value("hp") + boost("hp"), 1].max; end
  def base_maxsp;       return value("sp") + boost("sp");          end
  def base_str;         return value("str") + boost("str");        end
  def base_int;         return value("mg") + boost("mg");          end
  def base_agi;         return value("spd") + boost("spd");        end
  def base_dex;         return value("luck") + boost("luck");      end
  def base_pdef;        return value("def") + boost("def");        end
  def base_mdef;        return value("res") + boost("res");        end
  def base_atk;         return 0;                                  end
  def base_eva;         return 0;                                  end
  def base_crit_rate;   return value("crit_rate") + boost("crit_rate"); end
  def base_crit_damage; return value("crit_damage");               end
  def attr_move;        return value("move") + boost("move");      end
  def maxhp
    n = [[base_maxhp + @maxhp_plus, 1].max, 999999].min
    for i in @states
      n *= $data_states[i].maxhp_rate / 100.0
    end
    return [[Integer(n), 1].max, 999999].min
  end
  def maxsp
    n = [[base_maxsp + @maxsp_plus, 0].max, 9999].min
    for i in @states
      n *= $data_states[i].maxsp_rate / 100.0
    end
    return [[Integer(n), 0].max, 9999].min
  end
  # what the battle code asks every battler
  def element_rate(element_id);     return 100;   end
  def state_guard?(state_id);       return false; end
  def element_set;                  return [];    end
  def plus_state_set;               return [];    end
  def minus_state_set;              return [];    end
  def animation1_id;                return 0;     end
  def animation2_id;                return 4;     end
  # state resistance: rank C (60 % chance) for every state, like a default class
  def state_ranks
    n = $data_states != nil ? $data_states.size : 1
    if @state_ranks == nil or @state_ranks.xsize < n
      @state_ranks = Table.new(n)
      for i in 0...n
        @state_ranks[i] = 3
      end
    end
    return @state_ranks
  end
  #--------------------------------------------------------------------------
  # * EXP: 100 per level-up
  #--------------------------------------------------------------------------
  def next_exp
    return @level * Pets::EXP_PER_LEVEL
  end
  def exp=(v)
    @exp = [[v.to_i, 0].max, (max_level - 1) * Pets::EXP_PER_LEVEL].min
    @last_growth = {}
    while @level < max_level and @exp >= next_exp
      level_up
    end
  end
  # Raises the level (rolls every level-up on the way)
  def raise_level(lv)
    lv = [[lv.to_i, 1].max, max_level].min
    return if lv <= @level
    self.exp = (lv - 1) * Pets::EXP_PER_LEVEL
  end
  def level_up
    @level += 1
    for key in Pets::GROWTH_KEYS
      have = value(key)
      top = [[Pets.data(@pet_id, key + "_max", have).to_i, have].max, Pets::CAP[key] || 100].min
      gain = [Attributes.roll(Attributes.growth("pets", @pet_id, key)), top - have].min
      next if gain <= 0
      @gains[key] = @gains[key].to_i + gain
      @last_growth[key] = @last_growth[key].to_i + gain
    end
    learn_skills
  end
  def learn_skills
    for x in Pets.learnings(@pet_id)
      next if x[0] > @level or $data_skills[x[1]] == nil
      @skills.push(x[1]) unless @skills.include?(x[1])
    end
    @skills.sort!
  end
end

#==============================================================================
# ** Game_Party - Begleiter the party owns and their groups
#==============================================================================
class Game_Party
  # every Begleiter the party knows (owned, or left with :keep): id => Game_Pet
  def pet_store
    @pet_store = {} if @pet_store == nil
    return @pet_store
  end
  # ids of the owned Begleiter, in joining order
  def pet_owned
    @pet_owned = [] if @pet_owned == nil
    if Pets.all_test?
      for id in Pets.ids
        next if @pet_owned.include?(id)
        pet_store[id] = Game_Pet.new(id, 1) if pet_store[id] == nil
        @pet_owned.push(id)
      end
    end
    @pet_owned.delete_if { |id| !Pets.exist?(id) }
    return @pet_owned
  end
  # group index (menu "Gruppen", 0 = Gruppe I) => Begleiter id
  def pet_groups
    @pet_groups = {} if @pet_groups == nil
    return @pet_groups
  end
  #--------------------------------------------------------------------------
  def pets
    return pet_owned.collect { |id| pet_store[id] }.compact
  end
  def pet(id)
    return pet_owned.include?(id) ? pet_store[id] : nil
  end
  def pet_add(id, level = 1)
    return nil unless Pets.exist?(id)
    p = pet_store[id]
    if p == nil
      p = Game_Pet.new(id, level)
      pet_store[id] = p
    else
      p.raise_level(level)
    end
    pet_owned.push(id) unless pet_owned.include?(id)
    return p
  end
  def pet_remove(id, mode = :keep)
    pet_owned.delete(id)
    pet_groups.delete_if { |g, pid| pid == id }
    pet_store.delete(id) if mode == :forget
  end
  #--------------------------------------------------------------------------
  # * Groups
  #--------------------------------------------------------------------------
  def pet_of_group(group_index)
    id = pet_groups[group_index]
    return nil if id == nil
    return pet(id)
  end
  def pet_group_index(id)
    pet_groups.each { |g, pid| return g if pid == id }
    return nil
  end
  # pet id nil = no Begleiter for that group
  def assign_pet(id, group_index)
    pet_groups.delete_if { |g, pid| pid == id } if id != nil
    if id == nil
      pet_groups.delete(group_index)
    else
      pet_groups[group_index] = id
    end
  end
end

#==============================================================================
# ** Intelligenz 8: Def / Res bonus for the squad next to its Begleiter
#    ($game_temp.pet_guard = the actors that get it; set by the FE map)
#==============================================================================
class Game_Temp
  attr_accessor :pet_guard
end
class Game_Actor
  alias pets_base_pdef base_pdef
  alias pets_base_mdef base_mdef
  def base_pdef; return pets_base_pdef + Pets.guard_bonus(self); end
  def base_mdef; return pets_base_mdef + Pets.guard_bonus(self); end
end

#==============================================================================
# ** Scene_Battle - a Begleiter's normal attack hits the enemies (RPG Maker
#    only knows actors and enemies)
#==============================================================================
class Scene_Battle
  alias pets_make_basic_action_result make_basic_action_result
  def make_basic_action_result
    b = @active_battler
    if b.is_a?(Game_Pet) and b.current_action.basic == 0
      @animation1_id = b.animation1_id
      @animation2_id = b.animation2_id
      if b.restriction == 3
        target = $game_party.random_target_actor
      else
        target = $game_troop.smooth_target_enemy(b.current_action.target_index)
      end
      @target_battlers = [target]
      for t in @target_battlers
        t.attack_effect(b)
      end
      return
    end
    pets_make_basic_action_result
  end
end
