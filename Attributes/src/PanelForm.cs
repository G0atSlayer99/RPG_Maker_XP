using System;
using System.Collections.Generic;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Globalization;
using System.Windows.Forms;

namespace XpAttributes
{
    public enum PanelMode { None, Actors, Enemies, Weapons, Armors, States, Skills, Settings, NoProject }

    /// <summary>Grid preview of a skill's area of effect (center tile marked).</summary>
    public class AreaPreview : Control
    {
        public int Radius = 1;
        public int Shape;          // 0 square, 1 diamond, 2 cross
        public bool Active = true;

        public AreaPreview()
        {
            DoubleBuffered = true;
            SetStyle(ControlStyles.ResizeRedraw, true);
        }

        public static bool Inside(int dx, int dy, int r, int shape)
        {
            dx = Math.Abs(dx);
            dy = Math.Abs(dy);
            if (shape == 1) return dx + dy <= r;
            if (shape == 2) return (dx == 0 || dy == 0) && dx + dy <= r;
            return Math.Max(dx, dy) <= r;
        }

        public static int Count(int r, int shape)
        {
            int n = 0;
            for (int x = -r; x <= r; x++)
                for (int y = -r; y <= r; y++)
                    if (Inside(x, y, r, shape)) n++;
            return n;
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            var g = e.Graphics;
            g.Clear(Color.FromArgb(70, 110, 60));
            int cells = Math.Max(2 * Radius + 3, 5);
            int cell = Math.Max(3, Math.Min(Width, Height) / cells);
            int ox = (Width - cell * cells) / 2, oy = (Height - cell * cells) / 2;
            int c = cells / 2;
            using (var area = new SolidBrush(Active ? Color.FromArgb(255, 170, 40) : Color.FromArgb(150, 150, 150)))
            using (var center = new SolidBrush(Active ? Color.FromArgb(220, 60, 30) : Color.FromArgb(110, 110, 110)))
            using (var grid = new Pen(Color.FromArgb(60, 0, 0, 0)))
            {
                for (int x = 0; x < cells; x++)
                    for (int y = 0; y < cells; y++)
                    {
                        var r = new Rectangle(ox + x * cell, oy + y * cell, cell, cell);
                        if (x == c && y == c) g.FillRectangle(center, r);
                        else if (Inside(x - c, y - c, Radius, Shape)) g.FillRectangle(area, r);
                        g.DrawRectangle(grid, r);
                    }
            }
        }
    }

    public class PanelForm : Form
    {
        readonly Controller ctl;
        readonly Label lblTitle, lblKind, lblFooter;
        readonly LinkLabel lnkScript;
        readonly Panel content;
        readonly Dictionary<PanelMode, Panel> pages = new Dictionary<PanelMode, Panel>();

        // Actor page
        TextBox aName;
        ComboBox aClass;
        NumericUpDown aLevel, aMaxLevel, aExp;
        Label aExpHint, aDefault;
        readonly List<StatRow> aStats = new List<StatRow>();
        // Enemy page
        NumericUpDown eLevel, eMaxLevel, eSize;
        Button eAutoFill;
        int eShownId = -1;
        Label eDefault;
        readonly List<StatRow> eStats = new List<StatRow>();
        // Weapon / armor / state page
        GroupBox bGroup;
        NumericUpDown bRate, bDmg;
        Label bHelp;
        // Skill page
        CheckBox sCan, sRangeCustom, sFriendly;
        NumericUpDown sRate, sDmg, sRangeMin, sRangeMax, sRadius;
        ComboBox sTargeting, sShape;
        Label sAreaHint, sAreaSize;
        AreaPreview sPreview;
        // Settings page
        NumericUpDown dARate, dARateGrowth, dADmg, dADmgGrowth, dERate, dEDmg, maxDmg;
        CheckBox showStatus, allPets;
        TextBox rateName, dmgName;
        Label scriptState;

        PanelMode mode = PanelMode.None;
        int entryId;
        bool loading;
        public bool Docked;

        public PanelMode Mode { get { return mode; } }

        public const string AppTitle = "Attributes";

        public PanelForm(Controller controller)
        {
            ctl = controller;
            Text = AppTitle;
            Font = new Font("Segoe UI", 9f);
            FormBorderStyle = FormBorderStyle.FixedToolWindow;
            ShowInTaskbar = false;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            ClientSize = new Size(316, 600);
            BackColor = SystemColors.Control;

            lblTitle = new Label { Location = new Point(8, 6), Size = new Size(296, 22), Font = new Font("Segoe UI", 11f, FontStyle.Bold), AutoEllipsis = true, Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right };
            lblKind = new Label { Location = new Point(9, 28), Size = new Size(296, 18), ForeColor = Color.DimGray, Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right };
            content = new Panel { Location = new Point(0, 50), Size = new Size(316, 490), Anchor = AnchorStyles.Top | AnchorStyles.Left | AnchorStyles.Right | AnchorStyles.Bottom, AutoScroll = true };
            lnkScript = new LinkLabel { Location = new Point(8, 544), Size = new Size(300, 34), Anchor = AnchorStyles.Left | AnchorStyles.Right | AnchorStyles.Bottom, LinkColor = Color.FromArgb(180, 60, 0), Visible = false };
            lnkScript.LinkClicked += (s, e) => ctl.InstallScript();
            lblFooter = new Label { Location = new Point(8, 580), Size = new Size(300, 18), Anchor = AnchorStyles.Left | AnchorStyles.Right | AnchorStyles.Bottom, ForeColor = Color.DimGray, AutoEllipsis = true };
            var pets = new Button { Text = "Pets…", Location = new Point(244, 26), Size = new Size(64, 22), Anchor = AnchorStyles.Top | AnchorStyles.Right };
            pets.Click += (s, e) => ctl.ShowPets();
            Controls.AddRange(new Control[] { lblTitle, lblKind, content, lnkScript, lblFooter, pets });
            pets.BringToFront();

            BuildActorPage();
            BuildEnemyPage();
            BuildBonusPage();
            BuildSkillPage();
            BuildSettingsPage();
            BuildNoProjectPage();
        }

        protected override bool ShowWithoutActivation { get { return true; } }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (e.CloseReason == CloseReason.UserClosing && !ctl.Quitting)
            {
                e.Cancel = true;
                Flush();
                Hide();
                ctl.PanelClosedByUser();
                return;
            }
            base.OnFormClosing(e);
        }

        // ------------------------------------------------------------------ helpers

        public static string Pct(double v)
        {
            return Math.Round(v, 2).ToString("0.##", CultureInfo.CurrentCulture) + " %";
        }

        static void SetNum(NumericUpDown n, double v)
        {
            decimal d = (decimal)Math.Round(v, n.DecimalPlaces);
            if (d < n.Minimum) d = n.Minimum;
            if (d > n.Maximum) d = n.Maximum;
            n.Value = d;
        }

