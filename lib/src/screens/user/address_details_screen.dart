import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../services/location_service.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';

class AddressDetailsScreen extends StatefulWidget {
  const AddressDetailsScreen({super.key});

  @override
  State<AddressDetailsScreen> createState() => _AddressDetailsScreenState();
}

class _AddressDetailsScreenState extends State<AddressDetailsScreen> {
  final _formKey = GlobalKey<FormState>();
  final _doorNoController = TextEditingController();
  final _apartmentController = TextEditingController();
  final _pincodeController = TextEditingController();
  
  final LocationService _locationService = LocationService();
  
  String? _selectedState;
  String? _selectedCity;
  String _selectedAddressType = 'home'; // Default to 'home', but user can change
  bool _isLoadingPincode = false;
  bool _isSaving = false;
  Map<String, dynamic>? _locationData;
  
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

  // Pincode to State/City mapping (first 1-2 digits of pincode)
  final Map<String, Map<String, String>> _pincodeMapping = {
    '11': {'state': 'Delhi', 'city': 'New Delhi'},
    '12': {'state': 'Haryana', 'city': 'Faridabad'},
    '13': {'state': 'Haryana', 'city': 'Gurgaon'},
    '14': {'state': 'Punjab', 'city': 'Chandigarh'},
    '15': {'state': 'Himachal Pradesh', 'city': 'Shimla'},
    '16': {'state': 'Punjab', 'city': 'Ludhiana'},
    '17': {'state': 'Himachal Pradesh', 'city': 'Dharamshala'},
    '18': {'state': 'Jammu and Kashmir', 'city': 'Srinagar'},
    '19': {'state': 'Jammu and Kashmir', 'city': 'Jammu'},
    '20': {'state': 'Uttar Pradesh', 'city': 'Lucknow'},
    '21': {'state': 'Uttar Pradesh', 'city': 'Kanpur'},
    '22': {'state': 'Uttar Pradesh', 'city': 'Agra'},
    '23': {'state': 'Uttar Pradesh', 'city': 'Varanasi'},
    '24': {'state': 'Uttar Pradesh', 'city': 'Allahabad'},
    '25': {'state': 'Uttar Pradesh', 'city': 'Meerut'},
    '26': {'state': 'Uttar Pradesh', 'city': 'Ghaziabad'},
    '27': {'state': 'Uttar Pradesh', 'city': 'Noida'},
    '28': {'state': 'Uttar Pradesh', 'city': 'Bareilly'},
    '30': {'state': 'Rajasthan', 'city': 'Jaipur'},
    '31': {'state': 'Rajasthan', 'city': 'Jodhpur'},
    '32': {'state': 'Rajasthan', 'city': 'Kota'},
    '33': {'state': 'Rajasthan', 'city': 'Bikaner'},
    '34': {'state': 'Rajasthan', 'city': 'Ajmer'},
    '36': {'state': 'Gujarat', 'city': 'Ahmedabad'},
    '37': {'state': 'Gujarat', 'city': 'Surat'},
    '38': {'state': 'Gujarat', 'city': 'Vadodara'},
    '39': {'state': 'Gujarat', 'city': 'Rajkot'},
    '40': {'state': 'Maharashtra', 'city': 'Mumbai'},
    '41': {'state': 'Maharashtra', 'city': 'Pune'},
    '42': {'state': 'Maharashtra', 'city': 'Nagpur'},
    '43': {'state': 'Maharashtra', 'city': 'Nashik'},
    '44': {'state': 'Maharashtra', 'city': 'Aurangabad'},
    '45': {'state': 'Madhya Pradesh', 'city': 'Indore'},
    '46': {'state': 'Madhya Pradesh', 'city': 'Bhopal'},
    '47': {'state': 'Madhya Pradesh', 'city': 'Gwalior'},
    '48': {'state': 'Madhya Pradesh', 'city': 'Jabalpur'},
    '49': {'state': 'Chhattisgarh', 'city': 'Raipur'},
    '50': {'state': 'Telangana', 'city': 'Hyderabad'},
    '51': {'state': 'Andhra Pradesh', 'city': 'Visakhapatnam'},
    '52': {'state': 'Andhra Pradesh', 'city': 'Vijayawada'},
    '56': {'state': 'Karnataka', 'city': 'Bangalore'},
    '57': {'state': 'Karnataka', 'city': 'Mysore'},
    '58': {'state': 'Karnataka', 'city': 'Hubli'},
    '59': {'state': 'Karnataka', 'city': 'Mangalore'},
    '60': {'state': 'Tamil Nadu', 'city': 'Chennai'},
    '61': {'state': 'Tamil Nadu', 'city': 'Coimbatore'},
    '62': {'state': 'Tamil Nadu', 'city': 'Madurai'},
    '63': {'state': 'Tamil Nadu', 'city': 'Tiruchirappalli'},
    '64': {'state': 'Tamil Nadu', 'city': 'Salem'},
    '67': {'state': 'Kerala', 'city': 'Kochi'},
    '68': {'state': 'Kerala', 'city': 'Thiruvananthapuram'},
    '69': {'state': 'Kerala', 'city': 'Kozhikode'},
    '70': {'state': 'West Bengal', 'city': 'Kolkata'},
    '71': {'state': 'West Bengal', 'city': 'Howrah'},
    '73': {'state': 'Odisha', 'city': 'Bhubaneswar'},
    '74': {'state': 'Odisha', 'city': 'Cuttack'},
    '75': {'state': 'Assam', 'city': 'Guwahati'},
    '79': {'state': 'Bihar', 'city': 'Patna'},
    '80': {'state': 'Bihar', 'city': 'Gaya'},
    '81': {'state': 'Jharkhand', 'city': 'Ranchi'},
    '82': {'state': 'Jharkhand', 'city': 'Jamshedpur'},
    '83': {'state': 'Jharkhand', 'city': 'Dhanbad'},
  };

