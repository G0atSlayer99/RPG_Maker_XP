using System;
using System.Collections.Generic;
using System.Drawing;
using System.Globalization;
using System.IO;
using System.Windows.Forms;

namespace XpAttributes
{
    /// <summary>
    /// "Pets – Begleiter": the Begleiter database (RPG Maker's Database can't get a new tab).
    /// Stored in Data/Attributes.rxdata, section "pets": { id => { "name", "max_level", "hp", "hp_max", ...,
    /// "intel", "intel_max", "walk", "battler", "learnings" => "5:12;8:20", "extra_skill" => 33 (Intelligenz 10),
    /// "passives" => "40;41" (Passive Fähigkeiten, Intelligenz 5), "hp_p1", "hp_p2", ... } }.
    /// Graphics come from Graphics/PetWalk (map, 4 x 4 frames like Characters) and Graphics/PetBattlers.
    /// </summary>
    public class PetsForm : Form
    {
        public const string Section = "pets";
        public const string WalkDir = "PetWalk";
        public const string BattlerDir = "PetBattlers";
        public const int ExpPerLevel = 100;
        public const int MaxIntel = 10;

        /// <summary>Attributes of a Begleiter: the actor attributes plus Intelligenz.</summary>
        public static readonly PanelForm.StatDef[] Stats = BuildStats();
        static PanelForm.StatDef[] BuildStats()
        {
            var l = new List<PanelForm.StatDef>(PanelForm.ActorStats);
            l.Add(new PanelForm.StatDef("intel", "Intelligenz", "1 – 10", 1, MaxIntel, -1, 1, "How smart the Begleiter acts (AI): 1 attacks only ... 10 learns the extra skill."));
            return l.ToArray();
        }

        class PetItem
        {
            public int Id;
            public string Name;
            public override string ToString() { return Id.ToString("000") + ": " + Name; }
        }

        class StatRow
        {
            public PanelForm.StatDef Def;
            public NumericUpDown Lv1, Max;
            public Label MaxLabel;
        }

        readonly Controller ctl;
        readonly ListBox list;
        readonly Panel page;
        readonly TextBox name;
        readonly NumericUpDown maxLevel, learnLevel;
        readonly ComboBox walk, battler, learnSkill, extraSkill, passiveSkill;
        readonly PictureBox walkPic, battlerPic;
        readonly ListView learnings, passives;
        readonly List<StatRow> stats = new List<StatRow>();
        readonly Label empty;
        int petId = -1;
        bool loading;

