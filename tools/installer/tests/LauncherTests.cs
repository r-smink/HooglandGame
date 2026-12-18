using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Reflection;
using System.Text;
using System.Threading;

namespace HooglandSetup
{
    // Cases for HooglandLauncher.exe: the version check, the download, the update and the shortcuts.
    // Nothing here talks to GitHub: answers come from a saved sample or from a small server on this PC.
    static partial class InstallerTests
    {
        static string setup3, setup4;

        static void LauncherCases()
        {
            // Never a proxy for the local server.
            WebRequest.DefaultWebProxy = null;
            setup3 = MakeSetup("3.0.0", 3, "HooglandCity.exe", "HooglandCity.pck", "new.dll", Installer.Launcher);
            setup4 = MakeSetup("4.0.0", 4, "HooglandCity.exe", "HooglandCity.pck", "new.dll", Installer.Launcher);

            Case("version comparison", delegate
            {
                string[,] newer = { { "0.10.0", "0.9.0" }, { "1.0.0", "0.99.99" }, { "0.6.1", "0.6.0" }, { "2", "1.9" }, { "1.0.0.1", "1.0" }, { "0.6.0", "garbage" } };
                for (int i = 0; i < newer.GetLength(0); i++)
                {
                    Check(Updater.CompareVersions(newer[i, 0], newer[i, 1]) > 0, newer[i, 0] + " should be newer than " + newer[i, 1]);
                    Check(Updater.CompareVersions(newer[i, 1], newer[i, 0]) < 0, newer[i, 1] + " should be older than " + newer[i, 0]);
                }
                foreach (string[] same in new[] { new[] { "1.2", "1.2.0" }, new[] { "0.6.0", "0.6.0" }, new[] { "01.2.3", "1.2.3" } })
                    Check(Updater.CompareVersions(same[0], same[1]) == 0, same[0] + " should equal " + same[1]);
                foreach (string bad in new[] { null, "", "v1.0", "1..0", "1.0-beta", "1.2.3.4.5", "1234567890.0", " 1.0" })
                    Check(Updater.ParseVersion(bad) == null, "accepted version '" + bad + "'");
            });

            Case("release from a saved sample", delegate
            {
                string sample = SampleRelease();
                Release release = Updater.ParseRelease(sample);
                Check(release != null && release.Version == "0.10.0", "version");
                Check(release != null && release.Url == "https://github.com/r-smink/HooglandGame/releases/download/v0.10.0/GTA-Hoogland-Setup.exe", "url");
                Check(release != null && release.Size == 3098096232, "size");
                Check(release != null && release.Sha256 == "817c9ad3ec8efcc1dba3eddc59f016bbc5fce9a49d4b9fbbc5b99a47eb968c4c", "digest");
                Check(Updater.ParseRelease(sample.Replace("\"GTA-Hoogland-Setup.exe\"", "\"Other.exe\"")) == null, "release without the setup");
                Check(Updater.ParseRelease(sample.Replace("\"draft\": false", "\"draft\": true")) == null, "draft");
                Check(Updater.ParseRelease(sample.Replace("\"prerelease\": false", "\"prerelease\": true")) == null, "prerelease");
                Check(Updater.ParseRelease(sample.Replace("\"v0.10.0\"", "\"nightly\"")) == null, "tag that is no version");
                Check(Updater.ParseRelease(sample.Replace("\"uploaded\"", "\"starter\"")) == null, "asset that is not uploaded yet");
                Release noDigest = Updater.ParseRelease(sample.Replace("\"digest\": \"sha256:817C", "\"digest\": \"md5:817C"));
                Check(noDigest != null && noDigest.Sha256 == null, "unknown digest is ignored");
                Check(Updater.ParseRelease(sample.Replace("https://github.com/r-smink/HooglandGame/releases/download/v0.10.0/GTA", "file:///C:/GTA")) == null, "file url");
                foreach (string bad in new[] { "", "{", "[]", "null", "{\"message\":\"API rate limit exceeded\"}", "<html>Bad gateway</html>" })
                {
                    Release parsed = null;
                    try { parsed = Updater.ParseRelease(bad); } catch (ArgumentException) { } catch (InvalidOperationException) { }
                    Check(parsed == null, "accepted '" + bad + "'");
                }
            });

            Case("no update starts the game", delegate(string dir)
            {
                Install(dir, setup3);
                string before = Hashes(dir);
                foreach (string tag in new[] { "v3.0.0", "v2.9.9", "v3" })
                {
                    Launch launch = new Launch(dir, ReleaseJson(tag, "https://example.invalid/setup.exe", 1000, null));
                    Check(launch.Result.Outcome == LaunchOutcome.NoUpdate && launch.Started == 1 && launch.Notices == 0 && launch.Downloads == 0, launch.Describe(tag));
                }
                Launch offline = new Launch(dir, null);
                offline.Updater.Fetch = delegate { throw new WebException("offline"); };
                offline.Run();
                Check(offline.Result.Outcome == LaunchOutcome.NoUpdate && offline.Started == 1 && offline.Notices == 0, offline.Describe("offline"));
                Launch garbage = new Launch(dir, "<html>502</html>");
                Check(garbage.Result.Outcome == LaunchOutcome.NoUpdate && garbage.Started == 1 && garbage.Notices == 0, garbage.Describe("error page"));

                Launch slow = new Launch(dir, null);
                slow.Updater.Fetch = delegate { Thread.Sleep(20000); return ReleaseJson("v9.0.0", "https://example.invalid/setup.exe", 1000, null); };
                Stopwatch watch = Stopwatch.StartNew();
                slow.Run();
                Check(watch.ElapsedMilliseconds < 5000 && slow.Started == 1 && slow.Downloads == 0, "slow answer took " + watch.ElapsedMilliseconds + " ms");

                using (File.Open(Path.Combine(dir, Installer.GameExe), FileMode.Open, FileAccess.Read, FileShare.Read))
                {
                    Launch running = new Launch(dir, ReleaseJson("v9.0.0", "https://example.invalid/setup.exe", 1000, null));
                    Check(running.Asked == 0 && running.Started == 1, "asked GitHub while the game runs: " + running.Describe(""));
                }
                Launch unknown = new Launch(dir + "-not-installed", ReleaseJson("v9.0.0", "https://example.invalid/setup.exe", 1000, null));
                Check(unknown.Asked == 0 && unknown.Started == 1, "asked GitHub without an installed version");
                Check(Hashes(dir) == before, "folder changed");
            });

            Case("update through the launcher", delegate(string dir)
            {
                Install(dir, setup3);
                using (LocalServer server = new LocalServer())
                {
                    server.Files["/setup.exe"] = File.ReadAllBytes(setup4);
                    Launch launch = new Launch(dir, ServedRelease(server, "v4.0.0", setup4));
                    Check(launch.Result.Outcome == LaunchOutcome.Updated && launch.Started == 1 && launch.Notices == 0, launch.Describe(""));
                    Check(new Installer(dir).InstalledVersion == "4.0.0", "version " + new Installer(dir).InstalledVersion);
                    Check(launch.SetupArguments == "/silent \"/dir=" + Path.GetFullPath(dir) + "\" /noregister /noshortcuts", launch.SetupArguments);
                    Check(launch.LastProgress == new FileInfo(setup4).Length, "progress " + launch.LastProgress);
                    Check(!File.Exists(launch.SetupFile) && !File.Exists(launch.SetupFile + ".part"), "download left in temp");
                    Check(server.Requests == 1, "requests " + server.Requests);
                }
            });

            Case("failed download starts the game", delegate(string dir)
            {
                Install(dir, setup3);
                string before = Hashes(dir);
                using (LocalServer server = new LocalServer())
                {
                    byte[] data = File.ReadAllBytes(setup4);
                    server.Files["/setup.exe"] = data;
                    server.CutAfter = data.Length / 2;
                    Launch cut = new Launch(dir, ServedRelease(server, "v4.0.0", setup4));
                    Check(cut.Result.Outcome == LaunchOutcome.Failed && cut.Notices == 1 && cut.Started == 1 && cut.SetupRuns == 0, cut.Describe("cut off"));
                    Check(!File.Exists(cut.SetupFile) && !File.Exists(cut.SetupFile + ".part"), "half download left in temp");
                    server.CutAfter = -1;

                    Launch wrongHash = new Launch(dir, ReleaseJson("v4.0.0", server.Url("/setup.exe"), data.Length, new string('a', 64)));
                    Check(wrongHash.Result.Outcome == LaunchOutcome.Failed && wrongHash.Notices == 1 && wrongHash.Started == 1 && wrongHash.SetupRuns == 0, wrongHash.Describe("wrong hash"));
                    Launch wrongSize = new Launch(dir, ReleaseJson("v4.0.0", server.Url("/setup.exe"), data.Length + 1, null));
                    Check(wrongSize.Result.Outcome == LaunchOutcome.Failed && wrongSize.Started == 1 && wrongSize.SetupRuns == 0, wrongSize.Describe("wrong size"));
                    Launch missing = new Launch(dir, ReleaseJson("v4.0.0", server.Url("/gone.exe"), data.Length, null));
                    Check(missing.Result.Outcome == LaunchOutcome.Failed && missing.Notices == 1 && missing.Started == 1, missing.Describe("404"));

                    Launch refused = new Launch(dir, null);
                    refused.Updater.Fetch = delegate { return ServedRelease(server, "v4.0.0", setup4); };
                    refused.Updater.RunSetup = delegate { return (int)Failure.DiskFull; };
                    refused.Run();
                    Check(refused.Result.Outcome == LaunchOutcome.Failed && refused.Notices == 1 && refused.Started == 1, refused.Describe("setup failed"));
                    Check(Texts.UpdateFailed("3.0.0", "4.0.0", refused.Result.SetupCode).Contains("ruimte"), "notice names the full disk");

                    Launch broken = new Launch(dir, null);
                    broken.Updater.Fetch = delegate { return ServedRelease(server, "v4.0.0", setup4); };
                    broken.Updater.RunSetup = delegate { throw new System.ComponentModel.Win32Exception(5); };
                    broken.Run();
                    Check(broken.Result.Outcome == LaunchOutcome.Failed && broken.Notices == 1 && broken.Started == 1, broken.Describe("setup did not start"));

                    Launch cancelled = new Launch(dir, null);
                    cancelled.Updater.Fetch = delegate { return ServedRelease(server, "v4.0.0", setup4); };
                    cancelled.Updater.Progress = delegate(long done, long total) { if (done > total / 3) cancelled.Updater.Cancel = true; };
                    cancelled.Run();
                    Check(cancelled.Result.Outcome == LaunchOutcome.Cancelled && cancelled.Notices == 0 && cancelled.Started == 1 && cancelled.SetupRuns == 0, cancelled.Describe("cancelled"));
                    Check(!File.Exists(cancelled.SetupFile + ".part"), "cancelled download left in temp");
                }
                Check(Hashes(dir) == before, "installed game changed");
            });

            Case("update while the launcher runs", delegate(string dir)
            {
                Install(dir, setup3);
                string launcher = Path.Combine(dir, Installer.Launcher);
                using (Process running = Process.Start(new ProcessStartInfo(launcher, "/sleep") { UseShellExecute = false }))
                {
                    try
                    {
                        Thread.Sleep(500);
                        Check(!running.HasExited, "launcher stand-in did not run");
                        Install(dir, setup4);
                        Check(new Installer(dir).InstalledVersion == "4.0.0", "not updated");
                        Check(Hash(launcher) == Hash(Path.Combine(work, "source4", Installer.Launcher)), "launcher not replaced");
                        Check(File.Exists(launcher + ".hcold"), "running launcher was not renamed");
                        new Installer(dir).RemoveOldLauncher();
                        Check(File.Exists(launcher + ".hcold"), "removed a running program?");
                    }
                    finally { running.Kill(); running.WaitForExit(); }
                }
                // What the next start of the launcher does first.
                new Installer(dir).RemoveOldLauncher();
                Check(!File.Exists(launcher + ".hcold"), "old launcher left");
                new Installer(dir).Uninstall();
                Check(Content(dir) == "Uninstall.exe ", "left after uninstall: " + Content(dir));
            });

            Case("shortcuts point at the launcher", delegate(string dir)
            {
                WindowsEntries.TestLinkFolder = dir + "-links";
                try
                {
                    Result result = Jobs.Install(new Installer(dir), Package.Open(setup3), true, true, false);
                    Check(result.Kind == Failure.None && result.Message == "", "install: " + result.Message);
                    CheckLinks(Path.Combine(dir, Installer.Launcher), "fresh install");
                    WindowsEntries.Remove(dir);
                    Check(!File.Exists(WindowsEntries.DesktopLink) && !File.Exists(WindowsEntries.StartMenuLink), "uninstall left a shortcut");
                }
                finally { WindowsEntries.TestLinkFolder = null; }
            });

            Case("update of an old install switches the shortcuts", delegate(string dir)
            {
                WindowsEntries.TestLinkFolder = dir + "-links";
                try
                {
                    Jobs.Install(new Installer(dir), Package.Open(setup1), true, true, false);
                    CheckLinks(Path.Combine(dir, Installer.GameExe), "old install without a launcher");
                    Result result = Jobs.Install(new Installer(dir), Package.Open(setup3), true, true, false);
                    Check(result.Kind == Failure.None && result.Message == "", "update: " + result.Message);
                    CheckLinks(Path.Combine(dir, Installer.Launcher), "after the update");
                    Check(new Installer(dir).InstalledVersion == "3.0.0" && File.Exists(Path.Combine(dir, Installer.Launcher)), "launcher not installed");
                    // Only the start menu shortcut, as a player who removed the one on the desktop.
                    File.Delete(WindowsEntries.DesktopLink);
                    Jobs.Install(new Installer(dir), Package.Open(setup4), true, false, false);
                    Check(!File.Exists(WindowsEntries.DesktopLink) && File.Exists(WindowsEntries.StartMenuLink), "desktop shortcut came back");
                    new Installer(dir).Uninstall();
                    WindowsEntries.Remove(dir);
                    Check(!File.Exists(WindowsEntries.StartMenuLink), "uninstall left the shortcut");
                }
                finally { WindowsEntries.TestLinkFolder = null; }
            });
        }

