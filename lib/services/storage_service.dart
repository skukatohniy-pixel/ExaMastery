import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class LastSolvedRef {
  final String subjectId;
  final String sectionId;
  final String folderId;
  final String problemId;
  final String label;

  const LastSolvedRef({
    required this.subjectId,
    required this.sectionId,
    required this.folderId,
    required this.problemId,
    required this.label,
  });

  Map<String, dynamic> toJson() => {
        'subjectId': subjectId,
        'sectionId': sectionId,
        'folderId': folderId,
        'problemId': problemId,
        'label': label,
      };

  factory LastSolvedRef.fromJson(Map<String, dynamic> json) => LastSolvedRef(
        subjectId: json['subjectId']?.toString() ?? '',
        sectionId: json['sectionId']?.toString() ?? '',
        folderId: json['folderId']?.toString() ?? '',
        problemId: json['problemId']?.toString() ?? '',
        label: json['label']?.toString() ?? '',
      );
}

class StorageService extends ChangeNotifier {
  static const _kSolvedKey = 'ct_prep_solved_v1';
  static const _kUserAnsKey = 'ct_prep_user_answers_v1';
  static const _kMiniPassedKey = 'ct_prep_mini_passed_v1'; // subjectId:secId -> score%
  static const _kSuperBestKey = 'ct_prep_super_best_v1'; // subjectId -> best RIKZ
  static const _kLastRefKey = 'ct_prep_last_ref_v1';
  static const _kProfileNameKey = 'ct_prep_profile_name_v1';
  static const _kTargetScoreKey = 'ct_prep_target_score_v1';
  static const _kGeminiKey = 'ct_prep_gemini_key_v1';

  late SharedPreferences _prefs;
  bool firebaseReady = false;
  User? firebaseUser;
  String syncStatus = 'Офлайн (локально)';

  Set<String> solvedIds = {};
  Map<String, String> userAnswers = {};
  Map<String, int> miniTestScores = {};
  Map<String, int> superTestBest = {};
  LastSolvedRef? lastSolved;
  String profileName = 'Абитуриент 2026';
  int targetScore = 85;
  String geminiApiKey = '';

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    _loadLocal();

