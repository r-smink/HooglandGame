using System;
using System.Collections;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Web.Script.Serialization;

namespace HooglandSetup
{
    // The newest published setup, as GitHub describes it.
    class Release
    {
        public string Version;
        public string Url;
        public long Size;
        public string Sha256; // Lower case hex, or null when GitHub gave no digest.
    }

    enum LaunchOutcome { NoUpdate, Updated, Cancelled, Failed }

    class LaunchResult
    {
        public LaunchOutcome Outcome;
        public string Installed;  // Version before the update, or null.
        public string Latest;     // Version on GitHub, or null when that was not known in time.
        public int SetupCode;     // Exit code of the setup, see Failure.
    }

    // Brings the installed game up to the newest release and then starts it. Every failure ends in
    // starting the game that is installed. All outside effects are fields, so tests can replace them.
    class Updater
    {
        public const string LatestUrl = "https://api.github.com/repos/r-smink/HooglandGame/releases/latest";
        public const string AssetName = "GTA-Hoogland-Setup.exe";
        const string UserAgent = "HooglandCity-Launcher";

        public readonly string Folder;
        public string ReleasesUrl = LatestUrl;
        public int CheckTimeout = 4000;           // Milliseconds for the question to GitHub, connection included.
        public int SetupTimeout = 15 * 60 * 1000;
        public volatile bool Cancel;              // Stops the download.

        public Func<string, string> Fetch;                    // URL to text.
        public Func<Release, string, bool> Download;          // Release and target file. False when cancelled.
        public Func<string, string, int> RunSetup;            // Setup exe and arguments to exit code.
        public Action<string, string> StartGame;              // Folder and arguments.
        public Action<LaunchResult> Notify = delegate { };    // Only called when an update failed.
        public Action<LaunchResult> Downloading = delegate { };
        public Action<LaunchResult> Installing = delegate { };
        public Action<long, long> Progress = delegate { };    // Bytes done and total.

        public Updater(string folder)
        {
            Folder = Path.GetFullPath(folder);
            Fetch = HttpText;
            Download = HttpDownload;
            RunSetup = RunProcess;
            StartGame = StartProcess;
        }

        // The whole job of the launcher. `gameArguments` are passed on to the game.
        // Only a failure to start the game itself comes out as an exception.
        public LaunchResult Launch(string gameArguments)
        {
            LaunchResult result = new LaunchResult { Outcome = LaunchOutcome.NoUpdate };
            try { Update(result); }
            catch (Exception)
            {
                // Whatever went wrong in the update, the installed game must still start.
                if (result.Latest != null && result.Outcome == LaunchOutcome.NoUpdate) result.Outcome = LaunchOutcome.Failed;
                if (result.SetupCode == 0) result.SetupCode = (int)Failure.Unexpected;
            }
            if (result.Outcome == LaunchOutcome.Failed) Notify(result);
            StartGame(Folder, gameArguments);
            return result;
        }

        public LaunchResult Update()
        {
            LaunchResult result = new LaunchResult { Outcome = LaunchOutcome.NoUpdate };
            Update(result);
            return result;
        }

        void Update(LaunchResult result)
        {
            Installer installer = new Installer(Folder);
            try
            {
                installer.RemoveOldLauncher();
                result.Installed = installer.InstalledVersion;
            }
            catch (Exception error)
            {
                if (!(error is IOException || error is UnauthorizedAccessException || error is SetupException)) throw;
            }
            // Without a known version there is nothing to compare. A running game would block the setup.
            if (result.Installed == null || ParseVersion(result.Installed) == null || installer.GameRunning) return;

            Release release = CheckLatest();
            if (release == null) return;
            result.Latest = release.Version;
            if (CompareVersions(release.Version, result.Installed) <= 0) return;

            string setup = Path.Combine(Path.GetTempPath(), "HooglandCity-Setup-" + release.Version + ".exe");
            try
            {
                Downloading(result);
                bool done;
                try { done = Download(release, setup); }
                catch (Exception error)
                {
                    if (!IsTransient(error)) throw;
                    result.Outcome = LaunchOutcome.Failed;
                    result.SetupCode = (int)Failure.Damaged;
                    return;
                }
                if (!done || Cancel)
                {
                    result.Outcome = LaunchOutcome.Cancelled;
                    return;
                }
                if (!IsComplete(setup, release))
                {
                    result.Outcome = LaunchOutcome.Failed;
                    result.SetupCode = (int)Failure.Damaged;
                    return;
                }
                Installing(result);
                result.SetupCode = RunSetup(setup, SetupArguments());
                result.Outcome = result.SetupCode == 0 ? LaunchOutcome.Updated : LaunchOutcome.Failed;
                return;
            }
            finally { TryDelete(setup); TryDelete(setup + ".part"); }
        }

