using System;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

namespace HooglandSetup
{
    // HooglandLauncher.exe sits next to the installed game and is what the shortcuts start. It installs the
    // newest release from GitHub when there is one and then starts the game. Without a network, or when
    // anything fails, it starts the installed game. Exit code 0 means the game was started.
    //   /releases=<url>   other address for the newest release, for tests
    //   anything else     passed on to the game
    //
    // The launcher runs from the folder that the update replaces. That works because the setup renames each
    // old file before it puts the new one in place, and Windows allows renaming a running program. The old
    // launcher goes on as *.hcold and the next start removes it (Installer.RemoveOldLauncher).
    static class LauncherProgram
    {
        [STAThread]
        static int Main(string[] args)
        {
            string folder = Path.GetDirectoryName(Application.ExecutablePath);
            string releases = Updater.LatestUrl;
            StringBuilder game = new StringBuilder();
            foreach (string arg in args)
            {
                if (arg.StartsWith("/releases=", StringComparison.OrdinalIgnoreCase)) { releases = arg.Substring(10); continue; }
                if (game.Length > 0) game.Append(' ');
                game.Append(arg.IndexOfAny(new[] { ' ', '\t', '"' }) >= 0 ? "\"" + arg.Replace("\"", "\\\"") + "\"" : arg);
            }
            // The current folder would otherwise stay locked while this program runs.
            Directory.SetCurrentDirectory(Environment.SystemDirectory);
            Application.EnableVisualStyles();

            bool first;
            using (new Mutex(true, @"Local\HooglandCityLauncher", out first))
            {
                if (!first) return 0; // Started twice: the first one starts the game.
                Updater updater = new Updater(folder) { ReleasesUrl = releases };
                using (LauncherForm form = new LauncherForm(updater, game.ToString()))
                {
                    Application.Run(form);
                    return form.GameStarted ? 0 : 1;
                }
            }
        }
    }

    // A small window that shows what happens. Positions are in units of 1/96 inch, scaled to the monitor.
    class LauncherForm : Form
    {
        static readonly Color SoftText = Color.FromArgb(95, 95, 95);

        readonly Updater updater;
        readonly string gameArguments;
        readonly Label title, status;
        readonly ProgressBar bar;
        readonly Button cancel;
        float scale = 1;
        int shownProgress = -1;
        bool busy = true, installing;
        public bool GameStarted;

        public LauncherForm(Updater updater, string gameArguments)
        {
            this.updater = updater;
            this.gameArguments = gameArguments;
            Text = Texts.GameName;
            AutoScaleMode = AutoScaleMode.None;
            FormBorderStyle = FormBorderStyle.FixedSingle;
            MaximizeBox = false;
            MinimizeBox = true;
            StartPosition = FormStartPosition.Manual;
            BackColor = Color.White;
            Stream icon = Assembly.GetExecutingAssembly().GetManifestResourceStream("icon.ico");
            if (icon != null) Icon = new Icon(icon);

            title = new Label { Text = Texts.Starting, UseMnemonic = false };
            status = new Label { Text = Texts.Checking, UseMnemonic = false, ForeColor = SoftText };
            bar = new ProgressBar { Maximum = 1000, Style = ProgressBarStyle.Marquee, MarqueeAnimationSpeed = 30 };
            cancel = new Button { Text = "Annuleren", Visible = false, UseVisualStyleBackColor = true };
            cancel.Click += delegate { StopDownload(); };
            Controls.AddRange(new Control[] { title, status, bar, cancel });
            CancelButton = cancel;

            updater.Downloading = delegate(LaunchResult result)
            {
                BeginInvoke((Action)delegate
                {
                    status.Text = Texts.Downloading(result.Latest);
                    bar.Style = ProgressBarStyle.Continuous;
                    bar.Value = 0;
                    cancel.Visible = true;
                });
            };
            updater.Progress = delegate(long done, long total)
            {
                int value = total > 0 ? (int)(Math.Min(1.0, (double)done / total) * 1000) : 0;
                if (value == shownProgress) return; // Not a message for every 64 kB.
                shownProgress = value;
                BeginInvoke((Action)delegate { bar.Value = value; });
            };
            updater.Installing = delegate
            {
                BeginInvoke((Action)delegate
                {
                    installing = true;
                    status.Text = Texts.Installing;
                    bar.Style = ProgressBarStyle.Marquee;
                    cancel.Visible = false;
                });
            };
            updater.Notify = delegate(LaunchResult result)
            {
                Invoke((Action)delegate
                {
                    MessageBox.Show(this, Texts.UpdateFailed(result.Installed, result.Latest, result.SetupCode), Texts.GameName,
                        MessageBoxButtons.OK, MessageBoxIcon.Information);
                });
            };
        }

        void StopDownload()
        {
            if (installing) return;
            updater.Cancel = true;
            cancel.Enabled = false;
        }

        void Work()
        {
            string problem = null;
            try
            {
                updater.Launch(gameArguments);
                GameStarted = true;
            }
            catch (Exception error)
            {
                // Only starting the game itself can fail here, see Updater.Launch.
                problem = File.Exists(Path.Combine(updater.Folder, Installer.GameExe)) ? Texts.Unexpected(error.Message) : Texts.NoGame;
            }
            BeginInvoke((Action)delegate
            {
                if (problem != null) MessageBox.Show(this, problem, Texts.GameName, MessageBoxButtons.OK, MessageBoxIcon.Warning);
                busy = false;
                Close();
            });
        }

        protected override void OnShown(EventArgs e)
        {
            base.OnShown(e);
            Thread worker = new Thread(Work);
            worker.IsBackground = true;
            worker.Start();
        }

        // Closing the window during the download means: play the version you have.
        protected override void OnFormClosing(FormClosingEventArgs e)
        {
            if (busy)
            {
                StopDownload();
                e.Cancel = true;
            }
            base.OnFormClosing(e);
        }

        protected override void OnLoad(EventArgs e)
        {
            base.OnLoad(e);
            try { scale = GetDpiForWindow(Handle) / 96f; }
            catch (EntryPointNotFoundException)
            {
                using (Graphics g = CreateGraphics()) scale = g.DpiX / 96f;
            }
            ApplyScale();
            CenterToScreen();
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

        void ApplyScale()
        {
            ClientSize = new Size(S(420), S(146));
            Place(title, 24, 20, 372, 30, 18, true);
            Place(status, 25, 54, 372, 20, 12, false);
            Place(bar, 26, 80, 368, 16, 12, false);
            Place(cancel, 294, 106, 100, 28, 13, false);
        }

        void Place(Control control, int x, int y, int width, int height, float font, bool bold)
        {
            control.Font = new Font(bold ? "Segoe UI Semibold" : "Segoe UI", font * scale, GraphicsUnit.Pixel);
            control.Bounds = new Rectangle(S(x), S(y), S(width), S(height));
        }

        int S(int value) { return (int)Math.Round(value * scale); }

        [DllImport("user32.dll")]
        static extern int GetDpiForWindow(IntPtr window);
    }
}
