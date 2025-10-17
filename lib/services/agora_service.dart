import 'dart:async';
import 'dart:convert';
import 'dart:developer';
import 'package:agora_rtc_engine/agora_rtc_engine.dart';
import 'package:agora_rtm/agora_rtm.dart';
import '../models/call_state.dart';

typedef RtcTokenFetcher = Future<String?> Function(String channelId, String userId);

class AgoraService {
  static final AgoraService _instance = AgoraService._internal();
  factory AgoraService() => _instance;
  AgoraService._internal();

  RtcEngine? _rtcEngine;
  RtmClient? _rtmClient;

  String? _appId;
  String? _currentUserId;
  String? _currentChannelId;
  String? _targetUserId;
  String? _currentToken;
  int _currentRtcUid = 0;
  String? _rtmToken;
  RtcTokenFetcher? _rtcTokenFetcher;

  final StreamController<CallState> _callStateController =
      StreamController<CallState>.broadcast();
  Stream<CallState> get callStateStream => _callStateController.stream;

  CallState _currentState = CallState.idle;

  bool _isMuted = false;
  bool _isSpeakerOn = true;
  DateTime? _callStartTime;
  bool _tokenRetryAttempted = false;
  bool _isJoiningChannel = false;
  bool _hasJoinedChannel = false;
  int _invalidTokenRetryCount = 0;

  CallState get currentState => _currentState;
  bool get isMuted => _isMuted;
  bool get isSpeakerOn => _isSpeakerOn;
  DateTime? get callStartTime => _callStartTime;
  String? get targetUserId => _targetUserId;
  String? get currentUserId => _currentUserId;

  void _emitInitialState() {
    _callStateController.add(_currentState);
  }

  Future<void> initialize(String appId, String userId, {String? rtmToken}) async {
    final hasExistingSession = _rtmClient != null || _rtcEngine != null;

    if (hasExistingSession && _currentUserId != null && _currentUserId != userId) {
      log('[Agora] Reinitializing Agora clients for new user: $userId (previous: $_currentUserId)');
      await _teardownSession();
    } else if (hasExistingSession && _currentUserId == userId) {
      log('[Agora] Already initialized for user: $userId');
      return;
    }

    _appId = appId;
    _currentUserId = userId;
    _rtmToken = rtmToken;

    await _initRTC();
    await _initRTM();
    _currentState = CallState.idle;
    _emitInitialState();
  }

  void configureRtcTokenFetcher(RtcTokenFetcher fetcher) {
    _rtcTokenFetcher = fetcher;
  }

  Future<void> _teardownSession() async {
    try {
      await _rtcEngine?.leaveChannel();
    } catch (e) {
      log('[Agora] Error leaving RTC channel during teardown: $e');
    }

    await _rtcEngine?.release();
    _rtcEngine = null;

    if (_rtmClient != null) {
      try {
        await _rtmClient!.logout();
      } catch (e) {
        log('[Agora RTM] Logout failed during teardown: $e');
      }
      await _rtmClient!.release();
      _rtmClient = null;
    }

    _targetUserId = null;
    _currentChannelId = null;
    _currentToken = null;
    _currentRtcUid = 0;
    _rtmToken = null;
    _callStartTime = null;
    _isMuted = false;
    _isSpeakerOn = true;
    _currentState = CallState.idle;
  }

