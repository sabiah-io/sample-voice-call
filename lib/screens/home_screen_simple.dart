import 'dart:developer';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/call_provider_simple.dart';
import '../models/call_state.dart';
import 'call_screen_simple.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _myUserIdController = TextEditingController(text: 'rider_1');
  final _targetUserIdController = TextEditingController(text: 'driver_1');
  final _channelController = TextEditingController(text: 'emrys-test');

  static const Map<String, String> _rtmTokens = {
    'kofi':
        '0069d7698dc472f42ffad740f4072e1d89dIAD3YaQjXdqQYS49RL6rqavm8kdcNWweuib1foep5Xq1Ft42IYkAAAAAEAAtFQcA1fjgaAEA6APV+OBo',
    'sly':
        '0069d7698dc472f42ffad740f4072e1d89dIAA8PcjBZ8rbqu8zqunnAttjS7qapTjDt2etLa0vu6EpCCjiZ0kAAAAAEABFueEB6PjgaAEA6APo+OBo',
  };

  static const Map<String, String> _rtcTokens = {
    'kofi':
        '0069d7698dc472f42ffad740f4072e1d89dIAAF5UQ2ksvfD3vGkiVRCj1buAwcvfIXin14FKSuxCUxy273MaMAAAAAIgDoUAcFeQvhaAQAAQB5C+FoAgB5C+FoAwB5C+FoBAB5C+Fo',
    'sly':
        '0069d7698dc472f42ffad740f4072e1d89dIAC9bqgrK2+cvXRY/1/I2ZXb9jLgj9TCUMa3W63HQf7Gk273MaO379yDIgAfI1YDjwvhaAQAAQCPC+FoAgCPC+FoAwCPC+FoBACPC+Fo',
  };

  static const Map<String, int> _rtcUids = {'kofi': 0, 'sly': 1};

  bool _initialized = false;
  bool _isInitializing = false;
  String _lastInitializedUserId = '';
  String? _initError;
  bool _callScreenPresented = false;

  @override
  void initState() {
    super.initState();
    _initializeService();
    _myUserIdController.addListener(_onUserIdChanged);
  }

  @override
  void dispose() {
    _myUserIdController.removeListener(_onUserIdChanged);
    _myUserIdController.dispose();
    _targetUserIdController.dispose();
    _channelController.dispose();
    super.dispose();
  }

  void _onUserIdChanged() {
    final currentUserId = _myUserIdController.text.trim();
    if (_initialized &&
        currentUserId != _lastInitializedUserId &&
        currentUserId.isNotEmpty) {
      setState(() {
        _initialized = false;
        _initError = null;
      });
    }
  }

  Future<void> _initializeService() async {
    final myUserId = _myUserIdController.text.trim();

    if (myUserId.isEmpty) {
      log('[HomeScreen] User ID is empty');
      setState(() {
        _initError = 'User ID required';
        _initialized = false;
      });
      return;
    }

    log('[HomeScreen] Initializing service for user: $myUserId');
    setState(() {
      _isInitializing = true;
      _initError = null;
    });

    try {
      const appId = '9d7698dc472f42ffad740f4072e1d89d';
      final service = ref.read(agoraServiceProvider);
      final rtmToken = _rtmTokens[myUserId];
      if (rtmToken == null) {
        log('[HomeScreen] No RTM token configured for user: $myUserId');
      }

      await service.initialize(appId, myUserId, rtmToken: rtmToken);

      log('[HomeScreen] Service initialized successfully for: $myUserId');
      if (mounted) {
        setState(() {
          _initialized = true;
          _lastInitializedUserId = myUserId;
          _isInitializing = false;
        });
      }
    } catch (e) {
      log('[HomeScreen] Failed to initialize service: $e');
      if (mounted) {
        setState(() {
          _initError = e.toString();
          _isInitializing = false;
          _initialized = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final callStateAsync = ref.watch(callStateProvider);

    ref.listen(callStateProvider, (previous, next) {
      next.whenData((state) {
        if (state == CallState.incoming ||
            state == CallState.calling ||
            state == CallState.connecting ||
            state == CallState.connected) {
          if (!_callScreenPresented) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              _callScreenPresented = true;
              Navigator.of(context)
                  .push(MaterialPageRoute(builder: (_) => const CallScreen()))
                  .whenComplete(() {
                    _callScreenPresented = false;
                  });
            });
          }
        } else if (state == CallState.idle && _callScreenPresented) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            if (Navigator.of(context).canPop()) {
              _callScreenPresented = false;
              Navigator.of(context).pop();
            }
          });
        }
      });
    });

    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        title: const Text(
          'Voice Call',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildConnectionStatusCard(),
              const SizedBox(height: 20),

              _buildConfigurationCard(),
              const SizedBox(height: 20),

              if (!_initialized && !_isInitializing) _buildInitializeButton(),

              if (!_initialized && !_isInitializing) const SizedBox(height: 12),

              _buildCallButton(callStateAsync),

              const SizedBox(height: 20),

              if (_initError != null) _buildErrorCard(_initError!),

              if (callStateAsync.hasError)
                _buildErrorCard('${callStateAsync.error}'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConnectionStatusCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color:
            _initialized
                ? Colors.green.shade50
                : _isInitializing
                ? Colors.blue.shade50
                : Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color:
              _initialized
                  ? Colors.green.shade200
                  : _isInitializing
                  ? Colors.blue.shade200
                  : Colors.grey.shade300,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_isInitializing)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.blue.shade600,
              ),
            )
          else
            Icon(
              _initialized ? Icons.check_circle : Icons.circle_outlined,
              color:
                  _initialized ? Colors.green.shade600 : Colors.grey.shade500,
              size: 20,
            ),
          const SizedBox(width: 8),
          Text(
            _isInitializing
                ? 'Connecting...'
                : _initialized
                ? 'Connected as $_lastInitializedUserId'
                : 'Not connected',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color:
                  _initialized
                      ? Colors.green.shade900
                      : _isInitializing
                      ? Colors.blue.shade900
                      : Colors.grey.shade700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildConfigurationCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Call Configuration',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 20),

            _buildInputField(
              controller: _myUserIdController,
              label: 'Your User ID',
              hint: 'e.g., rider_1',
              icon: Icons.person_outline,
            ),
            const SizedBox(height: 16),

            _buildInputField(
              controller: _targetUserIdController,
              label: 'Target User ID',
              hint: 'e.g., driver_1',
              icon: Icons.phone_outlined,
            ),
            const SizedBox(height: 16),

            _buildInputField(
              controller: _channelController,
              label: 'Channel ID',
              hint: 'e.g., ride_channel_123',
              icon: Icons.tag,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w500,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: TextField(
            controller: controller,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: TextStyle(color: Colors.grey.shade400),
              prefixIcon: Icon(icon, color: Colors.grey.shade600, size: 20),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInitializeButton() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blue.shade600, Colors.blue.shade700],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.shade200.withValues(alpha: 0.5),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _initializeService,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.power_settings_new,
                  color: Colors.white,
                  size: 24,
                ),
                const SizedBox(width: 12),
                const Text(
                  'Initialize Connection',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCallButton(AsyncValue callStateAsync) {
    final isEnabled =
        _initialized &&
        !_isInitializing &&
        callStateAsync.maybeWhen(
          data: (state) => state == CallState.idle,
          orElse: () => _initialized,
        );

    return Container(
      decoration: BoxDecoration(
        gradient:
            isEnabled
                ? LinearGradient(
                  colors: [Colors.green.shade600, Colors.green.shade700],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                )
                : null,
        color: isEnabled ? null : Colors.grey.shade300,
        borderRadius: BorderRadius.circular(16),
        boxShadow:
            isEnabled
                ? [
                  BoxShadow(
                    color: Colors.green.shade200.withValues(alpha: 0.5),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ]
                : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isEnabled ? _makeCall : null,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 18),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.call,
                  color: isEnabled ? Colors.white : Colors.grey.shade500,
                  size: 24,
                ),
                const SizedBox(width: 12),
                Text(
                  _initialized
                      ? 'Call ${_targetUserIdController.text}'
                      : 'Initialize First',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: isEnabled ? Colors.white : Colors.grey.shade500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard(String errorMessage) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.red.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.red.shade100.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.error_outline,
                color: Colors.red.shade600,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Error',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: Colors.red.shade900,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    errorMessage,
                    style: TextStyle(fontSize: 13, color: Colors.red.shade700),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _makeCall() async {
    if (!_initialized) {
      log('[HomeScreen] Cannot make call: service not initialized');
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please initialize connection first')),
      );
      return;
    }

    final targetUserId = _targetUserIdController.text.trim();
    final channelId = _channelController.text.trim();

    if (targetUserId.isEmpty || channelId.isEmpty) {
      log(
        '[HomeScreen] Cannot make call: missing target user ID or channel ID',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please fill target user ID and channel ID'),
        ),
      );
      return;
    }

    try {
      log('[HomeScreen] Calling user: $targetUserId on channel: $channelId');
      final service = ref.read(agoraServiceProvider);
      final callerToken = _rtcTokens[_myUserIdController.text.trim()];
      final calleeToken = _rtcTokens[targetUserId];
      final callerUid = _rtcUids[_myUserIdController.text.trim()];
      final calleeUid = _rtcUids[targetUserId];

      if (callerToken?.trim().isEmpty ?? true) {
        log(
          '[HomeScreen] Missing RTC token for caller ${_myUserIdController.text.trim()}',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Caller RTC token is missing.')),
          );
        }
        return;
      }

      if (calleeToken?.trim().isEmpty ?? true) {
        log('[HomeScreen] Missing RTC token for callee $targetUserId');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Callee RTC token is missing.')),
          );
        }
        return;
      }

      if (callerUid == null) {
        log(
          '[HomeScreen] Missing RTC UID mapping for caller ${_myUserIdController.text.trim()}',
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Caller RTC UID not configured.')),
          );
        }
        return;
      }

      if (calleeUid == null) {
        log('[HomeScreen] Missing RTC UID mapping for callee $targetUserId');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Callee RTC UID not configured.')),
          );
        }
        return;
      }

      await service.callUser(
        targetUserId: targetUserId,
        channelId: channelId,
        callerToken: callerToken,
        calleeToken: calleeToken,
        callerUid: callerUid,
        calleeUid: calleeUid,
      );
      log('[HomeScreen] Call initiated successfully');
    } catch (e) {
      log('[HomeScreen] Failed to make call: $e');
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to call: $e')));
      }
    }
  }
}
