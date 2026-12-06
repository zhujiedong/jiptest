# Unit tests for area_cal()

# Linear rise from (0, 100) through (1, 200) to (2, 300).
# Trapezoidal integration is exact: lower = 400, upper = 300*2 - 400 = 200.
df = data.frame(
  MILLI_SEC = c(0, 1, 2),
  FLUOR = c(100, 200, 300),
  DC = c(100, 200, 300)
)
assert(area_cal(df, type = "lower") %==% 400)
assert(area_cal(df, type = "upper") %==% 200)
assert(area_cal(df, use_PAM = FALSE, type = "lower") %==% 400)
assert(area_cal(df, use_PAM = FALSE, type = "upper") %==% 200)

# Integration uses linear time, not log(time).
df_linear_time = data.frame(
  MILLI_SEC = c(0, 1, 10, 100),
  FLUOR = c(0, 1, 2, 3),
  DC = c(0, 1, 2, 3)
)
expected_lower = 0.5 + 9 * 1.5 + 90 * 2.5
assert(area_cal(df_linear_time) %==% expected_lower)
assert(area_cal(df_linear_time, type = "upper") %==% (300 - expected_lower))

# Input order does not affect the result.
assert(area_cal(df[c(3, 1, 2), ]) %==% 400)

# If acquisition starts after zero, F20us is extended back to zero.
df_origin = data.frame(MILLI_SEC = c(1, 2), FLUOR = c(100, 200), DC = c(100, 200))
assert(area_cal(df_origin) %==% 250)
assert(area_cal(df_origin, type = "upper") %==% 150)

# Peak truncation: integration stops at the first maximum.
df2 = data.frame(
  MILLI_SEC = c(0, 10, 100),
  FLUOR = c(0, 5, 1),
  DC = c(0, 1, 2)
)
assert(area_cal(df2, use_PAM = TRUE) %==% 25)
assert(area_cal(df2, use_PAM = TRUE, type = "upper") %==% 25)
assert(area_cal(df2, use_PAM = FALSE) %==% 140)
assert(area_cal(df2, use_PAM = FALSE, type = "upper") %==% 60)

# Constant signal has no meaningful fluorescence-rise maximum.
df3 = data.frame(MILLI_SEC = c(0, 1, 2), FLUOR = c(1, 1, 1), DC = c(2, 2, 2))
assert(has_warning(area_cal(df3)))
assert(is.na(suppressWarnings(area_cal(df3))))
assert(is.na(suppressWarnings(area_cal(df3, type = "upper"))))
assert(is.na(suppressWarnings(area_cal(df3, use_PAM = FALSE))))
assert(is.na(suppressWarnings(area_cal(df3, use_PAM = FALSE, type = "upper"))))

# Peak at the first data point triggers a warning and returns NA.
df4 = data.frame(MILLI_SEC = c(0, 1, 2), FLUOR = c(9, 1, 2), DC = c(9, 1, 2))
assert(has_warning(area_cal(df4)))
assert(is.na(suppressWarnings(area_cal(df4))))

# Non-finite observations are removed before integration.
df_na = rbind(df, data.frame(MILLI_SEC = NA, FLUOR = NA, DC = NA))
assert(has_warning(area_cal(df_na)))
assert(suppressWarnings(area_cal(df_na)) %==% 400)

# errors
assert(has_error(area_cal(data.frame(MILLI_SEC = 1, DC = 1))))
assert(has_error(area_cal(data.frame(MILLI_SEC = 1, FLUOR = 1), use_PAM = FALSE)))
assert(has_error(area_cal(df, use_PAM = "yes")))
assert(has_error(area_cal(df, use_PAM = c(TRUE, FALSE))))
assert(has_error(area_cal(df, use_PAM = NA)))
assert(has_error(area_cal(df, type = "log")))
assert(has_error(area_cal(transform(df, MILLI_SEC = MILLI_SEC - 1))))