        static double V(NumericUpDown n) { return (double)n.Value; }

        NumericUpDown Row(Control parent, string label, int y, decimal min, decimal max, int decimals, string suffix, int labelWidth, EventHandler changed)
        {
            parent.Controls.Add(new Label { Text = label, Location = new Point(10, y + 3), Size = new Size(labelWidth, 18) });
            var n = new NumericUpDown
            {
                Location = new Point(10 + labelWidth, y),
                Width = 76,
                Minimum = min,
                Maximum = max,
                DecimalPlaces = decimals,
                Increment = decimals > 0 ? 0.1m : 1m,
                TextAlign = HorizontalAlignment.Right
            };
            n.ValueChanged += changed;
            parent.Controls.Add(n);
            parent.Controls.Add(new Label { Text = suffix, Location = new Point(10 + labelWidth + 80, y + 3), AutoSize = true, ForeColor = Color.DimGray });
            return n;
        }

        Panel NewPage(PanelMode m, int height)
        {
            var p = new Panel { Location = new Point(0, 0), Size = new Size(300, height), Visible = false };
            content.Controls.Add(p);
            pages[m] = p;
            return p;
        }

        static Label Help(Control parent, string text, int y, int height)
        {
            var l = new Label { Text = text, Location = new Point(10, y), Size = new Size(280, height), ForeColor = Color.DimGray };
            parent.Controls.Add(l);
            return l;
        }

        // ------------------------------------------------------------------ pages

        // ------------------------------------------------------------------ actor attributes

        /// <summary>One attribute of the Actors page: a value at level 1 and a value at the max level.</summary>
        public class StatDef
        {
            public string Key, Title, Desc, Hint;
            public int Min, Max;
            public int Param;      // Database parameter used for the defaults (-1 = none)
            public int Default;    // default when there is no Database parameter
            public StatDef(string key, string title, string desc, int min, int max, int param, int def, string hint)
            {
                Key = key; Title = title; Desc = desc; Min = min; Max = max; Param = param; Default = def; Hint = hint;
            }
        }

        class StatRow
        {
            public StatDef Def;
            public NumericUpDown Lv1, Max;
            public Label CurLabel, MaxLabel;
        }

        class ClassItem
        {
            public int Id;
            public string Text;
            public override string ToString() { return Text; }
        }

        // Keys are stored in Data/Attributes.rxdata as "<key>" (level 1) and "<key>_max" (max level).
        public static readonly StatDef[] ActorStats =
        {
            new StatDef("hp", "HP", "health points, 1 – 10000", 1, 10000, 0, 0, "Health points of the character."),
            new StatDef("sp", "SP", "skill points, 1 – 1000", 1, 1000, 1, 0, "Used for special skills like healing or magic."),
            new StatDef("str", "Str", "strength, 1 – 100", 1, 100, 2, 0, "Attack damage = Str − target's Def."),
            new StatDef("mg", "Mg", "magic, 1 – 100", 1, 100, 5, 0, "Magic damage = Mg − target's Res (skills keep the Database formula for now)."),
            new StatDef("crit_rate", "Crtr", "crit rate, 0 – 100 %", 0, 100, -1, 5, "Crit chance = CrtR + Luck (%)."),
            new StatDef("crit_damage", "CrtD", "crit damage, 100 % = ×2", 0, 10000, -1, 100, "A crit multiplies the damage: 100 % = ×2."),
            new StatDef("spd", "Spd", "speed, 1 – 100", 1, 100, 4, 0, "Highest Spd acts first; a tie goes to the higher Luck."),
            new StatDef("luck", "Luck", "1 – 100", 1, 100, 3, 0, "Each point: +1 % crit, +1 % hit, +1 % evasion."),
            new StatDef("def", "Def", "defense, 0 – 100", 0, 100, -1, 4, "Physical damage taken = attacker's Str − Def."),
            new StatDef("res", "Res", "resistance, 0 – 100", 0, 100, -1, 2, "Magic damage taken = attacker's Mg − Res."),
            new StatDef("move", "Move", "squares, 1 – 25", 1, 25, -1, 5, "Squares the character can move on the board."),
        };

        public const int MaxActorLevel = 100;
        public const int DefaultExpPerLevel = 100;

        /// <summary>A whole-number field with its label above it.</summary>
        NumericUpDown Field(Control parent, string label, int x, int y, int width, int min, int max, EventHandler changed, out Label caption)
        {
            caption = new Label { Text = label, Location = new Point(x, y), Size = new Size(width, 16), ForeColor = Color.FromArgb(85, 85, 85) };
            parent.Controls.Add(caption);
            var n = new NumericUpDown
            {
                Location = new Point(x, y + 17),
                Width = width,
                Minimum = min,
                Maximum = max,
                DecimalPlaces = 0,
                Increment = 1,
                TextAlign = HorizontalAlignment.Right
            };
            n.ValueChanged += changed;
            parent.Controls.Add(n);
            return n;
        }

        void BuildActorPage()
        {
            const int gw = 284;
            int y = 0;
            Label cap;
            var p = NewPage(PanelMode.Actors, 100);

            // Character
            var gc = new GroupBox { Text = "Character", Location = new Point(8, y), Size = new Size(gw, 136) };
            gc.Controls.Add(new Label { Text = "Name", Location = new Point(10, 20), Size = new Size(260, 16), ForeColor = Color.FromArgb(85, 85, 85) });
            aName = new TextBox { Location = new Point(10, 37), Width = 264 };
            aName.TextChanged += (s, e) => OnActorEdited(s);
            gc.Controls.Add(aName);
            gc.Controls.Add(new Label { Text = "Class", Location = new Point(10, 64), Size = new Size(260, 16), ForeColor = Color.FromArgb(85, 85, 85) });
            aClass = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Location = new Point(10, 81), Width = 264 };
            aClass.SelectedIndexChanged += (s, e) => OnActorEdited(s);
            gc.Controls.Add(aClass);
            gc.Controls.Add(new Label { Text = "Lists every class from the Classes tab.", Location = new Point(10, 110), Size = new Size(264, 18), ForeColor = Color.DimGray });
            p.Controls.Add(gc);
            y += gc.Height + 8;

            // Level
            EventHandler ch = (s, e) => OnActorEdited(s);
            var gl = new GroupBox { Text = "LV  (level, max. " + MaxActorLevel + ")", Location = new Point(8, y), Size = new Size(gw, 86) };
            aLevel = Field(gl, "Level", 10, 20, 82, 1, MaxActorLevel, ch, out cap);
            aMaxLevel = Field(gl, "Max level", 101, 20, 82, 1, MaxActorLevel, ch, out cap);
            aExp = Field(gl, "EXP / level-up", 192, 20, 82, 1, 100000, ch, out cap);
            aExpHint = new Label { Location = new Point(10, 62), Size = new Size(264, 18), ForeColor = Color.DimGray };
            gl.Controls.Add(aExpHint);
            p.Controls.Add(gl);
            y += gl.Height + 8;

