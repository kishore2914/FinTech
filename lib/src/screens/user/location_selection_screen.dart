import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io' show Platform;
import '../../services/location_service.dart';
import 'package:provider/provider.dart';
import '../../app_state.dart';
import '../../routes.dart';

class LocationSelectionScreen extends StatefulWidget {
  const LocationSelectionScreen({super.key});

  @override
  State<LocationSelectionScreen> createState() => _LocationSelectionScreenState();
}

class _LocationSelectionScreenState extends State<LocationSelectionScreen> {
  final TextEditingController _searchController = TextEditingController();
  final LocationService _locationService = LocationService();
  bool _isLocationEnabled = false;
  String _selectedLocation = '';
  Map<String, dynamic>? _currentLocationData;
  List<Map<String, dynamic>> _searchResults = [];
  List<Map<String, dynamic>> _savedAddresses = [];
  bool _isSearching = false;
  bool _isLoadingAddresses = false;
  bool _isFetchingLocation = false;

  // Indian States and Cities Data
  final Map<String, List<String>> _stateCitiesMap = {
    'Andhra Pradesh': ['Visakhapatnam', 'Vijayawada', 'Guntur', 'Nellore', 'Kurnool', 'Rajahmundry', 'Tirupati', 'Kakinada', 'Kadapa', 'Anantapur'],
    'Arunachal Pradesh': ['Itanagar', 'Naharlagun', 'Tawang', 'Bomdila', 'Pasighat', 'Ziro', 'Tezu', 'Daporijo', 'Along', 'Khonsa'],
    'Assam': ['Guwahati', 'Silchar', 'Dibrugarh', 'Jorhat', 'Nagaon', 'Tinsukia', 'Tezpur', 'Bongaigaon', 'Dhubri', 'Sivasagar'],
    'Bihar': ['Patna', 'Gaya', 'Bhagalpur', 'Muzaffarpur', 'Purnia', 'Darbhanga', 'Arrah', 'Katihar', 'Munger', 'Chapra'],
    'Chhattisgarh': ['Raipur', 'Bhilai', 'Bilaspur', 'Durg', 'Korba', 'Raigarh', 'Jagdalpur', 'Ambikapur', 'Rajnandgaon', 'Dhamtari'],
    'Goa': ['Panaji', 'Vasco da Gama', 'Margao', 'Mapusa', 'Ponda', 'Bicholim', 'Curchorem', 'Sanquelim', 'Valpoi', 'Canacona'],
    'Gujarat': ['Ahmedabad', 'Surat', 'Vadodara', 'Rajkot', 'Bhavnagar', 'Jamnagar', 'Gandhinagar', 'Junagadh', 'Gandhidham', 'Anand'],
    'Haryana': ['Faridabad', 'Gurgaon', 'Panipat', 'Ambala', 'Yamunanagar', 'Rohtak', 'Hisar', 'Karnal', 'Sonipat', 'Panchkula'],
    'Himachal Pradesh': ['Shimla', 'Mandi', 'Solan', 'Dharamshala', 'Kullu', 'Chamba', 'Bilaspur', 'Hamirpur', 'Una', 'Kangra'],
    'Jharkhand': ['Ranchi', 'Jamshedpur', 'Dhanbad', 'Bokaro', 'Hazaribagh', 'Deoghar', 'Giridih', 'Ramgarh', 'Medininagar', 'Chaibasa'],
    'Karnataka': ['Bangalore', 'Mysore', 'Hubli', 'Mangalore', 'Belgaum', 'Gulbarga', 'Davangere', 'Bellary', 'Bijapur', 'Shimoga'],
    'Kerala': ['Kochi', 'Thiruvananthapuram', 'Kozhikode', 'Thrissur', 'Kollam', 'Kannur', 'Alappuzha', 'Kottayam', 'Palakkad', 'Malappuram'],
    'Madhya Pradesh': ['Indore', 'Bhopal', 'Gwalior', 'Jabalpur', 'Raipur', 'Ujjain', 'Sagar', 'Dewas', 'Satna', 'Ratlam'],
    'Maharashtra': ['Mumbai', 'Pune', 'Nagpur', 'Nashik', 'Aurangabad', 'Solapur', 'Thane', 'Kalyan', 'Vasai', 'Amravati'],
    'Manipur': ['Imphal', 'Thoubal', 'Kakching', 'Ukhrul', 'Churachandpur', 'Bishnupur', 'Tamenglong', 'Senapati', 'Jiribam', 'Moreh'],
    'Meghalaya': ['Shillong', 'Tura', 'Jowai', 'Nongpoh', 'Baghmara', 'Williamnagar', 'Resubelpara', 'Amlarem', 'Mairang', 'Khliehriat'],
    'Mizoram': ['Aizawl', 'Lunglei', 'Saiha', 'Champhai', 'Kolasib', 'Serchhip', 'Lawngtlai', 'Mamit', 'Saitual', 'Khawzawl'],
    'Nagaland': ['Kohima', 'Dimapur', 'Mokokchung', 'Tuensang', 'Wokha', 'Zunheboto', 'Mon', 'Phek', 'Kiphire', 'Longleng'],
    'Odisha': ['Bhubaneswar', 'Cuttack', 'Rourkela', 'Berhampur', 'Sambalpur', 'Puri', 'Baleshwar', 'Baripada', 'Bhadrak', 'Jharsuguda'],
    'Punjab': ['Ludhiana', 'Amritsar', 'Jalandhar', 'Patiala', 'Bathinda', 'Pathankot', 'Hoshiarpur', 'Mohali', 'Batala', 'Moga'],
    'Rajasthan': ['Jaipur', 'Jodhpur', 'Kota', 'Bikaner', 'Ajmer', 'Udaipur', 'Bhilwara', 'Alwar', 'Bharatpur', 'Sikar'],
    'Sikkim': ['Gangtok', 'Namchi', 'Mangan', 'Gyalshing', 'Singtam', 'Rangpo', 'Jorethang', 'Ravangla', 'Pakyong', 'Soreng'],
    'Tamil Nadu': ['Chennai', 'Coimbatore', 'Madurai', 'Tiruchirappalli', 'Salem', 'Tirunelveli', 'Erode', 'Vellore', 'Thoothukudi', 'Dindigul'],
    'Telangana': ['Hyderabad', 'Warangal', 'Nizamabad', 'Karimnagar', 'Ramagundam', 'Khammam', 'Mahbubnagar', 'Nalgonda', 'Adilabad', 'Siddipet'],
    'Tripura': ['Agartala', 'Udaipur', 'Dharmanagar', 'Kailasahar', 'Belonia', 'Khowai', 'Ambassa', 'Kamalpur', 'Sabroom', 'Sonamura'],
    'Uttar Pradesh': ['Lucknow', 'Kanpur', 'Agra', 'Varanasi', 'Allahabad', 'Meerut', 'Ghaziabad', 'Noida', 'Bareilly', 'Aligarh'],
    'Uttarakhand': ['Dehradun', 'Haridwar', 'Roorkee', 'Haldwani', 'Rudrapur', 'Kashipur', 'Rishikesh', 'Nainital', 'Mussoorie', 'Almora'],
    'West Bengal': ['Kolkata', 'Howrah', 'Durgapur', 'Asansol', 'Siliguri', 'Bardhaman', 'Malda', 'Kharagpur', 'Krishnanagar', 'Jalpaiguri'],
    'Delhi': ['New Delhi', 'Central Delhi', 'North Delhi', 'South Delhi', 'East Delhi', 'West Delhi', 'North East Delhi', 'North West Delhi', 'South West Delhi', 'Shahdara'],
    'Jammu and Kashmir': ['Srinagar', 'Jammu', 'Anantnag', 'Baramulla', 'Sopore', 'Kathua', 'Udhampur', 'Poonch', 'Rajouri', 'Kupwara'],
    'Ladakh': ['Leh', 'Kargil', 'Nubra', 'Zanskar', 'Drass', 'Hemis', 'Diskit', 'Turtuk', 'Alchi', 'Lamayuru'],
    'Puducherry': ['Puducherry', 'Karaikal', 'Mahe', 'Yanam'],
    'Andaman and Nicobar Islands': ['Port Blair', 'Diglipur', 'Mayabunder', 'Rangat', 'Havelock', 'Neil Island', 'Baratang', 'Long Island', 'Little Andaman', 'Car Nicobar'],
    'Chandigarh': ['Chandigarh'],
    'Dadra and Nagar Haveli and Daman and Diu': ['Daman', 'Diu', 'Silvassa'],
    'Lakshadweep': ['Kavaratti', 'Agatti', 'Amini', 'Andrott', 'Bitra', 'Chetlat', 'Kadmat', 'Kalpeni', 'Kiltan', 'Minicoy'],
  };