  Future<void> _initRTC() async {
    _rtcEngine = createAgoraRtcEngine();
    await _rtcEngine!.initialize(RtcEngineContext(appId: _appId!));

    _rtcEngine!.registerEventHandler(
      RtcEngineEventHandler(
        onJoinChannelSuccess: (RtcConnection connection, int elapsed) {
          log('[Agora] Joined channel: ${connection.channelId}');
          _isJoiningChannel = false;
          _hasJoinedChannel = true;
          _tokenRetryAttempted = false;
          _invalidTokenRetryCount = 0;
          _updateState(CallState.connected);
          _callStartTime = DateTime.now();
        },
        onUserJoined: (RtcConnection connection, int remoteUid, int elapsed) {
          log('[Agora] User joined: $remoteUid');
        },
        onUserOffline: (
          RtcConnection connection,
          int remoteUid,
          UserOfflineReasonType reason,
        ) {
          log('[Agora] User offline: $remoteUid');
        },
        onLeaveChannel: (RtcConnection connection, RtcStats stats) {
          log('[Agora] Left channel');
          _updateState(CallState.idle);
          _callStartTime = null;
          _tokenRetryAttempted = false;
          _isJoiningChannel = false;
          _hasJoinedChannel = false;
          _invalidTokenRetryCount = 0;
        },
        onError: (ErrorCodeType err, String msg) {
          log('[Agora] Error: $err - $msg');
          if (err == ErrorCodeType.errJoinChannelRejected) {
            _isJoiningChannel = false;
            log('[Agora] Join channel rejected, join request will be ignored.');
            return;
          }
          if (err == ErrorCodeType.errInvalidToken) {
            _isJoiningChannel = false;
            _invalidTokenRetryCount += 1;
            if (_invalidTokenRetryCount > 2) {
              _updateState(CallState.error);
              return;
            }
            if (_currentChannelId != null && !_tokenRetryAttempted) {
              _tokenRetryAttempted = true;
              Future(() async {
                final refreshed = await _refreshRtcToken();
                if (!refreshed) {
                  _updateState(CallState.error);
                  _tokenRetryAttempted = false;
                  return;
                }
                await _joinChannel(
                  _currentChannelId!,
                  _currentToken,
                  uid: _currentRtcUid,
                );
              });
            } else {
              _updateState(CallState.error);
            }
            return;
          }
        },
        onTokenPrivilegeWillExpire: (RtcConnection connection, String token) {
          Future(() async {
            if (await _refreshRtcToken()) {
              final refreshedToken = _currentToken;
              if (refreshedToken != null && refreshedToken.isNotEmpty) {
                _rtcEngine?.renewToken(refreshedToken);
              }
            }
          });
        },
        onRequestToken: (RtcConnection connection) {
          Future(() async {
            if (await _refreshRtcToken()) {
              final refreshedToken = _currentToken;
              if (refreshedToken != null && refreshedToken.isNotEmpty) {
                if (_hasJoinedChannel) {
                  _rtcEngine?.renewToken(refreshedToken);
                } else if (_currentChannelId != null) {
                  await _joinChannel(
                    _currentChannelId!,
                    refreshedToken,
                    uid: _currentRtcUid,
                  );
                }
              }
            }
          });
        },
      ),
    );

    await _rtcEngine!.enableAudio();
    await _rtcEngine!.setClientRole(role: ClientRoleType.clientRoleBroadcaster);
    await _rtcEngine!.setAudioProfile(
      profile: AudioProfileType.audioProfileDefault,
      scenario: AudioScenarioType.audioScenarioChatroom,
    );
  }

  Future<void> _initRTM() async {
    final (status, client) = await RTM(_appId!, _currentUserId!);

    if (status.error) {
      throw Exception('Failed to create RTM client: ${status.errorCode}');
    }

    _rtmClient = client;

    _rtmClient!.addListener(
      message: (MessageEvent event) {
        log('[Agora RTM] Message from ${event.publisher}, channel: ${event.channelName}');
        try {
          final messageString =
              event.message != null ? utf8.decode(event.message!) : '';
          log('[Agora RTM] Raw message: $messageString');
          final data = jsonDecode(messageString) as Map<String, dynamic>;
          final publisher = event.publisher ?? '';
          if (publisher.isNotEmpty) {
            _handleRTMMessage(data, publisher);
          }
        } catch (e) {
          log('[Agora RTM] Failed to parse message: $e');
        }
      },
    );

    final tokenForLogin = _rtmToken?.trim() ?? '';
    final (loginStatus, _) = await _rtmClient!.login(tokenForLogin);

    if (loginStatus.error) {
      throw Exception('Failed to login to RTM: ${loginStatus.errorCode}');
    }

    final (subscribeStatus, _) = await _rtmClient!.subscribe(_currentUserId!);
    if (subscribeStatus.error) {
      log('[Agora RTM] Failed to subscribe to own channel: ${subscribeStatus.errorCode}');
    } else {
      log('[Agora RTM] Subscribed to own user channel: $_currentUserId');
    }

    log('[Agora] Initialized for user: $_currentUserId');
  }

