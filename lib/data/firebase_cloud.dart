import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../core/firebase_options.dart';
import 'cloud.dart';
import 'models.dart';
import 'progress.dart';

class FirebaseCloud implements Cloud {
  final _auth = FirebaseAuth.instance;
  final _db = FirebaseFirestore.instance;

  static CloudUser? _user(User? u) => u == null
      ? null
      : CloudUser(
          u.uid,
          (u.displayName ?? '').isEmpty ? 'Player' : u.displayName!,
          u.email ?? '',
          usesPassword: u.providerData.any((p) => p.providerId == 'password'),
        );

  @override
  Stream<CloudUser?> get users => _auth.userChanges().map(_user);

  @override
  CloudUser? get currentUser => _user(_auth.currentUser);

  static String _message(String code) => switch (code) {
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => 'That email and password do not match.',
    'email-already-in-use' =>
      'An account with that email already exists. Sign in instead.',
    'weak-password' => 'Choose a stronger password.',
    'invalid-email' => 'That email address is not valid.',
    'too-many-requests' => 'Too many attempts. Try again later.',
    'user-disabled' => 'This account has been disabled.',
    'network-request-failed' => 'No connection. Try again.',
    'operation-not-allowed' => 'This sign-in method is not enabled.',
    _ => 'Sign-in did not complete.',
  };

  static Future<T> _guard<T>(Future<T> Function() task) async {
    try {
      return await task();
    } on FirebaseAuthException catch (e) {
      debugPrint('Auth error: ${e.code}');
      throw AuthFailure(_message(e.code));
    }
  }

  /// Android's own account picker. Signing in through a browser tab loses its
  /// state on the way back on many phones.
  Future<AuthCredential> _androidGoogle() async {
    try {
      await (_googleReady ??= GoogleSignIn.instance.initialize(
        serverClientId: googleServerClientId,
      ));
      final account = await GoogleSignIn.instance.authenticate();
      return GoogleAuthProvider.credential(
        idToken: account.authentication.idToken,
      );
    } on GoogleSignInException catch (e) {
      debugPrint('Google sign-in: ${e.code} ${e.description}');
      throw AuthFailure(switch (e.code) {
        GoogleSignInExceptionCode.canceled => 'Sign-in was cancelled.',
        _ => 'Google sign-in failed: ${e.description ?? e.code.name}',
      });
    }
  }

  static Future<void>? _googleReady;

  @override
  Future<void> signInWithGoogle() => _guard(() async {
    if (kIsWeb) {
      await _auth.signInWithPopup(GoogleAuthProvider());
    } else {
      await _auth.signInWithCredential(await _androidGoogle());
    }
  });

  @override
  Future<void> signInWithEmail(String email, String password) => _guard(
    () => _auth.signInWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<void> createAccount(String name, String email, String password) =>
      _guard(() async {
        final result = await _auth.createUserWithEmailAndPassword(
          email: email,
          password: password,
        );
        await result.user!.updateDisplayName(name);
      });

  @override
  Future<void> resetPassword(String email) =>
      _guard(() => _auth.sendPasswordResetEmail(email: email));

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    // So the next sign-in offers the choice of account again.
    if (_googleReady != null) await GoogleSignIn.instance.signOut();
  }

  DocumentReference<Map<String, dynamic>> _userDoc(String uid) =>
      _db.collection('users').doc(uid);
  CollectionReference<Map<String, dynamic>> get _community =>
      _db.collection('community');
  CollectionReference<Map<String, dynamic>> get _board =>
      _db.collection('leaderboard');

