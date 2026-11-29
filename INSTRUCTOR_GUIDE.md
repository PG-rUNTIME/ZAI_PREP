# Session 1.2: Instructor guide
**Mon 30 Nov 2026, 12:00 to 12:55. Teams work on ZAI Notebooks, in the notebook or a terminal.**

## What participants get
- **`Session_1.2_Terminal_Commands.ipynb`**: the guided notebook for ZAI Notebooks. Every code cell is a plain terminal command. This is the main version.
- **`README.md`**: the same 14 steps as copy and paste commands for a terminal. It is generated from the notebook, so the two match.
- **`train.py`**: the training program (also downloaded by Step 1).
- **`Session_1.2_Kickstart.pptx`**: three kickstart slides for the start of the session (overview, objectives, expected lessons).
- **`Session_1.2_Batch_Jobs.ipynb`**: a generic version for a cluster where Slurm is already installed. Not needed on ZAI Notebooks.

## The environment
Each participant starts a ZAI Notebooks server with **GPU · 18 GB** and the **PyTorch + JupyterLab** template. Step 2 installs and starts a one-node Slurm inside their server, with a `gpu` and a `cpu` partition. It reads the CPUs, memory and GPUs the server was actually given, so it also fits the GPU · 18 GB, high memory size (4 CPUs, 24 GB) and the CPU only size (which gets only a `cpu` partition, so the GPU steps will not run there). The commands they type are the same as on a large cluster. Servers stop after 60 minutes idle, and Slurm and its jobs stop with the server.

## The training task
Fine tune BERT Tiny (`google/bert_uncased_L-2_H-128_A-2`, 4.4 million parameters) from Hugging Face on `cornell-movie-review-data/rotten_tomatoes`. It uses well under 8 GB and trains in seconds on the GPU slice. The score is validation accuracy (higher is better), which the learning rate sweep compares.

## Before the day (15 minutes)
1. Run the whole notebook once on a fresh server. If you have run it before on the same account, run the **Start over** block first so you begin from nothing. Then run it (Run, then Run All Cells). Step 1 takes about 3 minutes and Step 2 about a minute the first time.
2. Check that servers can reach huggingface.co and the PyTorch and conda package sources.
3. **Overnight job:** Step 14 starts a job that runs about 7 hours for the 08:30 review on Day 2. Confirm with the platform team whether a server with a running job stays up overnight, given the 60 minute idle stop. If it does not, tell teams not to rely on Step 14.
4. Share the notebook link or files with teams.

## The session, minute by minute

| Time | Notebook step | What you say (one line) |
|---|---|---|
| 12:00 | Kickstart slides | "In 1.1 you sized your job. Now we make it run without you watching it." |
| 12:03 | Steps 1 and 2 setup and Slurm | "Run Run All through Step 2 and let it install while I talk." |
| 12:08 | Step 3 and Linux warm up | "Partitions are groups of machines. A few Linux commands will carry you through the rest." |
| 12:13 | Step 4 old way | "Close the tab here and the run is gone. This is the problem." |
| 12:16 | Steps 5 and 6 srun and job script | "srun is for quick tests. A job script is your command with a header saying what you need." |
| 12:21 | Steps 7 and 8 submit and queue | "It runs without you. Read the log, not the screen." |
| 12:24 | Step 9 your team job | **The session output.** "Team name, time and memory from your 1.1 worksheet, your own command." Walk the room. |
| 12:34 | Step 10 job array | "One script, four learning rates, one at a time. This keeps the GPU busy." |
| 12:40 | Step 11 dependencies | "Prep on the CPU, then train on the GPU, then report. Each waits for the last." |
| 12:45 | Step 12 checkpoint | "Show me: team script, a job, a log." Tick each team off. |
| 12:48 | Step 13 scancel | "How to stop a mistake." |
| 12:50 | Step 14 overnight | "Last thing: start the overnight job. We review it at 08:30 tomorrow." |
| 12:53 | Questions | Finish at 12:55. |

**Running late?** Skip Step 11 (dependencies) or Step 13. **Never skip Step 9, and start Step 14 before you finish.**

## Checkpoint list (Step 12)
| Team | Team script edited | Job submitted | Log has output | Overnight job started |
|---|---|---|---|---|
| | [ ] | [ ] | [ ] | [ ] |

## If a team is stuck

| What they see | What to tell them |
|---|---|
| `GPU visible: False` at the end of Step 1 | The server was started without the GPU option. Stop it and start a new one with **GPU · 18 GB**. |
| `invalid partition specified: gpu`, or Step 2 says `0 GPU(s)` | Same cause: a CPU only server. Stop it and start a new one with **GPU · 18 GB**, then run Steps 1 and 2 again. |
| `sbatch: command not found` or `Unable to contact slurm controller` | Slurm is not running. Run Step 2 again (the server probably restarted). |
| Download errors from Hugging Face | The server has no internet access. Check with the platform team. |
| Job stays `PD` | Normal while another job holds the single GPU slice. Wait, or `scancel` the other job. The overnight job holds the slice until it ends. |
| `Memory specification can not be satisfied` | They asked for more than the server has. Lower `--mem` (for example `4G`). |
| Everything stopped after a break | The server stopped after 60 minutes idle. Run Steps 1 and 2 again and resubmit. |
| Their own command fails in the log | Fix the `python` line in Step 9. Their code must be inside the `slurm-lab` folder. |
| A cell waits for a long time | Cells that wait for jobs poll on their own. If a job is `PD` forever, check `squeue --me` for another job holding the GPU. |

## Five commands for the whole room
| Command | What it does |
|---|---|
| `sbatch job.sh` | submit a job script |
| `srun CMD` | run one command on a compute node and wait |
| `squeue --me` | see my jobs (`PD` waiting, `R` running) |
| `sacct -j ID` | what happened to a finished job (on a large cluster) |
| `scancel ID` | stop a job |
