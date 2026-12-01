#==============================================================================
# ** Battle UI  v1.0
#------------------------------------------------------------------------------
#  Side-view battle screen for every battle (normal battles, battle tests and
#  the FE Tactics fights). Place it below "Book Menu", above "Main".
#
#  - The battleback fills the screen. Enemies stand on the left (mirrored),
#    the party on the right; lower units are drawn in front.
#  - A KP plate above every fighter (green: party, wine red: enemies).
#  - No Fight / Escape window. Every round all fighters act in turn order
#    (Spd, then Luck, then party first - script "Attributes"); when a party
#    member's turn comes, the command window opens and they act right away.
#  - Commands: Angreifen, Skill, Item, Checken (Checken: placeholder).
#  - Targeting with gold corner brackets and a preview window (KP after the
#    hit, Schaden, Treffer, Krit). Skills that hit all enemies target all of
#    them at once with one small preview window each.
#  - Only the first MAX_ACTORS party members and MAX_ENEMIES troop enemies
#    take part in a battle.
#  The preview uses the same methods as the real attack / skill (script
#  "Attributes": attack_damage_to, hit_chance_on, crit_chance,
#  skill_damage_from, skill_hit_chance, skill_crit_chance).
#==============================================================================

module BattleUI
  #--------------------------------------------------------------------------
  # * Slots: feet (bottom centre of the visible battler) of every fighter.
  #   Enemy I, II, III = troop order; Party 1, 2, 3 = squad order (leader
  #   first). Each fighter gets its slot once when the battle starts and
  #   keeps it (dead enemies leave their slot empty, nobody moves up).
  #--------------------------------------------------------------------------
  ENEMY_SLOTS = [[180, 288], [82, 354], [200, 440]]
  PARTY_SLOTS = [[439, 288], [510, 354], [579, 440]]
  # 4th party slot (pet, later): add a 4th [x, y] above and set MAX_ACTORS 4
  MAX_ENEMIES = 3
  MAX_ACTORS  = 3
  BATTLER_ZOOM   = 0.7       # size of all battlers in battle
  MIRROR_ENEMIES = true      # enemies face right
  MIRROR_ACTORS  = false     # party battlers already face left
  KO_OPACITY     = 110       # knocked-out party member: dimmed and grey
  # KP plates keep the old KP until the damage number pops up (after the
  # animation); then bar and number slide to the new value in this many frames
  SLIDE_FRAMES   = 20        # 0.5 s at 40 FPS
  PLATE_W   = 100
  PLATE_H   = 28
  PLATE_GAP = 4              # space between the KP plate and the head
  #--- Command window (top right) -------------------------------------------
  COMMAND_W      = 220
  COMMAND_H      = 110
  COMMAND_MARGIN = 10
  COMMANDS  = ["Angreifen", "Skill", "Item", "Checken"]
  TURN_TEXT = "ist am Zug"
  #--- Texts ----------------------------------------------------------------
  TEXT_ATTACK      = "Angreifen"
  TEXT_SKILL       = "Skill"
  TEXT_ITEM        = "Item"
  TEXT_CHOOSE      = "Ziel wählen"
  TEXT_ALL_ENEMIES = "Ziel: alle Gegner"
  TEXT_ALL_ALLIES  = "Ziel: alle Verbündeten"
  TEXT_HP          = "KP"
  TEXT_DAMAGE      = "Schaden"
  TEXT_HIT         = "Treffer"
  TEXT_CRIT        = "Krit"
  CHECK_TITLE      = "Checken"
  CHECK_TEXT       = "Noch nicht verfügbar."
  #--- Sizes ----------------------------------------------------------------
  INFO_W  = 180      # single target preview window
  INFO_H  = 136
  # area skills: one window per enemy in a column in the middle, row = slot
  COLUMN_X = 251
  COLUMN_W = 136
  COLUMN_H = 98
  COLUMN_Y = [93, 201, 309]  # rows for Enemy I, II, III
  ROMAN    = ["I", "II", "III", "IV", "V", "VI"]
  SEAL_D   = 24              # seal next to an enemy plate (diameter)
  TAIL    = 8        # length of the pointer tail
  GAP     = 12       # space between a preview window and its target
  RING_W  = 72       # gold ring at the active character's feet
  RING_H  = 16
  BRACKET_LEN  = 16  # corner brackets around targets
  BRACKET_PULSE = 3   # px the corners move out and back (grow / shrink)
  BRACKET_SIZE = 3
  BRACKET_PAD  = 6
  BAR_Y   = 10       # top bar ("Angreifen · Ziel wählen")
  HUD_Z   = 150      # windows of this script (above the battle sprites)
  # FE Tactics: EXP / gold boxes after a fight (one column in the middle)
  REWARD_X    = 250
  REWARD_Y    = 110
  REWARD_STEP = 70
  #--- Fonts (first one installed is used) ----------------------------------
  HEAD_FONTS = ["Almendra", "IM Fell English SC", "Alegreya SC", "Georgia", "Times New Roman"]
  BODY_FONTS = ["Almendra", "Alegreya", "Georgia", "Times New Roman"]
  # false: headings are normal writing ("Angreifen"); true: fake small caps
  # (big first letter, the rest as smaller capitals) for fonts without "SC"
  FAKE_SMALL_CAPS = false
  SMALL_CAPS = 0.78  # lowercase size for fake small caps (heading fonts without "SC")
  ASCENT     = 0.78
  SC_KERN    = 2     # px closed between a capital and the small capitals after it
  #--- Colours --------------------------------------------------------------
  def self.rgb(hex, a = 255)
    return Color.new(hex[0, 2].hex, hex[2, 2].hex, hex[4, 2].hex, a)
  end
  GOLD        = rgb("C9A04A")
  GOLD_BRIGHT = rgb("F6D46A")
  STITCH      = rgb("8C7A3E")
  NAME_GOLD   = rgb("E8C877")
  CREAM       = rgb("F1EEDC")
  SUB_TEXT    = rgb("B9CBBF")
  GREEN_BG    = rgb("1E3A30")
  GREEN_LINE  = rgb("3E6656")
  GREEN_TRACK = rgb("0D1D17")
  GREEN_BAR   = rgb("4FA83A")
  RED_BG      = rgb("4A1A22")
  RED_LINE    = rgb("7A3A44")
  RED_TRACK   = rgb("22090E")
  RED_BAR     = rgb("D2463A")
  LOSS        = rgb("F2A79A")
  BUTTON      = rgb("2A4C3F")
  PARCHMENT   = rgb("F1E4C3")
  DARK_RED    = rgb("7A1F1F")
  DARK_TEXT   = rgb("3A2A1C")
  DARK_LABEL  = rgb("6A5640")
  AFTER_DARK  = rgb("A3222A")
  SHADOW      = Color.new(0, 0, 0, 80)

  #==========================================================================
  # * General
  #==========================================================================
  # Name on plates and windows, with the level ("Soldat Lvl. 1", "Sascha Lvl. 5")
  def self.display_name(b)
    return b.name unless b.respond_to?(:level)
    return b.name + " Lvl. " + b.level.to_s
  end

  def self.on?
    return $scene.is_a?(Scene_Battle)
  end

  def self.first_font(list)
    list.each { |n| return n if Font.exist?(n) }
    return list[-1]
  end
  def self.head_font
    @head_font = first_font(HEAD_FONTS) if @head_font == nil
    return @head_font
  end
  def self.body_font
    @body_font = first_font(BODY_FONTS) if @body_font == nil
    return @body_font
  end
  # The heading font draws small caps itself ("... SC")?
  def self.real_small_caps?
    return (head_font =~ /SC$/) != nil
  end

  #==========================================================================
  # * Battler graphics: visible (non-transparent) part, cached per graphic
  #==========================================================================
  # [bitmap width, bitmap height, left, top, width, height] of the opaque part
  def self.graphic(b)
    key = b.battler_name.to_s + "/" + b.battler_hue.to_s
    @graphics = {} if @graphics == nil
    return @graphics[key] if @graphics[key] != nil
    begin
      bmp = RPG::Cache.battler(b.battler_name, b.battler_hue)
    rescue Exception
      return (@graphics[key] = [32, 32, 0, 0, 32, 32])
    end
    w = bmp.width
    h = bmp.height
    l = w; t = h; r = -1; bo = -1
    y = 0
    while y < h
      x = 0
      while x < w
        if bmp.get_pixel(x, y).alpha > 40
          l = x if x < l
          r = x if x > r
          t = y if y < t
          bo = y if y > bo
        end
        x += 2
      end
      y += 2
    end
    if r < 0
      @graphics[key] = [w, h, 0, 0, w, h]
    else
      l = [l - 1, 0].max
      t = [t - 1, 0].max
      @graphics[key] = [w, h, l, t, [r + 2, w].min - l, [bo + 2, h].min - t]
    end
    return @graphics[key]
  end

  def self.mirror?(b)
    return b.is_a?(Game_Enemy) ? MIRROR_ENEMIES : MIRROR_ACTORS
  end

  # Give every fighter its fixed slot (called once when the battle starts)
  def self.assign_slots
    $game_party.actors.each_with_index do |a, i|
      a.bui_slot = (i < [MAX_ACTORS, PARTY_SLOTS.size].min ? i : nil)
      # a Begleiter (script "Pets") fights alone in the middle party slot
      a.bui_slot = 1 if defined?(Game_Pet) and a.is_a?(Game_Pet)
    end
    $game_troop.enemies.each_with_index do |e, i|
      e.bui_slot = (i < ENEMY_SLOTS.size ? i : nil)
    end
    ($game_party.actors + $game_troop.enemies).each do |b|
      b.bui_hold_hp = nil
      b.bui_shown_hp = nil
      b.bui_slide = nil
    end
  end

  #--------------------------------------------------------------------------
  # * KP shown on the plates. While an action is shown (animation), a target
  #   keeps its KP from before the action (bui_hold_hp); when the damage
  #   number pops up, the shown KP slides to the real value.
  #--------------------------------------------------------------------------
  def self.target_hp(b)
    return b.bui_hold_hp != nil ? b.bui_hold_hp : b.hp
  end
  def self.shown_hp(b)
    return b.bui_shown_hp != nil ? b.bui_shown_hp.round : target_hp(b)
  end
  # Plate bar has reached 0 (KO look, collapse and its sound start now)
  def self.bar_empty?(b)
    return shown_hp(b) <= 0
  end
  # One frame of sliding towards the target KP
  def self.slide_hp(b)
    t = target_hp(b)
    s = b.bui_shown_hp
    if s == nil
      b.bui_shown_hp = t.to_f
      return
    end
    return if s == t
    if b.bui_slide == nil or b.bui_slide[0] != t
      b.bui_slide = [t, [(t - s).abs / SLIDE_FRAMES.to_f, 0.01].max]
    end
    step = b.bui_slide[1]
    s = (s < t) ? [s + step, t].min : [s - step, t].max
    s = t if (s - t).abs < 0.001
    b.bui_shown_hp = s
    b.bui_slide = nil if s == t
  end

  # Feet position of a battler's slot as in the table (nil: not in the battle)
  def self.base_slot_pos(b)
    i = b.bui_slot
    return nil if i == nil
    return (b.is_a?(Game_Enemy) ? ENEMY_SLOTS[i] : PARTY_SLOTS[i])
  end

  #--------------------------------------------------------------------------
  # * Middle fighter (slot 2 of 3): its body sits halfway between the first
  #   and the last fighter of its side, whatever the sprite sizes. Party:
  #   body centre halfway in x and y. Enemies: only the height (y); x stays
  #   on the slot. Only when slots 1 and 3 are both taken.
  #--------------------------------------------------------------------------
  def self.side_battler(enemy, slot)
    list = enemy ? $game_troop.enemies : $game_party.actors
    return list.find { |x| x.bui_slot == slot }
  end
  def self.middle_partners(b)
    return nil unless b.bui_slot == 1
    enemy = b.is_a?(Game_Enemy)
    a = side_battler(enemy, 0)
    c = side_battler(enemy, 2)
    return nil if a == nil or c == nil
    return [a, c]
  end
  # Centre of the visible body when standing on its own slot
  def self.base_center(b)
    pos = base_slot_pos(b)
    g = graphic(b)
    return [pos[0], pos[1] - g[5] * BATTLER_ZOOM / 2.0]
  end

  # Feet position of a battler (nil: not in the battle)
  def self.slot_pos(b)
    pos = base_slot_pos(b)
    return pos if pos == nil
    ends = middle_partners(b)
    return pos if ends == nil
    ca = base_center(ends[0])
    cc = base_center(ends[1])
    cx = b.is_a?(Game_Enemy) ? pos[0] : (ca[0] + cc[0]) / 2.0
    cy = (ca[1] + cc[1]) / 2.0
    return [cx.round, (cy + graphic(b)[5] * BATTLER_ZOOM / 2.0).round]
  end

  # Sprite x (bitmap centre) so the visible part is centred on the slot
  def self.screen_x(b)
    pos = slot_pos(b)
    return nil if pos == nil
    g = graphic(b)
    off = ((g[2] + g[4] / 2.0) - g[0] / 2) * BATTLER_ZOOM
    off = -off if mirror?(b)
    return (pos[0] - off).round
  end

  # Sprite y (bitmap bottom) so the visible feet stand on the slot
  def self.screen_y(b)
    pos = slot_pos(b)
    return nil if pos == nil
    g = graphic(b)
    return (pos[1] + (g[1] - g[3] - g[5]) * BATTLER_ZOOM).round
  end

  # Visible part on screen (zoomed): [x, y, w, h]
  def self.visible_rect(b)
    g = graphic(b)
    z = on? ? BATTLER_ZOOM : 1.0
    x0 = b.screen_x - (g[0] / 2) * z
    y0 = b.screen_y - g[1] * z
    lx = mirror?(b) ? (g[0] - g[2] - g[4]) : g[2]
    return [(x0 + lx * z).round, (y0 + g[3] * z).round, (g[4] * z).round, (g[5] * z).round]
  end

  # Drawing order: lower feet = in front
  def self.depth(b)
    pos = slot_pos(b)
    return 0 if pos == nil
    return pos[1] * 4
  end

  # KP plate: centred PLATE_GAP px above the head
  # (middle fighter: halfway between the plates of the first and the last;
  #  enemies only in height; never lower than PLATE_GAP above its head)
  def self.plate_rect(b)
    v = visible_rect(b)
    x = v[0] + v[2] / 2 - PLATE_W / 2
    y = v[1] - PLATE_GAP - PLATE_H
    ends = middle_partners(b)
    if ends != nil
      ra = plate_rect(ends[0])
      rc = plate_rect(ends[1])
      x = ((ra[0] + rc[0]) / 2.0).round unless b.is_a?(Game_Enemy)
      y = [((ra[1] + rc[1]) / 2.0).round, y].min
    end
    return [x, y, PLATE_W, PLATE_H]
  end

  #==========================================================================
  # * Preview of an attack / skill on a target (same formulas as the hit)
  #   Returns {"dmg", "hit", "crit", "hp", "after", "maxhp"} or nil.
  #==========================================================================
  def self.preview(user, target, kind, obj)
    if kind == :attack
      return nil unless user.respond_to?(:attack_damage_to)
      dmg  = user.attack_damage_to(target)
      hit  = [user.hit_chance_on(target), 100].min
      crit = dmg > 0 ? user.crit_chance : 0
    elsif kind == :skill and obj != nil
      return nil unless target.respond_to?(:skill_damage_from)
      dmg  = target.skill_damage_from(user, obj)
      hit  = target.skill_hit_chance(user, obj)
      crit = target.skill_crit_chance(user, obj)
    else
      return nil
    end
    after = [[target.hp - dmg, 0].max, target.maxhp].min
    return { "dmg" => dmg.round, "hit" => [[hit.round, 0].max, 100].min,
             "crit" => [[crit.round, 0].max, 100].min, "hp" => target.hp,
             "after" => after, "maxhp" => target.maxhp }
  end

  #==========================================================================
  # * Drawing helpers
  #==========================================================================
  def self.mix(a, b, t)
    return Color.new(a.red * (1 - t) + b.red * t, a.green * (1 - t) + b.green * t,
                     a.blue * (1 - t) + b.blue * t, a.alpha * (1 - t) + b.alpha * t)
  end

  # Rectangle with 1 px cut corners
  def self.fill_round(b, x, y, w, h, color)
    return if w <= 0 or h <= 0
    b.fill_rect(x + 1, y, w - 2, h, color)
    b.fill_rect(x, y + 1, w, h - 2, color)
  end

  def self.frame(b, x, y, w, h, color, t = 1)
    b.fill_rect(x, y, w, t, color)
    b.fill_rect(x, y + h - t, w, t, color)
    b.fill_rect(x, y, t, h, color)
    b.fill_rect(x + w - t, y, t, h, color)
  end

  # Dashed rectangle (the "stitch line")
  def self.stitch(b, x, y, w, h, color, on = 3, off = 3)
    i = 0
    while i < w
      n = [on, w - i].min
      b.fill_rect(x + i, y, n, 1, color)
      b.fill_rect(x + i, y + h - 1, n, 1, color)
      i += on + off
    end
    i = 0
    while i < h
      n = [on, h - i].min
      b.fill_rect(x, y + i, 1, n, color)
      b.fill_rect(x + w - 1, y + i, 1, n, color)
      i += on + off
    end
  end

  # Green "book" panel: shadow, gold border, green inside, dashed stitch
  def self.book_panel(b, x, y, w, h, border = 2, stitch_inset = 5)
    fill_round(b, x + 3, y + 3, w, h, SHADOW)
    fill_round(b, x, y, w, h, GOLD)
    b.fill_rect(x + border, y + border, w - border * 2, h - border * 2, GREEN_BG)
    if stitch_inset > 0
      stitch(b, x + stitch_inset, y + stitch_inset, w - stitch_inset * 2,
             h - stitch_inset * 2, STITCH)
    end
  end

  # Triangle; dir = direction the tip points (:left, :right, :up, :down)
  def self.triangle(b, dir, tx, ty, len, half, color)
    for k in 0...len
      wk = (half * k.to_f / len).round
      case dir
      when :left  then b.fill_rect(tx + k, ty - wk, 1, wk * 2 + 1, color)
      when :right then b.fill_rect(tx - k, ty - wk, 1, wk * 2 + 1, color)
      when :up    then b.fill_rect(tx - wk, ty + k, wk * 2 + 1, 1, color)
      when :down  then b.fill_rect(tx - wk, ty - k, wk * 2 + 1, 1, color)
      end
    end
  end

  #--------------------------------------------------------------------------
  # * Text
  #--------------------------------------------------------------------------
  UPPER = { "ä" => "Ä", "ö" => "Ö", "ü" => "Ü" }

  # Small caps as runs [[text, size], ...]
  def self.sc_runs(text, size)
    return [[text, size]] if real_small_caps? or !FAKE_SMALL_CAPS
    small = (size * SMALL_CAPS).round
    runs = []
    text.scan(/./mu).each do |ch|
      if ch =~ /\A[a-z]\z/
        c = ch.upcase; s = small
      elsif UPPER[ch] != nil
        c = UPPER[ch]; s = small
      elsif ch == "ß"
        c = ch; s = small
      else
        c = ch; s = size
      end
      if runs.size > 0 and runs[-1][1] == s
        runs[-1][0] += c
      else
        runs.push([c.dup, s])
      end
    end
    return runs
  end

  def self.sc_width(b, text, size, bold = false)
    b.font.name = head_font
    b.font.bold = bold
    w = 0
    sc_runs(text, size).each { |r| b.font.size = r[1]; w += b.text_size(r[0]).width }
    return w
  end

  # Small caps heading text; squeezed if wider than w
  def self.draw_sc(b, x, y, w, h, text, size, color, align = 0, bold = false)
    runs = sc_runs(text, size)
    b.font.name = head_font
    b.font.bold = bold
    b.font.italic = false
    b.font.color = color
    widths = runs.collect { |r| b.font.size = r[1]; b.text_size(r[0]).width }
    # text_size leaves a little space after each run: close the gap between runs
    for i in 0...widths.size - 1
      widths[i] = [widths[i] - SC_KERN, 1].max
    end
    total = widths.inject(0) { |t, v| t + v }
    scale = (total > w and total > 0) ? w.to_f / total : 1.0
    tw = total * scale
    cx = x
    cx = x + (w - tw) / 2.0 if align == 1
    cx = x + w - tw if align == 2
    b.font.size = size
    bh = b.text_size("H").height
    base = y + (h - bh) / 2.0 + bh * ASCENT
    runs.each_with_index do |r, i|
      b.font.size = r[1]
      rh = b.text_size("H").height
      ty = (base - rh * ASCENT).round
      rw = widths[i] * scale
      if scale < 1.0
        b.draw_text(cx.round, ty, [rw.round, 1].max, rh, r[0])
      else
        b.draw_text(cx.round, ty, rw.round + 4, rh, r[0])
      end
      cx += rw
    end
    return tw
  end

  def self.draw_body(b, x, y, w, h, text, size, color, align = 0, bold = false)
    b.font.name = body_font
    b.font.size = size
    b.font.bold = bold
    b.font.italic = false
    b.font.color = color
    b.draw_text(x, y, w, h, text, align)
  end

  def self.body_width(b, text, size, bold = false)
    b.font.name = body_font
    b.font.size = size
    b.font.bold = bold
    return b.text_size(text).width
  end

  #--------------------------------------------------------------------------
  # * KP bar: track, remaining part, the part the hit takes away (lighter)
  #--------------------------------------------------------------------------
  def self.hp_bar(b, x, y, w, h, hp, after, maxhp, track, bar, loss = nil)
    fill_round(b, x, y, w, h, track)
    m = [maxhp, 1].max
    iw = w - 2
    cur = (iw * hp / m.to_f).round
    aft = (iw * after / m.to_f).round
    b.fill_rect(x + 1, y + 1, aft, h - 2, bar) if aft > 0
    b.fill_rect(x + 1 + aft, y + 1, cur - aft, h - 2, loss) if loss and cur > aft
  end

  #==========================================================================
  # * Bitmaps
  #==========================================================================
  def self.draw_plate(b, battler, bright)
    b.clear
    w = b.width
    h = b.height
    enemy = battler.is_a?(Game_Enemy)
    bg    = enemy ? RED_BG : GREEN_BG
    line  = enemy ? RED_LINE : GREEN_LINE
    track = enemy ? RED_TRACK : GREEN_TRACK
    bar   = enemy ? RED_BAR : GREEN_BAR
    border = bright ? GOLD_BRIGHT : GOLD
    fill_round(b, 0, 0, w, h, border)
    b.fill_rect(1, 1, w - 2, h - 2, bright ? border : mix(border, bg, 0.5))
    b.fill_rect(2, 2, w - 4, h - 4, line)
    b.fill_rect(3, 3, w - 6, h - 6, bg)
    shown = shown_hp(battler)
    hp = shown.to_s + "/" + battler.maxhp.to_s
    hw = body_width(b, hp, 11, true)
    draw_body(b, w - 6 - hw - 2, 1, hw + 2, 16, hp, 11, CREAM, 2, true)
    draw_sc(b, 6, 1, w - 16 - hw, 16, display_name(battler), 12, NAME_GOLD)
    sv = battler.bui_shown_hp || shown
    hp_bar(b, 5, 17, w - 10, 7, sv, sv, battler.maxhp, track, bar)
  end

  def self.ring_bitmap
    return @ring if @ring != nil and !@ring.disposed?
    w = RING_W + 4
    h = RING_H + 4
    @ring = Bitmap.new(w, h)
    cx = w / 2.0
    cy = h / 2.0
    a1 = RING_W / 2.0; b1 = RING_H / 2.0
    a2 = a1 - 2.2;     b2 = b1 - 2.2
    for y in 0...h
      for x in 0...w
        n = 0
        for sy in 0...3
          for sx in 0...3
            dx = x + (sx + 0.5) / 3 - cx
            dy = y + (sy + 0.5) / 3 - cy
            o = (dx / a1) ** 2 + (dy / b1) ** 2
            i = (dx / a2) ** 2 + (dy / b2) ** 2
            n += 1 if o <= 1.0 and i > 1.0
          end
        end
        if n > 0
          c = GOLD_BRIGHT.clone
          c.alpha = 255 * n / 9
          @ring.set_pixel(x, y, c)
        end
      end
    end
    return @ring
  end

  def self.pointer_bitmap
    return @pointer if @pointer != nil and !@pointer.disposed?
    @pointer = Bitmap.new(18, 22)
    triangle(@pointer, :right, 16, 11, 15, 10, Color.new(60, 40, 10, 200))
    triangle(@pointer, :right, 14, 11, 12, 8, GOLD_BRIGHT)
    return @pointer
  end

  # One corner of the target brackets (l x l): 0 top left, 1 top right,
  # 2 bottom left, 3 bottom right
  def self.bracket_corner(l, corner)
    b = Bitmap.new(l, l)
    t = BRACKET_SIZE
    c = GOLD_BRIGHT
    x = (corner == 1 or corner == 3) ? l - t : 0
    y = (corner >= 2) ? l - t : 0
    b.fill_rect(0, y, l, t, c)
    b.fill_rect(x, 0, t, l, c)
    return b
  end

  # Top bar ("Angreifen · Ziel wählen")
  def self.bar_bitmap(text)
    tmp = Bitmap.new(32, 32)
    tw = sc_width(tmp, text, 17)
    tmp.dispose
    w = tw + 48
    h = 36
    b = Bitmap.new(w + 4, h + 4)
    book_panel(b, 0, 0, w, h)
    draw_sc(b, 0, 1, w, h - 2, text, 17, NAME_GOLD, 1)
    return b
  end

  # Tail (pointer) of a preview window; m = margin around the panel
  def self.draw_tail(b, side, pos, m, w, h)
    case side
    when :right   # window right of its target: tail on the left edge
      triangle(b, :left, m - TAIL, m + pos, TAIL + 1, 7, GOLD)
    when :left
      triangle(b, :right, m + w + TAIL - 1, m + pos, TAIL + 1, 7, GOLD)
    when :above   # window above its target: tail at the bottom, pointing down
      triangle(b, :down, m + pos, m + h + TAIL - 1, TAIL + 1, 7, GOLD)
    when :below
      triangle(b, :up, m + pos, m - TAIL, TAIL + 1, 7, GOLD)
    end
  end

  # Big preview window (single target)
  def self.info_bitmap(target, pv, side, pos)
    m = TAIL + 2
    w = INFO_W
    h = INFO_H
    b = Bitmap.new(w + m * 2 + 3, h + m * 2 + 3)
    book_panel(b, m, m, w, h)
    draw_tail(b, side, pos, m, w, h)
    x = m
    y = m
    # bookmark ribbon
    rx = x + w - 34
    for i in 0...14
      notch = 6 - (i - 6.5).abs.round
      notch = 0 if notch < 0
      b.fill_rect(rx + i, y - 1, 1, 28 - notch, DARK_RED)
    end
    draw_sc(b, x + 14, y + 10, w - 56, 24, display_name(target), 18, NAME_GOLD)
    b.fill_rect(x + 14, y + 36, w - 28, 1, GOLD)
    # KP  cur -> after
    draw_sc(b, x + 14, y + 42, 40, 22, TEXT_HP, 15, CREAM)
    a = pv["after"].to_s
    aw = body_width(b, a, 17, true)
    right = x + w - 14
    draw_body(b, right - aw - 2, y + 41, aw + 2, 24, a, 17, LOSS, 2, true)
    arw = 10
    draw_arrow(b, right - aw - arw - 6, y + 54, arw, SUB_TEXT)
    c = pv["hp"].to_s
    cw = body_width(b, c, 17, true)
    draw_body(b, right - aw - arw - cw - 14, y + 41, cw + 2, 24, c, 17, CREAM, 2, true)
    hp_bar(b, x + 14, y + 66, w - 28, 9, pv["hp"], pv["after"], pv["maxhp"],
           RED_TRACK, RED_BAR, LOSS)
    # Schaden / Treffer / Krit
    labels = [TEXT_DAMAGE, TEXT_HIT, TEXT_CRIT]
    values = [pv["dmg"].to_s, pv["hit"].to_s + " %", pv["crit"].to_s + " %"]
    bw = (w - 28 - 8) / 3
    for i in 0...3
      bx = x + 14 + i * (bw + 4)
      by = y + 82
      fill_round(b, bx, by, bw, 42, GREEN_LINE)
      b.fill_rect(bx + 1, by + 1, bw - 2, 40, BUTTON)
      draw_sc(b, bx + 2, by + 3, bw - 4, 14, labels[i], 11, SUB_TEXT, 1)
      draw_body(b, bx + 2, by + 17, bw - 4, 22, values[i], 17, CREAM, 1, true)
    end
    return b
  end

  # Red seal with a roman number (slot of an enemy)
  def self.draw_seal(b, cx, cy, d, text)
    r = d / 2.0
    for y in 0...d
      for x in 0...d
        dx = x + 0.5 - r
        dy = y + 0.5 - r
        q = Math.sqrt(dx * dx + dy * dy)
        next if q > r
        c = q > r - 2 ? GOLD : (q > r - 3 ? NAME_GOLD : DARK_RED)
        b.set_pixel((cx - r).round + x, (cy - r).round + y, c)
      end
    end
    draw_body(b, (cx - r).round, (cy - r).round, d, d, text, (d * 0.55).round, CREAM, 1)
  end

  def self.seal_bitmap(text)
    b = Bitmap.new(SEAL_D + 2, SEAL_D + 2)
    draw_seal(b, SEAL_D / 2.0 + 1, SEAL_D / 2.0 + 1, SEAL_D, text)
    return b
  end

  # Area skill window (column in the middle, one row per enemy slot)
  def self.column_bitmap(target, pv, slot)
    w = COLUMN_W
    h = COLUMN_H
    b = Bitmap.new(w + 4, h + 4)
    book_panel(b, 0, 0, w, h)
    draw_seal(b, 19, 17, 18, ROMAN[slot] || "")
    draw_sc(b, 33, 6, w - 42, 22, display_name(target), 15, NAME_GOLD)
    b.fill_rect(10, 29, w - 20, 1, GOLD)
    draw_sc(b, 11, 32, 30, 20, TEXT_HP, 13, CREAM)
    right = w - 11
    a = pv["after"].to_s
    aw = body_width(b, a, 15, true)
    draw_body(b, right - aw - 2, 31, aw + 2, 22, a, 15, LOSS, 2, true)
    arw = 9
    draw_arrow(b, right - aw - arw - 5, 43, arw, SUB_TEXT)
    c = pv["hp"].to_s
    cw = body_width(b, c, 15, true)
    draw_body(b, right - aw - arw - cw - 11, 31, cw + 2, 22, c, 15, CREAM, 2, true)
    hp_bar(b, 11, 54, w - 22, 7, pv["hp"], pv["after"], pv["maxhp"], RED_TRACK, RED_BAR, LOSS)
    labels = [TEXT_DAMAGE, TEXT_HIT, TEXT_CRIT]
    values = [pv["dmg"].to_s, pv["hit"].to_s + "%", pv["crit"].to_s + "%"]
    bw = (w - 22 - 6) / 3
    for i in 0...3
      bx = 11 + i * (bw + 3)
      by = 64
      fill_round(b, bx, by, bw, 27, GREEN_LINE)
      b.fill_rect(bx + 1, by + 1, bw - 2, 25, BUTTON)
      draw_sc(b, bx + 1, by + 1, bw - 2, 11, labels[i], 9, SUB_TEXT, 1)
      draw_body(b, bx + 1, by + 10, bw - 2, 17, values[i], 14, CREAM, 1, true)
    end
    return b
  end

  # Small arrow "->" (fonts may lack the glyph)
  def self.draw_arrow(b, x, cy, w, color)
    b.fill_rect(x, cy, w - 3, 1, color)
    triangle(b, :right, x + w - 1, cy, 4, 3, color)
  end

  def self.overlap(a, b)
    w = [a[0] + a[2], b[0] + b[2]].min - [a[0], b[0]].max
    h = [a[1] + a[3], b[1] + b[3]].min - [a[1], b[1]].max
    return (w > 0 and h > 0) ? w * h : 0
  end

  #==========================================================================
  # ** BattleUI::CommandPanel - Angreifen / Skill / Item / Checken (2 x 2)
  #     Stands in for @actor_command_window (active, visible, index, update).
  #==========================================================================
  class CommandPanel < Sprite
    attr_reader   :index, :active
    attr_accessor :back_opacity
    def initialize(viewport)
      super(viewport)
      self.bitmap = Bitmap.new(COMMAND_W + 4, COMMAND_H + 4)
      self.x = 640 - COMMAND_MARGIN - COMMAND_W
      self.y = COMMAND_MARGIN
      self.visible = false
      @index = 0
      @active = false
      @actor = nil
    end
    def setup(actor)
      @actor = actor
      refresh
    end
    def active=(v);   @active = v;                   end
    def index=(i);    @index = i; refresh;            end
    def dispose
      return if disposed?
      self.bitmap.dispose
      super
    end
    def update
      super
      return unless @active and self.visible
      i = @index
      i ^= 1 if Input.repeat?(Input::LEFT) or Input.repeat?(Input::RIGHT)
      i ^= 2 if Input.repeat?(Input::UP) or Input.repeat?(Input::DOWN)
      if i != @index
        $game_system.se_play($data_system.cursor_se)
        self.index = i
      end
    end
    def refresh
      b = self.bitmap
      b.clear
      w = COMMAND_W
      h = COMMAND_H
      BattleUI.book_panel(b, 0, 0, w, h)
      name = @actor != nil ? @actor.name : ""
      tw = BattleUI.body_width(b, TURN_TEXT, 14)
      BattleUI.draw_body(b, w - 14 - tw - 2, 7, tw + 2, 24, TURN_TEXT, 14, SUB_TEXT, 2)
      BattleUI.draw_sc(b, 14, 7, w - 34 - tw, 24, name, 17, NAME_GOLD)
      bw = (w - 24 - 4) / 2
      bh = 30
      for i in 0...4
        bx = 12 + (i % 2) * (bw + 4)
        by = 36 + (i / 2) * (bh + 4)
        if i == @index
          BattleUI.fill_round(b, bx, by, bw, bh, GOLD)
          b.fill_rect(bx + 2, by + 2, bw - 4, bh - 4, PARCHMENT)
          BattleUI.triangle(b, :right, bx + 13, by + bh / 2, 7, 4, DARK_RED)
          BattleUI.draw_sc(b, bx + 16, by + 1, bw - 20, bh - 2, COMMANDS[i], 16, DARK_RED, 1)
        else
          BattleUI.fill_round(b, bx, by, bw, bh, GREEN_LINE)
          b.fill_rect(bx + 1, by + 1, bw - 2, bh - 2, BUTTON)
          BattleUI.draw_sc(b, bx + 4, by + 1, bw - 8, bh - 2, COMMANDS[i], 16, CREAM, 1)
        end
      end
    end
  end

  #==========================================================================
  # ** BattleUI::Targeter - target choice (stands in for Arrow_Enemy /
  #     Arrow_Actor: index, update, dispose)
  #     side: :enemy / :actor, all: every valid target at once
  #==========================================================================
  class Targeter
    attr_reader :index, :all
    def initialize(hud, side, all, user, kind, obj)
      @hud  = hud
      @side = side
      @all  = all
      @user = user
      @kind = kind
      @obj  = obj
      @index = 0
      @index = (step_from(-1, 1) || 0)
      refresh
    end
    def list
      return (@side == :enemy ? $game_troop.enemies : $game_party.actors)
    end
    def valid?(b)
      return false if b == nil
      return (@side == :enemy ? b.exist? : !b.hidden)
    end
    def step_from(i, d)
      n = list.size
      n.times do
        i = (i + d) % n
        return i if valid?(list[i])
      end
      return nil
    end
    def index=(i)
      @index = i if valid?(list[i])
      refresh
    end
    def help_window=(w)
    end
    def targets
      return list.select { |b| valid?(b) } if @all
      return [list[@index]].compact
    end
    def title
      head = TEXT_ITEM
      head = TEXT_ATTACK if @kind == :attack
      head = TEXT_SKILL if @kind == :skill
      tail = TEXT_CHOOSE
      tail = (@side == :enemy ? TEXT_ALL_ENEMIES : TEXT_ALL_ALLIES) if @all
      return head + " · " + tail
    end
    def update
      return if @all
      d = 0
      d = 1 if Input.repeat?(Input::DOWN) or Input.repeat?(Input::RIGHT)
      d = -1 if Input.repeat?(Input::UP) or Input.repeat?(Input::LEFT)
      return if d == 0
      i = step_from(@index, d)
      if i != nil and i != @index
        $game_system.se_play($data_system.cursor_se)
        @index = i
        refresh
      end
    end
    def refresh
      preview = (@side == :enemy) ? @kind : nil
      @hud.show_targets(targets, title, preview, @user, @obj, @all)
    end
    def dispose
      @hud.clear_targets
    end
  end

  #==========================================================================
  # ** BattleUI::Hud - plates, ring, pointer, command panel, targeting
  #     Owned by Spriteset_Battle (updated and disposed with it).
  #==========================================================================
  class Hud
    attr_reader   :command, :targets, :info_sprites, :active_battler
    def initialize(spriteset)
      @ss = spriteset
      @vp1 = spriteset.viewport1
      @vp = Viewport.new(0, 0, 640, 480)
      @vp.z = HUD_Z
      @plates = {}
      @ring = Sprite.new(@vp1)
      @ring.bitmap = BattleUI.ring_bitmap
      @ring.visible = false
      @pointer = Sprite.new(@vp1)
      @pointer.bitmap = BattleUI.pointer_bitmap
      @pointer.z = 3000
      @pointer.visible = false
      @command = CommandPanel.new(@vp)
      @bar = Sprite.new(@vp)
      @bar.visible = false
      @brackets = []
      @info_sprites = []
      @seals = []
      @targets = []
      @placeholder = nil
      @active_battler = nil
      @t = 0
    end

    def active_battler=(b)
      @active_battler = b
      update_active
      update_plates_now
    end

    def battlers
      return $game_party.actors[0, PARTY_SLOTS.size] + $game_troop.enemies
    end

    def dispose
      clear_targets
      close_placeholder
      @plates.each_value { |s| s.bitmap.dispose; s.dispose }
      @plates.clear
      @ring.dispose
      @pointer.dispose
      @command.dispose
      @bar.bitmap.dispose if @bar.bitmap != nil
      @bar.dispose
      @vp.dispose
    end

    #--- Frame update ---------------------------------------------------------
    def update
      @t += 1
      list = battlers
      @plates.keys.each do |b|
        next if list.include?(b)
        @plates[b].bitmap.dispose
        @plates[b].dispose
        @plates.delete(b)
      end
      list.each { |b| BattleUI.slide_hp(b) }
      list.each { |b| update_plate(b) }
      update_active
      update_brackets
    end

    # Target brackets: the corners move out and back (box grows and shrinks)
    def update_brackets
      d = ((1 + Math.sin(@t / 6.0)) * BRACKET_PULSE / 2.0).round
      @brackets.each do |x|
        r = x[2]
        l = x[1][0].bitmap.width
        x[1].each_with_index do |s, i|
          s.x = (i == 1 or i == 3) ? r[0] + r[2] - l + d : r[0] - d
          s.y = (i >= 2) ? r[1] + r[3] - l + d : r[1] - d
        end
      end
    end

    def update_plate(b)
      return if BattleUI.slot_pos(b) == nil
      s = @plates[b]
      if s == nil
        s = Sprite.new(@vp1)
        s.bitmap = Bitmap.new(PLATE_W, PLATE_H)
        @plates[b] = s
      end
      bright = (b == @active_battler or @targets.include?(b))
      key = [BattleUI.display_name(b), b.bui_shown_hp, BattleUI.shown_hp(b), b.maxhp, bright]
      if s.instance_variable_get(:@bui_key) != key
        s.instance_variable_set(:@bui_key, key)
        BattleUI.draw_plate(s.bitmap, b, bright)
      end
      r = BattleUI.plate_rect(b)
      s.x = r[0]
      s.y = r[1]
      s.z = BattleUI.depth(b) + 1
      if b.is_a?(Game_Enemy)
        sp = @ss.battler_sprite(b)
        s.visible = (!b.hidden and sp != nil and sp.visible)
        s.opacity = (sp != nil and b.dead?) ? sp.opacity : 255
      else
        s.visible = true
        s.opacity = BattleUI.bar_empty?(b) ? 150 : 255
      end
    end

    def update_active
      b = @active_battler
      if b == nil or BattleUI.slot_pos(b) == nil
        @ring.visible = false
        @pointer.visible = false
        return
      end
      v = BattleUI.visible_rect(b)
      @ring.visible = true
      @ring.x = v[0] + v[2] / 2 - @ring.bitmap.width / 2
      @ring.y = v[1] + v[3] - @ring.bitmap.height / 2 - 3
      @ring.z = BattleUI.depth(b) - 1
      @pointer.visible = true
      @pointer.x = v[0] - @pointer.bitmap.width - 4 + (Math.sin(@t / 6.0) * 3).round
      @pointer.y = v[1] + v[3] / 2 - @pointer.bitmap.height / 2
    end

    #--- Targeting ------------------------------------------------------------
    # list: targeted battlers; kind :attack / :skill shows preview windows
    def show_targets(list, title, kind, user, obj, all)
      clear_targets
      @targets = list
      @bar.bitmap = BattleUI.bar_bitmap(title)
      @bar.x = 320 - (@bar.bitmap.width - 4) / 2
      @bar.y = BAR_Y
      @bar.visible = true
      list.each do |b|
        v = BattleUI.visible_rect(b)
        p = BRACKET_PAD
        r = [v[0] - p, v[1] - p, v[2] + p * 2, v[3] + p * 2]
        l = [BRACKET_LEN, r[2] / 3, r[3] / 3].min
        corners = (0..3).collect do |i|
          s = Sprite.new(@vp)
          s.bitmap = BattleUI.bracket_corner(l, i)
          s
        end
        @brackets.push([b, corners, r])
      end
      update_brackets
      # area: I / II / III seals next to the enemy plates
      if all
        list.each do |b|
          next unless b.is_a?(Game_Enemy) and b.bui_slot != nil
          pr = BattleUI.plate_rect(b)
          s = Sprite.new(@vp)
          s.bitmap = BattleUI.seal_bitmap(ROMAN[b.bui_slot] || "")
          s.x = pr[0] - s.bitmap.width + 1
          s.y = pr[1] + PLATE_H / 2 - s.bitmap.height / 2
          s.z = 5
          @seals.push(s)
        end
      end
      if kind == :attack or kind == :skill
        if all
          show_column(list, kind, user, obj)
        else
          b = list[0]
          pv = (b != nil) ? BattleUI.preview(user, b, kind, obj) : nil
          if pv != nil
            pos = place(b, INFO_W, INFO_H, [], user)
            s = Sprite.new(@vp)
            s.bitmap = BattleUI.info_bitmap(b, pv, pos[2], pos[3])
            s.x = pos[0] - TAIL - 2
            s.y = pos[1] - TAIL - 2
            s.z = 10
            @info_sprites.push(s)
          end
        end
      end
      update_plates_now
    end

    # Area skills: one window per enemy in the middle column, row = its slot
    def show_column(list, kind, user, obj)
      list.each do |b|
        next unless b.is_a?(Game_Enemy) and b.bui_slot != nil
        y = COLUMN_Y[b.bui_slot]
        next if y == nil
        pv = BattleUI.preview(user, b, kind, obj)
        next if pv == nil
        s = Sprite.new(@vp)
        s.bitmap = BattleUI.column_bitmap(b, pv, b.bui_slot)
        s.x = COLUMN_X
        s.y = y
        s.z = 10
        @info_sprites.push(s)
      end
    end

    def update_plates_now
      battlers.each { |b| update_plate(b) }
    end

    def clear_targets
      @brackets.each { |x| x[1].each { |s| s.bitmap.dispose; s.dispose } }
      @brackets = []
      @info_sprites.each { |s| s.bitmap.dispose; s.dispose }
      @info_sprites = []
      @seals.each { |s| s.bitmap.dispose; s.dispose }
      @seals = []
      @targets = []
      if @bar.bitmap != nil
        @bar.bitmap.dispose
        @bar.bitmap = nil
      end
      @bar.visible = false
    end

    # Where a preview window goes: [x, y, side, tail position along the edge]
    # Tries right, above, left, below of the target and takes the place that
    # covers the least (party, active character, other windows weigh most).
    def place(target, w, h, placed, user)
      v = BattleUI.visible_rect(target)
      pr = BattleUI.plate_rect(target)
      cx = v[0] + v[2] / 2
      cy = v[1] + v[3] / 2
      top = [pr[1], v[1]].min
      cands = [
        [:right, v[0] + v[2] + GAP, cy - h / 2],
        [:right, v[0] + v[2] + GAP, v[1]],
        [:right, v[0] + v[2] + GAP, v[1] + v[3] - h],
        [:above, cx - w / 2, top - GAP - h],
        [:left,  v[0] - GAP - w, cy - h / 2],
        [:left,  v[0] - GAP - w, v[1]],
        [:below, cx - w / 2, v[1] + v[3] + GAP]
      ]
      avoid = []
      battlers.each do |b|
        next if BattleUI.slot_pos(b) == nil
        next if b.is_a?(Game_Enemy) and !b.exist?
        wt = b.is_a?(Game_Actor) ? 4 : 1
        wt = 20 if b == user or b == @active_battler
        wt = 3 if b == target
        avoid.push([BattleUI.visible_rect(b), wt])
        avoid.push([BattleUI.plate_rect(b), wt + 1])
      end
      if @bar.visible and @bar.bitmap != nil
        avoid.push([[@bar.x, @bar.y, @bar.bitmap.width, @bar.bitmap.height], 10])
      end
      placed.each { |r| avoid.push([[r[0] - 4, r[1] - 4, r[2] + 8, r[3] + 8], 30]) }
      best = nil
      best_score = nil
      cands.each do |c|
        x = [[c[1], 4].max, 636 - w].min
        y = [[c[2], 4].max, 474 - h].min
        # the tail must still face the target
        next if c[0] == :right and x < v[0] + v[2]
        next if c[0] == :left and x + w > v[0]
        next if c[0] == :above and y + h > top
        next if c[0] == :below and y < v[1] + v[3]
        r = [x, y, w, h]
        score = 0
        avoid.each { |a| score += BattleUI.overlap(r, a[0]) * a[1] }
        if best_score == nil or score < best_score
          best = [x, y, c[0]]
          best_score = score
        end
      end
      if best == nil
        best = [[[cx + GAP, 4].max, 636 - w].min, [[cy - h / 2, 4].max, 474 - h].min, :right]
      end
      x = best[0]
      y = best[1]
      if best[2] == :right or best[2] == :left
        pos = [[cy - y, 14].max, h - 14].min
      else
        pos = [[cx - x, 14].max, w - 14].min
      end
      return [x, y, best[2], pos]
    end

    #--- "Checken" placeholder ----------------------------------------------
    def open_placeholder
      close_placeholder
      w = 300
      h = 96
      s = Sprite.new(@vp)
      s.bitmap = Bitmap.new(w + 4, h + 4)
      BattleUI.book_panel(s.bitmap, 0, 0, w, h)
      BattleUI.draw_sc(s.bitmap, 0, 14, w, 26, CHECK_TITLE, 19, NAME_GOLD, 1)
      s.bitmap.fill_rect(30, 44, w - 60, 1, GOLD)
      BattleUI.draw_body(s.bitmap, 0, 52, w, 24, CHECK_TEXT, 15, CREAM, 1)
      s.x = 320 - w / 2
      s.y = 240 - h / 2
      s.z = 50
      @placeholder = s
    end
    def placeholder?
      return @placeholder != nil
    end
    def close_placeholder
      return if @placeholder == nil
      @placeholder.bitmap.dispose
      @placeholder.dispose
      @placeholder = nil
    end
  end