  @override
  Future<void> deleteAccount({String? password}) async {
    final user = _auth.currentUser!;
    // Sign in again first, so deleting cannot fail half way for a stale login.
    await _guard(() async {
      if (password != null) {
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(email: user.email!, password: password),
        );
      } else if (kIsWeb) {
        await user.reauthenticateWithPopup(GoogleAuthProvider());
      } else {
        await user.reauthenticateWithCredential(await _androidGoogle());
      }
    });
    final mine = await _community.where('authorId', isEqualTo: user.uid).get();
    final progress = await _userDoc(user.uid).collection('courses').get();
    final own = await _userDoc(user.uid).collection('mine').get();
    for (final doc in [...mine.docs, ...progress.docs, ...own.docs]) {
      await doc.reference.delete();
    }
    await _chessCom(user.uid).delete();
    await _board.doc(user.uid).delete();
    await _userDoc(user.uid).delete();
    await user.delete();
  }

  @override
  Future<CloudData> pull(String uid) async {
    final stats = await _userDoc(uid).get();
    final courses = await _userDoc(uid).collection('courses').get();
    final progress = <String, CourseProgress>{};
    for (final doc in courses.docs) {
      try {
        progress[doc.id] = CourseProgress.decode(doc.data()['data'] as String);
      } on Object catch (e) {
        debugPrint('Skipping unreadable progress ${doc.id}: $e');
      }
    }
    final own = await _userDoc(uid).collection('mine').get();
    final mine = <UserCourse>[];
    for (final doc in own.docs) {
      try {
        mine.add(
          UserCourse.fromJson(
            jsonDecode(doc.data()['data'] as String) as Map<String, dynamic>,
          ),
        );
      } on Object catch (e) {
        debugPrint('Skipping unreadable course ${doc.id}: $e');
      }
    }
    final entry = await _board.doc(uid).get();
    final chessCom = await _chessCom(uid).get();
    final raw = stats.data()?['stats'] as String?;
    return (
      courses: progress,
      stats: raw == null ? const Stats() : Stats.decode(raw),
      mine: mine,
      boardName: entry.data()?['name'] as String?,
      handle: chessCom.data()?['handle'] as String?,
    );
  }

  @override
  Future<void> pushCourse(
    String uid,
    String courseId,
    CourseProgress progress,
  ) =>
      _userDoc(uid)
          .collection('courses')
          .doc(courseId)
          .set({'data': progress.encode()});

  @override
  Future<void> pushStats(String uid, Stats stats) =>
      _userDoc(uid).set({'stats': stats.encode()});

  DocumentReference<Map<String, dynamic>> _chessCom(String uid) =>
      _userDoc(uid).collection('settings').doc('chesscom');

  @override
  Future<void> pushHandle(String uid, String handle) =>
      _chessCom(uid).set({'handle': handle});

  @override
  Future<void> pushOwnCourse(String uid, UserCourse course) =>
      _userDoc(uid)
          .collection('mine')
          .doc(course.id)
          .set({'data': jsonEncode(course.toJson())});

  static UserCourse? _course(String id, Map<String, dynamic>? d) {
    if (d == null) return null;
    final title = d['title'], pgn = d['pgn'], white = d['white'];
    if (title is! String || pgn is! String || white is! bool) return null;
    return UserCourse(
      id: 'c_$id',
      title: title,
      white: white,
      pgn: pgn,
      authorId: d['authorId'] as String? ?? '',
      authorName: d['authorName'] as String? ?? '',
      publishedId: id,
    );
  }

  @override
  Future<List<UserCourse>> communityCourses() async {
    final result = await _community
        .orderBy('createdAt', descending: true)
        .limit(60)
        .get();
    return [for (final d in result.docs) ?_course(d.id, d.data())];
  }

  @override
  Future<UserCourse?> communityCourse(String id) async =>
      _course(id, (await _community.doc(id).get()).data());

  @override
  Future<String> publish(UserCourse course, String authorName) async {
    final doc = _community.doc(course.publishedId);
    await doc.set({
      'authorId': _auth.currentUser!.uid,
      'authorName': authorName,
      'title': course.title,
      'white': course.white,
      'pgn': course.pgn,
      'createdAt': FieldValue.serverTimestamp(),
    });
    return doc.id;
  }

  @override
  Future<void> unpublish(String id) => _community.doc(id).delete();

  @override
  Future<void> report(String courseId, String reason) {
    final uid = _auth.currentUser!.uid;
    return _db.collection('reports').doc('${courseId}_$uid').set({
      'courseId': courseId,
      'reporter': uid,
      'reason': reason,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<List<BoardEntry>> leaderboard() async {
    final result = await _board.orderBy('xp', descending: true).limit(50).get();
    return [
      for (final d in result.docs)
        BoardEntry(
          uid: d.id,
          name: d.data()['name'] as String? ?? 'Player',
          xp: (d.data()['xp'] as num?)?.toInt() ?? 0,
          streak: (d.data()['streak'] as num?)?.toInt() ?? 0,
        ),
    ];
  }

  @override
  Future<void> setBoardEntry(BoardEntry e) =>
      _board.doc(e.uid).set({'name': e.name, 'xp': e.xp, 'streak': e.streak});

  @override
  Future<void> removeBoardEntry(String uid) => _board.doc(uid).delete();
}
