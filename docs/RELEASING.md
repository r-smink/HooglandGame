# Een nieuwe versie uitbrengen

Spelers starten het spel via de snelkoppeling, en die start `HooglandLauncher.exe`. De launcher vraagt GitHub
naar de nieuwste release van `r-smink/HooglandGame`. Is die nieuwer dan de geïnstalleerde versie, dan downloadt
hij `GTA-Hoogland-Setup.exe`, installeert die stil en start daarna het spel. Zonder internet of bij een fout
start gewoon de versie die er al staat.

## Stappen

1. Verhoog `config/version` in `game/project.godot` (bijvoorbeeld `0.6.0` naar `0.7.0`). Versies worden als
   getallen vergeleken: `0.10.0` is nieuwer dan `0.9.0`.
2. Commit en push naar GitHub.
3. Log in met `gh auth login`, of zet een token in de omgevingsvariabele `GITHUB_TOKEN`
   (fine-grained token met schrijfrechten op "Contents" van de repo).
4. Draai vanuit de map van de repo:

   ```powershell
   powershell -ExecutionPolicy Bypass -File tools\publish_release.ps1
   ```

   Het script bouwt het spel (`tools\build_windows.ps1`) en de setup (`tools\build_installer.ps1`) en maakt
   release `v<versie>` met `GTA-Hoogland-Setup.exe` als bijlage. Bestaat die release al, dan stopt het.
   Met `-SkipBuild` publiceert het de setup die al in `build\installer` staat.

Klaar: spelers krijgen de nieuwe versie vanzelf de volgende keer dat ze het spel starten.

## Goed om te weten

- Spelers met een versie van voor de launcher (0.6.0 en eerder) installeren de nieuwe setup één keer zelf.
  Daarna wijzen hun snelkoppelingen naar de launcher.
- GitHub staat zonder token 60 vragen per uur per internetadres toe. Daarboven start de launcher het spel
  zonder update, en probeert het de volgende keer opnieuw.
- Lukt een update niet, dan ziet de speler een korte melding en speelt hij de oude versie.
