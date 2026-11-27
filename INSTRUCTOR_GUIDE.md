# Session 1.2: Instructor guide
_Participants follow [README.md](README.md), which has copy and paste terminal commands. The notebook is an optional alternative, and the step numbers below refer to the notebook._
**Mon 30 Nov 2026, 12:00 to 12:55. Teams work in a Jupyter notebook or a terminal on their VM.**

## What participants get
- **`Session_1.2_Batch_Jobs.ipynb`**: the guided notebook. They run it top to bottom, one cell at a time, with Shift + Enter.
- **`train.py`**: the same training program the notebook writes in Step 2, for people who prefer a terminal.
- **`Session_1.2_Kickstart.pptx`**: three kickstart slides for the start of the session.

Every step in the notebook also shows its **Terminal** command, so participants can work in either place.

## The training task
Fine tune BERT Tiny (`google/bert_uncased_L-2_H-128_A-2`, 4.4 million parameters) from Hugging Face on `cornell-movie-review-data/rotten_tomatoes` (positive or negative movie reviews). It uses well under 8 GB of memory and trains in seconds on a CPU or a GPU. The notebook prints the validation accuracy (higher is better), which is what the learning rate sweep compares.

## Before the day (15 minutes)
1. **Check internet access.** The VMs must reach huggingface.co to download the model and data. If they cannot, download once on a machine that can, and share the `~/.cache/huggingface` folder.
2. **Upload the notebook** to one team's Jupyter and run all of it once. Step 1 installs `torch`, `transformers` and `datasets`.
3. **Check whether Slurm is there.** Step 3 prints `MODE: SLURM` or `MODE: NO SLURM`. Compute nodes need the same Python packages as the login node.
4. **If it says SLURM**, check that a GPU can be requested. In a terminal run:
   ```bash
   sbatch --gres=gpu:1 --wrap="nvidia-smi" -o test.out; sleep 20; cat test.out
   ```
   If `test.out` shows a GPU, tell teams in Step 9 to delete one `#` before `##SBATCH --gres=gpu:1`. If it gives an error, tell them to leave that line alone.
5. Share the files with teams (shared drive, USB or email).

## The session, minute by minute

| Time | Notebook | What you say (one line) |
|---|---|---|
| 12:00 | Kickstart slides | "In 1.1 you sized your job. Now we make it run without you watching it." |
| 12:03 | Open the notebook | "Click a grey cell, press Shift + Enter. Or type the Terminal commands." |
| 12:05 | Steps 1 and 2 set up and train.py | "This makes your lab folder and a small real training program." |
| 12:08 | Step 3 what machine | "Read the line that says MODE. Partitions are groups of machines." |
| 12:10 | Step 4 the old way | "See the `[*]`? The notebook is stuck until it finishes. Close the tab and it is gone." |
| 12:13 | Steps 5 and 6 srun and job script | "srun is for quick tests. A job script is your command with a header saying what you need." |
| 12:17 | Steps 7 and 8 submit and check | "It is running without you. Run the check again and again." |
| 12:21 | Step 9 EDIT your team job | **The session output.** "Change team name, time, memory and your own command. Then run the next cell." Walk the room. |
| 12:32 | Step 10 job array | "One script, four learning rates, one at a time. This is how a queue keeps a GPU busy." |
| 12:39 | Step 11 dependencies | "Prep, then train, then report. Each starts only when the one before succeeds." |
| 12:46 | Step 12 checkpoint | "Show me your screen: team script, a job, a log." Tick each team off. |
| 12:50 | Five commands table | "sbatch, srun, squeue, sacct, scancel." |
| 12:52 | | Questions. Finish at 12:55. |

**Running late?** Skip Step 11 (dependencies). **Never skip Step 9.**

## Checkpoint list (Step 12)
| Team | Team script edited | Job submitted | Log has output |
|---|---|---|---|
| | [ ] | [ ] | [ ] |

## If a team is stuck

| What they see | What to tell them |
|---|---|
| `No log yet: the job is still waiting` | Normal. Wait 10 seconds, run the cell again. |
| `ModuleNotFoundError` for torch, transformers or datasets | Step 1 did not finish. Run Step 1 again. On Slurm, the compute node must see the same Python environment. |
| Download errors or timeouts from Hugging Face | The VM has no internet access. Use the cache approach under "Before the day". |
| Step 8 shows `PD` for a long time | The machine is busy. Wait, or ask for less (lower `--mem`, `--cpus-per-task` or `--time`). |
| `Memory specification can not be satisfied` or `Requested node configuration is not available` | They asked for more than the machine has. Lower `--mem` (for example `4G`) and `--cpus-per-task` (for example `2`). |
| `Invalid generic resource (gres)` | Their VM cannot hand out GPUs through Slurm. Put the `#` back: `##SBATCH --gres=gpu:1`. |
| `FileNotFoundError` or `No such file` | They skipped Step 1 or 2. Run those again, then carry on. |
| Their own command fails in the log | Fix the last lines of `team.sh` (path to their code) and submit again. Their code must be inside the `slurm-lab` folder. |
| Cell shows `[*]` forever | Only normal in Step 4. Anywhere else: Kernel, then Interrupt, and run the cell again. |
| Notebook restarted or tab closed | Run Step 1 again (it puts them back in the folder). Their jobs and logs are still there. |

## Five commands for the whole room
| Command | What it does |
|---|---|
| `sbatch job.sh` | submit a job script |
| `srun CMD` | run one command on a compute node and wait |
| `squeue --me` | see my jobs (`PD` waiting, `R` running) |
| `sacct -j ID` | what happened to a finished job |
| `scancel ID` | stop a job |
