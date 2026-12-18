using System;
using System.Collections.Generic;
using System.Drawing;
using System.IO;
using System.Security.AccessControl;
using System.Security.Principal;
using System.Windows.Forms;

namespace HooglandSetup
{
    // InstallerTests.exe <empty work folder>          runs all cases with small made-up game files
    // InstallerTests.exe /window <folder> <setup>     presses the buttons of the real window, makes real entries
    // InstallerTests.exe /pictures <folder> <setup>   draws every page of the window to a png
    // InstallerTests.exe /launcher <folder> <setup>   runs the installed launcher against a local server, see LauncherTests.cs
    // InstallerTests.exe /sleep                       waits until killed, stands in for a running launcher
    static partial class InstallerTests
    {
        static string work, self, setup1, setup2;
        static int failures;

        [STAThread]
        static int Main(string[] args)
        {
            Application.EnableVisualStyles();
            self = Application.ExecutablePath;
            if (args[0] == "/pictures") { Pictures(args[1], args[2]); return 0; }
            if (args[0] == "/window") { Window(args[1], args[2]); return failures; }
            if (args[0] == "/launcher") { RealLauncher(args[1], args[2]); return failures; }
            if (args[0] == "/sleep") { System.Threading.Thread.Sleep(System.Threading.Timeout.Infinite); return 0; }
            work = Path.GetFullPath(args[0]);
            setup1 = MakeSetup("1.0.0", 1, "HooglandCity.exe", "HooglandCity.pck", "old.dll");
            setup2 = MakeSetup("2.0.0", 2, "HooglandCity.exe", "HooglandCity.pck", "new.dll");

            Case("fresh install", delegate(string dir)
            {
                Install(dir, setup1);
                Check(Content(dir) == Expected(1), Content(dir));
                Check(new Installer(dir).InstalledVersion == "1.0.0", "version");
            });
            Case("update keeps other files", delegate(string dir)
            {
                Install(dir, setup1);
                File.WriteAllText(Path.Combine(dir, "mine.txt"), "x");
                Install(dir, setup2);
                Check(Content(dir) == Expected(2).Replace("new.dll", "mine.txt new.dll"), Content(dir));
            });
            Case("failure at every step of the swap", delegate(string dir)
            {
                Install(dir, setup1);
                string before = Hashes(dir);
                for (int step = 0; step < 6; step++)
                {
                    int count = 0;
                    Installer installer = new Installer(dir);
                    installer.BeforeSwap = delegate { if (count++ == step) throw new IOException("test"); };
                    Expect(Failure.Unexpected, installer, setup2);
                    Check(Hashes(dir) == before, "old version changed at step " + step);
                }
            });
            Case("power loss at every step of the swap", delegate(string dir)
            {
                Install(dir, setup1);
                string before = Hashes(dir);
                int step = 0;
                Installer installer = new Installer(dir);
                installer.BeforeSwap = delegate { CopyFolder(dir, dir + "-" + step); CopyFolder(dir, dir + "-u" + step); step++; };
                installer.Install(Package.Open(setup2));
                Check(step == 6, "steps " + step);
                for (int i = 0; i < step; i++)
                {
                    Installer cancelled = new Installer(dir + "-" + i) { Cancel = true };
                    Expect(Failure.Cancelled, cancelled, setup2);
                    Check(Hashes(dir + "-" + i) == before, "not repaired after step " + i);
                    Install(dir + "-" + i, setup2);
                    Check(Content(dir + "-" + i) == Expected(2), Content(dir + "-" + i));
                    new Installer(dir + "-u" + i).Uninstall();
                    Check(Content(dir + "-u" + i) == "Uninstall.exe ", "left after step " + i + ": " + Content(dir + "-u" + i));
                }
            });
            Case("cancel halfway", delegate(string dir)
            {
                Installer installer = new Installer(Path.Combine(dir, "deep", "er"));
                installer.Progress = delegate(double done) { if (done > 0.4) installer.Cancel = true; };
                Expect(Failure.Cancelled, installer, setup1);
                Check(!Directory.Exists(dir), "folder left");
                Install(dir, setup1);
                string before = Hashes(dir);
                installer = new Installer(dir);
                installer.Progress = delegate(double done) { if (done > 0.4) installer.Cancel = true; };
                Expect(Failure.Cancelled, installer, setup2);
                Check(Hashes(dir) == before, "old version changed");
            });
            Case("disk full", delegate(string dir)
            {
                Expect(Failure.DiskFull, new Installer(dir) { FreeSpace = delegate { return 1000; } }, setup1);
                Check(!Directory.Exists(dir), "folder left");
            });
            Case("game is running", delegate(string dir)
            {
                Install(dir, setup1);
                string before = Hashes(dir);
                using (File.Open(Path.Combine(dir, "HooglandCity.exe"), FileMode.Open, FileAccess.Read, FileShare.Read))
                {
                    Expect(Failure.GameRunning, new Installer(dir), setup2);
                    Failure kind = Failure.None;
                    try { new Installer(dir).Uninstall(); } catch (SetupException error) { kind = error.Kind; }
                    Check(kind == Failure.GameRunning, "uninstall gave " + kind);
                }
                Check(Hashes(dir) == before, "old version changed");
            });
            Case("no write rights", delegate(string dir)
            {
                Directory.CreateDirectory(dir);
                DirectoryInfo info = new DirectoryInfo(dir);
                FileSystemAccessRule deny = new FileSystemAccessRule(WindowsIdentity.GetCurrent().User,
                    FileSystemRights.CreateFiles | FileSystemRights.CreateDirectories, AccessControlType.Deny);
                DirectorySecurity security = info.GetAccessControl();
                security.AddAccessRule(deny);
                info.SetAccessControl(security);
                try
                {
                    Expect(Failure.NoAccess, new Installer(dir), setup1);
                    Expect(Failure.NoAccess, new Installer(Path.Combine(dir, "sub")), setup1);
                }
                finally
                {
                    security.RemoveAccessRule(deny);
                    info.SetAccessControl(security);
                }
            });
            Case("folder with files of the player", delegate(string dir)
            {
                Directory.CreateDirectory(dir);
                File.WriteAllText(Path.Combine(dir, "HooglandCity.pck"), "mine");
                Expect(Failure.BadFolder, new Installer(dir), setup1);
                Check(File.ReadAllText(Path.Combine(dir, "HooglandCity.pck")) == "mine", "file changed");
                // A file of the player with the name of a new game file.
                Directory.Delete(dir, true);
                Install(dir, setup1);
                File.WriteAllText(Path.Combine(dir, "new.dll"), "mine");
                string before = Hashes(dir);
                Expect(Failure.BadFolder, new Installer(dir), setup2);
                Check(Hashes(dir) == before, "folder changed");
            });
            Case("uninstall", delegate(string dir)
            {
                Install(dir, setup1);
                File.WriteAllText(Path.Combine(dir, "mine.txt"), "x");
                new Installer(dir).Uninstall();
                Check(Content(dir) == "Uninstall.exe mine.txt ", Content(dir));
            });
            Case("file list with a path outside the folder", delegate(string dir)
            {
                Install(dir, setup1);
                string victim = dir + "-victim.txt";
                File.WriteAllText(victim, "x");
                File.AppendAllText(Path.Combine(dir, Installer.ListFile), "..\\" + Path.GetFileName(victim) + "\r\n");
                try { new Installer(dir).Uninstall(); Check(false, "accepted"); } catch (SetupException) { }
                Check(File.Exists(victim), "file outside removed");
            });
            Case("damaged package", delegate(string dir)
            {
                byte[] good = File.ReadAllBytes(setup2);
                long start = Package.Open(setup2).StubLength;
                Install(dir, setup1);
                string before = Hashes(dir);
                foreach (long position in new[] { start + 2, start + 12, start + 30, start + 70, start + 2000, good.Length - 5L })
                {
                    byte[] bad = (byte[])good.Clone();
                    bad[position] ^= 0x10;
                    ExpectDamaged(dir, bad, "byte " + (position - start));
                }
                foreach (long length in new[] { start + 10, start + 100, good.Length - 1L })
                {
                    byte[] bad = new byte[length];
                    Array.Copy(good, bad, length);
                    ExpectDamaged(dir, bad, "length " + (length - start));
                }
                Check(Hashes(dir) == before, "old version changed");
            });
            LauncherCases();
            Console.WriteLine(failures == 0 ? "ALL PASSED" : failures + " FAILED");
            return failures;
        }

