-- Project: Digital Lending Portfolio Risk & Collections Analytics
-- Task: M1 - Database and Table Creation
-- Database: MySQL
-- Snapshot Date: 2026-11-30

CREATE DATABASE IF NOT EXISTS lending_risk_analytics;

USE lending_risk_analytics;

-- 1. Customers Table

CREATE TABLE IF NOT EXISTS customers (
    customer_id INT PRIMARY KEY,
    age INT NOT NULL,
    gender CHAR(1) NOT NULL,
    state VARCHAR(50) NOT NULL,
    city_tier VARCHAR(20) NOT NULL,
    employment_type VARCHAR(30) NOT NULL,
    monthly_income DECIMAL(12, 2) NOT NULL,
    bureau_score INT NULL,
    enquiries_6m INT NOT NULL,
    active_tradelines INT NOT NULL,
    credit_utilisation_pct DECIMAL(5, 2) NULL,
    source_channel VARCHAR(30) NOT NULL
);

-- 2. Applications Table

CREATE TABLE IF NOT EXISTS applications (
    application_id INT PRIMARY KEY,
    customer_id INT NOT NULL,
    application_date DATE NOT NULL,
    decision VARCHAR(20) NOT NULL,
    reject_reason VARCHAR(100) NULL,
    bureau_score INT NULL,
    requested_amount DECIMAL(12, 2) NOT NULL,
    loan_id INT NULL,

    CONSTRAINT fk_application_customer
        FOREIGN KEY (customer_id)
        REFERENCES customers(customer_id)
);

-- 3. Loans Table

CREATE TABLE IF NOT EXISTS loans (
    loan_id INT PRIMARY KEY,
    customer_id INT NOT NULL,
    application_id INT NOT NULL UNIQUE,
    product VARCHAR(30) NOT NULL,
    credit_band CHAR(1) NOT NULL,
    loan_number INT NOT NULL,
    principal DECIMAL(12, 2) NOT NULL,
    tenure_months INT NOT NULL,
    interest_rate_apr DECIMAL(5, 2) NOT NULL,
    processing_fee DECIMAL(12, 2) NOT NULL,
    disbursed_date DATE NOT NULL,
    enquiries_30d_post_disbursal INT NOT NULL,
    status VARCHAR(20) NOT NULL,
    closed_date DATE NULL,
    is_repeat TINYINT NOT NULL,

    CONSTRAINT fk_loan_customer
        FOREIGN KEY (customer_id)
        REFERENCES customers(customer_id),

    CONSTRAINT fk_loan_application
        FOREIGN KEY (application_id)
        REFERENCES applications(application_id)
);

-- 4. Installments Table

CREATE TABLE IF NOT EXISTS installments (
    installment_id INT PRIMARY KEY,
    loan_id INT NOT NULL,
    installment_no INT NOT NULL,
    due_date DATE NOT NULL,
    principal_due DECIMAL(12, 2) NOT NULL,
    interest_due DECIMAL(12, 2) NOT NULL,
    paid_date DATE NULL,
    principal_paid DECIMAL(12, 2) NOT NULL,
    interest_paid DECIMAL(12, 2) NOT NULL,
    penalty_levied DECIMAL(12, 2) NOT NULL,
    penalty_paid DECIMAL(12, 2) NOT NULL,

    CONSTRAINT fk_installment_loan
        FOREIGN KEY (loan_id)
        REFERENCES loans(loan_id),

    CONSTRAINT uq_loan_installment
        UNIQUE (loan_id, installment_no)
);

