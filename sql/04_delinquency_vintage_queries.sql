-- =============================================
-- Digital Lending Portfolio Risk Analytics
-- Week 2: DPD, Delinquency and Vintage Analysis
-- =============================================

USE lending_risk_analytics;

SET @snapshot_date = '2026-11-30';

SELECT @snapshot_date AS snapshot_date;

-- =============================================
-- M5: DPD Bucket Distribution
-- =============================================

-- Question: What is the DPD of each installment
-- as of the snapshot date?

SELECT
    installment_id,
    loan_id,
    installment_no,
    due_date,
    paid_date,
    principal_due,

    CASE
        WHEN due_date > @snapshot_date
            THEN NULL

        WHEN paid_date IS NULL
            OR paid_date > @snapshot_date
            THEN GREATEST(
                DATEDIFF(@snapshot_date, due_date),
                0
            )

        ELSE GREATEST(
            DATEDIFF(paid_date, due_date),
            0
        )
    END AS dpd

FROM installments

LIMIT 20;

-- Question: Can installment-level DPD be stored
-- in a reusable SQL view?

CREATE OR REPLACE VIEW vw_installment_dpd AS

SELECT
    installment_id,
    loan_id,
    installment_no,
    due_date,
    paid_date,
    principal_due,
    interest_due,

    CASE
        WHEN due_date > '2026-11-30'
            THEN NULL

        WHEN paid_date IS NULL
            OR paid_date > '2026-11-30'
            THEN GREATEST(
                DATEDIFF('2026-11-30', due_date),
                0
            )

        ELSE GREATEST(
            DATEDIFF(paid_date, due_date),
            0
        )
    END AS dpd

FROM installments;

SELECT *
FROM vw_installment_dpd
LIMIT 10;

-- Question: Which DPD bucket does each
-- installment belong to?

CREATE OR REPLACE VIEW vw_installment_dpd_buckets AS

SELECT
    *,

    CASE
        WHEN dpd IS NULL THEN 'Not Yet Due'
        WHEN dpd = 0 THEN '0 DPD'
        WHEN dpd BETWEEN 1 AND 30 THEN '1-30 DPD'
        WHEN dpd BETWEEN 31 AND 60 THEN '31-60 DPD'
        WHEN dpd BETWEEN 61 AND 90 THEN '61-90 DPD'
        ELSE '90+ DPD'
    END AS dpd_bucket

FROM vw_installment_dpd;

SELECT
    installment_id,
    loan_id,
    due_date,
    paid_date,
    dpd,
    dpd_bucket

FROM vw_installment_dpd_buckets

LIMIT 20;

-- Question: How many due installments belong
-- to each DPD bucket, and what is their principal?

SELECT
    dpd_bucket,

    COUNT(*) AS installment_count,

    ROUND(
        SUM(principal_due),
        2
    ) AS total_principal_due,

    ROUND(
        COUNT(*) * 100.0
        / SUM(COUNT(*)) OVER (),
        2
    ) AS percentage

FROM vw_installment_dpd_buckets

WHERE dpd IS NOT NULL

GROUP BY dpd_bucket

ORDER BY FIELD(
    dpd_bucket,
    '0 DPD',
    '1-30 DPD',
    '31-60 DPD',
    '61-90 DPD',
    '90+ DPD'
);

-- Question: Calculate DPD bucket distribution
-- using chained Common Table Expressions.

WITH dpd_base AS (

    SELECT
        installment_id,
        loan_id,
        principal_due,

        CASE
            WHEN due_date > @snapshot_date
                THEN NULL

            WHEN paid_date IS NULL
                OR paid_date > @snapshot_date
                THEN GREATEST(
                    DATEDIFF(@snapshot_date, due_date),
                    0
                )

            ELSE GREATEST(
                DATEDIFF(paid_date, due_date),
                0
            )
        END AS dpd

    FROM installments

),

dpd_buckets AS (

    SELECT
        *,

        CASE
            WHEN dpd IS NULL THEN 'Not Yet Due'
            WHEN dpd = 0 THEN '0 DPD'
            WHEN dpd BETWEEN 1 AND 30 THEN '1-30 DPD'
            WHEN dpd BETWEEN 31 AND 60 THEN '31-60 DPD'
            WHEN dpd BETWEEN 61 AND 90 THEN '61-90 DPD'
            ELSE '90+ DPD'
        END AS dpd_bucket

    FROM dpd_base

),