        static void Case(string name, Action<string> test)
        {
            int before = failures;
            try { test(Path.Combine(work, name)); }
            catch (Exception error) { Check(false, error.ToString()); }
            Console.WriteLine((failures == before ? "ok      " : "FAILED  ") + name);
        }

        static void Check(bool ok, string message)
        {
            if (ok) return;
            failures++;
            Console.WriteLine("  " + message);
        }

        static void Install(string dir, string setup) { new Installer(dir).Install(Package.Open(setup)); }

        static void Expect(Failure kind, Installer installer, string setup)
        {
            Failure got = Failure.None;
            try { installer.Install(Package.Open(setup)); }
            catch (SetupException error) { got = error.Kind; }
            Check(got == kind, "expected " + kind + ", got " + got);
        }

        static void ExpectDamaged(string dir, byte[] data, string label)
        {
            string file = Path.Combine(work, "damaged.exe");
            File.WriteAllBytes(file, data);
            bool refused = false;
            try { Install(dir, file); }
            catch (DamagedPackageException) { refused = true; }
            catch (SetupException error) { refused = error.Kind == Failure.Damaged; }
            Check(refused, "damage not noticed: " + label);
        }

        static string MakeSetup(string version, int seed, params string[] names)
        {
            string folder = Path.Combine(work, "source" + seed);
            Directory.CreateDirectory(folder);
            List<string> files = new List<string>();
            foreach (string name in names)
            {
                byte[] data = new byte[name.EndsWith(".pck") ? 40000000 : 5000];
                new Random(seed).NextBytes(data);
                // A launcher that can run: this program with the seed behind it, so each version differs.
                if (name == Installer.Launcher) { data = File.ReadAllBytes(self); Array.Resize(ref data, data.Length + 1); data[data.Length - 1] = (byte)seed; }
                files.Add(Path.Combine(folder, name));
                File.WriteAllBytes(files[files.Count - 1], data);
            }
            string setup = Path.Combine(work, "setup" + seed + ".exe");
            Package.Write(self, setup, version, files);
            return setup;
        }

