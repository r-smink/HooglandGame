using System;
using System.IO;
using System.Threading;
using System.Windows.Forms;

namespace HooglandSetup
{
    // One program with two jobs. With the game inside it installs. The copy without the game is put
    // next to the installed game as Uninstall.exe. The shortcuts start HooglandLauncher.exe (see Launcher.cs),
    // which is packed like a game file, so an update over an older installation switches them to it.
    //   /silent          no window, the result is the exit code (see Failure)
    //   /dir=<folder>    install folder
    //   /noshortcuts     no shortcuts
    //   /noregister      no entry in the Windows list of apps
    //   /uninstall       remove the game that sits next to this program
    static class Program
    {
        [STAThread]
        static int Main(string[] args)
        {
            bool silent = false, shortcuts = true, register = true, uninstall = false;
            string folder = null;
            foreach (string arg in args)
            {
                string option = arg.ToLowerInvariant();
                if (option == "/silent") silent = true;
                else if (option == "/noshortcuts") shortcuts = false;
                else if (option == "/noregister") register = false;
                else if (option == "/uninstall") uninstall = true;
                else if (option.StartsWith("/dir=") && arg.Length > 5) folder = Path.GetFullPath(arg.Substring(5).Trim('"'));
                else return (int)Failure.Unexpected;
            }
            string exe = Application.ExecutablePath;
            string home = Path.GetDirectoryName(exe);
            // The current folder would otherwise stay locked while this program runs.
            Directory.SetCurrentDirectory(Environment.SystemDirectory);
            Application.EnableVisualStyles();

            bool first;
            using (new Mutex(true, @"Local\HooglandCitySetup", out first))
            {
                if (!first) return Stop(silent, Failure.Unexpected, Texts.AlreadyOpen);
                if (!Environment.Is64BitOperatingSystem) return Stop(silent, Failure.Unexpected, Texts.NotSupported);
                Package package;
                try { package = Package.Open(exe); }
                catch (Exception error)
                {
                    if (!(error is DamagedPackageException || error is IOException)) throw;
                    return Stop(silent, Failure.Damaged, Texts.Damaged);
                }
                if (package == null && (uninstall || File.Exists(Path.Combine(home, Installer.ListFile))))
                {
                    if (silent) return (int)Jobs.Uninstall(new Installer(home)).Kind;
                    Application.Run(new SetupForm(null, home, 0));
                    return 0;
                }
                if (package == null || uninstall) return Stop(silent, Failure.Damaged, Texts.Damaged);

                if (folder == null) folder = WindowsEntries.RegisteredFolder ?? WindowsEntries.DefaultFolder;
                // Like the window: an update keeps the choice for a desktop shortcut that the player made before.
                bool desktop = shortcuts && (!new Installer(folder).IsInstalled || WindowsEntries.HasDesktopLink);
                if (silent) return (int)Jobs.Install(new Installer(folder), package, shortcuts, desktop, register).Kind;
                Application.Run(new SetupForm(package, folder, 0));
                return 0;
            }
        }

        static int Stop(bool silent, Failure kind, string message)
        {
            if (!silent) MessageBox.Show(message, Texts.GameName, MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return (int)kind;
        }
    }

    class Result
    {
        public Failure Kind;
        public string Message = "";
    }

    // The complete jobs, shared by the window and the silent mode.
    static class Jobs
    {
        public static Result Install(Installer installer, Package package, bool startMenu, bool desktop, bool register)
        {
            Result result = new Result();
            try
            {
                string other = WindowsEntries.RegisteredFolder;
                if (register && other != null && !WindowsEntries.SamePath(other, installer.Folder))
                    throw new SetupException(Failure.BadFolder, Texts.ElsewhereInstalled);
                installer.Install(package);
                if (register) WindowsEntries.Register(installer.Folder, package.Version, package.TotalSize + package.StubLength);
                if (startMenu && !WindowsEntries.CreateLinks(installer.Folder, desktop)) result.Message = Texts.ShortcutFailed;
            }
            catch (Exception error) { Fill(result, error); }
            return result;
        }

        public static Result Uninstall(Installer installer)
        {
            Result result = new Result();
            try
            {
                installer.Uninstall();
                WindowsEntries.Remove(installer.Folder);
                WindowsEntries.RemoveAfterExit(installer.Folder);
            }
            catch (Exception error) { Fill(result, error); }
            return result;
        }

        static void Fill(Result result, Exception error)
        {
            SetupException known = error as SetupException;
            result.Kind = known != null ? known.Kind : Failure.Unexpected;
            result.Message = known != null ? known.Message : Texts.Unexpected(error.Message);
        }
    }
}
