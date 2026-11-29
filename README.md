# Session 1.2: From open terminals to batch jobs
**Technical session 1.2 of the GPU SLM Workshop. Linux and Slurm, run from your terminal.**

> **Three ways to follow this session, all with the same tested commands:**
> - **This README:** copy and paste each block into a terminal.
> - **[`COMMANDS.md`](COMMANDS.md):** the same commands with a one-line explanation of each.
> - **A notebook:** [`Session_1.2_Terminal_Commands.ipynb`](Session_1.2_Terminal_Commands.ipynb) or [`Session_1.2_Batch_Jobs.ipynb`](Session_1.2_Batch_Jobs.ipynb) (identical), run cell by cell.

**Contents:** [Before you start](#before-you-start) · [How to use this guide](#how-to-use-this-guide) · [Start over](#start-over-only-if-you-want-a-clean-slate) · [Step 1](#step-1-get-the-files-and-install-the-python-packages) · [Step 2](#step-2-start-the-scheduler-slurm) · [Step 3](#step-3-look-at-the-machine-and-the-partitions) · [Linux warm up](#linux-warm-up-find-your-way-around) · [Step 4](#step-4-the-old-way-running-in-the-open) · [Step 5](#step-5-a-quick-test-through-the-scheduler-with-srun) · [Step 6](#step-6-write-a-job-script) · [Step 7](#step-7-submit-the-job-with-sbatch) · [Step 8](#step-8-watch-the-queue-and-read-the-log) · [Step 9](#step-9-your-teams-job-the-session-output) · [Step 10](#step-10-job-arrays-many-runs-from-one-script) · [Step 11](#step-11-dependencies-b-starts-only-after-a-succeeds) · [Step 12](#step-12-checkpoint-show-the-instructor) · [Step 13](#step-13-stop-a-job-with-scancel) · [If something goes wrong](#if-something-goes-wrong)

## Overview
Until now, training runs lived in an open terminal or notebook. Close the tab or lose the connection and the run is gone. **Slurm** is the scheduler that fixes this: you describe what a job needs, hand it over, and it runs on its own and keeps a log you can read later.

On ZAI Notebooks each of you gets your own small cluster: **one node (your server) with one GPU slice and two partitions, `gpu` and `cpu`**. What you type is exactly what you would type on a large cluster. You practise on a small real task: fine tuning **BERT Tiny** (4.4 million parameters) from Hugging Face to classify movie reviews. It uses well under 8 GB of memory and trains in seconds.

## Objectives
By the end you will be able to:
1. Submit a job to the scheduler with `sbatch` and leave it running.
2. Run a quick test on a compute node with `srun`.
3. Choose a partition and request CPUs, memory, time and a GPU.
4. Run many experiments from one script with job arrays.
5. Chain steps so each starts only when the last succeeds (dependencies).
6. Keep one GPU busy with a queue instead of manual launches.

You will also use a few basic Linux commands to move around, read logs and edit files.

**Output of this session:** your team script converted to a Slurm template and submitted (Step 9).

## Expected lessons
- **Batch beats open terminals.** Runs survive closed tabs and lost connections (while your server stays up), and results land in log files.
- **Describe a job, do not babysit it.** State what it needs and let the scheduler find the machine.
- **One script, many runs.** Sweeps and pipelines come from a single script.
- **A busy GPU is a planned GPU.** A queue starts the next job the moment one ends.

## Before you start
On ZAI Notebooks, start your server with **GPU · 18 GB** and the **PyTorch + JupyterLab** template, then open a **Terminal** from the launcher.

## How to use this guide
- Every grey code block is a command you **copy and paste into your terminal**. Run them in order, one block at a time. Where a block waits for a job, it waits on its own.
- Only change things where you see **EDIT**.
- After Step 1, every block assumes you are in your lab folder with the Python environment on. **Each time you open a new terminal, run this first:**
```bash
cd ~/slurm-lab
source .venv/bin/activate
```
- **If your server restarts** (it stops after 60 minutes idle), Slurm and any running jobs stop with it. Run Step 1 and Step 2 again before anything else. Both are quick the second time.

---

## Start over (only if you want a clean slate)
Use this only if you ran this session before and want to begin again from nothing, for example to rehearse. It stops your jobs and Slurm, then **permanently deletes** the lab folder `~/slurm-lab` (its logs, its results and any of your own files in it) and Slurm's settings and job history in `~/slurm-state`. It keeps the Slurm programs in `~/slurm-env`, so Step 2 stays quick. Copy out anything you want to keep first. Then change `CONFIRM=no` to `CONFIRM=yes` (it does nothing otherwise, so it is safe to run by accident), run this block, then Step 1 and Step 2.

**After a server restart, do not use this.** Just run Step 1 and Step 2 again: they keep your work.

```bash
CONFIRM=no   # EDIT: change to yes to really delete your lab folder, logs and job history
if [ "$CONFIRM" = yes ]; then
  scancel --me 2>/dev/null; pkill -x slurmctld; pkill -x slurmd   # stop your jobs and Slurm
  cd ~
  rm -rf ~/slurm-lab ~/slurm-state
  echo "Clean slate. Now run Step 1 and Step 2."
else
  echo "Nothing deleted. To start over, change CONFIRM=no to CONFIRM=yes and run this again."
fi
```

## Step 1: Get the files and install the Python packages
This block:
- downloads the course files into `~/slurm-lab` (they include the training program `train.py`),
- creates the `logs` and `results` folders,
- makes a private Python environment and installs `torch` (the build that matches this server's GPU driver), `transformers` and `datasets`.

The first run takes about 3 minutes, and your prompt does not come back until it finishes. Check the last two lines: you want **`GPU visible: True`** and **`Step 1 complete`**.

```bash
cd ~
# An old slurm-lab folder that was not downloaded from the course repo is moved aside, never deleted
if [ -d ~/slurm-lab ] && [ ! -d ~/slurm-lab/.git ]; then mv ~/slurm-lab ~/slurm-lab.old.$(date +%s); echo "Moved an old slurm-lab folder aside"; fi
[ -d ~/slurm-lab/.git ] || git clone -q https://github.com/PG-rUNTIME/ZAI_PREP.git ~/slurm-lab
cd ~/slurm-lab
git pull -q --ff-only 2>/dev/null || true
mkdir -p logs results
python3 -m venv .venv
source .venv/bin/activate
export PIP_DISABLE_PIP_VERSION_CHECK=1
pip install -q torch --index-url https://download.pytorch.org/whl/cu128
pip install -q transformers datasets
python -c "import torch; print('PyTorch', torch.__version__, '| GPU visible:', torch.cuda.is_available())"
echo "Step 1 complete in $(pwd)"
```

**What you should see:** a few lines of installer messages, then the last two lines: `PyTorch ... | GPU visible: True` and `Step 1 complete`. If it says `GPU visible: False`, your server was started without the GPU option. Stop it and start a new one with **GPU · 18 GB**.

## Step 2: Start the scheduler (Slurm)
On a large cluster, administrators run Slurm for everyone. Here, each of you gets your own small cluster: **one node (your server), set up to match what your server actually has**. On the workshop server (GPU · 18 GB) that is 2 CPUs, 12 GB of memory, one GPU slice, and two partitions, `gpu` and `cpu`. Everything you type from Step 3 onwards is exactly what you would type on a big cluster.

This block installs Slurm into your home folder the first time (about a minute), then starts it. You do not need to understand what is inside it. When it finishes you should see a line such as `This server: 2 CPUs, 12288 MB memory, 1 GPU(s)`, then a small table with **`gpu*`** and **`cpu`**, both **`idle`**.

**If your server restarts** (servers stop after 60 minutes idle): run Step 1 and Step 2 again before anything else. Both are quick the second time. In a terminal, `bash ~/slurm-state/start-slurm.sh` restarts Slurm.

```bash
mkdir -p ~/slurm-state
cat > ~/slurm-state/start-slurm.sh <<'SCRIPT'
#!/bin/bash
# One-machine Slurm for a ZAI Notebooks server. No administrator rights needed.
S=$HOME/slurm-env       # Slurm programs, installed once
ST=$HOME/slurm-state    # settings, logs and job history
H=$(hostname)
P=$ST/slurm-stubs.so

# 1. Install Slurm from conda-forge (first time only)
[ -x $S/bin/slurmd ] || mamba create -y -q -p $S -c conda-forge slurm=22.05.9 > /dev/null

# 2. Build a small helper library (first time only). Some conda-forge Slurm plugins refer to
#    functions that only another Slurm program contains; these placeholders let them load.
if [ ! -f $P ]; then
  nm -D --defined-only $S/lib/*.so* $S/lib/slurm/libslurmfull*.so /lib/x86_64-linux-gnu/*.so* /usr/lib/x86_64-linux-gnu/*.so* 2>/dev/null \
    | awk 'NF==3{print $3}' | sed 's/@.*//' | sort -u > $ST/defined.txt
  for p in $S/lib/slurm/*.so; do case $p in *libslurmfull*) continue;; esac; nm -D --undefined-only $p 2>/dev/null; done \
    | awk '{print $2}' | grep -v @ | sort -u > $ST/needed.txt
  comm -23 $ST/needed.txt $ST/defined.txt | grep -v -e ^_ITM -e ^__gmon | awk '{print "char " $1 "[64];"}' > $ST/stubs.c
  gcc -shared -fPIC -o $P $ST/stubs.c
fi

# 3. Measure this server: the CPUs, memory and GPUs it was given (not the whole host machine)
CPUS=$(nproc); Q=""
if [ -f /sys/fs/cgroup/cpu.max ]; then read Q PER < /sys/fs/cgroup/cpu.max
elif [ -f /sys/fs/cgroup/cpu/cpu.cfs_quota_us ]; then Q=$(cat /sys/fs/cgroup/cpu/cpu.cfs_quota_us); PER=$(cat /sys/fs/cgroup/cpu/cpu.cfs_period_us); fi
if [ "$Q" -gt 0 ] 2>/dev/null; then L=$(( (Q + PER - 1) / PER )); [ $L -lt $CPUS ] && CPUS=$L; fi
MEM=$(awk '/^MemTotal/{print int($2/1024)}' /proc/meminfo)
for f in /sys/fs/cgroup/memory.max /sys/fs/cgroup/memory/memory.limit_in_bytes; do
  V=$(cat $f 2>/dev/null); if [ "$V" -gt 0 ] 2>/dev/null && [ $((V / 1048576)) -lt $MEM ]; then MEM=$((V / 1048576)); break; fi
done
DEVS=$(ls /dev/nvidia[0-9]* 2>/dev/null)   # GPU device files: the number depends on which card your slice is on
GPUS=0; nvidia-smi -L > /dev/null 2>&1 && GPUS=$(echo "$DEVS" | grep -c nvidia)

# 4. Settings: one node (this server) with what was measured.
#    With a GPU: partitions gpu (default) and cpu. Without a GPU: only the cpu partition.
mkdir -p $ST/ctld $ST/d $S/sbin
ln -sf $S/bin/slurmstepd $S/sbin/slurmstepd
if [ "$GPUS" -gt 0 ]; then
  GRES="Gres=gpu:$GPUS"; : > $S/gres.conf
  for d in $DEVS; do echo "Name=gpu File=$d" >> $S/gres.conf; done
  PARTS="PartitionName=gpu Nodes=ALL Default=YES MaxTime=INFINITE State=UP
PartitionName=cpu Nodes=ALL MaxTime=INFINITE State=UP"
else
  GRES=""; : > $S/gres.conf
  PARTS="PartitionName=cpu Nodes=ALL Default=YES MaxTime=INFINITE State=UP"
fi
cat > $S/slurm.conf <<CONF
ClusterName=zai
SlurmctldHost=$H
SlurmUser=$(whoami)
SlurmdUser=$(whoami)
AuthType=auth/none
CredType=cred/none
MailProg=/bin/true
StateSaveLocation=$ST/ctld
SlurmdSpoolDir=$ST/d
SlurmctldPidFile=$ST/slurmctld.pid
SlurmdPidFile=$ST/slurmd.pid
SlurmctldLogFile=$ST/slurmctld.log
SlurmdLogFile=$ST/slurmd.log
ProctrackType=proctrack/linuxproc
TaskPlugin=task/none
TaskProlog=$ST/taskprolog.sh
SelectType=select/cons_tres
SelectTypeParameters=CR_Core_Memory
SlurmdParameters=config_overrides
ReturnToService=2
MpiDefault=none
JobCompType=jobcomp/filetxt
JobCompLoc=$ST/jobcomp.log
AccountingStorageType=accounting_storage/none
JobAcctGatherType=jobacct_gather/none
GresTypes=gpu
NodeName=$H CPUs=$CPUS RealMemory=$MEM $GRES State=UNKNOWN
$PARTS
CONF
echo "CgroupPlugin=cgroup/v1" > $S/cgroup.conf
printf '#!/bin/bash\necho "unset LD_PRELOAD"\n' > $ST/taskprolog.sh; chmod +x $ST/taskprolog.sh

# 5. Make sbatch, srun, squeue and the rest available in every terminal and notebook cell
for c in sbatch srun squeue sinfo sacct scancel scontrol salloc; do
  rm -f /opt/conda/bin/$c
  printf '#!/bin/bash\nLD_PRELOAD=%s exec %s/bin/%s "$@"\n' $P $S $c > /opt/conda/bin/$c
  chmod +x /opt/conda/bin/$c
done

# 6. Start (or restart) the controller and the node, then show what was found
pkill -x slurmctld; pkill -x slurmd; sleep 1; rm -f $ST/*.pid
LD_PRELOAD=$P $S/bin/slurmctld; sleep 2
LD_PRELOAD=$P $S/bin/slurmd; sleep 3
scontrol update nodename=$H state=resume 2>/dev/null
echo "This server: $CPUS CPUs, $MEM MB memory, $GPUS GPU(s)"
[ "$GPUS" -eq 0 ] && echo "No GPU on this server: only the cpu partition exists. Steps that use the gpu partition need a GPU server."
sinfo
SCRIPT
bash ~/slurm-state/start-slurm.sh
```

**What you should see:** first a line such as `This server: 2 CPUs, 12288 MB memory, 1 GPU(s)`, which is what the block measured on your server. Then a small table listing two partitions, `gpu*` and `cpu`, both with state `idle`. The `*` marks the default partition. **If it says `0 GPU(s)`** and lists only `cpu*`, your server has no GPU, and every step that uses the `gpu` partition will fail with `invalid partition specified: gpu`. Stop the server and start a new one with **GPU · 18 GB**. If the table does not appear, run this block again.

## Step 3: Look at the machine and the partitions
`nvidia-smi -L` lists the GPU you can see: a slice (`MIG 1g.18gb`) of an NVIDIA H200.

`sinfo` lists the **partitions**. A partition is a named group of machines, and every job is sent to one of them. The one marked `*` is the default. The extra columns show what each partition offers: CPUs per node, memory per node in MB, and GPUs (`gpu:1`). Choosing a partition and asking for CPUs, memory, time and a GPU is objective 3.

```bash
nvidia-smi -L
sinfo -o "%10P %6a %6D %5c %8m %8G %t"
```

**What you should see:** first one line for your GPU, a slice of an NVIDIA H200 (a slice means you share the card with others, you do not get the whole GPU). Then the partition table: `gpu*` and `cpu`, both `idle`. The columns are the partition name, whether it is available, the number of nodes, CPUs, memory in MB, GPUs (`gpu:1` on the gpu partition) and the state.

## Linux warm up: find your way around
Slurm lives in the Linux shell, so a few basic commands help every step that follows. This block runs six of them in your lab folder:
- `pwd` prints the folder you are in.
- `ls` lists the files there, and `ls -l logs` lists the logs folder with sizes and dates.
- `head -n 12 train.py` shows the first 12 lines of the training program, and `grep -n "lr" train.py` finds every line that mentions the learning rate.
- `wc -l train.py` counts its lines.

Two more you will use later: `tail -n 6 FILE` shows the last lines of a file (this is how you read a log), and `nano FILE` edits a file in a real terminal (in these steps the blocks write the files for you).

```bash
pwd
ls
ls -l logs
head -n 12 train.py
grep -n "lr" train.py
wc -l train.py
```

**What you should see:** the folder path ending in `slurm-lab`, then the list of files (including `train.py`, `logs` and `results`), then the first 12 lines of `train.py` (the imports), then the lines of `train.py` that mention `lr` with their line numbers, and last a number followed by `train.py`, which is how many lines the file has.

## Step 4: The old way, running in the open
This runs training directly in your terminal. While it runs, your terminal is busy and you cannot type anything else. If you closed the tab or lost Wi-Fi now, the run would be lost. **This is the problem batch jobs solve.**

Look for `device=cuda` (the GPU is being used) and a `validation accuracy` at the end.

```bash
python train.py --epochs 3 --samples 1000
```

**What you should see:** the first time on a new server, download progress bars for the model and the dataset (a few seconds), then a line starting `machine=` that includes `device=cuda` (the GPU is being used), then `epoch 1/3`, `epoch 2/3` and `epoch 3/3` with the loss getting smaller each time, then `validation accuracy=` with a value usually between 0.65 and 0.75 (higher is better), and `done`. While it ran, your terminal was busy. That is the problem batch jobs solve.

## Step 5: A quick test through the scheduler with `srun`
`srun` asks the scheduler for resources, runs **one command** on a compute node and waits for it, showing the output live. Use it for quick tests before writing a job script.

This asks the `gpu` partition for 1 CPU, 2 GB of memory, 1 GPU and at most 2 minutes, then lists the GPU the job was given. `srun` stays attached to your session, so closing your terminal would stop it.

```bash
srun --partition=gpu --gres=gpu:1 --cpus-per-task=1 --mem=2G --time=00:02:00 nvidia-smi -L
```

**What you should see:** a line describing the GPU the job was given, the same slice as in Step 3. The job started on a compute node, ran the one command, and returned. If your block waits for a few seconds first, the scheduler is finding resources for you.

## Step 6: Write a job script
A job script is your normal command with a header on top. Each `#SBATCH` line tells Slurm one thing:

| Line | Meaning |
|---|---|
| `--job-name=myjob` | a name you will see in the queue |
| `--partition=gpu` | which partition to send it to |
| `--gres=gpu:1` | one GPU |
| `--cpus-per-task=2` | two CPUs |
| `--mem=6G` | 6 GB of memory, plenty for BERT Tiny |
| `--time=00:10:00` | stop it if it runs longer than 10 minutes |
| `--output=logs/%x_%j.out` | where to write the log (`%x` = job name, `%j` = job number) |

This block creates the file `job.sh` and prints it.

```bash
cat > job.sh <<'EOF'
#!/bin/bash
#SBATCH --job-name=myjob
#SBATCH --partition=gpu
#SBATCH --gres=gpu:1
#SBATCH --cpus-per-task=2
#SBATCH --mem=6G
#SBATCH --time=00:10:00
#SBATCH --output=logs/%x_%j.out

echo "Started on $(hostname) at $(date)"
python train.py --epochs 3 --samples 4000
echo "Finished at $(date)"
EOF
cat job.sh
```

**What you should see:** the contents of `job.sh` printed back to you: a header of `#SBATCH` lines followed by the three commands the job will run. Nothing has run yet.

## Step 7: Submit the job with `sbatch`
`sbatch` hands the script to the scheduler and **returns straight away**. The job now runs without you: you could close this tab and it would carry on. You should see `Submitted batch job` followed by a number, which is your **job ID**.

```bash
rm -f logs/myjob_*.out   # clear logs from earlier runs
sbatch job.sh
```

**What you should see:** one line, `Submitted batch job` followed by a number. That number is your job ID. The command returned straight away: the job is now the scheduler's responsibility, not yours.

## Step 8: Watch the queue and read the log
`squeue --me` lists your jobs. In the `ST` (state) column, **`PD`** means pending (waiting) and **`R`** means running. A job that is no longer listed has finished.

The output does not appear in your terminal: it goes to the **log file** in the `logs` folder. This block shows the queue, waits until `myjob` has finished, then prints the end of its log.

```bash
squeue --me
echo "Waiting for myjob to finish..."
while [ -n "$(squeue --me -h -n myjob)" ]; do sleep 5; done
echo "--- End of the log ---"
tail -n 6 logs/myjob_*.out
```

**What you should see:** first the queue table with your job, usually showing `PD` (pending, with a reason in brackets) or `R` (running). Then `Waiting for myjob to finish...`, and after a little while the end of the log: the epoch lines, `validation accuracy=`, `done` and `Finished at` with the time. The output came from the log file, not from the block running the training.

## Step 9: Your team's job (the session output)
This is the main output of the session: **your team script converted to a Slurm template and submitted.**

**EDIT** the three values at the top of the block, then run it:
- `TEAM`: your team name, no spaces
- `TIME`: the time limit from your Session 1.1 sizing worksheet (hours:minutes:seconds)
- `MEM`: the memory from your sizing worksheet, for example `6G`

The block writes `team.sh`, prints it, submits it, waits for it to finish and shows the end of the log. To use your own training code instead of `train.py`, change the `python` line inside the block (your code must be in the `slurm-lab` folder).

```bash
TEAM=myteam        # EDIT
TIME=00:15:00      # EDIT
MEM=6G             # EDIT

cat > team.sh <<EOF
#!/bin/bash
#SBATCH --job-name=team-$TEAM
#SBATCH --partition=gpu
#SBATCH --gres=gpu:1
#SBATCH --cpus-per-task=2
#SBATCH --mem=$MEM
#SBATCH --time=$TIME
#SBATCH --output=logs/%x_%j.out

echo "Team $TEAM job on \$(hostname) at \$(date)"
nvidia-smi -L
python train.py --epochs 3 --samples 4000
echo "Finished at \$(date)"
EOF
cat team.sh
echo "------------------------------"
rm -f logs/team-${TEAM}_*.out   # clear logs from earlier runs
sbatch team.sh
squeue --me
echo "Waiting for the team job to finish..."
while [ -n "$(squeue --me -h -n team-$TEAM)" ]; do sleep 5; done
echo "--- End of the log ---"
tail -n 5 logs/team-${TEAM}_*.out
```

**What you should see:** your `team.sh` printed back with your team name in `--job-name`, `Submitted batch job` and a number, the queue table, then the end of the team log: `validation accuracy=`, `done` and `Finished at`. If you changed the `python` line to your own command, you will see your own program's output instead.

## Step 10: Job arrays, many runs from one script
A **job array** runs the same script several times, each with a different task number (`$SLURM_ARRAY_TASK_ID`). Here the number picks one of four learning rates.

`--array=0-3%1` means tasks 0 to 3, **at most 1 running at a time**. You have one GPU, so the queue starts the next task the moment the previous one ends: no gaps, and nobody launching runs by hand. **This is how a queue keeps one GPU busy** (objective 6).

In the queue you will see the waiting tasks marked `(JobArrayTaskLimit)`. When all four are done, the block sorts the scores so the best learning rate (highest validation accuracy) is on top. This takes about a minute.

```bash
cat > sweep.sh <<'EOF'
#!/bin/bash
#SBATCH --job-name=sweep
#SBATCH --array=0-3%1
#SBATCH --partition=gpu
#SBATCH --gres=gpu:1
#SBATCH --cpus-per-task=2
#SBATCH --mem=6G
#SBATCH --time=00:10:00
#SBATCH --output=logs/%x_%a.out

RATES=(0.0001 0.0003 0.001 0.003)
LR=${RATES[$SLURM_ARRAY_TASK_ID]}
echo "Task $SLURM_ARRAY_TASK_ID uses lr=$LR"
python train.py --lr $LR --epochs 3 --samples 2000 --out results/sweep
EOF
rm -f results/sweep/score_*.txt logs/sweep_*.out   # clear results and logs from earlier runs
sbatch sweep.sh
sleep 8
squeue --me
echo "Waiting for all four tasks..."
while [ -n "$(squeue --me -h -n sweep)" ]; do sleep 5; done
echo "--- Scores, best first (accuracy, learning rate) ---"
sort -rn results/sweep/score_*.txt
```

**What you should see:** `Submitted batch job` and a number, then a queue table with one array task running (`R`) and the others waiting (`PD`) with the reason `(JobArrayTaskLimit)`. That is the `%1`: one task at a time. After about a minute, four lines of scores with the best learning rate first. A score of `0.5000` is a coin flip, which means that learning rate was too high and training failed. This is what a sweep is for: finding out which setting works.

## Step 11: Dependencies, B starts only after A succeeds
A pipeline of three jobs:
1. **prep** downloads the data and the model. It needs no GPU, so it goes to the **`cpu`** partition.
2. **train** trains the model on the **`gpu`** partition.
3. **report** prints the score, on the `cpu` partition.

`--dependency=afterok:ID` tells the scheduler not to start a job until job `ID` has **finished successfully**. If an earlier job fails, the later ones never run. `--parsable` makes `sbatch` print only the job number, so it can be passed to the next job. `--wrap` turns a single command into a job without writing a script.

While `prep` runs, `train` and `report` show `PD` with the reason `(Dependency)`.

```bash
cat > prep.py <<'EOF'
from datasets import load_dataset
from transformers import AutoTokenizer
load_dataset("cornell-movie-review-data/rotten_tomatoes")
AutoTokenizer.from_pretrained("google/bert_uncased_L-2_H-128_A-2")
print("data and model ready")
EOF
rm -f results/pipe/score_*.txt logs/prep_*.out logs/train_*.out logs/report_*.out   # clear results and logs from earlier runs
A=$(sbatch --parsable --job-name=prep   --partition=cpu --cpus-per-task=1 --mem=2G --output=logs/%x_%j.out --wrap="python prep.py")
B=$(sbatch --parsable --job-name=train  --partition=gpu --gres=gpu:1 --cpus-per-task=2 --mem=6G --output=logs/%x_%j.out --dependency=afterok:$A --wrap="python train.py --epochs 3 --samples 2000 --out results/pipe")
C=$(sbatch --parsable --job-name=report --partition=cpu --cpus-per-task=1 --mem=1G --output=logs/%x_%j.out --dependency=afterok:$B --wrap="cat results/pipe/score_*.txt")
echo "prep=$A   train=$B (waits for prep)   report=$C (waits for train)"
squeue --me
echo "Waiting for the pipeline to finish..."
while [ -n "$(squeue --me -h -j $A,$B,$C 2>/dev/null)" ]; do sleep 5; done
echo "--- Report ---"
cat logs/report_$C.out
```

**What you should see:** a line like `prep=8 train=9 (waits for prep) report=10 (waits for train)` with three consecutive job numbers, then the queue table. `prep` shows `R` (or `PD` with `(None)` for a moment before it starts), while `train` and `report` show `PD` with the reason `(Dependency)`: they will not start until the job before them finishes successfully. When all three are done, the last lines show the final score from `report`.

## Step 12: Checkpoint, show the instructor
This collects what you need to show:
1. the header of your team script,
2. your job history: every job you ran today, with its partition and whether it `COMPLETED`,
3. your log files.

On a big cluster you would use `sacct` for job history. Your one-machine cluster keeps a simpler history file, which this block prints instead.

```bash
echo "=== 1. Team script header ==="
head -9 team.sh
echo
echo "=== 2. Job history ==="
awk '{for(i=1;i<=NF;i++) if($i~/^(JobId|Name|Partition|JobState)=/) printf "%-22s", $i; print ""}' ~/slurm-state/jobcomp.log | tail -n 15
echo
echo "=== 3. Log files ==="
ls logs/
```

**What you should see:** the first lines of your `team.sh`, then a list of the jobs you ran today, one per line, each with its name, partition and a state that should say `COMPLETED`, then the list of files in `logs/`. This is the evidence to show your instructor: your team script, your jobs and your logs.

## Step 13: Stop a job with `scancel`
Sometimes you need to stop a job: wrong settings, or it is taking too long. This block submits a job that would just wait for 5 minutes, shows it in the queue, then cancels it by name. To stop a single job, use its number instead: `scancel JOBID`.

```bash
rm -f logs/mistake_*.out   # clear logs from earlier runs
sbatch --job-name=mistake --partition=cpu --cpus-per-task=1 --mem=1G --output=logs/%x_%j.out --wrap="sleep 300"
sleep 3
squeue --me
scancel --name=mistake && echo "Cancelled every job named mistake"
sleep 2
squeue --me
```

**What you should see:** `Submitted batch job` and a number, the queue showing `mistake` (waiting or running), then `Canblocked every job named mistake`, and a final queue that no longer lists it.

## What happens to my job if I close the terminal?
| How the job was started | After you close the terminal or lose the connection |
|---|---|
| `sbatch` (Steps 7, 9, 10, 11) | Keeps running while your server is up. The scheduler owns it, and the log is in `logs/`. |
| `srun` (Step 5) | Stops. It is attached to your session. |
| Plain `python train.py` (Step 4) | Stops. |
| Your server stops (60 minutes idle) or restarts | Everything stops, jobs included, because Slurm runs inside your server. Run Steps 1 and 2 again and resubmit. |

## Five commands to remember
| Command | What it does |
|---|---|
| `sbatch job.sh` | submit a job script |
| `srun CMD` | run one command on a compute node and wait |
| `squeue --me` | see my jobs |
| `sacct -j ID` | what happened to a finished job (on a big cluster) |
| `scancel ID` | stop a job |

Also remember: `sinfo` lists partitions, `--partition` and `--gres=gpu:1` choose where and what, `--array` runs many tasks, and `--dependency=afterok` chains jobs.

## If something goes wrong
| What you see | What to do |
|---|---|
| `GPU visible: False` (Step 1) | Your server has no GPU. Stop it and start a new one with **GPU · 18 GB**. |
| `0 GPU(s)` (Step 2) or `invalid partition specified: gpu` | Same cause: a CPU-only server. Start a new one with **GPU · 18 GB**, then run Steps 1 and 2. |
| `sbatch: command not found` | Slurm is not running (the server probably restarted). Run Step 2 again. |
| A job stays `PD` | Another job holds your GPU slice. Wait, or stop it with `scancel`. |
| `Memory specification can not be satisfied` | You asked for more memory than the server has. Use less, for example `--mem=4G`. |
| Everything stopped after a break | The server stopped after 60 minutes idle. Run Steps 1 and 2 again and resubmit. |

## Files in this repository
| File | What it is |
|---|---|
| `README.md` | This guide: every step as copy and paste commands. |
| `COMMANDS.md` | The same commands, each with a one-line explanation, plus a cheat sheet. |
| `Session_1.2_Terminal_Commands.ipynb`, `Session_1.2_Batch_Jobs.ipynb` | The same steps as notebooks (identical), run cell by cell. |
| `train.py` | The training program: fine tunes BERT Tiny and writes a score. |
| `INSTRUCTOR_GUIDE.md` | Timing, talking points and fixes for the facilitators. |
| `Session_1.2_Kickstart.pptx` | Three kickstart slides for the start of the session. |