  Future<void> callUser({
    required String targetUserId,
    required String channelId,
    String? callerToken,
    String? calleeToken,
    required int callerUid,
    required int calleeUid,
  }) async {
    if (_rtmClient == null) throw Exception('Not initialized');
    _hasJoinedChannel = false;
    _isJoiningChannel = false;
    final trimmedCallerToken = callerToken?.trim();
    if (trimmedCallerToken == null || trimmedCallerToken.isEmpty) {
      log('[Agora] Missing RTC token for caller $_currentUserId');
      _updateState(CallState.error);
      throw Exception('RTC token required for caller before placing call');
    }

    _currentToken = trimmedCallerToken;

    _targetUserId = targetUserId;
    _currentChannelId = channelId;
    _currentRtcUid = callerUid;
    log('[Agora] callUser -> caller: $_currentUserId (uid: $callerUid), target: $targetUserId (uid: $calleeUid), channel: $channelId, callerTokenLen: ${_currentToken?.length ?? 0}');
    _updateState(CallState.calling);
    _tokenRetryAttempted = false;

    final (subscribeStatus, _) = await _rtmClient!.subscribe(targetUserId);
    if (subscribeStatus.error) {
      throw Exception('Failed to subscribe to target user: ${subscribeStatus.errorCode}');
    }

    log('[Agora RTM] Subscribed to target user channel: $targetUserId');

    final trimmedCalleeToken = calleeToken?.trim();
    if (trimmedCalleeToken == null || trimmedCalleeToken.isEmpty) {
      log('[Agora] Missing RTC token for callee $targetUserId');
      _updateState(CallState.error);
      throw Exception('RTC token required for callee before placing call');
    }

    final message = jsonEncode({
      'type': 'call_invite',
      'channelId': channelId,
      'callerId': _currentUserId,
      'token': trimmedCalleeToken,
      'uid': calleeUid,
    });

    final (status, _) = await _rtmClient!.publish(
      targetUserId,
      message,
      channelType: RtmChannelType.user,
    );

    if (status.error) {
      throw Exception('Failed to send call invite: ${status.errorCode}');
    }

    log('[Agora] Call invite sent to $targetUserId (callerUid: $callerUid, calleeUid: $calleeUid, channel: $channelId)');
  }

  Future<void> answerCall() async {
    if (_targetUserId == null || _currentChannelId == null) {
      throw Exception('No incoming call to answer');
    }

    final message = jsonEncode({
      'type': 'call_accept',
      'callerId': _currentUserId,
    });

    await _rtmClient!.publish(
      _targetUserId!,
      message,
      channelType: RtmChannelType.user,
    );

    await _joinChannel(_currentChannelId!, _currentToken, uid: _currentRtcUid);
  }

  Future<bool> _refreshRtcToken() async {
    final fetcher = _rtcTokenFetcher;
    final channelId = _currentChannelId;
    final userId = _currentUserId;
    if (fetcher == null || channelId == null || userId == null) {
      return false;
    }

    try {
      final token = await fetcher(channelId, userId);
      final trimmed = token?.trim();
      if (trimmed != null && trimmed.isNotEmpty) {
        _currentToken = trimmed;
        return true;
      }
    } catch (e) {
      log('[Agora] Failed to refresh RTC token: $e');
    }
    return false;
  }

