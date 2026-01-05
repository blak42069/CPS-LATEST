# Product/Item Import Template - Instructions

## Overview
This template allows you to import multiple products/items into the CPS Quote Application at once. This is useful for:
- Migrating from other systems
- Bulk adding new products
- Updating product catalogs
- Initial system setup

## Template File
**Filename:** `PRODUCT_IMPORT_TEMPLATE.csv`

## How to Use

### Step 1: Download the Template
Download the `PRODUCT_IMPORT_TEMPLATE.csv` file from the application or use the provided template.

### Step 2: Fill in Your Product Data
Open the template in Excel, Google Sheets, or any spreadsheet application. Fill in your product information following the column guidelines below.

### Step 3: Save as CSV
- **Important:** Save the file as CSV (Comma Separated Values) format
- File extension must be `.csv`
- Do not save as `.xlsx` or other formats

### Step 4: Import
- Go to the Admin screen in the application
- Navigate to the Products/Items tab
- Click "Import Products" button
- Select your CSV file
- Review the preview
- Click "Import" to complete

---

## Column Definitions

### Required Columns (Must have data)

| Column Name | Description | Example | Rules |
|-------------|-------------|---------|-------|
| **Item Code** | Unique product identifier | PROD-001 | Required, Max 50 characters, Must be unique |
| **Description** | Product name/description | Premium Widget A | Required, Max 500 characters |
| **Unit Price** | Selling price (excluding VAT) | 1250.00 | Required, Must be positive number |

### Optional Columns (Can be left empty)

| Column Name | Description | Example | Rules |
|-------------|-------------|---------|-------|
| **Category** | Main product category | Electronics | Max 100 characters |
| **Subcategory** | Product subcategory | Gadgets | Max 100 characters |
| **Cost Price** | Your cost/purchase price | 850.00 | Positive number or 0 |
| **Unit of Measure** | How product is sold | Each, Hour, Set, Meter | Max 20 characters, Default: "Each" |
| **VAT Rate (%)** | VAT/Tax percentage | 15 | Number 0-100, Default: 15 |
| **Supplier** | Supplier name | ABC Suppliers | Max 200 characters |
| **Stock Quantity** | Current stock level | 50 | Positive number or 0 |
| **Minimum Stock** | Reorder level | 10 | Positive number or 0 |
| **Notes** | Additional information | Best seller - high margin | Max 1000 characters |

---

## Important Rules

### ✅ DO:
- Keep the header row exactly as shown (first row with column names)
- Use the exact column names (case-sensitive)
- Fill in all required fields for each product
- Use unique item codes (no duplicates)
- Use decimal format for prices (1250.00 not R1,250.00)
- Save as CSV format before importing
- Review the preview before confirming import

### ❌ DON'T:
- Don't change column names or order
- Don't leave required fields empty
- Don't use currency symbols (R, $) in prices
- Don't use commas in numbers (use 1250.00 not 1,250.00)
- Don't use duplicate item codes
- Don't save as Excel (.xlsx) format
- Don't use negative prices
- Don't exceed character limits

---

## Data Validation

The system will validate your data before importing:

### Item Code Validation
- Must be unique across all products
- Max 50 characters
- Can include letters, numbers, dashes, underscores
- Example: `PROD-001` ✅
- Example: `WIDGET_A` ✅
- Example: `123-ABC-XYZ` ✅

### Price Validation
- Must be positive numbers
- Use decimal point (not comma)
- Up to 2 decimal places
- Example: `1250.00` ✅
- Example: `1250.5` ✅
- Example: `R1,250.00` ❌
- Example: `-100` ❌

### VAT Rate Validation
- Must be between 0 and 100
- Represents percentage
- Default is 15 if not specified
- Example: `15` = 15% VAT
- Example: `0` = No VAT

### Stock Quantity Validation
- Must be positive number or 0
- Whole numbers only (no decimals)
- Example: `50` ✅
- Example: `0` ✅
- Example: `-5` ❌
- Example: `10.5` ❌

---

## Product Types Examples

### Physical Products
```csv
Item Code,Description,Category,Unit Price,Cost Price,Unit of Measure,Stock Quantity
WIDGET-001,Premium Widget,Electronics,1250.00,850.00,Each,50
CABLE-USB-C,USB-C Cable 2m,Accessories,95.00,45.00,Each,200
```

### Services
```csv
Item Code,Description,Category,Unit Price,Cost Price,Unit of Measure,Stock Quantity
CONSULT-HR,Consulting - Hourly,Services,950.00,0.00,Hour,0
INSTALL-STD,Standard Installation,Services,500.00,0.00,Each,0
```