        public PetsForm(Controller controller)
        {
            ctl = controller;
            Text = "Pets – Begleiter";
            Font = new Font("Segoe UI", 9f);
            FormBorderStyle = FormBorderStyle.FixedToolWindow;
            ShowInTaskbar = false;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            ClientSize = new Size(560, 640);

            // List of Begleiter
            Controls.Add(new Label { Text = "Begleiter", Font = new Font("Segoe UI", 9f, FontStyle.Bold), Location = new Point(10, 10), AutoSize = true });
            list = new ListBox { Location = new Point(10, 30), Size = new Size(170, 560), IntegralHeight = false };
            list.SelectedIndexChanged += (s, e) => { var it = list.SelectedItem as PetItem; if (it != null) LoadPet(it.Id); };
            Controls.Add(list);
            var add = new Button { Text = "New", Location = new Point(10, 598), Size = new Size(82, 28) };
            add.Click += (s, e) => NewPet();
            var del = new Button { Text = "Delete", Location = new Point(98, 598), Size = new Size(82, 28) };
            del.Click += (s, e) => DeletePet();
            Controls.Add(add);
            Controls.Add(del);

            // Page of the selected Begleiter
            page = new Panel { Location = new Point(190, 0), Size = new Size(370, 640), AutoScroll = true };
            Controls.Add(page);
            empty = new Label { Text = "No Begleiter yet – click New.", Location = new Point(10, 34), AutoSize = true, ForeColor = Color.DimGray };
            Controls.Add(empty);
            empty.BringToFront();

            int y = 8;
            const int gw = 336;
            EventHandler ch = (s, e) => OnEdited(s);

            var gn = new GroupBox { Text = "Begleiter", Location = new Point(6, y), Size = new Size(gw, 104) };
            gn.Controls.Add(new Label { Text = "Name", Location = new Point(10, 22), Size = new Size(70, 18) });
            name = new TextBox { Location = new Point(84, 19), Width = 238 };
            name.TextChanged += ch;
            gn.Controls.Add(name);
            gn.Controls.Add(new Label { Text = "Max level", Location = new Point(10, 51), Size = new Size(70, 18) });
            maxLevel = new NumericUpDown { Location = new Point(84, 48), Width = 70, Minimum = 1, Maximum = PanelForm.MaxActorLevel, TextAlign = HorizontalAlignment.Right };
            maxLevel.ValueChanged += ch;
            gn.Controls.Add(maxLevel);
            gn.Controls.Add(new Label { Text = "Every level-up needs " + ExpPerLevel + " EXP (like everyone else).", Location = new Point(10, 78), Size = new Size(316, 18), ForeColor = Color.DimGray });
            page.Controls.Add(gn);
            y += gn.Height + 8;

            // Graphics
            var gg = new GroupBox { Text = "Graphics", Location = new Point(6, y), Size = new Size(gw, 206) };
            gg.Controls.Add(new Label { Text = "Map (Graphics/" + WalkDir + ")", Location = new Point(10, 20), Size = new Size(150, 18) });
            walk = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Location = new Point(10, 40), Width = 150 };
            walk.SelectedIndexChanged += ch;
            gg.Controls.Add(walk);
            walkPic = new PictureBox { Location = new Point(10, 68), Size = new Size(150, 104), SizeMode = PictureBoxSizeMode.Zoom, BackColor = Color.FromArgb(235, 235, 235) };
            gg.Controls.Add(walkPic);
            gg.Controls.Add(new Label { Text = "Battle (Graphics/" + BattlerDir + ")", Location = new Point(172, 20), Size = new Size(156, 18) });
            battler = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Location = new Point(172, 40), Width = 154 };
            battler.SelectedIndexChanged += ch;
            gg.Controls.Add(battler);
            battlerPic = new PictureBox { Location = new Point(172, 68), Size = new Size(154, 104), SizeMode = PictureBoxSizeMode.Zoom, BackColor = Color.FromArgb(235, 235, 235) };
            gg.Controls.Add(battlerPic);
            var open = new LinkLabel { Text = "Open graphics folders", Location = new Point(10, 180), AutoSize = true };
            open.LinkClicked += (s, e) => OpenFolders();
            gg.Controls.Add(open);
            var reload = new LinkLabel { Text = "Reload lists", Location = new Point(172, 180), AutoSize = true };
            reload.LinkClicked += (s, e) => { if (petId > 0) LoadPet(petId); };
            gg.Controls.Add(reload);
            page.Controls.Add(gg);
            y += gg.Height + 8;

            // Attributes: Level 1 | Max level
            foreach (var d in Stats)
            {
                var g = new GroupBox { Text = d.Title + "  (" + d.Desc + ")", Location = new Point(6, y), Size = new Size(gw, 70) };
                var row = new StatRow { Def = d };
                g.Controls.Add(new Label { Text = "Level 1", Location = new Point(10, 18), Size = new Size(150, 16), ForeColor = Color.FromArgb(85, 85, 85) });
                row.Lv1 = new NumericUpDown { Location = new Point(10, 36), Width = 150, Minimum = d.Min, Maximum = d.Max, TextAlign = HorizontalAlignment.Right };
                row.MaxLabel = new Label { Text = "Max level", Location = new Point(172, 18), Size = new Size(150, 16), ForeColor = Color.FromArgb(85, 85, 85) };
                row.Max = new NumericUpDown { Location = new Point(172, 36), Width = 150, Minimum = d.Min, Maximum = d.Max, TextAlign = HorizontalAlignment.Right };
                row.Lv1.ValueChanged += ch;
                row.Max.ValueChanged += ch;
                g.Controls.AddRange(new Control[] { row.Lv1, row.Max, row.MaxLabel });
                page.Controls.Add(g);
                stats.Add(row);
                y += g.Height + 6;
            }
            var growth = new Button { Text = "Level-up chances…", Location = new Point(6, y + 2), Size = new Size(gw, 28) };
            growth.Click += (s, e) => { if (petId > 0) ctl.ShowPetGrowth(petId); };
            page.Controls.Add(growth);
            y += 38;