dpd_summary AS (

    SELECT
        dpd_bucket,
        COUNT(*) AS installment_count,
        ROUND(SUM(principal_due), 2)
            AS total_principal_due

    FROM dpd_buckets

    WHERE dpd IS NOT NULL

    GROUP BY dpd_bucket

)

SELECT
    *,
    ROUND(
        installment_count * 100.0
        / SUM(installment_count) OVER (),
        2
    ) AS percentage

FROM dpd_summary

ORDER BY FIELD(
    dpd_bucket,
    '0 DPD',
    '1-30 DPD',
    '31-60 DPD',
    '61-90 DPD',
    '90+ DPD'
);

-- Question: Are the DPD calculations consistent
-- with the original installment dataset?

SELECT
    COUNT(*) AS total_installments,

    COUNT(dpd) AS due_installments,

    SUM(
        CASE WHEN dpd IS NULL THEN 1 ELSE 0 END
    ) AS future_installments,

    SUM(
        CASE WHEN dpd < 0 THEN 1 ELSE 0 END
    ) AS negative_dpd,

    SUM(
        CASE
            WHEN due_date <= '2026-11-30'
                AND (
                    paid_date IS NULL
                    OR paid_date > '2026-11-30'
                )
            THEN 1
            ELSE 0
        END
    ) AS unpaid_due_installments

FROM vw_installment_dpd;

-- Validate bucket totals
SELECT
    COUNT(*) AS total_due_installments,
    ROUND(SUM(principal_due), 2)
        AS total_due_principal

FROM vw_installment_dpd_buckets

WHERE dpd IS NOT NULL;


-- =============================================
-- M6: Delinquency by Disbursement Month
-- =============================================

-- Question: What is the current DPD and
-- overdue principal for each loan?

CREATE OR REPLACE VIEW vw_loan_delinquency AS

SELECT
    l.loan_id,
    l.customer_id,
    l.product,
    l.credit_band,
    l.disbursed_date,
    l.principal,
    l.status,
    l.closed_date,

    COUNT(i.installment_id) AS total_installments,

    SUM(
        CASE
            WHEN i.due_date <= '2026-11-30'
            THEN 1
            ELSE 0
        END
    ) AS due_installments,

    SUM(
        CASE
            WHEN i.due_date <= '2026-11-30'
                AND (
                    i.paid_date IS NULL
                    OR i.paid_date > '2026-11-30'
                )
            THEN 1
            ELSE 0
        END
    ) AS unpaid_installments,

    MAX(i.dpd) AS max_dpd,

    MAX(
        CASE
            WHEN i.due_date <= '2026-11-30'
                AND (
                    i.paid_date IS NULL
                    OR i.paid_date > '2026-11-30'
                )
            THEN DATEDIFF(
                '2026-11-30',
                i.due_date
            )
            ELSE 0
        END
    ) AS current_dpd,

    SUM(
        CASE
            WHEN i.due_date <= '2026-11-30'
            THEN i.principal_due
            ELSE 0
        END
    ) AS total_due_principal,

    SUM(
        CASE
            WHEN i.due_date <= '2026-11-30'
                AND (
                    i.paid_date IS NULL
                    OR i.paid_date > '2026-11-30'
                )
            THEN i.principal_due
            ELSE 0
        END
    ) AS overdue_principal

FROM loans l

LEFT JOIN vw_installment_dpd i
    ON l.loan_id = i.loan_id

WHERE l.disbursed_date <= '2026-11-30'

GROUP BY
    l.loan_id,
    l.customer_id,
    l.product,
    l.credit_band,
    l.disbursed_date,
    l.principal,
    l.status,
    l.closed_date;

-- Verify the loan-level view
SELECT *
FROM vw_loan_delinquency
LIMIT 10;
-- Check the number of records
SELECT
    COUNT(*) AS total_loans,
    COUNT(DISTINCT loan_id) AS unique_loans
FROM vw_loan_delinquency;

-- Question: What is the current DPD bucket
-- of each loan?

CREATE OR REPLACE VIEW vw_loan_delinquency_buckets AS

SELECT
    *,

    CASE
        WHEN current_dpd = 0 THEN '0 DPD'
        WHEN current_dpd BETWEEN 1 AND 30
            THEN '1-30 DPD'
        WHEN current_dpd BETWEEN 31 AND 60
            THEN '31-60 DPD'
        WHEN current_dpd BETWEEN 61 AND 90
            THEN '61-90 DPD'
        ELSE '90+ DPD'
    END AS current_dpd_bucket

FROM vw_loan_delinquency;

SELECT
    loan_id,
    max_dpd,
    current_dpd,
    current_dpd_bucket,
    overdue_principal

