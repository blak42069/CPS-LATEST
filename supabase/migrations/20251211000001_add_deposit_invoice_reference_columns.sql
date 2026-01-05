-- Add columns for deposit invoice tracking
-- This migration adds original_quote_doc_number and parent_deposit_invoice_doc_number columns
-- to the quotes table to support 60% and 40% deposit invoice functionality

-- Add original_quote_doc_number column (for tracking the original quote that deposit invoices are based on)
ALTER TABLE quotes 
ADD COLUMN IF NOT EXISTS original_quote_doc_number TEXT;

-- Add parent_deposit_invoice_doc_number column (for tracking the 60% deposit invoice that 40% remaining invoices are based on)
ALTER TABLE quotes 
ADD COLUMN IF NOT EXISTS parent_deposit_invoice_doc_number TEXT;

-- Add comments to document the purpose of these columns
COMMENT ON COLUMN quotes.original_quote_doc_number IS 'Reference to the original quote document number (for invoices and deposit invoices)';
COMMENT ON COLUMN quotes.parent_deposit_invoice_doc_number IS 'Reference to the 60% deposit invoice document number (for 40% remaining invoices)';

