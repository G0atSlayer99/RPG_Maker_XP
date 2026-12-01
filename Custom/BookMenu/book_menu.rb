#==============================================================================
# ** Book Menu  (main menu as an open leather book)
#------------------------------------------------------------------------------
#  Replaces the default main menu (Scene_Menu):
#    left page   Menü: Inventar, Einheiten, Begleiter, Status, Options,
#                Speichern, Spiel Verlassen; Spielzeit and money boxes
#    right page  Gruppen: the party in groups of up to 3 characters plus one
#                Begleiter slot. The first character of a group is its leader.
#  Einheiten and Options open an empty placeholder window for now.
#  Begleiter (needs the "Pets" script): the list of the party's Begleiter;
#  choose one, then a group row to assign it (C on its own row removes it).
#  C on the paw slot of a group opens the list for that group.
#
#  Groups are kept in Game_Party (saved with the game) and follow the party:
#  new party members take the first free character spot, removed ones leave.
#  A new group starts only when the previous one has 3 characters.
#  The party limit of 4 is removed (MAX_PARTY, Game_Party#add_actor).
#  The save slot preview shows only the main character (first party member).
#  Battles are not changed.
#
#  Controls: Up/Down in the menu, C confirm, B close. Right (or "Status")
#  moves into the groups: Left/Right along a row, Up/Down between rows,
#  Left from a leader goes back to the menu. C on a character opens the
#  Status screen; B there returns to the menu on the same character.
#
#  Needs "Status Screen" (fonts, colours, text helpers).
#  Place below "Status Screen" (and "Level Up"), above "Main".
#  Source: RPGXP\Custom\BookMenu\book_menu.rb (inject with
#  RPGXP\Custom\StatusScreen\inject_script.py --name "Book Menu").
#==============================================================================