### Bundles/Sets
```csv
Item Code,Description,Category,Unit Price,Cost Price,Unit of Measure,Stock Quantity
KIT-INSTALL,Installation Kit Complete,Hardware,450.00,280.00,Set,25
BUNDLE-START,Starter Bundle,Bundles,2500.00,1800.00,Set,10
```

---

## Example Data

Here are five example products showing different types:

```csv
Item Code,Description,Category,Subcategory,Unit Price,Cost Price,Unit of Measure,VAT Rate (%),Supplier,Stock Quantity,Minimum Stock,Notes
PROD-001,Premium Widget A,Electronics,Gadgets,1250.00,850.00,Each,15,ABC Suppliers,50,10,Best seller - high margin
PROD-002,Standard Widget B,Electronics,Gadgets,750.00,500.00,Each,15,ABC Suppliers,100,20,Standard product
PROD-003,Professional Service - Hourly,Services,Consulting,950.00,0.00,Hour,15,N/A,0,0,Hourly consulting rate
PROD-004,Installation Kit,Hardware,Tools,450.00,280.00,Set,15,XYZ Hardware,25,5,Includes all mounting hardware
PROD-005,Extended Warranty - 2 Year,Services,Warranty,1200.00,0.00,Each,15,N/A,0,0,Covers parts and labor
```

---

## Common Errors and Solutions

### Error: "Item code already exists"
**Solution:** Each item code must be unique. Check if product already exists or use a different code.

### Error: "Invalid price format"
**Solution:** Use decimal point (not comma), no currency symbols. Example: `1250.00` not `R1,250.00`

### Error: "Description is required"
**Solution:** Every product must have a description

### Error: "Invalid VAT rate"
**Solution:** VAT rate must be between 0 and 100 (representing percentage)

### Error: "File format not supported"
**Solution:** Save file as CSV (.csv), not Excel (.xlsx)

### Error: "Negative stock quantity"
**Solution:** Stock quantity must be 0 or positive

---

## Tips for Success

1. **Start Small:** Test with 5-10 products first before importing hundreds
2. **Unique Codes:** Ensure all item codes are unique
3. **Clean Prices:** Remove currency symbols and commas from prices
4. **Categories:** Use consistent category names (exact spelling matters)
5. **Services:** For services, set stock quantity to 0 and cost price to 0
6. **Review Preview:** Always review the import preview before confirming
7. **Backup First:** Export existing products before doing a large import

---

## Categories and Subcategories

### Creating New Categories
- If you specify a category that doesn't exist, it will be created automatically
- Use consistent spelling and capitalization
- Categories are case-sensitive

### Recommended Categories
- Electronics
- Hardware
- Services
- Accessories
- Bundles
- Software
- Consumables

### Recommended Subcategories
- Gadgets
- Tools
- Consulting
- Installation
- Warranty
- Cables
- Parts

---

## Pricing Guidelines

### Unit Price
- This is your selling price (excluding VAT)
- VAT will be added automatically based on VAT Rate
- Example: Unit Price = R1,250.00, VAT Rate = 15%
- Customer pays: R1,437.50 (including VAT)

### Cost Price
- Your purchase/cost price
- Used for profit margin calculations
- Can be 0 for services
- Should be less than Unit Price

### Profit Margin Calculation
- Margin = ((Unit Price - Cost Price) / Unit Price) × 100
- Example: Unit Price = R1,250, Cost Price = R850
- Margin = ((1250 - 850) / 1250) × 100 = 32%

---

## Stock Management

### Stock Quantity
- Current available stock
- Set to 0 for services or non-stock items
- Updated automatically when quotes are converted to orders

### Minimum Stock
- Reorder level/threshold
- System can alert when stock falls below this level
- Set to 0 for services or non-stock items

---

## After Import

After successful import:
- All products will appear in your Products list
- Products are immediately available for creating quotes
- You can edit individual products if needed
- Stock levels are set as specified
- Import history is logged for audit purposes

---

## Updating Existing Products

To update existing products:
1. Export current products to CSV
2. Modify the data in the CSV
3. Keep the same Item Codes for products you want to update
4. Import the CSV
5. System will update matching Item Codes and create new ones

---

## Need Help?

If you encounter issues:
1. Check this instruction document
2. Verify your CSV file format
3. Ensure all required fields are filled
4. Check for duplicate item codes
5. Verify price formats (no currency symbols)
6. Contact your system administrator

---

**Last Updated:** November 5, 2025
**Version:** 1.0
