using System;
using System.Collections.Generic;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

namespace HooglandSetup
{
    enum Failure { None = 0, Unexpected = 1, Cancelled = 2, GameRunning = 3, DiskFull = 4, NoAccess = 5, Damaged = 6, BadFolder = 7 }

    class SetupException : Exception
    {
        public readonly Failure Kind;
        public SetupException(Failure kind, string message) : base(message) { Kind = kind; }
    }

    // Installs and removes files in one folder. Only touches the files named in its own list.
    //
    // Installing: everything is unpacked and checked under temporary names first. Then each old file
    // is renamed to *.hcold and the new one takes its place. The file list goes first and its backup is
    // removed first, so a backup of the list means that an earlier swap did not finish.
    class Installer
    {
        public const string GameExe = "HooglandCity.exe";
        public const string Launcher = "HooglandLauncher.exe";
        public const string Uninstaller = "Uninstall.exe";
        public const string ListFile = "installed-files.txt";
        const string NewSuffix = ".hcnew";
        const string OldSuffix = ".hcold";
        const long SpareSpace = 50L * 1024 * 1024;

        public readonly string Folder;
        public Action<double> Progress = delegate { };
        public volatile bool Cancel;
        public Func<string, long> FreeSpace = QueryFreeSpace; // Replaced in tests.
        public Action<string> BeforeSwap = delegate { };      // Used in tests to fail halfway.

        public Installer(string folder) { Folder = Path.GetFullPath(folder); }

        public bool IsInstalled { get { return File.Exists(InFolder(ListFile)); } }

        // Version of the installed game, or null.
        public string InstalledVersion
        {
            get { return IsInstalled ? File.ReadAllLines(InFolder(ListFile))[0] : null; }
        }

        // True when the game exe cannot be opened for writing, which mostly means that it runs.
        public bool GameRunning
        {
            get
            {
                string exe = InFolder(GameExe);
                if (!File.Exists(exe)) return false;
                try { using (new FileStream(exe, FileMode.Open, FileAccess.ReadWrite, FileShare.None)) return false; }
                catch (IOException error) { if (IsSharing(error)) return true; throw; }
            }
        }

        // An update renames a running launcher to *.hcold: Windows allows renaming a running program, but not
        // removing it. The next start of the new launcher removes that copy. A backup of the list means an
        // unfinished swap whose backups are still needed, so then nothing is touched.
        public void RemoveOldLauncher()
        {
            if (!File.Exists(InFolder(ListFile + OldSuffix))) TryDelete(InFolder(Launcher + OldSuffix));
        }

        public static bool IsFreeFolder(string folder)
        {
            if (!Directory.Exists(folder)) return true;
            foreach (string entry in Directory.GetFileSystemEntries(folder))
                if (!entry.EndsWith(NewSuffix, StringComparison.OrdinalIgnoreCase)) return false;
            return true;
        }

        public void Install(Package package)
        {
            List<string> created = new List<string>();
            List<string> names = new List<string> { ListFile };
            foreach (PackedFile file in package.Files) names.Add(CheckedName(file.Name));
            names.Add(Uninstaller);
            try
            {
                if (File.Exists(Folder)) throw new SetupException(Failure.BadFolder, Texts.BadFolder);
                RestoreUnfinishedSwap();
                if (!IsInstalled && !IsFreeFolder(Folder)) throw new SetupException(Failure.BadFolder, Texts.BadFolder);
                CreateFolder(Folder, created);
                CheckNotRunning();
                if (FreeSpace(Folder) < package.TotalSize + SpareSpace)
                    throw new SetupException(Failure.DiskFull, Texts.DiskFull(package.TotalSize + SpareSpace));

                long before = 0;
                foreach (PackedFile file in package.Files)
                {
                    package.Extract(file, InFolder(file.Name + NewSuffix), delegate(long done)
                    {
                        StopIfCancelled();
                        Progress((double)(before + done) / package.TotalSize);
                    });
                    before += file.Size;
                }
                WriteStub(package, InFolder(Uninstaller + NewSuffix));
                List<string> lines = new List<string> { package.Version };
                lines.AddRange(names);
                File.WriteAllLines(InFolder(ListFile + NewSuffix), lines, Encoding.UTF8);
                StopIfCancelled();
                CheckNotRunning();
                Swap(names);
            }
            catch (Exception error)
            {
                foreach (string name in names) TryDelete(InFolder(name + NewSuffix));
                for (int i = created.Count - 1; i >= 0; i--) TryRemoveFolder(created[i]);
                throw Explain(error);
            }
        }

        // Removes the installed files. Uninstall.exe may be the running program: then the caller removes it later.
        // When a file cannot be removed the list stays, so that the user can try again.
        public void Uninstall()
        {
            try
            {
                RestoreUnfinishedSwap();
                if (!IsInstalled) return;
                CheckNotRunning();
                List<string> names = InstalledFiles();
                for (int i = 0; i < names.Count; i++)
                {
                    if (names[i] != ListFile && names[i] != Uninstaller) File.Delete(InFolder(names[i]));
                    TryDelete(InFolder(names[i] + OldSuffix));
                    Progress((i + 1.0) / names.Count);
                }
                // Left by a setup that was killed, possibly of a version with other files.
                foreach (string file in Directory.GetFiles(Folder, "*" + NewSuffix)) TryDelete(file);
                File.Delete(InFolder(ListFile));
            }
            catch (Exception error) { throw Explain(error); }
        }

