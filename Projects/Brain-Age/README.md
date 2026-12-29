# Interpretable Brain-Age Estimation from Structural MRI

> **Status: In Progress.** The FastSurfer segmentation run for the
> full IXI cohort finished on December 15, 2026: 562 subjects
> completed in the cohort run, with IXI002 skipped because it had
> already passed as the live test — 563 subjects processed in total,
> with no failures. Building the measurement table from those
> outputs and running full-cohort QC are next. **No age-prediction
> model has been trained yet**, so there are no prediction, gap, or
> visualisation results to report. Anything below marked *planned*
> is intended method, not completed work.

Predict a person's age from a T1-weighted MRI scan — their **brain
age** — then go one step further than most brain-age work: show
*which regions* make that brain look older or younger than it is,
as deviations from what is typical for that age, rendered on a 3D
brain with a "this brain vs typical brain" toggle.

Example of the intended output: a 50-year-old whose brain is
predicted at 57 has a **brain-age gap of +7 years** — their brain
*looks* older than typical. What that does and doesn't mean is
covered under [The obvious questions](#the-obvious-questions).

| | |
|---|---|
| Data | IXI — 581 T1 scans, 563 subjects with usable ages (20–86) |
| Features (*planned*) | FastSurfer aseg+DKT regional volumes (95 core labels, plus corpus callosum and cerebellar lobules), normalised by MaskVol; final feature set set after table building and QC |
| Model (*planned*) | Ridge regression — simple and interpretable first |
| Outputs (*planned*) | Predicted age, brain-age gap, per-region deviation (z-scores), 3D deviation map |
| Phase 2 (*undecided*) | Longitudinal follow-up — rate of aging over time. OASIS is out; DLBS is a verified open-access candidate that has not been adopted |

---

## Status

| Stage | State |
|---|---|
| Cohort construction + exploration (Notebook 01) | ✅ Done |
| Affine registration + atlas regional volumes (Notebooks 02–04) | ✅ Done — retained as a baseline / negative control only (see Pipeline) |
| FastSurfer feasibility gates (1 scan, then 12 stratified scans) | ✅ Done — both passed |
| Full-cohort FastSurfer segmentation run | ✅ Done December 15, 2026 — 562 completed + IXI002 skipped (already done as the live test), 0 failed |
| Measurement table from FastSurfer stats + full-cohort QC (Notebook 05b) | Next |
| Baseline model + age-bias correction | Planned |
| Per-region age norms + deviation maps | Planned |
| Real-data 3D visualisation | Planned — existing prototype uses simulated data only |
| Phase 2: longitudinal follow-up | Undecided — OASIS is out, DLBS not adopted |

---

## Why this matters

A brain-age gap is a risk signal, not a diagnosis — and the signal is real.
In a multi-cohort analysis of over 40,000 participants, a larger gap was
associated with higher risk of cognitive decline, dementia, and all-cause
mortality, and healthier lifestyle factors (not smoking, regular exercise,
moderate alcohol) were associated with slower brain aging, especially in
high-risk individuals (Zhang et al., *Communications Medicine*, 2025).
Longitudinal measures are stronger still: a faster pace of brain aging
estimated from a single scan predicted greater dementia risk (HR ≈ 1.76)
and mortality (HR ≈ 1.32) in UK Biobank and ADNI (DunedinPACNI; Elliott et
al., *Nature Aging*, 2025), and earlier work found the gap predicted
mortality in an older-adult cohort (Cole et al., *Molecular Psychiatry*,
2018).

Two limits keep this project honest. First, the gap says *that* a brain is
wearing faster, never *why* — it is a check-engine light, not a diagnosis.
Second, a single scan's gap is noisy at the individual level (this model's
expected error is several years), so the population associations above do
not license statements about any one person. That is why a longitudinal
phase, if adopted, would be built around **within-person slopes** across
repeat visits — a rising line over years is far harder to explain away
than one noisy number — and why nothing here is a clinical claim. The
value of the measurement is who to watch, how early, and whether they
are getting worse, in a field where disease is usually identified too
late.

---

## Data

