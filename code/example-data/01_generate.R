## ---------------------------------------------------------------------------
## 01_generate.R -- builds the four linked datasets and writes .dta + .csv.
##
## Sourced by 00_run.R, which sets the seed, the paths and the helpers.
## Leaves behind: hh, ind, cons, inc (plain tibbles) and ach (achieved stats).
## ---------------------------------------------------------------------------

message("-- generating --")

## ===========================================================================
## 1. Sampling frame: region, urban, stratum, primary sampling unit
## ===========================================================================

region_names <- c("Northern", "Central", "Eastern", "Western", "Capital District")
region_p     <- c(0.18, 0.22, 0.20, 0.22, 0.18)
urban_p      <- c(0.28, 0.45, 0.25, 0.35, 0.90)   # urban share IN THE SAMPLE

region  <- sample.int(5L, N_HH, replace = TRUE, prob = region_p)
urban   <- rbinom(N_HH, 1L, urban_p[region])
stratum <- (region - 1L) * 2L + urban + 1L        # 1..10, rural then urban

stratum_names <- as.vector(rbind(paste(region_names, "rural"),
                                 paste(region_names, "urban")))

## Households are grouped into sampling units of 10-14 within each stratum.
psu <- integer(N_HH)
next_psu <- 0L
for (s in 1:10) {
  idx <- sample(which(stratum == s))
  sizes <- integer(0)
  while (sum(sizes) < length(idx)) sizes <- c(sizes, sample(10:14, 1))
  psu[idx] <- next_psu + rep(seq_along(sizes), sizes)[seq_along(idx)]
  next_psu <- max(psu)
}
n_psu <- next_psu

psu_region <- tapply(region, psu, `[`, 1L)
psu_urban  <- tapply(urban, psu, `[`, 1L)

## ===========================================================================
## 2. The one latent term everything hangs off: household permanent income
## ===========================================================================

region_eff <- c(-0.12, 0.02, -0.16, 0.04, 0.22)

psu_re <- rnorm(n_psu, 0, 0.25)                    # cluster effect -> design effect
lat_inc <- 0.40 * urban + region_eff[region] + psu_re[psu] + rnorm(N_HH, 0, 0.90)

## ===========================================================================
## 3. Household size and interview month
## ===========================================================================

lambda <- ifelse(urban == 1L, 2.87, 4.00) * exp(-0.06 * lat_inc)
hhsize <- clamp(1L + rpois(N_HH, lambda), 1L, 14L)

interview_month <- sample.int(12L, n_psu, replace = TRUE)[psu]

## ===========================================================================
## 4. Geography: invented coordinates with a believable cluster structure
## ===========================================================================

## Regional centres inside the fictional bounding box (lon 20-28, lat 4-12).
region_lon <- c(23.50, 23.60, 26.20, 21.30, 23.80)
region_lat <- c(10.40,  8.40,  7.20,  7.40,  5.40)
n_cities   <- c(2L, 3L, 2L, 2L, 1L)

city_lon <- city_lat <- city_reg <- numeric(0)
for (r in 1:5) {
  city_lon <- c(city_lon, region_lon[r] + rnorm(n_cities[r], 0, 0.45))
  city_lat <- c(city_lat, region_lat[r] + rnorm(n_cities[r], 0, 0.45))
  city_reg <- c(city_reg, rep(r, n_cities[r]))
}

psu_lon <- psu_lat <- numeric(n_psu)
for (p in seq_len(n_psu)) {
  r <- psu_region[p]
  if (psu_urban[p] == 1L) {
    k <- sample(which(city_reg == r), 1)
    psu_lon[p] <- city_lon[k] + rnorm(1, 0, 0.06)
    psu_lat[p] <- city_lat[k] + rnorm(1, 0, 0.06)
  } else {
    psu_lon[p] <- region_lon[r] + rnorm(1, 0, 0.50)
    psu_lat[p] <- region_lat[r] + rnorm(1, 0, 0.50)
  }
}

lon <- round(clamp(psu_lon[psu] + rnorm(N_HH, 0, 0.010), BBOX$lon[1], BBOX$lon[2]), 5)
lat <- round(clamp(psu_lat[psu] + rnorm(N_HH, 0, 0.010), BBOX$lat[1], BBOX$lat[2]), 5)

## ===========================================================================
## 5. Design weights: urban oversampled, grossed up to POP_HH households
## ===========================================================================

