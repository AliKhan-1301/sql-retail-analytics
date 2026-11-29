# Retail analytics in SQL

Two years of transactions from a UK online gift retailer (about 1.07 million invoice lines, December 2009 to December 2011), loaded into SQLite, cleaned in SQL, and analysed with 11 business queries that use CTEs, joins and window functions.

All the analysis is SQL. Python only downloads the data, runs the queries and draws the charts.

## Results

- **A flat business that depends on November.** Revenue grew 2.5% year on year: £9.40M in FY2010 to £9.63M in FY2011, with each year running December to November. Orders fell 4%, so the growth came from larger orders. November is the peak both years at £1.43M to £1.45M, roughly double a typical spring month.
- **Revenue is highly concentrated.** The top 1% of customers (58 people) bring 31.9% of revenue, and the top 20% bring 77.2%.
- **"Champions" are 23% of customers and 69% of revenue.** In the RFM scoring (recency, frequency, monetary value), 350 customers "at risk" used to order often (7.7 orders on average) but haven't bought for about 11 months. That makes them the obvious win-back list.
- **Retention is low after the first order.** On average 21% of a new cohort buys again the next month, and 18% in month 12. Yet in FY2011 an average of 91% of each month's revenue came from returning customers, so keeping the existing base matters far more than acquisition.
- **It behaves like a wholesaler.** Orders arrive Monday to Friday plus Sunday, peaking at noon, with almost nothing on Saturdays. The dataset's documentation says many customers are wholesalers, and they reorder quickly: 83% of repeat orders come within three months.
- **The UK is 85% of revenue, but the growth is abroad.** Australia (+365%), Japan (+567%), France (+41%) and Germany (+12%) grew in FY2011, while Ireland fell 25%.
- **Spain cancels 13% of what it orders**, against 3.8% for the UK. That is worth a look before spending more on growth there.
- **Natural bundles.** Pink and blue polka-dot cups are bought together 36 times more often than chance would predict (lift 35.6). Red spotty paper cups and plates go together in 77% of cup orders.

![Monthly revenue](results/charts/monthly_revenue.png)
![RFM segments](results/charts/rfm_segments.png)
![Cohort retention](results/charts/cohort_retention.png)

Every query's full output is in [RESULTS.md](RESULTS.md) and `results/*.csv`.

## The queries

| # | Business question | SQL techniques |
|---|---|---|
| [01](sql/queries/01_monthly_revenue_growth.sql) | Revenue trend, month on month and year on year | CTE, `LAG()` with a named `WINDOW` |
| [02](sql/queries/02_new_vs_returning.sql) | Revenue from new vs returning customers | CTE, join, conditional aggregation |
| [03](sql/queries/03_cohort_retention.sql) | Cohort retention by month since first purchase | chained CTEs, date arithmetic, `FIRST_VALUE()` |
| [04](sql/queries/04_top_products_per_country.sql) | Top 3 products in each of the 8 largest markets | `RANK() OVER (PARTITION BY ...)` |
| [05](sql/queries/05_pareto_customers.sql) | Revenue concentration (Pareto) | running total `SUM() OVER (ORDER BY ...)`, `ROW_NUMBER()`, `VALUES` list |
| [06](sql/queries/06_rfm_segments.sql) | RFM customer segments | `NTILE(5)`, `julianday()`, `CASE`, `SUM(SUM()) OVER ()` |
| [07](sql/queries/07_purchase_intervals.sql) | Time between repeat orders | `LAG() OVER (PARTITION BY customer ...)` |
| [08](sql/queries/08_cancellations_by_country.sql) | Cancellation rate by market | two aggregated CTEs, `LEFT JOIN`, `COALESCE` |
| [09](sql/queries/09_product_pairs.sql) | Products bought together (market basket) | self-join, support, confidence and lift |
| [10](sql/queries/10_weekday_hour.sql) | Orders by weekday and hour | `strftime()`, pivot with conditional aggregation |
| [11](sql/queries/11_country_growth.sql) | Market growth and rank change | conditional aggregation, `RANK()` twice, `NULLIF` |

## Data model

The raw spreadsheet is reshaped into a small star schema in [sql/01_clean.sql](sql/01_clean.sql):

```mermaid
erDiagram
    customers ||--o{ invoices : places
    invoices ||--|{ invoice_lines : contains
    invoices ||--o{ cancellations : "cancels"
    products ||--o{ invoice_lines : "sold as"
    products ||--o{ cancellations : "cancelled as"
    customers { int customer_id PK
                text country }
    invoices { text invoice_no PK
               int customer_id FK
               text invoice_ts
               text country
               int is_cancellation }
    invoice_lines { text invoice_no FK
                    text stock_code FK
                    int quantity
                    real unit_price
                    real line_total }
    products { text stock_code PK
               text description }
```

A `sales` view joins the facts to the dimensions, and adds `month` and `fy` (the December-to-November year).

## Cleaning

Every rule is applied in SQL and counted in a `cleaning_log` table:

| Rule | Rows |
|---|---|
| Raw rows from both Excel sheets | 1,067,371 |
| Exact duplicates removed (the two sheets overlap in early December 2010) | 34,335 |
| Cancellation lines (invoice starts with "C"), kept apart in `cancellations` | 17,914 |
| Non-product lines removed: postage, fees, manual adjustments, vouchers | 5,817 |
| Zero or negative price lines removed | 5,961 |
| Bad-debt adjustments removed | 6 |
| **Sale lines kept** | **1,003,338** |
| Sale lines with no customer ID (kept for revenue, left out of customer analysis) | 226,761 |

Each product gets its most frequent description, and each customer the country they order from most.

## Caveats

- **December 2009 is not a real cohort.** The data starts that month, so every existing customer looks new in it. Its high retention (35–50%) reflects established customers, and it overstates "new customer" revenue that month.
- **December 2011 is partial** (1–9 December) and is flagged in query 01.
- **About 21% of sale lines have no customer ID.** They count towards revenue but not towards customer metrics.
- Revenue is in pounds sterling, before cancellations.

## Run it

Needs Python 3.10+ (SQLite with window functions comes with it).

```bash
pip install -r requirements.txt
python build_db.py      # downloads the data (about 45 MB) and builds data/retail.db
python run_queries.py   # runs every query, checks the results, writes results/ and RESULTS.md
```

`run_queries.py` stops if a sanity check fails: monthly revenue must add up to total sales, every cohort must start at 100%, RFM segments must cover every customer, and the Pareto curve must rise.

## Data

Chen, D. (2012). *Online Retail II*. UCI Machine Learning Repository. https://doi.org/10.24432/C5CG6D. Licensed CC BY 4.0. The data is downloaded by `build_db.py` and is not stored in this repo.

Analysis by [Ali Khan](https://alikhan-1301.github.io).
