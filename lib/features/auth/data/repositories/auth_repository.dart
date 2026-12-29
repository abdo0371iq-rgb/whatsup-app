import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:whatsapp_clone/features/auth/domain/repositories/auth_repository.dart';
import 'package:whatsapp_clone/shared/models/user.dart' as app_user;
import 'package:whatsapp_clone/shared/utils/shared_pref.dart';
import 'package:whatsapp_clone/shared/utils/snackbars.dart';

final authRepositoryProvider = Provider((ref) {
  return FirebaseAuthRepository(
    auth: FirebaseAuth.instance,
    firestore: FirebaseFirestore.instance,
  );
});

class FirebaseAuthRepository implements AuthenticationRepository {
  final FirebaseAuth auth;
  final FirebaseFirestore firestore;

  const FirebaseAuthRepository({
    required this.auth,
    required this.firestore,
  });

  @override
  Future<bool> verifyOtp(
    String verificationID,
    String smsCode,
  ) async {
    PhoneAuthCredential credential = PhoneAuthProvider.credential(
      verificationId: verificationID,
      smsCode: smsCode,
    );

    return await auth.signInWithCredential(credential).then((_) {
      return true;
    });
  }

  @override
  Future<void> signInWithPhone(
    BuildContext context,
    ProviderRef ref,
    String phoneNumber,
    void Function(String code) onCodeSent,
  ) async {
    await auth.verifyPhoneNumber(
      phoneNumber: phoneNumber,
      verificationCompleted: (PhoneAuthCredential credential) {
        // NOT IMPLEMENTED YET
      },
      verificationFailed: (FirebaseAuthException e) {
        Navigator.pop(context);
        showSnackBar(
          context: context,
          content: e.message!,
          type: SnacBarType.error,
        );
      },
      codeSent: (String verificationId, int? resendToken) {
        onCodeSent(verificationId);
        Navigator.pop(context);
        showSnackBar(
          context: context,
          content: "OTP Sent!",
          type: SnacBarType.info,
        );
      },
      codeAutoRetrievalTimeout: (String verificationId) {},
    );
  }

  @override
  Future<bool> registerUser(Map<String, dynamic> userData) async {
    await firestore.collection('users').doc(userData['id']).set(userData);
    return true;
  }

  Future<app_user.User?> signInWithGoogle(BuildContext context) async {
    try {
      final GoogleSignInAccount? googleUser = await GoogleSignIn().signIn();
      if (googleUser == null) return null;

      final GoogleSignInAuthentication googleAuth =
          await googleUser.authentication;
      final AuthCredential credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      final UserCredential userCred =
          await auth.signInWithCredential(credential);
      final User? fbUser = userCred.user;
      if (fbUser == null) return null;

      final existing = await firestore.collection('users').doc(fbUser.uid).get();
      app_user.User appUser;
      if (existing.exists && existing.data() != null) {
        appUser = app_user.User.fromMap(existing.data()!);
      } else {
        appUser = app_user.User(
          id: fbUser.uid,
          name: (fbUser.displayName ?? googleUser.displayName ?? 'User').trim(),
          avatarUrl: fbUser.photoURL ?? googleUser.photoUrl ?? '',
          phone: app_user.Phone(
            code: '',
            number: fbUser.email ?? googleUser.email,
            formattedNumber: fbUser.email ?? googleUser.email,
          ),
          activityStatus: app_user.UserActivityStatus.online,
        );
        await firestore
            .collection('users')
            .doc(fbUser.uid)
            .set(appUser.toMap());
      }

      await SharedPref.instance.setString('user', jsonEncode(appUser.toMap()));
      return appUser;
    } catch (e) {
      if (context.mounted) {
        showSnackBar(
          context: context,
          content: 'Google Sign-In error: $e',
          type: SnacBarType.error,
        );
      }
      return null;
    }
  }
}
