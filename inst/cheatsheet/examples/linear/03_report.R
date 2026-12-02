# put label:"Sales Report", \
#     node_type:"output", \
#     input:"clean.csv", \
#     output:"report.html"
rmarkdown::render("report.Rmd")
