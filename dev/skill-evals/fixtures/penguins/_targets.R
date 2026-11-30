library(targets)
tar_source()
list(
  tar_target(penguins_raw, make_penguins()),
  tar_target(penguins_clean, penguins_raw[!is.na(penguins_raw$body_mass_g), ]),
  tar_target(mass_by_species, mean_mass(penguins_clean))
)