        static void CheckLinks(string target, string when)
        {
            foreach (string link in new[] { WindowsEntries.DesktopLink, WindowsEntries.StartMenuLink })
            {
                Check(File.Exists(link), when + ": no " + link);
                if (File.Exists(link)) Check(WindowsEntries.SamePath(WindowsEntries.LinkTarget(link), target), when + ": " + link + " points to " + WindowsEntries.LinkTarget(link));
            }
        }

        static string SampleRelease()
        {
            using (Stream stream = Assembly.GetExecutingAssembly().GetManifestResourceStream("release-sample.json"))
            using (StreamReader reader = new StreamReader(stream, Encoding.UTF8))
                return reader.ReadToEnd();
        }

        static string ReleaseJson(string tag, string url, long size, string digest)
        {
            return "{\"tag_name\":\"" + tag + "\",\"draft\":false,\"prerelease\":false,\"assets\":[{\"name\":\"" + Updater.AssetName
                + "\",\"state\":\"uploaded\",\"size\":" + size + (digest != null ? ",\"digest\":\"sha256:" + digest + "\"" : "")
                + ",\"browser_download_url\":\"" + url + "\"}]}";
        }

        static string ServedRelease(LocalServer server, string tag, string setup)
        {
            return ReleaseJson(tag, server.Url("/setup.exe"), new FileInfo(setup).Length, Hash(setup).Replace("-", "").ToLowerInvariant());
        }