  List<String> get _states => _stateCitiesMap.keys.toList();
  
  List<String> _getCitiesForState(String state) {
    return _stateCitiesMap[state] ?? [];
  }

  /// Normalize state value to match dropdown items (case-insensitive matching)
  /// Returns the exact state name from _states list if found, otherwise returns null
  String? _normalizeStateValue(String? stateValue) {
    if (stateValue == null || stateValue.isEmpty) {
      return null;
    }
    
    // Try exact match first
    if (_states.contains(stateValue)) {
      return stateValue;
    }
    
    // Try case-insensitive match
    final normalizedInput = stateValue.trim();
    for (final state in _states) {
      if (state.toLowerCase() == normalizedInput.toLowerCase()) {
        return state; // Return the exact state name from the list
      }
    }
    
    // If no match found, return null (will show as unselected)
    return null;
  }

  /// Normalize city value to match dropdown items (case-insensitive matching)
  /// Returns the exact city name from availableCities list if found, otherwise returns the original value
  String? _normalizeCityValue(String cityValue, List<String> availableCities) {
    if (cityValue.isEmpty) {
      return null;
    }
    
    // Try exact match first
    if (availableCities.contains(cityValue)) {
      return cityValue;
    }
    
    // Try case-insensitive match
    final normalizedInput = cityValue.trim();
    for (final city in availableCities) {
      if (city.toLowerCase() == normalizedInput.toLowerCase()) {
        return city; // Return the exact city name from the list
      }
    }
    
    // If no match found, return original value (will be added to list for edit mode)
    return cityValue;
  }

  @override
  void initState() {
    super.initState();
    _loadSavedAddresses();
    _checkLocationPermissionStatus();
  }
  
  // Check location permission status and set switch state accordingly
  Future<void> _checkLocationPermissionStatus() async {
    try {
      final hasPermission = await _locationService.hasLocationPermission();
      if (mounted) {
        setState(() {
          _isLocationEnabled = hasPermission;
        });
      }
    } catch (e) {
      debugPrint('Error checking location permission: $e');
      // Keep switch off if there's an error
      if (mounted) {
        setState(() {
          _isLocationEnabled = false;
        });
      }
    }
  }