            // Attributes
            foreach (var d in ActorStats)
            {
                var g = new GroupBox { Text = d.Title + "  (" + d.Desc + ")", Location = new Point(8, y), Size = new Size(gw, 98) };
                var row = new StatRow { Def = d };
                row.Lv1 = Field(g, "Level 1", 10, 20, 127, d.Min, d.Max, ch, out cap);
                row.Max = Field(g, "Max level", 147, 20, 127, d.Min, d.Max, ch, out row.MaxLabel);
                g.Controls.Add(new Label { Text = d.Hint, Location = new Point(10, 62), Size = new Size(264, 32), ForeColor = Color.DimGray });
                p.Controls.Add(g);
                aStats.Add(row);
                y += g.Height + 8;
            }

            // Footer
            var reset = new Button { Text = "Reset to defaults", Location = new Point(8, y + 2), Size = new Size(130, 25) };
            reset.Click += (s, e) => ResetActor();
            aDefault = new Label { Location = new Point(146, y + 2), Size = new Size(146, 34), ForeColor = Color.DimGray };
            p.Controls.AddRange(new Control[] { reset, aDefault });
            p.Height = y + 40;
        }

        /// <summary>EXP and Gold: one value per level, like the stats.</summary>
        public static readonly StatDef[] EnemyRewards =
        {
            new StatDef("exp", "EXP", "experience, 0 – 999999", 0, 999999, -1, 0, "When defeated: EXP to every living squad member."),
            new StatDef("gold", "Gold", "0 – 9999999", 0, 9999999, -1, 0, "When defeated: Gold once for the whole unit."),
        };

        void BuildEnemyPage()
        {
            const int gw = 284;
            int y = 0;
            Label cap;
            var p = NewPage(PanelMode.Enemies, 100);
            EventHandler ch = (s, e) => OnEnemyEdited(s);

            // Level shown / max level
            var gl = new GroupBox { Text = "LV  (level, max. " + MaxActorLevel + ")", Location = new Point(8, y), Size = new Size(gw, 128) };
            eLevel = Field(gl, "Level shown", 10, 20, 127, 1, MaxActorLevel, (s, e) => OnEnemyLevelShown(), out cap);
            eMaxLevel = Field(gl, "Max level", 147, 20, 127, 1, MaxActorLevel, ch, out cap);
            gl.Controls.Add(new Label
            {
                Text = "Pick a level to see and change its values; each level keeps its own. The max level column is the same for every level. On the map: <Enemy 1 Lv5> = Troop 1 at level 5.",
                Location = new Point(10, 62), Size = new Size(264, 62), ForeColor = Color.DimGray
            });
            p.Controls.Add(gl);
            y += gl.Height + 8;

            // EXP, Gold and the attributes: value at the shown level | value at the max level
            var defs = new List<StatDef>(EnemyRewards);
            defs.AddRange(ActorStats);
            foreach (var d in defs)
            {
                var g = new GroupBox { Text = d.Title + "  (" + d.Desc + ")", Location = new Point(8, y), Size = new Size(gw, 98) };
                var row = new StatRow { Def = d };
                row.Lv1 = Field(g, "Level 1", 10, 20, 127, d.Min, d.Max, ch, out row.CurLabel);
                row.Max = Field(g, "Max level", 147, 20, 127, d.Min, d.Max, ch, out row.MaxLabel);
                g.Controls.Add(new Label { Text = d.Hint, Location = new Point(10, 62), Size = new Size(264, 32), ForeColor = Color.DimGray });
                p.Controls.Add(g);
                eStats.Add(row);
                y += g.Height + 8;
                if (d.Key == "gold")
                {
                    // Size: one value for all levels
                    var gs = new GroupBox { Text = "Size  (tiles on the map)", Location = new Point(8, y), Size = new Size(gw, 82) };
                    eSize = Field(gs, "Size", 10, 20, 82, 1, 3, ch, out cap);
                    gs.Controls.Add(new Label { Text = "1 = 1×1, 2 = 2×2, 3 = 3×3. Same for every level.", Location = new Point(101, 24), Size = new Size(176, 50), ForeColor = Color.DimGray });
                    p.Controls.Add(gs);
                    y += gs.Height + 8;
                }
            }

            eAutoFill = new Button { Location = new Point(8, y + 2), Size = new Size(gw, 28) };
            eAutoFill.Click += (s, e) => AutoFillEnemy();
            p.Controls.Add(eAutoFill);
            y += 36;

            var reset = new Button { Text = "Reset to defaults", Location = new Point(8, y + 2), Size = new Size(130, 25) };
            reset.Click += (s, e) => ResetEnemy();
            eDefault = new Label { Location = new Point(146, y + 2), Size = new Size(146, 34), ForeColor = Color.DimGray };
            p.Controls.AddRange(new Control[] { reset, eDefault });
            p.Height = y + 40;
        }

        /// <summary>
        /// Starting values of an enemy that wasn't edited yet: stats from the Database (MaxHP, MaxSP, STR, INT,
        /// AGI, DEX, PDEF, MDEF) for every level, crit from the System tab defaults, Move 5, EXP / Gold from the
        /// Database, Size 1, Max level 1.
        /// </summary>
        public static Dictionary<string, int> EnemyDefaults(AttrConfig c, DbEntry e)
        {
            var d = new Dictionary<string, int>();
            var db = new Dictionary<string, string> { { "hp", "maxhp" }, { "sp", "maxsp" }, { "str", "str" }, { "mg", "int" },
                { "spd", "agi" }, { "luck", "dex" }, { "def", "pdef" }, { "res", "mdef" } };
            foreach (var s in ActorStats)
            {
                double v = s.Default;
                string k;
                if (db.TryGetValue(s.Key, out k) && e != null) v = e.Field(k, s.Default);
                else if (s.Key == "crit_rate") v = c.Has("enemies", e != null ? e.Id : 0, "crit_rate") ? c.D("enemies", e.Id, "crit_rate", 5) : c.EnemyDefault[0];
                else if (s.Key == "crit_damage") v = c.Has("enemies", e != null ? e.Id : 0, "crit_damage") ? c.D("enemies", e.Id, "crit_damage", 100) : c.EnemyDefault[1];
                int a = Clamp(v, s.Min, s.Max);
                d[s.Key] = a;
                d[s.Key + "_max"] = a;
            }
            d["max_level"] = 1;
            d["exp"] = d["exp_max"] = e != null ? Math.Max(0, e.Field("exp", 0)) : 0;
            d["gold"] = d["gold_max"] = e != null ? Math.Max(0, e.Field("gold", 0)) : 0;
            d["size"] = 1;
            return d;
        }

        /// <summary>Even growth from v1 (level 1) to top (max level ml), rounded – same as Attributes.even_value in the game.</summary>
        public static int EvenValue(int v1, int top, int lv, int ml)
        {
            if (ml <= 1) return v1;
            long d = (long)(top - v1) * (lv - 1);
            long n = ml - 1;
            long q = (Math.Abs(d) * 2 + n) / (2 * n);
            return (int)(v1 + (d < 0 ? -q : q));
        }

        /// <summary>Config key of a value at a level: "hp" (level 1), "hp_max" (max level), "hp_lv5" (in between).</summary>
        public static string EnemyKey(string key, int lv, int ml)
        {
            if (lv <= 1) return key;
            if (lv >= ml) return key + "_max";
            return key + "_lv" + lv;
        }

        /// <summary>Value of an enemy stat / EXP / Gold at a level (the level's own value, otherwise even growth).</summary>
        static double EnemyValue(AttrConfig c, int id, Dictionary<string, int> d, string key, int lv, int ml)
        {
            const string sec = "enemies";
            bool edited = c.Has(sec, id, "hp");
            double v1 = edited ? c.D(sec, id, key, d[key]) : d[key];
            double top = edited ? c.D(sec, id, key + "_max", v1) : d[key + "_max"];
            if (ml <= 1 || lv <= 1) return v1;
            if (lv >= ml) return top;
            if (edited && c.Has(sec, id, key + "_lv" + lv)) return c.D(sec, id, key + "_lv" + lv, v1);
            return EvenValue((int)v1, (int)top, lv, ml);
        }

        void LoadEnemy(Project p)
        {
            var c = p.Config;
            const string sec = "enemies";
            var d = EnemyDefaults(c, p.Find(sec, entryId));
            bool edited = c.Has(sec, entryId, "hp");
            int ml = Math.Max(1, Math.Min(MaxActorLevel, (int)c.D(sec, entryId, "max_level", d["max_level"])));
            SetNum(eMaxLevel, ml);
            eLevel.Maximum = ml;
            if (eShownId != entryId) { eShownId = entryId; eLevel.Value = 1; }   // every enemy opens at level 1
            int lv = (int)eLevel.Value;
            SetNum(eSize, c.D(sec, entryId, "size", d["size"]));
            foreach (var r in eStats)
            {
                string k = r.Def.Key;
                double top = edited ? c.D(sec, entryId, k + "_max", c.D(sec, entryId, k, d[k])) : d[k + "_max"];
                SetNum(r.Max, top);
                SetNum(r.Lv1, EnemyValue(c, entryId, d, k, lv, ml));
            }
            eDefault.Text = edited ? "Edited." : "Not edited yet – uses the Database values.";
            UpdateEnemyLabels();
        }

        void UpdateEnemyLabels()
        {
            int ml = (int)eMaxLevel.Value, lv = (int)eLevel.Value;
            string cur = lv <= 1 ? "Level 1" : (lv >= ml ? "Level " + lv + " (= max level)" : "Level " + lv);
            string max = "Max level (Lv " + ml + ")";
            foreach (var r in eStats) { r.CurLabel.Text = cur; r.MaxLabel.Text = max; }
            eAutoFill.Enabled = ml >= 3;
            eAutoFill.Text = ml >= 3 ? "Auto fill Lv 2 – " + (ml - 1) + " evenly (Lv 1 → Lv " + ml + ")…" : "Auto fill (needs a max level of 3 or more)";
        }

        /// <summary>The shown level changed: show that level's values (nothing is saved).</summary>
        void OnEnemyLevelShown()
        {
            if (loading || mode != PanelMode.Enemies) return;
            LoadValues();
        }

        /// <summary>First edit of an enemy: store all its starting values, so only the changed value differs.</summary>
        void EnsureEnemy(Project p)
        {
            var c = p.Config;
            if (c.Has("enemies", entryId, "hp")) return;
            foreach (var kv in EnemyDefaults(c, p.Find("enemies", entryId))) c.Set("enemies", entryId, kv.Key, kv.Value);
        }

        void OnEnemyEdited(object sender)
        {
            if (loading) return;
            var p = ctl.Project;
            if (p == null || mode != PanelMode.Enemies) return;
            var c = p.Config;
            const string sec = "enemies";
            EnsureEnemy(p);
            int ml = (int)eMaxLevel.Value, lv = (int)eLevel.Value;
            if (sender == eMaxLevel) c.Set(sec, entryId, "max_level", V(eMaxLevel));
            else if (sender == eSize) c.Set(sec, entryId, "size", V(eSize));
            else
                foreach (var r in eStats)
                {
                    if (sender == r.Max) c.Set(sec, entryId, r.Def.Key + "_max", V(r.Max));
                    else if (sender == r.Lv1) c.Set(sec, entryId, EnemyKey(r.Def.Key, lv, ml), V(r.Lv1));
                }
            eDefault.Text = "Edited.";
            ctl.ScheduleSave();
            LoadValues();   // level range, labels, shown level = max level shares the max value
        }

        void AutoFillEnemy()
        {
            int ml = (int)eMaxLevel.Value;
            if (ml < 3 || ctl.Project == null) return;
            var answer = MessageBox.Show(this,
                "Fill every stat, EXP and Gold for Lv 2 – Lv " + (ml - 1) + " evenly between the Lv 1 and the Lv " + ml + " (max level) values?\n\n" +
                "Values you set for these levels are replaced. Lv 1 and the max level values stay as they are.",
                "Auto fill levels", MessageBoxButtons.YesNo, MessageBoxIcon.Question, MessageBoxDefaultButton.Button2);
            if (answer != DialogResult.Yes) return;
            DoAutoFillEnemy();
        }

        /// <summary>Writes the even value of every level between 1 and the max level (no question).</summary>
        public void DoAutoFillEnemy()
        {
            var p = ctl.Project;
            if (p == null) return;
            var c = p.Config;
            const string sec = "enemies";
            EnsureEnemy(p);
            int ml = (int)eMaxLevel.Value;
            foreach (var r in eStats)
            {
                string k = r.Def.Key;
                int v1 = (int)c.D(sec, entryId, k, 0);
                int top = (int)c.D(sec, entryId, k + "_max", v1);
                for (int lv = 2; lv < ml; lv++) c.Set(sec, entryId, k + "_lv" + lv, EvenValue(v1, top, lv, ml));
            }
            eDefault.Text = "Edited.";
            ctl.ScheduleSave();
            LoadValues();
        }

        void ResetEnemy()
        {
            var p = ctl.Project;
            if (p == null) return;
            p.Config.Clear("enemies", entryId);
            eShownId = -1;
            LoadValues();
            ctl.ScheduleSave();
        }

        /// <summary>Self-test: sets one enemy stat and the level / reward fields like a user would (at level 1).</summary>
        public void TestSetEnemy(string key, int lv1, int top, int maxLevel, int exp, int gold, int size)
        {
            eMaxLevel.Value = maxLevel; eSize.Value = size;
            eLevel.Value = 1;
            foreach (var r in eStats)
            {
                if (r.Def.Key == "exp") r.Lv1.Value = exp;
                if (r.Def.Key == "gold") r.Lv1.Value = gold;
                if (r.Def.Key == key) { r.Max.Value = top; r.Lv1.Value = lv1; }
            }
        }

        /// <summary>Self-test: shows a level and (if value >= 0) types a value for one stat at that level; returns the shown value.</summary>
        public decimal TestEnemyLevel(int lv, string key, int value)
        {
            eLevel.Value = lv;
            foreach (var r in eStats)
                if (r.Def.Key == key)
                {
                    if (value >= 0) r.Lv1.Value = value;
                    return r.Lv1.Value;
                }
            return -1;
        }

        void BuildBonusPage()
        {
            var p = NewPage(PanelMode.Weapons, 160);
            pages[PanelMode.Armors] = p;
            pages[PanelMode.States] = p;
            EventHandler ch = (s, e) => OnEntryEdited();
            bGroup = new GroupBox { Text = "Critical hits", Location = new Point(8, 0), Size = new Size(284, 84) };
            bRate = Row(bGroup, "Crit Rate", 22, -100, 100, 1, "%", 100, ch);
            bDmg = Row(bGroup, "Crit Damage", 50, -10000, 10000, 1, "%", 100, ch);
            p.Controls.Add(bGroup);
            bHelp = Help(p, "", 92, 60);
        }

        void BuildSkillPage()
        {
            var p = NewPage(PanelMode.Skills, 560);
            EventHandler ch = (s, e) => OnEntryEdited();

            // Critical hits
            var g1 = new GroupBox { Text = "Critical hits", Location = new Point(8, 0), Size = new Size(284, 110) };
            sCan = new CheckBox { Text = "This skill can land critical hits", Location = new Point(10, 20), Size = new Size(260, 22) };
            sCan.CheckedChanged += ch;
            g1.Controls.Add(sCan);
            sRate = Row(g1, "Extra Crit Rate", 48, -100, 100, 1, "%", 110, ch);
            sDmg = Row(g1, "Extra Crit Dmg", 76, -10000, 10000, 1, "%", 110, ch);

            // Range
            var g2 = new GroupBox { Text = "Range  (FE Tactics, in tiles)", Location = new Point(8, 116), Size = new Size(284, 104) };
            sRangeCustom = new CheckBox { Text = "Custom range", Location = new Point(10, 20), Size = new Size(260, 22) };
            sRangeCustom.CheckedChanged += ch;
            g2.Controls.Add(sRangeCustom);
            sRangeMin = Row(g2, "Min", 46, 0, 99, 0, "0 = can target own tile", 40, ch);
            sRangeMax = Row(g2, "Max", 72, 0, 99, 0, "tiles", 40, ch);

            // Area of effect
            var g3 = new GroupBox { Text = "Targeting  (FE Tactics)", Location = new Point(8, 226), Size = new Size(284, 290) };
            sTargeting = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Location = new Point(10, 20), Width = 264 };
            sTargeting.Items.AddRange(new object[] { "Default (from the skill's scope)", "Single target", "Area of effect" });
            sTargeting.SelectedIndexChanged += ch;
            g3.Controls.Add(sTargeting);
            sAreaHint = new Label { Location = new Point(10, 48), Size = new Size(264, 32), ForeColor = Color.DimGray };
            g3.Controls.Add(sAreaHint);
            sRadius = Row(g3, "Radius", 84, 0, 10, 0, "", 60, ch);
            sAreaSize = new Label { Location = new Point(150, 87), Size = new Size(124, 18), ForeColor = Color.DimGray };
            g3.Controls.Add(sAreaSize);
            g3.Controls.Add(new Label { Text = "Shape", Location = new Point(10, 115), Size = new Size(60, 18) });
            sShape = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Location = new Point(70, 112), Width = 100 };
            sShape.Items.AddRange(new object[] { "Square", "Diamond", "Cross" });
            sShape.SelectedIndexChanged += ch;
            g3.Controls.Add(sShape);
            sFriendly = new CheckBox { Text = "Friendly fire (hits everyone in the area)", Location = new Point(10, 140), Size = new Size(264, 22) };
            sFriendly.CheckedChanged += ch;
            g3.Controls.Add(sFriendly);
            sPreview = new AreaPreview { Location = new Point(10, 168), Size = new Size(110, 110) };
            g3.Controls.Add(sPreview);
            g3.Controls.Add(new Label
            {
                Text = "The player aims the center with a free cursor within the skill's range. Every unit standing in the area is hit.",
                Location = new Point(128, 168), Size = new Size(148, 110), ForeColor = Color.DimGray
            });

            p.Controls.AddRange(new Control[] { g1, g2, g3 });
            Help(p, "Range and targeting are used by the FE Tactics map battles. Critical hits work in every battle.", 522, 36);
        }

        void BuildSettingsPage()
        {
            var p = NewPage(PanelMode.Settings, 510);
            EventHandler ch = (s, e) => OnSettingsEdited();

            var g1 = new GroupBox { Text = "Crit defaults for actors not edited yet", Location = new Point(8, 0), Size = new Size(284, 130) };
            dARate = Row(g1, "Crit Rate Lv 1", 22, 0, 100, 1, "%", 110, ch);
            dARateGrowth = Row(g1, "  per level", 48, -100, 100, 2, "%", 110, ch);
            dADmg = Row(g1, "Crit Damage Lv 1", 74, 0, 10000, 1, "%", 110, ch);
            dADmgGrowth = Row(g1, "  per level", 100, -1000, 1000, 2, "%", 110, ch);

            var g2 = new GroupBox { Text = "Crit defaults for enemies not edited yet", Location = new Point(8, 136), Size = new Size(284, 78) };
            dERate = Row(g2, "Crit Rate", 22, 0, 100, 1, "%", 110, ch);
            dEDmg = Row(g2, "Crit Damage", 48, 0, 10000, 1, "%", 110, ch);

            var g3 = new GroupBox { Text = "Limit", Location = new Point(8, 220), Size = new Size(284, 52) };
            maxDmg = Row(g3, "Max Crit Damage", 20, 0, 100000, 0, "%  (0 = none)", 110, ch);

            var g4 = new GroupBox { Text = "Status screen (in-game menu)", Location = new Point(8, 278), Size = new Size(284, 100) };
            showStatus = new CheckBox { Text = "Show Crit Rate / Crit Damage", Location = new Point(10, 20), Size = new Size(260, 22) };
            showStatus.CheckedChanged += ch;
            g4.Controls.Add(showStatus);
            g4.Controls.Add(new Label { Text = "Rate label", Location = new Point(10, 49), Size = new Size(100, 18) });
            rateName = new TextBox { Location = new Point(120, 46), Width = 150 };
            rateName.TextChanged += ch;
            g4.Controls.Add(rateName);
            g4.Controls.Add(new Label { Text = "Damage label", Location = new Point(10, 75), Size = new Size(100, 18) });
            dmgName = new TextBox { Location = new Point(120, 72), Width = 150 };
            dmgName.TextChanged += ch;
            g4.Controls.Add(dmgName);

            var g6 = new GroupBox { Text = "Begleiter (pets)", Location = new Point(8, 450), Size = new Size(284, 52) };
            allPets = new CheckBox { Text = "All Begleiter available (test)", Location = new Point(10, 20), Size = new Size(260, 22) };
            allPets.CheckedChanged += ch;
            g6.Controls.Add(allPets);

            var g5 = new GroupBox { Text = "Game script", Location = new Point(8, 384), Size = new Size(284, 60) };
            scriptState = new Label { Location = new Point(10, 18), Size = new Size(150, 36) };
            var install = new Button { Text = "Install / Update", Location = new Point(166, 15), Size = new Size(110, 24) };
            install.Click += (s, e) => ctl.InstallScript();
            var copy = new LinkLabel { Text = "Copy to clipboard", Location = new Point(166, 41), AutoSize = true };
            copy.LinkClicked += (s, e) => ctl.CopyScript();
            g5.Controls.AddRange(new Control[] { scriptState, install, copy });

            p.Controls.AddRange(new Control[] { g1, g2, g3, g4, g5, g6 });
        }

        void BuildNoProjectPage()
        {
            var p = NewPage(PanelMode.NoProject, 100);
            Help(p, "Couldn't tell which project RPG Maker XP has open.", 4, 36);
            var b = new Button { Text = "Choose project folder...", Location = new Point(8, 44), Size = new Size(170, 26) };
            b.Click += (s, e) => ctl.ChooseProject();
            p.Controls.Add(b);
        }

        // ------------------------------------------------------------------ state

        static string SectionOf(PanelMode m)
        {
            switch (m)
            {
                case PanelMode.Actors: return "actors";
                case PanelMode.Enemies: return "enemies";
                case PanelMode.Weapons: return "weapons";
                case PanelMode.Armors: return "armors";
                case PanelMode.States: return "states";
                case PanelMode.Skills: return "skills";
            }
            return null;
        }

        static string KindText(PanelMode m)
        {
            switch (m)
            {
                case PanelMode.Actors: return "Actor – attributes";
                case PanelMode.Enemies: return "Enemy – attributes";
                case PanelMode.Weapons: return "Weapon – attributes";
                case PanelMode.Armors: return "Armor – attributes";
                case PanelMode.States: return "State – attributes";
                case PanelMode.Skills: return "Skill – attributes";
                case PanelMode.Settings: return "Attributes – settings";
            }
            return "";
        }

        /// <summary>Commits values that are typed but not yet confirmed.</summary>
        public void Flush()
        {
            Panel p;
            if (mode == PanelMode.None || !pages.TryGetValue(mode, out p)) return;
            FlushIn(p);
        }

        static void FlushIn(Control c)
        {
            foreach (Control k in c.Controls)
            {
                var n = k as NumericUpDown;
                if (n != null) { var unused = n.Value; }
                else FlushIn(k);
            }
        }

        public void ShowEntry(PanelMode m, int id, string title, bool force)
        {
            if (!force && m == mode && id == entryId)
            {
                if (lblTitle.Text != title) lblTitle.Text = title;
                return;
            }
            Flush();
            mode = m;
            entryId = id;
            lblTitle.Text = title;
            lblKind.Text = KindText(m);
            foreach (var kv in pages) kv.Value.Visible = false;
            Panel page;
            if (pages.TryGetValue(m, out page)) page.Visible = true;
            content.AutoScrollPosition = new Point(0, 0);
            LoadValues();
        }

        public void SetFooter(string text) { lblFooter.Text = text; }

        public void SetScriptState(ScriptInstaller.State st)
        {
            string msg = null;
            switch (st)
            {
                case ScriptInstaller.State.Installed:
                    scriptState.Text = "Installed in this project.";
                    scriptState.ForeColor = Color.DarkGreen;
                    break;
                case ScriptInstaller.State.Outdated:
                    scriptState.Text = "Installed, but outdated.";
                    scriptState.ForeColor = Color.FromArgb(180, 60, 0);
                    msg = "The Attributes game script in this project is outdated. Click to update.";
                    break;
                case ScriptInstaller.State.NotInstalled:
                    scriptState.Text = "Not installed yet.";
                    scriptState.ForeColor = Color.FromArgb(180, 60, 0);
                    msg = "The Attributes game script isn't installed in this project yet, so these values do nothing in-game. Click to install.";
                    break;
                default:
                    scriptState.Text = "Unknown.";
                    scriptState.ForeColor = Color.DimGray;
                    break;
            }
            lnkScript.Text = msg ?? "";
            lnkScript.Visible = msg != null;
        }

        double ClampDamage(double v)
        {
            v = Math.Max(0, v);
            var p = ctl.Project;
            if (p != null && p.Config.MaxCritDamage > 0) v = Math.Min(v, p.Config.MaxCritDamage);
            return v;
        }

        static string ScopeName(int scope)
        {
            string[] names = { "None", "One Enemy", "All Enemies", "One Ally", "All Allies", "One Ally (HP 0)", "All Allies (HP 0)", "The User" };
            return scope >= 0 && scope < names.Length ? names[scope] : "?";
        }

        void LoadValues()
        {
            var p = ctl.Project;
            if (p == null) return;
            var c = p.Config;
            loading = true;
            try
            {
                string sec = SectionOf(mode);
                switch (mode)
                {
                    case PanelMode.Actors:
                        LoadActor(p);
                        break;
                    case PanelMode.Enemies:
                        LoadEnemy(p);
                        break;
                    case PanelMode.Weapons:
                    case PanelMode.Armors:
                    case PanelMode.States:
                        {
                            SetNum(bRate, c.D(sec, entryId, "crit_rate", 0));
                            SetNum(bDmg, c.D(sec, entryId, "crit_damage", 0));
                            bGroup.Text = mode == PanelMode.States ? "Critical hits – bonus while active" : "Critical hits – bonus while equipped";
                            bHelp.Text = mode == PanelMode.States
                                ? "Added to the Crit Rate / Crit Damage of anyone (actor or enemy) who has this state. Negative values lower them."
                                : "Added to the actor's Crit Rate / Crit Damage while equipped. Negative values lower them.";
                            break;
                        }
                    case PanelMode.Skills:
                        {
                            sCan.Checked = c.B(sec, entryId, "can_crit", false);
                            SetNum(sRate, c.D(sec, entryId, "crit_rate", 0));
                            SetNum(sDmg, c.D(sec, entryId, "crit_damage", 0));
                            sRangeCustom.Checked = c.B(sec, entryId, "range_custom", false);
                            SetNum(sRangeMin, c.D(sec, entryId, "range_min", 1));
                            SetNum(sRangeMax, c.D(sec, entryId, "range_max", 2));
                            if (!c.Has(sec, entryId, "aoe")) sTargeting.SelectedIndex = 0;
                            else sTargeting.SelectedIndex = c.B(sec, entryId, "aoe", false) ? 2 : 1;
                            SetNum(sRadius, c.D(sec, entryId, "aoe_radius", 1));
                            sShape.SelectedIndex = Math.Max(0, Math.Min(2, (int)c.D(sec, entryId, "aoe_shape", 0)));
                            sFriendly.Checked = c.B(sec, entryId, "friendly_fire", false);
                            UpdateSkillControls();
                            break;
                        }
                    case PanelMode.Settings:
                        {
                            SetNum(dARate, c.ActorDefault[0]); SetNum(dARateGrowth, c.ActorDefault[1]);
                            SetNum(dADmg, c.ActorDefault[2]); SetNum(dADmgGrowth, c.ActorDefault[3]);
                            SetNum(dERate, c.EnemyDefault[0]); SetNum(dEDmg, c.EnemyDefault[1]);
                            SetNum(maxDmg, c.MaxCritDamage);
                            showStatus.Checked = c.ShowInStatus;
                            allPets.Checked = c.AllPets;
                            rateName.Text = c.RateName;
                            dmgName.Text = c.DamageName;
                            break;
                        }
                }
            }
            finally { loading = false; }
        }

        static void ShowDefaultHint(Label l, bool isDefault)
        {
            l.Text = isDefault ? "Not edited yet – uses the defaults from the System tab." : "Edited.";
        }

        static int Clamp(double v, int min, int max)
        {
            return (int)Math.Max(min, Math.Min(max, Math.Round(v)));
        }

        /// <summary>
        /// Starting values of an actor that wasn't edited yet: name, class and levels from the Database,
        /// HP / SP / Str / Mg / Spd / Luck from the Database curves (MaxHP, MaxSP, STR, INT, AGI, DEX) at level 1
        /// and at the final level, crit values from the System tab defaults, the rest fixed.
        /// </summary>
        public static Dictionary<string, int> ActorDefaults(AttrConfig c, DbEntry e)
        {
            var d = new Dictionary<string, int>();
            int level = e != null ? e.InitialLevel : 1;
            int maxLevel = Clamp(e != null ? e.FinalLevel : 99, 1, MaxActorLevel);
            d["class_id"] = e != null ? e.ClassId : 1;
            d["max_level"] = maxLevel;
            d["level"] = Clamp(level, 1, maxLevel);
            d["exp_per_level"] = DefaultExpPerLevel;
            var cd = c.ActorDefault;   // crit rate Lv1, rate/level, damage Lv1, damage/level
            foreach (var s in ActorStats)
            {
                double lv1 = s.Default, top = s.Default;
                if (s.Param >= 0 && e != null && e.Param(s.Param, 1) >= 0)
                {
                    lv1 = e.Param(s.Param, 1);
                    top = e.Param(s.Param, maxLevel);
                }
                else if (s.Key == "crit_rate") { lv1 = cd[0]; top = cd[0] + cd[1] * (maxLevel - 1); }
                else if (s.Key == "crit_damage") { lv1 = cd[2]; top = cd[2] + cd[3] * (maxLevel - 1); }
                int a = Clamp(lv1, s.Min, s.Max);
                d[s.Key] = a;
                d[s.Key + "_max"] = Math.Max(a, Clamp(top, s.Min, s.Max));
            }
            return d;
        }

        void LoadActor(Project p)
        {
            var c = p.Config;
            const string sec = "actors";
            var e = p.Find(sec, entryId);
            var d = ActorDefaults(c, e);
            bool edited = c.Has(sec, entryId, "hp");

            // Values set with the old Crit panel (rate/damage + growth per level) are taken over.
            if (!edited && c.Has(sec, entryId, "crit_rate"))
            {
                int ml = d["max_level"];
                double r = c.D(sec, entryId, "crit_rate", 0), rg = c.D(sec, entryId, "crit_rate_growth", 0);
                double m = c.D(sec, entryId, "crit_damage", 100), mg = c.D(sec, entryId, "crit_damage_growth", 0);
                d["crit_rate"] = Clamp(r, 0, 100);
                d["crit_rate_max"] = Math.Max(d["crit_rate"], Clamp(r + rg * (ml - 1), 0, 100));
                d["crit_damage"] = Clamp(m, 0, 10000);
                d["crit_damage_max"] = Math.Max(d["crit_damage"], Clamp(m + mg * (ml - 1), 0, 10000));
            }

            aName.Text = c.S(sec, entryId, "name", e != null ? e.Name : "");
            int classId = (int)c.D(sec, entryId, "class_id", d["class_id"]);
            aClass.Items.Clear();
            int index = -1;
            foreach (var k in p.List("classes"))
            {
                if (k.Id == classId) index = aClass.Items.Count;
                aClass.Items.Add(new ClassItem { Id = k.Id, Text = k.Id.ToString("000") + ": " + k.Name });
            }
            if (index < 0)
            {
                index = aClass.Items.Count;
                aClass.Items.Add(new ClassItem { Id = classId, Text = classId.ToString("000") + ": (not in the Classes tab)" });
            }
            aClass.SelectedIndex = index;

            SetNum(aMaxLevel, c.D(sec, entryId, "max_level", d["max_level"]));
            SetNum(aLevel, Math.Min(c.D(sec, entryId, "level", d["level"]), (double)aMaxLevel.Value));
            SetNum(aExp, c.D(sec, entryId, "exp_per_level", d["exp_per_level"]));
            foreach (var r in aStats)
            {
                SetNum(r.Max, c.D(sec, entryId, r.Def.Key + "_max", d[r.Def.Key + "_max"]));
                SetNum(r.Lv1, Math.Min(c.D(sec, entryId, r.Def.Key, d[r.Def.Key]), (double)r.Max.Value));
            }
            aDefault.Text = edited ? "Edited." : "Not edited yet – uses the Database values.";
            UpdateActorLabels();
        }

        void UpdateActorLabels()
        {
            aExpHint.Text = "Every level-up needs " + aExp.Value + " EXP.";
            string max = "Max level (Lv " + aMaxLevel.Value + ")";
            foreach (var r in aStats) r.MaxLabel.Text = max;
        }

        /// <summary>Keeps Level ≤ Max level and Level 1 value ≤ max level value: the field that was changed wins.</summary>
        void KeepOrder(object sender)
        {
            if (sender == aLevel && aLevel.Value > aMaxLevel.Value) aMaxLevel.Value = aLevel.Value;
            if (sender == aMaxLevel && aLevel.Value > aMaxLevel.Value) aLevel.Value = aMaxLevel.Value;
            foreach (var r in aStats)
            {
                if (r.Lv1.Value <= r.Max.Value) continue;
                if (sender == r.Max) r.Lv1.Value = r.Max.Value;
                else r.Max.Value = r.Lv1.Value;
            }
        }

        void OnActorEdited(object sender)
        {
            if (loading) return;
            var p = ctl.Project;
            if (p == null || mode != PanelMode.Actors) return;
            loading = true;
            try { KeepOrder(sender); }
            finally { loading = false; }

            var c = p.Config;
            const string sec = "actors";
            var e = p.Find(sec, entryId);
            // Name and class are only stored when they differ from the Database.
            if (e != null && aName.Text == e.Name) c.Remove(sec, entryId, "name");
            else c.Set(sec, entryId, "name", aName.Text);
            var ci = aClass.SelectedItem as ClassItem;
            if (ci == null || (e != null && ci.Id == e.ClassId)) c.Remove(sec, entryId, "class_id");
            else c.Set(sec, entryId, "class_id", ci.Id);
            c.Set(sec, entryId, "level", V(aLevel));
            c.Set(sec, entryId, "max_level", V(aMaxLevel));
            c.Set(sec, entryId, "exp_per_level", V(aExp));
            foreach (var r in aStats)
            {
                c.Set(sec, entryId, r.Def.Key, V(r.Lv1));
                c.Set(sec, entryId, r.Def.Key + "_max", V(r.Max));
            }
            c.Remove(sec, entryId, "crit_rate_growth", "crit_damage_growth");
            aDefault.Text = "Edited.";
            UpdateActorLabels();
            ctl.ScheduleSave();
        }

        void ResetActor()
        {
            var p = ctl.Project;
            if (p == null) return;
            p.Config.Clear("actors", entryId);
            LoadValues();
            ctl.ScheduleSave();
        }

        void UpdateSkillControls()
        {
            sRate.Enabled = sDmg.Enabled = sCan.Checked;
            sRangeMin.Enabled = sRangeMax.Enabled = sRangeCustom.Checked;
            bool area = sTargeting.SelectedIndex == 2;
            sRadius.Enabled = sShape.Enabled = sFriendly.Enabled = area;
            int r = (int)sRadius.Value, shape = Math.Max(0, sShape.SelectedIndex);
            sAreaSize.Text = shape == 0 ? (2 * r + 1) + " × " + (2 * r + 1) + " tiles" : AreaPreview.Count(r, shape) + " tiles";
            sPreview.Radius = r;
            sPreview.Shape = shape;
            sPreview.Active = area;
            sPreview.Invalidate();
            var e = ctl.Project != null ? ctl.Project.Find("skills", entryId) : null;
            string scope = e != null ? ScopeName(e.Scope) : "?";
            switch (sTargeting.SelectedIndex)
            {
                case 0:
                    sAreaHint.Text = "Scope is \"" + scope + "\"" + (e != null && (e.Scope == 2 || e.Scope == 4)
                        ? ": hits that side around the chosen unit (FE Tactics AREA_RADIUS)."
                        : ": one unit.");
                    break;
                case 1:
                    sAreaHint.Text = "Hits one unit, even if the scope is \"All\".";
                    break;
                default:
                    sAreaHint.Text = "Hits " + (sFriendly.Checked ? "every unit" : "every target of the skill's side") + " in the area.";
                    break;
            }
            if (!sRangeCustom.Checked) sRangeMin.Enabled = sRangeMax.Enabled = false;
        }

        void OnEntryEdited()
        {
            if (loading) return;
            var p = ctl.Project;
            string sec = SectionOf(mode);
            if (p == null || sec == null) return;
            var c = p.Config;
            switch (mode)
            {
                case PanelMode.Skills:
                    if (sRangeMax.Value < sRangeMin.Value)
                    {
                        loading = true;
                        sRangeMax.Value = sRangeMin.Value;
                        loading = false;
                    }
                    c.Set(sec, entryId, "can_crit", sCan.Checked);
                    c.Set(sec, entryId, "crit_rate", V(sRate));
                    c.Set(sec, entryId, "crit_damage", V(sDmg));
                    c.Set(sec, entryId, "range_custom", sRangeCustom.Checked);
                    c.Set(sec, entryId, "range_min", V(sRangeMin));
                    c.Set(sec, entryId, "range_max", V(sRangeMax));
                    if (sTargeting.SelectedIndex <= 0) c.Remove(sec, entryId, "aoe");
                    else c.Set(sec, entryId, "aoe", sTargeting.SelectedIndex == 2);
                    c.Set(sec, entryId, "aoe_radius", V(sRadius));
                    c.Set(sec, entryId, "aoe_shape", (double)Math.Max(0, sShape.SelectedIndex));
                    c.Set(sec, entryId, "friendly_fire", sFriendly.Checked);
                    UpdateSkillControls();
                    break;
                default:
                    c.Set(sec, entryId, "crit_rate", V(bRate));
                    c.Set(sec, entryId, "crit_damage", V(bDmg));
                    break;
            }
            ctl.ScheduleSave();
        }

        void ResetCrit()
        {
            var p = ctl.Project;
            string sec = SectionOf(mode);
            if (p == null || sec == null) return;
            p.Config.Remove(sec, entryId, "crit_rate", "crit_rate_growth", "crit_damage", "crit_damage_growth");
            LoadValues();
            ctl.ScheduleSave();
        }

        void OnSettingsEdited()
        {
            if (loading) return;
            var p = ctl.Project;
            if (p == null) return;
            var c = p.Config;
            c.ActorDefault = new[] { V(dARate), V(dARateGrowth), V(dADmg), V(dADmgGrowth) };
            c.EnemyDefault = new[] { V(dERate), V(dEDmg) };
            c.MaxCritDamage = V(maxDmg);
            c.ShowInStatus = showStatus.Checked;
            c.AllPets = allPets.Checked;
            c.RateName = rateName.Text;
            c.DamageName = dmgName.Text;
            ctl.ScheduleSave();
        }
    }
}
