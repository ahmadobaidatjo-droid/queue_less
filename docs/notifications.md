# Queue notifications

Queue status notifications use Firebase Cloud Messaging. Deploy the
Firestore-triggered function after installing its dependencies:

```bash
cd functions
npm install
cd ..
firebase deploy --only functions
```

The app registers each signed-in device token in
`users/{userId}.fcmTokens`. The function sends notifications when a ticket is
called, marked as a no-show, or cancelled. Notifications with the app closed
are displayed by Android or iOS; users must allow notifications on the device.
