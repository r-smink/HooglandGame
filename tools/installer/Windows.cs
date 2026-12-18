using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Runtime.InteropServices.ComTypes;
using System.Text;
using Microsoft.Win32;

namespace HooglandSetup
{
    // Shortcuts and the entry in the Windows list of apps, for the current user only.
    static class WindowsEntries
    {
        const string KeyPath = @"Software\Microsoft\Windows\CurrentVersion\Uninstall\HooglandCity";
        const string Publisher = "Hoogland City";
        const string LinkName = Texts.GameName + ".lnk";

        public static string DefaultFolder
        {
            get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs", "Hoogland City"); }
        }

        public static string SavedGames
        {
            get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.ApplicationData), "Godot", "app_userdata", "Hoogland City"); }
        }

        // Tests put the shortcuts in this folder instead of on the desktop and in the start menu.
        public static string TestLinkFolder { get; set; }

        public static string DesktopLink { get { return Path.Combine(LinkFolder(Environment.SpecialFolder.DesktopDirectory, "desktop"), LinkName); } }
        public static string StartMenuLink { get { return Path.Combine(LinkFolder(Environment.SpecialFolder.Programs, "programs"), LinkName); } }

        static string LinkFolder(Environment.SpecialFolder folder, string test)
        {
            return TestLinkFolder != null ? Path.Combine(TestLinkFolder, test) : Environment.GetFolderPath(folder);
        }

        // Shortcuts start the launcher, which updates the game first. Without one (an older package) the game itself.
        public static string LinkTargetIn(string folder)
        {
            string launcher = Path.Combine(folder, Installer.Launcher);
            return File.Exists(launcher) ? launcher : Path.Combine(folder, Installer.GameExe);
        }

        // Folder of the registered installation that still exists, or null.
        public static string RegisteredFolder
        {
            get
            {
                string folder = ReadLocation();
                return folder != null && File.Exists(Path.Combine(folder, Installer.ListFile)) ? folder : null;
            }
        }

        public static void Register(string folder, string version, long size)
        {
            string uninstall = "\"" + Path.Combine(folder, Installer.Uninstaller) + "\" /uninstall";
            using (RegistryKey key = Registry.CurrentUser.CreateSubKey(KeyPath))
            {
                key.SetValue("DisplayName", Texts.GameName);
                key.SetValue("DisplayVersion", version);
                key.SetValue("DisplayIcon", Path.Combine(folder, Installer.GameExe) + ",0");
                key.SetValue("Publisher", Publisher);
                key.SetValue("InstallLocation", folder);
                key.SetValue("InstallDate", DateTime.Now.ToString("yyyyMMdd"));
                key.SetValue("EstimatedSize", (int)(size / 1024), RegistryValueKind.DWord);
                key.SetValue("UninstallString", uninstall);
                key.SetValue("QuietUninstallString", uninstall + " /silent");
                key.SetValue("NoModify", 1, RegistryValueKind.DWord);
                key.SetValue("NoRepair", 1, RegistryValueKind.DWord);
            }
        }

        public static bool HasDesktopLink { get { return File.Exists(DesktopLink); } }

        // Returns false when Windows refused, for example through protection of the desktop folder.
        public static bool CreateLinks(string folder, bool desktop)
        {
            bool ok = CreateLink(StartMenuLink, folder);
            return (!desktop || CreateLink(DesktopLink, folder)) && ok;
        }

        // Removes only what belongs to the installation in this folder.
        public static void Remove(string folder)
        {
            foreach (string link in new[] { DesktopLink, StartMenuLink })
                if (File.Exists(link) && IsOurs(LinkTarget(link), folder)) File.Delete(link);
            if (SamePath(ReadLocation(), folder)) Registry.CurrentUser.DeleteSubKeyTree(KeyPath, false);
        }

        public static bool SamePath(string a, string b)
        {
            return a != null && b != null && string.Equals(a.TrimEnd('\\'), b.TrimEnd('\\'), StringComparison.OrdinalIgnoreCase);
        }

        // A running program cannot remove itself, so a hidden command does that after it ends.
        // It removes one file, and the folder only when that is empty.
        public static void RemoveAfterExit(string folder)
        {
            const string command = "/d /c \"(for /l %i in (1,1,30) do @if exist \"%HC_FILE%\" (del /f /q \"%HC_FILE%\" & if exist \"%HC_FILE%\" ping -n 2 127.0.0.1)) >nul 2>&1 & rmdir \"%HC_DIR%\" >nul 2>&1\"";
            ProcessStartInfo start = new ProcessStartInfo(Path.Combine(Environment.SystemDirectory, "cmd.exe"), command);
            start.UseShellExecute = false;
            start.CreateNoWindow = true;
            start.WorkingDirectory = Environment.SystemDirectory;
            start.EnvironmentVariables["HC_FILE"] = Path.Combine(folder, Installer.Uninstaller);
            start.EnvironmentVariables["HC_DIR"] = folder;
            Process.Start(start).Dispose();
        }

        static string ReadLocation()
        {
            using (RegistryKey key = Registry.CurrentUser.OpenSubKey(KeyPath))
                return key == null ? null : key.GetValue("InstallLocation") as string;
        }

        static bool CreateLink(string link, string folder)
        {
            try
            {
                string target = LinkTargetIn(folder);
                string icon = Path.Combine(folder, Installer.GameExe);
                // Another program may use the same name: leave that shortcut alone.
                if (File.Exists(link) && !IsOurs(LinkTarget(link), null)) return false;
                Directory.CreateDirectory(Path.GetDirectoryName(link));
                IShellLink shell = (IShellLink)new ShellLink();
                shell.SetPath(target);
                shell.SetWorkingDirectory(folder);
                shell.SetIconLocation(icon, 0);
                ((IPersistFile)shell).Save(link, true);
                return true;
            }
            catch (Exception error)
            {
                if (error is COMException || error is IOException || error is UnauthorizedAccessException) return false;
                throw;
            }
        }

        // A shortcut to the game or the launcher, in `folder` or, when that is null, in any folder.
        static bool IsOurs(string target, string folder)
        {
            foreach (string name in new[] { Installer.GameExe, Installer.Launcher })
                if (folder != null ? SamePath(target, Path.Combine(folder, name)) : target.EndsWith("\\" + name, StringComparison.OrdinalIgnoreCase))
                    return true;
            return false;
        }

        public static string LinkTarget(string link)
        {
            IShellLink shell = (IShellLink)new ShellLink();
            StringBuilder path = new StringBuilder(1024);
            try
            {
                ((IPersistFile)shell).Load(link, 0);
                shell.GetPath(path, path.Capacity, IntPtr.Zero, 4);
            }
            catch (COMException) { }
            return path.ToString();
        }

        [ComImport, Guid("00021401-0000-0000-C000-000000000046")]
        class ShellLink { }

        // Only the order of the methods matters here, unused ones have no parameters.
        [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("000214F9-0000-0000-C000-000000000046")]
        interface IShellLink
        {
            void GetPath([Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder path, int size, IntPtr data, int flags);
            void GetIDList();
            void SetIDList();
            void GetDescription();
            void SetDescription();
            void GetWorkingDirectory();
            void SetWorkingDirectory([MarshalAs(UnmanagedType.LPWStr)] string folder);
            void GetArguments();
            void SetArguments();
            void GetHotkey();
            void SetHotkey();
            void GetShowCmd();
            void SetShowCmd();
            void GetIconLocation();
            void SetIconLocation([MarshalAs(UnmanagedType.LPWStr)] string path, int index);
            void SetRelativePath();
            void Resolve();
            void SetPath([MarshalAs(UnmanagedType.LPWStr)] string path);
        }
    }
}
