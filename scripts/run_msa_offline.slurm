#!/bin/bash
#SBATCH --job-name=of3_msa_offline
#SBATCH --output=/expanse/lustre/scratch/zonca/temp_project/openfold3_mcl1/logs/msa_offline_%j.out
#SBATCH --error=/expanse/lustre/scratch/zonca/temp_project/openfold3_mcl1/logs/msa_offline_%j.err
#SBATCH --partition=gpu-debug
#SBATCH --account=sdp173
#SBATCH --qos=gpu-debug-normal
#SBATCH --nodes=1
#SBATCH --ntasks-per-node=1
#SBATCH --cpus-per-task=10
#SBATCH --gpus=1
#SBATCH --mem=64G
#SBATCH --time=00:30:00

# Offline MSA test (2026-12-07): run the accuracy path with the pre-fetched
# ColabFold MSA archive (Zenodo v1.3, msas_colabfold_2026-12-07.tar.gz) and
# no access to the MSA server, demonstrating the two-stage flow of the recipe
# (run_openfold align-msa-server on a machine with egress, then predict from
# the local alignments). Same hardware, env and runner config as the
# 2026-12-05 MSA-free reproduction (job 56265204), so the confidence values
# are directly comparable.
set -euo pipefail

BASE=/expanse/lustre/scratch/zonca/temp_project/openfold3_mcl1
ENV=$BASE/env
export OPENFOLD_CACHE="$BASE/checkpoints"
export HF_HOME="$BASE/checkpoints/hf"

export PATH="$BASE/micromamba/bin:$PATH"
eval "$(micromamba shell hook --shell bash)"
micromamba activate "$ENV"

cd "$BASE/msa_offline_test"

echo "=== egress check (expected: unreachable) ==="
curl -s --max-time 8 -o /dev/null -w "api.colabfold.com HTTP %{http_code}\n" https://api.colabfold.com/ || echo "api.colabfold.com UNREACHABLE (as expected on compute nodes)"

echo "=== archive contents ==="
ls mcl1_msas/
python - <<'PY'
import json
d = json.load(open("mcl1_msas/query_msa.json"))
ch = [c for c in d["queries"]["mcl1"]["chains"] if c["molecule_type"] == "PROTEIN"][0]
print("main MSA:", ch["main_msa_file_paths"])
print("template alignment:", ch["template_alignment_file_path"])
PY

echo "=== node/GPU check ==="
hostname
python - <<'PY'
import torch
print("torch", torch.__version__, "cuda", torch.version.cuda, "available", torch.cuda.is_available())
print("devices", torch.cuda.device_count(), "sm", torch.cuda.get_device_capability(0))
PY

echo "=== PREDICT: MCL1 1 seed x 5 samples, MSAs from the local archive, no server ==="
run_openfold predict \
  --query-json mcl1_msas/query_msa.json \
  --output-dir "$BASE/outputs_msa_offline" \
  --runner-yaml "$BASE/config/mcl1_smoke.yml" \
  --use-msa-server=false \
  --use-templates=false

echo "=== DONE ==="
ls -lt "$BASE/outputs_msa_offline" | head
