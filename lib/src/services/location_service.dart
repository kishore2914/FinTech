import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:geocoding/geocoding.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

enum LocationErrorType {
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  unknown,
}

class LocationServiceException implements Exception {
  final String message;
  final LocationErrorType type;

  LocationServiceException(this.message, this.type);

  @override
  String toString() => message;
}

class LocationService {
  static final LocationService _instance = LocationService._internal();
  factory LocationService() => _instance;
  LocationService._internal();

  final SupabaseClient _supabase = Supabase.instance.client;

  /// Get current location with permission handling
  Future<Map<String, dynamic>?> getCurrentLocation() async {
    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        throw LocationServiceException(
          'Location services are disabled. Please enable location services in your device settings.',
          LocationErrorType.serviceDisabled,
        );
      }

      // Check location permissions
      LocationPermission permission = await Geolocator.checkPermission();
      
      if (permission == LocationPermission.denied) {
        // Request permission with a more user-friendly approach
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          throw LocationServiceException(
            'Location permission is required to get your current location. Please grant location permission to continue.',
            LocationErrorType.permissionDenied,
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        throw LocationServiceException(
          'Location permission has been permanently denied. Please enable location permission in your device settings to use this feature.',
          LocationErrorType.permissionDeniedForever,
        );
      }

      if (permission == LocationPermission.whileInUse || permission == LocationPermission.always) {
        // Get current position with better error handling
        Position position = await Geolocator.getCurrentPosition(
          desiredAccuracy: LocationAccuracy.high,
          timeLimit: const Duration(seconds: 15),
        );

        // Get address from coordinates
        List<Placemark> placemarks = await placemarkFromCoordinates(
          position.latitude,
          position.longitude,
        );

        if (placemarks.isNotEmpty) {
          Placemark place = placemarks[0];
          return {
            'latitude': position.latitude,
            'longitude': position.longitude,
            'address': _formatAddress(place),
            'city': place.locality ?? place.administrativeArea ?? 'Unknown',
            'state': place.administrativeArea ?? 'Unknown',
            'country': place.country ?? 'Unknown',
            'postal_code': place.postalCode ?? '',
            'timestamp': DateTime.now().toIso8601String(),
          };
        }
      }

      return null;
    } catch (e) {
      if (e is LocationServiceException) {
        rethrow;
      } else {
        throw LocationServiceException(
          'Unable to get your current location. Please check your internet connection and try again.',
          LocationErrorType.unknown,
        );
      }
    }
  }

  /// Check if location permission is granted
  Future<bool> hasLocationPermission() async {
    LocationPermission permission = await Geolocator.checkPermission();
    return permission == LocationPermission.whileInUse || permission == LocationPermission.always;
  }

  /// Request location permission
  Future<LocationPermission> requestLocationPermission() async {
    return await Geolocator.requestPermission();
  }

  /// Check if user is authenticated
  bool isUserAuthenticated() {
    final session = _supabase.auth.currentSession;
    return session != null && _supabase.auth.currentUser != null;
  }

  /// Get current user ID from local session (since we're using local auth)
  Future<String?> getCurrentUserId() async {
    try {
      // Try to get from local session first (since we're using local auth)
      final prefs = await SharedPreferences.getInstance();
      final userJson = prefs.getString('current_user');
      if (userJson != null) {
        final userData = jsonDecode(userJson);
        final userId = userData['id'] as String?;
        debugPrint('Got user ID from local session: $userId');
        return userId;
      }
      debugPrint('No user found in local session');
      return null;
    } catch (e) {
      debugPrint('Error getting current user ID: $e');
      return null;
    }
  }

  /// Format address from placemark
  String _formatAddress(Placemark place) {
    List<String> addressParts = [];
    
    if (place.street != null && place.street!.isNotEmpty) {
      addressParts.add(place.street!);
    }
    if (place.locality != null && place.locality!.isNotEmpty) {
      addressParts.add(place.locality!);
    }
    if (place.administrativeArea != null && place.administrativeArea!.isNotEmpty) {
      addressParts.add(place.administrativeArea!);
    }
    if (place.country != null && place.country!.isNotEmpty) {
      addressParts.add(place.country!);
    }

    return addressParts.join(', ');
  }

  /// Save address to Supabase
  Future<Map<String, dynamic>> saveAddress(Map<String, dynamic> addressData) async {
    try {
      // Get user ID from local session (since we're using local auth, not Supabase auth)
      final userId = await getCurrentUserId();
      
      if (userId == null) {
        debugPrint('No current user found in saveAddress');
        throw LocationServiceException(
          'You need to be logged in to save addresses. Please log in and try again.',
          LocationErrorType.unknown,
        );
      }

      debugPrint('Saving address for authenticated user: $userId');

      // If setting as default, first unset all other default addresses
      if (addressData['is_default'] == true) {
        await _supabase
            .from('addresses')
            .update({'is_default': false})
            .eq('user_id', userId);
      }

      debugPrint('Inserting address data: ${addressData.toString()}');
      debugPrint('User ID: $userId');
      
      // Get address fields
      final city = addressData['city'] ?? '';
      final state = addressData['state'] ?? '';
      final addressLine1 = addressData['address_line_1'] ?? '';
      // pin_code is required (NOT NULL constraint) - map from postal_code
      final pinCode = addressData['pin_code'] ?? addressData['postal_code'] ?? '';
      
      // line1 is required (NOT NULL constraint)
      // Use address_line_1 if provided, otherwise use city
      final line1 = addressLine1.isNotEmpty ? addressLine1 : city;
      
      // Ensure pin_code is not empty (required field)
      if (pinCode.isEmpty) {
        throw LocationServiceException(
          'PIN Code is required. Please enter a valid PIN code.',
          LocationErrorType.unknown,
        );
      }
      
      // Use only columns that exist: user_id, line1, city, state, pin_code, country, is_default
      final insertData = <String, dynamic>{
        'user_id': userId,
        'line1': line1, // Required field
        'city': city,
        'state': state,
        'pin_code': pinCode, // Required field
        'country': addressData['country'] ?? 'India',
        'is_default': addressData['is_default'] ?? false,
      };
      
      // Add address_type if provided
      if (addressData.containsKey('address_type') && addressData['address_type'] != null) {
        insertData['address_type'] = addressData['address_type'];
      }
      
      debugPrint('Insert data: $insertData');

      final response = await _supabase
          .from('addresses')
          .insert(insertData)
          .select()
          .single();

      debugPrint('Address saved successfully: ${response['id']}');
      return response;
    } catch (e) {
      debugPrint('Error saving address: $e');
      debugPrint('Error type: ${e.runtimeType}');
      debugPrint('Error details: ${e.toString()}');
      
      if (e is LocationServiceException) {
        rethrow;
      } else {
        // Check if it's a column not found error
        final errorString = e.toString().toLowerCase();
        if (errorString.contains('could not find') && errorString.contains('column')) {
          debugPrint('⚠️ Column not found error - this may be due to missing address_type column');
          // Try again without address_type if it was included
          if (addressData.containsKey('address_type')) {
            debugPrint('Retrying without address_type...');
            final addressDataWithoutType = Map<String, dynamic>.from(addressData);
            addressDataWithoutType.remove('address_type');
            return await saveAddress(addressDataWithoutType);
          }
        }
        
        // Check if it's an RLS/permission error
        if (errorString.contains('policy') || 
            errorString.contains('permission') || 
            errorString.contains('rls') ||
            errorString.contains('auth.uid')) {
          throw LocationServiceException(
            'Permission denied. Please check your Supabase RLS policies for the addresses table.',
            LocationErrorType.unknown,
          );
        }
        throw LocationServiceException(
          'Failed to save address: ${e.toString()}',
          LocationErrorType.unknown,
        );
      }
    }
  }

  /// Get user addresses from Supabase
  Future<List<Map<String, dynamic>>> getUserAddresses() async {
    try {
      // Get user ID from local session (since we're using local auth, not Supabase auth)
      final userId = await getCurrentUserId();
      
      if (userId == null) {
        debugPrint('No current user found in getUserAddresses');
        throw LocationServiceException(
          'You need to be logged in to view addresses. Please log in and try again.',
          LocationErrorType.unknown,
        );
      }

      debugPrint('Fetching addresses for authenticated user: $userId');

      final response = await _supabase
          .from('addresses')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      debugPrint('Fetched ${response.length} addresses from Supabase');
      if (response.isNotEmpty) {
        debugPrint('First address: ${response.first.toString()}');
      } else {
        debugPrint('No addresses found. Checking if table exists...');
        // Try to query without user_id filter to see if table is accessible
        try {
          final testResponse = await _supabase
              .from('addresses')
              .select('id, user_id')
              .limit(1);
          debugPrint('Table is accessible. Total addresses in table: ${testResponse.length}');
          if (testResponse.isNotEmpty) {
            debugPrint('Sample address user_id: ${testResponse.first['user_id']}');
            debugPrint('Current user_id: $userId');
            debugPrint('User IDs match: ${testResponse.first['user_id'] == userId}');
          }
        } catch (e) {
          debugPrint('Error testing table access: $e');
        }
      }
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('Error in getUserAddresses: $e');
      if (e is LocationServiceException) {
        rethrow;
      } else {
        // Check if it's an auth error
        if (e.toString().contains('JWT') || e.toString().contains('session') || e.toString().contains('auth')) {
          throw LocationServiceException(
            'Authentication error. Please log out and log in again.',
            LocationErrorType.unknown,
          );
        }
        throw LocationServiceException(
          'Failed to load addresses: ${e.toString()}',
          LocationErrorType.unknown,
        );
      }
    }
  }

  /// Get user addresses by user ID from Supabase
  Future<List<Map<String, dynamic>>> getUserAddressesByUserId(String userId) async {
    try {
      if (userId.isEmpty) {
        debugPrint('No user ID provided');
        return [];
      }

      debugPrint('Fetching addresses for user ID: $userId');

      final response = await _supabase
          .from('addresses')
          .select()
          .eq('user_id', userId)
          .order('created_at', ascending: false);

      debugPrint('Fetched ${response.length} addresses for user: $userId');
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      debugPrint('Error in getUserAddressesByUserId: $e');
      return [];
    }
  }

  /// Update address in Supabase
  Future<Map<String, dynamic>> updateAddress(String addressId, Map<String, dynamic> addressData) async {
    try {
      // Get address fields
      final city = addressData['city'] ?? '';
      final state = addressData['state'] ?? '';
      final addressLine1 = addressData['address_line_1'] ?? '';
      // pin_code is required (NOT NULL constraint) - map from postal_code
      final pinCode = addressData['pin_code'] ?? addressData['postal_code'] ?? '';
      
      // line1 is required (NOT NULL constraint)
      final line1 = addressLine1.isNotEmpty ? addressLine1 : city;
      
      // Ensure pin_code is not empty (required field)
      if (pinCode.isEmpty) {
        throw LocationServiceException(
          'PIN Code is required. Please enter a valid PIN code.',
          LocationErrorType.unknown,
        );
      }
      
      // Use only columns that exist: line1, city, state, pin_code, country, is_default
      final updateData = <String, dynamic>{
        'line1': line1, // Required field
        'city': city,
        'state': state,
        'pin_code': pinCode, // Required field
        'country': addressData['country'] ?? 'India',
        'is_default': addressData['is_default'] ?? false,
      };
      
      // Add address_type if provided
      if (addressData.containsKey('address_type') && addressData['address_type'] != null) {
        updateData['address_type'] = addressData['address_type'];
      }
      
      final response = await _supabase
          .from('addresses')
          .update(updateData)
          .eq('id', addressId)
          .select()
          .single();

      return response;
    } catch (e) {
      debugPrint('Error updating address: $e');
      final errorString = e.toString().toLowerCase();
      
      // Check if it's a column not found error
      if (errorString.contains('could not find') && errorString.contains('column')) {
        debugPrint('⚠️ Column not found error - this may be due to missing address_type column');
        // Try again without address_type if it was included
        if (addressData.containsKey('address_type')) {
          debugPrint('Retrying without address_type...');
          final addressDataWithoutType = Map<String, dynamic>.from(addressData);
          addressDataWithoutType.remove('address_type');
          return await updateAddress(addressId, addressDataWithoutType);
        }
      }
      
      throw Exception('Failed to update address: $e');
    }
  }

  /// Delete address from Supabase
  /// Automatically updates orders to use another address if needed
  Future<void> deleteAddress(String addressId) async {
    try {
      final userId = await getCurrentUserId();
      if (userId == null) {
        throw Exception('User not authenticated');
      }

      // Get all user addresses except the one being deleted (we'll need this for replacement)
      final allAddresses = await getUserAddresses();
      final otherAddresses = allAddresses.where((addr) {
        final addrId = addr['id']?.toString() ?? '';
        return addrId != addressId.toString();
      }).toList();
      
      // Try to update orders first (even if we can't see them due to RLS)
      // This handles the case where orders exist but we can't query them
      try {
        if (otherAddresses.isEmpty) {
          throw Exception('Cannot delete address: This is your only address. If it is associated with orders, please add another address first.');
        }
        
        // Find a replacement address (prefer default address, otherwise use the first available)
        Map<String, dynamic> replacementAddress;
        try {
          replacementAddress = otherAddresses.firstWhere(
            (addr) => addr['is_default'] == true,
          );
          debugPrint('✅ Found default address to use as replacement: ${replacementAddress['id']}');
        } catch (e) {
          // No default address found, use the first available address
          replacementAddress = otherAddresses.first;
          debugPrint('✅ Using first available address as replacement: ${replacementAddress['id']}');
        }
        
        final replacementAddressId = replacementAddress['id'] as String;
        
        // Try to update orders - this will work even if we can't see them due to RLS
        // We update ALL orders with this address_id (regardless of user_id)
        try {
          // First try with select to see if we can verify the update
          final updateResponse = await _supabase
              .from('orders')
              .update({'address_id': replacementAddressId})
              .eq('address_id', addressId)
              .select();
          
          if (updateResponse.isNotEmpty) {
            debugPrint('✅ Successfully updated ${updateResponse.length} order(s) to use address: $replacementAddressId');
          } else {
            // Try update without select (might work even if select doesn't due to RLS)
            debugPrint('ℹ️ No orders returned from update (might be hidden by RLS). Trying update without select...');
            try {
              await _supabase
                  .from('orders')
                  .update({'address_id': replacementAddressId})
                  .eq('address_id', addressId);
              debugPrint('✅ Update command executed (orders may have been updated even if not visible)');
            } catch (updateWithoutSelectError) {
              debugPrint('⚠️ Update without select also failed: $updateWithoutSelectError');
            }
          }
        } catch (updateError) {
          debugPrint('⚠️ Could not update orders (might not have permission or orders don\'t exist): $updateError');
          // Continue anyway - we'll catch the foreign key error if orders actually exist and retry
        }
      } catch (e) {
        // If we can't get replacement addresses, rethrow
        final errorStr = e.toString().toLowerCase();
        if (errorStr.contains('only address')) {
          rethrow;
        }
        debugPrint('⚠️ Error preparing replacement address: $e');
      }
      
      // Now proceed with deletion
      try {
        await _supabase
            .from('addresses')
            .delete()
            .eq('id', addressId);
        debugPrint('✅ Address deleted successfully: $addressId');
      } catch (deleteError) {
        final deleteErrorString = deleteError.toString().toLowerCase();
        debugPrint('❌ Error deleting address: $deleteError');
        
        // Check for foreign key constraint error
        if (deleteErrorString.contains('foreign key constraint') || 
            deleteErrorString.contains('orders_address_id_fkey') ||
            deleteErrorString.contains('violates foreign key constraint')) {
          
          // Orders still exist - try multiple approaches to update them
          debugPrint('🔄 Foreign key error detected. Attempting to update orders...');
          
          if (otherAddresses.isNotEmpty) {
            final replacementAddress = otherAddresses.firstWhere(
              (addr) => addr['is_default'] == true,
              orElse: () => otherAddresses.first,
            );
            final replacementAddressId = replacementAddress['id'] as String;
            
            // Try multiple update strategies
            bool updateSuccess = false;
            
            // Strategy 1: Try updating orders for current user only (most likely to work with RLS)
            try {
              final userOrdersUpdate = await _supabase
                  .from('orders')
                  .update({'address_id': replacementAddressId})
                  .eq('address_id', addressId)
                  .eq('user_id', userId)
                  .select();
              debugPrint('✅ Strategy 1: Update for current user. Updated ${userOrdersUpdate.length} order(s)');
              if (userOrdersUpdate.isNotEmpty) {
                updateSuccess = true;
              } else {
                debugPrint('⚠️ Strategy 1: No orders found for current user with this address');
              }
            } catch (e) {
              debugPrint('⚠️ Strategy 1 failed: $e');
            }
            
            // Strategy 2: Try updating all orders (might work if RLS allows)
            if (!updateSuccess) {
              try {
                final allOrdersUpdate = await _supabase
                    .from('orders')
                    .update({'address_id': replacementAddressId})
                    .eq('address_id', addressId)
                    .select();
                debugPrint('✅ Strategy 2: Update all orders. Updated ${allOrdersUpdate.length} order(s)');
                if (allOrdersUpdate.isNotEmpty) {
                  updateSuccess = true;
                } else {
                  debugPrint('⚠️ Strategy 2: No orders found (likely blocked by RLS)');
                }
              } catch (e) {
                debugPrint('⚠️ Strategy 2 failed: $e');
              }
            }
            
            // Strategy 3: Try setting address_id to NULL (if allowed and no replacement needed)
            if (!updateSuccess) {
              try {
                final nullUpdate = await _supabase
                    .from('orders')
                    .update({'address_id': null})
                    .eq('address_id', addressId)
                    .eq('user_id', userId)
                    .select();
                debugPrint('✅ Strategy 3: Set address_id to NULL for current user. Updated ${nullUpdate.length} order(s)');
                if (nullUpdate.isNotEmpty) {
                  updateSuccess = true;
                }
              } catch (e) {
                debugPrint('⚠️ Strategy 3 failed (NULL not allowed or no orders): $e');
              }
            }
            
            // Strategy 4: Try without select to see if update works even if we can't see results
            if (!updateSuccess) {
              try {
                await _supabase
                    .from('orders')
                    .update({'address_id': replacementAddressId})
                    .eq('address_id', addressId)
                    .eq('user_id', userId);
                debugPrint('✅ Strategy 4: Update command executed (may have worked even if not visible)');
                // Assume it worked if no error
                updateSuccess = true;
              } catch (e) {
                debugPrint('⚠️ Strategy 4 failed: $e');
              }
            }
            
            // Strategy 4: Try with a raw SQL update if available (last resort)
            // Note: This would require a database function, but we'll skip it for now
            
            if (updateSuccess) {
              // Wait longer for the update to propagate and transaction to commit
              debugPrint('⏳ Waiting for database transaction to commit...');
              await Future.delayed(const Duration(milliseconds: 1500));
              
              // Verify the update actually worked by trying to query orders
              // (This might fail due to RLS, but we'll try anyway)
              try {
                final verifyUpdate = await _supabase
                    .from('orders')
                    .select('id')
                    .eq('address_id', addressId)
                    .eq('user_id', userId)
                    .limit(1);
                if (verifyUpdate.isNotEmpty) {
                  debugPrint('⚠️ Warning: Orders still reference this address after update. Update may not have worked.');
                  updateSuccess = false; // Mark as failed
                } else {
                  debugPrint('✅ Verification: No orders found with this address_id for current user');
                }
              } catch (e) {
                debugPrint('⚠️ Could not verify update (RLS may be hiding orders): $e');
                // Continue anyway - we'll try deletion
              }
              
              if (updateSuccess) {
                // Try deletion again with multiple retries
                bool deletionSuccess = false;
                for (int attempt = 1; attempt <= 5; attempt++) {
    try {
      await _supabase
          .from('addresses')
          .delete()
          .eq('id', addressId);
                    debugPrint('✅ Address deleted successfully after retry (attempt $attempt): $addressId');
                    deletionSuccess = true;
                    break; // Success!
                  } catch (retryDeleteError) {
                    final errorStr = retryDeleteError.toString().toLowerCase();
                    debugPrint('⚠️ Deletion attempt $attempt failed: $retryDeleteError');
                    
                    // If still foreign key error, the update didn't work
                    if (errorStr.contains('foreign key constraint') || 
                        errorStr.contains('orders_address_id_fkey')) {
                      if (attempt < 5) {
                        // Try updating again before next attempt
                        debugPrint('🔄 Foreign key error persists. Retrying order update...');
                        try {
                          await _supabase
                              .from('orders')
                              .update({'address_id': replacementAddressId})
                              .eq('address_id', addressId)
                              .eq('user_id', userId);
                          await Future.delayed(Duration(milliseconds: 1000 * attempt));
                        } catch (retryUpdateError) {
                          debugPrint('⚠️ Retry update failed: $retryUpdateError');
                        }
                      }
                    } else {
                      // Different error, wait and retry
                      if (attempt < 5) {
                        await Future.delayed(Duration(milliseconds: 500 * attempt));
                      }
                    }
                  }
                }
                
                if (!deletionSuccess) {
                  throw Exception('Cannot delete address: Orders still reference this address. The automatic update may not have sufficient permissions. Please contact support to delete this address, or ensure you have permission to update the associated orders.');
                }
                return; // Success!
              } else {
                throw Exception('Cannot delete address: The update verification failed. Orders still reference this address. This may be due to Row Level Security (RLS) policies. Please contact support.');
              }
            } else {
              // All strategies failed - provide helpful error message
              throw Exception('Cannot delete address: This address is used in existing orders and could not be automatically updated due to database permissions (RLS). Please contact support to delete this address, or delete the associated orders first.');
            }
          } else {
            throw Exception('Cannot delete address: This address is associated with existing orders and you have no other addresses to use as replacement. Please add another address first.');
          }
        }
        rethrow;
      }
    } catch (e) {
      final errorString = e.toString().toLowerCase();
      debugPrint('❌ Error in deleteAddress: $e');
      
      // Check if it's already our custom error message
      if (errorString.contains('cannot delete address') || 
          errorString.contains('only address') ||
          errorString.contains('failed to update orders')) {
        rethrow;
      }
      
      // Check for foreign key constraint error (fallback)
      if (errorString.contains('foreign key constraint') || 
          errorString.contains('orders_address_id_fkey') ||
          errorString.contains('violates foreign key constraint')) {
        throw Exception('Cannot delete address: This address is associated with existing orders. Please try again or contact support.');
      }
      
      throw Exception('Failed to delete address: ${e.toString()}');
    }
  }

  /// Set default address
  Future<void> setDefaultAddress(String addressId) async {
    try {
      final userId = await getCurrentUserId();
      if (userId == null) {
        throw Exception('User not authenticated');
      }

      // First, unset all default addresses for this user
      await _supabase
          .from('addresses')
          .update({'is_default': false})
          .eq('user_id', userId);

      // Then set the selected address as default
      await _supabase
          .from('addresses')
          .update({'is_default': true})
          .eq('id', addressId);
    } catch (e) {
      throw Exception('Failed to set default address: $e');
    }
  }

  /// Get default address
  Future<Map<String, dynamic>?> getDefaultAddress() async {
    try {
      final userId = await getCurrentUserId();
      if (userId == null) {
        throw Exception('User not authenticated');
      }

      final response = await _supabase
          .from('addresses')
          .select()
          .eq('user_id', userId)
          .eq('is_default', true)
          .maybeSingle();

      return response;
    } catch (e) {
      throw Exception('Failed to get default address: $e');
    }
  }
}
