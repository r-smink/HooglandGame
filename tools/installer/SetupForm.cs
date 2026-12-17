using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows.Forms;

namespace HooglandSetup
{
    // The window, for installing (with a package) and for removing (without one).
    // Positions are in units of 1/96 inch and scaled to the monitor, see ApplyScale.
    class SetupForm : Form
    {
        static readonly Size LogicalSize = new Size(620, 390);
        const int SideWidth = 190;
        static readonly Color SideColor = Color.FromArgb(18, 26, 23);
        static readonly Color LineColor = Color.FromArgb(225, 225, 225);
        static readonly Color SoftText = Color.FromArgb(95, 95, 95);

        class Placed { public Control Control; public Rectangle Area; public float Font; public bool Bold; }

        readonly List<Placed> placed = new List<Placed>();
        readonly Package package;
        readonly bool update;
        readonly Image coat;
        readonly Label title, text, folderLabel, space, status;
        readonly TextBox folderBox;
        readonly Button browse, primary, secondary;
        readonly CheckBox desktop, start;
        readonly ProgressBar bar;
        float scale;
        string folder;
        Installer running;
        Action primaryAction;

        // `forcedScale` 0 follows the monitor.
        public SetupForm(Package package, string folder, float forcedScale)
        {
            this.package = package;
            this.folder = folder;
            scale = forcedScale;
            update = package != null && new Installer(folder).IsInstalled;

            Text = Texts.GameName + (package != null ? " installeren" : " verwijderen");
            AutoScaleMode = AutoScaleMode.None;
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            StartPosition = FormStartPosition.Manual;
            BackColor = Color.White;
            DoubleBuffered = true;
            coat = Image.FromStream(Resource("coat_of_arms.png"));
            Icon = new Icon(Resource("icon.ico"));

            title = Add(new Label(), 216, 24, 384, 36, 24, true);
            text = Add(new Label(), 218, 66, 378, 84, 14, false);
            folderLabel = Add(new Label { Text = "Map", ForeColor = SoftText }, 218, 156, 200, 18, 12, false);
            folderBox = Add(new TextBox { ReadOnly = true, BackColor = Color.White }, 220, 176, 376, 24, 13, false);
            browse = Add(new Button { Text = "&Wijzigen..." }, 494, 208, 102, 28, 13, false);
            space = Add(new Label { ForeColor = SoftText }, 218, 212, 270, 18, 12, false);
            desktop = Add(new CheckBox { Text = "&Snelkoppeling op het bureaublad", Checked = true }, 220, 250, 370, 24, 14, false);
            start = Add(new CheckBox { Text = "&Start het spel", Checked = true }, 220, 250, 370, 24, 14, false);
            bar = Add(new ProgressBar { Maximum = 1000 }, 220, 160, 376, 18, 12, false);
            status = Add(new Label { ForeColor = SoftText }, 218, 186, 376, 18, 12, false);
            primary = Add(new Button(), 346, 344, 140, 30, 13, false);
            secondary = Add(new Button(), 494, 344, 102, 30, 13, false);
            foreach (Label label in new[] { title, text, folderLabel, space, status }) label.UseMnemonic = false;
            foreach (Button button in new[] { browse, primary, secondary }) button.UseVisualStyleBackColor = true;
            foreach (CheckBox box in new[] { desktop, start }) box.FlatStyle = FlatStyle.System; // Windows scales the mark.

            AcceptButton = primary;
            CancelButton = secondary;
            browse.Click += delegate { ChooseFolder(); };
            primary.Click += delegate { primaryAction(); };
            secondary.Click += delegate { Close(); };
            if (package != null) ShowInstallPage(); else ShowRemovePage();
        }

        public void ShowInstallPage()
        {
            string body = update
                ? "Versie " + new Installer(folder).InstalledVersion + " staat al op deze pc en wordt vervangen door versie " + package.Version + ". Je opgeslagen spellen blijven bewaard."
                : "Versie " + package.Version + ". Het spel wordt alleen voor jou geïnstalleerd. Daar zijn geen beheerdersrechten voor nodig.";
            ShowPage(Texts.GameName, body, update ? "&Bijwerken" : "&Installeren", StartInstall, "Annuleren",
                folderLabel, folderBox, browse, space, desktop);
            browse.Enabled = !update; // Moving an installation would leave the old one behind.
            if (update) desktop.Checked = WindowsEntries.HasDesktopLink;
            ShowFolder();
        }

