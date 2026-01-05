import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../widgets/supabase_status_widget.dart';
import '../utils/supabase_config.dart';

/// Screen with instructions on how to set up the Supabase database
class SupabaseSetupScreen extends StatelessWidget {
  final VoidCallback? onSetupComplete;

  const SupabaseSetupScreen({super.key, this.onSetupComplete});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Supabase Database Setup'),
        backgroundColor: Theme.of(context).colorScheme.primaryContainer,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SupabaseStatusWidget(onSetupComplete: onSetupComplete),
            const SizedBox(height: 24),
            const Text(
              'Setup Instructions',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            _buildInstructionStep(
              1,
              'Go to the Supabase Dashboard',
              'Open your browser and go to https://app.supabase.io/',
              'https://app.supabase.io/',
            ),
            _buildInstructionStep(
              2,
              'Select Your Project',
              'Select the project with URL: ${SupabaseConfig.supabaseUrl}',
              null,
            ),
            _buildInstructionStep(
              3,
              'Open the SQL Editor',
              'In the left sidebar, click on "SQL Editor"',
              null,
            ),
            _buildInstructionStep(
              4,
              'Create a New Query',
              'Click on the "New Query" button',
              null,
            ),
            _buildInstructionStep(
              5,
              'Paste the SQL Script',
              'Copy the SQL script below and paste it into the query editor',
              null,
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Stack(
                children: [
                  SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    scrollDirection: Axis.horizontal,
                    child: SelectableText(
                      _setupSql,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton(
                      icon: const Icon(Icons.copy),
                      tooltip: 'Copy to clipboard',
                      onPressed: () {
                        Clipboard.setData(ClipboardData(text: _setupSql));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('SQL script copied to clipboard'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _buildInstructionStep(
              6,
              'Run the Script',
              'Click the "Run" button to execute the SQL script',
              null,
            ),
            _buildInstructionStep(
              7,
              'Verify Tables',
              'After running the script, come back to this app and click "Refresh" to verify that all tables were created successfully',
              null,
            ),
            const SizedBox(height: 24),
            Center(
              child: ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop();
                },
                child: const Text('Back to App'),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }

  Widget _buildInstructionStep(
    int stepNumber,
    String title,
    String description,
    String? url,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFFEF6C00),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$stepNumber',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 4),
                Text(description),
                if (url != null) ...[
                  const SizedBox(height: 4),
                  InkWell(
                    onTap: () {
                      // Open URL
                    },
                    child: Text(
                      url,
                      style: const TextStyle(
                        color: Color(0xFFEF6C00),
                        decoration: TextDecoration.underline,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// SQL script to set up the Supabase database
const _setupSql = '''
-- Comprehensive Supabase setup script
-- Run this in the Supabase SQL Editor to set up all required tables

-- Create extensions schema if it doesn't exist
CREATE SCHEMA IF NOT EXISTS extensions;

-- Enable UUID extension in the extensions schema
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" SCHEMA extensions;

-- Create users table if it doesn't exist
CREATE TABLE IF NOT EXISTS users (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  first_name TEXT NOT NULL,
  last_name TEXT NOT NULL,
  pin TEXT NOT NULL,
  email TEXT,
  is_admin BOOLEAN DEFAULT FALSE,
  failed_attempts INTEGER DEFAULT 0,
  locked_until TIMESTAMP,
  is_locked BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create items table if it doesn't exist
CREATE TABLE IF NOT EXISTS items (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  supplier_code TEXT NOT NULL,
  supplier_name TEXT NOT NULL,
  description TEXT NOT NULL,
  unit_price DECIMAL(10, 2) NOT NULL,
  added_by_user_name TEXT NOT NULL,
  added_by_user_pin TEXT NOT NULL,
  images TEXT[],
  category_id UUID,
  subcategory_id UUID,
  category_name TEXT,
  subcategory_name TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create quotes table if it doesn't exist
CREATE TABLE IF NOT EXISTS quotes (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  doc_number TEXT NOT NULL,
  cust_code TEXT NOT NULL,
  date TIMESTAMP WITH TIME ZONE NOT NULL,
  client_name TEXT NOT NULL,
  client_address TEXT NOT NULL,
  delivery_address TEXT NOT NULL,
  created_by_user_name TEXT NOT NULL,
  discount DECIMAL(10, 2) DEFAULT 0,
  remarks TEXT,
  document_type TEXT NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create quote_items table if it doesn't exist
CREATE TABLE IF NOT EXISTS quote_items (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  quote_id UUID NOT NULL REFERENCES quotes(id) ON DELETE CASCADE,
  item_code TEXT NOT NULL,
  description TEXT NOT NULL,
  quantity INTEGER NOT NULL,
  unit_price DECIMAL(10, 2) NOT NULL,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create clients table if it doesn't exist
CREATE TABLE IF NOT EXISTS clients (
  id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
  name TEXT NOT NULL,
  address TEXT NOT NULL,
  delivery_address TEXT,
  contact_person TEXT,
  phone TEXT,
  email TEXT,
  created_at TIMESTAMP WITH TIME ZONE DEFAULT NOW(),
  updated_at TIMESTAMP WITH TIME ZONE DEFAULT NOW()
);

-- Create indexes for faster queries
CREATE INDEX IF NOT EXISTS idx_users_first_last_name ON users(first_name, last_name);
CREATE INDEX IF NOT EXISTS idx_items_supplier_code ON items(supplier_code);
CREATE INDEX IF NOT EXISTS idx_items_description ON items(description);
CREATE INDEX IF NOT EXISTS idx_items_category_id ON items(category_id);
CREATE INDEX IF NOT EXISTS idx_items_subcategory_id ON items(subcategory_id);
CREATE INDEX IF NOT EXISTS idx_quotes_doc_number ON quotes(doc_number);
CREATE INDEX IF NOT EXISTS idx_quotes_client_name ON quotes(client_name);
CREATE INDEX IF NOT EXISTS idx_quotes_created_by_user_name ON quotes(created_by_user_name);
CREATE INDEX IF NOT EXISTS idx_quote_items_quote_id ON quote_items(quote_id);
CREATE INDEX IF NOT EXISTS idx_clients_name ON clients(name);

-- No hardcoded users. Users must be created through the application UI.

-- Enable Row Level Security on all tables
ALTER TABLE users ENABLE ROW LEVEL SECURITY;
ALTER TABLE items ENABLE ROW LEVEL SECURITY;
ALTER TABLE quotes ENABLE ROW LEVEL SECURITY;
ALTER TABLE quote_items ENABLE ROW LEVEL SECURITY;
ALTER TABLE clients ENABLE ROW LEVEL SECURITY;

-- Create policies for users table (drop first if they exist)
DROP POLICY IF EXISTS users_select_policy ON users;
DROP POLICY IF EXISTS users_insert_policy ON users;
DROP POLICY IF EXISTS users_update_policy ON users;
DROP POLICY IF EXISTS users_delete_policy ON users;

CREATE POLICY users_select_policy ON users
  FOR SELECT USING (TRUE);

CREATE POLICY users_insert_policy ON users
  FOR INSERT WITH CHECK (TRUE);

CREATE POLICY users_update_policy ON users
  FOR UPDATE USING (TRUE);

CREATE POLICY users_delete_policy ON users
  FOR DELETE USING (TRUE);

-- Create policies for items table (drop first if they exist)
DROP POLICY IF EXISTS items_select_policy ON items;
DROP POLICY IF EXISTS items_insert_policy ON items;
DROP POLICY IF EXISTS items_update_policy ON items;
DROP POLICY IF EXISTS items_delete_policy ON items;

CREATE POLICY items_select_policy ON items
  FOR SELECT USING (TRUE);

CREATE POLICY items_insert_policy ON items
  FOR INSERT WITH CHECK (TRUE);

CREATE POLICY items_update_policy ON items
  FOR UPDATE USING (TRUE);

CREATE POLICY items_delete_policy ON items
  FOR DELETE USING (TRUE);

-- Create policies for quotes table (drop first if they exist)
DROP POLICY IF EXISTS quotes_select_policy ON quotes;
DROP POLICY IF EXISTS quotes_insert_policy ON quotes;
DROP POLICY IF EXISTS quotes_update_policy ON quotes;
DROP POLICY IF EXISTS quotes_delete_policy ON quotes;

CREATE POLICY quotes_select_policy ON quotes
  FOR SELECT USING (TRUE);

CREATE POLICY quotes_insert_policy ON quotes
  FOR INSERT WITH CHECK (TRUE);

CREATE POLICY quotes_update_policy ON quotes
  FOR UPDATE USING (TRUE);

CREATE POLICY quotes_delete_policy ON quotes
  FOR DELETE USING (TRUE);

-- Create policies for quote_items table (drop first if they exist)
DROP POLICY IF EXISTS quote_items_select_policy ON quote_items;
DROP POLICY IF EXISTS quote_items_insert_policy ON quote_items;
DROP POLICY IF EXISTS quote_items_update_policy ON quote_items;
DROP POLICY IF EXISTS quote_items_delete_policy ON quote_items;

CREATE POLICY quote_items_select_policy ON quote_items
  FOR SELECT USING (TRUE);

CREATE POLICY quote_items_insert_policy ON quote_items
  FOR INSERT WITH CHECK (TRUE);

CREATE POLICY quote_items_update_policy ON quote_items
  FOR UPDATE USING (TRUE);

CREATE POLICY quote_items_delete_policy ON quote_items
  FOR DELETE USING (TRUE);

-- Create policies for clients table (drop first if they exist)
DROP POLICY IF EXISTS clients_select_policy ON clients;
DROP POLICY IF EXISTS clients_insert_policy ON clients;
DROP POLICY IF EXISTS clients_update_policy ON clients;
DROP POLICY IF EXISTS clients_delete_policy ON clients;

CREATE POLICY clients_select_policy ON clients
  FOR SELECT USING (TRUE);

CREATE POLICY clients_insert_policy ON clients
  FOR INSERT WITH CHECK (TRUE);

CREATE POLICY clients_update_policy ON clients
  FOR UPDATE USING (TRUE);

CREATE POLICY clients_delete_policy ON clients
  FOR DELETE USING (TRUE);

-- Create the exec function
DROP FUNCTION IF EXISTS exec(text);
CREATE FUNCTION exec(sql text) RETURNS void AS \$\$
BEGIN
  EXECUTE sql;
END;
\$\$ LANGUAGE plpgsql SECURITY DEFINER;

-- Verify tables exist
SELECT 'users table exists' AS status FROM pg_tables WHERE tablename = 'users';
SELECT 'items table exists' AS status FROM pg_tables WHERE tablename = 'items';
SELECT 'quotes table exists' AS status FROM pg_tables WHERE tablename = 'quotes';
SELECT 'quote_items table exists' AS status FROM pg_tables WHERE tablename = 'quote_items';
SELECT 'clients table exists' AS status FROM pg_tables WHERE tablename = 'clients';
''';
