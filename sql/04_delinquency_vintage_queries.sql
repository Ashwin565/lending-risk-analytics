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