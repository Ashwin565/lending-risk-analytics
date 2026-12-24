
# Data Dictionary

## Dataset Overview

- **Project:** Digital Lending Portfolio Risk & Collections Analytics
- **Data Source:** Synthetic data generated using Python
- **Random Seed:** 42
- **Snapshot Date:** 2026-11-30
- **Total Tables:** 4
- **Total Records:** 79,661
- **Currency:** Indian Rupee (INR)

All datasets are synthetic and do not contain real customer information.

| Table | Records | Columns |
|---|---:|---:|
| Customers | 12,000 | 12 |
| Applications | 23,174 | 8 |
| Loans | 9,831 | 15 |
| Installments | 34,656 | 11 |

## 1. Customers Table

- **File:** `customers.csv`
- **Total Records:** 12,000
- **Primary Key:** `customer_id`
- **Foreign Key:** None
- **Granularity:** One row represents one customer.
- **Description:** Stores customer demographics, employment, income and credit history information.

| Column | Data Type | Description |
|---|---|---|
| customer_id | Integer | Unique customer identification number. |
| age | Integer | Age of the customer in years. |
| gender | String | Gender of the customer (M or F). |
| state | String | Indian state where the customer resides. |
| city_tier | String | City classification (Tier 1, Tier 2 or Tier 3). |
| employment_type | String | Employment category (Salaried, Self-employed or Other). |
| monthly_income | Decimal | Monthly income of the customer in INR. |
| bureau_score | Integer | Customer's credit score ranging from 300 to 900. |
| enquiries_6m | Integer | Number of credit enquiries in the last six months. |
| active_tradelines | Integer | Number of active credit accounts. |
| credit_utilisation_pct | Decimal | Percentage of available revolving credit used by the customer. |
| source_channel | String | Customer acquisition channel (Organic, Partner, Paid Marketing or Referral). |

### Expected Missing Values

- `bureau_score`: Missing for new-to-credit (NTC) customers.
- `credit_utilisation_pct`: Missing for new-to-credit customers.

## 2. Applications Table

- **File:** `applications.csv`
- **Total Records:** 23,174
- **Primary Key:** `application_id`
- **Foreign Keys:** `customer_id`, `loan_id`
- **Granularity:** One row represents one loan application.
- **Description:** Stores loan applications, approval decisions, requested amounts and rejection reasons.

| Column | Data Type | Description |
|---|---|---|
| application_id | Integer | Unique identification number for each loan application. |
| customer_id | Integer | Identification number of the customer who submitted the application. |
| application_date | Date | Date on which the loan application was submitted. |
| decision | String | Application decision (Approved or Rejected). |
| reject_reason | String | Reason for rejecting the loan application. |
| bureau_score | Integer | Credit score associated with the customer at the application stage in the synthetic dataset. |
| requested_amount | Decimal | Loan amount requested by the customer in INR. |
| loan_id | Integer | Identification number of the loan created from the application, if disbursed. |

### Rejection Reasons

- KYC failure
- Low bureau score
- Low income
- High enquiries
- Policy / other

### Expected Missing Values

- `reject_reason`: Missing for approved applications.
- `bureau_score`: Missing for new-to-credit customers.
- `loan_id`: Missing for rejected applications or approved applications not yet disbursed by the snapshot date.

## 3. Loans Table

- **File:** `loans.csv`
- **Total Records:** 9,831
- **Primary Key:** `loan_id`
- **Foreign Keys:** `customer_id`, `application_id`
- **Granularity:** One row represents one disbursed loan.
- **Description:** Stores disbursed loan details, credit bands, loan amounts, interest rates, tenure and repayment status.