  Future<void> _loadSavedAddresses() async {
    setState(() {
      _isLoadingAddresses = true;
    });

    try {
      debugPrint('Loading saved addresses...');
      final addresses = await _locationService.getUserAddresses();
      debugPrint('Loaded ${addresses.length} addresses');
      
      if (mounted) {
        setState(() {
          _savedAddresses = addresses;
          _isLoadingAddresses = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoadingAddresses = false;
        });
        debugPrint('Error loading saved addresses: $e');
        // Show error to user
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error loading addresses: ${e.toString()}'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF1F1F1F),
      appBar: AppBar(
        backgroundColor: const Color(0xFF1F1F1F),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Color(0xFFFFFFFF)),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(
          'Select Your Location',
          style: GoogleFonts.inter(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: const Color(0xFFFFFFFF),
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Search Bar
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFF2F2F2F),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFF2F2F2F),
                  width: 1,
                ),
              ),
              child: TextField(
                controller: _searchController,
                onChanged: _onSearchChanged,
                style: const TextStyle(color: Color(0xFFFFFFFF)),
                decoration: InputDecoration(
                  hintText: 'Search an area or address',
                  hintStyle: GoogleFonts.inter(
                    color: const Color(0xFFBDBDBD),
                    fontSize: 14,
                  ),
                  prefixIcon: const Icon(
                    Icons.search,
                    color: Color(0xFFBDBDBD),
                    size: 20,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                ),
              ),
            ),
            const SizedBox(height: 20),
            
            // Action Cards
            Row(
              children: [
                Expanded(
                  child: _buildActionCard(
                    'Turn on Location',
                    Icons.location_on,
                    Colors.grey,
                    () {
                      setState(() {
                        _isLocationEnabled = !_isLocationEnabled;
                        if (_isLocationEnabled) {
                          _getCurrentLocation();
                        }
                      });
                    },
                    Switch(
                      value: _isLocationEnabled,
                      onChanged: (value) {
                        setState(() {
                          _isLocationEnabled = value;
                          if (value) {
                            _getCurrentLocation();
                          } else {
                            _currentLocationData = null;
                            _selectedLocation = '';
                          }
                        });
                      },
                      activeColor: const Color(0xFFD4AF37),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildActionCard(
                    'Add New Address',
                    Icons.add,
                    Colors.orange,
                    () {
                      _showAddAddressSheet();
                    },
                    null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            
            // Saved Addresses Section
            if (_isLoadingAddresses) ...[
              const Center(
                child: Padding(
                  padding: EdgeInsets.all(20),
                  child: CircularProgressIndicator(),
                ),
              ),
            ] else if (_savedAddresses.isNotEmpty) ...[
              Text(
                'SAVED ADDRESSES',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFBDBDBD),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 12),
              
              ..._savedAddresses.map((address) => _buildSavedAddressCard(address)),
              const SizedBox(height: 24),
            ] else ...[
              // Empty state - no saved addresses
              Center(
                child: Padding(
                  padding: const EdgeInsets.all(40),
                  child: Column(
                    children: [
                      Icon(
                        Icons.location_off,
                        size: 64,
                        color: const Color(0xFFBDBDBD),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No saved addresses',
                        style: GoogleFonts.inter(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFFFFFFF),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Add a new address to get started',
                        style: GoogleFonts.inter(
                          fontSize: 14,
                          color: const Color(0xFFBDBDBD),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            
            // Search Results Section
            if (_searchResults.isNotEmpty) ...[
              Text(
                'SEARCH RESULTS',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFBDBDBD),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 12),
              
              ..._searchResults.map((address) => _buildAddressCard(
                address,
                isSaved: false,
              )),
            ],
            
            // Current Location (when enabled)
            if (_isFetchingLocation) ...[
              const SizedBox(height: 20),
              Center(
                child: Column(
                  children: [
                    const CircularProgressIndicator(),
                    const SizedBox(height: 16),
                    Text(
                      'Fetching your location...',
                      style: GoogleFonts.inter(
                        fontSize: 14,
                        color: const Color(0xFFBDBDBD),
                      ),
                    ),
                  ],
                ),
              ),
            ] else if (_isLocationEnabled && _currentLocationData != null) ...[
              Text(
                'CURRENT LOCATION',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFBDBDBD),
                  letterSpacing: 0.5,
                ),
              ),
              const SizedBox(height: 12),
              
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFF1F1F1F),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFD4AF37),
                    width: 2,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: const Color(0xFFD4AF37).withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(
                              Icons.my_location,
                              color: Color(0xFFD4AF37),
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Current Location',
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFFFFFFFF),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _selectedLocation,
                                  style: GoogleFonts.inter(
                                    fontSize: 12,
                                    color: const Color(0xFFBDBDBD),
                                  ),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pushNamed(
                              context,
                              Routes.addressDetails,
                              arguments: {
                                'locationData': _currentLocationData,
                                'address': _selectedLocation,
                              },
                            ).then((result) {
                              if (result == true) {
                                // Address saved, reload addresses
                                _loadSavedAddresses();
                                // Reset location
                                setState(() {
                                  _isLocationEnabled = false;
                                  _currentLocationData = null;
                                  _selectedLocation = '';
                                });
                              }
                            });
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFD4AF37),
                            foregroundColor: const Color(0xFFFFFFFF),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(
                            'Confirm and Proceed',
                            style: GoogleFonts.inter(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _buildActionCard(String title, IconData icon, Color color, VoidCallback onTap, Widget? trailing) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: const Color(0xFF1F1F1F),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF2F2F2F)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.3),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          children: [
            if (trailing != null) trailing,
            if (trailing == null)
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color == Colors.orange ? const Color(0xFFD4AF37) : const Color(0xFF2F2F2F),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  color: const Color(0xFFFFFFFF),
                  size: 20,
                ),
              ),
            const SizedBox(height: 8),
            Text(
              title,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: const Color(0xFFFFFFFF),
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAddressCard(Map<String, dynamic> address, {required bool isSaved}) {
    final isSelected = address['isSelected'] == true;
    
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: const Color(0xFF1F1F1F),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isSelected ? const Color(0xFFD4AF37) : const Color(0xFF2F2F2F),
          width: isSelected ? 2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListTile(
        leading: Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: const Color(0xFF2F2F2F),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            address['icon'],
            color: const Color(0xFFBDBDBD),
            size: 20,
          ),
        ),
        title: Row(
          children: [
            Expanded(
              child: Text(
                address['title'],
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFFFFFFF),
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (isSelected) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.green.shade300,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'SELECTED',
                  style: GoogleFonts.inter(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF1F1F1F),
                  ),
                ),
              ),
            ],
          ],
        ),
        subtitle: Text(
          address['address'],
          style: GoogleFonts.inter(
            fontSize: 12,
            color: const Color(0xFFBDBDBD),
          ),
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: isSaved
            ? PopupMenuButton<String>(
                icon: const Icon(
                  Icons.more_vert,
                  color: Color(0xFFBDBDBD),
                  size: 20,
                ),
                onSelected: (value) async {
                  if (value == 'delete') {
                    await _deleteAddress(address['id']);
                  } else if (value == 'set_default') {
                    await _setDefaultAddress(address['id']);
                  } else if (value == 'edit') {
                    await _editAddress(address);
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'edit',
                    child: Text('Edit'),
                  ),
                  const PopupMenuItem(
                    value: 'set_default',
                    child: Text('Set as Default'),
                  ),
                  const PopupMenuItem(
                    value: 'delete',
                    child: Text('Delete', style: TextStyle(color: Colors.red)),
                  ),
                ],
              )
            : const Icon(
                Icons.more_vert,
                color: Color(0xFFBDBDBD),
                size: 20,
              ),
        onTap: () async {
          // If it's a saved address, set it as default in Supabase
          if (isSaved && address['id'] != null) {
            try {
              // Show loading indicator
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Row(
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        ),
                      ),
                      SizedBox(width: 12),
                      Text('Updating default address...'),
                    ],
                  ),
                  duration: Duration(seconds: 2),
                ),
              );
              
              // Set as default address in Supabase
              await _locationService.setDefaultAddress(address['id']);
              
              // Reload addresses to reflect the change
              await _loadSavedAddresses();
              
              if (mounted) {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
              }
            } catch (e) {
              debugPrint('Error setting default address: $e');
              if (mounted) {
                ScaffoldMessenger.of(context).hideCurrentSnackBar();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Failed to update default address: ${e.toString()}'),
                    backgroundColor: Colors.orange,
                    duration: const Duration(seconds: 3),
                  ),
                );
              }
            }
          }
          
          // Navigate back with selected location
          final addressToReturn = {
            'id': address['id'],
            'title': address['title'] ?? (isSaved ? '${address['address_type']?.toString().toUpperCase() ?? 'Address'}' : 'Selected Location'),
            'address': address['address'],
            'icon': address['icon'],
            'isSelected': true,
          };
          
