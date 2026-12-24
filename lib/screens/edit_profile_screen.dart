import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../models/models.dart';
import '../providers/profile_provider.dart';
import '../supabase_client.dart';
import '../theme.dart';
import '../services/cloudinary.dart';
import '../widgets/ui/page_header.dart';
import '../widgets/ui/app_icons.dart';
import '../widgets/ui/motion.dart';

// The database enforces the same rule when the name is saved.
final _usernameRule = RegExp(r'^[A-Za-z0-9_.]{3,30}$');
const _usernameRuleText =
    'Use 3 to 30 letters, numbers, dots or underscores.';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _usernameController = TextEditingController();
  String? _avatarUrl;
  XFile? _pendingImageFile;
  bool _avatarChanged = false;
  String? _initialUsername;
  bool _usernameAvailable = true;
  bool _checkingUsername = false;
  bool _saving = false;
  bool _uploading = false;
  Timer? _usernameTimer;
  bool _initialized = false;

  void _populateFromProfile(Profile profile) {
    if (_initialized) return;
    _initialized = true;
    _firstNameController.text = profile.firstName ?? '';
    _lastNameController.text = profile.lastName ?? '';
    _usernameController.text = profile.username ?? '';
    _initialUsername = profile.username ?? '';
    _avatarUrl = profile.avatarUrl;
  }

  @override
  void initState() {
    super.initState();
    final profile = ref.read(profileProvider).valueOrNull;
    if (profile != null) {
      _populateFromProfile(profile);
    }
  }

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _usernameController.dispose();
    _usernameTimer?.cancel();
    super.dispose();
  }

  void _onUsernameChanged(String value) {
    _usernameTimer?.cancel();
    if (value.trim() == _initialUsername) {
      setState(() {
        _checkingUsername = false;
        _usernameAvailable = true;
      });
      return;
    }
    if (!_usernameRule.hasMatch(value.trim())) {
      setState(() {
        _checkingUsername = false;
        _usernameAvailable = false;
      });
      return;
    }
    setState(() => _checkingUsername = true);
    _usernameTimer = Timer(const Duration(milliseconds: 500), () async {
      try {
        final res = await supabase.functions.invoke(
          'check-username',
          body: {'username': value.trim()},
        );
        if (!mounted) return;
        setState(() {
          _checkingUsername = false;
          _usernameAvailable = res.data['available'] == true;
        });
      } catch (_) {
        if (!mounted) return;
        setState(() {
          _checkingUsername = false;
          _usernameAvailable = false;
        });
      }
    });
  }

  bool _hasChanges() {
    if (!_initialized) return false;
    final profile = ref.read(profileProvider).valueOrNull;
    if (_avatarChanged) return true;
    if (_firstNameController.text.trim() != (profile?.firstName ?? '')) return true;
    if (_lastNameController.text.trim() != (profile?.lastName ?? '')) return true;
    if (_usernameController.text.trim() != (profile?.username ?? '')) return true;
    return false;
  }

  Future<void> _handleBack() async {
    if (_hasChanges()) {
      final shouldDiscard = await showDialog<bool>(
        context: context,
        animationStyle: Motion.overlay(context),
        builder: (ctx) => AlertDialog(
          title: const Text('Discard changes?'),
          content: const Text('You have unsaved changes that will be lost.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Discard'),
            ),
          ],
        ),
      );
      if (shouldDiscard != true || !mounted) return;
    }
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      try {
        if (context.canPop()) {
          context.pop();
        } else {
          context.go('/home');
        }
      } catch (_) {}
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
    );
    if (picked == null) return;
    // Stage image locally: zero network calls to Cloudinary or Supabase
    setState(() {
      _pendingImageFile = picked;
      _avatarChanged = true;
    });
  }

  Future<void> _save() async {
    final firstName = _firstNameController.text.trim();
    final lastName = _lastNameController.text.trim();
    final username = _usernameController.text.trim();

    if (firstName.isEmpty) {
      _showError('First name is required.');
      return;
    }
    if (lastName.isEmpty) {
      _showError('Last name is required.');
      return;
    }
    if (username.isEmpty) {
      _showError('Username is required.');
      return;
    }
    if (username != _initialUsername && !_usernameRule.hasMatch(username)) {
      _showError(_usernameRuleText);
      return;
    }
    if (!_usernameAvailable) {
      _showError('Username is already taken.');
      return;
    }

    setState(() => _saving = true);
    String? newlyUploadedUrl;
    try {
      if (_avatarChanged && _pendingImageFile != null) {
        setState(() => _uploading = true);
        try {
          newlyUploadedUrl = await uploadToCloudinary(
            _pendingImageFile!,
            folder: CloudinaryFolders.avatars,
          );
        } finally {
          if (mounted) setState(() => _uploading = false);
        }
      }

      final updates = <String, dynamic>{
        'first_name': firstName,
        'last_name': lastName,
        if (username != _initialUsername) 'username': username,
        'avatar_url': ?newlyUploadedUrl,
      };

      try {
        await supabase
            .from('profiles')
            .update(updates)
            .eq('id', supabase.auth.currentSession!.user.id);
      } catch (dbErr) {
        // Safe Cleanup: Database write failed. Destroy newly uploaded orphan asset
        if (newlyUploadedUrl != null) {
          try {
            await supabase.functions.invoke(
              'delete-media',
              body: {'asset_url': newlyUploadedUrl},
            );
          } catch (_) {
            // Cleanup error logged, existing DB avatar untouched
          }
        }
        rethrow;
      }

      final _ = await ref.refresh(profileProvider.future);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile updated.'),
          backgroundColor: CluvoTheme.success,
        ),
      );
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop();
      } else {
        try {
          if (context.canPop()) {
            context.pop();
          } else {
            context.go('/home');
          }
        } catch (_) {}
      }
    } catch (e) {
      if (kDebugMode) debugPrint('Profile save failed: $e');
      _showError('Could not save your profile. Please try again.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: CluvoTheme.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profileAsync = ref.watch(profileProvider);
    if (!_initialized && profileAsync.hasValue && profileAsync.value != null) {
      _populateFromProfile(profileAsync.value!);
    }
    ImageProvider? imageProvider;
    if (_pendingImageFile != null) {
      if (kIsWeb) {
        imageProvider = NetworkImage(_pendingImageFile!.path);
      } else {
        imageProvider = FileImage(File(_pendingImageFile!.path));
      }
    } else if (_avatarUrl != null && _avatarUrl!.isNotEmpty) {
      imageProvider = NetworkImage(_avatarUrl!);
    }
    final usernameValue = _usernameController.text.trim();
    final usernameError =
        usernameValue.isNotEmpty &&
            usernameValue != _initialUsername &&
            !_checkingUsername &&
            !_usernameAvailable
        ? (_usernameRule.hasMatch(usernameValue)
              ? 'That username is already taken. Try another.'
              : _usernameRuleText)
        : null;

    return PopScope(
      canPop: !_hasChanges(),
      onPopInvokedWithResult: (didPop, result) async {
        if (didPop) return;
        await _handleBack();
      },
      child: Scaffold(
        backgroundColor: CluvoTheme.paper,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              _topBar(),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 560),
                    child: SingleChildScrollView(
                      padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(20, 12, 20, 24)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Center(child: _avatarPicker(imageProvider)),
                          const SizedBox(height: 12),
                          Center(
                            child: GestureDetector(
                              onTap: _uploading ? null : _pickImage,
                              child: Text(
                                _uploading ? 'Uploading…' : 'Change photo',
                                style: CluvoTheme.body(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                  color: CluvoTheme.accentDeep,
                                  height: 1.3,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: CluvoTheme.gap(context, 26)),
                          _buildLabel('First name'),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _firstNameController,
                            style: _inputStyle,
                            decoration: _inputDecoration(),
                          ),
                          SizedBox(height: CluvoTheme.gap(context, 18)),
                          _buildLabel('Last name'),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _lastNameController,
                            style: _inputStyle,
                            decoration: _inputDecoration(),
                          ),
                          SizedBox(height: CluvoTheme.gap(context, 18)),
                          _buildLabel('Username'),
                          const SizedBox(height: 8),
                          TextField(
                            controller: _usernameController,
                            onChanged: _onUsernameChanged,
                            style: _inputStyle.copyWith(
                              color: usernameError != null
                                  ? CluvoTheme.error
                                  : CluvoTheme.ink,
                            ),
                            decoration: _inputDecoration().copyWith(
                              suffixIcon: _checkingUsername
                                  ? const Padding(
                                      padding: EdgeInsets.all(16),
                                      child: SizedBox(
                                        width: 16,
                                        height: 16,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2,
                                        ),
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                          if (usernameError != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              usernameError,
                              style: CluvoTheme.body(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: CluvoTheme.error,
                                height: 1.35,
                              ),
                            ),
                          ],
                          const SizedBox(height: 10),
                          Text(
                            'Usernames can use letters, numbers and underscores.',
                            style: CluvoTheme.body(
                              fontSize: 14,
                              color: CluvoTheme.muted,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: const BoxDecoration(
                  color: CluvoTheme.paper,
                  border: Border(top: BorderSide(color: CluvoTheme.line)),
                ),
                child: SafeArea(
                  top: false,
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 560),
                      child: Padding(
                        padding: CluvoTheme.inset(context, const EdgeInsets.fromLTRB(20, 14, 20, 12)),
                        child: SizedBox(
                          width: double.infinity,
                          height: CluvoTheme.control(context),
                          child: ElevatedButton(
                            onPressed: _saving ? null : _save,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: CluvoTheme.ink,
                              foregroundColor: CluvoTheme.white,
                              disabledBackgroundColor: CluvoTheme.disabledFill,
                              disabledForegroundColor: CluvoTheme.muted,
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  CluvoTheme.radiusPill,
                                ),
                              ),
                              textStyle: const TextStyle(
                                fontFamily: CluvoTheme.bodyFamily,
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            child: _saving
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: CluvoTheme.white,
                                    ),
                                  )
                                : const Text('Save changes'),
                          ),
                        ),
                      ),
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

  Widget _topBar() {
    return PageHeader(
      title: 'Edit profile',
      backIcon: AppIcons.back,
      onBack: _handleBack,
      trailing: TextButton(
        onPressed: _saving ? null : _save,
        style: TextButton.styleFrom(
          foregroundColor: CluvoTheme.ink,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          textStyle: const TextStyle(
            fontFamily: CluvoTheme.bodyFamily,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        child: const Text('Save'),
      ),
    );
  }

  Widget _avatarPicker(ImageProvider? imageProvider) {
    final initial = _firstNameController.text.trim().isNotEmpty
        ? _firstNameController.text.trim()[0].toUpperCase()
        : 'U';
    return GestureDetector(
      onTap: _uploading ? null : _pickImage,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 112,
            height: 112,
            decoration: const BoxDecoration(
              color: CluvoTheme.lilac,
              shape: BoxShape.circle,
            ),
            clipBehavior: Clip.antiAlias,
            alignment: Alignment.center,
            child: imageProvider != null
                ? DecoratedBox(
                    decoration: BoxDecoration(
                      image: DecorationImage(
                        image: imageProvider,
                        fit: BoxFit.cover,
                      ),
                    ),
                    child: const SizedBox.expand(),
                  )
                : Text(
                    initial,
                    style: CluvoTheme.heading(
                      context: context,
                      fontSize: 32,
                      color: CluvoTheme.plum,
                    ),
                  ),
          ),
          if (_uploading)
            Positioned.fill(
              child: Container(
                decoration: const BoxDecoration(
                  color: Colors.black26,
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: CluvoTheme.accent,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                AppIcons.camera,
                size: 20,
                color: CluvoTheme.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  TextStyle get _inputStyle => CluvoTheme.body(
    fontSize: 16,
    color: CluvoTheme.ink,
    height: 1.3,
  );

  Widget _buildLabel(String text) {
    return Text(
      text,
      style: CluvoTheme.body(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: CluvoTheme.muted,
        height: 1.3,
      ),
    );
  }

  InputDecoration _inputDecoration() {
    final radius = BorderRadius.circular(18);
    return InputDecoration(
      filled: true,
      fillColor: CluvoTheme.white,
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 18),
      border: OutlineInputBorder(
        borderRadius: radius,
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: CluvoTheme.field),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: CluvoTheme.ink, width: 1.5),
      ),
    );
  }
}
