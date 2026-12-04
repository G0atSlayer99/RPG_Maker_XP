# Test script for a COPY of the project (replaces "Main" there): Battle UI.
# Runs a battle with 3 party members against a 4-enemy troop (only 3 may
# fight), drives it with simulated keys, checks the flow and the previews and
# writes out_*.rgb screenshots and battle_log.txt. Data changed here only
# exists in this test.
$log = []
def log(s)
  $log.push(s)
  File.open("battle_progress.txt", "a") { |f| f.write(s + "\n") }
end
def check(name, ok)
  log((ok ? "OK    " : "FAIL  ") + name)
end

#--- simulated keys -----------------------------------------------------------
$press = []
$next = nil
module Input
  class << self
    alias bt_update update
    def update
      bt_update
      $press = $next || []
      $next = nil
    end
    def trigger?(k); return $press.include?(k); end
    def press?(k);   return $press.include?(k); end
    def repeat?(k);  return $press.include?(k); end
    def dir4; return 0; end
    def dir8; return 0; end
  end
end

$events = []
class Scene_Battle
  alias bt_update_phase4_step2 update_phase4_step2
  def update_phase4_step2
    $events.push("act " + @active_battler.name) if @phase4_step == 2
    bt_update_phase4_step2
  end
  alias bt_bui_start_input bui_start_input
  def bui_start_input
    $events.push("input " + @active_battler.name)
    bt_bui_start_input
  end
  # the setup part of main (no transition, no main loop)
  def bt_open
    $game_temp.in_battle = true
    $game_temp.battle_turn = 0
    $game_temp.battle_event_flags.clear
    $game_temp.battle_abort = false
    $game_temp.battle_main_phase = false
    $game_temp.battleback_name = $game_map.battleback_name
    $game_temp.forcing_battler = nil
    $game_system.battle_interpreter.setup(nil, 0)
    @troop_id = $game_temp.battle_troop_id
    $game_troop.setup(@troop_id)
    s1 = $data_system.words.attack
    s2 = $data_system.words.skill
    s3 = $data_system.words.guard
    s4 = $data_system.words.item
    @actor_command_window = Window_Command.new(160, [s1, s2, s3, s4])
    @actor_command_window.active = false
    @actor_command_window.visible = false
    @party_command_window = Window_PartyCommand.new
    @help_window = Window_Help.new
    @help_window.visible = false
    @status_window = Window_BattleStatus.new
    @message_window = Window_Message.new
    @spriteset = Spriteset_Battle.new
    @wait_count = 0
    start_phase1
  end
  def bt_close
    @actor_command_window.dispose
    @party_command_window.dispose
    @help_window.dispose
    @status_window.dispose
    @message_window.dispose
    @skill_window.dispose if @skill_window != nil
    @item_window.dispose if @item_window != nil
    @spriteset.dispose
  end
end

$fc = 0
$se = []
class Game_System
  alias bt_se_play se_play
  def se_play(se)
    $se.push([$fc, se.name]) if se != nil
    bt_se_play(se)
  end
end
def frame(s)
  $fc += 1
  Graphics.update
  Input.update
  s.update
end
def run_until(s, max = 900)
  max.times do
    return true if yield
    frame(s)
  end
  return yield
end
def key(s, k)
  $next = [k]
  frame(s)
  frame(s)
end
def iv(o, n); return o.instance_variable_get(n); end

#--- screenshots ---------------------------------------------------------------
def mirrored(bmp)
  m = Bitmap.new(bmp.width, bmp.height)
  for x in 0...bmp.width
    m.blt(bmp.width - 1 - x, 0, bmp, Rect.new(x, 0, 1, bmp.height))
  end
  return m
end
def draw_sprite(canvas, sp)
  return if sp == nil or sp.disposed? or !sp.visible or sp.bitmap == nil or sp.opacity == 0
  bmp = sp.mirror ? mirrored(sp.bitmap) : sp.bitmap
  r = sp.src_rect
  dw = (r.width * sp.zoom_x).round
  dh = (r.height * sp.zoom_y).round
  canvas.stretch_blt(Rect.new((sp.x - sp.ox * sp.zoom_x).round, (sp.y - sp.oy * sp.zoom_y).round, dw, dh), bmp, r, sp.opacity)
  bmp.dispose if sp.mirror
