make_penguins <- function() {
  data.frame(
    species = c("Adelie", "Adelie", "Gentoo", "Gentoo", "Chinstrap"),
    body_mass_g = c(3750, NA, 5000, 5400, 3700)
  )
}

mean_mass <- function(d) aggregate(body_mass_g ~ species, data = d, FUN = mean)
