# Job logs (provenance, analysis/joblogs)

Slurm logs of the OpenFold3 runs on SDSC Expanse, kept as provenance for
the results in `analysis/RESULTS.md` and for the Foundry benchmark record
`openfold3-expanse-v100-mcl1`. All runs used account-redacted scripts from
this repository, one NVIDIA V100 32 GB (sm_70), and the environment frozen
in `env_freeze_2026-12-05.txt`.

## Successful runs

| log | job | partition | what it shows |
|---|---|---|---|
| `smoke_repro_56265204.out/.err` | 56265204 | gpu-debug | smoke-test reproduction with openfold3 0.5.1 + OpenBind-0: 5/5 structures, 207.4 s prediction |
| `msa_offline_56309625.out/.err` | 56309625 | gpu-debug | offline MSA test with the Zenodo v1.3 archive (msas_colabfold_2026-12-07.tar.gz): 5/5 predictions from local alignments with api.colabfold.com unreachable from the node, avg_plddt 73.6-74.7 |
| `miniset_56279088.out/.err` | 56279088 | gpu-debug | pre-registered mini-benchmark (MSA-free per amendment 2): 15/15 predictions in 11 min |
| `probe_56278933.out` | 56278933 | gpu-debug | ColabFold MSA server reachability probe from a compute node: both endpoints time out (the reason for amendment 2) |

## The four failed attempts of 2026-12-05 (instructive, kept deliberately)

Each documents one failure mode of the version/parameter drift described
in the README gotchas:

| log | job | failure |
|---|---|---|
| `smoke_repro_56262526.out/.err` | 56262526 | openfold3 0.5.1 refuses to run: default checkpoint is now OpenBind-0, the setup-script's of3-p2-155k.pt is not found |
| `smoke_repro_56262773.out/.err` | 56262773 | openfold3 0.4.5 crashes in the biotite AtomArrayStack annotation path under the 2026 dependency stack |
| `smoke_repro_56263557.out/.err` | 56263557 | of3-p2-155k.pt cannot be loaded by 0.5.1: checkpoint state_dict keys do not match the model |
| `smoke_repro_56264154.out/.err` | 56264154 | same 0.4.5 crash with biotite 1.8.0, proving the trigger is pytorch-lightning 2.6.x, not biotite |