- **IXI dataset** (Biomedical Image Analysis Group, Imperial College
  London): MRI of ~600 healthy adults from three London hospitals.
  This project uses the **T1 scans and ages only**.
  https://brain-development.org/ixi-dataset/ — open download,
  CC BY-SA 3.0.
- Subjects are healthy volunteers — "subjects", not patients.
- **No MRI data is in this repo.** Scans exceed GitHub's 100 MB
  per-file limit (~4.5 GB total); download IXI from the source above
  and anyone reproduces from identical data.
- The cohort roster (`subjects.csv`: `subject, age, file`) is built
  by `make_subjects.py` from `IXI.xls` + the T1 filenames.

---

## Pipeline

Steps 1–7 are implemented; 8–10 are planned. The measurement layer
was rebuilt in December 2026: the original affine atlas-warp
approach (steps 3–4 in earlier versions of this README) is retained
only as a baseline / negative control, and FastSurfer segmentation
is now the primary measurement engine.

1. **Cohort.** `make_subjects.py` maps each T1 file to its subject's
   age from `IXI.xls`.
2. **Explore.** Age distribution and 3-plane slice views (nibabel,
   matplotlib). Orientation is always read from the scan's own affine
   (`aff2axcodes`) — IXI scans here are `('P', 'S', 'R')`, never assumed.
3. **Affine baseline / negative control.** Affine registration to
   MNI152 (ANTsPy), inverse-warping the 48-region Harvard–Oxford
   cortical atlas into subject space, and normalising by a
   warp-derived ICV produced a complete 563-subject table
   (`regional_volumes_all.csv`). Auditing that table showed the
   fractions are dominated by global affine geometry rather than
   regional anatomy (PC1–PC3 = 95.9% of standardised variance;
   strongest region–age |r| ≈ 0.15; Occipital Pole zero in
   175/563 subjects), so it is **not** used as the flagship
   regional measurement. It stays in the project as a baseline /
   negative control — a worked example of a pipeline that runs
   cleanly and still measures the wrong thing.
4. **Segment (primary measurement).** FastSurfer, segmentation-only
   at 1.0 mm: core aseg+DKT labels (95 core labels) plus corpus
   callosum and cerebellar lobules, no hypothalamus module.
   SynthSeg is the planned independent check on a stratified subset
   and the fallback if FastSurfer measurements fail QC.
5. **Head-size denominator.** Regional volumes are normalised by
   FastSurfer's MaskVol. MaskVol was age-invariant across the
   12-scan gate (r = −0.02), but it is a brainmask count, **not**
   true intracranial volume, and it is never labelled ICV here.
   The eTIV route (which needs `--tal_reg` and a FreeSurfer
   licence) was not taken; calibrating MaskVol against SynthSeg
   ICV is planned as part of the independent check.
6. **Normalise.** Use `fraction = region volume / MaskVol`, so
   regions are compared relative to head size rather than as raw
   volumes. The exact feature set is finalised only after the
   measurement table is built and QC'd.
7. **Batch.** A resumable cohort script
   (`run_fastsurfer_cohort.sh`) processed the full cohort into
   `data/fastsurfer-ixi563`, skipping completed subjects. It
   finished December 15, 2026: 562 subjects completed in the run,
   IXI002 skipped because it had already passed as the live test,
   0 failures — 563 aseg+DKT and 563 cerebellar stats files.
   Building the measurement table from those stats, attaching age
   and hospital site, and running full-cohort QC (Notebook 05b)
   are next; failures will be flagged, not silently dropped.
8. **Model** *(planned).* Ridge regression from the QC'd FastSurfer
   regional fractions to chronological age, participant-level
   train/test split, reported as MAE on held-out subjects. An
   **age-bias correction** (models over-predict the young and
   under-predict the old) is fitted on training data only, then
   applied to test predictions.
9. **Interpret** *(planned).* Brain-age gap per subject, plus a
   per-region z-score against age norms (next section).
10. **Visualise** *(planned).* The z-scores coloured onto the
    segmented anatomy in 3D, with the this-brain / typical-brain
    toggle. The existing prototype uses simulated data only;
    simulated values are never presented as findings.

