# Task Desk

Open **Task Desk** in your Mac’s user Applications folder. Press **⌘N** to add a task. Use **Next actions** to assign steps to Luke, Dot, or another person. Click the **Next step owner** cell or open **Edit task → Next actions**, move steps with the up and down arrows, and save. The **Next step owner** column shows the person assigned to the first unfinished action in checklist order. Completing that action moves the column to the next person. You can also filter or sort by this name. The **Context** tab holds the working brief, source references, completion criteria, and Codex instructions.

Choose **Create task with AI** beside **New task** to open an editable prompt in Codex. Send the prompt, describe the task, and tell Codex when to save it. Review the draft in the Inbox. Approve it and choose Apply to tasks to create the live task.

Task Desk opens to **Tasks**. Task lists group matching tasks under their outcome, with **Unassigned tasks** last. Outcome headers show the project or customer, responsible people, due date, and priority. Sorting orders tasks within each group. To switch to a flat table, turn off **Sort → Group by outcome**. Task Desk remembers your choice.

Use **Backlog** for work you want to defer. New tasks started there default to Backlog. Right-click a task and choose **Move to Backlog** to set it aside, or **Move to To do** to bring it back to **Tasks**. Finished work appears under **Completed**. In **Tasks → Filter → Status**, select **Backlog** or **Done** to include either alongside active work. The default selection is **In progress**, **To do**, and **Blocked**.

Open **Outcomes** in the sidebar to organize tasks around a shared result. Choose **New outcome**, enter a name, choose or enter its project or customer, pick a due date on the calendar, and set its priority. Select any existing tasks that contribute to it. Opening an outcome shows all its tasks, including completed work. Use **New task** there to preselect the outcome and project, or use **Edit outcome** to move several tasks in one save. A task can belong to one outcome at a time. The **Unassigned tasks** view includes tasks created before outcomes were added.

Use **Responsible** when creating or editing an outcome to enter one or more names separated by commas, or choose people from the dropdown. These names appear in the Outcomes table and on the open outcome. To delete an outcome, open it and choose **Delete outcome…**, or use the row’s context menu. Confirming moves its tasks to **Unassigned tasks** and preserves their history.

Agents can list outcome IDs with `taskctl outcomes` and propose a task assignment through the Inbox using `outcomeID`. A JSON null removes the assignment. Each task retains its own priority and dates.

Choose **Project** for internal work or **Customer** for customer work, then enter its name. Click a table cell to edit the title, project or customer, status, priority, next actions and assignees, or due date. Click the arrow beside the title for the full task. Check **Focus** to keep a task in mind while working on it. Focus starts off and is independent of status. Use **Filter → Focus** to show in-focus or off-focus tasks. In **Filter**, select any number of outcomes, statuses, priorities, work types, projects or customers, and next assignees. Under **Outcome**, choose **Unassigned tasks** to include tasks without an outcome. A task can match any checked value within a field and must match every field you use. Click **Visualizations** beside **Filter** to save the filters, search text, sort fields and directions, and outcome grouping on this Mac. Click a visualization’s name to restore it. Drag its name onto another visualization to take that position in the toolbar. New visualizations appear at the end. Right-click a name to update it with the current settings or delete it. Older saved filters keep the current sort and grouping when applied until you update them. Click a column header or use **Sort** to order the results. Choose **System**, **Light**, or **Dark** in the sidebar.

The agent field for this grouping is `group`, for example `{"kind":"Project","name":"Internal tools"}`. Older records with both names are grouped by customer, with the previous project name included in their context.

At the end of a task row and in task details, click the **Claude Code** logo or the **ChatGPT** logo (opens Codex). A task can have multiple chats in each app. Use **Manage chats** in the task details or the table row’s context menu to link or create another chat and optionally label it. On first use, paste an existing session link or choose **New Claude Code chat** or **New Codex chat** and send the prefilled setup message. The message supplies the task title and the commands to read its current brief and propose changes through the Inbox. Clicking the logo opens a single linked chat directly or lets you choose among several. Links survive task renames. Brain handoffs use the first linked Codex chat. Use `taskctl chats ID` to list all links.

In **Task Desk → Settings**, choose the default project folder for new chats in both apps. Without a default, the composer uses the task’s workspace folder. The optional Codex project ID applies to Codex. For an interrupted setup, finish the open composer, link the existing session in Task Desk, or cancel that provider’s unfinished setup. Claude Code accepts the UUID copied from a local session, a desktop ID starting with `local_`, or a Claude Code session link. For a UUID, Task Desk looks up the matching conversation in Claude Code Desktop on this Mac. Brain Updates open the original Codex conversation containing the result.

The database lives at `~/Library/Application Support/Task Desk/tasks.sqlite3`. The command-line helper supports `list`, `get ID` and `agent-propose KEY ID VERSION`. Use ID and version zero for a new draft. The older `create` and `update ID VERSION` commands also stage proposals. Each takes a JSON object on standard input. An update preserves omitted fields. Supplied arrays replace the corresponding collection. Read the current version before updating a task.

```sh
"$HOME/Applications/Task Desk.app/Contents/Helpers/taskctl" list
```