  List<String> get _states => _stateCitiesMap.keys.toList();
  
  List<String> _getCitiesForState(String state) {
    return _stateCitiesMap[state] ?? [];
  }

  @override
  void initState() {
    super.initState();
    // Get location data from arguments
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final args = ModalRoute.of(context)?.settings.arguments as Map<String, dynamic>?;
      if (args != null) {
        setState(() {
          _locationData = args['locationData'] as Map<String, dynamic>?;
          if (_locationData != null) {
            // Pre-fill pincode if available
            final postalCode = _locationData!['postal_code'] ?? '';
            if (postalCode.isNotEmpty) {
              _pincodeController.text = postalCode;
              _detectStateCityFromPincode(postalCode);
            }
            // Pre-fill state and city if available
            _selectedState = _locationData!['state'] as String?;
            _selectedCity = _locationData!['city'] as String?;
          }
        });
      }
    });
    
    _pincodeController.addListener(_onPincodeChanged);
  }

  @override
  void dispose() {
    _doorNoController.dispose();
    _apartmentController.dispose();
    _pincodeController.removeListener(_onPincodeChanged);
    _pincodeController.dispose();
    super.dispose();
  }

  void _onPincodeChanged() {
    final pincode = _pincodeController.text.trim();
    if (pincode.length == 6) {
      _detectStateCityFromPincode(pincode);
    } else if (pincode.length < 6) {
      // Reset if pincode is incomplete
      setState(() {
        _selectedState = null;
        _selectedCity = null;
      });
    }
  }

  Future<void> _detectStateCityFromPincode(String pincode) async {
    if (pincode.length != 6) return;
    
    setState(() {
      _isLoadingPincode = true;
    });

    try {
      // Try API first
      try {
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
              
              if (state != null && district != null) {
                setState(() {
                  _selectedState = state;
                  // Try to find matching city in our list
                  final cities = _getCitiesForState(state);
                  if (cities.isNotEmpty) {
                    // Try exact match first
                    String? matchedCity = cities.firstWhere(
                      (city) => city.toLowerCase() == district.toLowerCase(),
                      orElse: () => cities.first,
                    );
                    _selectedCity = matchedCity;
                  } else {
                    _selectedCity = district;
                  }
                  _isLoadingPincode = false;
                });
                return;
              }
            }
          }
        }
      } catch (e) {
        debugPrint('API lookup failed: $e');
      }
      
      // Fallback to local mapping
      final prefix = pincode.substring(0, 2);
      final mapping = _pincodeMapping[prefix];
      
      if (mapping != null) {
        setState(() {
          _selectedState = mapping['state'];
          _selectedCity = mapping['city'];
          _isLoadingPincode = false;
        });
      } else {
        // If no mapping found, keep existing values or use location data
        setState(() {
          if (_locationData != null) {
            _selectedState = _locationData!['state'] as String?;
            _selectedCity = _locationData!['city'] as String?;
          }
          _isLoadingPincode = false;
        });
      }
    } catch (e) {
      debugPrint('Error detecting state/city from pincode: $e');
      setState(() {
        _isLoadingPincode = false;
      });
    }
  }

  Future<void> _saveAddress() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      // Build full address line 1
      final addressParts = [
        _doorNoController.text.trim(),
        _apartmentController.text.trim(),
      ].where((part) => part.isNotEmpty).toList();
      
      final addressLine1 = addressParts.isNotEmpty 
          ? addressParts.join(', ')
          : (_locationData?['street'] ?? _locationData?['name'] ?? '');

      final addressData = {
        'address_type': _selectedAddressType,
        'address_line_1': addressLine1,
        'address_line_2': '',
        'city': _selectedCity ?? '',
        'state': _selectedState ?? '',
        'country': _locationData?['country'] ?? 'India',
        'postal_code': _pincodeController.text.trim(),
        'pin_code': _pincodeController.text.trim(),
        'is_default': true, // Set as default since it's from current location
      };

      await _locationService.saveAddress(addressData);

      if (mounted) {
        Navigator.pop(context, true); // Return true to indicate success
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Address saved successfully'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Failed to save address: $e'),
            backgroundColor: Colors.red,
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
          'Address Details',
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
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Location preview
              if (_locationData != null) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFFD4AF37).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFD4AF37).withOpacity(0.5)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.location_on, color: Color(0xFFD4AF37)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _locationData!['address'] ?? 'Current Location',
                          style: GoogleFonts.inter(
                            fontSize: 14,
                            color: const Color(0xFFFFFFFF),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
              
              // Door No/Flat/Block No
              Text(
                'Door No/Flat/Block No',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _doorNoController,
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
                ),
              ),
              const SizedBox(height: 20),
              
              // Apartment/Road/Area (Recommended)
              Row(
                children: [
                  Text(
                    'Apartment/Road/Area',
                    style: GoogleFonts.inter(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFFFFFFF),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD4AF37).withOpacity(0.3),
                      borderRadius: BorderRadius.circular(8),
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
              TextFormField(
                controller: _apartmentController,
                style: const TextStyle(color: Color(0xFFFFFFFF)),
                decoration: InputDecoration(
                  hintText: 'e.g., ABC Apartments, Main Road, Area Name',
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
                ),
              ),
              const SizedBox(height: 20),
              
              // Pincode
              Text(
                'Pincode',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _pincodeController,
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
                  counterText: '',
                  suffixIcon: _isLoadingPincode
                      ? const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFD4AF37)),
                            ),
                          ),
                        )
                      : null,
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter pincode';
                  }
                  if (value.length != 6) {
                    return 'Pincode must be 6 digits';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              
              // State (Auto-detected)
              Text(
                'State',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                value: _selectedState,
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
                ),
                dropdownColor: const Color(0xFF1F1F1F),
                icon: const Icon(Icons.arrow_drop_down, color: Color(0xFFBDBDBD)),
                items: _states.map((state) {
                  return DropdownMenuItem<String>(
                    value: state,
                    child: Text(state, style: const TextStyle(color: Color(0xFFFFFFFF))),
                  );
                }).toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedState = value;
                    _selectedCity = null; // Reset city when state changes
                  });
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Please select state';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),
              
              // City (Auto-detected)
              Text(
                'City',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
              const SizedBox(height: 8),
              _selectedState != null && _selectedCity != null && !_getCitiesForState(_selectedState!).contains(_selectedCity)
                  ? TextFormField(
                      initialValue: _selectedCity,
                      style: const TextStyle(color: Color(0xFFFFFFFF)),
                      onChanged: (value) {
                        setState(() {
                          _selectedCity = value;
                        });
                      },
                      decoration: InputDecoration(
                        hintText: 'City will be auto-detected from pincode',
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
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) {
                          return 'Please enter city';
                        }
                        return null;
                      },
                    )
                  : DropdownButtonFormField<String>(
                      value: _selectedCity,
                      isExpanded: true,
                      style: const TextStyle(color: Color(0xFFFFFFFF)),
                      decoration: InputDecoration(
                        hintText: _selectedState == null 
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
                      ),
                      dropdownColor: const Color(0xFF1F1F1F),
                      icon: const Icon(Icons.arrow_drop_down, color: Color(0xFFBDBDBD)),
                      items: _selectedState != null
                          ? _getCitiesForState(_selectedState!).map((city) {
                              return DropdownMenuItem<String>(
                                value: city,
                                child: Text(city, style: const TextStyle(color: Color(0xFFFFFFFF))),
                              );
                            }).toList()
                          : [],
                      onChanged: _selectedState != null
                          ? (value) {
                              setState(() {
                                _selectedCity = value;
                              });
                            }
                          : null,
                      validator: (value) {
                        if (value == null || value.isEmpty) {
                          return 'Please select city';
                        }
                        return null;
                      },
                    ),
              const SizedBox(height: 20),
              
              // Address Type Selection
              Text(
                'Address Type',
                style: GoogleFonts.inter(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFFFFFFFF),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _buildAddressTypeChip(
                      'Home',
                      'home',
                      _selectedAddressType,
                      Icons.home,
                      const Color(0xFFD4AF37),
                      () {
                        setState(() {
                          _selectedAddressType = 'home';
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildAddressTypeChip(
                      'Work',
                      'work',
                      _selectedAddressType,
                      Icons.work,
                      const Color(0xFFD4AF37),
                      () {
                        setState(() {
                          _selectedAddressType = 'work';
                        });
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildAddressTypeChip(
                      'Other',
                      'other',
                      _selectedAddressType,
                      Icons.location_on,
                      const Color(0xFFD4AF37),
                      () {
                        setState(() {
                          _selectedAddressType = 'other';
                        });
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 32),
              
              // Save Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSaving ? null : _saveAddress,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFD4AF37),
                    foregroundColor: const Color(0xFFFFFFFF),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        )
                      : Text(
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
    );
  }

  Widget _buildAddressTypeChip(
    String label,
    String value,
    String selectedValue,
    IconData icon,
    Color color,
    VoidCallback onTap,
  ) {
    final isSelected = selectedValue == value;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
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
              size: 20,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: GoogleFonts.inter(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                color: isSelected ? color : const Color(0xFFBDBDBD),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

