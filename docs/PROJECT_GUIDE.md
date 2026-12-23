# Project 2: Digital Lending Portfolio Risk & Collections Analytics

**Level:** one step above Project 1 (Bangalore housing). Project 1 was single-table cleaning, SQL and a dashboard. This project has **4 related tables**, time-based metrics (DPD, vintage, roll rate), collections analysis, early-warning signals, profitability, and business recommendations. There is no machine-learning model and no scoring or cut-off analysis.
**Time:** about 5 weeks at 1-2 hours a day.
**Data:** 100% **synthetic**, created by `generate_synthetic_lending_data.py` in this folder. It mimics an Indian digital lender (short-term and personal loans, EMI schedules, bureau scores, rejects). It contains no real customer data and is not taken from any real company. The README must say this clearly.

**Why synthetic, and not LendingClub?** Public datasets don't have EMI schedules, due dates, paid dates or rejected applications, so DPD, collection efficiency, roll rates, first payment default and approval-rate analysis can't be computed. Here they all can.

---

## 1. Generate the data (10 seconds)
```bash
python generate_synthetic_lending_data.py data/raw 42
```
Produces `customers.csv`, `applications.csv`, `loans.csv`, `installments.csv`. With seed 42 you get about 12,000 customers, 23,000 applications, 9,800 loans and 35,000 EMIs. The as-of (snapshot) date is **30-Nov-2026**. Commit the script to the repo so anyone can reproduce the data.

**I tested the generator, but not this guide's queries.** It gave a 42.5% approval rate, and the 90+ DPD rate rises steadily from about 0.9% (Band A) to about 12.5% (Band E). Repeat borrowers default less than first-time ones. He should still run his own checks (row counts, nulls, duplicate IDs) before analysing.

### Data dictionary
| Table | Columns |
|---|---|
| **customers** | customer_id, age, gender, state, city_tier, employment_type, monthly_income, bureau_score (blank = new to credit), enquiries_6m, active_tradelines, credit_utilisation_pct, source_channel |
| **applications** | application_id, customer_id, application_date, decision (Approved/Rejected), reject_reason, bureau_score, requested_amount, loan_id (blank if rejected) |
| **loans** | loan_id, customer_id, application_id, product (Short Term Loan / Personal Loan), credit_band (A-E from bureau score), loan_number (1st, 2nd, ... loan of that customer), principal, tenure_months, interest_rate_apr, processing_fee, disbursed_date, enquiries_30d_post_disbursal, status (Active/Closed), closed_date, is_repeat |
| **installments** | installment_id, loan_id, installment_no, due_date, principal_due, interest_due, paid_date (blank = unpaid as of snapshot), principal_paid, interest_paid, penalty_levied, penalty_paid |

**Known simplifications (put in README):** bureau score is static per customer; no partial payments, restructuring, foreclosure or write-offs; interest and penalty rules are simple; no macro factors.

---

## 2. Credit risk terminology: he must be able to explain all of these
| Term | Meaning |
|---|---|
| **Disbursal / GMV** | Amount of loans given out in a period |
| **Ticket size** | Loan amount per loan |
| **EMI** | Equated monthly instalment (principal + interest) |
| **POS / AUM** | Principal outstanding / assets under management: principal still to be repaid on live loans |
| **DPD** | Days past due: today (or as-of date) minus due date, for an unpaid instalment |
| **DPD buckets** | 0, 1-30, 31-60, 61-90, 90+ |
| **SMA-0 / 1 / 2, NPA** | RBI early-stress categories: SMA-0 = 1-30 DPD, SMA-1 = 31-60, SMA-2 = 61-90; NPA = 90+ DPD |
| **PAR 30 / 60 / 90** | Portfolio at risk: POS of loans (or instalments) past due by more than 30 / 60 / 90 days, as % of total POS |
| **Delinquency %** | Unpaid due principal / total due principal |
| **FPD** | First payment default: first EMI missed (or 30+ DPD on the first EMI) |
| **Roll rate** | % of balances that move from one DPD bucket to a worse one in the next period |
| **Vintage / cohort** | Loans grouped by disbursal month; their performance is tracked over time |
| **MOB** | Months on book: months since disbursal |
| **Collection efficiency (CE)** | Amount collected / amount due in the period |
| **Prepayment** | Paying before the due date |
| **Penalty / late fee** | Charge for delay |
| **Write-off / recovery** | Loss recognised on a loan / amount collected afterwards |
| **Yield / income** | Interest + processing fee + penalty collected, minus credit loss |
| **APR / IRR** | Annualised interest rate / effective return |
| **Bureau score (CIBIL / CRIF)** | Credit score, 300-900 |
| **NTC** | New to credit: no bureau history |
| **Enquiries** | Number of times lenders pulled the customer's credit report |
| **Approval rate** | % of applications accepted |
| **Credit band** | Risk tier (A-E) assigned from the bureau score |
| **New vs repeat** | First loan vs second or later loan with the lender |
| **Early warning signals (EWS)** | Signs of stress after disbursal (e.g., many new credit enquiries soon after getting a loan) |
| **Data leakage** | Using information that wasn't available at decision time |

