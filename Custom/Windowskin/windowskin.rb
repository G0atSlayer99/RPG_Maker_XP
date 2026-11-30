#==============================================================================
# Paper Windowskin support
#------------------------------------------------------------------------------
# Paste into a new script page above "Main" (Script Editor, F11).
# XP draws text in white by default, which is unreadable on paper, so this
# switches the window text palette to inks and tiles the paper background.
#==============================================================================
class Window_Base < Window
  alias paper_initialize initialize
  def initialize(x, y, width, height)
    paper_initialize(x, y, width, height)
    self.stretch = false   # tile the paper instead of stretching it
  end

  # \c[0] .. \c[7] in messages
  def text_color(n)
    case n
    when 0 then Color.new( 60,  40,  24, 255)  # ink (normal)
    when 1 then Color.new( 40,  70, 150, 255)  # blue ink
    when 2 then Color.new(160,  40,  30, 255)  # red ink
    when 3 then Color.new( 40, 110,  40, 255)  # green ink
    when 4 then Color.new( 30, 100, 110, 255)  # teal ink
    when 5 then Color.new(110,  50, 120, 255)  # purple ink
    when 6 then Color.new(150, 110,  20, 255)  # ochre
    when 7 then Color.new(110, 100,  90, 255)  # faded gray
    else normal_color
    end
  end

  def normal_color;   Color.new( 60,  40,  24, 255); end
  def disabled_color; Color.new( 60,  40,  24, 110); end
  def system_color;   Color.new(130,  40,  30, 255); end
  def crisis_color;   Color.new(170, 110,  20, 255); end
  def knockout_color; Color.new(170,  30,  30, 255); end
end
