using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;
using System.Windows.Forms;

namespace XpAttributes
{
    /// <summary>Runs in the tray, follows RPG Maker XP's Database window and docks the panel next to it.</summary>
    public class Controller : ApplicationContext
    {
        public Project Project;
        public bool Quitting;
        public static bool TestMode;   // --selftest: no tray icon, no launching, nothing remembered
        readonly PanelForm panel;
        readonly ClassGrowthForm growth;
        PetsForm pets;
        EventHelperForm scriptHelper;
        int lastDbClass = -1;
        readonly NotifyIcon tray;
        readonly System.Windows.Forms.Timer tick, saveTimer;
        IntPtr db = IntPtr.Zero;
        int dbPid;
        bool seenEditor, hiddenByUser, standalone;
        DateTime lastSeen = DateTime.Now;
        string lastStatus = "";

        static string SettingsDir
        {
            get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "XpAttributes"); }
        }
        static string LastProjectFile { get { return Path.Combine(SettingsDir, "last_project.txt"); } }
        // Written by the earlier "Crit Stats" version.
        static string OldLastProjectFile
        {
            get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "CritStatsXP", "last_project.txt"); }
        }

        public Controller(string[] args)
        {
            panel = new PanelForm(this);
            panel.Icon = MakeIcon();
            var unused = panel.Handle;
            growth = new ClassGrowthForm(this) { Icon = panel.Icon };
            unused = growth.Handle;

            var menu = new ContextMenuStrip();
            menu.Items.Add(new ToolStripMenuItem("Attributes for RPG Maker XP") { Enabled = false });
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add("Settings...", null, (s, e) => ShowSettingsStandalone());
            menu.Items.Add("Install / update game script...", null, (s, e) => InstallScript());
            menu.Items.Add("Copy game script to clipboard", null, (s, e) => CopyScript());
            menu.Items.Add("Choose project folder...", null, (s, e) => ChooseProject());
            menu.Items.Add(new ToolStripSeparator());
            menu.Items.Add("Exit", null, (s, e) => Quit());
            tray = new NotifyIcon { Icon = panel.Icon, Text = "Attributes – opens with the RPG Maker XP Database", ContextMenuStrip = menu, Visible = true };
            tray.DoubleClick += (s, e) => ShowSettingsStandalone();
            if (TestMode)
            {
                tray.Visible = false;
                saveTimer = new System.Windows.Forms.Timer();
                tick = new System.Windows.Forms.Timer();
                return;
            }

            try
            {
                string file = File.Exists(LastProjectFile) ? LastProjectFile : OldLastProjectFile;
                if (File.Exists(file))
                {
                    string last = File.ReadAllText(file).Trim();
                    if (Project.IsProjectDir(last)) OpenProject(last);
                }
            }
            catch { }

            LaunchEditor(args);

            saveTimer = new System.Windows.Forms.Timer { Interval = 400 };
            saveTimer.Tick += (s, e) => { saveTimer.Stop(); SaveNow(); };
            tick = new System.Windows.Forms.Timer { Interval = 150 };
            tick.Tick += (s, e) => Tick();
            tick.Start();
        }

        static Icon MakeIcon()
        {
            var bmp = new Bitmap(32, 32);
            using (var g = Graphics.FromImage(bmp))
            {
                g.SmoothingMode = SmoothingMode.AntiAlias;
                g.Clear(Color.Transparent);
                using (var b = new SolidBrush(Color.FromArgb(220, 70, 40))) g.FillEllipse(b, 1, 1, 30, 30);
                using (var f = new Font("Segoe UI", 15f, FontStyle.Bold, GraphicsUnit.Pixel))
                using (var sf = new StringFormat { Alignment = StringAlignment.Center, LineAlignment = StringAlignment.Center })
                    g.DrawString("A", f, Brushes.White, new RectangleF(0, 1, 32, 32), sf);
            }
            return Icon.FromHandle(bmp.GetHicon());
        }

        /// <summary>Starts RPG Maker XP: either the command passed by Steam (%command%) or RPGXP.exe next to this tool.</summary>
        void LaunchEditor(string[] args)
        {
            try
            {
                if (args.Length > 0 && args[0].EndsWith(".exe", StringComparison.OrdinalIgnoreCase) && File.Exists(args[0]))
                {
                    var psi = new ProcessStartInfo(args[0], string.Join(" ", args.Skip(1).Select(Quote).ToArray()))
                    {
                        UseShellExecute = false,
                        WorkingDirectory = Path.GetDirectoryName(Path.GetFullPath(args[0]))
                    };
                    Process.Start(psi);
                    return;
                }
                if (args.Contains("--no-launch") || Process.GetProcessesByName("RPGXP").Length > 0) return;
                string here = Path.GetDirectoryName(Application.ExecutablePath);
                foreach (string dir in new[] { Path.GetDirectoryName(here), here })
                {
                    string exe = dir == null ? null : Path.Combine(dir, "RPGXP.exe");
                    if (exe != null && File.Exists(exe))
                    {
                        Process.Start(new ProcessStartInfo(exe) { WorkingDirectory = dir, UseShellExecute = false });
                        return;
                    }
                }
            }
            catch (Exception ex)
            {
                tray.ShowBalloonTip(5000, PanelForm.AppTitle, "Couldn't start RPG Maker XP: " + ex.Message, ToolTipIcon.Warning);
            }
        }

        static string Quote(string a) { return a.Contains(" ") && !a.StartsWith("\"") ? "\"" + a + "\"" : a; }

        // ------------------------------------------------------------------ project

        public void OpenProject(string dir)
        {
            SaveNow();
            try
            {
                Project = new Project(dir);
                if (!TestMode)
                {
                    Directory.CreateDirectory(SettingsDir);
                    File.WriteAllText(LastProjectFile, Project.Dir);
                }
                RefreshScriptState();
                SetStatus("Project: " + Project.Name);
            }
            catch (Exception ex)
            {
                Project = null;
                MessageBox.Show("Couldn't open the project:\n" + ex.Message, PanelForm.AppTitle, MessageBoxButtons.OK, MessageBoxIcon.Warning);
            }
        }

        public void ChooseProject()
        {
            using (var d = new OpenFileDialog { Title = "Select your project's Game.rxproj", Filter = "RPG Maker XP project (Game.rxproj)|*.rxproj", CheckFileExists = true })
            {
                if (Project != null) d.InitialDirectory = Project.Dir;
                if (d.ShowDialog(panel.Visible ? panel : null) != DialogResult.OK) return;
                OpenProject(Path.GetDirectoryName(d.FileName));
                panel.ShowEntry(PanelMode.None, -1, "", true);
                if (db == IntPtr.Zero && Project != null) ShowSettingsStandalone();
            }
        }

        void RefreshScriptState()
        {
            if (Project != null) panel.SetScriptState(ScriptInstaller.Check(Project));
        }

        void SetStatus(string s)
        {
            if (s == lastStatus) return;
            lastStatus = s;
            panel.SetFooter(s);
        }

        public void ScheduleSave()
        {
            saveTimer.Stop();
            saveTimer.Start();
            SetStatus("Project: " + (Project != null ? Project.Name : "?") + "  ·  saving...");
        }

        void SaveNow()
        {
            if (saveTimer != null) saveTimer.Stop();
            if (Project == null) return;
            try
            {
                Project.SaveConfig();
                SetStatus("Project: " + Project.Name + "  ·  saved");
            }
            catch (Exception ex)
            {
                SetStatus("Couldn't save: " + ex.Message);
            }
        }

        // ------------------------------------------------------------------ script

        static bool EditorRunning() { return Process.GetProcessesByName("RPGXP").Length > 0; }

        public void CopyScript()
        {
            Clipboard.SetText(ScriptInstaller.ScriptText());
            MessageBox.Show(
                "The game script is on the clipboard.\n\nIn RPG Maker XP: open the Script Editor (F11), right-click \"Main\" → Insert, " +
                "name the new entry \"" + ScriptInstaller.ScriptName + "\", paste the script into it, press OK and save the project.",
                PanelForm.AppTitle, MessageBoxButtons.OK, MessageBoxIcon.Information);
            RefreshScriptState();
        }

        public void InstallScript()
        {
            if (Project == null)
            {
                MessageBox.Show("No project yet. Open the Database in RPG Maker XP once, or choose the project folder from the tray menu.",
                    PanelForm.AppTitle, MessageBoxButtons.OK, MessageBoxIcon.Information);
                return;
            }
            if (EditorRunning())
            {
                var r = MessageBox.Show(
                    "RPG Maker XP is open. It keeps its own copy of the scripts and would undo an automatic install the next time you save.\n\n" +
                    "Yes: copy the script to the clipboard so you can paste it into the Script Editor yourself.\n" +
                    "No: do nothing (close RPG Maker XP, then use \"Install / update game script\" from the tray icon).",
                    PanelForm.AppTitle, MessageBoxButtons.YesNo, MessageBoxIcon.Information);
                if (r == DialogResult.Yes) CopyScript();
                return;
            }
            try
            {
                string backup = ScriptInstaller.Install(Project);
                RefreshScriptState();
                MessageBox.Show("Installed \"" + ScriptInstaller.ScriptName + "\" above Main in\n" + Project.ScriptsPath +
                    "\n\nBackup of the old script file:\n" + backup, PanelForm.AppTitle, MessageBoxButtons.OK, MessageBoxIcon.Information);
            }
            catch (Exception ex)
            {
                MessageBox.Show("Install failed:\n" + ex.Message, PanelForm.AppTitle, MessageBoxButtons.OK, MessageBoxIcon.Error);
            }
        }

        // ------------------------------------------------------------------ following the Database window

        const int ClassesTab = 1;

        static PanelMode ModeForTab(int tab)
        {
            // Actors, Classes, Skills, Items, Weapons, Armors, Enemies, Troops, States, Animations, Tilesets, Common Events, System
            switch (tab)
            {
                case 0: return PanelMode.Actors;
                case 2: return PanelMode.Skills;
                case 4: return PanelMode.Weapons;
                case 5: return PanelMode.Armors;
                case 6: return PanelMode.Enemies;
                case 8: return PanelMode.States;
                case 12: return PanelMode.Settings;
            }
            return PanelMode.None;
        }

        static string SectionFor(PanelMode m)
        {
            switch (m)
            {
                case PanelMode.Actors: return "actors";
                case PanelMode.Skills: return "skills";
                case PanelMode.Weapons: return "weapons";
                case PanelMode.Armors: return "armors";
                case PanelMode.Enemies: return "enemies";
                case PanelMode.States: return "states";
            }
            return null;
        }

        void Tick()
        {
            var procs = Process.GetProcessesByName("RPGXP");
            int[] pids = procs.Select(p => p.Id).ToArray();
            foreach (var p in procs) p.Dispose();

            if (pids.Length > 0) { seenEditor = true; lastSeen = DateTime.Now; }
            else if (seenEditor && !standalone && (DateTime.Now - lastSeen).TotalSeconds > 8) { Quit(); return; }
            UpdateScriptHelper(pids);

            int pid;
            IntPtr h;
            if (Win32.Alive(db)) { h = db; pid = dbPid; }
            else h = Win32.FindDatabase(pids, out pid);

            if (h == IntPtr.Zero)
            {
                if (db != IntPtr.Zero) DatabaseClosed();
                return;
            }
            if (h != db) DatabaseOpened(h, pid);
            standalone = false;

            int tab = Win32.GetTabIndex(h);
            if (tab == ClassesTab && Project != null && !hiddenByUser)
            {
                HidePanel();
                IntPtr clist = Win32.GetVisibleEntryList(h);
                int csel = Win32.GetSelection(clist);
                int cid = csel >= 0 ? csel + 1 : -1;
                if (!growth.Visible || cid != lastDbClass) growth.ShowClasses(cid != lastDbClass ? cid : -1);
                lastDbClass = cid;
                DockGrowth(h);
                return;
            }
            HideGrowth();
            PanelMode mode = ModeForTab(tab);
            if (mode == PanelMode.None || hiddenByUser)
            {
                HidePanel();
                return;
            }

            if (Project == null)
            {
                panel.ShowEntry(PanelMode.NoProject, 0, PanelForm.AppTitle, false);
            }
            else if (mode == PanelMode.Settings)
            {
                panel.ShowEntry(PanelMode.Settings, 0, "Attributes – " + Project.Name, false);
            }
            else
            {
                IntPtr list = Win32.GetVisibleEntryList(h);
                int sel = Win32.GetSelection(list);
                if (sel < 0) { HidePanel(); return; }
                int id = sel + 1;
                string title = Win32.GetItemText(list, sel);
                if (string.IsNullOrEmpty(title))
                {
                    var e = Project.Find(SectionFor(mode), id);
                    title = id.ToString("000") + ": " + (e != null ? e.Name : "");
                }
                panel.ShowEntry(mode, id, title, false);
            }
            DockTo(h);
        }

        void DatabaseOpened(IntPtr h, int pid)
        {
            db = h;
            dbPid = pid;
            hiddenByUser = false;
            string cwd = Win32.GetProcessCurrentDirectory(pid);
            if (Project.IsProjectDir(cwd))
            {
                if (Project == null || !Project.IsSameDir(cwd)) OpenProject(cwd);
                else Project.ReloadNames();
            }
            else if (Project != null) Project.ReloadNames();
            RefreshScriptState();
            panel.ShowEntry(PanelMode.None, -1, "", true);
        }

        void DatabaseClosed()
        {
            db = IntPtr.Zero;
            panel.Flush();
            SaveNow();
            HidePanel();
            HideGrowth();
        }

        void HideGrowth()
        {
            if (growth.Visible && growth.Docked)
            {
                growth.DiscardInvalid();
                growth.Hide();
                lastDbClass = -1;
            }
        }

        /// <summary>Puts the Klassen-Wachstum window to the right of the Database window.</summary>
        void DockGrowth(IntPtr h)
        {
            Rectangle f = Win32.GetFrame(h);
            var screen = Screen.FromRectangle(f).WorkingArea;
            int width = growth.Width;
            int x = f.Right - 1;
            if (x + width > screen.Right) x = Math.Max(screen.Left, f.Left - width + 1);
            int y = Math.Max(screen.Top, Math.Min(f.Top, screen.Bottom - growth.Height));
            var target = new Rectangle(x, y, width, growth.Height);
            if (growth.Bounds != target) growth.Bounds = target;
            IntPtr fg = Win32.GetForegroundWindow();
            bool active = fg == h || fg == growth.Handle || (fg != IntPtr.Zero && Win32.ProcessOf(fg) == dbPid) || Form.ActiveForm == growth;
            if (growth.TopMost != active) growth.TopMost = active;
            growth.Docked = true;
            if (!growth.Visible) growth.Show();
        }

        void HidePanel()
        {
            if (panel.Visible && panel.Docked)
            {
                panel.Flush();
                panel.Hide();
            }
        }

        /// <summary>
        /// The "Begleiter" helper next to RPG Maker's event command dialog "Script...": shown while that
        /// dialog is open, hidden otherwise.
        /// </summary>
        void UpdateScriptHelper(int[] pids)
        {
            IntPtr edit;
            IntPtr d = Win32.FindScriptDialog(pids, "#32770", out edit);
            if (d == IntPtr.Zero)
            {
                if (scriptHelper != null && scriptHelper.Visible) { scriptHelper.Hide(); scriptHelper.Dialog = IntPtr.Zero; }
                return;
            }
            if (scriptHelper == null || scriptHelper.IsDisposed) scriptHelper = new EventHelperForm(this) { Icon = panel.Icon };
            scriptHelper.DockTo(d, edit);
        }

        /// <summary>Opens the Pets (Begleiter) window next to the panel.</summary>
        public void ShowPets()
        {
            if (Project == null)
            {
                MessageBox.Show("No project yet – open the Database of a project first.", PanelForm.AppTitle);
                return;
            }
            if (pets == null || pets.IsDisposed) pets = new PetsForm(this) { Icon = panel.Icon };
            pets.ShowList(-1);
            if (!pets.Visible)
            {
                var screen = Screen.FromRectangle(panel.Bounds).WorkingArea;
                int x = panel.Visible ? panel.Left - pets.Width : screen.Left + 40;
                if (x < screen.Left) x = Math.Min(screen.Right - pets.Width, panel.Right);
                pets.Location = new Point(Math.Max(screen.Left, x), Math.Max(screen.Top, Math.Min(panel.Top, screen.Bottom - pets.Height)));
                pets.Show();
            }
            pets.TopMost = true;
            pets.Activate();
        }

        /// <summary>Level-up chances of one Begleiter (from the Pets window).</summary>
        public void ShowPetGrowth(int petId)
        {
            growth.Docked = false;
            growth.ShowPet(petId);
            if (pets != null && pets.Visible)
            {
                var screen = Screen.FromRectangle(pets.Bounds).WorkingArea;
                int x = pets.Right;
                if (x + growth.Width > screen.Right) x = Math.Max(screen.Left, pets.Left - growth.Width);
                growth.Location = new Point(x, Math.Max(screen.Top, Math.Min(pets.Top, screen.Bottom - growth.Height)));
            }
            growth.TopMost = true;
            growth.Show();
            growth.Activate();
        }

        public void PanelClosedByUser()
        {
            if (db != IntPtr.Zero) hiddenByUser = true;
            SaveNow();
        }

        void DockTo(IntPtr h)
        {
            Rectangle f = Win32.GetFrame(h);
            int width = panel.Width;
            var screen = Screen.FromRectangle(f).WorkingArea;
            int x = f.Right - 1;
            if (x + width > screen.Right) x = Math.Max(screen.Left, f.Left - width + 1);
            var target = new Rectangle(x, f.Top, width, Math.Max(f.Height, 420));
            if (panel.Bounds != target) panel.Bounds = target;

            IntPtr fg = Win32.GetForegroundWindow();
            bool active = fg == h || fg == panel.Handle || (fg != IntPtr.Zero && Win32.ProcessOf(fg) == dbPid) || Form.ActiveForm == panel;
            if (panel.TopMost != active) panel.TopMost = active;
            if (!panel.Visible)
            {
                panel.Docked = true;
                panel.Show();
            }
        }

        void ShowSettingsStandalone()
        {
            if (Project == null) { ChooseProject(); if (Project == null) return; }
            if (db != IntPtr.Zero) { hiddenByUser = false; return; }
            standalone = true;
            panel.Docked = false;
            panel.ShowEntry(PanelMode.Settings, 0, "Attributes – " + Project.Name, true);
            RefreshScriptState();
            var wa = Screen.PrimaryScreen.WorkingArea;
            panel.Bounds = new Rectangle(wa.Left + (wa.Width - panel.Width) / 2, wa.Top + (wa.Height - 640) / 2, panel.Width, 640);
            panel.TopMost = false;
            panel.Show();
            panel.Activate();
        }

        public void Quit()
        {
            if (Quitting) return;
            Quitting = true;
            tick.Stop();
            panel.Flush();
            SaveNow();
            tray.Visible = false;
            tray.Dispose();
            panel.Close();
            growth.Close();
            if (pets != null) pets.Close();
            if (scriptHelper != null) scriptHelper.Close();
            ExitThread();
        }
    }

    static class Program
    {
        [STAThread]
        static int Main(string[] args)
        {
            Application.EnableVisualStyles();
            Application.SetCompatibleTextRenderingDefault(false);

            if (args.Length > 0 && args[0] == "--selftest") return SelfTest.Run(args);

            bool created;
            using (var mutex = new Mutex(true, "XpAttributes_SingleInstance", out created))
            {
                if (!created)
                {
                    // Already running: still start the editor if Steam asked us to.
                    if (args.Length > 0 && args[0].EndsWith(".exe", StringComparison.OrdinalIgnoreCase) && File.Exists(args[0]))
                        Process.Start(new ProcessStartInfo(args[0], string.Join(" ", args.Skip(1).ToArray())) { UseShellExecute = false, WorkingDirectory = Path.GetDirectoryName(Path.GetFullPath(args[0])) });
                    return 0;
                }
                Application.AddMessageFilter(new WheelGuard());
                Application.Run(new Controller(args));
            }
            return 0;
        }
    }

    /// <summary>Command-line checks used during development: --selftest &lt;projectDir&gt; &lt;outDir&gt;</summary>
    static class SelfTest
    {
        public static int Run(string[] args)
        {
            string dir = args[1], outDir = args[2];
            Controller.TestMode = true;
            var log = new StringBuilder();
            try
            {
                var p = new Project(dir);
                foreach (string s in AttrConfig.Sections)
                {
                    var l = p.List(s);
                    log.AppendLine(s + ": " + l.Count + (l.Count > 0 ? "  first=" + l[0].Id + ":" + l[0].Name + " final=" + l[0].FinalLevel : ""));
                }
                log.AppendLine("loaded (migrated) actor1 crit_rate=" + p.Config.D("actors", 1, "crit_rate", -1) + " skill7 can_crit=" + p.Config.B("skills", 7, "can_crit", false) + " rate_name=" + p.Config.RateName);
                log.AppendLine("script before: " + ScriptInstaller.Check(p));
                // Extra test values for the in-game test (args[4] = "aoe").
                if (args.Length > 4 && args[4] == "aoe")
                {
                    var c = p.Config;
                    c.Set("skills", 7, "range_custom", true); c.Set("skills", 7, "range_min", 2); c.Set("skills", 7, "range_max", 4);
                    c.Set("skills", 7, "aoe", true); c.Set("skills", 7, "aoe_radius", 1); c.Set("skills", 7, "aoe_shape", 0);
                    c.Set("skills", 8, "aoe", true); c.Set("skills", 8, "aoe_radius", 2); c.Set("skills", 8, "aoe_shape", 1);
                    c.Set("skills", 8, "friendly_fire", true);
                    c.Set("skills", 9, "aoe", false);
                }
                p.SaveConfig();
                var again = AttrConfig.Load(p.DataDir);
                log.AppendLine("reload actor1 crit_rate_growth=" + again.D("actors", 1, "crit_rate_growth", -1) +
                    " skill7 aoe=" + again.B("skills", 7, "aoe", false) + " r=" + again.D("skills", 7, "aoe_radius", -1) +
                    " range=" + again.D("skills", 7, "range_min", -1) + "-" + again.D("skills", 7, "range_max", -1));
                if (args.Length > 3 && args[3] == "install")
                {
                    ScriptInstaller.Install(p);
                    log.AppendLine("script after: " + ScriptInstaller.Check(p));
                }
                log.AppendLine("cwd of this process: " + Win32.GetProcessCurrentDirectory(Process.GetCurrentProcess().Id));

                // Enemy page: edit like a user, values must be stored
                {
                    var ectl = new SnapshotController(p);
                    var ef = ectl.Panel;
                    ef.ShowEntry(PanelMode.Enemies, 1, "001", true);
                    ef.TestSetEnemy("hp", 20, 200, 10, 35, 12, 2);
                    var ec = p.Config;
                    log.AppendLine("enemy1 edited: hp=" + ec.D("enemies", 1, "hp", -1) + " hp_max=" + ec.D("enemies", 1, "hp_max", -1) +
                        " max_level=" + ec.D("enemies", 1, "max_level", -1) + " exp=" + ec.D("enemies", 1, "exp", -1) +
                        " gold=" + ec.D("enemies", 1, "gold", -1) + " size=" + ec.D("enemies", 1, "size", -1) +
                        " str=" + ec.D("enemies", 1, "str", -1) + " def=" + ec.D("enemies", 1, "def", -1));
                    // Levels: HP 12 at Lv 1, 31 at the max level 20
                    ef.TestSetEnemy("hp", 12, 31, 20, 35, 12, 2);
                    ec.Set("enemies", 1, "exp_max", 225);
                    log.AppendLine("levels: hp=" + ec.D("enemies", 1, "hp", -1) + " hp_max=" + ec.D("enemies", 1, "hp_max", -1) + " max_level=" + ec.D("enemies", 1, "max_level", -1));
                    log.AppendLine("Lv5 shown, not set yet (even growth 16): " + ef.TestEnemyLevel(5, "hp", -1) + "  stored hp_lv5: " + ec.Has("enemies", 1, "hp_lv5"));
                    ef.TestEnemyLevel(5, "hp", 77);
                    log.AppendLine("Lv5 typed 77: stored hp_lv5=" + ec.D("enemies", 1, "hp_lv5", -1) + " hp=" + ec.D("enemies", 1, "hp", -1) + " hp_max=" + ec.D("enemies", 1, "hp_max", -1));
                    log.AppendLine("back to Lv1: " + ef.TestEnemyLevel(1, "hp", -1) + "  Lv5 again (remembered 77): " + ef.TestEnemyLevel(5, "hp", -1) + "  Lv6 (even 17): " + ef.TestEnemyLevel(6, "hp", -1) + "  Lv20 (= max 31): " + ef.TestEnemyLevel(20, "hp", -1));
                    ef.TestEnemyLevel(20, "hp", 40);
                    log.AppendLine("Lv20 typed 40 -> max value: hp_max=" + ec.D("enemies", 1, "hp_max", -1));
                    ef.TestEnemyLevel(1, "hp", -1);
                    ef.DoAutoFillEnemy();
                    log.AppendLine("auto fill: hp_lv2=" + ec.D("enemies", 1, "hp_lv2", -1) + " hp_lv5=" + ec.D("enemies", 1, "hp_lv5", -1) + " (77 replaced) hp_lv19=" + ec.D("enemies", 1, "hp_lv19", -1) +
                        " exp_lv10=" + ec.D("enemies", 1, "exp_lv10", -1) + " str_lv10=" + ec.D("enemies", 1, "str_lv10", -1) + " hp_lv20 stored: " + ec.Has("enemies", 1, "hp_lv20"));
                    // picture of the page at Lv 5
                    ef.TestEnemyLevel(5, "hp", -1);
                    ef.SetFooter("Project: " + p.Name + "  ·  saved");
                    ef.Size = new Size(ef.Width, 2000);
                    ef.StartPosition = FormStartPosition.Manual;
                    ef.Location = new Point(-3000, -3000);
                    ef.Show();
                    Application.DoEvents();
                    using (var bmp = new Bitmap(ef.Width, ef.Height))
                    {
                        ef.DrawToBitmap(bmp, new Rectangle(0, 0, ef.Width, ef.Height));
                        bmp.Save(Path.Combine(outDir, "panel_Enemies_Lv5.png"));
                    }
                }

                // Render each page to PNG for a visual check.
                var ctl = new SnapshotController(p);
                foreach (var m in new[] { PanelMode.Actors, PanelMode.Enemies, PanelMode.Weapons, PanelMode.Skills, PanelMode.Settings })
                {
                    var f = ctl.Panel;
                    f.ShowEntry(m, m == PanelMode.Skills ? 7 : 1, "001: " + (p.Find("actors", 1) != null ? p.Find("actors", 1).Name : "?"), true);
                    f.SetScriptState(ScriptInstaller.Check(p));
                    f.SetFooter("Project: " + p.Name + "  ·  saved");
                    f.Size = new Size(f.Width, m == PanelMode.Actors || m == PanelMode.Enemies ? 1700 : 640);
                    f.StartPosition = FormStartPosition.Manual;
                    f.Location = new Point(-3000, -3000);
                    f.Show();
                    Application.DoEvents();
                    using (var bmp = new Bitmap(f.Width, f.Height))
                    {
                        f.DrawToBitmap(bmp, new Rectangle(0, 0, f.Width, f.Height));
                        bmp.Save(Path.Combine(outDir, "panel_" + m + ".png"));
                    }
                }

                // Actors page: edit through the controls, then check what was stored.
                {
                    var f = ctl.Panel;
                    var flags = System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance;
                    Func<string, object> get = n => typeof(PanelForm).GetField(n, flags).GetValue(f);
                    f.ShowEntry(PanelMode.Actors, 2, "002", true);
                    log.AppendLine("actor2 unedited: " + ((Label)get("aDefault")).Text);
                    var rows = (System.Collections.IList)get("aStats");
                    var hp = rows[0];
                    var lv1 = (NumericUpDown)hp.GetType().GetField("Lv1").GetValue(hp);
                    var max = (NumericUpDown)hp.GetType().GetField("Max").GetValue(hp);
                    log.AppendLine("actor2 hp defaults lv1=" + lv1.Value + " max=" + max.Value);
                    lv1.Value = Math.Min(lv1.Maximum, max.Value + 50);
                    log.AppendLine("lv1 above max -> lv1=" + lv1.Value + " max=" + max.Value);
                    max.Value = 20;
                    log.AppendLine("max lowered to 20 -> lv1=" + lv1.Value + " max=" + max.Value);
                    var level = (NumericUpDown)get("aLevel");
                    var maxLevel = (NumericUpDown)get("aMaxLevel");
                    maxLevel.Value = 100; level.Value = 100; maxLevel.Value = 50;
                    log.AppendLine("level=" + level.Value + " max level=" + maxLevel.Value);
                    ((TextBox)get("aName")).Text = "Renamed";
                    var cls = (ComboBox)get("aClass");
                    log.AppendLine("classes: " + cls.Items.Count + " selected=" + cls.SelectedItem);
                    cls.SelectedIndex = cls.Items.Count - 1;
                    p.SaveConfig();
                    var c2 = AttrConfig.Load(p.DataDir);
                    var sb = new StringBuilder("stored actor2:");
                    foreach (var kv in c2.Data["actors"][2]) sb.Append(" " + kv.Key + "=" + kv.Value);
                    log.AppendLine(sb.ToString());
                    ((Button)((Panel)get("content")).Controls.OfType<Panel>().First(x => x.Visible).Controls.OfType<Button>().First()).PerformClick();
                    log.AppendLine("after reset: has actor2=" + p.Config.Data["actors"].ContainsKey(2) + " status=" + ((Label)get("aDefault")).Text + " hp lv1=" + lv1.Value + " name=" + ((TextBox)get("aName")).Text);
                }

                // Level-up chances window: per character (migrated once from actor 1's class) and per Begleiter
                {
                    var g = (ClassGrowthForm)typeof(Controller).GetField("growth", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance).GetValue(ctl);
                    g.StartPosition = FormStartPosition.Manual;
                    g.Location = new Point(-3000, -3000);
                    g.Show();
                    g.ShowClasses(1);
                    Application.DoEvents();
                    Action<Form, string> shot = (f, name) =>
                    {
                        Application.DoEvents();
                        using (var bmp = new Bitmap(f.Width, f.Height))
                        {
                            f.DrawToBitmap(bmp, new Rectangle(0, 0, f.Width, f.Height));
                            bmp.Save(Path.Combine(outDir, name));
                        }
                    };
                    var acts = p.List("actors");
                    log.AppendLine("migration done=" + p.Config.GrowthPerActor + "  actor1 str " + p.Config.D("actors", acts[0].Id, "str_p1", -1) + "/" + p.Config.D("actors", acts[0].Id, "str_p2", -1) +
                        "  last actor str " + p.Config.D("actors", acts[acts.Count - 1].Id, "str_p1", -1) + "/" + p.Config.D("actors", acts[acts.Count - 1].Id, "str_p2", -1));
                    shot(g, "growth_actors.png");
                    g.TestSet(2, 1, "70"); g.TestSet(2, 2, "20");
                    log.AppendLine("actor " + acts[0].Id + " Str 70/20: avg=" + g.TestAvg(2) + " saved p1=" + p.Config.D("actors", acts[0].Id, "str_p1", -1) + " p2=" + p.Config.D("actors", acts[0].Id, "str_p2", -1));
                    g.TestSet(2, 2, "40");
                    log.AppendLine("Str 70/40: error=" + g.TestError(2) + " saved p2 still=" + p.Config.D("actors", acts[0].Id, "str_p2", -1));
                    g.TestSet(2, 1, "45"); g.TestSet(2, 2, "10");

                    // Pets window
                    ctl.ShowPets();
                    var pf = (PetsForm)typeof(Controller).GetField("pets", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance).GetValue(ctl);
                    pf.Location = new Point(-3000, -3000);
                    pf.NewPet();
                    int pid = pf.CurrentId;
                    pf.TestName("Salamander");
                    pf.TestStat("hp", 30, 250);
                    pf.TestStat("intel", 3, 10);
                    pf.TestExtra(2);
                    pf.TestPassive(0);
                    pf.TestPassive(1);
                    pf.TestLearn(5, 0);
                    pf.TestLearn(3, 1);
                    pf.TestGraphics("TestWalk", "TestBattler");
                    var pc = p.Config;
                    log.AppendLine("pet " + pid + ": name=" + pc.S("pets", pid, "name", "?") + " hp=" + pc.D("pets", pid, "hp", -1) + "/" + pc.D("pets", pid, "hp_max", -1) +
                        " intel=" + pc.D("pets", pid, "intel", -1) + "/" + pc.D("pets", pid, "intel_max", -1) + " learnings=" + pc.S("pets", pid, "learnings", "?") +
                        " extra_skill=" + pc.D("pets", pid, "extra_skill", -1) + " passives=" + pc.S("pets", pid, "passives", "?") +
                        " walk=" + pc.S("pets", pid, "walk", "?") + " battler=" + pc.S("pets", pid, "battler", "?") + " max_level=" + pc.D("pets", pid, "max_level", -1));
                    pf.Size = new Size(pf.Width, 640);
                    shot(pf, "pets_window.png");
                    pf.TestScrollBottom();
                    shot(pf, "pets_window_bottom.png");
                    ctl.ShowPetGrowth(pid);
                    g.Location = new Point(-3000, -3000);
                    g.TestSet(0, 1, "80"); g.TestSet(0, 2, "15");
                    log.AppendLine("pet growth KP 80/15: avg=" + g.TestAvg(0) + " saved=" + pc.D("pets", pid, "hp_p1", -1) + "/" + pc.D("pets", pid, "hp_p2", -1));
                    shot(g, "growth_pets.png");
                    p.SaveConfig();
                    var c3 = AttrConfig.Load(p.DataDir);
                    log.AppendLine("reloaded: pet name=" + c3.S("pets", pid, "name", "?") + " hp_p1=" + c3.D("pets", pid, "hp_p1", -1) + " learnings=" + c3.S("pets", pid, "learnings", "?") + " growth_per_actor=" + c3.GrowthPerActor);

                    // Event helper: a stand-in "Script" dialog with a multi-line box
                    var fake = new Form { Text = "Script", StartPosition = FormStartPosition.Manual, Location = new Point(200, 200), Size = new Size(420, 300), ShowInTaskbar = false };
                    var box = new TextBox { Multiline = true, Location = new Point(10, 10), Size = new Size(380, 200), Text = "$game_switches[1] = true" };
                    fake.Controls.Add(box);
                    fake.Show();
                    Application.DoEvents();
                    IntPtr fedit;
                    IntPtr fd = Win32.FindScriptDialog(new[] { Process.GetCurrentProcess().Id }, null, out fedit);
                    log.AppendLine("script dialog found=" + (fd == fake.Handle) + " box found=" + (fedit == box.Handle));
                    var helper = new EventHelperForm(ctl);
                    helper.DockTo(fd, fedit);
                    Application.DoEvents();
                    log.AppendLine("helper docked right of the dialog: " + (helper.Left >= fake.Right - 16) + " visible=" + helper.Visible + " line=" + helper.Line());
                    helper.TestChoose(true, 5, false);
                    helper.DoInsert();
                    helper.TestChoose(false, 1, true);
                    helper.DoInsert();
                    log.AppendLine("script box now: " + box.Text.Replace("\r\n", " | ") + "   status: " + helper.StatusText);
                    shot(helper, "event_helper.png");
                    fake.Close();
                    fd = Win32.FindScriptDialog(new[] { Process.GetCurrentProcess().Id }, null, out fedit);
                    log.AppendLine("after closing: dialog found=" + (fd != IntPtr.Zero));
                }
            }
            catch (Exception ex) { log.AppendLine("ERROR " + ex); }
            File.WriteAllText(Path.Combine(outDir, "selftest.txt"), log.ToString());
            return 0;
        }

        class SnapshotController : Controller
        {
            public PanelForm Panel;
            public SnapshotController(Project p) : base(new string[0])
            {
                Project = p;
                Panel = (PanelForm)typeof(Controller).GetField("panel", System.Reflection.BindingFlags.NonPublic | System.Reflection.BindingFlags.Instance).GetValue(this);
            }
        }
    }
}
