# Read the customers table from the DuckDB file.
read_customers <- function(path) {
  con <- DBI::dbConnect(duckdb::duckdb(), path, read_only = TRUE)
  on.exit(DBI::dbDisconnect(con, shutdown = TRUE))
  customers <- DBI::dbReadTable(con, "customers")
  customers$churn <- factor(customers$churn, levels = c("yes", "no"))
  tibble::as_tibble(customers)
}

make_recipe <- function(train) {
  recipe(churn ~ ., data = train) |>
    step_rm(state, area_code) |>
    step_dummy(all_nominal_predictors()) |>
    step_normalize(all_numeric_predictors())
}

fit_model <- function(spec, rec, split) {
  workflow(rec, spec) |> fit(training(split))
}

test_predictions <- function(fits, split) {
  test <- testing(split)
  purrr::imap(fits, function(fit, name) {
    augment(fit, test) |> transmute(model = name, churn, .pred_class, .pred_yes)
  }) |> purrr::list_rbind()
}

score <- function(predictions) {
  predictions |>
    group_by(model) |>
    summarise(
      auc = roc_auc_vec(churn, .pred_yes),
      accuracy = accuracy_vec(churn, .pred_class),
      sensitivity = sens_vec(churn, .pred_class),
      specificity = spec_vec(churn, .pred_class)
    ) |>
    arrange(desc(auc))
}

NORD <- c(bg = "#2e3440", panel = "#3b4252", grid = "#434c5e", fg = "#d8dee9",
          logistic = "#81a1c1", forest = "#a3be8c", boost = "#ebcb8b")

theme_nord <- function() {
  theme_minimal(base_size = 13) +
    theme(plot.background = element_rect(fill = NORD[["bg"]], colour = NA),
          panel.grid = element_line(colour = NORD[["grid"]]),
          text = element_text(colour = NORD[["fg"]]),
          axis.text = element_text(colour = NORD[["fg"]]),
          plot.title = element_text(face = "bold", size = 15),
          legend.position = "bottom")
}

metrics_gt <- function(metrics) {
  gt(metrics) |>
    tab_header(title = "Which model predicts churn best?", subtitle = "Held-out customers, 25%") |>
    fmt_percent(c(accuracy, sensitivity, specificity), decimals = 1) |>
    fmt_number(auc, decimals = 3) |>
    data_color(auc, palette = c(NORD[["panel"]], NORD[["forest"]])) |>
    cols_label(model = "Model", auc = "AUC", accuracy = "Accuracy",
               sensitivity = "Sensitivity", specificity = "Specificity") |>
    tab_options(table.background.color = NORD[["bg"]], table.font.color = NORD[["fg"]],
                heading.title.font.weight = "bold", table.font.size = px(15))
}

plot_roc <- function(predictions) {
  curves <- predictions |> group_by(model) |> roc_curve(churn, .pred_yes)
  ggplot(curves, aes(1 - specificity, sensitivity, colour = model)) +
    geom_abline(linetype = 2, colour = NORD[["grid"]]) +
    geom_path(linewidth = 1.3) +
    scale_colour_manual(values = NORD[c("boost", "forest", "logistic")], breaks = c("boost", "forest", "logistic")) +
    labs(title = "ROC curves on held-out customers", x = "False positive rate", y = "True positive rate", colour = NULL) +
    theme_nord()
}

plot_importance <- function(fit) {
  imp <- extract_fit_engine(fit)$variable.importance
  top <- utils::head(sort(imp, decreasing = TRUE), 8)
  data <- data.frame(variable = factor(names(top), rev(names(top))), importance = unname(top))
  ggplot(data, aes(importance, variable)) +
    geom_col(fill = NORD[["forest"]], width = 0.7) +
    labs(title = "What drives churn (random forest)", x = "Impurity importance", y = NULL) +
    theme_nord()
}
