import 'package:flutter/material.dart';
import 'lib/src/screens/auth/local_signup.dart';

/// Test local signup functionality (no Supabase at all)
void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Local Signup Test',
      home: TestLocalSignupScreen(),
    );
  }
}

class TestLocalSignupScreen extends StatefulWidget {
  @override
  _TestLocalSignupScreenState createState() => _TestLocalSignupScreenState();
}

class _TestLocalSignupScreenState extends State<TestLocalSignupScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  bool _isLoading = false;
  Map<String, dynamic>? _currentUser;

  @override
  void initState() {
    super.initState();
    _loadCurrentUser();
  }

  Future<void> _loadCurrentUser() async {
    final user = await LocalSignup.getCurrentUser();
    setState(() {
      _currentUser = user;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Local Signup Test'),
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
            if (_currentUser != null) ...[
              Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Current User:', style: TextStyle(fontWeight: FontWeight.bold)),
                      Text('Name: ${_currentUser!['full_name']}'),
                      Text('Email: ${_currentUser!['email']}'),
                      Text('Role: ${_currentUser!['role']}'),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 20),
            ],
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






