---

## 3. Analysis modules and the metrics for each

**A. Application funnel and underwriting**
Applications, approval rate by month, bureau-score band, income band, channel, state, new vs repeat; reject reasons; NTC approval; approval rate trend.

**B. Disbursal and portfolio**
Disbursal (GMV) by month, product, band, state; average ticket and tenure; POS as of any date; new vs repeat share; yield (average APR); processing-fee income.

**C. Delinquency and DPD**
Instalment-level DPD as of the snapshot; DPD bucket distribution (count and amount); PAR 30/60/90; delinquency % of due principal; SMA/NPA split; by band, product, channel, state, city tier, loan number.

**D. Cohort, vintage, FPD and roll rate**
Disbursal-month cohorts: delinquency % by MOB (a heatmap); FPD rate by cohort; **roll-rate matrix** between two as-of dates, e.g. 31-Oct and 30-Nov (bucket at T0 vs bucket at T1).

**E. Collections**
Collection efficiency by month, product and bucket; amount collected by DPD bucket (1-30, 31+, 90+); prepayment share; penalty levied vs collected; recovery on 90+ loans.

**F. Early warning signals**
Share of loans reaching 30+ DPD by number of new credit enquiries in the 30 days after disbursal (0, 1, 2, 3+). An EWS is for monitoring existing loans, not for approving new ones, because it isn't known at application time (leakage).

**G. Profitability**
Income per band = interest + fee + penalty collected; principal lost = unpaid principal on loans 90+ DPD; net income = income - principal lost; net yield by band and product.

**H. Recommendations**
2-3 policy actions, e.g. tighter approval checks for Band E, cap ticket size for NTC, monitor loans with 3+ post-disbursal enquiries, prioritise collections on 31-60 DPD. Each is backed by his own numbers.

---

## 4. Repo structure
```
lending-risk-analytics/
├── README.md
├── generate_synthetic_lending_data.py
├── data/
│   ├── raw/                 customers, applications, loans, installments (CSV)
│   └── processed/           loan_level.csv, installment_level.csv
├── notebooks/
│   ├── 01_data_validation_and_cleaning.ipynb
│   ├── 02_dpd_delinquency_vintage.ipynb
│   ├── 03_collections_and_roll_rates.ipynb
│   └── 04_ews_profitability_recommendations.ipynb
├── sql/
│   ├── 01_schema.sql
│   ├── 02_load_and_validate.sql
│   ├── 03_portfolio_queries.sql
│   ├── 04_delinquency_vintage_queries.sql
│   ├── 05_collections_ews_profitability_queries.sql
│   └── 06_views_procedures.sql
├── dashboard/   (pbix + preview PNG + public link)
├── images/
├── requirements.txt
└── .gitignore
```

---

## 5. Week-by-week plan

**Week 1: Understand and load.** Learn the glossary. Generate data. In Pandas: load the four CSVs, validate (row counts, duplicates, nulls, key integrity with `merge(indicator=True)`, impossible values such as due_date before disbursed_date). In MySQL: create tables with primary and foreign keys, load, and run reconciliation counts (rows in CSV = rows in table).