pop_region_share <- c(0.20, 0.23, 0.19, 0.22, 0.16)
pop_urban_share  <- c(0.20, 0.34, 0.18, 0.26, 0.82)   # urban share IN THE POPULATION

pop_stratum <- as.vector(rbind(pop_region_share * (1 - pop_urban_share),
                               pop_region_share * pop_urban_share))
pop_stratum <- pop_stratum / sum(pop_stratum)

n_stratum <- as.integer(table(factor(stratum, levels = 1:10)))
base_w    <- POP_HH * pop_stratum / n_stratum

hhweight <- base_w[stratum] * exp(rnorm(N_HH, 0, 0.08))   # non-response adjustment
hhweight <- round(hhweight * POP_HH / sum(hhweight), 4)

## ===========================================================================
## 6. The household roster
## ===========================================================================

head_male <- rbinom(N_HH, 1L, 0.78)
head_age  <- clamp(round(rnorm(N_HH, 41, 11)), 18L, 88L)
p_spouse  <- ifelse(hhsize >= 2L, clamp(0.50 + 0.09 * pmin(hhsize, 4L), 0, 0.86), 0)
spouse    <- rbinom(N_HH, 1L, p_spouse)

n_ppl <- sum(hhsize)
i_hhid <- rep(seq_len(N_HH), hhsize)
i_pid  <- sequence(hhsize)
i_age  <- integer(n_ppl)
i_male <- integer(n_ppl)
i_rel  <- integer(n_ppl)
row0   <- cumsum(c(1L, head(hhsize, -1)))

for (i in seq_len(N_HH)) {
  n <- hhsize[i]
  a <- integer(n); m <- integer(n); rl <- integer(n)

  a[1] <- head_age[i]; m[1] <- head_male[i]; rl[1] <- 1L
  k <- 1L

  if (n >= 2L && spouse[i] == 1L) {
    k <- 2L
    gap  <- clamp(round(rnorm(1, if (head_male[i] == 1L) -4 else 4, 4)), -8, 8)
    a[2] <- clamp(head_age[i] + gap, 18L, 92L)
    m[2] <- 1L - head_male[i]
    rl[2] <- 2L
  }

  if (n > k) {
    r <- n - k
    role <- sample(c(3L, 4L, 5L), r, replace = TRUE, prob = c(0.87, 0.11, 0.02))
    ages <- integer(r)

    is_ch <- role == 3L
    if (any(is_ch)) {
      g <- pmin(18 + round(rgamma(sum(is_ch), shape = 2.4, scale = 6.2)), 40)
      ac <- head_age[i] - g
      ## A young head cannot have a child 30 years younger: spread those
      ## children evenly over the ages the head's own age actually allows,
      ## rather than piling them all onto age 0.
      bad <- ac < 0
      if (any(bad)) ac[bad] <- sample.int(max(1L, head_age[i] - 17L), sum(bad), TRUE) - 1L
      ages[is_ch] <- ac
    }
    is_or <- role == 4L
    if (any(is_or)) {
      typ <- sample(1:3, sum(is_or), replace = TRUE, prob = c(0.45, 0.32, 0.23))
      ages[is_or] <- ifelse(typ == 1L, clamp(head_age[i] + sample(18:36, sum(is_or), TRUE), 40L, 98L),
                     ifelse(typ == 2L, sample(0:14, sum(is_or), TRUE),
                                       sample(16:48, sum(is_or), TRUE)))
    }
    is_nr <- role == 5L
    if (any(is_nr)) ages[is_nr] <- sample(15:58, sum(is_nr), replace = TRUE)

    a[(k + 1):n]  <- ages
    m[(k + 1):n]  <- rbinom(r, 1L, 0.51)
    rl[(k + 1):n] <- role
  }

  sl <- row0[i]:(row0[i] + n - 1L)
  i_age[sl] <- a; i_male[sl] <- m; i_rel[sl] <- rl
}

i_head    <- as.integer(i_rel == 1L)
i_urban   <- urban[i_hhid]
i_lat_inc <- lat_inc[i_hhid]

## ===========================================================================
## 7. Education
## ===========================================================================

cohort <- 0.022 * (45 - i_age)
sidx <- -0.45 + 0.32 * i_urban + 0.32 * i_lat_inc + cohort + 0.22 * i_male +
        rnorm(n_ppl, 0, 1)