**Rules throughout:** participant-level splits; corrections and
norms fitted on training data only; baselines before anything
complex; failures flagged, not silently dropped; no clinical claims.

---

## The obvious questions

**Where does the "typical brain" at a given age come from?**
Nowhere external — it's built from this cohort. For each region, fit
the expected fraction as a function of age across the reference
(training) subjects: that fit, plus the spread of residuals around
it, defines what's typical at any age. A subject's z-score is
`(observed − expected at their age) / residual spread`. The "typical
brain" in the visualisation is that same fit rendered — every region
at its expected value (z = 0), on the same anatomy; the toggle
changes colours only. It is not a downloaded scan, not one "typical
person", and not the MNI152 template (an average of mostly young
adults — used here only as a spatial reference in the affine
baseline). Published brain charts aren't interchangeable: different
features, different parcellation. Norms are fitted on training
subjects only, never on the subjects being scored.

**How do we tell if a brain is aging rapidly?**
In Phase 1, we don't — and the wording matters. One scan gives a
*gap*, not a *rate*: +7 means "looks 7 years older than typical",
which could be a lifelong difference. Nothing about speed can be
inferred from a single time point, so Phase 1 language is
"older-appearing / younger-appearing", never "aging fast".
A rate requires repeat scans. That longitudinal phase is currently
**undecided**: OASIS is out (no application-based dataset for this
project), and DLBS (OpenNeuro ds004856) is a verified open-access
candidate that has not been adopted. If a longitudinal cohort is
adopted, the plan is to compute the gap at each visit with the same
pipeline, then take the **slope of gap over time** (e.g. brain age
advancing 1.5 years per chronological year) as the aging rate,
compared against the cohort's distribution of slopes, and only
trusted where it exceeds our measurement noise.

**How big does a gap have to be to mean anything?**
Bigger than the model's error. A gap is judged against the held-out
MAE and expressed as a percentile / z-score within the healthy
cohort's own gap distribution — descriptive bands, not a diagnostic
cutoff. It also has to look real regionally: a broad, consistent
pattern across age-sensitive regions is evidence; a gap driven by
one odd region on a QC-flagged segmentation is a processing problem.

**Why fractions instead of actual volumes?**
Because raw regional volumes scale with head size: a bigger head has
bigger regions whether or not it is aging any differently. Dividing
by a head-size denominator (here MaskVol — see Pipeline step 5 for
what it is and is not) puts subjects on a comparable footing. The
affine baseline taught the sharper version of this lesson: its
fractions were internally stable yet still dominated by registration
geometry, which is why the measurement layer was rebuilt rather than
the normalisation merely adjusted.

**Why such a simple model?**
Ridge regression's coefficients are directly readable — which
regions push the prediction up or down is the point of the project.
A fancier model is only justified after this baseline exists and
its error is known.

**Can this diagnose anything?**
No. This is a research prototype on a healthy cohort. It makes no
clinical claims, and a brain-age gap by itself is not a diagnosis
of anything.

---

## Results so far

Pipeline validation only — no model results exist yet.

- **The affine baseline failed its audit, usefully:** the complete
  563-subject atlas-fraction table is dominated by global affine
  geometry (PC1–PC3 = 95.9% of standardised variance; strongest
  region–age |r| ≈ 0.15; Occipital Pole zero in 175/563), so it is
  retained only as a baseline / negative control.
- **FastSurfer gates passed:** a one-scan lean gate (IXI342) and a
  12-scan stratified gate (3 hospitals × 4 age targets) both
  produced all 95 core labels nonzero with clean visual QC. Age
  signal was already visible at gate scale (ventricle fraction
  r = +0.77, hippocampus r = −0.72, thalamus r = −0.79), and
  MaskVol was age-invariant (r = −0.02).
- **Full cohort segmented:** the cohort run finished December 15,
  2026 — 562 subjects completed, IXI002 skipped as the already-done
  live test, 0 failures, 563 aseg+DKT and 563 cerebellar stats
  files. The measurement table and full-cohort QC are next; no
  cohort-level measurements are reported until that QC is done.

