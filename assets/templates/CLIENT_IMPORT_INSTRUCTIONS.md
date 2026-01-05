# Client Import Template - Instructions

## Overview
This template allows you to import multiple clients into the CPS Quote Application at once. This is useful for:
- Migrating from other systems
- Bulk adding new clients
- Updating existing client information

## Template File
**Filename:** `CLIENT_IMPORT_TEMPLATE.csv`

## How to Use

### Step 1: Download the Template
Download the `CLIENT_IMPORT_TEMPLATE.csv` file from the application or use the provided template.

### Step 2: Fill in Your Client Data
Open the template in Excel, Google Sheets, or any spreadsheet application. Fill in your client information following the column guidelines below.

### Step 3: Save as CSV
- **Important:** Save the file as CSV (Comma Separated Values) format
- File extension must be `.csv`
- Do not save as `.xlsx` or other formats

### Step 4: Import
- Go to the Clients screen in the application
- Click "Import Clients" button
- Select your CSV file
- Review the preview
- Click "Import" to complete

---

## Column Definitions

### Required Columns (Must have data)

| Column Name | Description | Example | Rules |
|-------------|-------------|---------|-------|
| **Company Name** | Full legal name of the company | ABC Company (Pty) Ltd | Required, Max 200 characters |
| **Email Address** | Primary contact email | john@abccompany.co.za | Required, Must be valid email format |
| **Phone Number** | Primary contact number | 0123456789 | Required, 10 digits, numbers only |

### Optional Columns (Can be left empty)

| Column Name | Description | Example | Rules |
|-------------|-------------|---------|-------|
| **Contact Person** | Name of primary contact | John Smith | Max 100 characters |
| **Physical Address** | Street address | 123 Main Street, Business Park | Max 500 characters |
| **City** | City name | Johannesburg | Max 100 characters |
| **Province** | Province/State | Gauteng | Max 100 characters |
| **Postal Code** | Postal/ZIP code | 2000 | Max 10 characters |
| **VAT Number** | VAT registration number | 4123456789 | 10 digits, numbers only |
| **Credit Terms (Days)** | Payment terms in days | 30 | Number only (0-365) |
| **Notes** | Additional information | Preferred client - 10% discount | Max 1000 characters |

---

## Important Rules

### ✅ DO:
- Keep the header row exactly as shown (first row with column names)
- Use the exact column names (case-sensitive)
- Fill in all required fields for each client
- Use valid email formats (name@domain.com)
- Use 10-digit phone numbers without spaces or special characters
- Save as CSV format before importing
- Review the preview before confirming import

### ❌ DON'T:
- Don't change column names or order
- Don't leave required fields empty
- Don't use special characters in phone numbers (no spaces, dashes, or brackets)
- Don't use invalid email formats
- Don't save as Excel (.xlsx) format
- Don't include duplicate email addresses
- Don't exceed character limits

---

## Data Validation

The system will validate your data before importing:

### Email Validation
- Must contain @ symbol
- Must have domain extension (.co.za, .com, etc.)
- Must be unique (no duplicates)

### Phone Number Validation
- Must be exactly 10 digits
- Numbers only (no spaces, dashes, or brackets)
- Example: `0123456789` ✅
- Example: `012-345-6789` ❌
- Example: `(012) 345 6789` ❌

### VAT Number Validation
- Must be 10 digits if provided
- Numbers only
- Optional field

### Credit Terms Validation
- Must be a number between 0 and 365
- Represents days
- Default is 30 if not specified

---

## Example Data

Here are three example clients to show correct formatting:

```csv
Company Name,Contact Person,Email Address,Phone Number,Physical Address,City,Province,Postal Code,VAT Number,Credit Terms (Days),Notes
ABC Company (Pty) Ltd,John Smith,john@abccompany.co.za,0123456789,"123 Main Street, Business Park",Johannesburg,Gauteng,2000,4123456789,30,Preferred client - 10% discount
XYZ Trading,Sarah Johnson,sarah@xyztrading.co.za,0987654321,"456 Industrial Road",Cape Town,Western Cape,8000,4987654321,60,New client - standard terms
Example Corp,Mike Williams,mike@example.co.za,0112223333,"789 Commerce Ave, Unit 5",Durban,KwaZulu-Natal,4000,4111222333,45,Requires monthly statements
```

---

## Common Errors and Solutions

### Error: "Email already exists"
**Solution:** Check if the client is already in the system. Each email must be unique.

### Error: "Invalid email format"
**Solution:** Ensure email has @ symbol and domain (e.g., name@domain.co.za)

### Error: "Invalid phone number"
**Solution:** Use exactly 10 digits, no spaces or special characters

### Error: "Company name is required"
**Solution:** Every row must have a company name

### Error: "File format not supported"
**Solution:** Save file as CSV (.csv), not Excel (.xlsx)

---

## Tips for Success

1. **Start Small:** Test with 2-3 clients first before importing hundreds
2. **Clean Your Data:** Remove extra spaces, fix formatting issues before importing
3. **Backup First:** Export existing clients before doing a large import
4. **Use Excel:** Excel makes it easy to prepare CSV files
5. **Check Duplicates:** Remove duplicate emails before importing
6. **Review Preview:** Always review the import preview before confirming

---

## After Import

After successful import:
- All clients will appear in your Clients list
- You can edit individual clients if needed
- Clients are immediately available for creating quotes
- Import history is logged for audit purposes

---

## Need Help?

If you encounter issues:
1. Check this instruction document
2. Verify your CSV file format
3. Ensure all required fields are filled
4. Contact your system administrator

---

**Last Updated:** November 5, 2025
**Version:** 1.0
