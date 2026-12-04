# OpenFold3 MCL1 protein–ligand ensemble on SDSC Expanse

Run a **Cybershuttle-runnable OpenFold3** use case on a single SDSC Expanse GPU
node: the official **MCL1 protein–ligand example**, generating an ensemble of
independent predictions across different seeds and diffusion samples.

This is a companion repo to
[proteinfold-on-expanse](https://github.com/zonca/proteinfold-on-expanse)
(AlphaFold3 via nf-core) — this one runs **OpenFold3** (open model, Apache-2.0)
semi-directly, without Nextflow, using Slurm + a micromamba env.

## Data availability

- **Hugging Face dataset** (20 predicted structures + confidences + metrics):
  [hf.co/datasets/zonca/openfold3-mcl1-expanse](https://huggingface.co/datasets/zonca/openfold3-mcl1-expanse)
- **Zenodo archive** (predictions tarballs + metrics + script):
  [doi:10.5281/zenodo.21926058](https://doi.org/10.5281/zenodo.21926058)
  (concept DOI, always the latest version; v1.1 has the corrected analysis,
  v1.0 [doi:10.5281/zenodo.21926059](https://doi.org/10.5281/zenodo.21926059)
  keeps the original files for provenance)
- **Results/Analysis**: `analysis/RESULTS.md`, `analysis/mcl1_ensemble_metrics.csv`,
  `analysis/analyze_ensemble.py`

## Why OpenFold3 / why one V100

- OpenFold3 is a fully open, bitwise-oriented reproduction of AlphaFold3
  (AlQuraishi lab / OpenFold consortium), Apache-2.0 licensed — no gated
  weights download.
- Expanse GPU node = 4× NVIDIA V100 32 GB (sm_70). OpenFold3 needs ≥ CUDA 12.1
  and ≥ 32 GB GPU memory, so each V100 is exactly at the memory floor. We
  validate on 1 V100 first, then scale to 4 GPUs as independent workers.
- Scientific goal: with enough independent predictions (different seeds), does
  the model's own confidence ranking identify consistent/good ligand poses?

## What this repo provides

| File | Purpose |
|------|---------|
| `scripts/setup_openfold3_env.sh` | One-time env install (micromamba + torch cu126 + openfold3) and model-param download |
| `scripts/run_mcl1_1gpu.slurm` | Slurm job: MCL1 ensemble on 1× V100 |
| `config/mcl1_smoke.yml` | Minimal 1-seed smoke-test runner |
| `config/mcl1_runner_1gpu.yml` | 4-seed ensemble runner (1 GPU) |
| `config/mcl1_runner_4gpu.yml` | Same runner but `devices: 4` for a full GPU node |
| `data/query_mcl1.json` | Official OpenFold3 MCL1 input (protein chains A–D + ATP ligands + SMILES ligand) |

Replace `ACCOUNT_PLACEHOLDER` with your Expanse charge account.

## Step-by-step

### 1. Create paths

```bash
export ACCOUNT=abc123   # <-- your Expanse account
mkdir -p /expanse/lustre/scratch/$USER/temp_project/openfold3_mcl1
```

Clone this repo there (or copy the files).

### 2. Set up the environment (login node, one-time)

```bash
cd /expanse/lustre/scratch/$USER/temp_project/openfold3_mcl1
bash scripts/setup_openfold3_env.sh
```

This:
- creates a micromamba env (`python 3.13`),
- installs `torch` CUDA 12.6 wheels (works on V100 sm_70) and `openfold3`,
- downloads the `of3-p2-155k.pt` model parameters (2.3 GB) into
  `$OPENFOLD_CACHE`.

> **V100 compatibility**: install **plain `openfold3`** (native PyTorch kernels).
> Do NOT install `openfold3[cuequivariance]` or `openfold3[deepspeed]` —
> those kernels are not supported on V100 (sm_70).

### 3. (Optional) Smoke test on the debug queue

Quickest possible GPU validation (1 seed, 1 sample, MSA-free, 30-min debug window):

```bash
sbatch scripts/run_mcl1_smoke.slurm
squeue -u $USER
```

Expected: 5 structures under `outputs_smoke/mcl1/seed_42/` in ~3–4 min
(measured 195.9 s for 5 samples, MSA-free, on a V100).

### 4. Run the ensemble on 1 GPU

```bash
sbatch scripts/run_mcl1_1gpu.slurm
tail -f logs/run_*.out
```

The runner uses `experiment_settings.seeds: [42, 1337, 2024, 2026]` × 5
diffusion samples = **20 predictions** (1 GPU, MSA-free). Set
`MSA_SERVER=true` when submitting to use ColabFold-server MSAs (requires
outbound access to the ColabFold server; not available from all compute nodes).

### 5. Analyze

Output per seed under `outputs/<query>/seed_<n>/`:
`<query>_seed_<n>_sample_<k>_model.pdb` + `*_confidences.json` +
`*_confidences_aggregated.json` (avg_plddt, ptm, iptm, bespoke_iptm,
sample_ranking_score, has_clash) + `timing.json`.

To rank the ensemble by confidence and compare ligand-pose consistency
(5FDR / MCL1), collect `sample_ranking_score` and `bespoke_iptm` across all
seeds/samples and cluster RMSD of the ligand between the top-ranked
predictions.

## Scaling to a full GPU node (4 V100s)

Use `config/mcl1_runner_4gpu.yml` (`pl_trainer_args: {devices: 4}`) in a job
that requests `--gpus=4` and ~90 GB RAM; the 4 GPUs act as independent
inference workers on the batch of query/seed combinations.

## Notes / gotchas (learned the hard way)

- **No `module load cuda` on compute nodes**: the CUDA modules on Expanse are
  login-node-only and torch's cu126 wheels bundle their own CUDA runtime.
- **Model-param download is interactive by default**: it asks
  `(yes/no)` and aborts in batch. Download the checkpoint directly
  (see `setup_openfold3_env.sh`):
  `s3://openfold3-data/openfold3-parameters/of3-p2-155k.pt` (public, ~2.3 GB).
- **`OPENFOLD_CACHE`**: create a `ckpt_root` file pointing to the cache dir so
  `run_openfold` finds the parameters without prompting.
- **MSA-free gets a dummy MSA** (warns `Expected MSA file ... no MSA files
  found`); accuracy is lower than with real MSAs. Use `--use-msa-server=true`
  where outbound access exists for better quality.
- **Expanse Slurm**: request `--nodes=1`, `--ntasks-per-node=1`, and use
  `--gpus=N` (not `--gres=gpu:N`).

## Cost estimate (1 GPU, MSA-free)

| Phase | Time |
|-------|------|
| Env setup (one-time) | ~10–20 min |
| Model params download (one-time) | ~2 min at ~20 MB/s |
| Smoke test (1 seed, 5 samples) | ~3–4 min |
| Ensemble (4 seeds × 5 samples = 20 preds) | ~15–30 min on 1 V100 |
| Queue wait `gpu-shared` | ~1–2 h avg |

## License

Scripts/configs: MIT. OpenFold3 model is Apache-2.0 (weights included in the
open checkpoints); cite OpenFold3 and AlphaFold3 if you use it in research.

## References

- <https://github.com/aqlaboratory/openfold-3>
- <https://openfold-3.readthedocs.io/en/latest/Installation.html>
- <https://openfold-3.readthedocs.io/en/latest/inference.html>
- <https://huggingface.co/OpenFold/OpenFold3/tree/main/examples/common_examples/mcl1>
