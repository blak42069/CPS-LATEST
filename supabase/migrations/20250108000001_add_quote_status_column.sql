-- Add status column to quotes table for approval/rejection workflow
-- Status values: 'pending', 'approved', 'rejected'
-- Only applies to quotes (document_type = 'quote')

ALTER TABLE quotes 
ADD COLUMN IF NOT EXISTS status TEXT DEFAULT 'pending' CHECK (status IN ('pending', 'approved', 'rejected'));

-- Add comment to document the purpose
COMMENT ON COLUMN quotes.status IS 'Quote approval status: pending (default), approved, or rejected. Only applies to quotes.';

-- Create index for faster status queries
CREATE INDEX IF NOT EXISTS idx_quotes_status ON quotes(status) WHERE document_type = 'quote';

-- Update existing quotes to have 'pending' status if null
UPDATE quotes 
SET status = 'pending' 
WHERE status IS NULL AND document_type = 'quote';

