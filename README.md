# Melee Game

An original medieval melee-combat game for Roblox, built with [Rojo](https://rojo.space) and Luau.

This first piece is basic sword combat:

- **Swing** with a wind-up you can see coming, a short moment where the blade can hit, and a recovery.
- **Block** by holding a button. A block only stops hits from the front, and a blocked attacker staggers.
- **Feint** by blocking during your own wind-up, which cancels the swing.
- **Flinch**: getting hit while winding up interrupts your swing.
- **Health, damage, death and respawn**, with a health bar, hit markers and a kill feed.
- **Three training dummies** so you can test alone: one that just takes hits, one that always blocks, and one that swings at you.

The server decides every hit. Your computer only says "I want to swing" or "I want to block"; it never says who got hit, so cheaters can't fake hits.

---

## First-time setup (Windows)

You only do this once.

### 1. Install Roblox Studio

1. Go to <https://create.roblox.com> and sign in with your Roblox account.
2. Click **Start Creating** (or **Download Studio**) and run the installer.
3. Open Roblox Studio once and sign in, then close it.

### 2. Get this project onto your computer

The easiest way is **GitHub Desktop**:

1. Install it from <https://desktop.github.com> and sign in with your GitHub account.
2. Choose **File → Clone repository**, pick `Roblox-Melee-Game`, and note the folder it clones into (for example `Documents\GitHub\Roblox-Melee-Game`).
3. To try a branch that isn't merged yet, use the **Current branch** menu at the top and pick it.

### 3. Install Rojo

Rojo copies the code from this folder into Roblox Studio, and keeps it in sync while you edit.

1. Open <https://github.com/rojo-rbx/rojo/releases> and find **Rojo 7.8.0** (or newer 7.x).
2. Under **Assets**, download the file ending in `windows-x86_64.zip`.
3. Open the zip and drag **`rojo.exe`** into your project folder (the one with `default.project.json` in it).
4. Open the project folder in File Explorer, click the address bar, type `powershell` and press Enter. A blue window opens in that folder.
5. Install the Rojo plugin for Studio by typing this and pressing Enter:

   ```powershell
   .\rojo.exe plugin install
   ```

   If Windows asks whether to run `rojo.exe`, choose **Run anyway**. You should see a message that the plugin was installed.

> Already comfortable with tools? You can use [Rokit](https://github.com/rojo-rbx/rokit) instead and run `rokit install` here; the versions are pinned in `rokit.toml`.

---

## Playtesting

Each time you want to play:

1. Open PowerShell in the project folder (step 3.4 above).
2. Build a place file the first time (you can reuse it after that):

   ```powershell
   .\rojo.exe build -o MeleeGame.rbxlx
   ```

3. Double-click **`MeleeGame.rbxlx`** to open it in Roblox Studio.
4. Back in PowerShell, start live sync and leave this window open:

   ```powershell
   .\rojo.exe serve
   ```

5. In Studio, open the **Plugins** tab, click **Rojo**, then click **Connect**. Now any change saved in the `src` folder appears in Studio right away.
6. Press **Play** (or F5). Press **Stop** (Shift+F5) to finish.

To test with two players, open the **Test** tab, set **Clients and Servers** to 2 players, and click **Start**. Studio opens one window per player.

### Controls

| Action | PC | Gamepad | Phone/Tablet |
| --- | --- | --- | --- |
| Swing | Left click | R2 | **Swing** button |
| Block (hold) | Right click or F | L2 | **Block** button |
| Feint | Block during your wind-up | | |

### Things to try

- Hit the **Training Dummy** three times. It dies, the kill feed says so, and it comes back after 5 seconds.
- Hit the **Blocking Dummy** from the front. You'll see **BLOCKED** and stagger. Walk around it and hit it in the back.
- Stand next to the **Sparring Dummy**. Hold block when it winds up to see **You blocked!**. Let it hit you three times to see the death message and respawn.

---

## How the code is laid out

```
default.project.json         Tells Rojo where each folder goes in the game
src/
  shared/CombatConfig.luau   All the combat numbers: damage, timings, range, poses, sounds
  server/
    Main.server.luau         Gives swords, registers fighters, handles player requests
    CombatService.luau       The combat brain: states, hit checks, damage, blocking
    SwordBuilder.luau        Builds the sword out of parts (no uploaded models needed)
    Dummies.luau             The three training dummies
  client/
    CombatInput.client.luau  Mouse, keyboard, gamepad and touch controls
    CombatVisuals.client.luau Arm poses, sword trail, sounds, hit flashes
    CombatHud.client.luau    Health bar, hit markers, kill feed, death message
```

### Tuning

Open `src/shared/CombatConfig.luau`, change a number, save, and press Play again. For example, raise `Swing.Damage` to make fights shorter, or raise `Swing.WindupTime` to make attacks easier to block.

### Notes

- Characters need to be **R15** (Roblox's default). You can check under **Home → Game Settings → Avatar**.
- The arm poses and sword grip were written without seeing them in Studio. If the sword looks rotated wrong, adjust `SwordGrip` and `Poses` in `CombatConfig.luau`.
- The sounds are placeholders that ship with Studio. Swap them in `CombatConfig.Sounds`.
