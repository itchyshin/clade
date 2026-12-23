d <- read.csv("dev/data/joint-diversity/joint_diversity_results.csv",
              na.strings = "NA", stringsAsFactors = FALSE)
stopifnot(nrow(d) == 500L, ncol(d) == 34L)
params <- c("move_cost", "grass_max", "min_repro_energy", "energy_init", "mutation_sd")
seeds  <- 101:105
pairs  <- paste(d$env_id, d$seed, sep = ":")
expected <- as.vector(outer(1:100, seeds, paste, sep = ":"))
stopifnot(!anyDuplicated(pairs), setequal(pairs, expected),
          all(table(d$env_id) == 5L), all(is.finite(as.matrix(d[params]))))
for (v in params) {
  stopifnot(all(tapply(d[[v]], d$env_id, function(x) length(unique(x))) == 1L))
}
extinct_flag <- tolower(as.character(d$extinct)) == "true"
stopifnot(all(!is.na(extinct_flag)),
          all(extinct_flag == (d$final_agents == 0)),
          all(d$final_n_behavioral_agents >= 0 & d$final_n_behavioral_agents <= d$final_agents))
# Validate behavioral diversity bounds [0, ln(5)] and NA contract
has_final_beh <- d$final_n_behavioral_agents > 0
stopifnot(all(is.finite(d$final_behavioral_diversity[has_final_beh])),
          all(is.na(d$final_behavioral_diversity[!has_final_beh])),
          all(d$final_behavioral_diversity[has_final_beh] >= 0 &
              d$final_behavioral_diversity[has_final_beh] <= log(5) + 1e-5))
snaps <- c(50, 100, 200, 500, 1000)
for (t in snaps) {
  ac <- d[[paste0("agents_", t)]]
  dv <- d[[paste0("div_", t)]]
  bv <- d[[paste0("bdiv_", t)]]
  nb <- d[[paste0("nbag_", t)]]
  reached <- d$final_tick >= t
  has_b   <- reached & !is.na(nb) & nb > 0
  stopifnot(all(!is.na(ac[reached])), all(is.na(ac[!reached])),
            all(!is.na(dv[reached])), all(is.na(dv[!reached])),
            all(!is.na(nb[reached])), all(is.na(nb[!reached])),
            all(is.finite(bv[has_b])), all(is.na(bv[!has_b])))
}
cat("=== DATA INTEGRITY PASSED (500 rows, 34 cols) ===\n")
cat(sprintf("extinct: %d | survivors: %d | one_agent: %d | >=2_agents: %d | >=2_beh_agents: %d\n",
            sum(extinct_flag), sum(d$final_agents > 0), sum(d$final_agents == 1),
            sum(d$final_agents >= 2), sum(d$final_n_behavioral_agents >= 2)))
