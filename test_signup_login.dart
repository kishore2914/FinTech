import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'lib/src/screens/auth/local_signup.dart';

/// Test signup and login flow
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Signup Login Test',
      home: TestSignupLoginScreen(),
    );
  }
}

class TestSignupLoginScreen extends StatefulWidget {
  @override
  _TestSignupLoginScreenState createState() => _TestSignupLoginScreenState();
}

class _TestSignupLoginScreenState extends State<TestSignupLoginScreen> {
  final _emailController = TextEditingController(text: 'Sanjay22@gmail.com');
  final _passwordController = TextEditingController(text: 'password123');
  final _nameController = TextEditingController(text: 'Sanjay');
  String _status = '';
  List<String> _logs = [];

  void _addLog(String message) {
    setState(() {
      _logs.add('${DateTime.now().toString().substring(11, 19)}: $message');
    });
  }

  Future<void> _testSignup() async {
    _addLog('🚀 Starting signup test...');
    
    final result = await LocalSignup.signUpUser(
      email: _emailController.text,
      password: _passwordController.text,
      fullName: _nameController.text,
      role: 'user',
    );

    if (result.isSuccess) {
      _addLog('✅ Signup successful!');
      _status = 'Signup successful!';
    } else {
      _addLog('❌ Signup failed: ${result.message}');
      _status = 'Signup failed: ${result.message}';
    }
  }

  Future<void> _testLogin() async {
    _addLog('🔐 Starting login test...');
    
    final result = await LocalSignup.signInUser(
      email: _emailController.text,
      password: _passwordController.text,
    );

    if (result.isSuccess) {
      _addLog('✅ Login successful!');
      _status = 'Login successful!';
      
      // Get current user
      final currentUser = await LocalSignup.getCurrentUser();
      if (currentUser != null) {
        _addLog('👤 Current user: ${currentUser['full_name']}');
      }
    } else {
      _addLog('❌ Login failed: ${result.message}');
      _status = 'Login failed: ${result.message}';
    }
  }

  Future<void> _testAllUsers() async {
    _addLog('📋 Getting all users...');
    final users = await LocalSignup.getAllUsers();
    _addLog('Found ${users.length} users:');
    for (var user in users) {
      _addLog('  - ${user['email']} (${user['full_name']})');
    }
  }

  Future<void> _clearData() async {
    _addLog('🗑️ Clearing all data...');
    // This is a simple way to clear data - in production you'd want a proper method
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('local_users');
    await prefs.remove('current_user');
    _addLog('✅ Data cleared');
    _status = 'Data cleared';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Signup Login Test'),
        backgroundColor: Colors.blue,
      ),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  children: [
                    TextField(
                      controller: _nameController,
                      decoration: InputDecoration(labelText: 'Name'),
                    ),
                    TextField(
                      controller: _emailController,
                      decoration: InputDecoration(labelText: 'Email'),
                    ),
                    TextField(
                      controller: _passwordController,
                      decoration: InputDecoration(labelText: 'Password'),
                      obscureText: true,
                    ),
                  ],
                ),
              ),
            ),
            SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _testSignup,
                    child: Text('Test Signup'),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _testLogin,
                    child: Text('Test Login'),
                  ),
                ),
              ],
            ),
            SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _testAllUsers,
                    child: Text('Show All Users'),
                  ),
                ),
                SizedBox(width: 8),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _clearData,
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                    child: Text('Clear Data'),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16),
            if (_status.isNotEmpty)
              Card(
                color: _status.contains('successful') ? Colors.green[50] : Colors.red[50],
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    _status,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _status.contains('successful') ? Colors.green[800] : Colors.red[800],
                    ),
                  ),
                ),
              ),
            SizedBox(height: 16),
            Expanded(
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Debug Logs:', style: TextStyle(fontWeight: FontWeight.bold)),
                      SizedBox(height: 8),
                      Expanded(
                        child: ListView.builder(
                          itemCount: _logs.length,
                          itemBuilder: (context, index) {
                            final log = _logs[index];
                            return Padding(
                              padding: EdgeInsets.symmetric(vertical: 1),
                              child: Text(
                                log,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontFamily: 'monospace',
                                  color: log.contains('✅') ? Colors.green[700] : 
                                         log.contains('❌') ? Colors.red[700] : 
                                         Colors.black87,
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
