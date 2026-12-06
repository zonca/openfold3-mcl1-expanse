# Mini-benchmark pre-registration (2026-12-05, before submission)

Declared before the job is submitted. Any criterion below that fails is
reported as a failure, not reinterpreted after the fact.

## Targets and references

All queries are taken verbatim from the open `aqlaboratory/openfold-3`
repository (`examples/example_inference_inputs/`), except `mcl1_single`,
which is the official MCL1 query reduced to one protein copy (chain A plus
the ATP and tropane ligands) to test the single-chain guidance of the
recipe.

| query | reference | reference check |
|---|---|---|
| ubiquitin | PDB 1UBQ chain A | exact sequence match, 76/76 |
| pdb_7L39 (T4 lysozyme + toluene) | PDB 7L39 chain A, ligand MBN (toluene, altlocs A and C) | gapped alignment needed (crystal resolves 189 of the construct; query is canonical 164); ligand confirmed identical molecule |
| mcl1_single | PDB 5FDR protein chain A | offset alignment, 155/155 (established for the 4-copy ensemble); no ligand comparison, 5FDR's 5X3 differs |

## Run configuration

One multi-query job on SDSC Expanse: seed 42, 5 diffusion samples per query
(the runner default), presets [predict, low_mem], real MSAs from the
ColabFold server (--use-msa-server=true), 1x V100 32 GB, gpu-shared
partition, 4 h request, Slurm account redacted (see the Foundry benchmark
record).

Amendment (2026-12-06, before any run started): the walltime request is
reduced from 4 h to 90 min. The job never started in 2 h of queueing
because the 4 h request could not backfill among the multi-day requests in
the gpu-shared queue; the estimated work is 20-45 min and criterion 5
already bounds a successful run at 90 min, so the shorter request enforces
the pre-registration rather than changing it. No criterion is altered.

Amendment 2 (2026-12-06, substantive, before any run started): the run is
MSA-FREE, and criteria 2, 3 and 4 are adjusted accordingly. The ColabFold
MSA server (api.colabfold.com) is unreachable from SDSC Expanse today,
verified from both the login node and a compute node by probe job
56278933 (both endpoints time out); the August ensemble's real-MSA numbers
are unaffected. Baseline for the adjusted criteria, measured on the
2026-12-05 MSA-free smoke (4-copy MCL1, OpenBind-0, 5 samples): per-chain
intra-chain lDDT-C-alpha vs 5FDR median 0.652, range 0.634-0.706.

Adjusted criteria:
2. Protein accuracy (MSA-free): the top-ranked prediction reaches
   intra-chain lDDT-C-alpha >= 0.60 for at least 2 of the 3 targets.
3. Ligand accuracy (MSA-free, pdb_7L39): the top-ranked prediction places
   toluene within 10 A RMSD (ring-symmetry-corrected, best of altlocs A
   and C) of the crystal pose; loosened from 5 A because MSA-free ligand
   placement is markedly less reliable, and under 10 A indicates the
   pocket region rather than a random surface site.
4. Single-chain MCL1 (now apples-to-apples): the top-ranked single-chain
   MSA-free lDDT-C-alpha is within 0.05 of the MSA-free 4-copy median
   (0.652), i.e. >= 0.60, isolating the copy-permutation effect in the
   same mode and weights.

Run configuration (amended): MSA-free (--use-msa-server=false), gpu-debug
partition, 25 min request. Criteria 1 and 5 are unchanged.

## Success criteria

1. **Completion**: 15 of 15 predictions (3 queries x 5 samples) complete,
   0 failed queries.
2. **Protein accuracy**: for each target, the top-ranked prediction (by
   sample_ranking_score) reaches intra-chain lDDT-C-alpha >= 0.75 against
   its reference.
3. **Ligand accuracy (7L39)**: the top-ranked prediction places toluene
   within 5 A RMSD (ring-symmetry-corrected, best of altlocs A and C) of
   the crystal pose after protein superposition.
4. **Single-chain MCL1**: per-chain lDDT-C-alpha >= 0.89, i.e. within 0.05
   of the 4-copy ensemble median (0.939), with no chain-assignment
   ambiguity by construction.
5. **Runtime**: total job walltime <= 90 min on the single V100.