        public void ShowRemovePage()
        {
            ShowPage(Texts.GameName + " verwijderen", "Het spel wordt van deze pc verwijderd. Je opgeslagen spellen en instellingen blijven bewaard in de map hieronder. Installeer je het spel later opnieuw, dan speel je gewoon verder.",
                "&Verwijderen", StartUninstall, "Annuleren", folderLabel, folderBox);
            folderBox.Text = WindowsEntries.SavedGames;
        }

        public void ShowProgressPage(double done)
        {
            ShowPage(package != null ? "Bezig met installeren" : "Bezig met verwijderen", "Dit duurt meestal minder dan een minuut.", null, null, "Annuleren", bar, status);
            secondary.Enabled = package != null;
            ShowProgress(done);
        }

        public void ShowDonePage(string remark)
        {
            if (package == null)
            {
                ShowPage("Het spel is verwijderd", "Je opgeslagen spellen staan nog in de map hieronder. Wil je die ook kwijt, dan kun je die map zelf weggooien.",
                    "&Klaar", Close, null, folderLabel, folderBox);
                return;
            }
            string body = remark.Length > 0 ? remark : "Je vindt het spel in het startmenu onder \"" + Texts.GameName + "\". Verwijderen kan via Instellingen > Apps.";
            ShowPage(update ? "Het spel is bijgewerkt" : "Het spel is geïnstalleerd", body, "&Klaar", Finish, null, folderLabel, folderBox, start);
            folderBox.Text = folder;
        }

        public void ShowFailurePage(Result result)
        {
            string body = result.Message;
            if (update && result.Kind != Failure.Cancelled) body += "\n\nDe versie die je al had is niet veranderd.";
            Action again = ShowInstallPage;
            if (package == null) again = ShowRemovePage;
            ShowPage(result.Kind == Failure.Cancelled ? "Geannuleerd" : "Het is niet gelukt", body,
                result.Kind != Failure.Damaged ? "&Opnieuw proberen" : null, again, "Sluiten");
        }

        void ShowPage(string heading, string body, string first, Action action, string second, params Control[] extra)
        {
            foreach (Placed item in placed) item.Control.Visible = Array.IndexOf(extra, item.Control) >= 0;
            title.Visible = text.Visible = true;
            title.Text = heading;
            text.Text = body;
            primary.Visible = first != null;
            primary.Text = first;
            primaryAction = action;
            secondary.Visible = second != null;
            secondary.Enabled = true;
            secondary.Text = second;
            // A single button sits on the right.
            placed.Find(delegate(Placed item) { return item.Control == primary; }).Area.X = second != null ? 346 : 456;
            if (scale > 0) ApplyScale();
            // While busy nothing has the focus, so that pressing Enter twice does not cancel.
            ActiveControl = first != null ? primary : Array.IndexOf(extra, bar) < 0 ? secondary : null;
        }

        void ShowFolder()
        {
            folderBox.Text = folder;
            space.Text = "Nodig: " + Texts.Size(package.TotalSize) + "   Vrij: " + Texts.Size(Installer.QueryFreeSpace(folder));
        }

        void ShowProgress(double done)
        {
            bar.Value = (int)(Math.Min(1, done) * 1000);
            if (running == null || !running.Cancel) status.Text = (int)(Math.Min(1, done) * 100) + "%";
        }

        void ChooseFolder()
        {
            using (FolderBrowserDialog dialog = new FolderBrowserDialog())
            {
                dialog.Description = "Kies de map voor " + Texts.GameName + ".";
                if (dialog.ShowDialog(this) != DialogResult.OK) return;
                folder = dialog.SelectedPath;
                if (!IsSuitable(folder)) folder = Path.Combine(folder, "Hoogland City");
                ShowFolder();
            }
        }

        // Never mix the game with files of the player.
        static bool IsSuitable(string folder)
        {
            try
            {
                return Path.GetDirectoryName(folder) != null && (new Installer(folder).IsInstalled || Installer.IsFreeFolder(folder));
            }
            catch (UnauthorizedAccessException) { return false; }
            catch (IOException) { return false; }
        }

