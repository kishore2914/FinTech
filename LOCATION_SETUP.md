# Location Services Setup Guide

This guide explains how to set up location services for the Jewel Finance app.

## Features Implemented

### 🎯 **Location Functionality**
- **Current Location Detection**: Users can get their current location with GPS
- **Address Management**: Users can add, edit, and delete multiple addresses
- **Default Address**: Users can set a default address for quick access
- **Location Selection**: Clickable location selector in the header
- **Supabase Integration**: All addresses are stored in Supabase database

### 📱 **User Experience**
- **One-Tap Location**: Get current location instantly
- **Address Types**: Home, Work, and Other address types
- **Visual Feedback**: Loading states and success/error messages
- **Modern UI**: Bottom sheet modals and clean interface

## Setup Instructions

### 1. **Database Setup**
Run the SQL schema in your Supabase project:

```sql
-- Execute the contents of supabase_schema.sql in your Supabase SQL editor
```

### 2. **Permissions Setup**

#### Android (android/app/src/main/AndroidManifest.xml)
```xml
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
```

#### iOS (ios/Runner/Info.plist)
```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>This app needs location access to provide location-based services.</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
<string>This app needs location access to provide location-based services.</string>
```

### 3. **Dependencies Added**
- `geolocator: ^10.1.0` - For GPS location access
- `geocoding: ^2.1.1` - For address reverse geocoding

## How It Works

### 🔄 **Location Flow**
1. **User clicks location in header** → Opens location options modal
2. **"Use Current Location"** → Gets GPS coordinates and reverse geocodes to address
3. **"Manage Addresses"** → Opens full address management screen
4. **Save location** → Stores in Supabase with user ID

### 🗄️ **Database Schema**
```sql
user_addresses (
    id UUID PRIMARY KEY,
    user_id UUID REFERENCES auth.users(id),
    address_type VARCHAR(20), -- 'home', 'work', 'other'
    address_line_1 TEXT,
    address_line_2 TEXT,
    city VARCHAR(100),
    state VARCHAR(100),
    country VARCHAR(100),
    postal_code VARCHAR(20),
    latitude DECIMAL(10, 8),
    longitude DECIMAL(11, 8),
    is_default BOOLEAN,
    created_at TIMESTAMP,
    updated_at TIMESTAMP
)
```

### 🔐 **Security**
- Row Level Security (RLS) enabled
- Users can only access their own addresses
- Automatic timestamp updates
- Secure location data storage

## Usage Examples

### **Get Current Location**
```dart
final locationService = LocationService();
final location = await locationService.getCurrentLocation();
```

### **Save Address**
```dart
final addressData = {
  'address_type': 'home',
  'address_line_1': '123 Main Street',
  'city': 'Mumbai',
  'state': 'Maharashtra',
  'country': 'India',
  'latitude': 19.0760,
  'longitude': 72.8777,
  'is_default': true,
};
await locationService.saveAddress(addressData);
```

### **Get User Addresses**
```dart
final addresses = await locationService.getUserAddresses();
```

## Error Handling

The location service handles various error scenarios:
- **Permission denied**: Shows user-friendly error message
- **Location services disabled**: Prompts user to enable location
- **Network errors**: Graceful fallback with error messages
- **Invalid coordinates**: Validation and error handling

## UI Components

### **Location Selector (Header)**
- Shows current default address
- Clickable to open location options
- Displays "SELECT LOCATION" if no address set

### **Location Options Modal**
- "Use Current Location" button
- "Manage Addresses" button
- Clean bottom sheet design

### **Address Management Screen**
- List of all saved addresses
- Add new address functionality
- Edit/delete existing addresses
- Set default address
- Current location integration

## Testing

### **Test Location Services**
1. Enable location services on device
2. Grant location permissions to app
3. Test current location detection
4. Test address saving and retrieval
5. Test default address functionality

### **Test Error Scenarios**
1. Disable location services
2. Deny location permissions
3. Test with poor GPS signal
4. Test network connectivity issues

## Troubleshooting

### **Common Issues**
1. **Location not detected**: Check device GPS and permissions
2. **Address not saving**: Verify Supabase connection and RLS policies
3. **Permission denied**: Guide user to app settings to enable location
4. **Poor accuracy**: Use high accuracy mode in location settings

### **Debug Steps**
1. Check device location services are enabled
2. Verify app has location permissions
3. Test with different location accuracy settings
4. Check Supabase logs for database errors
5. Verify network connectivity

## Future Enhancements

- **Location History**: Track location changes over time
- **Geofencing**: Location-based notifications
- **Address Validation**: Verify address accuracy
- **Location Sharing**: Share location with others
- **Offline Support**: Cache addresses for offline use








