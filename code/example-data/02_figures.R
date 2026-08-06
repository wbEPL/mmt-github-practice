## ---------------------------------------------------------------------------
## 02_figures.R -- the seven figures.
##
## Sourced by 00_run.R after 01_generate.R, so hh / ind / cons / inc / ach and
## the helpers are already in memory. Every figure carries the synthetic-data
## warning in its caption.
## ---------------------------------------------------------------------------

message("-- figures --")

theme_exc <- theme_minimal(base_size = 8) +
  theme(
    plot.title    = element_text(face = "bold", size = 9.5),
    plot.subtitle = element_text(colour = "grey30", size = 7.5),
    plot.caption  = element_text(colour = "grey45", size = 6, hjust = 0),
    legend.position = "bottom",
    legend.key.height = unit(0.35, "cm"),
    panel.grid.minor = element_blank()
  )

save_fig <- function(p, file, height = 3.6) {
  ggsave(file.path(fig_dir, file), p + theme_exc,
         width = 5.33, height = height, dpi = 300, bg = "white")
  message("  ", file)
}

pal2 <- c("#2C6E9B", "#C1666B")
pal3 <- c("#2C6E9B", "#6FA287", "#C1666B")

## --- working frames --------------------------------------------------------

hh_all <- hh_c                                  # built in 01: total, pc, decile, quintile, food
inc_f  <- inc_w |> mutate(
  sex = factor(male, 0:1, c("Women", "Men")),
  ind = factor(industry, 1:3, c("Agriculture", "Manufacturing", "Services")),
  edu = factor(pmin(educ_years %/% 5L, 3L), 0:3,
               c("0-4 years", "5-9 years", "10-14 years", "15+ years"))
)

## --- 1. Earnings distribution ---------------------------------------------

p1 <- ggplot(inc_f, aes(log(income_job1), fill = sex, colour = sex)) +
  geom_histogram(aes(y = after_stat(density)), bins = 45,
                 position = "identity", alpha = 0.35, linewidth = 0) +
  geom_density(linewidth = 0.5, fill = NA) +
  scale_fill_manual(values = pal2, name = NULL) +
  scale_colour_manual(values = pal2, name = NULL) +
  labs(title = "Monthly earnings are log-normal, and men earn more",
       subtitle = paste0("Employed people aged 15-64, main job. Raw gap: women earn ",
                         pc(ach$gap_raw, 0), " less."),
       x = paste0("Log monthly earnings (", CURRENCY, ")"), y = "Density",
       caption = DISCLAIMER)
save_fig(p1, "fig1_earnings_distribution.png")

## --- 2. Lorenz curve -------------------------------------------------------

lz <- lorenz_w(hh_all$pc, hh_all$pw)

p2 <- ggplot(lz, aes(p, L)) +
  geom_abline(slope = 1, intercept = 0, colour = "grey60", linetype = 2, linewidth = 0.4) +
  geom_ribbon(aes(ymin = L, ymax = p), fill = pal2[1], alpha = 0.15) +
  geom_line(colour = pal2[1], linewidth = 0.7) +
  annotate("text", x = 0.62, y = 0.28, hjust = 0, size = 3, colour = pal2[1],
           label = paste0("Gini = ", f(ach$gini_pc_w, 3))) +
  scale_x_continuous(labels = scales::percent) +
  scale_y_continuous(labels = scales::percent) +
  labs(title = "Consumption inequality",
       subtitle = "Lorenz curve, annual per capita consumption, population weighted",
       x = "Cumulative share of population", y = "Cumulative share of consumption",
       caption = DISCLAIMER)
save_fig(p2, "fig2_lorenz_consumption.png", height = 3.8)

## --- 3. Engel curve --------------------------------------------------------

binned <- hh_all |>
  mutate(bin = ntile(log(pc), 40)) |>
  group_by(bin) |>
  summarise(x = mean(log(pc)), y = weighted.mean(food, pw), n = n(), .groups = "drop")

p3 <- ggplot(hh_all, aes(log(pc), food)) +
  geom_point(colour = "grey80", size = 0.15, alpha = 0.25) +
  geom_smooth(method = "loess", formula = y ~ x, span = 0.6, se = TRUE,
              colour = pal2[2], fill = pal2[2], alpha = 0.2, linewidth = 0.6) +
  geom_point(data = binned, aes(x, y), colour = pal2[1], size = 1.1) +
  scale_y_continuous(labels = scales::percent) +
  labs(title = "Engel's law: the food share falls as households get richer",
       subtitle = paste0("Food share falls from ", f(ach$food_d1, 2),
                         " in the poorest decile to ", f(ach$food_d10, 2), " in the richest"),
       x = paste0("Log annual per capita consumption (", CURRENCY, ")"),
       y = "Food share of the household budget",
       caption = DISCLAIMER)