**Week 2: DPD, delinquency, vintage (Pandas first, then SQL).**
1. In Pandas, compute DPD per instalment as of the snapshot, then the DPD bucket, and the loan-level max DPD.
2. Delinquency % of due principal, PAR 30/60/90, by band/product/channel.
3. Cohort table: disbursal month x MOB delinquency heatmap.
4. Repeat all key numbers in SQL and **reconcile** Pandas vs SQL (they must match; explain any difference). This is a real analyst habit.

**Week 3: Collections and roll rates.**
Collection efficiency, collections by bucket, prepayments, penalty. Build the roll-rate matrix with two as-of dates (function `dpd_as_of(date)` in Pandas, a CTE in SQL). Funnel analysis from the applications table.

**Week 4: Early-warning signals, profitability, recommendations.**
EWS analysis (30+ DPD share by post-disbursal enquiries), income, principal lost and net yield by band and product, and 2-3 written recommendations backed by his numbers.

**Week 5: Dashboard, README, publishing.**
Power BI (4 pages, section 8), README, repo cleanup, LinkedIn post, resume bullets. Buffer for fixes.

---

## 6. SQL: every major query type, mapped to this project
He should write at least **35 commented queries** (`-- Question:` above each) and tick off every row. SQL is dialect-specific, so he should check each query on his MySQL version (window functions need 8.0+; `INTERSECT`/`EXCEPT` need 8.0.31+).

| # | Type | Question in this project |
|---|---|---|
| 1 | SELECT/WHERE/ORDER/LIMIT/DISTINCT | Largest loans; distinct states and products |
| 2 | Operators: IN, BETWEEN, LIKE, AND/OR/NOT | Loans in a ticket range for chosen states |
| 3 | Aggregates | Total disbursal, loan count, average APR, `COUNT(DISTINCT customer_id)` |
| 4 | GROUP BY + HAVING | Disbursal by product and band; states with 100+ loans |
| 5 | `WITH ROLLUP` | Disbursal by product with subtotals |
| 6 | CASE WHEN (bands) | Ticket-size band, income band, bureau band, DPD bucket |
| 7 | Conditional aggregation (pivot) | Delinquent vs good count by band in one row per band |
| 8 | NULL handling: COALESCE, IFNULL, NULLIF, IS NULL | NTC customers with no score; unpaid EMIs with no paid_date |
| 9 | String functions | Clean/format state names, mask customer IDs with CONCAT/SUBSTRING |
| 10 | Date functions | `DATEDIFF`, `DATE_ADD`, `DATE_FORMAT`, `TIMESTAMPDIFF` for DPD, MOB, cohort month |
| 11 | Math functions | ROUND, ratios, percentages |
| 12 | INNER JOIN | Installments with loans and customers |
| 13 | LEFT JOIN | Applications with their loan (rejected = no loan) |
| 14 | RIGHT JOIN | Same query, reversed, to prove he understands it |
| 15 | Anti-join (LEFT JOIN ... IS NULL) | Customers with applications but never approved |
| 16 | CROSS JOIN | All product x band combinations, including empty ones |
| 17 | SELF JOIN | Customer's 1st loan vs 2nd loan on the same table |
| 18 | Full outer join via UNION | Compare two tables' key coverage |
| 19 | UNION / UNION ALL | Combine summary rows for two products |
| 20 | INTERSECT / EXCEPT | Customers with both Personal and Short Term loans |
| 21 | Scalar subquery | Loans above average principal |
| 22 | IN / NOT IN subquery | Loans of customers who ever hit 90+ DPD |
| 23 | EXISTS / NOT EXISTS | Customers with no defaulted loan |
| 24 | Correlated subquery | Each loan's principal vs average of its band |
| 25 | Derived table in FROM | Loan-level max DPD, then group it |
| 26 | CTE (single and chained) | DPD base -> bucket -> summary |
| 27 | Recursive CTE | Generate a month calendar, then left join to disbursals so empty months appear |
| 28 | ROW_NUMBER | Latest loan per customer; de-duplication |
| 29 | RANK / DENSE_RANK | States ranked by delinquency % |
| 30 | NTILE / PERCENT_RANK | Split loans into 5 equal groups by principal and compare delinquency % in each |
| 31 | LAG / LEAD | Month-over-month disbursal and delinquency change; days between a customer's loans |
| 32 | FIRST_VALUE / LAST_VALUE | A customer's first and latest loan amount |
| 33 | SUM/AVG OVER (running total, moving average with ROWS BETWEEN) | Cumulative disbursal; 3-month moving delinquency |
| 34 | Percentile / median via window functions | Median income and ticket by band |
| 35 | Roll-rate query (two as-of dates, CTE + join) | Bucket at 31-Oct vs bucket at 30-Nov |
| 36 | DDL: CREATE TABLE, constraints, ALTER, DROP, INDEX | Schema, PK/FK, index on loan_id and due_date |
| 37 | VIEW | `v_installment_dpd` used by later queries |
| 38 | DML: INSERT...SELECT, UPDATE, DELETE, TRANSACTION | Build a summary table; test rollback |
| 39 | EXPLAIN + before/after index | Show a faster query, with timings |
| 40 | Stored procedure with a parameter (as-of date) | `CALL portfolio_summary('2026-10-31')` |