        // An update keeps the place in the Windows list of apps and the shortcuts as they are: an installation
        // that is not the registered one (for example a test copy) gets neither.
        public string SetupArguments()
        {
            string arguments = "/silent \"/dir=" + Folder + "\"";
            if (!WindowsEntries.SamePath(WindowsEntries.RegisteredFolder, Folder)) arguments += " /noregister /noshortcuts";
            return arguments;
        }

        // Null when GitHub gave no usable answer within the time limit.
        public Release CheckLatest()
        {
            Release found = null;
            Thread worker = new Thread((ThreadStart)delegate
            {
                try { found = ParseRelease(Fetch(ReleasesUrl)); }
                catch (Exception error) { if (!IsTransient(error)) throw; }
            });
            worker.IsBackground = true; // A request that hangs in a name lookup must not keep the launcher open.
            worker.Start();
            return worker.Join(CheckTimeout) ? found : null;
        }

        static bool IsTransient(Exception error)
        {
            return error is WebException || error is IOException || error is UnauthorizedAccessException
                || error is ArgumentException || error is InvalidOperationException || error is NotSupportedException
                || error is FormatException || error is InvalidCastException || error is OverflowException;
        }

        // The setup of the newest release, or null when the answer has none.
        public static Release ParseRelease(string json)
        {
            if (json == null) return null;
            JavaScriptSerializer serializer = new JavaScriptSerializer { MaxJsonLength = 8 * 1024 * 1024 };
            IDictionary<string, object> root = serializer.DeserializeObject(json) as IDictionary<string, object>;
            if (root == null || IsTrue(root, "draft") || IsTrue(root, "prerelease")) return null;
            string tag = Text(root, "tag_name");
            if (tag == null) return null;
            string version = tag.TrimStart('v', 'V');
            if (ParseVersion(version) == null) return null;
            object assets;
            if (!root.TryGetValue("assets", out assets) || !(assets is IEnumerable)) return null;
            foreach (object item in (IEnumerable)assets)
            {
                IDictionary<string, object> asset = item as IDictionary<string, object>;
                if (asset == null || !string.Equals(Text(asset, "name"), AssetName, StringComparison.OrdinalIgnoreCase)) continue;
                string state = Text(asset, "state");
                if (state != null && state != "uploaded") continue;
                string url = Text(asset, "browser_download_url");
                Uri uri;
                if (url == null || !Uri.TryCreate(url, UriKind.Absolute, out uri) || (uri.Scheme != "https" && uri.Scheme != "http")) continue;
                object size;
                if (!asset.TryGetValue("size", out size) || size == null) continue;
                Release release = new Release { Version = version, Url = url, Size = Convert.ToInt64(size) };
                if (release.Size <= 0) continue;
                string digest = Text(asset, "digest");
                if (digest != null && digest.StartsWith("sha256:", StringComparison.OrdinalIgnoreCase) && digest.Length == 7 + 64)
                    release.Sha256 = digest.Substring(7).ToLowerInvariant();
                return release;
            }
            return null;
        }

        static string Text(IDictionary<string, object> map, string key)
        {
            object value;
            return map.TryGetValue(key, out value) ? value as string : null;
        }

        static bool IsTrue(IDictionary<string, object> map, string key)
        {
            object value;
            return map.TryGetValue(key, out value) && value is bool && (bool)value;
        }

        // Numbers of a version like 1.2.3, or null. At most four parts.
        public static int[] ParseVersion(string version)
        {
            if (string.IsNullOrEmpty(version)) return null;
            string[] parts = version.Split('.');
            if (parts.Length > 4) return null;
            int[] numbers = new int[parts.Length];
            for (int i = 0; i < parts.Length; i++)
            {
                if (parts[i].Length == 0 || parts[i].Length > 9) return null;
                foreach (char c in parts[i]) if (c < '0' || c > '9') return null;
                numbers[i] = int.Parse(parts[i]);
            }
            return numbers;
        }