end

#==============================================================================
# ** Battler positions in battle (fixed slots of BattleUI)
#==============================================================================
class Game_Battler
  attr_accessor :bui_slot     # slot index for this battle (nil: not fighting)
  attr_accessor :bui_hold_hp  # KP before the action that is being shown
  attr_accessor :bui_shown_hp # KP on the plate right now (slides)
  attr_accessor :bui_slide    # [target KP, KP per frame] while sliding
end

class Game_Actor
  alias battle_ui_screen_x screen_x
  alias battle_ui_screen_y screen_y
  alias battle_ui_screen_z screen_z
  def screen_x
    v = BattleUI.on? ? BattleUI.screen_x(self) : nil
    return (v != nil ? v : battle_ui_screen_x)
  end
  def screen_y
    v = BattleUI.on? ? BattleUI.screen_y(self) : nil
    return (v != nil ? v : battle_ui_screen_y)
  end
  def screen_z
    v = BattleUI.on? ? BattleUI.slot_pos(self) : nil
    return (v != nil ? BattleUI.depth(self) : battle_ui_screen_z)
  end
end

class Game_Enemy
  alias battle_ui_screen_x screen_x
  alias battle_ui_screen_y screen_y
  alias battle_ui_screen_z screen_z
  def screen_x
    v = BattleUI.on? ? BattleUI.screen_x(self) : nil
    return (v != nil ? v : battle_ui_screen_x)
  end
  def screen_y
    v = BattleUI.on? ? BattleUI.screen_y(self) : nil
    return (v != nil ? v : battle_ui_screen_y)
  end
  def screen_z
    v = BattleUI.on? ? BattleUI.slot_pos(self) : nil
    return (v != nil ? BattleUI.depth(self) : battle_ui_screen_z)
  end