        // Names in the folder, with the version of the content checked against the source.
        static string Content(string dir)
        {
            string result = "";
            string[] files = Directory.GetFiles(dir);
            Array.Sort(files, StringComparer.Ordinal);
            foreach (string file in files)
            {
                string name = Path.GetFileName(file);
                result += name;
                for (int seed = 1; seed <= 2; seed++)
                {
                    string source = Path.Combine(work, "source" + seed, name);
                    if (File.Exists(source) && Hash(source) == Hash(file)) result += ":" + seed;
                }
                result += " ";
            }
            return result;
        }

        static string Expected(int seed)
        {
            string game = "HooglandCity.exe:" + seed + " HooglandCity.pck:" + seed + " Uninstall.exe installed-files.txt ";
            return game + (seed == 1 ? "old.dll:1 " : "new.dll:2 ");
        }

        static string Hashes(string dir)
        {
            string result = "";
            foreach (string file in Directory.GetFiles(dir)) result += Path.GetFileName(file) + "=" + Hash(file) + "\n";
            return result;
        }

        static string Hash(string file)
        {
            using (System.Security.Cryptography.SHA256 sha = new System.Security.Cryptography.SHA256CryptoServiceProvider())
            using (FileStream stream = File.Open(file, FileMode.Open, FileAccess.Read, FileShare.ReadWrite))
                return BitConverter.ToString(sha.ComputeHash(stream));
        }

