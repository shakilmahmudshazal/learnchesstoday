import 'package:firebase_core/firebase_core.dart';

/// The project's web OAuth client, which Google sign-in on Android issues its
/// tokens for.
const googleServerClientId =
    '608173454079-i1gbv95k363vqp6vafpba2rcicac1gf8.apps.googleusercontent.com';

/// Android app identifiers, public in the same way.
const androidFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyASbAaf0uRWtITUK3mFrOpfroPGKWk06_0',
  appId: '1:608173454079:android:d152df32682da694c9d2ca',
  messagingSenderId: '608173454079',
  projectId: 'learnchesstoday',
  storageBucket: 'learnchesstoday.firebasestorage.app',
);

/// Web app identifiers. These are public by design; access is controlled by
/// firestore.rules.
const webFirebaseOptions = FirebaseOptions(
  apiKey: 'AIzaSyCwFTHQ77HBorHzWnfqZoJOpFeshQlKznU',
  appId: '1:608173454079:web:296889c0f67704eac9d2ca',
  messagingSenderId: '608173454079',
  projectId: 'learnchesstoday',
  authDomain: 'learnchesstoday.firebaseapp.com',
  storageBucket: 'learnchesstoday.firebasestorage.app',
);
