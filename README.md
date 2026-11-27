# Session 1.2: From open terminals to batch jobs
**Technical session 1.2 of the GPU SLM Workshop. Linux and Slurm, run from your terminal.**

## Overview
Until now, training runs lived in an open terminal. Close the window or lose the connection and the run is gone. **Slurm** is the scheduler that fixes this: you describe what a job needs, hand it over, and it runs on its own and writes a log you can read later.

In this session you will do that with a small real task: fine tuning **BERT Tiny** (4.4 million parameters) from Hugging Face to classify movie reviews as positive or negative. It needs well under 8 GB of memory and trains in seconds, so it is ideal for learning how jobs work.

## Objectives
By the end you will be able to:
1. Submit a job to the scheduler with `sbatch` and leave it running.
2. Run a quick test on a compute node with `srun`.
3. Choose a partition and request CPUs, memory, time and a GPU.
4. Run many experiments from one script with job arrays.
5. Chain steps so each starts only when the last succeeds (dependencies).
6. Keep one GPU busy with a queue instead of manual launches.

**Output of this session:** your team script converted to a Slurm template and submitted.

## Expected lessons
- **Batch beats open terminals.** Runs survive closed windows and lost connections, and results land in log files.
- **Describe a job, do not babysit it.** State what it needs and let the scheduler find the machine.
- **One script, many runs.** Sweeps and pipelines come from a single script.
- **A busy GPU is a planned GPU.** A queue starts the next job the moment one ends.

## How to use this guide
- Every grey code block is a command you can **copy and paste into your terminal**. Run them in order, one block at a time.
- Under most steps there is a screenshot of the **expected result**.
- The screenshots are **examples**. Your job numbers, machine names, GPU name and timings will differ. The shape of the output should match. After you run a step on your own GPU, you are welcome to replace the example with your own screenshot (same file name in the `screenshots` folder).
- Lines starting with `#` inside a block are comments. They are safe to paste.

## What you need
- A terminal on your team VM (SSH or the Jupyter terminal) with Python 3.
- Internet access to huggingface.co and pypi.org, to download the model, data and packages.
- Slurm (`sbatch`, `srun`, `squeue`). If your VM has no Slurm, see **No Slurm on your VM?** near the end.

---

## Step 1: Get the files and set up
This downloads the course files (they include `train.py`, the training program), creates folders for logs and results, makes a private Python environment and installs the three packages the task needs: `torch`, `transformers` and `datasets`. The install can take a few minutes the first time.

```bash
git clone https://github.com/PG-rUNTIME/ZAI_PREP.git ~/slurm-lab
cd ~/slurm-lab
mkdir -p logs results
python3 -m venv .venv
source .venv/bin/activate
pip install torch transformers datasets
```

If you open a new terminal later, run these two lines first to get back in:
```bash
cd ~/slurm-lab
source .venv/bin/activate
```

**What `train.py` does:** it downloads BERT Tiny and the movie review data, trains for a few epochs, prints the loss each epoch, then prints the validation accuracy (higher is better) and saves it to `results/`. It uses the GPU if one is visible, otherwise the CPU. You can change `--lr` (learning rate), `--epochs` and `--samples` (how many reviews to train on). Try `python train.py --help`.

## Step 2: Check the machine
This shows which GPU is visible and which **partitions** exist. A partition is a named group of machines (for example a GPU group and a CPU group) and every job is sent to one of them. The partition with a `*` is the default.

```bash
nvidia-smi --query-gpu=name,memory.total,memory.used --format=csv
sinfo -s
```

![Check the machine](screenshots/01_check_machine.png)

If `nvidia-smi` is not found, your VM has no GPU. Everything still works on the CPU.

## Step 3: The old way, running in the open
This runs training directly in your terminal. It works, but the terminal is busy until it ends, and if you close the window or lose Wi-Fi the run is lost. This is the problem batch jobs solve. Training on 1000 reviews keeps it quick.

```bash
python train.py --epochs 3 --samples 1000
```

![The old way](screenshots/02_old_way_run.png)

Check that `device=cuda` appears if you have a GPU (`device=cpu` otherwise), and that a validation accuracy is printed.

## Step 4: Run one command through the scheduler with srun
`srun` runs a single command on a compute node and waits for it, showing the output live. Use it for quick tests before writing a job script. This asks for 1 CPU for 2 minutes and prints the name of the machine it ran on. Note that `srun` stays attached to your terminal, so closing the terminal stops it.

```bash
srun --cpus-per-task=1 --time=00:02:00 hostname
```

![srun](screenshots/03_srun.png)

## Step 5: Write a job script
A job script is your normal command with a header on top. The `#SBATCH` lines tell Slurm what you need: a name, CPUs, memory, a time limit, and where to write the log. This one asks for 2 CPUs and 6 GB of memory, which is plenty for BERT Tiny.

The command below creates the file `job.sh` for you. Paste it all at once.

