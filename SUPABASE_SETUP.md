# Supabase Setup Instructions

## Step 1: Get your Supabase credentials

1. Go to [supabase.com](https://supabase.com) and sign in to your project
2. Navigate to **Settings** → **API**
3. Copy the following values:
   - **Project URL** (something like `https://wqdveboy...relbi.supabase.co`)
   - **Anon public key** (the long JWT token that starts with `eyJhbGci...`)

## Step 2: Update the configuration

Open `lib/config/supabase_config.dart` and replace the placeholder values:

```dart
static const String supabaseUrl = 'https://your-project-ref.supabase.co';
static const String supabaseAnonKey = 'your-anon-key-here';
```

## Step 3: Test the connection

1. Update the configuration with your real credentials
2. Run the app: `flutter run -d windows`
3. Navigate to the Suppliers page
4. Try adding a new supplier to test the connection

## Features implemented:

✅ **Supplier CRUD Operations:**
- ✅ Create new suppliers
- ✅ Read/List all suppliers  
- ✅ Update existing suppliers
- ✅ Delete suppliers
- ✅ Search suppliers by name/contact

✅ **Professional UI:**
- ✅ Clean table layout with responsive design
- ✅ Add/Edit dialogs with form validation
- ✅ Delete confirmation dialogs
- ✅ Loading states and error handling
- ✅ Search functionality
- ✅ Empty state messages

## Next steps:

After getting Suppliers working, we can implement:
- Inventory CRUD operations
- Shipments CRUD operations
- Customers CRUD operations
- Location management
- Real-time notifications

## Troubleshooting:

If you get connection errors:
1. Double-check your URL and anon key
2. Make sure your Supabase project is active
3. Check that Row Level Security (RLS) is configured properly on your tables
4. Verify your database schema matches the expected structure
