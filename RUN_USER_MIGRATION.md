# Run User Migration - Quick Guide

This guide will help you migrate existing users from `user_profiles` to `auth.users` so they can use password reset.

## 🚀 Quick Start

### Step 1: Get Service Role Key

1. Go to **Supabase Dashboard** → **Settings** → **API**
2. Find **"service_role"** key (NOT anon key)
3. Copy it securely (you'll need it)

### Step 2: Check Which Users Need Migration

1. Go to **Supabase SQL Editor**
2. Run `CHECK_USERS_NEEDING_MIGRATION.sql`
3. See which users need to be migrated

### Step 3: Run Migration

**Option A: Use Migration Helper (Recommended)**

Create a temporary admin screen in your app:

```dart
import 'package:flutter/material.dart';
import '../utils/user_migration_helper.dart';

class MigrationScreen extends StatefulWidget {
  @override
  _MigrationScreenState createState() => _MigrationScreenState();
}

class _MigrationScreenState extends State<MigrationScreen> {
  final _serviceRoleKeyController = TextEditingController();
  bool _isMigrating = false;
  MigrationSummary? _summary;

  Future<void> _runMigration() async {
    if (_serviceRoleKeyController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Please enter service role key')),
      );
      return;
    }

    setState(() {
      _isMigrating = true;
      _summary = null;
    });

    try {
      final summary = await UserMigrationHelper.migrateAllUsers(
        serviceRoleKey: _serviceRoleKeyController.text,
      );

      setState(() {
        _summary = summary;
        _isMigrating = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Migration completed!\n${summary.toString()}'),
          duration: Duration(seconds: 10),
        ),
      );
    } catch (e) {
      setState(() {
        _isMigrating = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Migration failed: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('User Migration')),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _serviceRoleKeyController,
              decoration: InputDecoration(
                labelText: 'Service Role Key',
                hintText: 'Enter service_role key from Supabase Dashboard',
                helperText: '⚠️ Keep this secret! Never commit to Git.',
              ),
              obscureText: true,
            ),
            SizedBox(height: 20),
            ElevatedButton(
              onPressed: _isMigrating ? null : _runMigration,
              child: _isMigrating
                  ? CircularProgressIndicator()
                  : Text('Run Migration'),
            ),
            if (_summary != null) ...[
              SizedBox(height: 20),
              Text(_summary!.toString()),
            ],
          ],
        ),
      ),
    );
  }
}
```

**Option B: Manual Migration via Dashboard**

For small number of users:

1. Go to **Authentication** → **Users** → **Add User**
2. Enter email, temporary password, and metadata
3. Click **Create User**
4. User will receive password reset email

## ✅ Verification

After migration:

1. Go to **Authentication** → **Users**
2. Search for migrated emails
3. Users should appear in the list
4. Test password reset with migrated users

## 🔐 Security Notes

- ⚠️ **Never commit service_role key to Git**
- ⚠️ **Delete migration screen after use**
- ⚠️ **Run migration in secure environment**
- ⚠️ **Use environment variables for keys**

## 📝 Post-Migration

1. **Notify users** to use "Forgot Password" to set their password
2. **Test password reset** with migrated users
3. **Remove migration code** from app
4. **New signups** will automatically work (already fixed)

---

**Last Updated:** 2025-01-11