        // Compares as numbers, so 0.10.0 is newer than 0.9.0, and 1.2 equals 1.2.0. Unreadable is the oldest.
        public static int CompareVersions(string a, string b)
        {
            int[] x = ParseVersion(a), y = ParseVersion(b);
            if (x == null || y == null) return (x == null ? 0 : 1) - (y == null ? 0 : 1);
            for (int i = 0; i < Math.Max(x.Length, y.Length); i++)
            {
                int left = i < x.Length ? x[i] : 0, right = i < y.Length ? y[i] : 0;
                if (left != right) return left < right ? -1 : 1;
            }
            return 0;
        }

        // The size must match, and the hash too when GitHub gave one.
        public static bool IsComplete(string file, Release release)
        {
            if (!File.Exists(file) || new FileInfo(file).Length != release.Size) return false;
            if (release.Sha256 == null) return true;
            using (SHA256 sha = new SHA256CryptoServiceProvider())
            using (FileStream stream = File.OpenRead(file))
                return Hex(sha.ComputeHash(stream)) == release.Sha256;
        }

        static string Hex(byte[] bytes)
        {
            StringBuilder text = new StringBuilder(bytes.Length * 2);
            foreach (byte b in bytes) text.Append(b.ToString("x2"));
            return text.ToString();
        }

        HttpWebRequest Request(string url, int timeout)
        {
            // .NET Framework 4 does not offer TLS 1.2 by itself, and GitHub needs it.
            ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
            HttpWebRequest request = (HttpWebRequest)WebRequest.Create(url);
            request.UserAgent = UserAgent;
            request.Accept = "application/vnd.github+json";
            request.Timeout = timeout;
            request.ReadWriteTimeout = timeout;
            request.AllowAutoRedirect = true;
            request.AutomaticDecompression = DecompressionMethods.GZip | DecompressionMethods.Deflate;
            return request;
        }

        string HttpText(string url)
        {
            HttpWebRequest request = Request(url, CheckTimeout);
            using (WebResponse response = request.GetResponse())
            using (StreamReader reader = new StreamReader(response.GetResponseStream(), Encoding.UTF8))
                return reader.ReadToEnd();
        }

        // Writes to a .part file first, so a file with the final name is always complete.
        bool HttpDownload(Release release, string target)
        {
            string part = target + ".part";
            TryDelete(target);
            HttpWebRequest request = Request(release.Url, 30000);
            request.Accept = "application/octet-stream";
            using (WebResponse response = request.GetResponse())
            using (Stream input = response.GetResponseStream())
            using (FileStream output = new FileStream(part, FileMode.Create, FileAccess.Write, FileShare.None, 1 << 16))
            {
                byte[] buffer = new byte[1 << 16];
                long done = 0;
                Progress(0, release.Size);
                for (int read; (read = input.Read(buffer, 0, buffer.Length)) > 0; )
                {
                    if (Cancel) return false;
                    done += read;
                    if (done > release.Size) throw new IOException("Download is larger than announced");
                    output.Write(buffer, 0, read);
                    Progress(done, release.Size);
                }
            }
            File.Move(part, target);
            return true;
        }

        int RunProcess(string exe, string arguments)
        {
            ProcessStartInfo start = new ProcessStartInfo(exe, arguments);
            start.UseShellExecute = false;
            start.WorkingDirectory = Environment.SystemDirectory;
            using (Process process = Process.Start(start))
            {
                if (process.WaitForExit(SetupTimeout)) return process.ExitCode;
                // Killing the setup is safe: it repairs an unfinished swap on the next run.
                try { process.Kill(); } catch (InvalidOperationException) { }
                return (int)Failure.Unexpected;
            }
        }

        static void StartProcess(string folder, string arguments)
        {
            ProcessStartInfo start = new ProcessStartInfo(Path.Combine(folder, Installer.GameExe), arguments);
            start.UseShellExecute = false;
            start.WorkingDirectory = folder;
            using (Process.Start(start)) { }
        }

        static void TryDelete(string path)
        {
            try { File.Delete(path); }
            catch (IOException) { }
            catch (UnauthorizedAccessException) { }
        }
    }
}
