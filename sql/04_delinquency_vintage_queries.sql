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