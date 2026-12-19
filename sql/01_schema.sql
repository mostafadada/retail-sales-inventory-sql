-- =====================================================================
-- Retail Sales & Inventory Analysis — schema
-- A small convenience-store chain in Cairo: 3 stores, ~120 products.
-- MySQL 8.0
-- =====================================================================

DROP DATABASE IF EXISTS retail_store;
CREATE DATABASE retail_store CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE retail_store;

CREATE TABLE stores (
    store_id      INT PRIMARY KEY,
    store_name    VARCHAR(50)  NOT NULL,
    district      VARCHAR(50)  NOT NULL,
    opened_on     DATE         NOT NULL
);

CREATE TABLE categories (
    category_id   INT PRIMARY KEY,
    category_name VARCHAR(50)  NOT NULL
);

CREATE TABLE suppliers (
    supplier_id     INT PRIMARY KEY,
    supplier_name   VARCHAR(80) NOT NULL,
    promised_lead_days INT      NOT NULL   -- days the supplier promises between order and delivery
);

CREATE TABLE products (
    product_id    INT PRIMARY KEY,
    product_name  VARCHAR(80)   NOT NULL,
    category_id   INT           NOT NULL,
    supplier_id   INT           NOT NULL,
    unit_cost     DECIMAL(10,2) NOT NULL,  -- EGP, what the store pays
    unit_price    DECIMAL(10,2) NOT NULL,  -- EGP, shelf price
    reorder_level INT           NOT NULL,  -- reorder when stock falls to this level
    FOREIGN KEY (category_id) REFERENCES categories(category_id),
    FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id)
);

-- One row per customer receipt
CREATE TABLE sales (
    sale_id       INT PRIMARY KEY,
    store_id      INT       NOT NULL,
    sold_at       DATETIME  NOT NULL,
    payment_type  ENUM('Cash','Card','Wallet') NOT NULL,
    FOREIGN KEY (store_id) REFERENCES stores(store_id),
    INDEX idx_sales_date (sold_at)
);

-- One row per product on a receipt
CREATE TABLE sale_items (
    sale_id       INT           NOT NULL,
    product_id    INT           NOT NULL,
    quantity      INT           NOT NULL,
    unit_price    DECIMAL(10,2) NOT NULL,  -- price actually charged (after any discount)
    PRIMARY KEY (sale_id, product_id),
    FOREIGN KEY (sale_id)    REFERENCES sales(sale_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);

-- Orders placed with suppliers
CREATE TABLE purchase_orders (
    po_id         INT PRIMARY KEY,
    store_id      INT   NOT NULL,
    product_id    INT   NOT NULL,
    supplier_id   INT   NOT NULL,
    ordered_on    DATE  NOT NULL,
    received_on   DATE  NULL,               -- NULL = not delivered yet
    qty_ordered   INT   NOT NULL,
    qty_received  INT   NULL,
    FOREIGN KEY (store_id)    REFERENCES stores(store_id),
    FOREIGN KEY (product_id)  REFERENCES products(product_id),
    FOREIGN KEY (supplier_id) REFERENCES suppliers(supplier_id)
);

-- Stock on hand per store and product at the end of the data period (2026-11-30)
CREATE TABLE inventory (
    store_id      INT NOT NULL,
    product_id    INT NOT NULL,
    qty_on_hand   INT NOT NULL,
    PRIMARY KEY (store_id, product_id),
    FOREIGN KEY (store_id)   REFERENCES stores(store_id),
    FOREIGN KEY (product_id) REFERENCES products(product_id)
);