educ <- findInterval(sidx, c(-1.00, 0.34, 1.28))          # 0..3
educ <- pmin(educ, ifelse(i_age < 12L, 1L, ifelse(i_age < 18L, 2L, 3L)))
educ[i_age < 6L] <- NA_integer_

educ_years <- rep(NA_integer_, n_ppl)
ok <- !is.na(educ)
educ_years[ok] <- c(0L, 5L, 10L, 15L)[educ[ok] + 1L] +
                  c(0L, 0L, 0L, 0L)[educ[ok] + 1L]
draw <- sample(-1:1, n_ppl, replace = TRUE)
educ_years[ok] <- educ_years[ok] + ifelse(educ[ok] == 0L, 0L, draw[ok] + sample(0:1, sum(ok), TRUE))
educ_years <- clamp(educ_years, 0L, 17L)
educ_years[ok] <- pmin(educ_years[ok], pmax(0L, i_age[ok] - 6L))

## Item nonresponse: about 2 percent of everyone aged 6 and over.
miss <- which(i_age >= 6L)[rbinom(sum(i_age >= 6L), 1L, 0.02) == 1L]
educ[miss] <- NA_integer_
educ_years[miss] <- NA_integer_

## ===========================================================================
## 8. Marital status (15+) and school attendance (5-24)
## ===========================================================================

marital <- rep(NA_integer_, n_ppl)
ad <- which(i_age >= 15L)

band <- findInterval(i_age[ad], c(20, 25, 35, 50, 65))        # 0..5
p_single   <- c(0.95, 0.68, 0.34, 0.17, 0.10, 0.07)[band + 1L]
p_widowed  <- c(0.00, 0.01, 0.02, 0.06, 0.16, 0.34)[band + 1L] *
              ifelse(i_male[ad] == 1L, 0.35, 1.00)
p_divorced <- c(0.01, 0.03, 0.06, 0.07, 0.06, 0.04)[band + 1L]
p_married  <- pmax(0.02, 1 - p_single - p_widowed - p_divorced)

pm <- cbind(p_single, p_married, p_widowed, p_divorced)
pm <- pm / rowSums(pm)
u  <- runif(length(ad))
marital[ad] <- max.col(u < t(apply(pm, 1, cumsum)), ties.method = "first")

## Married couples: if a household has a spouse, head and spouse are married.
mar_pair <- which(i_rel %in% c(1L, 2L) & spouse[i_hhid] == 1L & i_age >= 15L)
marital[mar_pair] <- 2L

attending_school <- rep(NA_integer_, n_ppl)
sc <- which(i_age >= 5L & i_age <= 24L)
p_att <- approx(x = c(5, 6, 7, 12, 15, 18, 21, 24),
                y = c(0.55, 0.85, 0.94, 0.93, 0.78, 0.52, 0.26, 0.11),
                xout = i_age[sc])$y
p_att <- clamp(p_att * (1 + 0.10 * i_urban[sc] + 0.06 * i_lat_inc[sc]), 0.01, 0.98)
attending_school[sc] <- rbinom(length(sc), 1L, p_att)

## ===========================================================================
## 9. Labour force participation, industry, formality, earnings
## ===========================================================================

wa <- which(i_age >= 15L & i_age <= 64L)                 # working-age
age_f <- approx(x = c(15, 20, 25, 45, 55, 64),
                y = c(0.30, 0.80, 1.00, 1.00, 0.85, 0.62),
                xout = i_age[wa])$y
att <- ifelse(is.na(attending_school[wa]), 0L, attending_school[wa])
raw_p <- age_f * (1 - 0.72 * att) * (1 + 0.10 * i_urban[wa] * (i_male[wa] == 0L))

## Rescale so the headline participation rates land on 85 and 55 percent.
p_lfp <- raw_p
for (sex in 0:1) {
  s <- i_male[wa] == sex
  target <- if (sex == 1L) 0.85 else 0.55
  for (it in 1:8) {
    k <- target / mean(p_lfp[s])
    p_lfp[s] <- pmin(0.99, p_lfp[s] * k)
  }
}
works <- rbinom(length(wa), 1L, p_lfp) == 1L
emp <- wa[works]
n_emp <- length(emp)

e_educ_years <- ifelse(is.na(educ_years[emp]), 6L, educ_years[emp])   # imputed for the model only
e_age   <- i_age[emp]
e_male  <- i_male[emp]
e_urban <- i_urban[emp]
e_lat   <- i_lat_inc[emp]
e_reg   <- region[i_hhid[emp]]

