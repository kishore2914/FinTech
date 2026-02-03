import 'package:flutter/material.dart';
import 'lib/src/screens/auth/local_signup.dart';

/// Quick test for demo - verify everything works
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Quick Demo Test',
      home: QuickTestScreen(),
    );
  }
}

class QuickTestScreen extends StatefulWidget {
  @override
  _QuickTestScreenState createState() => _QuickTestScreenState();
}

class _QuickTestScreenState extends State<QuickTestScreen> {
  String _status = 'Testing...';
  List<String> _testResults = [];

  @override
  void initState() {
    super.initState();
    _runQuickTest();
  }

  Future<void> _runQuickTest() async {
    _testResults.clear();
    _testResults.add('🚀 Starting Quick Test...');
    
    try {
      // Test 1: Sign up a user
      _testResults.add('📝 Testing signup...');
      final signupResult = await LocalSignup.signUpUser(
        email: 'demo@example.com',
        password: 'demo123',
        fullName: 'Demo User',
        role: 'user',
      );
      
      if (signupResult.isSuccess) {
        _testResults.add('✅ Signup successful!');
      } else {
        _testResults.add('❌ Signup failed: ${signupResult.message}');
        return;
      }

      // Test 2: Sign in the user
      _testResults.add('🔐 Testing signin...');
      final signinResult = await LocalSignup.signInUser(
        email: 'demo@example.com',
        password: 'demo123',
      );
      
      if (signinResult.isSuccess) {
        _testResults.add('✅ Signin successful!');
      } else {
        _testResults.add('❌ Signin failed: ${signinResult.message}');
        return;
      }

      // Test 3: Get current user
      _testResults.add('👤 Testing current user...');
      final currentUser = await LocalSignup.getCurrentUser();
      if (currentUser != null) {
        _testResults.add('✅ Current user: ${currentUser['full_name']}');
      } else {
        _testResults.add('❌ No current user found');
        return;
      }

      // Test 4: Get all users
      _testResults.add('📋 Testing user list...');
      final allUsers = await LocalSignup.getAllUsers();
      _testResults.add('✅ Found ${allUsers.length} users');

      // Test 5: Sign out
      _testResults.add('🚪 Testing signout...');
      await LocalSignup.signOut();
      final userAfterSignout = await LocalSignup.getCurrentUser();
      if (userAfterSignout == null) {
        _testResults.add('✅ Signout successful!');
      } else {
        _testResults.add('❌ Signout failed');
        return;
      }

      _testResults.add('🎉 ALL TESTS PASSED! Ready for demo!');
      _status = '✅ All tests passed! Ready for demo!';
      
    } catch (e) {
      _testResults.add('❌ Test failed: $e');
      _status = '❌ Test failed';
    }
    
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Quick Demo Test'),
        backgroundColor: Colors.green,
      ),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              color: _status.contains('✅') ? Colors.green[50] : Colors.red[50],
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  _status,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: _status.contains('✅') ? Colors.green[800] : Colors.red[800],
                  ),
                ),
              ),
            ),
            SizedBox(height: 20),
            Expanded(
              child: ListView.builder(
                itemCount: _testResults.length,
                itemBuilder: (context, index) {
                  final result = _testResults[index];
                  return Padding(
                    padding: EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      result,
                      style: TextStyle(
                        fontSize: 14,
                        color: result.contains('✅') ? Colors.green[700] : 
                               result.contains('❌') ? Colors.red[700] : 
                               Colors.black87,
                      ),
                    ),
                  );
                },
              ),
            ),
            SizedBox(height: 20),
            ElevatedButton(
              onPressed: _runQuickTest,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(horizontal: 32, vertical: 16),
              ),
              child: Text('Run Test Again'),
            ),
          ],
        ),
      ),
    );
  }
}






