```bash
cat > job.sh <<'EOF'
#!/bin/bash
#SBATCH --job-name=myjob
#SBATCH --cpus-per-task=2
#SBATCH --mem=6G
#SBATCH --time=00:10:00
#SBATCH --output=logs/%x_%j.out
##SBATCH --gres=gpu:1

echo "Started on $(hostname) at $(date)"
python train.py --epochs 3 --samples 4000
echo "Finished at $(date)"
EOF
```

What the header lines mean:

| Line | Meaning |
|---|---|
| `--job-name=myjob` | the name shown in the queue |
| `--cpus-per-task=2` | 2 CPU cores |
| `--mem=6G` | 6 GB of memory |
| `--time=00:10:00` | stop the job after 10 minutes at most |
| `--output=logs/%x_%j.out` | log file named from the job name (`%x`) and job number (`%j`) |
| `##SBATCH --gres=gpu:1` | the extra `#` switches this line off. Remove one `#` to request 1 GPU. |

**Do you want to run on the GPU?** If Step 2 showed a GPU and a GPU partition, switch the GPU line on:
```bash
sed -i 's/^##SBATCH --gres=gpu:1/#SBATCH --gres=gpu:1/' job.sh
```
If you later see `Invalid generic resource (gres)`, your VM cannot hand out GPUs through Slurm. Put the extra `#` back.

To pick a partition from Step 2, add a line such as `#SBATCH --partition=gpu`.

## Step 6: Submit the job with sbatch
`sbatch` hands the script to the scheduler and returns straight away. The job now runs without you.

```bash
sbatch job.sh
```

You should see `Submitted batch job` followed by a number. That number is your job ID.

## Step 7: Watch the queue and read the log
`squeue --me` lists your jobs. `PD` means pending (waiting for resources), `R` means running, and a job that has disappeared from the list has finished. Run it a few times. Then read the log with `tail`. The log lives in the `logs` folder, not in your terminal.

```bash
squeue --me
```

![Submit and queue](screenshots/04_submit_and_queue.png)

```bash
tail -n 8 logs/myjob_*.out
```

![Read the log](screenshots/05_read_log.png)

To watch the log update live, use `tail -f logs/myjob_*.out` and press `Ctrl + C` to stop watching. The job itself keeps running.

If you see `No such file`, the job is still waiting. Run the command again in a few seconds.

## Step 8: Your team's job (the session output)
This is the main output of the session: your team script converted to a Slurm template. Create it, then edit these lines with `nano team.sh` (save with `Ctrl + O`, `Enter`, exit with `Ctrl + X`):
1. `--job-name`: your team name, with no spaces
2. `--time`: from your 1.1 sizing worksheet
3. `--mem`: from your 1.1 sizing worksheet
4. The `python` line: your team's command. If you have no code yet, keep `train.py`.

```bash
cat > team.sh <<'EOF'
#!/bin/bash
#SBATCH --job-name=team-CHANGE-ME
#SBATCH --cpus-per-task=4
#SBATCH --mem=6G
#SBATCH --time=00:15:00
#SBATCH --output=logs/%x_%j.out
##SBATCH --gres=gpu:1

echo "Team job on $(hostname) at $(date)"
nvidia-smi --query-gpu=name,memory.used --format=csv 2>/dev/null || true
python train.py --epochs 3 --samples 4000
echo "Finished at $(date)"
EOF
nano team.sh
```

GPU users, switch the GPU line on as in Step 5:
```bash
sed -i 's/^##SBATCH --gres=gpu:1/#SBATCH --gres=gpu:1/' team.sh
```

Submit it and check it, as in Steps 6 and 7:
```bash
sbatch team.sh
squeue --me
tail -n 5 logs/team-*.out
```

## Step 9: Job arrays, many runs from one script
A job array runs the same script several times with a different task number each time. Here the number picks one of four learning rates. In `--array=0-3%1`, the `%1` means only one task runs at a time. **This is how a queue keeps one GPU busy:** the next task starts the moment the previous one ends, with no gaps and nobody launching it by hand.

```bash
cat > sweep.sh <<'EOF'
#!/bin/bash
#SBATCH --job-name=sweep
#SBATCH --array=0-3%1
#SBATCH --cpus-per-task=2
#SBATCH --mem=6G
#SBATCH --time=00:10:00
#SBATCH --output=logs/%x_%a.out
##SBATCH --gres=gpu:1

RATES=(0.0001 0.0003 0.001 0.003)
LR=${RATES[$SLURM_ARRAY_TASK_ID]}
echo "Task $SLURM_ARRAY_TASK_ID uses lr=$LR"
python train.py --lr $LR --epochs 3 --samples 2000 --out results/sweep
EOF
sbatch sweep.sh
```

Wait about two minutes (check with `squeue --me`), then list the scores. The best learning rate, the one with the highest validation accuracy, appears first.

```bash
sort -rn results/sweep/score_*.txt
```

![Job array results](screenshots/06_job_array_results.png)

