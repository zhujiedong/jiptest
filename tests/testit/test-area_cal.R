# Unit tests for area_cal()

# Deterministic case: signal linear in log(time) -> trapezoid is exact.
# auc = ln(100); a_total = 2*ln(100); expected result = ln(100)
df = data.frame(
  MILLI_SEC = c(1, 10, 100),
  FLUOR = c(0, 1, 2),      # FLUOR = log10(t): linear in log time
  DC = c(0, 1, 2)
)
res = area_cal(df, use_PAM = TRUE)
assert(is.numeric(res) && length(res) == 1)
assert(abs(res - log(100)) < 1e-10)

# use_PAM = FALSE uses the DC column (same values here -> same result)
assert(abs(area_cal(df, use_PAM = FALSE) - log(100)) < 1e-10)

# Peak truncation: FLUOR peaks in the middle, DC rises to the end.
# Only data up to the FLUOR peak enter the calculation.
df2 = data.frame(
  MILLI_SEC = c(1, 10, 100),
  FLUOR = c(0, 5, 1),
  DC = c(0, 1, 2)
)
r_fluor = area_cal(df2, use_PAM = TRUE)
r_dc = area_cal(df2, use_PAM = FALSE)
assert(abs(r_fluor - r_dc) > 1)   # different signals -> clearly different areas
# FLUOR peak at index 2: rectangle (5-0)*(log(10)-log(1)) minus trapezoid
expect_fluor = 5 * log(10) - log(10) * (0 + 5) / 2
assert(abs(r_fluor - expect_fluor) < 1e-10)

# Constant signal: rectangle and AUC both 0
df3 = data.frame(MILLI_SEC = c(1, 10, 100), FLUOR = c(1, 1, 1), DC = c(2, 2, 2))
assert(area_cal(df3) %==% 0)
assert(area_cal(df3, use_PAM = FALSE) %==% 0)

# Peak at the first data point triggers a warning
df4 = data.frame(MILLI_SEC = c(1, 10, 100), FLUOR = c(9, 1, 2), DC = c(9, 1, 2))
assert(has_warning(area_cal(df4)))

# errors
assert(has_error(area_cal(data.frame(MILLI_SEC = 1, DC = 1))))       # missing FLUOR
assert(has_error(area_cal(data.frame(MILLI_SEC = 1, FLUOR = 1))))    # missing DC
assert(has_error(area_cal(df, use_PAM = "yes")))                     # non-logical use_PAM
assert(has_error(area_cal(df, use_PAM = c(TRUE, FALSE))))            # length > 1
