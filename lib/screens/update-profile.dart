// lib/screens/update_profile.dart
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

const kNavy = Color(0xFF0D1D50);

class UpdateProfilePage extends StatefulWidget {
  const UpdateProfilePage({super.key});

  @override
  State<UpdateProfilePage> createState() => _UpdateProfilePageState();
}

class _UpdateProfilePageState extends State<UpdateProfilePage> {
  final _formKey = GlobalKey<FormState>();

  User? _currentUser;

  late TextEditingController _nameController;
  late TextEditingController _birthdayController;
  late TextEditingController _addressController;

  // dropdown
  String? _selectedVehicleType;
  final List<String> _vehicleTypes = const [
    'Car',
    'Motorcycle',
    'Truck',
    'Bicycle',
    'Van',
    'Bus',
    'Other',
  ];

  // initial values to detect changes
  String _initialName = '';
  String _initialBirthday = ''; // formatted yyyy-MM-dd
  String _initialAddress = '';
  String? _initialVehicleType;

  bool _isSaving = false;
  bool _canSave = false;

  @override
  void initState() {
    super.initState();
    _currentUser = FirebaseAuth.instance.currentUser;

    _nameController = TextEditingController(
      text: _currentUser?.displayName ?? '',
    );
    _birthdayController = TextEditingController(text: '');
    _addressController = TextEditingController(text: '');

    _nameController.addListener(_updateCanSave);
    _birthdayController.addListener(_updateCanSave);
    _addressController.addListener(_updateCanSave);

    _loadProfileFromFirestore();
  }

  // ----- LOAD EXISTING PROFILE (Firestore) -----
  Future<void> _loadProfileFromFirestore() async {
    final u = _currentUser;
    if (u == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(u.uid)
          .get();
      final data = doc.data() ?? {};

      // name: prefer Firestore displayName, fall back to Auth
      final name = (data['displayName'] ?? u.displayName ?? '')
          .toString()
          .trim();

      // birthday may be string or Timestamp
      String bdayStr = '';
      final bday = data['birthday'];
      if (bday is Timestamp) {
        bdayStr = DateFormat('yyyy-MM-dd').format(bday.toDate());
      } else if (bday != null) {
        bdayStr = bday.toString();
      }

      final address = (data['address'] ?? '').toString();
      String? vehicle = (data['vehicleType'] ?? '').toString();
      if (vehicle.isEmpty) vehicle = null;
      // if Firestore value isn't in our list, map to "Other"
      if (vehicle != null && !_vehicleTypes.contains(vehicle)) {
        vehicle = 'Other';
      }

      setState(() {
        _initialName = name;
        _initialBirthday = bdayStr;
        _initialAddress = address;
        _initialVehicleType = vehicle;

        _nameController.text = name;
        _birthdayController.text = bdayStr;
        _addressController.text = address;
        _selectedVehicleType = vehicle;

        _updateCanSave();
      });
    } catch (e) {
      // non-fatal
      debugPrint('Failed to load profile: $e');
    }
  }

  // ----- ENABLE/DISABLE SAVE BUTTON -----
  void _updateCanSave() {
    final isNameChanged = _nameController.text.trim() != _initialName.trim();
    final isBirthdayChanged =
        _birthdayController.text.trim() != _initialBirthday.trim();
    final isAddressChanged =
        _addressController.text.trim() != _initialAddress.trim();
    final isVehicleChanged = _selectedVehicleType != _initialVehicleType;

    setState(() {
      _canSave =
          (_nameController.text.trim().isNotEmpty && isNameChanged) ||
          isBirthdayChanged ||
          isAddressChanged ||
          isVehicleChanged;
    });
  }

