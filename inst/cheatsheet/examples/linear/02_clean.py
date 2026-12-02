# put label:"Clean Data", \
#     input:"sales.csv", \
#     output:"clean.csv"
df = pd.read_csv("sales.csv").dropna()
df.to_csv("clean.csv")
