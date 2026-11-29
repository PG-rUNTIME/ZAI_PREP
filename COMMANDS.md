# Session 1.2: Participant commands

Copy and paste these blocks into your **Terminal** on ZAI Notebooks, **one block at a time, in order**. Wait for each block to finish (the prompt comes back) before you paste the next. Only change lines marked **EDIT**.

**Before you start:** start your server with **GPU · 18 GB** and the **PyTorch + JupyterLab** template, then open **Terminal** from the launcher.

**Contents:** [Every new terminal](#every-new-terminal) · [Start over (optional)](#start-over-optional) · [Step 1](#step-1-get-the-files-and-install-python-packages) · [Step 2](#step-2-start-slurm) · [Step 3](#step-3-look-at-the-machine) · [Linux warm up](#linux-warm-up) · [Step 4](#step-4-the-old-way) · [Step 5](#step-5-srun) · [Step 6](#step-6-write-a-job-script) · [Step 7](#step-7-submit-with-sbatch) · [Step 8](#step-8-watch-the-queue-and-read-the-log) · [Step 9](#step-9-your-teams-job) · [Step 10](#step-10-job-array) · [Step 11](#step-11-dependencies) · [Step 12](#step-12-checkpoint) · [Step 13](#step-13-stop-a-job) · [Cheat sheet](#cheat-sheet)

---

## Every new terminal
Run this first **every time you open a new terminal** (once Step 1 has been done).

```bash
cd ~/slurm-lab
source .venv/bin/activate
```

| Command | What it does |
|---|---|
| `cd ~/slurm-lab` | Go into your lab folder. |
| `source .venv/bin/activate` | Switch on the Python environment. Your prompt now starts with `(.venv)`. |

---

## Start over (optional)
Only if you ran this before and want to begin again from nothing. It **permanently deletes** your lab folder, logs, results and job history. Do **not** use it after a server restart: just run Steps 1 and 2 again. It only deletes when you change `CONFIRM=no` to `CONFIRM=yes`.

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

| Command | What it does |
|---|---|
| `CONFIRM=no` | **EDIT:** change to `yes` to really delete. With `no`, the block deletes nothing. |
| `scancel --me` | Cancel any of your jobs that are still waiting or running. |
| `pkill -x slurmctld; pkill -x slurmd` | Stop the Slurm controller and node. |
| `cd ~` | Go to your home folder. |
| `rm -rf ~/slurm-lab ~/slurm-state` | Delete the lab folder and Slurm's settings and job history. |
| `echo "Clean slate..."` | Print a message so you know it finished. |

**You should see:** `Clean slate. Now run Step 1 and Step 2.` (or, with `CONFIRM=no`, `Nothing deleted...`).

---

## Step 1: Get the files and install Python packages
Takes about **3 minutes** the first time. The prompt does not come back until it finishes.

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

| Command | What it does |
|---|---|
| `cd ~` | Go to your home folder. |
| `if [ -d ~/slurm-lab ] && ... mv ... fi` | If an old `slurm-lab` folder exists that did not come from the course, rename it out of the way (it is never deleted). |
| `git clone -q https://github.com/... ~/slurm-lab` | Download the course files (including `train.py`) into `~/slurm-lab`. |
| `cd ~/slurm-lab` | Go into the lab folder. |
| `git pull -q --ff-only ...` | Get the latest course files if you already had them. |
| `mkdir -p logs results` | Create the `logs` and `results` folders. |
| `python3 -m venv .venv` | Create a private Python environment in `.venv`. |
| `source .venv/bin/activate` | Switch the environment on. |
| `export PIP_DISABLE_PIP_VERSION_CHECK=1` | Stop pip from printing upgrade notices. |
| `pip install -q torch --index-url .../cu128` | Install PyTorch built for this server's GPU driver. |
| `pip install -q transformers datasets` | Install the Hugging Face libraries for the model and the data. |
| `python -c "import torch; ..."` | Check that PyTorch can see the GPU. |
| `echo "Step 1 complete in $(pwd)"` | Confirm it finished and show where you are. |

**You should see:** `PyTorch 2.11.0+cu128 | GPU visible: True` and `Step 1 complete in /home/jovyan/slurm-lab`.

> **GPU visible: False** means the server has no GPU. Stop it and start a new one with GPU · 18 GB.

---

## Step 2: Start Slurm
Installs Slurm in your home folder the first time (about a minute) and starts it, set up to match your server. You do not need to read the script: paste the whole block.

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

| Command | What it does |
|---|---|
| `mkdir -p ~/slurm-state` | Create the folder for Slurm's settings, logs and job history. |
| `cat > ~/slurm-state/start-slurm.sh <<'SCRIPT' ... SCRIPT` | Write the start-up script to a file (everything between the two `SCRIPT` lines). |
| `bash ~/slurm-state/start-slurm.sh` | Run it: install Slurm (first time only), measure this server's CPUs, memory and GPU, write the settings, start Slurm and show the partitions. |

**You should see:** `This server: 2 CPUs, 12288 MB memory, 1 GPU(s)`, then a table with `gpu*` and `cpu`, both `idle`.

> **If your server restarts** (it stops after 60 minutes idle), run Step 1 and Step 2 again. `0 GPU(s)` means a CPU-only server, where the GPU steps will not work. `unk*` instead of `idle`: run this block again.

---

## Step 3: Look at the machine

```bash
nvidia-smi -L
sinfo -o "%10P %6a %6D %5c %8m %8G %t"
```

| Command | What it does |
|---|---|
| `nvidia-smi -L` | List the GPU you can use: a slice (`MIG 1g.18gb`) of an NVIDIA H200. |
| `sinfo -o "%10P %6a %6D %5c %8m %8G %t"` | List the partitions (named groups of machines) with CPUs, memory in MB, GPUs and state. `*` marks the default. |

**You should see:** one GPU line with `MIG 1g.18gb`, then `gpu*` and `cpu`, both `idle`.

---

## Linux warm up
A few commands to find your way around.

```bash
pwd
ls
ls -l logs
head -n 12 train.py
grep -n "lr" train.py
wc -l train.py
```

| Command | What it does |
|---|---|
| `pwd` | Print the folder you are in. |
| `ls` | List the files in it. |
| `ls -l logs` | List the `logs` folder with sizes and dates. |
| `head -n 12 train.py` | Show the first 12 lines of a file. |
| `grep -n "lr" train.py` | Find every line that mentions `lr` (learning rate), with line numbers. |
| `wc -l train.py` | Count the lines in a file. |

**You should see:** `/home/jovyan/slurm-lab`, the list of files, `total 0`, the first lines of `train.py`, five `lr` lines and `63 train.py`.

> Two more you will use: `tail -n 6 FILE` shows the last lines of a file (this is how you read logs) and `nano FILE` edits a file.

---

## Step 4: The old way
Runs training directly in the terminal. Your terminal is busy until it ends, and closing the tab would lose the run. **This is the problem batch jobs solve.**

```bash
python train.py --epochs 3 --samples 1000
```

| Command | What it does |
|---|---|
| `python train.py --epochs 3 --samples 1000` | Fine-tune BERT Tiny for 3 passes over 1000 movie reviews, then score it. |

**You should see:** `device=cuda`, three `epoch` lines with the loss going down, then `validation accuracy=` (0.65 to 0.75 is normal) and `done`.

> An `HF_TOKEN` warning is harmless. The first time on a new server you also see download bars.

---

## Step 5: srun
A quick test through the scheduler. `srun` waits for the command and stays attached to your terminal.

```bash
srun --partition=gpu --gres=gpu:1 --cpus-per-task=1 --mem=2G --time=00:02:00 nvidia-smi -L
```

| Command | What it does |
|---|---|
| `srun` | Ask Slurm for resources and run one command on a compute node, waiting for it to finish. |
| `--partition=gpu` | Use the `gpu` partition. |
| `--gres=gpu:1` | Ask for one GPU. |
| `--cpus-per-task=1 --mem=2G` | One CPU and 2 GB of memory. |
| `--time=00:02:00` | Stop it after at most 2 minutes. |
| `nvidia-smi -L` | The command to run: list the GPU the job was given. |

**You should see:** the same GPU slice as in Step 3.

---

## Step 6: Write a job script
A job script is your normal command with a header on top. This block only **writes** `job.sh` and prints it. Nothing runs yet.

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

| Command | What it does |
|---|---|
| `cat > job.sh <<'EOF' ... EOF` | Write everything between the `EOF` lines into the file `job.sh`. |
| `#SBATCH --job-name=myjob` | The name you will see in the queue. |
| `#SBATCH --partition=gpu` | Which partition to use. |
| `#SBATCH --gres=gpu:1` | One GPU. |
| `#SBATCH --cpus-per-task=2` | Two CPUs. |
| `#SBATCH --mem=6G` | 6 GB of memory. |
| `#SBATCH --time=00:10:00` | Stop the job if it runs longer than 10 minutes. |
| `#SBATCH --output=logs/%x_%j.out` | Where the log goes (`%x` = job name, `%j` = job number). |
| `python train.py --epochs 3 --samples 4000` | The work the job does. |
| `cat job.sh` | Print the file so you can check it. |

**You should see:** the contents of `job.sh`.

---

## Step 7: Submit with sbatch
`sbatch` hands the job to the scheduler and returns straight away. The job runs without you.

```bash
rm -f logs/myjob_*.out   # clear logs from earlier runs
sbatch job.sh
```

| Command | What it does |
|---|---|
| `rm -f logs/myjob_*.out` | Delete logs from earlier runs of this job. |
| `sbatch job.sh` | Submit the job script. |

**You should see:** `Submitted batch job` and a number: your **job ID**.

---

## Step 8: Watch the queue and read the log
The output goes to a log file, not your screen. This block waits for the job, then shows the end of its log.

```bash
squeue --me
echo "Waiting for myjob to finish..."
while [ -n "$(squeue --me -h -n myjob)" ]; do sleep 5; done
echo "--- End of the log ---"
tail -n 6 logs/myjob_*.out
```

| Command | What it does |
|---|---|
| `squeue --me` | List your jobs. `ST` column: `PD` = pending (waiting), `R` = running. Not listed = finished. |
| `echo "Waiting..."` | Print a message. |
| `while [ -n "$(squeue --me -h -n myjob)" ]; do sleep 5; done` | Check every 5 seconds until `myjob` is no longer in the queue. |
| `tail -n 6 logs/myjob_*.out` | Show the last 6 lines of the job's log. |

**You should see:** the queue with `myjob`, then the epochs, `validation accuracy=`, `done` and `Finished at`.

---

## Step 9: Your team's job
**The session output.** First **EDIT** the three values at the top, then paste the block.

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

| Command | What it does |
|---|---|
| `TEAM=myteam` | **EDIT:** your team name, no spaces. |
| `TIME=00:15:00` | **EDIT:** the time limit from your Session 1.1 sizing worksheet (hours:minutes:seconds). |
| `MEM=6G` | **EDIT:** the memory from your sizing worksheet. |
| `cat > team.sh <<EOF ... EOF` | Write your team's job script with your values filled in. |
| `python train.py ...` | The work. To use your own code, change this line (your code must be inside `slurm-lab`). |
| `cat team.sh` | Print the script so you can check it. |
| `rm -f logs/team-${TEAM}_*.out` | Delete logs from earlier runs of your team job. |
| `sbatch team.sh` | Submit it. |
| `squeue --me` | Show the queue. |
| `while ... do sleep 5; done` | Wait until the team job has finished. |
| `tail -n 5 logs/team-${TEAM}_*.out` | Show the end of your team's log. |

**You should see:** your `team.sh` with your team name, `Submitted batch job`, the queue, then `validation accuracy=`, `done` and `Finished at`.

---

## Step 10: Job array
One script, four learning rates, **one at a time** on your single GPU. Takes about a minute.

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

| Command | What it does |
|---|---|
| `cat > sweep.sh <<'EOF' ... EOF` | Write the array job script. |
| `#SBATCH --array=0-3%1` | Run tasks 0, 1, 2 and 3, at most **1** at a time. |
| `#SBATCH --output=logs/%x_%a.out` | One log per task (`%a` = task number). |
| `RATES=(...)  LR=${RATES[$SLURM_ARRAY_TASK_ID]}` | Each task picks its own learning rate from the list. |
| `rm -f results/sweep/score_*.txt logs/sweep_*.out` | Delete scores and logs from earlier sweeps. |
| `sbatch sweep.sh` | Submit the array. |
| `sleep 8; squeue --me` | Wait a moment, then show the queue. |
| `while ... do sleep 5; done` | Wait until all four tasks are done. |
| `sort -rn results/sweep/score_*.txt` | Show the four scores, best first. |

**You should see:** one task `R` and the others `PD (JobArrayTaskLimit)`, then four scores. `0.5000` means that learning rate was too high and training failed.

---

## Step 11: Dependencies
Three jobs in a chain: **prep** (cpu), then **train** (gpu), then **report** (cpu). Each starts only if the one before it succeeded.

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

| Command | What it does |
|---|---|
| `cat > prep.py <<'EOF' ... EOF` | Write a small program that downloads the data and the model. |
| `rm -f results/pipe/... logs/prep_* ...` | Delete results and logs from earlier runs. |
| `A=$(sbatch --parsable ... --wrap="python prep.py")` | Submit **prep** on the `cpu` partition and keep its job number in `A`. `--parsable` prints only the number; `--wrap` turns one command into a job. |
| `B=$(sbatch ... --dependency=afterok:$A ...)` | Submit **train** on the `gpu` partition. It waits until job `A` has finished successfully. |
| `C=$(sbatch ... --dependency=afterok:$B ...)` | Submit **report**. It waits for `B`. |
| `echo "prep=$A train=$B ..."` | Show the three job numbers. |
| `squeue --me` | Show the queue. |
| `while ... do sleep 5; done` | Wait until all three are done. |
| `cat logs/report_$C.out` | Show the report: the final score. |

**You should see:** three job numbers, the queue with `train` and `report` as `PD (Dependency)`, then a score such as `0.6904 lr=0.001`.

---

## Step 12: Checkpoint
Collects what you show your instructor.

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

| Command | What it does |
|---|---|
| `head -9 team.sh` | 1. The header of your team script. |
| `awk '...' ~/slurm-state/jobcomp.log \| tail -n 15` | 2. Your job history: each job's name, partition and state (should say `COMPLETED`). |
| `ls logs/` | 3. Your log files. |

**You should see:** your team script header, a list of jobs marked `COMPLETED`, and your log files.

---

## Step 13: Stop a job
How to stop a mistake.

```bash
rm -f logs/mistake_*.out   # clear logs from earlier runs
sbatch --job-name=mistake --partition=cpu --cpus-per-task=1 --mem=1G --output=logs/%x_%j.out --wrap="sleep 300"
sleep 3
squeue --me
scancel --name=mistake && echo "Cancelled every job named mistake"
sleep 2
squeue --me
```

| Command | What it does |
|---|---|
| `rm -f logs/mistake_*.out` | Delete logs from earlier runs. |
| `sbatch --job-name=mistake ... --wrap="sleep 300"` | Submit a job that would just wait for 5 minutes. |
| `sleep 3; squeue --me` | Show it in the queue. |
| `scancel --name=mistake` | Cancel every job with that name. To stop one job, use `scancel JOBID`. |
| `sleep 2; squeue --me` | Show the queue again: the job is gone. |

**You should see:** `mistake` in the queue, `Cancelled every job named mistake`, then an empty queue.

---

## Cheat sheet

| Command | What it does |
|---|---|
| `sbatch job.sh` | Submit a job script; returns straight away. |
| `srun CMD` | Run one command on a compute node and wait. |
| `squeue --me` | See your jobs (`PD` waiting, `R` running). |
| `sinfo` | List the partitions and their state. |
| `scancel ID` | Stop a job (`scancel --name=NAME` stops by name). |
| `sacct -j ID` | What happened to a finished job (on a big cluster). |
| `tail -n 6 logs/FILE` | Read the end of a log. |

| If you see | Do this |
|---|---|
| `GPU visible: False` | Start a new server with **GPU · 18 GB**. |
| `sbatch: command not found` | Slurm is not running: run Step 2 again. |
| `invalid partition specified: gpu` or `0 GPU(s)` | CPU-only server: start a new one with **GPU · 18 GB**. |
| `Memory specification can not be satisfied` | Ask for less memory, for example `--mem=4G`. |
| A job stays `PD` | Another job holds the GPU: wait, or `scancel` it. |
| Everything stopped after a break | The server went idle: run Steps 1 and 2, then resubmit. |
