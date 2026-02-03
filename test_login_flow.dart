import 'package:flutter/material.dart';
import 'lib/src/screens/auth/local_signup.dart';

/// Test complete login flow with local storage
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Login Flow Test',
      home: TestLoginFlowScreen(),
    );
  }
}

class TestLoginFlowScreen extends StatefulWidget {
  @override
  _TestLoginFlowScreenState createState() => _TestLoginFlowScreenState();
}

class _TestLoginFlowScreenState extends State<TestLoginFlowScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  bool _isLoading = false;
  Map<String, dynamic>? _currentUser;
  String _status = '';

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    final user = await LocalSignup.getCurrentUser();
    setState(() {
      _currentUser = user;
      _status = user != null ? 'Logged in as ${user['full_name']}' : 'Not logged in';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Login Flow Test'),
        actions: [
          if (_currentUser != null)
            IconButton(
              icon: Icon(Icons.logout),
              onPressed: _signOut,
            ),
        ],
      ),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Status: $_status', style: TextStyle(fontWeight: FontWeight.bold)),
                    if (_currentUser != null) ...[
                      Text('Name: ${_currentUser!['full_name']}'),
                      Text('Email: ${_currentUser!['email']}'),
                      Text('Role: ${_currentUser!['role']}'),
                    ],
                  ],
                ),
              ),
            ),
            SizedBox(height: 20),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(labelText: 'Full Name'),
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
            SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _testSignup,
                    child: _isLoading 
                      ? CircularProgressIndicator() 
                      : Text('Sign Up'),
                  ),
                ),
                SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isLoading ? null : _testSignIn,
                    child: Text('Sign In'),
                  ),
                ),
              ],
            ),
            SizedBox(height: 20),
            ElevatedButton(
              onPressed: _showAllUsers,
              child: Text('Show All Users'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _testSignup() async {
    setState(() => _isLoading = true);

    final result = await LocalSignup.signUpUser(
      email: _emailController.text,
      password: _passwordController.text,
      fullName: _nameController.text,
      role: 'user', // Test with regular user first
    );

    setState(() => _isLoading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.isSuccess ? Colors.green : Colors.red,
      ),
    );

    if (result.isSuccess) {
      await _loadCurrentUser();
    }
  }

  Future<void> _testSignIn() async {
    setState(() => _isLoading = true);

    final result = await LocalSignup.signInUser(
      email: _emailController.text,
      password: _passwordController.text,
    );

    setState(() => _isLoading = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(result.message),
        backgroundColor: result.isSuccess ? Colors.green : Colors.red,
      ),
    );

    if (result.isSuccess) {
      await _loadCurrentUser();
    }
  }

  Future<void> _signOut() async {
    await LocalSignup.signOut();
    await _loadCurrentUser();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Signed out successfully')),
    );
  }

  Future<void> _showAllUsers() async {
    final users = await LocalSignup.getAllUsers();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('All Users (${users.length})'),
        content: Container(
          width: double.maxFinite,
          height: 300,
          child: ListView.builder(
            itemCount: users.length,
            itemBuilder: (context, index) {
              final user = users[index];
              return ListTile(
                title: Text(user['full_name']),
                subtitle: Text(user['email']),
                trailing: Text(user['role']),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Close'),
          ),
        ],
      ),
    );
  }
}