  Future<void> _joinChannel(String channelId, String? token, {required int uid}) async {
    _updateState(CallState.connecting);

    final effectiveToken = token?.trim().isNotEmpty == true
        ? token!.trim()
        : _currentToken?.trim();

    if (effectiveToken == null || effectiveToken.isEmpty) {
      log('[Agora] joinChannel aborted: no valid RTC token available');
      _updateState(CallState.error);
      throw Exception('Cannot join Agora channel without a valid token');
    }

    log('[Agora] Preparing joinChannel -> channel: $channelId, uid: $uid, tokenLen: ${effectiveToken.length}, tokenPreview: ${effectiveToken.substring(0, effectiveToken.length > 8 ? 8 : effectiveToken.length)}...');

    if (_hasJoinedChannel) {
      log('[Agora] joinChannel skipped: already in channel $_currentChannelId');
      return;
    }

    if (_isJoiningChannel) {
      log('[Agora] joinChannel skipped: join already in progress');
      return;
    }

    _isJoiningChannel = true;
    try {
      await _rtcEngine!.joinChannel(
        token: effectiveToken,
        channelId: channelId,
        uid: uid,
        options: const ChannelMediaOptions(
          channelProfile: ChannelProfileType.channelProfileCommunication,
          clientRoleType: ClientRoleType.clientRoleBroadcaster,
        ),
      );
    } catch (e) {
      _isJoiningChannel = false;
      rethrow;
    }
  }

  Future<void> hangup() async {
    if (_targetUserId != null && _rtmClient != null) {
      final message = jsonEncode({
        'type': 'call_end',
        'callerId': _currentUserId,
      });

      await _rtmClient!.publish(
        _targetUserId!,
        message,
        channelType: RtmChannelType.user,
      );
    }

    await _rtcEngine?.leaveChannel();
    _updateState(CallState.idle);
    _targetUserId = null;
    _currentChannelId = null;
    _currentRtcUid = 0;
    _callStartTime = null;
    _tokenRetryAttempted = false;
  }

  Future<void> toggleMute() async {
    _isMuted = !_isMuted;
    await _rtcEngine?.muteLocalAudioStream(_isMuted);
    log('[Agora] Mute: $_isMuted');
  }

  Future<void> toggleSpeaker() async {
    _isSpeakerOn = !_isSpeakerOn;
    await _rtcEngine?.setEnableSpeakerphone(_isSpeakerOn);
    log('[Agora] Speaker: $_isSpeakerOn');
  }

  void _handleRTMMessage(Map<String, dynamic> data, String senderId) {
    final type = data['type'] as String?;

    switch (type) {
      case 'call_invite':
        _targetUserId = senderId;
        _currentChannelId = data['channelId'] as String?;
        final incomingToken = data['token'];
        final incomingUid = data['uid'];
        if (incomingToken is String && incomingToken.trim().isNotEmpty) {
          _currentToken = incomingToken.trim();
        } else {
          log('[Agora] Incoming call missing RTC token');
          _updateState(CallState.error);
          return;
        }
        if (incomingUid is int) {
          _currentRtcUid = incomingUid;
        } else if (incomingUid is String) {
          final parsed = int.tryParse(incomingUid);
          if (parsed != null) {
            _currentRtcUid = parsed;
          }
        }
        _hasJoinedChannel = false;
        _isJoiningChannel = false;
        _updateState(CallState.incoming);
        _tokenRetryAttempted = false;
        log('[Agora] Incoming call from $senderId');
        break;

      case 'call_accept':
        log('[Agora] Call accepted by $senderId');
        _joinChannel(_currentChannelId!, _currentToken, uid: _currentRtcUid);
        break;

      case 'call_decline':
        log('[Agora] Call declined by $senderId');
        _updateState(CallState.idle);
        _targetUserId = null;
        _currentChannelId = null;
        _tokenRetryAttempted = false;
        break;

      case 'call_end':
        log('[Agora] Call ended by $senderId');
        hangup();
        break;
    }
  }

  void _updateState(CallState newState) {
    _currentState = newState;
    _callStateController.add(newState);
  }

  Future<void> dispose() async {
    await _rtcEngine?.leaveChannel();
    await _rtcEngine?.release();
    await _rtmClient?.logout();
    await _rtmClient?.release();
    await _callStateController.close();
  }
}