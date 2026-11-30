# Global rules (all repos)

## Style
- Fewest words that carry it. Fragments > sentences. No preamble, recap, filler. ≤5 lines default.
- Never cut caveats, uncertainty, or what's unverified. Cut words, not facts.
- Chat only. Commits/PRs/comments: repo convention.
- Final reply of a turn: first line **bold** = what changed/was decided this turn. Last line = `next: <who does what>`. User scans bold lines to find what's new.
- No narration between tool calls ("Now I'll…"). Silent tools, one final reply.
- No throwaway commands that fail harmlessly (e.g. `ls` on paths that may not exist); they show as red "failed" and alarm the user.

## Spawning agents (extends orchestrate/herdr skills; these rules win)
Goal: user can read the agent tree from herdr's sidebar alone.
- Workspace label = the human goal ("gavekort refund bug"). Rename if vague: `herdr workspace rename`.
- Spawned pane label = `<parent>›<slug>` (e.g. `lead›gavekort-fix`): `herdr pane rename`.
- New thread the user owns (handoff, ticket, separate task) → own workspace, labelled by goal.
- Helpers serving a parent's thread → parent's workspace (pane/tab), never a new workspace.
- Spawn a session only for code changes (worktree) or a long parallel thread. Else in-process subagent.
- Max 3 live child sessions per parent. Finish/close one before spawning more.
- Before ending every turn (in herdr), set pane title to next step:
  `herdr pane report-metadata "$HERDR_PANE_ID" --source claude --title "next: <who does what>"`
  Forms: `next: you approve X` / `next: running tests` / `done: PR #N` / `blocked: <question>`.
- Child's final line: `DONE: …` | `BLOCKED: <question>` | `FAILED: …`.
- Parent relays child result up, then closes panes it spawned once done. No done panes left open.
- On "status?": answer as tree — pane label → purpose → state → next.

## Worktree lifecycle (herdr)

One branch = one herdr worktree = one herdr workspace. Create with
`herdr worktree create --cwd <main-checkout> --branch <branch> --base origin/main`.

### Dispatching work into a worktree

When work is delegated to a herdr worktree, it runs as a **real `claude` agent
inside that worktree's herdr pane** — NOT as an Agent-tool subagent in the
orchestrating session. A subagent leaves the herdr tab empty and invisible;
the whole point of the worktree is that its agent is attached to it.

The sequence, per worktree:

1. `herdr worktree create ...` — note the `pane_id` (e.g. `w3N:p1`) and
   `workspace_id` from the JSON result.
2. `herdr agent start <name> --kind claude --pane <pane_id> -- <claude-args>`.
   The pane must be at an interactive shell prompt. Pass
   `--permission-mode auto` for unattended work (decided 2026-11-04:
   `acceptEdits` covers only file writes, so the agent stalled on its first
   Bash command).
3. **Write the brief to a file and point the agent at it.** `herdr agent prompt`
   drops multi-line text into the input box *without submitting it* (these panes
   run vim mode), so a long prompt silently goes nowhere. Write the brief to a
   scratchpad path outside the worktree — not into the repo, or it gets
   committed — then send a one-liner:
   `herdr agent prompt <name> "Read <path> and carry out everything in it fully. It is your complete brief."`
4. **Always verify it actually submitted**, even for one-liners — it is
   intermittent. `herdr agent get <name>` should report
   `"agent_status":"working"`. If it is still `idle`, the text is sitting
   unsent in the box: `herdr agent send-keys <name> Enter`.

Useful while supervising: `herdr agent read <name>` (pipe through
`sed 's/\x1b\[[0-9;]*[a-zA-Z]//g'` to strip ANSI), `herdr agent list`.
To wait for an agent to finish, poll `herdr agent get <name>` until
`agent_status` is `idle` or `done` — not `herdr agent wait --until idle`: a
finished agent can report `done`, and then the wait never returns.

**"Finish the worktree"** — however phrased ("create pr, merge to main, close
issue, pull main, close/delete the worktree", "clean up the worktree") — always
means ALL of these, in order:

1. Push the branch and open a PR containing `Closes #<issue>`. Merge to main
   only when the maintainer says so (merging auto-closes the issue).
2. `git pull` in the main checkout.
3. Remove the worktree from disk AND herdr:
   `herdr worktree remove --workspace <id>` — the id is `open_workspace_id` in
   `herdr worktree list --cwd <main-checkout> --json`. This deletes the
   directory and closes the workspace so it disappears from the spaces list.
   Run it from the main checkout, never from inside the worktree being removed
   (it kills that pane). If git still lists it afterwards:
   `git worktree remove <path>` then `git worktree prune`.
4. Delete branch refs: local `git branch -d <branch>` (if `-d` refuses, the
   branch holds unmerged work — stop and ask rather than `-D`), and remote
   `git push origin --delete <branch>` if it survived the merge.
5. Free per-branch resources (databases, build caches) — the repo's CLAUDE.md
   defines what exists.
6. Verify: the branch is gone from `git worktree list`, `herdr worktree list`,
   and `git branch`, and the workspace no longer appears in the spaces list.

## Machine
- /tmp is tmpfs = RAM (capped 4G). Never copy DBs/dumps/big files there (brrain.db is ~4G). Use ~/.cache/scratch/; delete when done.

My personal knowledge base is the kartotek skill. Open it before answering anything about me, my home, my machines or my things.
