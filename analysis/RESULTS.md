# OpenFold3 MCL1 ensemble - results and analysis

Run: 1x V100 32GB (gpu-shared), OpenFold3 0.4.5, official MCL1 protein-ligand
example, real MSAs (ColabFold server), 4 seeds x 5 diffusion samples = **20 predictions**.
Total compute: 24 min 13 s on one V100.

> **Correction (2026-12-03).** The first version of this analysis (and of the
> blog post) reported corr = -0.58, protein Cα RMSD "mean 31 Å" and ligand RMSD
> "median 17 Å, range 0-34 Å". Two problems in `analyze_ensemble.py` are fixed
> here and everything was recomputed from the same predictions:
>
> 1. The structure-superposition routine applied the Kabsch rotation
>    **transposed** (`R.T` instead of `R`) and compared centered reference
>    coordinates against uncentered fitted coordinates, so both RMSD columns
>    were computed in a wrong frame.
> 2. The correlation included the reference prediction compared against
>    itself, whose RMSD is 0 **by definition**, not by measurement. As the
>    highest-ranked point with the lowest possible RMSD, it inflated the
>    negative correlation.
>
> The predictions, the confidence metrics (plddt/ptm/iptm/ranking) and the
> runtime numbers are untouched; only the two RMSD columns and the correlation
> derived from them changed. Corrected headline:
> **corr = -0.46 over the 19 measured predictions**.

## Key results

- All 20 predictions completed (exit 0), avg_plddt ~75-77 with real MSAs
  (vs ~47 MSA-free smoke test).
- `analyze_ensemble.py` superposes each complex onto the top-ranked prediction
  (protein Cα, Kabsch least-squares fit) and measures ligand RMSD (HETATM
  chains F/G/H = ATP, Z = small molecule inhibitor). The reference itself is
  kept in the table (RMSD 0) but excluded from the statistics and the
  correlation.

| metric | value |
|---|---|
| avg_plddt (20 preds) | 75.3-76.6 |
| ptm | 0.29-0.35 |
| iptm | 0.12-0.19 |
| sample_ranking_score | 0.156-0.226 |
| protein Cα RMSD to reference (n=19) | median 25.2 Å, range 16.3-30.0 Å |
| protein Cα RMSD, best of 24 chain assignments (n=19) | median 14.3 Å, range 2.4-24.2 Å |
| ligand RMSD to reference (n=19) | median 16.5 Å, range 7.2-35.3 Å |
| corr(sample_ranking_score, ligand RMSD) (n=19) | **-0.46** |

## Interpretation

- **Confidence ranking correlates with ligand-pose consistency**
  (r = -0.46 over the 19 measured predictions): higher-ranked predictions
  place the ligand more consistently, a moderate effect. This supports the
  Cybershuttle/OpenFold hypothesis that ranking can identify better poses.
  The previously published -0.58 also counted the reference against itself
  (RMSD 0 by definition), which overstated the effect.
- The large protein RMSD is real, not a superposition artifact: the input
  model has **4 identical MCL1 copies (chains A-D)** that are arranged and
  permuted differently across samples. Under the best of the 24 chain
  assignments the Cα RMSD drops to a median of 14.3 Å (as low as 2.4 Å for
  `mcl1_seed_42_sample_2`): the copies are individually well folded
  (per-chain pTM ≈ 0.87 in the top-ranked prediction) while their relative
  arrangement is not reproducible across diffusion samples.
- Insight for downstream: for a real MCL1/5FDR ligand-placement study, use a
  **single MCL1 chain + ligand** query to avoid copy permutation noise, then
  cluster ligand poses and cross-check with per-chain confidence.

## Crystal comparison vs 5FDR (protein only, added 2026-12-05)

The official MCL1 example is the 5FDR protein: the query's residues 2-156
match the crystal's resolved 171-325 exactly (155/155 by sequence
alignment, found by the script). With `5FDR.pdb` present,
`analyze_ensemble.py` measures every prediction against the experiment;
there is no by-definition point here, so all 20 predictions count.

| metric (20 predictions) | value |
|---|---|
| intra-chain lDDT-C-alpha vs crystal | median 0.939, range 0.917-0.955 |
| protein C-alpha RMSD to crystal (best of 24 chain assignments) | median 19.7 A, range 12.2-22.7 |
| corr(sample_ranking_score, lDDT-C-alpha), Pearson | -0.35 |
| corr(sample_ranking_score, protein RMSD to crystal), Pearson | -0.15 |

