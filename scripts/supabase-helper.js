/**
 * Supabase Helper Script
 * Provides programmatic access to Supabase operations
 */

import { createClient } from '@supabase/supabase-js';
import fs from 'fs';
import path from 'path';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

// Load configuration
const configPath = path.join(__dirname, '..', 'supabase-config.json');
const config = JSON.parse(fs.readFileSync(configPath, 'utf8'));

// Initialize Supabase clients
const supabaseUrl = config.project.url;
const supabaseAnonKey = config.credentials.anon_key;
const supabaseServiceKey = config.credentials.service_role_key;

// Client with anon key (for general queries)
const supabase = createClient(supabaseUrl, supabaseAnonKey);

// Client with service role key (for admin operations)
const supabaseAdmin = createClient(supabaseUrl, supabaseServiceKey);

/**
 * Query a table
 */
export async function queryTable(tableName, options = {}) {
  try {
    let query = supabaseAdmin.from(tableName).select(options.select || '*');
    
    if (options.filter) {
      Object.entries(options.filter).forEach(([key, value]) => {
        query = query.eq(key, value);
      });
    }
    
    if (options.orderBy) {
      query = query.order(options.orderBy.column, { ascending: options.orderBy.ascending !== false });
    }
    
    if (options.limit) {
      query = query.limit(options.limit);
    }
    
    const { data, error } = await query;
    
    if (error) throw error;
    return data;
  } catch (error) {
    console.error(`Error querying ${tableName}:`, error.message);
    throw error;
  }
}

/**
 * Insert data into a table
 */
export async function insertData(tableName, data) {
  try {
    const { data: result, error } = await supabaseAdmin
      .from(tableName)
      .insert(data)
      .select();
    
    if (error) throw error;
    return result;
  } catch (error) {
    console.error(`Error inserting into ${tableName}:`, error.message);
    throw error;
  }
}

/**
 * Update data in a table
 */
export async function updateData(tableName, filter, updates) {
  try {
    let query = supabaseAdmin.from(tableName).update(updates);
    
    Object.entries(filter).forEach(([key, value]) => {
      query = query.eq(key, value);
    });
    
    const { data, error } = await query.select();
    
    if (error) throw error;
    return data;
  } catch (error) {
    console.error(`Error updating ${tableName}:`, error.message);
    throw error;
  }
}

/**
 * Delete data from a table
 */
export async function deleteData(tableName, filter) {
  try {
    let query = supabaseAdmin.from(tableName).delete();
    
    Object.entries(filter).forEach(([key, value]) => {
      query = query.eq(key, value);
    });
    
    const { data, error } = await query.select();
    
    if (error) throw error;
    return data;
  } catch (error) {
    console.error(`Error deleting from ${tableName}:`, error.message);
    throw error;
  }
}

/**
 * Execute a stored function
 */
export async function executeFunction(functionName, params = {}) {
  try {
    const { data, error } = await supabaseAdmin.rpc(functionName, params);
    
    if (error) throw error;
    return data;
  } catch (error) {
    console.error(`Error executing function ${functionName}:`, error.message);
    throw error;
  }
}

/**
 * Get table schema
 */
export async function getTableSchema(tableName) {
  try {
    // This would require querying the information_schema
    // For now, we'll use a simple approach
    const { data, error } = await supabaseAdmin
      .from(tableName)
      .select('*')
      .limit(0);
    
    if (error) throw error;
    
    // Get column info from Supabase metadata
    // Note: This is a simplified version
    return { message: 'Schema information available via Supabase dashboard' };
  } catch (error) {
    console.error(`Error getting schema for ${tableName}:`, error.message);
    throw error;
  }
}

/**
 * List all tables
 */
export async function listTables() {
  try {
    // Supabase doesn't have a direct API for this
    // You would need to query information_schema or use the dashboard
    return { message: 'Use Supabase dashboard or query information_schema to list tables' };
  } catch (error) {
    console.error('Error listing tables:', error.message);
    throw error;
  }
}

// Export clients and config
export { supabase, supabaseAdmin, config };

// CLI interface
const args = process.argv.slice(2);
const command = args[0];

async function main() {
  try {
    switch (command) {
      case 'query':
        const table = args[1];
        const data = await queryTable(table);
        console.log(JSON.stringify(data, null, 2));
        break;
        
      case 'insert':
        const insertTable = args[1];
        const insertDataJson = JSON.parse(args[2]);
        const result = await insertData(insertTable, insertDataJson);
        console.log(JSON.stringify(result, null, 2));
        break;
        
      case 'test':
        console.log('Testing Supabase connection...');
        try {
          const testData = await queryTable('users', { limit: 1 });
          console.log('Connection successful!');
          console.log('Sample data:', testData);
        } catch (err) {
          console.log('Connection test completed (table may not exist yet)');
          console.log('Error:', err.message);
        }
        break;
        
      default:
        console.log('Usage:');
        console.log('  node scripts/supabase-helper.js query <table>');
        console.log('  node scripts/supabase-helper.js insert <table> <json_data>');
        console.log('  node scripts/supabase-helper.js test');
    }
  } catch (error) {
    console.error('Error:', error.message);
    process.exit(1);
  }
}

// Only run main if this is the main module
if (import.meta.url === `file://${process.argv[1]}` || process.argv[1]?.endsWith('supabase-helper.js')) {
  main();
}