## Industry: agriculture rural and low-education, services urban and educated.
u_agr  <- 1.98 - 1.70 * e_urban - 0.13 * e_educ_years - 0.20 * e_lat
u_man  <- 0.30 + 0.20 * e_urban - 0.02 * e_educ_years
u_serv <- 0.00 + 0.90 * e_urban + 0.10 * e_educ_years + 0.15 * e_lat
U <- exp(cbind(u_agr, u_man, u_serv))
P <- U / rowSums(U)
industry <- max.col(runif(n_emp) < t(apply(P, 1, cumsum)), ties.method = "first")

formal <- rbinom(n_emp, 1L,
  plogis(-2.30 + 0.155 * e_educ_years + 0.85 * e_urban + 1.05 * (industry != 1L) + 0.15 * e_lat))

## Mincer earnings equation.
expr <- pmax(0, e_age - e_educ_years - 6)
ind_prem <- c(-0.35, 0.00, 0.12)[industry]
reg_prem <- c(-0.06, 0.01, -0.08, 0.02, 0.11)[e_reg]
lw <- 0.09 * e_educ_years + 0.04 * expr - 0.0006 * expr^2 +
      0.14 * e_male + ind_prem + 0.25 * formal + 0.20 * e_urban + reg_prem +
      0.22 * e_lat + rnorm(n_emp, 0, 0.38)
lw <- lw + (log(40000) - median(lw))                     # calibrate the median wage
income_job1 <- round(exp(lw), -1)

hours_job1 <- round(clamp(rnorm(n_emp, ifelse(industry == 1L, 40, 46), 10), 5, 80))

## Second job: about 18 percent of earners, more in agriculture and rural areas.
p2 <- plogis(-2.05 + 0.55 * (industry == 1L) + 0.35 * (1 - e_urban))
p2 <- pmin(0.95, p2 * 0.18 / mean(p2))
has2 <- rbinom(n_emp, 1L, p2) == 1L
income_job2 <- hours_job2 <- rep(NA_real_, n_emp)
income_job2[has2] <- round(income_job1[has2] * runif(sum(has2), 0.20, 0.40), -1)
hours_job2[has2]  <- round(clamp(rnorm(sum(has2), 12, 5), 3, 35))

## Deliberate high-but-plausible outliers.
out_idx <- sample(seq_len(n_emp), 15)
income_job1[out_idx] <- round(income_job1[out_idx] * runif(15, 4, 8), -1)

## ===========================================================================
## 10. Consumption: level, Engel shares, six goods
## ===========================================================================

log_c_raw <- 0.70 * lat_inc + 0.70 * log(hhsize) + rnorm(N_HH, 0, 0.30)
log_pc_raw <- log_c_raw - log(hhsize)
c0 <- log(250000) - median(log_pc_raw)                   # calibrate median per capita
total_c <- exp(log_c_raw + c0)
log_pc  <- log(total_c / hhsize)
dpc <- log_pc - mean(log_pc)

## Working-Leser budget shares: food falls with income, housing rises.
w_food <- clamp(0.376 - 0.080 * dpc, 0.10, 0.75)
w_hous <- clamp(0.160 + 0.030 * dpc, 0.05, 0.35)
w_nfd  <- pmax(0.05, 1 - w_food - w_hous)
W <- cbind(w_food, w_nfd, w_hous)
W <- W / rowSums(W)
W <- rdirichlet(W * 60)                                  # noise on the group shares

## Within food: the cereal share itself falls with income.
fs <- cbind(clamp(0.40 - 0.050 * dpc, 0.15, 0.62), 0.33, 0.27)
fs <- rdirichlet((fs / rowSums(fs)) * 40)
## Within non-food: transport, health and education rise with income.
ns <- cbind(clamp(0.42 - 0.030 * dpc, 0.15, 0.70), 0.58)
ns <- rdirichlet((ns / rowSums(ns)) * 40)

val <- cbind(total_c * W[, 1] * fs[, 1],
             total_c * W[, 1] * fs[, 2],
             total_c * W[, 1] * fs[, 3],
             total_c * W[, 2] * ns[, 1],
             total_c * W[, 2] * ns[, 2],
             total_c * W[, 3])