FROM vw_loan_delinquency_buckets

LIMIT 20;

-- Question: What is the delinquency rate
-- for each monthly disbursement cohort?

SELECT
    DATE_FORMAT(
        disbursed_date,
        '%Y-%m'
    ) AS cohort_month,

    COUNT(*) AS total_loans,

    SUM(principal) AS disbursed_principal,

    SUM(
        CASE
            WHEN current_dpd > 0 THEN 1
            ELSE 0
        END
    ) AS delinquent_loans,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 0 THEN 1
                ELSE 0
            END
        ) * 100.0 / COUNT(*),
        2
    ) AS delinquency_rate,

    ROUND(
        SUM(total_due_principal),
        2
    ) AS total_due_principal,

    ROUND(
        SUM(overdue_principal),
        2
    ) AS overdue_principal,

    ROUND(
        SUM(overdue_principal) * 100.0
        / NULLIF(SUM(total_due_principal), 0),
        2
    ) AS principal_delinquency_rate

FROM vw_loan_delinquency

GROUP BY cohort_month

ORDER BY cohort_month;

-- Create a reusable monthly delinquency view

CREATE OR REPLACE VIEW vw_monthly_delinquency AS

SELECT
    DATE_FORMAT(
        disbursed_date,
        '%Y-%m'
    ) AS cohort_month,

    COUNT(*) AS total_loans,

    SUM(principal) AS disbursed_principal,

    SUM(
        CASE
            WHEN current_dpd > 0 THEN 1
            ELSE 0
        END
    ) AS delinquent_loans,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 0 THEN 1
                ELSE 0
            END
        ) * 100.0 / COUNT(*),
        2
    ) AS delinquency_rate,

    ROUND(
        SUM(total_due_principal),
        2
    ) AS total_due_principal,

    ROUND(
        SUM(overdue_principal),
        2
    ) AS overdue_principal,

    ROUND(
        SUM(overdue_principal) * 100.0
        / NULLIF(SUM(total_due_principal), 0),
        2
    ) AS principal_delinquency_rate

FROM vw_loan_delinquency

GROUP BY cohort_month;

SELECT *
FROM vw_monthly_delinquency
ORDER BY cohort_month;

-- Calculate Months on Book using SQL

-- Question Q10: What is the cohort month
-- and Months on Book for each loan?

SELECT
    loan_id,
    disbursed_date,

    DATE_FORMAT(
        disbursed_date,
        '%Y-%m'
    ) AS cohort_month,

    PERIOD_DIFF(
        EXTRACT(YEAR_MONTH FROM '2026-11-30'),
        EXTRACT(YEAR_MONTH FROM disbursed_date)
    ) AS mob,

    current_dpd,
    current_dpd_bucket

FROM vw_loan_delinquency_buckets

ORDER BY disbursed_date;

-- Validate SQL results

-- Question: Are the loan-level
-- delinquency calculations valid?

SELECT
    COUNT(*) AS total_loans,

    COUNT(DISTINCT loan_id) AS unique_loans,

    SUM(due_installments)
        AS total_due_installments,

    SUM(unpaid_installments)
        AS total_unpaid_installments,

    SUM(
        CASE
            WHEN current_dpd < 0 THEN 1
            ELSE 0
        END
    ) AS negative_dpd,

    SUM(
        CASE
            WHEN overdue_principal > total_due_principal
            THEN 1
            ELSE 0
        END
    ) AS invalid_principal_records

FROM vw_loan_delinquency;
-- Validate monthly totals
SELECT
    SUM(total_loans) AS total_loans,
    SUM(delinquent_loans) AS delinquent_loans,
    SUM(total_due_principal) AS total_due_principal,
    SUM(overdue_principal) AS total_overdue_principal

FROM vw_monthly_delinquency;


-- =============================================
-- M7: Outstanding Principal and PAR Analysis
-- =============================================

-- Question: How much principal has each
-- borrower repaid as of the snapshot date?

CREATE OR REPLACE VIEW vw_principal_repayment AS

SELECT
    loan_id,

    SUM(
        CASE
            WHEN paid_date IS NOT NULL
                AND paid_date <= '2026-11-30'
            THEN principal_paid
            ELSE 0
        END
    ) AS principal_paid_as_of_snapshot

FROM installments

GROUP BY loan_id;
-- verify the view
SELECT *
FROM vw_principal_repayment
LIMIT 10;

-- Calculating the outstanding principal

-- Question: What is the outstanding
-- principal of each loan?

