# A small study of ozone in New York, 1973: the pipeline the site's articles
# use (#434). About 20 targets: a pattern over months, a tar_map() over the
# weather variables, a slow model, plots and descriptions. Needs tarchetypes,
# ggplot2 and broom.
#
# To try it, copy it into an empty folder as _targets.R:
#
#   targetsboard::tar_board_example("airquality")
#   targetsboard::tar_board()
#   targets::tar_make()
#
# clean warns on purpose: it drops the days with no ozone reading. Then
# change fit_ozone()'s formula: only model and what follows rerun.
#
# Or, from a clone of this repository, as the "airquality" project:
#
#   Sys.setenv(TAR_CONFIG = "inst/examples/pipelines/_targets.yaml", TAR_PROJECT = "airquality")
#   targetsboard::tar_board()
#
# Targets sleep a little, so a run is slow enough to watch (about 20 s).
library(targets)
library(tarchetypes)
suppressPackageStartupMessages(library(ggplot2))
tar_option_set(error = "continue")

clean_air <- function(raw) {
  Sys.sleep(1)
  dropped <- sum(is.na(raw$Ozone))
  if (dropped > 0) warning(dropped, " days with no ozone reading dropped")
  raw <- raw[!is.na(raw$Ozone) & !is.na(raw$Solar.R), ]
  raw$month <- factor(month.name[raw$Month], levels = month.name[5:9])
  raw
}

fit_month <- function(clean, month) {
  Sys.sleep(1)
  fit <- lm(Ozone ~ Temp + Wind, data = clean[clean$month == month, ])
  cbind(month = month, broom::tidy(fit))
}

monthly_trend <- function(clean, var) {
  Sys.sleep(0.5)
  out <- aggregate(clean[[var]], list(month = clean$month), mean)
  names(out)[2] <- var
  out
}

plot_trend <- function(trend, var) {
  Sys.sleep(0.5)
  ggplot(trend, aes(month, .data[[var]], group = 1)) +
    geom_line(linewidth = 0.9, colour = "#2F80ED") +
    geom_point(size = 3, colour = "#2F80ED") +
    labs(title = paste("Monthly mean of", var), x = NULL, y = var) +
    theme_minimal(base_size = 14)
}

plot_ozone <- function(clean) {
  Sys.sleep(1)
  ggplot(clean, aes(Temp, Ozone, colour = month)) +
    geom_point(alpha = 0.7, size = 2.5) +
    geom_smooth(method = "lm", formula = y ~ x, se = FALSE, linewidth = 1) +
    scale_colour_viridis_d(end = 0.9) +
    labs(
      title = "Hotter days, more ozone", subtitle = "New York, May to September 1973",
      x = "Temperature (F)", y = "Ozone (ppb)", colour = NULL
    ) +
    theme_minimal(base_size = 14)
}

plot_effects <- function(coefs) {
  Sys.sleep(0.5)
  ggplot(coefs[coefs$term != "(Intercept)", ], aes(estimate, month, colour = term)) +
    geom_vline(xintercept = 0, linetype = 2) +
    geom_pointrange(
      aes(xmin = estimate - 2 * std.error, xmax = estimate + 2 * std.error),
      position = position_dodge(width = 0.5), linewidth = 1
    ) +
    labs(title = "Effect on ozone, month by month", x = "Estimate (ppb per unit)", y = NULL) +
    theme_minimal(base_size = 14)
}

fit_ozone <- function(clean) {
  Sys.sleep(4) # the slow one
  lm(Ozone ~ Temp + Wind + Solar.R + month, data = clean)
}

list(
  tar_target(raw, datasets::airquality, description = "Daily air quality, New York, 1973"),
  tar_target(clean, clean_air(raw), description = "Days with an ozone reading"),
  tar_target(months, levels(clean$month)),
  tar_target(ozone_model, fit_month(clean, months), pattern = map(months), description = "One model per month"),
  tar_target(ozone_plot, plot_ozone(clean)),
  tar_target(effects_plot, plot_effects(ozone_model)),
  tar_map(
    values = list(var = c("Temp", "Wind", "Solar.R")),
    tar_target(trend, monthly_trend(clean, var), description = "Monthly means"),
    tar_target(trend_plot, plot_trend(trend, var))
  ),
  tar_target(hot_days, clean[clean$Temp >= 90, ], description = "Days at 90 F or more"),
  tar_target(hot_share, nrow(hot_days) / nrow(clean)),
  tar_target(model, fit_ozone(clean), description = "Ozone from weather, all months"),
  tar_target(coefs, broom::tidy(model)),
  tar_target(fit_quality, broom::glance(model)),
  tar_target(residuals, data.frame(fitted = fitted(model), residual = resid(model))),
  tar_target(
    forecast,
    predict(model, newdata = data.frame(
      Temp = 90, Wind = 8, Solar.R = 200, month = factor("July", levels = month.name[5:9])
    )),
    description = "Ozone on a 90 F day in July"
  )
)