cons <- tibble::tibble(
  hhid  = rep(seq_len(N_HH), times = 6L),
  citem = rep(1:6, each = N_HH),
  cgroup = rep(c(1L, 1L, 1L, 2L, 2L, 3L), each = N_HH),
  value = round(as.vector(val), -1)
) |> arrange(hhid, citem)

## A handful of exact zeros, in the goods where a zero is believable.
zero_rows <- sample(which(cons$citem %in% c(2L, 3L, 4L)), 45)
cons$value[zero_rows] <- 0

## ===========================================================================
## 11. Assemble the four tables
## ===========================================================================

hh <- tibble::tibble(
  hhid = seq_len(N_HH), region = region, urban = urban, stratum = stratum,
  psu = psu, hhsize = hhsize, hhweight = hhweight, lat = lat, lon = lon,
  interview_month = interview_month
)

ind <- tibble::tibble(
  hhid = i_hhid, pid = i_pid, age = i_age, male = i_male, relation = i_rel,
  head = i_head, educ = educ, educ_years = educ_years, marital = marital,
  attending_school = attending_school
)

inc <- tibble::tibble(
  hhid = i_hhid[emp], pid = i_pid[emp], industry = industry, formal = formal,
  income_job1 = income_job1, hours_job1 = hours_job1,
  income_job2 = income_job2, hours_job2 = hours_job2
) |> arrange(hhid, pid)

## Two pairs of households that look like duplicates but are not.
dup_from <- integer(0); dup_to <- integer(0)
for (j in 1:2) {
  a <- sample(setdiff(seq_len(N_HH), c(dup_from, dup_to)), 1)
  cand <- setdiff(which(hh$hhsize == hh$hhsize[a]), c(a, dup_from, dup_to))
  b <- sample(cand, 1)
  dup_from <- c(dup_from, a); dup_to <- c(dup_to, b)

  hh[b, setdiff(names(hh), "hhid")] <- hh[a, setdiff(names(hh), "hhid")]
  ind[ind$hhid == b, setdiff(names(ind), "hhid")] <-
    ind[ind$hhid == a, setdiff(names(ind), "hhid")]
  cons$value[cons$hhid == b] <- cons$value[cons$hhid == a]
  inc <- inc[inc$hhid != b, ]
  ia <- inc[inc$hhid == a, ]
  if (nrow(ia)) { ia$hhid <- b; inc <- bind_rows(inc, ia) }
}
inc <- arrange(inc, hhid, pid)

stopifnot(
  !anyDuplicated(hh$hhid),
  !anyDuplicated(ind[c("hhid", "pid")]),
  !anyDuplicated(inc[c("hhid", "pid")]),
  all(ind$hhid %in% hh$hhid), all(cons$hhid %in% hh$hhid), all(inc$hhid %in% hh$hhid),
  nrow(dplyr::anti_join(inc[c("hhid", "pid")], ind[c("hhid", "pid")],
                        by = c("hhid", "pid"))) == 0L,
  all(tapply(ind$head, ind$hhid, sum) == 1L)
)

## ===========================================================================
## 12. Labels and output
## ===========================================================================

lv_region  <- stats::setNames(1:5, region_names)
lv_urban   <- c(Rural = 0, Urban = 1)
lv_stratum <- stats::setNames(1:10, stratum_names)
lv_month   <- stats::setNames(1:12, month.name)
lv_yesno   <- c(No = 0, Yes = 1)
lv_rel     <- c(Head = 1, Spouse = 2, Child = 3, `Other relative` = 4, `Non-relative` = 5)
lv_educ    <- c(None = 0, Primary = 1, Secondary = 2, Tertiary = 3)
lv_marital <- c(Single = 1, Married = 2, Widowed = 3, Divorced = 4)
lv_citem   <- c(`Cereals and staples` = 1, `Meat, fish and dairy` = 2,
                `Fruit and vegetables` = 3, `Clothing, footwear and personal items` = 4,
                `Transport, health and education` = 5,
                `Rent (actual or imputed) and utilities` = 6)
lv_cgroup  <- c(Food = 1, `Non-food` = 2, Housing = 3)
lv_ind     <- c(Agriculture = 1, Manufacturing = 2, Services = 3)
lv_formal  <- c(Informal = 0, Formal = 1)