end
def shot(s, file)
  ss = iv(s, :@spriteset)
  hud = ss.hud
  low = [iv(ss, :@battleback_sprite)] + iv(ss, :@enemy_sprites) + iv(ss, :@actor_sprites) +
        iv(hud, :@plates).values + [iv(hud, :@ring), iv(hud, :@pointer)]
  panels = [iv(hud, :@command), iv(s, :@skill_window), iv(s, :@item_window)].compact.select { |p| p.respond_to?(:sprites) and !p.disposed? }
  high = [iv(hud, :@bar)] + panels.collect { |p| p.sprites }.flatten + hud.turn.sprites +
         iv(hud, :@brackets).collect { |x| x[1] }.flatten +
         iv(hud, :@info_sprites) + iv(hud, :@seals) + [iv(hud, :@placeholder)] + (iv(hud, :@ph_button) || [])
  high = high.compact.select { |x| !x.disposed? and x.visible and x.bitmap != nil }
  canvas = Bitmap.new(640, 480)
  canvas.fill_rect(canvas.rect, Color.new(0, 0, 0))
  low.compact.sort_by { |x| x.z }.each { |x| draw_sprite(canvas, x) }
  high.compact.sort_by { |x| x.disposed? ? 0 : x.z }.each { |x| draw_sprite(canvas, x) }
  out = ""
  for y in 0...480
    Graphics.update if y % 60 == 0
    for x in 0...640
      c = canvas.get_pixel(x, y)
      out << [c.red.to_i, c.green.to_i, c.blue.to_i].pack("C3")
    end
  end
  File.open(file, "wb") { |f| f.write(out) }
  canvas.dispose
end

def graphic_ok?(name, hue)
  return false if name == nil or name == ""
  begin
    RPG::Cache.battler(name, hue)
    return true
  rescue Exception
    return false
  end
end
def inside?(r)
  return (r[0] >= 0 and r[1] >= 0 and r[0] + r[2] <= 640 and r[1] + r[3] <= 480)
end
def info_rects(hud)
  m = BattleUI::TAIL + 2
  return iv(hud, :@info_sprites).collect do |sp|
    [sp.x + m, sp.y + m, sp.bitmap.width - m * 2 - 3, sp.bitmap.height - m * 2 - 3]
  end
end

