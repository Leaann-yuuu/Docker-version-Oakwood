import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/plate_input_formatter.dart';
import '../../core/utils/toast_helper.dart';
import '../../core/utils/username_suggestion.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/auth/auth_page_layout.dart';
import '../../widgets/auth/underline_input_field.dart';
import '../../widgets/custom_calendar_picker.dart';
import '../../widgets/modals/success_modal.dart';

class RegisterScreen extends ConsumerStatefulWidget {
  const RegisterScreen({super.key});

  @override
  ConsumerState<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends ConsumerState<RegisterScreen>
    with SingleTickerProviderStateMixin {
  final _formKey = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();

  final _firstNameCtrl = TextEditingController();
  final _middleNameCtrl = TextEditingController();
  final _lastNameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _usernameCtrl = TextEditingController();
  final _birthDateCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  final _plateNumberCtrl = TextEditingController();
  final _otherVehicleTypeCtrl = TextEditingController();

  static const List<String> _vehicleTypes = [
    'Sedan',
    'SUV',
    'Van / MPV',
    'Pickup Truck',
    'Hatchback / Compact',
    'Motorcycle / Scooter',
    'Bicycle / E-Bike',
    'Other',
  ];

  static const List<Map<String, String>> _termsSections = [
    {
      'title': '1. Mandatory Identity Verification',
      'body':
          'For the safety and security of Oakwood Subdivision, every resident account requires a clear, valid government-issued or subdivision ID before administrator approval.',
    },
    {
      'title': '2. Data Privacy & Security Use',
      'body':
          'Your personal details, Valid ID, and any submitted vehicle documents are collected solely for residency verification, HOA records, and subdivision gate security monitoring.',
    },
    {
      'title': '3. Optional Vehicle Registration',
      'body':
          'Registering a vehicle is optional during account creation. You may skip vehicle details now and add a car with your OR/CR document later once your account is approved.',
    },
    {
      'title': '4. Gate Access & Anti-Passback Rules',
      'body':
          'Registered vehicles and visitor passes follow automated plate recognition, entry/exit logging, and anti-passback rules enforced at the Oakwood Guardhouse.',
    },
    {
      'title': '5. Account & Visitor Responsibility',
      'body':
          'Residents are responsible for keeping login credentials private and ensuring accurate information for all visitors and vehicles registered under their account.',
    },
  ];

  // Step 1: Terms & Agreement gate shown before the registration form
  bool _termsChecked = false;
  bool _termsAccepted = false;

  // Optional car registration toggle (residents can skip adding a car)
  bool _includeVehicle = false;

  String? _selectedVehicleType;
  String? _orCrImagePath;
  String? _validIdImagePath;

  int _selectedGenderId = 1; // 1: Male, 2: Female, 3: Prefer Not to Say
  bool _isLoading = false;

  final Map<String, String> _fieldErrors = {};

  late AnimationController _animController;
  late Animation<double> _barAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _barAnim = CurvedAnimation(
      parent: _animController,
      curve: Curves.fastOutSlowIn,
    );
    _animController.forward();
  }

  @override
  void dispose() {
    _animController.dispose();
    _firstNameCtrl.dispose();
    _middleNameCtrl.dispose();
    _lastNameCtrl.dispose();
    _emailCtrl.dispose();
    _usernameCtrl.dispose();
    _birthDateCtrl.dispose();
    _contactCtrl.dispose();
    _plateNumberCtrl.dispose();
    _otherVehicleTypeCtrl.dispose();
    super.dispose();
  }