module BookMenu
  #--------------------------------------------------------------------------
  # * Settings
  #--------------------------------------------------------------------------
  MAX_PARTY   = nil    # highest party size, nil = no limit (RMXP default: 4)
  GROUP_SIZE  = 3      # characters per group (plus one Begleiter slot)
  MIN_ROWS    = 4      # empty groups are added until this many rows exist
  ENTRIES     = ["Inventar", "Einheiten", "Begleiter", "Status", "Options",
                 "Speichern", "Spiel Verlassen"]
  # default menu index (used by other screens) -> entry of this menu
  OLD_INDEX   = { 0 => 0, 1 => 0, 2 => 0, 3 => 3, 4 => 5, 5 => 6 }
  #--------------------------------------------------------------------------
  # * Colours
  #--------------------------------------------------------------------------
  LEATHER  = Color.new( 74,  46,  27)
  STITCH   = Color.new(165, 123,  74)
  PARCH    = Color.new(241, 228, 195)
  SPINE    = Color.new( 58,  36,  18)
  RED      = Color.new(122,  31,  31)
  INK      = Color.new( 46,  31,  16)
  INK2     = Color.new(106,  79,  44)
  GOLD     = Color.new(138, 106,  18)
  LINE     = Color.new(184, 152,  99)
  LINE2    = Color.new(201, 174, 118)
  SEL_BG   = Color.new(227, 210, 168)
  BOX_BG   = Color.new(232, 216, 178)
  BASE     = Color.new(201, 162,  58)
  BASE_RIM = Color.new(150, 112,  30)
  SEAL_GRAY = Color.new(160, 148, 128)
  SHADE    = Color.new( 40,  25,  10)
  #--------------------------------------------------------------------------
  # * Layout
  #--------------------------------------------------------------------------
  LEFT_X   = 34                  # left page content
  LEFT_W   = 152
  ENTRY_Y  = 72
  ENTRY_H  = 34
  LIST_X   = 222                 # right page content
  LIST_R   = 602
  LIST_TOP = 62
  LIST_BOT = 426
  GROUP_H  = 112                 # row heights
  EMPTY_H  = 64
  SEAL_X   = 241
  SLOT_X   = [312, 396, 480, 562]
  FOOT_Y   = 74                  # feet of the walk sprites inside a row
  NAME_Y   = 96                  # name baseline inside a row
  Z        = 100

  #==========================================================================
  # * Drawing helpers
  #==========================================================================
  def self.painter(b)
    return StatusBook::Painter.new(b)
  end
  # filled rounded rectangle, anti-aliased corners
  def self.rounded_fill(b, x, y, w, h, r, c)
    return if w <= 0 or h <= 0
    r = [r, w / 2, h / 2].min
    b.fill_rect(x + r, y, w - 2 * r, h, c)
    b.fill_rect(x, y + r, r, h - 2 * r, c)
    b.fill_rect(x + w - r, y + r, r, h - 2 * r, c)
    return if r <= 0
    p = painter(b)
    for py in 0...r
      for px in 0...r
        d = Math.sqrt((r - px - 0.5) ** 2 + (r - py - 0.5) ** 2)
        a = r - d + 0.5
        next if a <= 0
        a = 1.0 if a > 1
        p.blend(x + px, y + py, c, a)
        p.blend(x + w - 1 - px, y + py, c, a)
        p.blend(x + px, y + h - 1 - py, c, a)
        p.blend(x + w - 1 - px, y + h - 1 - py, c, a)
      end
    end
  end
  # framed box: border colour, then fill inset by 1
  def self.box(b, x, y, w, h, r, fill, border)
    rounded_fill(b, x, y, w, h, r, border)
    rounded_fill(b, x + 1, y + 1, w - 2, h - 2, [r - 1, 0].max, fill)
  end
  # point s pixels along a rounded rectangle path (top-left of a t x t dot)
  def self.path_point(x, y, w, h, r, s)
    segs = [w - 2 * r, Math::PI * r / 2, h - 2 * r, Math::PI * r / 2,
            w - 2 * r, Math::PI * r / 2, h - 2 * r, Math::PI * r / 2]
    i = 0
    while i < 8 and s > segs[i]
      s -= segs[i]
      i += 1
    end
    i = 7 if i > 7
    a = r > 0 ? s / r.to_f : 0
    case i
    when 0 then return [x + r + s, y]
    when 1 then return [x + w - r + r * Math.sin(a), y + r - r * Math.cos(a)]
    when 2 then return [x + w, y + r + s]
    when 3 then return [x + w - r + r * Math.cos(a), y + h - r + r * Math.sin(a)]
    when 4 then return [x + w - r - s, y + h]
    when 5 then return [x + r - r * Math.sin(a), y + h - r + r * Math.cos(a)]
    when 6 then return [x, y + h - r - s]
    else        return [x + r - r * Math.cos(a), y + r - r * Math.sin(a)]
    end
  end
  # dashed rounded rectangle outline, line width t
  def self.dashed_rect(b, x, y, w, h, r, c, t = 2, dash = 6, gap = 4)
    w -= t
    h -= t
    total = 2 * (w - 2 * r) + 2 * (h - 2 * r) + 2 * Math::PI * r
    s = 0.0
    while s < total
      if s % (dash + gap) < dash
        pt = path_point(x, y, w, h, r, s)
        b.fill_rect(pt[0].round, pt[1].round, t, t, c)
      end
      s += 0.5
    end
  end
  # dashed circle outline
  def self.dashed_circle(b, cx, cy, r, c, t = 2, dash = 5, gap = 4)
    total = 2 * Math::PI * r
    s = 0.0
    while s < total
      if s % (dash + gap) < dash
        a = s / r
        b.fill_rect((cx + r * Math.cos(a) - t / 2.0).round, (cy + r * Math.sin(a) - t / 2.0).round, t, t, c)
      end
      s += 0.5
    end
  end
  # filled ellipse; soft = alpha fades towards the edge
  def self.ellipse(b, cx, cy, rx, ry, c, soft = false)
    p = painter(b)
    for y in (cy - ry - 1).floor..(cy + ry + 1).ceil
      for x in (cx - rx - 1).floor..(cx + rx + 1).ceil
        d = Math.sqrt(((x + 0.5 - cx) / rx) ** 2 + ((y + 0.5 - cy) / ry) ** 2)
        next if d >= 1.0 + 1.0 / ry
        a = soft ? (1 - d) * 1.4 : (1 - d) * ry + 0.5
        a = [[a, 0].max, 1].min
        p.blend(x, y, c, a)
      end
    end
  end
  # paw: pad and four toes
  def self.paw(b, cx, cy, c)
    ellipse(b, cx, cy + 3, 5.5, 4.5, c)
    ellipse(b, cx - 6, cy - 3, 2.2, 2.6, c)
    ellipse(b, cx - 2.2, cy - 6.5, 2.2, 2.6, c)
    ellipse(b, cx + 2.2, cy - 6.5, 2.2, 2.6, c)
    ellipse(b, cx + 6, cy - 3, 2.2, 2.6, c)
  end
  # small padlock, top-left at x, y (11 x 13)
  def self.lock(b, x, y, c)
    p = painter(b)
    for yy in 0..7
      for xx in 0..10
        d = Math.sqrt((xx + 0.5 - 5.5) ** 2 + (yy + 0.5 - 6.0) ** 2)
        a = [[1.0 - (d - 4.0).abs, 0].max, 1].min
        p.blend(x + xx, y + yy, c, a) if yy < 6
      end
    end
    b.fill_rect(x + 1, y + 6, 1, 1, c)
    b.fill_rect(x + 9, y + 6, 1, 1, c)
    rounded_fill(b, x, y + 6, 11, 7, 1, c)
  end
  # small down chevron, top-left at x, y (9 x 5)
  def self.chevron(b, x, y, c)
    for i in 0..4
      b.fill_rect(x + i, y + i, 2, 1, c)
      b.fill_rect(x + 8 - i, y + i, 2, 1, c)
    end
  end
  # right-pointing triangle, top-left at x, y (6 x 9)
  def self.triangle(b, x, y, c)
    for i in 0..4
      b.fill_rect(x + i, y + i, 1, 9 - 2 * i, c)
    end
  end
  # small caps with a big first letter in every word, left at x
  def self.caps_words(p, x, base, str, big, small, color)
    p.font(small)
    space = p.width_of(" ")
    for word in str.split(" ")
      x += p.small_caps(x, base, word, big, small, false, color) + space
    end
  end
  # font for a seal numeral: 15 px, smaller for long numerals so they fit
  # inside the ring (28 px)
  def self.seal_font(p, text)
    p.font(text.size > 3 ? 13 : 15, true, false, PARCH)
    p.fit(text, 28, 8)
  end
  # 1 -> "I", 4 -> "IV" ...
  def self.roman(n)
    s = ""
    [[1000, "M"], [900, "CM"], [500, "D"], [400, "CD"], [100, "C"], [90, "XC"],
     [50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]].each do |v|
      while n >= v[0]
        s += v[1]
        n -= v[0]
      end
    end
    return s
  end
  # play time hh:mm:ss
  def self.play_time
    t = Graphics.frame_count / Graphics.frame_rate
    return sprintf("%02d:%02d:%02d", t / 3600, t / 60 % 60, t % 60)
  end
end

