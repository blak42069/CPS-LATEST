import 'package:http/http.dart' as http;
import 'dart:convert';

/// Database setup for advanced features
/// Creates tables for: document templates, price history, system logs,
/// notification templates, custom roles, and report schedules
class AdvancedFeaturesDatabaseSetup {
  /// Verify if advanced feature tables exist
  static Future<bool> verifyAdvancedFeatureTables({
    required String supabaseUrl,
    required String supabaseAnonKey,
  }) async {
    try {
      final response = await http.get(
        Uri.parse('$supabaseUrl/rest/v1/document_templates?limit=1'),
        headers: {
          'apikey': supabaseAnonKey,
          'Authorization': 'Bearer $supabaseAnonKey',
        },
      );
      return response.statusCode == 200;
    } catch (e) {
      return false;
    }
  }

  /// Setup all advanced feature tables
  static Future<void> setupAdvancedFeatureTables({
    required String supabaseUrl,
    required String supabaseServiceRoleKey,
    required String supabaseAnonKey,
  }) async {
    // SQL for creating all tables
    final sql = '''
-- ============================================
-- DOCUMENT TEMPLATES TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS document_templates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  description TEXT,
  template_type TEXT NOT NULL CHECK (template_type IN ('quote', 'invoice')),
  is_system_template BOOLEAN DEFAULT FALSE,
  is_active BOOLEAN DEFAULT TRUE,
  header_html TEXT,
  footer_html TEXT,
  terms_and_conditions TEXT,
  notes_section TEXT,
  styling JSONB,
  logo_position TEXT CHECK (logo_position IN ('left', 'center', 'right')),
  show_company_details BOOLEAN DEFAULT TRUE,
  show_client_details BOOLEAN DEFAULT TRUE,
  show_item_images BOOLEAN DEFAULT FALSE,
  show_item_codes BOOLEAN DEFAULT TRUE,
  created_by UUID NOT NULL REFERENCES users(id),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_document_templates_type ON document_templates(template_type);
CREATE INDEX IF NOT EXISTS idx_document_templates_active ON document_templates(is_active);
CREATE INDEX IF NOT EXISTS idx_document_templates_created_by ON document_templates(created_by);

-- ============================================
-- ITEM PRICE HISTORY TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS item_price_history (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  item_id UUID NOT NULL REFERENCES items(id) ON DELETE CASCADE,
  old_price DECIMAL(10, 2) NOT NULL,
  new_price DECIMAL(10, 2) NOT NULL,
  price_change DECIMAL(10, 2) GENERATED ALWAYS AS (new_price - old_price) STORED,
  percentage_change DECIMAL(10, 2) GENERATED ALWAYS AS (
    CASE 
      WHEN old_price > 0 THEN ((new_price - old_price) / old_price) * 100
      ELSE 0
    END
  ) STORED,
  changed_by UUID NOT NULL REFERENCES users(id),
  reason TEXT,
  changed_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_item_price_history_item ON item_price_history(item_id);
CREATE INDEX IF NOT EXISTS idx_item_price_history_date ON item_price_history(changed_at DESC);
CREATE INDEX IF NOT EXISTS idx_item_price_history_user ON item_price_history(changed_by);

-- ============================================
-- SYSTEM LOGS TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS system_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  log_level TEXT NOT NULL CHECK (log_level IN ('info', 'warning', 'error', 'critical')),
  category TEXT NOT NULL,
  action TEXT NOT NULL,
  message TEXT NOT NULL,
  user_id UUID REFERENCES users(id),
  user_name TEXT,
  entity_type TEXT,
  entity_id UUID,
  metadata JSONB,
  ip_address TEXT,
  user_agent TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_system_logs_level ON system_logs(log_level);
CREATE INDEX IF NOT EXISTS idx_system_logs_category ON system_logs(category);
CREATE INDEX IF NOT EXISTS idx_system_logs_user ON system_logs(user_id);
CREATE INDEX IF NOT EXISTS idx_system_logs_date ON system_logs(created_at DESC);
CREATE INDEX IF NOT EXISTS idx_system_logs_entity ON system_logs(entity_type, entity_id);

-- ============================================
-- NOTIFICATION TEMPLATES TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS notification_templates (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  description TEXT,
  category TEXT NOT NULL,
  trigger_event TEXT NOT NULL,
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  action_url TEXT,
  variables JSONB,
  is_active BOOLEAN DEFAULT TRUE,
  is_system_template BOOLEAN DEFAULT FALSE,
  created_by UUID NOT NULL REFERENCES users(id),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_notification_templates_category ON notification_templates(category);
CREATE INDEX IF NOT EXISTS idx_notification_templates_trigger ON notification_templates(trigger_event);
CREATE INDEX IF NOT EXISTS idx_notification_templates_active ON notification_templates(is_active);

-- ============================================
-- CUSTOM ROLES TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS custom_roles (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL UNIQUE,
  description TEXT,
  permission_ids TEXT[] DEFAULT '{}',
  is_system_role BOOLEAN DEFAULT FALSE,
  is_active BOOLEAN DEFAULT TRUE,
  user_count INTEGER DEFAULT 0,
  created_by UUID NOT NULL REFERENCES users(id),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_custom_roles_active ON custom_roles(is_active);
CREATE INDEX IF NOT EXISTS idx_custom_roles_system ON custom_roles(is_system_role);

-- ============================================
-- USER ROLE ASSIGNMENTS TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS user_role_assignments (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role_id UUID NOT NULL REFERENCES custom_roles(id) ON DELETE CASCADE,
  assigned_by UUID NOT NULL REFERENCES users(id),
  assigned_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  UNIQUE(user_id, role_id)
);

CREATE INDEX IF NOT EXISTS idx_user_role_assignments_user ON user_role_assignments(user_id);
CREATE INDEX IF NOT EXISTS idx_user_role_assignments_role ON user_role_assignments(role_id);

-- ============================================
-- REPORT SCHEDULES TABLE
-- ============================================
CREATE TABLE IF NOT EXISTS report_schedules (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL,
  report_type TEXT NOT NULL,
  frequency TEXT NOT NULL CHECK (frequency IN ('daily', 'weekly', 'monthly', 'quarterly')),
  day_of_week TEXT CHECK (day_of_week IN ('monday', 'tuesday', 'wednesday', 'thursday', 'friday', 'saturday', 'sunday')),
  day_of_month INTEGER CHECK (day_of_month BETWEEN 1 AND 31),
  time TEXT NOT NULL,
  recipient_emails TEXT[] NOT NULL,
  filter_criteria JSONB,
  format TEXT NOT NULL CHECK (format IN ('pdf', 'excel', 'both')),
  is_active BOOLEAN DEFAULT TRUE,
  last_run_at TIMESTAMP WITH TIME ZONE,
  next_run_at TIMESTAMP WITH TIME ZONE,
  created_by UUID NOT NULL REFERENCES users(id),
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

CREATE INDEX IF NOT EXISTS idx_report_schedules_active ON report_schedules(is_active);
CREATE INDEX IF NOT EXISTS idx_report_schedules_next_run ON report_schedules(next_run_at);
CREATE INDEX IF NOT EXISTS idx_report_schedules_type ON report_schedules(report_type);

-- ============================================
-- CLIENT CREDIT LIMITS (Add to existing clients table)
-- ============================================
ALTER TABLE clients ADD COLUMN IF NOT EXISTS credit_limit DECIMAL(10, 2) DEFAULT 0;
ALTER TABLE clients ADD COLUMN IF NOT EXISTS current_balance DECIMAL(10, 2) DEFAULT 0;
ALTER TABLE clients ADD COLUMN IF NOT EXISTS credit_limit_enabled BOOLEAN DEFAULT FALSE;

-- ============================================
-- ROW LEVEL SECURITY POLICIES
-- ============================================

-- Document Templates: All authenticated users can read, only creators/admins can modify
ALTER TABLE document_templates ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view all templates" ON document_templates
  FOR SELECT USING (auth.role() = 'authenticated');

CREATE POLICY "Users can create templates" ON document_templates
  FOR INSERT WITH CHECK (auth.uid() = created_by);

CREATE POLICY "Users can update own templates or admins can update all" ON document_templates
  FOR UPDATE USING (
    auth.uid() = created_by OR 
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_admin = true)
  );

CREATE POLICY "System templates cannot be deleted" ON document_templates
  FOR DELETE USING (
    is_system_template = false AND
    (auth.uid() = created_by OR EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_admin = true))
  );

-- Item Price History: All authenticated users can read, system tracks changes
ALTER TABLE item_price_history ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view price history" ON item_price_history
  FOR SELECT USING (auth.role() = 'authenticated');

CREATE POLICY "System can insert price history" ON item_price_history
  FOR INSERT WITH CHECK (true);

-- System Logs: Only admins can view
ALTER TABLE system_logs ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Only admins can view system logs" ON system_logs
  FOR SELECT USING (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_admin = true)
  );

CREATE POLICY "System can insert logs" ON system_logs
  FOR INSERT WITH CHECK (true);

-- Notification Templates: All authenticated users can read, only creators/admins can modify
ALTER TABLE notification_templates ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view notification templates" ON notification_templates
  FOR SELECT USING (auth.role() = 'authenticated');

CREATE POLICY "Users can create notification templates" ON notification_templates
  FOR INSERT WITH CHECK (auth.uid() = created_by);

CREATE POLICY "Users can update own templates or admins can update all" ON notification_templates
  FOR UPDATE USING (
    auth.uid() = created_by OR 
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_admin = true)
  );

CREATE POLICY "System templates cannot be deleted" ON notification_templates
  FOR DELETE USING (
    is_system_template = false AND
    (auth.uid() = created_by OR EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_admin = true))
  );

-- Custom Roles: Only admins can manage
ALTER TABLE custom_roles ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view roles" ON custom_roles
  FOR SELECT USING (auth.role() = 'authenticated');

CREATE POLICY "Only admins can manage roles" ON custom_roles
  FOR ALL USING (
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_admin = true)
  );

-- Report Schedules: Users can view own schedules, admins can view all
ALTER TABLE report_schedules ENABLE ROW LEVEL SECURITY;

CREATE POLICY "Users can view own schedules" ON report_schedules
  FOR SELECT USING (
    auth.uid() = created_by OR 
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_admin = true)
  );

CREATE POLICY "Users can create schedules" ON report_schedules
  FOR INSERT WITH CHECK (auth.uid() = created_by);

CREATE POLICY "Users can update own schedules" ON report_schedules
  FOR UPDATE USING (
    auth.uid() = created_by OR 
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_admin = true)
  );

CREATE POLICY "Users can delete own schedules" ON report_schedules
  FOR DELETE USING (
    auth.uid() = created_by OR 
    EXISTS (SELECT 1 FROM users WHERE id = auth.uid() AND is_admin = true)
  );
''';

    // Execute the SQL
    final response = await http.post(
      Uri.parse('$supabaseUrl/rest/v1/rpc/exec_sql'),
      headers: {
        'apikey': supabaseServiceRoleKey,
        'Authorization': 'Bearer $supabaseServiceRoleKey',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'query': sql}),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception(
        'Failed to setup advanced feature tables: ${response.body}',
      );
    }
  }
}
