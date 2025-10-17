import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/call_state.dart';
import '../services/agora_service.dart';

final agoraServiceProvider = Provider<AgoraService>((ref) {
  return AgoraService();
});

final callStateProvider = StreamProvider<CallState>((ref) {
  final service = ref.watch(agoraServiceProvider);
  return service.callStateStream;
});

final isMutedProvider = Provider<bool>((ref) {
  final service = ref.watch(agoraServiceProvider);
  return service.isMuted;
});

final isSpeakerOnProvider = Provider<bool>((ref) {
  final service = ref.watch(agoraServiceProvider);
  return service.isSpeakerOn;
});

final targetUserIdProvider = Provider<String?>((ref) {
  final service = ref.watch(agoraServiceProvider);
  return service.targetUserId;
});

final callDurationProvider = StreamProvider<Duration?>((ref) {
  final service = ref.watch(agoraServiceProvider);
  final callStateAsync = ref.watch(callStateProvider);
  
  return callStateAsync.when(
    data: (state) {
      if (state == CallState.connected && service.callStartTime != null) {
        return Stream.periodic(const Duration(seconds: 1), (_) {
          return DateTime.now().difference(service.callStartTime!);
        });
      }
      return Stream.value(null);
    },
    loading: () => Stream.value(null),
    error: (_, __) => Stream.value(null),
  );
});