end

# Begleiter (script "Pets") in the battle screen
if defined?(Game_Pet)
  class Game_Pet
    def screen_x
      v = BattleUI.on? ? BattleUI.screen_x(self) : nil
      return v || 0
    end
    def screen_y
      v = BattleUI.on? ? BattleUI.screen_y(self) : nil
      return v || 0
    end
    def screen_z
      v = BattleUI.on? ? BattleUI.slot_pos(self) : nil
      return (v != nil ? BattleUI.depth(self) : 0)
    end
  end
end

# FE Tactics enemies keep their own place only outside the slots
if defined?(Game_FEEnemy)
  class Game_FEEnemy
    def screen_x
      v = BattleUI.on? ? BattleUI.screen_x(self) : nil
      return v if v != nil
      return (@fe_x || super)
    end
    def screen_y
      v = BattleUI.on? ? BattleUI.screen_y(self) : nil
      return v if v != nil
      return (@fe_y || super)
    end
  end
end

#==============================================================================
# ** Only the first MAX_ACTORS / MAX_ENEMIES take part in a battle
#==============================================================================
class Game_Party
  def battle_ui_actors=(list)
    @actors = list
  end
end

class Game_Troop
  alias battle_ui_setup setup
  def setup(troop_id)
    battle_ui_setup(troop_id)
    @enemies = @enemies[0, BattleUI::MAX_ENEMIES] if @enemies.size > BattleUI::MAX_ENEMIES
  end
