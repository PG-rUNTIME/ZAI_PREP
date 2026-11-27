#!/bin/bash
# Single-machine Slurm for a ZAI Notebooks server (no root needed).
# Step 1 of the Session 1.2 notebook runs this. Run it again after every server restart:
#   bash ~/slurm-lab/slurm-setup/start-slurm.sh
D=$(cd "$(dirname "$0")" && pwd)
S=$HOME/slurm-env; ST=$HOME/slurm-state; H=$(hostname); P=$D/slurm-stubs.so
[ -x $S/bin/slurmd ] || mamba create -y -q -p $S -c conda-forge slurm
[ -f $P ] || bash $D/make-stubs.sh
mkdir -p $ST/ctld $ST/d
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
SelectType=select/cons_tres
SelectTypeParameters=CR_Core_Memory
SlurmdParameters=config_overrides
ReturnToService=2
MpiDefault=none
JobCompType=jobcomp/filetxt
JobCompLoc=$ST/jobcomp.log
AccountingStorageType=accounting_storage/none
JobAcctGatherType=jobacct_gather/none
TaskProlog=$D/taskprolog.sh
GresTypes=gpu
NodeName=$H CPUs=4 RealMemory=12288 Gres=gpu:1 State=UNKNOWN
PartitionName=gpu Nodes=ALL Default=YES MaxTime=INFINITE State=UP
PartitionName=cpu Nodes=ALL MaxTime=INFINITE State=UP
CONF
echo "Name=gpu File=/dev/nvidia0" > $S/gres.conf
echo "CgroupPlugin=cgroup/v1" > $S/cgroup.conf
pkill -x slurmctld; pkill -x slurmd; sleep 1
rm -f $ST/*.pid
mkdir -p $S/sbin; ln -sf $S/bin/slurmstepd $S/sbin/slurmstepd
printf '#!/bin/bash\necho "unset LD_PRELOAD"\n' > $D/taskprolog.sh; chmod +x $D/taskprolog.sh
# Wrappers so the Slurm commands work from any terminal or notebook cell
for c in sbatch srun squeue sinfo sacct scancel scontrol salloc; do rm -f /opt/conda/bin/$c; printf '#!/bin/bash\nLD_PRELOAD=%s exec %s/bin/%s "$@"\n' $P $S $c > /opt/conda/bin/$c; chmod +x /opt/conda/bin/$c; done
LD_PRELOAD=$P $S/bin/slurmctld; sleep 2; LD_PRELOAD=$P $S/bin/slurmd; sleep 3
scontrol update nodename=$H state=resume 2>/dev/null
sinfo