#==============================================================================
# ** Game_Party - groups and a bigger party
#==============================================================================
class Game_Party
  #--------------------------------------------------------------------------
  # * Add Actor (no limit, or BookMenu::MAX_PARTY if set)
  #--------------------------------------------------------------------------
  def add_actor(actor_id)
    actor = $game_actors[actor_id]
    full = (BookMenu::MAX_PARTY != nil and @actors.size >= BookMenu::MAX_PARTY)
    if actor != nil and !full and !@actors.include?(actor)
      @actors.push(actor)
      $game_player.refresh
    end
  end
  #--------------------------------------------------------------------------
  # * Groups: [[actor_id, ...] (up to GROUP_SIZE), ...], matched to the party
  #--------------------------------------------------------------------------
  def menu_groups
    @menu_groups = [] if @menu_groups == nil
    # during a fight the party is only one squad: don't re-sort then
    return @menu_groups if $game_temp != nil and $game_temp.in_battle
    ids = @actors.collect { |a| a.id }
    # drop actors that left the party, close the gaps
    @menu_groups.each { |g| g.delete_if { |id| !ids.include?(id) } }
    # newcomers take the first free character spot
    for id in ids
      next if @menu_groups.find { |g| g.include?(id) } != nil
      g = @menu_groups.find { |x| x.size < BookMenu::GROUP_SIZE }
      if g == nil
        g = []
        @menu_groups.push(g)
      end
      g.push(id)
    end
    @menu_groups.pop while !@menu_groups.empty? and @menu_groups[-1].empty?
    return @menu_groups
  end
  #--------------------------------------------------------------------------
  # * Begleiter of a group (Game_Pet, nil = none; needs the "Pets" script)
  #--------------------------------------------------------------------------
  def menu_companion(group_index)
    return nil unless respond_to?(:pet_of_group)
    return pet_of_group(group_index)
  end
end

#==============================================================================
# ** Window_Target - scrolls when the party has more than 4 members
#==============================================================================
class Window_Target < Window_Selectable
  alias bookmenu_refresh refresh
  def refresh
    h = [height - 32, $game_party.actors.size * 116 - 20].max
    if self.contents.height != h
      self.contents.dispose
      self.contents = Bitmap.new(width - 32, h)
    end
    bookmenu_refresh
  end
  alias bookmenu_update_cursor_rect update_cursor_rect
  def update_cursor_rect
    bookmenu_update_cursor_rect
    if @index >= 0
      top = @index * 116
      self.oy = top if top < self.oy
      self.oy = top + 96 - (height - 32) if top + 96 > self.oy + height - 32
    elsif @index == -1
      self.oy = 0
    end
  end
end

#==============================================================================
# ** Scene_Status - B returns to the menu on the same character
#==============================================================================
class Scene_Status
  alias bookmenu_update update
  def update
    bookmenu_update
    if $scene.is_a?(Scene_Menu) and $scene.respond_to?(:focus_actor) and @actor != nil
      $scene.focus_actor(@actor.id)
    end
  end
end