end

#==============================================================================
# ** Sprite_Battler - mirrored enemies
#==============================================================================
class Sprite_Battler
  alias battle_ui_update update
  def update
    if @battler != nil and BattleUI.on?
      bui_update
    else
      battle_ui_update
    end
    return if @battler == nil or !BattleUI.on?
    self.mirror = BattleUI.mirror?(@battler)
    self.zoom_x = BattleUI::BATTLER_ZOOM
    self.zoom_y = BattleUI::BATTLER_ZOOM
    return if @battler.is_a?(Game_Enemy)
    # knocked out: stays in its slot, dimmed and grey; normal again when revived
    # (both only once the plate's KP bar has slid to 0 / up from 0)
    if BattleUI.bar_empty?(@battler) and !@battler.hidden
      @bui_ko = true
      self.tone = Tone.new(-40, -40, -40, 255)
      if self.opacity > BattleUI::KO_OPACITY
        self.opacity = [self.opacity - 8, BattleUI::KO_OPACITY].max
      elsif self.opacity < BattleUI::KO_OPACITY
        self.opacity = BattleUI::KO_OPACITY
      end
    elsif @bui_ko
      @bui_ko = false
      self.tone = Tone.new(0, 0, 0, 0)
    end
  end
  # Party members do not fade away when they fall (see update)
  def collapse
    return if !@battler.is_a?(Game_Enemy) and BattleUI.on?
    super
  end
  #--------------------------------------------------------------------------
  # * RPG Maker's Sprite_Battler#update, with one change: a fallen battler
  #   collapses (enemy fades out / party member gets the KO look, each with
  #   its defeat sound) only when its plate bar has reached 0
  #--------------------------------------------------------------------------
  def bui_update
    RPG::Sprite.instance_method(:update).bind(self).call
    if @battler.battler_name != @battler_name or
       @battler.battler_hue != @battler_hue
      @battler_name = @battler.battler_name
      @battler_hue = @battler.battler_hue
      self.bitmap = RPG::Cache.battler(@battler_name, @battler_hue)
      @width = bitmap.width
      @height = bitmap.height
      self.ox = @width / 2
      self.oy = @height
      self.opacity = 0 if @battler.dead? or @battler.hidden
    end
    if @battler.damage == nil and
       @battler.state_animation_id != @state_animation_id
      @state_animation_id = @battler.state_animation_id
      loop_animation($data_animations[@state_animation_id])
    end
    if !@battler.is_a?(Game_Enemy) and @battler_visible
      if $game_temp.battle_main_phase
        self.opacity += 3 if self.opacity < 255
      else
        self.opacity -= 3 if self.opacity > 207
      end
    end
    if @battler.blink
      blink_on
    else
      blink_off
    end
    unless @battler_visible
      if not @battler.hidden and not @battler.dead? and
         (@battler.damage == nil or @battler.damage_pop)
        appear
        @battler_visible = true
      end
    end
    if @battler_visible
      if @battler.hidden
        $game_system.se_play($data_system.escape_se)
        escape
        @battler_visible = false
      end
      if @battler.white_flash
        whiten
        @battler.white_flash = false
      end
      if @battler.animation_id != 0
        animation = $data_animations[@battler.animation_id]
        animation(animation, @battler.animation_hit)
        @battler.animation_id = 0
      end
      if @battler.damage_pop
        damage(@battler.damage, @battler.critical)
        @battler.damage = nil
        @battler.critical = false
        @battler.damage_pop = false
      end
      if @battler.damage == nil and @battler.dead? and BattleUI.bar_empty?(@battler)
        if @battler.is_a?(Game_Enemy)
          $game_system.se_play($data_system.enemy_collapse_se)
        else
          $game_system.se_play($data_system.actor_collapse_se)
        end
        collapse
        @battler_visible = false
      end
    end
    self.x = @battler.screen_x
    self.y = @battler.screen_y
    self.z = @battler.screen_z
  end