| Column | Data Type | Description |
|---|---|---|
| loan_id | Integer | Unique identification number for each disbursed loan. |
| customer_id | Integer | Identification number of the borrower. |
| application_id | Integer | Identification number of the associated loan application. |
| product | String | Type of loan product (Personal Loan or Short Term Loan). |
| credit_band | String | Credit risk category assigned to the borrower (A, B, C, D or E). |
| loan_number | Integer | Sequential loan number for a customer. |
| principal | Decimal | Original disbursed loan amount in INR. |
| tenure_months | Integer | Loan repayment duration in months. |
| interest_rate_apr | Decimal | Annual interest rate percentage used by the synthetic loan generator. |
| processing_fee | Decimal | Processing fee associated with the loan in INR. |
| disbursed_date | Date | Date on which the loan amount was disbursed. |
| enquiries_30d_post_disbursal | Integer | Number of credit enquiries within 30 days after loan disbursal. |
| status | String | Loan status as of the snapshot date (Active or Closed). |
| closed_date | Date | Date on which all scheduled loan repayments were completed. |
| is_repeat | Integer (0 or 1) | Indicates whether the customer is a repeat borrower (0 = New, 1 = Repeat). |

### Loan Products

| Product | Tenure | Principal Range | Annual Interest Rate |
|---|---|---|---|
| Short Term Loan | 1, 2 or 3 months | INR 3,000–30,000 | 30%–48% |
| Personal Loan | 6, 9 or 12 months | INR 20,000–200,000 | 22%–36% |

### Credit Band Classification

| Credit Band | Effective Bureau Score | Relative Risk |
|---|---|---|
| A | 760–900 | Very Low |
| B | 720–759 | Low |
| C | 680–719 | Moderate |
| D | 640–679 | High |
| E | 300–639 | Very High |

The synthetic generator uses an effective bureau score of 660 for new-to-credit customers when assigning credit bands. Their original bureau score remains missing.

### Expected Missing Values

- `closed_date`: Missing for active loans.

### Data Leakage Warning

The `enquiries_30d_post_disbursal`, `status` and `closed_date` columns contain information available after loan disbursal. They can be used for portfolio monitoring but must not be used as inputs to an original loan approval decision.

## 4. Installments Table

- **File:** `installments.csv`
- **Total Records:** 34,656
- **Primary Key:** `installment_id`
- **Foreign Key:** `loan_id`
- **Granularity:** One row represents one scheduled loan installment (EMI).
- **Description:** Stores repayment schedules, due dates, payment dates, principal, interest and penalty information.

| Column | Data Type | Description |
|---|---|---|
| installment_id | Integer | Unique identification number for each installment. |
| loan_id | Integer | Identification number of the associated loan. |
| installment_no | Integer | Sequential installment number within a loan. |
| due_date | Date | Scheduled repayment date of the installment. |
| principal_due | Decimal | Principal amount scheduled for repayment in INR. |
| interest_due | Decimal | Interest amount scheduled for repayment in INR. |
| paid_date | Date | Actual date on which the installment was paid. |
| principal_paid | Decimal | Principal amount repaid by the borrower in INR. |
| interest_paid | Decimal | Interest amount repaid by the borrower in INR. |
| penalty_levied | Decimal | Penalty charged for delayed repayment in INR. |
| penalty_paid | Decimal | Penalty amount collected from the borrower in INR. |

### Expected Missing Values

- `paid_date`: Missing when an installment has not been paid as of the snapshot date.
- Missing payment dates may represent overdue installments or installments that are not yet due.

### Important Notes

- EMI amount is calculated as principal due plus interest due.
- Days Past Due (DPD) is calculated using the due date, payment date and selected as-of date.
- Future installments must be excluded from overdue installment analysis.
- Partial payments are not supported in this synthetic dataset.
- Unpaid installments have zero principal paid and zero interest paid.

## 5. Table Relationships

### Primary Keys

A primary key uniquely identifies each record in a table.

| Table | Primary Key |
|---|---|
| customers | customer_id |
| applications | application_id |
| loans | loan_id |
| installments | installment_id |

### Foreign Keys

A foreign key establishes a relationship between two tables.