The Swift package is in [MacApp](MacApp/Package.swift). Run `./MacApp/install.sh` to rebuild and install. The personal workspace starts empty. The [communication worker](worker/RUNBOOK.md) uses connected Codex apps and the installed helper. Check its per-source catch-up windows and errors with `taskctl sync-status`. Agent execution handoffs are manual.

To run the regression tests with the Command Line Tools installed on this Mac:

```sh
cd MacApp
swift test -Xswiftc -plugin-path -Xswiftc "$(xcode-select -p)/usr/lib/swift/host/plugins/testing"
```

## Review inbox

The communication worker checks all five sources every two hours on weekdays, from 09:15 through 19:15 São Paulo time. It stages new tasks and updates in **Inbox**. Updates for the same existing task share one Inbox entry, including updates already waiting when you upgrade. Independent changes and source links accumulate. A later correction replaces the earlier suggestion for the same scalar field, such as status or latest update. A new contribution to an approved entry puts it back in Pending for review. Applied and rejected entries retain their decisions. Select a proposal to see the combined changes. **Edit** saves a draft, **Reject** dismisses it, and **Approve** moves it to the Approved tab. Use **Apply to tasks** for one proposal or **Apply all approved** for the group. If a live task changes, review the current values in the editor and approve again. Old evidence keeps its review decision across retries.

The installed helper accepts `sync-propose SOURCE KEY ID VERSION` with `citation` and `patch` on standard input. Read review states with `inbox-list`. The legacy `sync-apply` spelling also stages a proposal. Task Desk asks macOS for notification permission on the first new arrival. Granted permission enables grouped alerts even when the window is closed. Selecting an alert opens the Inbox.

## Brain work in a task chat

On the Task Desk Mac, pass Luke’s authorized scope on standard input to `taskctl brain-dispatch TASK_ID EVENT_UUID`. Reuse one UUID per assignment. The helper queues a message to the linked local UUID with the Codex CLI and requests a resume. A queued receipt confirms submission only. An unconfirmed dispatch requires checking that same chat before another attempt.

For Brain callers with Codex desktop tools, `taskctl brain-handoff TASK_ID EVENT_UUID` accepts the same input and returns the `threadId`, optional `hostId` and prompt for `send_message_to_thread`. Resolve the linked chat with `read_thread` on that host before sending. Choose one dispatch path per assignment. If the Mac or chat is unavailable, report the blocker and keep its link. Brain needs access to this helper or a bridge on the Mac. The communication sync only collects evidence for the Inbox.

The linked chat posts a short account of the work, result and next step. It uses `taskctl brain-result TASK_ID EVENT_UUID` to register the same material result in **Brain Updates**, with JSON strings `work`, `result` and `next` on stdin. The helper checks that the current Codex thread is linked to the task and saves its address with the message. Each additional message uses a fresh event UUID. Replays and identical notes keep a single unread entry. A no-op scan skips this command or returns `{"outcome":"no_change"}`. In **Brain Updates**, choose a message from the task-grouped list (or **Choose update** in a narrow window). Type below the conversation and click **Copy for Dot** or press **⌘Return**. Task Desk saves a draft and copies your reply with the task title and source update. Paste and send it in your private Dot conversation. In Settings, you can supply the private ChatGPT link to open that conversation whenever you copy a reply. Saved replies, including historical replies sent to a task chat, also have **Copy for Dot**. **Open task chat** opens the Codex conversation that published the update. **Ignore** moves just that message and its replies into **Ignored**, where **Restore** brings it back. Later messages still arrive. With notification permission, the Mac also submits a task-titled alert linked to that result. Task state changes still require Inbox approval and application. Customer and teammate outreach requires Luke’s consent.

## Legacy browser tracker

The launcher and database described below belong to the earlier browser app.

Double-click **Open Tasks.command** in Finder. Keep its Terminal window open while using the viewer. To stop it, press Control-C in that window. Reopening the launcher reuses an already running tracker.

The viewer runs at http://127.0.0.1:8765 and is accessible only on this Mac. Requires Python 3; no additional packages.

Tasks are saved in `tasks.sqlite3` beside the app, not in browser storage. Project names are initially drawn from the surrounding folders. Existing Markdown trackers have not been imported or synchronized. New project names can be entered directly in the editor.

Use **New task** to create a task and **Edit** to update it. Mark completed work Done; the default view shows active tasks. Search covers title, project, owner, notes, and next action. Export JSON downloads all tasks, including completed tasks.

For a full database backup while the app is running:

```sh
cd /Users/lukegordilho/Documents/dev/movedot/task-tracker
python3 -c "import sqlite3; source=sqlite3.connect('tasks.sqlite3'); target=sqlite3.connect('tasks-backup.sqlite3'); source.backup(target); target.close(); source.close()"
```

Agents can read/update the SQLite `tasks` table directly. Preserve IDs, use parameterized SQL, and update `updated_at` on changes. Status values: To do, In progress, Blocked, Done. Priority values: High, Medium, Low. Dates: YYYY-MM-DD. The viewer reloads when its window regains focus. This database is independent of existing project Markdown trackers.

To use a different port: `python3 app.py --port 8766 --open`.
