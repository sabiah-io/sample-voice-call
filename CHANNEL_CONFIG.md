# Channel Configuration

## Current Setup

### Channel Details:
- **Channel Name**: `emrys-test`
- **Channel Token**: `007eJxTYGja3brmadyDP+/eTYyuX7axV/Nr1GrRzot2vzeo3hbqeOWiwGCZYm5maZGSbGJulGZilJaWmGJuYpBmYmBulGqYYmGZsqHyfkZDICPDveAdTIwMEAjiczGk5hZVFuuWpBaXMDAAAHtZJko=`
- **App ID**: `9d7698dc472f42ffad740f4072e1d89d`

### Default User IDs:
- **Device 1 (Rider)**: `rider_1`
- **Device 2 (Driver)**: `driver_1`

## How P2P Calling Works with This Setup

### Device 1 (Rider) - Making a Call:
```
Your User ID: rider_1
Target User ID: driver_1
Channel ID: emrys-test
```
Press **"Call User"** button

### Device 2 (Driver) - Receiving the Call:
```
Your User ID: driver_1
Target User ID: rider_1
Channel ID: emrys-test
```
App must be **running** to receive the call

### What Happens:
1. **RTM Signaling** (rider_1 → driver_1):
   ```json
   {
     "type": "call_invite",
     "channelId": "emrys-test",
     "callerId": "rider_1",
     "token": "007eJxTYGja3brmad..."
   }
   ```

2. **Driver sees incoming call screen** with Accept/Decline buttons

3. **Driver accepts**:
   - Sends acceptance via RTM
   - Both join RTC channel `emrys-test`
   - Voice call connected!

## Token Usage

The token `007eJxTYGja...` is used for:
- ✅ **RTC Channel**: Authenticates access to the `emrys-test` voice channel
- ✅ **Passed in invitation**: Receiver gets the token to join the same channel
- ⚠️ **Expiration**: Agora tokens typically expire after 24 hours

### Token Notes:
- Token is channel-specific (bound to `emrys-test`)
- Both devices use the same token to join the same channel
- For production, generate tokens dynamically on your backend
- See: [Agora Token Generator](https://docs.agora.io/en/video-calling/develop/authentication-workflow)

## Testing Requirements

### ❌ Won't Work:
- iOS Simulator (no microphone support)
- Single device testing
- Android Emulator (unreliable audio)

### ✅ Will Work:
- Two physical iOS/Android devices
- Both devices on internet (WiFi or cellular)
- Microphone permissions granted
- Both apps running simultaneously

## Testing Steps

1. **Install app on TWO physical devices**

2. **Device 1 (iPhone - malone)**:
   - Open app → **Auto-initializes RTM** → Shows "Connected as: malone" (green)
   - Set: Your User ID = `malone`, Target = `keller`, Channel = `emrys-test`
   - Press "Call User"

3. **Device 2 (Android - keller)**:
   - Open app → **Auto-initializes RTM** → Shows "Connected as: keller" (green)
   - Set: Your User ID = `keller`, Target = `malone`, Channel = `emrys-test`
   - Wait for incoming call screen (automatically appears!)
   - Press "Accept"

4. **Talk!** - Audio flows through `emrys-test` channel

### ✅ Key Feature: Auto-Initialization
- App now initializes RTM **automatically on startup**
- Both devices are ready to receive calls immediately
- Green "Connected" badge confirms RTM is active
- If you change your User ID, press "Initialize Connection" button

## Troubleshooting

### "No incoming call received"
- Ensure both devices have internet
- Check that Device 2 app is open and running
- Verify both are using the same channel: `emrys-test`
- Check Agora Console for RTM service status

### "Failed to join channel"
- Token might be expired
- Check internet connection
- Verify microphone permissions

### "Can't hear audio"
- Check volume on both devices
- Toggle speaker button in call screen
- Ensure microphone permissions granted
- Check if device is in silent mode (iOS)

## For Production Use

Replace hardcoded values with:
```dart
// Dynamic channel per ride
String channelId = 'ride_${rideId}';

// Generate token on backend
String token = await yourBackend.generateAgoraToken(
  channelId: channelId,
  userId: currentUserId,
);

// Use actual user IDs
String riderId = firebaseAuth.currentUser.uid;
String driverId = ride.assignedDriver.id;
```