# ── Direct comparison with pre-fix verified_results.csv ───────────────────────
legacy_path <- "dev/data/diversity-vald/verified_results.csv"
if (file.exists(legacy_path)) {
  old <- read.csv(legacy_path, na.strings = "NA", stringsAsFactors = FALSE)
  m <- merge(old, d, by = c("env_id", "seed"), suffixes = c("_old", "_new"))
  stopifnot(nrow(m) == 500L,
            max(abs(m$move_cost_old - m$move_cost_new)) < 1e-12,
            max(abs(m$mutation_sd_old - m$mutation_sd_new)) < 1e-12)
  old_surv <- m$final_agents_old > 0
  new_surv <- m$final_agents_new > 0
  cat("\n=== KERNEL COMPARISON: PRE-FIX (verified_results) vs CORRECTED ITEROPAROUS ===\n")
  cat(sprintf("Survival: old = %d/500 (%.1f%%) | new = %d/500 (%.1f%%)\n",
              sum(old_surv), 100 * mean(old_surv), sum(new_surv), 100 * mean(new_surv)))
  cat(sprintf("Survival transitions: both_surv=%d, old_only=%d, new_only=%d, both_extinct=%d\n",
              sum(old_surv & new_surv), sum(old_surv & !new_surv),
              sum(!old_surv & new_surv), sum(!old_surv & !new_surv)))
  cat(sprintf("Mean final_agents (among survivors): old = %.1f | new = %.1f\n",
              mean(m$final_agents_old[old_surv]), mean(m$final_agents_new[new_surv])))
  cat(sprintf("Mean final_genetic_diversity (among >=2): old = %.4f | new = %.4f\n",
              mean(m$final_genetic_diversity_old[m$final_agents_old >= 2]),
              mean(m$final_genetic_diversity_new[m$final_agents_new >= 2])))
}
# ── Snapshot associations: Population, Genetic Div, Behavioural Div ───────────
cat("\n=== SNAPSHOT CORRELATIONS (Spearman) ===\n")
for (t in snaps) {
  a <- d[[paste0("agents_", t)]]
  g <- d[[paste0("div_", t)]]
  b <- d[[paste0("bdiv_", t)]]
  ok <- !is.na(a) & !is.na(g) & !is.na(b) & a >= 2
  cat(sprintf("t=%4d (n=%3d): agents~gdiv=%.3f | agents~bdiv=%.3f | gdiv~bdiv=%.3f\n",
              t, sum(ok),
              cor(a[ok], g[ok], method = "spearman"),
              cor(a[ok], b[ok], method = "spearman"),
              cor(g[ok], b[ok], method = "spearman")))
}
if (!requireNamespace("lme4", quietly = TRUE)) stop("lme4 package is required")
capture_fit <- function(expr) {
  warns <- character()
  fit <- withCallingHandlers(expr, warning = function(w) {
    warns <<- c(warns, conditionMessage(w))
    invokeRestart("muffleWarning")
  })
  list(fit = fit, warnings = unique(warns))
}
print_coef_table <- function(fit, keep_vars, odds_ratio = FALSE) {
  cf <- coef(summary(fit))[keep_vars, , drop = FALSE]
  est <- cf[, "Estimate"]; se <- cf[, "Std. Error"]
  out <- cbind(estimate = est, SE = se, lower = est - 1.96 * se, upper = est + 1.96 * se)
  if (odds_ratio) {
    out <- cbind(out, OR = exp(est), OR_lower = exp(est - 1.96 * se), OR_upper = exp(est + 1.96 * se))
  }
  print(round(out, 4))
  cat(sprintf("singular=%s | env_rand_var=%.5f | warnings=%s\n",
              lme4::isSingular(fit),
              as.data.frame(lme4::VarCorr(fit))$vcov[1],
              paste(fit@optinfo$conv$lme4$messages, collapse = " | ")))
}
# ── Stage 1: Survival ─────────────────────────────────────────────────────────
for (v in params) d[[paste0(v, "_z")]] <- as.numeric(scale(d[[v]]))
zvars <- paste0(params, "_z")
ctrl <- lme4::glmerControl(optimizer = "bobyqa", optCtrl = list(maxfun = 2e5))
s1 <- capture_fit(lme4::glmer(
  survived ~ move_cost_z + grass_max_z + min_repro_energy_z + energy_init_z + mutation_sd_z +
    factor(seed) + (1 | env_id),
  data = transform(d, survived = as.integer(!extinct_flag)),
  family = binomial, control = ctrl
))
cat("\n=== STAGE 1: SURVIVAL (n = 500) ===\n")
print_coef_table(s1$fit, zvars, odds_ratio = TRUE)
# ── Stage 2 sample: survivors with >= 2 agents and >= 2 acting agents ─────────
s2 <- d[d$final_agents >= 2 & d$final_n_behavioral_agents >= 2, ]
for (v in params) s2[[paste0(v, "_z")]] <- as.numeric(scale(s2[[v]]))
s2$log_final_agents_z <- as.numeric(scale(log(s2$final_agents)))
s2$gdiv_z             <- as.numeric(scale(s2$final_genetic_diversity))
cat(sprintf("\n=== STAGE 2 SAMPLE (n = %d; %d unique envs) ===\n",
            nrow(s2), length(unique(s2$env_id))))
cat(sprintf("Genetic div:     mean=%.4f, sd=%.4f, range=[%.4f, %.4f]\n",
            mean(s2$final_genetic_diversity), sd(s2$final_genetic_diversity),
            min(s2$final_genetic_diversity), max(s2$final_genetic_diversity)))
cat(sprintf("Behavioral div:  mean=%.4f, sd=%.4f, range=[%.4f, %.4f] (max ln(5)=%.4f)\n",
            mean(s2$final_behavioral_diversity), sd(s2$final_behavioral_diversity),
            min(s2$final_behavioral_diversity), max(s2$final_behavioral_diversity), log(5)))
# Stage 2A: Genetic diversity
s2a <- capture_fit(lme4::lmer(
  final_genetic_diversity ~ move_cost_z + grass_max_z + min_repro_energy_z +
    energy_init_z + mutation_sd_z + log_final_agents_z + factor(seed) + (1 | env_id),
  data = s2, REML = TRUE
))
cat("\n=== STAGE 2A: CONDITIONAL GENETIC DIVERSITY ===\n")
print_coef_table(s2a$fit, c(zvars, "log_final_agents_z"))
# Stage 2B: Behavioural diversity
s2b <- capture_fit(lme4::lmer(
  final_behavioral_diversity ~ move_cost_z + grass_max_z + min_repro_energy_z +
    energy_init_z + mutation_sd_z + log_final_agents_z + factor(seed) + (1 | env_id),
  data = s2, REML = TRUE
))
cat("\n=== STAGE 2B: CONDITIONAL BEHAVIOURAL DIVERSITY ===\n")
print_coef_table(s2b$fit, c(zvars, "log_final_agents_z"))
# Stage 2C: Does genetic diversity predict behavioural diversity beyond env + demography?
s2c <- capture_fit(lme4::lmer(
  final_behavioral_diversity ~ gdiv_z + move_cost_z + grass_max_z + min_repro_energy_z +
    energy_init_z + mutation_sd_z + log_final_agents_z + factor(seed) + (1 | env_id),
  data = s2, REML = TRUE
))
cat("\n=== STAGE 2C: GENETIC -> BEHAVIOURAL COUPLING (ADJUSTED) ===\n")
print_coef_table(s2c$fit, c("gdiv_z", zvars, "log_final_agents_z"))