            // Skills learned by level (like the Classes tab)
            var gs = new GroupBox { Text = "Skills to learn", Location = new Point(6, y), Size = new Size(gw, 236) };
            learnings = new ListView { View = View.Details, FullRowSelect = true, HideSelection = false, Location = new Point(10, 20), Size = new Size(316, 140), HeaderStyle = ColumnHeaderStyle.Nonclickable };
            learnings.Columns.Add("Level", 60, HorizontalAlignment.Right);
            learnings.Columns.Add("Skill", 230);
            gs.Controls.Add(learnings);
            gs.Controls.Add(new Label { Text = "Level", Location = new Point(10, 170), Size = new Size(40, 18) });
            learnLevel = new NumericUpDown { Location = new Point(10, 190), Width = 60, Minimum = 1, Maximum = PanelForm.MaxActorLevel, TextAlign = HorizontalAlignment.Right };
            gs.Controls.Add(learnLevel);
            gs.Controls.Add(new Label { Text = "Skill", Location = new Point(78, 170), Size = new Size(40, 18) });
            learnSkill = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Location = new Point(78, 190), Width = 150 };
            gs.Controls.Add(learnSkill);
            var la = new Button { Text = "Add", Location = new Point(234, 188), Size = new Size(44, 25) };
            la.Click += (s, e) => AddLearning();
            var lr = new Button { Text = "Del", Location = new Point(282, 188), Size = new Size(44, 25) };
            lr.Click += (s, e) => RemoveLearning();
            gs.Controls.Add(la);
            gs.Controls.Add(lr);
            page.Controls.Add(gs);
            y += gs.Height + 8;

            // Intelligenz 10: one extra skill
            var gx = new GroupBox { Text = "Extra Skill via 10 Intelligenz", Location = new Point(6, y), Size = new Size(gw, 74) };
            gx.Controls.Add(new Label { Text = "Learned as soon as Intelligenz reaches 10 (any level).", Location = new Point(10, 20), Size = new Size(316, 18), ForeColor = Color.DimGray });
            extraSkill = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Location = new Point(10, 40), Width = 316 };
            extraSkill.SelectedIndexChanged += ch;
            gx.Controls.Add(extraSkill);
            page.Controls.Add(gx);
            y += gx.Height + 8;

            // Intelligenz 5: passive skills (effects come later)
            var gp = new GroupBox { Text = "Passive Fähigkeiten", Location = new Point(6, y), Size = new Size(gw, 214) };
            gp.Controls.Add(new Label { Text = "Active from Intelligenz 5. Effects are defined later.", Location = new Point(10, 20), Size = new Size(316, 18), ForeColor = Color.DimGray });
            passives = new ListView { View = View.Details, FullRowSelect = true, HideSelection = false, Location = new Point(10, 40), Size = new Size(316, 120), HeaderStyle = ColumnHeaderStyle.Nonclickable };
            passives.Columns.Add("Skill", 290);
            gp.Controls.Add(passives);
            passiveSkill = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Location = new Point(10, 172), Width = 218 };
            gp.Controls.Add(passiveSkill);
            var pa = new Button { Text = "Add", Location = new Point(234, 170), Size = new Size(44, 25) };
            pa.Click += (s, e) => AddPassive();
            var pr = new Button { Text = "Del", Location = new Point(282, 170), Size = new Size(44, 25) };
            pr.Click += (s, e) => RemovePassive();
            gp.Controls.Add(pa);
            gp.Controls.Add(pr);
            page.Controls.Add(gp);
            y += gp.Height + 12;
            page.Controls.Add(new Label { Location = new Point(6, y), Size = new Size(10, 10) });   // bottom margin
        }

        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (e.CloseReason == CloseReason.UserClosing && !ctl.Quitting)
            {
                e.Cancel = true;
                Hide();
                return;
            }
            base.OnFormClosing(e);
        }

        // ------------------------------------------------------------------ list

        /// <summary>Fills the list and selects a Begleiter (keeps the current one if id &lt; 1).</summary>
        public void ShowList(int selectId)
        {
            var p = ctl.Project;
            if (p == null) return;
            if (selectId < 1) selectId = petId;
            EnsureFolders(p);
            list.BeginUpdate();
            list.Items.Clear();
            foreach (var e in p.Pets()) list.Items.Add(new PetItem { Id = e.Id, Name = e.Name });
            list.EndUpdate();
            bool any = list.Items.Count > 0;
            page.Visible = any;
            empty.Visible = !any;
            if (!any) { petId = -1; return; }
            int index = 0;
            for (int i = 0; i < list.Items.Count; i++) if (((PetItem)list.Items[i]).Id == selectId) index = i;
            list.SelectedIndex = index;
            LoadPet(((PetItem)list.Items[index]).Id);
        }

        static void EnsureFolders(Project p)
        {
            foreach (string d in new[] { WalkDir, BattlerDir })
            {
                try { Directory.CreateDirectory(Path.Combine(p.Dir, "Graphics", d)); } catch { }
            }
        }

        void OpenFolders()
        {
            var p = ctl.Project;
            if (p == null) return;
            EnsureFolders(p);
            try { System.Diagnostics.Process.Start("explorer.exe", "\"" + Path.Combine(p.Dir, "Graphics", WalkDir) + "\""); } catch { }
            try { System.Diagnostics.Process.Start("explorer.exe", "\"" + Path.Combine(p.Dir, "Graphics", BattlerDir) + "\""); } catch { }
        }

        /// <summary>Starting values of a new Begleiter.</summary>
        public static void Defaults(AttrConfig c, int id, string nm)
        {
            c.Set(Section, id, "name", nm);
            c.Set(Section, id, "max_level", 20);
            foreach (var d in Stats)
            {
                int v1 = d.Key == "hp" ? 30 : d.Key == "sp" ? 10 : d.Key == "move" ? 5 : d.Key == "crit_rate" ? 5 : d.Key == "crit_damage" ? 100 : Math.Max(d.Min, 5);
                int top = d.Key == "move" || d.Key == "crit_rate" || d.Key == "crit_damage" ? v1 : Math.Min(d.Max, v1 * 4);
                c.Set(Section, id, d.Key, v1);
                c.Set(Section, id, d.Key + "_max", top);
            }
            foreach (var st in ClassGrowthForm.Stats)
            {
                c.Set(Section, id, st.Key + "_p1", st.P1);
                c.Set(Section, id, st.Key + "_p2", st.P2);
            }
            c.Set(Section, id, "walk", "");
            c.Set(Section, id, "battler", "");
            c.Set(Section, id, "learnings", "");
            c.Set(Section, id, "extra_skill", 0);
            c.Set(Section, id, "passives", "");
        }

        public void NewPet()
        {
            var p = ctl.Project;
            if (p == null) return;
            int id = 1;
            while (p.Config.Data[Section].ContainsKey(id)) id++;
            Defaults(p.Config, id, "Begleiter " + id);
            ctl.ScheduleSave();
            ShowList(id);
            name.Focus();
            name.SelectAll();
        }

        void DeletePet()
        {
            var p = ctl.Project;
            if (p == null || petId < 1) return;
            var answer = MessageBox.Show(this, "Delete Begleiter " + petId.ToString("000") + " \"" + name.Text + "\"?\n\nSaved games that own it will lose it.",
                "Delete Begleiter", MessageBoxButtons.YesNo, MessageBoxIcon.Question, MessageBoxDefaultButton.Button2);
            if (answer != DialogResult.Yes) return;
            p.Config.Clear(Section, petId);
            petId = -1;
            ctl.ScheduleSave();
            ShowList(-1);
        }

        // ------------------------------------------------------------------ page

        static List<string> Files(Project p, string dir)
        {
            var l = new List<string>();
            try
            {
                foreach (string f in Directory.GetFiles(Path.Combine(p.Dir, "Graphics", dir), "*.png"))
                    l.Add(Path.GetFileNameWithoutExtension(f));
            }
            catch { }
            l.Sort(StringComparer.OrdinalIgnoreCase);
            return l;
        }

        static void FillCombo(ComboBox box, List<string> files, string current)
        {
            box.BeginUpdate();
            box.Items.Clear();
            box.Items.Add("(none)");
            foreach (string f in files) box.Items.Add(f);
            if (current != "" && !files.Contains(current)) box.Items.Add(current);   // missing file stays visible
            box.SelectedIndex = current == "" ? 0 : box.Items.IndexOf(current);
            box.EndUpdate();
        }

        void LoadPet(int id)
        {
            var p = ctl.Project;
            if (p == null) return;
            var c = p.Config;
            petId = id;
            loading = true;
            try
            {
                name.Text = c.S(Section, id, "name", "");
                SetNum(maxLevel, c.D(Section, id, "max_level", 20));
                FillCombo(walk, Files(p, WalkDir), c.S(Section, id, "walk", ""));
                FillCombo(battler, Files(p, BattlerDir), c.S(Section, id, "battler", ""));
                foreach (var r in stats)
                {
                    SetNum(r.Lv1, c.D(Section, id, r.Def.Key, r.Def.Min));
                    SetNum(r.Max, c.D(Section, id, r.Def.Key + "_max", (double)r.Lv1.Value));
                    r.MaxLabel.Text = "Max level (Lv " + maxLevel.Value + ")";
                }
                learnSkill.BeginUpdate();
                learnSkill.Items.Clear();
                foreach (var s in p.List("skills")) learnSkill.Items.Add(new PetItem { Id = s.Id, Name = s.Name });
                if (learnSkill.Items.Count > 0) learnSkill.SelectedIndex = 0;
                learnSkill.EndUpdate();
                ShowLearnings(p);
                int extra = (int)c.D(Section, id, "extra_skill", 0);
                extraSkill.BeginUpdate();
                extraSkill.Items.Clear();
                extraSkill.Items.Add("(none)");
                extraSkill.SelectedIndex = 0;
                passiveSkill.BeginUpdate();
                passiveSkill.Items.Clear();
                foreach (var s in p.List("skills"))
                {
                    var it = new PetItem { Id = s.Id, Name = s.Name };
                    extraSkill.Items.Add(it);
                    if (s.Id == extra) extraSkill.SelectedItem = it;
                    passiveSkill.Items.Add(new PetItem { Id = s.Id, Name = s.Name });
                }
                if (passiveSkill.Items.Count > 0) passiveSkill.SelectedIndex = 0;
                passiveSkill.EndUpdate();
                extraSkill.EndUpdate();
                ShowPassives(p);
            }
            finally { loading = false; }
            ShowPreview(walkPic, p, WalkDir, c.S(Section, id, "walk", ""), true);
            ShowPreview(battlerPic, p, BattlerDir, c.S(Section, id, "battler", ""), false);
        }

        static void SetNum(NumericUpDown n, double v)
        {
            decimal d = (decimal)Math.Round(v);
            if (d < n.Minimum) d = n.Minimum;
            if (d > n.Maximum) d = n.Maximum;
            n.Value = d;
        }

        /// <summary>Preview: the first frame (standing, facing down) of a map sheet, or the whole battler.</summary>
        static void ShowPreview(PictureBox box, Project p, string dir, string file, bool sheet)
        {
            var old = box.Image;
            box.Image = null;
            if (old != null) old.Dispose();
            if (file == "") return;
            string path = Path.Combine(Path.Combine(p.Dir, "Graphics", dir), file + ".png");
            if (!File.Exists(path)) return;
            try
            {
                using (var src = new Bitmap(path))
                {
                    var r = sheet ? new Rectangle(0, 0, src.Width / 4, src.Height / 4) : new Rectangle(0, 0, src.Width, src.Height);
                    var bmp = new Bitmap(Math.Max(1, r.Width), Math.Max(1, r.Height));
                    using (var g = Graphics.FromImage(bmp))
                    {
                        g.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.NearestNeighbor;
                        g.DrawImage(src, new Rectangle(0, 0, r.Width, r.Height), r, GraphicsUnit.Pixel);
                    }
                    box.Image = bmp;
                }
            }
            catch { }
        }

        static List<int[]> ParseLearnings(string text)
        {
            var l = new List<int[]>();
            foreach (string part in (text ?? "").Split(';'))
            {
                string[] a = part.Split(':');
                int lv, sk;
                if (a.Length == 2 && int.TryParse(a[0], out lv) && int.TryParse(a[1], out sk)) l.Add(new[] { lv, sk });
            }
            l.Sort((x, y) => x[0] != y[0] ? x[0].CompareTo(y[0]) : x[1].CompareTo(y[1]));
            return l;
        }

        static string JoinLearnings(List<int[]> l)
        {
            var parts = new List<string>();
            foreach (var x in l) parts.Add(x[0].ToString(CultureInfo.InvariantCulture) + ":" + x[1].ToString(CultureInfo.InvariantCulture));
            return string.Join(";", parts.ToArray());
        }

        void ShowLearnings(Project p)
        {
            learnings.BeginUpdate();
            learnings.Items.Clear();
            var skills = p.List("skills");
            foreach (var x in ParseLearnings(p.Config.S(Section, petId, "learnings", "")))
            {
                string nm = "?";
                foreach (var s in skills) if (s.Id == x[1]) nm = s.Name;
                var it = new ListViewItem(x[0].ToString(CultureInfo.InvariantCulture));
                it.SubItems.Add(x[1].ToString("000") + ": " + nm);
                it.Tag = x;
                learnings.Items.Add(it);
            }
            learnings.EndUpdate();
        }

        public void AddLearning()
        {
            var p = ctl.Project;
            var sk = learnSkill.SelectedItem as PetItem;
            if (p == null || petId < 1 || sk == null) return;
            var l = ParseLearnings(p.Config.S(Section, petId, "learnings", ""));
            int lv = (int)learnLevel.Value;
            if (!l.Exists(x => x[0] == lv && x[1] == sk.Id)) l.Add(new[] { lv, sk.Id });
            p.Config.Set(Section, petId, "learnings", JoinLearnings(ParseLearnings(JoinLearnings(l))));
            ctl.ScheduleSave();
            ShowLearnings(p);
        }

        void RemoveLearning()
        {
            var p = ctl.Project;
            if (p == null || petId < 1 || learnings.SelectedItems.Count == 0) return;
            var gone = (int[])learnings.SelectedItems[0].Tag;
            var l = ParseLearnings(p.Config.S(Section, petId, "learnings", ""));
            l.RemoveAll(x => x[0] == gone[0] && x[1] == gone[1]);
            p.Config.Set(Section, petId, "learnings", JoinLearnings(l));
            ctl.ScheduleSave();
            ShowLearnings(p);
        }

        static List<int> ParseIds(string text)
        {
            var l = new List<int>();
            foreach (string part in (text ?? "").Split(';'))
            {
                int id;
                if (int.TryParse(part, out id) && id > 0 && !l.Contains(id)) l.Add(id);
            }
            return l;
        }

        static string JoinIds(List<int> l)
        {
            var parts = new List<string>();
            foreach (int i in l) parts.Add(i.ToString(CultureInfo.InvariantCulture));
            return string.Join(";", parts.ToArray());
        }

        void ShowPassives(Project p)
        {
            passives.BeginUpdate();
            passives.Items.Clear();
            var skills = p.List("skills");
            foreach (int id in ParseIds(p.Config.S(Section, petId, "passives", "")))
            {
                string nm = "?";
                foreach (var s in skills) if (s.Id == id) nm = s.Name;
                var it = new ListViewItem(id.ToString("000") + ": " + nm);
                it.Tag = id;
                passives.Items.Add(it);
            }
            passives.EndUpdate();
        }

        public void AddPassive()
        {
            var p = ctl.Project;
            var sk = passiveSkill.SelectedItem as PetItem;
            if (p == null || petId < 1 || sk == null) return;
            var l = ParseIds(p.Config.S(Section, petId, "passives", ""));
            if (!l.Contains(sk.Id)) l.Add(sk.Id);
            p.Config.Set(Section, petId, "passives", JoinIds(l));
            ctl.ScheduleSave();
            ShowPassives(p);
        }

        void RemovePassive()
        {
            var p = ctl.Project;
            if (p == null || petId < 1 || passives.SelectedItems.Count == 0) return;
            var l = ParseIds(p.Config.S(Section, petId, "passives", ""));
            l.Remove((int)passives.SelectedItems[0].Tag);
            p.Config.Set(Section, petId, "passives", JoinIds(l));
            ctl.ScheduleSave();
            ShowPassives(p);
        }

        void OnEdited(object sender)
        {
            if (loading) return;
            var p = ctl.Project;
            if (p == null || petId < 1) return;
            var c = p.Config;
            if (sender == name)
            {
                c.Set(Section, petId, "name", name.Text);
                var it = list.SelectedItem as PetItem;
                if (it != null) { it.Name = name.Text; list.Items[list.SelectedIndex] = it; }
            }
            else if (sender == maxLevel)
            {
                c.Set(Section, petId, "max_level", (double)maxLevel.Value);
                foreach (var r in stats) r.MaxLabel.Text = "Max level (Lv " + maxLevel.Value + ")";
            }
            else if (sender == walk)
            {
                string f = walk.SelectedIndex <= 0 ? "" : walk.SelectedItem.ToString();
                c.Set(Section, petId, "walk", f);
                ShowPreview(walkPic, p, WalkDir, f, true);
            }
            else if (sender == battler)
            {
                string f = battler.SelectedIndex <= 0 ? "" : battler.SelectedItem.ToString();
                c.Set(Section, petId, "battler", f);
                ShowPreview(battlerPic, p, BattlerDir, f, false);
            }
            else if (sender == extraSkill)
            {
                var it = extraSkill.SelectedItem as PetItem;
                c.Set(Section, petId, "extra_skill", it == null ? 0 : it.Id);
            }
            else
                foreach (var r in stats)
                {
                    if (sender == r.Lv1) c.Set(Section, petId, r.Def.Key, (double)r.Lv1.Value);
                    if (sender == r.Max) c.Set(Section, petId, r.Def.Key + "_max", (double)r.Max.Value);
                }
            ctl.ScheduleSave();
        }

        // ------------------------------------------------------------------ self-test helpers
        public void TestName(string n) { name.Text = n; }
        public void TestStat(string key, int lv1, int top)
        {
            foreach (var r in stats) if (r.Def.Key == key) { r.Lv1.Value = lv1; r.Max.Value = top; }
        }
        public void TestLearn(int lv, int skillIndex)
        {
            learnLevel.Value = lv;
            if (skillIndex < learnSkill.Items.Count) learnSkill.SelectedIndex = skillIndex;
            AddLearning();
        }
        public void TestGraphics(string w, string b)
        {
            int i = walk.Items.IndexOf(w);
            if (i >= 0) walk.SelectedIndex = i;
            i = battler.Items.IndexOf(b);
            if (i >= 0) battler.SelectedIndex = i;
        }
        public void TestExtra(int skillIndex) { if (skillIndex + 1 < extraSkill.Items.Count) extraSkill.SelectedIndex = skillIndex + 1; }
        public void TestPassive(int skillIndex)
        {
            if (skillIndex < passiveSkill.Items.Count) passiveSkill.SelectedIndex = skillIndex;
            AddPassive();
        }
        public void TestScrollBottom() { page.AutoScrollPosition = new Point(0, 100000); page.PerformLayout(); Application.DoEvents(); }
        public int CurrentId { get { return petId; } }
    }
}