        void Swap(List<string> names)
        {
            List<string> old = IsInstalled ? InstalledFiles() : new List<string>();
            List<string> all = new List<string>(names);
            foreach (string name in old) if (!all.Contains(name)) all.Add(name);
            foreach (string name in names)
                if (!old.Contains(name) && File.Exists(InFolder(name))) throw new SetupException(Failure.BadFolder, Texts.BadFolder);
            List<string> backups = new List<string>();
            List<string> placed = new List<string>();
            try
            {
                foreach (string name in all)
                {
                    BeforeSwap(name);
                    string path = InFolder(name);
                    if (File.Exists(path))
                    {
                        TryDelete(path + OldSuffix);
                        File.Move(path, path + OldSuffix);
                        backups.Add(name);
                    }
                    if (!names.Contains(name)) continue;
                    File.Move(path + NewSuffix, path);
                    placed.Add(name);
                }
            }
            catch
            {
                foreach (string name in placed) File.Delete(InFolder(name));
                // The list goes last: while its backup exists a next run can finish this repair.
                backups.Reverse();
                foreach (string name in backups) File.Move(InFolder(name + OldSuffix), InFolder(name));
                throw;
            }
            // Without the first step (the list) the backups must stay complete.
            foreach (string name in backups)
                if (!TryDelete(InFolder(name + OldSuffix)) && name == ListFile) return;
        }

        // Puts the old version back when the PC stopped in the middle of an earlier swap.
        void RestoreUnfinishedSwap()
        {
            string backup = InFolder(ListFile + OldSuffix);
            if (!File.Exists(backup)) return;
            List<string> old = ReadList(backup);
            foreach (string name in old)
            {
                string path = InFolder(name);
                if (name == ListFile || !File.Exists(path + OldSuffix)) continue;
                File.Delete(path);
                File.Move(path + OldSuffix, path);
            }
            if (IsInstalled)
                foreach (string name in InstalledFiles()) if (!old.Contains(name)) File.Delete(InFolder(name));
            File.Copy(backup, InFolder(ListFile), true);
            File.Delete(backup);
        }

        List<string> InstalledFiles() { return ReadList(InFolder(ListFile)); }

        static List<string> ReadList(string path)
        {
            List<string> names = new List<string>();
            string[] lines = File.ReadAllLines(path);
            for (int i = 1; i < lines.Length; i++) if (lines[i].Length > 0) names.Add(CheckedName(lines[i]));
            return names;
        }

        // All files sit directly in the folder, so a name with a path in it is never ours.
        static string CheckedName(string name)
        {
            if (name.Length == 0 || name == "." || name == ".." || name.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0)
                throw new DamagedPackageException();
            return name;
        }

        string InFolder(string name) { return Path.Combine(Folder, name); }

        void StopIfCancelled()
        {
            if (Cancel) throw new SetupException(Failure.Cancelled, Texts.Cancelled);
        }

        // Windows refuses write access to a program that is running.
        void CheckNotRunning()
        {
            string exe = InFolder(GameExe);
            for (int attempt = 0; File.Exists(exe); attempt++)
            {
                try
                {
                    using (new FileStream(exe, FileMode.Open, FileAccess.ReadWrite, FileShare.None)) return;
                }
                catch (IOException error)
                {
                    if (!IsSharing(error)) throw;
                    // A virus scanner can also hold the file for a moment.
                    if (attempt == 4) throw new SetupException(Failure.GameRunning, Texts.GameRunning);
                    Thread.Sleep(250);
                }
            }
        }

        static void CreateFolder(string folder, List<string> created)
        {
            if (Directory.Exists(folder)) return;
            string parent = Path.GetDirectoryName(folder);
            if (parent != null) CreateFolder(parent, created);
            Directory.CreateDirectory(folder);
            created.Add(folder);
        }

        static void WriteStub(Package package, string target)
        {
            int length = (int)package.StubLength;
            byte[] code = new byte[length];
            using (FileStream input = File.OpenRead(package.SetupExe))
                for (int done = 0; done < length; )
                {
                    int read = input.Read(code, done, length - done);
                    if (read == 0) throw new DamagedPackageException();
                    done += read;
                }
            File.WriteAllBytes(target, code);
        }

        static SetupException Explain(Exception error)
        {
            SetupException known = error as SetupException;
            if (known != null) return known;
            if (error is DamagedPackageException) return new SetupException(Failure.Damaged, Texts.Damaged);
            if (error is UnauthorizedAccessException) return new SetupException(Failure.NoAccess, Texts.NoAccess);
            int code = Marshal.GetHRForException(error) & 0xFFFF;
            if (error is IOException && (code == 112 || code == 39)) return new SetupException(Failure.DiskFull, Texts.DiskFull(0));
            if (error is IOException && IsSharing(error)) return new SetupException(Failure.GameRunning, Texts.FileInUse);
            return new SetupException(Failure.Unexpected, Texts.Unexpected(error.Message));
        }

        static bool IsSharing(Exception error)
        {
            int code = Marshal.GetHRForException(error) & 0xFFFF;
            return code == 32 || code == 33;
        }

        static bool TryDelete(string path)
        {
            try { File.Delete(path); return true; }
            catch (IOException) { return false; }
            catch (UnauthorizedAccessException) { return false; }
        }

        // Fails without harm when the folder is not empty.
        static void TryRemoveFolder(string path)
        {
            try { Directory.Delete(path, false); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }

        public static long QueryFreeSpace(string folder)
        {
            while (!Directory.Exists(folder) && Path.GetDirectoryName(folder) != null) folder = Path.GetDirectoryName(folder);
            long free, total, all;
            return GetDiskFreeSpaceEx(folder, out free, out total, out all) ? free : long.MaxValue;
        }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern bool GetDiskFreeSpaceEx(string folder, out long free, out long total, out long all);
    }
}
