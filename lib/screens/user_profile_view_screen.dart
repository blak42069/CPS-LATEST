import 'package:flutter/material.dart';
import '../models/user_model.dart';
import '../services/presence_service.dart';
import '../services/storage/storage_provider_factory.dart';
import '../utils/constants.dart';
import '../utils/helpers.dart';
import '../utils/model_adapter.dart';
import '../widgets/custom_card.dart';

class UserProfileViewScreen extends StatefulWidget {
  const UserProfileViewScreen({
    super.key,
    required this.userId,
    required this.fallbackUsername,
  });

  final String userId;
  final String fallbackUsername;

  static Future<void> showAsModal(
    BuildContext context, {
    required String userId,
    required String fallbackUsername,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: 0.35),
      builder: (context) {
        final topPadding = MediaQuery.of(context).padding.top;
        return Padding(
          padding: EdgeInsets.only(top: topPadding + 12),
          child: ClipRRect(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Material(
              color: Theme.of(context).colorScheme.surface,
              child: _UserProfileModal(
                userId: userId,
                fallbackUsername: fallbackUsername,
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  State<UserProfileViewScreen> createState() => _UserProfileViewScreenState();
}

class _UserProfileViewScreenState extends State<UserProfileViewScreen> {
  bool _isLoading = true;
  UserModel? _user;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  Future<void> _loadUser() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final factory = StorageProviderFactory();
      final storageProvider = await factory.getCurrentProvider();
      await storageProvider.initialize();

      final rawUser = await storageProvider.selectSingle(
        'users',
        equalTo: {'id': widget.userId},
      );

      if (!mounted) return;
      setState(() {
        _user = rawUser == null
            ? null
            : ModelAdapter.dbToUser(_normalizeUserDbMap(rawUser));
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      Helpers.showErrorSnackbar(context, 'Error loading profile: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final user = _user;
    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profile')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'User not found',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                FilledButton(onPressed: _loadUser, child: const Text('Retry')),
              ],
            ),
          ),
        ),
      );
    }

    final firstName = user.firstName.trim();
    final lastName = user.lastName.trim();
    final phone = user.phone?.trim();
    final email = user.email?.trim();
    final fullName = user.fullName.trim();

    final avatarProvider = Helpers.getProfileImageProvider(user.profilePicture);

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: SizedBox.expand(
        child: Container(
          decoration: BoxDecoration(
            image: DecorationImage(
              image: AssetImage(AppConstants.coverPath),
              fit: BoxFit.cover,
              colorFilter: ColorFilter.mode(
                Colors.black.withAlpha(140),
                BlendMode.darken,
              ),
            ),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                  width: double.infinity,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CustomCard(
                        useGlassmorphism: true,
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 50,
                              backgroundColor: AppConstants.primaryColor,
                              backgroundImage: avatarProvider,
                              child: avatarProvider == null
                                  ? const Icon(
                                      Icons.person,
                                      size: 50,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 16),
                            Text(
                              fullName.isNotEmpty
                                  ? fullName
                                  : widget.fallbackUsername,
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      CustomCard(
                        useGlassmorphism: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'User Details',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildDetailRow('First Name', firstName),
                            Divider(color: Colors.white.withValues(alpha: 77)),
                            _buildDetailRow('Last Name', lastName),
                            Divider(color: Colors.white.withValues(alpha: 77)),
                            _buildDetailRow(
                              'Email',
                              email?.isNotEmpty == true ? email! : 'Not set',
                            ),
                            Divider(color: Colors.white.withValues(alpha: 77)),
                            _buildDetailRow(
                              'Phone',
                              phone?.isNotEmpty == true ? phone! : 'Not set',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      CustomCard(
                        useGlassmorphism: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Company Information',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 16),
                            _buildDetailRow(
                              'Company',
                              AppConstants.companyName,
                            ),
                            Divider(color: Colors.white.withValues(alpha: 77)),
                            _buildDetailRow(
                              'Address',
                              AppConstants.companyAddress,
                            ),
                            Divider(color: Colors.white.withValues(alpha: 77)),
                            _buildDetailRow('Tel', AppConstants.companyPhone),
                            Divider(color: Colors.white.withValues(alpha: 77)),
                            _buildDetailRow(
                              'Website',
                              AppConstants.companyWebsite,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: Colors.white.withValues(alpha: 179)),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Map<String, dynamic> _normalizeUserDbMap(Map<String, dynamic> raw) {
    final map = Map<String, dynamic>.from(raw);

    if (!map.containsKey('first_name') && map.containsKey('firstName')) {
      map['first_name'] = map['firstName'];
    }
    if (!map.containsKey('last_name') && map.containsKey('lastName')) {
      map['last_name'] = map['lastName'];
    }
    if (!map.containsKey('is_admin') && map.containsKey('isAdmin')) {
      map['is_admin'] = map['isAdmin'];
    }
    if (!map.containsKey('profile_picture') &&
        map.containsKey('profilePicture')) {
      map['profile_picture'] = map['profilePicture'];
    }
    if (!map.containsKey('contact_number') &&
        map.containsKey('contactNumber')) {
      map['contact_number'] = map['contactNumber'];
    }
    if (!map.containsKey('failed_attempts') &&
        map.containsKey('failedAttempts')) {
      map['failed_attempts'] = map['failedAttempts'];
    }
    if (!map.containsKey('locked_until') && map.containsKey('lockedUntil')) {
      map['locked_until'] = map['lockedUntil'];
    }
    if (!map.containsKey('is_locked') && map.containsKey('isLocked')) {
      map['is_locked'] = map['isLocked'];
    }
    if (!map.containsKey('is_active') && map.containsKey('isActive')) {
      map['is_active'] = map['isActive'];
    }
    if (!map.containsKey('auth_id') && map.containsKey('authId')) {
      map['auth_id'] = map['authId'];
    }

    return map;
  }
}

class _UserProfileModal extends StatefulWidget {
  const _UserProfileModal({
    required this.userId,
    required this.fallbackUsername,
  });

  final String userId;
  final String fallbackUsername;

  @override
  State<_UserProfileModal> createState() => _UserProfileModalState();
}

class _UserProfileModalState extends State<_UserProfileModal> {
  bool _isLoading = true;
  UserModel? _user;
  DateTime? _lastSeenAt;

  @override
  void initState() {
    super.initState();
    _loadUser();
  }

  DateTime? _parseMaybeDateTime(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    return null;
  }

  Future<void> _loadUser() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final factory = StorageProviderFactory();
      final storageProvider = await factory.getCurrentProvider();
      await storageProvider.initialize();

      final rawUser = await storageProvider.selectSingle(
        'users',
        equalTo: {'id': widget.userId},
      );

      if (!mounted) return;
      setState(() {
        _lastSeenAt = rawUser == null
            ? null
            : _parseMaybeDateTime(rawUser['last_seen_at']);
        _user = rawUser == null
            ? null
            : ModelAdapter.dbToUser(_normalizeUserDbMap(rawUser));
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });
      Helpers.showErrorSnackbar(context, 'Error loading profile: $e');
    }
  }

  Map<String, dynamic> _normalizeUserDbMap(Map<String, dynamic> raw) {
    final map = Map<String, dynamic>.from(raw);

    if (!map.containsKey('first_name') && map.containsKey('firstName')) {
      map['first_name'] = map['firstName'];
    }
    if (!map.containsKey('last_name') && map.containsKey('lastName')) {
      map['last_name'] = map['lastName'];
    }
    if (!map.containsKey('is_admin') && map.containsKey('isAdmin')) {
      map['is_admin'] = map['isAdmin'];
    }
    if (!map.containsKey('profile_picture') &&
        map.containsKey('profilePicture')) {
      map['profile_picture'] = map['profilePicture'];
    }
    if (!map.containsKey('auth_id') && map.containsKey('authId')) {
      map['auth_id'] = map['authId'];
    }

    return map;
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(color: Colors.white.withValues(alpha: 179)),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final presenceService = PresenceService();

    return SizedBox.expand(
      child: Container(
        color: Colors.transparent,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Container(
                height: 5,
                width: 44,
                margin: const EdgeInsets.only(top: 10, bottom: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 90),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Profile',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(
                        Icons.close_rounded,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : _user == null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text(
                                'User not found',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _loadUser,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            CustomCard(
                              useGlassmorphism: true,
                              child: Column(
                                children: [
                                  CircleAvatar(
                                    radius: 48,
                                    backgroundColor: AppConstants.primaryColor,
                                    backgroundImage:
                                        Helpers.getProfileImageProvider(
                                          _user!.profilePicture,
                                        ),
                                    child: _user!.profilePicture == null
                                        ? const Icon(
                                            Icons.person,
                                            size: 48,
                                            color: Colors.white,
                                          )
                                        : null,
                                  ),
                                  const SizedBox(height: 14),
                                  Text(
                                    _user!.fullName.trim().isNotEmpty
                                        ? _user!.fullName.trim()
                                        : widget.fallbackUsername,
                                    style: const TextStyle(
                                      fontSize: 22,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                  const SizedBox(height: 8),
                                  StreamBuilder<Set<String>>(
                                    stream:
                                        presenceService.onlineUsersStream ??
                                        Stream<Set<String>>.value(
                                          presenceService.onlineUsers,
                                        ),
                                    initialData: presenceService.onlineUsers,
                                    builder: (context, snapshot) {
                                      final isOnline =
                                          (snapshot.data ?? const <String>{})
                                              .contains(widget.userId);
                                      final lastSeen =
                                          presenceService.lastSeen(
                                            widget.userId,
                                          ) ??
                                          _lastSeenAt;
                                      final statusText = isOnline
                                          ? 'Online'
                                          : (lastSeen != null
                                                ? 'Last seen ${Helpers.formatChatTimestamp(lastSeen)}'
                                                : 'Offline');
                                      return Text(
                                        statusText,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                              color: Colors.white.withValues(
                                                alpha: 179,
                                              ),
                                              fontWeight: FontWeight.w600,
                                            ),
                                        textAlign: TextAlign.center,
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            CustomCard(
                              useGlassmorphism: true,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'User Details',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  _buildDetailRow(
                                    'First Name',
                                    _user!.firstName.trim(),
                                  ),
                                  Divider(
                                    color: Colors.white.withValues(alpha: 77),
                                  ),
                                  _buildDetailRow(
                                    'Last Name',
                                    _user!.lastName.trim(),
                                  ),
                                  Divider(
                                    color: Colors.white.withValues(alpha: 77),
                                  ),
                                  _buildDetailRow(
                                    'Email',
                                    _user!.email?.trim().isNotEmpty == true
                                        ? _user!.email!.trim()
                                        : 'Not set',
                                  ),
                                  Divider(
                                    color: Colors.white.withValues(alpha: 77),
                                  ),
                                  _buildDetailRow(
                                    'Phone',
                                    _user!.phone?.trim().isNotEmpty == true
                                        ? _user!.phone!.trim()
                                        : 'Not set',
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 16),
                            CustomCard(
                              useGlassmorphism: true,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Company Information',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  _buildDetailRow(
                                    'Company',
                                    AppConstants.companyName,
                                  ),
                                  Divider(
                                    color: Colors.white.withValues(alpha: 77),
                                  ),
                                  _buildDetailRow(
                                    'Address',
                                    AppConstants.companyAddress,
                                  ),
                                  Divider(
                                    color: Colors.white.withValues(alpha: 77),
                                  ),
                                  _buildDetailRow(
                                    'Tel',
                                    AppConstants.companyPhone,
                                  ),
                                  Divider(
                                    color: Colors.white.withValues(alpha: 77),
                                  ),
                                  _buildDetailRow(
                                    'Website',
                                    AppConstants.companyWebsite,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
