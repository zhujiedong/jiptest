# Unit tests for jip_comp() with synthetic OJIP curves

# Curve with exact time anchors for every characteristic point
time_ms = c(0.02, 0.05, 0.1, 0.3, 1, 2, 5, 10, 30, 100, 300, 1000)
DC = c(100, 105, 110, 125, 150, 200, 280, 350, 420, 450, 460, 465)
FLUOR = c(80, 84, 88, 100, 120, 160, 224, 280, 336, 360, 368, 372)
dat = data.frame(
  SOURCE = "synthetic", MILLI_SEC = time_ms, DC = DC, FLUOR = FLUOR,
  stringsAsFactors = FALSE
)

r = jip_comp(dat, use_PAM = FALSE)

# expected values recomputed independently
Fv = 465 - 100
area_time = c(0, time_ms)
area_signal = c(100, DC)
Area_lower = sum(diff(area_time) * (area_signal[-1] + area_signal[-length(area_signal)]) / 2)
Area_upper = 465 * 1000 - Area_lower
VJ = (200 - 100) / Fv
VI = (420 - 100) / Fv
MO = 4 * (125 - 105) / Fv
Sm = Area_upper / Fv
phi_Po = 1 - 100 / 465
Psi_Eo = 1 - VJ
delta_Ro = (1 - VI) / (1 - VJ)
ABS_RC = MO / VJ / phi_Po
TRo_RC = MO / VJ
ETo_RC = TRo_RC * Psi_Eo
REo_RC = ETo_RC * delta_Ro
RC_ABS = 1 / ABS_RC
gamma_RC = RC_ABS / (RC_ABS + 1)
PI_ABS = (gamma_RC / (1 - gamma_RC)) * (phi_Po / (1 - phi_Po)) * (Psi_Eo / (1 - Psi_Eo))
PI_total = PI_ABS * delta_Ro / (1 - delta_Ro)

assert(r$Fo %==% 100); assert(r$Fm %==% 465); assert(r$Fv %==% 365)
assert(r$F20us %==% 100); assert(r$F50us %==% 105); assert(r$F300us %==% 125)
assert(r$FJ %==% 200); assert(r$FI %==% 420); assert(r$FP %==% 465)
assert(r$tFm %==% 1000)
assert(r$Area_lower %==% round(Area_lower, 6))
assert(r$Area_upper %==% round(Area_upper, 6))
assert(abs(r$Area_lower + r$Area_upper - r$Fm * r$tFm) < 1e-6)
assert(r$VJ %==% round(VJ, 6)); assert(r$VI %==% round(VI, 6))
assert(r$MO %==% round(MO, 6)); assert(r$Sm %==% round(Sm, 6))
assert(r$phi_Po %==% round(phi_Po, 6))
assert(r$phi_Eo %==% round(phi_Po * (1 - VJ), 6))
assert(r$phi_Ro %==% round(phi_Po * (1 - VI), 6))
assert(r$Psi_Eo %==% round(Psi_Eo, 6))
assert(r$delta_Ro %==% round(delta_Ro, 6))
assert(r$ABS_RC %==% round(ABS_RC, 6))
assert(r$TRo_RC %==% round(TRo_RC, 6))
assert(r$ETo_RC %==% round(ETo_RC, 6))
assert(r$REo_RC %==% round(REo_RC, 6))
assert(r$ECo_RC %==% round(Sm, 6))          # ECo_RC = Sm
assert(r$N %==% round(Sm * MO / VJ, 6))
assert(r$RC_ABS %==% round(RC_ABS, 6))
assert(r$gamma_RC %==% round(gamma_RC, 6))
assert(r$PI_ABS %==% round(PI_ABS, 6))
assert(r$PI_total %==% round(PI_total, 6))

# one row per call, SOURCE preserved
assert(nrow(r) %==% 1L)
assert(r$SOURCE %==% "synthetic")

# result is a plain data frame, no factor columns
assert(is.data.frame(r))
assert(!any(vapply(r, is.factor, logical(1))))

# use_PAM = TRUE reads the FLUOR column instead of DC
r_pam = jip_comp(dat, use_PAM = TRUE)
assert(r_pam$Fo %==% 80); assert(r_pam$FJ %==% 160); assert(r_pam$Fm %==% 372)

# sorting invariance: shuffled rows must give identical parameter values
set.seed(42)
r_shuffled = jip_comp(dat[sample(nrow(dat)), ], use_PAM = FALSE)
assert(identical(unname(unlist(r)), unname(unlist(r_shuffled))))

# closest-index anchoring when exact time points are absent
dat2 = data.frame(
  SOURCE = "synthetic2",
  MILLI_SEC = c(0.02, 0.07, 0.25, 0.4, 1.5, 2.4, 22, 36, 100),
  DC = c(100, 102, 106, 112, 130, 200, 410, 430, 440),
  FLUOR = 0,
  stringsAsFactors = FALSE
)
assert(has_warning(jip_comp(dat2, use_PAM = FALSE)))
r2 = suppressWarnings(jip_comp(dat2, use_PAM = FALSE))
assert(r2$Fo %==% 100); assert(is.na(r2$F50us)); assert(is.na(r2$F100us))
assert(r2$F300us %==% 106); assert(r2$FJ %==% 200); assert(r2$FI %==% 430)
r2_unrestricted = jip_comp(dat2, use_PAM = FALSE, anchor_tolerance = Inf)
assert(r2_unrestricted$F50us %==% 102); assert(r2_unrestricted$F100us %==% 102)
assert(r2$Fm %==% 440); assert(r2$tFm %==% 100)

# constant signal: Fv = 0 -> normalized parameters become NA, phi_Po = 0
dat3 = data.frame(
  SOURCE = "flat", MILLI_SEC = time_ms,
  DC = rep(50, length(time_ms)), FLUOR = rep(50, length(time_ms)),
  stringsAsFactors = FALSE
)
r3 = jip_comp(dat3)
assert(r3$Fo %==% 50); assert(r3$Fm %==% 50); assert(r3$Fv %==% 0)
assert(is.na(r3$VJ) && is.na(r3$MO) && is.na(r3$Sm) && is.na(r3$PI_ABS))
assert(r3$phi_Po %==% 0)

# invalid tolerance -> error
assert(has_error(jip_comp(dat, anchor_tolerance = -1)))
assert(has_error(jip_comp(dat, anchor_tolerance = NA)))

# missing columns -> error
assert(has_error(jip_comp(data.frame(SOURCE = "x", MILLI_SEC = 1))))
