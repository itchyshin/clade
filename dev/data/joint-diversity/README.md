# Joint Genetic & Behavioural Diversity Campaign (Corrected Iteroparous Kernel)
Re-run of the 100-environment x 5-seed (`101:105`) sampled-environment sweep on the corrected iteroparous reproduction kernel (`main` @ `6fbf5e9`), extending the schema to jointly log pairwise genetic diversity (`genetic_diversity`) and Shannon-entropy behavioural diversity (`behavioral_diversity`, `n_behavioral_agents`) from `#201`.
Existing `inst/julia/scripts/sample_env.jl` and `dev/data/diversity-vald/` artifacts are left unchanged.
## Provenance
- **Base commit:** `6fbf5e9` (post-iteroparous reproduction reset & `#201` behavioural diversity)
- **Design RNG:** `Random.Xoshiro(42)` (matches the exact 100 parameter sets in `dev/data/diversity-vald/verified_results.csv` to `< 1e-12`)
- **Sampled ranges:** `move_cost` `[0, 12]`, `grass_max` `[5, 50]`, `min_repro_energy` `[50, 200]`, `energy_init` `[10, 100]`, `mutation_sd` `[0.01, 0.20]`; `grass_growth_mode = "stochastic"`
- **Simulation command:**
  ```bash
  julia --project=inst/julia inst/julia/scripts/sample_env_joint_diversity.jl 100 dev/data/joint-diversity/joint_diversity_results.csv
  ```
- **Wall time:** `328.99s` (local Windows run, 500 runs)
- **Analysis command:**
  ```bash
  Rscript dev/data/joint-diversity/analyze_joint.R > dev/data/joint-diversity/analysis-output.txt
  ```
- **R version:** `R 4.5.1` (`lme4`)
## Summary of Findings (Exploratory)
1. **Iteroparous kernel shift (paired against `verified_results.csv`):**
   - Survival rose from `309/500 (61.8%)` to `478/500 (95.6%)` with strictly one-way transitions (`both_surv=309, old_only=0, new_only=169, both_extinct=22`).
   - Mean surviving population size increased from `20.6` to `50.4` agents (`477` runs end with `>= 2` acting agents across `99` unique environments).
   - Because `[0, 12]` `move_cost` now has only `22` extinctions, Stage 1 logistic regression shows quasi-separation (`move_cost_z = -4.25 +/- 2.61`, `env_rand_var = 29.10`).
2. **Demographic confounding disappears in Stage 2 (`n = 477`):**
   - `log_final_agents_z` is null for both genetic (`-0.0033 +/- 0.0033`) and behavioural (`+0.0034 +/- 0.0118`) diversity once severe bottlenecks are lifted.
3. **Genetic and behavioural diversity respond to different/opposite levers:**
   - **Genetic diversity (Stage 2A):** dominated by `mutation_sd_z` (`+0.1925 +/- 0.0036`), with smaller negative effects of `min_repro_energy_z` (`-0.0352 +/- 0.0036`) and `move_cost_z` (`-0.0152 +/- 0.0042`), and a small positive `grass_max_z` effect (`+0.0077 +/- 0.0036`).
   - **Behavioural diversity (Stage 2B):** driven negatively by `move_cost_z` (`-0.1432 +/- 0.0155`) and `mutation_sd_z` (`-0.0533 +/- 0.0137`), and positively by `min_repro_energy_z` (`+0.0339 +/- 0.0137`).
4. **Decoupling (Stage 2C):**
   - Raw Spearman `gdiv ~ bdiv` shifts from `+0.096` (`t=50`) to `-0.340` (`t=1000`), but adjusted for environment parameters and population size, `gdiv_z` has no direct effect on `final_behavioral_diversity` (`-0.0096 +/- 0.0322`). The negative marginal correlation reflects opposing responses to `mutation_sd` and `min_repro_energy` (and collinearity between `mutation_sd` and `gdiv`), not causal suppression.