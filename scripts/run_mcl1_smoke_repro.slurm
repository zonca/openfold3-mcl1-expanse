#!/bin/bash
#SBATCH --job-name=of3_smoke_repro
#SBATCH --output=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1/logs/smoke_repro_%j.out
#SBATCH --error=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1/logs/smoke_repro_%j.err
#SBATCH --partition=gpu-debug
#SBATCH --account=ACCOUNT_PLACEHOLDER
#SBATCH --qos=gpu-debug-normal
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=1
#SBATCH --cpus-per-task=10
#SBATCH --gpus=1
#SBATCH --mem=64G
#SBATCH --time=00:30:00

# Reproduction of the documented OpenFold3 MCL1 smoke test (run 2026-12-05,
# openfold3 0.5.1 + OpenBind-0 of3-ob-2025-06-30-174k.pt, 5/5 structures in
# 207.4 s, Slurm job 56265204). Differences from run_mcl1_smoke.slurm:
#  - account and scratch paths are placeholders, fill them in like everywhere
#    else in this repo
#  - micromamba is installed inside the project dir (the Expanse scratch root
#    /expanse/lustre/scratch/$USER is root-owned and not writable)
#  - output goes to outputs_smoke_repro so the original outputs_smoke stays
#    untouched
set -euo pipefail

BASE=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1
ENV=$BASE/env
export OPENFOLD_CACHE="$BASE/checkpoints"
export HF_HOME="$BASE/checkpoints/hf"

export PATH="$BASE/micromamba/bin:$PATH"
eval "$(micromamba shell hook --shell bash)"
micromamba activate "$ENV"

cd "$BASE"

echo "=== node/GPU check ==="
hostname
python - <<'PY'
import torch
print("torch", torch.__version__, "cuda", torch.version.cuda, "available", torch.cuda.is_available())
print("devices", torch.cuda.device_count(), "sm", torch.cuda.get_device_capability(0))
PY

echo "=== SMOKE REPRO: MCL1 1 seed, MSA-free, default parameters ==="
run_openfold predict \
  --query-json "$BASE/data/query_mcl1.json" \
  --output-dir "$BASE/outputs_smoke_repro" \
  --runner-yaml "$BASE/config/mcl1_smoke.yml" \
  --use-msa-server=false

echo "=== SMOKE DONE ==="
ls -lt "$BASE/outputs_smoke_repro" | head