end

#==============================================================================
# ** Spriteset_Battle - full screen battleback, all battlers in one viewport
#    (depth sorted by foot height), BattleUI::Hud
#==============================================================================
class Spriteset_Battle
  attr_reader :viewport1, :viewport2, :hud
  def initialize
    @viewport1 = Viewport.new(0, 0, 640, 480)
    @viewport2 = Viewport.new(0, 0, 640, 480)
    @viewport3 = Viewport.new(0, 0, 640, 480)
    @viewport4 = Viewport.new(0, 0, 640, 480)
    @viewport2.z = 101
    @viewport3.z = 200
    @viewport4.z = 5000
    BattleUI.assign_slots
    @battleback_sprite = Sprite.new(@viewport1)
    @battleback_sprite.z = -100
    @enemy_sprites = []
    for enemy in $game_troop.enemies.reverse
      @enemy_sprites.push(Sprite_Battler.new(@viewport1, enemy))
    end
    @actor_sprites = []
    BattleUI::PARTY_SLOTS.size.times do
      @actor_sprites.push(Sprite_Battler.new(@viewport1))
    end
    @weather = RPG::Weather.new(@viewport1)
    @picture_sprites = []
    for i in 51..100
      @picture_sprites.push(Sprite_Picture.new(@viewport3,
        $game_screen.pictures[i]))
    end
    @timer_sprite = Sprite_Timer.new
    @hud = BattleUI::Hud.new(self)
    update
  end

  def battler_sprite(b)
    (@enemy_sprites + @actor_sprites).each { |s| return s if s.battler == b }
    return nil
  end

  def dispose
    @hud.dispose
    if @battleback_sprite.bitmap != nil
      @battleback_sprite.bitmap.dispose
    end
    @battleback_sprite.dispose
    for sprite in @enemy_sprites + @actor_sprites
      sprite.dispose
    end
    @weather.dispose
    for sprite in @picture_sprites
      sprite.dispose
    end
    @timer_sprite.dispose
    @viewport1.dispose
    @viewport2.dispose
    @viewport3.dispose
    @viewport4.dispose
  end

  def effect?
    for sprite in @enemy_sprites + @actor_sprites
      return true if sprite.effect?
    end
    # also wait while a KP bar is still sliding
    for b in $game_party.actors + $game_troop.enemies
      return true if b.bui_slide != nil and b.bui_hold_hp == nil
    end
    return false
  end

  def update
    @actor_sprites.each_with_index do |s, i|
      s.battler = (i < BattleUI::MAX_ACTORS ? $game_party.actors[i] : nil)
    end
    if @battleback_name != $game_temp.battleback_name
      @battleback_name = $game_temp.battleback_name
      if @battleback_sprite.bitmap != nil
        @battleback_sprite.bitmap.dispose
      end
      bmp = RPG::Cache.battleback(@battleback_name)
      @battleback_sprite.bitmap = bmp
      zoom = [640.0 / bmp.width, 480.0 / bmp.height].max
      @battleback_sprite.src_rect.set(0, 0, bmp.width, bmp.height)
      @battleback_sprite.ox = bmp.width / 2
      @battleback_sprite.oy = bmp.height / 2
      @battleback_sprite.x = 320
      @battleback_sprite.y = 240
      @battleback_sprite.zoom_x = zoom
      @battleback_sprite.zoom_y = zoom
    end
    for sprite in @enemy_sprites + @actor_sprites
      sprite.update
    end
    @hud.update
    @weather.type = $game_screen.weather_type
    @weather.max = $game_screen.weather_max
    @weather.update
    for sprite in @picture_sprites
      sprite.update
    end
    @timer_sprite.update
    @viewport1.tone = $game_screen.tone
    @viewport1.ox = $game_screen.shake
    @viewport4.color = $game_screen.flash_color
    @viewport1.update
    @viewport2.update
    @viewport4.update
  end