#==============================================================================
# ** Scene_Menu - the book
#==============================================================================
class Scene_Menu
  include BookMenu
  attr_reader :sprites, :focus, :row, :col, :top, :rows, :placeholder, :pet_list, :pick_pet
  attr_reader :index
  #--------------------------------------------------------------------------
  # * menu_index: index of the default menu (0 Item ... 5 End), as the
  #   other screens use it
  #--------------------------------------------------------------------------
  def initialize(menu_index = 0)
    @index = OLD_INDEX[menu_index] || 0
    @focus_actor_id = nil
  end
  #--------------------------------------------------------------------------
  def focus_actor(actor_id)
    @focus_actor_id = actor_id
  end
  #--------------------------------------------------------------------------
  def main
    create
    Graphics.transition
    loop do
      Graphics.update
      Input.update
      update
      break if $scene != self
    end
    Graphics.freeze
    dispose
  end
  #--------------------------------------------------------------------------
  def create
    @sprites = []
    @bitmaps = []
    @row_sprites = []
    @focus = :left
    @row = 0
    @col = 0
    @want_col = 0
    @top = 0
    @frame = 0
    @placeholder = nil
    build_rows
    @book = new_sprite(draw_book, 0, 0, 0)
    @menu_layer = new_sprite(new_bitmap(640, 480), 0, 0, 1)
    @info_layer = new_sprite(new_bitmap(640, 480), 0, 0, 1)
    @list_layer = new_sprite(new_bitmap(640, 480), 0, 0, 2)
    @cursor = new_sprite(nil, 0, 0, 5)
    @cursor.visible = false
    @shown_time = nil
    @shown_gold = nil
    if @focus_actor_id != nil and find_actor(@focus_actor_id)
      @focus = :groups
    end
    scroll_to_row
    draw_menu
    draw_info
    draw_list
    update_cursor
  end
  #--------------------------------------------------------------------------
  def dispose
    close_placeholder
    close_pet_list
    close_pet_help
    @cursor.bitmap.dispose if @cursor.bitmap != nil
    if @row_cache != nil
      @row_cache.values.each { |b| b.dispose }
    end
    for s in @sprites + @row_sprites
      s.dispose
    end
    for b in @bitmaps
      b.dispose
    end
  end
  #--------------------------------------------------------------------------
  def new_bitmap(w, h)
    b = Bitmap.new(w, h)
    @bitmaps.push(b)
    return b
  end
  #--------------------------------------------------------------------------
  def new_sprite(bitmap, x, y, z)
    s = Sprite.new
    s.bitmap = bitmap
    s.x = x
    s.y = y
    s.z = Z + z
    @sprites.push(s)
    return s
  end

  #--------------------------------------------------------------------------
  # * Rows: one per group, then empty groups
  #   { "type" => :group / :empty, "n" => number, "ids" => [...],
  #     "active" => empty row can be chosen }
  #--------------------------------------------------------------------------
  def build_rows
    @rows = []
    groups = $game_party.menu_groups
    groups.each_with_index do |g, i|
      @rows.push({ "type" => :group, "n" => i + 1, "ids" => g.dup })
    end
    prev_full = (groups.empty? or groups[-1].size >= GROUP_SIZE)
    loop do
      @rows.push({ "type" => :empty, "n" => @rows.size + 1, "active" => prev_full })
      prev_full = false
      break if @rows.size >= MIN_ROWS
    end
  end
  #--------------------------------------------------------------------------
  def row_h(i)
    return @rows[i]["type"] == :group ? GROUP_H : EMPTY_H
  end
  #--------------------------------------------------------------------------
  # * Last row that fits completely when the list starts at @top
  #--------------------------------------------------------------------------
  def last_visible
    y = LIST_TOP
    i = @top
    while i < @rows.size and y + row_h(i) <= LIST_BOT
      y += row_h(i)
      i += 1
    end
    return [i - 1, @top].max
  end
  #--------------------------------------------------------------------------
  def row_y(i)
    y = LIST_TOP
    for k in @top...i
      y += row_h(k)
    end
    return y
  end
  #--------------------------------------------------------------------------
  def scroll_to_row
    @top = @row if @row < @top
    @top += 1 while @row > last_visible and @top < @row
  end
  #--------------------------------------------------------------------------
  def find_actor(actor_id)
    @rows.each_with_index do |r, i|
      next if r["type"] != :group
      k = r["ids"].index(actor_id)
      if k != nil
        @row = i
        @col = k
        @want_col = k
        return true
      end
    end
    return false
  end

  #--------------------------------------------------------------------------
  # * Static book: leather, stitching, pages, spine, ribbon, headings
  #--------------------------------------------------------------------------
  def draw_book
    b = new_bitmap(640, 480)
    b.fill_rect(b.rect, LEATHER)
    BookMenu.dashed_rect(b, 8, 8, 624, 464, 12, STITCH, 2, 7, 5)
    BookMenu.rounded_fill(b, 20, 20, 182, 440, 5, PARCH)
    BookMenu.rounded_fill(b, 200, 20, 420, 440, 5, PARCH)
    # soft shade on both pages next to the spine
    p = BookMenu.painter(b)
    for i in 0...10
      a = 0.22 * (10 - i) / 10.0
      for y in 20...460
        p.blend(198 - i, y, SHADE, a)
        p.blend(203 + i, y, SHADE, a)
      end
    end
    b.fill_rect(199, 20, 4, 440, SPINE)
    # ribbon bookmark
    b.fill_rect(570, 8, 18, 56, RED)
    b.fill_rect(570, 8, 2, 56, Color.new(150, 50, 45))
    for i in 0...9                                    # V notch at the bottom
      b.fill_rect(579 - i, 55 + i, 2 * i, 1, PARCH)
    end
    p = BookMenu.painter(b)
    p.small_caps(LEFT_X, 52, "Menü", 20, 15, false, RED)
    b.fill_rect(LEFT_X, 60, LEFT_W, 1, LINE)
    p.small_caps(LIST_X, 52, "Gruppen", 20, 15, false, RED)
    b.fill_rect(LIST_X, 60, LIST_R - LIST_X - 20, 1, LINE)
    # Spielzeit and money boxes
    BookMenu.box(b, LEFT_X, 340, LEFT_W, 58, 4, BOX_BG, LINE)
    p.small_caps(LEFT_X + 10, 360, "Spielzeit", 15, 12, false, RED)
    BookMenu.box(b, LEFT_X, 406, LEFT_W, 38, 4, BOX_BG, LINE)
    return b
  end
  #--------------------------------------------------------------------------
  # * Menu entries
  #--------------------------------------------------------------------------
  def draw_menu
    b = @menu_layer.bitmap
    b.clear
    p = BookMenu.painter(b)
    for i in 0...ENTRIES.size
      y = ENTRY_Y + i * ENTRY_H
      if i == @index
        BookMenu.box(b, LEFT_X, y, LEFT_W, ENTRY_H - 4, 3, SEL_BG, LINE)
        BookMenu.triangle(b, LEFT_X + 8, y + 10, RED) if @focus == :left
      end
      BookMenu.caps_words(p, LEFT_X + 24, y + 21, ENTRIES[i], 18, 14, INK)
    end
  end
  #--------------------------------------------------------------------------
  # * Play time and money (redrawn when they change)
  #--------------------------------------------------------------------------
  def draw_info
    time = BookMenu.play_time
    gold = $game_party.gold
    return if time == @shown_time and gold == @shown_gold
    @shown_time = time
    @shown_gold = gold
    b = @info_layer.bitmap
    b.clear
    p = BookMenu.painter(b)
    p.font(18, true, false, INK, true)
    p.text(LEFT_X + LEFT_W - 10, 388, time, 2)
    p.font(18, true, false, GOLD)
    w = p.text(LEFT_X + LEFT_W - 10, 431, "G", 2)
    p.font(18, true, false, INK, true)
    p.text(LEFT_X + LEFT_W - 10 - w - 6, 431, gold.to_s, 2)
  end
  #--------------------------------------------------------------------------
  # * Group list (visible rows) and the walk sprites
  #--------------------------------------------------------------------------
  def draw_list
    b = @list_layer.bitmap
    b.clear
    for s in @row_sprites
      s.dispose
    end
    @row_sprites = []
    last = last_visible
    for i in @top..last
      y = row_y(i)
      rb = row_bitmap(i)
      b.blt(LIST_X, y, rb, Rect.new(LIST_X, 0, LIST_R - LIST_X, rb.height))
      add_row_walkers(@rows[i], y) if @rows[i]["type"] == :group
    end
    blt_center(b, "more", (LIST_X + LIST_R) / 2, 441) if last < @rows.size - 1
  end
  #--------------------------------------------------------------------------
  # * One row, drawn once and kept while it is near the visible area
  #--------------------------------------------------------------------------
  def row_bitmap(i)
    @row_cache = {} if @row_cache == nil
    for k in @row_cache.keys
      next if k >= @top - 4 and k <= @top + 8
      @row_cache[k].dispose
      @row_cache.delete(k)
    end
    return @row_cache[i] if @row_cache[i] != nil
    r = @rows[i]
    b = Bitmap.new(LIST_R, row_h(i))
    if r["type"] == :group
      draw_group_row(b, r, 0)
    else
      draw_empty_row(b, r, 0)
    end
    b.fill_rect(LIST_X, row_h(i) - 1, LIST_R - LIST_X, 1, LINE2)
    @row_cache[i] = b
    return b
  end
  #--------------------------------------------------------------------------
  def add_row_walkers(r, y)
    for k in 0...GROUP_SIZE
      id = r["ids"][k]
      next if id == nil
      leader = (k == 0)
      add_walker($game_actors[id], SLOT_X[k], y + FOOT_Y + (leader ? 1 : 2), leader ? 1.5 : 1.25)
    end
    pet = $game_party.menu_companion(r["n"] - 1)
    if pet != nil
      src = Pets.walk_bitmap(pet.pet_id)
      add_walker_bitmap(src, SLOT_X[3], y + FOOT_Y + 2, 1.25) if src != nil
    end
  end
  #--------------------------------------------------------------------------
  #--------------------------------------------------------------------------
  # * Shapes that repeat in every row, drawn once per menu and then copied
  #   (keeps scrolling fast with any number of groups)
  #--------------------------------------------------------------------------
  def part(name)
    @parts = {} if @parts == nil
    return @parts[name] if @parts[name] != nil
    case name
    when "seal_red", "seal_gray"
      b = new_bitmap(40, 40)
      BookMenu.ellipse(b, 20, 20, 18, 18, name == "seal_red" ? RED : SEAL_GRAY)
      p = BookMenu.painter(b)
      for yy in 3..37
        for xx in 3..37
          d = Math.sqrt((xx + 0.5 - 20) ** 2 + (yy + 0.5 - 20) ** 2)
          a = 1.0 - (d - 15.0).abs
          p.blend(xx, yy, PARCH, a * 0.9) if a > 0
        end
      end
    when "base"
      b = new_bitmap(52, 16)
      BookMenu.ellipse(b, 26, 8, 24, 6, BASE_RIM)
      BookMenu.ellipse(b, 26, 7, 22, 4.5, BASE)
    when "shadow"
      b = new_bitmap(40, 14)
      BookMenu.ellipse(b, 20, 7, 17, 4.5, SHADE, true)
    when "free"
      b = new_bitmap(44, 44)
      BookMenu.dashed_rect(b, 0, 0, 44, 44, 6, LINE, 2, 5, 4)
      p = BookMenu.painter(b)
      p.font(22, false, false, INK2)
      p.text(22, 29, "+", 1)
    when "companion"
      b = new_bitmap(50, 50)
      BookMenu.dashed_circle(b, 25, 25, 21, LINE, 2, 5, 4)
      BookMenu.paw(b, 25, 26, Color.new(LINE2.red, LINE2.green, LINE2.blue, 200))
    when "more"
      b = new_bitmap(160, 16)
      p = BookMenu.painter(b)
      p.font(13, false, true, INK2)
      w = p.width_of("weitere Gruppen")
      x = 80 - (w + 14) / 2
      BookMenu.chevron(b, x, 4, INK)
      p.text(x + 14, 12, "weitere Gruppen")
    when "empty_active", "empty_locked"
      b = new_bitmap(LIST_R - LIST_X, EMPTY_H)
      b.blt(SEAL_X - LIST_X - 20, 12, part("seal_gray"), Rect.new(0, 0, 40, 40))
      bx = 268 - LIST_X
      BookMenu.dashed_rect(b, bx, 10, LIST_R - 268, 44, 8, LINE, 2, 6, 4)
      p = BookMenu.painter(b)
      p.font(15, false, true, INK2)
      w = p.width_of("Leere Gruppe")
      tx = bx + (LIST_R - 268) / 2 - (w + 20) / 2
      if name == "empty_active"
        p.font(18, false, false, INK2)
        p.text(tx, 38, "+")
      else
        BookMenu.lock(b, tx, 25, INK2)
      end
      p.font(15, false, true, INK2)
      p.text(tx + 20, 37, "Leere Gruppe")
    end
    @parts[name] = b
    return b
  end
  #--------------------------------------------------------------------------
  def blt_center(b, name, cx, cy, opacity = 255)
    src = part(name)
    b.blt(cx - src.width / 2, cy - src.height / 2, src, src.rect, opacity)
  end
  #--------------------------------------------------------------------------
  def draw_numeral(b, n, cy, alpha = 255)
    p = BookMenu.painter(b)
    text = BookMenu.roman(n)
    BookMenu.seal_font(p, text)
    b.font.color = Color.new(PARCH.red, PARCH.green, PARCH.blue, alpha)
    p.text(SEAL_X, cy + 5, text, 1)
  end
  #--------------------------------------------------------------------------
  # "Sascha Lvl. 5" centred on cx: name bold, level a bit smaller behind it;
  # both shrink together if they don't fit into a slot (82 px)
  def draw_name_level(p, cx, base, actor, color)
    lv = " Lvl. " + actor.level.to_s
    big = 13
    small = 11
    name = actor.name
    wn = wl = 0
    loop do
      p.font(big, true, false, color)
      wn = p.width_of(name)
      p.font(small, false, false, color)
      wl = p.width_of(lv)
      break if wn + wl <= 82 or small <= 8
      big -= 1
      small -= 1
    end
    if wn + wl > 82
      p.font(big, true, false, color)
      name = p.fit_text(name, 82 - wl, big)
      wn = p.width_of(name)
    end
    x = cx - (wn + wl) / 2
    p.font(big, true, false, color)
    p.text(x, base, name)
    p.font(small, false, false, color)
    p.text(x + wn, base, lv)
  end

  def draw_group_row(b, r, y)
    blt_center(b, "seal_red", SEAL_X, y + 50)
    draw_numeral(b, r["n"], y + 50)
    p = BookMenu.painter(b)
    for k in 0...GROUP_SIZE
      cx = SLOT_X[k]
      id = r["ids"][k]
      if id == nil
        blt_center(b, "free", cx, y + 52)
        p.font(12, false, true, INK2)
        p.text(cx, y + NAME_Y, "Freier Platz", 1)
        next
      end
      actor = $game_actors[id]
      leader = (k == 0)
      if leader
        blt_center(b, "base", cx, y + FOOT_Y)
      else
        blt_center(b, "shadow", cx, y + FOOT_Y)
      end
      draw_name_level(p, cx, y + NAME_Y, actor, leader ? RED : INK)
      if leader
        p.font(11, false, true, RED)
        p.text(cx, y + NAME_Y + 12, "Anführer", 1)
      end
    end
    # Begleiter slot
    cx = SLOT_X[3]
    pet = $game_party.menu_companion(r["n"] - 1)
    if pet != nil
      blt_center(b, "shadow", cx, y + FOOT_Y)
      draw_name_level(p, cx, y + NAME_Y, pet, INK)
      p.font(11, false, true, INK2)
      p.text(cx, y + NAME_Y + 12, "Begleiter", 1)
    else
      blt_center(b, "companion", cx, y + 50)
      p.font(12, false, true, INK2)
      p.text(cx, y + NAME_Y, "Begleiter", 1)
    end
  end
  #--------------------------------------------------------------------------
  def draw_empty_row(b, r, y)
    t = part(r["active"] ? "empty_active" : "empty_locked")
    alpha = r["active"] ? 255 : 120
    b.blt(LIST_X, y, t, t.rect, alpha)
    draw_numeral(b, r["n"], y + 32, alpha)
  end
  #--------------------------------------------------------------------------
  # * Walk sprite (standing, facing down), feet at x, y
  #--------------------------------------------------------------------------
  def add_walker(actor, x, y, zoom)
    name = actor.character_name
    return if name == nil or name == ""
    add_walker_bitmap(RPG::Cache.character(name, actor.character_hue), x, y, zoom)
  end
  def add_walker_bitmap(src, x, y, zoom)
    cw = src.width / 4
    ch = src.height / 4
    zoom = [zoom, (FOOT_Y - 4).to_f / ch, 78.0 / cw].min   # stay inside the row and slot
    s = Sprite.new
    s.bitmap = src
    s.src_rect.set(0, 0, cw, ch)
    s.ox = cw / 2
    s.oy = ch
    s.x = x
    s.y = y
    s.zoom_x = zoom
    s.zoom_y = zoom
    s.z = Z + 3
    @row_sprites.push(s)
  end

  #--------------------------------------------------------------------------
  # * Cursor frame around the hovered slot (groups focus)
  #--------------------------------------------------------------------------
  def cursor_rect
    y = row_y(@row)
    if @rows[@row]["type"] == :empty
      return [264, y + 6, LIST_R - 264 + 4, 52]
    end
    cx = SLOT_X[@col]
    return [cx - 40, y + 4, 80, GROUP_H - 8]
  end
  #--------------------------------------------------------------------------
  def update_cursor
    if @focus != :groups
      @cursor.visible = false
      return
    end
    r = cursor_rect
    key = r.join(",")
    if key != @cursor_key
      @cursor_key = key
      @cursor.bitmap.dispose if @cursor.bitmap != nil
      b = Bitmap.new(r[2], r[3])
      BookMenu.rounded_fill(b, 0, 0, r[2], r[3], 7, RED)
      BookMenu.rounded_fill(b, 2, 2, r[2] - 4, r[3] - 4, 5, Color.new(184, 145, 63))
      BookMenu.rounded_fill(b, 3, 3, r[2] - 6, r[3] - 6, 4, Color.new(0, 0, 0, 0))
      b.fill_rect(5, 3, r[2] - 10, r[3] - 6, Color.new(0, 0, 0, 0))
      b.fill_rect(3, 5, r[2] - 6, r[3] - 10, Color.new(0, 0, 0, 0))
      @cursor.bitmap = b
      @cursor.x = r[0]
      @cursor.y = r[1]
    end
    @cursor.visible = true
  end

  #--------------------------------------------------------------------------
  # * Placeholder window (Einheiten, Begleiter, Options)
  #--------------------------------------------------------------------------
  def open_placeholder
    @placeholder = Window_Base.new(120, 120, 400, 240)
    @placeholder.z = Z + 50
  end
  #--------------------------------------------------------------------------
  def close_placeholder
    return if @placeholder == nil
    @placeholder.dispose
    @placeholder = nil
  end

  #--------------------------------------------------------------------------
  # * Begleiter: list window; row = group row it was opened for (nil: from
  #   the left menu, then a group is chosen afterwards)
  #--------------------------------------------------------------------------
  def open_pet_list(row)
    @pet_list_row = row
    pets = $game_party.pets
    @pet_list = Window_PetList.new(pets, row != nil)
    if row != nil
      cur = $game_party.menu_companion(@rows[row]["n"] - 1)
      i = cur != nil ? pets.index(cur) : nil
      @pet_list.index = i != nil ? i + 1 : 0
    end
    show_pet_help(row != nil ? "Begleiter für Gruppe " + BookMenu.roman(@rows[row]["n"]) + " wählen" : "Begleiter wählen")
  end
  def close_pet_list
    return if @pet_list == nil
    @pet_list.dispose
    @pet_list = nil
  end
  def show_pet_help(text)
    if @pet_help == nil
      @pet_help = Window_Help.new
      @pet_help.width = 420
      @pet_help.x = 200
      @pet_help.y = 416
      @pet_help.contents.dispose
      @pet_help.contents = Bitmap.new(388, 32)
      @pet_help.z = Z + 60
    end
    @pet_help.set_text(text, 1)
  end
  def close_pet_help
    return if @pet_help == nil
    @pet_help.dispose
    @pet_help = nil
  end
  # after an assignment: rows redrawn
  def redraw_groups
    if @row_cache != nil
      @row_cache.values.each { |b| b.dispose }
      @row_cache = {}
    end
    draw_list
  end
  def group_rows
    list = []
    @rows.each_with_index { |r, i| list.push(i) if r["type"] == :group }
    return list
  end
  def update_pet_list
    @pet_list.update
    if Input.trigger?(Input::B)
      $game_system.se_play($data_system.cancel_se)
      close_pet_list
      close_pet_help
      return
    end
    return unless Input.trigger?(Input::C)
    pet = @pet_list.pet
    if @pet_list_row != nil
      # from a group's paw slot: assign right away (nil = no Begleiter)
      $game_system.se_play($data_system.decision_se)
      $game_party.assign_pet(pet != nil ? pet.pet_id : nil, @rows[@pet_list_row]["n"] - 1) if pet != nil or @pet_list.none?
      close_pet_list
      close_pet_help
      redraw_groups
      return
    end
    if pet == nil or group_rows.empty?
      $game_system.se_play($data_system.buzzer_se)
      return
    end
    # from the left menu: now choose the group
    $game_system.se_play($data_system.decision_se)
    @pick_pet = pet
    close_pet_list
    g = $game_party.pet_group_index(pet.pet_id)
    rows = group_rows
    @row = (g != nil and rows.include?(g)) ? g : rows[0]
    @col = 3
    @want_col = 3
    scroll_to_row
    draw_list
    set_focus(:groups)
    show_pet_help("Gruppe für " + pet.name + " wählen")
  end
  def update_pick_group
    if Input.trigger?(Input::B)
      $game_system.se_play($data_system.cancel_se)
      @pick_pet = nil
      set_focus(:left)
      open_pet_list(nil)
      return
    end
    rows = group_rows
    if Input.repeat?(Input::DOWN) or Input.repeat?(Input::UP)
      i = rows.index(@row) || 0
      i += Input.repeat?(Input::DOWN) ? 1 : -1
      if i >= 0 and i < rows.size
        $game_system.se_play($data_system.cursor_se)
        move_to(rows[i], 3)
      end
      return
    end
    return unless Input.trigger?(Input::C)
    $game_system.se_play($data_system.decision_se)
    g = @rows[@row]["n"] - 1
    if $game_party.pet_groups[g] == @pick_pet.pet_id
      $game_party.assign_pet(nil, g)          # its own group again: removed
    else
      $game_party.assign_pet(@pick_pet.pet_id, g)
    end
    @pick_pet = nil
    close_pet_help
    redraw_groups
    set_focus(:left)
  end

  #--------------------------------------------------------------------------
  # * Frame update
  #--------------------------------------------------------------------------
  def update
    @frame += 1
    draw_info
    if @cursor.visible
      k = (1 - Math.cos(2 * Math::PI * @frame / 60.0)) / 2
      @cursor.opacity = (190 + 65 * k).to_i
    end
    if @placeholder != nil
      @placeholder.update
      if Input.trigger?(Input::B)
        $game_system.se_play($data_system.cancel_se)
        close_placeholder
      end
      return
    end
    if @pet_list != nil
      update_pet_list
      return
    end
    if @pick_pet != nil
      update_pick_group
      return
    end
    if @focus == :left
      update_left
    else
      update_groups
    end
  end
  #--------------------------------------------------------------------------
  def set_focus(f)
    @focus = f
    draw_menu
    update_cursor
  end
  #--------------------------------------------------------------------------
  def first_character?
    return (@rows[0] != nil and @rows[0]["type"] == :group)
  end
  #--------------------------------------------------------------------------
  def enter_groups
    @row = 0
    @col = 0
    @want_col = 0
    scroll_to_row
    draw_list
    set_focus(:groups)
  end
  #--------------------------------------------------------------------------
  def update_left
    if Input.repeat?(Input::DOWN) or Input.repeat?(Input::UP)
      $game_system.se_play($data_system.cursor_se)
      d = Input.repeat?(Input::DOWN) ? 1 : ENTRIES.size - 1
      @index = (@index + d) % ENTRIES.size
      draw_menu
      return
    end
    if Input.trigger?(Input::B)
      $game_system.se_play($data_system.cancel_se)
      $scene = Scene_Map.new
      return
    end
    if Input.trigger?(Input::RIGHT)
      if first_character?
        $game_system.se_play($data_system.cursor_se)
        enter_groups
      else
        $game_system.se_play($data_system.buzzer_se)
      end
      return
    end
    if Input.trigger?(Input::C)
      case @index
      when 0   # Inventar
        if $game_party.actors.size == 0
          $game_system.se_play($data_system.buzzer_se)
          return
        end
        $game_system.se_play($data_system.decision_se)
        $scene = Scene_Item.new
      when 2   # Begleiter
        if !defined?(Pets)
          $game_system.se_play($data_system.decision_se)
          open_placeholder
          return
        end
        $game_system.se_play($data_system.decision_se)
        open_pet_list(nil)
      when 1, 4   # Einheiten, Options
        $game_system.se_play($data_system.decision_se)
        open_placeholder
      when 3   # Status
        if !first_character?
          $game_system.se_play($data_system.buzzer_se)
          return
        end
        $game_system.se_play($data_system.decision_se)
        enter_groups
      when 5   # Speichern
        if $game_system.save_disabled
          $game_system.se_play($data_system.buzzer_se)
          return
        end
        $game_system.se_play($data_system.decision_se)
        $scene = Scene_Save.new
      when 6   # Spiel Verlassen
        $game_system.se_play($data_system.decision_se)
        $scene = Scene_End.new
      end
    end
  end
  #--------------------------------------------------------------------------
  def move_to(row, col)
    @row = row
    @col = @rows[row]["type"] == :empty ? 0 : col
    old_top = @top
    scroll_to_row
    draw_list if @top != old_top
    update_cursor
  end
  #--------------------------------------------------------------------------
  def update_groups
    if Input.trigger?(Input::B)
      $game_system.se_play($data_system.cancel_se)
      set_focus(:left)
      return
    end
    if Input.repeat?(Input::LEFT)
      if @col == 0
        $game_system.se_play($data_system.cursor_se)
        set_focus(:left)
      else
        $game_system.se_play($data_system.cursor_se)
        @want_col = @col - 1
        move_to(@row, @col - 1)
      end
      return
    end
    if Input.repeat?(Input::RIGHT)
      if @rows[@row]["type"] == :group and @col < 3
        $game_system.se_play($data_system.cursor_se)
        @want_col = @col + 1
        move_to(@row, @col + 1)
      end
      return
    end
    if Input.repeat?(Input::DOWN)
      if @row < @rows.size - 1
        $game_system.se_play($data_system.cursor_se)
        move_to(@row + 1, @want_col)
      end
      return
    end
    if Input.repeat?(Input::UP)
      if @row > 0
        $game_system.se_play($data_system.cursor_se)
        move_to(@row - 1, @want_col)
      end
      return
    end
    if Input.trigger?(Input::C)
      r = @rows[@row]
      if r["type"] == :empty
        if r["active"]
          $game_system.se_play($data_system.decision_se)
          open_placeholder
        else
          $game_system.se_play($data_system.buzzer_se)
        end
      elsif @col == 3
        $game_system.se_play($data_system.decision_se)
        if defined?(Pets)
          open_pet_list(@row)
        else
          open_placeholder
        end
      elsif r["ids"][@col] == nil
        $game_system.se_play($data_system.buzzer_se)
      else
        $game_system.se_play($data_system.decision_se)
        actor = $game_actors[r["ids"][@col]]
        $scene = Scene_Status.new($game_party.actors.index(actor))
      end
    end
  end