## Caveats

- **MaskVol is not ICV.** It is a brainmask count used as the
  head-size denominator because it was age-invariant at gate scale;
  it has not yet been calibrated against an independent ICV
  estimate (SynthSeg check planned). Fractions here are
  MaskVol-relative, and are labelled that way.
- **The affine table is a negative control, not a result.**
  `regional_volumes_all.csv` and the earlier pilot numbers
  (including Notebook 02's superseded IXI002 table) document the
  baseline that failed audit; they are not flagship measurements
  and should not be cited as regional anatomy.
- **Gate results are gate-scale.** The correlations above come from
  12 scans chosen to span hospitals and ages. They justify running
  the cohort, not any cohort-level claim.
- **Age only, for now.** Norms and the model use age; sex is in
  `IXI.xls` but not yet modelled — a known simplification.
- **Regional volumes only.** FastSurfer aseg+DKT fractions capture
  regional size — no cortical thickness modelling, white-matter
  microstructure, or fine anatomy beyond the parcellation — and
  results depend on the segmentation and normalisation choices
  above.

---

## Reproducing this work

```bash
# 1. Download IXI (link above) into:
#    data/IXI-T1/*.nii.gz   and   data/IXI.xls
#    (data/ is gitignored, along with venv/ and caches)

# 2. Environment — installs go in the terminal, not in notebooks
python -m venv venv
source venv/bin/activate
pip install nibabel numpy pandas matplotlib jupyter antspyx nilearn scikit-learn xlrd
python -m ipykernel install --user --name brain-age --display-name "brain-age"

# 3. Build the cohort, then run the notebooks in order
python make_subjects.py
# 01_explore.ipynb → 02_registration.ipynb → 03_batch_and_icv.ipynb
# (Notebooks 02–04 are the affine baseline / negative control.)

# 4. FastSurfer cohort run (segmentation-only, 1.0 mm, core
#    aseg+DKT + corpus callosum + cerebellar lobules).
#    The script is resumable and skips completed subjects;
#    outputs land in data/fastsurfer-ixi563.
./run_fastsurfer_cohort.sh

# 5. Next: 05b_fastsurfer_table.ipynb — build the measurement
#    table from the FastSurfer stats and run full-cohort QC.
```

```text
Projects/Brain-Age/
├── README.md                  # this file
├── 01_explore.ipynb           # cohort exploration + slice viewer
├── 02_registration.ipynb      # affine baseline: registration + first regional volumes
├── 03_batch_and_icv.ipynb     # affine baseline: ICV normalisation + batch processing
├── 05b_fastsurfer_table.ipynb  # next: FastSurfer measurement table + full-cohort QC
├── run_fastsurfer_cohort.sh   # resumable full-cohort FastSurfer run
├── make_subjects.py           # builds subjects.csv
├── subjects.csv               # cohort roster (subject, age, file)
├── regional_volumes_all.csv   # affine baseline table — negative control only
├── slice.png                  # example slice view (Notebook 01)
└── .gitignore                 # data/ venv/ __pycache__/ .ipynb_checkpoints/
```

## Roadmap

- [x] Cohort roster + exploration
- [x] Affine registration + atlas regional volumes (baseline / negative control)
- [x] FastSurfer feasibility gates (1 scan, then 12 stratified scans)
- [x] Full-cohort FastSurfer segmentation run (562 + IXI002 live test, 0 failed)
- [ ] Measurement table from FastSurfer stats + full-cohort QC (Notebook 05b)
- [ ] Baseline ridge model + age-bias correction
- [ ] Brain-age gap + per-region deviation from age norms
- [ ] Real-data 3D visualisation (this-brain vs typical-brain)
- [ ] Phase 2 — longitudinal rate of aging (cohort undecided; OASIS out, DLBS not adopted)

Parked, not planned: disease stratification, cross-dataset
generalisation, a clinical-style report mockup.

---

> IXI Dataset, Biomedical Image Analysis Group, Imperial College
> London. https://brain-development.org/ixi-dataset/ — © the IXI
> contributors, CC BY-SA 3.0. No MRI data is redistributed here.