| Table | Foreign Key | Referenced Table | Referenced Column |
|---|---|---|---|
| applications | customer_id | customers | customer_id |
| applications | loan_id | loans | loan_id |
| loans | customer_id | customers | customer_id |
| loans | application_id | applications | application_id |
| installments | loan_id | loans | loan_id |

### Relationship Types

| Parent Table | Related Table | Relationship | Description |
|---|---|---|---|
| customers | applications | One-to-Many | A customer can submit multiple loan applications. |
| customers | loans | One-to-Many | A customer can receive multiple loans. |
| applications | loans | One-to-Zero-or-One | An application can result in at most one disbursed loan. |
| loans | installments | One-to-Many | A loan can contain multiple scheduled installments. |

### Entity Relationship Diagram

```mermaid
erDiagram
    CUSTOMERS ||--o{ APPLICATIONS : submits
    CUSTOMERS ||--o{ LOANS : receives
    APPLICATIONS ||--o| LOANS : generates
    LOANS ||--|{ INSTALLMENTS : contains
```

### Database Implementation Note

The applications and loans tables contain references to each other. To avoid circular foreign key dependency issues during MySQL table creation and data loading, the reverse loan_id foreign key in the applications table can be added after both tables have been created and populated.

## 6. Data Limitations

- The dataset is entirely synthetic and generated using Python, NumPy and Pandas.
- It does not contain real customer information or data from an actual financial institution.
- Bureau scores remain static for each customer throughout the dataset.
- Partial loan repayments are not supported.
- Loan restructuring and foreclosure are not included.
- Actual loan write-offs are not included.
- Interest and penalty calculations follow simplified rules.
- Macroeconomic factors such as inflation, unemployment and economic conditions are not considered.
- Payment information is limited to the snapshot date of 30 November 2026.
- Loan approval and repayment behaviour are based on predefined synthetic risk rules.
- Profitability calculations do not include all operating expenses, funding costs or accounting provisions.
- Principal loss estimated using the 90+ DPD threshold is an analytical proxy, not an actual recorded write-off.
- The dataset is intended for educational and portfolio development purposes.
- Findings from this project should not be generalized to real-world lending institutions without further validation.

# Data Dictionary

## Dataset Overview

- **Project:** Digital Lending Portfolio Risk & Collections Analytics
- **Data Source:** Synthetic data generated using Python
- **Random Seed:** 42
- **Snapshot Date:** 2026-11-30
- **Total Tables:** 4
- **Total Records:** 79,661
- **Currency:** Indian Rupee (INR)

All datasets are synthetic and do not contain real customer information.

| Table | Records | Columns |
|---|---:|---:|
| Customers | 12,000 | 12 |
| Applications | 23,174 | 8 |
| Loans | 9,831 | 15 |
| Installments | 34,656 | 11 |

## 1. Customers Table

- **File:** `customers.csv`
- **Total Records:** 12,000
- **Primary Key:** `customer_id`
- **Foreign Key:** None
- **Granularity:** One row represents one customer.
- **Description:** Stores customer demographics, employment, income and credit history information.

| Column | Data Type | Description |
|---|---|---|
| customer_id | Integer | Unique customer identification number. |
| age | Integer | Age of the customer in years. |
| gender | String | Gender of the customer (M or F). |
| state | String | Indian state where the customer resides. |
| city_tier | String | City classification (Tier 1, Tier 2 or Tier 3). |
| employment_type | String | Employment category (Salaried, Self-employed or Other). |
| monthly_income | Decimal | Monthly income of the customer in INR. |
| bureau_score | Integer | Customer's credit score ranging from 300 to 900. |
| enquiries_6m | Integer | Number of credit enquiries in the last six months. |
| active_tradelines | Integer | Number of active credit accounts. |
| credit_utilisation_pct | Decimal | Percentage of available revolving credit used by the customer. |
| source_channel | String | Customer acquisition channel (Organic, Partner, Paid Marketing or Referral). |

### Expected Missing Values

- `bureau_score`: Missing for new-to-credit (NTC) customers.
- `credit_utilisation_pct`: Missing for new-to-credit customers.