  Future<String?> _promptImagePicker({
    required String title,
    required String description,
  }) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: const Color(0xFF0B120E),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 18.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                description,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.white70,
                ),
              ),
              SizedBox(height: 14.h),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: EdgeInsets.all(8.r),
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669).withAlpha(50),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Icon(Icons.camera_alt_rounded, color: const Color(0xFF6EE7B7), size: 20.r),
                ),
                title: Text('Take a Photo', style: TextStyle(color: Colors.white, fontSize: 14.sp)),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  padding: EdgeInsets.all(8.r),
                  decoration: BoxDecoration(
                    color: const Color(0xFF059669).withAlpha(50),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Icon(Icons.photo_library_rounded, color: const Color(0xFF6EE7B7), size: 20.r),
                ),
                title: Text('Choose from Gallery', style: TextStyle(color: Colors.white, fontSize: 14.sp)),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );

    if (source == null) return null;

    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        maxWidth: 1800,
        maxHeight: 1800,
        imageQuality: 90,
      );
      return picked?.path;
    } catch (e) {
      if (mounted) {
        ToastHelper.showError(context, 'Unable to select image. Please try again.');
      }
      return null;
    }
  }

  Future<void> _pickValidIdImage() async {
    final validIdPath = await _promptImagePicker(
      title: 'Upload Valid ID (Required)',
      description: 'Take a photo or choose a clear image of your Government or Subdivision Valid ID.',
    );
    if (validIdPath == null || !mounted) return;

    setState(() {
      _validIdImagePath = validIdPath;
      _fieldErrors.remove('valid_id_image');
    });
  }

  Future<void> _pickOrCrImage() async {
    final orCrPath = await _promptImagePicker(
      title: 'Upload Vehicle OR/CR',
      description: 'Take a photo or choose a clear image of your Vehicle OR/CR document.',
    );
    if (orCrPath == null || !mounted) return;

    setState(() {
      _orCrImagePath = orCrPath;
      _fieldErrors.remove('or_cr_image');
    });
  }

  Future<void> _selectBirthDate() async {
    final initialDate = DateTime.tryParse(_birthDateCtrl.text) ?? DateTime(2000, 1, 1);
    final picked = await showCustomCalendarPicker(
      context: context,
      initialDate: initialDate,
    );
    if (picked != null) {
      final formatted =
          "${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
      setState(() {
        _birthDateCtrl.text = formatted;
      });
    }
  }

  void _showTermsDialog() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: const Color(0xFF0B120E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18.r),
          side: BorderSide(color: const Color(0xFF34D399).withAlpha(80)),
        ),
        title: Row(
          children: [
            Icon(Icons.verified_user_outlined, color: const Color(0xFF34D399), size: 20.r),
            SizedBox(width: 8.w),
            Expanded(
              child: Text(
                'Terms & Agreement',
                style: TextStyle(color: Colors.white, fontSize: 16.sp, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: _termsSections
                  .map(
                    (item) => Padding(
                      padding: EdgeInsets.only(bottom: 12.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['title']!,
                            style: TextStyle(
                              fontSize: 12.5.sp,
                              fontWeight: FontWeight.w700,
                              color: const Color(0xFF6EE7B7),
                            ),
                          ),
                          SizedBox(height: 3.h),
                          Text(
                            item['body']!,
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.white70,
                              height: 1.45,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Close',
              style: TextStyle(color: const Color(0xFF6EE7B7), fontSize: 13.sp),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _onFormSubmitPressed() async {
    setState(() {
      _fieldErrors.clear();
    });

    final isFormValid = _formKey.currentState?.validate() ?? false;
    bool hasCustomErrors = false;

    final hasValidId = _validIdImagePath != null && _validIdImagePath!.isNotEmpty;
    final hasOrCr = _orCrImagePath != null && _orCrImagePath!.isNotEmpty;

    if (!_termsAccepted) {
      ToastHelper.showError(context, 'Please accept the Terms & Agreement before registering.');
      setState(() => _termsAccepted = false);
      return;
    }

    if (!hasValidId) {
      _fieldErrors['valid_id_image'] = 'Please upload your Valid ID for security verification';
      hasCustomErrors = true;
    }

    if (_includeVehicle && !hasOrCr) {
      _fieldErrors['or_cr_image'] = 'Please upload your Vehicle OR/CR document';
      hasCustomErrors = true;
    }

    if (hasCustomErrors) {
      setState(() {});
    }

    if (!isFormValid || hasCustomErrors) return;

    await _executeRegistration();
  }

  Future<void> _executeRegistration() async {
    setState(() => _isLoading = true);

    try {
      final authService = ref.read(authServiceProvider);
      final email = _emailCtrl.text.trim();

      final effectiveVehicleType = _includeVehicle
          ? (_selectedVehicleType == 'Other'
              ? (_otherVehicleTypeCtrl.text.trim().isNotEmpty
                  ? _otherVehicleTypeCtrl.text.trim()
                  : 'Other')
              : _selectedVehicleType)
          : null;

      final payload = <String, dynamic>{
        'first_name': _firstNameCtrl.text.trim(),
        if (_middleNameCtrl.text.trim().isNotEmpty)
          'middle_name': _middleNameCtrl.text.trim(),
        'last_name': _lastNameCtrl.text.trim(),
        'gender': _selectedGenderId,
        'birth_date': _birthDateCtrl.text,
        'email': email,
        if (_usernameCtrl.text.trim().isNotEmpty)
          'username': _usernameCtrl.text.trim().toLowerCase(),
        'contact_number': _contactCtrl.text.trim(),
        'role': 'resident',
        'registration_source': 'mobile',
        'accepted_terms': '1',
        if (_includeVehicle && effectiveVehicleType != null) ...{
          'vehicle_type': effectiveVehicleType,
          'car_model': effectiveVehicleType,
          'plate_number': _plateNumberCtrl.text.trim().toUpperCase(),
        },
      };

      await authService.registerResident(
        payload,
        orCrImagePath: _includeVehicle ? _orCrImagePath : null,
        validIdImagePath: _validIdImagePath,
      );

      if (mounted) {
        await SuccessModal.show(
          context,
          title: 'Registration complete!',
          message:
              'Please wait for a moment while the admin reviews your Valid ID and approves your account to receive your credentials.',
          autoDismissDuration: const Duration(seconds: 3),
        );
        if (mounted) {
          Navigator.of(context).pushReplacementNamed(AppRouter.login);
        }
      }
    } on DioException catch (e) {
      _parseDioError(e);
    } catch (e) {
      if (mounted) ToastHelper.showError(context, e.toString());
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _parseDioError(DioException e) {
    dynamic data = e.response?.data;
    if (data is String && data.isNotEmpty) {
      try {
        data = jsonDecode(data);
      } catch (_) {}
    }
    if (data is Map) {
      if (data['errors'] != null && data['errors'] is Map) {
        final errors = data['errors'] as Map;
        String? firstMsg;
        errors.forEach((key, val) {
          if (val is List && val.isNotEmpty) {
            _fieldErrors[key.toString()] = val.first.toString();
            firstMsg ??= val.first.toString();
          } else if (val != null) {
            _fieldErrors[key.toString()] = val.toString();
            firstMsg ??= val.toString();
          }
        });
        if (mounted) setState(() {});
        if (mounted && firstMsg != null) {
          ToastHelper.showError(context, firstMsg!);
        }
        return;
      } else if (data['message'] != null) {
        if (mounted) ToastHelper.showError(context, data['message'].toString());
        return;
      }
    }
    if (mounted) ToastHelper.showError(context, 'Registration failed. Please check your inputs.');
  }

  @override
  Widget build(BuildContext context) {
    if (!_termsAccepted) {
      return _buildTermsGateScreen();
    }
    return _buildRegistrationForm();
  }

  Widget _buildTermsGateScreen() {
    return AuthPageLayout(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Image.asset(
              'assets/images/oakwood-logo.png',
              height: 54.h,
              fit: BoxFit.contain,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
          SizedBox(height: 16.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Terms & Agreement',
                      style: TextStyle(
                        fontSize: 22.sp,
                        fontWeight: FontWeight.w500,
                        color: Colors.white,
                        letterSpacing: -0.3,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      'Please read and agree before creating your Oakwood Resident account.',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: const Color(0xCCD1FAE5),
                        height: 1.4,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    AnimatedBuilder(
                      animation: _barAnim,
                      builder: (context, child) {
                        return Container(
                          height: 3.h,
                          width: 140.w * _barAnim.value,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF34D399), Color(0xFF059669)],
                            ),
                            borderRadius: BorderRadius.circular(2.r),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.of(context).pushReplacementNamed(AppRouter.login),
                child: Container(
                  padding: EdgeInsets.all(6.r),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withAlpha(20),
                    border: Border.all(color: Colors.white.withAlpha(30)),
                  ),
                  child: Icon(
                    Icons.close,
                    color: Colors.white70,
                    size: 16.r,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 18.h),

          // Scrollable Terms Container
          Container(
            constraints: BoxConstraints(maxHeight: 290.h),
            padding: EdgeInsets.all(14.r),
            decoration: BoxDecoration(
              color: Colors.black.withAlpha(75),
              borderRadius: BorderRadius.circular(14.r),
              border: Border.all(color: const Color(0xFF34D399).withAlpha(65)),
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: _termsSections
                    .map(
                      (section) => Padding(
                        padding: EdgeInsets.only(bottom: 12.h),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              section['title']!,
                              style: TextStyle(
                                fontSize: 12.5.sp,
                                fontWeight: FontWeight.w700,
                                color: const Color(0xFF6EE7B7),
                              ),
                            ),
                            SizedBox(height: 3.h),
                            Text(
                              section['body']!,
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.white.withAlpha(220),
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
          ),
          SizedBox(height: 16.h),

          // Agreement Checkbox
          GestureDetector(
            onTap: () => setState(() => _termsChecked = !_termsChecked),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: _termsChecked
                    ? const Color(0xFF059669).withAlpha(45)
                    : Colors.white.withAlpha(12),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(
                  color: _termsChecked
                      ? const Color(0xFF34D399).withAlpha(160)
                      : Colors.white24,
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 22.r,
                    height: 22.r,
                    child: Checkbox(
                      value: _termsChecked,
                      onChanged: (v) => setState(() => _termsChecked = v ?? false),
                      activeColor: const Color(0xFF059669),
                      checkColor: Colors.white,
                      side: const BorderSide(color: Colors.white60, width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(5.r),
                      ),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Text(
                      'I have read and agree to the Oakwood Subdivision Terms & Agreement, Valid ID security check, and Data Privacy Policy.',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.white.withAlpha(235),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: 20.h),

          // Accept & Continue Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _termsChecked
                  ? () => setState(() => _termsAccepted = true)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF059669),
                foregroundColor: Colors.white,
                disabledBackgroundColor: Colors.white24,
                disabledForegroundColor: Colors.white54,
                elevation: 8,
                shadowColor: const Color(0x66064E3B),
                padding: EdgeInsets.symmetric(vertical: 14.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(30.r),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'ACCEPT & CONTINUE',
                    style: TextStyle(
                      fontSize: 13.5.sp,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.1,
                    ),
                  ),
                  SizedBox(width: 6.w),
                  Icon(Icons.arrow_forward_rounded, size: 17.r),
                ],
              ),
            ),
          ),
          SizedBox(height: 14.h),

          Center(
            child: TextButton(
              onPressed: () => Navigator.of(context).pushReplacementNamed(AppRouter.login),
              child: Text(
                'Decline & Return to Sign In',
                style: TextStyle(
                  fontSize: 12.5.sp,
                  color: Colors.white70,
                  decoration: TextDecoration.underline,
                  decorationColor: Colors.white54,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegistrationForm() {
    return AuthPageLayout(
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Subdivision Logo ─────────────────────────────────────────────
            Center(
              child: Image.asset(
                'assets/images/oakwood-logo.png',
                height: 54.h,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
            SizedBox(height: 16.h),

            // ── Top Header Title & Animated Accent Bar ────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Resident Registration',
                        style: TextStyle(
                          fontSize: 22.sp,
                          fontWeight: FontWeight.w400,
                          color: Colors.white,
                          letterSpacing: -0.3,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      AnimatedBuilder(
                        animation: _barAnim,
                        builder: (context, child) {
                          return Container(
                            height: 3.h,
                            width: 140.w * _barAnim.value,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF34D399), Color(0xFF059669)],
                              ),
                              borderRadius: BorderRadius.circular(2.r),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                GestureDetector(
                  onTap: () => Navigator.of(context).pushReplacementNamed(AppRouter.login),
                  child: Container(
                    padding: EdgeInsets.all(6.r),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withAlpha(20),
                      border: Border.all(color: Colors.white.withAlpha(30)),
                    ),
                    child: Icon(
                      Icons.close,
                      color: Colors.white70,
                      size: 16.r,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 24.h),

            // ── Personal Form Inputs ──────────────────────────────────────
            UnderlineInputField(
              label: 'First Name',
              hint: 'e.g. Juan',
              controller: _firstNameCtrl,
              required: true,
              trailingIcon: Icons.person_outline,
              errorText: _fieldErrors['first_name'],
              onChanged: (_) => setState(() {}),
              validator: (v) => v == null || v.trim().isEmpty ? 'First name is required' : null,
            ),

            UnderlineInputField(
              label: 'Last Name',
              hint: 'e.g. Santos',
              controller: _lastNameCtrl,
              required: true,
              trailingIcon: Icons.person_outline,
              errorText: _fieldErrors['last_name'],
              onChanged: (_) => setState(() {}),
              validator: (v) => v == null || v.trim().isEmpty ? 'Last name is required' : null,
            ),

            UnderlineInputField(
              label: 'Middle Name',
              hint: 'Optional',
              controller: _middleNameCtrl,
              trailingIcon: Icons.person_outline,
              errorText: _fieldErrors['middle_name'],
            ),

            UnderlineInputField(
              label: 'Date of Birth (YYYY-MM-DD)',
              hint: 'Select date',
              controller: _birthDateCtrl,
              readOnly: true,
              required: true,
              onTap: _selectBirthDate,
              trailingIcon: Icons.calendar_today_outlined,
              errorText: _fieldErrors['birth_date'],
              validator: (v) => v == null || v.trim().isEmpty ? 'Date of birth is required' : null,
            ),

            UnderlineInputField(
              label: 'Email',
              hint: 'you@gmail.com',
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              required: true,
              trailingIcon: Icons.email_outlined,
              errorText: _fieldErrors['email'],
              validator: (v) {
                if (v == null || v.trim().isEmpty) return 'Email is required';
                if (!v.contains('@')) return 'Enter a valid email';
                return null;
              },
            ),

            Builder(
              builder: (_) {
                final suggested = UsernameSuggestion.suggest(
                  _firstNameCtrl.text,
                  _lastNameCtrl.text,
                );
                final custom = _usernameCtrl.text.trim();
                final preview = custom.isNotEmpty ? custom : suggested;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    UnderlineInputField(
                      label: 'Preferred Username (Optional)',
                      hint: suggested.isNotEmpty ? suggested : 'e.g. juan.santos',
                      controller: _usernameCtrl,
                      maxLength: 50,
                      inputFormatters: [UsernameInputFormatter()],
                      trailingIcon: Icons.alternate_email_rounded,
                      errorText: _fieldErrors['username'],
                      onChanged: (_) => setState(() {
                        _fieldErrors.remove('username');
                      }),
                      validator: UsernameSuggestion.validateOptional,
                    ),
                    if (preview.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(bottom: 16.h),
                        child: Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6.w,
                          runSpacing: 4.h,
                          children: [
                            Text(
                              custom.isNotEmpty
                                  ? 'Using custom username:'
                                  : 'Auto-username preview:',
                              style: TextStyle(
                                fontSize: 11.5.sp,
                                color: const Color(0xCCD1FAE5),
                              ),
                            ),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 8.w,
                                vertical: 3.h,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFF059669).withAlpha(55),
                                borderRadius: BorderRadius.circular(6.r),
                                border: Border.all(
                                  color: const Color(0xFF34D399).withAlpha(110),
                                ),
                              ),
                              child: Text(
                                preview,
                                style: AppTypography.mono(
                                  fontSize: 11.5.sp,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFA7F3D0),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),

            UnderlineInputField(
              label: 'Contact Number',
              hint: 'e.g. 09171234567',
              controller: _contactCtrl,
              keyboardType: TextInputType.phone,
              required: true,
              maxLength: 11,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              trailingIcon: Icons.phone_outlined,
              errorText: _fieldErrors['contact_number'],
              validator: (v) {
                if (v == null || v.trim().isEmpty) {
                  return 'Contact number is required';
                }
                if (v.trim().length != 11) {
                  return 'Contact number must be exactly 11 digits';
                }
                return null;
              },
            ),

            // ── Gender Selection ──────────────────────────────────────────
            Padding(
              padding: EdgeInsets.only(bottom: 20.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  RichText(
                    text: TextSpan(
                      text: 'Gender',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xCCD1FAE5),
                        fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
                      ),
                      children: const [
                        TextSpan(
                          text: ' *',
                          style: TextStyle(
                            color: Color(0xFFF87171),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Wrap(
                    spacing: 16.w,
                    runSpacing: 8.h,
                    children: [
                      _buildRadioOption('Male', 1, _selectedGenderId, (val) {
                        setState(() => _selectedGenderId = val);
                      }),
                      _buildRadioOption('Female', 2, _selectedGenderId, (val) {
                        setState(() => _selectedGenderId = val);
                      }),
                      _buildRadioOption('Prefer Not to Say', 3, _selectedGenderId, (val) {
                        setState(() => _selectedGenderId = val);
                      }),
                    ],
                  ),
                ],
              ),
            ),

            // ── Mandatory Valid ID Upload (Always Required for Security) ──
            _buildSingleDocumentCard(
              label: 'Valid ID Verification (Required for Security)',
              subtitle: 'Government-issued or Subdivision ID to verify your identity',
              slotTitle: 'Valid ID',
              imagePath: _validIdImagePath,
              required: true,
              errorText: _fieldErrors['valid_id_image'],
              onPick: _pickValidIdImage,
              onRemove: () => setState(() => _validIdImagePath = null),
            ),

            // ── Optional Vehicle Toggle Card ──────────────────────────────
            Container(
              margin: EdgeInsets.only(bottom: 18.h),
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: _includeVehicle
                    ? const Color(0xFF059669).withAlpha(40)
                    : Colors.white.withAlpha(12),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(
                  color: _includeVehicle
                      ? const Color(0xFF34D399).withAlpha(140)
                      : Colors.white24,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8.r),
                    decoration: BoxDecoration(
                      color: const Color(0xFF059669).withAlpha(55),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Icon(
                      Icons.directions_car_outlined,
                      color: const Color(0xFF6EE7B7),
                      size: 20.r,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Register a Vehicle (Optional)',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          _includeVehicle
                              ? 'Enter your vehicle details & OR/CR below'
                              : 'Skipped — you can add a car anytime after approval',
                          style: TextStyle(
                            fontSize: 11.sp,
                            color: const Color(0xCCD1FAE5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: _includeVehicle,
                    activeThumbColor: Colors.white,
                    activeTrackColor: const Color(0xFF059669),
                    inactiveThumbColor: Colors.white70,
                    inactiveTrackColor: Colors.white24,
                    onChanged: (val) {
                      setState(() {
                        _includeVehicle = val;
                        if (!val) {
                          _fieldErrors.remove('vehicle_type');
                          _fieldErrors.remove('other_vehicle_type');
                          _fieldErrors.remove('plate_number');
                          _fieldErrors.remove('or_cr_image');
                        }
                      });
                    },
                  ),
                ],
              ),
            ),

            // ── Optional Vehicle Details (Shown only when toggled ON) ─────
            if (_includeVehicle) ...[
              Padding(
                padding: EdgeInsets.only(bottom: _selectedVehicleType == 'Other' ? 8.h : 18.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: TextSpan(
                        text: 'Vehicle Type',
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xCCD1FAE5),
                          fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
                        ),
                        children: const [
                          TextSpan(
                            text: ' *',
                            style: TextStyle(
                              color: Color(0xFFF87171),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 2.h),
                    DropdownButtonFormField<String>(
                      initialValue: _selectedVehicleType,
                      dropdownColor: const Color(0xFF0B120E),
                      icon: const Icon(
                        Icons.arrow_drop_down,
                        color: Color(0xE6D1FAE5),
                      ),
                      iconEnabledColor: const Color(0xE6D1FAE5),
                      iconDisabledColor: const Color(0x66D1FAE5),
                      hint: Text(
                        'Select vehicle type',
                        style: TextStyle(
                          color: const Color(0xE6D1FAE5),
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 14.5.sp,
                        fontWeight: FontWeight.w500,
                      ),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        fillColor: Colors.transparent,
                        contentPadding: EdgeInsets.only(bottom: 8.h, top: 4.h),
                        hintText: 'Select vehicle type',
                        hintStyle: TextStyle(
                          color: const Color(0xE6D1FAE5),
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w400,
                        ),
                        errorText: _fieldErrors['vehicle_type'],
                        errorStyle: TextStyle(
                          color: const Color(0xFFFB7185),
                          fontSize: 12.sp,
                        ),
                        enabledBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(color: Color(0x33FFFFFF), width: 1.5),
                        ),
                        focusedBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(color: Color(0xFF34D399), width: 2.0),
                        ),
                        errorBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(color: Color(0xFFFB7185), width: 1.5),
                        ),
                        focusedErrorBorder: const UnderlineInputBorder(
                          borderSide: BorderSide(color: Color(0xFFFB7185), width: 2.0),
                        ),
                      ),
                      items: _vehicleTypes
                          .map(
                            (type) => DropdownMenuItem<String>(
                              value: type,
                              child: Text(
                                type,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedVehicleType = value;
                          _fieldErrors.remove('vehicle_type');
                        });
                      },
                      validator: (v) {
                        if (_includeVehicle && (v == null || v.isEmpty)) {
                          return 'Vehicle type is required';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),

              if (_selectedVehicleType == 'Other')
                UnderlineInputField(
                  label: 'Specify Vehicle / Car Model',
                  hint: 'e.g. Electric Scooter, Golf Cart, Tricycle, etc.',
                  controller: _otherVehicleTypeCtrl,
                  required: true,
                  trailingIcon: Icons.edit_note_rounded,
                  errorText: _fieldErrors['other_vehicle_type'],
                  validator: (v) {
                    if (_includeVehicle &&
                        _selectedVehicleType == 'Other' &&
                        (v == null || v.trim().isEmpty)) {
                      return 'Please specify your vehicle type or model';
                    }
                    return null;
                  },
                ),

              UnderlineInputField(
                label: 'Plate Number',
                hint: 'e.g. ABC1234',
                required: true,
                controller: _plateNumberCtrl,
                trailingIcon: Icons.directions_car_outlined,
                errorText: _fieldErrors['plate_number'],
                inputFormatters: [PlateInputFormatter()],
                validator: (v) {
                  if (_includeVehicle && (v == null || v.trim().isEmpty)) {
                    return 'Plate number is required';
                  }
                  return null;
                },
              ),

              _buildSingleDocumentCard(
                label: 'Vehicle OR/CR Document',
                subtitle: 'Official Receipt & Certificate of Registration',
                slotTitle: 'Vehicle OR/CR',
                imagePath: _orCrImagePath,
                required: true,
                errorText: _fieldErrors['or_cr_image'],
                onPick: _pickOrCrImage,
                onRemove: () => setState(() => _orCrImagePath = null),
              ),
            ],

            // ── Accepted Terms Confirmation Bar ───────────────────────────
            Container(
              margin: EdgeInsets.only(bottom: 14.h),
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: const Color(0xFF059669).withAlpha(35),
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(color: const Color(0xFF34D399).withAlpha(90)),
              ),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: const Color(0xFF34D399), size: 16.r),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      'Terms & Agreement accepted',
                      style: TextStyle(fontSize: 11.5.sp, color: const Color(0xFFD1FAE5)),
                    ),
                  ),
                  GestureDetector(
                    onTap: _showTermsDialog,
                    child: Text(
                      'View Terms',
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFF6EE7B7),
                        decoration: TextDecoration.underline,
                        decorationColor: const Color(0xFF6EE7B7),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // ── Auto Credentials Helper Text ──────────────────────────────
            Text(
              'Leave Preferred Username blank to auto-generate a memorable username from your name. Your password will be generated automatically and sent to the email address above once approved.',
              style: TextStyle(
                fontSize: 12.sp,
                color: const Color(0xA6D1FAE5),
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 22.h),

            // ── Submit Button ─────────────────────────────────────────────
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _onFormSubmitPressed,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF059669),
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: Colors.white30,
                  elevation: 8,
                  shadowColor: const Color(0x66064E3B),
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30.r),
                  ),
                ),
                child: _isLoading
                    ? SizedBox(
                        height: 20.r,
                        width: 20.r,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Colors.white,
                        ),
                      )
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            'SUBMIT',
                            style: TextStyle(
                              fontSize: 13.5.sp,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                          SizedBox(width: 6.w),
                          Icon(
                            Icons.north_east_rounded,
                            size: 16.r,
                          ),
                        ],
                      ),
              ),
            ),
            SizedBox(height: 20.h),

            // ── Sign In Footer Link ───────────────────────────────────────
            Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Already have an account? ',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: const Color(0xE6D1FAE5),
                    ),
                  ),
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).pushReplacementNamed(AppRouter.login);
                    },
                    child: Text(
                      'Sign In',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFF6EE7B7),
                        decoration: TextDecoration.underline,
                        decorationColor: const Color(0xFF6EE7B7),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRadioOption<T>(
    String label,
    T value,
    T groupValue,
    ValueChanged<T> onChanged,
  ) {
    final isSelected = value == groupValue;
    return GestureDetector(
      onTap: () => onChanged(value),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 16.r,
            height: 16.r,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: isSelected ? const Color(0xFF10B981) : Colors.white54,
                width: isSelected ? 5.r : 1.5.r,
              ),
              color: isSelected ? Colors.white : Colors.transparent,
            ),
          ),
          SizedBox(width: 6.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 13.sp,
              color: Colors.white.withAlpha(230),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSingleDocumentCard({
    required String label,
    required String subtitle,
    required String slotTitle,
    required String? imagePath,
    required bool required,
    required String? errorText,
    required VoidCallback onPick,
    required VoidCallback onRemove,
  }) {
    final isUploaded = imagePath != null && imagePath.isNotEmpty;
    final hasError = errorText != null && errorText.isNotEmpty;

    return Padding(
      padding: EdgeInsets.only(bottom: 18.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RichText(
            text: TextSpan(
              text: label,
              style: TextStyle(
                fontSize: 12.5.sp,
                fontWeight: FontWeight.w500,
                color: const Color(0xCCD1FAE5),
                fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily,
              ),
              children: required
                  ? const [
                      TextSpan(
                        text: ' *',
                        style: TextStyle(
                          color: Color(0xFFF87171),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ]
                  : const [],
            ),
          ),
          SizedBox(height: 8.h),
          GestureDetector(
            onTap: isUploaded ? null : onPick,
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.all(12.r),
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(12),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(
                  color: hasError
                      ? const Color(0xFFF87171)
                      : isUploaded
                          ? const Color(0xFF10B981).withAlpha(170)
                          : Colors.white24,
                  width: hasError || isUploaded ? 1.4 : 1.0,
                ),
              ),
              child: !isUploaded
                  ? Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(10.r),
                          decoration: BoxDecoration(
                            color: const Color(0xFF059669).withAlpha(55),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Icon(
                            Icons.badge_outlined,
                            color: const Color(0xFF34D399),
                            size: 22.r,
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Tap to upload $slotTitle',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                subtitle,
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: Colors.white60,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Icon(
                          Icons.camera_alt_outlined,
                          color: Colors.white54,
                          size: 18.r,
                        ),
                      ],
                    )
                  : _buildDocumentSlotItem(
                      slotTitle: slotTitle,
                      imagePath: imagePath,
                      onPick: onPick,
                      onRemove: onRemove,
                    ),
            ),
          ),
          if (hasError) ...[
            SizedBox(height: 5.h),
            Text(
              errorText,
              style: TextStyle(
                fontSize: 11.5.sp,
                color: const Color(0xFFF87171),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDocumentSlotItem({
    required String slotTitle,
    required String imagePath,
    required VoidCallback onPick,
    required VoidCallback onRemove,
  }) {
    return Container(
      padding: EdgeInsets.all(6.r),
      decoration: BoxDecoration(
        color: Colors.black.withAlpha(55),
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: const Color(0xFF10B981).withAlpha(120),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(7.r),
                child: SizedBox(
                  height: 110.h,
                  width: double.infinity,
                  child: Image.file(
                    File(imagePath),
                    fit: BoxFit.cover,
                  ),
                ),
              ),
              Positioned(
                top: 6.r,
                right: 6.r,
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: onPick,
                      child: Container(
                        padding: EdgeInsets.all(5.r),
                        decoration: BoxDecoration(
                          color: Colors.black.withAlpha(170),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.edit_outlined,
                          size: 14.r,
                          color: const Color(0xFF6EE7B7),
                        ),
                      ),
                    ),
                    SizedBox(width: 6.w),
                    GestureDetector(
                      onTap: onRemove,
                      child: Container(
                        padding: EdgeInsets.all(5.r),
                        decoration: BoxDecoration(
                          color: Colors.black.withAlpha(170),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 14.r,
                          color: const Color(0xFFF87171),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          Row(
            children: [
              Icon(
                Icons.check_circle_rounded,
                color: const Color(0xFF10B981),
                size: 14.r,
              ),
              SizedBox(width: 5.w),
              Expanded(
                child: Text(
                  '$slotTitle attached',
                  style: TextStyle(
                    fontSize: 11.5.sp,
                    color: const Color(0xFF6EE7B7),
                    fontWeight: FontWeight.w600,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
