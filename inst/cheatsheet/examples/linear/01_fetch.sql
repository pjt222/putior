-- put label:"Fetch Sales", \
--     node_type:"input", \
--     output:"sales.csv"
COPY sales TO 'sales.csv' CSV HEADER;
