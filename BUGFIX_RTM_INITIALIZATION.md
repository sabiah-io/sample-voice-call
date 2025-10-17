# Bug Fix: P2P Calls Not Received

## Problem Report
**Issue**: Calls not received on the other device. iPhone (malone) calling Android (keller) - only saw "Call invite sent to keller" in logs but no incoming call on Android device.

## Root Cause
**RTM (Real-Time Messaging) was only initialized when pressing "Call User" button.**

### Why This Failed:
```
Device 1 (Caller):
1. Opens app
2. Presses "Call User" → Initializes RTM → Sends invite
3. ✅ Works for sending

Device 2 (Receiver):  
1. Opens app
2. Waits...
3. ❌ RTM never initialized!
4. ❌ Not connected to receive messages
5. ❌ Call invitation never arrives
```

**The receiving device must be connected to RTM BEFORE a call comes in, not after!**

## Solution Implemented

### 1. Auto-Initialize on App Start
- RTM initializes automatically when home screen loads
- Both devices connect immediately
- Ready to send AND receive calls

### 2. Connection Status Indicator
Visual feedback showing RTM connection state:
- **Green badge**: "Connected as: [user_id]" - Ready for calls
- **Blue badge**: "Connecting..." - Initializing RTM
- **Grey badge**: "Not connected" - Need to initialize

### 3. Re-Initialize Button
- Appears when user changes their User ID
- Allows reconnecting with new identity
- Clear "Initialize Connection" button

### 4. Call Button Protection
- Only enabled when RTM is connected
- Shows "Initialize First" when not connected
- Prevents failed calls

## Code Changes

### Before (Broken):
```dart
Future<void> _makeCall() async {
  // Initialize only when making call
  if (!_initialized) {
    await service.initialize(appId, myUserId);
    _initialized = true;
  }
  await service.callUser(...);
}
```

### After (Fixed):
```dart
@override
void initState() {
  super.initState();
  _initializeService();  // Auto-initialize on app start!
  _myUserIdController.addListener(_onUserIdChanged);
}

Future<void> _initializeService() async {
  final myUserId = _myUserIdController.text.trim();
  final service = ref.read(agoraServiceProvider);
  await service.initialize(appId, myUserId);
  setState(() => _initialized = true);
}

Future<void> _makeCall() async {
  // Just make the call - already initialized!
  await service.callUser(...);
}
```

## Expected Behavior After Fix

### Device 1 (iPhone - malone):
```
1. App opens
   ↓
2. RTM initializes automatically
   ↓
3. Shows "Connected as: malone" (green badge)
   ↓
4. User presses "Call User"
   ↓
5. Sends invitation to "keller" via RTM
   ✅ Log: "Call invite sent to keller"
```

### Device 2 (Android - keller):
```
1. App opens
   ↓
2. RTM initializes automatically
   ↓
3. Shows "Connected as: keller" (green badge)
   ↓
4. RTM listener active, waiting for messages
   ↓
5. ✅ Receives call invitation from "malone"
   ↓
6. ✅ Incoming call screen appears!
   ↓
7. User taps "Accept"
   ↓
8. ✅ Voice call connected!
```

## Testing Checklist

- [ ] Device 1: App opens → Green "Connected" badge appears
- [ ] Device 2: App opens → Green "Connected" badge appears
- [ ] Device 1: Press "Call User" → Shows "Calling..." screen
- [ ] Device 2: Incoming call screen appears immediately
- [ ] Device 2: Press "Accept" → Call connects
- [ ] Both devices: Audio works in both directions
- [ ] Change User ID → Badge turns grey → "Initialize Connection" button appears
- [ ] Press "Initialize Connection" → Badge turns green again
- [ ] Error handling: Disconnect WiFi → Shows error message with details

## Additional Features

### User ID Change Detection
```dart
void _onUserIdChanged() {
  final currentUserId = _myUserIdController.text.trim();
  if (_initialized && currentUserId != _lastInitializedUserId) {
    setState(() => _initialized = false);  // Show re-initialize button
  }
}
```

### Error Display
- Shows connection errors with orange warning badge
- Details help debug RTM issues (token auth, network, etc.)
- Non-blocking - user can retry

## Common Issues & Solutions

### "Not connected" stays grey
**Cause**: RTM initialization failed
**Solution**: Check error message, verify:
- Internet connection active
- Agora App ID correct
- RTM service enabled in Agora Console
- Token authentication disabled (or valid token provided)

### Call still not received
**Cause**: Receiving device app not running
**Solution**: Both apps must be open and showing green "Connected" status

### Changed User ID, call fails
**Cause**: RTM still logged in with old user ID
**Solution**: Press "Initialize Connection" button to reconnect

## Performance Impact
- RTM initializes once on app start (~500ms)
- Minimal battery/data usage while idle
- Same behavior as WhatsApp, Telegram, etc. (always connected)

## Summary
This fix aligns with standard messaging/calling app architecture: **initialize the connection layer immediately on app start**, ensuring both devices are always ready to send and receive messages/calls.
