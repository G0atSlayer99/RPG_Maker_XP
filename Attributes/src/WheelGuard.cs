using System;
using System.Runtime.InteropServices;
using System.Windows.Forms;

namespace XpAttributes
{
    /// <summary>
    /// The mouse wheel never changes a value: over a number field, a drop-down list
    /// (closed) or a slider it scrolls the page that holds the field instead.
    /// Works for every window of this program, also for fields added later.
    /// </summary>
    public class WheelGuard : IMessageFilter
    {
        const int WM_MOUSEWHEEL = 0x020A;
        const int WM_MOUSEHWHEEL = 0x020E;

        [DllImport("user32.dll")] static extern IntPtr SendMessage(IntPtr h, int msg, IntPtr w, IntPtr l);

        public bool PreFilterMessage(ref Message m)
        {
            if (m.Msg != WM_MOUSEWHEEL && m.Msg != WM_MOUSEHWHEEL) return false;
            Control c = Control.FromChildHandle(m.HWnd);
            Control field = ValueField(c);
            if (field == null) return false;
            if (m.Msg == WM_MOUSEWHEEL)
            {
                // scroll the nearest scrolling page instead
                for (Control p = field.Parent; p != null; p = p.Parent)
                {
                    var page = p as ScrollableControl;
                    if (page != null && page.AutoScroll && page.VerticalScroll.Visible)
                    {
                        SendMessage(page.Handle, WM_MOUSEWHEEL, m.WParam, m.LParam);
                        break;
                    }
                }
            }
            return true;   // the field itself never gets the wheel
        }

        /// <summary>The number field / closed drop-down / slider under the mouse, or null.</summary>
        static Control ValueField(Control c)
        {
            for (; c != null && !(c is Form); c = c.Parent)
            {
                if (c is UpDownBase || c is TrackBar) return c;
                var box = c as ComboBox;
                if (box != null) return box.DroppedDown ? null : box;
            }
            return null;
        }
    }
}
