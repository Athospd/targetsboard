library(targets)
library(tarchetypes)
tar_option_set(packages = c("dplyr", "tidymodels", "ggplot2", "gt"))
tar_source()

list(
  tar_target(db_file, "data/churn.duckdb", format = "file"),
  tar_target(customers, read_customers(db_file)),
  tar_target(churn_split, initial_split(customers, prop = 0.75, strata = churn)),
  tar_target(churn_recipe, make_recipe(training(churn_split))),
  tar_target(fit_logistic, fit_model(logistic_reg(), churn_recipe, churn_split)),
  tar_target(fit_forest, fit_model(rand_forest(trees = 300, mode = "classification") |>
    set_engine("ranger", importance = "impurity"), churn_recipe, churn_split)),
  tar_target(fit_boost, fit_model(boost_tree(trees = 300, mode = "classification"), churn_recipe, churn_split)),
  tar_target(predictions, test_predictions(
    list(logistic = fit_logistic, forest = fit_forest, boost = fit_boost), churn_split)),
  tar_target(metrics, score(predictions)),
  tar_target(metrics_table, metrics_gt(metrics)),
  tar_target(roc_plot, plot_roc(predictions)),
  tar_target(importance_plot, plot_importance(fit_forest)),
  tar_quarto(report, "report.qmd")
)