CREATE OR REPLACE VIEW vw_loan_outstanding_base AS

SELECT
    l.*,

    COALESCE(
        p.principal_paid_as_of_snapshot,
        0
    ) AS principal_paid_as_of_snapshot,

    ROUND(
        l.principal -
        COALESCE(
            p.principal_paid_as_of_snapshot,
            0
        ),
        2
    ) AS raw_outstanding_principal

FROM vw_loan_delinquency_buckets l

LEFT JOIN vw_principal_repayment p
    ON l.loan_id = p.loan_id;

-- verify the calculation
SELECT
    loan_id,
    principal,
    principal_paid_as_of_snapshot,
    raw_outstanding_principal

FROM vw_loan_outstanding_base

LIMIT 20;

-- Handle rounding differences
SELECT
    loan_id,
    status,
    closed_date,
    overdue_principal,
    raw_outstanding_principal

FROM vw_loan_outstanding_base

WHERE raw_outstanding_principal < 0;

-- Create corrected outstanding principal view

-- Question: What is the outstanding principal
-- after correcting minor rounding differences?

CREATE OR REPLACE VIEW vw_loan_outstanding AS

SELECT
    *,

    CASE
        WHEN status = 'Closed'
            AND closed_date <= '2026-11-30'
            AND overdue_principal = 0
            AND ABS(raw_outstanding_principal) <= 0.03
        THEN 0.00

        ELSE raw_outstanding_principal

    END AS outstanding_principal

FROM vw_loan_outstanding_base;

-- Validate the correction

SELECT
    loan_id,
    status,
    outstanding_principal

FROM vw_loan_outstanding

WHERE outstanding_principal < 0;

-- Create active portfolio view

-- Question: Which loans have an outstanding
-- principal balance as of the snapshot date?

CREATE OR REPLACE VIEW vw_active_portfolio AS

SELECT *

FROM vw_loan_outstanding

WHERE disbursed_date <= '2026-11-30'
    AND outstanding_principal > 0.01;

-- Verify active portfolio

SELECT
    COUNT(*) AS total_active_loans,

    ROUND(
        SUM(outstanding_principal),
        2
    ) AS total_outstanding_principal

FROM vw_active_portfolio;

-- Calculate at-risk principal

-- Question: How much outstanding principal
-- is associated with delinquent loans?

SELECT
    ROUND(
        SUM(outstanding_principal),
        2
    ) AS total_outstanding_principal,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 30
                THEN outstanding_principal
                ELSE 0
            END
        ),
        2
    ) AS par30_principal,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 60
                THEN outstanding_principal
                ELSE 0
            END
        ),
        2
    ) AS par60_principal,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 90
                THEN outstanding_principal
                ELSE 0
            END
        ),
        2
    ) AS par90_principal

FROM vw_active_portfolio;

-- Calculate PAR 30, PAR 60 and PAR 90

-- Question: What are the overall PAR 30,
-- PAR 60 and PAR 90 percentages?

SELECT
    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 30
                THEN outstanding_principal
                ELSE 0
            END
        ) * 100.0
        / NULLIF(SUM(outstanding_principal), 0),
        2
    ) AS par_30,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 60
                THEN outstanding_principal
                ELSE 0
            END
        ) * 100.0
        / NULLIF(SUM(outstanding_principal), 0),
        2
    ) AS par_60,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 90
                THEN outstanding_principal
                ELSE 0
            END
        ) * 100.0
        / NULLIF(SUM(outstanding_principal), 0),
        2
    ) AS par_90

FROM vw_active_portfolio;

-- Create portfolio risk summary view

-- Question: What are the overall portfolio
-- risk and delinquency metrics?

CREATE OR REPLACE VIEW vw_portfolio_risk_summary AS

SELECT
    COUNT(*) AS total_active_loans,

    SUM(
        CASE
            WHEN current_dpd > 0 THEN 1
            ELSE 0
        END
    ) AS total_delinquent_loans,

    ROUND(
        SUM(outstanding_principal),
        2
    ) AS total_outstanding_principal,

    ROUND(
        SUM(overdue_principal),
        2
    ) AS total_overdue_principal,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 0 THEN 1
                ELSE 0
            END
        ) * 100.0 / NULLIF(COUNT(*), 0),
        2
    ) AS delinquency_rate,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 30
                THEN outstanding_principal
                ELSE 0
            END
        ) * 100.0
        / NULLIF(SUM(outstanding_principal), 0),
        2
    ) AS par_30,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 60
                THEN outstanding_principal
                ELSE 0
            END
        ) * 100.0
        / NULLIF(SUM(outstanding_principal), 0),
        2
    ) AS par_60,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 90
                THEN outstanding_principal
                ELSE 0
            END
        ) * 100.0
        / NULLIF(SUM(outstanding_principal), 0),
        2
    ) AS par_90

