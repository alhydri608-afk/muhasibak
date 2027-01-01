/// ترحيل قاعدة البيانات من الإصدار 1 إلى 2 لدعم الأصناف المؤقتة.
/// القيم الافتراضية 1 تحافظ على تفسير بيانات الأصناف القديمة كما كانت.
const List<String> databaseMigrationV2 = [
  'ALTER TABLE products ADD COLUMN stock_quantity_provided INTEGER NOT NULL DEFAULT 1 CHECK (stock_quantity_provided IN (0,1))',
  'ALTER TABLE products ADD COLUMN cost_price_provided INTEGER NOT NULL DEFAULT 1 CHECK (cost_price_provided IN (0,1))',
  'ALTER TABLE products ADD COLUMN minimum_stock_provided INTEGER NOT NULL DEFAULT 1 CHECK (minimum_stock_provided IN (0,1))',
  'ALTER TABLE products ADD COLUMN initial_sold_quantity REAL NOT NULL DEFAULT 0 CHECK (initial_sold_quantity >= 0)',
];
