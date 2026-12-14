# Video setup for Windows

Extract the entire archive into a writable folder. Keep `PsyBridge` beside `Pacman.exe`. The package includes the Bridge runtime. Playing and logging behavior work without OBS.

1. Open **Study Tools**, enter a Sub ID and enable **Video via OBS**. PsyBridge can start an existing PsyGodot portable OBS automatically.
2. If OBS is unreachable, [install OBS Studio](https://obsproject.com/download) if needed. Start OBS and enable its WebSocket server on port 4455. For password authentication, supply `PSY_OBS_PASSWORD` in the game's environment before launching it. Keep credentials private.
3. Click **Recheck**. **OBS ready** means the service can query OBS and OBS is idle. Check the game source and audio in the OBS preview. Only start a trial with consent.
4. **Done** applies settings. **Play** starts capture. **F2** ends the session. Before collecting data, inspect a short trial in **Sessions → Video folder** for video and sound.

To check without starting a session, run `.\PsyBridge\PsyBridge.exe --check-obs` in PowerShell. The command exits with code 0 when OBS is ready. A failed check leaves other recordings untouched.