## 2. Applications Table

- **File:** `applications.csv`
- **Total Records:** 23,174
- **Primary Key:** `application_id`
- **Foreign Keys:** `customer_id`, `loan_id`
- **Granularity:** One row represents one loan application.
- **Description:** Stores loan applications, approval decisions, requested amounts and rejection reasons.

| Column | Data Type | Description |
|---|---|---|
| application_id | Integer | Unique identification number for each loan application. |
| customer_id | Integer | Identification number of the customer who submitted the application. |
| application_date | Date | Date on which the loan application was submitted. |
| decision | String | Application decision (Approved or Rejected). |
| reject_reason | String | Reason for rejecting the loan application. |
| bureau_score | Integer | Credit score associated with the customer at the application stage in the synthetic dataset. |
| requested_amount | Decimal | Loan amount requested by the customer in INR. |
| loan_id | Integer | Identification number of the loan created from the application, if disbursed. |

### Rejection Reasons

- KYC failure
- Low bureau score
- Low income
- High enquiries
- Policy / other

### Expected Missing Values

- `reject_reason`: Missing for approved applications.
- `bureau_score`: Missing for new-to-credit customers.
- `loan_id`: Missing for rejected applications or approved applications not yet disbursed by the snapshot date.

## 3. Loans Table

- **File:** `loans.csv`
- **Total Records:** 9,831
- **Primary Key:** `loan_id`
- **Foreign Keys:** `customer_id`, `application_id`
- **Granularity:** One row represents one disbursed loan.
- **Description:** Stores disbursed loan details, credit bands, loan amounts, interest rates, tenure and repayment status.

| Column | Data Type | Description |
|---|---|---|
| loan_id | Integer | Unique identification number for each disbursed loan. |
| customer_id | Integer | Identification number of the borrower. |
| application_id | Integer | Identification number of the associated loan application. |
| product | String | Type of loan product (Personal Loan or Short Term Loan). |
| credit_band | String | Credit risk category assigned to the borrower (A, B, C, D or E). |
| loan_number | Integer | Sequential loan number for a customer. |
| principal | Decimal | Original disbursed loan amount in INR. |
| tenure_months | Integer | Loan repayment duration in months. |
| interest_rate_apr | Decimal | Annual interest rate percentage used by the synthetic loan generator. |
| processing_fee | Decimal | Processing fee associated with the loan in INR. |
| disbursed_date | Date | Date on which the loan amount was disbursed. |
| enquiries_30d_post_disbursal | Integer | Number of credit enquiries within 30 days after loan disbursal. |
| status | String | Loan status as of the snapshot date (Active or Closed). |
| closed_date | Date | Date on which all scheduled loan repayments were completed. |
| is_repeat | Integer (0 or 1) | Indicates whether the customer is a repeat borrower (0 = New, 1 = Repeat). |

### Loan Products

| Product | Tenure | Principal Range | Annual Interest Rate |
|---|---|---|---|
| Short Term Loan | 1, 2 or 3 months | INR 3,000–30,000 | 30%–48% |
| Personal Loan | 6, 9 or 12 months | INR 20,000–200,000 | 22%–36% |

### Credit Band Classification

| Credit Band | Effective Bureau Score | Relative Risk |
|---|---|---|
| A | 760–900 | Very Low |
| B | 720–759 | Low |
| C | 680–719 | Moderate |
| D | 640–679 | High |
| E | 300–639 | Very High |

The synthetic generator uses an effective bureau score of 660 for new-to-credit customers when assigning credit bands. Their original bureau score remains missing.

### Expected Missing Values

- `closed_date`: Missing for active loans.

### Data Leakage Warning

The `enquiries_30d_post_disbursal`, `status` and `closed_date` columns contain information available after loan disbursal. They can be used for portfolio monitoring but must not be used as inputs to an original loan approval decision.

## 4. Installments Table