hh_lab <- hh |> transmute(
  hhid = labi(hhid, "Household identifier"),
  region = labi(region, "Region", lv_region),
  urban = labi(urban, "Urban or rural", lv_urban),
  stratum = labi(stratum, "Sampling stratum (region x urban)", lv_stratum),
  psu = labi(psu, "Primary sampling unit"),
  hhsize = labi(hhsize, "Number of household members"),
  hhweight = labd(hhweight, "Household design weight"),
  lat = labd(lat, "Latitude, decimal degrees (fictional)"),
  lon = labd(lon, "Longitude, decimal degrees (fictional)"),
  interview_month = labi(interview_month, "Month of interview", lv_month)
)

ind_lab <- ind |> transmute(
  hhid = labi(hhid, "Household identifier"),
  pid = labi(pid, "Person number within household"),
  age = labi(age, "Age in completed years"),
  male = labi(male, "Sex", c(Female = 0, Male = 1)),
  relation = labi(relation, "Relationship to household head", lv_rel),
  head = labi(head, "Household head", lv_yesno),
  educ = labi(educ, "Highest education level completed", lv_educ),
  educ_years = labi(educ_years, "Years of schooling completed"),
  marital = labi(marital, "Marital status (aged 15 and over)", lv_marital),
  attending_school = labi(attending_school, "Currently attending school (aged 5-24)", lv_yesno)
)

cons_lab <- cons |> transmute(
  hhid = labi(hhid, "Household identifier"),
  citem = labi(citem, "Consumption item", lv_citem),
  cgroup = labi(cgroup, "Consumption group", lv_cgroup),
  value = labd(value, paste0("Annual consumption, ", CURRENCY))
)

inc_lab <- inc |> transmute(
  hhid = labi(hhid, "Household identifier"),
  pid = labi(pid, "Person number within household"),
  industry = labi(industry, "Industry of the main job", lv_ind),
  formal = labi(formal, "Formality of the main job", lv_formal),
  income_job1 = labd(income_job1, paste0("Monthly earnings, main job, ", CURRENCY)),
  hours_job1 = labd(hours_job1, "Usual hours per week, main job"),
  income_job2 = labd(income_job2, paste0("Monthly earnings, second job, ", CURRENCY)),
  hours_job2 = labd(hours_job2, "Usual hours per week, second job")
)

write_pair <- function(x, stem) {
  haven::write_dta(x, file.path(out_dir, paste0(stem, ".dta")), version = 14)
  data.table::fwrite(haven::zap_labels(x), file.path(out_dir, paste0(stem, ".csv")), na = "")
  message("  ", stem, ": ", format(nrow(x), big.mark = ","), " rows")
}

write_pair(hh_lab,   "exc_hbs2024_household")
write_pair(ind_lab,  "exc_hbs2024_individual")
write_pair(cons_lab, "exc_hbs2024_consumption")
write_pair(inc_lab,  "exc_hbs2024_income")

## ===========================================================================
## 13. Achieved statistics
## ===========================================================================

hh_c <- cons |> group_by(hhid) |> summarise(total = sum(value), .groups = "drop") |>
  left_join(hh, by = "hhid") |>
  mutate(pc = total / hhsize, pw = hhweight * hhsize)

food_hh <- cons |> group_by(hhid) |>
  summarise(food = sum(value[cgroup == 1L]) / sum(value), .groups = "drop")

hh_c <- hh_c |> left_join(food_hh, by = "hhid") |>
  mutate(decile = wtd_ntile(pc, pw, 10), quintile = wtd_ntile(pc, pw, 5))

food_by_decile <- hh_c |> group_by(decile) |>
  summarise(fs = weighted.mean(food, pw), .groups = "drop") |> pull(fs)

inc_w <- inc |> left_join(select(hh, hhid, hhweight, urban, region), by = "hhid") |>
  left_join(select(ind, hhid, pid, age, male, educ_years), by = c("hhid", "pid"))

## Two Mincer fits: the naive one anybody runs first, and the one that also
## controls for where people live and what they do, which recovers the 0.09
## the generator actually imposed.
inc_w <- inc_w |> mutate(exper = pmax(0, age - educ_years - 6))
mincer <- lm(log(income_job1) ~ educ_years + exper + I(exper^2) + male, data = inc_w)
mincer_ctrl <- lm(log(income_job1) ~ educ_years + exper + I(exper^2) + male +
                    factor(industry) + formal + urban, data = inc_w)