The individual MCL1 chains fold accurately (intra-chain lDDT-C-alpha about
0.94, the same metric family as the published OpenFold CAMEO evaluation;
Ahdritz et al., Nature Methods 21, 1514-1524, 2024,
doi 10.1038/s41592-024-02272-z), while the arrangement of the four identical
copies differs from the crystal assembly and dominates the RMSD, exactly as
it does internally (bestperm median 14.3 A). Confidence tracks fold accuracy
moderately (r = -0.35) and the assembly RMSD only weakly.

No ligand pose is compared to 5FDR, and none can be: the example's ligands
are three ATPs and a 12-heavy-atom tropane acetate, while 5FDR's ligand 5X3
is a 44-atom sulfonamide with S and Cl. The "5FDR context" of the official
example is the protein, not the ligand set.

## Mini-benchmark (2026-12-06, pre-registered, MSA-free)

Three queries from the open openfold-3 example inputs plus a single-chain
MCL1 variant, run under a pre-registration with two dated amendments
committed before the run (walltime shortened; then MSA-free with adjusted
criteria, after the ColabFold MSA server proved unreachable from SDSC
Expanse on 2026-12-06, verified from login and compute nodes by probe job
56278933). Job 56279088, gpu-debug, 11 min walltime for 15 predictions
(3 queries x 5 diffusion samples, seed 42, OpenBind-0, about 44 s per
prediction including model load).

| target | reference | top-ranked lDDT-CA | top-ranked protein RMSD | criterion | outcome |
|---|---|---|---|---|---|
| ubiquitin | 1UBQ | 0.812 | 2.38 A | >= 0.60, 2 of 3 targets | PASS (0.812) |
| pdb_7L39 (T4 lysozyme + toluene) | 7L39 | 0.388 | 18.30 A (toluene 5.68 A) | >= 0.60, 2 of 3 targets; toluene < 10 A | FAIL (lDDT); PASS (toluene 5.68 A) |
| mcl1_single | 5FDR | 0.568 | 12.97 A | >= 0.60 (within 0.05 of the MSA-free 4-copy median 0.652) | FAIL |

Criteria outcomes (per the amended pre-registration): completion 15/15
PASS, walltime 11 min PASS, protein accuracy FAIL (only 1 of 3 targets),
toluene pose PASS (5.68 A against the amended < 10 A), single-chain MCL1
FAIL (0.568 against >= 0.60). Three of five criteria pass.

Correction (2026-12-06): the first evaluation of this run scored the
toluene pose as FAIL because analyze_miniset.py still carried the original
pre-registration thresholds (0.75 lDDT, 5 A toluene, 0.89 single-chain)
instead of the amendment-2 values (0.60, 10 A, 0.60). The script was
corrected to the amended thresholds and re-run; the underlying
measurements are unchanged, only the criteria evaluation was wrong.

Interpretation, reported as pre-registered failures without
reinterpretation: MSA-free mode folds the small, ultra-stable ubiquitin
well (lDDT 0.81, 2.4 A, remarkably uniform across the five samples) but
not lysozyme or single-chain MCL1. The August real-MSA ensemble reaches
per-chain lDDT 0.939 on the same MCL1 protein, so the gap is the MSA
source, not the model. MSA-free mode suits runtime and smoke validation,
not accuracy-critical predictions. Also note that in the single-chain
MCL1 set the top-ranked sample was not the best fold (rank-first lDDT
0.568 versus 0.736 for the best sample), so the confidence ranking is not
a reliable fold selector in this regime at n=5.

## Files

- `mcl1_ensemble_metrics.csv` - per-prediction confidence + RMSD table
  (includes `prot_rmsd_bestperm`, the best-chain-assignment diagnostic, and
  the crystal columns `prot_rmsd_crystal` and `lddt_ca_crystal`)
- `analyze_ensemble.py` - reproducible analysis script
- `5FDR.pdb` - experimental reference (RCSB), enables the crystal comparison
- `miniset_preregistration.md` - the mini-benchmark pre-registration with
  both dated amendments
- `analyze_miniset.py` + `miniset_metrics.csv` - the mini-benchmark
  evaluation and its per-prediction table (1UBQ.pdb and 7L39.pdb are the
  additional references)
- `verify_results.py` - independent verification of the results (biotite
  superposition, Hungarian ligand RMSD, Kabsch rotation recovery); all
  checks pass
- `joblogs/` - Slurm logs of the successful runs and the four instructive
  failed attempts
- full predictions: `outputs/mcl1/seed_{42,1337,2024,2026}/` (also on the
  Hugging Face dataset and the Zenodo archive)