  // ----- PICK DATE -----
  Future<void> _selectDate(BuildContext context) async {
    DateTime start =
        DateTime.tryParse(_birthdayController.text) ?? DateTime(2000, 1, 1);
    start = start.isAfter(DateTime.now()) ? DateTime.now() : start;

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: start,
      firstDate: DateTime(1900),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() {
        _birthdayController.text = DateFormat('yyyy-MM-dd').format(picked);
      });
    }
  }

  // Utility to parse yyyy-MM-dd -> Timestamp (or null)
  Timestamp? _parseBirthdayToTimestamp(String v) {
    try {
      final dt = DateFormat('yyyy-MM-dd').parseStrict(v);
      return Timestamp.fromDate(DateTime(dt.year, dt.month, dt.day));
    } catch (_) {
      return null;
    }
  }

  // ----- SAVE -----
  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final u = _currentUser;
    if (u == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You must be signed in to update your profile.'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    try {
      // Update Firebase Auth display name if changed
      final newName = _nameController.text.trim();
      if (newName.isNotEmpty && newName != (_currentUser?.displayName ?? '')) {
        await u.updateDisplayName(newName);
      }

      // Prepare Firestore updates (only changed fields)
      final updates = <String, dynamic>{'uid': u.uid, 'email': u.email};

      if (newName != _initialName) {
        updates['displayName'] = newName;
      }

      final addr = _addressController.text.trim();
      if (addr != _initialAddress) {
        updates['address'] = addr;
      }

      final bdayStr = _birthdayController.text.trim();
      if (bdayStr != _initialBirthday) {
        updates['birthday'] = bdayStr; // human-readable
        final ts = _parseBirthdayToTimestamp(bdayStr);
        if (ts != null) updates['birthdayTs'] = ts; // query-friendly
      }

      if (_selectedVehicleType != _initialVehicleType) {
        updates['vehicleType'] = _selectedVehicleType;
      }

      updates['updatedAt'] = FieldValue.serverTimestamp();

      // Write (merge) to users/{uid}
      await FirebaseFirestore.instance
          .collection('users')
          .doc(u.uid)
          .set(updates, SetOptions(merge: true));

      // Refresh and update local initial values
      await u.reload();
      _currentUser = FirebaseAuth.instance.currentUser;

      setState(() {
        _initialName = newName;
        _initialAddress = addr;
        _initialBirthday = bdayStr;
        _initialVehicleType = _selectedVehicleType;
        _updateCanSave();
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Profile updated successfully!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error updating profile: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _birthdayController.dispose();
    _addressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canEditName = (_currentUser?.providerData.isNotEmpty ?? false)
        ? true
        : true; // tweak if you want to lock name for certain providers

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Update Profile',
          style: TextStyle(color: Colors.black),
        ),
        backgroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.black),
        elevation: 0,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Name (optional but editable)
              TextFormField(
                controller: _nameController,
                readOnly: !canEditName,
                decoration: InputDecoration(
                  labelText: 'Full name',
                  hintText: 'Enter your name',
                  prefixIcon: const Icon(Icons.person_outline),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.grey[100],
                ),
                validator: (v) {
                  if (v == null) return null;
                  if (v.trim().isEmpty) return 'Name cannot be empty';
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Birthday Field
              TextFormField(
                controller: _birthdayController,
                readOnly: true,
                decoration: InputDecoration(
                  labelText: 'Birthday',
                  hintText: 'YYYY-MM-DD',
                  prefixIcon: const Icon(Icons.cake_outlined),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.calendar_today),
                    onPressed: () => _selectDate(context),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.grey[100],
                ),
                onTap: () => _selectDate(context),
              ),
              const SizedBox(height: 16),

              // Address Field
              TextFormField(
                controller: _addressController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: 'Address',
                  hintText: 'Enter your address',
                  prefixIcon: const Align(
                    alignment: Alignment.topLeft,
                    widthFactor: 1.0,
                    heightFactor: 1.0,
                    child: Padding(
                      padding: EdgeInsets.only(top: 12.0),
                      child: Icon(Icons.home_outlined),
                    ),
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.grey[100],
                ),
              ),
              const SizedBox(height: 16),

              // Vehicle Type Dropdown
              DropdownButtonFormField<String>(
                initialValue: _selectedVehicleType,
                decoration: InputDecoration(
                  labelText: 'Vehicle Type',
                  prefixIcon: const Icon(Icons.directions_car_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.grey[100],
                ),
                hint: const Text('Select Vehicle Type'),
                onChanged: (String? newValue) {
                  setState(() {
                    _selectedVehicleType = newValue;
                    _updateCanSave();
                  });
                },
                items: _vehicleTypes
                    .map(
                      (value) => DropdownMenuItem<String>(
                        value: value,
                        child: Text(value),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 32),

              // Save Changes Button
              ElevatedButton(
                onPressed: _canSave && !_isSaving ? _saveProfile : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: kNavy,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  elevation: 0,
                ),
                child: _isSaving
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: const [
                          Icon(Icons.save_outlined, size: 20),
                          SizedBox(width: 8),
                          Text('Save Changes', style: TextStyle(fontSize: 16)),
                        ],
                      ),
              ),
              const SizedBox(height: 16),
              Text(
                'Note: Birthday is saved as a readable string (birthday) and as Timestamp (birthdayTs) for querying.',
                style: Theme.of(
                  context,
                ).textTheme.bodySmall?.copyWith(color: Colors.grey[600]),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
