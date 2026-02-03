import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../app_state.dart';

class AppDatabase {
  static final AppDatabase _instance = AppDatabase._();
  AppDatabase._();
  factory AppDatabase() => _instance;

  Database? _db;

  Future<Database?> get database async {
    if (kIsWeb) return null; // SQLite not used on web
    if (_db != null) return _db;
    _db = await _open();
    return _db;
  }

  Future<Database> _open() async {
    final dir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(dir.path, 'jewel_finance.db');
    return openDatabase(
      dbPath,
      version: 2,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE users (
            id TEXT PRIMARY KEY,
            email TEXT NOT NULL,
            name TEXT NOT NULL,
            role TEXT NOT NULL
          );
        ''');
        await db.execute('''
          CREATE TABLE products (
            id TEXT PRIMARY KEY,
            name TEXT NOT NULL,
            category TEXT NOT NULL,
            price INTEGER NOT NULL
          );
        ''');
        await db.execute('''
          CREATE TABLE loans (
            id TEXT PRIMARY KEY,
            userId TEXT NOT NULL,
            merchantId TEXT,
            productId TEXT,
            amount INTEGER NOT NULL,
            tenure INTEGER NOT NULL,
            status TEXT NOT NULL,
            pan TEXT,
            aadhaar TEXT,
            createdAt INTEGER NOT NULL
          );
        ''');
        // Seed some products
        await db.insert('products', {
          'id': 'p1',
          'name': 'Gold Necklace',
          'category': 'Necklace',
          'price': 55000,
        });
        await db.insert('products', {
          'id': 'p2',
          'name': 'Diamond Ring',
          'category': 'Ring',
          'price': 90000,
        });
        await db.insert('products', {
          'id': 'p3',
          'name': 'Silver Bracelet',
          'category': 'Bracelet',
          'price': 12000,
        });
        // Seed a default superadmin user for initial access
        await db.insert('users', {
          'id': 'superadmin-1',
          'email': 'superadmin@demo.local',
          'name': 'Super Admin',
          'role': 'superadmin',
        });
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE loans ADD COLUMN merchantId TEXT');
          await db.execute('''
            CREATE TABLE merchant_products (
              id TEXT PRIMARY KEY,
              merchantId TEXT NOT NULL,
              name TEXT NOT NULL,
              category TEXT NOT NULL,
              price INTEGER NOT NULL,
              interestRate REAL NOT NULL,
              commissionRate REAL NOT NULL,
              createdAt INTEGER NOT NULL
            );
          ''');
          // Ensure default superadmin exists after upgrade
          final existing = await db.query('users', where: 'email = ?', whereArgs: ['superadmin@demo.local'], limit: 1);
          if (existing.isEmpty) {
            await db.insert('users', {
              'id': 'superadmin-1',
              'email': 'superadmin@demo.local',
              'name': 'Super Admin',
              'role': 'superadmin',
            });
          }
        }
      },
    );
  }

  // Users
  Future<void> upsertUser(AppUser user) async {
    final db = await database;
    if (db == null) return;
    await db.insert(
      'users',
      {
        'id': user.id,
        'email': user.email,
        'name': user.name,
        'role': describeEnum(user.role),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<AppUser?> getUserByEmail(String email) async {
    final db = await database;
    if (db == null) return null;
    final rows = await db.query('users', where: 'email = ?', whereArgs: [email], limit: 1);
    if (rows.isEmpty) {
      // Auto-seed superadmin on first login attempt with this email
      if (email.toLowerCase().trim() == 'superadmin@demo.local') {
        final user = AppUser(
          id: 'superadmin-1',
          email: 'superadmin@demo.local',
          name: 'Super Admin',
          role: UserRole.superadmin,
        );
        await upsertUser(user);
        return user;
      }
      return null;
    }
    final r = rows.first;
    return AppUser(
      id: r['id'] as String,
      email: r['email'] as String,
      name: r['name'] as String,
      role: _roleFromText(r['role'] as String),
    );
  }

  // Products
  Future<List<Map<String, Object?>>> getAllProducts() async {
    final db = await database;
    if (db == null) {
      return [
        {'id': 'p1', 'name': 'Gold Necklace', 'category': 'Necklace', 'price': 55000},
        {'id': 'p2', 'name': 'Diamond Ring', 'category': 'Ring', 'price': 90000},
        {'id': 'p3', 'name': 'Silver Bracelet', 'category': 'Bracelet', 'price': 12000},
      ];
    }
    return db.query('products');
  }

  // Loans
  Future<void> createLoan({
    required String id,
    required String userId,
    String? merchantId,
    String? productId,
    required int amount,
    required int tenure,
    required String pan,
    required String aadhaar,
  }) async {
    final db = await database;
    if (db == null) return;
    await db.insert('loans', {
      'id': id,
      'userId': userId,
      'merchantId': merchantId,
      'productId': productId,
      'amount': amount,
      'tenure': tenure,
      'status': 'pending',
      'pan': pan,
      'aadhaar': aadhaar,
      'createdAt': DateTime.now().millisecondsSinceEpoch,
    });
  }

  // Merchant Products CRUD
  Future<void> upsertMerchantProduct(Map<String, Object?> product) async {
    final db = await database;
    if (db == null) return;
    await db.insert('merchant_products', product, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteMerchantProduct(String id) async {
    final db = await database;
    if (db == null) return;
    await db.delete('merchant_products', where: 'id = ?', whereArgs: [id]);
  }

  Future<List<Map<String, Object?>>> getMerchantProducts(String merchantId) async {
    final db = await database;
    if (db == null) return [];
    return db.query('merchant_products', where: 'merchantId = ?', whereArgs: [merchantId], orderBy: 'createdAt DESC');
  }

  Future<List<Map<String, Object?>>> getLoansByMerchant(String merchantId) async {
    final db = await database;
    if (db == null) return [];
    return db.query('loans', where: 'merchantId = ?', whereArgs: [merchantId], orderBy: 'createdAt DESC');
  }

  static UserRole _roleFromText(String text) {
    switch (text) {
      case 'merchant':
        return UserRole.merchant;
      case 'nbfcAdmin':
        return UserRole.nbfcAdmin;
      case 'superadmin':
        return UserRole.superadmin;
      case 'user':
      default:
        return UserRole.user;
    }
  }
}