        // One run of the launcher logic with a counted fake for every outside effect except the download.
        // The setup runs in this process, because the test setups have this program as their code.
        class Launch
        {
            public readonly Updater Updater;
            public LaunchResult Result;
            public int Asked, Downloads, SetupRuns, Started, Notices;
            public long LastProgress;
            public string SetupArguments, SetupFile;

            public Launch(string dir, string answer)
            {
                Updater = new Updater(dir);
                Func<Release, string, bool> download = Updater.Download;
                Updater.Fetch = delegate { Asked++; return answer; };
                Updater.Download = delegate(Release release, string file) { Downloads++; SetupFile = file; return download(release, file); };
                Updater.Progress = delegate(long done, long total) { LastProgress = done; };
                Updater.RunSetup = delegate(string exe, string arguments)
                {
                    SetupRuns++;
                    SetupArguments = arguments;
                    return (int)Jobs.Install(new Installer(Updater.Folder), Package.Open(exe), false, false, false).Kind;
                };
                Updater.StartGame = delegate { Started++; };
                Updater.Notify = delegate { Notices++; };
                if (answer != null) Run();
            }

            public void Run() { Result = Updater.Launch(""); }

            public string Describe(string what)
            {
                return what + ": " + (Result == null ? "no result" : Result.Outcome + " code " + Result.SetupCode) + ", asked " + Asked
                    + ", downloads " + Downloads + ", setups " + SetupRuns + ", started " + Started + ", notices " + Notices;
            }
        }

