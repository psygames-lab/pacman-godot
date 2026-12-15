# Windows video setup

Extract the whole archive to a writable folder. Keep the PsyBridge folder beside pacman-godot.exe. A running PsyBridge Desktop is shared automatically. Otherwise Pacman starts its bundled service. Behavior logs work independently.

1. After consent, open **Study Tools**, enter a Sub ID and select **Video via OBS**. Use a single visible Pacman window outside the editor. A test marker or a readiness check never starts recording.
2. PsyBridge can start the existing portable OBS under %LOCALAPPDATA%/PsyGodotCapture/obs. For standard [OBS Studio](https://obsproject.com/download), open OBS and enable its WebSocket server. PsyBridge reads the local settings. Exit Studio Mode, finish active outputs and mute desktop and microphone inputs. The temporary window source captures game audio.
3. **Recheck** confirms the game window. **Done** returns to the arcade. **Play** starts capture. **F2** finishes the session and restores the previous OBS scene. Check the video and sound in **Study Tools → Sessions → Video folder** before a study.
4. For a hardware-free test choose **Mock markers**. If you use **Advanced → Use external PsyBridge**, the operator controls the port, key and current OBS scene.

The bundled command `.\PsyBridge\PsyBridge.exe --check-obs` checks the OBS connection and recording status only. A headless check cannot verify a game window.