begin
  Graphics.frame_rate = 120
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
  $game_map.setup(2)
  $game_map.battleback_name = "001-Grassland01"
  log("fonts: heading " + BattleUI.head_font + ", body " + BattleUI.body_font)

  # party: 5 actors with a battler graphic
  aids = (1...$data_actors.size).select { |i| $data_actors[i] != nil and graphic_ok?($data_actors[i].battler_name, $data_actors[i].battler_hue) }
  party = aids[0, 5].collect { |i| $game_actors[i] }
  party.each { |a| a.recover_all }
  log("party: " + party.collect { |a| a.name }.join(", "))
  # troop 1: 4 enemies (only 3 may fight), no troop events
  eids = (1...$data_enemies.size).select { |i| $data_enemies[i] != nil and graphic_ok?($data_enemies[i].battler_name, $data_enemies[i].battler_hue) }
  t = RPG::Troop.new
  t.id = 1
  t.name = "Test"
  # test enemies with RTP graphics (like the reference pictures)
  cfg = Attributes.config
  cfg["enemies"] = {} unless cfg["enemies"].is_a?(Hash)
  made = []
  [["Ritter A", "049-Soldier01", 120], ["Söldner", "009-Lancer01", 180], ["Ritter B", "049-Soldier01", 120]].each do |x|
    e = Marshal.load(Marshal.dump($data_enemies[eids[0]]))
    e.id = $data_enemies.size
    e.name = x[0]
    e.battler_name = x[1]
    e.battler_hue = 0
    e.maxhp = x[2]
    e.str = 1; e.dex = 10; e.agi = 9; e.int = 10; e.pdef = 2; e.mdef = 2
    $data_enemies.push(e)
    cfg["enemies"].delete(e.id)
    made.push(e.id)
  end
  [made[0], made[1], made[2], made[0]].each_with_index do |id, i|
    m = RPG::Troop::Member.new
    m.enemy_id = id
    m.x = 100 + i * 100
    m.y = 300
    t.members.push(m)
  end
  t.pages = [RPG::Troop::Page.new]
  $data_troops[1] = t
  $game_temp.battle_troop_id = 1
  $game_temp.battle_can_lose = true
  # area skill for everyone (variance 15: must be ignored)
  sk = RPG::Skill.new
  sk.id = $data_skills.size
  sk.name = "Flächenangriff A"
  sk.scope = 2
  sk.occasion = 0
  sk.power = 40
  sk.int_f = 100
  sk.mdef_f = 100
  sk.variance = 15
  sk.sp_cost = 0
  sk.animation1_id = 0
  sk.animation2_id = 0
  $data_skills.push(sk)
  party.each { |a| a.instance_variable_set(:@skills, [sk.id]) }

  #=== 1 battle start ==========================================================
  $game_party.battle_ui_actors = party[0, 3]
  s = Scene_Battle.new
  $scene = s
  s.bt_open
  check("troop with 4 enemies -> 3 fight (#{$game_troop.enemies.size})", $game_troop.enemies.size == 3)
  ok = run_until(s) { iv(s, :@phase) == 3 and iv(s, :@actor_command_window).visible }
  check("battle starts without the Fight/Escape window, a command window opens", ok && !iv(s, :@party_command_window).visible)
  list = []
  $game_party.actors.each_with_index { |a, i| list.push([a, 0, i]) }
  $game_troop.enemies.each_with_index { |e, i| list.push([e, 1, i]) }
  list = list.sort_by { |x| [-x[0].agi, -x[0].luck, x[1], x[2]] }
  want = list.collect { |x| x[0] }
  log("turn order: " + want.collect { |b| b.name + "(Spd #{b.agi})" }.join(" > "))
  log("events: " + $events.join(", "))
  first_actor = want.find { |b| b.is_a?(Game_Actor) }
  before = want[0, want.index(first_actor)].collect { |b| "act " + b.name }
  check("faster enemies act before the first party member, then it chooses", $events == before + ["input " + first_actor.name])
  hud = s.instance_variable_get(:@spriteset).hud
  cw = iv(s, :@actor_command_window)
  va = BattleUI.visible_rect(first_actor)
  mr = [cw.x - BattleUI::SWAY_AMPLITUDE, cw.y, BattleUI::MENU_W + BattleUI::SWAY_AMPLITUDE * 2, cw.height]
  check("command menu left of the active character (menu #{[cw.x, cw.y, cw.height].inspect}, body #{va.inspect}), on screen",
        cw.is_a?(BattleUI::CommandPanel) && cw.side == :left && cw.x + BattleUI::MENU_W + BattleUI::MENU_GAP <= va[0] && inside?(mr))
  check("menu does not cover the active character's plate", BattleUI.overlap(mr, BattleUI.plate_rect(first_actor)) == 0)
  check("menu does not cover the turn order panel", BattleUI.overlap(mr, BattleUI.turn_panel_rect) == 0)
  check("active character: ring, the small pointer hides while the menu is open", iv(hud, :@ring).visible && !iv(hud, :@pointer).visible && hud.active_battler == first_actor)
  tp = hud.turn
  check("turn order panel: #{tp.rows.collect { |b| b.name }.inspect} = Spd order", tp.rows == want.select { |b| !b.dead? }[0, BattleUI::TURN_MAX])
  12.times { frame(s) }
  check("turn order: the one whose turn it is is highlighted (#{tp.highlighted.collect { |b| b.name }.inspect})", tp.highlighted == [first_actor])
  base = cw.sprites[0]
  xs = []
  n = (BattleUI::SWAY_SECONDS * Graphics.frame_rate).round
  n.times { frame(s); xs.push(base.x) }
  check("menu sways #{xs.max - xs.min} px (+-#{BattleUI::SWAY_AMPLITUDE}) in #{n} frames (#{BattleUI::SWAY_SECONDS} s)", xs.max - xs.min >= BattleUI::SWAY_AMPLITUDE * 2 - 1 && xs.max - xs.min <= BattleUI::SWAY_AMPLITUDE * 2)
  gl = []
  60.times { frame(s); gl.push(cw.sprites[1].color.alpha) }
  check("highlighted field glows (gold blend #{gl.min.round}..#{gl.max.round})", gl.max > 40 && gl.min < 10)
  check("ring behind its battler", iv(hud, :@ring).z < s.instance_variable_get(:@spriteset).battler_sprite(first_actor).z)
  sp = s.instance_variable_get(:@spriteset)
  e0 = $game_troop.enemies[0]
  check("enemies mirrored, party not", sp.battler_sprite(e0).mirror && !sp.battler_sprite($game_party.actors[0]).mirror)
  feet = ($game_party.actors + $game_troop.enemies).collect do |b|
    v = BattleUI.visible_rect(b)
    [v[0] + v[2] / 2, v[1] + v[3]]
  end
  want_feet = BattleUI::PARTY_SLOTS + BattleUI::ENEMY_SLOTS
  okf = true
  # first and last of each side stand on their slots (index 1 and 4 = middle)
  feet.each_with_index { |f, i| next if i == 1 or i == 4; okf = false if (f[0] - want_feet[i][0]).abs > 1 or (f[1] - want_feet[i][1]).abs > 1 }
  check("first and last fighters' feet on their slots: #{feet.inspect}", okf)
  # middle fighter: body centre (party: x and y, enemies: y) and plate halfway
  ctr = lambda { |bb| v = BattleUI.visible_rect(bb); [v[0] + v[2] / 2.0, v[1] + v[3] / 2.0] }
  [[$game_party.actors, false], [$game_troop.enemies, true]].each do |grp|
    m = grp[0][1]; fa = grp[0][0]; la = grp[0][2]
    cm = ctr.call(m); c0 = ctr.call(fa); c2 = ctr.call(la)
    okx = grp[1] ? (feet[grp[1] ? 4 : 1][0] - want_feet[grp[1] ? 4 : 1][0]).abs <= 1 : (cm[0] - (c0[0] + c2[0]) / 2.0).abs <= 1
    oky = (cm[1] - (c0[1] + c2[1]) / 2.0).abs <= 1
    check("#{grp[1] ? 'Enemy II' : 'party member 2'} (#{m.name}): body centre #{cm.collect { |q| q.round }.inspect} halfway between #{c0.collect { |q| q.round }.inspect} and #{c2.collect { |q| q.round }.inspect}#{grp[1] ? ' in height, x on its slot' : ''}", okx && oky)
    pm = BattleUI.plate_rect(m); p0 = BattleUI.plate_rect(fa); p2 = BattleUI.plate_rect(la)
    head = BattleUI.visible_rect(m)[1]
    pxo = grp[1] ? true : (pm[0] - (p0[0] + p2[0]) / 2.0).abs <= 1
    pyo = pm[1] == [((p0[1] + p2[1]) / 2.0).round, head - BattleUI::PLATE_GAP - BattleUI::PLATE_H].min
    check("#{m.name}'s plate #{pm[0, 2].inspect} halfway between #{p0[0, 2].inspect} and #{p2[0, 2].inspect}, not over the head (#{head})", pxo && pyo && pm[1] + pm[3] + BattleUI::PLATE_GAP <= head)
  end
  check("battlers at 0.7x", sp.battler_sprite(e0).zoom_x == 0.7 && sp.battler_sprite($game_party.actors[0]).zoom_y == 0.7)
  pr = BattleUI.plate_rect(e0)
  check("plate 4 px above the head", pr[1] + pr[3] + 4 == BattleUI.visible_rect(e0)[1])
  zs = ($game_party.actors + $game_troop.enemies).collect { |b| [BattleUI.slot_pos(b)[1], sp.battler_sprite(b).z] }
  check("lower battlers drawn in front (z from foot y)", zs.all? { |a| zs.all? { |b| a[0] <= b[0] || a[1] > b[1] } })
  check("battleback fills the screen", iv(sp, :@battleback_sprite).bitmap.width * iv(sp, :@battleback_sprite).zoom_x >= 640 && iv(sp, :@battleback_sprite).bitmap.height * iv(sp, :@battleback_sprite).zoom_y >= 480)
  shot(s, "out_01_command.rgb")

  #=== 2 command list ==========================================================
  key(s, Input::DOWN); i1 = cw.index
  hi = iv(cw, :@hi)
  fade = [hi[0][0].opacity, hi[1][0].opacity]
  key(s, Input::DOWN); i2 = cw.index
  key(s, Input::UP);   i3 = cw.index
  key(s, Input::UP);   i4 = cw.index
  key(s, Input::UP);   i5 = cw.index
  key(s, Input::DOWN); i6 = cw.index
  check("vertical list: down 1, down 2, up 1, up 0, up wraps to 3, down 0 (#{[i1, i2, i3, i4, i5, i6].inspect})", [i1, i2, i3, i4, i5, i6] == [1, 2, 1, 0, 3, 0])
  check("colour change fades: 2 frames after moving, new field #{fade[0]}, old field #{fade[1]} (both between 0 and 255)", fade[0] > 0 && fade[0] < 255 && fade[1] > 0 && fade[1] < 255)
  8.times { frame(s) }
  hi = iv(cw, :@hi)
  check("after #{BattleUI::FADE_FRAMES} frames: only the cursor field is highlighted", hi[0][0].opacity == 255 && !hi[1][0].visible)
  key(s, Input::B)
  check("cancel in the command window does nothing", cw.visible && cw.active && iv(s, :@phase) == 3)

  #=== 3 Angreifen: one enemy =================================================
  actor = hud.active_battler
  key(s, Input::C)
  tg = iv(s, :@enemy_arrow)
  living = $game_troop.enemies.select { |e| e.exist? }
  check("Angreifen -> first living enemy targeted", tg.is_a?(BattleUI::Targeter) && hud.targets == [living[0]])
  x0 = cw.sprites[0].x
  10.times { frame(s) }
  check("menu stays, dimmed (#{cw.sprites[0].opacity}) and still while the target is chosen", cw.visible && cw.dim && cw.sprites[0].opacity == BattleUI::DIM_OPACITY && cw.sprites[0].x == x0)
  check("turn order: the target lights up too (#{tp.highlighted.collect { |b| b.name }.inspect})", tp.highlighted.include?(living[0]) && tp.highlighted.include?(actor))
  check("top bar '#{tg.title}'", tg.title == "Angreifen · Ziel wählen" && iv(hud, :@bar).visible)
  key(s, Input::DOWN)
  check("Down -> next enemy (#{tg.index})", hud.targets == [living[1]])
  key(s, Input::B)
  check("Cancel -> back to the command window", iv(s, :@enemy_arrow) == nil && cw.visible && cw.active && !cw.dim && hud.targets.empty?)
  key(s, Input::C)
  key(s, Input::DOWN)
  tg = iv(s, :@enemy_arrow)
  target = hud.targets[0]
  r = info_rects(hud)
  check("one info window (180 wide), on screen", r.size == 1 && r[0][2] == 180 && inside?(r[0]))
  check("info window does not cover the active character", BattleUI.overlap(r[0], BattleUI.visible_rect(actor)) == 0)
  check("info window does not cover its target", BattleUI.overlap(r[0], BattleUI.visible_rect(target)) == 0)
  pv = BattleUI.preview(actor, target, :attack, nil)
  log("preview on #{target.name}: KP #{pv['hp']} -> #{pv['after']}, Schaden #{pv['dmg']}, Treffer #{pv['hit']} %, Krit #{pv['crit']} %")
  check("preview = Str - Def / 100 + Luck - Luck / CrtR + Luck", pv["dmg"] == [actor.str - target.pdef, 0].max && pv["hit"] == [100 + actor.luck - target.luck, 100].min && pv["crit"] == (pv["dmg"] > 0 ? actor.crit_chance : 0))
  xs = []
  60.times { frame(s); xs.push(iv(hud, :@brackets)[0][1][0].x) }
  r0 = iv(hud, :@brackets)[0][2]
  check("target brackets grow and shrink by #{BattleUI::BRACKET_PULSE} px (top-left corner x #{xs.min}..#{xs.max}, box at #{r0[0]})", xs.max == r0[0] && xs.min == r0[0] - BattleUI::BRACKET_PULSE)
  shot(s, "out_02_target.rgb")
  hp0 = target.hp
  key(s, Input::C)
  run_until(s, 60) { target.hp != hp0 or target.damage == "Miss" }
  loss = hp0 - target.hp
  check("the hit deals the previewed damage (#{loss}, preview #{pv['dmg']}, crit #{actor.apply_crit_damage(pv['dmg'])})", [0, pv["dmg"], [actor.apply_crit_damage(pv["dmg"]), hp0].min, [pv["dmg"], hp0].min].include?(loss))
  check("after choosing: command gone, ring gone, the character acts", !cw.visible && hud.active_battler == nil && $events.include?("act " + actor.name))

  #=== 4 area skill ============================================================
  ok = run_until(s) { iv(s, :@phase) == 3 and cw.visible or $game_temp.battle_turn > 1 }
  actor = hud.active_battler
  check("next party member gets the command window (#{actor ? actor.name : '-'})", ok && actor != nil)
  key(s, Input::DOWN)
  key(s, Input::C)
  sw = iv(s, :@skill_window)
  check("Skill -> skill list next to the character, menu hidden (#{sw ? sw.data.collect { |x| x.name }.inspect : '-'})", sw.is_a?(BattleUI::ListPanel) && sw.visible && !cw.visible && sw.x + BattleUI::LIST_W <= BattleUI.visible_rect(actor)[0])
  desc = sw.skill ? sw.skill.description.to_s : ""
  check("its description in the top bar ('#{desc}')", sw.skill != nil && iv(hud, :@bar).visible == (desc != ""))
  shot(s, "out_02b_skills.rgb")
  key(s, Input::C)
  tg = iv(s, :@enemy_arrow)
  living = $game_troop.enemies.select { |e| e.exist? }
  check("area skill: all living enemies targeted (#{hud.targets.size})", tg != nil && tg.all && hud.targets == living)
  check("top bar '#{tg.title}'", tg.title == "Skill · Ziel: alle Gegner")
  r = iv(hud, :@info_sprites).collect { |x| [x.x, x.y, x.bitmap.width - 4, x.bitmap.height - 4] }
  rows = living.collect { |e| [BattleUI::COLUMN_X, BattleUI::COLUMN_Y[e.bui_slot]] }
  check("one window per enemy in the middle column, row = slot (#{r.collect { |x| [x[0], x[1]] }.inspect})", r.collect { |x| [x[0], x[1]] } == rows)
  check("column windows are on screen", r.all? { |x| inside?(x) })
  hits = []
  r.each { |x| ($game_party.actors + living).each { |a| hits.push([a.name, BattleUI.visible_rect(a)]) if BattleUI.overlap(x, BattleUI.visible_rect(a)) > 0 } }
  check("column windows do not cover any fighter #{hits.uniq.inspect}", hits.empty?)
  puts "bodies: " + ($game_party.actors + living).collect { |a| [a.name, BattleUI.visible_rect(a)] }.inspect
  check("I/II/III seals next to the enemy plates (#{iv(hud, :@seals).size})", iv(hud, :@seals).size == living.size)
  check("gold brackets on every enemy", iv(hud, :@brackets).size == living.size)
  key(s, Input::DOWN)
  check("Down does not change area targets", hud.targets == living)
  pvs = living.collect { |e| BattleUI.preview(actor, e, :skill, sk) }
  pvs.each_with_index { |p, i| log("preview #{living[i].name}: KP #{p['hp']} -> #{p['after']}, Schaden #{p['dmg']}, Treffer #{p['hit']} %, Krit #{p['crit']} %") }
  shot(s, "out_03_area.rgb")
  key(s, Input::B)
  check("Cancel -> back to the skill list", iv(s, :@enemy_arrow) == nil && iv(s, :@skill_window) != nil)
  frame(s)
  check("skill list visible again", iv(s, :@skill_window).visible)
  key(s, Input::C)
  hp0 = living.collect { |e| e.hp }
  key(s, Input::C)
  run_until(s, 60) { iv(s, :@phase4_step) >= 4 }
  losses = []
  living.each_with_index { |e, i| losses.push(hp0[i] - e.hp) }
  okd = true
  living.each_with_index { |e, i| okd = false unless [0, [pvs[i]["dmg"], hp0[i]].min].include?(losses[i]) }
  check("area skill deals exactly the previewed damage, no variance (#{losses.inspect} vs #{pvs.collect { |p| p['dmg'] }.inspect})", okd)

  #=== 5 Checken / next rounds =================================================
  ok = run_until(s) { (iv(s, :@phase) == 3 and cw.visible) or $game_temp.gameover }
  if ok and iv(s, :@phase) == 3
    key(s, Input::UP)
    key(s, Input::C)
    check("Checken opens the placeholder", hud.placeholder? && !cw.active)
    shot(s, "out_04_check.rgb")
    key(s, Input::B)
    check("Cancel closes it", !hud.placeholder? && cw.active && cw.visible)
    key(s, Input::DOWN)
    key(s, Input::C)
    key(s, Input::C)
  end
  ok = run_until(s, 1500) { $game_temp.battle_turn >= 2 and iv(s, :@phase) == 3 and cw.visible or $game_temp.gameover or iv(s, :@phase) == 5 }
  check("round 2 starts directly with the next turn (turn #{$game_temp.battle_turn}, phase #{iv(s, :@phase)})", ok)
  log("events: " + $events.join(", "))

  #=== 7 fixed slots: dead enemy leaves a gap, KO party member stays ========
  ok = run_until(s, 1500) { iv(s, :@phase) == 3 and cw.visible }
  if ok
    sp = iv(s, :@spriteset)
    $game_troop.enemies.each { |e| e.hp = e.maxhp }
    20.times { frame(s) }
    e1 = $game_troop.enemies[0]; e2 = $game_troop.enemies[1]; e3 = $game_troop.enemies[2]
    before = [e2, e3].collect { |e| [e.screen_x, e.screen_y, BattleUI.plate_rect(e)] }
    e1.hp = 0
    run_until(s, 200) { sp.battler_sprite(e1).opacity == 0 and !sp.effect? }
    after = [e2, e3].collect { |e| [e.screen_x, e.screen_y, BattleUI.plate_rect(e)] }
    check("Enemy I dies -> Enemy II and III stay where they were", before == after && e2.bui_slot == 1 && e3.bui_slot == 2)
    check("Enemy I faded out, its plate too", sp.battler_sprite(e1).opacity == 0 && iv(hud, :@plates)[e1].opacity == 0)
    key(s, Input::C)
    check("Angreifen skips the dead Enemy I -> Enemy II", hud.targets == [e2])
    key(s, Input::DOWN)
    check("Down -> Enemy III, Down again -> back to II", hud.targets == [e3])
    key(s, Input::DOWN)
    check("(wraps to II)", hud.targets == [e2])
    key(s, Input::B)
    a = ($game_party.actors - [hud.active_battler])[0]
    pa = [a.screen_x, a.screen_y, BattleUI.plate_rect(a)]
    a.hp = 0
    run_until(s, 80) { sp.battler_sprite(a).opacity == BattleUI::KO_OPACITY }
    t = sp.battler_sprite(a).tone
    check("#{a.name} falls: stays in the slot, dimmed (opacity #{sp.battler_sprite(a).opacity}) and grey", [a.screen_x, a.screen_y, BattleUI.plate_rect(a)] == pa && sp.battler_sprite(a).opacity == BattleUI::KO_OPACITY && t.gray == 255)
    shot(s, "out_05_fixed.rgb")
    a.hp = a.maxhp
    run_until(s, 80) { sp.battler_sprite(a).opacity == 255 }
    t = sp.battler_sprite(a).tone
    check("revived: same slot, normal look", [a.screen_x, a.screen_y, BattleUI.plate_rect(a)] == pa && sp.battler_sprite(a).opacity == 255 && t.gray == 0)
  end

  #=== 8 KP order: animation first, then number + bar slide together ========
  # one action chosen directly for the active party member; records per frame
  # [step, real KP, plate KP, animation running, damage number showing, grey]
  def bt_act(s, kind, id, target_index, watch, frames = 160)
    s.instance_eval do
      a = @active_battler.current_action
      a.kind = kind
      a.basic = 0 if kind == 0
      a.skill_id = id if kind == 1
      a.target_index = target_index
      phase3_next_actor
    end
    sp = iv(s, :@spriteset)
    recs = []
    frames.times do
      frame(s)
      w = sp.battler_sprite(watch)
      recs.push([iv(s, :@phase4_step), watch.hp, BattleUI.shown_hp(watch),
                 w.instance_variable_get(:@_animation_duration).to_i > 0,
                 w.instance_variable_get(:@_damage_duration).to_i > 0,
                 w.tone.gray == 255, $fc])
    end
    return recs
  end
  # Array#index with a block (Ruby 1.8.1 has none)
  def bt_index(list)
    list.each_with_index { |x, i| return i if yield(x) }
    return nil
  end
  # checks shared by damage and heal
  def bt_order(label, recs, old, new)
    anim = recs.select { |r| r[3] }
    check("#{label}: the animation plays (#{anim.size} frames)", anim.size > 0)
    check("#{label}: real KP changes before the animation ends (so holding matters)", anim.find { |r| r[1] != old } != nil)
    check("#{label}: plate keeps #{old} KP while the animation plays", anim.all? { |r| r[2] == old })
    i = bt_index(recs) { |r| r[2] != old }
    check("#{label}: plate KP starts moving (frame #{i})", i != nil)
    return if i == nil
    check("#{label}: ... after the animation, together with the damage number", !recs[i][3] && recs[i][4])
    j = bt_index(recs) { |r| r[2] == new }
    vals = recs[i..j].collect { |r| r[2] }.uniq
    check("#{label}: bar and number slide #{old} -> #{new} in #{j - i + 1} frames over #{vals.size} values", j != nil && j - i + 1 >= 5 && j - i + 1 <= BattleUI::SLIDE_FRAMES + 3 && vals.size >= 4)
  end
  ok = run_until(s, 1500) { iv(s, :@phase) == 3 and cw.visible }
  if ok
    sp = iv(s, :@spriteset)
    $game_troop.enemies.each { |e| e.hp = e.maxhp }
    $game_party.actors.each { |a| a.recover_all }
    40.times { frame(s) }
    user = hud.active_battler
    tgt = $game_troop.enemies.find { |e| e.exist? }
    def user.str; return 40; end
    $bt_anim = (1...$data_animations.size).find { |i| $data_animations[i] != nil and $data_animations[i].frame_max >= 8 }
    log("test animation: #{$bt_anim} #{$data_animations[$bt_anim].name} (#{$data_animations[$bt_anim].frame_max} frames)")
    def user.animation2_id; return $bt_anim; end
    old = tgt.hp
    recs = bt_act(s, 0, 0, tgt.index, tgt)
    log("attack #{user.name} -> #{tgt.name}: #{old} -> #{tgt.hp}")
    bt_order("hit", recs, old, tgt.hp)
    class << user; remove_method :str; remove_method :animation2_id; end

    # heal: an ally at half KP
    ok = run_until(s, 1500) { iv(s, :@phase) == 3 and cw.visible }
    user = hud.active_battler
    ally = ($game_party.actors - [user])[0]
    ally.hp = ally.maxhp / 3
    30.times { frame(s) }
    heal = RPG::Skill.new
    heal.id = $data_skills.size; heal.name = "Test-Heilung"; heal.scope = 3; heal.occasion = 0
    heal.power = -60; heal.int_f = 100; heal.hit = 100; heal.sp_cost = 0
    heal.animation1_id = 0; heal.animation2_id = $bt_anim
    $data_skills.push(heal)
    user.learn_skill(heal.id)
    old = ally.hp
    recs = bt_act(s, 1, heal.id, $game_party.actors.index(ally), ally)
    log("heal #{user.name} -> #{ally.name}: #{old} -> #{ally.hp}")
    bt_order("heal", recs, old, ally.hp)

    # knock-out: the KO look and the defeat sound wait for the empty bar
    ok = run_until(s, 1500) { iv(s, :@phase) == 3 and cw.visible }
    user = hud.active_battler
    ally = ($game_party.actors - [user]).find { |a| !a.dead? }
    hit = RPG::Skill.new
    hit.id = $data_skills.size; hit.name = "Test-Hieb"; hit.scope = 3; hit.occasion = 0
    hit.power = 999; hit.atk_f = 100; hit.str_f = 100; hit.hit = 100; hit.sp_cost = 0
    hit.animation1_id = 0; hit.animation2_id = $bt_anim
    $data_skills.push(hit)
    user.learn_skill(hit.id)
    old = ally.hp
    $se.clear
    recs = bt_act(s, 1, hit.id, $game_party.actors.index(ally), ally)
    log("KO #{user.name} -> #{ally.name}: #{old} -> #{ally.hp}")
    check("the blow knocks #{ally.name} out", ally.dead?)
    bt_order("KO", recs, old, 0)
    z = bt_index(recs) { |r| r[2] == 0 }
    grey = bt_index(recs) { |r| r[5] }
    se = $se.select { |x| x[1] == $data_system.actor_collapse_se.name }
    check("KO look starts when the bar is empty, not before (grey at #{grey}, empty at #{z})", z != nil && grey != nil && grey >= z && grey <= z + 1)
    check("defeat sound '#{$data_system.actor_collapse_se.name}' once, when the bar is empty (#{se.collect { |x| x[0] }.inspect}, empty at frame #{z ? recs[z][6] : '-'})", se.size == 1 && z != nil && (se[0][0] - recs[z][6]).abs <= 1)
  end
  s.bt_close
  $game_temp.in_battle = false

  #=== 6 only the first 3 party members fight; the party is kept ============
  $game_party.battle_ui_actors = party
  $game_party.actors.each { |a| a.recover_all }
  s2 = Scene_Battle.new
  $bt_size = nil
  class << s2
    def update
      $bt_size = $game_party.actors.size
      $scene = nil
    end
  end
  $scene = s2
  s2.main
  check("5 in the party: 3 fight (#{$bt_size}), all 5 still in the party afterwards (#{$game_party.actors.size})", $bt_size == 3 && $game_party.actors.size == 5)
rescue Exception => ex
  log("ERROR " + ex.class.to_s + ": " + ex.message + "\n" + ex.backtrace[0, 10].join("\n"))
end
File.open("battle_log.txt", "w") { |f| f.write($log.join("\n")) }
exit