          if (mounted) {
            Navigator.pop(context, addressToReturn);
            
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Location updated to ${addressToReturn['title']}'),
                backgroundColor: Colors.green,
              ),
            );
          }
        },
      ),
    );
  }

  void _onSearchChanged(String query) {
    if (query.isEmpty) {
      setState(() {
        _searchResults = [];
        _isSearching = false;
      });
      return;
    }

    setState(() {
      _isSearching = true;
    });

    // Simulate search with mock data
    Future.delayed(const Duration(milliseconds: 500), () {
      if (mounted) {
        setState(() {
          _searchResults = _getMockSearchResults(query);
          _isSearching = false;
        });
      }
    });
  }

  List<Map<String, dynamic>> _getMockSearchResults(String query) {
    // Mock search results based on query
    final mockResults = [
      {
        'id': 'search_1',
        'title': '${query} Area',
        'address': '${query}, Chennai, Tamil Nadu, India',
        'icon': Icons.location_on,
        'isSelected': false,
      },
      {
        'id': 'search_2',
        'title': '${query} Street',
        'address': '${query} Street, Chennai, Tamil Nadu, India',
        'icon': Icons.location_on,
        'isSelected': false,
      },
      {
        'id': 'search_3',
        'title': '${query} Nagar',
        'address': '${query} Nagar, Chennai, Tamil Nadu, India',
        'icon': Icons.location_on,
        'isSelected': false,
      },
    ];
    
    return mockResults;
  }

  Future<void> _fetchLocationDirectly() async {
    try {
      debugPrint('📍 Starting location fetch...');
      setState(() {
        _isFetchingLocation = true;
        _isSearching = true;
      });
      
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      debugPrint('📍 Location services enabled: $serviceEnabled');
      if (!serviceEnabled) {
        setState(() {
          _isFetchingLocation = false;
          _isSearching = false;
          _isLocationEnabled = false;
        });
        if (mounted) {
          _showLocationServiceDialog();
        }
        return;
      }
      
      // Verify permission one more time
      LocationPermission permission = await Geolocator.checkPermission();
      debugPrint('📍 Current permission status: $permission');
      
      // On Windows, sometimes permission check might not work correctly
      // Try to get location anyway if we're on Windows
      bool shouldTryLocation = false;
      
      if (permission == LocationPermission.whileInUse || 
          permission == LocationPermission.always) {
        shouldTryLocation = true;
      } else if (Platform.isWindows) {
        // On Windows, try requesting permission one more time
        debugPrint('📍 Windows: Requesting permission again...');
        permission = await Geolocator.requestPermission();
        debugPrint('📍 Windows: Permission after request: $permission');
        
        // On Windows, sometimes location works even if permission check says denied
        // Try to get location anyway (it will throw an error if truly not available)
        shouldTryLocation = true;
      } else {
        // For other platforms, ensure permission is granted
        if (permission != LocationPermission.whileInUse && 
            permission != LocationPermission.always) {
          debugPrint('❌ Permission not granted, requesting again...');
          permission = await Geolocator.requestPermission();
          if (permission != LocationPermission.whileInUse && 
              permission != LocationPermission.always) {
            throw Exception('Location permission not granted');
          }
        }
        shouldTryLocation = true;
      }
      
      if (!shouldTryLocation) {
        throw Exception('Location permission not available');
      }
      
      debugPrint('📍 Fetching GPS location...');
      // Fetch location directly using GPS with highest accuracy (permission already granted)
      // On Windows, use high accuracy instead of bestForNavigation (which might not be available)
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: Platform.isWindows 
            ? LocationAccuracy.high 
            : LocationAccuracy.bestForNavigation, // Use GPS for most accurate location
        timeLimit: const Duration(seconds: 30), // Increased timeout for GPS lock
        forceAndroidLocationManager: false, // Use Google Play Services (better GPS)
      );
      
      debugPrint('📍 Location received: Lat ${position.latitude}, Lng ${position.longitude}, Accuracy: ${position.accuracy}m');
      
      final placemarks = await placemarkFromCoordinates(position.latitude, position.longitude);
      final p = placemarks.isNotEmpty ? placemarks.first : null;
      
      if (p == null) {
        if (!mounted) return;
        setState(() {
          _isFetchingLocation = false;
          _isSearching = false;
          _isLocationEnabled = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to get address from location'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      
      // Build address string
      final addressParts = [
        p.name,
        p.street,
        p.locality,
        p.subLocality,
        p.administrativeArea,
        p.postalCode,
      ].where((part) => part != null && part.isNotEmpty).toList();
      
      final address = addressParts.join(', ');
      
      // Store location data for address details screen
      final locationData = {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'address': address,
        'city': p.locality ?? p.subAdministrativeArea ?? '',
        'state': p.administrativeArea ?? '',
        'country': p.country ?? 'India',
        'postal_code': p.postalCode ?? '',
        'street': p.street ?? '',
        'name': p.name ?? '',
        'subLocality': p.subLocality ?? '',
      };
      
      if (!mounted) return;
      
      debugPrint('📍 Address resolved: $address');
      debugPrint('📍 Location data: $locationData');
      
      setState(() {
        _selectedLocation = address;
        _currentLocationData = locationData;
        _isFetchingLocation = false;
        _isSearching = false;
        _isLocationEnabled = true; // Ensure switch stays on
      });
      
      debugPrint('✅ Location successfully fetched and stored');
      
      if (mounted) {
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.gps_fixed, color: const Color(0xFFFFFFFF), size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'GPS location detected: ${position.accuracy.toStringAsFixed(1)}m accuracy',
                    style: GoogleFonts.inter(),
                  ),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isFetchingLocation = false;
        _isSearching = false;
        _isLocationEnabled = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to get location: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _getCurrentLocation() async {
    try {
      setState(() {
        _isFetchingLocation = true;
        _isSearching = true;
      });
      
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        setState(() {
          _isFetchingLocation = false;
          _isSearching = false;
          _isLocationEnabled = false;
        });
        if (mounted) {
          _showLocationServiceDialog();
        }
        return;
      }
      
      // Check current permission status
      LocationPermission permission = await Geolocator.checkPermission();
      
      // If permission is denied, show dialog first (don't request immediately)
      if (permission == LocationPermission.denied) {
        setState(() {
          _isFetchingLocation = false;
          _isSearching = false;
          _isLocationEnabled = false;
        });
        if (mounted) {
          _showPermissionDeniedDialog();
        }
        return;
      }
      
      // If permission is permanently denied, show settings dialog
      if (permission == LocationPermission.deniedForever) {
        setState(() {
          _isFetchingLocation = false;
          _isSearching = false;
          _isLocationEnabled = false;
        });
        if (mounted) {
          _showPermissionPermanentlyDeniedDialog();
        }
        return;
      }
      
      // If permission is not granted yet, return
      if (permission != LocationPermission.whileInUse && 
          permission != LocationPermission.always) {
        setState(() {
          _isFetchingLocation = false;
          _isSearching = false;
          _isLocationEnabled = false;
        });
        if (mounted) {
          _showPermissionDeniedDialog();
        }
        return;
      }
      
      // Fetch location using GPS with highest accuracy
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.bestForNavigation, // Use GPS for most accurate location
        timeLimit: const Duration(seconds: 30), // Increased timeout for GPS lock
        forceAndroidLocationManager: false, // Use Google Play Services (better GPS)
      );
      final placemarks = await placemarkFromCoordinates(position.latitude, position.longitude);
      final p = placemarks.isNotEmpty ? placemarks.first : null;
      
      if (p == null) {
        if (!mounted) return;
        setState(() {
          _isFetchingLocation = false;
          _isSearching = false;
          _isLocationEnabled = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Unable to get address from location'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
      
      // Build address string
      final addressParts = [
        p.name,
        p.street,
        p.locality,
        p.subLocality,
        p.administrativeArea,
        p.postalCode,
      ].where((part) => part != null && part.isNotEmpty).toList();
      
      final address = addressParts.join(', ');
      
      // Store location data for address details screen
      final locationData = {
        'latitude': position.latitude,
        'longitude': position.longitude,
        'address': address,
        'city': p.locality ?? p.subAdministrativeArea ?? '',
        'state': p.administrativeArea ?? '',
        'country': p.country ?? 'India',
        'postal_code': p.postalCode ?? '',
        'street': p.street ?? '',
        'name': p.name ?? '',
        'subLocality': p.subLocality ?? '',
      };
      
      if (!mounted) return;
      setState(() {
        _selectedLocation = address;
        _currentLocationData = locationData;
        _isFetchingLocation = false;
        _isSearching = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isFetchingLocation = false;
        _isSearching = false;
        _isLocationEnabled = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to get location: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  void _showLocationServiceDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Location Services Disabled',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold),
          ),
          content: Text(
            'Location services are disabled on your device. Please enable location services in your device settings to use this feature.',
            style: GoogleFonts.inter(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter()),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await Geolocator.openLocationSettings();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade600,
                foregroundColor: const Color(0xFFFFFFFF),
              ),
              child: Text('Open Settings', style: GoogleFonts.inter()),
            ),
          ],
        );
      },
    );
  }

  void _showPermissionDeniedDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Location Permission Required',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold),
          ),
          content: Text(
            'This app needs location permission to automatically detect your address. Please grant location permission to continue.',
            style: GoogleFonts.inter(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter()),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                
                try {
                  // Show loading indicator
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Row(
                          children: [
                            const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text('Requesting location permission...', style: GoogleFonts.inter()),
                            ),
                          ],
                        ),
                        duration: const Duration(seconds: 5),
                      ),
                    );
                  }
                  
                  // Request permission
                  debugPrint('🔐 Requesting location permission...');
                  
                  // On Windows, location permission might work differently
                  LocationPermission permission;
                  if (Platform.isWindows) {
                    // On Windows, check permission first
                    permission = await Geolocator.checkPermission();
                    debugPrint('🔐 Windows - Current permission: $permission');
                    
                    // If denied, try requesting
                    if (permission == LocationPermission.denied) {
                      permission = await Geolocator.requestPermission();
                      debugPrint('🔐 Windows - After request: $permission');
                      
                      // On Windows, if still denied, it might need system settings
                      if (permission == LocationPermission.denied) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).hideCurrentSnackBar();
                          _showWindowsLocationSettingsDialog();
                        }
                        return;
                      }
                    }
                  } else {
                    // For mobile platforms
                    permission = await Geolocator.requestPermission();
                  }
                  
                  debugPrint('🔐 Permission result: $permission');
                  
                  if (mounted) {
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                  }
                  
                  // Check permission result
                  if (permission == LocationPermission.whileInUse || 
                      permission == LocationPermission.always) {
                    // Permission granted - update switch state and automatically fetch location
                    if (mounted) {
                      setState(() {
                        _isLocationEnabled = true;
                      });
                    }
                    debugPrint('✅ Permission granted! Fetching location...');
                    
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Row(
                            children: [
                              const Icon(Icons.check_circle, color: const Color(0xFFFFFFFF), size: 20),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text('Permission granted! Detecting GPS location...', style: GoogleFonts.inter()),
                              ),
                            ],
                          ),
                          backgroundColor: Colors.green,
                          duration: const Duration(seconds: 3),
                        ),
                      );
                    }
                    
                    // Wait a moment for UI to update
                    await Future.delayed(const Duration(milliseconds: 500));
                    
                    // Automatically fetch location (skip permission check since we just granted it)
                    await _fetchLocationDirectly();
                  } else if (permission == LocationPermission.deniedForever) {
                    // Permission permanently denied - show settings dialog
                    debugPrint('❌ Permission permanently denied');
                    if (mounted) {
                      _showPermissionPermanentlyDeniedDialog();
                    }
                  } else {
                    // Permission still denied - show dialog again
                    debugPrint('❌ Permission still denied: $permission');
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Location permission is required. Please grant permission to continue.', style: GoogleFonts.inter()),
                          backgroundColor: Colors.orange,
                          duration: const Duration(seconds: 3),
                        ),
                      );
                      // Show dialog again to explain why permission is needed
                      _showPermissionDeniedDialog();
                    }
                  }
                } catch (e) {
                  debugPrint('❌ Error in grant permission: $e');
                  if (mounted) {
                    ScaffoldMessenger.of(context).hideCurrentSnackBar();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('Error: $e', style: GoogleFonts.inter()),
                        backgroundColor: Colors.red,
                        duration: const Duration(seconds: 3),
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade600,
                foregroundColor: const Color(0xFFFFFFFF),
              ),
              child: Text('Grant Permission', style: GoogleFonts.inter()),
            ),
          ],
        );
      },
    );
  }

  void _showWindowsLocationSettingsDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Enable Location on Windows',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold),
          ),
          content: Text(
            'On Windows, location access needs to be enabled in system settings:\n\n'
            '1. Open Windows Settings\n'
            '2. Go to Privacy & Security → Location\n'
            '3. Enable "Location services"\n'
            '4. Enable "Let apps access your location"\n'
            '5. Make sure this app has location permission\n\n'
            'After enabling, try again.',
            style: GoogleFonts.inter(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter()),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                // Open Windows location settings
                await openAppSettings();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade600,
                foregroundColor: const Color(0xFFFFFFFF),
              ),
              child: Text('Open Settings', style: GoogleFonts.inter()),
            ),
          ],
        );
      },
    );
  }

  void _showPermissionPermanentlyDeniedDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: Text(
            'Location Permission Denied',
            style: GoogleFonts.inter(fontWeight: FontWeight.bold),
          ),
          content: Text(
            'Location permission has been permanently denied. Please enable location permission in your device settings to use this feature.',
            style: GoogleFonts.inter(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Cancel', style: GoogleFonts.inter()),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                // Open app settings
                await openAppSettings();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.orange.shade600,
                foregroundColor: const Color(0xFFFFFFFF),
              ),
              child: Text('Open Settings', style: GoogleFonts.inter()),
            ),
          ],
        );
      },
    );
  }

  void _showAddAddressSheet({Map<String, dynamic>? addressToEdit}) {
    // Split address into two parts for the new design
    final fullAddress = (addressToEdit?['line1'] ?? addressToEdit?['address_line_1'] ?? '').toString();
    String doorNo = '';
    String apartmentRoad = '';
    
    // Try to split existing address (basic split - can be improved)
    if (fullAddress.isNotEmpty) {
      final parts = fullAddress.split(',').map((e) => e.trim()).toList();
      if (parts.length >= 2) {
        doorNo = parts[0];
        apartmentRoad = parts.sublist(1).join(', ');
      } else {
        apartmentRoad = fullAddress;
      }
    }
    
    final doorNoController = TextEditingController(text: doorNo);
    final apartmentRoadController = TextEditingController(text: apartmentRoad);
    final pinController = TextEditingController(text: addressToEdit?['pin_code'] ?? '');
    final isEditMode = addressToEdit != null;
    // Normalize state value to match dropdown items (case-insensitive)
    String? selectedState = _normalizeStateValue(addressToEdit?['state']);
    String? selectedCity = addressToEdit?['city'];
    String? selectedAddressType = addressToEdit?['address_type']; // No default - user must select
    
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => Theme(
        data: ThemeData(
          useMaterial3: false,
          primaryColor: const Color(0xFFD4AF37),
          colorScheme: ColorScheme.dark(
            primary: const Color(0xFFD4AF37),
            onPrimary: const Color(0xFFFFFFFF),
            onSurface: const Color(0xFFFFFFFF),
            surface: const Color(0xFF1F1F1F),
            background: const Color(0xFF1F1F1F),
          ),
          menuTheme: MenuThemeData(
            style: MenuStyle(
              backgroundColor: WidgetStateProperty.all(const Color(0xFF1F1F1F)),
              elevation: WidgetStateProperty.all(4),
            ),
          ),
          dropdownMenuTheme: DropdownMenuThemeData(
            menuStyle: MenuStyle(
              backgroundColor: WidgetStateProperty.all(const Color(0xFF1F1F1F)),
              elevation: WidgetStateProperty.all(4),
            ),
          ),
        ),
        child: StatefulBuilder(
          builder: (context, setDialogState) {
            // Get cities for selected state
            List<String> availableCities = selectedState != null 
                ? _getCitiesForState(selectedState!)
                : [];
            
            // Normalize city value to match dropdown items (case-insensitive)
            String? normalizedCity = selectedCity != null && availableCities.isNotEmpty
                ? _normalizeCityValue(selectedCity!, availableCities)
                : selectedCity;
            
            // If city is not in the list, add it (for edit mode)
            if (isEditMode && normalizedCity != null && selectedState != null) {
              if (!availableCities.contains(normalizedCity)) {
                availableCities = [normalizedCity, ...availableCities];
              }
            }
            
            // Use normalized city for dropdown value
            final currentCity = normalizedCity;
            
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Material(
                  color: const Color(0xFF1F1F1F),
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: EdgeInsets.only(
                      left: 20,
                      right: 20,
                      top: 20,
                      bottom: 20 + MediaQuery.of(ctx).viewInsets.bottom,
                    ),
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Address Details',
                                style: GoogleFonts.inter(fontSize: 20, fontWeight: FontWeight.w700, color: const Color(0xFFFFFFFF)),
                                textAlign: TextAlign.center,
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(ctx),
                              icon: const Icon(Icons.close, color: Color(0xFFFFFFFF)),
                            )
                          ],
                        ),
                        const SizedBox(height: 20),
                        // Door No/Flat/Block No
                        Text(
                          'Door No/Flat/Block No',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: doorNoController,
                          style: const TextStyle(color: Color(0xFFFFFFFF)),
                          decoration: InputDecoration(
                            hintText: 'e.g., 123, Flat 4B, Block A',
                            hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
                            ),
                            filled: true,
                            fillColor: const Color(0xFF2F2F2F),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Apartment/Road/Area
                        Row(
                          children: [
                            Text(
                              'Apartment/Road/Area',
                              style: GoogleFonts.inter(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: const Color(0xFFFFFFFF),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD4AF37).withOpacity(0.3),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                'Recommended',
                                style: GoogleFonts.inter(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFD4AF37),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: apartmentRoadController,
                          style: const TextStyle(color: Color(0xFFFFFFFF)),
                          decoration: InputDecoration(
                            hintText: 'e.g., ABC Apartments, Main Road, Are...',
                            hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
                            ),
                            filled: true,
                            fillColor: const Color(0xFF2F2F2F),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          ),
                        ),
                        const SizedBox(height: 16),
                        // Pincode
                        Text(
                          'Pincode',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: pinController,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          style: const TextStyle(color: Color(0xFFFFFFFF)),
                          decoration: InputDecoration(
                            hintText: 'Enter 6-digit pincode',
                            hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
                            ),
                            filled: true,
                            fillColor: const Color(0xFF2F2F2F),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            counterText: '',
                          ),
                          onChanged: (value) async {
                            if (value.length == 6) {
                              // Auto-detect state and city from pincode
                              try {
                                final response = await http.get(
                                  Uri.parse('https://api.postalpincode.in/pincode/$value'),
                                ).timeout(const Duration(seconds: 5));
                                
                                if (response.statusCode == 200) {
                                  final data = json.decode(response.body);
                                  if (data is List && data.isNotEmpty && data[0]['Status'] == 'Success') {
                                    final postOffices = data[0]['PostOffice'] as List;
                                    if (postOffices.isNotEmpty) {
                                      final firstOffice = postOffices[0] as Map<String, dynamic>;
                                      final apiState = firstOffice['State'] as String?;
                                      final district = firstOffice['District'] as String?;
                                      
                                      if (apiState != null) {
                                        // Normalize state name to match our state list
                                        final normalizedState = _normalizeStateValue(apiState);
                                        
                                        if (normalizedState != null) {
                                          setDialogState(() {
                                            selectedState = normalizedState;
                                            selectedCity = null; // Reset city when state changes
                                            
                                            // Get cities for the detected state
                                            final cities = _getCitiesForState(normalizedState);
                                            
                                            // Try to find matching city
                                            if (district != null && cities.isNotEmpty) {
                                              // Try exact match first (case-insensitive)
                                              final matchedCity = cities.firstWhere(
                                                (city) => city.toLowerCase() == district.toLowerCase(),
                                                orElse: () => cities.first, // Fallback to first city
                                              );
                                              selectedCity = matchedCity;
                                            }
                                          });
                                        }
                                      }
                                    }
                                  }
                                }
                              } catch (e) {
                                debugPrint('❌ Error detecting state/city from pincode: $e');
                                // Silently fail - user can still manually select state and city
                              }
                            } else if (value.isEmpty) {
                              // Reset if pincode is cleared
                              setDialogState(() {
                                selectedState = null;
                                selectedCity = null;
                              });
                            }
                          },
                        ),
                        const SizedBox(height: 16),
                        // State
                        Text(
                          'State',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: selectedState,
                          isExpanded: true,
                          style: const TextStyle(color: Color(0xFFFFFFFF)),
                          decoration: InputDecoration(
                            hintText: 'State will be auto-detected from pincode',
                            hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
                            ),
                            filled: true,
                            fillColor: const Color(0xFF2F2F2F),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          ),
                          dropdownColor: const Color(0xFF1F1F1F),
                          focusColor: Colors.transparent,
                          icon: const Icon(
                            Icons.arrow_drop_down,
                            color: Color(0xFFBDBDBD),
                          ),
                          borderRadius: BorderRadius.circular(8),
                          elevation: 4,
                          menuMaxHeight: 400,
                          selectedItemBuilder: (context) {
                            return _states.map((state) {
                              return Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  state,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    color: const Color(0xFFFFFFFF),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              );
                            }).toList();
                          },
                          items: _states.map((state) {
                            final isSelected = state == selectedState;
                            return DropdownMenuItem<String>(
                              value: state,
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                                decoration: BoxDecoration(
                                  color: isSelected ? const Color(0xFF2F2F2F) : Colors.transparent,
                                ),
                                child: Text(
                                  state,
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    color: const Color(0xFFFFFFFF),
                                    fontWeight: FontWeight.normal,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setDialogState(() {
                              selectedState = value;
                              selectedCity = null; // Reset city when state changes
                            });
                          },
                        ),
                        const SizedBox(height: 16),
                        // City
                        Text(
                          'City',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w500,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                          value: currentCity,
                          isExpanded: true,
                          style: const TextStyle(color: Color(0xFFFFFFFF)),
                          decoration: InputDecoration(
                            hintText: selectedState == null 
                                ? 'Select state first' 
                                : 'City will be auto-detected from pincode',
                            hintStyle: const TextStyle(color: Color(0xFFBDBDBD)),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFF2F2F2F)),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
                            ),
                            filled: true,
                            fillColor: const Color(0xFF2F2F2F),
                            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                          ),
                          dropdownColor: const Color(0xFF1F1F1F),
                          focusColor: Colors.transparent,
                          icon: const Icon(
                            Icons.arrow_drop_down,
                            color: Color(0xFFBDBDBD),
                          ),
                          borderRadius: BorderRadius.circular(8),
                          elevation: 4,
                          menuMaxHeight: 400,
                          selectedItemBuilder: (context) {
                            return availableCities.map((city) {
                              return Align(
                                alignment: AlignmentDirectional.centerStart,
                                child: Text(
                                  city,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    color: const Color(0xFFFFFFFF),
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              );
                            }).toList();
                          },
                          items: availableCities.map((city) {
                            final isSelected = city == currentCity;
                            return DropdownMenuItem<String>(
                              value: city,
                              child: Container(
                                width: double.infinity,
                                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
                                decoration: BoxDecoration(
                                  color: isSelected ? const Color(0xFF2F2F2F) : Colors.transparent,
                                ),
                                child: Text(
                                  city,
                                  style: GoogleFonts.inter(
                                    fontSize: 16,
                                    color: const Color(0xFFFFFFFF),
                                    fontWeight: FontWeight.normal,
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: selectedState != null
                              ? (value) {
                                  setDialogState(() {
                                    selectedCity = value;
                                  });
                                }
                              : null,
                        ),
                        const SizedBox(height: 24),
                        // Address Type Selection
                        Text(
                          'Address Type',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _buildAddressTypeChip(
                                'Home',
                                'home',
                                selectedAddressType,
                                Icons.home,
                                const Color(0xFFD4AF37),
                                () {
                                  setDialogState(() {
                                    selectedAddressType = 'home';
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildAddressTypeChip(
                                'Work',
                                'work',
                                selectedAddressType,
                                Icons.work,
                                const Color(0xFFD4AF37),
                                () {
                                  setDialogState(() {
                                    selectedAddressType = 'work';
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildAddressTypeChip(
                                'Other',
                                'other',
                                selectedAddressType,
                                Icons.location_on,
                                const Color(0xFFD4AF37),
                                () {
                                  setDialogState(() {
                                    selectedAddressType = 'other';
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 32),
                        SizedBox(
                          width: double.infinity,
                          height: 50,
                          child: ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFD4AF37),
                              foregroundColor: const Color(0xFFFFFFFF),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            onPressed: () async {
                              // Combine door no and apartment/road into full address
                              final doorNo = doorNoController.text.trim();
                              final apartmentRoad = apartmentRoadController.text.trim();
                              final addressLine1 = doorNo.isNotEmpty && apartmentRoad.isNotEmpty
                                  ? '$doorNo, $apartmentRoad'
                                  : doorNo.isNotEmpty
                                      ? doorNo
                                      : apartmentRoad;
                              final city = currentCity ?? selectedCity ?? '';
                              final state = selectedState ?? '';
                              final pinCode = pinController.text.trim();
                              
                              if (addressLine1.isEmpty || city.isEmpty || state.isEmpty || pinCode.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Please enter all required fields including PIN Code')),
                                );
                                return;
                              }
                              
                              if (selectedAddressType == null) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Please select an address type (Home, Work, or Other)')),
                                );
                                return;
                              }
                              
                              if (pinCode.length != 6) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('PIN Code must be 6 digits')),
                                );
                                return;
                              }
                              
                              // Check for duplicate address (only when adding new, not editing)
                              if (!isEditMode) {
                                // Reload addresses from database to ensure we have the latest data
                                await _loadSavedAddresses();
                                
                                final isDuplicate = _checkDuplicateAddress(
                                  addressLine1: addressLine1,
                                  city: city,
                                  state: state,
                                  pinCode: pinCode,
                                );
                                
                                if (isDuplicate) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('This address already exists in your saved addresses'),
                                      backgroundColor: Colors.orange,
                                      duration: Duration(seconds: 3),
                                    ),
                                  );
                                  return;
                                }
                              }
                              
                              try {
                                // Show loading indicator
                                if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Row(
                                        children: [
                                          const SizedBox(
                                            width: 20,
                                            height: 20,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                                            ),
                                          ),
                                          const SizedBox(width: 12),
                                          Text(isEditMode ? 'Updating address...' : 'Saving address...'),
                                        ],
                                      ),
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                }
                                
                                final addressData = {
                                  'address_type': selectedAddressType,
                                  'address_line_1': addressLine1,
                                  'address_line_2': '',
                                  'city': city,
                                  'state': state,
                                  'country': 'India',
                                  'postal_code': pinCode,
                                  'is_default': isEditMode 
                                      ? (addressToEdit?['is_default'] ?? false)
                                      : false, // Don't automatically set new addresses as default
                                };
                                
                                if (isEditMode) {
                                  // Update existing address
                                  final addressId = addressToEdit!['id'] as String;
                                  await _locationService.updateAddress(addressId, addressData);
                                } else {
                                  // Save new address
                                  await _locationService.saveAddress(addressData);
                                }
                                
                                if (mounted) {
                                  try {
                                  Navigator.pop(ctx);
                                  } catch (e) {
                                    // Dialog context may have been disposed, ignore
                                  }
                                  // Reload addresses from Supabase
                                  await _loadSavedAddresses();
                                  
                                  if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(isEditMode 
                                          ? 'Address updated successfully' 
                                          : 'Address saved successfully to your account'),
                                      backgroundColor: Colors.green,
                                      duration: const Duration(seconds: 2),
                                    ),
                                  );
                                  }
                                }
                              } catch (e) {
                                if (mounted) {
                                  try {
                                  Navigator.pop(ctx);
                                  } catch (popError) {
                                    // Dialog context may have been disposed, ignore
                                  }
                                  if (mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('Failed to ${isEditMode ? 'update' : 'save'} address: ${e.toString()}'),
                                      backgroundColor: Colors.red,
                                      duration: const Duration(seconds: 3),
                                    ),
                                  );
                                }
                                }
                              }
                            },
                            child: Text(
                              'Save Address',
                              style: GoogleFonts.inter(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Future<void> _editAddress(Map<String, dynamic> address) async {
    // Find the full address details from saved addresses
    final fullAddress = _savedAddresses.firstWhere(
      (addr) => addr['id'] == address['id'],
      orElse: () => address,
    );
    
    // Prepare address data for editing
    final addressData = {
      'id': fullAddress['id'],
      'line1': fullAddress['line1'] ?? '',
      'city': fullAddress['city'] ?? '',
      'state': fullAddress['state'] ?? '',
      'pin_code': fullAddress['pin_code'] ?? '',
      'address_type': fullAddress['address_type'] ?? 'home',
      'is_default': fullAddress['is_default'] ?? false,
    };
    
    _showAddAddressSheet(addressToEdit: addressData);
  }

  Widget _buildSavedAddressCard(Map<String, dynamic> address) {
    // Build address string from available fields
    final line1 = address['line1'] ?? '';
    final city = address['city'] ?? '';
    final state = address['state'] ?? '';
    final pinCode = address['pin_code'] ?? '';
    final country = address['country'] ?? '';
    final isDefault = address['is_default'] == true;
    
    // Build full address string
    final fullAddress = [
      if (line1.isNotEmpty) line1,
      if (city.isNotEmpty) city,
      if (pinCode.isNotEmpty) pinCode,
      if (state.isNotEmpty) state,
      if (country.isNotEmpty && country != 'India') country,
    ].where((e) => e.toString().isNotEmpty).join(', ');
    
    // Get address type - check multiple possible field names
    final addressType = address['address_type'] ?? 
                        address['addressType'] ?? 
                        'home';
    
    // Debug: Print address type to verify it's being read
    debugPrint('Address type for ${address['id']}: $addressType (from field: ${address['address_type']})');
    
    final addressTitle = addressType == 'home' 
        ? 'Home' 
        : addressType == 'work' 
            ? 'Work' 
            : 'Other';
    
    return _buildAddressCard(
      {
        'id': address['id'],
        'title': addressTitle,
        'address': fullAddress.isNotEmpty ? fullAddress : 'No address details',
        'icon': addressType == 'home' 
            ? Icons.home 
            : addressType == 'work' 
                ? Icons.work 
                : Icons.location_on,
        'isSelected': isDefault,
      },
      isSaved: true,
    );
  }

  Future<void> _deleteAddress(String addressId) async {
    // Show confirmation dialog
    final confirmDelete = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Address'),
        content: const Text('Are you sure you want to delete this address? If this address is used in any orders, they will be automatically updated to use another address.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(
              foregroundColor: Colors.red,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmDelete != true) return;

    // Show loading indicator
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              SizedBox(width: 12),
              Text('Deleting address and updating orders...'),
            ],
          ),
          duration: Duration(seconds: 2),
        ),
      );
    }

    try {
      await _locationService.deleteAddress(addressId);
      if (mounted) {
        _loadSavedAddresses(); // Reload addresses
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Address deleted successfully. Orders have been updated to use another address.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        final errorMessage = e.toString();
        debugPrint('❌ Delete address error: $errorMessage');
        String userFriendlyMessage;
        
        // Check for specific error messages
        if (errorMessage.contains('only address')) {
          userFriendlyMessage = 'Cannot delete address: This is your only address and it is associated with existing orders. Please add another address first.';
        } else if (errorMessage.contains('failed to update orders')) {
          userFriendlyMessage = 'Cannot delete address: Failed to update associated orders. Please try again.';
        } else if (errorMessage.contains('associated with existing orders') ||
            errorMessage.contains('foreign key constraint') ||
            errorMessage.contains('orders_address_id_fkey')) {
          userFriendlyMessage = 'Cannot delete address: This address is associated with existing orders. Please try again or contact support.';
        } else if (errorMessage.contains('not authenticated') || errorMessage.contains('authentication')) {
          userFriendlyMessage = 'Authentication error. Please log in again.';
        } else {
          // Show the actual error for debugging, but make it user-friendly
          userFriendlyMessage = 'Failed to delete address: ${errorMessage.length > 100 ? errorMessage.substring(0, 100) + "..." : errorMessage}';
        }
        
        ScaffoldMessenger.of(context).hideCurrentSnackBar();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(userFriendlyMessage),
            backgroundColor: Colors.orange,
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'OK',
              textColor: const Color(0xFFFFFFFF),
              onPressed: () {},
            ),
          ),
        );
      }
    }
  }

  Future<void> _setDefaultAddress(String addressId) async {
    try {
      await _locationService.setDefaultAddress(addressId);
      if (mounted) {
        _loadSavedAddresses(); // Reload addresses
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Default address updated'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to set default address: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _detectStateCityFromPincode(
    String pincode,
    StateSetter setDialogState,
    void Function(String) onStateDetected,
    void Function(String) onCityDetected,
    String? currentState,
    List<String> availableCities,
  ) async {
    if (pincode.length != 6) return;
    
    try {
      // Use postalpincode.in API to get state and city
      final response = await http.get(
        Uri.parse('https://api.postalpincode.in/pincode/$pincode'),
      ).timeout(const Duration(seconds: 5));
      
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data is List && data.isNotEmpty && data[0]['Status'] == 'Success') {
          final postOffices = data[0]['PostOffice'] as List;
          if (postOffices.isNotEmpty) {
            final firstOffice = postOffices[0] as Map<String, dynamic>;
            final state = firstOffice['State'] as String?;
            final district = firstOffice['District'] as String?;
            
            if (state != null) {
              // Normalize state name to match our state list
              final normalizedState = _normalizeStateValue(state);
              
              if (normalizedState != null) {
                setDialogState(() {
                  onStateDetected(normalizedState);
                  
                  // Try to find matching city
                  if (district != null) {
                    final cities = _getCitiesForState(normalizedState);
                    if (cities.isNotEmpty) {
                      // Try exact match first (case-insensitive)
                      final matchedCity = cities.firstWhere(
                        (city) => city.toLowerCase() == district.toLowerCase(),
                        orElse: () => cities.first, // Fallback to first city
                      );
                      onCityDetected(matchedCity);
                    } else if (district.isNotEmpty) {
                      // If no cities in our list, use the district from API
                      onCityDetected(district);
                    }
                  }
                });
                return;
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint('❌ Error detecting state/city from pincode: $e');
      // Silently fail - user can still manually select state and city
    }
  }

  Widget _buildAddressTypeChip(
    String label,
    String value,
    String? selectedValue,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    final isSelected = selectedValue == value;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.2) : const Color(0xFF2F2F2F),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? color : const Color(0xFF2F2F2F),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: isSelected ? color : const Color(0xFFBDBDBD),
              size: 24,
            ),
            const SizedBox(height: 8),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 14,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                color: isSelected ? color : const Color(0xFFBDBDBD),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Check if an address already exists in saved addresses
  /// Compares address line, city, state, and PIN code (case-insensitive)
  bool _checkDuplicateAddress({
    required String addressLine1,
    required String city,
    required String state,
    required String pinCode,
  }) {
    for (final savedAddress in _savedAddresses) {
      final savedLine1 = (savedAddress['line1'] ?? savedAddress['address_line_1'] ?? '').toString().trim();
      final savedCity = (savedAddress['city'] ?? '').toString().trim();
      final savedState = (savedAddress['state'] ?? '').toString().trim();
      final savedPinCode = (savedAddress['pin_code'] ?? savedAddress['postal_code'] ?? '').toString().trim();
      
      // Normalize strings for comparison (case-insensitive, trim whitespace)
      final normalizedLine1 = addressLine1.toLowerCase().trim();
      final normalizedCity = city.toLowerCase().trim();
      final normalizedState = state.toLowerCase().trim();
      final normalizedPinCode = pinCode.trim();
      
      final normalizedSavedLine1 = savedLine1.toLowerCase().trim();
      final normalizedSavedCity = savedCity.toLowerCase().trim();
      final normalizedSavedState = savedState.toLowerCase().trim();
      final normalizedSavedPinCode = savedPinCode.trim();
      
      // Check if all fields match
      if (normalizedLine1 == normalizedSavedLine1 &&
          normalizedCity == normalizedSavedCity &&
          normalizedState == normalizedSavedState &&
          normalizedPinCode == normalizedSavedPinCode) {
        return true; // Duplicate found
      }
    }
    
    return false; // No duplicate found
  }
}
