#!/bin/bash
# One-time setup of the OpenFold3 environment on SDSC Expanse
#  - creates a micromamba env with python 3.13
#  - installs torch cu126 + openfold3 (native kernels only - NO cuEquivariance /
#    deepspeed extras, which do not support V100 sm_70)
#  - downloads the OpenFold3 p2-155k model parameters into OPENFOLD_CACHE
#
# Run this on a LOGIN NODE (long install) or adapt into a batch job.
set -euo pipefail

BASE=/expanse/lustre/scratch/ACCOUNT_PLACEHOLDER/temp_project/openfold3_mcl1
ENV=$BASE/env
export OPENFOLD_CACHE="$BASE/checkpoints"

mkdir -p "$BASE"/{data,config,scripts,outputs,logs,checkpoints}

echo "=== create env ==="
micromamba create -p "$ENV" -c conda-forge python=3.13 pip -y

echo "=== install torch cu126 ==="
micromamba run -p "$ENV" pip install --upgrade pip
micromamba run -p "$ENV" pip install --index-url https://download.pytorch.org/whl/cu126 torch

echo "=== install openfold3 (native kernels) ==="
micromamba run -p "$ENV" pip install openfold3

echo "=== verify ==="
micromamba run -p "$ENV" python - <<'PY'
import openfold3
import torch
print("openfold3 OK; torch", torch.__version__, "cuda", torch.version.cuda)
PY

echo "=== download model parameters (2.3 GB) ==="
mkdir -p "$OPENFOLD_CACHE"
echo "$OPENFOLD_CACHE" > "$OPENFOLD_CACHE/ckpt_root"
# --fail: a 4xx/5xx must abort the setup instead of saving the error page as
# the checkpoint (curl without --fail exits 0 and the job would fail later
# with a corrupt file). --retry: transient S3 errors are common on 2.3 GB.
curl -sL --fail --retry 3 --retry-delay 5 -o "$OPENFOLD_CACHE/of3-p2-155k.pt" \
  https://openfold3-data.s3.amazonaws.com/openfold3-parameters/of3-p2-155k.pt
ls -la "$OPENFOLD_CACHE/of3-p2-155k.pt"

echo "=== setup complete ==="
