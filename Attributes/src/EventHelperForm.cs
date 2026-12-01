using System;
using System.Drawing;
using System.Windows.Forms;

namespace XpAttributes
{
    /// <summary>
    /// Small "Begleiter" window next to RPG Maker's event command dialog "Script...":
    /// builds Pets.add(id, level) / Pets.remove(id, :keep / :forget) and types it into the Script box.
    /// </summary>
    public class EventHelperForm : Form
    {
        readonly Controller ctl;
        readonly RadioButton add, remove, keep, forget;
        readonly ComboBox pet;
        readonly NumericUpDown level;
        readonly Label preview, levelLabel, status;
        readonly Button insert;
        public IntPtr Dialog = IntPtr.Zero, Edit = IntPtr.Zero;

        class PetItem
        {
            public int Id;
            public string Name;
            public int MaxLevel;
            public override string ToString() { return Id.ToString("000") + ": " + Name; }
        }

        public EventHelperForm(Controller controller)
        {
            ctl = controller;
            Text = "Begleiter";
            Font = new Font("Segoe UI", 9f);
            FormBorderStyle = FormBorderStyle.FixedToolWindow;
            ShowInTaskbar = false;
            StartPosition = FormStartPosition.Manual;
            AutoScaleMode = AutoScaleMode.None;
            ClientSize = new Size(236, 232);
            TopMost = true;

            add = new RadioButton { Text = "Add (joins)", Location = new Point(10, 8), Size = new Size(104, 22), Checked = true };
            remove = new RadioButton { Text = "Remove (leaves)", Location = new Point(116, 8), Size = new Size(116, 22) };
            Controls.Add(add);
            Controls.Add(remove);
            Controls.Add(new Label { Text = "Begleiter", Location = new Point(10, 38), Size = new Size(70, 18) });
            pet = new ComboBox { DropDownStyle = ComboBoxStyle.DropDownList, Location = new Point(10, 56), Width = 216 };
            Controls.Add(pet);
            levelLabel = new Label { Text = "Level when it joins", Location = new Point(10, 88), Size = new Size(140, 18) };
            Controls.Add(levelLabel);
            level = new NumericUpDown { Location = new Point(156, 86), Width = 70, Minimum = 1, Maximum = PanelForm.MaxActorLevel, TextAlign = HorizontalAlignment.Right };
            Controls.Add(level);
            keep = new RadioButton { Text = "Keep (remembers everything)", Location = new Point(10, 86), Size = new Size(216, 22), Checked = true, Visible = false };
            forget = new RadioButton { Text = "Forget (next time new)", Location = new Point(10, 108), Size = new Size(216, 22), Visible = false };
            Controls.Add(keep);
            Controls.Add(forget);
            preview = new Label { Location = new Point(10, 138), Size = new Size(216, 20), Font = new Font("Consolas", 9.5f), ForeColor = Color.FromArgb(0, 70, 140) };
            Controls.Add(preview);
            insert = new Button { Text = "Insert into Script", Location = new Point(10, 162), Size = new Size(216, 28) };
            insert.Click += (s, e) => DoInsert();
            Controls.Add(insert);
            status = new Label { Location = new Point(10, 196), Size = new Size(216, 32), ForeColor = Color.DimGray };
            Controls.Add(status);

            EventHandler ch = (s, e) => UpdateView();
            add.CheckedChanged += ch;
            remove.CheckedChanged += ch;
            keep.CheckedChanged += ch;
            forget.CheckedChanged += ch;
            pet.SelectedIndexChanged += (s, e) =>
            {
                var it = pet.SelectedItem as PetItem;
                if (it != null) level.Maximum = Math.Max(1, it.MaxLevel);
                UpdateView();
            };
            level.ValueChanged += ch;
        }

        protected override bool ShowWithoutActivation { get { return true; } }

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

        /// <summary>Reloads the Begleiter list from the project (keeps the selection).</summary>
        public void RefreshPets()
        {
            var p = ctl.Project;
            int keepId = pet.SelectedItem is PetItem ? ((PetItem)pet.SelectedItem).Id : -1;
            pet.BeginUpdate();
            pet.Items.Clear();
            if (p != null)
                foreach (var e in p.Pets())
                    pet.Items.Add(new PetItem { Id = e.Id, Name = e.Name, MaxLevel = (int)p.Config.D("pets", e.Id, "max_level", 20) });
            int index = 0;
            for (int i = 0; i < pet.Items.Count; i++) if (((PetItem)pet.Items[i]).Id == keepId) index = i;
            if (pet.Items.Count > 0) pet.SelectedIndex = index;
            pet.EndUpdate();
            UpdateView();
        }

        /// <summary>The line that Insert types, or null if no Begleiter exists.</summary>
        public string Line()
        {
            var it = pet.SelectedItem as PetItem;
            if (it == null) return null;
            if (add.Checked) return "Pets.add(" + it.Id + ", " + level.Value + ")";
            return "Pets.remove(" + it.Id + ", " + (forget.Checked ? ":forget" : ":keep") + ")";
        }

        void UpdateView()
        {
            bool a = add.Checked;
            level.Visible = levelLabel.Visible = a;
            keep.Visible = forget.Visible = !a;
            string line = Line();
            preview.Text = line ?? "";
            insert.Enabled = line != null;
            if (line == null) status.Text = "No Begleiter yet – create one in the Attributes panel (Pets…).";
            else if (status.Text.StartsWith("No Begleiter")) status.Text = "";
        }

        public void DoInsert()
        {
            string line = Line();
            if (line == null || Edit == IntPtr.Zero) return;
            status.Text = Win32.AppendLine(Edit, line) ? "Inserted. Close the Script window with OK." : "Couldn't type into the Script box.";
        }

        /// <summary>Docks the window to the right of the Script dialog (left if there is no room).</summary>
        public void DockTo(IntPtr dialog, IntPtr edit)
        {
            bool fresh = Dialog != dialog;
            Dialog = dialog;
            Edit = edit;
            Rectangle f = Win32.GetFrame(dialog);
            var screen = Screen.FromRectangle(f).WorkingArea;
            int x = f.Right + 2;
            if (x + Width > screen.Right) x = Math.Max(screen.Left, f.Left - Width - 2);
            var target = new Point(x, Math.Max(screen.Top, Math.Min(f.Top, screen.Bottom - Height)));
            if (Location != target) Location = target;
            if (fresh)
            {
                status.Text = "";
                RefreshPets();
            }
            if (!Visible) Show();
        }

        // self-test helpers
        public void TestChoose(bool isAdd, int lv, bool doForget)
        {
            add.Checked = isAdd;
            remove.Checked = !isAdd;
            if (isAdd) level.Value = Math.Min(level.Maximum, lv);
            forget.Checked = doForget;
            keep.Checked = !doForget;
        }
        public string StatusText { get { return status.Text; } }
    }
}