        static void CopyFolder(string from, string to)
        {
            Directory.CreateDirectory(to);
            foreach (string file in Directory.GetFiles(from)) File.Copy(file, Path.Combine(to, Path.GetFileName(file)));
        }

        // Cancels an installation halfway and then completes one.
        static void Window(string folder, string setup)
        {
            using (SetupForm form = new OffScreenForm(Package.Open(setup), folder, 1))
            {
                form.Show();
                Press(form, "Installeren");
                WaitFor(form, delegate { return Directory.Exists(folder); }, "start");
                Press(form, "Annuleren");
                WaitFor(form, delegate { return Title(form) == "Geannuleerd"; }, "cancelled page");
                Check(!Directory.Exists(folder) && WindowsEntries.RegisteredFolder == null, "something left after cancel");
                Press(form, "Opnieuw proberen");
                Press(form, "Installeren");
                WaitFor(form, delegate { return Title(form) == "Het spel is geïnstalleerd"; }, "done page");
                foreach (Control control in form.Controls) if (control.Text == "&Start het spel") ((CheckBox)control).Checked = false;
                Press(form, "Klaar");
                Check(!form.Visible, "window still open");
                Check(WindowsEntries.RegisteredFolder == folder, "not registered");
            }
            Console.WriteLine(failures == 0 ? "ok      buttons of the window" : "FAILED  buttons of the window");
        }

        static string Title(Form form) { return form.Controls[0].Text; }

        static void Press(Form form, string text)
        {
            foreach (Control control in form.Controls)
                if (control is Button && control.Visible && control.Text.Replace("&", "") == text) { ((Button)control).PerformClick(); return; }
            Check(false, "no button " + text + " on page " + Title(form));
        }

        static void WaitFor(Form form, Func<bool> ready, string what)
        {
            DateTime end = DateTime.Now.AddMinutes(2);
            while (!ready() && DateTime.Now < end) { Application.DoEvents(); System.Threading.Thread.Sleep(5); }
            Check(ready(), "no " + what + ", page " + Title(form));
        }

        static void Pictures(string folder, string setup)
        {
            Package package = Package.Open(setup);
            foreach (float scale in new[] { 1f, 2f })
            {
                string target = Path.Combine(folder, "window-" + (int)(scale * 100) + "-");
                Draw(target + "1-start.png", package, scale, delegate { });
                Draw(target + "2-progress.png", package, scale, delegate(SetupForm form) { form.ShowProgressPage(0.4); });
                Draw(target + "3-done.png", package, scale, delegate(SetupForm form) { form.ShowDonePage(""); });
                Draw(target + "4-running.png", package, scale, delegate(SetupForm form)
                {
                    form.ShowFailurePage(new Result { Kind = Failure.GameRunning, Message = Texts.GameRunning });
                });
                Draw(target + "5-remove.png", null, scale, delegate { });
                Draw(target + "6-removed.png", null, scale, delegate(SetupForm form) { form.ShowDonePage(""); });
            }
        }

        // Draws the window itself, off screen. Nothing of the desktop gets into the picture.
        static void Draw(string file, Package package, float scale, Action<SetupForm> page)
        {
            using (SetupForm form = new OffScreenForm(package, @"C:\Users\Speler\AppData\Local\Programs\Hoogland City", scale))
            {
                form.Show();
                page(form);
                form.Location = new Point(-20000, -20000);
                for (int i = 0; i < 40; i++) { Application.DoEvents(); System.Threading.Thread.Sleep(20); } // The bar moves slowly.
                using (Bitmap picture = new Bitmap(form.Width, form.Height))
                {
                    form.DrawToBitmap(picture, new Rectangle(Point.Empty, form.Size));
                    picture.Save(file);
                }
            }
        }

        class OffScreenForm : SetupForm
        {
            public OffScreenForm(Package package, string folder, float scale) : base(package, folder, scale)
            {
                ShowInTaskbar = false;
                Opacity = 0;
            }
            protected override bool ShowWithoutActivation { get { return true; } }
        }
    }
}