FROM vw_active_portfolio;

SELECT *
FROM vw_portfolio_risk_summary;

-- Calculate PAR by credit band

-- Question: Which credit bands have
-- the highest portfolio risk?

SELECT
    credit_band,

    COUNT(*) AS total_loans,

    ROUND(
        SUM(outstanding_principal),
        2
    ) AS outstanding_principal,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 30
                THEN outstanding_principal
                ELSE 0
            END
        ) * 100.0
        / NULLIF(SUM(outstanding_principal), 0),
        2
    ) AS par_30,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 60
                THEN outstanding_principal
                ELSE 0
            END
        ) * 100.0
        / NULLIF(SUM(outstanding_principal), 0),
        2
    ) AS par_60,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 90
                THEN outstanding_principal
                ELSE 0
            END
        ) * 100.0
        / NULLIF(SUM(outstanding_principal), 0),
        2
    ) AS par_90

FROM vw_active_portfolio

GROUP BY credit_band

ORDER BY credit_band;

-- Calculate PAR by loan product

-- Question: Which loan product has
-- the highest portfolio risk?

SELECT
    product,

    COUNT(*) AS total_loans,

    ROUND(
        SUM(outstanding_principal),
        2
    ) AS outstanding_principal,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 30
                THEN outstanding_principal
                ELSE 0
            END
        ) * 100.0
        / NULLIF(SUM(outstanding_principal), 0),
        2
    ) AS par_30,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 60
                THEN outstanding_principal
                ELSE 0
            END
        ) * 100.0
        / NULLIF(SUM(outstanding_principal), 0),
        2
    ) AS par_60,

    ROUND(
        SUM(
            CASE
                WHEN current_dpd > 90
                THEN outstanding_principal
                ELSE 0
            END
        ) * 100.0
        / NULLIF(SUM(outstanding_principal), 0),
        2
    ) AS par_90

FROM vw_active_portfolio

GROUP BY product

ORDER BY par_90 DESC;

-- Validate loan-level outstanding principal
-- Question: Are outstanding principal
-- calculations logically valid?

SELECT
    COUNT(*) AS total_loans,

    COUNT(DISTINCT loan_id) AS unique_loans,

    SUM(
        CASE
            WHEN outstanding_principal < 0
            THEN 1 ELSE 0
        END
    ) AS negative_outstanding,

    SUM(
        CASE
            WHEN outstanding_principal IS NULL
            THEN 1 ELSE 0
        END
    ) AS missing_outstanding,

    SUM(
        CASE
            WHEN ROUND(
                overdue_principal -
                outstanding_principal,
                2
            ) > 0.03
            THEN 1 ELSE 0
        END
    ) AS invalid_overdue_principal

FROM vw_loan_outstanding;

-- Validate portfolio risk metrics

SELECT
    CASE
        WHEN total_active_loans > 0
        THEN 'PASS'
        ELSE 'FAIL'
    END AS active_portfolio_check,

    CASE
        WHEN total_outstanding_principal > 0
        THEN 'PASS'
        ELSE 'FAIL'
    END AS outstanding_check,

    CASE
        WHEN total_delinquent_loans <= total_active_loans
        THEN 'PASS'
        ELSE 'FAIL'
    END AS delinquent_count_check,

    CASE
        WHEN delinquency_rate BETWEEN 0 AND 100
        THEN 'PASS'
        ELSE 'FAIL'
    END AS delinquency_rate_check,

    CASE
        WHEN par_90 >= 0
            AND par_90 <= par_60
            AND par_60 <= par_30
            AND par_30 <= 100
        THEN 'PASS'
        ELSE 'FAIL'
    END AS par_validation

FROM vw_portfolio_risk_summary;

-- =============================================
-- M7: Key Observations
-- =============================================

-- Total active loans:
-- Total outstanding principal:
-- Total delinquent loans:
-- Delinquency rate:
-- PAR 30:
-- PAR 60:
-- PAR 90:
-- Highest-risk credit band:
-- Highest-risk loan product:

-- Methodology:
-- PAR is calculated using outstanding principal
-- as the denominator.
-- Minor closed-loan rounding differences are
-- corrected using a tolerance of INR 0.03.
-- PAR thresholds use current DPD > 30, 60 and 90.