Your exact accuracies will differ, but you should see a spread of results, with the highest learning rate usually doing worst.

## Step 10: Dependencies, B starts only after A succeeds
A pipeline of three jobs: `prep` downloads the data and model, `train` trains on them, and `report` prints the score. `--dependency=afterok:ID` tells the scheduler not to start a job until the named job has finished successfully. If an earlier job fails, the later ones never run. `--parsable` makes `sbatch` print just the job number so the script can reuse it.

First create the small `prep.py`:
```bash
cat > prep.py <<'EOF'
from datasets import load_dataset
from transformers import AutoTokenizer
load_dataset("cornell-movie-review-data/rotten_tomatoes")
AutoTokenizer.from_pretrained("google/bert_uncased_L-2_H-128_A-2")
print("data and model ready")
EOF
```

Then submit the three jobs:
```bash
A=$(sbatch --parsable --job-name=prep   --output=logs/%x_%j.out --wrap="python prep.py")
B=$(sbatch --parsable --job-name=train  --output=logs/%x_%j.out --dependency=afterok:$A --wrap="python train.py --epochs 3 --samples 2000 --out results/pipe")
C=$(sbatch --parsable --job-name=report --output=logs/%x_%j.out --dependency=afterok:$B --wrap="cat results/pipe/score_*.txt")
echo "prep=$A  train=$B (waits for prep)  report=$C (waits for train)"
squeue --me
```

While `prep` runs, `train` and `report` show `PD` with the reason `(Dependency)`. When everything finishes, read the final score:

```bash
tail -n 3 logs/report_*.out
```

![Dependencies](screenshots/07_dependencies.png)

## Step 11: Checkpoint, show the instructor
Run this and show your screen. You need to show: **your `team.sh`**, **a job** and **a log file**.

```bash
head -4 team.sh
sacct --starttime today --format=JobID,JobName,State,Elapsed
ls logs/
tail -n 3 "$(ls -t logs/* | head -1)"
```

![Checkpoint](screenshots/08_checkpoint.png)

If `sacct` prints an error, your cluster does not record job history. Show `squeue --me` instead.

## Step 12: Stop a job (only if you need to)
Use the job ID from `squeue --me`, or stop every job with a given name.

```bash
scancel JOBID
scancel --name=sweep
```

---

## What happens to my job if I close the terminal?
| How the job was started | After you close the terminal or lose the connection |
|---|---|
| `sbatch` (Steps 6, 8, 9, 10) | **Keeps running.** The scheduler owns it, and the log is in `logs/`. |
| `srun` (Step 4) | **Stops.** It is attached to your terminal. Use it for short tests only. |
| Plain `python train.py` (Step 3) | **Stops.** |
| `command &` or `nohup` (no Slurm) | Best effort only. See below. |

## No Slurm on your VM?
Everything above except the `sbatch`, `srun`, `squeue`, `sacct`, `scancel` and `sinfo` commands works as it is. To still see the idea of a job that survives a closed terminal, replace `sbatch job.sh` with:

```bash
nohup bash job.sh > logs/myjob_local.out 2>&1 &
```

Check it with `ps aux | grep "[t]rain.py"` and read `logs/myjob_local.out`. This is only a stand-in. There is no queue, no partitions, no dependencies and no automatic retry, and it dies if the VM stops. Tell your instructor, because the real behaviour only appears on a cluster with Slurm.

## If something goes wrong
| What you see | What to do |
|---|---|
| `sbatch: command not found` | Your VM has no Slurm. See the section above. |
| `ModuleNotFoundError` for torch, transformers or datasets | Run `source .venv/bin/activate` and `pip install torch transformers datasets` again. On a cluster the compute node must see the same environment. |
| Download errors or timeouts from Hugging Face | The VM has no internet access. Ask your instructor for the cache folder. |
| Job stays `PD` for a long time | The machine is busy. Wait, or ask for less (lower `--mem`, `--cpus-per-task` or `--time`). |
| `Memory specification can not be satisfied` or `Requested node configuration is not available` | You asked for more than the machine has. Try `--mem=4G` and `--cpus-per-task=2`. |
| `Invalid generic resource (gres)` | Slurm cannot hand out GPUs here. Put the extra `#` back: `##SBATCH --gres=gpu:1`. |
| `No such file or directory` for a log | The job has not started yet. Wait and run the command again. |
| Your own command fails in the log | Fix the last lines of `team.sh` (path to your code). Your code must be inside the `slurm-lab` folder. |

## Five commands to remember
| Command | What it does |
|---|---|
| `sbatch job.sh` | submit a job script |
| `srun CMD` | run one command on a compute node and wait |
| `squeue --me` | see my jobs (`PD` waiting, `R` running) |
| `sacct -j ID` | what happened to a finished job |
| `scancel ID` | stop a job |

Also remember: `sinfo` lists partitions, `--array` runs many tasks, and `--dependency=afterok` chains jobs.