        // The smallest web server that the launcher can talk to. Every request gets its own connection.
        sealed class LocalServer : IDisposable
        {
            readonly TcpListener listener = new TcpListener(IPAddress.Loopback, 0);
            public readonly Dictionary<string, byte[]> Files = new Dictionary<string, byte[]>();
            public volatile int CutAfter = -1; // Closes the connection after this many bytes of a body.
            public int Requests;

            public LocalServer()
            {
                listener.Start();
                Thread loop = new Thread(Serve) { IsBackground = true };
                loop.Start();
            }

            public string Url(string path) { return "http://127.0.0.1:" + ((IPEndPoint)listener.LocalEndpoint).Port + path; }

            void Serve()
            {
                try
                {
                    while (true)
                    {
                        TcpClient client = listener.AcceptTcpClient();
                        new Thread(delegate() { Answer(client); }) { IsBackground = true }.Start();
                    }
                }
                catch (SocketException) { }
                catch (ObjectDisposedException) { }
            }

            void Answer(TcpClient client)
            {
                using (client)
                using (NetworkStream stream = client.GetStream())
                {
                    try
                    {
                        string head = "";
                        while (!head.EndsWith("\r\n\r\n"))
                        {
                            int b = stream.ReadByte();
                            if (b < 0) return;
                            head += (char)b;
                        }
                        string path = head.Split(' ')[1];
                        Interlocked.Increment(ref Requests);
                        byte[] body;
                        if (!Files.TryGetValue(path, out body))
                        {
                            byte[] missing = Encoding.ASCII.GetBytes("HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n");
                            stream.Write(missing, 0, missing.Length);
                            return;
                        }
                        byte[] answer = Encoding.ASCII.GetBytes("HTTP/1.1 200 OK\r\nContent-Type: application/octet-stream\r\nContent-Length: "
                            + body.Length + "\r\nConnection: close\r\n\r\n");
                        stream.Write(answer, 0, answer.Length);
                        int length = CutAfter >= 0 ? Math.Min(CutAfter, body.Length) : body.Length;
                        for (int done = 0; done < length; done += 65536) stream.Write(body, done, Math.Min(65536, length - done));
                    }
                    catch (IOException) { } // The launcher hung up, for example after a cancel.
                }
            }

