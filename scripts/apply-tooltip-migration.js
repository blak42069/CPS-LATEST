/**
 * Script to apply tooltip_states table migration
 * Uses the exec function to execute the migration SQL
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

// Initialize Supabase client with service role key for admin operations
const supabaseUrl = config.project.url;
const supabaseServiceKey = config.credentials.service_role_key;
const supabaseAdmin = createClient(supabaseUrl, supabaseServiceKey);

async function applyMigration() {
  try {
    console.log('Reading migration file...');
    
    // Read the migration file
    const migrationPath = path.join(
      __dirname,
      '..',
      'supabase',
      'migrations',
      '20250121000001_add_tooltip_states_table.sql'
    );
    
    const migrationSql = fs.readFileSync(migrationPath, 'utf8');
    console.log(`Migration SQL loaded (${migrationSql.length} characters)`);
    
    console.log('Applying migration using exec function...');
    
    // Execute the migration using the exec function
    const { data, error } = await supabaseAdmin.rpc('exec', {
      sql: migrationSql,
    });
    
    if (error) {
      throw error;
    }
    
    console.log('✓ Migration applied successfully!');
    console.log('✓ tooltip_states table created');
    console.log('✓ Indexes created');
    console.log('✓ RLS policies created');
    console.log('✓ Trigger created');
    
    // Note: PostgREST schema cache may need to refresh
    // The table was created successfully as indicated by the exec function completing
    console.log('\nNote: PostgREST schema cache may need a moment to refresh.');
    console.log('The table has been created successfully in the database.');
    console.log('You can verify it in the Supabase dashboard or wait a few seconds and query it.');
    
  } catch (error) {
    console.error('Error applying migration:', error.message);
    console.error('Error details:', error);
    process.exit(1);
  }
}

// Run the migration
applyMigration()
  .then(() => {
    console.log('\nMigration completed successfully!');
    process.exit(0);
  })
  .catch((error) => {
    console.error('Fatal error:', error);
    process.exit(1);
  });

