CREATE EXTENSION IF NOT EXISTS "uuid-ossp";

-- Enums
CREATE TYPE user_role_enum AS ENUM ('Owner', 'Accountant', 'Site_Engineer');
CREATE TYPE project_type_enum AS ENUM ('Residential', 'Industrial', 'Farm', 'Hotel', 'Mall', 'Custom');
CREATE TYPE phase_status_enum AS ENUM ('Not_Started', 'In_Progress', 'On_Hold', 'Completed');
CREATE TYPE event_type_enum AS ENUM (
  'مصروف', 'شراء أصل', 'إيراد', 'دفعة مورد', 'راتب / أجر',
  'إيجار', 'صيانة', 'مرتجع', 'سلفة', 'شحن عهدة موقع',
  'صرف من العهدة', 'مخصص'
);
CREATE TYPE payment_method_enum AS ENUM (
  'كاش / نقدي', 'تحويل بنكي', 'من العهدة النقدية', 'شيك', 'بطاقة ائتمان'
);
CREATE TYPE event_status_enum AS ENUM ('Pending', 'Approved', 'Rejected');
CREATE TYPE project_status_enum AS ENUM ('Planning', 'In_Progress', 'On_Hold', 'Completed');

-- 1. Companies (Multi-Tenant)
CREATE TABLE companies (
  company_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  company_name VARCHAR(255) NOT NULL,
  logo VARCHAR(512),
  address TEXT,
  phone VARCHAR(50),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 2. Profiles (linked to Supabase auth.users)
CREATE TABLE profiles (
  user_id UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  company_id UUID NOT NULL REFERENCES companies(company_id) ON DELETE CASCADE,
  name VARCHAR(255) NOT NULL,
  email VARCHAR(255) NOT NULL UNIQUE,
  role user_role_enum NOT NULL DEFAULT 'Site_Engineer',
  status VARCHAR(50) NOT NULL DEFAULT 'Active',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 3. Projects
CREATE TABLE projects (
  project_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  company_id UUID NOT NULL REFERENCES companies(company_id) ON DELETE CASCADE,
  project_name VARCHAR(255) NOT NULL,
  project_type project_type_enum NOT NULL DEFAULT 'Custom',
  location TEXT,
  budget DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  currency VARCHAR(10) NOT NULL DEFAULT 'EGP',
  status project_status_enum NOT NULL DEFAULT 'Planning',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 4. Project Templates
CREATE TABLE project_templates (
  template_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_type project_type_enum NOT NULL UNIQUE,
  default_phases JSONB NOT NULL
);

-- 5. Phases (Cost Centers)
CREATE TABLE phases (
  phase_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID NOT NULL REFERENCES projects(project_id) ON DELETE CASCADE,
  phase_name VARCHAR(255) NOT NULL,
  phase_order INT NOT NULL DEFAULT 1,
  status phase_status_enum NOT NULL DEFAULT 'Not_Started',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 6. Categories (Dynamic per project)
CREATE TABLE categories (
  category_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID NOT NULL REFERENCES projects(project_id) ON DELETE CASCADE,
  category_name VARCHAR(255) NOT NULL,
  icon VARCHAR(100) NOT NULL DEFAULT 'box',
  color VARCHAR(20) NOT NULL DEFAULT '#1A1A1A',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 7. Suppliers
CREATE TABLE suppliers (
  supplier_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  company_id UUID NOT NULL REFERENCES companies(company_id) ON DELETE CASCADE,
  supplier_name VARCHAR(255) NOT NULL,
  phone VARCHAR(50),
  email VARCHAR(255),
  tax_number VARCHAR(100),
  notes TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 8. Wallets (Petty Cash / عهدة)
CREATE TABLE wallets (
  wallet_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID NOT NULL UNIQUE REFERENCES profiles(user_id) ON DELETE CASCADE,
  company_id UUID NOT NULL REFERENCES companies(company_id) ON DELETE CASCADE,
  current_balance DECIMAL(15,2) NOT NULL DEFAULT 0.00 CHECK (current_balance >= 0),
  total_received DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  total_spent DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  last_activity TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 9. Budgets
CREATE TABLE budgets (
  budget_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID NOT NULL REFERENCES projects(project_id) ON DELETE CASCADE,
  phase_id UUID NOT NULL REFERENCES phases(phase_id) ON DELETE CASCADE,
  category_id UUID NOT NULL REFERENCES categories(category_id) ON DELETE CASCADE,
  planned_amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  actual_amount DECIMAL(15,2) NOT NULL DEFAULT 0.00,
  variance DECIMAL(15,2) GENERATED ALWAYS AS (planned_amount - actual_amount) STORED,
  CONSTRAINT unique_budget_node UNIQUE (project_id, phase_id, category_id)
);

-- 10. Documents Center
CREATE TABLE documents (
  document_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID NOT NULL REFERENCES projects(project_id) ON DELETE CASCADE,
  document_type VARCHAR(100) NOT NULL,
  document_name VARCHAR(255) NOT NULL,
  expiry_date DATE,
  attachment_url VARCHAR(512) NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 11. Financial Events (Core Ledger)
CREATE TABLE financial_events (
  event_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  project_id UUID NOT NULL REFERENCES projects(project_id) ON DELETE CASCADE,
  phase_id UUID NOT NULL REFERENCES phases(phase_id) ON DELETE CASCADE,
  category_id UUID NOT NULL REFERENCES categories(category_id) ON DELETE CASCADE,
  supplier_id UUID REFERENCES suppliers(supplier_id) ON DELETE SET NULL,
  wallet_id UUID REFERENCES wallets(wallet_id) ON DELETE SET NULL,
  user_id UUID NOT NULL REFERENCES profiles(user_id) ON DELETE RESTRICT,
  event_type event_type_enum NOT NULL,
  amount DECIMAL(15,2) NOT NULL CHECK (amount > 0),
  payment_method payment_method_enum NOT NULL,
  description TEXT,
  attachment_url VARCHAR(512),
  status event_status_enum NOT NULL DEFAULT 'Pending',
  created_at TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- 12. Transaction Meta (Dynamic Fields Engine)
CREATE TABLE transaction_meta (
  meta_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  event_id UUID NOT NULL REFERENCES financial_events(event_id) ON DELETE CASCADE,
  meta_key VARCHAR(255) NOT NULL,
  meta_value TEXT NOT NULL,
  CONSTRAINT unique_meta_node UNIQUE (event_id, meta_key)
);

-- 13. Audit Logs
CREATE TABLE audit_logs (
  audit_id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  user_id UUID REFERENCES profiles(user_id) ON DELETE SET NULL,
  entity_type VARCHAR(100) NOT NULL,
  entity_id UUID NOT NULL,
  action VARCHAR(100) NOT NULL,
  old_value JSONB,
  new_value JSONB,
  timestamp TIMESTAMP WITH TIME ZONE DEFAULT CURRENT_TIMESTAMP
);

-- Performance Indexes
CREATE INDEX idx_events_project ON financial_events(project_id, phase_id, category_id);
CREATE INDEX idx_events_status ON financial_events(event_type, status);
CREATE INDEX idx_meta_lookup ON transaction_meta(event_id, meta_key);
CREATE INDEX idx_audit ON audit_logs(entity_type, entity_id);
CREATE INDEX idx_docs_expiry ON documents(expiry_date);

-- Seed a default company
INSERT INTO companies (company_id, company_name) VALUES
('00000000-0000-0000-0000-000000000000', 'Default Company');

-- Seed project templates
INSERT INTO project_templates (project_type, default_phases) VALUES
('Residential', '[
  {"name": "التراخيص والأوراق الرسمية", "order": 1},
  {"name": "الحفر والإحلال", "order": 2},
  {"name": "الأساسات والخرسانة", "order": 3},
  {"name": "الهيكل الإنشائي", "order": 4},
  {"name": "أعمال الطوب والمباني", "order": 5},
  {"name": "الكهرباء", "order": 6},
  {"name": "السباكة", "order": 7},
  {"name": "التشطيبات", "order": 8},
  {"name": "اللاندسكيب", "order": 9}
]'),
('Industrial', '[
  {"name": "التراخيص الصناعية", "order": 1},
  {"name": "الدراسة البيئية", "order": 2},
  {"name": "الإنشاءات والمباني", "order": 3},
  {"name": "استيراد الماكينات", "order": 4},
  {"name": "الجمارك والنقل", "order": 5},
  {"name": "تركيب خطوط الإنتاج", "order": 6},
  {"name": "التشغيل التجريبي", "order": 7},
  {"name": "شهادات الجودة", "order": 8},
  {"name": "تدريب العمالة", "order": 9}
]'),
('Farm', '[
  {"name": "تجهيز التربة", "order": 1},
  {"name": "شبكات الري", "order": 2},
  {"name": "البنية التحتية", "order": 3},
  {"name": "المعدات الزراعية", "order": 4},
  {"name": "التشغيل والإنتاج", "order": 5}
]'),
('Hotel', '[
  {"name": "التراخيص", "order": 1},
  {"name": "الإنشاءات", "order": 2},
  {"name": "التأثيث والفرش", "order": 3},
  {"name": "التجهيزات", "order": 4},
  {"name": "التشغيل التجريبي", "order": 5}
]'),
('Mall', '[
  {"name": "التراخيص", "order": 1},
  {"name": "الإنشاءات", "order": 2},
  {"name": "المرافق والخدمات", "order": 3},
  {"name": "تجهيز المحلات", "order": 4},
  {"name": "الافتتاح والتشغيل", "order": 5}
]'),
('Custom', '[]');-- Auto-create profile on signup
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO public.profiles (user_id, company_id, name, email, role, status)
  VALUES (
    NEW.id,
    (coalesce(NEW.raw_user_meta_data->>'company_id', '00000000-0000-0000-0000-000000000000'))::uuid,
    coalesce(NEW.raw_user_meta_data->>'name', 'مستخدم جديد'),
    NEW.email,
    'Site_Engineer',
    'Active'
  );
  RETURN NEW;
END;
$$ LANGUAGE plpgsql SECURITY DEFINER;

DROP TRIGGER IF EXISTS on_auth_user_created ON auth.users;
CREATE TRIGGER on_auth_user_created
  AFTER INSERT ON auth.users
  FOR EACH ROW EXECUTE FUNCTION public.handle_new_user();

-- Auto-update wallet on financial events
CREATE OR REPLACE FUNCTION process_wallet_update()
RETURNS TRIGGER AS $$
BEGIN
  IF NEW.status = 'Approved' AND NEW.payment_method = 'من العهدة النقدية' AND NEW.wallet_id IS NOT NULL THEN
    UPDATE wallets
    SET current_balance = current_balance - NEW.amount,
        total_spent = total_spent + NEW.amount,
        last_activity = CURRENT_TIMESTAMP
    WHERE wallet_id = NEW.wallet_id;
  END IF;

  IF NEW.event_type = 'شحن عهدة موقع' AND NEW.wallet_id IS NOT NULL THEN
    UPDATE wallets
    SET current_balance = current_balance + NEW.amount,
        total_received = total_received + NEW.amount,
        last_activity = CURRENT_TIMESTAMP
    WHERE wallet_id = NEW.wallet_id;
  END IF;

  IF NEW.status = 'Approved' THEN
    INSERT INTO budgets (project_id, phase_id, category_id, planned_amount, actual_amount)
    VALUES (NEW.project_id, NEW.phase_id, NEW.category_id, 0.00, NEW.amount)
    ON CONFLICT (project_id, phase_id, category_id)
    DO UPDATE SET actual_amount = budgets.actual_amount + NEW.amount;
  END IF;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_wallet_and_budget ON financial_events;
CREATE TRIGGER trigger_wallet_and_budget
AFTER INSERT OR UPDATE ON financial_events
FOR EACH ROW EXECUTE FUNCTION process_wallet_update();
-- Enable RLS on all tables
ALTER TABLE companies ENABLE ROW LEVEL SECURITY;
ALTER TABLE profiles ENABLE ROW LEVEL SECURITY;
ALTER TABLE projects ENABLE ROW LEVEL SECURITY;
ALTER TABLE phases ENABLE ROW LEVEL SECURITY;
ALTER TABLE categories ENABLE ROW LEVEL SECURITY;
ALTER TABLE suppliers ENABLE ROW LEVEL SECURITY;
ALTER TABLE wallets ENABLE ROW LEVEL SECURITY;
ALTER TABLE budgets ENABLE ROW LEVEL SECURITY;
ALTER TABLE documents ENABLE ROW LEVEL SECURITY;
ALTER TABLE financial_events ENABLE ROW LEVEL SECURITY;
ALTER TABLE transaction_meta ENABLE ROW LEVEL SECURITY;
ALTER TABLE audit_logs ENABLE ROW LEVEL SECURITY;

-- Companies: visible to users in same company
CREATE POLICY companies_access ON companies
  FOR ALL USING (
    company_id IN (SELECT company_id FROM profiles WHERE user_id = auth.uid())
  );

-- Profiles: users can view profiles in same company
CREATE POLICY profiles_access ON profiles
  FOR ALL USING (
    company_id IN (SELECT company_id FROM profiles WHERE user_id = auth.uid())
  );

-- Projects: filtered by company_id
CREATE POLICY projects_access ON projects
  FOR ALL USING (
    company_id IN (SELECT company_id FROM profiles WHERE user_id = auth.uid())
  );

-- Phases: via project ownership
CREATE POLICY phases_access ON phases
  FOR ALL USING (
    project_id IN (SELECT project_id FROM projects WHERE company_id IN (SELECT company_id FROM profiles WHERE user_id = auth.uid()))
  );

-- Categories: via project ownership
CREATE POLICY categories_access ON categories
  FOR ALL USING (
    project_id IN (SELECT project_id FROM projects WHERE company_id IN (SELECT company_id FROM profiles WHERE user_id = auth.uid()))
  );

-- Suppliers: by company
CREATE POLICY suppliers_access ON suppliers
  FOR ALL USING (
    company_id IN (SELECT company_id FROM profiles WHERE user_id = auth.uid())
  );

-- Wallets: by company
CREATE POLICY wallets_access ON wallets
  FOR ALL USING (
    company_id IN (SELECT company_id FROM profiles WHERE user_id = auth.uid())
  );

-- Budgets: via project ownership
CREATE POLICY budgets_access ON budgets
  FOR ALL USING (
    project_id IN (SELECT project_id FROM projects WHERE company_id IN (SELECT company_id FROM profiles WHERE user_id = auth.uid()))
  );

-- Documents: via project ownership
CREATE POLICY documents_access ON documents
  FOR ALL USING (
    project_id IN (SELECT project_id FROM projects WHERE company_id IN (SELECT company_id FROM profiles WHERE user_id = auth.uid()))
  );

-- Financial events: via project ownership
CREATE POLICY financial_events_access ON financial_events
  FOR ALL USING (
    project_id IN (SELECT project_id FROM projects WHERE company_id IN (SELECT company_id FROM profiles WHERE user_id = auth.uid()))
  );

-- Transaction meta: via event ownership
CREATE POLICY transaction_meta_access ON transaction_meta
  FOR ALL USING (
    event_id IN (SELECT event_id FROM financial_events WHERE project_id IN (SELECT project_id FROM projects WHERE company_id IN (SELECT company_id FROM profiles WHERE user_id = auth.uid())))
  );
-- Projects: filtered by company_id
DROP POLICY IF EXISTS projects_access ON projects;
CREATE POLICY projects_access ON projects
  FOR ALL USING (
    company_id = get_my_company_id()
  );

-- Phases: via project ownership
DROP POLICY IF EXISTS phases_access ON phases;
CREATE POLICY phases_access ON phases
  FOR ALL USING (
    project_id IN (SELECT project_id FROM projects WHERE company_id = get_my_company_id())
  );

-- Categories: via project ownership
DROP POLICY IF EXISTS categories_access ON categories;
CREATE POLICY categories_access ON categories
  FOR ALL USING (
    project_id IN (SELECT project_id FROM projects WHERE company_id = get_my_company_id())
  );

-- Suppliers: by company
DROP POLICY IF EXISTS suppliers_access ON suppliers;
CREATE POLICY suppliers_access ON suppliers
  FOR ALL USING (
    company_id = get_my_company_id()
  );

-- Wallets: by company
DROP POLICY IF EXISTS wallets_access ON wallets;
CREATE POLICY wallets_access ON wallets
  FOR ALL USING (
    company_id = get_my_company_id()
  );

-- Budgets: via project ownership
DROP POLICY IF EXISTS budgets_access ON budgets;
CREATE POLICY budgets_access ON budgets
  FOR ALL USING (
    project_id IN (SELECT project_id FROM projects WHERE company_id = get_my_company_id())
  );

-- Documents: via project ownership
DROP POLICY IF EXISTS documents_access ON documents;
CREATE POLICY documents_access ON documents
  FOR ALL USING (
    project_id IN (SELECT project_id FROM projects WHERE company_id = get_my_company_id())
  );

-- Financial events: via project ownership
DROP POLICY IF EXISTS financial_events_access ON financial_events;
CREATE POLICY financial_events_access ON financial_events
  FOR ALL USING (
    project_id IN (SELECT project_id FROM projects WHERE company_id = get_my_company_id())
  );

-- Transaction meta: via event ownership
DROP POLICY IF EXISTS transaction_meta_access ON transaction_meta;
CREATE POLICY transaction_meta_access ON transaction_meta
  FOR ALL USING (
    event_id IN (SELECT event_id FROM financial_events WHERE project_id IN (SELECT project_id FROM projects WHERE company_id = get_my_company_id()))
  );

DROP POLICY IF EXISTS audit_logs_access ON audit_logs;
CREATE POLICY audit_logs_access ON audit_logs
  FOR ALL USING (
    user_id IN (SELECT user_id FROM profiles WHERE company_id = get_my_company_id())
  );