            public void Dispose() { listener.Stop(); }
        }

        // The real launcher exe, installed by the real setup in `folder`, updates to `setup` served from this PC.
        static void RealLauncher(string folder, string setup)
        {
            WebRequest.DefaultWebProxy = null;
            string launcher = Path.Combine(folder, Installer.Launcher);
            using (LocalServer server = new LocalServer())
            {
                server.Files["/setup.exe"] = File.ReadAllBytes(setup);
                string newer = ServedRelease(server, "v99.0.0", setup);
                server.Files["/latest"] = Encoding.UTF8.GetBytes(newer);
                int code = RunLauncher(launcher, "\"/releases=" + server.Url("/latest") + "\" --headless -- --smoke-test");
                Check(code == 0, "launcher exit code " + code);
                Check(server.Requests == 2, "requests " + server.Requests);
                Check(File.Exists(launcher + ".hcold"), "the running launcher was not part of the update");

                // Next start: nothing new, the old launcher is cleaned up.
                server.Files["/latest"] = Encoding.UTF8.GetBytes(ServedRelease(server, "v0.0.1", setup));
                code = RunLauncher(launcher, "\"/releases=" + server.Url("/latest") + "\" --headless -- --smoke-test");
                Check(code == 0, "second launcher exit code " + code);
                Check(server.Requests == 3, "second start downloaded again: " + server.Requests);
                Check(!File.Exists(launcher + ".hcold"), "old launcher left");

                // GitHub unreachable: still starts quickly.
                Stopwatch watch = Stopwatch.StartNew();
                code = RunLauncher(launcher, "\"/releases=" + server.Url("/latest").Replace("127.0.0.1", "10.255.255.1") + "\" --headless -- --smoke-test");
                Check(code == 0 && watch.ElapsedMilliseconds < 8000, "unreachable: code " + code + " after " + watch.ElapsedMilliseconds + " ms");
            }
            Console.WriteLine(failures == 0 ? "ok      real launcher updates itself and starts the game" : "FAILED  real launcher");
        }

        static int RunLauncher(string launcher, string arguments)
        {
            using (Process process = Process.Start(new ProcessStartInfo(launcher, arguments) { UseShellExecute = false }))
            {
                if (!process.WaitForExit(120000)) { process.Kill(); return -1; }
                return process.ExitCode;
            }
        }
    }
}
