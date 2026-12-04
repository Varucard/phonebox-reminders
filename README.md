# PhoneBox Reminders

An unofficial [PhoneBox](https://github.com/ersinkoc/phonebox) add-on for Windows. Write a reminder in a note on the
panel, such as `25m Call John`, and PhoneBox shows a notification when it is due.

Maintained by [Varucard](https://github.com/Varucard). Tested with PhoneBox 0.10.8 on Windows 11 (Windows PowerShell 5.1).

## Use

Tap the note on the Reminders page, write one line per reminder and save.

| Write | To |
|---|---|
| `25m Call John`, `1h30m Call John` | be reminded after that time |
| `10:00 Meeting` | be reminded at 10:00 (tomorrow if it has passed) |
| `!25m Call John`, `!10:00 Meeting` | set an alarm: it repeats every minute until you tap **Stop the alarm** on the page, and beeps on the phone while that page is shown |
| `!3 10:00 Meeting` | set an alarm with tone 3 (there are five) |
| `snooze`, `snooze 10` | make the ringing alarm ring again in 5 (or 10) minutes; the page also has a **Snooze 5 min** button |
| `tone 3` | hear tone 3 and use it for alarms without a number |
| `tomorrow 9:00 Dentist`, `2026-12-24 18:00 Dinner` | be reminded that day |
| `edit 1 New text`, `edit 1 15:30`, `edit 1 15:30 New text` | change reminder 1 of the list |
| `delete 1` | remove it |

The buttons **1** to **5** on the page do the same as `tone 1` to `tone 5`. Spanish words work too (`hoy`, `mañana`, `editar`, `borrar`, `tono`, `aplazar`). A line it doesn't understand stays in the note.

To do it from the computer, open **PhoneBox Reminders** on the desktop.

Scripts and AI assistants that can run commands can use `%LOCALAPPDATA%\PhoneBoxReminders\remind.cmd`:

```text
remind 25m "Call John"
remind !10:00 "Meeting"
remind list
remind edit 1 15:30
remind delete 1
remind stop
remind snooze 10
```

## Install

PhoneBox must be running on its default port (8765). Read the scripts first, then, in this folder:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1                # add -Language es for Spanish
```

Run it again after downloading a newer version: the page keeps its layout. No administrator rights and no downloads.

## Remove

```powershell
powershell -ExecutionPolicy Bypass -File .\uninstall.ps1
```

PhoneBox must be running. It removes everything below, pending reminders included.

## What it does on your computer

- **PhoneBox settings it changes:** adds one page, `reminders-addon` (a Note, two Pushed value widgets and a Custom HTML
  button) and three shortcuts, `reminders-addon-stop`, `reminders-addon-snooze` and `reminders-addon-tone`, through `PUT /api/settings`. An alarm switches the panel to that page. Installing keeps a copy of `config.json` in its folder; that copy can hold your PhoneBox keys, and is deleted on removal.
- **Reading the note:** it reads `GET /api/settings` when PhoneBox's `config.json` changes, and clears the note after reading it.
- **Files:** `%LOCALAPPDATA%\PhoneBoxReminders`, with the pending reminders.
- **Windows:** a shortcut in the Startup folder and another on the desktop, a background PowerShell process, and one Task Scheduler task for each
  reminder, under `PhoneBoxReminders`.
- **What it sends outside the PC:** nothing of its own; it only calls the local agent on `127.0.0.1`. PhoneBox shows the
  reminders on your paired phone.

## Limits

- The computer must be on and you signed in. A missed reminder is shown when you are back.
- If PhoneBox is closed it retries for half an hour, then drops the reminder.
- The phone must be connected to PhoneBox to show the notification.
- In landscape the phone's keyboard can cover the note's editor.

## License

[MIT](LICENSE)
