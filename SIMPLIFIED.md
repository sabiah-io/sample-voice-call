# Simplified P2P Voice Call Demo

## What Changed

### Before: ~3,600 lines of over-engineered code
- Abstract SDK provider pattern
- Multiple service layers (RTC, RTM, CallKit all separate)
- 9 Riverpod providers
- SDK switching capability (Agora + 100ms)
- Settings screen
- 3 different call modes (direct, P2P, simulated)

### After: ~728 lines of simple, focused code
- One `AgoraService` combining RTC + RTM
- 4 simple Riverpod providers
- One SDK (Agora) - what you'll actually use
- 2 screens (home + call)
- One call mode: P2P calling (for ride-hailing apps)

## Project Structure

```
lib/
├── main.dart                           # App entry point
├── services/
│   └── agora_service.dart             # Combined RTC + RTM service
├── models/
│   └── call_state.dart                # Simple state enum
├── providers/
│   └── call_provider_simple.dart      # Riverpod providers
└── screens/
    ├── home_screen_simple.dart        # Call initiation
    └── call_screen_simple.dart        # In-call UI
```

## How It Works

### 1. Initialize
```dart
final service = AgoraService();
await service.initialize(appId, userId);
```

### 2. Make a Call
```dart
await service.callUser(
  targetUserId: 'driver_1',
  channelId: 'ride_channel_123',
);
```

### 3. Answer a Call
```dart
await service.answerCall();
```

### 4. Hangup
```dart
await service.hangup();
```

## Key Features

- **P2P Signaling**: Uses Agora RTM for peer-to-peer call invitations
- **Voice Chat**: Uses Agora RTC for the actual voice connection
- **Simple State**: 6 call states (idle, calling, incoming, connecting, connected, error)
- **Call Controls**: Mute, speaker, hangup
- **Duration Timer**: Shows call duration when connected

## Perfect For

- Ride-hailing apps (Rider ↔ Driver calls)
- Delivery apps (Customer ↔ Driver calls)
- Service apps (Client ↔ Provider calls)

## Integration Tips

To integrate into your app:

1. Copy `services/agora_service.dart`
2. Copy `models/call_state.dart`
3. Create your own UI using the service
4. Use your actual user IDs from your auth system
5. Use ride/order IDs as channel IDs for isolation

## Removed Dependencies

- `flutter_callkit_incoming` - Native CallKit (too complex for demo)
- `iconsax_plus` - Custom icons (use Material icons)
- `riverpod` standalone - Using flutter_riverpod only

## Size Comparison

| Metric | Before | After | Reduction |
|--------|--------|-------|-----------|
| Lines of Code | 3,600 | 728 | 80% |
| Dart Files | 12 | 6 | 50% |
| Dependencies | 8 | 4 | 50% |
| Service Layers | 5 | 1 | 80% |
| Providers | 9 | 4 | 56% |

## Notes

- Default Agora App ID is included for testing
- RTM requires authentication to be disabled in Agora Console for empty token login
- For production, implement proper token generation on your backend