- **File:** `installments.csv`
- **Total Records:** 34,656
- **Primary Key:** `installment_id`
- **Foreign Key:** `loan_id`
- **Granularity:** One row represents one scheduled loan installment (EMI).
- **Description:** Stores repayment schedules, due dates, payment dates, principal, interest and penalty information.

| Column | Data Type | Description |
|---|---|---|
| installment_id | Integer | Unique identification number for each installment. |
| loan_id | Integer | Identification number of the associated loan. |
| installment_no | Integer | Sequential installment number within a loan. |
| due_date | Date | Scheduled repayment date of the installment. |
| principal_due | Decimal | Principal amount scheduled for repayment in INR. |
| interest_due | Decimal | Interest amount scheduled for repayment in INR. |
| paid_date | Date | Actual date on which the installment was paid. |
| principal_paid | Decimal | Principal amount repaid by the borrower in INR. |
| interest_paid | Decimal | Interest amount repaid by the borrower in INR. |
| penalty_levied | Decimal | Penalty charged for delayed repayment in INR. |
| penalty_paid | Decimal | Penalty amount collected from the borrower in INR. |

### Expected Missing Values

- `paid_date`: Missing when an installment has not been paid as of the snapshot date.
- Missing payment dates may represent overdue installments or installments that are not yet due.

### Important Notes

- EMI amount is calculated as principal due plus interest due.
- Days Past Due (DPD) is calculated using the due date, payment date and selected as-of date.
- Future installments must be excluded from overdue installment analysis.
- Partial payments are not supported in this synthetic dataset.
- Unpaid installments have zero principal paid and zero interest paid.

## 5. Table Relationships

### Primary Keys

A primary key uniquely identifies each record in a table.

| Table | Primary Key |
|---|---|
| customers | customer_id |
| applications | application_id |
| loans | loan_id |
| installments | installment_id |

### Foreign Keys

A foreign key establishes a relationship between two tables.

| Table | Foreign Key | Referenced Table | Referenced Column |
|---|---|---|---|
| applications | customer_id | customers | customer_id |
| applications | loan_id | loans | loan_id |
| loans | customer_id | customers | customer_id |
| loans | application_id | applications | application_id |
| installments | loan_id | loans | loan_id |

### Relationship Types

| Parent Table | Related Table | Relationship | Description |
|---|---|---|---|
| customers | applications | One-to-Many | A customer can submit multiple loan applications. |
| customers | loans | One-to-Many | A customer can receive multiple loans. |
| applications | loans | One-to-Zero-or-One | An application can result in at most one disbursed loan. |
| loans | installments | One-to-Many | A loan can contain multiple scheduled installments. |

### Entity Relationship Diagram

```mermaid
erDiagram
    CUSTOMERS ||--o{ APPLICATIONS : submits
    CUSTOMERS ||--o{ LOANS : receives
    APPLICATIONS ||--o| LOANS : generates
    LOANS ||--|{ INSTALLMENTS : contains
```

### Database Implementation Note

The applications and loans tables contain references to each other. To avoid circular foreign key dependency issues during MySQL table creation and data loading, the reverse loan_id foreign key in the applications table can be added after both tables have been created and populated.

## 6. Data Limitations

- The dataset is entirely synthetic and generated using Python, NumPy and Pandas.
- It does not contain real customer information or data from an actual financial institution.
- Bureau scores remain static for each customer throughout the dataset.
- Partial loan repayments are not supported.
- Loan restructuring and foreclosure are not included.
- Actual loan write-offs are not included.
- Interest and penalty calculations follow simplified rules.
- Macroeconomic factors such as inflation, unemployment and economic conditions are not considered.
- Payment information is limited to the snapshot date of 30 November 2026.
- Loan approval and repayment behaviour are based on predefined synthetic risk rules.
- Profitability calculations do not include all operating expenses, funding costs or accounting provisions.
- Principal loss estimated using the 90+ DPD threshold is an analytical proxy, not an actual recorded write-off.
- The dataset is intended for educational and portfolio development purposes.
- Findings from this project should not be generalized to real-world lending institutions without further validation.