        void StartInstall()
        {
            bool onDesktop = desktop.Checked;
            Run(delegate { return Jobs.Install(running, package, true, onDesktop, true); });
        }

        void StartUninstall() { Run(delegate { return Jobs.Uninstall(running); }); }

        void Run(Func<Result> job)
        {
            ShowProgressPage(0);
            running = new Installer(folder);
            running.Progress = delegate(double done) { BeginInvoke((Action)delegate { ShowProgress(done); }); };
            Thread thread = new Thread((ThreadStart)delegate
            {
                Result result = job();
                BeginInvoke((Action)delegate
                {
                    running = null;
                    if (result.Kind == Failure.None) ShowDonePage(result.Message); else ShowFailurePage(result);
                });
            });
            thread.SetApartmentState(ApartmentState.STA); // Needed for the shortcuts.
            thread.Start();
        }

        void Finish()
        {
            if (start.Checked)
            {
                ProcessStartInfo info = new ProcessStartInfo(Path.Combine(folder, Installer.GameExe));
                info.WorkingDirectory = folder;
                try { using (Process.Start(info)) { } }
                catch (System.ComponentModel.Win32Exception error)
                {
                    MessageBox.Show(this, Texts.Unexpected(error.Message), Texts.GameName, MessageBoxButtons.OK, MessageBoxIcon.Warning);
                }
            }
            Close();
        }

        // While files are being written, closing the window means cancelling. The job then ends by itself.
        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (running != null)
            {
                running.Cancel = true;
                secondary.Enabled = false;
                status.Text = "Bezig met stoppen...";
                e.Cancel = true;
            }
            base.OnFormClosing(e);
        }

        protected override void OnLoad(EventArgs e)
        {
            base.OnLoad(e);
            if (scale == 0) scale = MonitorScale();
            ApplyScale();
            CenterToScreen();
        }

        protected override void OnPaint(PaintEventArgs e)
        {
            base.OnPaint(e);
            Graphics g = e.Graphics;
            using (Brush side = new SolidBrush(SideColor)) g.FillRectangle(side, 0, 0, S(SideWidth), ClientSize.Height);
            g.InterpolationMode = InterpolationMode.HighQualityBicubic;
            g.PixelOffsetMode = PixelOffsetMode.HighQuality;
            g.DrawImage(coat, new Rectangle(S(31), S(105), S(128), S(180)));
            using (Pen line = new Pen(LineColor, S(1))) g.DrawLine(line, S(SideWidth), S(328), ClientSize.Width, S(328));
        }

        protected override void WndProc(ref Message m)
        {
            const int DpiChanged = 0x02E0;
            if (m.Msg == DpiChanged)
            {
                scale = ((int)(long)m.WParam & 0xFFFF) / 96f;
                Location = new Point(Marshal.ReadInt32(m.LParam), Marshal.ReadInt32(m.LParam, 4));
                ApplyScale();
                return;
            }
            base.WndProc(ref m);
        }

        public void ApplyScale()
        {
            ClientSize = new Size(S(LogicalSize.Width), S(LogicalSize.Height));
            foreach (Placed item in placed)
            {
                item.Control.Font = new Font(item.Bold ? "Segoe UI Semibold" : "Segoe UI", item.Font * scale, GraphicsUnit.Pixel);
                item.Control.Bounds = new Rectangle(S(item.Area.X), S(item.Area.Y), S(item.Area.Width), S(item.Area.Height));
            }
            Invalidate();
        }

        int S(int value) { return (int)Math.Round(value * scale); }

        T Add<T>(T control, int x, int y, int width, int height, float font, bool bold) where T : Control
        {
            placed.Add(new Placed { Control = control, Area = new Rectangle(x, y, width, height), Font = font, Bold = bold });
            Controls.Add(control);
            return control;
        }

        float MonitorScale()
        {
            try { return GetDpiForWindow(Handle) / 96f; }
            catch (EntryPointNotFoundException)
            {
                using (Graphics g = CreateGraphics()) return g.DpiX / 96f;
            }
        }

        static Stream Resource(string name) { return Assembly.GetExecutingAssembly().GetManifestResourceStream(name); }

        [DllImport("user32.dll")]
        static extern int GetDpiForWindow(IntPtr window);
    }
}