### Example queries (he writes his own versions and verifies the numbers)
```sql
-- Instalment DPD as of a date
SET @asof = '2026-11-30';
CREATE OR REPLACE VIEW v_installment_dpd AS
SELECT i.*, l.disbursed_date, l.product, l.credit_band,
       CASE WHEN i.paid_date IS NOT NULL AND i.paid_date <= @asof
            THEN GREATEST(DATEDIFF(i.paid_date, i.due_date), 0)
            ELSE GREATEST(DATEDIFF(@asof, i.due_date), 0) END AS dpd,
       (i.paid_date IS NULL OR i.paid_date > @asof) AS is_unpaid
FROM installments i JOIN loans l USING (loan_id)
WHERE i.due_date <= @asof;
-- note: a MySQL view can't reference a user variable; use a parameter table or
-- a stored procedure instead, or hard-code the date and say so.
```
```sql
-- Delinquency % of due principal by disbursal month (cohort)
SELECT DATE_FORMAT(l.disbursed_date, '%Y-%m-01') AS disb_month,
       SUM(i.principal_due) AS due_principal,
       SUM(CASE WHEN i.paid_date IS NULL THEN i.principal_due ELSE 0 END) AS unpaid_principal,
       ROUND(100 * SUM(CASE WHEN i.paid_date IS NULL THEN i.principal_due ELSE 0 END)
             / SUM(i.principal_due), 2) AS delinquency_pct
FROM loans l JOIN installments i USING (loan_id)
WHERE i.due_date <= '2026-11-30'
GROUP BY disb_month ORDER BY disb_month;
```
```sql
-- Early warning signal: share of loans reaching 30+ DPD by post-disbursal enquiries
WITH loan_dpd AS (
  SELECT loan_id,
         MAX(CASE WHEN paid_date IS NULL THEN DATEDIFF('2026-11-30', due_date)
                  ELSE GREATEST(DATEDIFF(paid_date, due_date), 0) END) AS max_dpd
  FROM installments WHERE due_date <= '2026-11-30' GROUP BY loan_id)
SELECT CASE WHEN l.enquiries_30d_post_disbursal >= 3 THEN '3+'
            ELSE CAST(l.enquiries_30d_post_disbursal AS CHAR) END AS enquiries_30d,
       COUNT(*) AS loans,
       ROUND(100 * AVG(d.max_dpd > 30), 2) AS pct_30_plus_dpd
FROM loans l JOIN loan_dpd d USING (loan_id)
GROUP BY enquiries_30d ORDER BY enquiries_30d;
```
```sql
-- Collection efficiency by due month
SELECT DATE_FORMAT(due_date,'%Y-%m') AS due_month,
       ROUND(100*SUM(CASE WHEN paid_date <= LAST_DAY(due_date) THEN principal_due+interest_due ELSE 0 END)
             / SUM(principal_due+interest_due), 2) AS ce_same_month_pct
FROM installments WHERE due_date <= '2026-11-30' GROUP BY due_month;
```
```sql
-- POS (outstanding principal) as of 31-Oct-2026
SELECT SUM(principal_due) AS pos
FROM installments i JOIN loans l USING (loan_id)
WHERE l.disbursed_date <= '2026-10-31'
  AND (i.paid_date IS NULL OR i.paid_date > '2026-10-31');
```

---