lfp <- ind |> mutate(emp = paste(hhid, pid) %in% paste(inc$hhid, inc$pid)) |>
  filter(age >= 15L, age <= 64L) |>
  group_by(male) |> summarise(lfp = mean(emp), .groups = "drop")

ach <- list(
  n_hh = nrow(hh), n_ind = nrow(ind), n_cons = nrow(cons), n_inc = nrow(inc),
  n_psu = n_psu,
  pop_hh = sum(hh$hhweight),
  pop_people = sum(hh$hhweight * hh$hhsize),
  gini_pc_w   = gini_w(hh_c$pc, hh_c$pw),
  gini_pc_unw = gini_w(hh_c$pc, rep(1, nrow(hh_c))),
  gini_earn   = gini_w(inc_w$income_job1, inc_w$hhweight),
  food_by_decile = food_by_decile,
  food_d1 = food_by_decile[1], food_d10 = food_by_decile[10],
  gap_raw = 1 - exp(diff(rev(tapply(log(inc_w$income_job1), inc_w$male, mean)))),
  gap_adj = 1 - exp(-coef(mincer)[["male"]]),
  return_educ = coef(mincer_ctrl)[["educ_years"]],
  return_educ_naive = coef(mincer)[["educ_years"]],
  educ_dist = prop.table(table(factor(ind$educ[ind$age >= 25L], levels = 0:3))),
  lfp_m = lfp$lfp[lfp$male == 1L], lfp_f = lfp$lfp[lfp$male == 0L],
  agri_share = mean(inc$industry == 1L),
  share_job2 = mean(!is.na(inc$income_job2)),
  under15 = weighted.mean(ind$age < 15L, hh$hhweight[match(ind$hhid, hh$hhid)]),
  hhsize_rural = mean(hh$hhsize[hh$urban == 0L]),
  hhsize_urban = mean(hh$hhsize[hh$urban == 1L]),
  urban_sample = mean(hh$urban),
  urban_weighted = weighted.mean(hh$urban, hh$hhweight),
  median_pc = median(hh_c$pc),
  median_earn = median(inc$income_job1),
  n_zero_cons = sum(cons$value == 0),
  n_outliers = 15L,
  n_educ_miss = sum(is.na(ind$educ)),
  formal_share = mean(inc$formal)
)

message("")
message("-- achieved statistics --")
message("  households / individuals      ", ach$n_hh, " / ", ach$n_ind)
message("  consumption / income rows     ", ach$n_cons, " / ", ach$n_inc)
message("  population represented        ", fk(ach$pop_hh), " hh, ", fk(ach$pop_people), " people")
message("  Gini per capita cons (wtd)    ", f(ach$gini_pc_w, 3), "   [target 0.40]")
message("  Gini per capita cons (unwtd)  ", f(ach$gini_pc_unw, 3))
message("  Gini earnings                 ", f(ach$gini_earn, 3), "   [target 0.45]")
message("  food share D1 -> D10          ", f(ach$food_d1, 2), " -> ", f(ach$food_d10, 2),
        "   [target 0.50 -> 0.28]")
message("  gender earnings gap (raw)     ", pc(ach$gap_raw, 0), "   [target ~20 percent]")
message("  return to schooling, controls ", pc(ach$return_educ, 1), "   [target 9 percent]")
message("  return to schooling, naive    ", pc(ach$return_educ_naive, 1))
message("  education 25+ none/pri/sec/te ", paste(pc(as.numeric(ach$educ_dist), 0), collapse = " / "))
message("  LFP men / women 15-64         ", pc(ach$lfp_m, 0), " / ", pc(ach$lfp_f, 0),
        "   [target 85 / 55]")
message("  agriculture share of jobs     ", pc(ach$agri_share, 0), "   [target ~35 percent]")
message("  population under 15           ", pc(ach$under15, 0), "   [target ~38 percent]")
message("  mean hhsize rural / urban     ", f(ach$hhsize_rural, 2), " / ", f(ach$hhsize_urban, 2),
        "   [target 5.0 / 3.8]")
message("  urban share sample / weighted ", pc(ach$urban_sample, 0), " / ", pc(ach$urban_weighted, 0))
message("  second job share              ", pc(ach$share_job2, 0), "   [target ~18 percent]")
message("  median per capita consumption ", fk(ach$median_pc), " ", CURRENCY, " per year")
message("  median earnings, main job     ", fk(ach$median_earn), " ", CURRENCY, " per month")
message("")