save_fig(p3, "fig3_engel_curve.png")

## --- 4. Population pyramid -------------------------------------------------

pyr <- ind |>
  left_join(select(hh, hhid, hhweight), by = "hhid") |>
  mutate(grp = pmin(age %/% 5L, 16L)) |>
  group_by(grp, male) |>
  summarise(pop = sum(hhweight), .groups = "drop") |>
  mutate(share = pop / sum(pop),
         plot_share = ifelse(male == 1L, -share, share),
         sex = factor(male, 0:1, c("Women", "Men")),
         glab = factor(grp, 0:16,
                       c(paste0(seq(0, 75, 5), "-", seq(4, 79, 5)), "80+")))

p4 <- ggplot(pyr, aes(plot_share, glab, fill = sex)) +
  geom_col(width = 0.85) +
  geom_vline(xintercept = 0, colour = "white", linewidth = 0.3) +
  scale_x_continuous(labels = function(x) scales::percent(abs(x), accuracy = 1)) +
  scale_fill_manual(values = pal2, name = NULL) +
  labs(title = "A young population",
       subtitle = paste0("Share of the weighted population by five-year age group. ",
                         pc(ach$under15, 0), " are under 15."),
       x = "Share of total population", y = "Age group",
       caption = DISCLAIMER)
save_fig(p4, "fig4_population_pyramid.png", height = 4.2)

## --- 5. Map ----------------------------------------------------------------

map_df <- hh_all |> mutate(q = factor(quintile, 1:5,
                    c("Poorest 20%", "2nd", "3rd", "4th", "Richest 20%")))
## Labels sit on their own regional centre, so there is never a doubt about
## which cloud of points each one names.
lab_df <- data.frame(lon = region_lon, lat = region_lat, nm = region_names)

p5 <- ggplot(map_df, aes(lon, lat, colour = q)) +
  geom_point(size = 0.28, alpha = 0.55) +
  geom_label(data = lab_df, aes(lon, lat, label = nm), inherit.aes = FALSE,
             size = 2.1, linewidth = 0, fill = "white", alpha = 0.88, colour = "grey15") +
  scale_colour_manual(values = c("#D73027", "#FC8D59", "#FEC44F", "#74ADD1", "#2A5A8C"),
                      name = NULL, guide = guide_legend(nrow = 1,
                        override.aes = list(size = 1.8, alpha = 1))) +
  coord_fixed(xlim = BBOX$lon, ylim = BBOX$lat, expand = FALSE) +
  labs(title = "Where the sample is, and who is rich",
       subtitle = "One household per point; cities show up as tight clusters",
       x = "Longitude (invented)", y = "Latitude (invented)",
       caption = paste0(DISCLAIMER, "\nThe coordinates correspond to no real place."))
save_fig(p5, "fig5_map_households.png", height = 5.0)

## --- 6. Earnings by industry and education ---------------------------------

p6 <- ggplot(filter(inc_f, !is.na(edu)), aes(edu, income_job1, fill = ind)) +
  geom_boxplot(outlier.size = 0.18, outlier.alpha = 0.25, linewidth = 0.25) +
  scale_y_log10(labels = scales::label_number(big.mark = ",")) +
  scale_fill_manual(values = pal3, name = NULL) +
  labs(title = "Earnings rise with schooling in every industry",
       subtitle = paste0("Monthly earnings in the main job, log scale. Return to a year of schooling: ",
                         pc(ach$return_educ, 1), "."),
       x = "Years of schooling", y = paste0("Monthly earnings (", CURRENCY, ", log scale)"),
       caption = DISCLAIMER)
save_fig(p6, "fig6_earnings_industry_educ.png", height = 3.8)

## --- 7. Consumption composition by decile ----------------------------------

comp <- cons |>
  left_join(select(hh_all, hhid, decile, pw), by = "hhid") |>
  group_by(decile, cgroup) |>
  summarise(v = sum(value * pw), .groups = "drop") |>
  group_by(decile) |>
  mutate(share = v / sum(v)) |>
  ungroup() |>
  mutate(grp = factor(cgroup, 1:3, c("Food", "Non-food", "Housing")))

p7 <- ggplot(comp, aes(factor(decile), share, fill = grp)) +
  geom_col(width = 0.82) +
  geom_text(aes(label = ifelse(share > 0.08, scales::percent(share, accuracy = 1), "")),
            position = position_stack(vjust = 0.5), size = 2, colour = "white") +
  scale_y_continuous(labels = scales::percent) +
  scale_fill_manual(values = pal3, name = NULL) +
  labs(title = "The budget shifts from food to housing and non-food",
       subtitle = "Weighted budget shares by decile of per capita consumption",
       x = "Decile of per capita consumption (1 = poorest)", y = "Share of household budget",
       caption = DISCLAIMER)
save_fig(p7, "fig7_consumption_composition.png")

message("")