## 7. Pandas: the syntax to cover, mapped to this project
| Area | Syntax | Where |
|---|---|---|
| Load/inspect | `read_csv` (`parse_dates`, `dtype`, `usecols`), `head`, `info`, `describe`, `shape`, `value_counts`, `nunique`, `isnull().sum()`, `duplicated` | Notebook 01 |
| Selection | `loc`, `iloc`, boolean masks, `isin`, `between`, `query`, `filter` | Everywhere |
| Cleaning | `fillna`, `dropna`, `drop_duplicates`, `astype`, `rename`, `replace`, `to_numeric`, `to_datetime`, `clip` | Notebook 01 |
| Strings | `.str.strip/lower/replace/contains/extract` | Standardise state, channel |
| New columns | `assign`, `np.where`, `np.select`, `pd.cut`, `pd.qcut`, `map`, `apply` | DPD buckets, bureau bands, ticket bands |
| Datetime | `.dt.days`, `.dt.to_period('M')`, `.dt.year`, `pd.DateOffset`, date subtraction | DPD, MOB, cohort month |
| Merge/combine | `merge` (inner/left/outer, `indicator=True`, `validate='one_to_many'`), `concat`, `join` | Key checks, loan-level table |
| Aggregation | `groupby().agg()` (named aggregation), `transform`, `size`, `nunique`, `pivot_table`, `crosstab` | Delinquency, vintage, funnel |
| Sorting/ranking | `sort_values`, `rank`, `nlargest`, `nsmallest` | Top states, riskiest segments |
| Time series | `shift`, `diff`, `pct_change`, `rolling`, `expanding`, `cumsum`, `resample` | MoM change, running disbursal |
| Reshape | `pivot`, `melt`, `stack/unstack`, `reset_index/set_index` | Cohort-by-MOB heatmap |
| Stats | `quantile`, `corr`, `describe(percentiles=...)`, IQR/z-score | Outlier and data-quality checks |
| Functions/pipeline | reusable functions, `pipe`, method chaining | `dpd_as_of(date)` |
| Memory | `category` dtype, `memory_usage(deep=True)` | Optimise installments |
| DB I/O | `to_sql` / `read_sql` with SQLAlchemy | Load to MySQL, reconcile |
| Plotting | `df.plot`, Seaborn heatmap, Matplotlib | Vintage heatmap, delinquency charts |

```python
import numpy as np, pandas as pd
SNAP = pd.Timestamp("2026-11-30")

def dpd_as_of(inst, asof):
    d = inst[inst["due_date"] <= asof].copy()
    paid_by = d["paid_date"].where(d["paid_date"] <= asof)          # ignore payments after asof
    end = paid_by.fillna(asof)
    d["dpd"] = (end - d["due_date"]).dt.days.clip(lower=0)
    d["is_unpaid"] = paid_by.isna()
    d["bucket"] = pd.cut(d["dpd"], [-1, 0, 30, 60, 90, np.inf],
                         labels=["0", "1-30", "31-60", "61-90", "90+"])
    return d

# cohort heatmap: delinquency % by disbursal month and MOB
x = dpd_as_of(inst, SNAP).merge(loans[["loan_id", "disbursed_date"]], on="loan_id")
x["cohort"] = x["disbursed_date"].dt.to_period("M")
x["mob"] = x["installment_no"]
heat = (x.groupby(["cohort", "mob"])
          .apply(lambda g: (g["principal_due"] * (g["dpd"] > 30)).sum() / g["principal_due"].sum())
          .unstack("mob"))

# roll-rate matrix: bucket at T0 vs T1 for the same instalments (or loans)
t0 = dpd_as_of(inst, pd.Timestamp("2026-10-31"))[["installment_id", "bucket"]]
t1 = dpd_as_of(inst, SNAP)[["installment_id", "bucket"]]
roll = t0.merge(t1, on="installment_id", suffixes=("_t0", "_t1"))
matrix = pd.crosstab(roll["bucket_t0"], roll["bucket_t1"], normalize="index")
```
(Test and understand each line; his version should be his own.)

### Definitions to fix up front (write them in the README)
- **DPD:** as-of date (or paid date, if paid) minus due date, never below 0.
- **Delinquent instalment:** DPD above 30. **NPA-style:** DPD above 90. **FPD:** the first instalment of a loan is above 30 DPD as of the snapshot.
- **Delinquent loan (for EWS):** any instalment above 30 DPD.
- **Leakage:** `enquiries_30d_post_disbursal`, DPD, payments and loan status are only known after disbursal. They are fine for monitoring but must never be treated as inputs to an approval decision.

