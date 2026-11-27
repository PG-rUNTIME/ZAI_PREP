# Session 1.2 — Instructor guide (simple version)
**Mon 30 Nov 2026 · 12:00–12:55 · Teams work in their Jupyter notebook on their VM**

## What participants get
One notebook: **`Session_1.2_Batch_Jobs.ipynb`**. They run it **top to bottom**, one cell at a time, with **Shift + Enter**.

- They don't need to type commands, apart from editing **Step 8** (their team job).
- Every cell **checks for Slurm by itself**. If the VM has Slurm, the cell uses Slurm. If not, the cell runs the job in the background on the VM. Both give the same result, so you don't need two versions.

## Before the day (15 minutes)
1. **Upload the notebook** to one team’s Jupyter (drag it into the file browser) and run all of it once.
2. **Check whether Slurm is there.** Look at Step 2’s output: it says `MODE: SLURM` or `MODE: NO SLURM`. Then you know what the room will see.
3. **If it says SLURM**, check that a GPU can be requested. In a Jupyter terminal, run:
   ```bash
   sbatch --gres=gpu:1 --wrap="nvidia-smi" -o test.out; sleep 20; cat test.out
   ```
   If `test.out` shows a GPU, tell teams in Step 8 to delete the `#` before `##SBATCH --gres=gpu:1`. If it gives an error, tell them to leave that line alone.
4. Share the notebook with teams (shared drive, USB or email) so they can upload it at 12:00.

## The session, minute by minute

| Time | Notebook | What you say (one line) |
|---|---|---|
| 12:00 | — | “In 1.1 you sized your job. Now we make it run **without you watching it**.” |
| 12:03 | Upload and open the notebook | “Click a grey cell, press Shift + Enter. Top to bottom.” |
| 12:05 | **Step 1** set up | “This makes your lab folder and a small training program.” |
| 12:07 | **Step 2** what machine | “Read the line that says MODE. That tells you how your jobs will run.” |
| 12:09 | **Step 3** the old way | “See the `[*]`? The notebook is stuck until it finishes. Close the tab and it’s gone.” |
| 12:12 | **Step 4** job script | “A job script is your normal command with a header on top. The header says what you need: CPUs, memory, time.” |
| 12:15 | **Step 5** submit | “It’s running **without** you. You could close the laptop.” |
| 12:16 | **Steps 6–7** status and log | “Step 6 is *is it running?* Step 7 is *what did it print?* Run them again and again.” |
| 12:20 | **Step 8** ✏️ YOUR TEAM JOB | **The session output.** “Change 3 things: team name, time from your worksheet, your own command. Then run the next two cells.” Walk the room. |
| 12:32 | **Step 9** sweep | “One script, four learning rates. Slurm calls this a *job array*. Wait a minute, then see which rate won.” |
| 12:38 | **Step 10** pipeline | “Prep, then train, then report. Each starts only when the one before succeeds.” |
| 12:44 | **Step 11** ✅ checkpoint | “Show me your screen: team script, a job, a log.” Tick each team off. |
| 12:48 | **Step 12** overnight | “Start a long job now. We look at it tomorrow at 08:30.” |
| 12:50 | Five commands table (end) | “If you remember five commands: sbatch, squeue, tail, sacct, scancel.” |
| 12:52 | — | Questions. “After lunch, 1.3: containers.” Finish at 12:55. |

**Running late?** Skip Step 10 (pipeline). **Never skip Step 8.**

## Checkpoint list (Step 11)
| Team | Team script edited | Job submitted | Log has output | Overnight job started |
|---|---|---|---|---|
| | ☐ | ☐ | ☐ | ☐ |

## If a team is stuck

| What they see | What to tell them |
|---|---|
| `No log yet: the job is still waiting` | Normal. Wait 10 seconds, run the cell again. |
| Step 6 shows `PD` for a long time | The machine is busy. Wait, or ask for less (lower `--mem`, `--cpus-per-task` or `--time`). |
| `Memory specification can not be satisfied` or `Requested node configuration is not available` | They asked for more than the machine has. Lower `--mem` (e.g. `4G`) and `--cpus-per-task` (e.g. `2`). |
| `Invalid generic resource (gres)` | Their VM can’t hand out GPUs through Slurm. Put the `#` back: `##SBATCH --gres=gpu:1`. |
| `FileNotFoundError` / `No such file` | They skipped Step 1. Run Step 1 again, then carry on. |
| Their own command fails in the log | Fix the last line of `team.sh` (path to their code), re-run the two cells of Step 8. Their code must be uploaded into the `slurm-lab` folder. |
| Cell shows `[*]` forever | Only normal in Step 3. Anywhere else: **Kernel → Interrupt**, then run the cell again. |
| Notebook restarted or tab closed | Run **Step 1** again (it puts them back in the folder). Their jobs and logs are still there. |

## Five commands for the whole room
| Command | What it does |
|---|---|
| `sbatch job.sh` | submit a job |
| `squeue --me` | see my jobs (`PD` waiting, `R` running) |
| `tail logs/...out` | read the output |
| `sacct -j ID` | what happened to a finished job |
| `scancel ID` | stop a job |
