/// مخطط SQLite للإصدار الأول. لا تعدّل أسماء الجداول دون ترحيل قاعدة البيانات.
const List<String> databaseSchemaV1 = [
  r'''PRAGMA foreign_keys = ON;''',
  r'''CREATE TABLE IF NOT EXISTS stores (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  merchant_name TEXT NOT NULL,
  store_name TEXT NOT NULL,
  phone TEXT,
  business_type TEXT,
  governorate TEXT,
  district TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT
);''',
  r'''CREATE TABLE IF NOT EXISTS categories (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  category_type TEXT NOT NULL DEFAULT 'product'
    CHECK (category_type IN ('product','expense')),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE(name, category_type)
);''',
  r'''CREATE TABLE IF NOT EXISTS contacts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  phone TEXT,
  address TEXT,
  notes TEXT,
  is_customer INTEGER NOT NULL DEFAULT 0 CHECK (is_customer IN (0,1)),
  is_supplier INTEGER NOT NULL DEFAULT 0 CHECK (is_supplier IN (0,1)),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT,
  CHECK (is_customer = 1 OR is_supplier = 1)
);''',
  r'''CREATE TABLE IF NOT EXISTS products (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  category_id INTEGER REFERENCES categories(id) ON UPDATE CASCADE ON DELETE SET NULL,
  purchase_price_yer INTEGER NOT NULL DEFAULT 0 CHECK (purchase_price_yer >= 0),
  sale_price_yer INTEGER NOT NULL DEFAULT 0 CHECK (sale_price_yer >= 0),
  current_stock REAL NOT NULL DEFAULT 0,
  minimum_stock REAL NOT NULL DEFAULT 0 CHECK (minimum_stock >= 0),
  image_path TEXT,
  product_status TEXT NOT NULL DEFAULT 'active'
    CHECK (product_status IN ('temporary','active','archived')),
  notes TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT
);''',
  r'''CREATE TABLE IF NOT EXISTS wallets (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL UNIQUE,
  wallet_type TEXT,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  notes TEXT
);''',
  r'''CREATE TABLE IF NOT EXISTS sales (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  invoice_number TEXT NOT NULL UNIQUE,
  customer_id INTEGER REFERENCES contacts(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  invoice_date TEXT NOT NULL,
  subtotal_yer INTEGER NOT NULL DEFAULT 0 CHECK (subtotal_yer >= 0),
  discount_yer INTEGER NOT NULL DEFAULT 0 CHECK (discount_yer >= 0),
  total_yer INTEGER NOT NULL CHECK (total_yer >= 0),
  notes TEXT,
  status TEXT NOT NULL DEFAULT 'posted'
    CHECK (status IN ('draft','posted','cancelled')),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CHECK (discount_yer <= subtotal_yer)
);''',
  r'''CREATE TABLE IF NOT EXISTS sale_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  sale_id INTEGER NOT NULL REFERENCES sales(id) ON DELETE CASCADE,
  product_id INTEGER REFERENCES products(id) ON UPDATE CASCADE ON DELETE SET NULL,
  product_name_snapshot TEXT NOT NULL,
  quantity REAL NOT NULL CHECK (quantity > 0),
  unit_price_yer INTEGER NOT NULL CHECK (unit_price_yer >= 0),
  line_total_yer INTEGER NOT NULL CHECK (line_total_yer >= 0)
);''',
  r'''CREATE TABLE IF NOT EXISTS purchases (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  invoice_number TEXT NOT NULL UNIQUE,
  supplier_id INTEGER REFERENCES contacts(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  invoice_date TEXT NOT NULL,
  subtotal_yer INTEGER NOT NULL DEFAULT 0 CHECK (subtotal_yer >= 0),
  discount_yer INTEGER NOT NULL DEFAULT 0 CHECK (discount_yer >= 0),
  total_yer INTEGER NOT NULL CHECK (total_yer >= 0),
  notes TEXT,
  status TEXT NOT NULL DEFAULT 'posted'
    CHECK (status IN ('draft','posted','cancelled')),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CHECK (discount_yer <= subtotal_yer)
);''',
  r'''CREATE TABLE IF NOT EXISTS purchase_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  purchase_id INTEGER NOT NULL REFERENCES purchases(id) ON DELETE CASCADE,
  product_id INTEGER REFERENCES products(id) ON UPDATE CASCADE ON DELETE SET NULL,
  product_name_snapshot TEXT NOT NULL,
  quantity REAL NOT NULL CHECK (quantity > 0),
  unit_cost_yer INTEGER NOT NULL CHECK (unit_cost_yer >= 0),
  line_total_yer INTEGER NOT NULL CHECK (line_total_yer >= 0)
);''',
  r'''CREATE TABLE IF NOT EXISTS payments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  contact_id INTEGER REFERENCES contacts(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  payment_direction TEXT NOT NULL CHECK (payment_direction IN ('in','out')),
  payment_date TEXT NOT NULL,
  amount_yer INTEGER NOT NULL CHECK (amount_yer > 0),
  wallet_id INTEGER REFERENCES wallets(id) ON UPDATE CASCADE ON DELETE SET NULL,
  method TEXT,
  notes TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);''',
  r'''CREATE TABLE IF NOT EXISTS sale_payment_allocations (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  payment_id INTEGER NOT NULL REFERENCES payments(id) ON DELETE CASCADE,
  sale_id INTEGER NOT NULL REFERENCES sales(id) ON DELETE RESTRICT,
  allocated_yer INTEGER NOT NULL CHECK (allocated_yer > 0),
  UNIQUE(payment_id, sale_id)
);''',
  r'''CREATE TABLE IF NOT EXISTS purchase_payment_allocations (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  payment_id INTEGER NOT NULL REFERENCES payments(id) ON DELETE CASCADE,
  purchase_id INTEGER NOT NULL REFERENCES purchases(id) ON DELETE RESTRICT,
  allocated_yer INTEGER NOT NULL CHECK (allocated_yer > 0),
  UNIQUE(payment_id, purchase_id)
);''',
  r'''CREATE TABLE IF NOT EXISTS stock_movements (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  product_id INTEGER NOT NULL REFERENCES products(id) ON UPDATE CASCADE ON DELETE RESTRICT,
  movement_type TEXT NOT NULL CHECK (movement_type IN
    ('opening','purchase','sale','adjustment_in','adjustment_out','sale_return','purchase_return')),
  quantity_delta REAL NOT NULL CHECK (quantity_delta <> 0),
  movement_date TEXT NOT NULL,
  reference_type TEXT,
  reference_id INTEGER,
  notes TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);''',
  r'''CREATE TABLE IF NOT EXISTS expenses (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  category_id INTEGER REFERENCES categories(id) ON UPDATE CASCADE ON DELETE SET NULL,
  amount_yer INTEGER NOT NULL CHECK (amount_yer > 0),
  expense_date TEXT NOT NULL,
  wallet_id INTEGER REFERENCES wallets(id) ON UPDATE CASCADE ON DELETE SET NULL,
  description TEXT,
  notes TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);''',
  r'''CREATE TABLE IF NOT EXISTS app_settings (
  setting_key TEXT PRIMARY KEY,
  setting_value TEXT,
  updated_at TEXT
);''',
  r'''CREATE INDEX IF NOT EXISTS idx_products_category ON products(category_id);''',
  r'''CREATE INDEX IF NOT EXISTS idx_contacts_name ON contacts(name);''',
  r'''CREATE INDEX IF NOT EXISTS idx_sales_customer_date ON sales(customer_id, invoice_date);''',
  r'''CREATE INDEX IF NOT EXISTS idx_purchases_supplier_date ON purchases(supplier_id, invoice_date);''',
  r'''CREATE INDEX IF NOT EXISTS idx_payments_contact_date ON payments(contact_id, payment_date);''',
  r'''CREATE INDEX IF NOT EXISTS idx_stock_product_date ON stock_movements(product_id, movement_date);''',
  r'''CREATE INDEX IF NOT EXISTS idx_expenses_date ON expenses(expense_date);''',
  r'''CREATE VIEW IF NOT EXISTS v_sales_balances AS
SELECT s.id, s.invoice_number, s.customer_id, s.invoice_date, s.total_yer, s.status,
       COALESCE(SUM(a.allocated_yer), 0) AS paid_yer,
       s.total_yer - COALESCE(SUM(a.allocated_yer), 0) AS remaining_yer
FROM sales s
LEFT JOIN sale_payment_allocations a ON a.sale_id = s.id
WHERE s.status = 'posted'
GROUP BY s.id;''',
  r'''CREATE VIEW IF NOT EXISTS v_purchase_balances AS
SELECT p.id, p.invoice_number, p.supplier_id, p.invoice_date, p.total_yer, p.status,
       COALESCE(SUM(a.allocated_yer), 0) AS paid_yer,
       p.total_yer - COALESCE(SUM(a.allocated_yer), 0) AS remaining_yer
FROM purchases p
LEFT JOIN purchase_payment_allocations a ON a.purchase_id = p.id
WHERE p.status = 'posted'
GROUP BY p.id;''',
  r'''CREATE VIEW IF NOT EXISTS v_customer_account_balances AS
SELECT c.id AS contact_id, c.name,
       COALESCE((SELECT SUM(s.total_yer) FROM sales s WHERE s.customer_id=c.id AND s.status='posted'),0)
       - COALESCE((SELECT SUM(a.allocated_yer)
                   FROM sale_payment_allocations a
                   JOIN sales s ON s.id=a.sale_id
                   WHERE s.customer_id=c.id AND s.status='posted'),0) AS receivable_yer
FROM contacts c WHERE c.is_customer=1;''',
  r'''CREATE VIEW IF NOT EXISTS v_supplier_account_balances AS
SELECT c.id AS contact_id, c.name,
       COALESCE((SELECT SUM(p.total_yer) FROM purchases p WHERE p.supplier_id=c.id AND p.status='posted'),0)
       - COALESCE((SELECT SUM(a.allocated_yer)
                   FROM purchase_payment_allocations a
                   JOIN purchases p ON p.id=a.purchase_id
                   WHERE p.supplier_id=c.id AND p.status='posted'),0) AS payable_yer
FROM contacts c WHERE c.is_supplier=1;''',
  r'''CREATE TRIGGER IF NOT EXISTS trg_sale_allocation_validate
BEFORE INSERT ON sale_payment_allocations
BEGIN
  SELECT CASE WHEN (SELECT payment_direction FROM payments WHERE id=NEW.payment_id) <> 'in'
    THEN RAISE(ABORT, 'دفعة المبيعات يجب أن تكون دفعة واردة') END;
  SELECT CASE WHEN (SELECT contact_id FROM payments WHERE id=NEW.payment_id)
                    IS NOT (SELECT customer_id FROM sales WHERE id=NEW.sale_id)
    THEN RAISE(ABORT, 'الدفعة والعميل في الفاتورة غير متطابقين') END;
  SELECT CASE WHEN
    COALESCE((SELECT SUM(allocated_yer) FROM sale_payment_allocations WHERE payment_id=NEW.payment_id),0)
      + NEW.allocated_yer > (SELECT amount_yer FROM payments WHERE id=NEW.payment_id)
    THEN RAISE(ABORT, 'مجموع تخصيصات الدفعة يتجاوز مبلغها') END;
  SELECT CASE WHEN
    COALESCE((SELECT SUM(allocated_yer) FROM sale_payment_allocations WHERE sale_id=NEW.sale_id),0)
      + NEW.allocated_yer > (SELECT total_yer FROM sales WHERE id=NEW.sale_id)
    THEN RAISE(ABORT, 'مجموع الدفعات يتجاوز قيمة الفاتورة') END;
END;''',
  r'''CREATE TRIGGER IF NOT EXISTS trg_purchase_allocation_validate
BEFORE INSERT ON purchase_payment_allocations
BEGIN
  SELECT CASE WHEN (SELECT payment_direction FROM payments WHERE id=NEW.payment_id) <> 'out'
    THEN RAISE(ABORT, 'دفعة المشتريات يجب أن تكون دفعة صادرة') END;
  SELECT CASE WHEN (SELECT contact_id FROM payments WHERE id=NEW.payment_id)
                    IS NOT (SELECT supplier_id FROM purchases WHERE id=NEW.purchase_id)
    THEN RAISE(ABORT, 'الدفعة والمورد في الفاتورة غير متطابقين') END;
  SELECT CASE WHEN
    COALESCE((SELECT SUM(allocated_yer) FROM purchase_payment_allocations WHERE payment_id=NEW.payment_id),0)
      + NEW.allocated_yer > (SELECT amount_yer FROM payments WHERE id=NEW.payment_id)
    THEN RAISE(ABORT, 'مجموع تخصيصات الدفعة يتجاوز مبلغها') END;
  SELECT CASE WHEN
    COALESCE((SELECT SUM(allocated_yer) FROM purchase_payment_allocations WHERE purchase_id=NEW.purchase_id),0)
      + NEW.allocated_yer > (SELECT total_yer FROM purchases WHERE id=NEW.purchase_id)
    THEN RAISE(ABORT, 'مجموع الدفعات يتجاوز قيمة الفاتورة') END;
END;''',
  r'''CREATE TRIGGER IF NOT EXISTS trg_stock_movement_insert
AFTER INSERT ON stock_movements
BEGIN
  UPDATE products SET current_stock = current_stock + NEW.quantity_delta,
                      updated_at = CURRENT_TIMESTAMP
  WHERE id = NEW.product_id;
END;''',
  r'''CREATE TRIGGER IF NOT EXISTS trg_stock_movement_update
AFTER UPDATE OF product_id, quantity_delta ON stock_movements
BEGIN
  UPDATE products SET current_stock = current_stock - OLD.quantity_delta,
                      updated_at = CURRENT_TIMESTAMP
  WHERE id = OLD.product_id;
  UPDATE products SET current_stock = current_stock + NEW.quantity_delta,
                      updated_at = CURRENT_TIMESTAMP
  WHERE id = NEW.product_id;
END;''',
  r'''CREATE TRIGGER IF NOT EXISTS trg_stock_movement_delete
AFTER DELETE ON stock_movements
BEGIN
  UPDATE products SET current_stock = current_stock - OLD.quantity_delta,
                      updated_at = CURRENT_TIMESTAMP
  WHERE id = OLD.product_id;
END;''',
];