---

## 8. Power BI dashboard (4 pages, published to the web)
1. **Executive summary:** disbursal, POS, approval rate, delinquency %, PAR 30/90, collection efficiency (KPI cards) + monthly trend.
2. **Delinquency and vintage:** DPD bucket split, delinquency by band/product/channel, cohort-by-MOB heatmap (matrix visual).
3. **Collections:** CE by month and product, collections by bucket, roll-rate matrix (matrix visual).
4. **Funnel, EWS and profitability:** approval rate by month and bureau band, reject reasons, EWS chart (30+ DPD share by post-disbursal enquiries), net yield by band.
Slicers: month, product, band, state, new/repeat. DAX measures he writes: Delinquency %, PAR 90, Collection Efficiency, Approval Rate, POS, Net Yield.
Use the Python/SQL outputs as source tables (CSV or MySQL). Publish to Power BI Service or Tableau Public and add the link + screenshots to the README.

---

## 9. README sections (write last)
1. One-line summary with real numbers
2. Business problem
3. **Data: synthetic, how it was generated, simplifications**
4. Glossary (short)
5. Method: DPD and delinquency definitions, leakage note
6. Key findings (5, each with numbers from his own results)
7. Funnel, EWS and profitability results
8. Policy recommendations and trade-offs
9. Dashboard link and screenshots
10. SQL and Pandas highlights (the coverage checklists can be a `docs/coverage.md`)
11. Limitations and next steps
12. How to run

## 10. Visibility plan
- LinkedIn post (150-200 words, one chart, 3 findings, repo + dashboard links) and an optional follow-up on "What a vintage curve tells you that a delinquency % can't".
- Tags: `credit-risk`, `lending`, `fintech`, `delinquency`, `vintage-analysis`, `collections`, `sql`, `pandas`, `power-bi`.
- Pin the repo, add to LinkedIn Featured, resume, and Naukri.
- Share with analysts and risk professionals in Bangalore fintech and NBFCs and ask for feedback.
Visibility isn't guaranteed. A clear README, a public dashboard and honest, well-explained work are what get noticed.

## 11. Resume bullets (fill only with his own numbers)
**Digital Lending Risk & Collections Analytics** | Python, Pandas, MySQL, Power BI | [GitHub] | [Dashboard]
- Built an end-to-end analysis of a synthetic lending portfolio ([N] loans, [N] EMIs): DPD buckets, PAR 30/90, delinquency %, vintage heatmaps and a roll-rate matrix.
- Wrote [N] MySQL queries covering joins, CTEs, window functions (RANK, LAG, running totals), views and a stored procedure; reconciled Pandas and SQL outputs.
- Analysed early-warning signals and net yield by credit band, and recommended [action] based on [finding].
- Delivered a 4-page Power BI dashboard on disbursal, delinquency, collections, early-warning signals and profitability.

## 12. Interview questions this prepares him for
- What is DPD? How do you calculate it from due and paid dates?
- Difference between delinquency %, PAR 90 and NPA?
- What is a vintage curve? What is FPD? What is a roll rate?
- How do you calculate collection efficiency? Why can it be misleading?
- How did you define a delinquent loan? What is the difference between delinquent and NPA-style?
- What is data leakage? Which of your columns would leak?
- What is an early warning signal, and why can't you use it to approve a new loan?
- How did you compute net yield by band?
- Why do repeat customers perform better, and what would you do with that?
- Which of your queries used a window function? Walk me through it.

## 13. Boundaries (honest scope)
- The data is synthetic, so findings describe this dataset, not the real market, and the README must not present them as industry facts.
- Out of scope for a fresher: IFRS 9/Ind AS 109 provisioning, scorecards and ML models (logistic regression, WOE/IV, gradient boosting), AUC/Gini/KS/PSI, score cut-off optimisation, reject inference, stress testing, LGD and expected-loss models. They can go under "Future work".
- He should write all the code himself and be able to explain every number. If he can't, the project doesn't help him in an interview.
