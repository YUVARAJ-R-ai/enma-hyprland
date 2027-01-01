# Hunter in the cockpit

Super+U shows your level, rank, XP, streak and today's quests. **Done** reports a quest; you confirm it in the Hunter app and get the XP there.

## Connect

1. Hunter's server must run API revision 2 or later (Hunter branch `feature/os-rise-connection`). Until then connecting says "Hunter needs an update".
2. In the Hunter app, **Settings > Connected apps**, make two keys:
   - **Reading:** quests and stats, and if you want them money and workouts. No permission to write.
   - **Writing** (optional): add quests, and if you want it money. **Not** workouts: that pays XP at once.
3. Super+U, **Connect**, and paste the address and the keys in the terminal. They stay invisible and are checked before anything is saved.

The keys are in `~/.config/os-rise/hunter-read` and `hunter-write`, readable only by you. New keys: press **New keys**. **Disconnect** deletes the keys and everything saved.

## Settings (Agents and quests > Hunter System)

| Setting | Default | |
|---|---|---|
| Show money and add expenses | off | Off also deletes money from the saved copy on this computer |
| Show workouts | on | |
| Money month starts on day | 1 | |

## What happens when something goes wrong

| | |
|---|---|
| Server asleep or no internet | The old data stays, with its time. It tries again after 5, 15, 30 and 60 seconds, then every 10 minutes |
| You add something while offline | It is saved first and sent later, once, with the day you typed it |
| Hunter refuses something | It stays in the panel with the reason, and **Send** and **Drop** |
| Unsent for over a week | The panel asks before sending it |
| The key stops working | The panel says so. Unsent work waits for the new key |
| Screen locked | Nothing is read |

## For building

`shell/services/hunter/hunter.py` does everything outside the drawing (its first lines list the commands), `hunter.js` decides what an answer of a given age may show.
Try it without a server: `python3 tools/tests/fake_hunter.py`, then connect to `http://127.0.0.1:8787` with `hk_fake_read` and `hk_fake_write`. That file is a copy of
`docs/fake_hunter.py` in the Hunter project; the contract is `docs/os-rise-report.md` there. Copy it again when the API changes.
