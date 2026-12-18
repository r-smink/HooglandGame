using System;
using System.Globalization;

namespace HooglandSetup
{
    // Dutch messages of the setup program.
    static class Texts
    {
        public const string GameName = "GTA Hoogland";
        public const string BadFolder = "In deze map staan al andere bestanden. Kies een lege map.";
        public const string Cancelled = "De installatie is gestopt. Er is niets veranderd op je pc.";
        public const string GameRunning = "Het spel draait nog. Sla je spel op, sluit het af en probeer het opnieuw.";
        public const string FileInUse = "Een bestand van het spel is nog in gebruik. Sluit het spel en probeer het opnieuw.";
        public const string NoAccess = "Je mag in deze map niets opslaan of veranderen. Kies een andere map.";
        public const string Damaged = "Dit installatiebestand is beschadigd of niet compleet. Download het opnieuw.";
        public const string NotSupported = "Dit spel werkt alleen op een 64-bits versie van Windows 10 of 11.";
        public const string AlreadyOpen = "Het installatieprogramma is al geopend.";
        public const string ElsewhereInstalled = "Het spel is al in een andere map geïnstalleerd. Verwijder het daar eerst.";
        public const string ShortcutFailed = "Een snelkoppeling kon niet worden gemaakt. Je vindt het spel in de map hieronder.";

        // Launcher.
        public const string Starting = "Hoogland City wordt gestart...";
        public const string Checking = "Zoeken naar een nieuwe versie...";
        public const string Installing = "De nieuwe versie wordt geïnstalleerd. Even geduld.";
        public const string NoGame = "Het spel is niet gevonden. Installeer het opnieuw met GTA-Hoogland-Setup.exe.";

        public static string Downloading(string version) { return "Versie " + version + " wordt gedownload..."; }

        public static string UpdateFailed(string installed, string latest, int code)
        {
            string reason = code == (int)Failure.DiskFull ? " Er is te weinig ruimte op de schijf."
                : code == (int)Failure.Damaged ? " De download was niet compleet."
                : "";
            return "Versie " + latest + " kon niet worden geïnstalleerd." + reason + " Je speelt nu versie " + installed
                + ". De volgende keer dat je het spel start, wordt het opnieuw geprobeerd.";
        }

        public static string DiskFull(long needed)
        {
            string text = "Er is te weinig ruimte op deze schijf.";
            return needed > 0 ? text + " Er is " + Size(needed) + " nodig." : text;
        }

        public static string Unexpected(string details) { return "Er ging iets mis: " + details; }

        public static string Size(long bytes)
        {
            double mega = bytes / 1048576.0;
            return mega < 1024 ? Math.Ceiling(mega).ToString("0") + " MB" : (mega / 1024).ToString("0.0", CultureInfo.GetCultureInfo("nl-NL")) + " GB";
        }
    }
}