end

#==============================================================================
# ** Old battle windows: hidden from the start, so they don't show during the
#    battle's opening transition (it runs before start_phase1 hides them)
#==============================================================================
class Window_BattleStatus
  alias battle_ui_initialize initialize
  def initialize
    battle_ui_initialize
    self.visible = false if BattleUI.on?
  end
end

class Window_PartyCommand
  alias battle_ui_initialize initialize
  def initialize
    battle_ui_initialize
    if BattleUI.on?
      self.visible = false
      self.active = false
    end
  end
end

#==============================================================================
# ** Scene_Battle - new flow and windows
#==============================================================================
class Scene_Battle
  #--------------------------------------------------------------------------
  # * Only the first MAX_ACTORS party members fight
  #--------------------------------------------------------------------------
  alias battle_ui_main main
  def main
    full = nil
    if $game_party.actors.size > BattleUI::MAX_ACTORS
      full = $game_party.actors.dup
      $game_party.battle_ui_actors = full[0, BattleUI::MAX_ACTORS]
    end
    battle_ui_main
    if full != nil
      now = $game_party.actors
      extra = now - full
      $game_party.battle_ui_actors = full + extra
    end
  end
  #--------------------------------------------------------------------------
  # * KP order: the action's result is made in step 2, its animations play
  #   in steps 3-4, the damage numbers pop up in step 5. The plates keep the
  #   KP from before the action until step 5 (see BattleUI.target_hp).
  #--------------------------------------------------------------------------
  def bui_fighters
    return $game_party.actors + $game_troop.enemies
  end
  alias battle_ui_step2 update_phase4_step2
  def update_phase4_step2
    before = {}
    bui_fighters.each { |b| before[b] = b.hp }
    battle_ui_step2
    bui_fighters.each do |b|
      next if before[b] == nil or b.hp == before[b] or b.bui_hold_hp != nil
      b.bui_hold_hp = before[b]
    end
  end
  alias battle_ui_step5 update_phase4_step5
  def update_phase4_step5
    battle_ui_step5
    bui_fighters.each { |b| b.bui_hold_hp = nil }
  end
  alias battle_ui_step6 update_phase4_step6
  def update_phase4_step6
    bui_fighters.each { |b| b.bui_hold_hp = nil }
    battle_ui_step6
  end
  #--------------------------------------------------------------------------
  # * Start: replace the command window, hide the old windows
  #--------------------------------------------------------------------------
  alias battle_ui_start_phase1 start_phase1
  def start_phase1
    @hud = @spriteset.hud
    if @actor_command_window != @hud.command
      @actor_command_window.dispose
      @actor_command_window = @hud.command
    end
    @party_command_window.active = false
    @party_command_window.visible = false
    @status_window.visible = false
    battle_ui_start_phase1
  end
  #--------------------------------------------------------------------------
  # * Start of a round: no Fight / Escape window, straight to the actions
  #--------------------------------------------------------------------------
  def start_phase2
    @phase = 2
    @actor_index = -1
    @active_battler = nil
    @party_command_window.active = false
    @party_command_window.visible = false
    @actor_command_window.active = false
    @actor_command_window.visible = false
    $game_party.clear_actions
    start_phase4
  end
  #--------------------------------------------------------------------------
  # * Next fighter in turn order. A party member chooses a command now.
  #--------------------------------------------------------------------------
  def update_phase4_step1
    @help_window.visible = false
    return if judge
    if $game_temp.forcing_battler == nil
      setup_battle_event
      return if $game_system.battle_interpreter.running?
    end
    if $game_temp.forcing_battler != nil
      @action_battlers.delete($game_temp.forcing_battler)
      @action_battlers.unshift($game_temp.forcing_battler)
    end
    if @action_battlers.size == 0
      start_phase2
      return
    end
    @animation1_id = 0
    @animation2_id = 0
    @common_event_id = 0
    @active_battler = @action_battlers.shift
    return if @active_battler.index == nil
    if @active_battler.hp > 0 and @active_battler.slip_damage?
      @active_battler.slip_damage_effect
      @active_battler.damage_pop = true
    end
    @active_battler.remove_states_auto
    @status_window.refresh
    if @active_battler.is_a?(Game_Actor) and @active_battler.inputable? and
       !@active_battler.current_action.forcing
      bui_start_input
      return
    end
    # a Begleiter (script "Pets") chooses by itself; the player only watches
    if defined?(Game_Pet) and @active_battler.is_a?(Game_Pet) and
       !@active_battler.current_action.forcing
      @active_battler.make_pet_action
    end
    @phase4_step = 2
  end

  def bui_start_input
    @phase = 3
    @actor_index = $game_party.actors.index(@active_battler)
    @active_battler.current_action.clear
    @hud.active_battler = @active_battler
    phase3_setup_command_window
  end
  #--------------------------------------------------------------------------
  # * Command window
  #--------------------------------------------------------------------------
  def phase3_setup_command_window
    @party_command_window.active = false
    @party_command_window.visible = false
    @actor_command_window.setup(@active_battler)
    @actor_command_window.index = 0
    @actor_command_window.active = true
    @actor_command_window.visible = true
  end

  # Command chosen: the character acts right away
  def phase3_next_actor
    @actor_command_window.active = false
    @actor_command_window.visible = false
    @hud.active_battler = nil
    @phase = 4
    @phase4_step = 2
  end

  # No going back to an earlier character (they have already acted)
  def phase3_prior_actor
  end

  def update_phase3
    if @hud.placeholder?
      if Input.trigger?(Input::B) or Input.trigger?(Input::C)
        $game_system.se_play($data_system.cancel_se)
        @hud.close_placeholder
        @actor_command_window.active = true
        @actor_command_window.visible = true
      end
      return
    end
    if @enemy_arrow != nil
      update_phase3_enemy_select
    elsif @actor_arrow != nil
      update_phase3_actor_select
    elsif @skill_window != nil
      update_phase3_skill_select
    elsif @item_window != nil
      update_phase3_item_select
    elsif @actor_command_window.active
      update_phase3_basic_command
    end
  end

  def update_phase3_basic_command
    return unless Input.trigger?(Input::C)
    $game_system.se_play($data_system.decision_se)
    case @actor_command_window.index
    when 0  # Angreifen
      @active_battler.current_action.kind = 0
      @active_battler.current_action.basic = 0
      start_enemy_select
    when 1  # Skill
      @active_battler.current_action.kind = 1
      start_skill_select
    when 2  # Item
      @active_battler.current_action.kind = 2
      start_item_select
    when 3  # Checken (placeholder)
      @actor_command_window.active = false
      @hud.open_placeholder
    end
  end
  #--------------------------------------------------------------------------
  # * Skill / item lists: area targets get a confirm step
  #--------------------------------------------------------------------------
  def update_phase3_skill_select
    @skill_window.visible = true
    @skill_window.update
    if Input.trigger?(Input::B)
      $game_system.se_play($data_system.cancel_se)
      end_skill_select
      return
    end
    if Input.trigger?(Input::C)
      @skill = @skill_window.skill
      if @skill == nil or not @active_battler.skill_can_use?(@skill.id)
        $game_system.se_play($data_system.buzzer_se)
        return
      end
      $game_system.se_play($data_system.decision_se)
      @active_battler.current_action.skill_id = @skill.id
      @skill_window.visible = false
      bui_choose_target(@skill.scope, :skill)
    end
  end

  def update_phase3_item_select
    @item_window.visible = true
    @item_window.update
    if Input.trigger?(Input::B)
      $game_system.se_play($data_system.cancel_se)
      end_item_select
      return
    end
    if Input.trigger?(Input::C)
      @item = @item_window.item
      unless @item.is_a?(RPG::Item) and $game_party.item_can_use?(@item.id)
        $game_system.se_play($data_system.buzzer_se)
        return
      end
      $game_system.se_play($data_system.decision_se)
      @active_battler.current_action.item_id = @item.id
      @item_window.visible = false
      bui_choose_target(@item.scope, :item)
    end
  end

  def bui_choose_target(scope, kind)
    case scope
    when 1    then start_enemy_select
    when 2    then bui_start_area(:enemy)
    when 3, 5 then start_actor_select
    when 4    then bui_start_area(:actor)
    else
      end_skill_select if @skill_window != nil
      end_item_select if @item_window != nil
      phase3_next_actor
    end
  end
  #--------------------------------------------------------------------------
  # * Targets
  #--------------------------------------------------------------------------
  def bui_action
    a = @active_battler.current_action
    return [:skill, $data_skills[a.skill_id]] if a.kind == 1
    return [:item, $data_items[a.item_id]] if a.kind == 2
    return [:attack, nil]
  end

  def start_enemy_select
    k = bui_action
    @enemy_arrow = BattleUI::Targeter.new(@hud, :enemy, false, @active_battler, k[0], k[1])
    @actor_command_window.active = false
    @actor_command_window.visible = false
  end

  def start_actor_select
    k = bui_action
    @actor_arrow = BattleUI::Targeter.new(@hud, :actor, false, @active_battler, k[0], k[1])
    @actor_arrow.index = @actor_index
    @actor_command_window.active = false
    @actor_command_window.visible = false
  end

  def bui_start_area(side)
    k = bui_action
    t = BattleUI::Targeter.new(@hud, side, true, @active_battler, k[0], k[1])
    if side == :enemy
      @enemy_arrow = t
    else
      @actor_arrow = t
    end
    @actor_command_window.active = false
    @actor_command_window.visible = false
  end

  def end_actor_select
    @actor_arrow.dispose
    @actor_arrow = nil
    if @actor_command_window.index == 0
      @actor_command_window.active = true
      @actor_command_window.visible = true
    end
  end
end