end

#==============================================================================
# ** Window_SaveFile - the save slot preview shows only the main character
#==============================================================================
class Window_SaveFile < Window_Base
  alias bookmenu_refresh refresh
  def refresh
    @characters = @characters[0, 1] if @characters.is_a?(Array) and @characters.size > 1
    bookmenu_refresh
  end
end

#==============================================================================
# ** Window_PetList - the party's Begleiter (menu "Begleiter")
#==============================================================================
class Window_PetList < Window_Selectable
  ROW = 40
  def initialize(pets, with_none)
    @pets = pets
    @with_none = with_none
    n = pets.size + (with_none ? 1 : 0)
    @empty = (n == 0)
    n = 1 if n == 0
    super(212, 76, 396, [n * ROW + 32, 336].min)
    @item_max = n
    self.contents = Bitmap.new(width - 32, n * ROW)
    self.z = BookMenu::Z + 50
    self.index = 0
    refresh
  end
  # chosen Begleiter (nil: "Kein Begleiter" or empty list)
  def pet
    return nil if @empty
    i = @with_none ? @index - 1 : @index
    return i < 0 ? nil : @pets[i]
  end
  def none?
    return (@with_none and @index == 0)
  end
  def refresh
    c = self.contents
    c.clear
    if @empty
      c.font.color = disabled_color
      c.draw_text(8, 4, c.width - 16, 32, "Noch keine Begleiter")
      return
    end
    y = 0
    if @with_none
      c.font.color = normal_color
      c.draw_text(48, y + 4, 300, 32, "Kein Begleiter")
      y += ROW
    end
    for pet in @pets
      src = Pets.walk_bitmap(pet.pet_id)
      if src != nil
        cw = src.width / 4
        ch = src.height / 4
        z = [32.0 / cw, 36.0 / ch, 1.0].min
        w = (cw * z).round
        h = (ch * z).round
        c.stretch_blt(Rect.new(20 - w / 2, y + ROW - 2 - h, w, h), src, Rect.new(0, 0, cw, ch))
      end
      c.font.color = normal_color
      c.font.size = 22
      c.draw_text(48, y + 4, 170, 32, pet.name + " Lvl. " + pet.level.to_s)
      c.font.size = 18
      c.draw_text(200, y + 6, 80, 32, pet.hp.to_s + "/" + pet.maxhp.to_s, 2)
      g = $game_party.pet_group_index(pet.pet_id)
      c.font.color = g != nil ? system_color : disabled_color
      c.draw_text(282, y + 6, 80, 32, g != nil ? "Gruppe " + BookMenu.roman(g + 1) : "—", 2)
      c.font.size = 22
      y += ROW
    end
  end
  def top_row
    return self.oy / ROW
  end
  def top_row=(row)
    row = [[row, 0].max, [@item_max - page_row_max, 0].max].min
    self.oy = row * ROW
  end
  def page_row_max
    return (self.height - 32) / ROW
  end
  def update_cursor_rect
    if @index < 0
      self.cursor_rect.empty
      return
    end
    self.top_row = @index if @index < top_row
    self.top_row = @index - (page_row_max - 1) if @index > top_row + (page_row_max - 1)
    self.cursor_rect.set(0, @index * ROW - self.oy, self.width - 32, ROW)
  end
end