    try {
      await Firebase.initializeApp();
      firebaseReady = true;
      firebaseUser = FirebaseAuth.instance.currentUser;
      if (firebaseUser != null) {
        syncStatus = 'Подключено: ${firebaseUser!.email ?? firebaseUser!.displayName ?? "Google"}';
        await pullFromCloud();
      } else {
        syncStatus = 'Firebase готов (вход не выполнен)';
      }
    } catch (_) {
      firebaseReady = false;
      syncStatus = 'Офлайн-режим (добавьте google-services.json для облака)';
    }
    notifyListeners();
  }

  void _loadLocal() {
    final sList = _prefs.getStringList(_kSolvedKey) ?? [];
    solvedIds = sList.toSet();

    final uaRaw = _prefs.getString(_kUserAnsKey);
    if (uaRaw != null && uaRaw.isNotEmpty) {
      final decoded = jsonDecode(uaRaw) as Map<String, dynamic>;
      userAnswers = decoded.map((k, v) => MapEntry(k, v.toString()));
    }

    final mpRaw = _prefs.getString(_kMiniPassedKey);
    if (mpRaw != null && mpRaw.isNotEmpty) {
      final decoded = jsonDecode(mpRaw) as Map<String, dynamic>;
      miniTestScores =
          decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
    }

    final sbRaw = _prefs.getString(_kSuperBestKey);
    if (sbRaw != null && sbRaw.isNotEmpty) {
      final decoded = jsonDecode(sbRaw) as Map<String, dynamic>;
      superTestBest =
          decoded.map((k, v) => MapEntry(k, (v as num).toInt()));
    }

    final lrRaw = _prefs.getString(_kLastRefKey);
    if (lrRaw != null && lrRaw.isNotEmpty) {
      lastSolved =
          LastSolvedRef.fromJson(jsonDecode(lrRaw) as Map<String, dynamic>);
    }

    profileName = _prefs.getString(_kProfileNameKey) ?? 'Абитуриент 2026';
    targetScore = _prefs.getInt(_kTargetScoreKey) ?? 85;
    geminiApiKey = _prefs.getString(_kGeminiKey) ?? '';
  }

  Future<void> _saveLocal() async {
    await _prefs.setStringList(_kSolvedKey, solvedIds.toList());
    await _prefs.setString(_kUserAnsKey, jsonEncode(userAnswers));
    await _prefs.setString(_kMiniPassedKey, jsonEncode(miniTestScores));
    await _prefs.setString(_kSuperBestKey, jsonEncode(superTestBest));
    if (lastSolved != null) {
      await _prefs.setString(_kLastRefKey, jsonEncode(lastSolved!.toJson()));
    }
    await _prefs.setString(_kProfileNameKey, profileName);
    await _prefs.setInt(_kTargetScoreKey, targetScore);
    await _prefs.setString(_kGeminiKey, geminiApiKey);
  }

  bool isSolved(String problemId) => solvedIds.contains(problemId);

  bool hasSubmitted(String problemId) => userAnswers.containsKey(problemId);

  String? submittedAnswer(String problemId) => userAnswers[problemId];

  Future<bool> submitAnswer({
    required String subjectId,
    required String sectionId,
    required String folderId,
    required String problemId,
    required String label,
    required String given,
    required String expected,
  }) async {
    final normGiven = _normalizeAns(given);
    final normExp = _normalizeAns(expected);
    userAnswers[problemId] = given.trim();
    final correct = normGiven.isNotEmpty && normGiven == normExp;
    if (correct) {
      solvedIds.add(problemId);
    }
    lastSolved = LastSolvedRef(
      subjectId: subjectId,
      sectionId: sectionId,
      folderId: folderId,
      problemId: problemId,
      label: label,
    );
    await _saveLocal();
    notifyListeners();
    pushToCloud();
    return correct;
  }

  String _normalizeAns(String s) {
    return s
        .trim()
        .toLowerCase()
        .replaceAll(' ', '')
        .replaceAll(',', '.')
        .replaceAll('−', '-');
  }

  Future<void> recordMiniTestResult({
    required String subjectId,
    required String sectionId,
    required int percent,
    required List<String> sectionProblemIds,
  }) async {
    final key = '$subjectId:$sectionId';
    if (percent >= 90) {
      miniTestScores[key] = percent;
    } else {
      // По правилу пользователя: < 90% обнуляет прогресс темы!
      miniTestScores.remove(key);
      for (final pid in sectionProblemIds) {
        solvedIds.remove(pid);
        userAnswers.remove(pid);
      }
    }
    await _saveLocal();
    notifyListeners();
    pushToCloud();
  }

  bool isMiniTestPassed(String subjectId, String sectionId) {
    return (miniTestScores['$subjectId:$sectionId'] ?? 0) >= 90;
  }

  int? miniTestScore(String subjectId, String sectionId) {
    return miniTestScores['$subjectId:$sectionId'];
  }

  Future<void> recordSuperTestBest(String subjectId, int rikzScore) async {
    final prev = superTestBest[subjectId] ?? 0;
    if (rikzScore > prev) {
      superTestBest[subjectId] = rikzScore;
      await _saveLocal();
      notifyListeners();
      pushToCloud();
    }
  }

  Future<void> updateProfile({String? name, int? target, String? apiKey}) async {
    if (name != null && name.trim().isNotEmpty) profileName = name.trim();
    if (target != null) targetScore = target.clamp(10, 100);
    if (apiKey != null) geminiApiKey = apiKey.trim();
    await _saveLocal();
    notifyListeners();
    pushToCloud();
  }

  String exportBackupJson() {
    return const JsonEncoder.withIndent('  ').convert({
      'profileName': profileName,
      'targetScore': targetScore,
      'solvedIds': solvedIds.toList(),
      'userAnswers': userAnswers,
      'miniTestScores': miniTestScores,
      'superTestBest': superTestBest,
      'lastSolved': lastSolved?.toJson(),
      'exportedAt': DateTime.now().toIso8601String(),
    });
  }

  Future<void> importBackupJson(String rawJson) async {
    final map = jsonDecode(rawJson) as Map<String, dynamic>;
    if (map['profileName'] != null) profileName = map['profileName'].toString();
    if (map['targetScore'] is num) {
      targetScore = (map['targetScore'] as num).toInt();
    }
    if (map['solvedIds'] is List) {
      solvedIds = (map['solvedIds'] as List).map((e) => e.toString()).toSet();
    }
    if (map['userAnswers'] is Map) {
      userAnswers = (map['userAnswers'] as Map)
          .map((k, v) => MapEntry(k.toString(), v.toString()));
    }
    if (map['miniTestScores'] is Map) {
      miniTestScores = (map['miniTestScores'] as Map)
          .map((k, v) => MapEntry(k.toString(), (v as num).toInt()));
    }
    if (map['superTestBest'] is Map) {
      superTestBest = (map['superTestBest'] as Map)
          .map((k, v) => MapEntry(k.toString(), (v as num).toInt()));
    }
    await _saveLocal();
    notifyListeners();
    pushToCloud();
  }

  Future<String?> signInWithGoogle() async {
    if (!firebaseReady) {
      return 'Firebase не настроен: добавьте android/app/google-services.json.';
    }
    try {
      final gUser = await GoogleSignIn().signIn();
      if (gUser == null) return 'Вход отменён';
      final gAuth = await gUser.authentication;
      final cred = GoogleAuthProvider.credential(
        accessToken: gAuth.accessToken,
        idToken: gAuth.idToken,
      );
      final userCred = await FirebaseAuth.instance.signInWithCredential(cred);
      firebaseUser = userCred.user;
      if (firebaseUser?.displayName != null &&
          profileName == 'Абитуриент 2026') {
        profileName = firebaseUser!.displayName!;
      }
      syncStatus = 'Синхронизировано: ${firebaseUser?.email ?? ""}';
      await pullFromCloud();
      await pushToCloud();
      notifyListeners();
      return null;
    } catch (e) {
      return 'Ошибка Google-входа: $e';
    }
  }

  Future<void> signOut() async {
    if (!firebaseReady) return;
    try {
      await GoogleSignIn().signOut();
      await FirebaseAuth.instance.signOut();
      firebaseUser = null;
      syncStatus = 'Firebase готов (вход не выполнен)';
      notifyListeners();
    } catch (_) {}
  }

  Future<void> pushToCloud() async {
    if (!firebaseReady || firebaseUser == null) return;
    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(firebaseUser!.uid)
          .set({
        'profileName': profileName,
        'targetScore': targetScore,
        'solvedIds': solvedIds.toList(),
        'userAnswers': userAnswers,
        'miniTestScores': miniTestScores,
        'superTestBest': superTestBest,
        'lastSolved': lastSolved?.toJson(),
        'updatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      syncStatus = 'Облако обновлено (${DateTime.now().hour.toString().padLeft(2, '0')}:${DateTime.now().minute.toString().padLeft(2, '0')})';
      notifyListeners();
    } catch (e) {
      syncStatus = 'Ошибка облака (сохранено локально)';
      notifyListeners();
    }
  }

  Future<void> pullFromCloud() async {
    if (!firebaseReady || firebaseUser == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(firebaseUser!.uid)
          .get();
      if (!doc.exists) return;
      final data = doc.data()!;
      // Объединяем прогресс (union для решённых задач, чтобы ничего не потерять)
      final cloudSolved =
          (data['solvedIds'] as List? ?? []).map((e) => e.toString()).toSet();
      solvedIds.addAll(cloudSolved);

      final cloudAns = data['userAnswers'] as Map<String, dynamic>? ?? {};
      for (final e in cloudAns.entries) {
        userAnswers.putIfAbsent(e.key, () => e.value.toString());
      }

      final cloudMini = data['miniTestScores'] as Map<String, dynamic>? ?? {};
      for (final e in cloudMini.entries) {
        final v = (e.value as num).toInt();
        if (v > (miniTestScores[e.key] ?? 0)) {
          miniTestScores[e.key] = v;
        }
      }

      final cloudSuper = data['superTestBest'] as Map<String, dynamic>? ?? {};
      for (final e in cloudSuper.entries) {
        final v = (e.value as num).toInt();
        if (v > (superTestBest[e.key] ?? 0)) {
          superTestBest[e.key] = v;
        }
      }

      await _saveLocal();
      syncStatus = 'Синхронизировано с облаком';
      notifyListeners();
    } catch (_) {}
  }
}
